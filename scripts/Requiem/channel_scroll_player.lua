---@omw-context player
-- Owns one selected held/prepared item source. Scroll copy payment and charged
-- apparel packets belong to GLOBAL; both authorize the existing cast provider.
local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local ui = require('openmw.ui')
local scrollRules = require('scripts.Requiem.channel_scroll_rules')
local Actor, Book = types.Actor, types.Book
local L = core.l10n('Requiem')
local serial, context, inventoryDirty = 0, nil, false
-- Packet dispositions stay retryable until GLOBAL acknowledges them. Event
-- queues are not save data, including on activation and cancellation frames.
local dispositions={}

local function valid(object) return object and object:isValid() end
local function scroll(item)
    if not valid(item) then return nil end
    local def = scrollRules.byRecord(item.recordId)
    if not def or item.count < 1
        or item.parentContainer ~= self.object or not Book.objectIsInstance(item)
        or item.recordId ~= def.recordId then return nil end
    local record = Book.record(item)
    local enchantment = record and record.enchant and core.magic.enchantments.records[record.enchant]
    if not record or record.isScroll ~= true or record.enchant ~= def.enchantmentId
        or not enchantment or enchantment.type ~= core.magic.ENCHANTMENT_TYPE.CastOnce then return nil end
    return def
end
local function itemProfile(item)
    -- Keep foreign items and all scroll-specific rules outside this catalog.
    return require('scripts.Requiem.channel_item_profiles').forItem(item)
end
local function selected()
    if Actor.getSelectedSpell(self) ~= nil then return nil end
    local item = Actor.getSelectedEnchantedItem(self)
    local def = scroll(item)
    if def then return {item=item, recordId=def.recordId, spellId=def.spellId,kind='scroll'} end
    def=valid(item) and itemProfile(item)
    return def and item.count>=1 and item.parentContainer==self.object
        and {item=item,recordId=def.recordId,spellId=def.spellId,kind='enchantedItem'} or nil
end
local function publicSource(ctx)
    local fields = {kind=ctx.kind or 'scroll', token=ctx.token, recordId=ctx.recordId}
    return setmetatable({}, {
        __index=fields,
        __newindex=function() error('selected channel source is read-only', 2) end,
        __pairs=function() return next, fields, nil end,
        __metatable=false,
    })
end
local function matches(source)
    local ctx = context
    return ctx and type(source) == 'table' and source.kind == (ctx.kind or 'scroll')
        and source.token == ctx.token and source.recordId == ctx.recordId and ctx or nil
end
local function held(ctx)
    local ok, result = pcall(ctx.isHeld)
    return ok and result == true
end
local function eligible(source)
    if require('scripts.Requiem.casting_status_rules').blocksMagic(self) then return false end
    local ctx = matches(source)
    if ctx and ctx.kind=='enchantedItem' then
        local def=valid(ctx.item) and itemProfile(ctx.item)
        return def~=nil and def.spellId==ctx.spellId and def.castType==ctx.castType and ctx.item.recordId==ctx.recordId
            and ctx.item.count>=1 and ctx.item.parentContainer==self.object
            and Actor.getSelectedSpell(self)==nil and Actor.getSelectedEnchantedItem(self)==ctx.item
            and self.cell and self.cell.id==ctx.cellId and not Actor.isDead(self)
            and Actor.canMove(self)
            and Actor.getStance(self)==Actor.STANCE.Spell
            and not core.isWorldPaused()
            and not (I.UI and I.UI.getMode and I.UI.getMode()~=nil)
    end
    local def = ctx and scrollRules.byRecord(ctx.recordId)
    if not ctx or not def or def.recordId ~= ctx.recordId or def.spellId ~= ctx.spellId
        or def.castType ~= ctx.castType or Actor.getSelectedSpell(self) ~= nil then return false end
    local item = Actor.getSelectedEnchantedItem(self)
    if item ~= nil and item ~= ctx.item then return false end
    -- Removing the last copy invalidates its handle and may clear native
    -- selection. That is allowed only after this source requested payment.
    if ctx.phase == 'preparing' then return item == ctx.item and scroll(ctx.item) ~= nil end
    if item == nil and valid(ctx.item) and ctx.item.count > 0 then return false end
    return ctx.phase == 'pending' or ctx.phase == 'paid' or ctx.phase == 'active'
end
local function current(source)
    local ctx = matches(source)
    if not ctx or not eligible(source) then return false end
    if ctx.released then
        local ok, result = pcall(ctx.isReleasedCurrent)
        return ok and result == true
    end
    return held(ctx)
end
local function releaseSource(source)
    local ctx = matches(source)
    return ctx ~= nil and ctx.castType == 'release' and ctx.phase == 'preparing'
        and not ctx.released and eligible(source)
end
local function latchRelease(source)
    local ctx = matches(source)
    if not releaseSource(source) then return false end
    ctx.released = true
    if current(source) then return true end
    ctx.released = false
    return false
end
local function message(name, ctx)
    core.sendGlobalEvent(name, {actor=self.object, token=ctx.token,
        item=ctx.item, recordId=ctx.recordId, spellId=ctx.spellId})
end
local function chargeMessage(name, receipt)
    core.sendGlobalEvent(name,{actor=self.object,sourceKind='enchantedItem',token=receipt.token,
        item=receipt.item,recordId=receipt.recordId,cellId=receipt.cellId,
        sourceToken=receipt.sourceToken,spellId=receipt.spellId,epoch=receipt.epoch})
end
local function disposeCharge(operation,receipt)
    dispositions[receipt.token]={operation=operation,receipt=receipt}
    chargeMessage(operation=='finalize' and 'RequiemStaffTestFinalize' or 'RequiemStaffTestCancel',receipt)
end
local function closed(data)
    if type(data)~='table' then return end
    local entry=dispositions[data.token]
    local receipt=entry and entry.operation==data.operation and entry.receipt
    if receipt and data.item==receipt.item and data.recordId==receipt.recordId
        and data.cellId==receipt.cellId then dispositions[data.token]=nil end
end
local function requestItemPacket(ctx)
    if ctx.payment or ctx.credit or ctx.depleted or not current(publicSource(ctx)) then return false end
    serial=serial+1
    ctx.payment={token=tostring(serial),item=ctx.item,recordId=ctx.recordId,cellId=ctx.cellId,
        sourceToken=ctx.token,spellId=ctx.spellId}
    chargeMessage('RequiemStaffTestPay',ctx.payment)
    return true
end
local function cancel(source, reason)
    local ctx = matches(source)
    if not ctx then return false end
    context = nil
    ctx.onPaid = nil
    if ctx.kind=='enchantedItem' then
        -- A transferred running packet is spent. Only a pending/unaccepted
        -- packet remains refundable; its exact receipt also survives save/load.
        if ctx.payment then disposeCharge('cancel',ctx.payment) end
        if ctx.activationReceipt then disposeCharge('cancel',ctx.activationReceipt) end
        return true
    end
    if ctx.phase == 'active' then message('RequiemChannelScrollFinalize', ctx)
    elseif ctx.phase ~= 'preparing' then message('RequiemChannelScrollCancel', ctx) end
    return true
end
local function begin(item, isHeld, isReleasedCurrent)
    if require('scripts.Requiem.casting_status_rules').blocksMagic(self) then return nil end
    local selection = selected()
    if context or type(isHeld) ~= 'function' or not selection or selection.item ~= item then return nil end
    local def = selection.kind=='enchantedItem' and itemProfile(item) or scrollRules.byRecord(selection.recordId)
    if not def or (def.castType ~= 'channel' and def.castType ~= 'release')
        or (def.castType == 'release' and type(isReleasedCurrent) ~= 'function') then return nil end
    serial = serial + 1
    local ctx = {item=item, recordId=selection.recordId, spellId=selection.spellId,
        token=tostring(serial), phase='preparing', castType=def.castType,kind=selection.kind,
        cellId=selection.kind=='enchantedItem' and self.cell and self.cell.id or nil,
        isHeld=isHeld, isReleasedCurrent=isReleasedCurrent}
    if not held(ctx) then return nil end
    context = ctx
    if ctx.kind=='enchantedItem' and not current(publicSource(ctx)) then context=nil;return nil end
    return publicSource(ctx)
end
local function requestActivation(source, onPaid)
    local ctx = matches(source)
    if not ctx or ctx.phase ~= 'preparing' or type(onPaid) ~= 'function'
        or (ctx.castType == 'release' and not ctx.released)
        or not current(source) then return false end
    ctx.phase, ctx.onPaid = 'pending', onPaid
    if ctx.kind=='enchantedItem' then return requestItemPacket(ctx) end
    message('RequiemChannelScrollPay', ctx)
    return true
end
local function confirmActivated(source)
    local ctx = matches(source)
    if not ctx or ctx.castType ~= 'channel' or ctx.phase ~= 'paid' or not current(source) then return false end
    if ctx.kind=='enchantedItem' then
        if not ctx.activationReceipt then return false end
        disposeCharge('finalize',ctx.activationReceipt)
        ctx.activationReceipt=nil
        ctx.phase='active'
        return true
    end
    ctx.phase = 'active'
    message('RequiemChannelScrollFinalize', ctx)
    return true
end
local function consumePaidTime(source)
    local ctx=matches(source)
    if not ctx or ctx.kind~='enchantedItem' or ctx.castType~='channel' or not current(source)
        or (ctx.phase~='paid' and ctx.phase~='active') then return 0 end
    if ctx.credit then
        local seconds=ctx.credit
        ctx.credit=nil
        local receipt=ctx.payment
        ctx.payment=nil
        if ctx.phase=='paid' then ctx.activationReceipt=receipt
        else disposeCharge('finalize',receipt) end
        return seconds
    end
    if ctx.phase=='active' then requestItemPacket(ctx) end
    return 0
end
local function itemPaid(data)
    local ctx=context
    local receipt=ctx and ctx.kind=='enchantedItem' and ctx.payment
    if not receipt or type(data)~='table' or data.token~=receipt.token or data.item~=receipt.item
        or data.recordId~=receipt.recordId or data.cellId~=receipt.cellId or ctx.credit then return end
    local source=publicSource(ctx)
    if not current(source) then cancel(source,'charge-source-changed');return end
    local callback=ctx.onPaid
    ctx.onPaid=nil
    if data.ok~=true then
        ctx.payment=nil
        if ctx.phase=='pending' then
            context=nil
            ui.showMessage(L(data.reason=='empty' and 'ChannelItemNoCharge' or 'ChannelItemStartFailed'))
            if callback then pcall(callback,false) end
        else ctx.depleted=true end -- Already transferred time stays usable.
        return
    end
    local def=itemProfile(ctx.item)
    if not def then cancel(source,'charge-profile-changed');return end
    if def.knockMaxTier~=nil and (type(data.epoch)~='number' or data.epoch~=data.epoch
        or data.epoch<0 or data.epoch==math.huge or data.epoch~=math.floor(data.epoch)) then
        cancel(source,'charge-epoch-unavailable')
        if callback then pcall(callback,false) end
        return
    end
    receipt.epoch=data.epoch
    ctx.credit=ctx.castType=='channel' and def.chargeInterval or nil
    if ctx.phase=='pending' then
        ctx.phase='paid'
        local ok=callback and pcall(callback,true)
        if not ok and context==ctx then cancel(source,'activation-callback-failed') end
    end
end
local function consumeRelease(source, spellId)
    local ctx = matches(source)
    if not ctx or ctx.castType ~= 'release' or not ctx.released or ctx.phase ~= 'paid'
        or ctx.spellId ~= spellId or not current(source) then return false end
    -- The dispatch attempt spends this receipt before invoking an executor.
    -- Misses and ordinary launch failures must not turn into free retry casts.
    local releaseProof
    if ctx.kind=='enchantedItem' then
        if not ctx.payment then return false end
        local def=itemProfile(ctx.item)
        if not def then return false end
        if def.knockMaxTier~=nil then
            if type(ctx.payment.epoch)~='number' then return false end
            -- The GLOBAL payment token is distinct from the selected-source
            -- token. Carry both to the one-shot GLOBAL targeted claim.
            releaseProof={kind='enchantedItem',token=ctx.token,recordId=ctx.recordId,
                item=ctx.payment.item,cellId=ctx.payment.cellId,
                paymentToken=ctx.payment.token,paymentEpoch=ctx.payment.epoch}
        end
        disposeCharge('finalize',ctx.payment)
        ctx.payment=nil
    else message('RequiemChannelScrollFinalize', ctx) end
    ctx.phase = 'active'
    return true,releaseProof
end
local function paid(data)
    local ctx = context
    if not ctx or ctx.kind=='enchantedItem' or type(data) ~= 'table' or ctx.token ~= data.token
        or ctx.recordId ~= data.recordId or ctx.phase ~= 'pending' then return end
    local callback = ctx.onPaid
    ctx.onPaid = nil
    if data.ok ~= true then
        context = nil
        if callback then pcall(callback, false) end
        return
    end
    ctx.phase = 'paid'
    local source = publicSource(ctx)
    if not current(source) then cancel(source, 'paid-after-cancellation'); return end
    local ok = callback and pcall(callback, true)
    if not ok and context == ctx then cancel(source, 'activation-callback-failed') end
end
local function save()
    local ctx = context
    return {serial=serial, inventoryDirty=inventoryDirty, dispositions=dispositions,context=ctx and {
        token=ctx.token, item=ctx.item, recordId=ctx.recordId, spellId=ctx.spellId, phase=ctx.phase,
        castType=ctx.castType, released=ctx.released == true,
        kind=ctx.kind,cellId=ctx.cellId,payment=ctx.payment,activationReceipt=ctx.activationReceipt,
    } or nil}
end
local function load(data)
    context = nil -- callbacks/button holds never survive a current-version load.
    serial = data and data.serial or 0
    inventoryDirty = data and data.inventoryDirty == true
    dispositions=data and data.dispositions or {}
    for _,entry in pairs(dispositions) do
        chargeMessage(entry.operation=='finalize' and 'RequiemStaffTestFinalize' or 'RequiemStaffTestCancel',entry.receipt)
    end
    local ctx = data and data.context
    if ctx and ctx.kind=='enchantedItem' then
        if ctx.payment then disposeCharge('cancel',ctx.payment) end
        if ctx.activationReceipt then disposeCharge('cancel',ctx.activationReceipt) end
    elseif ctx and ctx.phase == 'active' then message('RequiemChannelScrollFinalize', ctx)
    elseif ctx and ctx.phase ~= 'preparing' then message('RequiemChannelScrollCancel', ctx) end
end
return {
    interfaceName='RequiemChannelScrolls',
    interface={selected=selected, begin=begin, isCurrentSource=current,
        isActiveSource=function(source)
            local ctx = matches(source)
            return ctx ~= nil and (ctx.phase == 'paid' or ctx.phase == 'active') and current(source)
        end,
        isPendingSource=function(source)
            local ctx = matches(source)
            return ctx ~= nil and ctx.phase == 'pending'
        end,
        isReleaseSource=releaseSource, latchRelease=latchRelease, consumeRelease=consumeRelease,
        requestActivation=requestActivation, confirmActivated=confirmActivated,
        consumePaidTime=consumePaidTime,
        getProfile=function(source)
            local ctx=matches(source)
            return ctx and ctx.kind=='enchantedItem' and current(source) and itemProfile(ctx.item) or nil
        end,
        cancel=cancel, finish=cancel,
    },
    engineHandlers={onSave=save, onLoad=load,
        onInactive=function() if context then cancel(publicSource(context), 'inactive') end end,
        onUpdate=function()
            if inventoryDirty then
                inventoryDirty=false
                if I.InventoryExtender and I.InventoryExtender.update then I.InventoryExtender.update() end
            end
        end,
    },
    eventHandlers={RequiemChannelScrollPaid=paid,RequiemChannelItemPaid=itemPaid,
        RequiemChannelItemClosed=closed,
        RequiemChannelScrollInventoryChanged=function() inventoryDirty=true end,
        RequiemChannelScrollMessage=function(data) ui.showMessage(L(data.key)) end,
    },
}
