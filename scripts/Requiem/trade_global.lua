---@omw-context global
local core = require('openmw.core')
local I = require('openmw.interfaces')
local types = require('openmw.types')
local world = require('openmw.world')
local rules = require('scripts.Requiem.trade_rules')
local Actor = types.Actor
local session, lastResult, settlement

local function inventory(object)
    local inv = object.type.inventory(object)
    if not inv:isResolved() then inv:resolve() end
    return inv
end

local function open(data)
    local player, merchant = data.player, data.merchant
    if player~=world.players[1] or not rules.merchant(player,merchant,world) then return end
    local stock, sources = {}, {}
    local function add(item, source)
        if sources[item.id] or not types.Item.isCarriable(item) then return end
        stock[#stock+1],sources[item.id] = item,source
    end
    for _,item in ipairs(inventory(merchant):getAll()) do add(item,merchant) end
    for _,container in ipairs(data.containers or {}) do
        if rules.ownedSource(container,merchant) and types.Container.objectIsInstance(container)
            and types.Container.record(container).weight>0 then
            for _,item in ipairs(inventory(container):getAll()) do add(item,container) end
        end
    end
    for _,item in ipairs(data.loose or {}) do
        if rules.ownedSource(item,merchant) then add(item,item) end
    end
    session={player=player,merchant=merchant,id=data.session,sources=sources}
    player:sendEvent('RequiemTradeStock',{session=data.session,merchant=merchant,items=stock})
end

local function sourceMatches(item, source, merchant)
    if not rules.valid(source) then return false end
    if rules.same(source,merchant) then return rules.same(item.parentContainer,merchant) end
    if not rules.ownedSource(source,merchant) then return false end
    return (rules.same(item,source) and item.parentContainer==nil)
        or rules.same(item.parentContainer,source)
end

local function moveAmount(item,count,destination)
    local transfer = count==item.count and item or item:split(count)
    transfer:moveInto(destination)
end

-- moveInto and setBarterGold complete in the next synchronized engine phase.
-- Save both sides of the receipt before submitting any of those writes.
local function expectCount(proof, holder, recordId, change)
    local probe=proof.holders[holder.id]
    if not probe then probe={object=holder,counts={}};proof.holders[holder.id]=probe end
    if probe.counts[recordId]==nil then probe.counts[recordId]=inventory(holder):countOf(recordId) end
    probe.counts[recordId]=probe.counts[recordId]+change
end
local function prepareProof(data, transfers, cash, merchantGold)
    local proof={token=data.token,player=data.player,merchant=data.merchant,
        merchantGold=cash~=0 and merchantGold-cash or nil,holders={},loose={},fenced={}}
    for _,line in ipairs(transfers) do
        local source=line.item.parentContainer
        if source then expectCount(proof,source,line.item.recordId,-line.count)
        else proof.loose[#proof.loose+1]={item=line.item,left=line.item.count-line.count} end
        expectCount(proof,line.to,line.item.recordId,line.count)
    end
    if cash~=0 then expectCount(proof,data.player,'gold_001',cash) end
    return proof
end
local function confirmed(proof)
    if not rules.valid(proof.merchant) then return false end
    if proof.merchantGold and Actor.getBarterGold(proof.merchant)~=proof.merchantGold then return false end
    for _,probe in pairs(proof.holders) do
        if not rules.valid(probe.object) then return false end
        local contents=inventory(probe.object)
        for id,expected in pairs(probe.counts) do
            if contents:countOf(id)~=expected then return false end
        end
    end
    for _,probe in ipairs(proof.loose) do
        local left=rules.valid(probe.item) and not probe.item.parentContainer and probe.item.count or 0
        if left~=probe.left then return false end
    end
    return true
end

local function publish(player, token, ok, reason)
    lastResult={token=token,ok=ok,reason=reason}
    player:sendEvent('RequiemTradeResult',lastResult)
end
local function verify(data)
    local proof=settlement
    if not proof or proof.token~=data.token then return end
    settlement=nil
    local read, matched=pcall(confirmed,proof)
    if not read or not matched then
        -- Never pay/transfer again when the engine outcome is ambiguous.
        publish(proof.player,proof.token,false,'Unconfirmed')
        return
    end
    local theft=I.RequiemTheft
    if proof.confiscated then
        local c=proof.confiscated
        theft.consumeFenced(proof.player,c.id,c.count,proof.merchant.recordId)
        if types.NPC.objectIsInstance(proof.merchant) then
            I.Crimes.commitCrime(proof.player,{type=types.Player.OFFENSE_TYPE.Theft,
                victim=proof.merchant,victimAware=true,arg=c.value})
        end
        publish(proof.player,proof.token,false,'Property')
        return
    end
    for id,count in pairs(proof.fenced) do theft.consumeFenced(proof.player,id,count) end
    if types.NPC.objectIsInstance(proof.merchant) then
        types.NPC.modifyBaseDisposition(proof.merchant,proof.player,core.getGMST('iBarterSuccessDisposition'))
    end
    publish(proof.player,proof.token,true,'Complete')
end

local function execute(data)
    local player,merchant=data.player,data.merchant
    if not session or data.session~=session.id or not rules.same(merchant,session.merchant)
        or not rules.merchant(player,merchant,world) then return false,'Changed' end
    local cash=data.balance
    if type(cash)~='number' or math.floor(cash)~=cash or math.abs(cash)>2147483647 then return false,'Changed' end
    local pouch=inventory(player)
    local merchantGold=Actor.getBarterGold(merchant)
    -- The player consented to this exact purse, not a later lower/higher one.
    if data.expectedMerchantGold~=nil and
        (data.expectedMerchantGold~=merchantGold or cash~=data.expectedMerchantGold) then return false,'FundsChanged' end
    if merchantGold-cash>2147483647 then return false,'Changed' end
    local payment={}
    if cash<0 then
        local due=-cash
        for _,gold in ipairs(pouch:findAll('gold_001')) do
            local count=math.min(due,gold.count)
            if count>0 then payment[#payment+1]={gold=gold,count=count};due=due-count end
            if due==0 then break end
        end
        if due>0 then return false,'FundsPlayer' end
    end
    if cash>merchantGold then return false,'FundsMerchant' end
    local theft=I.RequiemTheft
    if not theft then return false,'Changed' end
    local stolen=theft.getStolenItems(player)
    local perks=data.perks or {}
    local transfers, seen, sold, boughtBack = {}, {}, {}, {}
    local confiscation, recognized
    for _,direction in ipairs({'buying','selling'}) do
        local buying=direction=='buying'
        for _,entry in pairs(data[direction] or {}) do
            local item,count=entry.item,entry.count
            if not rules.valid(item) or not rules.quantity(count) or count>item.count or seen[item.id]
                or not rules.allowed(item,merchant,buying,perks,stolen,entry.buyback,player)
                or (I.RequiemPotionNormalization and I.RequiemPotionNormalization.isPending(item)) then
                return false,'Changed'
            end
            if buying then
                if not sourceMatches(item,session.sources[item.id],merchant) then return false,'Changed' end
                if not rules.normalGoods(item,merchant) then
                    local id=item.recordId
                    boughtBack[id]=(boughtBack[id] or 0)+count
                    if boughtBack[id]>(entry.buyback or 0) then return false,'Changed' end
                end
            elseif not rules.same(item.parentContainer,player) then return false,'Changed'
            else
                local id=item.recordId
                sold[id]=(sold[id] or 0)+count
                local victimCount=stolen[id] and stolen[id][merchant.recordId] or 0
                if victimCount>0 then
                    confiscation=confiscation or {item=item,count=math.min(count,victimCount),id=id}
                elseif item.owner.recordId==merchant.recordId then recognized=true end
            end
            seen[item.id]=true
            transfers[#transfers+1]={item=item,count=count,to=buying and player or merchant}
        end
    end
    if #transfers==0 or (data.confiscateOnly and not confiscation) then return false,'Changed' end
    -- The original victim takes only the portion actually stolen from them.
    -- No other basket items, gold, XP or buyback state are committed.
    if confiscation then
        if types.NPC.objectIsInstance(merchant) and not (I.Crimes and I.Crimes.commitCrime) then return false,'Changed' end
        local c=confiscation
        local value=math.max(1,c.item.type.record(c.item).value or 0)*c.count
        settlement=prepareProof(data,{{item=c.item,count=c.count,to=merchant}},0,merchantGold)
        settlement.confiscated={id=c.id,count=c.count,value=value}
        moveAmount(c.item,c.count,merchant)
        return
    end
    if recognized then return false,'Property' end
    -- Validate every source, quantity and destination before the first write.
    -- Compute legal-copy priority while the original inventory is intact.
    local fenced={}
    for id,count in pairs(sold) do
        local total=0
        for _,n in pairs(stolen[id] or {}) do total=total+n end
        local legal=math.max(0,pouch:countOf(id)-total)
        if count>legal and total>0 then fenced[id]=math.min(total,count-legal) end
    end
    inventory(merchant)
    local payout=cash>0 and world.createObject('gold_001',cash) or nil
    settlement=prepareProof(data,transfers,cash,merchantGold)
    settlement.fenced=fenced
    for _,line in ipairs(transfers) do moveAmount(line.item,line.count,line.to) end
    if payout then payout:moveInto(player) end
    for _,part in ipairs(payment) do part.gold:remove(part.count) end
    if cash~=0 then Actor.setBarterGold(merchant,merchantGold-cash) end
end

local function commit(data)
    if not data or data.player~=world.players[1] or not rules.quantity(data.token) then return end
    if lastResult and data.token<=lastResult.token then
        if data.token==lastResult.token then data.player:sendEvent('RequiemTradeResult',lastResult) end
        return
    end
    -- A repeated request while native writes are in flight must do nothing.
    if settlement then return end
    local called,ok,reason=pcall(execute,data)
    if not called then print('[Requiem:Trade] '..tostring(ok)) end
    if settlement then
        core.sendGlobalEvent('RequiemTradeVerify',{token=data.token})
    else
        publish(data.player,data.token,false,called and reason or 'Changed')
    end
end

local function recover(data)
    if data.player~=world.players[1] then return end
    if settlement and settlement.token==data.token then
        core.sendGlobalEvent('RequiemTradeVerify',{token=data.token})
        return
    end
    local result=lastResult and data.token==lastResult.token and lastResult
        or {token=data.token,ok=false,reason='Changed'}
    if not lastResult or data.token>lastResult.token then lastResult=result end
    data.player:sendEvent('RequiemTradeResult',result)
end

return {
    eventHandlers={RequiemTradeOpen=open,RequiemTradeCommit=commit,RequiemTradeRecover=recover,
        RequiemTradeVerify=verify,
        RequiemTradeClose=function(data)
            if session and data.player==session.player and data.session==session.id then session=nil end
        end},
    engineHandlers={
        onSave=function() return {lastResult=lastResult,settlement=settlement} end,
        onLoad=function(data) session=nil;lastResult=data and data.lastResult;settlement=data and data.settlement end,
        onNewGame=function() session=nil;lastResult=nil;settlement=nil end,
    },
}
