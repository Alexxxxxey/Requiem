---@omw-context player
-- Visual consumer only: the common custom Blind magnitude owns all mechanics.
-- Keep the world darkening below the HUD and independent of engine fades.
local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local ui = require('openmw.ui')
local util = require('openmw.util')
local balance = require('scripts.Requiem.balance_config')

local LAYER = 'RequiemBlindness'
local element, texture
local opacity, target, from, elapsed, duration = 0, 0, 0, 0, 0

local function finite(value)
    return type(value) == 'number' and value == value
        and value ~= math.huge and value ~= -math.huge
end

local function clear()
    if element then pcall(element.destroy, element) end
    element = nil
    opacity, target, from, elapsed, duration = 0, 0, 0, 0, 0
end

local function configuration()
    local blind = balance.illusion and balance.illusion.blindPenalty
    local cfg = blind and blind.playerVisual
    if not cfg or cfg.enabled ~= true or type(blind.effectId) ~= 'string'
        or blind.effectId == '' or not finite(blind.maxPower) or blind.maxPower <= 0
        or not finite(cfg.maxOpacity) or cfg.maxOpacity <= 0 or cfg.maxOpacity >= 1
        or not finite(cfg.powerExponent) or cfg.powerExponent <= 0
        or not finite(cfg.fadeInSeconds) or cfg.fadeInSeconds < 0
        or not finite(cfg.fadeOutSeconds) or cfg.fadeOutSeconds < 0 then return nil end
    return cfg, blind
end

local function magnitude(id)
    local ok, value = pcall(function()
        if types.Actor.isDead(self) then return nil end
        local effects = types.Actor.activeEffects(self)
        if not effects then return nil end
        local effect = effects:getEffect(id)
        if not effect then return 0 end
        return tonumber(effect.magnitude)
    end)
    if not ok or not finite(value) then return nil end
    return math.max(0, value)
end

local function inGameplay()
    local ok, allowed = pcall(function()
        if core.isWorldPaused() then return false end
        return not I.UI or not I.UI.getMode or I.UI.getMode() == nil
    end)
    return ok and allowed == true
end

local function hide()
    if not element or element.layout.props.visible == false then return end
    element.layout.props.visible = false
    if not pcall(element.update, element) then clear() end
end

local function show()
    if not element then
        local ok, created = pcall(function()
            -- Noninteractive layers ignore mouse input even over the whole viewport.
            if not ui.layers.indexOf(LAYER) then
                ui.layers.insertBefore('HUD', LAYER, { interactive = false })
            end
            if not texture then texture = ui.texture({ path = 'textures/Requiem/white.png' }) end
            return ui.create({ layer = LAYER, type = ui.TYPE.Image, props = {
                relativeSize = util.vector2(1, 1),
                resource = texture, color = util.color.rgb(0, 0, 0),
                alpha = opacity, visible = true, propagateEvents = false,
            } })
        end)
        if not ok or not created then clear(); return end
        element = created
        return
    end
    local props = element.layout.props
    if props.alpha == opacity and props.visible == true then return end
    props.alpha, props.visible = opacity, true
    if not pcall(element.update, element) then clear() end
end

local function onFrame(dt)
    local cfg, blind = configuration()
    if not cfg then clear(); return end
    local power = magnitude(blind.effectId)
    -- Unavailable actors/effects and failed queries must never leave a stale veil.
    if power == nil then clear(); return end
    if not inGameplay() then
        if power <= 0 then clear() else hide() end
        return
    end
    local desired = cfg.maxOpacity * math.min(1, power / blind.maxPower) ^ cfg.powerExponent
    if desired ~= target then
        from, target, elapsed = opacity, desired, 0
        duration = desired > opacity and cfg.fadeInSeconds or cfg.fadeOutSeconds
    end
    dt = finite(dt) and math.max(0, dt) or 0
    elapsed = elapsed + dt
    if duration <= 0 or elapsed >= duration then
        opacity = target
    else
        opacity = from + (target - from) * elapsed / duration
    end
    if opacity <= 0 then
        if target <= 0 then clear() end
        return
    end
    show()
end

-- Opacity and UI handles are derived, never serialized. The next frame after
-- loading reads the restored aggregate; it never re-adds or removes its source.
return { engineHandlers = { onFrame = onFrame, onLoad = clear, onInactive = clear } }
