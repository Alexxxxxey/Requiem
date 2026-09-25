---@omw-context local
-- Morrowind Requiem v0.96z81gp
-- Owner-safety guard for Lua-owned summoned creatures.
-- This script is attached to every creature but stays completely inert until
-- ConjurationGlobal sends RequiemConjurationBindOwner to a generated summon.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local self = require('openmw.self')
local types = require('openmw.types')
local I = require('openmw.interfaces')

local Actor = types.Actor
local AI = I.AI

local owner = nil
local instanceId = nil
local bound = false
local guardAccum = 0.0
local followAccum = 0.0

local function valid(object)
    return object ~= nil and object.isValid and object:isValid()
end

local function sameObject(a, b)
    if not valid(a) or not valid(b) then return false end
    if a == b then return true end
    return a.id ~= nil and b.id ~= nil and a.id == b.id
end

local function neutralizeAggression()
    if not bound then return end
    for _, key in ipairs({ 'fight', 'alarm', 'flee', 'hello' }) do
        local fn = Actor.stats and Actor.stats.ai and Actor.stats.ai[key]
        if type(fn) == 'function' then
            pcall(function()
                local stat = fn(self)
                if stat then
                    stat.base = 0
                    stat.modifier = 0
                end
            end)
        end
    end
end

local function removeOwnerHostility()
    if not bound or not valid(owner) or not AI or not AI.filterPackages then return false end
    local removed = false
    pcall(AI.filterPackages, function(package)
        local packageType = tostring(package and package.type or '')
        if (packageType == 'Combat' or packageType == 'Pursue')
            and package and sameObject(package.target, owner) then
            removed = true
            return false
        end
        return true
    end)
    if removed then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:SummonAI] OWNER HOSTILITY REMOVED | instance=%s | actor=%s | owner=%s',
            tostring(instanceId or '?'), tostring(self.id), tostring(owner.id)
        )) end
    end
    return removed
end

local function hasOwnerFollow()
    if not bound or not valid(owner) or not AI or not AI.forEachPackage then return false end
    local found = false
    pcall(AI.forEachPackage, function(package)
        if tostring(package and package.type or '') == 'Follow'
            and package and sameObject(package.target, owner) then
            found = true
        end
    end)
    return found
end

local function ensureOwnerFollow()
    if not bound or not valid(owner) or not AI or not AI.startPackage then return false end
    if hasOwnerFollow() then return true end
    local ok, err = pcall(AI.startPackage, {
        type = 'Follow',
        target = owner,
        isRepeat = true,
        cancelOther = false,
    })
    if not ok then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:SummonAI] FOLLOW FAILED | instance=%s | actor=%s | error=%s',
            tostring(instanceId or '?'), tostring(self.id), tostring(err)
        )) end
    end
    return ok
end

local function bindOwner(data)
    data = type(data) == 'table' and data or {}
    local candidate = data.owner
    if not valid(candidate) then
        if requiemDebugEnabled() then print(string.format('[Requiem:SummonAI] BIND FAILED | actor=%s | invalid-owner', tostring(self.id))) end
        return
    end

    owner = candidate
    instanceId = tostring(data.instanceId or '')
    bound = true
    guardAccum = 0.0
    followAccum = 0.0

    neutralizeAggression()
    removeOwnerHostility()
    ensureOwnerFollow()

    if requiemDebugEnabled() then print(string.format(
        '[Requiem:SummonAI] OWNER BOUND | instance=%s | actor=%s | owner=%s',
        tostring(instanceId or '?'), tostring(self.id), tostring(owner.id)
    )) end
end

local function onUpdate(dt)
    if not bound then return end
    if not valid(owner) then
        bound = false
        owner = nil
        return
    end

    dt = math.max(0.0, tonumber(dt) or 0.0)
    guardAccum = guardAccum + dt
    followAccum = followAccum + dt

    -- Run after the ordinary actor/stealth scripts. This selectively removes
    -- only Combat/Pursue packages whose target is the summoner; combat against
    -- real enemies remains untouched.
    if guardAccum >= 0.05 then
        guardAccum = 0.0
        neutralizeAggression()
        removeOwnerHostility()
    end

    -- Combat packages may temporarily sit above Follow. If another system has
    -- removed Follow altogether, restore it without cancelling enemy combat.
    if followAccum >= 0.50 then
        followAccum = 0.0
        ensureOwnerFollow()
    end
end

return {
    engineHandlers = {
        onUpdate = onUpdate,
    },
    eventHandlers = {
        RequiemConjurationBindOwner = bindOwner,
    },
}
