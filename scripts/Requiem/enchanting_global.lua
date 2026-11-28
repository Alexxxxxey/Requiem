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
local staffs = require('scripts.Requiem.staff_enchanting')
local activeItems = require('scripts.Requiem.active_item_enchanting')
local rules = require('scripts.Requiem.enchanting_rules')
local servicePricing = require('scripts.Requiem.service_pricing')
local service = require('scripts.Requiem.enchanting_service')
local daedraEquipment = require('scripts.Requiem.daedra_equipment_rules')
local storage = require('openmw.storage')

local cfg = balance.enchantingMvp or {}
local bows=require('scripts.Requiem.bow_enchantments_global')
local Actor, Player, Item = types.Actor, types.Player, types.Item
local Weapon, Armor, Clothing, Book = types.Weapon, types.Armor, types.Clothing, types.Book
local Miscellaneous = types.Miscellaneous
local L = core.l10n('Requiem')
local TAG = '[Requiem:Enchanting]'
local crafted,craftedProfiles,craftedItemProfiles,staffKnowledge={},{},{},{}
-- Existing crafted-record save state owns provenance. This section is only a
-- read-only cross-context projection for physical handling and ranged identity
-- of opaque records.
local craftedOrigins = {}
local craftedOriginSection = storage.globalSection('RequiemEnchantingOrigins')
local function publishCraftedOrigins()
    craftedOrigins = {}
    local kinds,payloads,enchantments={},{},{}
    for id,entry in pairs(crafted) do
        if entry.baseId then
            local key=string.lower(id)
            craftedOrigins[key] = entry.baseId
            kinds[key]=entry.kind or 'staff'
            if entry.kind=='weapon' then
                enchantments[key]=entry.enchantmentId
                payloads[key]=entry.payloadEnchantmentId
            end
        end
    end
    craftedOriginSection:set('origins', craftedOrigins)
    craftedOriginSection:set('kinds', kinds)
    craftedOriginSection:set('payloads', payloads)
    craftedOriginSection:set('enchantments', enchantments)
end
local cursedOrigins = {}
local cursedOriginSection = storage.globalSection('RequiemDaedraEquipmentOrigins')
local function publishCursedOrigins()
    cursedOriginSection:set('origins', cursedOrigins)
end
local function registerStaff(entry)
    local profile=staffs.profile(entry)
    if profile then crafted[entry.recordId]=entry;craftedProfiles[entry.recordId]=profile end
end
local function registerCrafted(entry)
    if type(entry)~='table' then return end
    if entry.kind=='active-item' then
        local profile=activeItems.profile(entry)
        if profile then crafted[entry.recordId]=entry;craftedItemProfiles[entry.recordId]=profile end
    elseif entry.kind=='apparel' then
        if type(entry.recordId)=='string'and entry.recordId:lower():sub(1,10)=='generated:'
            and (entry.sourceKind=='armor'or entry.sourceKind=='clothing')
            and type(entry.baseId)=='string'and type(entry.enchantmentId)=='string'
            and type(entry.effectKeys)=='table'and type(entry.effects)=='table' then
            crafted[entry.recordId]=entry
        end
    elseif entry.kind=='weapon' then
        local id,base=tostring(entry.recordId or ''),tostring(entry.baseId or '')
        if string.sub(string.lower(id),1,10)=='generated:' and base~='' then
            crafted[id]={kind='weapon',recordId=id,baseId=base,
                enchantmentId=entry.enchantmentId,payloadEnchantmentId=entry.payloadEnchantmentId}
        end
    else
        registerStaff(entry)
    end
end
local function publishStaffs(actor)
    if actor then
        local entries,itemEntries,apparelEntries={},{},{}
        for id in pairs(craftedProfiles) do entries[id]=crafted[id] end
        for id in pairs(craftedItemProfiles)do itemEntries[id]=crafted[id]end
        for id,entry in pairs(crafted)do if entry.kind=='apparel'then apparelEntries[id]=entry end end
        actor:sendEvent('RequiemEnchantingStaffProfiles',{entries=entries,itemEntries=itemEntries,
            apparelEntries=apparelEntries,
            known=staffKnowledge[tostring(actor.id)] or {}})
    end
end
local function learnedStaffs(actor)
    local key=tostring(actor.id)
    staffKnowledge[key]=staffKnowledge[key] or {}
    return staffKnowledge[key]
end
local function owns(actor,item)
    return item and item:isValid() and item.parentContainer==actor and item.count>0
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

    if not owns(actor,item) then return fail(actor,'RequiemEnchantingDisenchantResult',token,'item-not-owned') end
    local rec,kind = rules.recordAndKind(item)
    if not rec then return fail(actor, 'RequiemEnchantingDisenchantResult', token, 'unsupported-item-type') end
    local enchantId = tostring(rec.enchant or '')
    if enchantId == '' then return fail(actor, 'RequiemEnchantingDisenchantResult', token, 'item-not-enchanted') end
    if tostring(data.recordId or '') ~= tostring(item.recordId or '') then return fail(actor, 'RequiemEnchantingDisenchantResult', token, 'record-changed') end
    if tostring(data.enchantId or '') ~= enchantId then return fail(actor, 'RequiemEnchantingDisenchantResult', token, 'enchantment-changed') end

    local plan=rules.disenchantPlan(item,kind=='staff' and learnedStaffs(actor) or nil)
    if not plan or not plan.allowed then
        return fail(actor,'RequiemEnchantingDisenchantResult',token,plan and plan.reason or 'unsupported-item-type')
    end
    local teaches=plan.teaches

    local okRemove = pcall(function() item:remove(1) end)
    if not okRemove then return fail(actor, 'RequiemEnchantingDisenchantResult', token, 'remove-failed') end

    if kind=='staff' then learnedStaffs(actor)[teaches[1]]=true end
    if requiemDebugEnabled() then print(string.format('%s DISENCHANT | record=%s | enchant=%s | learned=%s', TAG, tostring(data.recordId), enchantId, table.concat(teaches, ','))) end
    send(actor, 'RequiemEnchantingDisenchantResult', { token=token, ok=true, teaches=teaches, recordId=tostring(data.recordId or '') })
end

local function createEnchantedItemRecord(plan, resultName, resultValue)
    local effects = {}
    for _, effectPlan in ipairs(plan.effects or {}) do
        effects[#effects + 1] = {
            id = effectPlan.effectId,
            range = effectPlan.range or (plan.staffProfile and not (plan.staffProfile.targetSelf or plan.staffProfile.kind=='self')
                and core.magic.RANGE.Target or (plan.trigger == 'strike' and core.magic.RANGE.Touch or core.magic.RANGE.Self)),
            area = 0,
            duration = effectPlan.duration,
            magnitudeMin = effectPlan.magnitude,
            magnitudeMax = effectPlan.magnitude,
        }
    end
    if #effects == 0 then return nil, 'no-effects' end

    -- Melee contact is paid/delivered by the shared Requiem owner. Its real
    -- rows stay on a separate payload; inert summary rows have zero AI rating.
    -- Ranged weapons retain their native trigger and ammunition payment path.
    local ownedMelee=plan.kind=='weapon' and plan.trigger=='strike' and plan.record.type~=nil
        and plan.record.type>=Weapon.TYPE.ShortBladeOneHand and plan.record.type<=Weapon.TYPE.AxeTwoHand
    local enchantDraft = core.magic.enchantments.createRecordDraft({
        type = (plan.trigger=='use' or ownedMelee) and core.magic.ENCHANTMENT_TYPE.CastOnUse
            or (plan.trigger == 'strike' and core.magic.ENCHANTMENT_TYPE.CastOnStrike or core.magic.ENCHANTMENT_TYPE.ConstantEffect),
        charge = plan.charge,
        cost = plan.cost,
        isAutocalc = false,
        effects = effects,
    })
    local okEnchant, enchantRec = pcall(world.createRecord, enchantDraft)
    if not okEnchant or not enchantRec then return nil, 'enchantment-record-create-failed:'..tostring(enchantRec) end
    local payloadEnchantmentId
    if ownedMelee then
        payloadEnchantmentId=enchantRec.id
        local held=core.magic.enchantments.createRecordDraft({
            type=core.magic.ENCHANTMENT_TYPE.CastOnUse,charge=plan.charge,cost=plan.cost,
            isAutocalc=false,effects=require('scripts.Requiem.equipment_display_effects').contactEffects(effects),
        })
        okEnchant,enchantRec=pcall(world.createRecord,held)
        if not okEnchant or not enchantRec then return nil,'enchantment-selector-create-failed:'..tostring(enchantRec) end
    end

    local itemDraft
    if plan.kind == 'staff' then
        itemDraft = Weapon.createRecordDraft({ template=plan.record, name=resultName, enchant=enchantRec.id, isMagical=true, value=resultValue, enchantCapacity=plan.capacity })
    elseif plan.kind == 'weapon' then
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
    return itemRec,nil,payloadEnchantmentId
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

    if not owns(actor,item) or not owns(actor,soulGem) then
        return fail(actor,'RequiemEnchantingCreateResult',token,'item-not-owned')
    end
    local options = {
        maxSoulPower = tonumber(data.maxSoulPower) or 0,
        allowDual = data.allowDual == true,
        dualMultiplier = tonumber(data.dualMultiplier),
    }
    local profile
    if serviceMode then
        local reason
        profile,reason=service.profile(data.serviceActor,actor)
        if not profile then return fail(actor,'RequiemEnchantingCreateResult',token,reason) end
        local status=service.status(profile)
        options={maxSoulPower=status.maxSoulPower,allowDual=status.maxEffects>1}
    end
    local plan, reason = rules.creationPlan(item, soulGem, effectKeys, options)
    if not plan then return fail(actor, 'RequiemEnchantingCreateResult', token, reason) end
    if profile then
        local known=service.knownEffects(profile)
        for _,key in ipairs(plan.effectKeys) do
            if not known[key] then return fail(actor,'RequiemEnchantingCreateResult',token,'effect-not-known') end
        end
    end
    -- Keep the native source before consuming it. Poison/temper records retain
    -- their existing provenance; the curse reader follows that same chain.
    local cursedSource = daedraEquipment.isCursed(item) and tostring(item.recordId) or nil
    if plan.kind=='staff' and not serviceMode and not learnedStaffs(actor)[plan.effectKey] then
        return fail(actor,'RequiemEnchantingCreateResult',token,'effect-not-known')
    end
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
    local itemRec, createReason, payloadEnchantmentId = createEnchantedItemRecord(plan, resultName, resultValue)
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

    local okSoul = pcall(function() soulGem:remove(1) end)
    if not okSoul then
        pcall(resultObj.remove,resultObj,1)
        if serviceCost>0 then addGold(actor,serviceCost) end
        return fail(actor,'RequiemEnchantingCreateResult',token,'soul-remove-failed')
    end
    local okSource = pcall(function() item:remove(1) end)
    if not okSource then
        local restored=world.createObject(plan.soul.recordId,1)
        Item.itemData(restored).soul=plan.soul.soulId
        restored:moveInto(inv)
        pcall(resultObj.remove,resultObj,1)
        if serviceCost>0 then addGold(actor,serviceCost) end
        return fail(actor,'RequiemEnchantingCreateResult',token,'source-remove-failed')
    end
    if cursedSource then
        cursedOrigins[string.lower(tostring(itemRec.id))] = cursedSource
        publishCursedOrigins()
    end
    if plan.activeItem then
        registerCrafted({kind='active-item',recordId=itemRec.id,baseId=plan.itemRecordId,
            enchantmentId=itemRec.enchant,effectKey=plan.effectKey,charge=plan.charge,
            sourceKind=plan.kind,sourceType=plan.record.type})
        publishCraftedOrigins()
        publishStaffs(actor)
    elseif plan.kind=='armor'or plan.kind=='clothing' then
        local effects={}
        for _,effect in ipairs(plan.effects)do effects[#effects+1]={id=effect.effectId,
            magnitude=effect.magnitude,duration=effect.duration}end
        registerCrafted({kind='apparel',recordId=itemRec.id,baseId=plan.itemRecordId,
            enchantmentId=itemRec.enchant,effectKeys=plan.effectKeys,effects=effects,
            sourceKind=plan.kind,sourceType=plan.record.type})
        publishCraftedOrigins()
        publishStaffs(actor)
    elseif plan.kind=='staff' then
        registerStaff({recordId=itemRec.id,enchantmentId=itemRec.enchant,baseId=plan.itemRecordId,
            effectKey=plan.effectKey,charge=plan.charge})
        publishCraftedOrigins()
        publishStaffs(actor)
    elseif plan.kind=='weapon' and plan.record.type~=nil
        and ((plan.record.type>=Weapon.TYPE.ShortBladeOneHand
            and plan.record.type<=Weapon.TYPE.AxeTwoHand)
            or plan.record.type==Weapon.TYPE.MarksmanBow
            or plan.record.type==Weapon.TYPE.MarksmanCrossbow) then
        -- Authenticated plan, after both removals commit. No client origin or
        -- name inference. Ranged sources retain physical identity through this
        -- same ledger; apparel and generated prices remain independent.
        registerCrafted({kind='weapon',recordId=itemRec.id,baseId=plan.itemRecordId,
            enchantmentId=itemRec.enchant,payloadEnchantmentId=payloadEnchantmentId})
        publishCraftedOrigins()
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
    -- Re-read the item and soul here; client previews/amounts never set the fee.
    if serviceMode then
        local profile,reason=service.profile(data.serviceActor,actor)
        if not profile then return fail(actor,'RequiemEnchantingRechargeResult',token,reason) end
    end
    if not owns(actor,item) or not owns(actor,soulGem) then
        return fail(actor,'RequiemEnchantingRechargeResult',token,'item-not-owned')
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
    interfaceName='RequiemEnchanting',
    interface={
        getCraftedStaffProfile=function(id) return craftedProfiles[id] end,
        getCraftedItemProfile=function(id)return craftedItemProfiles[id]end,
        getCraftedApparelEntry=function(id)local entry=crafted[id];return entry and entry.kind=='apparel'and entry end,
        getCraftedItemOrigin=function(id) return craftedOrigins[string.lower(tostring(id or ''))] end,
        -- The shared ammo owner calls synchronously at confirmed native release
        -- and exact impact; keep payment/impact serial in this script's state.
        releaseBowShot=bows.release,
        hitBowShot=bows.hit,
    },
    engineHandlers={
        onSave=function() return {crafted=crafted,staffKnowledge=staffKnowledge,bows=bows.save(),cursedOrigins=cursedOrigins} end,
        onLoad=function(data)
            bows.load(data and data.bows)
            crafted,craftedProfiles,craftedItemProfiles,staffKnowledge={},{},{},{}
            cursedOrigins = data and data.cursedOrigins or {}
            publishCursedOrigins()
            if data then
                staffKnowledge=data.staffKnowledge or {}
                for _,entry in pairs(data.crafted or {}) do registerCrafted(entry) end
            end
            publishCraftedOrigins()
        end,
        onNewGame=function()
            crafted,craftedProfiles,craftedItemProfiles,staffKnowledge={},{},{},{}
            cursedOrigins = {}
            publishCursedOrigins()
            publishCraftedOrigins()
            bows.load(nil)
        end,
    },
    eventHandlers = {
        RequiemEnchantingWeaponChargeObserved=require('scripts.Requiem.weapon_charge_cost').refundNative,
        RequiemMeleeEnchantHit=bows.meleeHit,
        RequiemBowEnchantTestRequest=function(data) bows.grantTest(data and data.actor) end,
        RequiemEnchantingStaffRequest=function(data) publishStaffs(data and data.actor) end,
        RequiemEnchantingDisenchant = onDisenchant,
        RequiemEnchantingCreate = onEnchant,
        RequiemEnchantingRecharge = onRecharge,
    },
}
