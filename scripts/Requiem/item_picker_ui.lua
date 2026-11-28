---@omw-context player
-- Morrowind Requiem v0.96z81n — shared item-selection + IE-style hover tooltips + unified scrollbar + hard fixed-window shell.
-- Shared Requiem item-selection primitives.
-- Used by contextual tool selectors, tempering, alchemy and future enchanting/cooking UIs.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local async = require('openmw.async')
local core = require('openmw.core')
local I = require('openmw.interfaces')
local self = require('openmw.self')
local types = require('openmw.types')
local ui = require('openmw.ui')
local util = require('openmw.util')
local balance = require('scripts.Requiem.balance_config')
local uiStyle = require('scripts.Requiem.ui_style')
local equipmentStats = require('scripts.Requiem.equipment_stats')
local gameplayInput = require('scripts.Requiem.gameplay_input')

local M = {}
local cache = {}
local keyboardMenus = {}
local WHITE = ui.texture { path='white' }
local tooltipElement = nil
local tooltipKey = nil
local tooltipOwner = nil

local Actor, Item, Weapon, Armor = types.Actor, types.Item, types.Weapon, types.Armor
local L = core.l10n('Requiem')

M.accentColor = util.color.rgb(0.72, 0.62, 0.40)
M.selectedTextColor = util.color.rgb(0.93, 0.89, 0.79)
M.disabledTextColor = util.color.rgb(0.58, 0.58, 0.58)

-- Remove decorative underscore dividers from displayed prose, preserving
-- underscores inside identifiers/names and leaving the source strings intact.
function M.cleanDisplayText(value)
    local lines={}
    for line in (tostring(value or ''):gsub('\r\n','\n')..'\n'):gmatch('(.-)\n') do
        if not line:match('^%s*_+%s*$') then
            line=(' '..line..' '):gsub('%f[%S]__+%f[%s]','')
            lines[#lines+1]=line:sub(2,-2)
        end
    end
    return table.concat(lines,'\n')
end

-- Companion tools occupy the same right edge as the lockpick chooser. Keep
-- the main window centered where possible, shifting/reflowing it before it
-- would overlap the tools. The caller supplies the logical Windows viewport.
function M.rightToolLayout(viewport,opts)
    opts=opts or {}
    local margin=math.max(16,math.floor(viewport.x*.015))
    local gap=12
    local available=math.max(2,viewport.x-2*margin-gap)
    local sideWidth=math.min(tonumber(opts.sideWidth) or 360,math.floor(available*.4))
    local mainWidth=math.min(tonumber(opts.mainWidth) or 706,available-sideWidth)
    local sideX=viewport.x-margin-sideWidth
    return {viewport=viewport,margin=margin,gap=gap,sideWidth=sideWidth,mainWidth=mainWidth,
        sideX=sideX,mainX=math.max(margin,math.min((viewport.x-mainWidth)/2,sideX-gap-mainWidth)),
        availableHeight=math.max(1,viewport.y-32)}
end

-- All participating menus share one transient focus stack in PLAYER context.
-- Rebuilding an obscured menu must not steal input from the newer modal.
function M.registerKeyboardMenu(owner, isOpen, expectedMode)
    assert(type(owner)=='string' and type(isOpen)=='function')
    gameplayInput.registerMenu(owner, isOpen)
    for _,entry in ipairs(keyboardMenus) do
        if entry.owner==owner then
            entry.isOpen,entry.mode=isOpen,expectedMode or 'Interface'
            return
        end
    end
    keyboardMenus[#keyboardMenus+1]={owner=owner,isOpen=isOpen,mode=expectedMode or 'Interface'}
end

function M.unregisterKeyboardMenu(owner)
    gameplayInput.unregisterMenu(owner)
    for index=#keyboardMenus,1,-1 do
        if keyboardMenus[index].owner==owner then table.remove(keyboardMenus,index) end
    end
end

function M.keyboardAllowed(owner)
    for index=#keyboardMenus,1,-1 do
        local ok,open=pcall(keyboardMenus[index].isOpen)
        if not ok or open~=true then table.remove(keyboardMenus,index) end
    end
    local top=keyboardMenus[#keyboardMenus]
    return top~=nil and top.owner==owner and I.UI~=nil
        and type(I.UI.getMode)=='function' and I.UI.getMode()==top.mode
end

local function plainKey(event)
    if not event then return false end
    return not (event.withCtrl or event.withAlt or event.withSuper or event.withShift)
end

function M.navigationDirection(event)
    if not plainKey(event) then return nil end
    local keys=require('openmw.input').KEY
    local code=event.code
    if code~=nil then
        if code==keys.W or code==keys.UpArrow then return -1 end
        if code==keys.S or code==keys.DownArrow then return 1 end
    end
    local symbol=string.lower(tostring(event.symbol or ''))
    if symbol=='w' then return -1 end
    if symbol=='s' then return 1 end
end

function M.isSelectionConfirmKey(event)
    if not plainKey(event) then return false end
    local keys=require('openmw.input').KEY
    return event.code~=nil and (event.code==keys.Enter or event.code==keys.NP_Enter)
end

-- One row per press; no wrap and no action/toggle side effects. Consumers keep
-- their existing click permissions, and only a selection that leaves the
-- viewport moves its offset. A fresh Down starts at first, Up at last.
function M.selectionStep(total, selectedIndex, direction, offset, visibleRows)
    total=math.max(0,math.floor(tonumber(total) or 0))
    visibleRows=math.max(1,math.floor(tonumber(visibleRows) or 1))
    local maximum=math.max(0,total-visibleRows)
    offset=math.max(0,math.min(math.floor(tonumber(offset) or 0),maximum))
    if total==0 then return nil,0 end
    local index=math.floor(tonumber(selectedIndex) or 0)
    if direction~=-1 and direction~=1 then return index>=1 and index<=total and index or nil,offset end
    if index<1 or index>total then index=direction>0 and 1 or total
    else index=math.max(1,math.min(index+direction,total)) end
    if index<=offset then offset=index-1
    elseif index>offset+visibleRows then offset=index-visibleRows end
    return index,math.max(0,math.min(offset,maximum))
end

local AVAILABLE_MARKER = ui.texture { path='textures/Requiem/available.png' }
local UNAVAILABLE_MARKER = ui.texture { path='textures/Requiem/unavailable.png' }

local function availabilityStyle(opts)
    local cfg = ((balance or {}).uiPresentation or {}).itemAvailability or {}
    local known = type(opts.available) == 'boolean'
    local disabled = opts.disabled == true or opts.available == false
    return {
        known=known,
        disabled=disabled,
        color=disabled and (opts.disabledColor or M.disabledTextColor) or ((known or opts.selected == true) and M.selectedTextColor or nil),
        iconAlpha=disabled and math.max(0,math.min(1,tonumber(cfg.disabledIconAlpha) or 0.38)) or 1,
        markerSize=math.max(10,tonumber(cfg.markerSize) or 18),
        markerGap=math.max(0,tonumber(cfg.markerGap) or 6),
    }
end

local function availabilityMarker(style, x, height)
    return {
        type=ui.TYPE.Image,
        props={position=util.vector2(x,math.floor((height-style.markerSize)/2)),size=util.vector2(style.markerSize,style.markerSize),
            resource=style.disabled and UNAVAILABLE_MARKER or AVAILABLE_MARKER,
            color=style.color,propagateEvents=true},
    }
end


-- Unified Requiem vertical scrollbar. Alchemy, crafting, tempering and
-- disenchanting all use this exact component so interaction/visuals stay
-- consistent across item-list windows.
local SCROLL_TEXTURE = ui.texture { path='textures/Requiem/white.png' }

function M.verticalScrollbar(opts)
    opts = opts or {}
    local width = tonumber(opts.width) or 22
    local totalHeight = tonumber(opts.height) or 244
    local arrowH = math.min(tonumber(opts.arrowHeight) or 24, math.max(1, math.floor((totalHeight-4)/3)))
    local totalRows = math.max(0, math.floor(tonumber(opts.totalRows) or 0))
    local visibleRows = math.max(1, math.floor(tonumber(opts.visibleRows) or 1))
    local maxOffset = math.max(0, math.floor(tonumber(opts.maxOffset) or math.max(0, totalRows-visibleRows)))
    local offset = math.max(0, math.min(math.floor(tonumber(opts.offset) or 0), maxOffset))
    local onOffsetChanged = opts.onOffsetChanged
    local function pointerFocus(value)
        if opts.onPointerFocus then opts.onPointerFocus(value) end
    end
    local trackH = math.max(8, totalHeight - (arrowH * 2) - 4)
    local thumbH = trackH
    local thumbY = arrowH + 2
    if totalRows > visibleRows and maxOffset > 0 then
        local minimumThumb = math.min(28, math.floor(trackH / 2))
        thumbH = math.min(trackH-1, math.max(minimumThumb, math.floor(trackH * (visibleRows / totalRows) + 0.5)))
        local travel = math.max(1, trackH - thumbH)
        thumbY = arrowH + 2 + math.floor(travel * (offset / maxOffset) + 0.5)
    end

    local function setOffset(value)
        local nextOffset = math.max(0, math.min(math.floor(tonumber(value) or 0), maxOffset))
        if nextOffset ~= offset and type(onOffsetChanged) == 'function' then onOffsetChanged(nextOffset) end
    end
    local function scrollButton(label, delta)
        return {
            type=ui.TYPE.Text, template=I.MWUI.templates.textHeader,
            props={text=label,autoSize=false,size=util.vector2(width,arrowH),textSize=15,
                textAlignH=ui.ALIGNMENT.Center,textAlignV=ui.ALIGNMENT.Center},
            events={
                mouseClick=async:callback(function() pointerFocus(true);setOffset(offset+delta);return false end),
                mouseMove=async:callback(function() pointerFocus(true);return false end),
                focusLoss=async:callback(function() pointerFocus(false);return false end),
            },
        }
    end
    local trackChildren = {
        {type=ui.TYPE.Image,props={position=util.vector2(7,0),size=util.vector2(8,trackH),resource=SCROLL_TEXTURE,color=M.accentColor,alpha=0.16,propagateEvents=true}},
        {type=ui.TYPE.Image,props={position=util.vector2(5,thumbY-(arrowH+2)),size=util.vector2(12,thumbH),resource=SCROLL_TEXTURE,color=M.accentColor,alpha=0.72,propagateEvents=true}},
    }
    local trackProps = {size=util.vector2(width,trackH),propagateEvents=false}
    local function scrollFromPointer(event)
        if maxOffset <= 0 or not event or not event.offset then return end
        local usable = math.max(1, trackH-thumbH)
        local pointerY = (tonumber(event.offset.y) or 0) * trackH / math.max(1,trackProps.size.y)
        local y = math.max(0, math.min(trackH-thumbH, pointerY - (thumbH/2)))
        setOffset(math.floor((y/usable)*maxOffset + 0.5))
    end
    local track = {
        type=ui.TYPE.Container,props=trackProps,content=ui.content(trackChildren),
        events={
            mousePress=async:callback(function(event) pointerFocus(true);scrollFromPointer(event);return false end),
            mouseMove=async:callback(function(event) pointerFocus(true);if event and event.button==1 then scrollFromPointer(event) end;return false end),
            focusLoss=async:callback(function() pointerFocus(false);return false end),
        },
    }
    return {
        type=ui.TYPE.Flex,
        props={autoSize=false,horizontal=false,size=util.vector2(width,totalHeight),align=ui.ALIGNMENT.Center,arrange=ui.ALIGNMENT.Start},
        content=ui.content({scrollButton('^',-1),track,scrollButton('v',1)}),
    }
end


-- Convert OpenMW's vertical mouse-wheel delta into a bounded list offset.
-- Positive vertical delta is wheel-up, so it moves towards the start of the list.
-- Keep the step in balance_config so all custom menus share one feel.
function M.wheelOffset(currentOffset, maxOffset, verticalDelta)
    local current = math.floor(tonumber(currentOffset) or 0)
    local maximum = math.max(0, math.floor(tonumber(maxOffset) or 0))
    local delta = tonumber(verticalDelta) or 0
    if maximum <= 0 or math.abs(delta) < 0.0001 then
        return math.max(0, math.min(current, maximum))
    end
    local uiCfg = (balance or {}).uiPresentation or {}
    local rowsPerNotch = math.max(1, math.floor(tonumber(uiCfg.mouseWheelRows) or 3))
    local amount = math.max(1, math.floor(math.abs(delta) * rowsPerNotch + 0.5))
    local direction = delta > 0 and -1 or 1
    return math.max(0, math.min(current + direction * amount, maximum))
end

-- Shared fixed-size shell for Requiem's production/item-management windows.
-- Dynamic rows are free to appear/disappear inside the window, but the outer
-- panel no longer derives its dimensions from those rows. This prevents the
-- whole window from visibly growing/shrinking during selection changes.
function M.fixedWindow(content, width, height, opts)
    opts = opts or {}
    width = math.max(1, tonumber(width) or 706)
    height = math.max(1, tonumber(height) or 700)
    local pad = opts.padding or { left=18, right=18, top=14, bottom=14 }
    local shellType = opts.fixed and ui.TYPE.Widget or ui.TYPE.Container
    return {
        layer=opts.layer or 'Windows',
        type=shellType,
        template=uiStyle.flatPanelTemplate { fixed=opts.fixed, alpha=opts.alpha or uiStyle.flatPanelAlpha(), padding=2 },
        props={
            relativePosition=opts.relativePosition or util.vector2(0.5,0.5),
            anchor=opts.anchor or util.vector2(0.5,0.5),
            size=util.vector2(width,height),
            propagateEvents=false,
        },
        content=ui.content({
            {
                type=shellType,
                template=uiStyle.flatPanelTemplate { fixed=opts.fixed, alpha=0.0, padding=pad },
                props={ size=util.vector2(width-4,height-4), propagateEvents=false },
                content=ui.content({
                    {
                        type=ui.TYPE.Flex,
                        props={ autoSize=false, size=util.vector2(width-4-pad.left-pad.right,height-4-pad.top-pad.bottom), horizontal=false, gap=opts.gap or 6, arrange=opts.arrange or ui.ALIGNMENT.Center },
                        content=ui.content(content or {}),
                    },
                }),
            },
        }),
    }
end

local function num(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback or 0 end
    return v
end

local function fmt(v)
    v = num(v, 0)
    if math.abs(v - math.floor(v + 0.5)) < 0.01 then return tostring(math.floor(v + 0.5)) end
    return string.format('%.1f', v)
end

local function formatWeight(weight)
    return (string.format('%.2f',math.floor(weight*100+.5)/100):gsub('0+$',''):gsub('%.$',''))
end

local metadataIconCache=nil
local function metadataIcons()
    if metadataIconCache then return metadataIconCache end
    local out={value=nil,weight=nil}
    pcall(function()
        local gold=types.Miscellaneous.record('gold_001')
        if gold then out.value=gold.icon end
    end)
    -- Do not fake a physical-weight icon with the Feather magic-effect icon.
    -- Inventory Extender's normal tooltip represents Weight as ordinary metadata
    -- text, so nil deliberately gives us the same semantic presentation.
    out.weight=nil
    metadataIconCache=out
    return out
end

local function ieTemplate(name, fallback)
    local ie = I.InventoryExtender
    local base = ie and ie.Templates and ie.Templates.BASE
    return (base and base[name]) or fallback
end

local function tooltipPosition(mousePos, width, height, viewport)
    local screen = viewport or ui.screenSize()
    local mx = mousePos and mousePos.x or screen.x * 0.5
    local my = mousePos and mousePos.y or screen.y * 0.5
    local x, y = mx + 18, my + 18
    if x + width > screen.x - 8 then x = math.max(8, mx - width - 18) end
    if y + height > screen.y - 8 then y = math.max(8, screen.y - height - 8) end
    if viewport then
        x = math.max(0, math.min(x, math.max(0, screen.x - width - 8)))
        y = math.max(0, math.min(y, math.max(0, screen.y - height - 8)))
    end
    return util.vector2(x, y)
end

function M.hideTooltip()
    if tooltipElement then tooltipElement:destroy(); tooltipElement = nil end
    tooltipKey = nil
    tooltipOwner = nil
end

local function tooltipText(text, width, height, header, color, textSize)
    return {
        type=ui.TYPE.Text,
        template=ieTemplate(header and 'textHeader' or 'textNormal', header and I.MWUI.templates.textHeader or I.MWUI.templates.textNormal),
        props={
            text=M.cleanDisplayText(text), autoSize=false, size=util.vector2(width,height),
            textSize=tonumber(textSize) or (header and 15 or 13), textColor=color, textShadow=true,
            textAlignH=ui.ALIGNMENT.Start, textAlignV=ui.ALIGNMENT.Center, propagateEvents=true,
        },
    }
end

-- Shared hover tooltip used by item-picker rows. Text uses Inventory Extender's
-- own BASE templates when its API is present, so picker tooltips visually track IE.
function M.showTooltip(key, mousePos, spec, owner)
    spec = spec or {}
    key = tostring(key or spec.title or 'item')
    local width = tonumber(spec.width) or 390
    local layer = spec.layer or 'Windows'
    local titleTextSize = tonumber(spec.titleTextSize) or 15
    local descriptionTextSize = tonumber(spec.descriptionTextSize) or 13
    local viewport = spec.viewport
    if viewport then width = math.max(1, math.min(width, viewport.x - 16)) end
    local rows = spec.rows or {}
    local rowH = tonumber(spec.rowHeight) or 24
    local headerH = spec.icon and 58 or 34
    local footerH = spec.footer and 28 or 0
    local baseHeight = headerH + #rows * rowH + footerH + 18
    local description = M.cleanDisplayText(spec.description)
    local descriptionH = description ~= '' and math.max(1, tonumber(spec.descriptionHeight) or 220) or 0
    if viewport and descriptionH > 0 then
        descriptionH = math.max(1, math.min(descriptionH, viewport.y - 16 - baseHeight))
    end
    local height = math.max(74, baseHeight + descriptionH)
    if viewport then height = math.max(1, math.min(height, viewport.y - 16)) end
    local pos = tooltipPosition(mousePos, width, height, viewport)
    local layoutKey = table.concat({key, layer, tostring(width), tostring(height), description,
        tostring(titleTextSize), tostring(descriptionTextSize), tostring(spec.scrollDescription==true)}, '\0')
    if tooltipElement and tooltipKey == layoutKey then
        tooltipOwner = owner
        local previous=tooltipElement.layout.props.position
        -- A native TextEdit resets its scroll when its caption is reapplied.
        -- Status refreshes at an unchanged pointer must leave it untouched.
        if not previous or previous.x~=pos.x or previous.y~=pos.y then
            tooltipElement.layout.props.position = pos
            tooltipElement:update()
        end
        return
    end
    M.hideTooltip()
    tooltipKey = layoutKey
    tooltipOwner = owner

    local content = {}
    local titleX = 8
    if spec.icon then
        local icon = M.texture(spec.icon)
        if icon then
            content[#content+1] = { type=ui.TYPE.Image, props={position=util.vector2(8,7),size=util.vector2(44,44),resource=icon,propagateEvents=true} }
            titleX = 60
            if spec.effectIcons then
                titleX=16+require('scripts.Requiem.potion_icon').overlay(content,spec.effectIcons,8,7,44,M.texture,width*.36)
            end
        end
    end
    content[#content+1] = tooltipText(spec.title or '', width-titleX-10, 25, true, spec.titleColor, titleTextSize)
    content[#content].props.position = util.vector2(titleX, 5)
    if spec.subtitle and tostring(spec.subtitle) ~= '' then
        content[#content+1] = tooltipText(spec.subtitle, width-titleX-10, 22, false, spec.subtitleColor)
        content[#content].props.position = util.vector2(titleX, 29)
    end

    local y = headerH + 4
    for _, row in ipairs(rows) do
        local iconX = 10
        local textX = 10
        if row.icon then
            local ri = M.texture(row.icon)
            if ri then
                content[#content+1] = { type=ui.TYPE.Image, props={position=util.vector2(iconX,y+2),size=util.vector2(rowH-4,rowH-4),resource=ri,propagateEvents=true} }
                textX = rowH + 8
            end
        end
        local label = tostring(row.label or '')
        local value = row.value ~= nil and tostring(row.value) or ''
        local line = value ~= '' and (label ~= '' and (label .. ': ' .. value) or value) or label
        content[#content+1] = tooltipText(line, width-textX-10, rowH, row.header == true, row.color)
        content[#content].props.position = util.vector2(textX, y)
        y = y + rowH
    end
    if descriptionH > 0 then
        -- Native wrapping keeps authored paragraphs and UTF-8 intact. This
        -- optional bounded description does not change ordinary item rows.
        local textLayout = require('scripts.Requiem.perk_text_layout')
        local descriptionOptions = {
            name='sharedItemTooltipDescription', text=description,
            x=10, y=y, width=math.max(1, width-20), height=descriptionH,
            textSize=descriptionTextSize, color=spec.descriptionColor,
        }
        local paragraph = spec.scrollDescription and textLayout.document({{text=description}},descriptionOptions)
            or textLayout.paragraph(descriptionOptions)
        if not spec.scrollDescription then paragraph.template = ieTemplate('textNormal', I.MWUI.templates.textNormal)end
        content[#content+1] = paragraph
        y = y + descriptionH
    end
    if spec.footer and tostring(spec.footer) ~= '' then
        content[#content+1] = tooltipText(spec.footer, width-20, footerH, false, spec.footerColor)
        content[#content].props.position = util.vector2(10, y+2)
    end

    local layout = {
        name='sharedItemTooltip', layer=layer, type=ui.TYPE.Container,
        template=uiStyle.flatPanelTemplate { alpha=0.96, padding=2 },
        props={position=pos,size=util.vector2(width,height),propagateEvents=false},
        events=spec.events,
        content=ui.content(content),
    }
    local ok, created = pcall(function() return ui.create(layout, { noWarnUnused=true }) end)
    if ok then tooltipElement = created else tooltipKey = nil end
end

local function recordFor(item)
    if not item then return nil end
    local ok, rec = pcall(item.type.record, item)
    if ok then return rec end
    return nil
end

-- Opt-in compact weapon cards for smithing. Reuse the Inventory Extender
-- presentation owner so Normal damage/type cannot drift between the two views.
local function weaponSummarySpec(subject, rec, opts)
    local compact = require('scripts.Requiem.inventory_compact_stats')
    local rows = {}
    local function add(label, value, icon)
        if value ~= nil then rows[#rows+1] = {label=label,value=value,icon=icon} end
    end
    local combat = I.Combat
    if combat and type(combat.getRequiemWeaponDisplayStats) == 'function' then
        local ok, stats = pcall(combat.getRequiemWeaponDisplayStats, subject, self)
        local damage
        if ok and type(stats)=='table' then damage=compact.damageValue(stats) end
        if damage ~= nil then
            -- Tempering projections scale the unrounded current value once.
            damage = damage * (tonumber(opts.damageMultiplier) or 1)
            add(L('requiemDamage'), tostring(math.floor(damage + 0.5)))
        end
    end
    local value = tonumber(opts.resultValue)
    if value == nil then value = tonumber(equipmentStats.getRequiemValue(subject)) or tonumber(rec.value) end
    local weight = tonumber(equipmentStats.getLogicalWeight(subject)) or tonumber(rec.weight)
    if value ~= nil then add(L('ItemPickerValue'), fmt(value), metadataIcons().value) end
    if weight ~= nil then
        -- Match IE metadata precision, including light ammunition (e.g.0.05).
        add(L('requiemWeight'),formatWeight(weight))
    end
    local weaponType = compact.weaponTypeName(subject)
    return {
        title=opts.title or tostring(rec.name or rec.id or '?'),
        subtitle=weaponType and (L('InventoryWeaponTypeLabel') .. ': ' .. weaponType) or opts.subtitle,
        icon=opts.icon or rec.icon, rows=rows, width=opts.width, footer=opts.footer,
    }
end

function M.itemTooltipSpec(item, opts)
    opts = opts or {}
    local rec = recordFor(item)
    if not rec then return { title=tostring(opts.title or '?'), rows=opts.rows or {} } end
    if opts.weaponSummary and Weapon.objectIsInstance(item) then return weaponSummarySpec(item, rec, opts) end
    local rows = {}
    local function add(label, value, icon, color)
        if value == nil or tostring(value) == '' then return end
        rows[#rows+1] = { label=label, value=value, icon=icon, color=color }
    end

    local metaIcons=metadataIcons()
    local weight = tonumber(rec.weight)
    local value = tonumber(rec.value)
    local equipment = Weapon.objectIsInstance(item) or Armor.objectIsInstance(item)
        or (types.Clothing and types.Clothing.objectIsInstance(item))
    if equipment then
        weight = tonumber(equipmentStats.getLogicalWeight(item)) or weight
        value = tonumber(equipmentStats.getRequiemValue(item)) or value
    end
    value=tonumber(opts.resultValue) or value
    if weight ~= nil then add(opts.weightLabel or L('requiemWeight'), formatWeight(weight), opts.weightIcon or metaIcons.weight) end
    if value ~= nil then add(opts.valueLabel or L('ItemPickerValue'), fmt(value), opts.valueIcon or metaIcons.value) end

    local maxCondition = not equipment and (tonumber(rec.health) or tonumber(rec.uses))
    if maxCondition and maxCondition > 0 then
        local okData, itemData = pcall(Item.itemData, item)
        local condition = okData and itemData and tonumber(itemData.condition)
        if condition then
            add(opts.conditionLabel or L('ItemPickerCondition'), fmt(condition) .. ' / ' .. fmt(maxCondition))
        end
    end

    if Weapon.objectIsInstance(item) and I.Combat and type(I.Combat.getRequiemWeaponDisplayStats) == 'function' then
        local ok, st = pcall(I.Combat.getRequiemWeaponDisplayStats, item, self)
        if ok and st then
            if st.mode == 'melee' and st.directionalDamage then
                local function pair(d) return d and (fmt(d.normal) .. ' / ' .. fmt(d.power)) or nil end
                add(opts.chopLabel or L('requiemDamageChop'), pair(st.directionalDamage.chop))
                add(opts.slashLabel or L('requiemDamageSlash'), pair(st.directionalDamage.slash))
                add(opts.thrustLabel or L('requiemDamageThrust'), pair(st.directionalDamage.thrust))
            elseif st.minDamage ~= nil then
                add(opts.damageLabel or L('requiemDamage'), fmt(st.minDamage) .. (math.abs(num(st.maxDamage)-num(st.minDamage)) > 0.01 and (' - ' .. fmt(st.maxDamage)) or ''))
            end
            if st.logicalReach ~= nil then add(opts.reachLabel or L('requiemReach'), fmt(st.logicalReach)) end
        end
    elseif Armor.objectIsInstance(item) and I.Combat and type(I.Combat.getRequiemArmorDisplayStats) == 'function' then
        local ok, st = pcall(I.Combat.getRequiemArmorDisplayStats, item, self)
        if ok and st and st.armorRating ~= nil then add(opts.armorLabel or L('requiemArmorRating'), fmt(st.armorRating*(opts.armorMultiplier or 1))) end
    else
        local q = tonumber(rec.quality)
        if q ~= nil then add(opts.qualityLabel or L('ItemPickerQuality'), fmt(q)) end
    end

    for _, row in ipairs(opts.rows or {}) do rows[#rows+1] = row end
    local itemArt=require('scripts.Requiem.potion_icon')
    local base=opts.icon or itemArt.base(item,rec)
    local effectIcons=opts.effectIcons
    if not opts.icon and base~=rec.icon then effectIcons=effectIcons or itemArt.effects(item,rec) end
    return {
        title=opts.title or tostring(rec.name or item.recordId or '?'),
        subtitle=opts.subtitle,
        icon=base, effectIcons=effectIcons,
        rows=rows,
        width=opts.width,
        footer=opts.footer,
    }
end


local function recordById(recordId)
    local id = tostring(recordId or '')
    if id == '' then return nil, nil end
    local candidates = {
        { kind='weapon', type=Weapon },
        { kind='armor', type=Armor },
        { kind='clothing', type=types.Clothing },
        { kind='ingredient', type=types.Ingredient },
        { kind='misc', type=types.Miscellaneous },
        { kind='lockpick', type=types.Lockpick },
        { kind='probe', type=types.Probe },
        { kind='repair', type=types.Repair },
        { kind='apparatus', type=types.Apparatus },
        { kind='potion', type=types.Potion },
    }
    for _, entry in ipairs(candidates) do
        if entry.type and entry.type.record then
            local ok, rec = pcall(entry.type.record, id)
            if ok and rec then return rec, entry.kind end
        end
    end
    return nil, nil
end

function M.recordInfo(recordId)
    return recordById(recordId)
end

-- Tooltip counterpart for recipe/result previews where no live inventory object
-- exists yet. Combat APIs accept record IDs, so the projected item uses the same
-- authoritative Requiem weapon/armor numbers as Inventory Extender.
function M.recordTooltipSpec(recordId, opts)
    opts = opts or {}
    local rec, kind = recordById(recordId)
    if not rec then return { title=tostring(opts.title or recordId or '?'), rows=opts.rows or {} } end
    if opts.weaponSummary and kind == 'weapon' then return weaponSummarySpec(tostring(recordId), rec, opts) end
    local rows = {}
    local function add(label, value, icon, color)
        if value == nil or tostring(value) == '' then return end
        rows[#rows+1] = { label=label, value=value, icon=icon, color=color }
    end
    local metaIcons=metadataIcons()
    local weight = tonumber(rec.weight)
    local value = tonumber(rec.value)
    if kind == 'weapon' or kind == 'armor' or kind == 'clothing' then
        weight = tonumber(equipmentStats.getLogicalWeight(tostring(recordId))) or weight
        value = tonumber(equipmentStats.getRequiemValue(tostring(recordId))) or value
    end
    if weight ~= nil then add(opts.weightLabel or L('requiemWeight'), formatWeight(weight), opts.weightIcon or metaIcons.weight) end
    if value ~= nil then add(opts.valueLabel or L('ItemPickerValue'), fmt(value), opts.valueIcon or metaIcons.value) end

    if kind == 'weapon' and I.Combat and type(I.Combat.getRequiemWeaponDisplayStats) == 'function' then
        local ok, st = pcall(I.Combat.getRequiemWeaponDisplayStats, tostring(recordId), self)
        if ok and st then
            if st.mode == 'melee' and st.directionalDamage then
                local function pair(d) return d and (fmt(d.normal) .. ' / ' .. fmt(d.power)) or nil end
                add(opts.chopLabel or L('requiemDamageChop'), pair(st.directionalDamage.chop))
                add(opts.slashLabel or L('requiemDamageSlash'), pair(st.directionalDamage.slash))
                add(opts.thrustLabel or L('requiemDamageThrust'), pair(st.directionalDamage.thrust))
            elseif st.minDamage ~= nil then
                add(opts.damageLabel or L('requiemDamage'), fmt(st.minDamage) .. (math.abs(num(st.maxDamage)-num(st.minDamage)) > 0.01 and (' - ' .. fmt(st.maxDamage)) or ''))
            end
            if st.logicalReach ~= nil then add(opts.reachLabel or L('requiemReach'), fmt(st.logicalReach)) end
        end
    elseif kind == 'armor' and I.Combat and type(I.Combat.getRequiemArmorDisplayStats) == 'function' then
        local ok, st = pcall(I.Combat.getRequiemArmorDisplayStats, tostring(recordId), self)
        if ok and st and st.armorRating ~= nil then add(opts.armorLabel or L('requiemArmorRating'), fmt(st.armorRating)) end
    else
        local q = tonumber(rec.quality)
        if q ~= nil then add(opts.qualityLabel or L('ItemPickerQuality'), fmt(q)) end
    end
    for _, row in ipairs(opts.rows or {}) do rows[#rows+1] = row end
    return {
        title=opts.title or tostring(rec.name or recordId or '?'),
        subtitle=opts.subtitle, icon=opts.icon or rec.icon, rows=rows, width=opts.width, footer=opts.footer,
    }
end

function M.texture(path)
    if type(path) ~= 'string' then return path end
    path = tostring(path or '')
    if path == '' then return nil end
    if cache[path] then return cache[path] end
    local ok, resource = pcall(ui.texture, { path=path })
    if not ok or not resource then return nil end
    cache[path] = resource
    return resource
end

function M.selectionAccent(selected, height, opts)
    opts = opts or {}
    local inset = tonumber(opts.inset) or 5
    return {
        type = ui.TYPE.Image,
        props = {
            position = util.vector2(tonumber(opts.x) or 1, inset),
            size = util.vector2(tonumber(opts.width) or 2, math.max(1, (tonumber(height) or 30) - inset * 2)),
            resource = WHITE,
            color = opts.color or M.accentColor,
            alpha = selected and (tonumber(opts.alpha) or 0.95) or 0.0,
            propagateEvents = true,
        },
    }
end

function M.selectionSlot(inner, width, height, selected, onClick, insetX, insetY)
    insetX, insetY = insetX or 4, insetY or 3
    local events = nil
    if onClick then
        events = { mouseClick=async:callback(function() onClick(); return false end) }
    end
    inner.props = inner.props or {}
    inner.props.position = util.vector2(insetX, insetY)
    return {
        type = ui.TYPE.Container,
        props = { size=util.vector2(width,height), propagateEvents=false },
        events = events,
        content = ui.content({ inner, M.selectionAccent(selected, math.max(1,height-2)) }),
    }
end

-- Current page title stays centered, with the same background as its page,
-- between smaller, clickable neighbor names on the surrounding window surface.
-- Closed toggle segments are for modes which do not switch pages (e.g. brewing).
-- showAll keeps the page styling but displays every page for direct selection.
-- The caller retains state/transaction guards; this helper owns no input state.
function M.sectionTabs(opts)
    opts = opts or {}
    local tabs = opts.tabs or {}
    local width, height, gap = opts.width or 650, opts.height or 40, opts.gap or 8
    local cfg = ((balance or {}).uiPresentation or {}).sectionTabs or {}
    local activeAlpha = tonumber(cfg.activeAlpha) or 0.18
    local inactiveAlpha = tonumber(cfg.inactiveAlpha) or 0.08
    local borderAlpha = tonumber(cfg.borderAlpha) or 0.45
    local activeBorderAlpha = tonumber(cfg.activeBorderAlpha) or 0.95
    local toggle = opts.variant == 'toggle'
    local showAll = opts.showAll == true
    local activeTextSize = tonumber(opts.textSize) or tonumber(cfg.activeTextSize) or 17
    local neighborTextSize = tonumber(opts.neighborTextSize) or tonumber(cfg.neighborTextSize) or 14
    local name = opts.name or 'sectionTabs'
    local children = {}
    local function edge(edgeName, x, y, w, h, alpha)
        return {type=ui.TYPE.Image,name=edgeName,
            props={position=util.vector2(x,y),size=util.vector2(w,h),
                resource=WHITE,color=M.accentColor,alpha=alpha,propagateEvents=true}}
    end
    local function addEntry(tab, slot, slotCount)
        local id = tab.id
        local active = id == opts.active
        local enabled = opts.enabled ~= false and tab.enabled ~= false
            and (not opts.available or opts.available[id] == true)
        local tabName = name .. '.' .. tostring(id)
        local tabWidth = (width - gap * (slotCount - 1)) / slotCount
        local tabX = (slot-1)*(tabWidth+gap)
        -- Narrow companion panes may reserve more space for the centered title.
        -- Defaults and toggle segments keep their existing equal-width geometry.
        if not toggle and not showAll and tonumber(opts.activeWidth) and slotCount==3 then
            local centerWidth=math.max(1,math.min(tonumber(opts.activeWidth),width-2*gap-2))
            local sideWidth=(width-2*gap-centerWidth)/2
            tabWidth=slot==2 and centerWidth or sideWidth
            tabX=slot==1 and 0 or slot==2 and sideWidth+gap or sideWidth+centerWidth+2*gap
        end
        local labelPadding=math.max(0,math.min(tonumber(opts.labelPadding) or 8,tabWidth/2))
        local outlineAlpha = active and activeBorderAlpha or borderAlpha
        local textSize = toggle and (opts.textSize or 15) or active and activeTextSize or neighborTextSize
        local content = {
            {type=ui.TYPE.Text,template=I.MWUI.templates.textHeader,
                props={position=util.vector2(labelPadding,0),size=util.vector2(tabWidth-2*labelPadding,height),
                    text=M.cleanDisplayText(tab.label or id),textSize=textSize,
                    textColor=not enabled and M.disabledTextColor or active and M.selectedTextColor
                        or not toggle and M.disabledTextColor or nil,
                    textAlignH=ui.ALIGNMENT.Center,textAlignV=ui.ALIGNMENT.Center,
                    autoSize=false,multiline=true,wordWrap=true,textShadow=true,propagateEvents=true}},
        }
        if opts.icons then
            local icon = M.texture(tab.icon)
            if icon then
                local side=math.max(1,math.min(30,tabWidth-3,height-4))
                content[1]={name=tabName..'.icon',type=ui.TYPE.Image,props={
                    position=util.vector2((tabWidth-side)/2,(height-side)/2),size=util.vector2(side,side),
                    resource=icon,color=not enabled and M.disabledTextColor or active and M.accentColor or M.selectedTextColor,
                    alpha=not enabled and .45 or active and 1 or .80,propagateEvents=true}}
            end
            if active and enabled then content[#content+1]=edge(tabName..'.active',0,height-2,tabWidth,2,activeBorderAlpha) end
        end
        if toggle then
            content[#content+1] = edge(tabName..'.topEdge',0,0,tabWidth,1,outlineAlpha)
            content[#content+1] = edge(tabName..'.leftEdge',0,1,1,height-1,outlineAlpha)
            content[#content+1] = edge(tabName..'.rightEdge',tabWidth-1,1,1,height-1,outlineAlpha)
            content[#content+1] = edge(tabName..'.pageEdge',0,height-1,tabWidth,1,outlineAlpha)
        end
        children[#children + 1] = {
            type = opts.icons and ui.TYPE.Widget or ui.TYPE.Container,
            name = tabName,
            template = toggle and uiStyle.flatPanelTemplate {
                alpha = active and activeAlpha or inactiveAlpha,
                color = active and M.accentColor or nil, padding = 0,
            } or active and uiStyle.flatPanelTemplate {
                alpha = M.selectionAreaAlpha(), padding = 0, fixed=opts.icons,
            } or nil,
            props = {position=util.vector2(tabX,0),
                size=util.vector2(tabWidth,height),propagateEvents=false},
            content = ui.content(content),
            events = {mouseClick=async:callback(function(event)
                if event and event.button and event.button ~= 1 then return false end
                if enabled and (not active or opts.selectActive) and type(opts.onSelect)=='function' then opts.onSelect(id) end
                return false
            end)},
        }
        if opts.onHover then
            local entry=children[#children]
            entry.events.mouseMove=async:callback(function() opts.onHover(id,true,tab.label);return false end)
            entry.events.focusLoss=async:callback(function() opts.onHover(id,false,tab.label);return false end)
        end
    end
    if toggle or showAll then
        for index, tab in ipairs(tabs) do addEntry(tab,index,#tabs) end
    elseif #tabs > 0 then
        local current = 1
        for index, tab in ipairs(tabs) do
            if tab.id == opts.active then current = index; break end
        end
        -- Two pages have one distinct neighbor; don't duplicate its label.
        if #tabs > 2 then addEntry(tabs[(current-2) % #tabs+1],1,3)
        elseif #tabs == 2 and current == 2 then addEntry(tabs[1],1,3) end
        addEntry(tabs[current],2,3)
        if #tabs > 2 then addEntry(tabs[current % #tabs+1],3,3)
        elseif #tabs == 2 and current == 1 then addEntry(tabs[2],3,3) end
    end
    return {type=ui.TYPE.Container,name=name,
        props={size=util.vector2(width,height),propagateEvents=false},
        content=ui.content(children)}
end

function M.iconBadge(resource, label, size, opts)
    opts = opts or {}
    size = size or 34
    resource = M.texture(resource)
    local children = {}
    if resource then
        children[#children+1] = {
            type=ui.TYPE.Image,
            props={position=util.vector2(3,3),size=util.vector2(size-6,size-6),resource=resource,propagateEvents=true},
        }
    end
    children[#children+1] = {
        type=ui.TYPE.Text,
        template=I.MWUI.templates.textHeader,
        props={
            position=util.vector2(0,size-15),size=util.vector2(size,15),autoSize=false,
            text=tostring(label or ''),textSize=10,textAlignH=ui.ALIGNMENT.End,
            textAlignV=ui.ALIGNMENT.Center,textShadow=true,propagateEvents=true,
        },
    }
    return {
        type=ui.TYPE.Container,
        template=opts.boxed == false and nil or I.MWUI.templates.box,
        props={size=util.vector2(size,size),propagateEvents=false},
        content=ui.content(children),
    }
end

-- Compact icon/name/detail row. This is the canonical single-item picker row.
-- Rich callers can still use selectionSlot directly when they need extra columns.
function M.itemRow(opts)
    opts = opts or {}
    local width = tonumber(opts.width) or 340
    local height = tonumber(opts.height) or 50
    local iconSize = tonumber(opts.iconSize) or math.min(42, height - 8)
    local iconX = 5
    local artWidth = iconSize
    local rightWidth = tonumber(opts.rightWidth) or 0
    local selected = opts.selected == true
    local style = availabilityStyle(opts)
    local markerWidth = style.known and (style.markerSize + style.markerGap) or 0
    local titleColor = style.color or opts.titleColor
    local detailColor = style.color or opts.detailColor
    local rightColor = style.color or opts.rightTextColor
    local resource = M.texture(opts.icon)
    local children = {}

    if resource then
        children[#children+1] = {
            type=ui.TYPE.Image,
            props={position=util.vector2(iconX,math.floor((height-iconSize)/2)),size=util.vector2(iconSize,iconSize),resource=resource,alpha=style.iconAlpha,propagateEvents=true},
        }
        if opts.effectIcons then
            artWidth=require('scripts.Requiem.potion_icon').overlay(children,opts.effectIcons,iconX,
                math.floor((height-iconSize)/2),iconSize,M.texture,(width-rightWidth-markerWidth-16)*.45,3)
        end
    end
    local textX = iconX + artWidth + 8
    local textWidth = math.max(30, width - textX - 8 - rightWidth - markerWidth)
    children[#children+1] = {
        type=ui.TYPE.Text,
        template=I.MWUI.templates.textNormal,
        props={position=util.vector2(textX,4),size=util.vector2(textWidth,math.max(18,math.floor(height*0.48))),autoSize=false,
            text=M.cleanDisplayText(opts.title),multiline=opts.wrapTitle==true,wordWrap=opts.wrapTitle==true,textColor=titleColor,textSize=tonumber(opts.titleSize) or 14,
            textAlignH=ui.ALIGNMENT.Start,textAlignV=ui.ALIGNMENT.Center,textShadow=true,propagateEvents=true},
    }
    if opts.detail ~= nil and tostring(opts.detail) ~= '' then
        children[#children+1] = {
            type=ui.TYPE.Text,
            template=I.MWUI.templates.textNormal,
            props={position=util.vector2(textX,math.floor(height*0.48)),size=util.vector2(textWidth,math.max(16,height-math.floor(height*0.48)-3)),autoSize=false,
                text=M.cleanDisplayText(opts.detail),multiline=opts.wrapDetail==true,wordWrap=opts.wrapDetail==true,textColor=detailColor,textSize=tonumber(opts.detailSize) or 12,
                textAlignH=ui.ALIGNMENT.Start,textAlignV=ui.ALIGNMENT.Center,textShadow=true,propagateEvents=true},
        }
    end
    if opts.rightText and rightWidth > 0 then
        children[#children+1] = {
            type=ui.TYPE.Text,
            template=I.MWUI.templates.textNormal,
            props={position=util.vector2(width-rightWidth-markerWidth-4,0),size=util.vector2(rightWidth,height),autoSize=false,
                text=M.cleanDisplayText(opts.rightText),textColor=rightColor,textSize=tonumber(opts.rightTextSize) or 12,
                textAlignH=ui.ALIGNMENT.End,textAlignV=ui.ALIGNMENT.Center,textShadow=true,propagateEvents=true},
        }
    end
    if style.known then children[#children+1] = availabilityMarker(style,width-style.markerSize-4,height) end
    -- Mouse selection and keyboard focus share the original left stripe.
    -- Focus remains separate from multi-selection and availability colors.
    children[#children+1] = M.selectionAccent(selected or opts.keyboardFocused==true, height)

    local events = {}
    if opts.onClick then
        events.mouseClick=async:callback(function() opts.onClick(); return false end)
    end
    if opts.tooltipSpec or opts.item then
        local owner = {}
        events.mouseMove=async:callback(function(event)
            local spec = opts.tooltipSpec
            if type(spec) == 'function' then spec = spec() end
            if not spec and opts.item then spec = M.itemTooltipSpec(opts.item, opts.tooltipOptions or {}) end
            if spec then M.showTooltip(opts.tooltipKey or (opts.item and (opts.item.id or opts.item.recordId)) or opts.title, event and event.position, spec, owner) end
            return false
        end)
        events.focusLoss=async:callback(function()
            if tooltipOwner == owner then M.hideTooltip() end
            return false
        end)
    end
    if next(events) == nil then events = nil end
    return {type=ui.TYPE.Container,props={size=util.vector2(width,height),propagateEvents=false},events=events,content=ui.content(children)}
end


-- Crafting results stay visible. Only the scrollbar accepts input.
-- Reserve a real reading area before assigning spare height to the item list.
-- Keep the old minimum on small layers; native scrolling still reaches longer text.
function M.readingHeight(available, reserved, minimum, preferred)
    return math.max(minimum or 80,math.min(preferred or 260,math.floor(available-reserved)))
end

function M.resultCard(spec, opts)
    spec = spec or {}
    opts = opts or {}
    local width = tonumber(opts.width) or 650
    local height = tonumber(opts.height) or 64
    local style=availabilityStyle(opts)
    local markerWidth=style.known and style.markerSize+style.markerGap or 0
    local lines,sections={},{}
    local function add(line,color)
        line=M.cleanDisplayText(line)
        lines[#lines+1]=line
        sections[#sections+1]={text=line,color=style.color or color,after='\n'}
    end
    if spec.subtitle and spec.subtitle~='' then add(spec.subtitle) end
    for _,row in ipairs(spec.rows or {}) do
        local label=tostring(row.label or '')
        local value=tostring(row.value or '')
        add(label~='' and value~='' and (label..': '..value) or (label..value),row.color)
    end
    local children={}
    require('scripts.Requiem.item_detail_card').append(children,{
        title=M.cleanDisplayText(spec.title),icon=spec.icon,effectIcons=spec.effectIcons,charge=spec.charge,detail=table.concat(lines,'\n'),
    },4,0,width-8-markerWidth,height,24,{iconAlpha=style.iconAlpha,color=style.color,sections=sections,update=opts.update})
    if style.known then children[#children+1]=availabilityMarker(style,width-style.markerSize-4,height) end
    return {type=ui.TYPE.Widget,props={size=util.vector2(width,height),propagateEvents=true},content=ui.content(children)}
end

-- Shared selection overlay: its alpha composes over the outer window's fill.
-- Keep the resulting contrast moderate, without changing text/icon opacity.
function M.selectionAreaAlpha()
    local uiCfg = (balance or {}).uiPresentation or {}
    return tonumber(uiCfg.itemPickerAreaAlpha) or 0.50
end

function M.area(content, width, height, opts)
    opts = opts or {}
    local alpha = tonumber(opts.alpha)
    if alpha == nil then alpha = M.selectionAreaAlpha() end
    local padding = opts.padding or {left=8,right=8,top=7,bottom=7}
    return {
        type=ui.TYPE.Container,
        template=uiStyle.flatPanelTemplate { alpha=alpha, padding=padding },
        props={autoSize=false,size=util.vector2(width,height),propagateEvents=false},
        content=ui.content(content or {}),
    }
end

if requiemDebugEnabled() then print('[Requiem:ItemPicker] READY | independent availability markers + dimmed unavailable icons + persistent disabled-row gray + mouse-wheel list scrolling + inline result cards + close-safe tooltip lifecycle + HARD fixed-window shell + unified scrollbar + IE-style source tooltips') end

return M
