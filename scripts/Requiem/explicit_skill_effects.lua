-- Morrowind Requiem v0.77
-- Small explicit-effect accessors split out of combat.lua to keep the main
-- chunk below LuaJIT/OpenMW's local-variable limit.

local I = require('openmw.interfaces')
local types = require('openmw.types')

local Player = types.Player
local M = {}

function M.attackDamageMultiplier(actor, skillId, weaponSubtype)
    if actor and actor.type == Player then
        local perks = I.RequiemPerks
        if perks and type(perks.attackDamageMultiplier) == 'function' then
            local ok, mult = pcall(perks.attackDamageMultiplier, skillId, weaponSubtype)
            if ok then return math.max(0.0, tonumber(mult) or 1.0) end
        end
    end
    return 1.0
end

function M.powerAttackDamageMultiplier(actor, weaponSubtype)
    if actor and actor.type == Player then
        local perks = I.RequiemPerks
        if perks and type(perks.powerAttackDamageMultiplier) == 'function' then
            local ok, mult = pcall(perks.powerAttackDamageMultiplier, weaponSubtype)
            if ok then return math.max(0.0, tonumber(mult) or 1.0) end
        end
    end
    return 1.0
end

function M.runningMeleeDamageMultiplier(actor)
    if actor and actor.type == Player then
        local movement = I.RequiemMovement
        if not movement or type(movement.isRunning) ~= 'function' then return 1.0 end
        local okRunning, running = pcall(movement.isRunning)
        if not okRunning or running ~= true then return 1.0 end
        local perks = I.RequiemPerks
        if perks and type(perks.runningMeleeDamageMultiplier) == 'function' then
            local ok, mult = pcall(perks.runningMeleeDamageMultiplier)
            if ok then return math.max(0.0, tonumber(mult) or 1.0) end
        end
    end
    return 1.0
end

function M.armorRatingMultiplier(actor, skillId)
    if actor and actor.type == Player then
        local perks = I.RequiemPerks
        if perks and type(perks.armorRatingMultiplier) == 'function' then
            local ok, mult = pcall(perks.armorRatingMultiplier, skillId)
            if ok then return math.max(0.0, tonumber(mult) or 1.0) end
        end
    end
    return 1.0
end

function M.armorPenetrationPercent(actor, weaponSubtype, skillId)
    if actor and actor.type == Player then
        local perks = I.RequiemPerks
        if perks and type(perks.armorPenetrationPercent) == 'function' then
            local ok, value = pcall(perks.armorPenetrationPercent, weaponSubtype, skillId)
            if ok then return math.max(0.0, tonumber(value) or 0.0) end
        end
    end
    return 0.0
end

return M
