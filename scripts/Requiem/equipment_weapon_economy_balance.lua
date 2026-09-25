-- Morrowind Requiem v0.96z81dq
-- Ordinary weapon logical weight + objective RequiemValue layer.
--
-- Scope is intentionally limited to human-curated supported ordinary weapons in
-- equipment_set_manifest.lua. Artifacts, named uniques and enchanted oddities
-- stay on their existing values until the dedicated unique-weapon pass.
-- Damage, AP, smithing policy and durability are independent.

local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')
local supportManifest = require('scripts.Requiem.equipment_set_manifest')
local physicalMaterial = require('scripts.Requiem.equipment_physical_material')
local bladeBalance = require('scripts.Requiem.equipment_weapon_blade_balance')
local profileBalance = require('scripts.Requiem.equipment_weapon_profile_balance')
local archetypes = require('scripts.Requiem.weapon_archetypes')

local Weapon = types.Weapon
local cfg = ((balance.economy or {}).weaponEconomy or {})
local baseWeight = cfg.baseWeight or {}
local baseValue = cfg.baseValue or {}
local weightMult = cfg.materialWeightMultiplier or {}
local valueMult = cfg.materialValueMultiplier or {}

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

local function materialFor(id, row)
    local p = (physicalMaterial.items or {})[id]
    local material = p and p.material or row.material
    material = lower(material)
    if material == '' or material == 'neutral' then material = 'basic' end
    return material
end

local function rangedClassFor(record, row, material)
    local explicit = lower(row.rangedClass)
    if explicit == 'light' or explicit == 'heavy' then return explicit end

    local classCfg = ((((balance.perks or {}).marksman or {}).rangedClass) or {})
    local tableByMaterial
    local fallback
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

local function profileFor(id, record, row, material)
    local b = (bladeBalance.items or {})[id]
    if b and b.bladeProfile then return b.bladeProfile end

    local p = (profileBalance.items or {})[id]
    if p and p.combatProfile then return p.combatProfile end

    if record.type == Weapon.TYPE.SpearTwoWide and archetypes.isHalberd(id) then
        return 'halberd2H'
    end

    if record.type == Weapon.TYPE.MarksmanBow then
        return rangedClassFor(record, row, material) == 'light' and 'bowLight' or 'bowHeavy'
    end
    if record.type == Weapon.TYPE.MarksmanCrossbow then
        return rangedClassFor(record, row, material) == 'light' and 'crossbowLight' or 'crossbowHeavy'
    end

    return TYPE_PROFILE[record.type]
end

local items = {}
local counts = {
    records = 0,
    byMaterial = {},
    byProfile = {},
    missingRecord = 0,
    missingProfile = 0,
    missingConfig = 0,
}

if cfg.enabled ~= false then
    for rawId, row in pairs(supportManifest.items or {}) do
        if row.kind == 'weapon' and row.supported == true then
            local id = lower(rawId)
            local okRecord, record = pcall(Weapon.record, id)
            if not okRecord or not record then
                counts.missingRecord = counts.missingRecord + 1
            else
                local material = materialFor(id, row)
                local profile = profileFor(id, record, row, material)
                if not profile then
                    counts.missingProfile = counts.missingProfile + 1
                else
                    local bw = tonumber(baseWeight[profile])
                    local bv = tonumber(baseValue[profile])
                    if not bw or not bv then
                        counts.missingConfig = counts.missingConfig + 1
                    else
                        local wm = tonumber(weightMult[material]) or tonumber(weightMult.basic) or 1.0
                        local vm = tonumber(valueMult[material]) or tonumber(valueMult.basic) or 1.0
                        local weight = roundStep(bw * wm, cfg.weightStep or 0.05)
                        local valueStep = (profile == 'arrow' or profile == 'bolt' or profile == 'thrown') and 1 or (cfg.valueStep or 5)
                        local value = math.max(1, roundStep(bv * vm, valueStep))

                        items[id] = {
                            kind = 'weapon',
                            weight = weight,
                            requiemValue = value,
                            weaponEconomyMaterial = material,
                            weaponEconomyProfile = profile,
                            weaponEconomySource = 'supported-ordinary',
                            weaponEconomyVersion = 'v0.96z81dq',
                        }
                        counts.records = counts.records + 1
                        counts.byMaterial[material] = (counts.byMaterial[material] or 0) + 1
                        counts.byProfile[profile] = (counts.byProfile[profile] or 0) + 1
                    end
                end
            end
        end
    end
end

return {
    version = 'v0.96z81dq',
    items = items,
    counts = counts,
}
