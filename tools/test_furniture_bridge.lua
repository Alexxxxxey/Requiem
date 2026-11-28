-- An unsafe final connection must not invent a new visible starting point.
local met={}
local function v(x,y,z)return setmetatable({x=x,y=y,z=z},met)end
met.__index={length=function(a)return math.sqrt(a.x*a.x+a.y*a.y+a.z*a.z)end}
met.__add=function(a,b)return v(a.x+b.x,a.y+b.y,a.z+b.z)end
met.__sub=function(a,b)return v(a.x-b.x,a.y-b.y,a.z-b.z)end
local rot={inverse=function(s)return s end};setmetatable(rot,{__mul=function(_,p)return p end})
package.loaded['openmw.util']={vector3=v}
package.loaded['openmw.core']={getSimulationTime=function()return 0 end}
package.loaded['openmw.animation']={}
package.loaded['openmw.interfaces']={}
package.loaded['openmw.types']={Actor={getPathfindingAgentBounds=function()return{halfExtents=v(16,16,64)}end}}
local clear=true
package.loaded['scripts.Requiem.teleport_safety']={clearSegment=function()return clear end}
local step=require('scripts.Requiem.furniture_step')
local actor={position=v(0,50,0)}
local goal,anchor=v(0,30,0),v(0,0,40)
local fit=assert(step.begin(actor,rot,anchor,goal,1,1))
assert(fit.from==actor.position,'keep actual feet rather than replacing them with the goal')
clear=false;assert(not step.begin(actor,rot,anchor,goal,1,1),'blocked connection cancels')
clear=true;actor.position=v(0,50,100)
assert(not step.begin(actor,rot,anchor,goal,1,1),'another floor cannot become a hidden shortcut')
actor.position=v(200,50,0)
assert(not step.begin(actor,rot,anchor,goal,1,1),'outside compensation range cancels instead of changing origin')
assert(actor.position.x==200,'admission never moves the actor')
print('PASS actual furniture bridge: real origin retained; blocked, wrong-floor and out-of-range transfers refused')

-- Quantized native KF clock: repeated float samples must neither stall nor
-- multiply actual travel speed. Exercise near/far and their shared boundary.
local anim=package.loaded['openmw.animation']
local I=package.loaded['openmw.interfaces']
local clock,speed,span,playing,quantum
local base=50000
local function quantize(t)return math.floor(t/quantum+.5)*quantum end
anim.hasGroup=function()return true end
anim.isPlaying=function()return playing and clock<span end
anim.getCompletion=function()return clock/span end
anim.getTextKeyTime=function()return base end
anim.getCurrentTime=function()return base+clock end
anim.setSpeed=function(_,_,s)speed=s end
anim.PRIORITY={Scripted=13}
I.AnimationController={playBlendedAnimation=function(_,options)
 span=2*tonumber(options.stopKey:sub(2))+2
 clock=quantize(base+options.startPoint*span)-base
 speed,playing=options.speed,true
end}
for _,fps in ipairs({30,60,240})do for _,q in ipairs({1/1024,1/128})do
 for _,distance in ipairs({8,28,80,160})do for _,multiplier in ipairs({1,2})do
  quantum=q;clock,speed,span,playing=0,0,1,false
  local bridge={from=v(0,distance,0),target=v(0,0,0),height=1,width=1}
  local dt,elapsed=1/fps,0
  while elapsed<8 do
   if step.bedStride(actor,bridge,rot,'requiemstridefloor0',multiplier,dt)then break end
   clock=math.min(span,quantize(base+clock+speed*dt)-base)
   elapsed=elapsed+dt
  end
  local expected=distance/require('scripts.Requiem.balance_config').furnitureStep.finalStepSpeed/multiplier
  local tolerance=3*dt+q*(distance>64 and 8 or 1)/multiplier
  assert(math.abs(elapsed-expected)<tolerance,table.concat({fps,q,distance,multiplier,elapsed,expected},' / '))
 end end
end end
print('PASS48 native float-clock travel cases at30/60/240fps: near/far crossing and accelerated exit keep elapsed-time pace')

local cfg=require('scripts.Requiem.balance_config').furnitureStep
local function copy(t)local out={};for k,v in pairs(t)do out[k]=type(v)=='table'and copy(v)or v end;return out end
for _,fps in ipairs({30,60,240})do for _,q in ipairs({1/1024,1/128})do
 for _,distance in ipairs({2,8,28,80,160})do
  quantum=q;clock,speed,span,playing=0,0,1,false
  local bridge={from=v(0,distance,0),target=v(0,0,0),height=1,width=1}
  local dt,elapsed,saved=1/fps,0,false
  local ramp=cfg.finalStepSpeed*(cfg.chairApproachStartSeconds+cfg.chairApproachStopSeconds)/2
  local factor=math.min(1,math.sqrt(distance/ramp))
  local expected=(cfg.chairApproachStartSeconds+cfg.chairApproachStopSeconds)*factor+math.max(0,(distance-ramp)/cfg.finalStepSpeed)
  while elapsed<8 do
   if step.bedStride(actor,bridge,rot,'requiemstridechairleft25',nil,dt)then break end
   if not saved and bridge.stride.pace.elapsed>expected*.45 then
    local remaining=bridge.stride.remaining
    step.pauseBedStride(actor,bridge)
    assert(speed==0,'paused native clip must stop')
    step.bedStride(actor,bridge,rot,'requiemstridechairleft25',nil,0)
    assert(bridge.stride.remaining==remaining,'pause cannot consume approach distance')
    bridge.stride=copy(bridge.stride);saved=true
   end
   clock=math.min(span,quantize(base+clock+speed*dt)-base)
   elapsed=elapsed+dt
  end
  assert(saved,'exercise a current-version pace snapshot')
  local tolerance=5*dt+q*(distance>64 and 8 or 1)
  assert(math.abs(elapsed-expected)<tolerance,table.concat({fps,q,distance,elapsed,expected},' / '))
  assert(bridge.stride.pace.peak<=cfg.finalStepSpeed,'easing must not increase peak approach speed')
 end
end end
print('PASS30 chair pace cases: short/near/far, smooth ramps, native clock quantization, pause and current-state resume')

local timing=require('scripts.Requiem.balance_config').nightRest.bedsideStep
for _,group in ipairs({'requiemstridebed16','requiemstridefloor0'}) do
 for _,distance in ipairs({4,36,92}) do
  for _,fast in ipairs({false,true}) do
   local bridge={from=v(0,distance,0),target=v(0,0,0),height=1,width=1}
   local dt=1/60
   quantum=1/128;clock,speed,span,playing=0,0,1,false
   local velocities={}
   local simulated,previous=0,distance
   for _=1,240 do
    -- A hit can accelerate an already running departure.
    local multiplier=fast and simulated>=.15 and 2 or 1
    local done=step.bedStride(actor,bridge,rot,group,multiplier,dt,timing)
    if #velocities==0 then assert(speed==0 and bridge.stride.pace) end
    local remaining=bridge.stride.remaining
    velocities[#velocities+1]=(previous-remaining)/(dt*multiplier)
    previous=remaining
    if done then break end
    clock=math.min(span,quantize(base+clock+speed*dt)-base)
    simulated=simulated+dt*multiplier
   end
   local pace=bridge.stride.pace
   assert(math.abs(simulated-(pace.up+pace.cruise+pace.down))<.08,'accelerated clock missed the stop')
   assert(bridge.stride.remaining==0 and velocities[2]<pace.peak*.2)
   assert(velocities[#velocities]<pace.peak*.2 and math.max(unpack(velocities))>pace.peak*.85)
  end
 end
end
print('PASS: bed entry and floor departure ease through short and long steps, including acceleration after a hit')

-- Replay the bed's actual pre-placement clock. Physics owns the position,
-- and a corner on a longer route cannot acquire this pose through a wall.
local util=package.loaded['openmw.util']
util.clamp=function(x,lo,hi)return math.max(lo,math.min(hi,x))end
local entry=require('scripts.Requiem.balance_config').nightRest.bedsideEntry
for _,case in ipairs({{20,1,entry.minSpeed},{166,1,83},{166,1.25,66.4},{360,1,entry.maxSpeed}}) do
    local native,width,expected=unpack(case)
    package.loaded['openmw.types'].Actor.getWalkSpeed=function()return native end
    local bridge={from=v(0,50,0),target=v(0,0,0),height=1,width=width}
    playing=false
    step.bedStride(actor,bridge,rot,'requiemstridebed16',nil,1/60,entry)
    assert(math.abs(bridge.stride.pace.peak-expected)<1e-5,'fit entry pace to actor walk speed and scale')
end
print('PASS: fitted entry speed tracks native walk speed and skeleton scale within the gait limits')

local sit=require('scripts.Requiem.balance_config').nightRest.bedsideSit
local strideKeyTime=anim.getTextKeyTime
for _,case in ipairs({
    {'requiembedsouthsleep2lowpillow','requiemstridebed16',true,14.2},
    {'requiembednorthup10','requiemstridebed18',true,16.6},
    {'requiemhammocksouth','requiemstridebed16',false,12},
    {'requiemhighbednorth','requiemstridehigh16',false,12},
    {'requiembedsouth','requiemstridebed16',false,0}, -- unavailable incoming key range
}) do
    local sleepGroup,strideGroup,overlap,spanSeconds=unpack(case)
    anim.getTextKeyTime=function(a,key)
        if key==sleepGroup..': start' then return 21 end
        if key==sleepGroup..': stop' then return 21+spanSeconds end
        return strideKeyTime(a,key)
    end
    local bridge={from=v(0,31,0),target=v(0,0,0),height=1,width=1,strideGroup=strideGroup}
    quantum=1/1024;playing=false
    for frame=1,180 do
        local done,point=step.stepIntoBed(actor,bridge,rot,sleepGroup,1/60)
        local left=(span-clock)*64
        if done then
            if overlap then
                assert(left>0 and left<=sit.remainingDistance and math.abs(point*spanSeconds-sit.entrySeconds)<1e-7)
                assert(not step.stepIntoBed(actor,bridge,rot,sleepGroup,0),'a pause cannot start sitting')
            else assert(point==nil and clock==span,'finish the original stride without a matching entry') end
            break
        end
        assert(not overlap or left>sit.remainingDistance,'missed the incoming pose at the actual footfall')
        assert(frame<180)
        clock=math.min(span,quantize(base+clock+speed/60)-base)
    end
end
anim.getTextKeyTime=strideKeyTime
print('PASS: planted step overlaps only the supported ordinary-bed entry at its actual KF phase')
for _,case in ipairs({
    {'requiemchair35','requiemstridechairfront35',cfg.seatSplice.front},
    {'requiemcushion15','requiemstridechairfront15',cfg.seatSplice.cushion},
    {'requiemchairleft35','requiemstridechairleft35',cfg.seatSplice.side},
    {'requiemchairright35','requiemstridechairright35',cfg.seatSplice.side},
}) do
    local group,strideGroup,window=unpack(case)
    anim.getTextKeyTime=function(a,key)
        if key==group..': start' then return base end
        if key==group..': stop' then return base+10 end
        return strideKeyTime(a,key)
    end
    local bridge={from=v(0,32,0),target=v(0,0,0),height=1,width=1,strideGroup=strideGroup}
    quantum=1/1024;playing=false
    for frame=1,180 do
        local done,point=step.stepIntoSeat(actor,bridge,rot,group,1/60,window)
        if done then
            assert((span-clock)*64<=window.remainingDistance and math.abs(10*point-window.entrySeconds)<1e-7)
            assert(not step.stepIntoSeat(actor,bridge,rot,group,0,window),'paused stride cannot start a seat')
            break
        end
        assert(frame<180)
        clock=math.min(span,quantize(base+clock+speed/60)-base)
    end
    span,clock,playing=10,9.95,true
    assert(step.leavingRise(actor,group,window.riseSeconds)==(window.riseSeconds>=.05))
end
anim.getTextKeyTime=strideKeyTime
print('PASS: front, cushion and both side contacts use their own entry and rise windows')
local overlap=require('scripts.Requiem.balance_config').nightRest.bedsideRise.overlapSeconds
local floorAvailable=anim.hasGroup
span,clock,playing=12,9,true
anim.getTextKeyTime=function()return base+span end
assert(not step.leavingRise(actor,'requiembedsouthsleep2lowpillow'))
clock=span-overlap/2
assert(step.leavingRise(actor,'requiembedsouthsleep2lowpillow'))
assert(step.leavingRise(actor,'requiembednorthsleep2up25'))
assert(not step.leavingRise(actor,'requiemgroundnorthsleep2'))
anim.hasGroup=function(_,g)return g~='requiemstridefloor0' end
assert(not step.leavingRise(actor,'requiembednorthsleep2'))
anim.hasGroup=floorAvailable
playing=false
assert(not step.leavingRise(actor,'requiembednorthsleep2'))
anim.getTextKeyTime=strideKeyTime
print('PASS: only a playing ordinary rise with the matched floor step can leave early')
util.normalizeAngle=function(x)return (x+math.pi)%(2*math.pi)-math.pi end
rot.getYaw=function()return 0 end
actor.position,actor.rotation=v(0,0,0),rot
local aisle,target=v(0,8,0),v(0,16,0)
package.loaded['scripts.Requiem.bed_motion']={
    facing=function()return rot end, actorScales=function()return 1,1 end,
    anchor=function()return anchor end,
    standingKey=function(_,_,_,_,_,expected)assert(expected==anchor);return target end,
}
anim.hasAnimation=function()return true end
anim.cancel=function(_,group)assert(group=='requiembedlead');playing=false end
base,quantum,playing=0,1/1024,false
local path={index=1,points={v(32,5,0),aisle}}
step.leadBedWalk(actor,path,{},false,{},1/60)
assert(not path.lead and not playing)
path.index=2
actor.position=v(0,-10,0)
step.leadBedWalk(actor,path,{},false,{},1/60)
assert(not path.lead and not playing,'keep ordinary locomotion until the physical aisle admits the actor')
actor.position=v(0,0,0)
step.leadBedWalk(actor,path,{},false,{},1/60)
assert(path.lead and playing and speed==0)
actor.position=v(0,2,0)
step.leadBedWalk(actor,path,{},false,{},1/60)
assert(speed>0,'advance feet with actual physical travel')
clock=clock+speed/60
local transfer={}
step.takeBedLead(actor,path,transfer)
assert(not path.lead and transfer.lead and speed==0 and transfer.leadDrop==6)
step.endBedLead(actor,transfer,true)
assert(not playing and not transfer.lead)
print('PASS: final-waypoint gait acquisition, distance clock, pelvis carry and cancellation')
