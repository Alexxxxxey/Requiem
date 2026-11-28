-- Shared weapon-only charge quote. Perk fractions and worn percent bonuses
-- combine once, under the existing Enchanting cap and minimum payment.
local balance = require('scripts.Requiem.balance_config')
local cfg = balance.enchantingMvp.bowOnStrike
local M = {}

function M.localActor()
    local ok, actor = pcall(require, 'openmw.self')
    return ok and actor or nil
end

function M.localPerkReduction()
    local I = require('openmw.interfaces')
    local perks = I.RequiemPerks
    local status = {}
    if perks and type(perks.getEnchantingStatus) == 'function' then
        local ok, value = pcall(perks.getEnchantingStatus)
        if ok and type(value) == 'table' then status = value end
    end
    return status.fundamentals == true and (tonumber(status.weaponChargeCostReduction) or 0) or 0
end

function M.reduction(actor, perkReduction)
    if perkReduction == nil then
        perkReduction = actor and actor == M.localActor() and M.localPerkReduction() or 0
    end
    local bonus = actor and require('scripts.Requiem.pure_bonuses').effectMagnitude(actor, 'weaponChargeCostReduction') or 0
    return math.max(0, math.min(cfg.maximumCostReduction,
        math.max(0, tonumber(perkReduction) or 0) + math.max(0, tonumber(bonus) or 0) / 100))
end

function M.cost(base, actor, perkReduction, minimumCost)
    return math.max(minimumCost or cfg.minimumCost, (tonumber(base) or 0) * (1 - M.reduction(actor, perkReduction)))
end

-- Native unowned Use/Strike weapons still debit in the engine. Refund only
-- their observed debit in GLOBAL, where carried ItemData is writable. Exact
-- charge comparison makes a duplicate/stale observation harmless.
function M.refundNative(data)
    local types = require('openmw.types')
    local actor, item = data and data.actor, data and data.item
    if not actor or not item or not actor:isValid() or not item:isValid()
        or not types.Weapon.objectIsInstance(item) then return end
    local Actor = types.Actor
    local equipped = Actor.getEquipment(actor, Actor.EQUIPMENT_SLOT.CarriedRight)
    local selected = Actor.getSelectedEnchantedItem(actor)
    if item ~= equipped and item ~= selected then return end
    local strike = require('scripts.Requiem.bow_enchantments')
    if strike.source(item) or strike.meleeSource(item)
        or require('scripts.Requiem.staff_profiles').forItem(item) then return end
    local info = require('scripts.Requiem.enchanting_rules').rechargeInfo(item)
    local previous, expected = tonumber(data.previousCharge), tonumber(data.currentCharge)
    if not info or not previous or not expected or previous <= expected
        or previous > info.maxCharge or math.abs(info.currentCharge - expected) > 0.000001 then return end
    local reduction = M.reduction(actor, data.perkReduction)
    local target = math.min(info.maxCharge, expected + (previous - expected) * reduction)
    if target > expected then types.Item.itemData(item).enchantmentCharge = target end
end

return M
