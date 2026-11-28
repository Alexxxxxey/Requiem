---@omw-context global
-- One save-specific record/victim ledger for the stock pickup path, contextual
-- pickpocketing and verified container transfers. Trading reads a detached copy.
local I = require('openmw.interfaces')
local types = require('openmw.types')
local core = require('openmw.core')
local chestTheft = require('scripts.Requiem.theft_chest')
local ledger, pending = {}, {}
local function playerOK(p) return p and p:isValid() and types.Player.objectIsInstance(p) end
local function count(value)
    local n = tonumber(value)
    return n and n == n and n < math.huge and math.max(0,math.floor(n)) or 0
end
local function copy(entries)
    local result = {}
    for id, victims in pairs(entries or {}) do
        result[id] = {}
        for victim, n in pairs(victims) do result[id][victim]=n end
    end
    return result
end
local function snapshot(player)
    return copy(playerOK(player) and ledger[player.id] or nil)
end
local function publish(player)
    player:sendEvent('RequiemTheftSnapshot',snapshot(player))
end
local function record(player, id, victim, number)
    local n = count(number)
    if not playerOK(player) or type(id) ~= 'string' or id=='' or chestTheft.coins[id:lower()]
        or type(victim) ~= 'string' or victim=='' or n==0 then return false end
    id,victim=id:lower(),victim:lower()
    local map = ledger[player.id] or {}
    ledger[player.id]=map
    map[id]=map[id] or {}
    map[id][victim]=(map[id][victim] or 0)+n
    publish(player)
    return true
end
local function consume(player,id,number,victim)
    local map=playerOK(player) and ledger[player.id]
    local claims=map and map[id]
    if not claims then return 0 end
    local keys={}
    if victim then keys[1]=victim:lower()
    else for key in pairs(claims) do keys[#keys+1]=key end; table.sort(keys) end
    local remaining,consumed=count(number),0
    for _,key in ipairs(keys) do
        local available=claims[key] or 0
        local taken=math.min(remaining,available)
        if taken>0 then
            claims[key]=available>taken and available-taken or nil
            remaining,consumed=remaining-taken,consumed+taken
        end
        if remaining==0 then break end
    end
    if next(claims)==nil then map[id]=nil end
    if consumed>0 then publish(player) end
    return consumed
end
local crimeOwner
local function crime()
    if not crimeOwner then crimeOwner=require('scripts.Requiem.theft_crime') end
    return crimeOwner
end
local museumOwner
local function museum()
    if not museumOwner then museumOwner=require('scripts.Requiem.museum_pickup')end
    return museumOwner
end
local withdrawals = chestTheft.new(record,function(...)crime().commit(...)end,function(id)crime().cancel(id)end,
    function(row,paid)return museum().confirm(row,paid)end)
local pickups,reading,readerReady={},{},{}
local readGeneration=0
local policy=require('scripts.Requiem.chest_rules')
local bookReadRules=require('scripts.Requiem.book_read_rules')
local scriptedPickup=require('scripts.Requiem.scripted_pickup_rules')
local function victimFor(player,item)
    if not playerOK(player) or not item or not item:isValid() then return nil end
    local claim = chestTheft.ownership(player,item)
    return claim
end
local function result(context,reason)
    if playerOK(context.player) then
        context.player:sendEvent('RequiemTheftPickupResult',{reason=reason,bookSession=context.bookSession})
    end
end
local function pickupContext(item,player,bookSession,quantity,activationBook)
    local source=item.parentContainer or item
    return {player=player,item=item,source=source,count=quantity or item.count,expected=item.count,bookSession=bookSession,
        activationBook=activationBook,museum=scriptedPickup.museum(item)~=nil,
        readGeneration=bookSession and reading[player.id].generation,
        reach=math.max(core.getGMST('iMaxActivateDist'),(player.position-source.position):length())}
end
local function startPickup(item,player,bookSession,quantity,activationBook)
    if pickups[item.id] then return false end
    local context=pickupContext(item,player,bookSession,quantity,activationBook)
    pickups[item.id]=crime().begin(player,context.source,'pickup',context)
    return false
end
local function transferPickup(context,id)
    local player,item,source=context.player,context.item,context.source
    if not playerOK(player) or types.Actor.isDead(player) or not item:isValid() or not source:isValid() or not source.enabled
        or item.count~=context.expected or context.count>item.count or not source.cell or not player.cell or not player.cell:isInSameSpace(source)
        or (player.position-source.position):length()>context.reach
        or source==item and item.parentContainer or source~=item and item.parentContainer~=source then return false end
    local conversion
    if context.museum then
        local plan=scriptedPickup.museum(item)
        if not plan or withdrawals.replacementPending(player,plan.targetId)then return false end
        conversion=museum().prepare(player,item,plan,context.reach)
        if not conversion then return false end
    elseif context.bookSession then
        local read=reading[player.id]
        if not read or read.item~=item or read.generation~=context.readGeneration then return false end
    else
        local rec=item.type.record(item)
        if (rec.mwscript and rec.mwscript~='' and not scriptedPickup.isReviewedPassive(item,rec))
            or (item.globalVariable and item.globalVariable~='')then return false end
    end
    local receipt
    if source==item then receipt=withdrawals.preparePickup(player,item,id,
        (context.bookSession~=nil or context.activationBook or context.museum) and id==nil,
        (context.bookSession~=nil or context.activationBook or context.museum) and context.count,conversion)
    else receipt=withdrawals.prepare(player,source,item,context.count,id,id==nil) end
    if not receipt or id and not crime().arm(id,player,source) then return false end
    receipt.pickup,receipt.bookSession=true,context.bookSession
    if conversion then
        local ok,err=pcall(museum().queue,receipt)
        if not ok then print('[Requiem:Theft] Museum insertion failed: '..tostring(err))end
        -- Even a failed/late insertion is cleaned up by the same receipt turn.
        withdrawals.track(receipt)
        return true
    end
    local portion=item
    local ok,err=pcall(function()
        if context.count<item.count then portion=item:split(context.count) end
        if source==item and chestTheft.coins[item.recordId] and receipt.count~=item.count then
            -- Preserve the placed singleton gold denomination, as ActionTake did.
            local money=require('openmw.world').createObject('gold_001',receipt.count)
            money:moveInto(player)
            item:remove()
        else portion:moveInto(player) end
    end)
    if not ok then
        if portion~=item and portion:isValid() then
            if source==item then portion:teleport(source.cell,source.position,{rotation=source.rotation})
            else portion:moveInto(source) end
        end
        print('[Requiem:Theft] Pickup failed: '..tostring(err));return false
    end
    withdrawals.track(receipt)
    return true
end
local function takeBook(data)
    local player,item=data.player,data.item
    if not playerOK(player) or not item or not item:isValid() or not types.Book.objectIsInstance(item)
        or not readerReady[player.id] or not reading[player.id] or reading[player.id].item~=item
        or types.NPC.isWerewolf(player) or item.count<=0 or type(data.session)~='number' then
        if playerOK(player) then result({player=player,bookSession=data.session},'Changed') end
        return
    end
    if pickups[item.id] then return end
    local count=data.count
    if type(count)~='number' or count~=math.floor(count) or count<1 or count>item.count or data.expected~=item.count then
        result({player=player,bookSession=data.session},'Changed');return
    end
    local source=item.parentContainer or item
    -- A reader never grants access to a living actor's pockets or a locked chest.
    if source==player or source~=item and (not policy.canInspect(source) or not policy.isAccessible(source)) then
        result({player=player,bookSession=data.session},'Changed');return
    end
    local _,_,_,restricted=chestTheft.ownership(player,source)
    if restricted then startPickup(item,player,data.session,count)
    else
        local context=pickupContext(item,player,data.session,count)
        if not transferPickup(context) then result(context,'Changed') end
    end
end
local function onActivate(item,player)
    if not playerOK(player) or item.parentContainer or not types.Item.isCarriable(item) then return end
    local book=types.Book.objectIsInstance(item)
    if book and item.count<=0 then return false end
    local rec=item.type.record and item.type.record(item)
    local _,_,_,restricted=chestTheft.ownership(player,item)
    if scriptedPickup.museum(item,rec)and not types.NPC.isWerewolf(player)then
        types.Actor.activeEffects(player):remove('invisibility')
        if restricted then return startPickup(item,player)end
        local context=pickupContext(item,player)
        if not transferPickup(context)then result(context,'Changed')end
        return false
    end
    local simple=rec and not types.NPC.isWerewolf(player) and item.count>0
        and (book and not bookReadRules.hasSpecialActivation(item,rec)
            or not book and (not (rec.mwscript and rec.mwscript~='') or scriptedPickup.isReviewedPassive(item,rec))
                and not (item.globalVariable and item.globalVariable~=''))
    if book and simple then
        -- World activation takes the book; the separate Use/read route owns
        -- native ActionRead/skill rewards. Reuse verified pickups.
        types.Actor.activeEffects(player):remove('invisibility')
        if restricted then return startPickup(item,player,nil,nil,true) end
        local context=pickupContext(item,player,nil,nil,true)
        if not transferPickup(context) then result(context,'Changed') end
        return false
    end
    -- Special scripted activation may still admit a reader. Its Take remains
    -- with the existing owned book-window path after that actual admission.
    if book and readerReady[player.id] then return end
    if restricted and not book and simple then
        types.Actor.activeEffects(player):remove('invisibility')
        return startPickup(item,player)
    end
    if chestTheft.coins[item.recordId] then return end
    local victim=victimFor(player,item)
    if not victim then return end
    for _,entry in ipairs(pending) do if entry.item==item then return end end
    pending[#pending+1]={item=item,player=player,id=item.recordId,victim=victim,
        before=types.Actor.inventory(player):countOf(item.recordId),maximum=item.count,frames=3,book=book}
end
local function authorized(data)
    if data.kind=='chest' then core.sendGlobalEvent('RequiemTheftChestReady',data);return end
    if data.kind~='pickup' then return end
    local context=data.context
    local item=context.item
    if not item or pickups[item.id]~=data.id then crime().cancel(data.id);return end
    pickups[item.id]=nil
    if data.ready and transferPickup(context,data.id) then return end
    crime().cancel(data.id)
    result(context,data.ready and 'Changed' or 'DetectionUnavailable')
end
local function reconcile(closeBooks, tick)
    local index=1
    while index<=#pending do
        local entry=pending[index]
        local done=not playerOK(entry.player) or not entry.item:isValid()
        -- ActionTake copies the placed reference. For a new stack OpenMW
        -- registers that same reference ID in the player's bag; for a merge
        -- the original world reference stays behind with count zero.
        if not done and (entry.item.parentContainer==entry.player or entry.item.count==0) then
            local after=types.Actor.inventory(entry.player):countOf(entry.id)
            local amount=math.min(entry.maximum,after-entry.before)
            if amount>0 then
                record(entry.player,entry.id,entry.victim,amount)
                -- Two pickups of the same record may share a starting count.
                for j=index+1,#pending do
                    local other=pending[j]
                    if other.player==entry.player and other.id==entry.id then
                        other.before=math.max(other.before,entry.before+amount)
                    end
                end
                done=true
            end
        end
        if tick and not entry.reading then entry.frames=entry.frames-1 end
        if done or entry.book and closeBooks==entry.player or entry.frames<=0 then
            table.remove(pending,index)
        else index=index+1 end
    end
end
for _,name in ipairs({'Weapon','Armor','Clothing','Potion','Ingredient','Miscellaneous','Book',
    'Apparatus','Lockpick','Probe','Repair','Light'}) do
    I.Activation.addHandlerForType(types[name],onActivate)
end
if I.ItemUsage and I.ItemUsage.addHandlerForType then
    I.ItemUsage.addHandlerForType(types.Book,function(book,actor)
        if playerOK(actor) and bookReadRules.isMagicScroll(book)then return false end
    end)
end
-- Owners call this while the actual source is still in the bags. Catch a
-- confirmed pickup before normalization or coating replaces the record ID.
local function beforeReplacement(player,id)
    if not playerOK(player) then return nil end
    if #pending>0 then reconcile() end
    withdrawals.settle()
    local containers=I.RequiemContainerTheftObserver
    if containers then containers.beforeReplacement(player) end
    return types.Actor.inventory(player):countOf(id)
end

-- The producer owns the single paid commit. Current-load receipt replay never
-- repeats this call. Native provenance pools identical copies: leave as many
-- claims on the original ID as the untouched copies could account for.
local function transfer(player,source,target,quantity,previousCount)
    if not playerOK(player) or type(source)~='string' or type(target)~='string'
        or source=='' or target=='' or previousCount==nil then return 0 end
    source,target=source:lower(),target:lower()
    if source==target then return 0 end
    local map=ledger[player.id]
    local claims=map and map[source]
    if not claims then return 0 end
    local total,keys=0,{}
    for victim,n in pairs(claims) do keys[#keys+1]=victim;total=total+n end
    quantity=count(quantity)
    previousCount=count(previousCount)
    if quantity==0 or quantity>previousCount then return 0 end
    local moved=math.min(quantity,math.max(0,total-(previousCount-quantity)))
    if moved==0 then return 0 end
    table.sort(keys)
    local destination=map[target] or {}
    map[target]=destination
    local left=moved
    for _,victim in ipairs(keys) do
        local n=math.min(left,claims[victim])
        destination[victim]=(destination[victim] or 0)+n
        claims[victim]=claims[victim]>n and claims[victim]-n or nil
        left=left-n
        if left==0 then break end
    end
    if not next(claims) then map[source]=nil end
    publish(player)
    return moved
end
local confiscation = require('scripts.Requiem.theft_confiscation').new(snapshot, consume)
return {
    interfaceName='RequiemTheft',
    interface={getStolenItems=snapshot,record=record,consumeFenced=consume,victimFor=victimFor,
        beforeReplacement=beforeReplacement,transfer=transfer,
        prepareChestWithdrawal=withdrawals.prepare,trackChestWithdrawal=withdrawals.track,
        requestChestAction=function(data)return crime().begin(data.player,data.chest,'chest',data)end,
        armChestAction=function(id,player,source)return crime().arm(id,player,source)end,
        cancelAction=function(id)
            -- A later Take All failure must not erase the already moved part.
            if not withdrawals.hasPending(id) then crime().cancel(id) end
        end},
    eventHandlers={
        RequiemBookPermission=function(d)
            local player,item=d.player,d.item
            local read=playerOK(player) and reading[player.id]
            if not read or read.item~=item or not item or not item:isValid()
                or not types.Book.objectIsInstance(item) or type(d.session)~='number' then return end
            local source=item.parentContainer or item
            if source==player or not source:isValid()then return end
            player:sendEvent('RequiemBookPermission',{item=item,source=source,session=d.session,
                released=chestTheft.permissionReleased(player,source)})
        end,
        RequiemBookRead=function(d)
            local player,item=d.player,d.item
            local reach=math.max(core.getGMST('iMaxActivateDist'),
                type(d.reach)=='number' and d.reach<math.huge and d.reach or 0)
            if not playerOK(player) or not readerReady[player.id] or reading[player.id]
                or not bookReadRules.canReadWorld(item,player) or not player.cell or not item.cell
                or not player.cell:isInSameSpace(item)
                or (player.position-item.position):length()>reach then return end
            -- Public ItemUsage dispatch reaches native ActionRead without
            -- Activate/ActionTake, moving the reference or preparing a theft.
            types.Actor.activeEffects(player):remove('invisibility')
            core.sendGlobalEvent('UseItem',{object=item,actor=player})
        end,
        RequiemBookReaderReady=function(d)
            if playerOK(d.player) then
                readerReady[d.player.id]=d.ready==true
                if d.ready then
                    for i=#pending,1,-1 do
                        if pending[i].player==d.player and pending[i].book then table.remove(pending,i)end
                    end
                end
            end
        end,
        RequiemBookTake=takeBook,
        RequiemTheftProfile=function(d)crime().profile(d)end,
        RequiemTheftWitness=function(d)crime().witness(d)end,
        RequiemTheftWitnessBarrier=function(d)crime().barrier(d)end,
        RequiemTheftWitnessSeal=function(d)crime().seal(d)end,
        RequiemTheftAuthorized=authorized,
        RequiemChestTheftReceipt=withdrawals.settle,
        RequiemTheftRefresh=function(data) if playerOK(data.player) then publish(data.player) end end,
        RequiemPropertyPickupConfirm=function() reconcile() end,
        RequiemTheftDialogueResponse=confiscation.response,
        RequiemTheftConfiscationReceipt=confiscation.update,
        RequiemTheftContainerMode=function(data)
            if data.newMode=='Dialogue' then
                withdrawals.settle()
                confiscation.begin(data.player,data.target)
            end
            if not playerOK(data.player) then return end
            if (data.newMode=='Book' or data.newMode=='Scroll') and data.target
                and data.target:isValid() and types.Book.objectIsInstance(data.target) then
                local read=reading[data.player.id]
                if not read or read.item~=data.target then
                    readGeneration=readGeneration+1
                    reading[data.player.id]={item=data.target,generation=readGeneration}
                end
            elseif not data.readingStillOpen then reading[data.player.id]=nil end
            if not readerReady[data.player.id] then
                if data.oldMode=='Book' or data.oldMode=='Scroll' then reconcile(data.player) end
                if data.newMode=='Book' or data.newMode=='Scroll' then
                    for i=#pending,1,-1 do
                        local entry=pending[i]
                        if entry.player==data.player and entry.book and (not data.target or data.target==entry.item) then
                            entry.reading=true;break
                        end
                    end
                end
            end
        end,
    },
    engineHandlers={
        onUpdate=function()
            if #pending>0 then reconcile(nil,true) end
            confiscation.update()
            if crimeOwner then crimeOwner.update() end
        end,
        onSave=function() return {ledger=ledger,pending=pending,confiscation=confiscation.save(),withdrawals=withdrawals.save(),
            crime=crimeOwner and crimeOwner.save(),museum=museumOwner and museumOwner.save()} end,
        onLoad=function(data)
            ledger=data and data.ledger or {}
            pending=data and data.pending or {}
            pickups,reading,readerReady={},{},{}
            readGeneration=0
            if museumOwner or data and data.museum then museum().load(data and data.museum)end
            if crimeOwner or data and data.crime then crime().load(data and data.crime) end
            withdrawals.load(data and data.withdrawals)
            confiscation.load(data and data.confiscation)
        end,
    },
}
