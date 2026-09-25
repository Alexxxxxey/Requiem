-- Morrowind Requiem v0.65b
-- Shared Smithing XP policy for Crafting Framework and tempering.

local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')
local equipmentStats = require('scripts.Requiem.equipment_stats')

local Weapon = types.Weapon
local Armor = types.Armor
local cfg = balance.perks.smithing.xp or {}

local M = {}

local SIMPLE_ARMOR = {
    [Armor.TYPE.Helmet] = true,
    [Armor.TYPE.LPauldron] = true,
    [Armor.TYPE.RPauldron] = true,
    [Armor.TYPE.LGauntlet] = true,
    [Armor.TYPE.RGauntlet] = true,
    [Armor.TYPE.LBracer] = true,
    [Armor.TYPE.RBracer] = true,
    [Armor.TYPE.Boots] = true,
}

local COMPLEX_ARMOR = {
    [Armor.TYPE.Cuirass] = true,
}

local COMPLEX_WEAPON = {
    [Weapon.TYPE.LongBladeTwoHand] = true,
    [Weapon.TYPE.BluntTwoClose] = true,
    [Weapon.TYPE.BluntTwoWide] = true,
    [Weapon.TYPE.SpearTwoWide] = true,
    [Weapon.TYPE.AxeTwoHand] = true,
}

local SIMPLE_WEAPON = {
    [Weapon.TYPE.ShortBladeOneHand] = true,
    [Weapon.TYPE.MarksmanThrown] = true,
    [Weapon.TYPE.Arrow] = true,
    [Weapon.TYPE.Bolt] = true,
}

local MATERIAL_BY_RESULT_ID = {
    rq_ingot_iron_01 = 'iron',
    rq_ingot_steel_01 = 'steel',
    rq_ingot_silver_01 = 'silver',
    rq_ingot_dwarven_01 = 'dwemer',
    rq_ingot_orichalcum_01 = 'orcish',
    rq_ingot_adamantium_01 = 'adamantium',
    rq_ingot_ebony_01 = 'ebony',
}

local function lower(v) return string.lower(tostring(v or '')) end

local function recordId(value)
    if type(value) == 'string' then return lower(value:gsub('^!', '')) end
    local ok, id = pcall(function() return value.recordId end)
    if ok and id then return lower(id) end
    ok, id = pcall(function() return value.id end)
    if ok and id then return lower(id) end
    return ''
end

function M.material(value)
    local id = recordId(value)
    if MATERIAL_BY_RESULT_ID[id] then return MATERIAL_BY_RESULT_ID[id] end
    local ok, material = pcall(equipmentStats.materialKey, value)
    if ok and material and material ~= '' then return lower(material) end
    return 'basic'
end

function M.complexity(value)
    local id = recordId(value)
    local okW, w = pcall(Weapon.record, id)
    if okW and w then
        if COMPLEX_WEAPON[w.type] then return 'complex' end
        if SIMPLE_WEAPON[w.type] then return 'simple' end
        return 'ordinary'
    end

    local okA, a = pcall(Armor.record, id)
    if okA and a then
        if COMPLEX_ARMOR[a.type] then return 'complex' end
        if SIMPLE_ARMOR[a.type] then return 'simple' end
        return 'ordinary'
    end

    -- Ingots, smelting outputs, and unknown simple workshop products.
    return 'simple'
end

function M.breakdown(value, action, overrides)
    overrides = type(overrides) == 'table' and overrides or {}
    local complexity = tostring(overrides.complexity or M.complexity(value))
    local material = tostring(overrides.material or M.material(value))
    local complexityFactor = tonumber((cfg.complexity or {})[complexity]) or 1.0
    local materialMultiplier = tonumber((cfg.materialMultiplier or {})[material]) or 1.0
    local actionMultiplier = action == 'tempering' and (tonumber(cfg.temperingMultiplier) or 0.5) or 1.0
    local base = tonumber(cfg.base) or 1.50
    return {
        base = base,
        complexity = complexity,
        complexityFactor = complexityFactor,
        material = material,
        materialMultiplier = materialMultiplier,
        action = action or 'crafting',
        actionMultiplier = actionMultiplier,
        xp = base * complexityFactor * materialMultiplier * actionMultiplier,
    }
end

function M.xp(value, action)
    return M.breakdown(value, action).xp
end

return M
