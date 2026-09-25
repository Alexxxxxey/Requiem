---@omw-context global
-- Morrowind Requiem v0.96z81m — authoritative enchanting / recharge / disenchant transactions.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local I = require('openmw.interfaces')
local types = require('openmw.types')
local world = require('openmw.world')

local balance = require('scripts.Requiem.balance_config')
local catalog = require('scripts.Requiem.enchantment_catalog')
local rules = require('scripts.Requiem.enchanting_rules')
local servicePricing = require('scripts.Requiem.service_pricing')

local cfg = balance.enchantingMvp or {}
local Actor, Player, Item = types.Actor, types.Player, types.Item
local Weapon, Armor, Clothing, Book = types.Weapon, types.Armor, types.Clothing, types.Book
local Miscellaneous = types.Miscellaneous
local L = core.l10n('Requiem')
local TAG = '[Requiem:Enchanting]'

local function recordFor(item)
    if not item or not item:isValid() then return nil end
    local candidates = { Weapon, Armor, Clothing, Book }
    for _, t in ipairs(candidates) do
        local okInstance, yes = pcall(t.objectIsInstance, item)
        if okInstance and yes then
            local ok, rec = pcall(t.record, item)
            if ok then return rec end
        end
    end
    return nil
end

local function send(actor, event, data)
    if actor then actor:sendEvent(event, data or {}) end
end

local function fail(actor, event, token, reason)
    send(actor, event, { token=token, ok=false, reason=tostring(reason or 'failed') })
end

local function addGold(actor, amount)
    amount=math.max(0,math.floor(tonumber(amount) or 0))
    if amount<=0 or not actor then return true end
    local okInv,inv=pcall(Actor.inventory,actor)
    if not okInv or not inv then return false end
    local okObj,obj=pcall(world.createObject,'gold_001',amount)
    return okObj and obj and pcall(obj.moveInto,obj,inv) or false
end

local function removeGold(actor, amount)
    amount=math.max(0,math.floor(tonumber(amount) or 0))
    if amount<=0 then return true end
    local okInv,inv=pcall(Actor.inventory,actor)
    if not okInv or not inv then return false end
    local okCount,count=pcall(function() return inv:countOf('gold_001') end)
    if not okCount or (tonumber(count) or 0)<amount then return false end
    local remaining=amount
    local okList,list=pcall(function() return inv:findAll('gold_001') end)
    if not okList or not list then return false end
    for _,stack in ipairs(list) do
        if remaining<=0 then break end
        local take=math.min(remaining,math.max(0,math.floor(tonumber(stack.count) or 0)))
        if take>0 then
            local ok=pcall(function() stack:remove(take) end)
            if not ok then
                addGold(actor,amount-remaining)
                return false
            end
            remaining=remaining-take
        end
    end
    if remaining>0 then addGold(actor,amount-remaining); return false end
    return true
end

local function onDisenchant(data)
    data = data or {}
    local actor, item, token = data.actor, data.item, data.token
    if data.hasFundamentals ~= true then return fail(actor, 'RequiemEnchantingDisenchantResult', token, 'perk-required') end
    if not actor or not item or not item:isValid() then return fail(actor, 'RequiemEnchantingDisenchantResult', token, 'invalid-item') end
    local okInv, inv = pcall(Actor.inventory, actor)
    if not okInv or not inv then return fail(actor, 'RequiemEnchantingDisenchantResult', token, 'no-inventory') end

    local rec = recordFor(item)
    if not rec then return fail(actor, 'RequiemEnchantingDisenchantResult', token, 'unsupported-item-type') end
    local enchantId = tostring(rec.enchant or '')
    if enchantId == '' then return fail(actor, 'RequiemEnchantingDisenchantResult', token, 'item-not-enchanted') end
    if tostring(data.recordId or '') ~= tostring(item.recordId or '') then return fail(actor, 'RequiemEnchantingDisenchantResult', token, 'record-changed') end
    if tostring(data.enchantId or '') ~= enchantId then return fail(actor, 'RequiemEnchantingDisenchantResult', token, 'enchantment-changed') end

    local okRemove = pcall(function() item:remove(1) end)
    if not okRemove then return fail(actor, 'RequiemEnchantingDisenchantResult', token, 'remove-failed') end

    local teaches = {}
    for _, key in ipairs(data.teaches or {}) do teaches[#teaches + 1] = tostring(key) end
    if requiemDebugEnabled() then print(string.format('%s DISENCHANT | record=%s | enchant=%s | learned=%s', TAG, tostring(data.recordId), enchantId, table.concat(teaches, ','))) end
    send(actor, 'RequiemEnchantingDisenchantResult', { token=token, ok=true, teaches=teaches, recordId=tostring(data.recordId or '') })
end

local function createEnchantedItemRecord(plan, resultName, resultValue)
    local effects = {}
    for _, effectPlan in ipairs(plan.effects or {}) do
        effects[#effects + 1] = {
            id = effectPlan.effectId,
            range = plan.trigger == 'strike' and core.magic.RANGE.Touch or core.magic.RANGE.Self,
            area = 0,
            duration = effectPlan.duration,
            magnitudeMin = effectPlan.magnitude,
            magnitudeMax = effectPlan.magnitude,
        }
    end
    if #effects == 0 then return nil, 'no-effects' end

    local enchantDraft = core.magic.enchantments.createRecordDraft({
        type = plan.trigger == 'strike' and core.magic.ENCHANTMENT_TYPE.CastOnStrike or core.magic.ENCHANTMENT_TYPE.ConstantEffect,
        charge = plan.charge,
        cost = plan.cost,
        isAutocalc = false,
        effects = effects,
    })
    local okEnchant, enchantRec = pcall(world.createRecord, enchantDraft)
    if not okEnchant or not enchantRec then return nil, 'enchantment-record-create-failed:'..tostring(enchantRec) end

    local itemDraft
    if plan.kind == 'weapon' then
        itemDraft = Weapon.createRecordDraft({ template=plan.record, name=resultName, enchant=enchantRec.id, isMagical=true, value=resultValue })
    elseif plan.kind == 'armor' then
        itemDraft = Armor.createRecordDraft({ template=plan.record, name=resultName, enchant=enchantRec.id, value=resultValue })
    elseif plan.kind == 'clothing' then
        itemDraft = Clothing.createRecordDraft({ template=plan.record, name=resultName, enchant=enchantRec.id, value=resultValue })
    else
        return nil, 'unsupported-result-kind'
    end
    local okItem, itemRec = pcall(world.createRecord, itemDraft)
    if not okItem or not itemRec then return nil, 'item-record-create-failed:'..tostring(itemRec) end
    return itemRec
end

local function onEnchant(data)
    data = data or {}
    local actor, token = data.actor, data.token
    local item, soulGem = data.item, data.soulGem
    local serviceMode = data.serviceMode == true
    local effectKeys = type(data.effectKeys) == 'table' and data.effectKeys or { tostring(data.effectKey or '') }
    if not serviceMode and data.hasFundamentals ~= true then
        return fail(actor, 'RequiemEnchantingCreateResult', token, 'perk-required')
    end
    if not actor or not item or not soulGem or not item:isValid() or not soulGem:isValid() then
        return fail(actor, 'RequiemEnchantingCreateResult', token, 'invalid-selection')
    end
    local okInv, inv = pcall(Actor.inventory, actor)
    if not okInv or not inv then return fail(actor, 'RequiemEnchantingCreateResult', token, 'no-inventory') end

    local plan, reason = rules.creationPlan(item, soulGem, effectKeys, {
        maxSoulPower = serviceMode and 600 or (tonumber(data.maxSoulPower) or 0),
        allowDual = serviceMode or data.allowDual == true,
        dualMultiplier = tonumber(data.dualMultiplier),
    })
    if not plan then return fail(actor, 'RequiemEnchantingCreateResult', token, reason) end
    local effectNames = {}
    for _, effectPlan in ipairs(plan.effects or {}) do
        if not catalog.isLearnable(effectPlan.effectKey) then
            return fail(actor, 'RequiemEnchantingCreateResult', token, 'effect-not-learnable')
        end
        effectNames[#effectNames + 1] = L(effectPlan.effectDef.nameKey)
    end

    local resultName = L('EnchantingResultName', {
        item=tostring(plan.record.name or plan.itemRecordId),
        effect=table.concat(effectNames, ' + '),
    })
    local resultValue = select(1, servicePricing.enchantingValue(plan))
    local serviceCost = serviceMode and servicePricing.serviceCost(resultValue, 'enchanting') or 0
    if serviceMode and not removeGold(actor, serviceCost) then
        return fail(actor, 'RequiemEnchantingCreateResult', token, 'not-enough-gold')
    end
    local itemRec, createReason = createEnchantedItemRecord(plan, resultName, resultValue)
    if not itemRec then
        if serviceCost>0 then addGold(actor,serviceCost) end
        return fail(actor, 'RequiemEnchantingCreateResult', token, createReason)
    end

    local sourceCondition = nil
    pcall(function() sourceCondition = Item.itemData(item).condition end)
    local okObj, resultObj = pcall(world.createObject, itemRec.id, 1)
    if not okObj or not resultObj then if serviceCost>0 then addGold(actor,serviceCost) end; return fail(actor, 'RequiemEnchantingCreateResult', token, 'result-object-create-failed') end
    local okMove = pcall(resultObj.moveInto, resultObj, inv)
    if not okMove then pcall(resultObj.remove, resultObj, 1); if serviceCost>0 then addGold(actor,serviceCost) end; return fail(actor, 'RequiemEnchantingCreateResult', token, 'result-move-failed') end
    if sourceCondition ~= nil then pcall(function() Item.itemData(resultObj).condition = sourceCondition end) end

    local okSource = pcall(function() item:remove(1) end)
    if not okSource then pcall(resultObj.remove, resultObj, 1); if serviceCost>0 then addGold(actor,serviceCost) end; return fail(actor, 'RequiemEnchantingCreateResult', token, 'source-remove-failed') end
    local okSoul = pcall(function() soulGem:remove(1) end)
    if not okSoul then
        -- Do not duplicate the generated item if the soul could not be consumed.
        pcall(resultObj.remove, resultObj, 1)
        if serviceCost>0 then addGold(actor,serviceCost) end
        return fail(actor, 'RequiemEnchantingCreateResult', token, 'soul-remove-failed')
    end

    if requiemDebugEnabled() then print(string.format('%s CREATE | source=%s | result=%s | effects=%s | kind=%s | soul=%s(%s) | soulCap=%s | cap=%.1f | budget=%.1f | dual=%s x%.2f | charge=%.1f cost=%.1f',
        TAG, tostring(plan.itemRecordId), tostring(itemRec.id), table.concat(plan.effectKeys or {}, ','), plan.kind,
        tostring(plan.soul.soulId), tostring(plan.soul.power), tostring(data.maxSoulPower),
        plan.capacity, plan.budget, tostring(plan.dualEffect), plan.dualMultiplier, plan.charge, plan.cost)) end
    if serviceMode then if requiemDebugEnabled() then print(string.format('%s NPC SERVICE | create | resultValue=%d | cost=%d',TAG,resultValue,serviceCost)) end end
    send(actor, 'RequiemEnchantingCreateResult', {
        token=token, ok=true, resultRecordId=itemRec.id, resultName=resultName,
        effectKeys=plan.effectKeys, effectCount=plan.effectCount, trigger=plan.trigger,
        serviceMode=serviceMode, serviceCost=serviceCost, resultValue=resultValue,
    })
end

local function onRecharge(data)
    data = data or {}
    local actor, token = data.actor, data.token
    local item, soulGem = data.item, data.soulGem
    local serviceMode = data.serviceMode == true
    if not serviceMode and data.hasFundamentals ~= true then
        return fail(actor, 'RequiemEnchantingRechargeResult', token, 'perk-required')
    end
    if not actor or not item or not soulGem or not item:isValid() or not soulGem:isValid() then
        return fail(actor, 'RequiemEnchantingRechargeResult', token, 'invalid-selection')
    end
    local plan, reason = rules.rechargePlan(item, soulGem)
    if not plan then return fail(actor, 'RequiemEnchantingRechargeResult', token, reason) end
    local serviceCost = serviceMode and servicePricing.enchantingRechargeCost(plan) or 0
    if serviceMode and not removeGold(actor, serviceCost) then
        return fail(actor, 'RequiemEnchantingRechargeResult', token, 'not-enough-gold')
    end

    local okData, itemData = pcall(Item.itemData, item)
    if not okData or not itemData then if serviceCost>0 then addGold(actor,serviceCost) end; return fail(actor, 'RequiemEnchantingRechargeResult', token, 'item-data-failed') end
    local oldCharge = plan.currentCharge
    local okSet = pcall(function() itemData.enchantmentCharge = plan.resultCharge end)
    if not okSet then if serviceCost>0 then addGold(actor,serviceCost) end; return fail(actor, 'RequiemEnchantingRechargeResult', token, 'charge-set-failed') end
    local okSoul = pcall(function() soulGem:remove(1) end)
    if not okSoul then
        pcall(function() itemData.enchantmentCharge = oldCharge end)
        if serviceCost>0 then addGold(actor,serviceCost) end
        return fail(actor, 'RequiemEnchantingRechargeResult', token, 'soul-remove-failed')
    end

    if requiemDebugEnabled() then print(string.format('%s RECHARGE | item=%s | %.1f -> %.1f / %.1f | soul=%s(%s)', TAG,
        tostring(item.recordId), plan.currentCharge, plan.resultCharge, plan.maxCharge,
        tostring(plan.soul.soulId), tostring(plan.soul.power))) end
    send(actor, 'RequiemEnchantingRechargeResult', {
        token=token, ok=true, recordId=tostring(item.recordId or ''),
        oldCharge=plan.currentCharge, newCharge=plan.resultCharge, maxCharge=plan.maxCharge,
        serviceMode=serviceMode, serviceCost=serviceCost,
    })
end

local function registerSoulGemOverride()
    if cfg.enabled == false or not I.ItemUsage or type(I.ItemUsage.addHandlerForType) ~= 'function' then return end
    I.ItemUsage.addHandlerForType(Miscellaneous, function(item, actor)
        if not actor then return end
        local okPlayer, isPlayer = pcall(Player.objectIsInstance, actor)
        if not okPlayer or not isPlayer then return end
        local soul = rules.soulInfo(item)
        if not soul then return end
        actor:sendEvent('RequiemEnchantingOpenMenu', { source='filled-soul-gem', soulGem=item })
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(string.format('%s SOUL GEM USE OVERRIDE | gem=%s | soul=%s | power=%.1f', TAG, soul.recordId, soul.soulId, soul.power)) end
        end
        return false
    end)
    if requiemDebugEnabled() then print(TAG..' SOUL GEM USE OVERRIDE READY | filled soul gem -> Requiem enchanting menu') end
end

registerSoulGemOverride()
if requiemDebugEnabled() then print('[Requiem:Enchanting] v0.96z81m GLOBAL armed | perk-gated create+recharge+disenchant | soul-value gates | dual-effects') end

return {
    eventHandlers = {
        RequiemEnchantingDisenchant = onDisenchant,
        RequiemEnchantingCreate = onEnchant,
        RequiemEnchantingRecharge = onRecharge,
    },
}
