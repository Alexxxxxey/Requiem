-- Exercise the real shared presenter; mock only native APIs and motion witnesses.
local balance=require('scripts.Requiem.balance_config').movement
local sprint,dir=balance.sprintAnimation,{}
for k,v in pairs(balance.directionalRunAnimation)do dir[k]=v end
local handlers,states,plays={}, {}, {}
local vector={};vector.__index=vector
function vector.__sub(a,b)return setmetatable({x=a.x-b.x,y=a.y-b.y,z=a.z-b.z},vector)end
local function vec(x,y)return setmetatable({x=x,y=y,z=0},vector)end
local identity=setmetatable({}, {__mul=function(_,v)return v end})
local actor={position=vec(0,0),rotation={inverse=function()return identity end},cell={id='test'}}
local periods={idle=1,runforward=22/30,runback=.8,runforward1h=.7,runback1h=.7,runleft=.7,walkforward=1,jump=1,[sprint.group]=16/30}
periods.runbackbow,periods.requiemjogbackbow=.933333,.8
local starts={};local ready=true
for key,p in pairs(dir.profiles)do periods[p.group]=key=='back' and .8 or key:match('^forward') and 25/30 or 22/30;starts[p.group]=7+periods[p.group]*3 end
local anim={PRIORITY={Default=0,Movement=5},BLEND_MASK={All=15,LowerBody=1},BONE_GROUP={LowerBody=1}}
function anim.hasGroup(_,g)return periods[g]~=nil and ready end
function anim.getTextKeyTime(_,text)local g,k=text:match('^(.-): (.*)$');return (starts[g] or .2)+(k=='loop stop' and (periods[g] or 0) or 0)end
function anim.getCurrentTime(_,g)return states[g]and states[g].time or-1 end
function anim.isPlaying(_,g)return states[g]~=nil end
function anim.cancel(_,g)states[g]=nil end
function anim.setSpeed(_,g,s)assert(states[g]);states[g].speed=s end
function anim.getActiveGroup()
 local group,priority=nil,-1
 for g,s in pairs(states)do if s.mask%2==1 and s.priority>priority then group,priority=g,s.priority end end
 return group
end
local function copy(x)local r={}for k,v in pairs(x)do r[k]=v end return r end
local veto
local controller={addPlayBlendedAnimationHandler=function(fn)handlers[#handlers+1]=fn end}
function controller.playBlendedAnimation(g,o)
 for _,fn in ipairs(handlers)do if fn(g,o)==false then break end end
 if veto==g then o.skip=true end
 if o.skip then return end
 for old,s in pairs(states)do if s.priority==o.priority then states[old]=nil end end
 states[g]={time=(starts[g] or .2)+(o.startPoint or 0)*(periods[g] or 1),speed=o.speed or 1,priority=o.priority,mask=o.blendMask or 15}
 plays[#plays+1]={group=g,options=copy(o)}
end
local first=false
package.loaded['openmw.animation']=anim;package.loaded['openmw.interfaces']={AnimationController=controller}
package.loaded['openmw.self']=actor;package.loaded['openmw.camera']={MODE={FirstPerson=1},getMode=function()return first and 1 or 2 end}
local presenter=require('scripts.Requiem.sprint_animation').new(sprint,dir)
local options={priority=5,blendMask=15,loops=1000,speed=1,startKey='start',stopKey='stop'}
local ctx={forward=true,sprint=false,directionEligible=true,unarmed=true,forwardAxis=1,sideAxis=0,nativePrefix='runforward',speed=245}
local function step(count,dt,move)
 dt=dt or 1/60
 for _=1,count do
  if move~=false then actor.position=vec(actor.position.x+ctx.sideAxis*dt*100,actor.position.y+ctx.forwardAxis*dt*100)end
  for _,s in pairs(states)do s.time=s.time+dt*s.speed end
  presenter.update(ctx,dt)
 end
end
local function direction(f,s)
 ctx.forwardAxis,ctx.sideAxis=f,s;ctx.forward=f>0;ctx.nativePrefix=f<0 and'runback'or'runforward'
end
presenter.update(ctx,1/60);controller.playBlendedAnimation('runforward',copy(options));step(20)
assert(not presenter.isActive()and states.runforward,'straight accepted Slow Run was replaced')
-- Production routing uses Slow Run on forward diagonals.
assert(dir.enabled and dir.diagonalsEnabled==false,'expected dedicated diagonal clips to be off')
for _,axes in ipairs({{1,-1},{1,1}})do
 direction(axes[1],axes[2]);controller.playBlendedAnimation(ctx.nativePrefix,copy(options));step(30)
 assert(not presenter.isActive()and states[ctx.nativePrefix],'disabled diagonal claimed native Run')
 local count=#plays;step(30);assert(#plays==count,'disabled diagonal churned native playback')
end
for _,initialSide in ipairs({-1,1}) do
 presenter.reset();states={};direction(-1,initialSide)
 controller.playBlendedAnimation('runback',copy(options));step(30)
 local back=dir.profiles.back.group
 assert(presenter.getGroup()==back and states[back],'rear diagonal did not acquire Jog Backward')
 local count=#plays
 for _,side in ipairs({initialSide/2,0,-initialSide}) do
  direction(-1,side);step(10)
  assert(presenter.getGroup()==back and #plays==count,'changing rear direction restarted Jog Backward')
 end
 ctx.unarmed=false;step(10)
 assert(not presenter.isActive() and states.runback,'armed rear diagonal retained sheathed Jog Backward')
 ctx.unarmed=true
end
-- Fists take the sword's straight Jog and leave diagonals to ground carry.
periods.idlehh,periods.runbackhh,periods.runforwardhh=1,.8,.8
periods.requiemjogbackhh,periods.requiemsprintforwardhh=.8,16/30
presenter.reset();states={};ctx.unarmed=false;ctx.fists=true
direction(-1,-1);controller.playBlendedAnimation('runbackhh',copy(options));step(30)
assert(not presenter.isActive() and states.runbackhh)
direction(-1,0);step(30);assert(presenter.getGroup()=='requiemjogbackhh')
direction(-1,1);step(30);assert(not presenter.isActive() and states.runbackhh)
direction(1,0);ctx.sprint=true;controller.playBlendedAnimation('runforwardhh',copy(options));step(20)
assert(presenter.isSprinting() and presenter.getGroup()=='requiemsprintforwardhh')
direction(0,0);ctx.sprint=false;ctx.moving=false;step(1)
assert(states.idlehh and not states.requiemsprintforwardhh)
ctx.fists=nil;ctx.moving=true
for _,gait in ipairs({'requiemgroundrunback','requiemgroundshieldrunback'}) do
 presenter.reset();states={};ctx.unarmed=false;direction(-1,0)
 controller.playBlendedAnimation('runback1h',copy(options))
 states[gait]={time=0,speed=1,priority=6,mask=15}
 step(30)
 assert(presenter.getGroup()==dir.profiles.back.group,gait..' masked the backward Jog clock')
end
presenter.reset();states={};ctx.unarmed=true
direction(1,0);ctx.sprint=true;controller.playBlendedAnimation('runforward',copy(options));step(20)
assert(presenter.isSprinting() and presenter.getGroup()==sprint.group)
direction(1,1);ctx.sprint=false;step(1);assert(not presenter.isActive()and states.runforward)
presenter.reset();states={};dir.diagonalsEnabled=true;direction(1,0)
-- Retained opt-in diagonal regression matrix. Only the copied test config is
-- enabled here; the installed comparison remains off and assets stay intact.
for _,case in ipairs({{1,-1,'forwardLeft'},{1,1,'forwardRight'},{-1,1,'backRight'},{-1,-1,'backLeft'},{-1,0,'back'}})do
 direction(case[1],case[2]);controller.playBlendedAnimation(ctx.nativePrefix,copy(options));step(2)
 assert(not presenter.isActive(),'direction activated before settling')
 step(20);local p=dir.profiles[case[3]]
 assert(presenter.getGroup()==p.group and states[p.group],case[3]);assert(not presenter.isSprinting())
 assert(math.abs(states[p.group].speed-ctx.speed/p.nativeVelocity)<1e-8)
 local count=#plays;step(80);assert(#plays==count,'loop restarted on stable input')
end
-- No native event is needed to change two diagonals sharing runforward.
direction(1,-1);controller.playBlendedAnimation('runforward',copy(options));step(20)
direction(1,1);step(20);assert(presenter.getGroup()==dir.profiles.forwardRight.group)
-- Sparse physics samples and tiny sideways corrections must not alternate
-- the latched diagonal with native Slow Run while input stays unchanged.
local stablePlays=#plays
step(24,nil,false)
assert(presenter.getGroup()==dir.profiles.forwardRight.group and #plays==stablePlays,
 'a missing physics sample switched the diagonal back to native Run')
actor.position=vec(actor.position.x+.001,actor.position.y+.1);presenter.update(ctx,1/60)
assert(presenter.getGroup()==dir.profiles.forwardRight.group and #plays==stablePlays)
controller.playBlendedAnimation('idle',{priority=0,blendMask=15})
assert(presenter.getGroup()==dir.profiles.forwardRight.group,
 'native companion Idle cancelled an ongoing diagonal')
-- Actual movement must agree with input; walls/turning delay cannot arm a diagonal.
presenter.reset();states={};direction(1,1);controller.playBlendedAnimation('runforward',copy(options));step(30,nil,false)
assert(not presenter.isActive(),'diagonal ignored the actual movement witness')
-- Armed diagonals keep native upper-body/aiming; backward can inherit a lower-body mask.
ctx.unarmed=false;step(30);assert(not presenter.isActive())
direction(-1,0);local armed=copy(options);armed.blendMask=1
controller.playBlendedAnimation('runback1h',armed);controller.playBlendedAnimation('weapon',{priority=7,blendMask=14});step(20)
assert(presenter.getGroup()==dir.profiles.back.group and states.weapon and states[dir.profiles.back.group].mask==1)
for _, side in ipairs({-1,1}) do
 direction(-1,0);controller.playBlendedAnimation('runback1h',copy(armed));step(20)
 local count=#plays
 direction(0,side);step(8)
 assert(states[dir.profiles.back.group] and #plays==count,'restored backward gait while awaiting the strafe')
 local lateral=side<0 and 'runleft1h' or 'runright1h'
 controller.playBlendedAnimation(lateral,copy(armed));step(8)
 assert(not presenter.isActive() and states[lateral] and states.weapon,'backward jog displaced the armed strafe')
 -- Real keyboard changes can include an idle tick. Test native delivery
 -- both before and after the first update with side input.
 direction(-1,0);controller.playBlendedAnimation('runback1h',copy(armed));step(20)
 direction(0,0);ctx.moving=false;step(2)
 direction(0,side);ctx.moving=true
 local stopped=#plays
 if side<0 then step(1) end
 controller.playBlendedAnimation(lateral,copy(armed));step(8)
 assert(#plays==stopped+1 and states[lateral] and states.weapon,'post-stop recovery overwrote the native strafe')
end
ctx.unarmed=true
-- A straight Sprint hands back to the opt-in Jog when a diagonal is selected.
direction(1,0);ctx.sprint=true;controller.playBlendedAnimation('runforward',copy(options));step(20)
assert(presenter.isSprinting()and presenter.getGroup()==sprint.group)
direction(1,1);ctx.sprint=false;step(30);assert(presenter.getGroup()==dir.profiles.forwardRight.group)
-- A veto while replacing a live custom group must leave a live native Run.
veto=dir.profiles.forwardLeft.group;direction(1,-1);step(30)
assert(states.runforward and not states[veto],'veto stranded the movement clock');veto=nil
step(20);assert(presenter.getGroup()==dir.profiles.forwardLeft.group)
-- Perspective bank rebuild keeps the current backward prefix and never leaks the FP mask.
direction(-1,0);controller.playBlendedAnimation('runback',copy(options));step(20)
first=true;states={};local fp=copy(options);fp.blendMask=14;controller.playBlendedAnimation('runback',fp);step(3)
assert(not presenter.isActive());first=false;states={idle={time=0,speed=1,priority=0,mask=15}};step(20)
assert(presenter.getGroup()==dir.profiles.back.group and states[dir.profiles.back.group].mask==15)
-- Native movement exclusions and cleanup never force controls or keep a custom pose in the air.
ctx.directionEligible=false;ctx.forward=false;step(1);assert(not presenter.isActive())
ctx.directionEligible=true;direction(1,-1);controller.playBlendedAnimation('runforward',copy(options));step(20)
controller.playBlendedAnimation('jump',{priority=4,blendMask=15});ctx.directionEligible=false;ctx.forward=false;step(2)
assert(not presenter.isActive()and states.jump)
ctx.directionEligible=true;direction(-1,0);controller.playBlendedAnimation('runback',copy(options));step(20)
-- Stop without a native Idle event, including before a throttled simulation
-- update. Never resume the captured Run over an already stationary actor.
ctx.moving=false;ctx.directionEligible=true;direction(0,0)
presenter.update(ctx,1/60)
assert(not presenter.isActive()and states.idle and not states[dir.profiles.back.group]
 and not states.runback,'zero axes restored the captured native Run')
local count=#plays;presenter.releaseIfStopped(false,false);assert(#plays==count,'idle restarted every frame')
ctx.moving=true;ctx.directionEligible=true;direction(-1,0)
controller.playBlendedAnimation('runback',copy(options));step(20);assert(presenter.isActive())
actor.controls={movement=0,sideMovement=0}
presenter.releaseIfStopped(false,false)
controller.playBlendedAnimation('runback',copy(options))
assert(not presenter.isActive(),'stale native Run callback reacquired released controls')
actor.controls=nil;step(20);assert(presenter.isActive())
-- Inventory can pause simulation before an update observes released keys.
presenter.releaseIfStopped(true,true)
assert(not presenter.isActive()and states.idle and not states[dir.profiles.back.group])
ctx.paused=true;count=#plays;presenter.update(ctx,2);assert(#plays==count)
ctx.paused=false;step(30);assert(presenter.getGroup()==dir.profiles.back.group)
-- Dodge has higher priority and can end without a new native Run event.
-- Its slow braking samples must not dispose of the restored engine loop.
controller.playBlendedAnimation('requiemdodgebackward',{priority=7,blendMask=15})
ctx.dodging,ctx.directionEligible,ctx.moving=true,false,false
direction(0,0);step(3)
assert(states.runback and states.requiemdodgebackward and not presenter.isActive())
local restoredCount=#plays
presenter.releaseIfStopped(false,false)
assert(states.runback and #plays==restoredCount,'slow Dodge cancelled or restarted the native Run')
anim.cancel(actor,'requiemdodgebackward')
ctx.dodging,ctx.directionEligible,ctx.moving=false,true,true
direction(-1,0);step(20)
assert(presenter.getGroup()==dir.profiles.back.group,'needed another native Run event after Dodge')
presenter.reset();for _,p in pairs(dir.profiles)do states[p.group]={time=1,speed=0,priority=5,mask=15}end
presenter.reset();for _,p in pairs(dir.profiles)do assert(not states[p.group])end
ctx.unarmed=false
direction(-1,0);controller.playBlendedAnimation('runbackbow',copy(options));step(20)
assert(states.requiemjogbackbow and not states[dir.profiles.back.group],'backward Jog lost the bow grip')
local played=#plays
step(20)
assert(#plays==played and states.requiemjogbackbow,'bow Jog restarted on a steady input')
first=true;step(1)
assert(not presenter.isActive() and not states.requiemjogbackbow,'third-person bow legs persisted in first person')
first=false;controller.playBlendedAnimation('runbackbow',copy(options));step(20)
assert(states.requiemjogbackbow,'lost bow Jog on return to third person')
direction(1,0);ctx.sprint=true
controller.playBlendedAnimation('runforwardbow',copy(options));step(20)
assert(states.runforwardbow and not presenter.isActive(),'Sprint replaced the bow grip')
print('PASS shared Jog Backward, continuous rear direction changes, straight Sprint handoff to diagonal Run and opt-in directional lifecycle')
