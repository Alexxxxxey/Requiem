-- Morrowind Requiem v0.96z81cn
-- Shared NPC crafting/enchanting service valuation. Numeric tuning belongs in
-- balance_config.lua so UI preview and GLOBAL transactions use one formula.

local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')
local equipmentStats = require('scripts.Requiem.equipment_stats')

local M = {}

local cfg = balance.npcCraftServices or {}

local function num(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback or 0 end
    return v
end

local function round(v)
    return math.max(0, math.floor(num(v, 0) + 0.5))
end

local function recordById(recordId)
    local id = tostring(recordId or '')
    if id == '' then return nil end
    local candidates = {
        types.Weapon, types.Armor, types.Clothing, types.Book,
        types.Ingredient, types.Miscellaneous, types.Lockpick, types.Probe,
        types.Repair, types.Apparatus, types.Potion,
    }
    for _, t in ipairs(candidates) do
        if t and t.record then
            local ok, rec = pcall(t.record, id)
            if ok and rec then return rec end
        end
    end
    return nil
end

function M.recordValue(recordOrId)
    -- Equipment uses the objective RequiemValue layer when one exists.
    local okRq, rqValue = pcall(equipmentStats.getRequiemValue, recordOrId)
    if okRq and rqValue ~= nil and num(rqValue, 0) > 0 then
        return math.max(0, num(rqValue, 0))
    end
    if recordOrId ~= nil and type(recordOrId) ~= 'string' then
        local ok, value = pcall(function() return recordOrId.value end)
        if ok and value ~= nil then return math.max(0, num(value, 0)) end
    end
    local rec = recordById(recordOrId)
    return math.max(0, num(rec and rec.value, 0))
end

function M.serviceCost(resultValue, section)
    local scfg = cfg[section or ''] or {}
    local fraction = math.max(0, num(scfg.priceFractionOfResultValue, 0.5))
    return round(math.max(0, num(resultValue, 0)) * fraction)
end

function M.smithingCraftValue(resultId, resultCount)
    return round(M.recordValue(resultId) * math.max(1, math.floor(num(resultCount, 1))))
end

function M.smithingTemperValue(baseRecordOrId, multiplier)
    return round(M.recordValue(baseRecordOrId) * math.max(0, num(multiplier, 1)))
end

function M.enchantingRechargeCost(plan)
    if type(plan) ~= 'table' or not plan.record then return 0 end
    local maxCharge = tonumber(plan.maxCharge)
    local amount = tonumber(plan.rechargeAmount)
    if not maxCharge or maxCharge <= 0 or maxCharge ~= maxCharge or maxCharge == math.huge
        or not amount or amount <= 0 or amount ~= amount or amount == math.huge then return 0 end
    local value = M.recordValue(plan.record)
    local fraction = math.max(0, num((cfg.enchanting or {}).rechargePriceFractionOfItemValue))
    -- Charge for the selected soul's actual restoration, capped by the reserve.
    -- Creation still uses its independent fraction of the resulting item value.
    return math.max(1, round(value * fraction * math.min(1, amount / maxCharge)))
end

function M.enchantingValue(plan)
    if type(plan) ~= 'table' then return 0, 0, 0 end
    local ecfg = ((cfg.enchanting or {}).valueFormula or {})
    local powerPointValue = math.max(0, num(ecfg.powerPointValue, 20))
    local useMultiplier = math.max(0, num(ecfg.useMultiplier, 1.0))
    local strikeMultiplier = math.max(0, num(ecfg.strikeMultiplier, 1.25))
    local constantMultiplier = math.max(0, num(ecfg.constantMultiplier, 4.0))
    local chargeSqrtFactor = math.max(0, num(ecfg.chargeSqrtFactor, 0.25))
    local maxChargeMultiplier = math.max(1, num(ecfg.maxChargeMultiplier, 2.0))

    local power = 0
    for _, e in ipairs(plan.effects or {}) do
        power = power + math.max(0, num(e.powerValue, 0))
    end

    local typeMultiplier = constantMultiplier
    if plan.trigger == 'use' then typeMultiplier = useMultiplier
    elseif plan.trigger == 'strike' then typeMultiplier = strikeMultiplier end
    local chargeMultiplier = 1.0
    if plan.trigger == 'strike' then
        local charge = math.max(0, num(plan.charge, 0))
        local cost = math.max(1, num(plan.cost, 1))
        local uses = math.max(1, charge / cost)
        chargeMultiplier = math.min(maxChargeMultiplier, 1.0 + chargeSqrtFactor * math.sqrt(math.max(0, uses - 1.0)))
    end

    local enchantValue = round(power * powerPointValue * typeMultiplier * chargeMultiplier)
    local baseValue = round(M.recordValue(plan.record))
    local finalValue = round(baseValue + enchantValue)
    return finalValue, enchantValue, baseValue, chargeMultiplier
end

return M
