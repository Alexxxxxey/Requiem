-- Morrowind Requiem v0.96z26
-- Canonical Light/Heavy classification for bows and crossbows.
-- Gameplay class is driven by developer balance metadata, not Shortbow/Longbow naming.

local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')
local equipmentStats = require('scripts.Requiem.equipment_stats')

local Weapon = types.Weapon
local M = {}

local function lower(v)
    return string.lower(tostring(v or ''))
end

local function recordOf(value)
    if not value then return nil end
    local ok, rec = pcall(Weapon.record, value)
    if ok and rec then return rec end
    return value
end

function M.classify(value)
    local rec = recordOf(value)
    if not rec then return nil, 'none', 'none' end
    if rec.type ~= Weapon.TYPE.MarksmanBow and rec.type ~= Weapon.TYPE.MarksmanCrossbow then
        return nil, lower(rec.id), 'not-bow-crossbow'
    end

    local cfg = ((((balance.perks or {}).marksman or {}).rangedClass) or {})
    local stats = equipmentStats.getWeaponStats(value) or equipmentStats.getWeaponStats(rec) or {}
    local id = lower(stats.recordId or rec.id)
    local material = lower(stats.material or 'basic')

    -- Canonical Requiem equipment metadata is authoritative. Every supported
    -- ordinary bow/crossbow has an explicit rangedClass in equipment_set_manifest.lua;
    -- curated artifacts may define the same field in equipment_database.lua.
    local explicitClass = lower(stats.rangedClass or (stats.entry and stats.entry.rangedClass))
    if explicitClass == 'light' or explicitClass == 'heavy' then
        return explicitClass, id, 'equipment-db'
    end

    -- Developer override/fallback is kept only for unlisted compatibility records.
    local override = (cfg.overrides or {})[id]
    if override == 'light' or override == 'heavy' then
        return override, id, 'compat-override'
    end

    local byMaterial
    local fallback
    if rec.type == Weapon.TYPE.MarksmanCrossbow then
        byMaterial = cfg.crossbowByMaterial or {}
        fallback = cfg.defaultCrossbow or 'heavy'
    else
        byMaterial = cfg.bowByMaterial or {}
        fallback = cfg.defaultBow or 'heavy'
    end

    local class = byMaterial[material] or fallback
    if class ~= 'light' then class = 'heavy' end
    return class, id, 'material:' .. material
end

return M
