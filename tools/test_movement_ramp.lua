local balance = require('scripts.Requiem.balance_config')
local ramp = require('scripts.Requiem.movement_ramp')
local cfg = balance.movement.motionRamp
local run = balance.movement.ordinaryRun.playerSpeedMultiplier
local sprint = balance.movement.playerRunSpeedMultiplier*balance.movement.sprintSpeedMultiplier
local function near(a,b)assert(math.abs(a-b)<1e-8,tostring(a)..' ~= '..tostring(b))end
local function input(sprinting)
 return {eligible=true,grounded=true,sprinting=sprinting,allowSprintTail=true,
  runRatio=run,sprintRatio=sprint,targetRatio=sprinting and sprint or run}
end
local state,value=ramp.step(nil,input(false),0,cfg);near(value,1)
state,value=ramp.step(state,input(false),cfg.runSeconds/2,cfg);near(value,1+(run-1)/2)
state,value=ramp.step(state,input(false),cfg.runSeconds/2,cfg);near(value,run)
state,value=ramp.step(state,input(true),cfg.sprintSeconds/2,cfg);near(value,(run+sprint)/2)
state,value=ramp.step(state,input(true),cfg.sprintSeconds/2,cfg);near(value,sprint)
state,value=ramp.step(state,input(false),cfg.sprintBrakeSeconds/2,cfg);near(value,(run+sprint)/2)
state,value=ramp.step(state,input(false),cfg.sprintBrakeSeconds/2,cfg);near(value,run)
-- Every timing boundary must be independent of the size of a frame, including
-- a single update crossing from Run acceleration into Sprint acceleration.
for _,fps in ipairs({30,60,144})do
 local s,v
 for _=1,math.floor((cfg.runSeconds+cfg.sprintSeconds)*fps)do
  s,v=ramp.step(s,input(true),1/fps,cfg)
 end
 local remainder=cfg.runSeconds+cfg.sprintSeconds-math.floor((cfg.runSeconds+cfg.sprintSeconds)*fps)/fps
 s,v=ramp.step(s,input(true),remainder,cfg);near(v,sprint)
end
local one,oneValue=ramp.step(nil,input(true),.45,cfg)
local split
for _=1,45 do split,value=ramp.step(split,input(true),.01,cfg)end
near(oneValue,value)
-- Air does not charge up the ramp. Permission loss cannot retain a Sprint
-- tail; removing eligibility/turning the trial off restores the exact target.
local airborne=input(true);airborne.grounded=false
local before=one.run;one,value=ramp.step(one,airborne,5,cfg);near(one.run,before)
near(oneValue,value)
local denied=input(false);denied.allowSprintTail=false
one,value=ramp.step(one,denied,0,cfg);near(value,run)
local bypass=input(false);bypass.eligible=false;bypass.targetRatio=4.44
one,value=ramp.step(one,bypass,.1,cfg);assert(one==nil);near(value,4.44)
one,value=ramp.step(nil,input(true),.1,{enabled=false});assert(one==nil);near(value,sprint)
print('PASS movement ramp: immediate Walk, .30s Run, additional .60s Sprint, .12s voluntary release, FPS/boundary invariance, air freeze, forced permission loss, bypass/disable')
