-- Morrowind Requiem v0.96z81dr
-- Physical damage + logical weight + RequiemValue for base-game named uniques
-- and formal weapon artifacts. External OAAB/TD uniques are intentionally out of
-- scope unless they become explicit Requiem-managed records later.

local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')
local database = require('scripts.Requiem.equipment_database')
local catalog = require('scripts.Requiem.equipment_catalog')
local staticClassification = require('scripts.Requiem.equipment_static_classification')
local physicalMaterial = require('scripts.Requiem.equipment_physical_material')
local bladeBalance = require('scripts.Requiem.equipment_weapon_blade_balance')
local profileBalance = require('scripts.Requiem.equipment_weapon_profile_balance')
local archetypes = require('scripts.Requiem.weapon_archetypes')

local Weapon = types.Weapon
local cfg = ((balance.economy or {}).weaponUniqueBalance or {})
local economyCfg = ((balance.economy or {}).weaponEconomy or {})
local meleeCfg = ((balance.combat or {}).meleeDamage or {})
local rangedCfg = ((balance.combat or {}).rangedDamage or {})
local baseWeight = economyCfg.baseWeight or {}
local baseValue = economyCfg.baseValue or {}
local weightMult = economyCfg.materialWeightMultiplier or {}
local valueMult = economyCfg.materialValueMultiplier or {}
local damageMult = meleeCfg.materialMultipliers or {}

local function lower(v) return string.lower(tostring(v or '')) end
local function roundStep(value, step)
    value = math.max(0.0, tonumber(value) or 0.0)
    step = math.max(0.000001, tonumber(step) or 1.0)
    return math.floor(value / step + 0.5) * step
end

local TYPE_PROFILE = {
    [Weapon.TYPE.ShortBladeOneHand] = 'shortBlade1H',
    [Weapon.TYPE.LongBladeOneHand] = 'longBlade1H',
    [Weapon.TYPE.LongBladeTwoHand] = 'longBlade2H',
    [Weapon.TYPE.AxeOneHand] = 'axe1H',
    [Weapon.TYPE.AxeTwoHand] = 'axe2H',
    [Weapon.TYPE.BluntOneHand] = 'blunt1H',
    [Weapon.TYPE.BluntTwoClose] = 'warhammer2H',
    [Weapon.TYPE.BluntTwoWide] = 'staff2H',
    [Weapon.TYPE.SpearTwoWide] = 'spear2H',
    [Weapon.TYPE.MarksmanThrown] = 'thrown',
    [Weapon.TYPE.Arrow] = 'arrow',
    [Weapon.TYPE.Bolt] = 'bolt',
}

local function materialFor(id, base)
    local p = (physicalMaterial.items or {})[id]
    local st = (staticClassification.items or {})[id]
    local material = p and p.material or (st and st.material) or (base and base.material)
    material = lower(material)
    if material == '' or material == 'neutral' then material = 'basic' end
    return material
end

local function rangedClassFor(record, base, material)
    local explicit = lower(base and base.rangedClass)
    if explicit == 'light' or explicit == 'heavy' then return explicit end
    local classCfg = ((((balance.perks or {}).marksman or {}).rangedClass) or {})
    local tableByMaterial, fallback
    if record.type == Weapon.TYPE.MarksmanCrossbow then
        tableByMaterial = classCfg.crossbowByMaterial or {}
        fallback = classCfg.defaultCrossbow or 'heavy'
    else
        tableByMaterial = classCfg.bowByMaterial or {}
        fallback = classCfg.defaultBow or 'heavy'
    end
    local resolved = lower(tableByMaterial[material] or fallback)
    return resolved == 'light' and 'light' or 'heavy'
end

local function profileFor(id, record, base, material)
    local b = (bladeBalance.items or {})[id]
    if b and b.bladeProfile then return b.bladeProfile end
    local p = (profileBalance.items or {})[id]
    if p and p.combatProfile then return p.combatProfile end
    if record.type == Weapon.TYPE.SpearTwoWide and archetypes.isHalberd(id) then return 'halberd2H' end
    if record.type == Weapon.TYPE.MarksmanBow then
        return rangedClassFor(record, base, material) == 'light' and 'bowLight' or 'bowHeavy'
    end
    if record.type == Weapon.TYPE.MarksmanCrossbow then
        return rangedClassFor(record, base, material) == 'light' and 'crossbowLight' or 'crossbowHeavy'
    end
    return TYPE_PROFILE[record.type]
end

local function basePhysicalDamage(record, profile, material, base)
    if record.type == Weapon.TYPE.MarksmanBow or record.type == Weapon.TYPE.MarksmanCrossbow then
        local kind = record.type == Weapon.TYPE.MarksmanCrossbow and 'crossbow' or 'bow'
        local class = rangedClassFor(record, base, material)
        local byKind = (rangedCfg.launcherMaxByClass or {})[kind] or {}
        local byClass = byKind[class] or {}
        return tonumber(byClass[material]) or tonumber(((rangedCfg.fallbackLauncherMax or {})[kind] or {})[class])
    end
    -- Ammo/thrown damage remains owned by the ranged/ammo layer.
    if profile == 'arrow' or profile == 'bolt' or profile == 'thrown' then return nil end
    local p = (meleeCfg.profiles or {})[profile]
    if not p then return nil end
    local tiers = (meleeCfg.maxByProfileMaterial or {})[profile]
    local exact = tiers and tonumber(tiers[material])
    if exact then return math.max(0.0, exact) end
    local mm = tonumber(damageMult[material]) or tonumber(damageMult.basic) or 1.0
    return (tonumber(p.maxBase) or 0.0) * mm
end

local candidates = {}
-- Formal Requiem artifacts, but only actual weapons.
for id, row in pairs(database.items or {}) do
    if row.artifact == true then candidates[lower(id)] = 'artifact' end
end
-- Base-game/DLC named unique records. This deliberately excludes external
-- sourceGroup records even when their IDs contain "uni".
for id, row in pairs(catalog.items or {}) do
    id = lower(id)
    if row.kind == 'weapon' and row.sourceGroup == 'base'
        and (string.find(id, 'unique', 1, true) or string.find(id, '_uni', 1, true) or string.find(id, 'uniq', 1, true))
    then
        if candidates[id] ~= 'artifact' then candidates[id] = 'named_unique' end
    end
end

local items = {}
local counts = { total = 0, artifacts = 0, namedUniques = 0, valueOnly = 0, damageOverrides = 0, skippedTechnical = 0, missingRecord = 0, missingProfile = 0 }

if cfg.enabled ~= false then
    for id, category in pairs(candidates) do
        -- _x records inherit the canonical ID through equipment_stats.lua.
        if string.sub(id, -2) ~= '_x' then
            local phys = (physicalMaterial.items or {})[id]
            if phys and phys.materialState == 'not_required' then
                counts.skippedTechnical = counts.skippedTechnical + 1
            else
                local ok, record = pcall(Weapon.record, id)
                if not ok or not record then
                    counts.missingRecord = counts.missingRecord + 1
                else
                    local curated = (database.items or {})[id] or {}
                    local static = (staticClassification.items or {})[id] or {}
                    local cat = (catalog.items or {})[id] or {}
                    local base = {}
                    for k, v in pairs(cat) do base[k] = v end
                    for k, v in pairs(static) do base[k] = v end
                    for k, v in pairs(curated) do base[k] = v end
                    local material = materialFor(id, base)
                    local profile = profileFor(id, record, base, material)
                    if not profile then
                        counts.missingProfile = counts.missingProfile + 1
                    else
                        local override = (cfg.overrides or {})[id] or {}
                        local bw = tonumber(baseWeight[profile])
                        local bv = tonumber(baseValue[profile])
                        local wm = tonumber(weightMult[material]) or tonumber(weightMult.basic) or 1.0
                        local vm = tonumber(valueMult[material]) or tonumber(valueMult.basic) or 1.0
                        local weight = bw and (bw * wm * (tonumber(cfg.weightMultiplier) or 1.0)) or tonumber(record.weight) or 0.0
                        weight = tonumber(override.weight) or weight
                        weight = roundStep(weight, cfg.weightStep or 0.05)

                        local value = (bv or math.max(1, tonumber(record.value) or 1)) * vm
                        if category == 'artifact' then
                            value = math.max(value * (tonumber(cfg.artifactValueMultiplier) or 4.0), tonumber(cfg.artifactMinimumValue) or 1000)
                        else
                            value = math.max(value * (tonumber(cfg.namedUniqueValueMultiplier) or 2.0), tonumber(cfg.namedUniqueMinimumValue) or 150)
                        end
                        value = tonumber(override.value) or value
                        value = math.max(1, roundStep(value, cfg.valueStep or 5))

                        local out = {
                            kind = 'weapon',
                            weight = weight,
                            requiemValue = value,
                            uniqueWeaponCategory = category,
                            uniqueWeaponProfile = profile,
                            uniqueWeaponMaterial = material,
                            uniqueWeaponBalanceVersion = 'v0.96z81dr',
                        }

                        local rawDamage = basePhysicalDamage(record, profile, material, base)
                        if rawDamage then
                            local mult = category == 'artifact'
                                and (tonumber(cfg.artifactDamageMultiplier) or 1.15)
                                or (tonumber(cfg.namedUniqueDamageMultiplier) or 1.05)
                            mult = tonumber(override.damageMultiplier) or mult
                            out.damage = roundStep(rawDamage * mult, cfg.damageStep or 0.5)
                            out.uniqueDamageMultiplier = mult
                            counts.damageOverrides = counts.damageOverrides + 1
                        end

                        items[id] = out
                        counts.total = counts.total + 1
                        if category == 'artifact' then counts.artifacts = counts.artifacts + 1 else counts.namedUniques = counts.namedUniques + 1 end
                    end
                end
            end
        end
    end
    -- Explicit price-only overrides for reviewed enchanted ordinary records.
    -- They keep their native/ordinary physical stats and never become artifacts.
    for rawId, override in pairs(cfg.overrides or {}) do
        local id = lower(rawId)
        if not candidates[id] and tonumber(override.value) then
            local ok, record = pcall(Weapon.record, id)
            if ok and record then
                items[id] = {kind='weapon',
                    requiemValue=math.max(1,roundStep(override.value,cfg.valueStep or 5)),
                    uniqueWeaponValueOnly=true}
                counts.total=counts.total+1
                counts.valueOnly=counts.valueOnly+1
            end
        end
    end
end

return { version = 'v0.96z81dr', items = items, counts = counts }
