-- Actual private test decision loop + full NPC controller, actor perk authority
-- and Sound helper. Native AI, stats/events and summon dispatch are mocked.
local report=print
local shipped=require('scripts.Requiem.balance_config')
local cfg=shipped.magicCasting.npc.testBootstrap
assert(cfg.enabled==false,'hostile startup fixture must remain disabled in the shipped config')
-- Explicitly opt in for tests of the existing fixture controller and Stop path.
cfg.enabled=true
assert(cfg.castMode=='quick' and cfg.spellId=='requiem_conj_summon_scamp')
assert(#cfg.perks==2 and cfg.perks[1]=='requiem.conjuration.novice'
    and cfg.perks[2]=='requiem.conjuration.apprentice')
assert(shipped.alchemyPoison.testFixture.enabled and shipped.alchemyPoison.testFixture.autoSpawn==false)
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function near(a,b)assert(math.abs(a-b)<1e-6,debug.traceback(tostring(a)..' ~= '..tostring(b)))end
local prefix=assert(read('tools/test_prepared_animation.lua'):match('^(.-)\nfor _,fp in ipairs'))
local function fixture()
 package.loaded['scripts.Requiem.cast_animation']=nil
 local a=assert(loadstring(prefix..'\n'..[[
return {self=self,I=I,anim=anim,bump=function(dt)if playing then clock=clock+speed*dt end end}
]]))()
 local f={queue={},events={},writes={},packages={},statKinds={},logs={},defer=true,penalty=0,silence=0,
  controlled=false,paused=false,executed=0,starts=0,clears=0,effectWrites=0}
 local cell={}
 local function object(id,type_)
  return {id=id,type=type_,valid=true,cell=cell,isValid=function(o)return o.valid end}
 end
 local types={Player={},NPC={stats={skills={}}},Actor={STANCE={Spell=1}}}
 local player=object('player',types.Player)
 local self=a.self;self.id='fixture';self.recordId='private-generated-npc';self.type=types.NPC
 self.valid=true;self.isValid=function(o)return o.valid end;self.cell=cell;self.object=self
 self.position={x=0,y=0,z=0}
 types.Player.objectIsInstance=function(o)return o and o.type==types.Player end
 local fatigueValues={base=50,current=50,modifier=0}
 local function stat(label,values)
  return setmetatable({}, {__index=values,__newindex=function(_,key,value)
   f.writes[#f.writes+1]={label=label,key=key,value=value}
   local apply=function()
    values[key]=value
    if label=='willpower' then
     -- OpenMW0.51 CreatureStats::setAttribute recalculates native Fatigue
     -- preserving current/base ratio. Other three fixture attributes stay30.
     local ratio=fatigueValues.base>0 and fatigueValues.current/fatigueValues.base or 0
     fatigueValues.base=90+math.max(0,values.base-values.damage+values.modifier)
     fatigueValues.current=fatigueValues.base*ratio
    end
   end
   if f.defer then f.queue[#f.queue+1]=apply;f.statKinds[apply]=label else apply()end
  end})
 end
 local resources={health=stat('health',{base=50,current=50,modifier=0}),
  magicka=stat('magicka',{base=50,current=50,modifier=0}),
  fatigue=stat('fatigue',fatigueValues)}
 local skill=stat('conjuration',{base=5})
 local willpower=stat('willpower',{base=30,modifier=12,damage=5})
 local ai={};for _,id in ipairs({'fight','flee','alarm','hello'})do ai[id]=stat(id,{base=30,modifier=0})end
 types.Actor.stats={dynamic={},attributes={willpower=function(o)assert(o==self);return willpower end},ai={}}
 for id,resource in pairs(resources)do types.Actor.stats.dynamic[id]=function(o)assert(o==self);return resource end end
 for id,value in pairs(ai)do types.Actor.stats.ai[id]=function(o)assert(o==self);return value end end
 types.NPC.stats.skills.conjuration=function(o)assert(o==self);return skill end
 local magnitude={resistmagicka=15,weaknesstomagicka=50,reflect=9}
 local effects={getEffect=function(_,id)
  return {magnitude=id=='silence' and f.silence or id=='sound' and 0 or magnitude[id] or 0}
 end,modify=function(_,delta,id)
  assert(id=='resistmagicka' or id=='weaknesstomagicka','must not change native Reflect or Sound/Silence')
  magnitude[id]=magnitude[id]+delta;f.effectWrites=f.effectWrites+1
 end}
 types.Actor.activeEffects=function(o)assert(o==self);return effects end
 types.Actor.isDead=function(o)return o==self and resources.health.current<=0 or o.dead==true end
 types.Actor.setStance=function()end
 types.Actor.spells=function(o)assert(o==self);return {clear=function()f.clears=f.clears+1 end}end
 local core={isWorldPaused=function()return f.paused end,
  sendGlobalEvent=function(name,data)f.events[#f.events+1]={name=name,data=data}end,
  magic={spells={records={}}}}
 package.loaded['openmw.types']=types;package.loaded['openmw.core']=core
 package.loaded['scripts.Requiem.ward_actor_rules']=nil -- Each fixture replaces native type identities.
 package.loaded['scripts.Requiem.debug_log']={print=function(text)f.logs[#f.logs+1]=text end,enabled=function()return false end}
 package.loaded['scripts.Requiem.casting_vfx']={update=function()end,release=function()end,start=function()return true,{}end,stop=function()end}
 package.loaded['scripts.Requiem.magic_cost_rules']={getCostBreakdown=function(id)assert(id==cfg.spellId);return {finalCost=10}end}
 package.loaded['scripts.Requiem.casting_status_rules']=nil
 a.anim.hasGroup=function()return true end
 local play=a.I.AnimationController.playBlendedAnimation
 a.I.AnimationController.playBlendedAnimation=function(group,options)
  local copy={};for k,v in pairs(options)do copy[k]=v end
  copy.autoDisable=false -- Clock fixture accepts recovery playback too.
  play(group,copy)
 end
 a.I.RequiemIllusionControl={isControlled=function()return f.controlled end,
  getSoundPenalty=function()return f.penalty end}
 a.I.AI={startPackage=function(p)
  assert(p.type=='Combat' and p.target==player);f.starts=f.starts+1
  if p.cancelOther then f.packages={}end;table.insert(f.packages,1,p)
 end,getActiveTarget=function(kind)
  local p=f.packages[1];return p and p.type==kind and p.target or nil
 end,filterPackages=function(fn)
  local keep={};for _,p in ipairs(f.packages)do if fn(p)then keep[#keep+1]=p end end;f.packages=keep
 end}
 a.I.RequiemConjuration={canDirectCast=function(id)return id==cfg.spellId end,
  castDirect=function(id,context)
   assert(id==cfg.spellId and not context.empowered and context.source=='npc-quick')
   f.executed=f.executed+1;return true,'summon-'..f.executed
  end}
 local perks=dofile('scripts/Requiem/actor_perks.lua');a.I.RequiemActorPerks=perks.interface
 self.sendEvent=function(_,name,data)
  assert(name=='RequiemNpcPerksSet')
  f.queue[#f.queue+1]=function()perks.eventHandlers[name](data)end
 end
 local npc=dofile('scripts/Requiem/casting_controller_npc.lua');a.I.RequiemNpcCasting=npc.interface
 local actor=dofile('scripts/Requiem/npc_magic_test_actor.lua')
 f.actor=actor;f.npc=npc;f.player=player;f.self=self;f.resources=resources;f.I=a.I;f.magnitude=magnitude;f.perks=perks
 f.ai=ai;f.willpower=willpower
 function f.flush()
  local queue=f.queue;f.queue={}
  -- Native SelfObject uses a setter-keyed map, not insertion order. Exercise
  -- the valid order where native Willpower actions follow all dynamic writes.
  for _,fn in ipairs(queue)do if f.statKinds[fn]~='willpower'then fn()end end
  for _,fn in ipairs(queue)do if f.statKinds[fn]=='willpower'then fn()end end
  f.defer=false
 end
 function f.step(dt)a.bump(dt);npc.engineHandlers.onUpdate(dt);actor.engineHandlers.onUpdate(dt)end
 function f.configure()
  actor.eventHandlers.RequiemNpcMagicTestConfigure({target=player})
  actor.engineHandlers.onUpdate(0)
  assert(f.starts==0 and #f.events==0 and not npc.interface.isCasting(),'must wait for native writes/perks')
  f.flush();actor.engineHandlers.onUpdate(0)
  assert(f.starts==1 and #f.events==1 and f.events[1].name=='RequiemNpcMagicTestActorReady')
  assert(f.events[1].data.actor==self and f.clears==1)
  near(magnitude.resistmagicka,0);near(magnitude.weaknesstomagicka,0);near(magnitude.reflect,9)
 end
 return f
end

local f=fixture();f.configure()
near(f.resources.health.current,cfg.health);near(f.resources.magicka.current,cfg.magicka)
near(f.willpower.base,0);near(f.willpower.modifier,0);near(f.willpower.damage,0)
near(f.resources.fatigue.base,90);near(f.resources.fatigue.current,90)
assert(f.resources.fatigue.base~=cfg.fatigue,'Old exact derived-base readiness would wait permanently')
local firstResource,lastSetup=nil,0
for index,write in ipairs(f.writes)do
 if write.label=='health'or write.label=='fatigue'or write.label=='magicka'then firstResource=firstResource or index
 else lastSetup=index end
end
assert(firstResource>lastSetup,'Fresh resource writes must be one-time last in Lua setup intent')
assert(f.I.RequiemActorPerks.isActive(cfg.perks[1]) and f.I.RequiemActorPerks.isActive(cfg.perks[2]))
assert(not f.I.RequiemActorPerks.isActive('requiem.conjuration.empowered_casting'))
local writes=#f.writes
f.penalty=100;f.step(cfg.initialAttackDelaySeconds)
assert(f.npc.interface.isCasting());near(f.npc.interface.getState().prepareTime,.9)
near(f.resources.magicka.current,cfg.magicka-10)
f.step(.5);assert(f.executed==0)
f.penalty=0;f.step(.39);assert(f.executed==0)
f.step(.02);assert(f.executed==1 and not f.npc.interface.isCasting())
f.step(cfg.recastDelaySeconds-.1);assert(not f.npc.interface.isCasting())
f.penalty=200;f.step(.11);near(f.npc.interface.getState().prepareTime,1.35)
f.step(.8);assert(f.executed==1)
f.step(.56);assert(f.executed==2)
near(f.resources.magicka.current,cfg.magicka-20)
assert(f.starts==1 and f.clears==1 and #f.writes>writes)
local paid=f.resources.magicka.current;writes=#f.writes
f.actor.eventHandlers.RequiemNpcMagicTestConfigure({target=f.player})
assert(#f.events==2 and #f.writes==writes and f.starts==1 and f.clears==1)
near(f.resources.magicka.current,paid)
report('PASS caster setup + actual NPC/Sound: queued local writes/perks confirm before one Combat seed; Quick Scamp repeats after completion cooldown;100/200% delay frozen, cost never refilled, duplicate setup repeats handshake only')

-- Native Silence/mental controls/cell/death/active AI gate decision requests.
for _,gate in ipairs({'silence','control','cell','dead','invalid','no-combat','foreign-combat','busy','pause'})do
 f=fixture();f.configure()
 if gate=='silence'then f.silence=1
 elseif gate=='control'then f.controlled=true
 elseif gate=='cell'then f.player.cell={}
 elseif gate=='dead'then f.resources.health.current=0
 elseif gate=='invalid'then f.player.valid=false
 elseif gate=='no-combat'then f.packages={}
 elseif gate=='foreign-combat'then f.packages={{type='Combat',target={id='other'}}}
 elseif gate=='busy'then assert(f.npc.interface.requestCast(cfg.spellId,nil,{mode='quick',source='foreign'}))
 elseif gate=='pause'then f.paused=true end
 f.actor.engineHandlers.onUpdate(100)
 assert(f.executed==0 and f.starts==1)
 if gate=='busy'then
  assert(f.npc.interface.getState().source=='foreign')
  f.actor.engineHandlers.onInactive();assert(f.npc.interface.getState().source=='foreign')
 else assert(not f.npc.interface.isCasting())end
end
report('PASS caster decision gates: Silence, mental control, other cell, dead/invalid target, absent/foreign/suspended Combat, busy and pause cannot request; inactive never cancels a foreign source')

-- An owned cast is refunded/canceled through the controller, while only its
-- private source and originally seeded player Combat may be retired.
f=fixture();f.configure();f.step(cfg.initialAttackDelaySeconds)
assert(f.npc.interface.isCasting());near(f.resources.magicka.current,cfg.magicka-10)
f.actor.engineHandlers.onInactive()
near(f.resources.magicka.current,cfg.magicka);assert(not f.npc.interface.isCasting() and #f.packages==1)
f.packages[#f.packages+1]={type='Combat',target={id='unrelated'}}
f.packages[#f.packages+1]={type='Follow',target=f.player}
f.actor.eventHandlers.RequiemNpcMagicTestStop()
assert(#f.packages==2 and f.packages[1].target.id=='unrelated' and f.packages[2].type=='Follow')
near(f.ai.fight.base,0);near(f.ai.fight.modifier,0)
near(f.magnitude.resistmagicka,15);near(f.magnitude.weaknesstomagicka,50);near(f.magnitude.reflect,9)
-- Failed object removal leaves the fixture running locally. Even a queued
-- setup/stat change and renewed native Combat cannot resume its test attack.
f.ai.fight.base=100;f.ai.fight.modifier=25
table.insert(f.packages,1,{type='Combat',target=f.player})
f.npc.engineHandlers.onUpdate(shipped.magicCasting.npc.minimumRecastDelaySeconds)
assert(f.npc.interface.requestCast(cfg.spellId,nil,{mode='quick',source='foreign'}))
f.actor.engineHandlers.onUpdate(100)
near(f.ai.fight.base,0);near(f.ai.fight.modifier,0)
assert(#f.packages==2 and f.packages[1].target.id=='unrelated' and f.packages[2].type=='Follow')
assert(f.npc.interface.getState().source=='foreign','Stop must not cancel another controller request')
f.npc.interface.cancelCast('foreign-test-cleanup')
f.step(100);assert(f.executed==0 and f.starts==1)
-- Stop before deferred initial setup flushes must also win that write order.
f=fixture();f.actor.eventHandlers.RequiemNpcMagicTestConfigure({target=f.player})
f.actor.eventHandlers.RequiemNpcMagicTestStop();f.flush();f.actor.engineHandlers.onUpdate(100)
near(f.ai.fight.base,0);near(f.ai.fight.modifier,0)
assert(f.starts==0 and #f.events==0 and not f.npc.interface.isCasting())
f=fixture();f.configure();f.step(cfg.initialAttackDelaySeconds)
cfg.enabled=false;f.actor.engineHandlers.onUpdate(0);cfg.enabled=true
near(f.ai.fight.base,0);near(f.resources.magicka.current,cfg.magicka)
assert(#f.packages==0 and not f.npc.interface.isCasting(),'Disabled fixture must become passive and cancel only its request')

-- A pending current save may retain native stat writes while losing its queued
-- Lua perk event. Re-handshake only that event after actor/perk onLoad ordering.
f=fixture();f.actor.eventHandlers.RequiemNpcMagicTestConfigure({target=f.player})
local pendingSaved=f.actor.engineHandlers.onSave();assert(pendingSaved.pending and not pendingSaved.configured)
f.queue[#f.queue]=nil -- Initial Lua perk event lost, native stat actions survived.
f.flush();near(f.resources.health.current,cfg.health)
near(f.resources.fatigue.base,90)
f.resources.health.current=cfg.health-25;f.resources.magicka.current=cfg.magicka-35
-- A racial/Intelligence recalculation may also replace the native Magicka base.
f.resources.magicka.base=cfg.magicka/2
local pendingWrites=#f.writes
f.actor=dofile('scripts/Requiem/npc_magic_test_actor.lua');f.actor.engineHandlers.onLoad(pendingSaved)
f.perks.engineHandlers.onLoad({}) -- Perk authority loads after the fixture.
f.actor.engineHandlers.onUpdate(0)
assert(#f.queue==1 and f.starts==0 and #f.events==0 and #f.writes==pendingWrites)
f.actor.engineHandlers.onUpdate(cfg.retryDelaySeconds/2)
assert(#f.queue==1,'Pending retry must not flood queued local events')
local waits=0;for _,line in ipairs(f.logs)do if line:find('SETUP WAIT',1,true)then waits=waits+1 end end
assert(waits==1,'Repeated same setup reason must not log every frame')
f.queue={} -- Another undelivered event still cannot refill resources or start AI.
f.actor.engineHandlers.onUpdate(cfg.retryDelaySeconds/2)
assert(#f.queue==1 and f.starts==0 and #f.writes==pendingWrites)
f.flush();f.actor.engineHandlers.onUpdate(0)
assert(f.starts==1 and #f.events==1 and #f.writes==pendingWrites and f.clears==1)
near(f.resources.health.current,cfg.health-25);near(f.resources.magicka.current,cfg.magicka-35)
near(f.resources.fatigue.base,90);near(f.resources.magicka.base,cfg.magicka/2)
f.actor.engineHandlers.onUpdate(0)
assert(f.starts==1 and #f.events==1 and #f.queue==0 and #f.writes==pendingWrites)
report('PASS caster pending current save: native Willpower recalculation changes Fatigue base; changed derived Fatigue/Magicka plus lost perk event resume at bounded retry after actor/perk load ordering; damaged health/drained magicka never refill; one confirmation/Combat/ready only, bounded wait diagnostic')

-- Current load restores the exact target/cooldown/owned corrections, without
-- stats, perk events, Combat, an old request, or additive effect reinjection.
f=fixture();f.configure();f.step(cfg.initialAttackDelaySeconds)
local saved=f.actor.engineHandlers.onSave()
near(saved.remaining,cfg.recastDelaySeconds)
f.npc.engineHandlers.onLoad(f.npc.engineHandlers.onSave());near(f.resources.magicka.current,cfg.magicka)
local writesBefore=#f.writes;local effectBefore=f.effectWrites
f.actor=dofile('scripts/Requiem/npc_magic_test_actor.lua');f.actor.engineHandlers.onLoad(saved)
f.actor.engineHandlers.onUpdate(cfg.recastDelaySeconds-.1)
assert(not f.npc.interface.isCasting() and #f.writes==writesBefore and f.effectWrites==effectBefore and f.starts==1 and #f.events==1)
f.packages={};f.actor.engineHandlers.onUpdate(100)
assert(f.starts==1 and not f.npc.interface.isCasting(),'Calm-cleared Combat must never be restarted on load')
f.resources.health.current=0;f.actor.engineHandlers.onUpdate(100)
assert(f.starts==1 and #f.events==1)
report('PASS caster ownership/current save: own transient cast cancels/refunds; Stop remains passive through delayed removal/queued setup while preserving foreign AI/source and removing only own MR deltas; saved cooldown survives without stat/perk/Combat/payment/source replay or dead respawn')
