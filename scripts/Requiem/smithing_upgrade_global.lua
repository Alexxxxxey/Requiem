---@omw-context global
-- Morrowind Requiem v0.96z80zm NPC DURABILITY BREAK HOTFIX + v0.53b MATERIAL-GATED STACK-SAFE TEMPERING.
-- Cross-context cache + generated-record variants for ordinary improved gear.
-- Artifacts / explicitly protected records can still use the player-local
-- per-instance ledger so their original recordId is preserved.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local I = require('openmw.interfaces')
local storage = require('openmw.storage')
local types = require('openmw.types')
local world = require('openmw.world')

local balance = require('scripts.Requiem.balance_config')
local equipmentStats = require('scripts.Requiem.equipment_stats')
local upgradeRules = require('scripts.Requiem.smithing_upgrade_rules')
local smithingTools = require('scripts.Requiem.smithing_tools')
local servicePricing = require('scripts.Requiem.service_pricing')
local smithingCfg = (((balance.perks or {}).smithing or {}).tempering or {})
local durabilityTimer = 0.0
local durabilityEquipmentSnapshots = {}

local Actor, Weapon, Armor, Item = types.Actor, types.Weapon, types.Armor, types.Item
local l10n = core.l10n('Requiem')
local section = storage.globalSection('RequiemSmithingUpgradeCache')

local objectEntries = {}
local variants = {}
local variantByKey = {}
local pendingToolUses,toolUseSerial = {},0

local function preparedToolUse(data,action,required)
    if data.serviceMode==true or not required then return {cost=0} end
    return smithingTools.prepareUse(data.actor,data.toolRecordId,data.requiredToolQuality,data.toolItem,action)
end

local function processToolUses()
    for id,request in pairs(pendingToolUses) do
        if request.committed then
            local ok,reason=smithingTools.consumeUse(request.use)
            if ok then
                pendingToolUses[id]=nil
                if request.successEvent then request.actor:sendEvent(request.successEvent,request.successData) end
            elseif reason=='tool_handle_invalid' then
                -- A destroyed native handle cannot distinguish deletion from
                -- inventory restacking. Never charge a different copy or claim
                -- successful payment for this exceptional post-commit failure.
                pendingToolUses[id]=nil
                print('[Requiem:SmithingTools] TERMINAL WEAR FAILURE | '..tostring(request.use.recordId)..' | '..reason)
                if request.failureEvent then
                    request.actor:sendEvent(request.failureEvent,{token=request.successData and request.successData.token,
                        ok=false,reason='missing_tool'})
                end
            elseif request.lastError~=reason then
                request.lastError=reason
                print('[Requiem:SmithingTools] WEAR RETRY | '..tostring(request.use.recordId)..' | '..tostring(reason))
            end
        elseif request.replayMaterials then
            request.replayMaterials=nil
            request.actor:sendEvent('RequiemSmithingProtectedMaterialsResult',request.protected.materialsResult)
        end
    end
end

local function finishToolAction(actor,use,event,data,failureEvent,protected)
    if (tonumber(use.cost) or 0)<=0 and protected==nil then
        if event then actor:sendEvent(event,data) end
        return
    end
    toolUseSerial=toolUseSerial+1
    pendingToolUses[toolUseSerial]={actor=actor,use=use,successEvent=event,successData=data,failureEvent=failureEvent,
        committed=protected==nil,protected=protected}
    processToolUses()
end

local function copy(v)
    if type(v) ~= 'table' then return v end
    local out = {}
    for k, x in pairs(v) do out[k] = copy(x) end
    return out
end

local function countEntries(t)
    local n = 0
    for _ in pairs(t or {}) do n = n + 1 end
    return n
end

local function flushCache()
    section:set('entries', copy(objectEntries))
    section:set('variants', copy(variants))
end

local function rebuildVariantIndex()
    variantByKey = {}
    for recordId, entry in pairs(variants or {}) do
        if type(entry) == 'table' and entry.variantKey then
            variantByKey[tostring(entry.variantKey)] = tostring(entry.generatedRecordId or recordId)
        end
    end
end

local function onLedgerSync(data)
    objectEntries = type(data and data.entries) == 'table' and copy(data.entries) or {}
    flushCache()
    for _,request in pairs(pendingToolUses) do
        local expected=request.protected
        local entry=expected and objectEntries[expected.objectKey]
        if expected and not request.committed and data and request.actor==data.actor and entry
            and (expected.token==tonumber(data.protectedToolToken) or expected.token==tonumber(entry.protectedToolToken)) then
            if entry.tier==expected.tier and entry.recordId==expected.recordId
                and math.abs((tonumber(entry.multiplier) or 0)-expected.multiplier)<0.000000001 then
                request.committed=true
            end
        end
    end
    processToolUses()
    if requiemDebugEnabled() then print(string.format('[Requiem:Tempering] GLOBAL CACHE SYNC | objectEntries=%d | variants=%d',
        countEntries(objectEntries), countEntries(variants))) end
end

local function copyOwner(from, to)
    if not from or not to or not from.owner or not to.owner then return end
    local ok, value
    ok, value = pcall(function() return from.owner.recordId end)
    if ok then pcall(function() to.owner.recordId = value end) end
    ok, value = pcall(function() return from.owner.factionId end)
    if ok then pcall(function() to.owner.factionId = value end) end
    ok, value = pcall(function() return from.owner.factionRank end)
    if ok then pcall(function() to.owner.factionRank = value end) end
end

local function copyItemData(from, to, fullHealth)
    local okFrom, fromData = pcall(Item.itemData, from)
    local okTo, toData = pcall(Item.itemData, to)
    if not okFrom or not okTo or not fromData or not toData then return end

    local ok, value = pcall(function() return fromData.enchantmentCharge end)
    if ok then pcall(function() toData.enchantmentCharge = value end) end
    ok, value = pcall(function() return fromData.soul end)
    if ok and value ~= nil then pcall(function() toData.soul = value end) end
    if tonumber(fullHealth) and tonumber(fullHealth) > 0 then
        pcall(function() toData.condition = tonumber(fullHealth) end)
    end
end

local function variantKey(originalRecordId, tier, multiplier)
    return string.lower(tostring(originalRecordId or ''))
        .. '|tier=' .. tostring(math.floor(tonumber(tier) or 0))
        .. '|mult=' .. string.format('%.6f', tonumber(multiplier) or 1.0)
        .. '|display=v3'
end

local function recordExists(recordId, isWeapon)
    if not recordId then return false end
    local ok, rec
    if isWeapon then ok, rec = pcall(Weapon.record, recordId)
    else ok, rec = pcall(Armor.record, recordId) end
    return ok and rec ~= nil
end

local function createVariantRecord(originalRecordId, entry, isWeapon)
    local key = variantKey(originalRecordId, entry.tier, entry.multiplier)
    local existingId = variantByKey[key]
    if existingId and recordExists(existingId, isWeapon) then
        return existingId, false, key
    end

    local okBase, base
    if isWeapon then okBase, base = pcall(Weapon.record, originalRecordId)
    else okBase, base = pcall(Armor.record, originalRecordId) end
    if not okBase or not base then return nil, 'original_record_missing', key end

    local tier = math.max(0, math.floor(tonumber(entry.tier) or 0))
    local shortQuality = entry.qualityShortNameKey and l10n(entry.qualityShortNameKey) or tostring(tier)
    local suffix = tier > 0 and (' [' .. tostring(shortQuality) .. ']') or ''
    local variantName = tostring(base.name or originalRecordId) .. suffix

    local okDraft, draft
    if isWeapon then
        okDraft, draft = pcall(Weapon.createRecordDraft, { template = base, name = variantName, value = entry.resultValue })
    else
        okDraft, draft = pcall(Armor.createRecordDraft, { template = base, name = variantName, value = entry.resultValue })
    end
    if not okDraft or not draft then return nil, 'record_draft_failed', key end

    local okCreate, newRecord = pcall(world.createRecord, draft)
    if not okCreate or not newRecord or not newRecord.id then return nil, 'record_create_failed', key end

    local generatedId = tostring(newRecord.id)
    local meta = copy(entry)
    meta.displayVersion = 3
    meta.originalRecordId = string.lower(tostring(originalRecordId))
    meta.generatedRecordId = generatedId
    meta.variantKey = key
    meta.stackSafe = true
    variants[string.lower(generatedId)] = meta
    variantByKey[key] = generatedId
    flushCache()

    if requiemDebugEnabled() then print(string.format('[Requiem:Tempering] VARIANT RECORD CREATED | kind=%s | original=%s | tier=%d | x%.3f | generated=%s',
        isWeapon and 'weapon' or 'armor', tostring(originalRecordId), tonumber(entry.tier) or 0, tonumber(entry.multiplier) or 1.0, generatedId)) end
    return generatedId, true, key
end

local function itemCharge(item)
    local ok, data = pcall(Item.itemData, item)
    if not ok or not data then return nil end
    local okCharge, charge = pcall(function() return data.enchantmentCharge end)
    return okCharge and charge or nil
end

local function findVariantInInventory(inv, generatedId, isWeapon, preferred)
    if preferred then
        local ok, valid = pcall(function() return preferred:isValid() end)
        if ok and valid then return preferred end
    end
    local targetId = string.lower(tostring(generatedId or ''))
    local sourceCharge = preferred and itemCharge(preferred) or nil
    local candidates = inv:getAll(isWeapon and Weapon or Armor)
    local fallback = nil
    for _, candidate in ipairs(candidates) do
        if string.lower(tostring(candidate.recordId or '')) == targetId then
            fallback = fallback or candidate
            local c = itemCharge(candidate)
            if c == sourceCharge then return candidate end
        end
    end
    return fallback
end

local function normalizedIngredients(data)
    local out = {}
    for _, req in ipairs(type(data) == 'table' and data or {}) do
        local id = string.lower(tostring(req and req.recordId or ''))
        local count = math.max(0, math.floor(tonumber(req and req.count) or 0))
        if id ~= '' and count > 0 then out[#out + 1] = { recordId = id, count = count } end
    end
    return out
end

local function inventoryHasIngredients(inv, ingredients)
    for _, req in ipairs(ingredients or {}) do
        local ok, have = pcall(function() return inv:countOf(req.recordId) end)
        have = ok and math.max(0, tonumber(have) or 0) or 0
        if have < req.count then return false, req.recordId, have, req.count end
    end
    return true
end

local function removeRecordCount(inv, recordId, count)
    local remaining = math.max(0, math.floor(tonumber(count) or 0))
    if remaining <= 0 then return true end
    local okList, list = pcall(function() return inv:findAll(recordId) end)
    if not okList or not list then return false end
    for _, object in ipairs(list) do
        if remaining <= 0 then break end
        local available = math.max(0, math.floor(tonumber(object.count) or 0))
        local take = math.min(available, remaining)
        if take > 0 then
            local okRemove = pcall(function() object:remove(take) end)
            if not okRemove then return false end
            remaining = remaining - take
        end
    end
    return remaining <= 0
end

local function consumeIngredients(inv, ingredients)
    local okHave, missingId, have, need = inventoryHasIngredients(inv, ingredients)
    if not okHave then return false, 'missing_material', missingId, have, need end
    for _, req in ipairs(ingredients or {}) do
        if not removeRecordCount(inv, req.recordId, req.count) then
            return false, 'material_remove_failed', req.recordId
        end
    end
    return true
end

local function refundIngredients(inv, ingredients)
    for _, req in ipairs(ingredients or {}) do
        local okObj, object = pcall(world.createObject, req.recordId, req.count)
        if okObj and object then pcall(function() object:moveInto(inv) end) end
    end
end

local function addGold(actor, amount)
    amount=math.max(0,math.floor(tonumber(amount) or 0))
    if amount<=0 or not actor then return true end
    local inv=Actor.inventory(actor)
    if not inv then return false end
    local okObj,obj=pcall(world.createObject,'gold_001',amount)
    return okObj and obj and pcall(function() obj:moveInto(inv) end) or false
end

local function removeGold(actor, amount)
    amount=math.max(0,math.floor(tonumber(amount) or 0))
    if amount<=0 then return true end
    local inv=Actor.inventory(actor)
    if not inv then return false end
    local okCount,count=pcall(function() return inv:countOf('gold_001') end)
    if not okCount or (tonumber(count) or 0)<amount then return false end
    local remaining=amount
    local removed=0
    local okList,list=pcall(function() return inv:findAll('gold_001') end)
    if not okList or not list then return false end
    for _,stack in ipairs(list) do
        if remaining<=0 then break end
        local take=math.min(remaining,math.max(0,math.floor(tonumber(stack.count) or 0)))
        if take>0 then
            local ok=pcall(function() stack:remove(take) end)
            if not ok then if removed>0 then addGold(actor,removed) end; return false end
            remaining=remaining-take
            removed=removed+take
        end
    end
    if remaining>0 then if removed>0 then addGold(actor,removed) end; return false end
    return true
end

local function fail(actor, reason)
    if actor then actor:sendEvent('RequiemSmithingVariantFailed', { reason = tostring(reason or 'unknown') }) end
end

local function validatedImprovement(data)
    local rule = upgradeRules.resolve(data.item)
    local target = tonumber(data.tier)
    local tier = target and target == math.floor(target) and (smithingCfg.tiers or {})[target]
    if not rule.upgradeable or not tier or rule.maxTier and target > rule.maxTier then return nil end
    local multiplier = upgradeRules.improvementMultiplier(data.actor, rule, tier, data.serviceMode == true)
    local requested = tonumber(data.multiplier)
    if not requested or math.abs(requested - multiplier) > 0.000000001 then return nil end
    return multiplier
end

local function onConsumeProtectedMaterials(data)
    local actor = data and data.actor
    local item = data and data.item
    local token = tonumber(data and data.token) or 0
    if not actor or not item then
        if actor then actor:sendEvent('RequiemSmithingProtectedMaterialsResult', { token = token, ok = false, reason = 'missing_actor_or_item' }) end
        return
    end
    local okValid, valid = pcall(function() return item:isValid() end)
    if not okValid or not valid then
        actor:sendEvent('RequiemSmithingProtectedMaterialsResult', { token = token, ok = false, reason = 'source_item_invalid' })
        return
    end
    if Weapon.objectIsInstance(item) and equipmentStats.isTemperingExcludedWeapon(item) then
        actor:sendEvent('RequiemSmithingProtectedMaterialsResult', { token = token, ok = false, reason = 'ammo' })
        return
    end
    local inv = Actor.inventory(actor)
    if not inv then
        actor:sendEvent('RequiemSmithingProtectedMaterialsResult', { token = token, ok = false, reason = 'actor_inventory_missing' })
        return
    end
    local serviceMode = data and data.serviceMode == true
    local toolUse=preparedToolUse(data,'temper',not serviceMode)
    if not toolUse then
        actor:sendEvent('RequiemSmithingProtectedMaterialsResult', { token = token, ok = false, reason = 'missing_tool' })
        return
    end
    local multiplier = validatedImprovement(data)
    if not multiplier then
        actor:sendEvent('RequiemSmithingProtectedMaterialsResult', { token = token, ok = false, reason = 'improvement_changed' })
        return
    end
    local serviceCost = 0
    if serviceMode then
        local rec = nil
        if Weapon.objectIsInstance(item) then local ok; ok,rec=pcall(Weapon.record,item); if not ok then rec=nil end
        elseif Armor.objectIsInstance(item) then local ok; ok,rec=pcall(Armor.record,item); if not ok then rec=nil end end
        local resultValue=servicePricing.smithingTemperValue(rec or item.recordId, multiplier)
        serviceCost=servicePricing.serviceCost(resultValue,'smithing')
        if not removeGold(actor,serviceCost) then
            actor:sendEvent('RequiemSmithingProtectedMaterialsResult',{token=token,ok=false,reason='not-enough-gold'})
            return
        end
    end
    local ingredients = normalizedIngredients(data and data.ingredients)
    local okConsume, reason = consumeIngredients(inv, ingredients)
    if not okConsume then
        if serviceCost>0 then addGold(actor,serviceCost) end
        actor:sendEvent('RequiemSmithingProtectedMaterialsResult', { token = token, ok = false, reason = reason })
        return
    end
    if requiemDebugEnabled() then print(string.format('[Requiem:Tempering] MATERIALS CONSUMED | protected=true | item=%s | ingredients=%d', tostring(item.recordId), #ingredients)) end
    local result={token=token,ok=true,serviceMode=serviceMode,serviceCost=serviceCost,multiplier=multiplier}
    finishToolAction(actor,toolUse,nil,nil,nil,{token=token,objectKey=tostring(item.id),recordId=tostring(item.recordId),
        tier=tonumber(data.tier),multiplier=multiplier,materialsResult=result})
    actor:sendEvent('RequiemSmithingProtectedMaterialsResult',result)
end

local function onApplyVariant(data)
    local actor = data and data.actor
    local item = data and data.item
    if not actor or not item then return fail(actor, 'missing_actor_or_item') end

    local okValid, valid = pcall(function() return item:isValid() end)
    if not okValid or not valid then return fail(actor, 'source_item_invalid') end

    local isWeapon = Weapon.objectIsInstance(item)
    local isArmor = Armor.objectIsInstance(item)
    if not isWeapon and not isArmor then return fail(actor, 'source_not_equipment') end
    if isWeapon and equipmentStats.isTemperingExcludedWeapon(item) then return fail(actor, 'ammo') end

    local serviceMode = data and data.serviceMode == true
    local toolUse=preparedToolUse(data,'temper',not serviceMode)
    if not toolUse then
        return fail(actor, 'missing_tool')
    end

    local originalRecordId = string.lower(tostring((data and data.originalRecordId) or item.recordId or ''))
    local base
    if isWeapon then local ok; ok,base=pcall(Weapon.record,originalRecordId); if not ok then base=nil end
    else local ok; ok,base=pcall(Armor.record,originalRecordId); if not ok then base=nil end end
    if isWeapon and equipmentStats.isTemperingExcludedWeapon(base or originalRecordId) then
        return fail(actor, 'ammo')
    end
    local multiplier = validatedImprovement(data)
    if not multiplier then return fail(actor, 'improvement_changed') end
    local resultValue = servicePricing.smithingTemperValue(base or originalRecordId, multiplier)
    local serviceCost = serviceMode and servicePricing.serviceCost(resultValue,'smithing') or 0
    local entry = {
        originalRecordId = originalRecordId,
        tier = tonumber(data and data.tier) or 0,
        multiplier = multiplier,
        material = data and data.material or nil,
        artifact = data and data.artifact == true or false,
        equipmentType = isWeapon and 'weapon' or 'armor',
        qualityNameKey = data and data.qualityNameKey or nil,
        qualityShortNameKey = data and data.qualityShortNameKey or nil,
        displayVersion = 3,
        resultValue = resultValue,
    }

    local generatedId, createdOrReason = createVariantRecord(originalRecordId, entry, isWeapon)
    if not generatedId then return fail(actor, createdOrReason) end

    local inv = Actor.inventory(actor)
    if not inv then return fail(actor, 'actor_inventory_missing') end
    local ingredients = normalizedIngredients(data and data.ingredients)

    local sourceCount = tonumber(item.count) or 1
    local sourceObjectKey = tostring(item.id)
    local okObj, newItem = pcall(world.createObject, generatedId, 1)
    if not okObj or not newItem then return fail(actor, 'variant_object_create_failed') end

    copyOwner(item, newItem)
    copyItemData(item, newItem, base and base.health or nil)

    local okMove = pcall(function() newItem:moveInto(inv) end)
    if not okMove then
        pcall(function() newItem:remove() end)
        return fail(actor, 'variant_move_failed')
    end

    -- moveInto may immediately merge the new object into an already existing
    -- stack of the same generated variant. Resolve the surviving stack before
    -- touching the source item so the player callback always receives a valid
    -- GameObject.
    local targetItem = findVariantInInventory(inv, generatedId, isWeapon, newItem)
    if not targetItem then return fail(actor, 'variant_target_not_found') end

    if serviceMode and not removeGold(actor,serviceCost) then
        pcall(function() targetItem:remove(1) end)
        return fail(actor,'not-enough-gold')
    end
    local okConsume, consumeReason = consumeIngredients(inv, ingredients)
    if not okConsume then
        pcall(function() targetItem:remove(1) end)
        if serviceCost>0 then addGold(actor,serviceCost) end
        return fail(actor, consumeReason or 'missing_material')
    end

    local okRemove = pcall(function() item:remove(1) end)
    if not okRemove then
        pcall(function() targetItem:remove(1) end)
        refundIngredients(inv, ingredients)
        if serviceCost>0 then addGold(actor,serviceCost) end
        return fail(actor, 'source_remove_failed')
    end

    if #ingredients > 0 then
        if requiemDebugEnabled() then print(string.format('[Requiem:Tempering] MATERIALS CONSUMED | protected=false | item=%s | ingredients=%d', originalRecordId, #ingredients)) end
    end

    flushCache()

    if requiemDebugEnabled() then print(string.format('[Requiem:Tempering] STACK-SAFE REPLACE | kind=%s | original=%s | sourceObject=%s | countBefore=%d | generated=%s | targetObject=%s | targetCount=%d | tier=%d | x%.3f',
        entry.equipmentType, originalRecordId, sourceObjectKey, sourceCount, tostring(generatedId), tostring(targetItem.id), tonumber(targetItem.count) or 1, entry.tier, entry.multiplier)) end

    finishToolAction(actor,toolUse,'RequiemSmithingVariantApplied', {
        newItem = targetItem,
        oldObjectKey = tostring(data and data.oldObjectKey or sourceObjectKey),
        originalRecordId = originalRecordId,
        generatedRecordId = tostring(generatedId),
        tier = entry.tier,
        multiplier = entry.multiplier,
        material = entry.material,
        artifact = entry.artifact,
        equipmentType = entry.equipmentType,
        equippedSlots = data and data.equippedSlots or {},
        selectedEnchanted = data and data.selectedEnchanted == true or false,
        qualityNameKey = data and data.qualityNameKey or nil,
        displayName = data and data.displayName or originalRecordId,
        serviceMode = serviceMode, serviceCost = serviceCost, resultValue = resultValue,
    },'RequiemSmithingVariantFailed')
end

local function actorRuntimeKey(actor)
    -- actor.id is a RECORD id and therefore is shared by every instance of the
    -- same NPC template (e.g. several Hlaalu guards).  Durability suppression
    -- must be tracked per live object, not per record.
    return tostring(actor)
end

local function getEquipmentSnapshot(actor)
    local ok, equipment = pcall(Actor.getEquipment, actor)
    if not ok or type(equipment) ~= 'table' then return nil end
    local snapshot = {}
    for slot, item in pairs(equipment) do
        if item then snapshot[slot] = item end
    end
    return snapshot
end

local function itemRuntimeKey(item)
    return item and tostring(item) or ''
end

local function itemIsValid(item)
    if not item then return false end
    local ok, valid = pcall(function() return item:isValid() end)
    return ok and valid == true
end

local function restoreActorDurability(actor, runtimeKey)
    if smithingCfg.disableDurability == false or not actor then return 0, 0 end
    local okInv, inv = pcall(Actor.inventory, actor)
    if not okInv or not inv then return 0, 0 end

    local previousEquipment = durabilityEquipmentSnapshots[runtimeKey]
    local brokenItems = {}
    local restored = 0

    for _, pair in ipairs({ { Weapon, Weapon.record }, { Armor, Armor.record } }) do
        local okAll, items = pcall(inv.getAll, inv, pair[1])
        if okAll and items then
            for _, item in ipairs(items) do
                local okRec, rec = pcall(pair[2], item)
                local fullCondition = okRec and rec and tonumber(rec.health) or nil
                if fullCondition and fullCondition > 0 then
                    local okData, data = pcall(Item.itemData, item)
                    local oldCondition = okData and data and tonumber(data.condition) or nil
                    if oldCondition ~= nil and oldCondition ~= fullCondition then
                        if oldCondition <= 0.0 then
                            brokenItems[itemRuntimeKey(item)] = true
                        end
                        local okSet = pcall(function() data.condition = fullCondition end)
                        if okSet then restored = restored + 1 end
                    end
                end
            end
        end
    end

    local reequipped = 0
    if previousEquipment and next(brokenItems) ~= nil then
        local restoreSlots = {}
        for slot, previousItem in pairs(previousEquipment) do
            if itemIsValid(previousItem) and brokenItems[itemRuntimeKey(previousItem)] then
                restoreSlots[slot] = previousItem
                reequipped = reequipped + 1
            end
        end
        if reequipped > 0 then
            -- Actor.setEquipment is local-self only in OpenMW 0.51.  The GLOBAL
            -- script owns writable ItemData.condition, then asks the actor-local
            -- Requiem combat script to put only actually-broken equipment back
            -- into the exact slots it occupied before the native break.
            actor:sendEvent('RequiemDurabilityReequipBroken', { slots = restoreSlots })
        end
    end

    -- Keep the last known equipped objects so an item auto-unequipped by the
    -- engine at condition 0 can be identified on the next durability tick.
    local currentSnapshot = getEquipmentSnapshot(actor)
    if currentSnapshot then durabilityEquipmentSnapshots[runtimeKey] = currentSnapshot end

    return restored, reequipped
end


local function onCraftRequest(data)
    local actor = data and data.actor
    local token = tonumber(data and data.token) or 0
    if not actor then return end
    local okValid, valid = pcall(function() return actor:isValid() end)
    if not okValid or not valid then return end

    local resultId = string.lower(tostring(data and data.resultId or ''))
    local resultCount = math.max(1, math.floor(tonumber(data and data.resultCount) or 1))
    local ingredients = normalizedIngredients(data and data.ingredients)
    if resultId == '' or #ingredients == 0 then
        actor:sendEvent('RequiemSmithingCraftResult', { token=token, ok=false, reason='invalid_recipe' })
        return
    end

    local inv = Actor.inventory(actor)
    local serviceMode = data and data.serviceMode == true
    local toolUse=preparedToolUse(data,'craft',data.profession=='smithing' and not serviceMode)
    if not toolUse then
        actor:sendEvent('RequiemSmithingCraftResult', { token=token, ok=false, reason='missing_tool' })
        return
    end
    local resultValue=servicePricing.smithingCraftValue(resultId,resultCount)
    local serviceCost=serviceMode and servicePricing.serviceCost(resultValue,'smithing') or 0
    if serviceMode and not removeGold(actor,serviceCost) then
        actor:sendEvent('RequiemSmithingCraftResult',{token=token,ok=false,reason='not-enough-gold'})
        return
    end
    local okConsume, reason, recordId, have, need = consumeIngredients(inv, ingredients)
    if not okConsume then
        if serviceCost>0 then addGold(actor,serviceCost) end
        actor:sendEvent('RequiemSmithingCraftResult', {
            token=token, ok=false, reason=reason or 'consume_failed', recordId=recordId, have=have, need=need,
        })
        return
    end

    local okCreate, result = pcall(world.createObject, resultId, resultCount)
    if not okCreate or not result then
        refundIngredients(inv, ingredients)
        if serviceCost>0 then addGold(actor,serviceCost) end
        actor:sendEvent('RequiemSmithingCraftResult', { token=token, ok=false, reason='result_create_failed' })
        return
    end
    local okMove = pcall(function() result:moveInto(actor) end)
    if not okMove then
        pcall(function() result:remove(resultCount) end)
        refundIngredients(inv, ingredients)
        if serviceCost>0 then addGold(actor,serviceCost) end
        actor:sendEvent('RequiemSmithingCraftResult', { token=token, ok=false, reason='result_move_failed' })
        return
    end

    if requiemDebugEnabled() then print(string.format('[Requiem:NativeCrafting] CRAFT | profession=%s | result=%s x%d | ingredients=%d',
        tostring(data and data.profession or '?'), resultId, resultCount, #ingredients)) end
    finishToolAction(actor,toolUse,'RequiemSmithingCraftResult', { token=token, ok=true, resultId=resultId, resultCount=resultCount, serviceMode=serviceMode, serviceCost=serviceCost, resultValue=resultValue },'RequiemSmithingCraftResult')
end

local function onUpdate(dt)
    processToolUses()
    if smithingCfg.disableDurability == false then return end
    durabilityTimer = durabilityTimer - math.max(0.0, tonumber(dt) or 0.0)
    if durabilityTimer > 0.0 then return end
    durabilityTimer = math.max(0.1, tonumber(smithingCfg.durabilityRefreshSeconds) or 0.5)

    local restored, reequipped = 0, 0
    local seen = {}
    local function restoreOnce(actor)
        if not actor then return end
        local key = actorRuntimeKey(actor)
        if seen[key] then return end
        seen[key] = true
        local actorRestored, actorReequipped = restoreActorDurability(actor, key)
        restored = restored + actorRestored
        reequipped = reequipped + actorReequipped
    end
    for _, actor in ipairs(world.activeActors or {}) do restoreOnce(actor) end
    for _, player in ipairs(world.players or {}) do restoreOnce(player) end

    -- Drop snapshots for actors that left the active set.
    for key in pairs(durabilityEquipmentSnapshots) do
        if not seen[key] then durabilityEquipmentSnapshots[key] = nil end
    end

    if restored > 0 or reequipped > 0 then
        if requiemDebugEnabled() then print(string.format('[Requiem:Durability] GLOBAL restore | items=%d | brokenReequip=%d',
            restored, reequipped)) end
    end
end

local function onNewGame()
    pendingToolUses,toolUseSerial = {},0
    durabilityTimer = 0.0
    durabilityEquipmentSnapshots = {}
    objectEntries = {}
    variants = {}
    variantByKey = {}
    flushCache()
end

local function onLoad(saved)
    pendingToolUses=type(saved)=='table' and type(saved.pendingToolUses)=='table' and saved.pendingToolUses or {}
    toolUseSerial=type(saved)=='table' and tonumber(saved.toolUseSerial) or 0
    -- Resume only the completed material acknowledgement, never the spending
    -- request. PLAYER keeps its matching pending transaction in current saves.
    for _,request in pairs(pendingToolUses) do
        if request.protected and not request.committed then request.replayMaterials=true end
    end
    durabilityTimer = 0.0
    durabilityEquipmentSnapshots = {}
    objectEntries = type(saved) == 'table' and type(saved.objectEntries) == 'table' and copy(saved.objectEntries) or {}
    variants = type(saved) == 'table' and type(saved.variants) == 'table' and copy(saved.variants) or {}
    rebuildVariantIndex()
    flushCache()
    if requiemDebugEnabled() then print(string.format('[Requiem:Tempering] GLOBAL LOAD | objectEntries=%d | variants=%d',
        countEntries(objectEntries), countEntries(variants))) end
end

local function onSave()
    return { objectEntries = copy(objectEntries), variants = copy(variants),pendingToolUses=pendingToolUses,toolUseSerial=toolUseSerial }
end

if I.ItemUsage and type(I.ItemUsage.addHandlerForType) == 'function' and types.Repair then
    I.ItemUsage.addHandlerForType(types.Repair, function(tool, actor)
        if actor and types.Player.objectIsInstance(actor) then
            if smithingTools.isHammer(tool.recordId) then
                actor:sendEvent('RequiemSmithingOpenMenu')
            else
                actor:sendEvent('RequiemRepairDisabled')
            end
        end
        return false
    end)
end

return {
    engineHandlers = { onUpdate = onUpdate, onNewGame = onNewGame, onLoad = onLoad, onSave = onSave },
    eventHandlers = {
        RequiemSmithingUpgradeLedger = onLedgerSync,
        RequiemSmithingApplyVariant = onApplyVariant,
        RequiemSmithingConsumeProtectedMaterials = onConsumeProtectedMaterials,
        RequiemSmithingCraftRequest = onCraftRequest,
    },
}
