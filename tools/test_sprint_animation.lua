-- Real presentation adapter and movement-owner gate; model only engine APIs.
local cfg=require('scripts.Requiem.balance_config').movement.sprintAnimation
local handlers,states,plays={}, {}, {}
local actor={}
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))end
local function copy(t)local r={}for k,v in pairs(t)do r[k]=v end return r end
local anim={PRIORITY={Default=0,Movement=5,Weapon=7},BLEND_MASK={All=15,LowerBody=1},BONE_GROUP={LowerBody=1}}
local periods={idle=1,runforward=22/30,runforward1h=.7,[cfg.group]=16/30}
local thirdPersonReady=true
function anim.hasGroup(_,g)return periods[g]~=nil and (g~=cfg.group or thirdPersonReady) end
function anim.getTextKeyTime(_,key)
 local g,k=key:match('^(.-): (.*)$');local duration=periods[g]
 return k=='loop start' and .2 or k=='loop stop' and .2+(duration or 0) or -1
end
function anim.getCurrentTime(_,g)return states[g] and states[g].time or -1 end
function anim.isPlaying(_,g)return states[g]~=nil end
function anim.cancel(_,g)states[g]=nil end
function anim.setSpeed(_,g,v)assert(states[g]);states[g].speed=v end
function anim.getActiveGroup()
 local group,priority='',-1
 for g,s in pairs(states)do
  if (s.mask or 15)%2==1 and s.priority>priority then group,priority=g,s.priority end
 end
 return group
end
local controller={addPlayBlendedAnimationHandler=function(fn)handlers[#handlers+1]=fn end}
function controller.playBlendedAnimation(g,o)
 for _,fn in ipairs(handlers)do if fn(g,o)==false then break end end
 if o.skip then return end
 for old,s in pairs(states)do if s.priority==o.priority then states[old]=nil end end
 states[g]={time=.2+(o.startPoint or 0)*(periods[g]or 1),speed=o.speed or 1,priority=o.priority,mask=o.blendMask,finite=o.loops==0}
 plays[#plays+1]={group=g,options=copy(o)}
end
package.loaded['openmw.animation']=anim
package.loaded['openmw.interfaces']={AnimationController=controller}
package.loaded['openmw.self']=actor
local firstPerson=false
package.loaded['openmw.camera']={MODE={FirstPerson=1},getMode=function()return firstPerson and 1 or 2 end}
local worn, male
package.loaded['openmw.types']={
 Actor={EQUIPMENT_SLOT={Skirt=8},getEquipment=function(_,slot)assert(slot==8);return worn end},
 NPC={record=function()return {isMale=male==true}end},
}
local dressGait=require('scripts.Requiem.dress_gait')
local adapter=require('scripts.Requiem.sprint_animation').new(cfg,nil,dressGait)
local function context(sprint,forward,speed,paused)
 return {sprint=sprint,forward=forward~=false,speed=speed or cfg.nativeVelocity,paused=paused==true}
end
local native={priority=5,blendMask=15,loops=1000,startKey='start',stopKey='stop',speed=1}
adapter.update(context(false))
controller.playBlendedAnimation('runforward',copy(native));assert(not adapter.isActive())
states.runforward.time=.2+periods.runforward*.4
adapter.update(context(true));assert(adapter.isActive() and states[cfg.group] and not states.runforward)
near(states[cfg.group].time,.2+periods[cfg.group]*(.4+cfg.phaseOffset))
near(states[cfg.group].speed,1);assert(states[cfg.group].priority==5 and states[cfg.group].mask==15)
local count=#plays
for _=1,100 do adapter.update(context(true,true,cfg.nativeVelocity*.8))end
assert(#plays==count,'loop restarted on every movement update');near(states[cfg.group].speed,.8)
-- Changing clothes mid-stride retains the supporting foot and the Sprint profile.
local dressGroup='requiemsprintforwarddress'
worn={recordId='req_ahem_robert_linen'}
assert(dressGait(cfg.group)==cfg.group) -- Group unavailable on this animation set.
periods[dressGroup]=periods[cfg.group]
local strideTime=states[cfg.group].time
adapter.update(context(true))
assert(adapter.isSprinting() and states[dressGroup] and not states[cfg.group])
near(states[dressGroup].time,strideTime)
worn={recordId='req_ahem_robert_wrap'}
count=#plays;adapter.update(context(true));assert(#plays==count)
male=true;assert(dressGait(cfg.group)==cfg.group);male=false
worn={recordId='common_skirt_01'}
adapter.update(context(true));assert(states[cfg.group] and not states[dressGroup])
near(states[cfg.group].time,strideTime)
-- Weapon lanes keep priority7, above the shared Movement5. A stance-change
-- native event refreshes the Fast mask through the normal handler chain.
controller.playBlendedAnimation('weapon',{priority=7,blendMask=14})
local onehand=copy(native);onehand.blendMask=1
controller.playBlendedAnimation('runforward1h',onehand)
assert(onehand.skip and states.weapon and states[cfg.group].mask==1)
adapter.update(context(false));assert(not adapter.isActive() and not states[cfg.group])
assert(states.runforward1h and states.weapon,'Run/weapon not restored')
-- Native direction/idle transitions terminate the custom loop without
-- forcing forward movement back over a sideways/backwards/stop event.
adapter.update(context(true));controller.playBlendedAnimation('runforward',copy(native))
assert(adapter.isActive())
controller.playBlendedAnimation('runleft',copy(native));assert(not adapter.isActive() and states.runleft)
adapter.update(context(true,false));assert(not adapter.isActive())
controller.playBlendedAnimation('runforward',copy(native));adapter.update(context(true))
controller.playBlendedAnimation('idle',{priority=0});assert(states[cfg.group],'companion idle stole Sprint')
adapter.update(context(false,false));assert(not states[cfg.group] and states.idle)
-- Inventory pause releases the movement pose; load/inactive cleanup removes only our
-- transient group. Serialized current-version custom playback is also cleared.
controller.playBlendedAnimation('runforward',copy(native));adapter.update(context(true))
adapter.update(context(false,true,nil,true));assert(not adapter.isActive() and states.idle)
adapter.reset();assert(not states[cfg.group] and states.weapon)
states[cfg.group]={time=.3,priority=5};adapter.reset();assert(not states[cfg.group])
firstPerson=true;adapter.update(context(true));controller.playBlendedAnimation('runforward',copy(native))
assert(not states[cfg.group] and states.runforward,'first-person arms acquired sprint pose')
firstPerson=false
-- OpenMW rebuilds the player's animation object when changing perspective.
-- Both banks lose their active movement state; the native controller can keep
-- its logical Run state without issuing another forward-animation event.
-- First-person options must not overwrite the third-person movement mask.
states={};adapter.reset()
controller.playBlendedAnimation('runforward',copy(native));adapter.update(context(true))
for _=1,3 do
 firstPerson=true;states={}
 local fp=copy(native);fp.blendMask=14
 controller.playBlendedAnimation('runforward',fp);adapter.update(context(true))
 assert(not states[cfg.group] and states.runforward,'Sprint acquired first-person arms')
 firstPerson=false;states={idle={time=0,priority=0}}
 if _==2 then
  thirdPersonReady=false;adapter.update(context(true))
  assert(not states[cfg.group],'recovery used the previous view before the body KF was ready')
  thirdPersonReady=true
 end
 adapter.update(context(true))
 assert(adapter.isActive() and states[cfg.group], 'third-person return stayed frozen in idle')
 assert(states[cfg.group].mask==15,'first-person movement mask leaked into third person')
end
local perspectivePlays=#plays
for _=1,40 do adapter.update(context(true))end
assert(#plays==perspectivePlays,'camera recovery restarted the loop every update')
-- Release/depletion while looking in first person must restore live ordinary
-- third-person Run, and a stopped actor must retain idle on return.
firstPerson=true;states={};controller.playBlendedAnimation('runforward',copy(native));adapter.update(context(false))
firstPerson=false;states={idle={time=0,priority=0}};adapter.update(context(false))
assert(states.runforward and states.runforward.speed>0 and not states[cfg.group])
firstPerson=true;states={idle={time=0,priority=0}};adapter.update(context(false,false))
firstPerson=false;states={idle={time=0,priority=0}};adapter.update(context(false,false))
assert(states.idle and not states.runforward and not states[cfg.group])
-- Starting the session in first person has no previous third-person template.
adapter.reset();firstPerson=true;states={}
controller.playBlendedAnimation('runforward',copy(native));adapter.update(context(true))
firstPerson=false;states={idle={time=0,priority=0}};adapter.update(context(true))
assert(adapter.isActive() and states[cfg.group])
-- A captured forward transition can have a paused speed or a finite loop
-- count. On loss of Sprint permission it must become a live ordinary loop,
-- rather than restore that stale pause/finish at the loop-stop key.
adapter.update(context(false));states.weapon=nil
local paused=copy(native);paused.speed=0;paused.loops=0
controller.playBlendedAnimation('runforward',paused)
adapter.update(context(true));assert(adapter.isActive())
adapter.update(context(false));assert(states.runforward and not states[cfg.group])
assert(states.runforward.speed>0,'exhaustion restored a frozen ordinary run')
assert(plays[#plays].options.loops>1,'exhaustion restored a finite ordinary run')
-- A stop needs actual sprint travel. The frame hook cannot launch it on stale
-- ground information, but can always release it when inventory opens.
local stopGroup = cfg.stop.group
periods[stopGroup] = .60
local vec = {__sub=function(a,b) return {x=a.x-b.x,y=a.y-b.y} end}
local function sprintRelease(distance, walkTime)
    adapter.reset()
    states={}
    actor.cell={id='floor'}
    actor.position=setmetatable({x=0,y=0},vec)
    actor.rotation={}
    local running=context(true)
    running.stopEligible,running.unarmed=true,true
    adapter.update(running,.05)
    controller.playBlendedAnimation('runforward',copy(native))
    for i=1,12 do
        actor.position=setmetatable({x=0,y=distance*i},vec)
        adapter.update(running,.05)
    end
    if walkTime then
        local walk=context(false,true)
        walk.forward,walk.forwardAxis,walk.stopEligible,walk.unarmed=false,1,true,true
        actor.controls={movement=1,sideMovement=0}
        for i=1,walkTime do adapter.update(walk,.05) end
        actor.controls=nil
    end
    adapter.releaseIfStopped(false,false)
    assert(not states[stopGroup])
    local stopped=context(false,false)
    stopped.stopEligible,stopped.unarmed=true,true
    adapter.update(stopped,.05)
end
sprintRelease(0)
assert(not states[stopGroup], 'a blocked runner started braking')
sprintRelease(6,3)
assert(states[stopGroup],'a slower sprint followed by releasing Sprint before movement lost its stop')
sprintRelease(18,8)
assert(not states[stopGroup],'stopping much later in Walk replayed the sprint stop')
sprintRelease(18)
assert(states[stopGroup] and adapter.getGroup()==stopGroup and not adapter.isSprinting())
local submitted=#plays
adapter.releaseIfStopped(false,false)
assert(#plays==submitted and states[stopGroup], 'stop replayed while standing')
adapter.releaseIfStopped(true,false)
assert(not states[stopGroup] and states.idle, 'inventory retained the stop pose')
sprintRelease(18)
actor.cell={id='elsewhere'}
adapter.releaseIfStopped(false,false)
assert(not states[stopGroup], 'stop travelled across cells')
sprintRelease(18)
adapter.releaseIfStopped(false,true)
assert(not states[stopGroup], 'movement input could not interrupt the stop')
adapter.reset()
actor.position,actor.rotation,actor.cell=nil,nil,nil
-- The broad running plant now belongs to Sprint only. Ordinary Run uses
-- the smaller source-turn family in the existing crouch/movement presenter.
local yaw=0
periods[cfg.pivot.left],periods[cfg.pivot.right]=2/3,2/3
local function reversal(sprinting)
 adapter.reset();states={};actor.cell={id='floor'}
 actor.position=setmetatable({x=0,y=0},vec)
 actor.rotation={getYaw=function()return yaw end};yaw=0
 actor.controls={movement=1,sideMovement=0,run=true}
 local c=context(sprinting)
 c.inputThreshold,c.unarmed,c.directionEligible,c.sideAxis=.05,true,true,0
 adapter.update(c,1/60);controller.playBlendedAnimation('runforward',copy(native))
 for i=1,12 do
  yaw=math.pi*i/12;actor.position=setmetatable({x=0,y=i*4},vec)
  adapter.update(c,1/60)
 end
 return c
end
reversal(false)
assert(not states[cfg.pivot.left]and not states[cfg.pivot.right],'ordinary Run selected broad Sprint pivot')
local c=reversal(true)
assert(states[cfg.pivot.right],'Sprint lost its original pivot')
c.sprint=false;adapter.update(c,1/60)
assert(not states[cfg.pivot.right],'Sprint pivot survived return to ordinary Run')
-- Finite pivots must hand back live Sprint even when native Run never
-- refreshes and yaw keeps alternating until the clip auto-disables.
c=reversal(true)
for i=1,150 do
 for g,state in pairs(states)do
  state.time=state.time+(state.speed or 1)/60
  if state.finite and state.time>=.2+(periods[g]or 1)then states[g]=nil end
 end
 yaw=yaw+math.rad(i%12<6 and 180 or -180)/60
 actor.position=setmetatable({x=0,y=48+i*4},vec)
 adapter.update(c,1/60)
 assert(states[cfg.group]or states[cfg.pivot.left]or states[cfg.pivot.right]or states.runforward,'alternating Sprint pivots lost movement')
end
assert(states[cfg.group],'finite Sprint pivot failed to return to Sprint')
adapter.reset();actor.controls=nil
actor.position,actor.rotation,actor.cell=nil,nil,nil
-- Another public hook may veto the custom group. Preserve native Run in that case.
handlers[#handlers+1]=function(g,o)if g==cfg.group then o.skip=true end end
adapter.update(context(true));controller.playBlendedAnimation('runforward',copy(native))
assert(states.runforward and not states[cfg.group] and not adapter.isActive())

-- Exercise the actual parent's mode/permission exclusions, not a copied gate.
local f=assert(io.open('scripts/Requiem/movement.lua'));local code=f:read('*a');f:close()
local block=assert(code:match('(local function sprintDirectionAllowed.-)\nlocal function isPlayerSprintRequested'))
 ..'\n'..assert(code:match('(local function updateSprintPose.-)\nlocal function getRuntimeBreakdown'))
local seen,mode=nil,{grounded=true,canMove=true,fatigue=100}
local player={};actor.type=player;actor.controls={run=true,movement=1,sideMovement=0}
local env=setmetatable({self=actor,Player=player,cfg=require('scripts.Requiem.balance_config').movement,
 balance=require('scripts.Requiem.balance_config'),
 I={AnimationController=controller},sprintPose={update=function(c)seen=c end,reset=function()seen={reset=true}end},
 NPC={record=function()return {isMale=not mode.female,race='test'}end,
  races={records={test={isBeast=false}}}},
 number=function(v,d)return tonumber(v)or d end,core={isWorldPaused=function()return mode.paused end},
 Actor={canMove=function()return mode.canMove end,isOnGround=function()return mode.grounded end,
  isSwimming=function()return mode.swimming end,getRunSpeed=function()return cfg.nativeVelocity end,
  stats={dynamic={fatigue=function()return {current=mode.fatigue}end}},
  activeEffects=function()return {getEffect=function()return {magnitude=mode.flying and 1 or 0}end}end},
 nativeKnockout={isActive=function()return mode.knockedOut end},
 concentrationMovement=function()return mode.channel end,ritualMovementLocked=function()return mode.ritual end,
 powerAttackMovementLocked=function()return mode.power end,chargePowerAttackActive=function()return mode.charge end,
 sprintActive=true}, {__index=_G})
local loader=assert(loadstring(block..'\nreturn updateSprintPose,updateRunningJumpPose'));setfenv(loader,env);local gate,jumpGate=loader()
gate();assert(seen.forward and seen.sprint);near(seen.speed,cfg.nativeVelocity)
env.sprintActive=false;env.runMomentum={sprint=.1};gate();assert(seen.sprint,'voluntary braking tail lost')
env.runMomentum=nil;gate();assert(not seen.sprint)
env.sprintActive=true
-- Sprint permission was resolved before this frame's Fatigue payment.
-- Presentation must re-read the resource after payment, including a depleted
-- braking tail and repeated held-key attempts at the existing threshold.
for _,value in ipairs({0,.05,env.cfg.sprintMinimumFatigue})do
 mode.fatigue=value;env.runMomentum={sprint=.5};gate()
 assert(seen.forward and not seen.sprint,'spent/denied Sprint still claimed the body')
end
mode.fatigue=100;env.runMomentum=nil;gate();assert(seen.sprint)
for _,key in ipairs({'swimming','flying','knockedOut','channel','ritual','power','charge'})do
 mode[key]=true;gate();assert(not seen.sprint,key);mode[key]=nil
end
mode.grounded=false;gate();assert(not seen.sprint);mode.grounded=true
mode.canMove=false;gate();assert(not seen.sprint);mode.canMove=true
env.dodgeActive=true;gate();assert(not seen.sprint);env.dodgeActive=false
actor.controls.movement=-1;gate();assert(not seen.sprint)
for _,forward in ipairs({0,1}) do
 for _,side in ipairs({-1,1}) do
  actor.controls.movement,actor.controls.sideMovement=forward,side;gate()
  assert(not seen.sprint and not seen.stopEligible,'side input retained Sprint presentation')
 end
end
actor.controls.movement=1;actor.controls.sideMovement=2;gate();assert(not seen.sprint)
actor.controls.sideMovement=0;actor.controls.sneak=true;gate();assert(not seen.sprint)
actor.controls.sneak=false;actor.controls.run=false;gate();assert(not seen.sprint)
actor.controls.run=true;mode.paused=true;gate();assert(seen.paused);mode.paused=nil
local previous=seen;actor.type={};gate();assert(seen==previous,'NPC acquired Player pose adapter')
print('PASS actual Sprint presentation: native hook replacement, source phase/speed, no duplicate/restarted loops, native mask/priority and weapon lane, stance changes, Run restore, direction/idle/stop, pause/current-load cleanup, external veto, actual parent gates/tail and NPC exclusion; native visuals UNTESTED')

-- Actual takeoff routing for both bodies, independent of ground diagonal Jog loops.
actor.type=player;actor.position={z=1};actor.cell={id='study'}
local jumpSeen
env.runningJumpPose={reset=function()end,update=function(c)jumpSeen=c end}
env.I.SkillProgression={addSkillUsedHandler=function()end}
env.core.getSimulationTime=function()return 0 end
env.Actor.getCurrentSpeed=function()return 100 end
env.Actor.getStance=function()return 0 end;env.Actor.STANCE={Nothing=0}
for _,female in ipairs({false,true})do
 mode.female=female
 actor.controls={run=false,movement=0,sideMovement=0,sneak=false}
 jumpGate();assert(jumpSeen.standing and not jumpSeen.runGroup)
 actor.controls.movement=1;jumpGate();assert(jumpSeen.walking and not jumpSeen.runGroup)
 actor.controls.run=true
 for _,side in ipairs({-1,0,1}) do
  actor.controls.sideMovement=side
  for _,forward in ipairs({-1,0,1}) do
   actor.controls.movement=forward;jumpGate()
   local jumpCfg=env.cfg.runningJumpAnimation
   local expected=forward<0 and jumpCfg.backwardGroup or (forward>0 or side~=0) and jumpCfg.group or nil
   assert(jumpSeen.runGroup==expected)
   assert(jumpSeen.diveEligible==(forward>0 and side==0))
  end
 end
end
actor.controls.movement,actor.controls.sideMovement=env.cfg.movementInputThreshold,1
jumpGate()
assert(jumpSeen.runGroup==env.cfg.runningJumpAnimation.group)
env.Actor.getStance=function() return 1 end
env.Actor.STANCE.Weapon=1
local jumpCarry
env.require=function(name)
 if name=='scripts.Requiem.ground_carry_animation' then return {jumpCarry=function()return jumpCarry end} end
 return require(name)
end
for _,side in ipairs({-1,1}) do
 actor.controls.movement,actor.controls.sideMovement=0,side
 jumpGate();assert(not jumpSeen.runGroup and not jumpSeen.diveEligible)
end
for _,grip in ipairs({'armed','shield','bow'}) do
 jumpCarry=grip
 for _,run in ipairs({false,true}) do
  actor.controls.run=run
  for forward=-1,1 do for side=-1,1 do
   actor.controls.movement,actor.controls.sideMovement=forward,side
   jumpGate()
   local moving=side~=0 or forward~=0
   local cfg=env.cfg.runningJumpAnimation
   local fitted=grip~='bow' or forward<=0 or side~=0
   local expectedRun=run and moving and (fitted or forward>0 and side==0)
   assert(jumpSeen.runGroup==(expectedRun and (forward<0 and cfg.backwardGroup or cfg.group) or nil))
   assert((not not jumpSeen.standing)==(fitted and not moving))
   assert((not not jumpSeen.walking)==(fitted and moving and not run))
   local dir=forward==0 and side~=0 and (side<0 and 'left' or 'right')
       or grip~='armed' and not run and forward<0 and 'back' or ''
   if grip=='bow' and side~=0 and forward~=0 then
    dir=dir..'diagonal'..(side<0 and 'left' or 'right')
   end
   assert(jumpSeen.armedSuffix==(fitted and dir..grip or nil))
   assert(not jumpSeen.diveEligible and not jumpSeen.landAllowed)
  end end
 end
end
assert(not code:find('usesFemaleLocomotionBank',1,true))
assert(env.cfg.sprintAnimation.femalePhaseOffset==nil and env.cfg.runningJumpAnimation.femaleGroup==nil)
print('PASS standing/walking and all eight running launch directions on both bodies; straight-forward-only dive')
