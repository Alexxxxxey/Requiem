-- Native inventory movement is external. Exercise the real read-only observer
-- with matched partial splits, stack merges, Take All and unrelated changes.
local activate, now = nil,0
local ledger={}
local player={id='p',kind='player',enabled=true,stock={}}
local chest={id='c',kind='chest',enabled=true,victim='owner',stock={}}
local corpse={id='corpse',kind='npc',enabled=true,victim='npc',stock={}}
local cell={};function cell:isInSameSpace(obj) return obj.cell==self end
for _,o in ipairs({player,chest,corpse}) do o.cell=cell;function o:isValid()return true end end
local function inventory(actor) return {
    getAll=function() return actor.stock end,
    resolve=function() error('observer must never materialize stock') end,
} end
local types={Player={objectIsInstance=function(o)return o.kind=='player'end},
    Actor={inventory=inventory}, Container={objectIsInstance=function(o)return o.kind=='chest'end,content=inventory},
    Item={itemData=function(o)return {soul=o.soul,condition=o.condition,enchantmentCharge=o.charge} end}}
local I={Activation={addHandlerForType=function(t,fn) assert(t==types.Container);activate=fn end},
    RequiemTheft={victimFor=function(p,o)assert(p==player);return o.victim end,
        record=function(p,id,victim,count)
            assert(p==player and victim==chest.victim and count>0)
            ledger[id]=(ledger[id] or 0)+count
        end},
    Crimes={commitCrime=function()error('native already handles crime')end}}
package.loaded['openmw.interfaces']=I
package.loaded['openmw.types']=types
package.loaded['openmw.core']={getRealTime=function() return now end}
local owner=dofile('scripts/Requiem/container_theft_observer.lua')
local function mode(old,new,target,containerStillOpen)
    owner.eventHandlers.RequiemTheftContainerMode{player=player,oldMode=old,newMode=new,target=target,
        containerStillOpen=containerStillOpen}
end
local function item(id,record,count,condition)
    return {id=id,recordId=record,count=count,condition=condition}
end
local function poll() now=now+0.25;owner.engineHandlers.onUpdate() end
owner.engineHandlers.onInit()
local a=item('src1','iron dagger',5,5)
local d=item('dest1','iron dagger',2,5)
local gold=item('coins','gold_005',3)
local gem=item('gem','soulgem',1);gem.soul='rat'
chest.stock={a,gold,gem}
player.stock={d}
assert(activate(chest,player)==nil)
-- Same-input-batch take before queued mode delivery.
a.count=3;d.count=4
mode(nil,'Container',chest);assert(ledger['iron dagger']==2)
poll();assert(ledger['iron dagger']==2,'sampling the same stack twice grants nothing')
-- Partial quantity debt is never carried into another sample.
a.count=2;poll();d.count=5;poll();assert(ledger['iron dagger']==2)
-- Mixed loss and gain of different enchantment/condition/soul is not provenance.
a.count=1;player.stock[#player.stock+1]=item('wrong','iron dagger',1,8);poll()
assert(ledger['iron dagger']==2)
-- Final Take All closes the native window before the normal update.
mode('Container','Interface',nil,true)
mode('Interface','Container',nil,true)
a.count=0;d.count=6
chest.stock={};local received=item('new','soulgem',1);received.soul='rat'
player.stock[#player.stock+1]=received;player.stock[#player.stock+1]=item('mygold','gold_005',3)
mode('Container',nil,nil)
assert(ledger['iron dagger']==3 and ledger.soulgem==1 and not ledger.gold_005)
mode('Container',nil,nil);poll();assert(ledger.soulgem==1)
-- No activation seen for a scripted direct open: baseline at open.
chest.stock={item('x','ring',2)};mode(nil,'Container',chest)
chest.stock[1].count=1;player.stock[#player.stock+1]=item('y','ring',1);poll()
assert(ledger.ring==1)
-- Same total but unrelated playerside reshuffling is ambiguous (one stack lost,
-- two created). Do not record the chest decrement.
chest.stock[1].count=0;player.stock[#player.stock].count=0
player.stock[#player.stock+1]=item('z','ring',2);poll();assert(ledger.ring==1)
mode('Container',nil,nil)
-- A paid record replacement can run before the ordinary 0.2s observer pass.
chest.stock={item('v','potion',3)};mode(nil,'Container',chest)
chest.stock[1].count=1;player.stock[#player.stock+1]=item('w','potion',2)
owner.interface.beforeReplacement(player)
assert(ledger.potion==2)
owner.interface.beforeReplacement(player);mode('Container',nil,nil);assert(ledger.potion==2)
-- No loot observer for dead/live actors, inaccessible other cells, unowned chests,
-- stale interrupted activations, or current load into a different session.
mode(nil,'Container',corpse);poll();assert(ledger.ring==1)
chest.victim=nil;activate(chest,player);mode(nil,'Container',chest);poll();mode('Container',nil,nil)
chest.victim='owner';chest.stock={item('q','shirt',1)}
activate(chest,player);now=now+3;chest.stock={};player.stock[#player.stock+1]=item('qp','shirt',1)
mode(nil,'Container',chest);poll();assert(not ledger.shirt)
owner.engineHandlers.onLoad();chest.stock={item('g','glove',1)};mode(nil,'Container',chest)
chest.cell={};chest.stock={};player.stock[#player.stock+1]=item('gp','glove',1)
poll();assert(not ledger.glove)
print('PASS: passive chest provenance for native splits/merges/Take All/direct open, conservative mismatch/reentry/ownership/lifecycle handling, no crime or transfer')

-- Owned chest operations issue their own receipts. The passive observer must
-- skip their deltas even on a foreign modal push/pop, close or a stale close.
chest.cell=cell;chest.victim='owner'
local arrows=item('sx','owned arrows',5)
local pouch=item('px','owned arrows',1)
chest.stock={arrows};player.stock={pouch}
mode(nil,'Container',chest,true)
owner.eventHandlers.RequiemChestOpened{player=player,chest=chest,session=4}
mode('Container','Interface',nil,true)
arrows.count=3;pouch.count=3;poll()
owner.interface.beforeReplacement(player)
mode('Interface','Container',nil,true)
assert(not ledger['owned arrows'],'passive observation doubled a managed withdrawal')
owner.eventHandlers.RequiemChestClosed{player=player,session=99}
poll()
assert(not ledger['owned arrows'])
owner.eventHandlers.RequiemChestClosed{player=player,session=4}
arrows.count=2;pouch.count=4;poll()
mode('Container',nil,nil)
assert(not ledger['owned arrows'],'closing an owned overlay does not start native observation')
activate(chest,player)
mode(nil,'Container',chest,true)
arrows.count=1;pouch.count=5
mode('Container',nil,nil)
assert(ledger['owned arrows']==1,'only a new native container session should be mirrored')
print('PASS: owned chest receipts and native theft observation are mutually exclusive')
