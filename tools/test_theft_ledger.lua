-- Verify the GLOBAL owner with real current-save payload, queued native pickups
-- and consumptions. The guard-specific handoff has its own fixture.
local handlers = {}
local player = {id='p',recordId='player',isValid=function() return true end}
local counts, messages, globals = {}, {}, {}
function player:sendEvent(name, data) assert(name=='RequiemTheftSnapshot'); messages[#messages+1]=data end
local types = {Player={objectIsInstance=function(obj) return obj==player end},
    Actor={objectIsInstance=function(o)return o==player or o.npc end,inventory=function() return {countOf=function(_,key) return counts[key] or 0 end} end,
        isDead=function(obj) return obj.dead end},
    NPC={getFactionRank=function() return 2 end}}
for _,name in ipairs({'Weapon','Armor','Clothing','Potion','Ingredient','Miscellaneous','Book',
    'Apparatus','Lockpick','Probe','Repair','Light'}) do types[name]={} end
types.Book.objectIsInstance=function(obj) return obj.type==types.Book end
types.Item={isCarriable=function() return true end}
local I={Activation={addHandlerForType=function(kind,fn) handlers[kind]=fn end}}
local world={mwscript={getGlobalVariables=function() return globals end},activeActors={}}
package.loaded['openmw.core']={}
package.loaded['openmw.types']=types
package.loaded['openmw.interfaces']=I
package.loaded['openmw.world']=world
package.loaded['scripts.Requiem.theft_confiscation']={new=function()
    return {begin=function() end,response=function() end,update=function() end,save=function() return {} end,load=function() end}
end}
local script=dofile('scripts/Requiem/theft_global.lua')
local api, update=script.interface,script.engineHandlers.onUpdate
local function source(id,victim,n,kind)
    return {id=tostring({}),recordId=id,owner={recordId=victim},count=n,type=kind or types.Weapon,
        isValid=function() return true end}
end
local first=source('iron dagger','arrille',2)
local second=source('iron dagger','ra\'virr',1)
handlers[types.Weapon](first,player); handlers[types.Weapon](second,player)
assert(not next(api.getStolenItems(player)))
first.count,second.count,counts['iron dagger']=0,0,3
update();update()
local held=api.getStolenItems(player)
assert(held['iron dagger'].arrille==2 and held['iron dagger']["ra'virr"]==1)
-- Native ActionTake into a new stack rebinds the source reference to the
-- player's inventory and clears its owner. Retain the pre-activation victim.
local arrow=source('iron arrow','arrille',1)
handlers[types.Weapon](arrow,player)
arrow.parentContainer,arrow.owner.recordId,counts['iron arrow']=player,nil,1
update();update()
assert(api.getStolenItems(player)['iron arrow'].arrille==1)
-- A simultaneous gain of the same record cannot prove that this particular
-- world reference went into the player's bag.
local loose=source('silver arrow','arrille',1)
handlers[types.Weapon](loose,player)
counts['silver arrow']=1;update()
loose.parentContainer={};update();update()
assert(not api.getStolenItems(player)['silver arrow'])
held['iron dagger'].arrille=90;messages[#messages]['iron dagger'].arrille=80
assert(api.getStolenItems(player)['iron dagger'].arrille==2)
assert(api.consumeFenced(player,'iron dagger',8,"ra'virr")==1)
assert(api.consumeFenced(player,'iron dagger',1)==1)
assert(api.getStolenItems(player)['iron dagger'].arrille==1)
assert(not api.record(player,'gold_001','arrille',5))
local book=source('book','arrille',1,types.Book)
handlers[types.Book](book,player)
script.eventHandlers.RequiemTheftContainerMode({player=player,newMode='Book',target=book})
for _=1,5 do update() end
assert(#script.engineHandlers.onSave().pending==1)
script.eventHandlers.RequiemTheftContainerMode({player=player,oldMode='Book'})
assert(not api.getStolenItems(player).book)
handlers[types.Book](book,player) -- A scripted activation never opened a reading window.
for _=1,5 do update() end
assert(#script.engineHandlers.onSave().pending==0)
local obj=source('scroll',nil,1)
obj.owner.factionId='mages guild';obj.owner.factionRank=3
assert(api.victimFor(player,obj)=='mages guild')
obj.owner.factionRank=2;assert(not api.victimFor(player,obj))
obj.owner.recordId='owner';obj.globalVariable='property_released';globals.property_released=1
assert(not api.victimFor(player,obj))
globals.property_released=0;world.activeActors={{recordId='owner',dead=true}}
assert(not api.victimFor(player,obj))
local saved=script.engineHandlers.onSave()
script.engineHandlers.onLoad(nil);assert(not next(api.getStolenItems(player)))
script.engineHandlers.onLoad(saved);assert(api.getStolenItems(player)['iron dagger'].arrille==1)
print('PASS: Requiem theft ownership, paired pickups, detached snapshots, victim-specific returns, faction/quest releases and current save')

-- The real receipt handlers run without a simulation update while a menu is
-- paused. Model moveInto as immediate removal followed by a synchronized add.
local stock, queue, crimes = {}, {}, {}
types.Container={objectIsInstance=function(o)return o.type==types.Container end,
    inventory=function() return {countOf=function(_,id)return stock[id] or 0 end} end}
types.Miscellaneous.record=function(item) return {value=item.value} end
types.Item.itemData=function(item)return {soul=item.soul} end
types.Creature={records={rat={soulValue=100}}}
types.Weapon.record=function(item) return {value=item.value} end
types.Potion.record=function(item)return item.potion end
types.Player.OFFENSE_TYPE={Theft=2}
types.NPC.objectIsInstance=function(o)return o.npc end
local core=package.loaded['openmw.core']
core.sendGlobalEvent=function(name,b)assert(name=='RequiemChestTheftReceipt');queue[#queue+1]=b end
core.getGMST=function(id)assert(id=='iAlchemyMod');return 2 end
core.magic={RANGE={Target=2}}
I.Crimes={commitCrime=function()error('verified receipts must not roll native detection')end}
package.loaded['scripts.Requiem.theft_crime']={
    commit=function(id,value,victim,faction)
        assert(id);crimes[#crimes+1]={arg=value,victim=victim,faction=faction}
    end,cancel=function()end,update=function()end,save=function()return {}end,load=function()end}
local chest=source('crate','arrille',1)
chest.type=types.Container
local owner=source('arrille',nil,1);owner.npc=true
world.activeActors={owner}
local receiptSerial=0
local function take(id,n,kind,value)
    local it=source(id,nil,n,kind); it.value=value
    receiptSerial=receiptSerial+1
    local ticket=api.prepareChestWithdrawal(player,chest,it,n,'fixture:'..receiptSerial)
    assert(ticket)
    stock[id]=stock[id]-n
    api.trackChestWithdrawal(ticket)
    api.trackChestWithdrawal(ticket) -- duplicate submission of the same receipt
    return ticket
end
local function confirm()
    local events=queue;queue={}
    for _,b in ipairs(events) do script.eventHandlers.RequiemChestTheftReceipt(b) end
end
stock.bolt,counts.bolt=5,2
take('bolt',1,types.Weapon,3);take('bolt',3,types.Weapon,3)
assert(#queue==1 and #crimes==0 and not api.getStolenItems(player).bolt)
assert(api.beforeReplacement(player,'bolt')==2 and #crimes==0)
counts.bolt=6
local saved=script.engineHandlers.onSave()
script.engineHandlers.onLoad(saved)
confirm()
assert(#crimes==2 and crimes[1].arg+crimes[2].arg==12
    and math.min(crimes[1].arg,crimes[2].arg)==3 and crimes[1].victim==owner and crimes[2].victim==owner)
assert(api.getStolenItems(player).bolt.arrille==4)
-- A failed deferred add or a late bag increase cannot generate a crime.
stock.bolt=2;take('bolt',2,types.Weapon,3);confirm()
counts.bolt=8;confirm()
assert(#crimes==2 and api.getStolenItems(player).bolt.arrille==4)
-- Coins normalize to gold_001 in the bag, are valued per coin, and carry no claim.
stock.gold_025=5
take('gold_025',3,types.Miscellaneous,25);counts.gold_001=3;confirm()
assert(#crimes==3 and crimes[3].arg==3 and not api.getStolenItems(player).gold_025)
local sword=source('sword',nil,1);sword.value=40
chest.owner={factionId='blades',factionRank=2}
assert(not api.prepareChestWithdrawal(player,chest,sword,1))
chest.owner.factionRank=3;stock.sword=2
take('sword',1,types.Weapon,40);counts.sword=1;confirm()
assert(crimes[4].faction=='blades' and not crimes[4].victim and api.getStolenItems(player).sword.blades==1)
chest.globalVariable='permitted';globals.permitted=1
assert(not api.prepareChestWithdrawal(player,chest,sword,1))
chest.owner={};chest.recordId='stolen_goods'
take('sword',1,types.Weapon,40);counts.sword=2;confirm()
assert(crimes[5].arg==40 and not crimes[5].victim and not crimes[5].faction)
assert(api.getStolenItems(player).sword.stolen_goods==1)
chest.owner={recordId='player'};chest.recordId='ordinary'
assert(not api.prepareChestWithdrawal(player,chest,sword,1))
chest.owner.recordId='arrille';globals.permitted=0;owner.dead=true
stock.axe=1;take('axe',1,types.Weapon,5);counts.axe=1;confirm()
assert(crimes[6].victim==owner and not api.getStolenItems(player).axe)
owner.dead=false
local gem=source('misc_soulgem_azura',nil,1,types.Miscellaneous);gem.value=35;gem.soul='rat'
assert(api.prepareChestWithdrawal(player,chest,gem,1).value==335)
local potion=source('potion',nil,1,types.Potion)
potion.potion={value=0,isAutocalc=true,effects={{magnitudeMin=10,magnitudeMax=10,duration=8,
    effect={hasMagnitude=true,hasDuration=true,baseCost=4},area=0,range=2}}}
assert(api.prepareChestWithdrawal(player,chest,potion,1).value==97)
print('PASS: owned chest quantities, confirmed paused/failed/saved/duplicate transfer, owner/faction/permission/evidence/dead owner, gold, soul and potion crime values')
