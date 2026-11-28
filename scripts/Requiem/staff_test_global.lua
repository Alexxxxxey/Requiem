---@omw-context global
-- Staff registry, developer inventory fixtures and exact-item charge transactions.
local core=require('openmw.core')
local world=require('openmw.world')
local types=require('openmw.types')
local balance=require('scripts.Requiem.balance_config')
local cfg=balance.staffTest
local profiles=require('scripts.Requiem.staff_profiles')
local actorRules=require('scripts.Requiem.ward_actor_rules')
local L=core.l10n('Requiem')
local records,granted={},{}
-- Only outstanding paid requests need full receipts. Terminal token watermarks
-- keep a continuous staff channel bounded while rejecting old/replayed requests.
local ledger,terminal={},{}
local epoch,clock=0,0

local function valid(object) return object and object:isValid() end
local function actorKey(data)
    return (data.sourceKind=='enchantedItem' and 'enchantedItem:' or '')..tostring(data.actor.id)
end
local function paymentKey(data)
    if type(data)~='table' or not valid(data.actor) or not actorRules.isEligible(data.actor)
        or (data.sourceKind~=nil and data.sourceKind~='enchantedItem')
        or type(data.token)~='string' or not data.token:match('^[1-9]%d*$') then return nil end
    return actorKey(data)..':'..data.token
end
local function same(receipt,data)
    return receipt.item==data.item and receipt.recordId==data.recordId
        and receipt.cellId==data.cellId and receipt.actor==data.actor
        and receipt.sourceKind==data.sourceKind
        and receipt.sourceToken==data.sourceToken and receipt.spellId==data.spellId
end
local function receiptFor(data,status)
    return {actor=data.actor,token=data.token,item=data.item,recordId=data.recordId,
        cellId=data.cellId,status=status,sourceKind=data.sourceKind,
        sourceToken=data.sourceToken,spellId=data.spellId,epoch=epoch}
end
local function reply(data,ok,reason,paidEpoch)
    data.actor:sendEvent(data.sourceKind=='enchantedItem' and 'RequiemChannelItemPaid' or 'RequiemStaffTestPaid',{token=data.token,item=data.item,
        recordId=data.recordId,cellId=data.cellId,ok=ok==true,reason=reason,epoch=paidEpoch})
end
local function acknowledgeClosed(data,operation)
    if data.sourceKind=='enchantedItem' then
        -- PLAYER journals dispositions until this acknowledgment, including
        -- retries after save/load when GLOBAL already closed the receipt.
        data.actor:sendEvent('RequiemChannelItemClosed',{token=data.token,item=data.item,
            recordId=data.recordId,cellId=data.cellId,operation=operation})
    end
end
local function olderOrEqual(a,b)
    return b~=nil and (#a<#b or (#a==#b and a<=b))
end
local function markTerminal(data)
    local id=actorKey(data)
    if not olderOrEqual(data.token,terminal[id]) then terminal[id]=data.token end
end
local function closeReceipt(key,data)
    ledger[key]=nil
    markTerminal(data)
end
local function releaseProfile(data)
    if data.sourceKind~='enchantedItem' then return nil end
    local profile=require('scripts.Requiem.channel_item_profiles').byRecord(data.recordId)
    if not profile or profile.recordId~=data.recordId or profile.castType~='release'
        or profile.knockMaxTier==nil or profile.spellId~=data.spellId
        or type(data.sourceToken)~='string' or not data.sourceToken:match('^[1-9]%d*$') then return nil end
    return profile
end
local function releaseItemValid(receipt,profile)
    return profile and valid(receipt.item) and receipt.item.parentContainer==receipt.actor
        and require('scripts.Requiem.channel_item_profiles').forItem(receipt.item)==profile
        and receipt.actor.cell and receipt.actor.cell.id==receipt.cellId
        and not types.Actor.isDead(receipt.actor)
end
local function configured(data)
    local actor,item=data.actor,data.item
    local channelItem=data.sourceKind=='enchantedItem'
    if not valid(item) or (not channelItem and not cfg.enabled) then return nil end
    local profile
    if channelItem then
        profile=require('scripts.Requiem.channel_item_profiles').forItem(item)
        if not profile or profile.recordId~=data.recordId
            or types.Actor.getSelectedSpell(actor)~=nil
            or types.Actor.getSelectedEnchantedItem(actor)~=item
            or types.Actor.getStance(actor)~=types.Actor.STANCE.Spell
            or not types.Actor.canMove(actor) then return nil end
        if profile.knockMaxTier~=nil and releaseProfile(data)~=profile then return nil end
    else
        profile=profiles.forItem(item)
        if not profile or not (profile.hybridActivation or profile.allowRegisteredTransforms
            or (profile.recordId or records[profile.key])==data.recordId)
            or types.Actor.getEquipment(actor,types.Actor.EQUIPMENT_SLOT.CarriedRight)~=item then return nil end
    end
    if not actorRules.isPlayer(actor) then
        if channelItem or not actorRules.isEligible(actor) or not profile
            or profile.kind~='channel' or profile.channelInterface~='RequiemReflectChannel'
            or type(profile.ward)~='table'
            or (profile.channelProvider~='hasedoki' and profile.channelProvider~='chrysamere'
                and profile.channelProvider~='bitterMercy')
            or core.isWorldPaused() or not types.Actor.canMove(actor)
            or types.Actor.getStance(actor)~=types.Actor.STANCE.Weapon then return nil end
    end
    return item.recordId==data.recordId
        and item.count>=1 and item.parentContainer==actor and not types.Actor.isDead(actor)
        and type(data.cellId)=='string' and actor.cell and actor.cell.id==data.cellId
end

local function pay(data)
    local key=paymentKey(data)
    if not key then return end
    if not require('scripts.Requiem.quest_duel_rules').permission(data.actor,'magic') then
        reply(data,false,'quest-duel');return
    end
    local receipt=ledger[key]
    if receipt then
        local matches=same(receipt,data)
        reply(data,matches and receipt.status=='paid',not matches and 'source-changed' or nil,receipt.epoch)
        return
    end
    if olderOrEqual(data.token,terminal[actorKey(data)]) then
        reply(data,false,'terminal');return
    end
    if not configured(data) then closeReceipt(key,data);reply(data,false,'invalid-source');return end
    -- Only GLOBAL may change a carried item's ItemData. PLAYER sees that item
    -- as a LocalObject, not the item's own openmw.self object.
    local reservation,reason=require('scripts.Requiem.staff_charge').reserve(data.item,data.actor,data.perkReduction)
    if not reservation then closeReceipt(key,data);reply(data,false,reason);return end
    receipt=receiptFor(data,'paid')
    receipt.before=reservation.before -- Persist the value, never ItemData userdata.
    receipt.refundCost,receipt.maxCharge=reservation.refundCost,reservation.maxCharge
    ledger[key]=receipt
    reply(data,true,nil,receipt.epoch)
end
local function cancel(data)
    local key=paymentKey(data)
    if not key then return end
    local receipt=ledger[key]
    if not receipt then
        -- A cancellation delivered before the queued payment owns this token.
        closeReceipt(key,data)
        acknowledgeClosed(data,'cancel')
    elseif same(receipt,data) then
        if receipt.status~='released' and valid(receipt.item) then
            local ok=pcall(function()
                local itemData=types.Item.itemData(receipt.item)
                if receipt.refundCost then
                    -- Hybrids and selected clothing can observe concurrent pool
                    -- changes. Refund only this packet, preserving other debits
                    -- and the native capacity after an intervening refill.
                    local current=tonumber(itemData.enchantmentCharge) or receipt.maxCharge
                    local restored=math.min(receipt.maxCharge,math.max(0,current)+receipt.refundCost)
                    if receipt.before==nil and restored==receipt.maxCharge then
                        itemData.enchantmentCharge=nil
                    else itemData.enchantmentCharge=restored end
                else itemData.enchantmentCharge=receipt.before end
            end)
            if not ok then return end -- Keep the receipt retryable on load/cancel.
        end
        closeReceipt(key,data)
        acknowledgeClosed(data,'cancel')
    end
end
local function finalize(data)
    local key=paymentKey(data)
    if not key then return end
    local receipt=ledger[key]
    if not receipt then
        markTerminal(data)
        acknowledgeClosed(data,'finalize')
    elseif same(receipt,data) then
        local profile=releaseProfile(receipt)
        if profile then
            if data.epoch~=receipt.epoch then return end
            if receipt.status=='released' then
                acknowledgeClosed(data,'finalize');return
            end
            if receipt.epoch==epoch and releaseItemValid(receipt,profile) then
                -- A charged direct release is spent at accepted ray scheduling.
                -- Keep only its one-shot GLOBAL authority until the aimed cast
                -- claims it; normal staff/apparel finalization stays unchanged.
                receipt.status='released'
                receipt.before,receipt.refundCost,receipt.maxCharge=nil,nil,nil
                receipt.expiresAt=clock+balance.magicCasting.targeted.resultTimeout
                markTerminal(data)
            else
                -- A saved finalized release stays spent, but an old epoch or
                -- changed source must never arm a delayed unlock after load.
                closeReceipt(key,data)
            end
        else closeReceipt(key,data) end
        acknowledgeClosed(data,'finalize')
    end
end
local function claimRelease(actor,source,spellId)
    if not require('scripts.Requiem.quest_duel_rules').permission(actor,'magic') then return false end
    if type(source)~='table' or source.kind~='enchantedItem'
        or not valid(actor) or not actorRules.isPlayer(actor)
        or type(source.paymentEpoch)~='number' or source.paymentEpoch~=epoch then return false end
    local data={actor=actor,sourceKind='enchantedItem',token=source.paymentToken}
    local key=paymentKey(data)
    local receipt=key and ledger[key]
    if not receipt or receipt.status~='released' or receipt.epoch~=epoch
        or receipt.sourceToken~=source.token or receipt.recordId~=source.recordId
        or receipt.spellId~=spellId or receipt.item~=source.item or receipt.cellId~=source.cellId
        or clock>=receipt.expiresAt or not releaseItemValid(receipt,releaseProfile(receipt)) then return false end
    -- Claim precedes the existing effect executor. Misses, protected locks and
    -- effect errors consume the same receipt; duplicate casts cannot retry it.
    closeReceipt(key,receipt)
    return true
end
local function update(dt)
    if core.isWorldPaused and core.isWorldPaused() then return end
    clock=clock+math.max(0,tonumber(dt)or 0)
    for key,receipt in pairs(ledger)do
        if receipt.status=='released' and clock>=receipt.expiresAt then closeReceipt(key,receipt) end
    end
end
local function request(data)
    local actor=data and data.actor
    if not cfg.enabled or not actor or not actor:isValid()
        or not types.Player.objectIsInstance(actor) then return end
    local added=false
    local grant=data.grant==true
    for _,profile in ipairs(profiles.all()) do
        if profile.recordId then
            records[profile.key]=profile.recordId
            if grant and profile.testGrantCount then
                world.createObject(profile.recordId,profile.testGrantCount):moveInto(types.Actor.inventory(actor))
                added=true
            end
        elseif not records[profile.key] then
            local template=types.Weapon.record(profile.templateId)
            if not template then return end
            assert(core.magic.enchantments.records[profile.enchantmentId], 'Staff ENCH missing')
            records[profile.key]=world.createRecord(types.Weapon.createRecordDraft({
                template=template,name=L(profile.nameKey),isMagical=true,
                value=profile.value,enchant=profile.enchantmentId,mwscript='',
            })).id
        end
        if grant and not profile.recordId and not granted[profile.key] then
            local object=world.createObject(records[profile.key],1)
            types.Item.itemData(object).enchantmentCharge=profile.maxCharge
            object:moveInto(types.Actor.inventory(actor))
            granted[profile.key]=true
            added=true
        end
    end
    local originals=cfg.originalStaffGrants
    if grant and originals.enabled then
        -- Temporary test collection: repeat issuance is explicitly allowed.
        -- The explicit developer command gives current ENCH records without
        -- migration of previously carried copies. Registration alone gives none.
        for _,id in ipairs(originals.recordIds) do
            local record=assert(types.Weapon.record(id), 'Test staff record missing: '..id)
            local enchant=assert(core.magic.enchantments.records[record.enchant],
                'Test staff ENCH missing: '..id)
            local object=world.createObject(id,originals.count)
            types.Item.itemData(object).enchantmentCharge=enchant.charge
            object:moveInto(types.Actor.inventory(actor))
            added=true
        end
    end
    local blanks=cfg.blankStaffGrants
    if grant and blanks.enabled then
        -- Reuse the same eligible bases as the enchanting menu. Repeat issuance
        -- is allowed for testing; no separate grant ledger or charge setup.
        local inventory=types.Actor.inventory(actor)
        for id in pairs(require('scripts.Requiem.staff_enchanting').bases) do
            world.createObject(id,blanks.count):moveInto(inventory)
            added=true
        end
    end
    local gems=cfg.filledSoulGemGrants
    if grant and gems.enabled then
        local inventory=types.Actor.inventory(actor)
        for _,entry in ipairs(gems.entries) do
            local object=world.createObject(entry.gemId,gems.count)
            types.Item.itemData(object).soul=entry.soulId
            object:moveInto(inventory)
            added=true
        end
    end
    if grant then core.sendGlobalEvent('RequiemBowEnchantTestRequest',{actor=actor})end
    if added then actor:sendEvent('RequiemStaffTestGranted',{}) end
    actor:sendEvent('RequiemStaffTestRecord',{records=records})
end
return {interfaceName='RequiemItemPayments',interface={claimRelease=claimRelease},
    eventHandlers={RequiemStaffTestRequest=request,
    RequiemDeveloperTestGrant=function(data)
        local actor=type(data)=='table' and data.actor
        if actor and actor==world.players[1] then request({actor=actor,grant=true})end
    end,
    RequiemStaffTestPay=pay,
    RequiemStaffTestCancel=cancel,RequiemStaffTestFinalize=finalize},engineHandlers={
    onUpdate=update,
    onSave=function() return {records=records,granted=granted,ledger=ledger,terminal=terminal,epoch=epoch} end,
    onLoad=function(data)
        records=data and data.records or {}
        granted=data and data.granted or {}
        ledger=data and data.ledger or {}
        terminal=data and data.terminal or {}
        epoch=math.max(epoch,tonumber(data and data.epoch)or 0)+1
        clock=0
        for key,receipt in pairs(ledger)do
            if receipt.status=='released' then closeReceipt(key,receipt) end
        end
    end,
}}
