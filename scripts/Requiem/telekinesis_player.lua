---@omw-context player
-- Morrowind Requiem v0.96z81fn
-- Skyrim-like maintained Telekinesis using MaxYari Lua Physics.
--
-- Press/hold OSSC Quick Cast while this spell is selected:
--   1. raycast a portable item under the crosshair;
--   2. item-local Requiem script reads I.LuaPhysics.physicsObject;
--   3. a damped spring impulse pulls the item to a point in front of camera;
--   4. release key => impulses stop => normal physics takes over.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local camera = require('openmw.camera')
local core = require('openmw.core')
local I = require('openmw.interfaces')
local nearby = require('openmw.nearby')
local self = require('openmw.self')
local types = require('openmw.types')
local ui = require('openmw.ui')
local util = require('openmw.util')

local balance = require('scripts.Requiem.balance_config')
local cfg = balance.telekinesis or {}
local Actor = types.Actor
local L = core.l10n('Requiem')
local TAG = '[Requiem:Telekinesis]'

local active = false
local target = nil
local physicsMissingShown = false
local engaged = false
local windupElapsed = 0.0

local ITEM_TYPES = {
    types.Weapon,
    types.Armor,
    types.Clothing,
    types.Potion,
    types.Ingredient,
    types.Miscellaneous,
    types.Book,
    types.Apparatus,
    types.Lockpick,
    types.Probe,
    types.Repair,
    types.Light,
}

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback or 0.0 end
    return v
end

local function validObject(obj)
    if not obj then return false end
    local ok, yes = pcall(function() return obj:isValid() end)
    return ok and yes == true
end

local function objectIsInWorld(obj)
    if not validObject(obj) then return false end
    -- OpenMW 0.51 GameObject references do not expose an isActive() method.
    -- A world item has a cell; an inventory/container item does not.
    local ok, cell = pcall(function() return obj.cell end)
    return ok and cell ~= nil
end

local function isPortableItem(obj)
    if not validObject(obj) then return false end
    for _, itemType in ipairs(ITEM_TYPES) do
        if itemType and type(itemType.objectIsInstance) == 'function' then
            local ok, yes = pcall(itemType.objectIsInstance, obj)
            if ok and yes == true then return true end
        end
    end
    return false
end

local function currentMagicka()
    local stat = Actor.stats.dynamic.magicka(self)
    return stat and number(stat.current, 0.0) or 0.0
end

local function spendMagicka(amount)
    local stat = Actor.stats.dynamic.magicka(self)
    if not stat then return false end
    amount = math.max(0.0, number(amount, 0.0))
    local current = number(stat.current, 0.0)
    if current + 1e-6 < amount then return false end
    stat.current = math.max(0.0, current - amount)
    return true
end

local function cameraRay()
    local okFrom, from = pcall(camera.getPosition)
    if not okFrom or not from then return nil, nil end

    local okDir, direction = pcall(function()
        return camera.viewportToWorldVector(util.vector2(0.5, 0.5)):normalize()
    end)
    if not okDir or not direction then return nil, nil end
    return from, direction
end

local function aimedItem()
    local from, direction = cameraRay()
    if not from then return nil end
    local maxDistance = math.max(50.0, number(cfg.maxGrabDistance, 1800.0))
    local to = from + direction * maxDistance
    local ok, result = pcall(nearby.castRenderingRay, from, to, { ignore = self.object })
    if not ok or not result or not result.hitObject then return nil end
    if not isPortableItem(result.hitObject) then return nil end
    return result.hitObject
end

local function itemLabel(obj)
    if not obj then return '<nil>' end
    local ok, record = pcall(function() return obj.type.records[obj.recordId] end)
    if ok and record and tostring(record.name or '') ~= '' then return tostring(record.name) end
    return tostring(obj.recordId or obj.id or obj)
end

local function channelAnimationStart()
    local iface = I.RequiemChannelAnimation
    if not iface or type(iface.start) ~= 'function' then return false end
    local ok, result = pcall(iface.start, 'telekinesis')
    if cfg.debugLogging == true and not ok then
        if requiemDebugEnabled() then print(TAG .. ' CHANNEL ANIMATION START ERROR | ' .. tostring(result)) end
    end
    return ok and result ~= false
end

local function channelAnimationStop(reason, finish)
    local iface = I.RequiemChannelAnimation
    if not iface or type(iface.stop) ~= 'function' then return false end
    local ok, result = pcall(iface.stop, reason or 'telekinesis-release', finish ~= false)
    if cfg.debugLogging == true and not ok then
        if requiemDebugEnabled() then print(TAG .. ' CHANNEL ANIMATION STOP ERROR | ' .. tostring(result)) end
    end
    return ok and result ~= false
end

local function channelAnimationPhase()
    local iface = I.RequiemChannelAnimation
    if not iface or type(iface.getPhase) ~= 'function' then return nil end
    local ok, phase = pcall(iface.getPhase)
    if not ok then return nil end
    return tostring(phase or '')
end

local function shouldEngagePull()
    if engaged then return true end
    if cfg.engageOnChannelHold == false then return true end

    local phase = channelAnimationPhase()
    if phase ~= nil then return phase == 'hold' end

    -- Compatibility fallback only; normal Requiem uses the animation phase.
    return windupElapsed >= math.max(0.0, number(cfg.fallbackEngageDelaySeconds, 0.34))
end

local function release(reason)
    if target and validObject(target) then
        pcall(target.sendEvent, target, 'RequiemTelekinesisRelease', {
            culprit = self.object,
            reason = tostring(reason or 'release'),
        })
    end
    if active then
        channelAnimationStop(reason or 'telekinesis-release', true)
    end
    if cfg.debugLogging == true and active then
        if requiemDebugEnabled() then print(TAG .. ' RELEASE | reason=' .. tostring(reason or 'release') .. ' | target=' .. itemLabel(target)
            .. ' | engaged=' .. tostring(engaged)) end
    end
    active = false
    target = nil
    engaged = false
    windupElapsed = 0.0
end

local function begin(reason)
    if cfg.enabled == false then return false end
    if currentMagicka() <= 0.001 then
        ui.showMessage(L('PhysicsTelekinesisNoMagickaMessage'))
        return false
    end

    local obj = aimedItem()
    if not obj then
        ui.showMessage(L('PhysicsTelekinesisNoTargetMessage'))
        if cfg.debugLogging == true then if requiemDebugEnabled() then print(TAG .. ' START FAILED | no portable item under crosshair') end end
        return false
    end

    target = obj
    active = true
    engaged = false
    windupElapsed = 0.0
    physicsMissingShown = false
    local animationStarted = channelAnimationStart()

    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format('%s ARMED | target=%s | record=%s | distance=%.1f | animationStarted=%s | waitingForHold=%s',
            TAG, itemLabel(obj), tostring(obj.recordId or '?'), (obj.position - self.position):length(),
            tostring(animationStarted), tostring(cfg.engageOnChannelHold ~= false))) end
    end
    return true
end

local function setExternalActive(value, reason)
    value = value == true
    if value then
        if active then return true end
        return begin(reason)
    end
    release(reason)
    return true
end

local function pullPoint()
    local from, direction = cameraRay()
    if not from then return nil end
    return from
        + direction * math.max(50.0, number(cfg.holdDistance, 190.0))
        + util.vector3(0, 0, number(cfg.holdVerticalOffset, -18.0))
end

local function updateActive(dt)
    if not active then return end
    dt = math.max(0.0, number(dt, 0.0))
    windupElapsed = windupElapsed + dt

    if not objectIsInWorld(target) then
        release('target-invalid')
        return
    end

    local breakDistance = math.max(number(cfg.maxGrabDistance, 1800.0), number(cfg.breakDistance, 3000.0))
    local distance = (target.position - self.position):length()
    if distance > breakDistance then
        release('target-too-far')
        return
    end

    if not engaged then
        if not shouldEngagePull() then return end
        engaged = true
        if cfg.debugLogging == true then
            if requiemDebugEnabled() then print(string.format('%s ENGAGE | target=%s | after=%.3fs | animationPhase=%s',
                TAG, itemLabel(target), windupElapsed, tostring(channelAnimationPhase() or 'fallback-timer'))) end
        end
    end

    local cost = math.max(0.0, number(cfg.magickaPerSecond, 10.0)) * dt
    if cost > 0.0 and not spendMagicka(cost) then
        ui.showMessage(L('PhysicsTelekinesisNoMagickaMessage'))
        release('no-magicka')
        return
    end

    local point = pullPoint()
    if not point then
        release('camera-unavailable')
        return
    end

    local ok, err = pcall(target.sendEvent, target, 'RequiemTelekinesisPull', {
        targetPosition = point,
        culprit = self.object,
        dt = math.max(0.001, number(dt, 1 / 60)),
        followGain = math.max(0.1, number(cfg.followGain, 5.0)),
        damping = math.max(0.0, number(cfg.damping, 0.90)),
        response = math.max(0.01, number(cfg.response, 0.42)),
        maxPullSpeed = math.max(50.0, number(cfg.maxPullSpeed, 1500.0)),
        maxImpulse = math.max(10.0, number(cfg.maxImpulse, 1600.0)),
        massCompensationExponent = math.max(0.0, number(cfg.massCompensationExponent, 0.35)),
        minMassCompensation = math.max(0.01, number(cfg.minMassCompensation, 0.65)),
        maxMassCompensation = math.max(0.01, number(cfg.maxMassCompensation, 3.0)),
    })
    if not ok then
        if cfg.debugLogging == true then if requiemDebugEnabled() then print(TAG .. ' PULL EVENT ERROR | ' .. tostring(err)) end end
        release('event-error')
    end
end

local function onPhysicsMissing(data)
    if physicsMissingShown then return end
    physicsMissingShown = true
    ui.showMessage(L('PhysicsTelekinesisPhysicsMissingMessage'))
    if requiemDebugEnabled() then print(TAG .. ' PHYSICS MISSING | LuaPhysics interface unavailable on target=' .. itemLabel(target)) end
    release('physics-missing')
end

local function reset()
    if active then channelAnimationStop('reset', false) end
    active = false
    target = nil
    physicsMissingShown = false
    engaged = false
    windupElapsed = 0.0
end

local function onFrame(dt)
    if core.isWorldPaused() then return end
    updateActive(dt)
end

return {
    interfaceName = 'RequiemTelekinesis',
    interface = {
        version = 1,
        setExternalActive = setExternalActive,
        isActive = function() return active end,
        isEngaged = function() return engaged end,
        getTarget = function() return target end,
    },
    engineHandlers = {
        onInit = reset,
        onLoad = reset,
        onInactive = function() release('inactive') end,
        onFrame = onFrame,
    },
    eventHandlers = {
        RequiemTelekinesisPhysicsMissing = onPhysicsMissing,
    },
}
