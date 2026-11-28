-- Test the real GLOBAL transfer protocol without either extender. Inventory
-- moves retain instance data. Failures and replayed receipts must stay inert.
local events, crimes, dispositions = {},0,0
local deferred, nativeActions, verifyEvents = false, {}, {}
local function synchronizedUpdate()
    local queued=nativeActions;nativeActions={}
    for _,fn in ipairs(queued) do fn() end
end
local types={}
for _,name in ipairs({'Actor','NPC','Creature','Player','Container','Weapon','Armor','Clothing',
        'Book','Potion','Ingredient','Lockpick','Probe','Light','Apparatus','Repair','Miscellaneous'}) do
    local kind={}
    kind.record=function(o) return o.record end
    kind.objectIsInstance=function(o) return o.type==kind end
    types[name]=kind
end
types.Item={isCarriable=function(i) return i.record.carriable~=false end}
types.Actor.isDead=function(o) return o.dead end
types.Actor.hasEquipped=function(_,i) return i.equipped==true end
types.Actor.getBarterGold=function(o) return o.gold end
types.Actor.setBarterGold=function(o,n)
    if deferred then nativeActions[#nativeActions+1]=function() o.gold=n end else o.gold=n end
end
types.NPC.modifyBaseDisposition=function(_,_,n) dispositions=dispositions+n end
types.Player.OFFENSE_TYPE={Theft='theft'}
local cell={isInSameSpace=function(self,o) return self==o.cell end}
local serial=0
local function obj(kind,id,record)
    serial=serial+1
    return {type=kind,id=tostring(serial),recordId=id,record=record or {},owner={},enabled=true,
        cell=cell,isValid=function(o) return not o.deleted end}
end
local function inventory(o)
    if o.inv then return o.inv end
    local contents={}
    local inv={getAll=function() return contents end,isResolved=function() return true end}
    function inv:countOf(id)
        local n=0
        for _,i in ipairs(contents) do if i.recordId==id then n=n+i.count end end
        return n
    end
    function inv:find(id)
        for _,i in ipairs(contents) do if i.recordId==id and i.count>0 then return i end end
    end
    function inv:findAll(id)
        local matching={}
        for _,i in ipairs(contents) do
            if i.recordId==id and i.count>0 then matching[#matching+1]=i end
        end
        return matching
    end
    o.inv=inv;return inv
end
for _,kind in ipairs({types.Player,types.NPC,types.Creature,types.Container}) do kind.inventory=inventory end
local player=obj(types.Player,'player')
function player:sendEvent(k,data) events[#events+1]={k,data} end
local merchant=obj(types.NPC,'seller',{servicesOffered={Barter=true,Weapon=true}})
merchant.gold=250
local function item(kind,id,n,holder,record)
    local i=obj(kind,id,record or {value=10})
    i.count=n
    function i:remove(q) self.count=self.count-q end
    function i:split(q)
        self:remove(q)
        return item(self.type,self.recordId,q,nil,self.record)
    end
    local function move(self,o)
        if self.parentContainer then
            local list=inventory(self.parentContainer):getAll()
            for index,other in ipairs(list) do if other==self then table.remove(list,index);break end end
        end
        self.parentContainer,self.cell=o,nil
        local list=inventory(o):getAll()
        list[#list+1]=self
    end
    function i:moveInto(o)
        if not deferred then move(self,o);return end
        local amount=self.count
        self.count=0
        nativeActions[#nativeActions+1]=function() self.count=amount;move(self,o) end
    end
    if holder then move(i,holder) end
    return i
end
local world={players={player},createObject=function(id,n) return item(types.Miscellaneous,id,n) end}
local stolen={}
local theft={
    getStolenItems=function() return stolen end,
    consumeFenced=function(_,id,count,victim)
        local owners=stolen[id]
        for k,n in pairs(owners) do
            if not victim or k==victim then
                local take=math.min(n,count);count=count-take
                owners[k]=n>take and n-take or nil
            end
        end
        if not next(owners) then stolen[id]=nil end
    end,
}
local I={RequiemTheft=theft,Crimes={commitCrime=function() crimes=crimes+1 end}}
package.loaded['openmw.types']=types
package.loaded['openmw.world']=world
package.loaded['openmw.interfaces']=I
package.loaded['openmw.core']={sendGlobalEvent=function(name,data)
    assert(name=='RequiemTradeVerify');verifyEvents[#verifyEvents+1]=data
end,getGMST=function(key)
    return key=='iBarterSuccessDisposition' and 1 or 'bound test'
end}
package.loaded['scripts.Requiem.daedra_equipment_rules']={isCursed=function(o) return o.cursed==true end}
local global=dofile('scripts/Requiem/trade_global.lua')
local api=global.eventHandlers
local gold=item(types.Miscellaneous,'gold_001',150,player)
local stock=item(types.Weapon,'iron sword',4,merchant)
local playerGear=item(types.Weapon,'steel dagger',8,player,{value=20})
local hidden=item(types.Weapon,'personal spear',1,merchant)
hidden.equipped=true
local chest=obj(types.Container,'stock crate',{weight=90})
chest.owner.recordId='seller'
local chestStock=item(types.Weapon,'hammer',3,chest)
local loose=item(types.Weapon,'shelf axe',2)
loose.owner.recordId='seller'
local private=obj(types.Container,'other crate',{weight=90})
local foreignStock=item(types.Weapon,'spear',1,private)
api.RequiemTradeOpen{player=player,merchant=merchant,session=42,containers={chest,private},loose={loose}}
assert(#events[1][2].items==4)
local function line(i,c) return {item=i,count=c} end
local token=0
deferred=true
local function attempt(buy,sell,balance,perks)
    token=token+1
    local req={player=player,merchant=merchant,session=42,token=token,buying=buy or {},selling=sell or {},
        balance=balance or 0,perks=perks or {}}
    api.RequiemTradeCommit(req)
    if #verifyEvents>0 then
        assert(events[#events][1]~='RequiemTradeResult' or events[#events][2].token~=token,
            'Submission was acknowledged before the engine settled it')
        api.RequiemTradeCommit(req)
        assert(#verifyEvents==1,'Repeated commit before confirmation restaged transfers')
        synchronizedUpdate()
        api.RequiemTradeVerify(table.remove(verifyEvents,1))
    end
    return events[#events][2],req
end
-- Mixed basket from three different stock sources; only one net gold move.
local ok,request=attempt({line(stock,2),line(chestStock,1),line(loose,1)},{line(playerGear,1)},-30)
assert(ok.ok and stock.count==2 and chestStock.count==2 and loose.count==1 and playerGear.count==7)
assert(inventory(player):countOf('hammer')==1 and inventory(merchant):countOf('steel dagger')==1)
assert(gold.count==120 and merchant.gold==280 and dispositions==1)
api.RequiemTradeCommit(request)
assert(events[#events][2].ok and gold.count==120 and merchant.gold==280 and dispositions==1)
local function refused(buy,sell,balance,key)
    local before={gold.count,merchant.gold,stock.count,playerGear.count}
    local response=attempt(buy,sell,balance)
    assert(not response.ok and response.reason==(key or 'Changed'),tostring(response.reason))
    assert(gold.count==before[1] and merchant.gold==before[2] and stock.count==before[3]
        and playerGear.count==before[4], 'Rejected offer mutated a valid line or gold')
end
refused({line(stock,1),line(foreignStock,1)})
refused({line(stock,1),line(stock,1)})
refused({line(stock,9)})
refused({line(hidden,1)})
refused({line(stock,1)},nil,-1000,'FundsPlayer')
refused(nil,{line(playerGear,1)},500,'FundsMerchant')
merchant.gold=2147483647
refused({line(stock,1)},nil,-1,'Changed')
merchant.gold=280
chest.owner.recordId='someone else';refused({line(chestStock,1)})
playerGear.cursed=true;refused(nil,{line(playerGear,1)});playerGear.cursed=false
stolen['steel dagger']={other=4}
refused(nil,{line(playerGear,1)})
-- Of seven held, three are legal. Fencing four consumes one stolen copy.
ok=attempt(nil,{line(playerGear,4)},30,{fencing=true})
assert(ok.ok and playerGear.count==3 and stolen['steel dagger'].other==3)
assert(merchant.gold==250 and inventory(player):countOf('gold_001')==150 and dispositions==2)
stolen['steel dagger']={seller=1,other=2}
local property=item(types.Weapon,'marked blade',1,player)
property.owner.recordId='seller'
local confiscated,duplicate=attempt({line(stock,1)},{line(property,1),line(playerGear,2)},-20,{fencing=true})
assert(not confiscated.ok and confiscated.reason=='Property')
assert(playerGear.count==2 and stock.count==2 and merchant.gold==250 and crimes==1)
assert(property.parentContainer==player and property.count==1)
assert(not stolen['steel dagger'].seller and stolen['steel dagger'].other==2)
global.engineHandlers.onLoad(global.engineHandlers.onSave())
api.RequiemTradeCommit(duplicate);assert(crimes==1 and playerGear.count==2)
api.RequiemTradeRecover{player=player,token=token+1}
assert(not events[#events][2].ok)
print('PASS: owned trade, merchant/chest/loose stock, funds, late invalid/equipped/cursed/stolen goods, fencing legal-copy priority, original-victim confiscation and current-save duplicate receipts')

-- Now drive the real personal Barter host and the existing economy owner
-- together through queued requests, its filtered mode and saved receipts.
local report=print
local modes,callbacks={'Dialogue'},{}
local queuedMask, maskCount, inventoryMasked=nil,0,false
I.UI={getMode=function() return modes[#modes] end,modes=modes,
    isWindowVisible=function(id) assert(id=='Inventory');return not inventoryMasked end,
    registerWindow=function(id,show,hide)
        assert(id=='Trade' and not callbacks.show);callbacks.show=show;callbacks.hide=hide
    end,
    removeMode=function(id)
        assert(id=='Barter' and modes[#modes]=='Barter');table.remove(modes);callbacks.hide()
    end,
    addMode=function(id,args)
        assert(id=='Barter' and modes[#modes]==id and args.target:isValid())
        if not args.windows then inventoryMasked=false;queuedMask=nil;return end
        assert(#args.windows==1 and args.windows[1]=='Trade' and not queuedMask)
        queuedMask=args.target;maskCount=maskCount+1
    end}
local perks={}
I.RequiemPerks={getSpeechcraftStatus=function() return perks end}
local xp=0
I.RequiemLeveling={getSkillBase=function() return 25 end,addSkillUseXp=function(_,n) xp=xp+n;return true,n end}
local outgoing={}
local core=package.loaded['openmw.core']
core.l10n=function(domain)
    assert(domain~='InventoryExtender' and domain~='MagicWindowExtender')
    return function(key,args)
        if key=='InBasket' then return key..' '..args.count end
        if key=='Pay' or key=='Receive' then return key..' '..args.amount end
        if key=='FundsQuestion' then return key..' '..args.amount..' / '..args.gold end
        if key=='SellForGold' then return key..' '..args.gold end
        return key
    end
end
local gameTime=0
core.getGameTime=function() return gameTime end
core.sendGlobalEvent=function(name,data) outgoing[#outgoing+1]={name,data} end
player.object=player
types.Actor.inventory=inventory
package.loaded['openmw.self']=player
package.loaded['openmw.ui']={showMessage=function() end}
package.loaded['openmw.async']={}
package.loaded['openmw.nearby']={items={loose},containers={chest}}
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
package.loaded['scripts.Requiem.pure_bonuses']={effectMagnitude=function()return 0 end}
package.loaded['scripts.Requiem.equipment_stats']={getRequiemValue=function(i)return i.record.value end}
package.loaded['scripts.Requiem.spell_buying_rules']={}
package.loaded['scripts.Requiem.inventory_catalog']={detail=function(item)return item.recordId end}
local spec,shown,showCount,confirmation=nil,false,0,nil
local function answerFunds(accepted)
    local question=assert(confirmation)
    confirmation=nil
    if accepted then question.accept() else question.cancel() end
    return question
end
package.loaded['scripts.Requiem.loadout_window_view']={new=function(s)
    spec=s;return {isOpen=function() return shown end,hide=function()
            shown=false;if confirmation then answerFunds(false) end
        end,
        show=function()shown=true;showCount=showCount+1 end,refresh=function()end,onFrame=function()end,
        onKeyPress=function()end,onMouseWheel=function()end,
        confirm=function(options,accept,cancel)
            assert(not confirmation)
            confirmation={options=options,accept=accept,cancel=cancel}
            return true
        end}
end}
local economy=dofile('scripts/Requiem/economy_barter_probe.lua')
I.RequiemEconomyTrade=economy.interface
local sounds={}
package.loaded['scripts.Requiem.inventory_sounds']={play=function(id) sounds[#sounds+1]=id end}
I.InventoryExtender={}
local fallback=dofile('scripts/Requiem/trade_player.lua')
fallback.engineHandlers.onInit();fallback.engineHandlers.onFrame(0)
assert(not callbacks.show,'Existing window extender lost its Barter')
I.InventoryExtender=nil
local host=dofile('scripts/Requiem/trade_player.lua')
local frame=host.engineHandlers.onFrame
global.engineHandlers.onNewGame()
chest.owner.recordId=merchant.recordId
events={}
local function route()
    synchronizedUpdate()
    local sent=outgoing;outgoing={}
    for _,event in ipairs(sent) do
        local handler=api[event[1]]
        if handler then handler(event[2]) end
    end
    local replies=events;events={}
    for _,event in ipairs(replies) do
        local a,b=host.eventHandlers[event[1]],economy.eventHandlers[event[1]]
        if a then a(event[2]) end
        if b then b(event[2]) end
    end
    return replies
end
-- A loaded character can enter the service before our first personal frame.
host.engineHandlers.onLoad(nil)
assert(callbacks.show)
host.engineHandlers.onInit()
modes[#modes+1]='Barter';callbacks.show(merchant)
local function stockRequests()
    local count=0
    for _,event in ipairs(outgoing) do if event[1]=='RequiemTradeOpen' then count=count+1 end end
    return count
end
assert(shown and queuedMask==merchant and stockRequests()==1)
-- Synchronization applies the mask against the same top mode. Its second
-- notification must not create another inventory request or a mask loop.
local function applyMask()
    local target=assert(queuedMask)
    queuedMask=nil;inventoryMasked=true;callbacks.hide();callbacks.show(target)
end
applyMask()
assert(shown and showCount==1 and maskCount==1 and not queuedMask and stockRequests()==1)
assert(#modes==2 and modes[1]=='Dialogue')
frame(0);route()
assert(shown and spec.active())
assert(#spec.panes==2 and spec.panes[1].id=='sell' and spec.panes[2].id=='buy' and spec.initialPane=='buy')
merchant.record.name='Arrille'
assert(spec.panes[2].label()=='Arrille')
local function rowFor(pane,object)
    for _,row in ipairs(spec.rows(pane)) do if row.item==object then return row end end
end
local function onlyStandardOffer(enabled)
    local actions=spec.offerActions()
    assert(#actions==1 and actions[1].label=='Offer' and actions[1].enabled==enabled)
    return actions[1]
end
assert(not rowFor('buy',hidden) and not rowFor('buy',foreignStock) and not rowFor('buy',playerGear))
assert(rowFor('buy',chestStock) and rowFor('buy',loose) and not rowFor('sell',stock))
local potion=item(types.Potion,'simple potion',1,player,{value=10})
assert(not rowFor('sell',playerGear) and not rowFor('sell',potion) and not rowFor('sell',gold))
assert(rowFor('sell',inventory(player):find('hammer')) and spec.offerStatus()=='EmptyOffer')
onlyStandardOffer(false)
perks.merchant=true;perks.fencing=true
local sale=rowFor('sell',playerGear)
assert(sale.count==2 and rowFor('sell',potion) and not rowFor('sell',gold))
local addSale=spec.actions(sale)[1]
assert(addSale.label=='Sell' and addSale.quantity==2)
addSale.run(3)
assert(not rowFor('buy',playerGear),'overlarge quantity must not change the basket')
addSale.run(2)
local incomingSale=rowFor('buy',playerGear)
assert(incomingSale.count==2 and incomingSale.offerCount==2 and incomingSale.subtitle=='InBasket 2')
assert(incomingSale.id~=sale.id and not rowFor('sell',playerGear))
assert(playerGear.parentContainer==player and playerGear.count==2,'a pending sale does not change inventory')
local undo=spec.actions(incomingSale)[1]
assert(undo.label=='Return' and undo.quantity==2)
undo.run(1)
undo.run(1)
assert(rowFor('sell',playerGear).count==1 and rowFor('buy',playerGear).offerCount==1,
    'a stale return must not withdraw a second copy')
-- A stale action must not re-add stolen stock after a change of permission.
local stale=spec.actions(rowFor('sell',playerGear))[1]
perks.fencing=false
stale.run(1)
assert(not rowFor('sell',playerGear) and not spec.offerActions()[1].enabled)
assert(not rowFor('buy',playerGear))
perks.fencing=true
local entry=rowFor('buy',stock)
assert(entry.detail():find('Price',1,true) and entry.detail():find(stock.recordId,1,true))
local buy=spec.actions(entry)[1]
assert(buy.label=='Buy' and buy.quantity==2)
local initialSounds=#sounds
buy.run(1)
buy.run(1)
assert(#sounds==initialSounds+1 and sounds[#sounds]==stock.recordId)
assert(rowFor('buy',stock).count==1 and not rowFor('buy',stock).offerCount)
local incomingBuy=rowFor('sell',stock)
assert(incomingBuy.offerCount==1 and incomingBuy.count==1 and incomingBuy.subtitle=='InBasket 1')
assert(stock.parentContainer==merchant and stock.count==entry.count)
spec.actions(rowFor('sell',playerGear))[1].run(1)
assert(rowFor('sell',playerGear).count==1 and rowFor('buy',playerGear).offerCount==1)
assert(spec.offerActions()[1].enabled)
spec.actions(rowFor('buy',playerGear))[1].run(1)
assert(not rowFor('buy',playerGear) and rowFor('sell',playerGear).count==2)
local extra=spec.actions(rowFor('buy',chestStock))[1]
extra.run(extra.quantity)
assert(not rowFor('buy',chestStock) and rowFor('sell',chestStock).offerOrder>incomingBuy.offerOrder)
local returnExtra=spec.actions(rowFor('sell',chestStock))[1]
returnExtra.run(returnExtra.quantity)
assert(not rowFor('sell',chestStock) and rowFor('buy',chestStock).count==extra.quantity)
onlyStandardOffer(true)
perks.haggling=true
local initialPrice=spec.offerStatus()
assert(initialPrice:match('^Pay %d+') and spec.status()=='MerchantGold')
local footer=spec.offerActions()
assert(footer[2].label=='-1' and footer[3].label=='+1' and footer[4].label=='-10' and footer[5].label=='+10')
assert(#footer==6 and footer[6].label=='Maximum')
footer[2].run()
assert(spec.offerStatus()~=initialPrice)
footer[3].run()
assert(spec.offerStatus()==initialPrice)
local before, oldMerchant=inventory(player):countOf('gold_001'),merchant.gold
perks.haggling=false
local offer=onlyStandardOffer(true)
offer.run();offer.run()
assert(xp==0 and not spec.offerActions()[1].enabled and spec.offerStatus()=='Settling')
local savedPlayer=host.engineHandlers.onSave()
local savedEconomy=economy.engineHandlers.onSave()
assert(savedPlayer.pending==savedEconomy.ownedReceipt and savedPlayer.pending~=nil)
local beforeSettlement=#sounds
local premature=route()
assert(#sounds==beforeSettlement)
assert(xp==0 and #premature==0, 'Queued engine writes must not award trade XP')
local checkpoint=global.engineHandlers.onSave()
assert(checkpoint.settlement and not checkpoint.lastResult)
local replies=route()
assert(#sounds==beforeSettlement+1 and sounds[#sounds]=='gold_001')
assert(xp>0 and inventory(player):countOf('gold_001')<before and merchant.gold>oldMerchant)
assert(modes[#modes]=='Dialogue' and not shown and not inventoryMasked)
local initialXp=xp
for _,event in ipairs(replies) do
    if event[1]=='RequiemTradeResult' then economy.eventHandlers.RequiemTradeResult(event[2]) end
end
assert(xp==initialXp and not economy.engineHandlers.onSave().ownedReceipt)
-- Snapshot after the preceding GLOBAL settlement but before its PLAYER
-- acknowledgement. Replaying this save must award its pending consequences
-- exactly once, without repeating changes to the already settled balances.
local durable=global.engineHandlers.onSave()
local finalGold=inventory(player):countOf('gold_001')
xp=0;events={};outgoing={}
global.engineHandlers.onLoad(durable)
economy.engineHandlers.onLoad(savedEconomy)
host.engineHandlers.onLoad(savedPlayer);frame(0);route()
assert(xp==initialXp and not economy.engineHandlers.onSave().ownedReceipt)
assert(inventory(player):countOf('gold_001')==finalGold)
-- A save between native writes and receipt verification can resume its proof.
xp=0;events={};outgoing={}
global.engineHandlers.onLoad(checkpoint);economy.engineHandlers.onLoad(savedEconomy)
host.engineHandlers.onLoad(savedPlayer);frame(0);route();route()
assert(xp==initialXp and inventory(player):countOf('gold_001')==finalGold)
-- A missing destination write is terminal and cannot award XP or be replayed.
global.engineHandlers.onLoad(checkpoint)
local lost=inventory(player):find('iron sword');assert(lost)
lost.count=lost.count-1
events={};api.RequiemTradeVerify{token=checkpoint.settlement.token}
local failed=events[#events][2]
assert(not failed.ok and failed.reason=='Unconfirmed')
api.RequiemTradeRecover{player=player,token=failed.token}
assert(not events[#events][2].ok and #nativeActions==0)
-- A second merchant and quick close/reopen before another frame use fresh
-- baskets. An invalid service target must leave the underlying Dialogue.
economy.engineHandlers.onLoad(nil);host.engineHandlers.onLoad(nil)
local other=obj(types.NPC,'second seller',{name='Second',servicesOffered={Barter=true,Weapon=true}})
other.gold=45
local secondStock=item(types.Miscellaneous,'buyback test goods',2,merchant)
local otherStock=item(types.Miscellaneous,'buyback test goods',2,chest)
modes[#modes+1]='Barter';callbacks.show(other);applyMask();route()
assert(shown and spec.panes[2].label()=='Second' and spec.offerStatus()=='EmptyOffer')
spec.close()
assert(not inventoryMasked and not shown and #modes==1)
modes[#modes+1]='Barter';callbacks.show(merchant);applyMask();route()
assert(shown and spec.panes[2].label()=='Arrille' and spec.offerStatus()=='EmptyOffer')
buy.run(1)
assert(not rowFor('sell',stock),'an action retained from an earlier trade cannot edit a new basket')
-- Two distinct stock sources share one remaining allowance for this record.
local acquired=I.RequiemEconomyTrade.getMerchantAcquiredCount
I.RequiemEconomyTrade.getMerchantAcquiredCount=function(owner,id)
    if owner==merchant and id==secondStock.recordId then return 3 end
    return acquired(owner,id)
end
local secondAction=spec.actions(rowFor('buy',secondStock))[1]
local otherAction=spec.actions(rowFor('buy',otherStock))[1]
secondAction.run(2)
otherAction.run(2)
assert(rowFor('sell',secondStock).count==2 and not rowFor('sell',otherStock))
local last=spec.actions(rowFor('buy',otherStock))[1]
assert(last.quantity==1)
last.run(1)
assert(rowFor('sell',otherStock).count==1 and not rowFor('buy',otherStock))
assert(rowFor('sell',secondStock).id~=rowFor('sell',otherStock).id)
spec.actions(rowFor('sell',secondStock))[1].run(2)
spec.actions(rowFor('sell',otherStock))[1].run(1)
I.RequiemEconomyTrade.getMerchantAcquiredCount=acquired
local cancel=spec.actions(rowFor('buy',stock))[1]
cancel.run(cancel.quantity)
assert(rowFor('sell',stock) and not rowFor('buy',stock))
local openings=showCount
inventoryMasked=false;callbacks.hide();callbacks.show(merchant);applyMask()
assert(inventoryMasked and showCount==openings)
spec.close()
assert(stock.parentContainer==merchant and stock.count==cancel.quantity and inventory(player):countOf('gold_001')==finalGold,
    'closing the editable offer leaves the real goods and gold in place')
modes[#modes+1]='Barter';callbacks.show(chest)
assert(not shown and not queuedMask and #modes==1 and modes[1]=='Dialogue')
-- An insult locks only manual offers at this counter. Standard trade and
-- negotiations at another counter remain available throughout the cooldown.
global.engineHandlers.onNewGame()
local function openShop(target)
    modes[#modes+1]='Barter';callbacks.show(target);applyMask();route()
end
perks.haggling=true
openShop(merchant)
local hammer=inventory(player):find('hammer')
spec.actions(rowFor('sell',hammer))[1].run(1)
local sellPrice=assert(tonumber(spec.offerStatus():match('^Receive (%d+)$')))
local beforeSale=inventory(player):countOf('gold_001')
local controls=spec.offerActions()
controls[6].run()
assert(spec.offerStatus()=='Receive '..merchant.gold)
controls[1].run()
local standard=onlyStandardOffer(true)
assert(shown and rowFor('buy',hammer).offerCount==1)
controls[3].run()
controls[6].run()
assert(spec.offerStatus()=='Receive '..sellPrice, 'a late price click changed a locked offer')
standard.run();route();route()
assert(not shown and hammer.parentContainer==merchant and inventory(player):countOf('gold_001')==beforeSale+sellPrice)
openShop(other)
assert(#spec.offerActions()==6)
spec.close()
local creeper=obj(types.Creature,'scamp_creeper',{servicesOffered={Barter=true,Weapon=true}})
openShop(creeper)
onlyStandardOffer(false)
spec.close()
openShop(merchant)
local lockDuration=require('scripts.Requiem.balance_config').economy.trade.insultLockHours*3600
gameTime=lockDuration-1
onlyStandardOffer(false)
gameTime=lockDuration
assert(#spec.offerActions()==6, 'haggle controls did not return when this merchant forgave the insult')
spec.close()
modes[#modes+1]='Barter';callbacks.show(other);applyMask()
other.deleted=true;frame(0)
assert(not shown and not queuedMask and #modes==1 and modes[1]=='Dialogue',
    'An invalidated merchant must close without passing the dead reference back to the engine')
-- Consent to a capped payout follows accepted terms, never bypasses haggling.
do
    local cashSeller=obj(types.NPC,'cash seller',{name='Cash seller',servicesOffered={Barter=true,Weapon=true}})
    cashSeller.gold=5
    local function offerItem(id,value)
        local goods=item(types.Weapon,id,1,player,{value=value})
        spec.actions(assert(rowFor('sell',goods)))[1].run(1)
        local price=assert(tonumber(spec.offerStatus():match('^Receive (%d+)$')))
        assert(price>cashSeller.gold)
        return goods,price
    end
    local function commits()
        local n=0
        for _,event in ipairs(outgoing) do if event[1]=='RequiemTradeCommit' then n=n+1 end end
        return n
    end
    perks.haggling=false
    openShop(cashSeller)
    local goods,price=offerItem('pricey blade',2000)
    local cashBefore,xpBefore=inventory(player):countOf('gold_001'),xp
    local offer=onlyStandardOffer(true)
    offer.run();offer.run()
    local question=assert(confirmation)
    assert(question.options.message=='FundsQuestion '..price..' / 5')
    assert(question.options.confirmLabel=='SellForGold 5' and question.options.cancelLabel=='CancelSale')
    assert(commits()==0 and xp==xpBefore and goods.parentContainer==player and cashSeller.gold==5)
    assert(not host.engineHandlers.onSave().pending and not economy.engineHandlers.onSave().ownedReceipt)
    assert(not economy.engineHandlers.onSave().tradeXp,'unsubmitted consent leaked queued XP into the save')
    answerFunds(false)
    question.accept()
    assert(commits()==0 and not confirmation and xp==xpBefore and goods.parentContainer==player)
    onlyStandardOffer(true).run()
    local accepted=answerFunds(true)
    assert(commits()==1 and inventory(player):countOf('gold_001')==cashBefore)
    local commit=outgoing[#outgoing][2]
    assert(commit.balance==5 and commit.expectedMerchantGold==5)
    assert(host.engineHandlers.onSave().pending==economy.engineHandlers.onSave().ownedReceipt)
    route();assert(xp==xpBefore,'consent alone awarded trade XP before synchronized settlement')
    route()
    assert(not shown and goods.parentContainer==cashSeller and cashSeller.gold==0)
    assert(inventory(player):countOf('gold_001')==cashBefore+5 and xp>xpBefore)
    accepted.accept();route()
    assert(inventory(player):countOf('gold_001')==cashBefore+5)

    -- A changed purse invalidates consent on both sides of the event boundary.
    cashSeller.gold=3;openShop(cashSeller)
    local changed=offerItem('changed purse blade',2000)
    onlyStandardOffer(true).run();cashSeller.gold=4;answerFunds(true)
    assert(not confirmation and commits()==0 and changed.parentContainer==player)
    onlyStandardOffer(true).run();answerFunds(true)
    cashSeller.gold=2
    route()
    assert(changed.parentContainer==player and cashSeller.gold==2)
    frame(0);route();spec.close()

    -- Zero coins still requires an explicit choice and never creates gold.
    cashSeller.gold=0;openShop(cashSeller)
    local gift=offerItem('zero gold blade',2000)
    local zeroBefore=inventory(player):countOf('gold_001')
    onlyStandardOffer(true).run()
    assert(confirmation.options.confirmLabel=='SellForGold 0')
    answerFunds(true);route();route()
    assert(gift.parentContainer==cashSeller and inventory(player):countOf('gold_001')==zeroBefore)

    -- Cap the net payout for a mixed basket, while transferring both sides.
    cashSeller.gold=3
    local purchase=item(types.Weapon,'mixed purchase',1,cashSeller,{value=10})
    openShop(cashSeller)
    local mixed=offerItem('mixed sale blade',2000)
    spec.actions(assert(rowFor('buy',purchase)))[1].run(1)
    local mixedBefore=inventory(player):countOf('gold_001')
    onlyStandardOffer(true).run();answerFunds(true);route();route()
    assert(mixed.parentContainer==cashSeller and purchase.parentContainer==player and cashSeller.gold==0)
    assert(inventory(player):countOf('gold_001')==mixedBefore+3)

    -- Accepted negotiated terms can also be capped; excessive ones cannot.
    cashSeller.gold=1;perks.haggling=true;openShop(cashSeller)
    local fair=offerItem('fair negotiated blade',2000)
    local controls=spec.offerActions()
    controls[3].run();controls[1].run()
    assert(confirmation and commits()==0)
    answerFunds(true);route();route()
    assert(fair.parentContainer==cashSeller and cashSeller.gold==0)
    cashSeller.gold=1;openShop(cashSeller)
    local rude=offerItem('rude negotiated blade',10)
    controls=spec.offerActions();controls[5].run();controls[1].run()
    assert(not confirmation and commits()==0 and rude.parentContainer==player and cashSeller.gold==1,
        'insufficient funds bypassed the merchant\'s refusal of an inflated offer')
    spec.close()

    -- A new counter has no insult lock. Closing or loading drops the question.
    perks.haggling=false
    local fresh=obj(types.NPC,'fresh cash seller',{name='Fresh seller',servicesOffered={Barter=true,Weapon=true}})
    fresh.gold=1;openShop(fresh)
    local unsubmitted=item(types.Weapon,'unsubmitted blade',1,player,{value=2000})
    spec.actions(assert(rowFor('sell',unsubmitted)))[1].run(1)
    onlyStandardOffer(true).run()
    local stale=assert(confirmation)
    local savedHost,savedAccount=host.engineHandlers.onSave(),economy.engineHandlers.onSave()
    spec.close();stale.accept()
    assert(not shown and not confirmation and commits()==0 and unsubmitted.parentContainer==player)
    economy.engineHandlers.onLoad(savedAccount);host.engineHandlers.onLoad(savedHost)
    frame(0);route()
    assert(not shown and commits()==0 and not economy.engineHandlers.onSave().ownedReceipt)
end
report('PASS: side-by-side Barter, accepted-before-consent capped payouts, cancel/stale/zero purses, rejected overoffers, confirmed XP and transient consent on save/load')
