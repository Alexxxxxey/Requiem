-- Actual jump owner + actual read-only water predictor; native API boundaries only.
local balance=require('scripts.Requiem.balance_config')
local cfg=balance.movement.runningJumpAnimation
local dive=cfg.dive
local vec={};vec.__index=vec
local function V(x,y,z)return setmetatable({x=x,y=y,z=z},vec)end
function vec.__add(a,b)return V(a.x+b.x,a.y+b.y,a.z+b.z)end
local actor={object={},scale=1,position=V(0,0,512),cell={id='water',hasWater=true,waterLevel=0}}
local record={race='test',isMale=true}
local height={male=1,female=.95}
package.loaded['openmw.core']={getGMST=function(key)assert(key=='fSwimHeightScale');return .9 end}
package.loaded['openmw.types']={NPC={record=function()return record end,races={records={test={height=height}}}}}
local world,first,available,veto,rayCount='deep',false,true,false,0
local states,handlers,skills,plays={},{},{},{}
local keys={[cfg.group]={start=0,apex=7/30,land=14/30,stop=22/30},
 [dive.group]={start=0,apex=8/30,land=23/30,stop=24/30}}
for _,g in ipairs({'idleswim','swimwalkforward','swimrunforward','swimwalkback'})do
 keys[dive.swimTransitionPrefix..g]={start=2,stop=2.45}
 keys[g]=g=='idleswim'and{start=0,stop=2}or{start=0,['loop start']=.2,['loop stop']=1.2,stop=1.4}
end
local anim={PRIORITY={Movement=5},BLEND_MASK={All=15,LowerBody=1}}
function anim.hasGroup(_,g)return g~=dive.group or available end
function anim.getTextKeyTime(_,key)
 local g,k=key:match('^(.-): (.*)$')
 if first and keys[g]then return nil end
 if keys[g]then return keys[g][k]or -1 end
 return k=='loop start'and 0 or k=='loop stop'and 1 or 0
end
function anim.getCurrentTime(_,g)return states[g]and states[g].time or -1 end
function anim.cancel(_,g)states[g]=nil end
function anim.setSpeed(_,g,s)states[g].options.speed=s end
local controller={addPlayBlendedAnimationHandler=function(f)handlers[#handlers+1]=f end}
function controller.playBlendedAnimation(g,o)
 for i=#handlers,1,-1 do if handlers[i](g,o)==false then break end end
 if o.skip or veto and g==dive.group then return end
 for name,s in pairs(states)do if s.options and s.options.priority==o.priority then states[name]=nil end end
 local a=anim.getTextKeyTime(nil,g..': '..(o.startKey or 'start'))or 0
 local b=anim.getTextKeyTime(nil,g..': '..(o.stopKey or 'stop'))or 1
 states[g]={time=a+(b-a)*(o.startPoint or 0),options=o}
 plays[#plays+1]={group=g,options=o}
end
local I={AnimationController=controller,SkillProgression={
 SKILL_USE_TYPES={Acrobatics_Jump=0,Acrobatics_Fall=1},
 addSkillUsedHandler=function(f)skills[#skills+1]=f end}}
local nearby={COLLISION_TYPE={Default=1,Water=2}}
function nearby.castRay(a,b,o)
 rayCount=rayCount+1
 assert(o.ignore==actor.object,'prediction must ignore self')
 if world=='error'then error('unloaded query')end
 local water=actor.cell.waterLevel
 local bed=type(world)=='number' and -world or world=='dry'and 64 or world=='shallow'and -96 or -512
 if world=='shelf' and a.x>0 then bed=-60 end
 local plane=water+(o.collisionType==2 and 0 or bed)
 local t=(plane-a.z)/(b.z-a.z)
 local best=t>=0 and t<=1 and t or nil
 if world=='obstacle'and o.collisionType==1 and b.y~=a.y then
  local wall=(150-a.y)/(b.y-a.y)
  if wall>=0 and wall<=1 and (not best or wall<best)then best=wall end
 end
 if not best then return {hit=false}end
 return {hit=true,hitPos=V(a.x+(b.x-a.x)*best,a.y+(b.y-a.y)*best,a.z+(b.z-a.z)*best)}
end
package.loaded['openmw.util']={vector3=V}
package.loaded['openmw.nearby']=nearby
package.loaded['openmw.self']=actor
package.loaded['openmw.interfaces']=I
package.loaded['openmw.animation']=anim
package.loaded['openmw.camera']={MODE={FirstPerson=1},getMode=function()return first and 1 or 2 end}
local owner=require('scripts.Requiem.running_jump_animation').new(cfg,balance.movement.movementInputThreshold)
local c,t,origin
local function step(dt,y,z,ground)
 t=t+dt;actor.position=V(0,y,z)
 c.time,c.z,c.position,c.ground=t,z,actor.position,ground==true
 owner.update(c,dt)
end
local function reset(z)
 world,first,available,veto,rayCount='deep',false,true,false,0
 states,plays={},{};owner.reset();t=0;origin=z or 512
 actor.cell={id='water',hasWater=true,waterLevel=0};actor.position=V(0,0,origin)
 c={runGroup=cfg.group,diveEligible=true,diveAllowed=true,moving=true,ground=true,z=origin,forwardAxis=1,sideAxis=0,
  position=actor.position,cell='water',time=0,gravity=balance.fallDamage.gravityUnits,mask=15,blocked=false,paused=false}
 owner.update(c,.02)
end
local function witness(kind)
 local p={useType=kind or 0,skillGain=2}
 for _,f in ipairs(skills)do assert(f('acrobatics',p)~=false)end
 assert(p.skillGain==2,'presentation modified jump payment/XP witness')
end
local function native(name,key)
 local o={priority=name=='jump'and 4 or name=='idleswim'and 3 or 5,blendMask=15,startKey=key or 'start',stopKey='stop'}
 controller.playBlendedAnimation(name,o);return o
end
local function air(dt)
 local n=t+dt
 step(dt,250*n,origin+250*n-balance.fallDamage.gravityUnits*n*n/2,false)
end
local function launch()
 witness();native('jump');air(.02)
end
reset();launch()
assert(owner.getGroup()==dive.group and owner.getPhase()=='dive'and states.jump and states[dive.group])
assert(states[dive.group].options.priority==5 and states[dive.group].options.blendMask==15)
assert(states[dive.group].options.autoDisable==false and states[dive.group].options.loops==0)
local count=#plays
for _=1,50 do air(.02)end
assert(#plays==count,'dive restarted every update')
-- Native physics marks Swimming before the controller sends its animation.
c.swimming,c.swimAllowed,c.blocked=true,true,true
step(.02,350,-40,false)
assert(owner.getPhase()=='dive','physics water flag cancelled the pose before Swim selection')
native('swimwalkforward')
local bridge=dive.swimTransitionPrefix..'swimwalkforward'
assert(owner.getPhase()=='surface'and states[bridge]and not states[dive.group])
assert(not states.swimwalkforward,'native Swim replaced the short surface bridge')
native('idleswim')
assert(owner.getGroup()==bridge and states[bridge],'native companion idle erased the moving surface bridge')
c.swimming,c.swimAllowed,c.blocked=true,true,true
step(dive.swimTransitionSeconds/2,400,-40,false)
assert(owner.getGroup()==bridge,'swimming blocked the ongoing surface transition')
step(dive.swimTransitionSeconds/2,420,-40,false)
assert(not owner.isActive()and not states[bridge]and states.swimwalkforward)
assert(math.abs(states.swimwalkforward.options.startPoint-.45)<1e-5,'native swimming resumed on the wrong cycle phase')
-- The waterline itself, a low bank and the former cliff all qualify.
reset(128);launch();assert(states[dive.group],'128-unit takeoff rejected')
reset(0);launch();assert(states[dive.group])
reset(-4);launch();air(.04);assert(states[dive.group],'jump from a submerged bank failed to enter from above')
reset(0);witness();native('jump');step(.02,5,2)
local short=assert(states[dive.group],'waterline takeoff rejected').options
assert(short.startPoint>0 and short.speed<=(23/30)/dive.minimumPlaybackSeconds+1e-6)
reset(24);world=122;launch();assert(states[dive.group],'low bank over swimmable water rejected')
-- The solver can briefly announce a grounded Run when the bottom is just
-- below swimming depth. The actual Swim event must still get its entry bridge.
c.swimAllowed=true;step(.02,185,-118,true)
assert(owner.getPhase()=='dive' and native('runforward').skip)
native('jump','loop stop');assert(owner.getPhase()=='dive')
c.swimming=true;native('swimrunforward');assert(owner.getPhase()=='surface')
reset(24);launch();world=96;c.swimAllowed=true;step(.02,185,-95,true)
assert(not owner.isActive(),'real wading contact retained the entry pose')
-- Strict swim threshold at the standing feet, including instance scale and race height.
local limit=balance.movement.swimRigHeight*.9+dive.standingFloorOffset
for _,delta in ipairs({-.01,0,.01})do
 reset(38);actor.cell.waterLevel=35;world=limit+delta;launch()
 assert((states[dive.group]~=nil)==(delta>0),'wrong boundary at depth '..world)
end
reset(8);actor.scale=1.1;world=122;launch();assert(not states[dive.group])
reset(8);actor.scale=1;record.isMale=false;world=116;launch();assert(states[dive.group])
record.isMale=true
for _,case in ipairs({'dry','shallow','shelf','obstacle','error','no-water'})do
 reset();world=case
 if case=='no-water'then actor.cell.hasWater=false end
 launch();assert(not states[dive.group],case..' selected dive')
 assert(states.jump and owner.getGroup()==cfg.group,'regular running jump lost on '..case)
end
for _,kind in ipairs({false,1})do
 reset();if kind then witness(kind)end;native('jump');air(.02)
 assert(not owner.isActive()and not states[dive.group],'fall without actual jump selected dive')
end
reset();c.runGroup=nil;owner.update(c,.02);launch()
assert(states[dive.group]and owner.getGroup()==dive.group,'forward walking takeoff over deep water rejected')
reset();c.runGroup=nil;owner.update(c,.02);world='dry';launch()
for _=1,15 do air(.02)end
assert(not states[dive.group],'dry native flight selected a custom pose')
step(.02,100,512,true)
assert(not owner.isActive()and not states[dive.group],'non-diving native flight left a pending owner')
-- Retain the confirmed flight beyond the short witness window. A very high
-- cliff can enter prediction range later without turning a ledge fall into a jump.
reset(10000);launch();assert(owner.getGroup()==cfg.group,'high flight skipped normal initial Jump')
for _=1,150 do air(.02)end
assert(owner.getGroup()==dive.group,'very high confirmed cliff jump never selected a late dive')
reset();first=true;launch();assert(owner.getPhase()=='dive'and not states[dive.group])
air(.2);first=false;states={jump={}};air(.02)
assert(states[dive.group]and states[dive.group].options.startPoint>0,'camera return restarted dive')
first=true;air(.02);native('swimwalkforward');assert(not owner.isActive(),'FP water entry retained dive')
-- Idle Swim is a native idle family, not a swim-prefixed movement event.
reset();launch();for _=1,45 do air(.02)end
native('jump','loop stop')
assert(owner.getPhase()=='dive','water-entry native Jump stop prematurely released Dive')
native('idleswim');assert(owner.getPhase()=='surface')
c.swimming,c.swimAllowed=true,true
step(dive.swimTransitionSeconds,300,-40,false)
assert(not owner.isActive()and states.idleswim and math.abs(states.idleswim.options.startPoint-.225)<1e-5)
for _,mode in ipairs({'turn','stop','hit','camera','lock','load'})do
 reset();launch();for _=1,45 do air(.02)end;native('swimwalkforward')
 assert(owner.getPhase()=='surface');c.swimming,c.swimAllowed=true,true
 if mode=='turn'then native('swimwalkback')
 elseif mode=='stop'then c.moving=false;native('idleswim');assert(states.idleswim and not states.swimwalkforward)
 elseif mode=='hit'then native('hit1')
 elseif mode=='camera'then first=true;step(.02,300,-40,false)
 elseif mode=='lock'then c.swimAllowed=false;step(.02,300,-40,false)
 else owner.reset()end
 assert(not owner.isActive()and not states[bridge],mode..' retained a surface overlay')
end
reset();launch();world='obstacle';air(.06)
assert(not owner.getPhase() and not states[dive.group] and states.jump and owner.saveJumpDirection(),
 'lost dive trajectory must release its pose while the confirmed jump retains its direction')
for _,case in ipairs({'blocked','cell','stance','ground','pause','knock','reset','missing','veto'})do
 reset();available=case~='missing';veto=case=='veto';launch()
 if case=='blocked'then c.blocked=true;air(.02)
 elseif case=='cell'then c.cell='elsewhere';air(.02)
 elseif case=='stance'then c.diveAllowed=false;air(.02)
 elseif case=='ground'then step(.02,10,512,true)
 elseif case=='pause'then local n=#plays;c.paused=true;air(.2);assert(#plays==n);c.paused=false;owner.reset()
 elseif case=='knock'then native('knockdown')
 elseif case=='reset'then owner.reset()
 else assert(not states[dive.group]);step(.02,10,512,true)end
 assert(not states[dive.group],case..' retained dive pose')
end
for _,fps in ipairs({30,60,144,1000})do
 reset();witness();native('jump')
 for _=1,math.ceil(.04*fps)do air(1/fps)end
 assert(owner.getGroup()==dive.group,'dive selection failed at FPS '..fps)
 assert(rayCount<=18,'unexpected global/per-frame probe work')
end
print('PASS water dive: waterline and low-bank jumps, short wind-up, actor-specific swim depth, dry/shallow/edge/obstacle/fall exclusions, native Swim handoff and FPS coverage')
