-- Actual source-turn presenter: preserve the source phase across heading bins.
local cfg=require('scripts.Requiem.balance_config').movement.crouchWalkAnimation
local data=require('scripts.Requiem.source_turn_data')
assert(cfg.sourceTurn.sneakWalking.enabled==false,'slow Sneak turns must stay disabled')
assert(cfg.sourceTurn.sneakWalking.sourceMode=='sneakWalkingBent','retain the dormant posture derivative')
assert(cfg.sourceTurn.running.intentAngleDegrees==150,'ordinary Run must wait for a near half-turn')
assert(cfg.sourceTurn.sneakRunning.intentAngleDegrees==150,'fast Sneak must wait for a near half-turn')
assert(cfg.sourceTurn.sneakRunning.sourceMode=='running','accepted Sneak Run source must stay ordinary Run')
local vector
vector=function(x,y)return setmetatable({x=x,y=y,z=0},{__sub=function(a,b)return vector(a.x-b.x,a.y-b.y)end})end
local self={controls={movement=0,sideMovement=0,sneak=false,run=false},cell={id='floor'},position=vector(0,0)}
local yaw,first,ground,swim,stance,paused=0,false,true,false,0,false
local sprinting=false
self.rotation={getYaw=function()return yaw end,inverse=function()return setmetatable({},{__mul=function(_,v)
 return vector(v.x*math.cos(yaw)-v.y*math.sin(yaw),v.x*math.sin(yaw)+v.y*math.cos(yaw))end})end}
local states,plays,handlers={},{},{}
local anim={PRIORITY={Default=0,SwimIdle=3,Movement=5},BLEND_MASK={All=15},BONE_GROUP={LowerBody=1}}
local veto,missing
local function clip(name)
 for _,mode in ipairs({'standing','walking','running','kneeling','sneakWalking','sneakRunning','sneakWalkingBent'})do for _,side in ipairs({'left','right'})do
  local d=data[mode][side]
  for _,variant in ipairs(d.variants or {d})do
   if name:match('^'..variant.prefix..'%d+$')then return variant end
  end
 end end
end
function anim.hasGroup(_,name)return name~=missing and (missing~='source' or not clip(name)) end
function anim.getTextKeyTime(_,key)
 local name,part=key:match('^(.-): (.+)$')
 if part=='start' or part=='loop start'then return 0 end
 return clip(name) and clip(name).duration
  or name=='requiemcrouchforward'and data.sneakWalking.right.loopPeriod
  or name=='requiemcrouchrunforward'and data.sneakRunning.right.loopPeriod or 3.6
end
function anim.getCurrentTime(_,name)return states[name]and states[name].time or -1 end
function anim.isPlaying(_,name)return states[name]~=nil end
function anim.cancel(_,name)states[name]=nil end
function anim.setSpeed(_,name,speed)if states[name]then states[name].speed=speed end end
function anim.getActiveGroup()
 local name,priority=nil,-1
 for n,s in pairs(states)do if s.priority>priority then name,priority=n,s.priority end end
 return name
end
local controller={addPlayBlendedAnimationHandler=function(h)handlers[#handlers+1]=h end}
function controller.playBlendedAnimation(name,options)
 for _,h in ipairs(handlers)do h(name,options)end
 if options.skip or veto and clip(name)then return end
 local outgoing=anim.getActiveGroup();local outgoingTime=outgoing and states[outgoing].time
 for n,s in pairs(states)do if s.priority==options.priority then states[n]=nil end end
 states[name]={time=(options.startPoint or 0)*(clip(name)and clip(name).duration or anim.getTextKeyTime(self,name..': loop stop')),speed=options.speed or 1,priority=options.priority,finite=options.loops==0}
 plays[#plays+1]={name=name,phase=options.startPoint or 0,options=options,outgoing=outgoing,outgoingTime=outgoingTime}
end
package.loaded['openmw.animation']=anim
package.loaded['openmw.self']=self
package.loaded['openmw.interfaces']={AnimationController=controller}
package.loaded['openmw.camera']={MODE={FirstPerson=1},getMode=function()return first and 1 or 2 end}
local owner,speedMultiplier,travelAngle
package.loaded['openmw.types']={NPC={record=function()return {isMale=true}end},Actor={STANCE={Nothing=0,Weapon=2},EQUIPMENT_SLOT={CarriedRight=16},getEquipment=function()return nil end,getStance=function()return stance end,
 canMove=function()return true end,isOnGround=function()return ground end,isSwimming=function()return swim end,getCurrentSpeed=function()
  if self.controls.sneak and owner then
   return (self.controls.run and cfg.runVelocity.forward or cfg.nativeVelocity.forward)*owner.turnSpeedScale()*(speedMultiplier or 1)
  end
  return 130
 end}}
owner=require('scripts.Requiem.crouch_walk_animation').new(cfg,.05,function()return sprinting end)
local function native(name)
 controller.playBlendedAnimation(name,{priority=name=='idle'and 0 or name=='idlesneak'and 2 or 5,blendMask=15,startKey='loop start',stopKey='loop stop',loops=999})
end
local companion
local function frame(rate)
 for n,s in pairs(states)do s.time=s.time+s.speed/60;if s.finite and s.time>=anim.getTextKeyTime(self,n..': stop') then states[n]=nil end end
 yaw=(yaw+math.rad(rate)/60)%(2*math.pi)
 local velocity=package.loaded['openmw.types'].Actor.getCurrentSpeed(self)
 local direction=yaw+(travelAngle or 0)
 self.position=vector(self.position.x+math.sin(direction)*velocity/60,self.position.y+math.cos(direction)*velocity/60)
 owner.update(paused,1/60)
 if companion then companion() end
end
local function step(rate,seconds)for _=1,math.floor(seconds*60+.5)do frame(rate)end end
local function begin(mode)
 if type(mode)=='boolean'then mode=mode and 'walking'or'standing'end
 owner.stop();states={};plays={};yaw=0;first=false;stance=0;ground=true;swim=false;paused=false
 sprinting=false;speedMultiplier=nil;travelAngle=nil;self.position=vector(0,0)
 self.controls.movement=(mode=='walking' or mode=='running' or mode=='sneakWalking' or mode=='sneakRunning')and 1 or 0;self.controls.run=mode=='running' or mode=='sneakRunning';self.controls.sideMovement=0;self.controls.sneak=mode=='kneeling' or mode=='sneakWalking' or mode=='sneakRunning'
 native(mode=='standing'and'idle'or mode=='kneeling'and'idlesneak'or (mode=='sneakWalking'or mode=='sneakRunning')and'sneakforward'or mode=='walking'and'walkforward'or'runforward');step(0,.4)
end
local function ours()return clip(anim.getActiveGroup()or'')end
local function sourceMode(mode)return (cfg.sourceTurn[mode]or{}).sourceMode or mode end
for _,case in ipairs({{'walking','walkforwardhh'},{'running','runforwardhh'},{'sneakRunning','sneakforwardhh'}}) do
 begin(case[1]);stance=2;native(case[2]);step(0,.1);step(900,.2)
 assert(not ours(),'sheathed turn displaced the shield footwork for '..case[1])
 step(0,2)
 local expected=case[1]=='sneakRunning' and 'requiemcrouchrunforwardhh' or case[2]
 assert(states[expected] and not ours(),'armed turn lost '..expected)
end
-- Production policy: slow Sneak never interrupts its gait for a turn;
-- ordinary Run ignores partial fast arcs and gradual half-turns.
for _,rate in ipairs({900,-900})do
 for _,mode in ipairs({'running','sneakRunning'})do
 for _,angle in ipairs({45,90,135})do
  begin(mode);step(rate,angle/math.abs(rate))
  assert(not ours()and states[mode=='running'and'runforward'or'requiemcrouchrunforward'] and owner.turnSpeedScale()==1,'partial '..mode..' arc started a turn/brake')
  step(0,1)
  for _,p in ipairs(plays)do assert(not clip(p.name),'partial Run arc queued a delayed turn')end
 end
 end
 for _,angle in ipairs({45,90,180,270})do
  begin('sneakWalking');step(rate,angle/math.abs(rate));step(0,.2)
  assert(not ours()and states.requiemcrouchforward and owner.turnSpeedScale()==1,'disabled Sneak Walk turn displaced the gait')
  local clock=states.requiemcrouchforward.time;step(0,.2)
  assert(states.requiemcrouchforward.time>clock,'disabled Sneak Walk turn froze movement')
  for _,p in ipairs(plays)do assert(not clip(p.name),'disabled Sneak Walk turn was submitted')end
 end
 -- Ordinary Walk keeps its partial-turn policy.
 for _,mode in ipairs({'walking'})do
  begin(mode);step(rate,.1);assert(ours(),mode..' lost its existing90-degree turn')
 end
end
for _,mode in ipairs({'running','sneakRunning'})do
 begin(mode);step(120,1.5);assert(not ours(),'gradual '..mode..' half-turn started a reversal')
 for _,p in ipairs(plays)do assert(not clip(p.name),'gradual arc queued a delayed turn')end
end
-- The accepted fast Sneak source keeps its authored unit playback, even
-- when travel/entry phases differ. Slow Sneak's derivative stays dormant.
for _,mode in ipairs({'sneakRunning'})do
 for _,ratio in ipairs({.5,1.5})do
  for _,angle in ipairs({0,math.pi/2,math.pi})do
   begin(mode);speedMultiplier=ratio;travelAngle=angle;step(900,.2)
   local group=anim.getActiveGroup();local d=clip(group)
   assert(d and d.prefix==data[sourceMode(mode)].right.prefix,'Sneak did not borrow the ordinary turn')
   assert(states[group].speed==1 and not d.travelSpeed,'borrowed turn retained the rejected travel clock')
   local clock=states[group].time;step(900,.04);group=anim.getActiveGroup()
   assert(states[group].time>clock and states[group].speed==1,'borrowed heading bin changed its clock/rate')
   step(0,2);assert(not ours(),'borrowed turn did not finish')
  end
 end
end
for _,mode in ipairs({'standing','walking','running','kneeling','sneakRunning'})do
 for _,rate in ipairs({900,-900})do
  begin(mode);step(rate,.2)
  local d=ours();local family=data[sourceMode(mode)][rate>0 and 'right'or'left'].prefix;assert(d and d.prefix:sub(1,#family)==family)
  local previous=-1;local bins=0
  for _,p in ipairs(plays)do if clip(p.name)then assert(p.phase>=previous,'heading bin restarted source clock');previous=p.phase;bins=bins+1 end end
  assert(bins>=((mode=='running'or mode=='sneakRunning')and 2 or 5),'live heading compensation was not exercised')
  local group=anim.getActiveGroup();local clock=states[group].time
  local nativeGroup=mode=='standing'and'idle'or mode=='kneeling'and'idlesneak'or (mode=='sneakWalking'or mode=='sneakRunning')and'sneakforward'or mode=='walking'and'walkforward'or'runforward'
  native(mode=='standing'and'turnright'or nativeGroup);assert(anim.getActiveGroup()==group,'native refresh stole source turn')
  step(0,.3);assert(ours()and states[group].time>clock,'source clock did not continue after input stopped')
  assert((owner.turnSpeedScale()<1)==(mode=='walking'or mode=='running'or mode=='sneakWalking'or mode=='sneakRunning'))
  step(0,2);assert(anim.getActiveGroup()==(mode=='kneeling'and'requiemcrouchidle'or mode=='sneakWalking'and'requiemcrouchforward'or mode=='sneakRunning'and'requiemcrouchrunforward'or nativeGroup),'failed to resume native gait: '..mode..' '..tostring(anim.getActiveGroup()))
  assert(owner.turnSpeedScale()==1)
 end
end
-- Borrowed source poses are unchanged, while recovery preserves the captured
-- recipient Sneak clock through four distinct incoming phases.
for _,mode in ipairs({'sneakRunning'})do
 for _,wanted in ipairs({0,.25,.5,.75})do
  begin(mode)
  local loop=mode=='sneakWalking'and'requiemcrouchforward'or'requiemcrouchrunforward'
  local period=data[mode].right.loopPeriod
  states[loop].time=(wanted+.01)*period
  step(900,.2);assert(ours().prefix==data[sourceMode(mode)].right.prefix)
  step(0,1.5)
  local entry,checked
  for _,p in ipairs(plays)do
   if clip(p.name) and p.phase==0 then
    assert(p.outgoing==loop and p.outgoingTime,'borrowed entry cancelled its outgoing pose')
    entry=(p.outgoingTime/period)%1
   elseif p.name==loop and entry then
    local outgoing=p.outgoing and clip(p.outgoing)
    local elapsed=outgoing and p.outgoingTime or data[sourceMode(mode)].right.duration
    local expected=(entry+elapsed/period)%1
    assert(math.abs((p.phase-expected+.5)%1-.5)<1e-6,'borrowed recovery reset the Sneak clock')
    checked=true
   end
  end
  assert(checked,'borrowed turn failed to seed its recipient Sneak loop')
 end
end
for _,mode in ipairs({'sneakRunning'})do
 begin(mode);step(900,.2);paused=true;frame(0);assert(not ours(),'pause retained its moving turn')
 paused=false;frame(0);local group=mode=='sneakWalking'and'requiemcrouchforward'or'requiemcrouchrunforward'
 assert(states[group],'menu close lost the paused gait handoff')
 local clock=states[group].time;step(0,.2);assert(states[group].time>clock,'menu recovery froze the gait')
end
-- Keep reversing without the quiet window until the finite clip naturally
-- auto-disables. The native logical gait remains unchanged throughout.
for _,mode in ipairs({'walking','running','sneakRunning'})do
 begin(mode);step(900,.2)
 for i=1,16 do
  step(i%2==1 and -900 or 900,.10)
  assert(ours()or states[mode=='walking'and'walkforward'or'runforward']or states.requiemcrouchforward or states.requiemcrouchrunforward,mode..' alternating turns lost movement on natural completion')
 end
 local started=0
 for _,p in ipairs(plays)do if clip(p.name)and p.phase==0 then started=started+1 end end
 assert(started==1,mode..' alternating input rearmed full turns before a quiet interval')
end
-- Native Run/Walk does not refresh when sheathed turn-to-movement changes
-- only its heading. Releasing the owned turn must seed the live gait itself.
for _,mode in ipairs({'walking','running'})do
 for _,rate in ipairs({900,-900})do
  for _,offset in ipairs({0,.2})do
   for _,axes in ipairs({{0,-1},{0,1},{1,-1},{1,1},{-1,0},{-1,-1},{-1,1}})do
    begin(mode);step(rate,.2);step(0,offset);assert(ours())
    self.controls.movement,self.controls.sideMovement=axes[1],axes[2]
    frame(0)
    local gait=mode=='walking'and'walkforward'or'runforward'
    assert(not ours()and states[gait],mode..' direction-only handoff lost gait')
    assert(plays[#plays].options.loops>1 and plays[#plays].options.speed>0,'resumed a finite/frozen gait')
    local clock=states[gait].time;step(0,.3)
    assert(states[gait].time>clock,'direction handoff clock stopped')
    local nextGait=axes[1]<0 and(mode=='walking'and'walkback'or'runback')or gait
    native(nextGait);frame(0);assert(anim.getActiveGroup()==nextGait,'native direction refresh lost authority')
   end
  end
 end
end
for _,gait in ipairs({'walking','running'})do
 begin(gait);step(900,.2);self.controls.movement,self.controls.sideMovement=0,-1
 controller.playBlendedAnimation('knockdown',{priority=9,loops=999});frame(0)
 assert(anim.getActiveGroup()=='knockdown','direction handoff stole higher action lane')
 begin(gait);step(900,.2);self.controls.movement,self.controls.sideMovement=0,-1
 local replacement=gait=='walking'and'walkleft'or'runleft'
 native(replacement);frame(0)
 assert(anim.getActiveGroup()==replacement,'direction handoff overrode newer native strafe')
end
for _,mode in ipairs({'sneakRunning'})do
 for _,axes in ipairs({{0,-1},{0,1},{1,-1},{-1,0}})do
  begin(mode);step(900,.2);self.controls.movement,self.controls.sideMovement=axes[1],axes[2]
  frame(0);local group=anim.getActiveGroup()
  assert(not ours()and group:match('^requiemcrouch'),'moving Sneak direction exit lost the owned gait')
  local clock=states[group].time;step(0,.2);assert(states[group]and states[group].time>clock,'moving Sneak exit froze')
 end
end
for _,from in ipairs({'sneakWalking','sneakRunning'})do
 begin(from);step(900,.2);self.controls.run=not self.controls.run
 frame(0);step(0,.1)
 assert(states[self.controls.run and 'requiemcrouchrunforward'or'requiemcrouchforward'],'Sneak Walk/Run toggle lost its unchanged native gait')
end
begin('kneeling');step(120,1.5);assert(not ours(),'slow kneeling turn started full turn')
begin('kneeling');step(900,.5);step(0,2);assert(not ours(),'kneeling spin failed to recover')
begin('kneeling');step(900,.2);self.controls.movement=1;native('sneakforward');frame(0);assert(not ours(),'kneeling turn blocked movement')
begin('kneeling');step(900,.2);first=true;frame(0);assert(not ours(),'kneeling turn survived first person')
begin('kneeling');step(900,.2);paused=true;frame(0);assert(not ours(),'kneeling turn survived inventory')
begin(false);step(900,.1);step(0,1.8);assert(anim.getActiveGroup()=='idle','partial fast turn never settled')
begin(false);step(120,1.5);assert(not ours(),'slow arc started full turn')
begin(false);step(900,.5);local count=0
for _,p in ipairs(plays)do if clip(p.name)and p.phase==0 then count=count+1 end end
assert(count==1,'continuous spin replayed full turn');step(0,2);assert(not ours())
step(-900,.2);assert(ours(),'steady heading did not rearm')
for _,what in ipairs({'walk','run','jump','camera','pause','cell','water','ground','stance','action'})do
 begin(false);step(900,.2);assert(ours())
 if what=='walk'then self.controls.movement=1;native('walkforward')
 elseif what=='run'then self.controls.movement=1;self.controls.run=true;native('runforward')
 elseif what=='jump'then self.controls.jump=true;native('jump')
 elseif what=='camera'then first=true
 elseif what=='pause'then paused=true
 elseif what=='cell'then self.cell={id='other'}
 elseif what=='water'then swim=true
 elseif what=='ground'then ground=false
 elseif what=='stance'then stance=1
 elseif what=='action'then controller.playBlendedAnimation('knockdown',{priority=9,loops=999})end
 frame(0);assert(not ours(),'failed interruption: '..what);self.controls.jump=false
end
begin(true);step(900,.2);self.controls.movement=0;native('idle');frame(0);assert(not ours())
begin('running');sprinting=true;step(900,.2);assert(not ours(),'Sprint selected ordinary Run turn')
begin('running');step(900,.2);sprinting=true;frame(0);assert(not ours(),'Sprint did not interrupt ordinary Run turn')
begin(false);veto=true;step(900,.2);assert(not ours()and anim.getActiveGroup()=='idle');veto=false
begin(false);missing='source';step(900,.2);assert(not ours()and anim.getActiveGroup()=='idle','missing bank displaced native idle');missing=nil
begin(true);step(900,.2);owner.stop();assert(not ours(),'load/inactive retained turn')
-- Exercise both real presenters in the parent's actual update order. Native
-- Run is deliberately not refreshed when only the Sprint key changes.
local sprintCfg=require('scripts.Requiem.balance_config').movement.sprintAnimation
local peer=require('scripts.Requiem.sprint_animation').new(sprintCfg)
local function updatePeer()
 peer.update({paused=paused,moving=self.controls.movement~=0,
  forward=self.controls.run and self.controls.movement>0,sprint=sprinting and self.controls.run,
  speed=sprintCfg.nativeVelocity,unarmed=true,directionEligible=false,inputThreshold=.05},1/60)
end
for _,mode in ipairs({'standing','walking','running','kneeling','sneakRunning'})do
 for _,rate in ipairs({900,-900})do
  for _,offset in ipairs({0,.2})do
   companion=nil;peer.reset();begin(mode);companion=updatePeer;updatePeer()
   step(rate,.2);step(0,offset);assert(ours(),'handoff fixture failed to start turn')
   if mode=='walking'then
    sprinting=true;frame(0);assert(ours()and not states[sprintCfg.group],'Walk incorrectly promoted to Sprint')
   end
   self.controls.sneak=false;self.controls.movement,self.controls.run=1,true;sprinting=true
   if mode=='kneeling'or mode=='sneakWalking'or mode=='sneakRunning'then native('runforward')end -- Actual gait changes when leaving Sneak.
   frame(0)
   assert(not ours()and peer.isActive()and states[sprintCfg.group],'turn → Sprint lost its movement lane: '..mode)
   assert(plays[#plays].options.loops>1,'handoff restored a finite Sprint loop')
   local clock=states[sprintCfg.group].time;step(0,.2)
   assert(states[sprintCfg.group].time>clock,'Sprint resumed as a frozen pose')
  end
 end
end
paused=true;frame(0);assert(not states[sprintCfg.group],'inventory retained Sprint after handoff')
paused=false;frame(0);step(0,.2);assert(states[sprintCfg.group],'pause recovery lost Sprint after handoff')
companion=nil;peer.reset();owner.stop()
states={};sprinting=true;self.controls.run=true;self.controls.movement=1
controller.playBlendedAnimation('knockdown',{priority=9,loops=999})
updatePeer();assert(not states[sprintCfg.group]and anim.getActiveGroup()=='knockdown','empty-lane Sprint recovery overrode a higher action')
peer.reset()
print('PASS source turns: slow Sneak disabled with live gait, Run partial/gradual arcs rejected and fast half-turns preserved, Run/fast Sneak reversal gates and unchanged Walk, phase/heading bins, no spin replay, pause/native/side/gait/Sprint handoffs')
