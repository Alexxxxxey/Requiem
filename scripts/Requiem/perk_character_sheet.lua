-- Read-only character sheet inside the perk window's existing Interface lease.
local async = require('openmw.async')
local core = require('openmw.core')
local I = require('openmw.interfaces')
local ui = require('openmw.ui')
local vfs = require('openmw.vfs')
local util = require('openmw.util')
local itemPicker = require('scripts.Requiem.item_picker_ui')
local uiStyle = require('scripts.Requiem.ui_style')
local textLayout = require('scripts.Requiem.perk_text_layout')
local birthsigns = require('scripts.Requiem.birthsign_catalog')
local tooltipStyle = (require('scripts.Requiem.balance_config').uiPresentation or {}).chargen or {}
local L = core.l10n('Requiem')
local v2 = util.vector2
local gold = util.color.rgb(.87,.74,.49)
local ivory = util.color.rgb(.88,.91,.97)
local VISIBLE_ROWS=18
local M = {}

function M.new(options)
    local opened, tab, document, documentKey, documentScale = false, 'attributes', nil, nil, nil
    local generation, data = 0, nil
    local documentRevision, viewport, documentOrigin = 0, nil, nil
    local hovered, pendingLeave, tooltipRevision = nil, false, 0
    local rowOffset,documentShape,tooltipFocused=0,nil,false
    local setRowOffset
    local sheet = {}
    local function hasRows()return tab=='statistics'or tab=='attributes'end
    local function rows()return data and data[tab]or{}end
    local function change(fn)
        local ok,err=pcall(fn)
        if not ok then sheet.close(false);options.failed(err) end
    end
    local function clearTooltip()
        if hovered then itemPicker.hideTooltip() end
        hovered=nil;pendingLeave=false;tooltipFocused=false;tooltipRevision=tooltipRevision+1
    end
    local function destroyDocument()
        clearTooltip();documentRevision=documentRevision+1
        if document then document:destroy();document=nil end
        documentKey=nil;documentScale=nil;documentShape=nil
    end
    local function caption()
        local sections={}
        for _,section in ipairs(data and data[tab] or {}) do
            sections[#sections+1]={text=section.title,color=gold,after=hasRows() and ': ' or '\n'}
            sections[#sections+1]={text=section.text,color=ivory,after=hasRows() and '\n' or nil}
        end
        return sections
    end
    local function rowText(row)
        return textLayout.caption({{text=row.title,color=gold,after=': '},{text=row.text,color=ivory}},ivory)
    end
    local function showRowTooltip(row,index,position,token)
        if not row.hasTooltip then clearTooltip();return end
        local api=I.RequiemCharacterStats
        local page=tab
        local ok,description=pcall(function()
            if page=='attributes'then return row.description end
            return api and api.getTooltip and api.getTooltip(row.id)
        end)
        if not ok or not description then clearTooltip();return end
        local scale=documentScale or 1
        local signature=tostring(row.text)..'\0'..description
        if not hovered or hovered.token~=token or hovered.signature~=signature then tooltipRevision=tooltipRevision+1 end
        local revision=tooltipRevision
        hovered={index=index,token=token,position=position,signature=signature};pendingLeave=false
        local function active()return opened and tab==page and hovered and hovered.token==token
            and tooltipRevision==revision and options.allowed()end
        itemPicker.showTooltip('perks.'..page..'.'..tostring(row.id)..'.'..documentRevision,position,{
            title=row.title,description=tostring(row.text)..'\n\n'..description,
            layer='Windows',viewport=viewport,scrollDescription=true,
            width=(tonumber(tooltipStyle.descriptionTooltipWidth) or 500)*scale,
            descriptionHeight=(tonumber(tooltipStyle.descriptionTooltipHeight) or 280)*scale,
            titleTextSize=(tonumber(tooltipStyle.descriptionTooltipTitleSize) or 18)*scale,
            descriptionTextSize=(tonumber(tooltipStyle.descriptionTooltipTextSize) or 16)*scale,
            events={
                focusGain=async:callback(function()if active()then tooltipFocused=true;pendingLeave=false end;return false end),
                mouseMove=async:callback(function()if active()then tooltipFocused=true;pendingLeave=false end;return false end),
                focusLoss=async:callback(function()if active()then tooltipFocused=false;pendingLeave=true end;return false end),
            },
        })
    end
    local function createRowsDocument(scale)
        local entries=rows()
        local children={}
        local visible=math.min(VISIBLE_ROWS,#entries)
        local height=532*scale/VISIBLE_ROWS
        local width=(#entries>VISIBLE_ROWS and 860 or 888)*scale
        local revision=documentRevision
        local page=tab
        local function active()return opened and tab==page and revision==documentRevision and options.allowed()end
        for slot=1,visible do
            local index=rowOffset+slot
            local row=entries[index]
            local token={}
            -- Single-value rows are display labels, not focusable edit boxes.
            -- Both label and surrounding row receive hover directly.
            local value=textLayout.paragraph{text='',
                width=width,height=height,textSize=18*scale,color=ivory}
            value.props.text=rowText(row)
            local node={name='perkCharacterStat.'..tostring(row.id or index),type=ui.TYPE.Container,
                template=uiStyle.flatPanelTemplate{alpha=0,padding=0},
                props={position=v2(0,(slot-1)*height),size=v2(width,height),autoSize=false,propagateEvents=false},
                content=ui.content({value})}
            node.events={
                focusGain=async:callback(function()
                    if active()then
                        tooltipFocused=false
                        if hovered and hovered.token==token then pendingLeave=false
                        else
                            local current=rows()[index]
                            if current then showRowTooltip(current,index,
                                v2(documentOrigin.x+24*scale,documentOrigin.y+(slot-.5)*height),token)end
                        end
                    end
                    return false
                end),
                mouseMove=async:callback(function(event)
                    if active()then
                        tooltipFocused=false
                        local current=rows()[index]
                        if current then showRowTooltip(current,index,event and event.position,token)end
                    end
                    return false
                end),
                focusLoss=async:callback(function()
                    if hovered and hovered.token==token then pendingLeave=true end
                    return false
                end),
            }
            value.events=node.events
            children[#children+1]=node
        end
        if #entries>VISIBLE_ROWS then
            local scrollbar=itemPicker.verticalScrollbar{width=22,height=532,
                totalRows=#entries,visibleRows=VISIBLE_ROWS,offset=rowOffset,
                onPointerFocus=function(focused)if active()and focused then clearTooltip()end end,
                onOffsetChanged=function(value)if active()then setRowOffset(value)end end}
            -- Build the shared scrollbar at design size, including its arrows,
            -- then scale all parts with the Character window.
            local function scalePart(node)
                local props=node.props or{}
                if props.position then props.position=v2(props.position.x*scale,props.position.y*scale)end
                if props.size then props.size=v2(props.size.x*scale,props.size.y*scale)end
                if props.textSize then props.textSize=props.textSize*scale end
                for _,child in ipairs(node.content or{})do scalePart(child)end
            end
            scalePart(scrollbar)
            scrollbar.name='perkCharacterStatisticsScrollbar'
            scrollbar.props.position=v2(866*scale,0)
            children[#children+1]=scrollbar
        end
        return {type=ui.TYPE.Widget,name='perkCharacterDocument',
            props={position=v2(36*scale,130*scale),size=v2(888*scale,532*scale),propagateEvents=false},
            content=ui.content(children)}
    end
    local function syncBirthsignDocument(scale)
        local sign=data and data.birthsign or {}
        local path=birthsigns.artworkPath(sign.texture,vfs.fileExists)
        local key=table.concat({sign.id or '',sign.name or '',sign.description or '',path or ''},'\0')
        if document and documentScale==scale and documentKey==key then return end
        local width,height=888*scale,532*scale
        local artwork=path and itemPicker.texture(path)
        local artworkSize=math.min(tonumber(tooltipStyle.birthsignArtworkSize) or 208,888,math.floor(532*.45))*scale
        local descriptionTop=artwork and 48*scale+artworkSize or 42*scale
        local heading=textLayout.paragraph{name='perkCharacterBirthsignName',text=sign.name or '—',
            width=width,height=34*scale,textSize=22*scale,color=gold,center=true}
        local description=textLayout.document({{text=sign.description or L('StatsUnavailable')}},
            {name='perkCharacterBirthsignDescription',y=descriptionTop,width=width,
                height=height-descriptionTop,textSize=16*scale,color=ivory})
        local children={heading,description}
        if artwork then
            children[#children+1]={type=ui.TYPE.Image,name='perkCharacterBirthsignArtwork',
                props={position=v2((width-artworkSize)/2,40*scale),size=v2(artworkSize,artworkSize),
                    resource=artwork,propagateEvents=true}}
        end
        local layout={type=ui.TYPE.Widget,name='perkCharacterDocument',
            props={position=v2(36*scale,130*scale),size=v2(width,height),propagateEvents=false},
            content=ui.content(children)}
        if document and documentScale==scale then
            document.layout=layout;document:update()
        else
            destroyDocument()
            document=ui.create(layout,{noWarnUnused=true})
        end
        documentScale=scale;documentKey=key
    end
    local function syncDocument(scale)
        if tab=='birthsign' then syncBirthsignDocument(scale);return end
        local sections=caption()
        local text=textLayout.caption(sections,ivory)
        local shape
        if hasRows()then
            local ids={}
            for index,row in ipairs(rows())do ids[index]=tostring(row.id or index)end
            shape=tab..'\0'..table.concat(ids,'\0')
            rowOffset=math.max(0,math.min(rowOffset,#ids-VISIBLE_ROWS))
        end
        if not document or documentScale~=scale or documentShape~=shape then
            destroyDocument()
            local layout=hasRows() and createRowsDocument(scale)
                or textLayout.document(sections,{name='perkCharacterDocument',
                    x=36*scale,y=130*scale,width=888*scale,height=532*scale,textSize=18*scale,color=ivory})
            document=ui.create(layout,{noWarnUnused=true})
            documentScale=scale
            documentShape=shape
        elseif text~=documentKey then
            -- Keep the same native viewport when live values change.
            if hasRows() then
                for slot=1,math.min(VISIBLE_ROWS,#rows())do
                    document.layout.content[slot].content[1].props.text=rowText(rows()[rowOffset+slot])
                end
            else document.layout.props.text=text end
            document:update()
        end
        documentKey=text
    end
    setRowOffset=function(value)
        if not opened or not hasRows()or not options.allowed()then return end
        local maximum=math.max(0,#rows()-VISIBLE_ROWS)
        local nextOffset=math.max(0,math.min(math.floor(value),maximum))
        if nextOffset==rowOffset then return end
        change(function()
            rowOffset=nextOffset;destroyDocument();options.changed()
        end)
    end
    function sheet.isOpen() return opened end
    function sheet.isStatistics()return opened and tab=='statistics'end
    function sheet.hasRowTooltips()return opened and hasRows()end
    function sheet.open()
        if opened or not options.allowed() then return end
        change(function()
            opened=true;tab='attributes';rowOffset=0;data=options.snapshot(tab);generation=generation+1
            options.changed()
        end)
    end
    function sheet.close(notify)
        if not opened and not document then return end
        opened=false;generation=generation+1;rowOffset=0;data=nil;destroyDocument()
        if notify~=false then options.changed() end
    end
    function sheet.refresh()
        if not opened then return end
        data=options.snapshot(tab)
        if documentScale then syncDocument(documentScale) end
        if hovered and not pendingLeave then
            local row=rows()[hovered.index]
            if row then showRowTooltip(row,hovered.index,hovered.position,hovered.token)else clearTooltip()end
        end
    end
    function sheet.onFrame()
        -- Native focusLoss(row) and focusGain(tooltip) arrive together. Give
        -- the popup a chance to take focus so its long text can be scrolled.
        if pendingLeave then clearTooltip()end
    end
    function sheet.onMouseWheel(vertical)
        if not opened or not hasRows()or tooltipFocused then return end
        local maximum=math.max(0,#rows()-VISIBLE_ROWS)
        setRowOffset(itemPicker.wheelOffset(rowOffset,maximum,vertical))
    end
    function sheet.layout(screen,bottomInset)
        if not opened then return nil end
        local height=math.max(1,screen.y-(bottomInset or 0))
        if viewport and (viewport.x~=screen.x or viewport.y~=height)then clearTooltip()end
        -- Keep the floating breakdown above the independent action-hint layer.
        viewport=v2(screen.x,height)
        local s=math.min(1,(screen.x-40)/960,(height-40)/750)
        local windowWidth=960
        local bodyWidth=windowWidth-48
        documentOrigin=v2((screen.x-windowWidth*s)/2+36*s,(height-750*s)/2+130*s)
        local currentGeneration=generation
        local function allowed()
            return opened and generation==currentGeneration and options.allowed()
        end
        local function text(value,x,y,w,h,size,header)
            return {type=ui.TYPE.Text,template=header and I.MWUI.templates.textHeader or I.MWUI.templates.textNormal,
                props={text=value,position=v2(x*s,y*s),size=v2(w*s,h*s),autoSize=false,
                    textSize=size*s,textShadow=true,multiline=true,wordWrap=true,
                    textAlignH=ui.ALIGNMENT.Center,textAlignV=ui.ALIGNMENT.Center,propagateEvents=true}}
        end
        syncDocument(s)
        local pages={{id='profile',label=L('StatsClassName')},{id='attributes',label=L('PerkCharacterAttributes')},
            {id='statistics',label=L('PerkCharacterStatistics')},{id='birthsign',label=L('PerkCharacterBirthsign')}}
        local tabs=itemPicker.sectionTabs{name='perkCharacterTabs',
            tabs=pages,showAll=true,
            active=tab,width=bodyWidth*s,height=44*s,textSize=20*s,neighborTextSize=17*s,
            onSelect=function(id)
                if not allowed() or id==tab then return end
                change(function()
                    tab=id;generation=generation+1;rowOffset=0;data=options.snapshot(tab);destroyDocument();options.changed()
                end)
            end}
        tabs.props.position=v2(24*s,66*s)
        local window={type=ui.TYPE.Container,name='perkCharacterWindow',
            template=uiStyle.flatPanelTemplate{alpha=uiStyle.flatPanelAlpha(),padding=0},
            props={position=v2((screen.x-windowWidth*s)/2,(height-750*s)/2),size=v2(windowWidth*s,750*s),autoSize=false,propagateEvents=false},
            content=ui.content({text(L('PerkCharacterTitle'),24,20,bodyWidth,34,26,true),tabs,
                {type=ui.TYPE.Container,name='perkCharacterBody',
                    template=uiStyle.flatPanelTemplate{alpha=itemPicker.selectionAreaAlpha(),padding=0},
                    props={position=v2(24*s,110*s),size=v2(bodyWidth*s,570*s),autoSize=false,propagateEvents=false}},
                document})}
        local function swallow() return false end
        return {type=ui.TYPE.Widget,name='perkCharacterSheet',props={size=util.vector2(screen.x,height),propagateEvents=false},
            events={mousePress=async:callback(swallow),mouseRelease=async:callback(swallow),mouseClick=async:callback(swallow)},
            content=ui.content({window})}
    end
    return sheet
end

return M
