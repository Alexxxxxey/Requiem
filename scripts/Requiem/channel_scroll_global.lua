---@omw-context global
-- One consumable payment per held/prepared source. Saved terminal receipts make late
-- Pay/Cancel/Finalize deliveries idempotent across current-version saves.
local core = require('openmw.core')
local world = require('openmw.world')
local types = require('openmw.types')
local scrollRules = require('scripts.Requiem.channel_scroll_rules')
local Actor, Book, Item = types.Actor, types.Book, types.Item
local ledger = {}
local function valid(object) return object and object:isValid() end
local function key(data)
    if type(data) ~= 'table' or not valid(data.actor) or not types.Player.objectIsInstance(data.actor)
        or type(data.token) ~= 'string' or not data.token:match('^[1-9]%d*$') then return nil end
    return tostring(data.actor.id)..':'..data.token
end
local function reply(data, ok)
    data.actor:sendEvent('RequiemChannelScrollPaid',
        {token=data.token, recordId=data.recordId, ok=ok == true})
end
local function refresh(actor) actor:sendEvent('RequiemChannelScrollInventoryChanged', {}) end
local function reject(data)
    reply(data, false)
    data.actor:sendEvent('RequiemChannelScrollMessage', {key='ChannelScrollUnavailableMessage'})
end
local function snapshot(item)
    local owner, itemData = {}, {}
    for _, name in ipairs({'recordId','factionId','factionRank'}) do owner[name]=item.owner[name] end
    local values = Item.itemData(item)
    for _, name in ipairs({'condition','enchantmentCharge','soul'}) do itemData[name]=values[name] end
    return {owner=owner, itemData=itemData}
end
local function refund(receipt)
    if receipt.status ~= 'paid' then return end
    -- Mark before sending any notification; duplicate cancels never create
    -- another copy. Native save processing flushes queued inventory moves.
    local object = world.createObject(receipt.recordId, 1)
    for name, value in pairs(receipt.properties.owner) do object.owner[name]=value end
    local values = Item.itemData(object)
    for name, value in pairs(receipt.properties.itemData) do values[name]=value end
    object:moveInto(Actor.inventory(receipt.actor))
    receipt.status = 'canceled'
    receipt.properties = nil
    refresh(receipt.actor)
end
local function configured(data)
    local def = scrollRules.byRecord(data.recordId)
    local item = data.item
    if not def or data.recordId ~= def.recordId or data.spellId ~= def.spellId
        or not valid(item) or item.count < 1 or item.parentContainer ~= data.actor
        or item.recordId ~= def.recordId or not Book.objectIsInstance(item)
        or Actor.getSelectedSpell(data.actor) ~= nil
        or Actor.getSelectedEnchantedItem(data.actor) ~= item then return false end
    local record = Book.record(item)
    local enchantment = record and record.enchant and core.magic.enchantments.records[record.enchant]
    return record and record.isScroll == true and record.enchant == def.enchantmentId
        and enchantment and enchantment.type == core.magic.ENCHANTMENT_TYPE.CastOnce
end
local function pay(data)
    local id = key(data)
    if not id then return end
    if not require('scripts.Requiem.quest_duel_rules').permission(data.actor,'magic') then
        reject(data);return
    end
    local receipt = ledger[id]
    if receipt then
        -- Match the original request as well as its token: a reused token
        -- cannot pay for a different item/source.
        local same = receipt.recordId == data.recordId and receipt.spellId == data.spellId
            and receipt.item == data.item
        reply(data, same and (receipt.status == 'paid' or receipt.status == 'active'))
        return
    end
    receipt = {actor=data.actor, token=data.token, recordId=data.recordId,
        spellId=data.spellId, item=data.item, status='canceled'}
    ledger[id] = receipt
    if not configured(data) then reject(data); return end
    receipt.properties = snapshot(data.item)
    -- remove(1) reduces the exact selected stack, rather than a record-ID
    -- lookup that could debit a different owner/instance.
    local ok = pcall(data.item.remove, data.item, 1)
    if not ok then receipt.properties=nil; reject(data); return end
    receipt.status = 'paid'
    refresh(data.actor)
    reply(data, true)
end
local function cancel(data)
    local id = key(data)
    if not id then return end
    local receipt = ledger[id]
    if not receipt then
        -- A cancel delivered before its queued pay owns that token too.
        ledger[id] = {actor=data.actor, token=data.token, recordId=data.recordId,
            spellId=data.spellId, item=data.item, status='canceled'}
    elseif receipt.status == 'paid' and receipt.recordId == data.recordId
        and receipt.spellId == data.spellId and receipt.item == data.item then refund(receipt) end
end
local function finalize(data)
    local id = key(data)
    if not id then return end
    local receipt = ledger[id]
    if receipt and receipt.status == 'paid' and receipt.recordId == data.recordId
        and receipt.spellId == data.spellId and receipt.item == data.item then
        receipt.status, receipt.properties = 'active', nil
    end
end
local function claimRelease(actor, source, spellId)
    if not require('scripts.Requiem.quest_duel_rules').permission(actor,'magic') then return false end
    if type(source) ~= 'table' or source.kind ~= 'scroll' then return false end
    local id = key({actor=actor, token=source.token})
    local def = scrollRules.byRecord(source.recordId)
    local receipt = id and ledger[id]
    if not def or def.castType ~= 'release' or def.recordId ~= source.recordId
        or def.spellId ~= spellId or not receipt or receipt.actor ~= actor
        or receipt.token ~= source.token or receipt.recordId ~= source.recordId
        or receipt.spellId ~= spellId or receipt.releaseDispatched == true
        or (receipt.status ~= 'paid' and receipt.status ~= 'active') then return false end
    -- Claim before launching the payload: duplicate cast events and current
    -- saves cannot dispatch another hit from the same consumed scroll.
    receipt.releaseDispatched, receipt.status, receipt.properties = true, 'active', nil
    return true
end
return {
    interfaceName='RequiemScrollPayments',
    interface={claimRelease=claimRelease},
    engineHandlers={onSave=function() return {ledger=ledger} end,
        onLoad=function(data) ledger=data and data.ledger or {} end},
    eventHandlers={RequiemChannelScrollPay=pay,
        RequiemChannelScrollCancel=cancel, RequiemChannelScrollFinalize=finalize},
}
