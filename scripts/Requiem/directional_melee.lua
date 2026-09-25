-- Morrowind Requiem v0.96z81do
-- Shared directional melee-damage resolver.
--
-- Keeps Chop/Slash/Thrust balance outside combat.lua so gameplay, crafting and
-- inventory previews read the same developer-facing config without pushing
-- combat.lua closer to Lua 5.1's main-chunk local limit.

local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')
local archetypes = require('scripts.Requiem.weapon_archetypes')
local equipmentStats = require('scripts.Requiem.equipment_stats')

local Weapon = types.Weapon
local M = {}

local PROFILE_BY_TYPE = {
    [Weapon.TYPE.ShortBladeOneHand] = 'shortBlade1H',
    [Weapon.TYPE.LongBladeOneHand] = 'longBlade1H',
    [Weapon.TYPE.LongBladeTwoHand] = 'longBlade2H',
    [Weapon.TYPE.AxeOneHand] = 'axe1H',
    [Weapon.TYPE.AxeTwoHand] = 'axe2H',
    [Weapon.TYPE.BluntOneHand] = 'blunt1H',
    [Weapon.TYPE.BluntTwoClose] = 'warhammer2H',
    [Weapon.TYPE.BluntTwoWide] = 'staff2H',
    [Weapon.TYPE.SpearTwoWide] = 'spear2H',
}

local function config()
    return ((((balance.combat or {}).meleeDamage or {}).directional) or {})
end

local function recordId(record)
    return tostring(record and record.id or ''):lower()
end

function M.profileKey(record)
    if not record then return nil end

    -- v0.96z81do: managed weapon records may use an explicit construction
    -- profile generated from our curated equipment set. No localized-name or
    -- model guessing happens here at runtime. Unlisted records keep stable
    -- family fallbacks so compatibility remains deterministic.
    local stats = equipmentStats.getWeaponStats(record)
    if stats and stats.combatProfile then return stats.combatProfile end

    if record.type == Weapon.TYPE.ShortBladeOneHand or record.type == Weapon.TYPE.LongBladeOneHand then
        if stats and stats.bladeProfile then return stats.bladeProfile end
        if record.type == Weapon.TYPE.ShortBladeOneHand then return 'shortsword1H' end
        return 'straightSword1H'
    end

    if record.type == Weapon.TYPE.SpearTwoWide and archetypes.isHalberd(recordId(record)) then
        return 'halberd2H'
    end
    return PROFILE_BY_TYPE[record.type]
end

function M.attackKey(attackType, combatInterface)
    local t = combatInterface and combatInterface.ATTACK_TYPES
    if not t then return nil end
    if attackType == t.Chop then return 'chop' end
    if attackType == t.Slash then return 'slash' end
    if attackType == t.Thrust then return 'thrust' end
    return nil
end

function M.multipliers(record)
    local cfg = config()
    if cfg.enabled == false then
        return { chop = 1.0, slash = 1.0, thrust = 1.0 }, M.profileKey(record)
    end
    local key = M.profileKey(record)
    local p = key and (cfg.profiles or {})[key] or nil
    if not p then
        return { chop = 1.0, slash = 1.0, thrust = 1.0 }, key
    end
    return {
        chop = math.max(0.0, tonumber(p.chop) or 1.0),
        slash = math.max(0.0, tonumber(p.slash) or 1.0),
        thrust = math.max(0.0, tonumber(p.thrust) or 1.0),
    }, key
end

function M.multiplierForKey(record, key)
    local p = M.multipliers(record)
    return math.max(0.0, tonumber(key and p[key]) or 1.0)
end

function M.multiplier(record, attackType, combatInterface)
    return M.multiplierForKey(record, M.attackKey(attackType, combatInterface))
end

return M
