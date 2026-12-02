-- Actual shared timeline and player controller branches; mocked animation clock.
-- Does not establish first-/third-person visual correctness in OpenMW.
local report=print
local function near(a,b)assert(math.abs(a-b)<1e-5,tostring(a)..' ~= '..tostring(b))end
local clock,speed,playing,plays,cancels=0,0,nil,0,0
local firstPerson=false
local function keyTime(key)
 local base=firstPerson and 195.46667 or 291.60001
 if key=='spellcast: target start' then return base end
 if key=='spellcast: target release' then return base+14/15 end
 if key=='spellcast: target stop' then return base+2 end
 if key=='spellcast: self start' then return base+3 end
 if key=='spellcast: self release' then return base+3+14/15 end
 if key=='spellcast: self stop' then return base+5 end
 if key:match(': ready$')then return key:find('channel',1,true) and 10.92 or 10.65 end
 if key:find('requiemcast',1,true) and key:match(': release$')then
  if key:find('channel',1,true)then return (key:find('both:',1,true) or key:find('ritual',1,true)) and 11.02 or 10.94 end
  return 10.92
 end
 if key:match(': start$')then return 10 end
 if key:match(': release$')then return 10.34 end
 if key:match(': stop$')then return 11.6 end
 return -1
end
local anim={BONE_GROUP={RightArm=1,LeftArm=2,Torso=3},PRIORITY={Block=1},BLEND_MASK={LeftArm=4,RightArm=8,UpperBody=14},
 getTextKeyTime=function(_,k)return keyTime(k)end,
 getCurrentTime=function(_,g)return playing==g and clock or nil end,
 setSpeed=function(_,g,v)assert(playing==g);speed=v end,
 cancel=function(_,g)cancels=cancels+1;if playing==g then playing=nil end end}
local I={AnimationController={playBlendedAnimation=function(g,o)
 plays=plays+1;playing=g;clock=keyTime(g..': '..o.startKey);speed=o.speed
 if g:match('both$')then assert(o.blendMask==12 and o.priority[anim.BONE_GROUP.Torso]==nil,'arm-only KF must preserve native Neck/Camera owner')end
 assert(o.autoDisable==false and o.loops==0)
end}}
local occupiedSlot
local self={controls={},ATTACK_TYPE={NoAttack=0}}
package.loaded['openmw.animation']=anim;package.loaded['openmw.self']=self
package.loaded['openmw.interfaces']=I
package.loaded['openmw.types']={Actor={EQUIPMENT_SLOT={CarriedLeft=1,CarriedRight=2},
 getEquipment=function(_,slot)return slot==occupiedSlot and {} or nil end}}
local router=require('scripts.Requiem.cast_animation')
local timeline=router.new(function()end)
local function tick(dt)if playing then clock=clock+speed*dt end;timeline.update(dt)end
local function advance(seconds,dt)for i=1,math.floor(seconds/dt+.5)do tick(dt)end end
for _,fp in ipairs({false,true})do firstPerson=fp
 for _,duration in ipairs({.45,1.60})do
  for _,hold in ipairs({.1,1,5})do
   local route=router.resolve({animationProfile='boundWeapon'},'preparedEmpowered')
   assert(route.group=='requiemcastaimedboth' and route.backend=='Requiem')
   assert(timeline.start(route,duration,'test'))
   local n=plays;advance(duration,.01);assert(timeline.phase()=='hold');near(speed,0)
   near(clock,keyTime('requiemcastaimedboth: ready'))
   local frozen=clock;advance(hold,.01);near(clock,frozen);assert(plays==n)
   assert(timeline.resume());near(clock,frozen);assert(plays==n)
   advance(.09,.01);assert(timeline.phase()=='release')
   tick(.18);assert(timeline.phase()=='recovery' and plays==n)
   advance(1.1,.01);assert(timeline.phase()=='none')
  end
 end
end
report('PASS: both source timing sets; .45/1.60s READY; .1/1/5s freeze; same animation resumes; release-key latch; recovery')
-- Run actual player begin/hold/end/finalize branches with real timeline.
local function read(p)local f=assert(io.open(p));local s=f:read('*a');f:close();return s end
local src=read('scripts/Requiem/casting_controller_player.lua')
local profiles=require('scripts.Requiem.spell_cast_profiles')
do
 local profile=assert(profiles.get('requiem_lightning_storm'))
 local route=router.resolve(profile,'masterRitual')
 assert(route.group=='requiemcastritualchannelboth' and route.hands=='both' and route.isChannel)
 assert(timeline.start(route,profile.prepareTime,'requiem_lightning_storm'))
 assert(not timeline.adoptChannelHold(),'ritual adopted before its release marker')
 advance(profile.prepareTime,.01);assert(timeline.resume())
 advance(.29,.01);assert(timeline.phase()=='recovery')
 local before,at=plays,clock
 assert(timeline.adoptChannelHold() and timeline.phase()=='hold')
 advance(5,.01);near(clock,at);assert(plays==before,'held Storm replayed the windup')
 timeline.cancel()
 report('PASS Lightning Storm: two arm lanes, 2.4s preparation, marker-gated same-group adoption and five-second stable channel pose')
end
local presentation=require('scripts.Requiem.balance_config').magicCasting
assert(presentation.showSpellReadyMessage==false and presentation.showPowerReadyMessage==false)
local calm=assert(profiles.get('requiem_illusion_calm_touch'))
local calmNormal=router.resolve(calm,'preparedNormal')
assert(calmNormal.backend=='Requiem' and calmNormal.group=='requiemcastaimedleft')
assert(router.resolve(calm,'quick').group=='requiemcastaimedleft')
local calmEmpowered=router.resolve(calm,'preparedEmpowered')
assert(calmEmpowered.backend=='Requiem' and calmEmpowered.group=='requiemcastaimedboth'
    and calmEmpowered.startKey=='start' and calmEmpowered.releaseKey=='release')
for _,id in ipairs({'requiem_illusion_calm_target','requiem_illusion_fear_touch',
        'requiem_illusion_fear_target','requiem_illusion_courage_touch','requiem_illusion_charm_touch','requiem_illusion_silence_target','requiem_illusion_sound_target','requiem_illusion_frenzy_target',
        'requiem_illusion_sleep_touch','requiem_illusion_sleep_target','requiem_illusion_calm_mass','requiem_illusion_fear_mass','requiem_illusion_frenzy_mass',
        'requiem_illusion_sleep_mass','requiem_illusion_nightmare'})do
 local profile=assert(profiles.get(id))
 assert(router.resolve(profile,'preparedNormal').group=='requiemcastaimedleft')
 assert(router.resolve(profile,'quick').group=='requiemcastaimedleft')
 local route=router.resolve(profile,'preparedEmpowered')
 assert(route.backend=='Requiem' and route.group=='requiemcastaimedboth'
  and route.startKey=='start' and route.releaseKey=='release')
end
local selected,empowered,movable,stance,magicka,effects,reserves,commits,refunds,vfx,ritualLocked
local env=setmetatable({profiles=profiles,I=I,Actor={canMove=function()return movable end},self=self,cfg={showSpellReadyMessage=presentation.showSpellReadyMessage,showPowerReadyMessage=presentation.showPowerReadyMessage},
 castingStatus={blocksMagic=function()return false end,magicAttempt=function()return true end,blocksSpell=function()return false end,castTimeMultiplier=function()return 1 end}, -- unaffected animation fixtures
 lower=function(v)return string.lower(tostring(v or ''))end,number=function(v,d)return tonumber(v)or d end,
 channelSpellProvider=function()return nil end,
 selectedStaffEnchantment=function()return false end,
 selectedSpellId=function()return selected end,spellStance=function()return stance end,
 setCastMode=function()end,profileUsesDirectExecutor=function()return true end,
 setRitualMovementLocked=function(value)ritualLocked=value end,
 empoweredForReady=function(p)return empowered and profiles.empoweredDefinition(p)~=nil,profiles.empoweredDefinition(p)end,
 reserveDirectMagicCost=function(_,mult)reserves=reserves+1;magicka=magicka-10*mult;return true,10*mult end,
 refundReservedMagicCost=function(token)refunds=refunds+1;magicka=magicka+token end,
 executeProfiledRelease=function(_,_,_,_,_,token)effects=effects+1;commits=commits+1;return true end,
 startCastingVfx=function()vfx=vfx+1 end,stopCastingVfx=function()end,
 startPreparedWindupSound=function()end,stopPreparedWindupSound=function()end,stopPreparedAudio=function()end,
 startPreparationAnimation=function(t,p,mode,id)return timeline.start(router.resolve(p,mode),t,id)end,
 stopPreparationAnimation=function(_,finish)if finish then return timeline.resume()end;timeline.cancel();return true end,
 preparationAnimationReady=function()return timeline.phase()=='hold'end,
 L=function(k)return k end,ui={showMessage=function(message)
  assert(message~='CastingControllerSpellReady'and message~='CastingControllerEmpoweredReady'and message~='CastingControllerPowerReady','readiness popup was not disabled')
 end},requiemDebugEnabled=function()return false end},{__index=_G})
I.RequiemChannelAnimation={getPhase=timeline.phase}
local function install(name,nextName)
 local part=assert(src:match('(local function '..name..'%b().-)\nlocal function '..nextName))
 local f=assert(loadstring(part..'\nreturn '..name));setfenv(f,env);env[name]=f()
end
install('resetReadyState','beginReadyPress');install('beginReadyPress','updateReadyHeld')
install('updateReadyHeld','endReadyPress');install('endReadyPress','finishReadyRelease')
install('finishReadyRelease','applyNativePulse')
local function reset(id,emp)
 timeline.cancel();env.resetReadyState();selected=id;empowered=emp;movable=true;stance=true
 magicka=100;effects=0;reserves=0;commits=0;refunds=0;vfx=0;ritualLocked=false
 occupiedSlot=nil
end
local function prepare()
 env.beginReadyPress();assert(env.readyProfile)
 advance(profiles.prepareTime(profiles.get(selected),env.readyEmpowered),.01)
 env.updateReadyHeld(2);assert(env.readyPrepared)
end
local releaseIds={}
for id,p in pairs(require('scripts.Requiem.balance_config').magicCasting.spells)do
 -- The private Soultrap staff payload is not a player-prepared spell. It has
 -- its own paid staff gesture, not the public spell preparation policy.
 if p.type=='release' and not p.masterRitual
  and id~=require('scripts.Requiem.balance_config').staffTest.soultrap.spellId then releaseIds[#releaseIds+1]=id end
end
reset('requiem_fire_storm',false);env.beginReadyPress()
assert(ritualLocked and reserves==1 and not env.readyReleasePending)
env.endReadyPress();assert(not ritualLocked and refunds==1 and effects==0)
reset('requiem_fire_storm',false);env.beginReadyPress()
advance(2,.01);env.updateReadyHeld(2)
assert(ritualLocked and env.readyPrepared and not env.readyReleasePending and effects==0)
advance(5,.01);env.updateReadyHeld(5)
assert(ritualLocked and not env.readyReleasePending and effects==0
    and timeline.phase()=='hold','release spell must not auto-activate while held')
env.endReadyPress();assert(ritualLocked and env.readyReleasePending
    and timeline.phase()=='release' and refunds==0 and effects==0)
reset('requiem_fire_storm',false);env.beginReadyPress()
advance(2,.01);env.updateReadyHeld(2)
assert(not env.readyReleasePending and timeline.phase()=='hold')
env.endReadyPress();assert(env.readyReleasePending and timeline.phase()=='release')
advance(.29,.01);assert(timeline.phase()=='recovery')
env.finishReadyRelease();assert(effects==1 and commits==1 and not ritualLocked)
report('PASS Fire Storm release: early cancel/refund, long READY hold, button-up then marker gate, one effect and movement unlock')
for _,slot in ipairs({1,2})do
 reset('requiem_fire_storm',false);occupiedSlot=slot;env.beginReadyPress()
 assert(not env.readyProfile and reserves==0 and effects==0 and not ritualLocked)
 for _,stage in ipairs({'windup','ready','release'})do
  reset('requiem_fire_storm',false);env.beginReadyPress()
  if stage~='windup'then advance(2,.01);env.updateReadyHeld(2)end
  if stage=='release'then env.endReadyPress();advance(.29,.01)end
  occupiedSlot=slot
  if stage=='release'then env.finishReadyRelease()else env.updateReadyHeld(0)end
  assert(not env.readyProfile and effects==0 and refunds==1 and magicka==100 and not ritualLocked,
   stage..' equipment change must cancel/refund the ritual')
 end
end
occupiedSlot=nil
report('PASS Fire Storm: both hands required before reservation and through windup/READY/release, with one refund and movement cleanup')
install('beginChannelPreparation','updateChannelPreparation')
install('updateChannelPreparation','resetPressState')
local channelActive,channelStarts=false,0
env.channelSpellProvider=function(id)
 if id=='requiem_frost_storm' or id=='requiem_lightning_storm' then return id end
end
env.channelInterface=function()return {canStart=function()return true end,isActive=function()return channelActive end}end
env.setChannel=function(active)
 if active then channelActive=true;channelStarts=channelStarts+1;timeline.cancel();return true end
 if env.channelPreparation then env.channelPreparation.cancel('release');env.channelPreparation=nil end
 channelActive=false;return true
end
I.RequiemChannelAnimation.isActive=function()return timeline.phase()~='none' end
for _,id in ipairs({'requiem_frost_storm','requiem_lightning_storm'})do
 local shouldLock=id=='requiem_lightning_storm'
 local preparation=profiles.prepareTime(profiles.get(id),false)
 reset(id,false);env.channelPreparation=nil;channelActive=false;channelStarts=0
 env.beginReadyPress();assert(ritualLocked==shouldLock and env.channelPreparation and channelStarts==0)
 if shouldLock then assert(timeline.group()=='requiemcastritualchannelboth') end
 env.endReadyPress();assert(not ritualLocked and channelStarts==0 and not channelActive)
 reset(id,false);env.channelPreparation=nil;channelActive=false
 env.beginReadyPress();advance(preparation,.01);env.updateReadyHeld(preparation)
 assert(ritualLocked==shouldLock and channelStarts==0 and timeline.phase()=='release')
 env.endReadyPress();assert(not ritualLocked and channelStarts==0)
 reset(id,false);env.channelPreparation=nil;channelActive=false
 env.beginReadyPress();advance(preparation,.01);env.updateReadyHeld(preparation)
 advance(.29,.01);env.updateReadyHeld(.11)
 assert(channelActive and channelStarts==1 and ritualLocked==shouldLock)
 env.endReadyPress();assert(not ritualLocked and not channelActive)
end
env.channelSpellProvider=function()return nil end
report('PASS Master Ritual channels: no early start, marker-gated activation, Frost movement during preparation, Lightning sustained lock, release cleanup')
for _,id in ipairs(releaseIds)do
 reset(id,false);env.beginReadyPress();env.endReadyPress()
 assert(effects==0 and refunds==1 and magicka==100)
 for _,emp in ipairs({false,true})do
  reset(id,emp);prepare()
  local allowed=emp and profiles.empoweredDefinition(profiles.get(id))~=nil
  assert((playing:sub(-4)=='both')==allowed)
  local n=plays;advance(5,.01);env.updateReadyHeld(5)
  assert(effects==0 and reserves==1 and vfx==1 and plays==n)
  env.endReadyPress();assert(env.readyReleasePending and effects==0 and plays==n)
  advance(.29,.01);assert(timeline.phase()=='recovery');env.finishReadyRelease();env.finishReadyRelease()
  assert(effects==1 and commits==1 and refunds==0 and reserves==1)
 end
end
for _,held in ipairs({false,true})do
 reset('requiem_alt_knock_1',true)
 if held then prepare() else env.beginReadyPress() end
 selected='other';env.updateReadyHeld(0)
 assert(refunds==1 and effects==0 and magicka==100 and timeline.phase()=='none')
end
reset('requiem_alt_knock_1',true);env.beginReadyPress();env.endReadyPress()
assert(refunds==1 and effects==0 and magicka==100)
reset('requiem_alt_knock_1',true);prepare();env.endReadyPress();movable=false;env.updateReadyHeld(0)
assert(refunds==1 and effects==0 and magicka==100)
reset('requiem_alt_knock_1',true);prepare();playing=nil;tick(.01);env.updateReadyHeld(0)
assert(refunds==1 and effects==0)
report('PASS: actual Summon/Bound/Knock/MageArmor/Jump/Feather/Burden prepared branches; permission gates; one reserve/commit/effect/VFX; early/READY/release interruption and lost-animation refunds')
-- Actual Quick path for every release profile, including all six utilities.
install('resetPressState','beginPress');install('beginPress','updateHeld')
install('updateHeld','finishQuickRelease');install('finishQuickRelease','endPress');install('endPress','resetReadyState')
for _,id in ipairs(releaseIds)do
 if profiles.quickCastEnabled(profiles.get(id)) then
  reset(id,false);env.resetPressState();env.beginPress();env.endPress()
  assert(effects==0 and refunds==1)
  reset(id,false);env.resetPressState();env.beginPress()
  advance(profiles.prepareTime(profiles.get(id),false),.01);env.updateHeld(2)
  advance(5,.01);env.updateHeld(5);assert(effects==0 and env.profileReady)
  env.endPress();assert(effects==0 and env.quickReleasePending and timeline.phase()=='release')
  tick(.01);assert(effects==0 and timeline.phase()=='release')
  advance(.3,.01);assert(timeline.phase()=='recovery');env.finishQuickRelease()
  assert(effects==1 and reserves==1 and refunds==0)
  env.endPress();assert(effects==1)
  for _,interruption in ipairs({'selection','immobile','lost-animation'})do
   reset(id,false);env.resetPressState();env.beginPress()
   advance(profiles.prepareTime(profiles.get(id),false),.01);env.updateHeld(2);env.endPress()
   assert(env.quickReleasePending and effects==0)
   if interruption=='selection'then selected='other'
   elseif interruption=='immobile'then movable=false else timeline.cancel()end
   env.updateHeld(0);assert(not env.quickReleasePending and effects==0 and refunds==1 and magicka==100)
   env.finishQuickRelease();assert(effects==0 and refunds==1)
  end
  reset(id,false);env.resetPressState();env.beginPress();selected='other';env.updateHeld(.01)
  assert(effects==0 and refunds==1 and env.pressKind==nil)
 end
end
report('PASS: all Quick-enabled release spells early cancel/refund, hold without effect, release once, selection interrupt; no OSSC fallback')
env.resetPressState();env.pressKind='legacy-normal';env.pressElapsed=0;env.updateHeld(1)
assert(env.powerReady,'legacy readiness path was not exercised');env.resetPressState()
report('PASS: actual Ready/Empowered/Quick/legacy readiness paths keep all readiness popups disabled')

-- Actual NPC controller uses the same policy/timeline, with an AI READY timer.
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
package.loaded['scripts.Requiem.casting_vfx']={update=function()end,release=function()end,start=function()return true,{}end,stop=function()end}
package.loaded['scripts.Requiem.magic_cost_rules']={getCostBreakdown=function()return {finalCost=10}end}
local npcMagicka={current=100,base=100,modifier=0}
local health={current=100}
local npcCasts=0
self.position={x=0,y=0,z=0};self.id='npc';self.recordId='npc'
package.loaded['openmw.types']={Actor={STANCE={Spell=1},setStance=function()end,
 stats={dynamic={magicka=function()return npcMagicka end,health=function()return health end}}}}
package.loaded['openmw.core']={isWorldPaused=function()return false end,magic={spells={records={}}}}
I.RequiemActorPerks={isActive=function()return true end}
I.RequiemConjuration={castDirect=function()npcCasts=npcCasts+1;return true,'summon'end}
local npc=dofile('scripts/Requiem/casting_controller_npc.lua')
local function npcTick(dt)if playing then clock=clock+speed*dt end;npc.engineHandlers.onUpdate(dt)end
local function npcAdvance(t)for i=1,math.floor(t/.01+.5)do npcTick(.01)end end
assert(npc.interface.requestCast('requiem_conj_summon_scamp',nil,{mode='empowered',readyHoldSeconds=5}))
local n=plays;npcAdvance(.45);assert(npc.interface.getState().phase=='ready')
local frozen=clock;npcAdvance(4.9);near(clock,frozen);assert(npcCasts==0 and plays==n)
npcAdvance(.1);assert(npc.interface.getState().phase=='releasing' and npcCasts==0)
npcAdvance(.29);assert(npcCasts==1 and not npc.interface.isCasting() and plays==n)
npcAdvance(1.2);npcMagicka.current=100
assert(npc.interface.requestCast('requiem_conj_summon_scamp',nil,{mode='empowered',readyHoldSeconds=5}))
npcAdvance(.45);npc.interface.cancelCast('interrupt');assert(npcMagicka.current==100 and npcCasts==1)
npcAdvance(.3)
assert(npc.interface.requestCast('requiem_conj_summon_scamp',nil,{mode='empowered'}))
npcAdvance(.45);health.current=0;npcAdvance(.11)
assert(npcMagicka.current==100 and npcCasts==1 and not npc.interface.isCasting())
report('PASS: actual NPC empowered group, five-second READY, same-state release once, cancel/death refund before commit')
local npcEquipment=package.loaded['openmw.types'].Actor
npcEquipment.EQUIPMENT_SLOT={CarriedLeft=1,CarriedRight=2}
npcEquipment.getEquipment=function(_,slot)return slot==occupiedSlot and {} or nil end
health.current=100;self.object=self;npcAdvance(1);npcMagicka.current=100
local fireCasts=0
I.RequiemTargetedSpells={releaseAt=function(id,target,empowered)
 assert(id=='requiem_fire_storm' and target==self and not empowered)
 fireCasts=fireCasts+1;return true
end}
for _,slot in ipairs({1,2})do
 occupiedSlot=slot
 local ok,reason=npc.interface.requestCast('requiem_fire_storm',nil,{mode='ready'})
 assert(not ok and reason=='hands-occupied' and npcMagicka.current==100)
end
occupiedSlot=nil
assert(npc.interface.requestCast('requiem_fire_storm',nil,{mode='ready',readyHoldSeconds=5}))
npcAdvance(2.01);occupiedSlot=1;npcAdvance(.01)
assert(not npc.interface.isCasting() and npcMagicka.current==100 and fireCasts==0)
occupiedSlot=nil;npcAdvance(1)
assert(npc.interface.requestCast('requiem_fire_storm',nil,{mode='ready'}))
npcAdvance(2.8);assert(fireCasts==1 and npcMagicka.current==90)
report('PASS NPC Fire Storm: both occupied slots reject before cost, READY equipment interruption refunds, free-hand ritual releases once without empowerment')

local catalog=require('scripts.Requiem.spell_catalog')
local summons=0
for _,meta in ipairs(catalog.implemented())do
 if catalog.hasTag(meta,'summon')then
  local profile=profiles.get(meta.id)
  assert(profiles.quickCastEnabled(profile) and profiles.empoweredDefinition(profile))
  assert(router.resolve(profile,'preparedNormal').backend=='Requiem')
  assert(router.resolve(profile,'preparedEmpowered').backend=='Requiem')
  summons=summons+1
 end
end
assert(summons==18)
local restricted={type='release',animationProfile='boundWeapon',quickCast={enabled=false},empowered={enabled=true}}
assert(profiles.empoweredDefinition(restricted)==nil)
assert(router.resolve(restricted,'preparedNormal').backend=='Requiem')
report('PASS: all18 summons permit Quick/Empowered; prepared-only release rejects empowerment and uses an own one-hand normal gesture')

local weapons=0
for _,meta in ipairs(catalog.implemented())do
 local profile=profiles.get(meta.id)
 if catalog.hasTag(meta,'boundWeapon')then
  assert(not profiles.quickCastEnabled(profile) and not profiles.empoweredDefinition(profile))
  local hand=meta.id=='requiem_conj_bound_heavy_bow' and 'left' or 'right'
  assert(router.resolve(profile,'preparedNormal').group=='requiemcastbound'..hand,meta.id)
  weapons=weapons+1
 end
end
assert(weapons==12)
for _,id in ipairs({'requiem_conj_bound_armor','requiem_conj_bound_shield'})do
 assert(profiles.quickCastEnabled(profiles.get(id)))
 assert(router.resolve(profiles.get(id),'preparedNormal').group=='requiemcastselfleft')
end
report('PASS: all12 bound weapons use the own Bound family with Quick/Empowered disabled; Bound Armor/Shield retain Quick and Self gestures')

-- Coverage guard: every public spell has an explicit nonzero preparation route.
local count,channels=0,0
local function audit(id)
 local p=assert(profiles.get(id),id..' missing cast profile')
 assert(profiles.prepareTime(p,false)>0,id..' zero preparation')
 if p.type=='channel' then
  channels=channels+1;assert(p.waitForPreparedAnimation and (not profiles.empoweredDefinition(p) or p.channelEmpowered))
 else assert(profiles.releaseExecutor(p):find('direct'),id..' native fallback') end
 count=count+1
end
for _,s in ipairs(require('scripts.Requiem.spell_catalog').implemented())do audit(s.id)end
for _,id in ipairs(require('scripts.Requiem.balance_config').magic.alteration.testBootstrap.additionalSpellIds)do audit(id)end
assert(count==133 and count-channels==103 and channels==30)
report('PASS: 132 public spells and one test spell have nonzero preparation;103 release/30channel; ordinary release profiles retain early cancel, READY hold and one effect after button-up')
