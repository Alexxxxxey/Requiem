-- Drive exact stock dialogue response, prison destination and two-sided counts.
local scripts={pay='Player->RemoveItem Gold_001 CrimeGoldTurnIn\r\nSetPCCrimeLevel 0\r\nPayFine',
    jail='GotoJail\nGoodbye',thief='PayFineThief',custom='SetPCCrimeLevel 0',
    branch='if choice == 1\nPayFine\nendif',text='MessageBox "PayFine" ; PayFine'}
local infos={}
for id,code in pairs(scripts)do infos[#infos+1]={id=id,resultScript=code}end
local core={dialogue={greeting={records={guards={infos=infos}}}},
    contentFiles={has=function(n)return n=='Morrowind.esm' end}}
local types={Door={},Container={},NPC={},Player={},Actor={},Lockable={}}
package.loaded['openmw.core']=core;package.loaded['openmw.types']=types
local exterior={isExterior=true,id='outside'}
local source={isExterior=false,id='arrest-room'}
local prison={isExterior=false,id='Seyda Neen, Census'}
local markerCell={isExterior=true,id='exterior marker'}
local function marker(id,cell)
    return {id=id,recordId='prisonmarker',dest=prison,count=1,cell=cell,
        position={x=-2*8192,y=-9*8192,z=0}, rotation={getYaw=function()return 0 end},
        isValid=function()return cell.registered end}
end
local outer,inner=marker('outer',markerCell),marker('inner',source)
inner.count=0
local door={dest=exterior,position={x=-2*8192,y=-8*8192,z=0}}
function source:getAll(kind)assert(kind==types.Door);self.registered=true;return {door} end
function markerCell:getAll(kind)assert(kind==types.Door);self.registered=true;return {} end
local chest={recordId='stolen_goods',isValid=function()return true end,locked=true,level=50}
function prison:getAll(kind)assert(kind==types.Container);return {chest} end
types.Door.isTeleport=function(d)return d.dest~=nil end
types.Door.destCell=function(d)return d.dest end
types.Door.destPosition=function(d)return d.position end
types.Door.objectIsInstance=function()error('OpenMW hides marker refs from this query') end
core.getFormId=function(_,index) return index end
core.sendGlobalEvent=function(name)assert(name=='RequiemTheftConfiscationReceipt')end
package.loaded['scripts.Requiem.intervention_reference_index']={
    {file='Morrowind.esm',record='prisonmarker',index=1,cell={x=-2,y=-9}},
    {file='Morrowind.esm',record='prisonmarker',index=2,cell={name='arrest-room'}},
}
package.loaded['openmw.util']={}
package.loaded['openmw.world']={
    getExteriorCell=function()return markerCell end, getCellByName=function()return source end,
    getCellById=function(id)assert(id==source.id);return source end,
    getObjectByFormId=function(index)return index==1 and outer or inner end,
}
types.Lockable.isLocked=function(c)return c.locked end;types.Lockable.getLockLevel=function(c)return c.level end
local p={id='player',isValid=function()return true end,cell=source,bounty=20}
local guard={id='guard',isValid=function()return true end}
types.Player.getCrimeLevel=function()return p.bounty end;types.NPC.objectIsInstance=function()return true end
local stage={}
local function inv()
    local bag={items={}}
    function bag:findAll(id)local list={};for _,o in ipairs(self.items)do if o.recordId==id and o.count>0 then list[#list+1]=o end end;return list end
    function bag:countOf(id)local n=0;for _,o in ipairs(self:findAll(id))do n=n+o.count end;return n end
    return bag
end
local bag, box=inv(), inv();types.Actor.inventory=function()return bag end;types.Container.inventory=function()return box end
local serial=0
local function obj(id,n,owner,dest)
    serial=serial+1;local o={id=tostring(serial),recordId=id,count=n,owner={recordId=owner}}
    function o:split(count)self.count=self.count-count;return obj(id,count,owner) end
    function o:moveInto(to)
        local moved=self.count;self.count=0
        stage[#stage+1]=function()obj(id,moved,owner,to)end
    end
    if dest then dest.items[#dest.items+1]=o end
    return o
end
local claims={sword={victim=3},ring={victim=1}}
local function snapshot()local c={};for id,v in pairs(claims)do c[id]={victim=v.victim}end;return c end
local function consume(_,id,n)
    assert(n>0 and claims[id].victim>=n,'over-consumption');claims[id].victim=claims[id].victim-n
end
local module=dofile('scripts/Requiem/theft_confiscation.lua')
local api=module.new(snapshot,consume)
local legalRing=obj('ring',1,nil,bag);local stolenRing=obj('ring',1,'victim',bag)
local sword=obj('sword',5,nil,bag);obj('sword',10,nil,box)
local function reply(id)api.response({player=p,actor=guard,recordId='guards',infoId=id,type='greeting'})end
for _,id in ipairs({'thief','custom','branch','text','unrelated'})do
    p.bounty=20;api.begin(p,guard);p.bounty=0;reply(id);api.update()
    assert(#stage==0 and claims.sword.victim==3 and claims.ring.victim==1,id)
end
p.bounty=20;api.begin(p,guard);p.bounty=0
-- Native already sent two copies to this particular chest.
sword.count=3;obj('sword',2,nil,box)
reply('pay');assert(claims.sword.victim==1 and claims.ring.victim==1 and #stage==2)
assert(legalRing.count==1 and stolenRing.count==0 and bag:countOf('sword')==2)
reply('pay');assert(#stage==2,'Duplicate response issued extra moves')
api.update();assert(claims.ring.victim==1,'Calling moveInto is not a receipt')
local saved=api.save();api=module.new(snapshot,consume);api.load(saved)
for _,f in ipairs(stage)do f()end;stage={};api.update();api.update()
assert(claims.sword.victim==0 and claims.ring.victim==0 and box:countOf('sword')==13 and box:countOf('ring')==1)
-- Direct interior prison markers, e.g. Mournhold, outrank exterior exits.
inner.count=1
outer.dest=nil -- only the interior hidden marker now leads to the prison
claims.sword.victim=1;p.bounty=60;api.begin(p,guard);p.bounty=0;reply('jail');assert(#stage==1)
for _,f in ipairs(stage)do f()end;stage={};api.update();assert(claims.sword.victim==0)
-- Native source/destination mismatch or no native lock is never treated as a transfer.
claims.sword.victim=1;p.bounty=40;api.begin(p,guard);p.bounty=0;obj('sword',1,nil,box);reply('pay')
assert(#stage==0 and claims.sword.victim==1)
p.bounty=40;api.begin(p,guard);p.bounty=0;chest.locked=false;reply('pay');assert(#stage==0)
print('PASS: exact guard PayFine/GoToJail and prison chest, thief/conditional/ordinary bounty exclusions, private/native quantity reconciliation, legal copies and deferred current-save receipts')

-- Check the actual PLAYER event names, GLOBAL ledger, and a load between
-- requesting an evidence transfer and observing its destination receipt.
for _,kind in ipairs({'Weapon','Armor','Clothing','Potion','Ingredient','Miscellaneous',
    'Book','Apparatus','Lockpick','Probe','Repair','Light'}) do types[kind]={} end
types.Player.objectIsInstance=function(o)return o==p end
package.loaded['openmw.interfaces']={Activation={addHandlerForType=function() end}}
package.loaded['openmw.self']={object=p}
local global=dofile('scripts/Requiem/theft_global.lua')
local localScript=dofile('scripts/Requiem/theft_player.lua')
local confirmation
core.sendGlobalEvent=function(name,data)
    if name=='RequiemTheftConfiscationReceipt' then
        confirmation=function()global.eventHandlers[name](data)end
    else assert(global.eventHandlers[name],name)(data) end
end
function p:sendEvent(name,data)assert(localScript.eventHandlers[name],name)(data)end
localScript.engineHandlers.onInit()
-- A Lua chest theft does not enter OpenMW's private stolen table. Its
-- confirmed claim must still be seized by the same actual guard response.
local gem='confiscated gem'
obj(gem,1,nil,bag)
local loot=inv()
local ownedChest={owner={recordId='guard'},recordId='chest',isValid=function() return true end}
types.Actor.objectIsInstance=function(o) return o==guard or o==p end
types.Container.objectIsInstance=function(o) return o==ownedChest or o==chest end
local sourceStack=obj(gem,2,nil,loot)
sourceStack.type=types.Weapon
types.Weapon.record=function() return {value=8} end
types.Container.inventory=function(o) return o==ownedChest and loot or box end
types.Player.OFFENSE_TYPE={Theft=2}
package.loaded['openmw.world'].activeActors={}
local crimes=0
package.loaded['openmw.interfaces'].Crimes={commitCrime=function()error('no native theft reroll')end}
package.loaded['scripts.Requiem.theft_crime']={commit=function(id,value,victim)
    assert(id=='owned-theft' and value==16 and not victim);crimes=crimes+1
end,cancel=function()end,save=function()return {}end,load=function()end,update=function()end}
local sendGlobal=core.sendGlobalEvent
local name,batch
core.sendGlobalEvent=function(n,b) name,batch=n,b end
local ticket=global.interface.prepareChestWithdrawal(p,ownedChest,sourceStack,2,'owned-theft')
sourceStack:moveInto(bag)
global.interface.trackChestWithdrawal(ticket)
assert(not localScript.interface.getStolenItems()[gem] and crimes==0)
stage[1]();stage={}
core.sendGlobalEvent=sendGlobal
sendGlobal(name,batch)
sendGlobal(name,batch);assert(crimes==1)
assert(localScript.interface.getStolenItems()[gem].guard==2)
p.bounty=100;chest.locked=true
localScript.eventHandlers.UiModeChanged{oldMode=nil,newMode='Dialogue',arg=guard}
p.bounty=0
localScript.eventHandlers.DialogueResponse{actor=guard,type='greeting',recordId='guards',infoId='jail'}
assert(#stage>0 and bag:countOf(gem)==1 and box:countOf(gem)==0)
global.engineHandlers.onLoad(global.engineHandlers.onSave());localScript.engineHandlers.onLoad()
assert(localScript.interface.getStolenItems()[gem].guard==2)
for _,f in ipairs(stage) do f() end;stage={};assert(confirmation)();confirmation()
assert(box:countOf(gem)==2 and not localScript.interface.getStolenItems()[gem])
localScript.eventHandlers.DialogueResponse{actor=guard,type='greeting',recordId='guards',infoId='jail'}
assert(#stage==0 and bag:countOf(gem)==1)
print('PASS: actual UiModeChanged and DialogueResponse relay, saved GLOBAL claim and PLAYER snapshot after verified evidence transfer')
