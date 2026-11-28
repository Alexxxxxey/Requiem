-- Verified owned transfers feed provenance and the owned theft witness owner.
local core = require('openmw.core')
local types = require('openmw.types')
local world = require('openmw.world')
local policy = require('scripts.Requiem.chest_rules')
local M = {}
M.coins = {gold_001=true, gold_005=true, gold_010=true, gold_025=true, gold_100=true}

local function named(value)
    return value and value ~= '' and value or nil
end

-- Ownership is inherited from the container. Even with no owner or an active
-- quest permission, taking evidence remains a crime in OpenMW.
function M.permissionReleased(player, source)
    if not policy.needsTheftPermission(source) then return false end
    local released = world.mwscript.getGlobalVariables(player)[source.globalVariable]
    return released ~= nil and released ~= 0
end

function M.ownership(player, source)
    if not policy.takingIsTheft(player, source, M.permissionReleased(player, source)) then return end
    local owner, faction = named(source.owner.recordId), named(source.owner.factionId)
    local victim
    if owner then
        for _, actor in ipairs(world.activeActors) do
            if actor.recordId == owner then victim=actor;break end
        end
    end
    local claim = owner or faction or source.recordId
    if victim and types.Actor.isDead(victim) then claim = nil end
    return claim, victim, faction, true
end

local function unitValue(item)
    local rec = item.type.record(item)
    if item.type == types.Potion and rec.isAutocalc then
        local sum, mult = 0, core.getGMST('iAlchemyMod')
        for _, effect in ipairs(rec.effects) do
            local magic = effect.effect
            local mean = magic.hasMagnitude and (effect.magnitudeMin + effect.magnitudeMax) / 2 or 1
            local duration = magic.hasDuration and effect.duration or 1
            if not magic.isAppliedOnce then duration = math.max(1, duration) end
            local cost = (0.1 * mean * duration + 0.05 * math.max(1, effect.area)) * magic.baseCost * mult
            sum = sum + math.max(0, cost) * (effect.range == core.magic.RANGE.Target and 1.5 or 1)
        end
        return math.floor(sum + 0.5)
    end
    if item.type == types.Miscellaneous then
        local soul = types.Item.itemData(item).soul
        local creature = soul and types.Creature.records[soul]
        if creature then
            -- The supported profile enables OpenMW's "rebalance soul gem values".
            local power = creature.soulValue
            local value = math.floor(0.0001 * power^3 + 2 * power)
            return item.recordId == 'misc_soulgem_azura' and rec.value + value or value
        end
    end
    return rec.value
end
M.unitValue=unitValue
-- Placed singleton piles encode denomination in record.value. An existing
-- multi-coin reference already stores its monetary amount in count.
function M.pickupCount(item)
    return M.coins[item.recordId] and item.count==1 and item.type.record(item).value or item.count
end

function M.new(record,report,cancel,replacement)
    local receipts, batch = {}, 0
    local api = {}

    function api.prepare(player, chest, item, count, crime, allowLegal)
        local claim, victim, faction, restricted = M.ownership(player, chest)
        if not restricted and not allowLegal then return end
        local id = item.recordId
        local bagId = M.coins[id] and 'gold_001' or id
        return {player=player, chest=chest, id=id, bagId=bagId, count=count,crime=crime,
            claim=not M.coins[id] and claim or nil, victim=victim, faction=faction,
            value=M.coins[id] and count or count * unitValue(item),
            sourceAfter=policy.inventory(chest):countOf(id) - count,
            bagBefore=types.Actor.inventory(player):countOf(bagId)}
    end

    function api.preparePickup(player,item,crime,allowLegal,quantity,conversion)
        local claim,victim,faction,restricted=M.ownership(player,item)
        if not restricted and not allowLegal then return end
        local id=item.recordId
        local number=quantity or M.pickupCount(item)
        local destination=conversion and conversion.targetId or id
        return {player=player,chest=item,worldItem=true,id=destination,bagId=M.coins[id] and 'gold_001' or destination,
            count=number,claim=not M.coins[id] and claim or nil,victim=victim,faction=faction,
            value=M.coins[id] and number or number*unitValue(item),crime=crime,
            worldRemainder=quantity and item.count-quantity or nil,
            bagBefore=types.Actor.inventory(player):countOf(M.coins[id] and 'gold_001' or destination),replacement=conversion}
    end

    function api.replacementPending(player,id)
        for _,row in ipairs(receipts)do
            if row.player==player and row.replacement and row.id==id then return true end
        end
        return false
    end

    function api.track(ticket)
        -- A Take All can move multiple distinct stacks into one bag record in
        -- the same sync. Require a separate destination increment for each.
        if ticket.bagAfter then return end
        local before = ticket.bagBefore
        for _, other in ipairs(receipts) do
            if other.player == ticket.player and other.bagId == ticket.bagId then
                before = math.max(before, other.bagAfter)
            end
        end
        ticket.bagAfter = before + ticket.count
        receipts[#receipts+1] = ticket
        if #receipts == 1 then
            batch = batch + 1
            core.sendGlobalEvent('RequiemChestTheftReceipt', batch)
        end
    end
    function api.hasPending(crime)
        for _,row in ipairs(receipts) do if row.crime==crime then return true end end
        return false
    end

    -- A queued global event is delivered after moveInto's synchronized add,
    -- including when menus pause simulation and GLOBAL onUpdate does not run.
    function api.settle(finalBatch)
        if finalBatch and finalBatch ~= batch then return end
        for _,row in ipairs(receipts)do
            if row.replacement and not row.replacementCommitted then
                row.replacementCommitted=replacement and replacement(row,false)==true or false
            end
        end
        local function received(row)
            return row.player:isValid()
                and types.Actor.inventory(row.player):countOf(row.bagId)>=row.bagAfter
                and (row.replacement and row.replacementCommitted
                    or not row.replacement and row.chest:isValid()and (row.worldItem and (row.chest.parentContainer==row.player or row.chest.count==0
                    or row.worldRemainder and not row.chest.parentContainer and row.chest.count<=row.worldRemainder)
                    or not row.worldItem and policy.inventory(row.chest):countOf(row.id)<=row.sourceAfter))
        end
        -- Early normalization cannot report only half of a Take All action.
        if not finalBatch then
            for _,row in ipairs(receipts) do if not received(row) then return end end
        end
        local submitted = receipts
        receipts = {}
        local reports,failed={},{}
        for _, row in ipairs(submitted) do
            if received(row) then
                if row.claim then record(row.player,row.id,row.claim,row.count) end
                if row.replacement then replacement(row,true)end
                local key=row.crime
                if key then
                    local group=reports[key] or {value=0,victim=row.victim,faction=row.faction}
                    reports[key]=group;group.value=group.value+row.value
                end
                if row.worldItem or row.pickup then row.player:sendEvent('RequiemTheftPickupResult',
                    {id=row.id,reason='Done',bookSession=row.bookSession}) end
            else
                if row.crime then failed[row.crime]=true end
                if (row.worldItem or row.pickup) and row.player:isValid() then
                    row.player:sendEvent('RequiemTheftPickupResult',{reason='Changed',bookSession=row.bookSession})
                end
            end
        end
        for id,group in pairs(reports) do report(id,group.value,group.victim,group.faction);failed[id]=nil end
        for id in pairs(failed) do cancel(id) end
    end

    function api.save() return {receipts=receipts,batch=batch} end
    function api.load(data)
        receipts = data and data.receipts or {}
        batch = data and data.batch or 0
        if #receipts > 0 then core.sendGlobalEvent('RequiemChestTheftReceipt',batch) end
    end
    return api
end

return M
