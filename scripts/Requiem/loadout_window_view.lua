---@omw-context player
local async = require('openmw.async')
local core = require('openmw.core')
local I = require('openmw.interfaces')
local input = require('openmw.input')
local ui = require('openmw.ui')
local util = require('openmw.util')
local picker = require('scripts.Requiem.item_picker_ui')
local style = require('scripts.Requiem.ui_style')
local itemCard=require('scripts.Requiem.item_detail_card')
local typography = require('scripts.Requiem.perk_text_layout')
local windowPlacement = require('scripts.Requiem.window_placement')
local catalog = require('scripts.Requiem.loadout_table')
local exchangePanes = require('scripts.Requiem.exchange_panes')
local pollKeys = require('scripts.Requiem.poll_menu_keys')
local L = core.l10n('RequiemLoadout')
local v2 = util.vector2
local M = {}
local confirmKeys={'W','A','S','D','C','E','Enter','NP_Enter','R','H'}

local function nextCategory(tabs, available, start, step)
    for n=start,step>0 and #tabs or 1,step do
        if not available or available[tabs[n].id] then return n end
    end
end

local function text(name, value, x, y, w, h, size, color, center)
    local label = typography.paragraph{name=name,text=value,x=x,y=y,width=w,height=h,
        textSize=size,color=color or picker.selectedTextColor,center=center}
    label.props.textAlignV = ui.ALIGNMENT.Center
    return label
end
local function panel(name, x, y, w, h, children)
    return {name=name,type=ui.TYPE.Widget,template=style.flatPanelTemplate{fixed=true,alpha=picker.selectionAreaAlpha()},
        props={position=v2(x,y),size=v2(w,h)},content=ui.content(children)}
end

local function inventoryFooter(stats,x,y,w,h,stacked)
    -- Weight has two numbers. Keep the three groups in stable positions when
    -- equipping something or gaining a digit of gold.
    local boundaries={0,math.floor(w*.25),math.floor(w*.57),w}
    local children={}
    for i,stat in ipairs(stats) do
        local left=boundaries[i]
        local width=boundaries[i+1]-left-4
        local labelW=stacked and width or 55
        local labelH=stacked and 15 or h
        local valueX=stacked and 0 or labelW+4
        local valueY=stacked and labelH or 0
        local valueW=width-valueX
        -- Usually the normal size fits. Only shrink unusually long numbers
        -- (large gold reserves or a heavily burdened character).
        local valueFont=math.min(stacked and 14 or 16,math.floor(valueW/(#stat.value*.72)))
        local prefix='footer.'..stat.id
        children[#children+1]=text(prefix..'.label',stat.label,left,0,labelW,labelH,stacked and 12 or 14,picker.accentColor)
        children[#children+1]=text(prefix..'.value',stat.value,left+valueX,valueY,valueW,h-valueY,
            math.max(1,valueFont),picker.selectedTextColor)
    end
    return {name='inventoryFooter',type=ui.TYPE.Widget,props={position=v2(x,y),size=v2(w,h)},content=ui.content(children)}
end

function M.new(spec)
    local view, element = {}, nil
    local bottomHints=spec.inventoryRows or spec.panes
    local hintFactory=bottomHints and require('scripts.Requiem.loadout_action_hints')
    local hints=hintFactory and hintFactory.new()
    local hintStrip=0
    local tab, offset, page = 1, 0, 1
    local rows, selected, signature = {}, nil, nil
    local footer
    local sides,pointerSide,availableTabs
    local inventory
    local canInspect=spec.characterPreview or spec.panes~=nil
    local inspecting=false
    local quantity=require('scripts.Requiem.stack_quantity').new()
    local menuKeys = {'W','A','S','D','E'}
    local held = {}
    if spec.panes then
        inventory=require('scripts.Requiem.inventory_catalog')
        menuKeys[#menuKeys+1]='C'
        if spec.offerActions then menuKeys[#menuKeys+1]='R' end
        sides={}
        for i,pane in ipairs(spec.panes) do
            local tabs={}
            for _,category in ipairs(inventory.tabs) do
                if i==1 or category.id~='favorites' then tabs[#tabs+1]=category end
            end
            sides[i]={id=pane.id,tabs=tabs,rows={},offset=0,category=1,sorts={}}
        end
    end
    local function rememberSide()
        if sides then sides[tab].selected,sides[tab].offset=selected,offset end
    end
    local function focusSide(i)
        rememberSide()
        tab=i
        rows,selected,offset=sides[i].rows,sides[i].selected,sides[i].offset
    end
    local function rememberPressed()
        for _,name in ipairs(confirmKeys) do
            local code=input.KEY[name]
            if code then held[code]=input.isKeyPressed(code) or nil end
        end
    end
    local pointerRow, rowGeneration = nil, 0
    local sortByTab = {}
    local function sorting()
        local id = spec.tabs[tab].id
        if not sortByTab[id] then sortByTab[id]={id='name',descending=false,page=1} end
        return sortByTab[id]
    end
    local nextRefresh, generation, width, height = 0, 0, 0, 0
    local overDetail, detailStep, detailSteps, detailSelection = false, 0, 1, nil
    local activeCheck = spec.active or function() return true end
    local placement = windowPlacement.new(spec.name, function() return element end, function()
        return activeCheck() and not inspecting and not quantity.isOpen()
    end)
    local inventoryW, inventoryH
    local rebuild, scrollDetail
    function view.setActiveCheck(check) activeCheck = check end
    function view.isInspecting() return inspecting end
    function view.isOpen() return element ~= nil end
    function view.bounds()
        if not element or inspecting then return end
        local screen=windowPlacement.viewport()
        local props=element.layout.props
        local position=props.position or v2(0,0)
        return screen,{x=(screen.x-props.size.x)*props.anchor.x+position.x,y=(screen.y-props.size.y)*props.anchor.y+position.y,
            w=props.size.x,h=props.size.y}
    end
    local function active(token)
        return element ~= nil and (not token or generation == token) and activeCheck() and not inspecting and not quantity.isOpen()
    end
    local function shortcutKey(name)
        if not sides and hintFactory and hintFactory.favoriteKeyConflict and hintFactory.favoriteKeyConflict(name) then
            return name=='E' and 'Enter' or 'Backspace'
        end
        return name
    end
    local function choose(index)
        if not rows[index] then return end
        pointerRow=nil
        selected = rows[index].id
        offset = math.max(0, math.min(index-1, math.max(offset,index-page)))
        rebuild(true)
    end
    local function changeTab(nextTab)
        if availableTabs and not availableTabs[spec.tabs[nextTab].id] then return end
        tab = nextTab
        selected, offset, pointerRow = nil, 0, nil
        view.refresh()
    end
    local function scroll(value)
        local nextOffset = math.max(0, math.min(value,#rows-page))
        if nextOffset==offset then return end
        offset=nextOffset
        if pointerRow and rows[offset+pointerRow] then selected=rows[offset+pointerRow].id end
        rebuild(true)
    end
    local function scrollSide(i,value)
        local side=sides[i]
        local first=math.max(0,math.min(value,#side.rows-page))
        if first==side.offset then return end
        side.offset=first
        -- Confirmation always applies to a visible row, including after
        -- scrolling the other list and switching to it from the keyboard.
        local index=first+1
        for j,row in ipairs(side.rows) do
            if row.id==side.selected then index=math.max(first+1,math.min(j,first+page));break end
        end
        if i==tab and pointerSide==i and pointerRow then index=math.min(#side.rows,first+pointerRow) end
        side.selected=side.rows[index] and side.rows[index].id
        if i==tab then offset,selected=side.offset,side.selected end
        rebuild(true)
    end
    local function button(body, id, caption, x, y, w, h, callback, enabled)
        local token = generation
        local label = text(id .. '.label',caption,0,0,w,h,h<32 and 13 or 15,
            enabled == false and picker.disabledTextColor or picker.accentColor,true)
        body[#body+1] = {name=id,type=ui.TYPE.Widget,props={position=v2(x,y),size=v2(w,h)},
            events={mouseRelease=async:callback(function(event)
                if event.button == 1 and enabled ~= false and active(token) then callback(event) end
                return true
            end)},content=ui.content{label}}
    end
    local function indexOf(list,id)
        for i,row in ipairs(list) do if row.id==id then return i end end
    end
    local function selectedIndex() return indexOf(rows,selected) end
    local function actOn(row,action)
        if not row then return end
        selected=row.id
        if action then action(row) end
        if active() then view.refresh() end
    end
    local function loadRows()
        if sides then
            rememberSide()
            local state=inventory.playerState()
            footer=inventory.footer()
            for i,side in ipairs(sides) do
                local label=spec.panes[i].label
                side.label=type(label)=='function' and label() or label
                local previous=indexOf(side.rows,side.selected)
                local category=side.tabs[side.category].id
                local sources=spec.rows(side.id) or {}
                local visible,available={},{}
                local newestOrder,newestVisible=0,false
                for _,source in ipairs(sources) do
                    local row=inventory.present(source,category,state)
                    if row then visible[#visible+1]=row end
                    if source.category then
                        available.all,available[source.category]=true,true
                        if i==1 and source.marked then available.favorites=true end
                    end
                    if (source.offerOrder or 0)>newestOrder then
                        newestOrder,newestVisible=source.offerOrder,row~=nil
                    end
                end
                side.available=available
                local reveal=i~=tab and newestOrder>(side.latestOffer or 0)
                side.latestOffer=newestOrder
                if category~='all' and (not available[category] or (reveal and not newestVisible)) then
                    side.category,side.offset,side.selected=1,0,nil
                    category,previous='all',nil
                    visible={}
                    for _,source in ipairs(sources) do
                        local row=inventory.present(source,category,state)
                        if row then visible[#visible+1]=row end
                    end
                    if i==tab then pointerRow=nil end
                end
                side.columns=inventory.columns(category)
                side.sort=side.sorts[category] or {id='name',descending=false,page=1}
                side.sorts[category]=side.sort
                side.rows=catalog.sorted(visible,side.sort.id,side.sort.descending)
                local index=reveal and 1 or indexOf(side.rows,side.selected) or math.min(previous or (side.offset+1),#side.rows)
                if reveal then side.offset=0 end
                if i==tab and pointerSide==i and pointerRow then index=math.min(#side.rows,side.offset+pointerRow) end
                side.selected=side.rows[index] and side.rows[index].id
                side.offset=math.max(0,math.min(side.offset,#side.rows-page))
                if previous then side.offset=math.max(0,math.min(index-1,math.max(side.offset,index-page))) end
            end
            rows,selected,offset=sides[tab].rows,sides[tab].selected,sides[tab].offset
            return
        end
        availableTabs=spec.tabAvailability and spec.tabAvailability()
        if availableTabs and not availableTabs[spec.tabs[tab].id] then
            local nextTab=nextCategory(spec.tabs,availableTabs,1,1) or 1
            if tab~=nextTab then tab,selected,offset,pointerRow=nextTab,nil,0,nil end
        end
        local oldIndex=selectedIndex()
        rows=spec.rows(spec.tabs[tab].id) or {}
        footer=spec.footer and spec.footer()
        if spec.columns then
            local sort=sorting()
            rows=catalog.sorted(rows,sort.id,sort.descending)
            if pointerRow then
                offset=math.max(0,math.min(offset,#rows-page))
                local underPointer=rows[offset+pointerRow]
                if underPointer then selected=underPointer.id else pointerRow=nil end
            elseif oldIndex and oldIndex>offset and oldIndex<=offset+page then
                local idx=selectedIndex()
                if not idx then
                    idx=math.min(oldIndex,#rows)
                    selected=rows[idx] and rows[idx].id
                end
                offset=math.max(0,math.min(idx-1,math.max(offset,idx-page)))
            end
        end
    end
    local function changeCategory(i,n)
        local side=sides[i]
        if side.category~=n and not side.available[side.tabs[n].id] then return end
        focusSide(i)
        pointerSide,pointerRow=nil,nil
        if side.category==n then rebuild(true);return end
        selected,offset,pointerSide,pointerRow=nil,0,nil,nil
        side.category=n
        view.refresh()
    end
    local function horizontal(step)
        if sides then
            local side=sides[tab]
            local n=nextCategory(side.tabs,side.available,side.category+step,step)
            if n then changeCategory(tab,n);return end
            local other=sides[tab+step]
            if other then
                n=nextCategory(other.tabs,other.available,step>0 and 1 or #other.tabs,step)
                changeCategory(tab+step,n or 1)
            end
        else
            local n=nextCategory(spec.tabs,availableTabs,tab+step,step)
                or nextCategory(spec.tabs,availableTabs,step>0 and 1 or #spec.tabs,step)
            if n and n~=tab then changeTab(n) end
        end
    end
    local function run(action,event,resolve)
        if not action or action.enabled==false or not action.run then return end
        if not action.quantity then
            action.run()
            if active() then view.refresh() end
            return
        end
        local row=rows[selectedIndex()]
        if not row then return end
        local pane=sides and sides[tab].id
        local id,item,shownCount,maximum=row.id,row.item,row.count,action.quantity
        local theftRisk=row.theftRisk==true
        quantity.choose(action,row.name,event,function(count)
            if not active() then return end
            -- A modal can outlive the selected stack or the merchant's stock.
            -- Reacquire the same row and action without accepting a new maximum.
            loadRows()
            local current=rows[selectedIndex()]
            if current and current.id==id and current.item==item and current.count==shownCount
                and (current.theftRisk==true)==theftRisk then
                local fresh
                if resolve then fresh=resolve(current)
                else
                    for _,choice in ipairs(spec.actions(current,pane) or {}) do
                        if choice.label==action.label then fresh=choice;break end
                    end
                end
                -- Retain the owner's original session/stock snapshot as well.
                if fresh and fresh.enabled~=false and fresh.quantity==maximum then action.run(count) end
            end
            if active() then view.refresh() end
        end)
        if hints then hints.visible(not quantity.isOpen()) end
    end
    local function inspect()
        if not canInspect or not active() then return end
        local row=rows[selectedIndex()]
        if not row or not row.item then return end
        if I.RequiemInventoryWindow.beginInspection(spec.name,row.item) then
            inspecting=true
            generation=generation+1
            rowGeneration=rowGeneration+1
            pointerRow,pointerSide,overDetail=nil,nil,false
            placement.finish()
            element.layout.props.visible=false
            element:update()
            hints.visible(false)
        end
    end
    local function leaveInspection()
        if not inspecting then return end
        I.RequiemInventoryWindow.endInspection(spec.name)
        inspecting=false
    end
    local function returnToList()
        leaveInspection()
        for _,name in ipairs(menuKeys) do
            local code=input.KEY[name]
            if code and input.isKeyPressed(code) then held[code]=true end
        end
        loadRows()
        rebuild(true)
        hints.visible(active())
    end
    local function updateHints(row,actions,commands)
        if not hints then return end
        local token=generation
        local items={}
        local function add(id,action,keyLabel)
            items[#items+1]={id=id,label=action.label,keyLabel=keyLabel,enabled=action.enabled,
                run=function(event)
                    if active(token) then run(action,event) end
                end}
        end
        for i,action in ipairs(actions) do
            local key
            if action.hintBinding=='favorite' then
                if canInspect and hintFactory.favoriteKeyConflict and hintFactory.favoriteKeyConflict('C') then key=false
                elseif hintFactory.favoriteHintLabel then key=hintFactory.favoriteHintLabel()
                else key=hintFactory.favoriteLabel() end
            else
                key=action.hintKey and hintFactory.keyLabel(shortcutKey(action.hintKey))
                    or i==1 and (sides or spec.activate) and hintFactory.keyLabel(shortcutKey('E'))
                    or action.controlName or false
            end
            -- Favorite keeps its existing priority over a conflicting menu
            -- key. Alternate shortcuts are real input routes, not mouse-click
            -- placeholders: Enter for use, Backspace for drop/hide/close.
            add('action'..i,action,key)
        end
        if canInspect and row and row.item then
            add('inspect',{label=L('InspectItem'),run=inspect},hintFactory.keyLabel('C'))
        end
        if sides and commands[1] then
            add('offerAction1',commands[1],hintFactory.keyLabel('R'))
        end
        local closeKey=hintFactory.keyLabel(shortcutKey('Escape'))
        add('close',{label=L('Close'),run=spec.close},closeKey)
        local heightUsed=hints.update(v2(width,height),items) or 0
        -- Tiny GUI layers retain a minimum content area; ordinary viewports
        -- reserve the whole strip so resized/moved panels cannot cover it.
        hintStrip=math.max(0,math.min(heightUsed+(hintFactory.bottomMargin or 12)+8,height-48))
    end
    local function detailOptions()
        local token=generation
        return {step=detailStep,focus=function(over)
            if active(token) then
                overDetail=over
                if over then pointerRow,pointerSide=nil,nil end
            end
        end,scroll=function(value) if active(token) then scrollDetail(value) end end}
    end
    local function selectedItem(children,row,title,detail,x,y,w,h,titleH,titleSize,charge)
        local opts=detailOptions()
        opts.titleSize=titleSize
        detailSteps=itemCard.append(children,{title=title,icon=row.icon,effectIcons=row.effectIcons,poisoned=row.poisoned,charge=charge,detail=detail},x,y,w,h,titleH,opts)
        detailStep=math.min(detailStep,detailSteps)
    end
    local function render(row, detail, actions, status, index, commands, offer, charge)
        local token = generation
        local defaultW,defaultH=math.min(936,math.max(100,width-20)),math.min(614,math.max(130,height-20))
        if spec.columns or sides then defaultH=math.min(840,math.max(130,height-hintStrip-20)) end
        local maxW
        if spec.characterPreview or sides then
            defaultW=math.min(defaultW,math.max(300,math.floor(width*.65)))
            maxW=math.max(300,math.floor(width-math.min(width*.25,height*.42)))
        end
        if sides then
            local paneW=inventoryW or defaultW
            local pairW=math.min(2*paneW+exchangePanes.gap,width-20)
            local w,h=placement.size(v2(width,height),pairW,inventoryH or defaultH,2*300+exchangePanes.gap,220,nil,height-hintStrip)
            local rowToken=rowGeneration
            rememberSide()
            local layout,grips,nextPage=exchangePanes.build{
                name=spec.name,title=type(spec.title)=="function" and spec.title() or spec.title,status=status,empty=L('Empty'),closeCaption=L('Close'),close=spec.close,
                width=w,height=h,sides=sides,focus=tab,row=row,actions=actions,commands=commands,offer=offer,bottomHints=bottomHints,
                text=text,panel=panel,button=button,run=run,update=function() element:update() end,
                footer=function(x,y,fw,fh,stacked)
                    local stats=inventoryFooter(footer,x,y,fw,fh,stacked)
                    stats.template=style.flatPanelTemplate{fixed=true,alpha=.84}
                    return stats
                end,
                selectedItem=function(children,x,y,dw,dh,titleH,size)
                    selectedItem(children,row,row.name,detail,x,y,dw,dh,titleH,size,charge)
                end,
                current=function() return active(token) end,
                currentRow=function(i,first,j,id)
                    local side=sides[i]
                    return active() and rowToken==rowGeneration and first==side.offset and j<=first+page
                        and side.rows[j] and side.rows[j].id==id
                end,
                point=function(i) pointerSide,overDetail=i,false end,
                category=function(i,id)
                    for n,category in ipairs(sides[i].tabs) do if category.id==id then changeCategory(i,n);return end end
                end,
                hover=function(i,j,over,currentLayout)
                    if over then
                        local changed=tab~=i or selected~=sides[i].rows[j].id
                        focusSide(i)
                        selected,pointerRow,pointerSide,overDetail=rows[j].id,j-offset,i,false
                        if changed then rebuild(true,true) end
                    elseif currentLayout and tab==i and pointerRow==j-offset then pointerRow=nil end
                end,
                activate=function(i,j,event)
                    focusSide(i)
                    local target=rows[j]
                    selected,pointerRow,pointerSide=target.id,j-offset,i
                    local choices=spec.actions(target,sides[i].id)
                    if choices and choices[1] and choices[1].enabled~=false then run(choices[1],event)
                    else rebuild(true,true) end
                end,
                sort=function(i,id)
                    focusSide(i)
                    pointerRow,pointerSide=nil,nil
                    local side=sides[i]
                    side.sort.descending=side.sort.id==id and not side.sort.descending
                    side.sort.id=id
                    rows=catalog.sorted(side.rows,id,side.sort.descending)
                    side.rows=rows
                    local idx=selectedIndex()
                    if idx then choose(idx) else rebuild(true) end
                end,
                columnPage=function(i,n) sides[i].sort.page=n;pointerRow=nil;rebuild(true) end,
                scroll=scrollSide,
            }
            page,offset=nextPage,sides[tab].offset
            return placement.attach(layout,grips[1],v2(width,height),{secondTitle=grips[2],bottomInset=hintStrip,resize=function() rebuild(true) end})
        end
        local panelW,panelH = placement.size(v2(width,height),defaultW,defaultH,math.min(defaultW,300),math.min(defaultH,220),maxW,height-hintStrip)
        local tableMode=spec.columns~=nil
        local scale=tableMode and math.min(1,panelW/300,panelH/220) or 1
        local w,h=panelW/scale,panelH/scale
        local compact = w<460 or h<320
        local pad, spacing = compact and 7 or 14, compact and 6 or 12
        local tabY = compact and ((status~='' or tableMode) and 45 or 29) or 45
        local tabH = compact and 26 or 35
        local top = tabY+tabH+(compact and 4 or 8)
        local actionHeight = compact and 26 or 38
        local actionRows = bottomHints and 0 or math.ceil(#actions/2)
        local stackedStats=w<560
        local statsH=footer and (stackedStats and 33 or 24) or 0
        -- On small screens put actions below both columns. Long translated
        -- labels gain width and the detail viewport cannot cover an action.
        local footerH = compact and actionRows>0 and actionRows*actionHeight+4 or 0
        local listW = math.floor((w-2*pad-spacing)*.47)
        local rightW = w-2*pad-spacing-listW
        local rightX, bodyH = pad+listW+spacing,math.max(1,h-top-pad-footerH)
        local detailX,detailTop,detailPanelW,detailPanelH=rightX,top,rightW,bodyH
        local rowH,headH=38,0
        local iconSize,rowFont=24,compact and 12 or 15
        local actionColumn
        if tableMode then
            rowH,headH=compact and 23 or 30,compact and 21 or 28
            -- Sub-minimum single panels are scaled as a whole. Retain their
            -- dense rows so actions and totals still have usable hit targets.
            if spec.inventoryRows and scale>=1 then rowH,iconSize,rowFont=catalog.inventoryMetrics(compact) end
            listW=w-2*pad
            local available=h-top-pad-statsH
            actionColumn=not bottomHints and #actions>0 and math.min(220,math.floor(listW*.40)) or 0
            detailPanelH=catalog.detailHeight(available,headH+3*rowH+spacing,compact,
                (bottomHints and 0 or #actions)*(compact and 24 or 32)+4)
            bodyH=math.max(1,available-detailPanelH-spacing)
            detailX,detailTop,detailPanelW=pad,top+bodyH+spacing,listW
            rightW=listW-actionColumn
        end
        local nextPage = math.max(1,math.floor((bodyH-headH)/rowH))
        if nextPage<page and index and index>offset and index<=offset+page then
            offset = math.max(offset,index-nextPage)
        end
        page = nextPage
        offset = math.max(0,math.min(offset,#rows-page))
        local body = {}
        if compact then
            body[1]=text(spec.name..'.title',spec.title,pad,2,w-2*pad-(bottomHints and 0 or 76),25,19)
            if not bottomHints then button(body,'close',L('Close'),w-pad-72,2,72,25,spec.close) end
            if status~='' then body[#body+1]=text(spec.name..'.status',status,pad,27,w-2*pad,17,13) end
        else
            body[1]=text(spec.name..'.title',spec.title,pad,6,w*.5,36,23)
            if status~='' then body[#body+1]=text(spec.name..'.status',status,w*.51,8,w*.33,32,14,nil,true) end
            if not bottomHints then button(body,'close',L('Close'),w-94,8,80,32,spec.close) end
        end
        local category
        if tableMode then
            -- The idle label identifies the current icon for keyboard users.
            local x=compact and pad or w*.32
            local y=compact and 27 or 4
            category=text('categoryLabel',spec.tabs[tab].label,x,y,
                compact and w*.42 or w*.21,compact and 16 or 34,compact and 12 or 15,picker.accentColor)
            if not compact then body[1].props.size=v2(x-pad,36) end
            if compact and status~='' then
                local statusLabel=body[#body]
                statusLabel.props.position=v2(w*.45,27)
                statusLabel.props.size=v2(w*.55-pad,17)
                statusLabel.props.textAlignH=ui.ALIGNMENT.End
            end
            body[#body+1]=category
        end
        local hoveredTab
        local tabs = picker.sectionTabs{name=spec.name..'.tabs',tabs=spec.tabs,active=spec.tabs[tab].id,available=availableTabs,
            width=w-2*pad,height=tabH,icons=tableMode,showAll=tableMode,gap=tableMode and 2 or nil,
            onHover=tableMode and function(id,over)
                if not active(token) or (not over and hoveredTab~=id) then return end
                local hover=over and id or nil
                if hoveredTab==hover then return end
                hoveredTab=hover
                if over then pointerRow=nil end
                local label=spec.tabs[tab].label
                for _,t in ipairs(spec.tabs) do if t.id==hover then label=t.label;break end end
                category.props.text=label
                element:update()
            end or nil,onSelect=function(id)
                if active(token) then
                    for i, t in ipairs(spec.tabs) do if t.id==id then changeTab(i); return end end
                end
            end}
        tabs.props.position=v2(pad,tabY)
        body[#body+1]=tabs
        local entries = {}
        local scrollW = #rows>page and 22 or 0
        if tableMode then
            local sort=sorting()
            local rowToken,first=rowGeneration,offset
            -- Hover repaints the description and actions. A click already queued
            -- on that row remains valid until the list or its viewport changes.
            local function current(i,id)
                return active() and rowToken==rowGeneration and first==offset and i<=offset+page
                    and rows[i] and rows[i].id==id
            end
            entries=catalog.entries{columns=spec.columns(spec.tabs[tab].id),sort=sort,width=listW-scrollW,
                headerHeight=headH,rowHeight=rowH,iconSize=iconSize,fontSize=rowFont,text=text,rows=rows,
                offset=offset,pageSize=page,selected=selected,
                onHover=function(i,id,over)
                    if not current(i,id) then return end
                    if over then
                        pointerRow,overDetail=i-offset,false
                        if selected~=id then selected=id; rebuild(true,true) end
                    elseif generation==token and pointerRow==i-offset then pointerRow=nil end
                end,
                onActivate=function(i,id)
                    if not current(i,id) then return end
                    pointerRow=i-offset
                    if view.isFavoriteClick and view.isFavoriteClick() then actOn(rows[i],spec.toggleFavorite)
                    else actOn(rows[i],spec.activate) end
                end,
                onSort=function(id)
                    if not active(token) then return end
                    sort.descending=sort.id==id and not sort.descending
                    sort.id=id
                    rows=catalog.sorted(rows,sort.id,sort.descending)
                    local idx=selectedIndex()
                    if idx then choose(idx) else rebuild(true) end
                end,
                onPage=function(p) if active(token) then sort.page=p;rebuild(true) end end}
        else
            for i=offset+1,math.min(#rows,offset+page) do
                local item = rows[i]
                local labels = {}
                if item.equipped then labels[#labels+1]=L('Active') end
                if item.marked then labels[#labels+1]=L('Marked') end
                local name = item.name
                if item.count and item.count>1 then name=name..' × '..item.count end
                local entry = picker.itemRow{title=name, icon=item.icon, detail=table.concat(labels,', '),
                    width=listW-scrollW,height=38,iconSize=28,selected=selected==item.id,
                    onClick=function() if active(token) then choose(i) end end}
                entry.props.position=v2(0,(i-offset-1)*38)
                entries[#entries+1]=entry
            end
        end
        if scrollW>0 then
            local bar=picker.verticalScrollbar{height=math.max(1,bodyH-headH),totalRows=#rows,visibleRows=page,offset=offset,
                onOffsetChanged=function(value) if active(token) then pointerRow=nil; scroll(value) end end}
            bar.props.position=v2(listW-scrollW,headH)
            entries[#entries+1]=bar
        end
        if #rows==0 then
            local emptyY=tableMode and headH+2 or 8
            entries[#entries+1]=text('empty',L('Empty'),8,emptyY,listW-16,math.max(1,math.min(54,bodyH-emptyY)),15,nil,true)
        end
        body[#body+1]=panel('list',pad,top,listW,bodyH,entries)
        local detailY=compact and 31 or 50
        local detailH=compact and math.max(1,bodyH-detailY-4) or math.max(16,bodyH-58-actionHeight*actionRows)
        if tableMode then
            detailY=compact and 23 or 32
            detailH=math.max(1,detailPanelH-detailY-4)
        end
        local children={}
        if row then
            local title=row.name
            if tableMode and row.marked then title=title..' · '..L('Marked') end
            if tableMode or spec.characterPreview then
                selectedItem(children,row,title,detail,10,4,rightW-20,detailH+detailY-4,detailY-4,compact and 14 or 18,charge)
            else
                children[#children+1]=text('selection',title,10,4,rightW-20,detailY-6,compact and 14 or 18,picker.selectedTextColor)
                local doc,steps=itemCard.document(detail,10,detailY,rightW-20,detailH,detailOptions())
                detailSteps=steps;detailStep=math.min(detailStep,steps)
                children[#children+1]=doc
            end
        end
        local actionX=compact and pad or 4
        local actionW=compact and w-2*pad or rightW-8
        local actionY=compact and h-pad-actionRows*actionHeight or bodyH-actionRows*actionHeight
        if not bottomHints and tableMode then
            local buttonHeight=math.min(36,math.floor((detailPanelH-4)/math.max(1,#actions)))
            for i,action in ipairs(actions) do
                button(children,'action'..i,action.label,rightW,2+(i-1)*buttonHeight,actionColumn-4,
                    buttonHeight,function(event) run(action,event) end,action.enabled)
            end
        elseif not bottomHints then
            for i, action in ipairs(actions) do
                local col=(i-1)%2
                local cols=(i==#actions and col==0) and 1 or 2
                button(compact and body or children,'action'..i,action.label,actionX+col*actionW/2,
                    actionY+math.floor((i-1)/2)*actionHeight,actionW/cols,
                    actionHeight,function(event) run(action,event) end,action.enabled)
            end
        end
        body[#body+1]=panel('description',detailX,detailTop,detailPanelW,detailPanelH,children)
        if footer then
            -- The resize grip keeps its native logical size even when the
            -- rest of a very small table is scaled to fit.
            local gripSpace=math.min(20/scale,w*.2)
            body[#body+1]=inventoryFooter(footer,pad,h-statsH-2,w-pad-gripSpace,statsH,stackedStats)
        end
        if scale<1 then
            for _,node in ipairs(body) do windowPlacement.fitSmallLayout(node,scale) end
        end
        local root={name=spec.name,type=ui.TYPE.Widget,layer='Windows',template=style.flatPanelTemplate{fixed=true},
            props={size=v2(panelW,panelH)},content=ui.content(body),
            events=view.previewEvents and view.previewEvents(function() return active(token) end) or nil}
        return placement.attach(root,body[1],v2(width,height),{defaultX=spec.characterPreview and 1 or nil,bottomInset=hintStrip,
            resize=function() pointerRow=nil; rebuild(true) end})
    end
    rebuild=function(force,hoverOnly)
        local screen=windowPlacement.viewport()
        if width~=screen.x or height~=screen.y then pointerRow=nil end
        width,height=screen.x,screen.y
        local idx=selectedIndex()
        if not idx then idx=rows[1] and 1; selected=idx and rows[idx].id or nil end
        local row=idx and rows[idx]
        local selectionKey=sides and (tab..'/'..tostring(selected)) or selected
        if detailSelection~=selectionKey then detailStep,detailSelection,overDetail=0,selectionKey,false end
        local detail=row and row.detail
        if type(detail)=='function' then detail=detail(row) end
        local charge=row and row.charge
        if type(charge)=='function' then charge=charge(row) end
        detail=detail or ''
        if row and row.bookRead then detail=L('BookRead')..'\n'..detail end
        if row and row.theftRisk then detail=L('TheftRisk')..'\n'..detail
        elseif row and (row.stolenCount or 0)>0 then
            detail=L('StolenInStack',{count=row.stolenCount,total=row.count or row.item.count})..'\n'..detail
        end
        local actions=spec.actions(row,sides and sides[tab].id) or {}
        local status=spec.status and spec.status() or ''
        local commands=spec.offerActions and spec.offerActions() or {}
        local offer=spec.offerStatus and spec.offerStatus() or ''
        local parts={width,height,tab,selected or '',offset,detail,status,offer}
        if hints then
            parts[#parts+1]='favoriteHint:'..hintFactory.favoriteLabel()
            if not sides and hintFactory.favoriteKeyConflict then
                for _,key in ipairs({'C','E','R','H','Escape'}) do
                    parts[#parts+1]=key..':'..tostring(hintFactory.favoriteKeyConflict(key))
                end
            end
        end
        if charge then
            parts[#parts+1]=table.concat({charge.current,charge.maximum,charge.cost or '',charge.text or ''},'\t')
        end
        for _,stat in ipairs(footer or {}) do
            parts[#parts+1]=stat.id..'\t'..stat.label..'\t'..stat.value
        end
        local columns=spec.columns and spec.columns(spec.tabs[tab].id)
        if sides then
            for _,side in ipairs(sides) do
                parts[#parts+1]=side.label..'/'..side.category
                for _,section in ipairs(side.tabs) do
                    if side.available[section.id] then parts[#parts+1]=section.id end
                end
                for _,entry in ipairs(side.rows) do
                    parts[#parts+1]=table.concat({entry.id,catalog.signature(entry,side.columns),entry.icon or '',
                        entry.offerCount or 0,entry.equipped and 'E' or '',entry.marked and 'F' or '',
                        entry.disabled and '-' or '+'},'\t')
                end
            end
        else
            if availableTabs then
                for _,section in ipairs(spec.tabs) do
                    if availableTabs[section.id] then parts[#parts+1]=section.id end
                end
            end
            for _, entry in ipairs(rows) do
                if columns then parts[#parts+1]=catalog.signature(entry,columns) end
                parts[#parts+1]=table.concat({entry.id,entry.name,entry.count or 0,entry.icon or '',
                    entry.marked and 'Y' or '',entry.equipped and 'Y' or ''},'\t')
            end
        end
        for _, action in ipairs(actions) do parts[#parts+1]=(action.enabled==false and '-' or '+')..action.label end
        for _,command in ipairs(commands) do parts[#parts+1]=(command.enabled==false and '-' or '+')..command.label end
        local snapshot=table.concat(parts,'\n')
        if not force and signature==snapshot then return end
        signature=snapshot
        generation=generation+1
        if not hoverOnly then rowGeneration=rowGeneration+1 end
        updateHints(row,actions,commands)
        local layout=render(row,detail,actions,status,idx,commands,offer,charge)
        if element then element.layout=layout; element:update() else element=ui.create(layout) end
    end
    function view.show()
        if sides then inventoryW,inventoryH=windowPlacement.savedSize('RequiemInventory') end
        selected,offset,pointerRow=nil,0,nil
        -- Personal windows can retain their category in this view instance.
        -- No storage/save data: fresh instances still start at the first tab.
        if not spec.rememberTab or sides then tab=1 end
        if sides then
            for i,side in ipairs(sides) do
                side.rows,side.selected,side.offset,side.category,side.latestOffer={},nil,0,1,0
                if side.id==spec.initialPane then tab=i end
            end
            pointerSide=nil
            held={}
            rememberPressed()
        end
        nextRefresh=core.getRealTime()+.5
        loadRows()
        rebuild(true)
    end
    function view.hide()
        leaveInspection()
        quantity.close()
        held={}
        placement.finish()
        if element then element:destroy(); element=nil end
        if hints then hints.destroy() end
        generation=generation+1
        rows,signature,overDetail,detailStep,detailSelection={},nil,false,0,nil
        if sides then
            for _,side in ipairs(sides) do side.rows,side.selected={},nil end
            pointerSide=nil
        end
    end
    function view.confirm(options,onConfirm,onCancel)
        if not active() then return false end
        local token=generation
        local opened=quantity.confirm(options,function()
            if active(token) then onConfirm()
            elseif onCancel then onCancel() end
            if active() then view.refresh() end
        end,function()
            if onCancel then onCancel() end
            if active() then view.refresh() end
        end)
        if hints then hints.visible(not quantity.isOpen()) end
        return opened
    end
    function view.refresh()
        if not element or inspecting or quantity.isOpen() then return end
        loadRows()
        rebuild(false)
    end
    function view.onFrame()
        if not element then return end
        if inspecting then
            if not activeCheck() or not I.RequiemInventoryWindow.updateInspection(spec.name) then
                returnToList()
                return
            end
            if sides then pollKeys({'C'},held,view.onKeyPress,view.isOpen) end
            for code in pairs(held) do if not input.isKeyPressed(code) then held[code]=nil end end
            return
        end
        if hints then hints.visible(active()) end
        if quantity.isOpen() then
            if not activeCheck() then quantity.close();return end
            quantity.onFrame()
            rememberPressed()
            return
        end
        if sides and active() then
            pollKeys(menuKeys,held,view.onKeyPress,view.isOpen)
        end
        for code in pairs(held) do if not input.isKeyPressed(code) then held[code]=nil end end
        -- Deferred equipment and spell updates must repaint even in a paused UI.
        local now=core.getRealTime()
        if now>=nextRefresh then nextRefresh=now+.5; view.refresh() end
    end
    scrollDetail=function(step)
        step=math.max(0,math.min(detailSteps,step))
        if detailStep==step then return end
        local hovered=overDetail
        detailStep=step
        rebuild(true)
        overDetail=hovered
    end
    function view.onFavoriteShortcut()
        if not active() or not spec.toggleFavorite then return false end
        local row=rows[selectedIndex()]
        if not row or spec.toggleFavorite(row)==false then return false end
        if active() then view.refresh() end
        return true
    end
    function view.onMouseWheel(delta)
        if quantity.isOpen() then quantity.onMouseWheel(delta);return end
        if not active() then return end
        if overDetail then scrollDetail(picker.wheelOffset(detailStep,detailSteps,delta))
        elseif sides then
            local i=pointerSide or tab
            local side=sides[i]
            scrollSide(i,picker.wheelOffset(side.offset,math.max(0,#side.rows-page),delta))
        else scroll(picker.wheelOffset(offset,math.max(0,#rows-page),delta)) end
    end
    function view.onKeyPress(event)
        if inspecting then
            if event and event.code==input.KEY.C and not held[event.code] and activeCheck() then
                held[event.code]=true
                returnToList()
            end
            return
        end
        if quantity.isOpen() then
            if event and event.code then held[event.code]=true end
            quantity.onKeyPress(event)
            return
        end
        if not active() or not event or not event.code then return end
        if held[event.code] then return end
        local k=input.KEY
        if canInspect and event.code==k.C and not (event.withAlt or event.withCtrl or event.withSuper or event.withShift) then
            held[event.code]=true
            inspect()
            return
        end
        if sides then
            local enter=event.code==k.Enter or event.code==k.NP_Enter
            if event.code==k.W or event.code==k.A or event.code==k.S or event.code==k.D or event.code==k.E
                or event.code==k.R or enter then held[event.code]=true end
            if (enter or event.code==k.E) and not (event.withAlt or event.withSuper) then
                local choices=spec.actions(rows[selectedIndex()],sides[tab].id) or {}
                if choices[1] and choices[1].quantity then run(choices[1],event);return end
            end
            if event.code==k.R and not (event.withCtrl or event.withAlt or event.withShift or event.withSuper) then
                if spec.offerActions then run((spec.offerActions() or {})[1]) end
                return
            end
            if event.withShift and not (event.withAlt or event.withCtrl or event.withSuper)
                and (event.code==k.LeftArrow or event.code==k.RightArrow) then
                horizontal(event.code==k.LeftArrow and -1 or 1)
                return
            end
        end
        if spec.dropAction and event.code==k[shortcutKey('R')] and not (event.withAlt or event.withSuper) then
            local row=rows[selectedIndex()]
            if row then run(spec.dropAction(row),event,spec.dropAction) end
            return
        end
        if event.withCtrl or event.withShift or event.withAlt or event.withSuper then return end
        if event.code==k[shortcutKey('Escape')] then spec.close();return end
        if hints then
            for _,action in ipairs(spec.actions(rows[selectedIndex()],sides and sides[tab].id) or {}) do
                if action.hintKey and action.hintKey~='E' and action.hintKey~='R'
                    and event.code==k[shortcutKey(action.hintKey)] then
                    held[event.code]=true
                    run(action,event)
                    return
                end
            end
        end
        if sides and not overDetail and (event.code==k.Home or event.code==k.End) then
            choose(event.code==k.Home and 1 or #rows)
            return
        end
        if event.code==k.PageDown then scrollDetail(detailStep+1);return end
        if event.code==k.PageUp then scrollDetail(detailStep-1);return end
        if event.code==k.Home then scrollDetail(0);return end
        if event.code==k.End then scrollDetail(detailSteps);return end
        if event.code==k.A or event.code==k.LeftArrow then horizontal(-1);return end
        if event.code==k.D or event.code==k.RightArrow then horizontal(1);return end
        local index=selectedIndex()
        local direction=picker.navigationDirection(event)
        if index and direction then choose(math.max(1,math.min(#rows,index+direction)))
        elseif spec.drop and event.code==k[shortcutKey('R')] then
            actOn(index and rows[index],spec.drop)
        elseif spec.activate and (event.code==k[shortcutKey('E')] or picker.isSelectionConfirmKey(event)) then
            actOn(index and rows[index],spec.activate)
        elseif picker.isSelectionConfirmKey(event) or (sides and event.code==k.E) then
            local actions=spec.actions(index and rows[index],sides and sides[tab].id) or {}
            run(actions[1],event)
        end
    end
    return view
end
return M
