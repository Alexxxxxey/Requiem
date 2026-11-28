-- Actual victim delivery and caster receipt owners. Native HitAction is queued,
-- so this verifies bounded final-resolved transfer, not exact engine loss.
local report=print
local balance=require('scripts.Requiem.balance_config')
local aura=assert(balance.equipmentAuras.profiles.vampiric)
local delivery=require('scripts.Requiem.elemental_hit_delivery')
assert(aura.transferResource=='health'and aura.damageType=='magic'and aura.wardBypass==true)
local function near(a,b)assert(math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b))end
local function copy(t)local r={};for k,v in pairs(t)do r[k]=type(v)=='table'and copy(v)or v end;return r end
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local combatSource=read('scripts/Requiem/combat.lua')
local tailStart=assert(combatSource:find('interface.adjustDamageForDifficulty = function',1,true))
local tailEnd=assert(combatSource:find('function interface._onDurabilityReequipBroken',tailStart,true))
local successfulTailSource=combatSource:sub(tailStart,tailEnd-1)

for _,case in ipairs({{true,5,5},{false,5,0},{true,0,0},{true,.0005,0},
 {true,math.huge,0},{true,0/0,0},{true,-5,0}})do
 near(delivery.admittedHealth({successful=case[1],damage={health=case[2]}}),case[3])
end
near(delivery.resolvedHealthTransfer({successful=true,damage={health=10},requiemCommitted=true},5,3),0)
local committed=delivery.apply({ATTACK_SOURCE_TYPES={Magic='magic'},onHit=function(attack)delivery.markCommitted(attack)end},nil,10,0,0)
near(delivery.resolvedHealthTransfer(committed,5,3),3)
assert(not delivery.markCommitted(committed),'Admission must end with the synchronous dispatch')

local function fixture()
 local current,events,nativeActions,actors=nil,{},{},{}
 local wardChecks,contacts,damagePackets,receipts,claims,xp=0,0,0,{},0,0
 local mode,paused='pass',false
 local space={}
 local function actor(id,kind)
  local a={id=id,recordId=id,kind=kind,effects={},allow=true,pending={},generation=1,
   health={base=100,modifier=0,current=100},fatigue={base=100,modifier=0,current=100},
   magicka={base=100,modifier=0,current=100},position={x=0,y=0,z=0},space=space}
  a.object=a;a.isValid=function(s)return not s.invalid end
  a.cell={isInSameSpace=function(_,other)return a.space==other.space end}
  a.sendEvent=function(s,name,data)events[#events+1]={actor=s,name=name,data=data};if name=='RequiemHealthTransferred'then receipts[#receipts+1]=data end end
  actors[#actors+1]=a;return a
 end
 local p=actor('player','player');local n=actor('npc','npc');local c=actor('biped','creature')
 local Actor={objectIsInstance=function(a)return a and a.kind~=nil end,
  isDead=function(a)return a.dead==true end,isInActorsProcessingRange=function()return true end,
  activeSpells=function()return{}end,
  activeEffects=function(a)return{getEffect=function(_,id)return{magnitude=a.effects[id]or 0}end}end,
  stats={dynamic={}}}
 for _,key in ipairs({'health','fatigue','magicka'})do
  Actor.stats.dynamic[key]=function(a)assert(a==current,'resource access must stay victim/caster-local');return a[key]end
 end
 local types={Actor=Actor,Player={objectIsInstance=function(a)return a.kind=='player'end},
  NPC={objectIsInstance=function(a)return a.kind=='npc'end},
  Creature={objectIsInstance=function(a)return a.kind=='creature'end,record=function()return{isBiped=true}end},
  Weapon={TYPE={}},Armor={},Clothing={TYPE={}},Static={record=function()return nil end}}
 package.loaded['openmw.types']=types
 package.loaded['openmw.animation']={addVfx=function()end,removeVfx=function()end}
 package.loaded['openmw.debug']={isGodMode=function()return current.godmode==true end}
 package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end}
 package.loaded['scripts.Requiem.ward_actor_rules']=nil
 package.loaded['scripts.Requiem.elemental_hit_delivery']=delivery
 package.loaded['scripts.Requiem.bow_enchantments']={weaponDefinition=function()return nil end}
 package.loaded['openmw.core']={isWorldPaused=function()return paused end,
  magic={effects={records={}}},sound={isSoundPlaying=function()return false end,stopSound3d=function()end},
  sendGlobalEvent=function(name,data)
   if name=='RequiemElementalStreamWardCheck'then
    wardChecks=wardChecks+1
    if mode=='pass'then data.wardChecked=true;data.target:sendEvent('RequiemElementalStreamHit',data)end
   end
  end}
 local Combat={ATTACK_SOURCE_TYPES={Magic='magic'}}
 Combat.onHit=function(attack)
  assert(current and attack.requiemResolvedElemental)
  if (attack.damage.health or 0)>0 then
   damagePackets=damagePackets+1
   -- Public Combat dispatch stops here when a handler returns false, leaving
   -- the successful/damage fields unchanged. There must be no trusted mark.
   if current.returnFalse then return end
   if current.cancel then attack.successful=false end
   if current.finalScale then attack.damage.health=attack.damage.health*current.finalScale end
  elseif attack.attacker then contacts=contacts+1 end
  if attack.successful and not current.godmode then current.successfulTail(attack,current)end
  nativeActions[#nativeActions+1]={actor=current,successful=attack.successful,damage=copy(attack.damage),attacker=attack.attacker}
 end
 for _,a in ipairs(actors)do
  local I={Combat=Combat,RequiemElementalCloak={acceptHealthTransfer=function(data)
   claims=claims+1
   local pending=a.pending[data.hitId]
   if not a.allow or not pending or pending.victim~=data.victim or pending.generation~=a.generation then return false end
   a.pending[data.hitId]=nil;return true
  end}}
  local tail=assert(loadstring(successfulTailSource..'\nreturn interface.adjustDamageForDifficulty'))
  setfenv(tail,setmetatable({interface={},self=a,I=I,
   baseCombat={adjustDamageForDifficulty=function()error('Resolved magical damage used physical difficulty')end}}, {__index=_G}))
  a.successfulTail=tail()
  package.loaded['openmw.interfaces']=I;package.loaded['openmw.self']=a;current=a
  a.api=dofile('scripts/Requiem/elemental_stream_actor.lua')
 end
 local serial=0
 local f={player=p,npc=n,creature=c,receipts=receipts,actors=actors}
 function f.data(target,owner,amount,id)
  serial=serial+1;id=id or 'equip-cloak:'..owner.id..':'..owner.generation..':'..serial..':'..target.id
  owner.pending[id]={victim=target,generation=owner.generation}
  return{hitId=id,attacker=owner,spellId=aura.hitSpellId,damage=amount,hitPos=target.position}
 end
 function f.deliver(target,data)current=target;target.api.eventHandlers.RequiemElementalStreamHit(data)end
 function f.flush()
  local count=0
  while #events>0 do
   count=count+1;assert(count<1000,'event loop')
   local e=table.remove(events,1);current=e.actor
   if e.name=='RequiemStreamHit'then xp=xp+1
   elseif e.actor.api.eventHandlers[e.name]then e.actor.api.eventHandlers[e.name](e.data)end
  end
 end
 function f.commit()
  for _,e in ipairs(nativeActions)do
   if e.successful and not e.actor.godmode then
    for key,amount in pairs(e.damage)do
     if amount>=.001 then e.actor[key].current=e.actor[key].current-amount end
    end
    if e.actor.health.current<1 then e.actor.health.current=0;e.actor.dead=true end
   end
  end
  nativeActions={}
 end
 function f.hit(target,owner,amount,id)local data=f.data(target,owner,amount,id);f.deliver(target,data);f.flush();return data end
 function f.step(a,dt)current=a;a.api.engineHandlers.onUpdate(dt)end
 function f.load(a)
  current=a;local saved=a.api.engineHandlers.onSave();a.api.engineHandlers.onLoad(saved)
  a.pending={};a.generation=a.generation+1
 end
 function f.replay(owner,data)current=owner;owner.api.eventHandlers.RequiemHealthTransferred(data)end
 function f.counts()return wardChecks,contacts,damagePackets,claims,xp end
 function f.ward(value)mode=value end
 return f
end

-- Receiver/caster symmetry; no Health damage is applied directly in Lua.
for _,victimRole in ipairs({'player','npc','creature'})do
 for _,ownerRole in ipairs({'player','npc','creature'})do
  if ownerRole~=victimRole then
   local f=fixture();local victim,owner=f[victimRole],f[ownerRole]
   owner.health.current=10;f.ward('block')
   local data=f.hit(victim,owner,5)
   near(victim.health.current,100);near(owner.health.current,15)
   local ward,contacts,packets,_,xp=f.counts();near(ward,0);near(contacts,1);near(packets,1);near(xp,0)
   f.deliver(victim,data);f.flush();near(owner.health.current,15)
   f.commit();near(victim.health.current,95)
   f.replay(owner,f.receipts[1]);near(owner.health.current,15)
   f.load(owner);f.replay(owner,f.receipts[1]);near(owner.health.current,15)
  end
 end
end

local f=fixture();local v,o=f.npc,f.player;o.health.current=10
v.effects={resistmagicka=50,weaknesstomagicka=25};f.hit(v,o,5);near(o.health.current,13.75)
v.effects={spellabsorption=100};f.hit(v,o,5);near(o.health.current,13.75)
v.effects={resistmagicka=100};f.hit(v,o,5);near(o.health.current,13.75)
v.effects={reflect=100};f.hit(v,o,5);near(o.health.current,18.75)
local ward,_,_,_,xp=f.counts();near(ward,0);near(xp,0)
f.commit();near(v.health.current,91.25)

-- Shared projected living HP bounds several same-frame casters and normal hits.
f=fixture();v=f.npc;local a,b=f.player,f.creature
v.health.current=5;a.health.current=10;b.health.current=20
f.hit(v,a,4);f.hit(v,b,4);f.hit(v,a,4)
near(a.health.current,14);near(b.health.current,21);near(#f.receipts,2)
f.commit();near(v.health.current,0)
f=fixture();v=f.npc;o=f.player;v.health.current=5;o.health.current=10
f.deliver(v,{hitId='ordinary-owned',attacker=f.creature,spellId='requiem_firesparks_segment',damage=3,wardChecked=true})
f.hit(v,o,5);near(o.health.current,12);f.commit();near(v.health.current,0)
-- Burning's ordinary shared damage helper reserves the same projected HP.
f=fixture();v=f.npc;o=f.player;v.health.current=5;o.health.current=10
v.api.engineHandlers.onLoad({burning={attacker=f.creature,dps=12,remaining=1,accumulator=0}})
f.step(v,.25);f.hit(v,o,5);near(o.health.current,12);f.commit();near(v.health.current,0)

-- Final handler cancellation/reduction, native epsilon and god mode cannot pay.
for _,case in ipairs({{cancel=true,expected=0},{returnFalse=true,expected=0},{finalScale=0,expected=0},{finalScale=.5,expected=2.5},{finalScale=2,expected=5}})do
 f=fixture();v=f.npc;o=f.player;o.health.current=10;v.cancel=case.cancel;v.returnFalse=case.returnFalse;v.finalScale=case.finalScale
 f.hit(v,o,5);near(o.health.current,10+case.expected)
end
f=fixture();v=f.npc;o=f.player;o.health.current=10
f.hit(v,o,.0005);near(o.health.current,10);near(#f.receipts,0)
v.cancel=true;f.hit(v,o,100);v.cancel=false;f.hit(v,o,5);near(o.health.current,15)
v.returnFalse=true;f.hit(v,o,100);v.returnFalse=false;f.hit(v,o,5);near(o.health.current,20)
f=fixture();v=f.player;o=f.npc;v.godmode=true;o.health.current=10
f.hit(v,o,5);near(o.health.current,10);f.commit();near(v.health.current,100)

-- Credit is capped, consumes only a pending current owner token, and is local.
f=fixture();v=f.npc;o=f.player;o.health.current=99
f.hit(v,o,5);near(o.health.current,100)
o.health.current=110;f.hit(v,o,5);near(o.health.current,110)
f=fixture();v=f.npc;o=f.player;o.health.current=10
for _,reason in ipairs({'source','death','cell','invalid','load'})do
 local data=f.data(v,o,5);f.deliver(v,data)
 if reason=='source'then o.allow=false elseif reason=='death'then o.dead=true
 elseif reason=='cell'then o.space={} elseif reason=='invalid'then v.invalid=true
 else f.load(o)end
 f.flush();near(o.health.current,10)
 o.allow=true;o.dead=false;o.space=v.space;v.invalid=false
end
f=fixture();v=f.npc;o=f.player;o.health.current=10;v.health.current=2
local data=f.data(v,o,5);f.deliver(v,data);f.commit();assert(v.dead);f.flush();near(o.health.current,12)
-- A returned or forged receipt has no pending original aura emission authority.
f.replay(o,{victim=v,hitId='unissued',spellId=aura.hitSpellId,amount=50});near(o.health.current,12)
local beforeClaims=select(4,f.counts())
for _,amount in ipairs({-1,0,math.huge,0/0})do f.replay(o,{victim=v,hitId='invalid',spellId=aura.hitSpellId,amount=amount})end
near(select(4,f.counts()),beforeClaims)
local returned={};for key,value in pairs(f.receipts[1])do returned[key]=value end
returned.victim=v;returned.reflected=true;f.replay(o,returned);near(o.health.current,12)
-- Only the authored aura definition bypasses Ward. A packet cannot grant that
-- permission to another source; the older Cloak route remains outside scope.
f=fixture();v=f.npc;o=f.player;f.ward('block')
f.deliver(v,{hitId='forged-ward-bypass',attacker=o,spellId='requiem_fire_cloak_cloak',damage=5,wardBypass=true})
f.flush();near(select(1,f.counts()),1);near(select(3,f.counts()),0)
near(v.health.current,100);near(o.health.current,100)
-- Existing resource-only transfer retains cached self writes and its own XP;
-- it does not ask the equipment aura owner to authorize Magicka credits.
f=fixture();v=f.npc;o=f.player;v.magicka.current=7;o.magicka.current=10
local magickaHit
for index=1,3 do
 magickaHit={hitId='magicka-regression:'..index,attacker=o,damage=0,resourceDamage=4,
  spellId=balance.mysticismAbsorbMagicka.spellId..'_segment',streamToken='magicka'}
 f.deliver(v,magickaHit);f.flush()
end
near(v.magicka.current,0);near(o.magicka.current,17);near(v.health.current,100);near(o.health.current,100)
near(select(4,f.counts()),0);near(select(5,f.counts()),2)
f.load(v);f.deliver(v,magickaHit);f.flush();near(o.magicka.current,17)
report('PASS Vampiric transfer: actual shared victim/resolver/queued Combat delivery and caster-local receipt, Player/NPC/biped symmetry; no Ward/Mirror/native Absorb route or XP; MR/weakness/absorption, final cancellation/reduction/native epsilon/godmode, projected overkill/multiple casters/ordinary hits/Burning, pending source/death/cell/load guards, dead victim, max/overfilled cap and replay denial. This is bounded final-resolved transfer, not a native per-HitAction acknowledgment.')
