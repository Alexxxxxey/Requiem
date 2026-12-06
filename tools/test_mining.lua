local cfg=require('scripts.Requiem.balance_config').mining
local rules=require('scripts.Requiem.mining_rules')
local materials=require('scripts.Requiem.crafting_records').materials
assert(cfg.hitsPerYield==2 and cfg.orePerYield==1 and cfg.hitsToExhaust==12)
assert(cfg.regenerationHours==nil and cfg.bonuses.enabled==true)
-- Existing payout/fixture regression runs independently of optional random finds.
local configuredBonuses=cfg.bonuses
cfg.bonuses={enabled=false,byMaterial=configuredBonuses.byMaterial}
assert(rules.pickaxe("miner's pick") and rules.pickaxe('bm nordic pick'))
assert(not rules.pickaxe('t_com_iron_warpick_01') and not rules.pickaxe('fake_pickaxe'))
assert(not rules.material('contain_bm_stalhrim_01') and rules.material('t_cyr_mine_orechcopp02')=='copperOre')
assert(rules.hitKey('weapononehand','chop hit'))
assert(rules.hitKey('weapontwohand','thrust hit'))
for _,key in ipairs({'chop min hit','chop max hit','chop start','self hit','hit'}) do
    assert(not rules.hitKey('weapononehand',key))
end
assert(not rules.hitKey('spellcast','chop hit'))
local hits,total=0,0
for n=1,12 do local count,empty;hits,count,empty=rules.advance(hits,cfg);total=total+count
    assert(hits==n and count==(n%2==0 and 1 or 0) and empty==(n==12)) end
local nextHits,count=rules.advance(12,cfg);assert(nextHits==12 and count==0 and total==6)
assert(not rules.available({contentFiles={list={'SimplyMining.omwscripts'}}},cfg))
assert(not rules.available({contentFiles={list={'SimplyMining.omwaddon'}}},cfg))
assert(rules.available({contentFiles={list={'Tamriel_Data.esm'}}},cfg))
assert(rules.bonus('ironOre',cfg,function()error('disabled bonus rolls')end)==nil)
local old=cfg.bonuses
cfg.bonuses={enabled=true,flawlessPercent=0,byMaterial={ironOre={chance=0.5,items={{id='ruby',weight=1,count=1},{id='diamond',weight=3,count=2}}}}}
local rolls={0.1,0.5,0.5};local index=0
local id,amount=rules.bonus('ironOre',cfg,function()index=index+1;return rolls[index]end)
assert(id=='diamond' and amount==2)
assert(rules.bonus('rawGlass',cfg,function()error('no table')end)==nil)
assert(rules.bonus('ironOre',cfg,function()return 0.9 end)==nil)
cfg.bonuses=old

-- Exercise the real global authority with container, world and native-pickup mocks.
local function vector(x)
    return setmetatable({x=x or 0,length=function(v)return math.abs(v.x)end},
        {__sub=function(a,b)return vector(a.x-b.x)end})
end
local objects,pickups={},{}
local cell={}
local actor={id='player',kind='player',position=vector(0),cell=cell,owner={},messages={},
    isValid=function()return true end,getBoundingBox=function()return {center=vector(0)}end,
    sendEvent=function(o,n,d)o.messages[#o.messages+1]={name=n,data=d}end}
local weapon={kind='weapon',recordId="miner's pick",isValid=function()return true end}
actor.weapon=weapon
local nextId=0
local function inventory()
    local inv={items={},resolved=false}
    function inv:resolve()self.resolved=true end
    function inv:getAll()local all={};for _,o in ipairs(self.items)do if not o.removed then all[#all+1]=o end end;return all end
    return inv
end
local function object(id,count,kind)
    nextId=nextId+1
    local o={id='obj'..nextId,recordId=id,count=count or 1,kind=kind or 'ingredient',owner={},position=vector(10),cell=cell}
    function o:isValid()return not self.removed end
    function o:remove()self.removed=true end
    function o:moveInto(target)target.inv.items[#target.inv.items+1]=self;self.parentContainer=target end
    function o:teleport(c,pos)self.cell=c;self.position=pos end
    function o:activateBy(a)pickups[#pickups+1]={item=self,actor=a}end
    function o:setScale(s)self.scale=s end
    if o.kind=='container' then o.inv=inventory() end
    objects[#objects+1]=o;return o
end
actor.inv=inventory()
local activeContent={'Tamriel_Data.esm'}
package.loaded['openmw.core']={contentFiles={list=activeContent},isWorldPaused=function()return false end}
local handlers={}
local objectHandlers={}
package.loaded['openmw.interfaces']={Activation={
    addHandlerForObject=function(o,h)objectHandlers[o.id]=h end,
    addHandlerForType=function(_,h)handlers[#handlers+1]=h end}}
local types={Ingredient={records={[materials.rawEbony]={id=materials.rawEbony,name='Raw Ebony'}}}}
types.Ingredient.records[materials.copperOre]={id=materials.copperOre,name='Copper Ore'}
for key,kind in pairs({Container='container',Player='player',Weapon='weapon'})do
    types[key]={objectIsInstance=function(o)return o.kind==kind end}
end
types.Container.inventory=function(o)return o.inv end
types.Actor={EQUIPMENT_SLOT={CarriedRight=1},STANCE={Weapon=1},
    getEquipment=function(o)return o.weapon end,getStance=function()return 1 end,isDead=function()return false end}
package.loaded['openmw.types']=types
package.loaded['openmw.world']={createObject=function(id,count)
    return object(id,count,(id=='requiem_coal_vein' or id=='rock_ebony_03') and 'container' or 'ingredient')end}
local runtime=require('scripts.Requiem.mining_global')
local a=object('rock_ebony_03',1,'container');a.owner.recordId='owner';a.owner.factionId='hlaalu';a.owner.factionRank=2
local b=object('rock_ebony_03',1,'container')
local unrelated=object('random_box',1,'container')
local copper=object('t_cyr_mine_orechcopp02',1,'container')
local sequence=0
local function hit(o,w,position)
    sequence=sequence+1
    runtime.eventHandlers.RequiemMiningHit{actor=actor,target=o,weapon=w or weapon,position=position or vector(10),sequence=sequence}
    for id,reward in pairs(runtime.engineHandlers.onSave().rewardNotices)do
        if reward.awaitingPickup then runtime.eventHandlers.RequiemMiningRewardReady{itemId=id} end
    end
end
runtime.engineHandlers.onObjectActive(a);runtime.engineHandlers.onObjectActive(b)
assert(a.inv.resolved and #a.inv:getAll()==1 and a.inv:getAll()[1].recordId==materials.rawEbony)
assert(handlers[1](a,actor)==false and objectHandlers[a.id](a,actor)==false and #pickups==0)
assert(handlers[1](unrelated,actor)==nil and handlers[1](copper,actor)==false)
local wrong={kind='weapon',recordId='iron_sword',isValid=function()return true end}
hit(a,wrong);hit(a,weapon,vector(cfg.hitReach+1));hit(unrelated)
assert(runtime.engineHandlers.onSave().states[a.id].hits==0 and #pickups==0)
hit(a);assert(#pickups==0)
hit(a);assert(#pickups==1 and pickups[1].item.count==1)
assert(pickups[1].item.owner.recordId=='owner' and pickups[1].item.owner.factionId=='hlaalu' and pickups[1].item.owner.factionRank==2)
-- Identical transport cannot award twice.
runtime.eventHandlers.RequiemMiningHit{actor=actor,target=a,weapon=weapon,position=vector(10),sequence=sequence}
assert(#pickups==1 and runtime.engineHandlers.onSave().states[a.id].hits==2)
hit(b);assert(runtime.engineHandlers.onSave().states[b.id].hits==1)
local saved=runtime.engineHandlers.onSave()
runtime.engineHandlers.onLoad(saved);runtime.engineHandlers.onUpdate()
assert(saved.states[a.id].hits==2 and saved.states[b.id].hits==1)
for n=3,12 do hit(a) end
assert(#pickups==6 and saved.states[a.id].exhausted and #a.inv:getAll()==0)
for n=1,3 do hit(a) end
assert(#pickups==6 and saved.states[b.id].hits==1)
-- Native respawn/refill and save/load cannot restore an exhausted vein.
object(materials.rawEbony,20):moveInto(a);a.inv.resolved=false
runtime.engineHandlers.onObjectActive(a)
assert(a.inv.resolved and #a.inv:getAll()==0 and saved.states[a.id].exhausted)
runtime.engineHandlers.onLoad(runtime.engineHandlers.onSave());runtime.engineHandlers.onUpdate();hit(a)
assert(#pickups==6 and #a.inv:getAll()==0)
-- Copper uses the same saved per-vein progression and native pickup route.
for n=1,12 do hit(copper) end
assert(#pickups==12 and runtime.engineHandlers.onSave().states[copper.id].exhausted)
for n=7,12 do assert(pickups[n].item.recordId==materials.copperOre) end
-- Only one fixture is placed; both startup and console share its saved guard.
local priorCoal=object('requiem_coal_vein',1,'container')
runtime.engineHandlers.onObjectActive(priorCoal)
local withCoal=runtime.engineHandlers.onSave();withCoal.testVein=priorCoal
runtime.engineHandlers.onLoad(withCoal);runtime.engineHandlers.onUpdate()
local fixture={actor=actor,position=vector(110)}
runtime.eventHandlers.RequiemMiningTestVein(fixture)
local test=runtime.engineHandlers.onSave().testEbonyVein
assert(test and test.recordId=='rock_ebony_03' and test.scale==cfg.testVein.scale)
assert(runtime.engineHandlers.onSave().testVein==priorCoal and priorCoal:isValid(), 'existing coal fixture remains')
runtime.eventHandlers.RequiemMiningTestVein(fixture)
assert(runtime.engineHandlers.onSave().testEbonyVein==test)
runtime.engineHandlers.onLoad(runtime.engineHandlers.onSave());runtime.engineHandlers.onUpdate()
runtime.eventHandlers.RequiemMiningTestVein(fixture)
assert(runtime.engineHandlers.onSave().testEbonyVein==test)
assert(#actor.inv:getAll()==1 and actor.inv:getAll()[1].recordId=="miner's pick" and actor.inv:getAll()[1].count==1)
activeContent[2]='SimplyMining.omwscripts'
local new=object('rock_ebony_03',1,'container');runtime.engineHandlers.onObjectActive(new);hit(new)
assert(not new.inv.resolved and handlers[1](new,actor)==nil and #pickups==12)
cfg.bonuses=configuredBonuses
print('mining rules/global: PASS (mocked OpenMW; native gameplay untested)')
