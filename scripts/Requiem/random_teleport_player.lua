---@omw-context player
-- Morrowind Requiem v0.96z81fk
-- Resolves a safe nearby destination for Random Teleport.
--
-- The preferred OpenMW 0.51 path is findRandomPointAroundCircle on the
-- navigation mesh. A castNavigationRay fallback is retained for robustness.
-- Only WALK navmesh areas are accepted, so the spell does not intentionally
-- teleport into water or through door traversal links.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local nearby = require('openmw.nearby')
local self = require('openmw.self')
local types = require('openmw.types')
local ui = require('openmw.ui')
local util = require('openmw.util')

local balance = require('scripts.Requiem.balance_config')
local cfg = balance.randomTeleport or {}
local Actor = types.Actor
local TAG = '[Requiem:RandomTeleport]'
local L = core.l10n('Requiem')

local effectWasActive = false

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback or 0.0 end
    return v
end

local function activeTrigger()
    local effectId = tostring(cfg.effectId or 'requiem_random_teleport_effect')
    local okEffects, effects = pcall(Actor.activeEffects, self)
    if not okEffects or not effects then return false end
    local okEffect, effect = pcall(function() return effects:getEffect(effectId) end)
    if not okEffect or not effect then return false end
    return number(effect.magnitude, 0.0) > 0.0
end

local function clearTriggerSpell()
    local spellId = string.lower(tostring(cfg.spellId or 'requiem_random_teleport'))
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
    if nearby.NAVIGATOR_FLAGS and nearby.NAVIGATOR_FLAGS.Walk then
        if cfg.walkOnly ~= false then
            options.includeFlags = nearby.NAVIGATOR_FLAGS.Walk
        else
            local flags = nearby.NAVIGATOR_FLAGS.Walk
            if nearby.NAVIGATOR_FLAGS.Swim then flags = flags + nearby.NAVIGATOR_FLAGS.Swim end
            if nearby.NAVIGATOR_FLAGS.OpenDoor then flags = flags + nearby.NAVIGATOR_FLAGS.OpenDoor end
            if nearby.NAVIGATOR_FLAGS.UsePathgrid then flags = flags + nearby.NAVIGATOR_FLAGS.UsePathgrid end
            options.includeFlags = flags
        end
    end
    local okBounds, bounds = pcall(Actor.getPathfindingAgentBounds, self)
    if okBounds and bounds then options.agentBounds = bounds end
    return options
end

local function distanceFromPlayer(pos)
    if not pos then return math.huge end
    local ok, d = pcall(function() return (pos - self.position):length() end)
    if not ok then return math.huge end
    return d
end

local function candidateAcceptable(pos, minDistance, maxDistance)
    if not pos then return false, math.huge end
    local d = distanceFromPlayer(pos)
    if d == math.huge then return false, d end
    -- findRandomPointAroundCircle is approximate, so allow a small overshoot.
    if d > maxDistance * 1.30 then return false, d end
    return d >= minDistance, d
end

local function randomPointByHelper(options, minDistance, maxDistance, attempts)
    if type(nearby.findRandomPointAroundCircle) ~= 'function' then return nil, nil, nil end
    local best, bestDistance = nil, -1.0
    for i = 1, attempts do
        local ok, pos = pcall(nearby.findRandomPointAroundCircle, self.position, maxDistance, options)
        if ok and pos then
            local accepted, distance = candidateAcceptable(pos, minDistance, maxDistance)
            if distance < math.huge and distance > bestDistance then
                best, bestDistance = pos, distance
            end
            if accepted then return pos, distance, 'random-navmesh' end
        end
    end
    return best, bestDistance, 'random-navmesh-fallback'
end

local function randomPointByNavigationRay(options, minDistance, maxDistance, attempts)
    if type(nearby.castNavigationRay) ~= 'function' then return nil, nil, nil end
    local best, bestDistance = nil, -1.0
    for _ = 1, attempts do
        local angle = math.random() * math.pi * 2.0
        local wantedDistance = minDistance + math.random() * math.max(0.0, maxDistance - minDistance)
        local desired = self.position + util.vector3(
            math.cos(angle) * wantedDistance,
            math.sin(angle) * wantedDistance,
            0
        )
        local ok, pos = pcall(nearby.castNavigationRay, self.position, desired, options)
        if ok and pos then
            local accepted, distance = candidateAcceptable(pos, minDistance, maxDistance)
            if distance < math.huge and distance > bestDistance then
                best, bestDistance = pos, distance
            end
            if accepted then return pos, distance, 'navigation-ray' end
        end
    end
    return best, bestDistance, 'navigation-ray-fallback'
end

local function resolveDestination()
    local minDistance = math.max(0.0, number(cfg.minDistance, 1500.0))
    local maxDistance = math.max(minDistance + 1.0, number(cfg.maxDistance, 3200.0))
    local fallbackMin = math.max(0.0, number(cfg.fallbackMinDistance, 300.0))
    local attempts = math.max(1, math.floor(number(cfg.attempts, 14)))
    local options = navOptions()

    local pos, distance, method = randomPointByHelper(options, minDistance, maxDistance, attempts)
    if pos and distance and distance >= minDistance then
        return pos, distance, method
    end

    local rayPos, rayDistance, rayMethod = randomPointByNavigationRay(options, minDistance, maxDistance, attempts)
    if rayPos and rayDistance and rayDistance >= minDistance then
        return rayPos, rayDistance, rayMethod
    end

    -- Tight interiors may simply not contain a point as far away as the normal
    -- escape radius. Prefer a shorter valid teleport over consuming the spell
    -- with no movement at all.
    local bestPos, bestDistance, bestMethod = pos, distance or -1.0, method
    if rayPos and (rayDistance or -1.0) > (bestDistance or -1.0) then
        bestPos, bestDistance, bestMethod = rayPos, rayDistance, rayMethod
    end
    if bestPos and bestDistance and bestDistance >= fallbackMin then
        return bestPos, bestDistance, bestMethod
    end

    return nil, 0.0, 'none'
end

local function triggerTeleport()
    local destination, distance, method = resolveDestination()
    clearTriggerSpell()

    if not destination then
        ui.showMessage(L('RandomTeleportFailedMessage'))
        if cfg.debugLogging == true then
            if requiemDebugEnabled() then print(TAG .. ' FAILED | no reachable WALK navmesh destination') end
        end
        return
    end

    core.sendGlobalEvent('RequiemRandomTeleportRequest', {
        player = self,
        destination = destination,
        distance = distance,
        method = method,
    })

    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format(
            '%s REQUEST | method=%s | distance=%.1f | from=(%.1f,%.1f,%.1f) | to=(%.1f,%.1f,%.1f)',
            TAG, tostring(method), distance,
            self.position.x, self.position.y, self.position.z,
            destination.x, destination.y, destination.z
        )) end
    end
end

local function onUpdate()
    if cfg.enabled == false then return end
    local active = activeTrigger()
    if active and not effectWasActive then
        effectWasActive = true
        triggerTeleport()
        return
    end
    if not active then effectWasActive = false end
end

local function reset()
    -- Do not let a stale 1-second trigger from a save immediately teleport the
    -- player before the first normal spell cast in the new session.
    effectWasActive = activeTrigger()
end

return {
    engineHandlers = {
        onInit = reset,
        onLoad = reset,
        onUpdate = onUpdate,
    },
}
