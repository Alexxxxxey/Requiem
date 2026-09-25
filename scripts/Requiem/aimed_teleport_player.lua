---@omw-context player
-- Morrowind Requiem v0.96z81fp
-- Aimed Teleport:
--   camera-center visual ray -> visible hit -> slight backoff -> nearest WALK
--   navmesh point -> GLOBAL teleport.
--
-- castRenderingRay is intentionally executed from onFrame, where OpenMW permits
-- the synchronous rendering-ray API.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local camera = require('openmw.camera')
local core = require('openmw.core')
local nearby = require('openmw.nearby')
local self = require('openmw.self')
local types = require('openmw.types')
local ui = require('openmw.ui')
local util = require('openmw.util')

local balance = require('scripts.Requiem.balance_config')
local cfg = balance.aimedTeleport or {}
local Actor = types.Actor
local TAG = '[Requiem:AimedTeleport]'
local L = core.l10n('Requiem')

local effectWasActive = false

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback or 0.0 end
    return v
end

local function activeTrigger()
    local effectId = tostring(cfg.effectId or 'requiem_aimed_teleport_effect')
    local okEffects, effects = pcall(Actor.activeEffects, self)
    if not okEffects or not effects then return false end
    local okEffect, effect = pcall(function() return effects:getEffect(effectId) end)
    if not okEffect or not effect then return false end
    return number(effect.magnitude, 0.0) > 0.0
end

local function clearTriggerSpell()
    local spellId = string.lower(tostring(cfg.spellId or 'requiem_aimed_teleport'))
    local okSpells, spells = pcall(Actor.activeSpells, self)
    if not okSpells or not spells then return end

    local ids = {}
    for _, active in pairs(spells) do
        if string.lower(tostring(active.id or '')) == spellId then
            local activeId = tostring(active.activeSpellId or '')
            if activeId ~= '' then ids[#ids + 1] = activeId end
        end
    end
    for _, activeId in ipairs(ids) do
        pcall(spells.remove, spells, activeId)
    end
end

local function navOptions()
    local options = {}
    if nearby.NAVIGATOR_FLAGS and nearby.NAVIGATOR_FLAGS.Walk and cfg.walkOnly ~= false then
        options.includeFlags = nearby.NAVIGATOR_FLAGS.Walk
    end

    local okBounds, bounds = pcall(Actor.getPathfindingAgentBounds, self)
    if okBounds and bounds then options.agentBounds = bounds end

    options.searchAreaHalfExtents = util.vector3(
        math.max(10.0, number(cfg.navSearchHorizontal, 180.0)),
        math.max(10.0, number(cfg.navSearchHorizontal, 180.0)),
        math.max(10.0, number(cfg.navSearchVertical, 240.0))
    )
    return options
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

local function resolveDestination()
    local from, direction = cameraRay()
    if not from then return nil, 'camera-unavailable', nil, nil end

    local maxDistance = math.max(100.0, number(cfg.maxDistance, 20000.0))
    local rayEnd = from + direction * maxDistance

    local okRay, hit = pcall(nearby.castRenderingRay, from, rayEnd, { ignore = self.object })
    if not okRay or not hit or hit.hit ~= true or not hit.hitPos then
        return nil, 'no-visible-surface', nil, nil
    end

    local hitPos = hit.hitPos
    local hitDistance = (hitPos - from):length()
    local minDistance = math.max(0.0, number(cfg.minDistance, 140.0))
    if hitDistance < minDistance then
        return nil, 'too-close', hitPos, nil
    end

    -- Move the navmesh search center toward the player, never through the
    -- surface that the player actually sees.
    local backoff = math.max(0.0, number(cfg.surfaceBackoff, 70.0))
    local desired = hitPos - direction * math.min(backoff, math.max(0.0, hitDistance - minDistance))

    local okNav, navPos = pcall(nearby.findNearestNavMeshPosition, desired, navOptions())
    if not okNav or not navPos then
        return nil, 'no-walk-navmesh', hitPos, desired
    end

    local snapDistance = (navPos - desired):length()
    local maxSnap = math.max(1.0, number(cfg.maxNavSnapDistance, 240.0))
    if snapDistance > maxSnap then
        return nil, 'navmesh-too-far', hitPos, desired
    end

    local playerDistance = (navPos - self.position):length()
    if playerDistance < minDistance then
        return nil, 'landing-too-close', hitPos, desired
    end
    if playerDistance > maxDistance * 1.15 then
        return nil, 'landing-too-far', hitPos, desired
    end

    -- Reject a nav point that lies materially farther along the viewing ray
    -- than the surface we hit. This guards against snapping to the far side of
    -- thin walls when navmesh exists on both sides.
    local candidateAlong = (navPos - from):dot(direction)
    if candidateAlong > hitDistance + 35.0 then
        return nil, 'behind-hit-surface', hitPos, desired
    end

    return navPos, 'visible-navmesh', hitPos, desired
end

local function triggerTeleport()
    local destination, method, hitPos, desired = resolveDestination()
    clearTriggerSpell()

    if not destination then
        ui.showMessage(L('AimedTeleportFailedMessage'))
        if cfg.debugLogging == true then
            if requiemDebugEnabled() then print(string.format(
                '%s FAILED | reason=%s | maxDistance=%.0f | hit=%s | desired=%s',
                TAG, tostring(method), math.max(100.0, number(cfg.maxDistance, 20000.0)),
                hitPos and string.format('(%.1f,%.1f,%.1f)', hitPos.x, hitPos.y, hitPos.z) or 'nil',
                desired and string.format('(%.1f,%.1f,%.1f)', desired.x, desired.y, desired.z) or 'nil'
            )) end
        end
        return
    end

    local distance = (destination - self.position):length()
    core.sendGlobalEvent('RequiemAimedTeleportRequest', {
        player = self,
        destination = destination,
        distance = distance,
        method = method,
        hitPosition = hitPos,
    })

    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format(
            '%s REQUEST | method=%s | distance=%.1f | hit=(%.1f,%.1f,%.1f) | landing=(%.1f,%.1f,%.1f)',
            TAG, tostring(method), distance,
            hitPos.x, hitPos.y, hitPos.z,
            destination.x, destination.y, destination.z
        )) end
    end
end

local function onFrame()
    if cfg.enabled == false or core.isWorldPaused() then return end

    local active = activeTrigger()
    if active and not effectWasActive then
        effectWasActive = true
        triggerTeleport()
        return
    end
    if not active then effectWasActive = false end
end

local function reset()
    effectWasActive = activeTrigger()
end

return {
    engineHandlers = {
        onInit = reset,
        onLoad = reset,
        onFrame = onFrame,
    },
}
