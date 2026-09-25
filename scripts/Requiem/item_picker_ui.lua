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

local M = {}
local cache = {}
local WHITE = ui.texture { path='white' }
local tooltipElement = nil
local tooltipKey = nil

local Actor, Item, Weapon, Armor = types.Actor, types.Item, types.Weapon, types.Armor
local L = core.l10n('Requiem')

M.accentColor = util.color.rgb(0.72, 0.62, 0.40)
M.selectedTextColor = util.color.rgb(0.93, 0.89, 0.79)
M.disabledTextColor = util.color.rgb(0.58, 0.58, 0.58)


-- Unified Requiem vertical scrollbar. Alchemy, crafting, tempering and
-- disenchanting all use this exact component so interaction/visuals stay
-- consistent across item-list windows.
local SCROLL_TEXTURE = ui.texture { path='textures/Requiem/white.png' }

function M.verticalScrollbar(opts)
    opts = opts or {}
    local width = tonumber(opts.width) or 22
    local totalHeight = tonumber(opts.height) or 244
    local arrowH = tonumber(opts.arrowHeight) or 24
    local totalRows = math.max(0, math.floor(tonumber(opts.totalRows) or 0))
    local visibleRows = math.max(1, math.floor(tonumber(opts.visibleRows) or 1))
    local maxOffset = math.max(0, math.floor(tonumber(opts.maxOffset) or math.max(0, totalRows-visibleRows)))
    local offset = math.max(0, math.min(math.floor(tonumber(opts.offset) or 0), maxOffset))
    local onOffsetChanged = opts.onOffsetChanged
    local trackH = math.max(8, totalHeight - (arrowH * 2) - 4)
    local thumbH = trackH
    local thumbY = arrowH + 2
    if totalRows > visibleRows and maxOffset > 0 then
        thumbH = math.max(28, math.floor(trackH * (visibleRows / totalRows) + 0.5))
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
            events={mouseClick=async:callback(function() setOffset(offset+delta); return false end)},
        }
    end
    local trackChildren = {
        {type=ui.TYPE.Image,props={position=util.vector2(7,0),size=util.vector2(8,trackH),resource=SCROLL_TEXTURE,color=M.accentColor,alpha=0.16,propagateEvents=true}},
        {type=ui.TYPE.Image,props={position=util.vector2(5,thumbY-(arrowH+2)),size=util.vector2(12,thumbH),resource=SCROLL_TEXTURE,color=M.accentColor,alpha=0.72,propagateEvents=true}},
    }
    local function scrollFromPointer(event)
        if maxOffset <= 0 or not event or not event.offset then return end
        local usable = math.max(1, trackH-thumbH)
        local y = math.max(0, math.min(trackH-thumbH, (tonumber(event.offset.y) or 0) - (thumbH/2)))
        setOffset(math.floor((y/usable)*maxOffset + 0.5))
    end
    local track = {
        type=ui.TYPE.Container,props={size=util.vector2(width,trackH),propagateEvents=false},content=ui.content(trackChildren),
        events={
            mousePress=async:callback(function(event) scrollFromPointer(event); return false end),
            mouseMove=async:callback(function(event) if event and event.button==1 then scrollFromPointer(event) end; return false end),
        },
    }
    return {
        type=ui.TYPE.Flex,
        props={autoSize=false,horizontal=false,gap=2,size=util.vector2(width,totalHeight),align=ui.ALIGNMENT.Center,arrange=ui.ALIGNMENT.Start},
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
    return {
        layer=opts.layer or 'Windows',
        type=ui.TYPE.Container,
        template=uiStyle.flatPanelTemplate { alpha=opts.alpha or uiStyle.flatPanelAlpha(), padding=2 },
        props={
            autoSize=false,
            relativePosition=opts.relativePosition or util.vector2(0.5,0.5),
            anchor=opts.anchor or util.vector2(0.5,0.5),
            size=util.vector2(width,height),
            propagateEvents=false,
        },
        content=ui.content({
            {
                type=ui.TYPE.Container,
                template=uiStyle.flatPanelTemplate { alpha=0.0, padding=pad },
                props={ autoSize=false, size=util.vector2(width-4,height-4), propagateEvents=false },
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

local function tooltipPosition(mousePos, width, height)
    local screen = ui.screenSize()
    local mx = mousePos and mousePos.x or screen.x * 0.5
    local my = mousePos and mousePos.y or screen.y * 0.5
    local x, y = mx + 18, my + 18
    if x + width > screen.x - 8 then x = math.max(8, mx - width - 18) end
    if y + height > screen.y - 8 then y = math.max(8, screen.y - height - 8) end
    return util.vector2(x, y)
end

function M.hideTooltip()
    if tooltipElement then tooltipElement:destroy(); tooltipElement = nil end
    tooltipKey = nil
end

local function tooltipText(text, width, height, header, color)
    return {
        type=ui.TYPE.Text,
        template=ieTemplate(header and 'textHeader' or 'textNormal', header and I.MWUI.templates.textHeader or I.MWUI.templates.textNormal),
        props={
            text=tostring(text or ''), autoSize=false, size=util.vector2(width,height),
            textSize=header and 15 or 13, textColor=color, textShadow=true,
            textAlignH=ui.ALIGNMENT.Start, textAlignV=ui.ALIGNMENT.Center, propagateEvents=true,
        },
    }
end

-- Shared hover tooltip used by item-picker rows. Text uses Inventory Extender's
-- own BASE templates when its API is present, so picker tooltips visually track IE.
function M.showTooltip(key, mousePos, spec)
    spec = spec or {}
    key = tostring(key or spec.title or 'item')
    local width = tonumber(spec.width) or 390
    local rows = spec.rows or {}
    local rowH = tonumber(spec.rowHeight) or 24
    local headerH = spec.icon and 58 or 34
    local footerH = spec.footer and 28 or 0
    local height = math.max(74, headerH + #rows * rowH + footerH + 18)
    local pos = tooltipPosition(mousePos, width, height)
    if tooltipElement and tooltipKey == key then
        tooltipElement.layout.props.position = pos
        tooltipElement:update()
        return
    end
    M.hideTooltip()
    tooltipKey = key

    local content = {}
    local titleX = 8
    if spec.icon then
        local icon = M.texture(spec.icon)
        if icon then
            content[#content+1] = { type=ui.TYPE.Image, props={position=util.vector2(8,7),size=util.vector2(44,44),resource=icon,propagateEvents=true} }
            titleX = 60
        end
    end
    content[#content+1] = tooltipText(spec.title or '', width-titleX-10, 25, true, spec.titleColor)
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
    if spec.footer and tostring(spec.footer) ~= '' then
        content[#content+1] = tooltipText(spec.footer, width-20, footerH, false, spec.footerColor)
        content[#content].props.position = util.vector2(10, y+2)
    end

    local layout = {
        layer='Windows', type=ui.TYPE.Container,
        template=uiStyle.flatPanelTemplate { alpha=0.96, padding=2 },
        props={position=pos,size=util.vector2(width,height),propagateEvents=false},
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

function M.itemTooltipSpec(item, opts)
    opts = opts or {}
    local rec = recordFor(item)
    if not rec then return { title=tostring(opts.title or '?'), rows=opts.rows or {} } end
    local rows = {}
    local function add(label, value, icon, color)
        if value == nil or tostring(value) == '' then return end
        rows[#rows+1] = { label=label, value=value, icon=icon, color=color }
    end

    local metaIcons=metadataIcons()
    local weight = tonumber(rec.weight)
    local value = tonumber(rec.value)
    if Weapon.objectIsInstance(item) or Armor.objectIsInstance(item) then
        weight = tonumber(equipmentStats.getLogicalWeight(item)) or weight
        value = tonumber(equipmentStats.getRequiemValue(item)) or value
    end
    if weight ~= nil then add(opts.weightLabel or L('requiemWeight'), fmt(weight), opts.weightIcon or metaIcons.weight) end
    if value ~= nil then add(opts.valueLabel or L('ItemPickerValue'), fmt(value), opts.valueIcon or metaIcons.value) end

    local okData, itemData = pcall(Item.itemData, item)
    local condition = okData and itemData and tonumber(itemData.condition) or nil
    local maxCondition = tonumber(rec.health) or tonumber(rec.uses)
    if condition ~= nil and maxCondition and maxCondition > 0 then
        add(opts.conditionLabel or L('ItemPickerCondition'), fmt(condition) .. ' / ' .. fmt(maxCondition))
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
        if ok and st and st.armorRating ~= nil then add(opts.armorLabel or L('requiemArmorRating'), fmt(st.armorRating)) end
    else
        local q = tonumber(rec.quality)
        if q ~= nil then add(opts.qualityLabel or L('ItemPickerQuality'), fmt(q)) end
    end

    for _, row in ipairs(opts.rows or {}) do rows[#rows+1] = row end
    return {
        title=opts.title or tostring(rec.name or item.recordId or '?'),
        subtitle=opts.subtitle,
        icon=opts.icon or rec.icon,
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
    local rows = {}
    local function add(label, value, icon, color)
        if value == nil or tostring(value) == '' then return end
        rows[#rows+1] = { label=label, value=value, icon=icon, color=color }
    end
    local metaIcons=metadataIcons()
    local weight = tonumber(rec.weight)
    local value = tonumber(rec.value)
    if kind == 'weapon' or kind == 'armor' then
        weight = tonumber(equipmentStats.getLogicalWeight(tostring(recordId))) or weight
        value = tonumber(equipmentStats.getRequiemValue(tostring(recordId))) or value
    end
    if weight ~= nil then add(opts.weightLabel or L('requiemWeight'), fmt(weight), opts.weightIcon or metaIcons.weight) end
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
    local textX = iconX + iconSize + 8
    local rightWidth = tonumber(opts.rightWidth) or 0
    local textWidth = math.max(30, width - textX - 8 - rightWidth)
    local selected = opts.selected == true
    local disabled = opts.disabled == true
    local disabledColor = opts.disabledColor or M.disabledTextColor
    local titleColor = disabled and disabledColor or (selected and M.selectedTextColor or opts.titleColor)
    local detailColor = disabled and disabledColor or (selected and M.selectedTextColor or opts.detailColor)
    local rightColor = disabled and disabledColor or (selected and M.selectedTextColor or opts.rightTextColor)
    local resource = M.texture(opts.icon)
    local children = {}

    if resource then
        children[#children+1] = {
            type=ui.TYPE.Image,
            props={position=util.vector2(iconX,math.floor((height-iconSize)/2)),size=util.vector2(iconSize,iconSize),resource=resource,propagateEvents=true},
        }
    end
    children[#children+1] = {
        type=ui.TYPE.Text,
        template=I.MWUI.templates.textNormal,
        props={position=util.vector2(textX,4),size=util.vector2(textWidth,math.max(18,math.floor(height*0.48))),autoSize=false,
            text=tostring(opts.title or ''),textColor=titleColor,textSize=tonumber(opts.titleSize) or 14,
            textAlignH=ui.ALIGNMENT.Start,textAlignV=ui.ALIGNMENT.Center,textShadow=true,propagateEvents=true},
    }
    if opts.detail ~= nil and tostring(opts.detail) ~= '' then
        children[#children+1] = {
            type=ui.TYPE.Text,
            template=I.MWUI.templates.textNormal,
            props={position=util.vector2(textX,math.floor(height*0.48)),size=util.vector2(textWidth,math.max(16,height-math.floor(height*0.48)-3)),autoSize=false,
                text=tostring(opts.detail),textColor=detailColor,textSize=tonumber(opts.detailSize) or 12,
                textAlignH=ui.ALIGNMENT.Start,textAlignV=ui.ALIGNMENT.Center,textShadow=true,propagateEvents=true},
        }
    end
    if opts.rightText and rightWidth > 0 then
        children[#children+1] = {
            type=ui.TYPE.Text,
            template=I.MWUI.templates.textNormal,
            props={position=util.vector2(width-rightWidth-4,0),size=util.vector2(rightWidth,height),autoSize=false,
                text=tostring(opts.rightText),textColor=rightColor,textSize=tonumber(opts.rightTextSize) or 12,
                textAlignH=ui.ALIGNMENT.End,textAlignV=ui.ALIGNMENT.Center,textShadow=true,propagateEvents=true},
        }
    end
    children[#children+1] = M.selectionAccent(selected, height)

    local events = {}
    if opts.onClick then
        events.mouseClick=async:callback(function() opts.onClick(); return false end)
    end
    if opts.tooltipSpec or opts.item then
        events.mouseMove=async:callback(function(event)
            local spec = opts.tooltipSpec
            if type(spec) == 'function' then spec = spec() end
            if not spec and opts.item then spec = M.itemTooltipSpec(opts.item, opts.tooltipOptions or {}) end
            if spec then M.showTooltip(opts.tooltipKey or (opts.item and (opts.item.id or opts.item.recordId)) or opts.title, event and event.position, spec) end
            return false
        end)
        events.focusLoss=async:callback(function() M.hideTooltip(); return false end)
    end
    if next(events) == nil then events = nil end
    return {type=ui.TYPE.Container,props={size=util.vector2(width,height),propagateEvents=false},events=events,content=ui.content(children)}
end


-- Result previews are intentionally non-interactive. Unlike source items/materials,
-- the finished item must expose its useful characteristics without requiring hover.
function M.resultCard(spec, opts)
    spec = spec or {}
    opts = opts or {}
    local width = tonumber(opts.width) or 650
    local height = tonumber(opts.height) or 64
    local iconSize = tonumber(opts.iconSize) or 44
    local leftWidth = tonumber(opts.leftWidth) or 304
    local iconX = 5
    local titleX = iconX
    local children = {}
    local resource = M.texture(spec.icon or opts.icon)
    if resource then
        children[#children+1] = {
            type=ui.TYPE.Image,
            props={position=util.vector2(iconX,math.floor((height-iconSize)/2)),size=util.vector2(iconSize,iconSize),resource=resource,propagateEvents=true},
        }
        titleX = iconX + iconSize + 8
    end
    local titleWidth = math.max(80, leftWidth - titleX - 6)
    children[#children+1] = {
        type=ui.TYPE.Text,
        template=I.MWUI.templates.textNormal,
        props={position=util.vector2(titleX,4),size=util.vector2(titleWidth,24),autoSize=false,
            text=tostring(spec.title or opts.title or ''),textSize=tonumber(opts.titleSize) or 14,
            textAlignH=ui.ALIGNMENT.Start,textAlignV=ui.ALIGNMENT.Center,textShadow=true,propagateEvents=true},
    }
    local sub = opts.detail or spec.subtitle or opts.subtitle
    if sub and tostring(sub) ~= '' then
        children[#children+1] = {
            type=ui.TYPE.Text,
            template=I.MWUI.templates.textNormal,
            props={position=util.vector2(titleX,28),size=util.vector2(titleWidth,math.max(18,height-31)),autoSize=false,
                text=tostring(sub),textSize=tonumber(opts.detailSize) or 11,
                textAlignH=ui.ALIGNMENT.Start,textAlignV=ui.ALIGNMENT.Start,textShadow=true,propagateEvents=true},
        }
    end

    local rows = spec.rows or {}
    local rowCount = #rows
    if rowCount > 0 then
        local statsX = leftWidth + 4
        local statsWidth = math.max(80, width - statsX - 4)
        local columns = rowCount > 4 and 2 or 1
        local perColumn = math.ceil(rowCount / columns)
        local gap = 8
        local colWidth = math.floor((statsWidth - gap * (columns - 1)) / columns)
        local rowH = math.max(14, math.floor((height - 6) / math.max(1, perColumn)))
        for i, row in ipairs(rows) do
            local col = math.floor((i - 1) / perColumn)
            local line = (i - 1) % perColumn
            local x = statsX + col * (colWidth + gap)
            local y = 3 + line * rowH
            local textX = x
            if row.icon then
                local ri = M.texture(row.icon)
                if ri then
                    local sz = math.max(10, math.min(rowH - 2, 14))
                    children[#children+1] = {type=ui.TYPE.Image,props={position=util.vector2(x,y+1),size=util.vector2(sz,sz),resource=ri,propagateEvents=true}}
                    textX = x + sz + 4
                end
            end
            local label = tostring(row.label or '')
            local value = row.value ~= nil and tostring(row.value) or ''
            local lineText = value ~= '' and (label ~= '' and (label .. ': ' .. value) or value) or label
            children[#children+1] = {
                type=ui.TYPE.Text,
                template=I.MWUI.templates.textNormal,
                props={position=util.vector2(textX,y),size=util.vector2(math.max(30,colWidth-(textX-x)),rowH),autoSize=false,
                    text=lineText,textColor=row.color,textSize=tonumber(opts.statSize) or 11,
                    textAlignH=ui.ALIGNMENT.Start,textAlignV=ui.ALIGNMENT.Center,textShadow=true,propagateEvents=true},
            }
        end
    end
    return {type=ui.TYPE.Container,props={size=util.vector2(width,height),propagateEvents=true},content=ui.content(children)}
end

-- Shared inner selection surface. It intentionally has only a subtle tint; the
-- outer custom window remains responsible for the main background.
function M.area(content, width, height, opts)
    opts = opts or {}
    local uiCfg = (balance or {}).uiPresentation or {}
    local alpha = tonumber(opts.alpha)
    if alpha == nil then alpha = tonumber(uiCfg.itemPickerAreaAlpha) or 0.18 end
    local padding = opts.padding or {left=8,right=8,top=7,bottom=7}
    return {
        type=ui.TYPE.Container,
        template=uiStyle.flatPanelTemplate { alpha=alpha, padding=padding },
        props={autoSize=false,size=util.vector2(width,height),propagateEvents=false},
        content=ui.content(content or {}),
    }
end

if requiemDebugEnabled() then print('[Requiem:ItemPicker] READY | v0.96z81ae | persistent disabled-row gray + mouse-wheel list scrolling + inline result cards + close-safe tooltip lifecycle + HARD fixed-window shell + unified scrollbar + IE-style source tooltips') end

return M
