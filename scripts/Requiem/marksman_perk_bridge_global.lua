---@omw-context global
-- Morrowind Requiem v0.96z43
-- Actor-agnostic Marksman offense bridge.
--
-- Every active player/NPC publishes its resolved local Marksman state. The
-- bridge rebroadcasts actor-tagged snapshots so a victim's combat.lua can
-- resolve the attacker's perks without reaching across local-script contexts.

local world = require('openmw.world')

local cachedByActor = {}
local crime
local function rangedCrime()
    if not crime then crime=require('scripts.Requiem.ranged_crime_global') end
    return crime
end

local function reset()
    -- Derived snapshots are republished by their actor owners after loading.
    cachedByActor = {}
end

local function actorKey(actor)
    if not actor then return nil end
    local ok, value = pcall(function() return actor.id end)
    if ok and value ~= nil then return tostring(value) end
    return tostring(actor)
end

local function sendSnapshot(target, actor, status)
    if not target or not actor or type(status) ~= 'table' then return end
    pcall(function()
        target:sendEvent('RequiemMarksmanActorOffenseSnapshot', {
            version = 2,
            actor = actor,
            status = status,
        })
    end)
end

local function broadcast(actor, status)
    for _, target in ipairs(world.activeActors or {}) do
        sendSnapshot(target, actor, status)
    end
end

local function sendAllTo(target)
    if not target then return end
    for key, entry in pairs(cachedByActor) do
        local valid = false
        pcall(function() valid = entry.actor:isValid() end)
        if valid then
            sendSnapshot(target, entry.actor, entry.status)
        else
            cachedByActor[key] = nil
        end
    end
end

return {
    engineHandlers = {
        onNewGame=function() reset(); if crime then crime.load(nil) end end,
        onLoad=function(s)
            reset()
            if crime or (s and s.rangedCrime) then rangedCrime().load(s and s.rangedCrime) end
        end,
        onSave=function() if crime then return {rangedCrime=crime.save()} end end,
        onUpdate=function(dt) if crime then crime.update(dt) end end,
    },
    eventHandlers = {
        RequiemRangedCrimeImpact=function(d) rangedCrime().impact(d) end,
        RequiemRangedCrimeConflict=function(d) if crime then crime.conflict(d) end end,
        RequiemRangedCrimeEnded=function(d) if crime then crime.ended(d) end end,
        RequiemRangedCrimeWitness=function(d) if crime then crime.witness(d) end end,
        RequiemMarksmanActorOffenseUpdate = function(data)
            if type(data) ~= 'table' or tonumber(data.version) ~= 2 then return end
            if not data.actor or type(data.status) ~= 'table' then return end
            local key = actorKey(data.actor)
            if not key then return end
            cachedByActor[key] = { actor = data.actor, status = data.status }
            broadcast(data.actor, data.status)
        end,
        RequiemMarksmanActorOffenseRequest = function(data)
            if type(data) ~= 'table' then return end
            sendAllTo(data.actor)
        end,
    },
}
