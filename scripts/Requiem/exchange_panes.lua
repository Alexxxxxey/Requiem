---@omw-context player
-- The two inventories use the same tabs, table renderer and stats as the personal
-- window. Only the controls beneath the tables belong to the current exchange.
local async = require('openmw.async')
local L = require('openmw.core').l10n('RequiemLoadout')
local ui = require('openmw.ui')
local util = require('openmw.util')
local picker = require('scripts.Requiem.item_picker_ui')
local catalog = require('scripts.Requiem.loadout_table')
local placement = require('scripts.Requiem.window_placement')
local v2 = util.vector2

return function(o)
    local scale=math.min(1,o.width/660,o.height/360)
    local w,h=o.width/scale,o.height/scale
    local compact=w<870 or h<475
    local pad,gap=compact and 6 or 12,compact and 6 or 14
    local paneW=math.floor((w-gap)/2)
    local inner=paneW-2*pad
    local titleH=compact and 25 or 34
    local captionH=compact and 20 or 26
    local tabY=pad+titleH+captionH
    local tabH=compact and 26 or 32
    local top=tabY+tabH+4
    local rowH,iconSize,rowFont=catalog.inventoryMetrics(compact)
    local headH=compact and 22 or 26
    local commandStart=o.bottomHints and 2 or 1
    local commandH=#o.commands>=commandStart and (compact and 29 or 34) or 0
    local statsH=inner<555 and 34 or 26
    local footerH=math.max(statsH,commandH+((o.offer~='' or o.status~='') and 24 or 0))
    -- Reserve reading space even with a full list. Hovering a different item
    -- must not move the rows underneath the pointer.
    local available=h-top-footerH-2*pad
    local itemH=math.min(math.max(1,available-headH-3*rowH),
        picker.readingHeight(available,headH+3*rowH,compact and 64 or 86,math.max(260,math.floor(available*.45))))
    local listH=available-itemH
    local page=math.max(1,math.floor((listH-headH)/rowH))
    local nodes,grips={},{}
    for i,side in ipairs(o.sides) do
        local prefix='pane.'..side.id
        local active=i==o.focus
        local body={}
        local closeW=o.bottomHints and 0 or (compact and 64 or 84)
        local title=o.text(prefix..'.title',side.label,pad,pad,inner-(i==2 and closeW or 0),titleH,
            compact and 17 or 21,active and picker.accentColor or picker.selectedTextColor)
        body[#body+1]=title
        grips[i]=title
        if i==2 and not o.bottomHints then o.button(body,'close',o.closeCaption,paneW-pad-closeW,pad,closeW,titleH,o.close) end

        local section=side.tabs[side.category]
        local label=o.text(prefix..'.category',section.label,pad,pad+titleH,inner,captionH,
            compact and 13 or 15,picker.accentColor)
        if i==1 then
            label.props.size=v2(inner*.52,captionH)
            local context=o.text('exchangeTitle',o.title,pad+inner*.52,pad+titleH,inner*.48,captionH,compact and 12 or 14)
            context.props.textAlignH=ui.ALIGNMENT.End
            body[#body+1]=context
        end
        body[#body+1]=label
        local hovered
        local tabs=picker.sectionTabs{name=prefix..'.tabs',tabs=side.tabs,active=section.id,width=inner,height=tabH,
            available=side.available,icons=true,showAll=true,selectActive=true,gap=2,
            onSelect=function(id) if o.current() then o.category(i,id) end end,
            onHover=function(id,over,caption)
                if not o.current() or (not over and hovered~=id) then return end
                local nextId=over and id or nil
                if hovered==nextId then return end
                hovered=nextId
                label.props.text=over and caption or section.label
                o.update()
            end}
        tabs.props.position=v2(pad,tabY)
        body[#body+1]=tabs

        local first=math.max(0,math.min(side.offset,#side.rows-page))
        for j,row in ipairs(side.rows) do
            if row.id==side.selected then first=math.min(j-1,math.max(first,j-page));break end
        end
        side.offset=first
        local scrollW=#side.rows>page and 22 or 0
        local entries=catalog.entries{columns=side.columns,sort=side.sort,width=inner-scrollW,headerHeight=headH,
            rowHeight=rowH,iconSize=iconSize,fontSize=rowFont,text=o.text,rows=side.rows,offset=first,pageSize=page,
            selected=active and side.selected,
            onHover=function(j,id,over)
                if o.currentRow(i,first,j,id) then o.hover(i,j,over,o.current()) end
            end,
            onActivate=function(j,id,event) if o.currentRow(i,first,j,id) then o.activate(i,j,event) end end,
            onSort=function(id) if o.current() then o.sort(i,id) end end,
            onPage=function(n) if o.current() then o.columnPage(i,n) end end}
        if #side.rows==0 then
            entries[#entries+1]=o.text(prefix..'.empty',o.empty,0,headH+2,inner,rowH,14,picker.disabledTextColor,true)
        elseif scrollW>0 then
            local bar=picker.verticalScrollbar{height=listH-headH,totalRows=#side.rows,visibleRows=page,offset=first,
                onPointerFocus=function(over) if over and o.current() then o.point(i) end end,
                onOffsetChanged=function(n) if o.current() then o.scroll(i,n) end end}
            bar.props.position=v2(inner-scrollW,headH)
            entries[#entries+1]=bar
        end
        local list=o.panel(prefix..'.list',pad,top,inner,listH,entries)
        list.events={mouseMove=async:callback(function() if o.current() then o.point(i) end;return false end)}
        body[#body+1]=list

        local y=top+listH+4
        if i==1 then
            if o.row then
                local nameH=compact and 21 or 28
                o.selectedItem(body,pad,y,inner,h-pad-statsH-y-4,nameH,compact and 14 or 17)
            end
            body[#body+1]=o.footer(pad,h-pad-statsH,inner,statsH,inner<555)
        else
            local actionH=math.min(32,math.floor((itemH-4)/math.max(1,math.ceil(#o.actions/2))))
            for j,action in ipairs(o.bottomHints and {} or o.actions) do
                local col=(j-1)%2
                local span=(col==0 and j==#o.actions) and 2 or 1
                o.button(body,'action'..j,action.label,pad+col*inner/2,y+math.floor((j-1)/2)*actionH,
                    span*inner/2,actionH,function(event) o.run(action,event) end,action.enabled)
            end
            local available=math.max(1,inner-20/scale)
            local statusY=h-pad-commandH-24
            if o.status~='' or o.offer~='' then
                local statusW=o.offer=='' and available or available*.50
                body[#body+1]=o.text('exchangeStatus',o.status,pad,statusY,statusW,24,compact and 12 or 14)
                if o.offer~='' then
                    body[#body+1]=o.text('offerStatus',o.offer,pad+statusW,statusY,available-statusW,24,
                        compact and 12 or 14,picker.accentColor)
                end
            end
            local units=0
            for j=commandStart,#o.commands do units=units+(o.commands[j].width or 1) end
            local x=pad
            for j=commandStart,#o.commands do
                local command=o.commands[j]
                local buttonW=available*(command.width or 1)/units
                local caption=j==1 and L('OfferShortcut',{action=command.label}) or command.label
                o.button(body,'offerAction'..j,caption,x,h-pad-commandH,buttonW,commandH,
                    function() o.run(command) end,command.enabled)
                x=x+buttonW
            end
        end
        nodes[i]=o.panel(prefix,(i-1)*(paneW+gap),0,paneW,h,body)
    end
    if scale<1 then for _,node in ipairs(nodes) do placement.fitSmallLayout(node,scale) end end
    local root={name=o.name,type=ui.TYPE.Widget,layer='Windows',props={size=v2(o.width,o.height)},content=ui.content(nodes)}
    return root,grips,page
end
