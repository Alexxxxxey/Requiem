---@omw-context npc
-- Victim-local geometry at projectile impact, followed by the guard's own AI
-- eligibility and response. The global incident owner alone decides the bounty.
local core = require('openmw.core')
local nearby = require('openmw.nearby')
local self = require('openmw.self')
local types = require('openmw.types')
local util = require('openmw.util')
local I = require('openmw.interfaces')
local balance = require('scripts.Requiem.balance_config')
local geometry = require('scripts.Requiem.area_targets')
local log = require('scripts.Requiem.debug_log')

local M = {}

local function valid(actor)
    return actor and actor:isValid() and actor.enabled and actor.cell
end

local function isReporter(guard)
    if not valid(guard) or not types.NPC.objectIsInstance(guard)
        or types.Player.objectIsInstance(guard) or types.Actor.isDead(guard)
        or not types.Actor.isInActorsProcessingRange(guard) or not types.Actor.canMove(guard) then
        return false
    end
    -- Only actual guard classes qualify. Property-watch's resident-specific
    -- overrides and its investigation toggle concern that separate behavior.
    local class = types.NPC.record(guard).class
    return balance.propertyWatch.heardInvestigationClassIds[string.lower(class)] == true
        and types.Actor.stats.ai.alarm(guard).base >= 100 -- native reporting threshold
end

local function participants(guard, player, victim)
    return valid(player) and types.Player.objectIsInstance(player)
        and valid(victim) and types.NPC.objectIsInstance(victim)
        and not types.Player.objectIsInstance(victim) and guard.id ~= victim.id
        and guard.cell:isInSameSpace(player) and guard.cell:isInSameSpace(victim)
end

local function visibleImpact(guard, player, victim, hitPos)
    -- Most active actors are far from this impact. Cull them before querying
    -- actor stats, records, visual range or collision.
    local radius = core.getGMST('fAlarmRadius')
    if radius <= 0 or (guard.position - player.position):length() <= radius
        or (guard.position - victim.position):length() > radius then return false end
    if not isReporter(guard) or not participants(guard, player, victim) then return false end

    local eye = guard.position + util.vector3(0, 0, balance.stealthPrototype.npcObserverEyeHeight)
    local point = geometry.finitePoint(hitPos) and hitPos or geometry.actorPoints(victim)[1]
    local collision = nearby.COLLISION_TYPE
    local ray = nearby.castRay(eye, point, {
        collisionType = collision.World + collision.Door + collision.HeightMap,
    })
    return ray and ray.hit == false
end

-- Called only for the victim owner's attributed, exposed player attack. Do not
-- let a disappearing guard or an unavailable ray interrupt the stock hit tail.
function M.candidate(guard, player, victim, hitPos)
    local ok, visible = pcall(visibleImpact, guard, player, victim, hitPos)
    return ok and visible == true
end

local function guardStatus(data)
    local guard, player = self.object, data.player
    if not isReporter(guard) or not participants(guard, player, data.victim) then return false end
    local observer = I.RequiemStealthObserver
    local sight = observer and observer.getAwarenessSnapshot()
    if not sight or sight.controlled or sight.calmed then return false end
    local range = balance.stealthPrototype.maxVisualDistance * sight.visualRangeMultiplier
    if range <= 0 or (guard.position - data.victim.position):length() > range then return false end

    -- Local AI is private to each actor. An unresolved Follow is also excluded
    -- so a guard following one of the player's companions cannot testify.
    local busy, responding = I.AI.isFleeing(), false
    I.AI.forEachPackage(function(package)
        if package.type == 'Follow' then
            busy = true
        elseif package.type == 'Combat' or package.type == 'Pursue' then
            if package.target == player then responding = true else busy = true end
        end
    end)
    return not busy, responding
end

function M.check(data)
    if type(data) ~= 'table' or type(data.sourceId) ~= 'string' then return end
    local ok, eligible = pcall(guardStatus, data)
    core.sendGlobalEvent('RequiemRangedCrimeWitness', {
        sourceId = data.sourceId, guard = self.object, player = data.player,
        victim = data.victim, candidate = ok and eligible == true,
    })
end

local function pursue(data)
    local eligible, responding = guardStatus(data)
    if not eligible or responding or types.Player.getCrimeLevel(data.player) <= 0 then return false end
    return require('scripts.Requiem.crime_consequences').pursue(data.player)
end

function M.react(data)
    if type(data) ~= 'table' or type(data.sourceId) ~= 'string' then return end
    local ok, result = pcall(pursue, data)
    if log.enabled() and (not ok or result) then
        log.print(('[Requiem:RangedCrime] GUARD | source=%s guard=%s result=%s'):format(
            data.sourceId, tostring(self.id), ok and 'pursue' or tostring(result)))
    end
end

return M
