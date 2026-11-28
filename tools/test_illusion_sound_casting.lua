-- Actual PLAYER casting branches, complete NPC controller and shared animation
-- timeline. Engine input/effects/payment are mocks, not native game validation.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function near(a,b)assert(math.abs(a-b)<1e-6,debug.traceback(tostring(a)..' ~= '..tostring(b)))end
local playerPrefix=assert(read('tools/test_illusion_silence_casting.lua'):match('^(.-)\nlocal scroll\n'))
local animationPrefix=assert(read('tools/test_prepared_animation.lua'):match('^(.-)\nfor _,fp in ipairs'))
local function animationFixture()
 package.loaded['scripts.Requiem.cast_animation']=nil
 return assert(loadstring(animationPrefix..'\n'..[[
return {self=self,I=I,anim=anim,router=router,timeline=timeline,tick=tick,
 bump=function(dt)if playing then clock=clock+speed*dt end end,
 speed=function()return speed end,clock=function()return clock end}
]]))()
end
local function playerFixture()
 local f=assert(loadstring(playerPrefix..'\n'..[[
return {f=f,e=e,I=I,
 bank=function()return bank end,
 resetBank=function()assert(next(owed)==nil);bank=100 end,
 counts=function()return {reserve=reserves,refund=refunds,commit=commits}end}
]]))()
 local t=animationFixture()
 local status={native=0,owned=0,silence=0,soundReads=0}
 f.f.Actor.activeEffects=function()return {getEffect=function(_,id)
  if id=='sound'then status.soundReads=status.soundReads+1;return {magnitude=status.native}end
  assert(id=='silence');return {magnitude=status.silence}
 end}end
 f.I.RequiemIllusionControl={getSoundPenalty=function()return status.owned end}
 f.costMultipliers={}
 local reserve=f.I.RequiemMagicCostTransaction.reserveDirectCast
 f.I.RequiemMagicCostTransaction.reserveDirectCast=function(id,multiplier,source)
  f.costMultipliers[#f.costMultipliers+1]=multiplier;return reserve(id,multiplier,source)
 end
 -- The helper sees the actor-local interface, even though the standalone
 -- animation fixture has its own mock rendering interface.
 package.loaded['openmw.types']={Actor=f.f.Actor}
 package.loaded['openmw.interfaces']=f.I
 package.loaded['scripts.Requiem.casting_status_rules']=nil
 f.e.castingStatus=require('scripts.Requiem.casting_status_rules')
 f.e.startPreparationAnimation=function(seconds,p,mode,id)
  return t.timeline.start(t.router.resolve(p,mode),seconds,id)
 end
 f.e.stopPreparationAnimation=function(_,release)
  if release then return t.timeline.resume()end
  t.timeline.cancel();return true
 end
 f.e.preparationAnimationReady=function()return t.timeline.phase()=='hold'end
 f.I.RequiemChannelAnimation={getPhase=t.timeline.phase,isActive=function()return t.timeline.phase()~='none'end}
 f.e.startPreparedWindupSound=function(_,_,seconds)f.windup=seconds end
 f.e.triggerUnprofiled=function()f.nativeCasts=(f.nativeCasts or 0)+1 end
 f.status=status;f.animation=t
 function f.step(dt)t.tick(dt);f.f.frame(dt)end
 function f.choose(id,empowered)
  status.silence=0;status.native=0;status.owned=0
  f.f.choose(id);f.resetBank()
  f.e.empoweredForReady=function(p)return empowered==true,f.f.profiles.empoweredDefinition(p)end
 end
 function f.begin(mode)
  if mode=='quick'then f.f.quick(true)else f.f.use(true)end
  f.step(0)
 end
 function f.isReady(mode)return mode=='quick' and f.e.profileReady or mode~='quick' and f.e.readyPrepared end
 function f.release(mode,fps)
  if mode=='quick'then f.f.quick(false)else f.f.use(false)end
  f.step(0)
  for _=1,fps do f.step(1/fps)end
 end
 return f
end

local f=playerFixture()
local helper=f.e.castingStatus
near(helper.castTimeMultiplier(f.f.self),1)
f.status.native=50;near(helper.castTimeMultiplier(f.f.self),1.5)
f.status.owned=100;near(helper.castTimeMultiplier(f.f.self),2)
f.status.native=200;near(helper.castTimeMultiplier(f.f.self),3)
near(helper.castTimeMultiplier(f.f.self,{kind='scroll'}),1)
f.status.native=-20;f.status.owned=0/0;near(helper.castTimeMultiplier(f.f.self),1)
f.status.native=math.huge;f.status.owned=-3;near(helper.castTimeMultiplier(f.f.self),1)
f.I.RequiemIllusionControl.getSoundPenalty=function()error('unavailable interface')end
f.status.native=50;near(helper.castTimeMultiplier(f.f.self),1.5)
report('PASS Sound shared helper: native/confirmed owned maximum, no stacking; finite nonnegative values, unavailable interface and scroll bypass')

-- Both deadlines and actual windup animation use one start snapshot. Mid-cast
-- expiry/stronger refresh does not move it; READY waits and normal-speed release
-- remain independent of the new factor at three representative frame rates.
for _,fps in ipairs({30,60,144})do
 for _,percent in ipairs({50,100})do
  for _,source in ipairs({'owned','native'})do
  for _,mode in ipairs({'quick','normal','empowered'})do
   f=playerFixture();f.choose('requiem_alt_knock_1',mode=='empowered')
   f.status.owned=source=='owned' and percent or 25;f.status.native=source=='native' and percent or 25
   local d=f.f.counters().dispatch
   f.begin(mode)
   local target=f.f.profiles.prepareTime(f.f.profiles.get('requiem_alt_knock_1'),mode=='empowered')*(1+percent/100)
   near(f.windup,target)
   near(mode=='quick' and f.e.pressPreparationSeconds or f.e.readyPreparationSeconds,target)
   assert(f.counts().reserve==1 and f.bank()==90 and not f.isReady(mode))
   near(f.costMultipliers[1],mode=='empowered' and 1.5 or 1)
   local samples=f.status.soundReads;local elapsed=0
   while elapsed+1/fps<target-1e-5 do
    f.step(1/fps);elapsed=elapsed+1/fps
    if elapsed<target/2 then f.status.owned=0;f.status.native=0
    else f.status.owned=200;f.status.native=300 end
    assert(not f.isReady(mode),'preparation completed before its frozen Sound deadline')
   end
   f.step(1/fps);elapsed=elapsed+1/fps
   if not f.isReady(mode)then f.step(1/fps);elapsed=elapsed+1/fps end
   assert(f.isReady(mode) and elapsed>=target-1e-5 and elapsed<target+2/fps)
   assert(f.status.soundReads==samples,'Sound was resampled while preparing')
   local clock=f.animation.clock()
   for _=1,fps do f.step(1/fps)end
   near(f.animation.clock(),clock);near(f.animation.speed(),0)
   assert(f.f.counters().dispatch==d and f.counts().refund==0)
   f.release(mode,fps)
   assert(f.f.counters().dispatch==d+1 and f.counts().commit==1 and f.counts().refund==0 and f.bank()==90)
   -- Recovery uses the configured normal release speed, never its Sound factor.
   assert(f.animation.timeline.phase()=='none' or f.animation.speed()==require('scripts.Requiem.balance_config').magicCasting.channelAnimation.releaseSpeed)
  end
  end
 end
end
report('PASS Sound PLAYER30/60/144FPS: native/owned Quick/Prepared Normal/Empowered use50/100% snapshot for complete deadline+actual windup; expiry/refresh stable, READY hold and one normal-speed release, unchanged cost multiplier')

-- Exercise the non-animation fallback thresholds too: they must use the same
-- saved deadline rather than recomputing the original profile time.
for _,mode in ipairs({'quick','normal'})do
 f=playerFixture();f.choose('requiem_alt_knock_1',false);f.status.owned=100;f.begin(mode)
 f.animation.timeline.cancel()
 if mode=='quick'then f.e.preparationAnimationStarted=false else f.e.readyAnimationStarted=false end
 f.status.owned=0;f.status.native=0
 f.step(.31);assert(not f.isReady(mode))
 f.step(.30);assert(f.isReady(mode))
 f.e.resetInput('threshold-test');assert(f.counts().refund==1 and f.bank()==100)
end
for _,mode in ipairs({'quick','normal','empowered'})do
 f=playerFixture();f.choose('requiem_alt_knock_1',mode=='empowered');f.status.owned=100;f.begin(mode)
 f.step(.31);assert(not f.isReady(mode));f.release(mode,60)
 assert(f.counts().refund==1 and f.counts().commit==0 and f.bank()==100 and f.f.counters().dispatch==0)
 f=playerFixture();f.choose('requiem_alt_knock_1',mode=='empowered');f.status.owned=100;f.begin(mode)
 f.status.silence=1;f.step(.1)
 assert(f.counts().refund==1 and f.bank()==100 and f.f.counters().dispatch==0)
end
report('PASS Sound PLAYER: non-animation repeated thresholds remain frozen; early release and Silence refund once without effect')

-- Newly begun concentration preparation is slowed; its already activated
-- provider is never restarted or delayed by later Sound changes.
for _,fps in ipairs({30,60,144})do
 f=playerFixture();f.choose('requiem_detect_life_spell',false);f.status.owned=100
 local active,starts=false,0
 f.I.RequiemDetectChannel={canStart=function()return true end,isActive=function()return active end,
  cancelPreparation=function()end,setExternalActive=function(v)active=v;if v then starts=starts+1 end;return true end}
 f.begin('quick');near(f.e.channelPreparation.duration,.7);near(f.windup,.7)
 for _=1,math.floor(.6*fps)do f.step(1/fps)end
 assert(not active and starts==0);f.status.owned=0
 for _=1,math.ceil(.2*fps)do f.step(1/fps)end
 assert(active and starts==1 and not f.e.channelPreparation)
 f.status.owned=100;for _=1,fps do f.step(1/fps)end
 assert(active and starts==1 and f.counts().reserve==0)
 f.f.quick(false);f.step(0);assert(not active)
end
report('PASS Sound PLAYER channels: only new preparation slowed; frozen activation, no reserve and already-active provider unchanged')

-- Enchanted items keep their native no-profile route. Verified release scrolls
-- keep ordinary preparation speed and real one-copy receipt under both statuses.
f=playerFixture();f.f.chooseItem();f.status.owned=100;f.status.native=100;f.status.silence=1
f.begin('quick');f.step(.1);f.f.quick(false);f.step(0)
assert(f.nativeCasts==1 and f.counts().reserve==0 and f.status.soundReads==0)
local scroll
for _,def in ipairs(f.f.rules.definitions())do
 if def.castType=='release' and f.f.profiles.releaseExecutor(f.f.profiles.get(def.spellId))=='ability-direct'then scroll=def;break end
end
assert(scroll)
for _,mode in ipairs({'quick','normal'})do
 f=playerFixture();local stack=f.f.select(scroll,2)
 f.status.owned=100;f.status.native=100;f.status.silence=1;f.begin(mode)
 near(f.windup,f.f.profiles.prepareTime(f.f.profiles.get(scroll.spellId),false))
 for _=1,60 do f.step(1/60)end
 assert(f.isReady(mode));f.release(mode,60);f.f.payAndComplete()
 assert(stack.count==1 and f.f.counters().dispatch==1 and f.counts().reserve==0 and f.status.soundReads==0)
end
report('PASS Sound items: multi-frame native enchanted item unchanged; paid Quick/Prepared scrolls use normal speed/free receipt despite Sound+Silence')

-- Full NPC controller shares the native/owned snapshot and real timeline.
local function npcFixture()
 local t=animationFixture()
 local status={native=0,owned=0,silence=0}
 local stat={current=100,base=100,modifier=0}
 local executed=0
 t.self.id='npc';t.self.recordId='npc';t.self.position={x=0,y=0,z=0}
 package.loaded['openmw.types']={Actor={STANCE={Spell=1},setStance=function()end,
  activeEffects=function()return {getEffect=function(_,id)return {magnitude=id=='sound' and status.native or status.silence}end}end,
  stats={dynamic={magicka=function()return stat end,health=function()return {current=100}end}}}}
 package.loaded['openmw.core']={isWorldPaused=function()return false end,magic={spells={records={}}}}
 package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
 package.loaded['scripts.Requiem.casting_vfx']={update=function()end,release=function()end,start=function()return true,{}end,stop=function()end}
 package.loaded['scripts.Requiem.magic_cost_rules']={getCostBreakdown=function()return {finalCost=10}end}
 package.loaded['scripts.Requiem.casting_status_rules']=nil
 t.I.RequiemActorPerks={isActive=function()return true end}
 t.I.RequiemIllusionControl={getSoundPenalty=function()return status.owned end}
 t.I.RequiemConjuration={castDirect=function()executed=executed+1;return true,'summon'end}
 local npc=dofile('scripts/Requiem/casting_controller_npc.lua')
 return {api=npc.interface,status=status,stat=stat,timeline=t.timeline,
  casts=function()return executed end,
  step=function(dt)t.bump(dt);npc.engineHandlers.onUpdate(dt)end}
end
for _,fps in ipairs({30,60,144})do
 for _,mode in ipairs({'quick','ready','empowered'})do
  local n=npcFixture();n.status.native=50;n.status.owned=100
  assert(n.api.requestCast('requiem_conj_summon_scamp',nil,{mode=mode,readyHoldSeconds=.5}))
  local s=n.api.getState();near(s.prepareTime,.9);near(n.stat.current,mode=='empowered' and 85 or 90)
  for _=1,math.floor(.8*fps)do n.step(1/fps)end
  assert(n.api.getState().phase=='preparing' and n.casts()==0)
  n.status.owned=0;n.status.native=0
  for _=1,math.ceil(.11*fps)do n.step(1/fps)end
  if mode=='quick'then assert(n.casts()==1 and not n.api.isCasting())
  else
   assert(n.api.getState().phase=='ready' and n.casts()==0)
   n.status.owned=200
   for _=1,math.ceil(.6*fps)do n.step(1/fps)end
   for _=1,fps do n.step(1/fps)end
   assert(n.casts()==1 and not n.api.isCasting())
  end
 end
end
for _,reason in ipairs({'cancel','silence'})do
 local n=npcFixture();n.status.owned=100
 assert(n.api.requestCast('requiem_conj_summon_scamp',nil,{mode='empowered'}))
 n.step(.5);assert(n.api.getState().phase=='preparing')
 if reason=='cancel'then assert(n.api.cancelCast('test'))else n.status.silence=1;n.step(.1)end
 near(n.stat.current,100);assert(n.casts()==0 and not n.api.isCasting())
 n.status.silence=0;for _=1,60 do n.step(1/60)end
 near(n.stat.current,100);assert(n.casts()==0)
end
report('PASS Sound full NPC30/60/144FPS: Quick/Ready/Empowered frozen deadline, native+owned nonstacking, unchanged READY hold/payment/release; cancellation and Silence refund without retry')
