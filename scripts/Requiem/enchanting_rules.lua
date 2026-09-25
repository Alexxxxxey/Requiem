-- Morrowind Requiem v0.96z81m
-- Shared enchanting eligibility / soul / power rules used by PLAYER preview and
-- GLOBAL authoritative transactions. All tuning lives in balance_config.lua.

local core = require('openmw.core')
local types = require('openmw.types')

local balance = require('scripts.Requiem.balance_config')
local catalog = require('scripts.Requiem.enchantment_catalog')
local itemOverrides = require('scripts.Requiem.enchanting_item_overrides')

local M = {}
local Weapon, Armor, Clothing = types.Weapon, types.Armor, types.Clothing
local Miscellaneous, Creature, Item = types.Miscellaneous, types.Creature, types.Item
local cfg = ((balance.enchantingMvp or {}).creation or {})

local function lower(v) return string.lower(tostring(v or '')) end

function M.recordAndKind(item)
    if not item or not item:isValid() then return nil, nil end
    local defs = {
        { t=Weapon, kind='weapon' },
        { t=Armor, kind='armor' },
        { t=Clothing, kind='clothing' },
        { t=types.Book, kind='book' },
    }
    for _, def in ipairs(defs) do
        local okInstance, yes = pcall(def.t.objectIsInstance, item)
        if okInstance and yes then
            local ok, rec = pcall(def.t.record, item)
            if ok and rec then return rec, def.kind end
        end
    end
    return nil, nil
end

local function allowedWeaponType(t)
    return t ~= Weapon.TYPE.Arrow
        and t ~= Weapon.TYPE.Bolt
        and t ~= Weapon.TYPE.MarksmanThrown
end

local function allowedClothingType(t)
    return t == Clothing.TYPE.Ring
        or t == Clothing.TYPE.Amulet
        or t == Clothing.TYPE.Robe
        or t == Clothing.TYPE.LGlove
        or t == Clothing.TYPE.RGlove
end

function M.canEnchantItem(item)
    local rec, kind = M.recordAndKind(item)
    if not rec then return false, 'unsupported-item', nil, nil end
    if kind ~= 'weapon' and kind ~= 'armor' and kind ~= 'clothing' then
        return false, 'unsupported-item', rec, kind
    end
    if kind == 'weapon' and not allowedWeaponType(rec.type) then
        return false, 'unsupported-weapon-type', rec, kind
    end
    if kind == 'clothing' and not allowedClothingType(rec.type) then
        return false, 'unsupported-clothing-type', rec, kind
    end
    if tostring(rec.enchant or '') ~= '' then
        return false, 'already-enchanted', rec, kind
    end
    if (tonumber(rec.enchantCapacity) or 0) <= 0 then
        return false, 'no-enchant-capacity', rec, kind
    end
    if tostring(rec.mwscript or '') ~= '' then
        return false, 'script-sensitive', rec, kind
    end
    if itemOverrides.looksUnique(tostring(item.recordId or rec.id or '')) then
        return false, 'unique-or-quest-id', rec, kind
    end
    return true, 'ok', rec, kind
end

function M.effectCompatible(effectKey, kind)
    local def = catalog.get(effectKey)
    if not def or def.policy ~= 'learnable' then return false end
    return def.applyTo and def.applyTo[tostring(kind or '')] == true
end

function M.effectRecord(effectKey)
    local def = catalog.get(effectKey)
    if not def then return nil, nil end
    for _, id in ipairs(def.aliases or {}) do
        id = tostring(id or '')
        if id ~= '' then
            local ok, rec = pcall(function() return core.magic.effects.records[id] end)
            if ok and rec then return rec, id end
        end
    end
    return nil, nil
end

function M.soulInfo(item)
    if not item or not item:isValid() then return nil end
    local okMisc, isMisc = pcall(Miscellaneous.objectIsInstance, item)
    if not okMisc or not isMisc then return nil end
    local okRec, rec = pcall(Miscellaneous.record, item)
    if not okRec or not rec then return nil end
    local okData, data = pcall(Item.itemData, item)
    if not okData or not data then return nil end
    local soulId = lower(data.soul)
    if soulId == '' then return nil end

    local soulName = soulId
    local soulPower = 0
    local okCreature, creatureRec = pcall(Creature.record, soulId)
    if okCreature and creatureRec then
        soulName = tostring(creatureRec.name or soulId)
        soulPower = math.max(0, tonumber(creatureRec.soulValue) or 0)
    end
    return {
        item=item, record=rec, recordId=tostring(item.recordId or rec.id or ''),
        soulId=soulId, soulName=soulName, power=soulPower,
    }
end

local function normalizeEffectKeys(effectKeys)
    local out, seen = {}, {}
    if type(effectKeys) == 'table' then
        for _, key in ipairs(effectKeys) do
            key = tostring(key or '')
            if key ~= '' and not seen[key] then
                seen[key] = true
                out[#out + 1] = key
            end
        end
    else
        local key = tostring(effectKeys or '')
        if key ~= '' then out[1] = key end
    end
    return out
end

function M.creationPlan(item, soulGem, effectKeys, options)
    options = options or {}
    local okItem, reason, rec, kind = M.canEnchantItem(item)
    if not okItem then return nil, reason end

    local keys = normalizeEffectKeys(effectKeys)
    if #keys == 0 then return nil, 'no-effect-selected' end
    if #keys > 2 then return nil, 'too-many-effects' end
    if #keys > 1 and options.allowDual ~= true then return nil, 'dual-effect-locked' end

    local soul = M.soulInfo(soulGem)
    if not soul then return nil, 'invalid-soul-gem' end
    if soul.power <= 0 then return nil, 'zero-soul-power' end
    local maxSoulPower = tonumber(options.maxSoulPower)
    if maxSoulPower ~= nil and maxSoulPower >= 0 and soul.power > maxSoulPower + 1e-6 then
        return nil, 'soul-too-strong'
    end

    local capacity = math.max(0, tonumber(rec.enchantCapacity) or 0)
    local budget = math.min(capacity, soul.power)
    if budget <= 0 then return nil, 'zero-budget' end

    local divisor = math.max(0.01, tonumber(cfg.budgetPerPowerPoint) or 10.0)
    local normalPowerValue = math.floor(budget / divisor + 1e-6)
    normalPowerValue = math.max(1, math.min(math.max(1, tonumber(cfg.maximumPowerValue) or 50), normalPowerValue))

    local dualMultiplier = #keys > 1
        and math.max(0.01, math.min(1.0, tonumber(options.dualMultiplier) or tonumber(cfg.dualEffectPowerMultiplier) or 0.60))
        or 1.0
    local trigger = kind == 'weapon' and 'strike' or 'constant'
    local effectPlans = {}
    local totalScaledPower = 0.0

    for _, effectKey in ipairs(keys) do
        if not M.effectCompatible(effectKey, kind) then return nil, 'incompatible-effect' end
        local def = catalog.get(effectKey)
        local effectRec, effectId = M.effectRecord(effectKey)
        if not def or not effectRec or not effectId then return nil, 'missing-effect-record' end

        local scaledPower = math.max(1, math.floor(normalPowerValue * dualMultiplier + 0.5))
        local duration, magnitude = 0, 0
        if effectRec.hasMagnitude == true then
            magnitude = scaledPower
            if effectRec.hasDuration == true then
                duration = math.max(1, tonumber(cfg.weaponDurationSeconds) or 1)
            end
        elseif effectRec.hasDuration == true then
            duration = scaledPower
        end

        totalScaledPower = totalScaledPower + scaledPower
        effectPlans[#effectPlans + 1] = {
            effectKey = effectKey,
            effectDef = def,
            effectRecord = effectRec,
            effectId = effectId,
            powerValue = scaledPower,
            magnitude = magnitude,
            duration = duration,
        }
    end

    local charge, cost = 0, 0
    if trigger == 'strike' then
        charge = math.max(1, math.floor(soul.power * math.max(0.01, tonumber(cfg.weaponChargeFromSoulMultiplier) or 1.0) + 0.5))
        cost = math.max(1, math.floor(totalScaledPower * math.max(0.01, tonumber(cfg.weaponChargeCostPerPowerPoint) or 1.0) + 0.5))
        cost = math.min(cost, charge)
    end

    local first = effectPlans[1]
    return {
        item=item, record=rec, kind=kind,
        itemRecordId=tostring(item.recordId or rec.id or ''),
        soul=soul,
        effectKeys=keys,
        effects=effectPlans,
        effectCount=#effectPlans,
        dualEffect=#effectPlans > 1,
        dualMultiplier=dualMultiplier,
        capacity=capacity, soulPower=soul.power, budget=budget, normalPowerValue=normalPowerValue,
        trigger=trigger, charge=charge, cost=cost,

        -- Backward-compatible first-effect fields for older UI helpers.
        effectKey=first.effectKey, effectDef=first.effectDef, effectRecord=first.effectRecord,
        effectId=first.effectId, powerValue=first.powerValue,
        duration=first.duration, magnitude=first.magnitude,
    }, 'ok'
end

function M.rechargeInfo(item)
    if not item or not item:isValid() then return nil end
    local rec, kind = M.recordAndKind(item)
    if not rec then return nil end
    local enchantId = tostring(rec.enchant or '')
    if enchantId == '' then return nil end
    local okEnchant, ench = pcall(function() return core.magic.enchantments.records[enchantId] end)
    if not okEnchant or not ench then return nil end
    local maxCharge = math.max(0, tonumber(ench.charge) or 0)
    if maxCharge <= 0 then return nil end
    local okData, data = pcall(Item.itemData, item)
    if not okData or not data then return nil end
    local current = tonumber(data.enchantmentCharge)
    if current == nil then current = maxCharge end
    current = math.max(0, math.min(maxCharge, current))
    local missing = math.max(0, maxCharge-current)
    return {
        item=item, record=rec, kind=kind, enchantId=enchantId, enchantment=ench,
        maxCharge=maxCharge, currentCharge=current, missingCharge=missing,
    }
end

function M.rechargePlan(item, soulGem)
    local info = M.rechargeInfo(item)
    if not info then return nil, 'invalid-recharge-item' end
    if info.missingCharge <= 0.001 then return nil, 'already-full' end
    local soul = M.soulInfo(soulGem)
    if not soul or soul.power <= 0 then return nil, 'invalid-soul-gem' end
    local amount = math.min(info.missingCharge, soul.power * math.max(0.01, tonumber(cfg.rechargeSoulPowerMultiplier) or 1.0))
    if amount <= 0 then return nil, 'zero-recharge' end
    info.soul = soul
    info.rechargeAmount = amount
    info.resultCharge = math.min(info.maxCharge, info.currentCharge + amount)
    return info, 'ok'
end

return M
