-- Morrowind Requiem v0.96z81dm
-- Complete armor weight + objective-value layer.
--
-- Ordinary complete families use configured no-shield set targets. Incomplete
-- families, faction pieces, artifacts and named uniques use armorSpecialEconomy.
-- Armor Rating, material, smithing policy, durability and enchantments remain
-- independent. Durability/condition never modifies RequiemValue.

local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')
local supportManifest = require('scripts.Requiem.equipment_set_manifest')
local armorBalance = require('scripts.Requiem.equipment_armor_balance')
local physicalMaterial = require('scripts.Requiem.equipment_physical_material')

local Armor = types.Armor
local cfg = balance.economy or {}
local familyValues = cfg.armorSetValue or {}
local familyWeights = cfg.armorSetWeight or {}
local specialEconomy = cfg.armorSpecialEconomy or {}
local valueShares = cfg.armorSlotShare or {}
local weightShares = cfg.armorWeightSlotShare or {}
local shieldValueShares = cfg.armorShieldValueShare or { buckler = 0.15, shield = 0.25, tower = 0.30 }
local shieldWeightShares = cfg.armorShieldWeightShare or { buckler = 0.12, shield = 0.20, tower = 0.28 }

local SLOT_BY_TYPE = {
    [Armor.TYPE.Helmet] = 'helmet',
    [Armor.TYPE.Cuirass] = 'cuirass',
    [Armor.TYPE.LPauldron] = 'leftPauldron',
    [Armor.TYPE.RPauldron] = 'rightPauldron',
    [Armor.TYPE.LGauntlet] = 'leftGauntlet',
    [Armor.TYPE.RGauntlet] = 'rightGauntlet',
    [Armor.TYPE.LBracer] = 'leftBracer',
    [Armor.TYPE.RBracer] = 'rightBracer',
    [Armor.TYPE.Greaves] = 'greaves',
    [Armor.TYPE.Boots] = 'boots',
    [Armor.TYPE.Shield] = 'shield',
}

local function lower(value)
    return string.lower(tostring(value or ''))
end

local function round(value)
    return math.max(0, math.floor((tonumber(value) or 0) + 0.5))
end

local function shallowCopy(src)
    local out = {}
    for k, v in pairs(src or {}) do out[k] = v end
    return out
end

local function valueAllocation(setValue)
    setValue = math.max(0, round(setValue))
    local hand = round(setValue * 0.075)
    local pauldron = math.max(0, math.floor(setValue * 0.05))
    local out = {
        greaves = round(setValue * 0.20),
        helmet = round(setValue * 0.10),
        boots = round(setValue * 0.10),
        leftPauldron = pauldron,
        rightPauldron = pauldron,
        leftGauntlet = hand,
        rightGauntlet = hand,
        leftBracer = hand,
        rightBracer = hand,
    }
    out.cuirass = math.max(0, setValue
        - out.greaves - out.helmet - out.boots
        - out.leftPauldron - out.rightPauldron
        - out.leftGauntlet - out.rightGauntlet)
    return out
end

local function shieldKind(recordId)
    local id = lower(recordId)
    if id:find('buckler', 1, true) then return 'buckler' end
    if id:find('tower', 1, true) or id:find('tshield', 1, true) then return 'tower' end
    return 'shield'
end

local items = {}
local counts = {
    records = 0,
    weight = 0,
    value = 0,
    shields = 0,
    standard = 0,
    special = 0,
    inherited = 0,
}

local function recordSlot(recordId)
    local okRecord, record = pcall(Armor.record, recordId)
    if not okRecord or not record then return nil end
    return SLOT_BY_TYPE[record.type]
end

local function setItem(recordId, family, slot, spec, source)
    if not slot or not spec then return false end
    local out = {
        kind = 'armor',
        armorEconomyFamily = family,
        armorEconomySlot = slot,
        armorEconomySource = source,
        armorEconomyVersion = 'v0.96z81dm',
    }

    local directValue = tonumber(spec.value)
    local directWeight = tonumber(spec.weight)
    local setValue = tonumber(spec.setValue)
    local setWeight = tonumber(spec.setWeight)

    if directValue ~= nil then
        out.requiemValue = round(directValue)
    elseif setValue ~= nil then
        if slot == 'shield' then
            local kind = shieldKind(recordId)
            out.requiemValue = round(setValue * (tonumber(shieldValueShares[kind]) or 0.25))
            out.armorShieldValueKind = kind
        else
            local allocation = valueAllocation(setValue)
            out.requiemValue = allocation[slot]
            if out.requiemValue == nil and valueShares[slot] then
                out.requiemValue = round(setValue * (tonumber(valueShares[slot]) or 0))
            end
        end
    end

    if directWeight ~= nil then
        out.weight = math.max(0.0, directWeight)
    elseif setWeight ~= nil then
        if slot == 'shield' then
            local kind = shieldKind(recordId)
            out.weight = math.max(0.0, setWeight * (tonumber(shieldWeightShares[kind]) or 0.20))
            out.armorShieldWeightKind = kind
        elseif weightShares[slot] then
            out.weight = math.max(0.0, setWeight * (tonumber(weightShares[slot]) or 0))
        end
    end

    if out.requiemValue == nil and out.weight == nil then return false end
    items[lower(recordId)] = out
    counts.records = counts.records + 1
    if out.requiemValue ~= nil then counts.value = counts.value + 1 end
    if out.weight ~= nil then counts.weight = counts.weight + 1 end
    if slot == 'shield' then counts.shields = counts.shields + 1 end
    if source == 'standard-family' then counts.standard = counts.standard + 1 end
    if source == 'special-target' then counts.special = counts.special + 1 end
    return true
end

-- 1) Ordinary complete managed families.
for recordId, row in pairs(supportManifest.items or {}) do
    if row.kind == 'armor' and row.supported == true and row.family then
        local setValue = tonumber(familyValues[row.family])
        local setWeight = tonumber(familyWeights[row.family])
        if setValue or setWeight then
            setItem(recordId, row.family, recordSlot(recordId), {
                setValue = setValue,
                setWeight = setWeight,
            }, 'standard-family')
        end
    end
end

-- 2) Explicit non-set families and artifacts from the final Armor Rating layer.
-- equipment_armor_balance is the source of truth for which odd records belong
-- together, so economy does not duplicate another record-id classification map.
for recordId, armorRow in pairs(armorBalance.items or {}) do
    local id = lower(recordId)
    if not items[id] then
        local key = armorRow.armorBalanceFamily
        local spec = key and specialEconomy[key] or nil
        if spec then
            setItem(recordId, key, recordSlot(recordId), spec, 'special-target')
        end
    end
end

-- 3) Named/enchantment variants with an explicit static modelMatchBase inherit
-- exact logical mass and objective value from their balanced physical base.
local changed = true
local passes = 0
while changed and passes < 5 do
    changed = false
    passes = passes + 1
    for recordId, row in pairs(physicalMaterial.items or {}) do
        local id = lower(recordId)
        if row.kind == 'armor' and row.modelMatchBase and not items[id] then
            local baseId = lower(row.modelMatchBase)
            local base = items[baseId]
            if base then
                local copy = shallowCopy(base)
                copy.armorEconomyFamily = 'inherits:' .. baseId
                copy.armorEconomySource = 'static-model-base'
                copy.armorEconomyVersion = 'v0.96z81dm'
                items[id] = copy
                counts.records = counts.records + 1
                if copy.requiemValue ~= nil then counts.value = counts.value + 1 end
                if copy.weight ~= nil then counts.weight = counts.weight + 1 end
                if copy.armorEconomySlot == 'shield' then counts.shields = counts.shields + 1 end
                counts.inherited = counts.inherited + 1
                changed = true
            end
        end
    end
end

-- 2026-10-26: reviewed enchantment/rarity prices are exact item overrides.
-- Apply after physical-base inheritance so an enchanted variant neither loses
-- its premium nor passes that premium to other same-model variants. Ordinary
-- family prices, all weights, Armor Rating and Smithing policy stay independent.
for recordId, value in pairs(cfg.armorValues or {}) do
    -- equipment_stats already resolves museum `_x` identities to their main
    -- source. Materialize that same entry only when the alias has an exact
    -- price, so its value can be authored independently without mutating main.
    if type(recordId) == 'string' and recordId:sub(-2) == '_x' and not items[recordId] then
        local base = items[recordId:sub(1, -3)]
        if base and recordSlot(recordId) == base.armorEconomySlot then
            items[recordId] = shallowCopy(base)
            counts.records = counts.records + 1
            if base.requiemValue ~= nil then counts.value = counts.value + 1 end
            if base.weight ~= nil then counts.weight = counts.weight + 1 end
            if base.armorEconomySlot == 'shield' then counts.shields = counts.shields + 1 end
        end
    end
    assert(type(recordId) == 'string' and recordId == lower(recordId)
        and items[recordId], 'Unmanaged exact armor value: ' .. tostring(recordId))
    assert(type(value) == 'number' and value == math.floor(value)
        and value >= 0 and value <= 2147483647,
        'Exact armor value must be an integer in 0..2147483647: ' .. recordId)
    items[recordId].requiemValue = value
    items[recordId].armorEconomyPriceSource = 'exact-item'
end

return {
    version = 'v0.96z81dm',
    items = items,
    counts = counts,
}
