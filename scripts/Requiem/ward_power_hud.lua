---@omw-context player
-- Morrowind Requiem v0.96z81fa
-- Semi-circular Ward/Reflect power HUD shown above the center reticle while a
-- maintained magical barrier is active.
--
-- WardPower state arrives through a global -> player event bridge. This is
-- intentionally event-based because OpenMW script interfaces are not shared
-- between global and player/local contexts. Future wards can emit the same
-- RequiemWardPowerHudState event and reuse this HUD unchanged.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local ui = require('openmw.ui')
local util = require('openmw.util')
local I = require('openmw.interfaces')
local balance = require('scripts.Requiem.balance_config')

local cfg = ((balance.reflectChannel or {}).wardMeterHud) or {}
local TEXTURE = ui.texture({ path = 'textures/Requiem/white.png' })

local meterElement = nil
local segmentLayouts = {}
local segmentCountCached = nil
local styleKeyCached = nil
local activeStyle = nil
local textures = {}
local lastVisible = nil
local lastLit = nil
local lastNormalized = nil
local state = { active = false, provider = 'none', current = 0.0, maxPower = 0.0, normalized = 0.0, rechargeDelay = 0.0 }
local stateReceived = false
local buildLogged = false

local function number(value, fallback)
    value = tonumber(value)
    if value == nil then return fallback or 0.0 end
    return value
end

local function clamp(value, low, high)
    if value < low then return low end
    if value > high then return high end
    return value
end

local function hudVisible()
    if I.UI and I.UI.isHudVisible then
        local ok, value = pcall(I.UI.isHudVisible)
        if ok and value == false then return false end
    end
    if I.UI and I.UI.getMode then
        local ok, mode = pcall(I.UI.getMode)
        if ok and mode ~= nil then return false end
    end
    return true
end

local function parseColor(hex, fallback)
    local text = tostring(hex or ''):gsub('#', '')
    if text ~= '' then
        local ok, color = pcall(util.color.hex, text)
        if ok and color then return color end
    end
    return fallback
end

local ACTIVE_COLOR = function()
    return parseColor(cfg.activeColor or '886828', util.color.rgb(0.533, 0.408, 0.157))
end

local INACTIVE_COLOR = function()
    return parseColor(cfg.inactiveColor or '886828', util.color.rgb(0.533, 0.408, 0.157))
end

local function findNamedLayout(layout, wanted)
    if type(layout) ~= 'table' then return nil end
    if layout.name == wanted then return layout end
    if layout.content then
        for _, child in pairs(layout.content) do
            local found = findNamedLayout(child, wanted)
            if found then return found end
        end
    end
    return nil
end

local function destroyMeter()
    if meterElement then
        meterElement:destroy()
        meterElement = nil
    end
    segmentLayouts = {}
    segmentCountCached = nil
    styleKeyCached = nil
    activeStyle = nil
    lastVisible = nil
    lastLit = nil
    lastNormalized = nil
end

local function centerStyle()
    local hud = I.RequiemHUD
    if not hud or type(hud.getCenterStyle) ~= 'function' then return nil end
    local ok, style = pcall(hud.getCenterStyle)
    if ok and type(style) == 'table' and type(style.ward) == 'table' then return style.ward end
end

local function styleKey(style)
    if not style then return 'core' end
    local values = {}
    for _, key in ipairs({'width', 'height', 'segmentCount', 'track', 'segmentPrefix', 'color',
        'trackAlpha', 'fillAlpha'}) do
        values[#values + 1] = tostring(style[key])
    end
    return table.concat(values, '|')
end

local function texture(path)
    if not textures[path] then textures[path] = ui.texture({path=path}) end
    return textures[path]
end

local function buildMeter(style, key)
    destroyMeter()

    local dimensions = style or cfg
    local width = math.max(64, math.floor(number(dimensions.width, 124.0) + 0.5))
    local height = math.max(36, math.floor(number(dimensions.height, 72.0) + 0.5))
    local segmentCount = math.max(5, math.floor(number(dimensions.segmentCount, 17.0) + 0.5))
    local segmentSize = math.max(2, math.floor(number(cfg.segmentSize, 6.0) + 0.5))
    local radius = number(cfg.radius, 34.0)
    local centerX = number(cfg.centerX, width * 0.5)
    local centerY = number(cfg.centerY, height - 9.0)
    local startAngle = number(cfg.startAngleDegrees, 180.0)
    local endAngle = number(cfg.endAngleDegrees, 0.0)
    local inactiveAlpha = clamp(number(cfg.inactiveAlpha, 0.22), 0.0, 1.0)

    local children = {}
    if style then
        children[#children + 1] = {
            name = 'wardTrack', type = ui.TYPE.Image,
            props = {size=util.vector2(width, height), resource=texture(style.track),
                color=parseColor(style.color, ACTIVE_COLOR()), alpha=number(style.trackAlpha, 0.25),
                propagateEvents=false},
        }
    end
    for index = 1, segmentCount do
        local t = (segmentCount <= 1) and 0.0 or ((index - 1) / (segmentCount - 1))
        local angle = startAngle + (endAngle - startAngle) * t
        local radians = math.rad(angle)
        local x = centerX + math.cos(radians) * radius - segmentSize * 0.5
        local y = centerY - math.sin(radians) * radius - segmentSize * 0.5
        local props
        if style then
            props = {
                size=util.vector2(width, height),
                resource=texture(style.segmentPrefix .. string.format('%02d.png', index)),
                color=parseColor(style.color, ACTIVE_COLOR()), alpha=0,
                propagateEvents=false,
            }
        else
            props = {
                position=util.vector2(x, y), size=util.vector2(segmentSize, segmentSize),
                resource=TEXTURE, color=INACTIVE_COLOR(), alpha=inactiveAlpha,
                propagateEvents=false,
            }
        end
        children[#children + 1] = {
            name = 'segment' .. tostring(index),
            type = ui.TYPE.Image,
            props = props,
        }
    end
    meterElement = ui.create({
        layer = 'HUD',
        type = ui.TYPE.Container,
        props = {
            relativePosition = util.vector2(number(cfg.relativeX, 0.5), number(cfg.relativeY, 0.5)),
            anchor = util.vector2(0.5, 1.0),
            size = util.vector2(width, height),
            visible = false,
            propagateEvents = false,
        },
        content = ui.content(children),
    })

    segmentCountCached = segmentCount
    styleKeyCached = key
    activeStyle = style
    local found = 0
    for index = 1, segmentCount do
        segmentLayouts[index] = findNamedLayout(meterElement.layout, 'segment' .. tostring(index))
        if segmentLayouts[index] then found = found + 1 end
    end
    if not buildLogged then
        if requiemDebugEnabled() then print(string.format('[Requiem:WardPowerHUD] READY | segments=%d/%d | radius=%.1f | size=%d', found, segmentCount, radius, segmentSize)) end
        buildLogged = true
    end
end

local function ensureMeter()
    local style = centerStyle()
    local wantedCount = math.max(5, math.floor(number((style or cfg).segmentCount, 17.0) + 0.5))
    local key = styleKey(style)
    if not meterElement or segmentCountCached ~= wantedCount or styleKeyCached ~= key then buildMeter(style, key) end
end

local function wardState()
    if not stateReceived then return nil end
    return state
end

local function onWardState(data)
    if type(data) ~= 'table' then return end
    local wasActive = state.active == true
    state.active = data.active == true
    state.provider = tostring(data.provider or 'unknown')
    state.current = math.max(0.0, number(data.current, 0.0))
    state.maxPower = math.max(0.0, number(data.maxPower, 0.0))
    state.normalized = clamp(number(data.normalized, state.maxPower > 0 and state.current / state.maxPower or 0.0), 0.0, 1.0)
    state.rechargeDelay = math.max(0.0, number(data.rechargeDelay, 0.0))
    stateReceived = true
    if wasActive ~= state.active then
        if requiemDebugEnabled() then print(string.format('[Requiem:WardPowerHUD] STATE | active=%s | provider=%s | power=%.1f/%.1f',
            tostring(state.active), state.provider, state.current, state.maxPower)) end
    end
end

local function shouldShow(state)
    if cfg.enabled == false then return false end
    if core.isWorldPaused() then return false end
    if not hudVisible() then return false end
    if type(state) ~= 'table' then return false end
    return state.active == true
end

local function visibleLitCount(normalized, segmentCount)
    normalized = clamp(number(normalized, 0.0), 0.0, 1.0)
    if normalized <= 0.0001 then return 0 end
    return clamp(math.ceil(normalized * segmentCount - 0.0001), 1, segmentCount)
end

local function updateVisibility(visible)
    if not meterElement or lastVisible == visible then return false end
    meterElement.layout.props.visible = visible
    lastVisible = visible
    return true
end

local function updateSegments(normalized)
    local segmentCount = segmentCountCached or 0
    local lit = visibleLitCount(normalized, segmentCount)
    local changed = false
    if lastLit == lit and lastNormalized and math.abs(lastNormalized - normalized) < 0.001 then
        return false
    end

    local activeColor = ACTIVE_COLOR()
    local inactiveColor = INACTIVE_COLOR()
    local activeAlpha = clamp(number(cfg.activeAlpha, 0.95), 0.0, 1.0)
    local inactiveAlpha = clamp(number(cfg.inactiveAlpha, 0.22), 0.0, 1.0)
    if activeStyle then
        activeColor = parseColor(activeStyle.color, activeColor)
        activeAlpha = clamp(number(activeStyle.fillAlpha, 0.95), 0.0, 1.0)
    end

    for index = 1, segmentCount do
        local node = segmentLayouts[index]
        if node and node.props then
            local litNow = index <= lit
            local wantedAlpha = litNow and activeAlpha or inactiveAlpha
            local wantedColor = litNow and activeColor or inactiveColor
            if activeStyle then
                wantedAlpha = activeAlpha * clamp(normalized * segmentCount - index + 1, 0, 1)
                wantedColor = activeColor
            end
            node.props.alpha = wantedAlpha
            node.props.color = wantedColor
            changed = true
        end
    end

    lastLit = lit
    lastNormalized = normalized
    return changed
end

local function onFrame()
    ensureMeter()
    if not meterElement then return end

    local state = wardState()
    local visible = shouldShow(state)
    local changed = updateVisibility(visible)
    if not visible then
        if changed then meterElement:update() end
        return
    end

    local maxPower = math.max(0.0, number(state.maxPower, 0.0))
    local current = clamp(number(state.current, 0.0), 0.0, maxPower > 0.0 and maxPower or math.max(0.0, number(state.current, 0.0)))
    local normalized = state.normalized
    if normalized == nil then
        normalized = (maxPower > 0.0) and (current / maxPower) or 0.0
    end
    normalized = clamp(number(normalized, 0.0), 0.0, 1.0)

    local segmentsChanged = updateSegments(normalized)
    if segmentsChanged or changed then meterElement:update() end
end

local function reset()
    destroyMeter()
    state = { active = false, provider = 'none', current = 0.0, maxPower = 0.0, normalized = 0.0, rechargeDelay = 0.0 }
    stateReceived = false
    buildLogged = false
end

return {
    eventHandlers = {
        RequiemWardPowerHudState = onWardState,
    },
    engineHandlers = {
        onInit = reset,
        onLoad = reset,
        onInactive = reset,
        onFrame = onFrame,
    },
}
