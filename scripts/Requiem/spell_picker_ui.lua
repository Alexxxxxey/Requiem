-- Shared spell list, school navigation and read-only preview.
local async=require('openmw.async')
local core=require('openmw.core')
local I=require('openmw.interfaces')
local ui=require('openmw.ui')
local util=require('openmw.util')
local picker=require('scripts.Requiem.item_picker_ui')
local style=require('scripts.Requiem.ui_style')
local itemCard=require('scripts.Requiem.item_detail_card')
local description=require('scripts.Requiem.spell_buying_description')
local L=core.l10n('Requiem')
local M={}
M.rowHeight=40

local function text(value,x,y,w,h,size,header,center)
    return {type=ui.TYPE.Text,template=header and I.MWUI.templates.textHeader or I.MWUI.templates.textNormal,
        props={text=tostring(value or ''),position=util.vector2(x,y),size=util.vector2(w,h),
            autoSize=false,textSize=size or 16,multiline=true,wordWrap=true,
            textAlignH=center and ui.ALIGNMENT.Center or ui.ALIGNMENT.Start,
            textAlignV=ui.ALIGNMENT.Center,propagateEvents=true}}
end

local function paragraph(value,x,y,w,h)
    return {type=ui.TYPE.TextEdit,template=I.MWUI.templates.textParagraph,
        props={text=tostring(value or ''),position=util.vector2(x,y),size=util.vector2(w,h),
            autoSize=false,textSize=16,readOnly=true,multiline=true,wordWrap=true,
            textAlignH=ui.ALIGNMENT.Start,textAlignV=ui.ALIGNMENT.Start,propagateEvents=true}}
end

local function pane(name,x,y,w,h,children,onMove)
    return {type=ui.TYPE.Widget,name=name,
        template=style.flatPanelTemplate{alpha=picker.selectionAreaAlpha(),fixed=true},
        props={position=util.vector2(x,y),size=util.vector2(w,h)},
        events={mouseMove=onMove},content=ui.content(children)}
end

M.text=text

-- The caller owns the selection, purchase/chargen action and the surrounding window.
function M.build(opts)
    local prefix=opts.prefix
    local offers=opts.offers
    local width,height=opts.width,opts.height
    local bodyY=40
    local bodyHeight=height-bodyY
    local listWidth=math.floor((width-16)*.43)
    local visibleRows=math.max(1,math.floor(bodyHeight/M.rowHeight))
    local selectedId=opts.selectedId
    local function activate(fn,...)
        if not opts.locked and type(fn)=='function' then return fn(...)end
    end
    local function focus(value)
        if type(opts.onListFocus)=='function' then opts.onListFocus(value)end
    end
    local function spellTitle(entry,w,h)
        local size=28
        local icon=picker.texture(description.iconPath(entry.icon,entry.meta.school))
        local terms=opts.rowTerms and opts.rowTerms(entry)
        local termsWidth=terms and math.min(118,math.floor(w*.31)) or 0
        local label=text(entry.name or entry.id,size+10,0,w-size-10-termsWidth,h,16)
        if entry.id==selectedId then label.props.textColor=picker.selectedTextColor
        elseif entry.known then label.props.textColor=picker.disabledTextColor end
        local children={
            {type=ui.TYPE.Image,props={position=util.vector2(2,math.floor((h-size)/2)),
                size=util.vector2(size,size),resource=icon,propagateEvents=true}},
            label,
        }
        if terms then
            local note=text(terms,w-termsWidth,0,termsWidth,h,14)
            note.props.textAlignH=ui.ALIGNMENT.End
            note.props.textColor=label.props.textColor
            children[#children+1]=note
        end
        return {type=ui.TYPE.Widget,props={size=util.vector2(w,h),propagateEvents=true},content=ui.content(children)}
    end
    local content={}
    if #opts.tabs>0 then
        content[#content+1]=picker.sectionTabs{name=prefix..'Tabs.1',
            width=width,height=34,gap=6,tabs=opts.tabs,active=opts.activeSchool,
            enabled=not opts.locked,onSelect=function(id)activate(opts.onSchool,id)end}
    end
    local maximum=math.max(0,#offers-visibleRows)
    local offset=math.max(0,math.min(maximum,math.floor(tonumber(opts.offset)or 0)))
    local rowWidth=listWidth-(maximum>0 and 26 or 4)
    local rows,selected={},nil
    for _,entry in ipairs(offers)do if entry.id==selectedId then selected=entry;break end end
    for index=offset+1,math.min(#offers,offset+visibleRows)do
        local entry=offers[index]
        local caption=spellTitle(entry,rowWidth-10,M.rowHeight-4)
        local row=picker.selectionSlot(caption,rowWidth,M.rowHeight,entry.id==selectedId,
            function()activate(opts.onSelect,entry.id,index)end,6,2)
        row.name=prefix..'Choice.'..entry.id
        row.props.position=util.vector2(0,(index-offset-1)*M.rowHeight)
        row.events.mouseMove=async:callback(function()focus(true);return true end)
        rows[#rows+1]=row
    end
    if maximum>0 then
        local scrollbar=picker.verticalScrollbar{height=bodyHeight,totalRows=#offers,
            visibleRows=visibleRows,offset=offset,
            onOffsetChanged=function(value)activate(opts.onOffset,value)end,
            onPointerFocus=focus}
        scrollbar.props.position=util.vector2(listWidth-22,0)
        rows[#rows+1]=scrollbar
    end
    if #offers==0 then
        rows[#rows+1]=paragraph(opts.emptyText,10,8,listWidth-42,bodyHeight-16)
    end
    content[#content+1]=pane(prefix..'List',0,bodyY,listWidth,bodyHeight,rows,
        async:callback(function()focus(true);return true end))

    local rightX=listWidth+16
    local rightWidth=width-rightX
    local detailWidth=rightWidth-24
    local previewFocus=async:callback(function()focus(false);return true end)
    local preview={}
    if selected then
        itemCard.append(preview,{
            title=selected.name or selected.id,icon=description.iconPath(selected.icon,selected.meta.school),
            detail=description.text(selected,I.RequiemMagicWindow or I.MagicWindow,L),
        },12,8,detailWidth,bodyHeight-16,28,{
            titleName=prefix..'Name',nativeDocument=prefix..'Description',onBodyMove=previewFocus,
        })
    else
        local hint=text(L('SpellBuyingSelect'),12,4,detailWidth,40,16)
        hint.name=prefix..'Name'
        preview[1]=hint
    end
    content[#content+1]=pane(prefix..'Preview',rightX,bodyY,rightWidth,bodyHeight,preview,previewFocus)

    return {type=ui.TYPE.Widget,props={size=util.vector2(width,height)},content=ui.content(content)},
        visibleRows,offset
end

return M
