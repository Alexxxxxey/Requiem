---@omw-context global
-- Approved ordinary aliases become canonical bottles after a proved receipt.
local core = require('openmw.core')
local world = require('openmw.world')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local storage = require('openmw.storage')
local replacements = require('scripts.Requiem.potion_replacements')
local compat = require('scripts.Requiem.consumable_compat')
local effects = require('scripts.Requiem.alchemy_mvp_effects')
local cfg = require('scripts.Requiem.balance_config').alchemyMvp.normalization
local Actor, Potion, Item = types.Actor, types.Potion, types.Item
local ITEM_SCRIPT = 'scripts/Requiem/potion_normalization_item.lua'
local section = storage.globalSection('RequiemPotionNormalization')
local markerId, player
local serial=0
local pending, abandoned, pickupSettling, retired, observed = {}, {}, {}, {}, {}

local function valid(o) return o and o:isValid() end
local function lower(id) return string.lower(tostring(id or '')) end
local function normalizationTarget(id)
    if not compat.keepSourceId(id) and not compat.skip(id,'potion')then return replacements.targetId(id)end
end
local function isPlayer(o) return valid(o) and types.Player.objectIsInstance(o) end
local function marked(o)
    return markerId and valid(o) and Potion.objectIsInstance(o)
        and lower(Item.itemData(o).soul) == lower(markerId)
end
local function notify(actor)
    if isPlayer(actor) then actor:sendEvent('RequiemNormalizationInventoryChanged', {}) end
end
local function properties(item)
    local d, owner = Item.itemData(item), item.owner
    return {condition=d.condition, enchantmentCharge=d.enchantmentCharge, soul=d.soul,
        owner=owner and owner.recordId, faction=owner and owner.factionId,
        factionRank=owner and owner.factionRank}
end
local function unchanged(item, p)
    local current = properties(item)
    for _,field in ipairs({'condition','enchantmentCharge','soul','owner','faction','factionRank'}) do
        if current[field] ~= p[field] then return false end
    end
    return true
end
local function restoreProperties(item, p)
    local d = Item.itemData(item)
    if p.condition ~= nil then d.condition=p.condition end
    d.enchantmentCharge=p.enchantmentCharge
    d.soul=p.soul
    -- Native moveInto clears ownership, including when it returns a new handle.
    item.owner.recordId=p.owner
    item.owner.factionId=p.faction
    -- A nil rank getter denotes native unrestricted -2. The nil setter would
    -- instead write rank 0, so retain the cleared arrival value in that case.
    if p.factionRank~=nil then item.owner.factionRank=p.factionRank end
end
local function ensureMarker()
    if markerId and types.Creature.records[markerId] then return true end
    local template = types.Creature.records['rat']
    if not template then return false end
    -- Soul setters require a real Creature ID. This private record is never
    -- spawned. One outstanding lot per target makes a shared sentinel unique.
    markerId = world.createRecord(types.Creature.createRecordDraft({template=template,
        name='Requiem potion transaction', isEssential=false,
        isRespawning=false})).id
    section:set('markerId',markerId)
    return true
end
local function carrierFor(r)
    if marked(r.carrier) and r.carrier.count>0 then return r.carrier end
    if isPlayer(r.actor) then
        for _,item in ipairs(Actor.inventory(r.actor):findAll(r.targetId)) do
            if item.count>0 and marked(item) then r.carrier=item;return item end
        end
    end
end
local function queue(r)
    local item = world.createObject(r.targetId,r.count)
    Item.itemData(item).soul=markerId
    item:addScript(ITEM_SCRIPT,{targetId=r.targetId})
    item:moveInto(Actor.inventory(r.actor))
    r.createdAt=core.getRealTime()
end
local function discard(r, item)
    if not marked(item) or item.count<1 then return false end
    -- A local onConsume receipt may arrive just after global cleanup. Keep the
    -- exact native identity briefly so that such a unit still pays its source.
    retired[tostring(item.id)]={request=r,remaining=item.count,
        expires=core.getRealTime()+cfg.arrivalTimeoutSeconds}
    item:remove()
    notify(r.actor)
    return true
end
local function cancel(targetId,r,carrier)
    pending[targetId]=nil
    if r.loaded then r.afterLoad=true end
    if not discard(r,carrier) then
        -- Retain the target lock until a queued, possibly late lot is removed.
        abandoned[targetId]=r
        notify(r.actor)
    end
end
local function sourceUnchanged(r)
    return isPlayer(r.actor) and valid(r.source) and r.source.parentContainer==r.actor
        and r.source.count==r.count and lower(r.source.recordId)==r.sourceId
        and unchanged(r.source,r.properties)
end
local function restackSafe(r,carrier)
    local p=r.properties
    if p.owner~=nil or p.faction~=nil or p.factionRank~=nil or p.soul~=nil
        or p.condition~=nil or p.enchantmentCharge~=nil then return false end
    for _,other in ipairs(Actor.inventory(r.actor):findAll(r.targetId)) do
        if other~=carrier and other.count>0 then
            local target=properties(other)
            -- Native stacking ignores ownership and add() clears it on the
            -- resulting shared stack. Never reinsert into such a destination.
            if target.soul==nil and (target.owner~=nil or target.faction~=nil
                or target.factionRank~=nil) then return false end
        end
    end
    return true
end
local function updateTransactions()
    for targetId,r in pairs(pending) do
        local carrier=carrierFor(r)
        if r.paid then
            -- The ordinary final move can merge and invalidate our old handle.
            -- It owns paid units, so neither load nor a lost handle may create
            -- another lot. Native saveGame flushes these actions before onSave.
            pending[targetId]=nil
            r.actor:sendEvent('RequiemNormalizedPotions',{sourceRecordId=r.sourceId,
                targetRecordId=r.targetId,count=r.count,serial=r.serial})
        elseif not sourceUnchanged(r) or (carrier and (carrier.parentContainer~=r.actor or carrier.count~=r.count)) then
            cancel(targetId,r,carrier)
        elseif carrier then
            -- The sentinel proves that these are OUR bottles, even if the
            -- inventory already contains this canonical ID. No count delta or
            -- preexisting shared stack is used as an arrival acknowledgement.
            local theft=I.RequiemTheft
            local before=theft and theft.beforeReplacement(r.actor,r.sourceId)
            r.source:remove(r.count)
            if before then theft.transfer(r.actor,r.sourceId,r.targetId,r.count,before) end
            observed[tostring(r.source.id)]=nil
            restoreProperties(carrier,r.properties)
            if carrier:hasScript(ITEM_SCRIPT) then carrier:removeScript(ITEM_SCRIPT) end
            if restackSafe(r,carrier) then
                -- Reinsert only a completely ordinary paid lot. It can safely
                -- stack without overwriting another stack's ownership/state.
                r.paid=true
                carrier:moveInto(Actor.inventory(r.actor))
            else
                pending[targetId]=nil
                r.actor:sendEvent('RequiemNormalizedPotions',{sourceRecordId=r.sourceId,
                    targetRecordId=r.targetId,count=r.count,serial=r.serial})
            end
        elseif r.loaded then
            -- Native saveGame flushes moves before serialization. An absent
            -- restored lot has left/been consumed; recreating it would duplicate
            -- usable quantity. Its original alias remains available for retry.
            cancel(targetId,r,nil)
        elseif core.getRealTime()-r.createdAt>=cfg.arrivalTimeoutSeconds then
            cancel(targetId,r,nil)
        end
    end
    for targetId,r in pairs(abandoned) do
        local carrier=carrierFor(r)
        if discard(r,carrier) then abandoned[targetId]=nil
        elseif r.afterLoad then
            -- An absent late lot cannot arrive from a native queue after load.
            abandoned[targetId]=nil
        end
    end
    for id,row in pairs(retired) do
        if core.getRealTime()>=row.expires then retired[id]=nil end
    end
end
local function scan(actor)
    if cfg.enabled~=true or not isPlayer(actor) or not ensureMarker() then return end
    player=actor
    local started=0
    local sources=Actor.inventory(actor):getAll(Potion)
    local current={}
    -- Ownership has already been cleared when a native pickup arrives. Every
    -- newly seen alias/count increase therefore waits for IE's unpaused theft
    -- check and local receipt, including container pickups and menu transfers.
    for _,source in ipairs(sources) do
        if source.count>0 and normalizationTarget(source.recordId) then
            local id=tostring(source.id)
            current[id]=source.count
            if not observed[id] or source.count>observed[id] then
                pickupSettling[lower(source.recordId)]='next'
            end
        end
    end
    observed=current
    for _,source in ipairs(sources) do
        local sourceId=lower(source.recordId)
        local targetId=normalizationTarget(sourceId)
        targetId=targetId and lower(targetId)
        local sourceRecord=Potion.record(source)
        local targetRecord=targetId and Potion.records[targetId]
        if source.count>0 and source.parentContainer==actor and targetId and targetId~=sourceId
            and sourceRecord and tostring(sourceRecord.mwscript or '')==''
            and targetRecord and tostring(targetRecord.mwscript or '')==''
            and not pending[targetId] and not abandoned[targetId]
            and not pickupSettling[sourceId] and not marked(source) then
            serial=serial+1
            local r={actor=actor,source=source,sourceId=sourceId,targetId=targetId,
                count=source.count,properties=properties(source),serial=serial}
            pending[targetId]=r
            queue(r)
            started=started+1
            if started>=cfg.maxTransactionsPerScan then break end
        end
    end
end
local function register(item)
    if not marked(item) or item.count<1 then return end
    local targetId=lower(item.recordId)
    local r=abandoned[targetId]
    if r then discard(r,item);abandoned[targetId]=nil;return end
    r=pending[targetId]
    if r then r.carrier=item
    else
        -- A saved world/container marker may register after its canceled queue
        -- was retired on load. Such a sentinel never denotes a paid bottle.
        item:remove();notify(isPlayer(item.parentContainer) and item.parentContainer or player)
    end
end
local function consume(data)
    local item=data and data.item
    if not data or not data.itemId or not data.targetRecordId then return end
    local targetId=lower(data.targetRecordId)
    local old=retired[data.itemId]
    local r=old and old.request or pending[targetId] or abandoned[targetId]
    if r and r.carrier and tostring(r.carrier.id)~=data.itemId then return end
    -- A serialized local receipt can outlive its depleted (count 0) native
    -- handle. Preserve the sentinel proof captured by our player callback.
    local savedProof=data.markerId and markerId and lower(data.markerId)==lower(markerId)
    if not old and not marked(item) and not savedProof then return end
    if not r or not sourceUnchanged(r) then return end
    local mapping=replacements.get(r.sourceId)
    if mapping and effects.isPoison(mapping.effectKey) then
        -- Poison selectors are inert, and the poison adapters suppress their
        -- provisional consumption. Cancel this failed use without paying or
        -- coating; the original poison bottle remains available.
        local carrier=carrierFor(r)
        if carrier then discard(r,carrier) end
        pending[targetId]=nil;abandoned[targetId]=nil
        notify(r.actor)
        return
    end
    -- Quick keys bypass ItemUsage. An explicitly consumed provisional unit
    -- pays one original unit; the native effect is already applied. This also
    -- prevents a canceled lot from giving a free ordinary potion effect.
    -- Cleanup immediately zeroes the same native RefNum. A local callback that
    -- runs afterwards reads 0 even if only one unit was actually consumed.
    -- Its tombstone preserves the count BEFORE our removal, not that artificial
    -- zero. Cumulative r.count accounting also makes repeated receipts inert.
    local remaining=math.max(0,math.floor(tonumber(old and old.remaining or data.remaining) or r.count-1))
    local used=math.min(r.count-remaining,r.source.count)
    if used<=0 then return end
    r.source:remove(used)
    r.count=r.count-used
    if r.count==0 then
        if valid(item) and item.count>0 then discard(r,item) else notify(r.actor) end
        pending[targetId]=nil;abandoned[targetId]=nil
    end
end
if I.ItemUsage then
    I.ItemUsage.addHandlerForType(Potion,function(item) if marked(item) then return false end end)
end
if I.Activation then
    I.Activation.addHandlerForType(Potion,function(item,actor)
        if cfg.enabled==true and isPlayer(actor) and normalizationTarget(item.recordId)
            and item.parentContainer==nil and item.owner
            and (item.owner.recordId or item.owner.factionId) then
            -- IE observes world-pickup theft over two unpaused updates. Leave
            -- the alias present until that check and its local receipt settle.
            pickupSettling[lower(item.recordId)]='next'
        end
    end)
end
return {
    interfaceName='RequiemPotionNormalization',
    interface={isPending=marked},
    engineHandlers={
        onUpdate=function()
            if not core.isWorldPaused() then
                for id,phase in pairs(pickupSettling) do
                    if phase=='next' then pickupSettling[id]='receipt'
                    elseif phase=='receipt' then pickupSettling[id]='delivered'
                    else pickupSettling[id]=nil end
                end
            end
            updateTransactions()
        end,
        onItemActive=register,
        onPlayerAdded=function(actor) player=actor end,
        onNewGame=function()
            markerId=nil;serial=0;pending={};abandoned={};pickupSettling={};retired={};observed={};player=nil
            section:set('markerId',nil)
        end,
        onSave=function() return {markerId=markerId,serial=serial,player=player,
            pending=pending,abandoned=abandoned,pickupSettling=pickupSettling,retired=retired,observed=observed} end,
        onLoad=function(s)
            s=s or {};markerId=s.markerId;serial=s.serial or 0;player=s.player
            pending=s.pending or {};abandoned=s.abandoned or {};pickupSettling=s.pickupSettling or {};retired=s.retired or {};observed=s.observed or {}
            section:set('markerId',markerId)
            for _,r in pairs(pending) do r.loaded=true;r.createdAt=core.getRealTime() end
            for _,r in pairs(abandoned) do r.afterLoad=true end
            for _,row in pairs(retired) do row.expires=core.getRealTime()+cfg.arrivalTimeoutSeconds end
        end,
    },
    eventHandlers={
        RequiemNormalizePotionsScan=function(d) if d then scan(d.actor) end end,
        RequiemNormalizationCarrierRegistered=function(d) if d then register(d.item) end end,
        RequiemNormalizationCarrierConsumed=consume,
    },
}
