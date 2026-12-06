-- Actual jump + Sprint presenters, only the native engine boundary is modeled.
local balance=require('scripts.Requiem.balance_config').movement
local cfg=balance.runningJumpAnimation
local handlers,skillHandlers,states,plays={},{},{},{}
local first,available,veto=false,true,false
local anim={PRIORITY={Default=0,Movement=5},BLEND_MASK={All=15,LowerBody=1},BONE_GROUP={LowerBody=1}}
local markers={start=0,apex=8/30,land=15/30,stop=27/30}
local standingMarkers={start=0,apex=7/30,land=14/30,stop=27/30}
function anim.hasGroup(_,g)
 if first and (g==cfg.impact.soft or g==cfg.impact.hard) then return false end
 return g~=cfg.group or available
end
function anim.getTextKeyTime(_,key)
 local g,k=key:match('^(.-): (.*)$')
 g=g:gsub('leftarmed$',''):gsub('rightarmed$',''):gsub('armed$','')
 g=g:gsub('lefthh$',''):gsub('righthh$',''):gsub('hh$','')
 g=g:gsub('leftshield$',''):gsub('rightshield$',''):gsub('walkbackshield$','walk'):gsub('shield$','')
 g=g:gsub('walkbackdiagonal','walkdiagonal'):gsub('diagonal','')
 g=g:gsub('leftbow$',''):gsub('rightbow$',''):gsub('walkbackbow$','walk'):gsub('bow$','')
 if k=='left plant' then return .35 elseif k=='right plant' then return .65 end
 if g==cfg.group and (first or not available)then return nil end
 if g==cfg.impact.light or g==cfg.impact.soft or g==cfg.impact.hard then return k=='start' and 0 or k=='stop' and 1 or -1 end
 return g==cfg.standingGroup and standingMarkers[k] or (g==cfg.group or g==cfg.backwardGroup or g==cfg.walkingGroup) and markers[k] or k=='loop start' and .2 or k=='loop stop' and .8 or -1
end
function anim.getCurrentTime(_,g)return states[g]and states[g].time or -1 end
function anim.isPlaying(_,g)return states[g]~=nil end
function anim.cancel(_,g)states[g]=nil end
function anim.setSpeed(_,g,s)if states[g]then states[g].speed=s end end
function anim.getActiveGroup()
 local n,p=nil,-1
 for g,s in pairs(states)do if s.priority>p then n,p=g,s.priority end end
 return n
end
local controller={addPlayBlendedAnimationHandler=function(f)handlers[#handlers+1]=f end}
function controller.playBlendedAnimation(g,o)
 for i=#handlers,1,-1 do if handlers[i](g,o)==false then break end end
 if o.skip or veto and g==cfg.group then o.skip=true;return end
 for name,s in pairs(states)do if s.priority==o.priority then states[name]=nil end end
 local a=anim.getTextKeyTime(nil,g..': '..(o.startKey or 'start'))
 local b=anim.getTextKeyTime(nil,g..': '..(o.stopKey or 'stop'))
 states[g]={time=a+(b-a)*(o.startPoint or 0),speed=o.speed or 1,priority=o.priority,mask=o.blendMask}
 plays[#plays+1]={group=g,options=o}
end
local I={AnimationController=controller,SkillProgression={SKILL_USE_TYPES={Acrobatics_Jump=0,Acrobatics_Fall=1},
 addSkillUsedHandler=function(f)skillHandlers[#skillHandlers+1]=f end}}
package.loaded['openmw.animation']=anim
package.loaded['openmw.interfaces']=I
package.loaded['openmw.self']={}
package.loaded['openmw.camera']={MODE={FirstPerson=1},getMode=function()return first and 1 or 2 end}
local sprint=require('scripts.Requiem.sprint_animation').new(balance.sprintAnimation)
local boundInput={}
local jump=require('scripts.Requiem.running_jump_animation').new(cfg,balance.movementInputThreshold,
 function(action) return boundInput[action] or 0 end)
local function context(ground,z)
 return {runGroup=cfg.group,moving=true,ground=ground,z=z or 1,cell='study',time=0,mask=15,blocked=false,paused=false,
  forwardAxis=1,sideAxis=0}
end
local c
local function update(ground,z,dt)
 c.ground,c.z=ground,z or c.z;c.time=c.time+(dt or .01)
 local running=ground and not c.walking
 sprint.update({forward=running,sprint=running,speed=balance.sprintAnimation.nativeVelocity})
 return jump.update(c,dt or .01)
end
local function witness(useType)
 local params={useType=useType or 0,skillGain=2}
 for i=#skillHandlers,1,-1 do assert(skillHandlers[i]('acrobatics',params)~=false)end
 assert(params.skillGain==2,'visual observer changed native XP/payment witness')
end
local function native(name,key,priority)
 local o={priority=priority or 5,blendMask=15,speed=0,loops=0,startKey=key or 'start',stopKey='stop'}
 controller.playBlendedAnimation(name,o);return o
end
local function reset()
 states={};first=false;available=true;veto=false;sprint.reset();jump.reset();c=context(true);update(true,1)
end
local function takeoff()
 witness();native('jump','start',4);update(false,3)
 assert(jump.isActive()and states[cfg.group]and states.jump,'custom clip removed native Jump lifecycle')
 assert(states[cfg.group].priority==5 and states[cfg.group].mask==15)
end
reset();native('runforward');takeoff()
update(false,10,.3);assert(jump.getPhase()=='rise')
update(false,9);assert(jump.getPhase()=='fall')
local before=#plays
for _=1,40 do update(false,8)end
assert(#plays==before,'airborne pose restarted every update')
local o=native('runforward');assert(o.skip and jump.getPhase()=='land')
-- Native resets Idle in the same refresh as Jump/Movement. Retain captured Run.
native('idle','start',0)
update(true,1,.5)
assert(not jump.isActive() and states[balance.sprintAnimation.group],'landing failed to restore live Sprint')
assert(states[balance.sprintAnimation.group].speed>0,'restored frozen captured native speed')
-- An ineligible takeoff or fall event never selects the running jump.
for _,use in ipairs({0,1})do
 reset();c.runGroup=nil;update(true,1);witness(use);native('jump','start',4);update(false,10)
 assert(not jump.getGroup() and not states[cfg.group])
 assert((jump.saveJumpDirection()~=nil)==(use==0),'only a confirmed jump can capture the native leg direction')
end
reset();witness(1);native('jump','start',4);update(false,10);assert(not jump.isActive())
reset();native('jump','start',4);update(false,10);assert(not jump.isActive(),'ledge fall selected running jump')
reset();witness();update(true,1,.5);update(false,3);assert(not jump.isActive(),'expired witness armed unrelated fall')
-- Stopping during landing never revives stale forward movement.
reset();takeoff();native('runforward');c.moving=false;c.runGroup=nil
native('idle','start',0);update(true,1,.5)
assert(not states.runforward and not states[balance.sprintAnimation.group])
-- Different native directions resume the last real movement, not forward.
reset();takeoff();native('runleft');update(true,1,.5)
assert(states.runleft and not states.runforward and not states[balance.sprintAnimation.group])
-- Rebuilt first/third-person animation banks retain flight phase, never FP mask.
reset();takeoff();first=true;states={};update(false,12,.3)
assert(not states[cfg.group]and jump.isActive())
native('jump','loop start',4)
first=false;states={};available=false;update(false,13);assert(not states[cfg.group])
available=true;update(false,14);assert(states[cfg.group]and states[cfg.group].mask==15)
update(false,13);assert(jump.getPhase()=='fall')
first=true;states={};update(false,12);native('runforward');update(true,1,.5)
assert(not jump.isActive()and not states[cfg.group])
-- Return from first person in the landing interval: native Run can arrive
-- before the presenter's update. Capture it before replacing its body lane.
reset();takeoff();first=true;states={};update(false,10)
native('runforward');update(true,1,.01)
first=false;states={};local restored=native('runforward');assert(restored.skip)
update(true,1,.5)
assert(not jump.isActive() and (states.runforward or states[balance.sprintAnimation.group]),
 'camera return during landing lost the native movement to resume')
-- Pause, blocked state, cell changes, reset and missing/vetoed assets fail safe.
reset();takeoff();local elapsed=states[cfg.group].time
c.paused=true;update(false,4,1);assert(states[cfg.group].time==elapsed)
c.paused=false;c.blocked=true;update(false,5);assert(not jump.isActive())
reset();takeoff();c.cell='elsewhere';update(false,4);assert(not jump.isActive())
reset();takeoff();native('runforward');c.blocked=true;update(true,1)
assert(not jump.isActive() and (states.runforward or states[balance.sprintAnimation.group]),
 'interrupting landing discarded the deferred native movement')
reset();takeoff();jump.reset();assert(not states[cfg.group]and states.jump)
for _,mode in ipairs({'missing','veto'})do
 reset();available=mode~='missing';veto=mode=='veto';witness();native('jump','start',4);update(false,3)
 assert(not states[cfg.group]and states.jump)
 local move=native('runforward');assert(not move.skip,'failed custom asset suppressed native movement')
 update(true,1,.5);assert(not jump.isActive(),'missing body KF left the flight observer active forever')
end
reset();first=true;witness();native('jump','start',4);update(false,3)
native('runforward');update(true,1,.5);assert(not jump.isActive(),'first-person-only jump waited for absent body keys')
-- Higher priority weapon/hit lanes stay above visual Movement5.
for _,suffix in ipairs({'armed','leftarmed','rightarmed','shield','leftshield','rightshield'}) do
 reset();c.armedSuffix=suffix;update(true,1)
 local name=cfg.group..suffix
 c.armedSuffix='armed';witness();native('jump1h','start',4);update(false,6)
 assert(jump.getGroup()==name and states[name].mask==15 and states.jump1h)
 update(false,10,.1);update(false,8)
 assert(jump.getPhase()=='fall' and states[name])
 native('runleft1h');update(true,1,.5)
 assert(not states[name] and states.runleft1h and not jump.isActive())
 states[name]={};jump.reset();assert(not states[name],'restored armed pose survived load reset')
end
for _,grip in ipairs({'armed','shield','bow','hh'}) do
 for _,foot in ipairs({'left','right'}) do
  for _,walk in ipairs({true,false}) do
   for _,held in ipairs({true,false}) do
    reset(); c.forwardAxis=0;c.sideAxis=foot=='left' and -1 or 1
    c.walking=walk;if walk then c.runGroup=nil end
    c.bowEquipped=grip=='bow'
    local gear=c.bowEquipped and 'bow' or grip=='hh' and 'hh' or '1h'
    local gait=(walk and 'walk' or 'run')..foot..gear
    c.armedSuffix=foot..grip;update(true,1);witness();native('jump'..gear);update(false,8)
    update(false,6);native(gait)
    assert(jump.getPhase()=='fall','lateral landing began before contact')
    c.moving=held
    if not held and c.bowEquipped then c.armedSuffix=nil end
    local nextFoot=update(true,1)
    if held then
     assert(nextFoot==foot and not jump.isActive(),'side stride did not resume on contact')
     if c.bowEquipped then
      local last=plays[#plays]
      assert(last.group==gait and math.abs(last.options.startPoint-(foot=='left' and .25 or .75))<.001)
     end
    else
     assert(jump.isPlanted() and jump.holdsMovement() and not nextFoot)
     local name=(walk and cfg.walkingGroup or cfg.group)..foot..grip
     assert(plays[#plays].group==name and plays[#plays].options.startKey=='land')
     local saved=jump.saveImpact();jump.reset();jump.loadImpact(saved)
     update(true,1);assert(jump.isPlanted() and states[name],'lost grounded recovery on load')
     if c.bowEquipped then native('jumpbow','loop stop',4) end
     update(true,1,.25);assert(not jump.isPlanted())
     assert(not c.bowEquipped or not states.jumpbow,'standing bow jump resurfaced after foot plant')
    end
   end
  end
 end
end
for _,forward in ipairs({1,-1}) do
 for _,foot in ipairs({'left','right'}) do
  for _,walk in ipairs({true,false}) do
   reset();c.forwardAxis=forward;c.sideAxis=foot=='left' and -1 or 1
   c.bowEquipped=true;c.walking=walk
   local base=forward>0 and cfg.group or cfg.backwardGroup
   if walk then c.runGroup=nil else c.runGroup=base end
   c.armedSuffix=(walk and forward<0 and 'back' or '')..'diagonal'..foot..'bow'
   local clip=(walk and cfg.walkingGroup or base)..c.armedSuffix
   local gait=(walk and 'walk' or 'run')..(forward>0 and 'forward' or 'back')..'bow'
   update(true,1);witness();native('jumpbow','start',4);update(false,8)
   assert(jump.getGroup()==clip and states[clip])
   update(false,6);native(gait);assert(update(true,1)==foot)
   local nextStep=plays[#plays]
   assert(nextStep.group==gait and math.abs(nextStep.options.startPoint-(foot=='left' and .25 or .75))<.001)
   states[clip]={};jump.reset();assert(not states[clip])
  end
 end
end
reset();takeoff();native('weapon','start',7);assert(states.weapon and states[cfg.group])
native('knockdown','start',9);assert(not jump.isActive()and states.knockdown)
-- A natural fall has no skill-use event. Measure the two support levels.
local function fall(drop,moving,fp,onFloor)
 reset();first=fp==true;c.landAllowed=true;c.moving=moving
 local function step(ground,z,dt)
  c.ground,c.z,c.time=ground,z,c.time+dt
  if onFloor then c.position={x=0,y=0,z=z} end
  jump.update(c,dt)
 end
 step(true,20+drop,.01);step(false,20+drop,.1);step(false,25,.12)
 step(true,20,.02)
 return step
end
fall(6,false);assert(not jump.getGroup(),'small step started a landing')
fall(65,true);assert(not jump.isPlanted(),'low ledge forced a soft landing')
fall(66,true);assert(jump.getGroup()==cfg.impact.soft,'soft threshold missed with movement held')
fall(169,true);assert(jump.getGroup()==cfg.impact.soft,'heavy landing started too early')
fall(170,true);assert(jump.getGroup()==cfg.impact.hard,'heavy threshold missed')
-- The native standing position above this test floor is z=20; the ray hits z=19.
package.loaded['openmw.util']={vector3=function(x,y,z) return {x=x,y=y,z=z} end}
package.loaded['openmw.nearby']={COLLISION_TYPE={Default=1},castRay=function()
 return {hit=true,hitPos={z=19}}
end}
for _,case in ipairs({{65,nil},{66,cfg.impact.soft},{169,cfg.impact.soft},{170,cfg.impact.hard}}) do
 fall(case[1],true,false,true)
 assert(jump.getGroup()==case[2],'raycast contact misclassified drop of '..case[1])
end
-- Confirmed sheathed stationary takeoff has its own body clip.
reset();c.moving=false;c.runGroup=nil;c.standing=true;update(true,1);witness()
native('jump','start',4);update(false,6);assert(jump.getGroup()==cfg.standingGroup and states.jump)
update(false,9);update(false,8);assert(jump.getPhase()=='fall')
update(true,1,.5);assert(not jump.isActive())
-- A late direction press or release cannot turn a vertical takeoff into a
-- moving jump. The height of its apex does not turn a flat hop into a fall.
for _,fp in ipairs({false,true}) do
 reset();first=fp;c.landAllowed=true;c.standing=true;c.runGroup=nil;c.moving=false
 update(true,20);witness();update(false,22)
 c.moving=true;c.standing=false
 update(false,220,.35);native('walkforward');native('jump','loop stop',4)
 assert(jump.holdsMovement() and not jump.isPlanted() and jump.getPhase()=='rise')
 update(false,40,.25);update(true,20)
 assert(jump.isPlanted() and jump.getGroup()==cfg.impact.light)
 local saved=jump.saveImpact();assert(saved.duration==cfg.impact.lightSeconds)
 jump.reset();jump.loadImpact(saved)
 c.moving=false;update(true,20,saved.duration*.8);assert(jump.holdsMovement())
 update(true,20,saved.duration*.21);assert(not jump.holdsMovement() and not jump.isActive())
end
-- A direction pressed after a stationary armed takeoff waits for the feet
-- to settle. The native gait must be free to start on the first unlocked tick.
for _,grip in ipairs({'armed','shield','bow','hh'}) do
 for _,fp in ipairs({false,true}) do
  for _,dir in ipairs({'forward','back','left','right'}) do
   reset();first=fp;c.runGroup=nil;c.standing=true;c.moving=false
   c.bowEquipped=grip=='bow'
   local gear=c.bowEquipped and 'bow' or grip=='hh' and 'hh' or '1h'
   c.forwardAxis,c.sideAxis=0,0;c.armedSuffix=grip
   update(true,20);witness();native('jump'..gear,'start',4);update(false,24)
   local clip=cfg.standingGroup..grip
   c.standing=false;c.moving=true;c.armedSuffix=dir=='left' and 'left'..grip or grip
   if c.bowEquipped and dir=='forward' then c.armedSuffix=nil end
   update(false,45,.1);native('walk'..dir..gear)
   assert(jump.getGroup()==clip and jump.holdsMovement(),'late input escaped the armed standing jump')
   if dir=='left' then
    local saved=assert(jump.saveJumpDirection());jump.reset();jump.loadJumpDirection(saved)
    update(false,30,.1);assert(jump.holdsMovement())
   end
   update(true,20)
   assert(jump.isPlanted() and jump.getGroup()==clip)
   assert(fp or plays[#plays].options.startKey=='land')
   local saved=assert(jump.saveImpact())
   assert(saved.duration==cfg.impact.lightSeconds)
   jump.reset();jump.loadImpact(saved)
   c.moving=false;update(true,20,saved.duration*.9);assert(jump.holdsMovement())
   update(true,20,saved.duration*.11)
   assert(not jump.isActive() and not jump.holdsMovement() and not states[clip])
   local gait='walk'..dir..gear
   local o={priority=5,blendMask=15,speed=1,startKey='loop start',stopKey='loop stop'}
   controller.playBlendedAnimation(gait,o)
   assert(not o.skip and states[gait].speed==1)
  end
 end
end
for _,name in ipairs({'walkforward','walkback','walkleft','walkright'}) do
 reset();c.landAllowed=true;c.runGroup=nil;c.walking=true
 update(true,20);witness();update(false,22);update(false,65,.2)
 assert(jump.getGroup()==cfg.walkingGroup and not jump.holdsMovement())
 native('jump','loop stop',4);assert(native(name).skip)
 update(false,40,.1);assert(jump.getPhase()=='fall')
 update(true,20);assert(not jump.isActive() and states[name],name)
end
-- An immediately obstructed but confirmed vertical hop still plants. Tiny
-- unwitnessed drops retain the minimum airtime filter.
reset();c.landAllowed=true;c.standing=true;c.runGroup=nil;c.moving=false
update(true,20);witness();update(false,22);c.moving=true;update(true,20,.04)
assert(jump.isPlanted() and jump.getGroup()==cfg.impact.light)
for _,case in ipairs({{66,false,cfg.impact.soft},{220,true,cfg.impact.hard}})do
 local step=fall(case[1],case[2])
 assert(jump.isPlanted() and jump.getGroup()==case[3])
 local duration=jump.saveImpact().duration
 c.moving=true
 assert(native('runforward').skip)
 step(true,20,duration*.35);assert(jump.isPlanted() and states[case[3]])
 jump.suspendImpact();assert(jump.isPlanted() and not states[case[3]])
 local saved=jump.saveImpact();jump.reset();jump.loadImpact(saved)
 step(true,20,duration*.05);assert(jump.isPlanted() and states[case[3]])
 first=true;step(true,20,duration*.20);assert(jump.isPlanted() and not states[case[3]])
 first=false;step(true,20,duration*.20);assert(jump.isPlanted() and states[case[3]])
 step(true,20,duration*.21);assert(not jump.isPlanted() and not states[case[3]])
 step=fall(case[1],case[2],true)
 assert(jump.saveImpact().duration==duration and not states[case[3]])
 step(true,20,duration*.55);assert(jump.isPlanted() and not states[case[3]])
 first=false;step(true,20,duration*.10)
 assert(jump.isPlanted() and math.abs(plays[#plays].options.startPoint-.65)<.00001)
 first=true;step(true,20,duration*.36);assert(not jump.isPlanted())
end
local step=fall(220,true);native('knockdown','start',9);assert(not jump.isPlanted())
step=fall(220,true);c.cell='different';step(true,20,.01);assert(not jump.isPlanted())
reset();c.landAllowed=true;c.moving=false
update(true,220);update(false,200,.2);c.cell='other';update(true,0,.2)
assert(not jump.getGroup(),'cell change became a landing')
-- Match the launch direction even if the confirmed event arrives after the
-- first airborne input sample. Keep analog strength, camera and action inputs.
local player=package.loaded['openmw.self']
local actor={isOnGround=function() return c.ground end,isSwimming=function() return c.swimming end}
package.loaded['openmw.core']={isWorldPaused=function() return c.paused end}
player.cell={id='study'}
local function steer(forward,side,expectedF,expectedS)
 player.controls={movement=forward,sideMovement=side,yawChange=.21,pitchChange=-.17,run=false,jump=false}
 jump.applyJumpDirection(actor)
 assert(math.abs(player.controls.movement-expectedF)<.00001 and math.abs(player.controls.sideMovement-expectedS)<.00001)
 assert(player.controls.yawChange==.21 and player.controls.pitchChange==-.17 and not player.controls.run and not player.controls.jump)
end
reset();c.runGroup=nil;c.forwardAxis=-.3;c.sideAxis=.4;update(true,1)
c.forwardAxis=1;c.sideAxis=-1;update(false,5);witness();update(false,10)
steer(0,-.5,-.3,.4);steer(0,0,0,0)
local direction=assert(jump.saveJumpDirection());jump.reset();jump.loadJumpDirection(direction);update(false,8)
steer(1,1,-.6,.8)
first=true;steer(0,1,-.6,.8)
c.paused=true;steer(0,1,0,1);c.paused=false
player.cell.id='elsewhere';steer(0,1,0,1);player.cell.id='study'
c.swimming=true;steer(0,1,0,1);c.swimming=false
c.ground=true;steer(0,-1,0,-1);update(true,1);assert(not jump.saveJumpDirection())
update(false,5);steer(0,1,0,1)
-- Release forward independently of the lateral axis and Run modifier. A
-- second forward press before contact must not shorten the stationary plant.
for _,case in ipairs({
 {drop=0,fp=false,group=cfg.impact.light}, {drop=0,fp=true,group=cfg.impact.light},
 {drop=66,group=cfg.impact.soft}, {drop=170,group=cfg.impact.hard},
}) do
 reset();first=case.fp==true;c.landAllowed=true
 update(true,20+case.drop);witness();update(false,25+case.drop)
 player.controls={movement=1,sideMovement=0,run=false}
 jump.applyJumpDirection(actor,balance.movementInputThreshold)
 assert(not jump.holdsMovement(),'Run modifier release was mistaken for forward release')
 player.controls.movement,player.controls.sideMovement=0,1
 jump.applyJumpDirection(actor,balance.movementInputThreshold)
 assert(jump.holdsMovement() and not jump.isPlanted(),'side-only input missed forward release')
 update(false,24+case.drop,.16)
 native('jump','loop stop',4)
 assert(jump.getPhase()~='land','running touchdown replaced the airborne pose before ground contact')
 player.controls.movement,player.controls.sideMovement=1,0
 jump.applyJumpDirection(actor,balance.movementInputThreshold)
 assert(jump.holdsMovement(),'early forward re-press bypassed the landing')
 local saved=assert(jump.saveJumpDirection())
 jump.reset();jump.loadJumpDirection(saved);update(false,22)
 update(true,20)
 assert(jump.isPlanted() and jump.getGroup()==case.group)
 local duration=jump.saveImpact().duration
 first=not first;update(true,20,duration*.9);assert(jump.holdsMovement())
 update(true,20,duration*.11);assert(not jump.holdsMovement())
end
-- The skill event can follow the first airborne tick and a key release.
reset();c.landAllowed=true;update(true,20)
c.moving=false;c.standing=true;c.runGroup=nil;update(false,23);witness();update(false,25)
assert(jump.getGroup()==cfg.group)
player.controls={movement=0,sideMovement=0};jump.applyJumpDirection(actor,balance.movementInputThreshold)
update(true,20,.04);assert(jump.getGroup()==cfg.impact.light)
reset();c.landAllowed=true;update(true,20);witness();update(false,23)
player.controls={movement=1,sideMovement=-1};jump.applyJumpDirection(actor,balance.movementInputThreshold)
update(false,26,.2);update(true,20);assert(not jump.isPlanted(),'held forward lost the running touchdown')
-- A running side or diagonal jump keeps its launch clip when airborne axes change.
-- A remaining side key keeps a pure side launch moving through touchdown.
for _,forward in ipairs({1,0,-1}) do
 reset();c.landAllowed=true
 local selected=forward<0 and cfg.backwardGroup or cfg.group
 c.runGroup=selected;c.forwardAxis,c.sideAxis=forward,1
 update(true,20);update(false,25);c.runGroup=nil;witness();update(false,26,.18)
 assert(jump.getGroup()==selected)
 player.controls={movement=0,sideMovement=1};jump.applyJumpDirection(actor,balance.movementInputThreshold)
 if selected==cfg.backwardGroup then
  first=true;update(false,25);first=false;update(false,22)
  assert(states[selected] and jump.getPhase()=='fall')
 end
 update(true,20);assert(jump.isPlanted()==(forward~=0))
end
-- The camera can turn any bound action into actor-forward. Use the grounded
-- action even if the confirmation arrives after the airborne axes change.
for _,launch in ipairs({
 {'MoveForward'}, {'MoveBackward'}, {'MoveLeft'}, {'MoveRight'},
 {'MoveForward','MoveLeft'}, {'MoveForward','MoveRight'},
 {'MoveBackward','MoveLeft'}, {'MoveBackward','MoveRight'},
}) do
 for _,release in ipairs({false,true}) do
  boundInput={};reset();c.landAllowed=true
  for _,action in ipairs(launch) do boundInput[action]=1 end
  update(true,20)
  boundInput[launch[1]]=release and balance.movementInputThreshold or .6
  c.forwardAxis,c.sideAxis=0,-1;update(false,24);witness();update(false,26)
  player.controls={movement=0,sideMovement=1,run=false}
  jump.applyJumpDirection(actor,balance.movementInputThreshold)
  assert((jump.holdsMovement()==true)==release,launch[1])
  local saved=assert(jump.saveJumpDirection())
  jump.reset();jump.loadJumpDirection(saved);update(false,22,.2)
  boundInput[launch[1]]=1
  jump.applyJumpDirection(actor,balance.movementInputThreshold)
  update(true,20)
  assert(jump.isPlanted()==release,'incorrect landing after resume for '..launch[1])
  if release then assert(jump.getGroup()==cfg.impact.light) end
 end
end
boundInput={}
player.controls=nil
-- Parent integration: single existing PLAYER owner, lazy late witness observer,
-- phase updates kept out of coarse idle throttling, load/inactive cleanup.
local f=assert(io.open('scripts/Requiem/movement.lua'));local source=f:read('*a');f:close()
assert(source:find('updateRunningJumpPose%(dt%)'))
assert(source:find('or runningJumpPose and runningJumpPose.isActive%(%)'))
local _,resets=source:gsub('if runningJumpPose then runningJumpPose.reset%(%) end','')
assert(resets==3,'disabled/load/inactive cleanup missing')
print('PASS running jump: confirmed standing and forward takeoff; planted recoveries, pause/camera/save and interrupts; native Jump/physics witness retained; segmented non-looping air/landing; idle-companion landing regression; live Sprint/Run/direction recovery; stop, pause, cell, current-load, missing/veto; camera rebuilds and higher lanes')

