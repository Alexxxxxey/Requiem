---@omw-context player
-- Morrowind Requiem v0.96z80s borderless contextual HUD/menu presentation.
-- Inspired by the compact interaction language used by Interface Reimagined /
-- Sun's Dusk style mods, but built only from OpenMW/MWUI templates.

local async = require('openmw.async')
local core = require('openmw.core')
local I = require('openmw.interfaces')
local ui = require('openmw.ui')
local util = require('openmw.util')
local uiStyle = require('scripts.Requiem.ui_style')
local itemPicker = require('scripts.Requiem.item_picker_ui')
local promptStyle = require('scripts.Requiem.balance_config').uiPresentation.contextPrompt

local M = {}

local function gameColor(gmst, fallback)
    local raw = core.getGMST(gmst)
    local rgb = {}
    for value in string.gmatch(tostring(raw or ''), '(%d+)') do
        rgb[#rgb + 1] = tonumber(value)
    end
    if #rgb == 3 then
        return util.color.rgb(rgb[1] / 255, rgb[2] / 255, rgb[3] / 255)
    end
    return fallback or util.color.rgb(0.82, 0.68, 0.38)
end

local MORROWIND_GOLD = gameColor('fontColor_color_normal')
local MORROWIND_LIGHT = gameColor('fontColor_color_normal_over', MORROWIND_GOLD)

local function textLayout(label, opts)
    opts = opts or {}
    return {
        type = ui.TYPE.Text,
        template = (opts.header == false) and I.MWUI.templates.textNormal or I.MWUI.templates.textHeader,
        props = {
            text = tostring(label or ''),
            textColor = opts.color,
            autoSize = opts.width == nil,
            size = opts.width and util.vector2(opts.width, opts.height or 24) or nil,
            textSize = opts.textSize or 16,
            textAlignH = opts.alignH or ui.ALIGNMENT.Start,
            textAlignV = ui.ALIGNMENT.Center,
            textShadow = opts.shadow ~= false,
            propagateEvents = opts.propagateEvents ~= false,
        },
    }
end

function M.keycap(label, size, disabled)
    size = size or promptStyle.keySize
    label = tostring(label or 'F')
    if #label==1 then label=label:upper()end
    local _,characters=tostring(label or 'F'):gsub('[^\128-\191]','')
    local width=math.max(size,characters*8+12)
    local color=disabled and itemPicker.disabledTextColor or MORROWIND_LIGHT
    return {
        type = ui.TYPE.Widget,
        name = 'requiemInteractionKey',
        props = {
            size = util.vector2(width, size),
            propagateEvents = true,
        },
        content = ui.content({
            {type=ui.TYPE.Image,props={relativeSize=util.vector2(1,1),
                resource=ui.texture{path='textures/Requiem/ui/interaction_key_frame.png'},
                color=color,alpha=.88,propagateEvents=true}},
            textLayout(label or 'F', {
                width = width,
                height = size,
                textSize = promptStyle.keyTextSize,
                color = color,
                alignH = ui.ALIGNMENT.Center,
                propagateEvents = true,
            }),
        }),
    }
end

-- Small in-world contextual prompt.  No broad backdrop: only the keycap and
-- shadowed text, matching the lightweight style in the supplied reference.
function M.promptLayout(keyLabel, actionLabel, detailLabel, disabled)
    local lines = {}
    -- Lock information is gameplay-critical, so keep it above the interaction
    -- verb and render it as a brighter header instead of a small secondary line.
    if detailLabel and tostring(detailLabel) ~= '' then
        lines[#lines + 1] = textLayout(detailLabel, {
            textSize = 17,
            header = true,
            alignH = ui.ALIGNMENT.Center,
            propagateEvents = true,
        })
    end
    if actionLabel and tostring(actionLabel) ~= '' then
        local fields={}
        if keyLabel~=false then
            fields[#fields+1]=M.keycap(keyLabel or 'F',nil,disabled)
            fields[#fields+1]={type=ui.TYPE.Widget,props={size=util.vector2(promptStyle.keyGap,1)}}
        end
        fields[#fields+1]=textLayout(actionLabel,{textSize=promptStyle.textSize,propagateEvents=true,
            color=disabled and itemPicker.disabledTextColor or nil})
        lines[#lines + 1] = {
            type = ui.TYPE.Flex,
            props = {
                horizontal = true,
                size = util.vector2(0,promptStyle.rowHeight),
                arrange = ui.ALIGNMENT.Center,
                propagateEvents = true,
            },
            content = ui.content(fields),
        }
    end
    return {
        layer = 'HUD',
        type = ui.TYPE.Flex,
        props = {
            relativePosition = util.vector2(0.5, 0.56),
            anchor = util.vector2(0.5, 0.5),
            horizontal = false,
            gap = 3,
            arrange = ui.ALIGNMENT.Center,
            propagateEvents = true,
        },
        content = ui.content(lines),
    }
end

-- Shared survival/context rows. Disabled descriptors remain visible; execution
-- and refusal belong to their original action owner.
function M.promptGroupLayout(rows)
    local children={}
    for index,row in ipairs(rows)do
        if index>1 then children[#children+1]={type=ui.TYPE.Widget,props={size=util.vector2(1,4)}}end
        local node=M.promptLayout(row.key,row.action,row.detail,row.disabled)
        node.layer=nil;node.props.relativePosition=nil;node.props.anchor=nil
        if row.disabled then node.props.alpha=.5 end
        children[#children+1]=node
    end
    return {layer='HUD',type=ui.TYPE.Flex,name='requiemSurvivalPrompts',
        props={relativePosition=util.vector2(.5,.56),anchor=util.vector2(.5,.5),
            horizontal=false,arrange=ui.ALIGNMENT.Center,propagateEvents=true},content=ui.content(children)}
end

-- The optional engine companion composes native actions and this owner's F
-- prompt into one noninteractive HUD card. No activation or input interception.
function M.worldCardLayout(spec,cfg)
    local index=ui.layers and ui.layers.indexOf and ui.layers.indexOf('HUD')
    local screen=index and ui.layers[index].size or ui.screenSize()
    local width=math.min(cfg.width,screen.x-24)
    local function line(value,size,color)
        local node=textLayout(value,{width=width,height=cfg.lineHeight,textSize=size,
            alignH=ui.ALIGNMENT.Center,color=color})
        node.props.multiline=true;node.props.wordWrap=true
        return node
    end
    local children={}
    if spec.primary then
        local prompt=M.promptLayout(false,spec.primary.action,spec.primary.detail,spec.primary.disabled)
        prompt.layer=nil;prompt.props.relativePosition=nil;prompt.props.anchor=nil
        prompt.props.size=util.vector2(width,promptStyle.rowHeight+(spec.primary.detail and cfg.lineHeight or 0))
        if spec.primary.disabled then prompt.props.alpha=.5 end
        children[#children+1]=prompt
    elseif spec.action then
        local action=line(spec.action,cfg.actionSize)
        action.name='worldCardAction';children[#children+1]=action
    end
    local name=line(spec.title,cfg.titleSize)
    name.name='worldCardTitle';name.props.size=util.vector2(width,cfg.titleHeight)
    children[#children+1]=name
    for _,value in ipairs(spec.details or {})do children[#children+1]=line(value,cfg.textSize)end
    if #(spec.rows or {})>0 then
        local stats={}
        local rows=spec.rows
        local compact=width<cfg.compactWidth
        local column=compact and width or math.min(cfg.statColumnWidth,(width-cfg.statGap*(#rows-1))/#rows)
        local groupWidth=compact and width or column*#rows+cfg.statGap*(#rows-1)
        for index,row in ipairs(rows)do
            local x=compact and 0 or (index-1)*(column+cfg.statGap)
            local y=compact and (index-1)*(cfg.lineHeight+cfg.gap) or 0
            local fields={}
            if row.icon then
                local numberWidth=math.min(column-26,math.max(32,#tostring(row.value)*cfg.textSize*.65))
                local start=(column-26-numberWidth)/2
                fields[1]={type=ui.TYPE.Image,props={position=util.vector2(start,3),size=util.vector2(18,18),resource=ui.texture{path=row.icon}}}
                fields[2]=textLayout(row.value,{width=numberWidth,height=cfg.lineHeight,textSize=cfg.textSize})
                fields[2].props.position=util.vector2(start+26,0)
            else
                fields[1]=textLayout(row.label..' '..tostring(row.value),{width=column,height=cfg.lineHeight,
                    textSize=cfg.textSize,alignH=ui.ALIGNMENT.Center})
            end
            stats[#stats+1]={type=ui.TYPE.Widget,props={position=util.vector2(x,y),size=util.vector2(column,cfg.lineHeight)},content=ui.content(fields)}
        end
        children[#children+1]={type=ui.TYPE.Widget,name='worldCardStats',
            props={size=util.vector2(groupWidth,compact and (#rows*(cfg.lineHeight+cfg.gap)-cfg.gap) or cfg.lineHeight)},content=ui.content(stats)}
    end
    if spec.context then
        local prompt=M.promptLayout(spec.context.key,spec.context.action,spec.context.detail,spec.context.disabled)
        prompt.layer=nil;prompt.props.relativePosition=nil;prompt.props.anchor=nil
        children[#children+1]=prompt
    end
    for _,row in ipairs(spec.survival or {})do
        local prompt=M.promptLayout(row.key,row.action,row.detail,row.disabled)
        prompt.layer=nil;prompt.props.relativePosition=nil;prompt.props.anchor=nil
        prompt.props.size=util.vector2(width,28+(row.detail and cfg.lineHeight or 0))
        if row.disabled then prompt.props.alpha=.5 end
        children[#children+1]=prompt
    end
    children[#children+1]={type=ui.TYPE.Image,props={size=util.vector2(math.min(width,cfg.separatorWidth),1),
        resource=ui.texture{path='textures/Requiem/white.png'},color=MORROWIND_GOLD,alpha=cfg.separatorAlpha}}
    local spaced={}
    local height=0
    for index,node in ipairs(children)do
        if index>1 then
            spaced[#spaced+1]={type=ui.TYPE.Widget,props={size=util.vector2(1,cfg.gap)}}
            height=height+cfg.gap
        end
        height=height+(node.props.size and node.props.size.y or
            ((spec.context and spec.context.action and 28 or 0)+(spec.context and spec.context.detail and cfg.lineHeight or 0)))
        spaced[#spaced+1]=node
    end
    local y=math.min(cfg.relativeY,math.max(0,(screen.y-height-12)/screen.y))
    return {layer='HUD',type=ui.TYPE.Flex,name='requiemWorldCard',
        props={relativePosition=util.vector2(.5,y),anchor=util.vector2(.5,0),
            horizontal=false,gap=cfg.gap,arrange=ui.ALIGNMENT.Center,propagateEvents=true},content=ui.content(spaced)}
end

local function choiceRow(choice, width)
    choice = type(choice) == 'table' and choice or { label=tostring(choice or '') }
    if choice.icon then
        return itemPicker.itemRow {
            width=width,
            height=tonumber(choice.height) or 50,
            icon=choice.icon,
            iconSize=tonumber(choice.iconSize) or 42,
            title=choice.title or choice.label,
            detail=choice.detail,
            rightText=choice.rightText,
            rightWidth=tonumber(choice.rightWidth) or 0,
            selected=choice.selected == true,
            item=choice.item,
            tooltipKey=choice.tooltipKey,
            tooltipSpec=choice.tooltipSpec,
            onClick=choice.onClick,
        }
    end
    return {
        type = ui.TYPE.Container,
        props = {
            size = util.vector2(width, tonumber(choice.height) or 27),
            propagateEvents = false,
        },
        events = {
            mouseClick = async:callback(function()
                if choice.onClick then choice.onClick() end
                return false
            end),
        },
        content = ui.content({
            textLayout(choice.label, {
                width = width,
                height = tonumber(choice.height) or 27,
                textSize = 16,
                alignH = ui.ALIGNMENT.Start,
                propagateEvents = true,
                color = choice.selected == true and itemPicker.selectedTextColor or nil,
            }),
            itemPicker.selectionAccent(choice.selected == true,tonumber(choice.height) or 27),
        }),
    }
end

-- Compact choice panel with one subtle list surface, no boxed button-per-row look.
function M.choicePanel(title, choices, opts)
    opts = opts or {}
    local width = tonumber(opts.width) or 300
    local sidePadding = 24
    choices = choices or {}
    local visibleRows = tonumber(opts.visibleRows)
    local rowHeight = 27
    for _,entry in ipairs(choices) do
        if type(entry)=='table' then rowHeight=math.max(rowHeight,tonumber(entry.height) or (entry.icon and 50 or 27)) end
    end
    local height,screen,offset
    if opts.window then
        screen=opts.screen
        local count=math.max(1,math.min(#choices,visibleRows or #choices))
        local chrome=29+2*(2+12) -- title plus frame and vertical padding
        local defaultHeight=chrome+count*(rowHeight+4)
        local minHeight=visibleRows and chrome+rowHeight+4 or defaultHeight
        width,height=opts.window.size(screen,width,defaultHeight,math.min(width,260),minHeight,nil,
            screen.y-(opts.bottomInset or 0))
        if visibleRows then visibleRows=math.max(1,math.floor((height-chrome)/(rowHeight+4))) end
    end
    local contentWidth = math.max(180, width - sidePadding * 2 - 4)
    local content = {
        textLayout(title, {
            width = contentWidth,
            height = 29,
            textSize = 15,
            header = false,
            alignH = ui.ALIGNMENT.Center,
            propagateEvents = true,
        }),
    }
    if visibleRows then
        visibleRows=math.max(1,math.floor(visibleRows))
        local maximum=math.max(0,#(choices or {})-visibleRows)
        offset=math.max(0,math.min(math.floor(tonumber(opts.offset) or 0),maximum))
        if opts.reveal then
            offset=math.min(opts.reveal-1,math.max(offset,opts.reveal-visibleRows))
        end
        local visibleCount=math.min(visibleRows,math.max(1,#(choices or {})))
        local listHeight=rowHeight*visibleCount+4*(visibleCount-1)
        local rowWidth=contentWidth-(maximum>0 and 30 or 0)
        local rows={}
        for index=offset+1,math.min(#(choices or {}),offset+visibleRows)do
            rows[#rows+1]=choiceRow(choices[index],rowWidth)
        end
        local list={type=ui.TYPE.Flex,props={horizontal=false,gap=4,arrange=ui.ALIGNMENT.Start,
            autoSize=false,size=util.vector2(rowWidth,listHeight)},content=ui.content(rows)}
        if maximum>0 then
            list={type=ui.TYPE.Flex,props={horizontal=true,gap=8,arrange=ui.ALIGNMENT.Start,
                autoSize=false,size=util.vector2(contentWidth,listHeight)},content=ui.content({
                list,itemPicker.verticalScrollbar{totalRows=#choices,visibleRows=visibleRows,offset=offset,maxOffset=maximum,
                    width=22,height=listHeight,onOffsetChanged=opts.onOffsetChanged},
            })}
        end
        local area=itemPicker.area({list},contentWidth,listHeight,{padding=0})
        area.name='contextChoiceList'
        content[#content+1]=area
    else
        local rows,listHeight={},0
        for _,entry in ipairs(choices or {})do
            local row=choiceRow(entry,contentWidth)
            listHeight=listHeight+row.props.size.y+(#rows>0 and 4 or 0)
            rows[#rows+1]=row
        end
        if #rows>0 then
            local area=itemPicker.area({{type=ui.TYPE.Flex,
                props={horizontal=false,gap=4,arrange=ui.ALIGNMENT.Start,
                    autoSize=false,size=util.vector2(contentWidth,listHeight)},
                content=ui.content(rows)}},contentWidth,listHeight,{padding=0})
            area.name='contextChoiceList'
            content[#content+1]=area
        end
    end
    if opts.window then
        local root=itemPicker.fixedWindow(content,width,height,{fixed=true,layer=opts.layer,gap=4,
            padding={left=sidePadding,right=sidePadding,top=12,bottom=12},arrange=ui.ALIGNMENT.Start})
        local anchor=opts.relativePosition or util.vector2(.5,.52)
        return opts.window.attach(root,content[1],screen,{defaultX=anchor.x,defaultY=anchor.y,
            bottomInset=opts.bottomInset,resize=opts.resize}), visibleRows, offset
    end
    return {
        layer = opts.layer or 'Windows',
        type = ui.TYPE.Container,
        template = uiStyle.flatPanelTemplate { alpha=uiStyle.flatPanelAlpha(), padding=2 },
        props = {
            relativePosition = opts.relativePosition or util.vector2(0.5, 0.52),
            anchor = util.vector2(0.5, 0.5),
            propagateEvents = false,
        },
        content = ui.content({
            {
                type = ui.TYPE.Container,
                template = uiStyle.flatPanelTemplate {
                    alpha=0.0,
                    padding={ left=sidePadding, right=sidePadding, top=12, bottom=12 },
                },
                content = ui.content({
                    {
                        type = ui.TYPE.Flex,
                        props = {
                            horizontal = false,
                            gap = 4,
                            arrange = ui.ALIGNMENT.Start,
                        },
                        content = ui.content(content),
                    },
                }),
            },
        }),
    }
end

return M
