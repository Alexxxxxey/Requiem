-- Exercise the actual final ActorControls consumer; native collision is untested.
local report = print
local balance = require('scripts.Requiem.balance_config')
local state = {locked=true,kind='MOVING',phase='MOVING_STRIKE_TO_RECOVERY',
    fixedMovement=.7,fixedSideMovement=.3,runBurstActive=true}
local actor = {controls={}}
package.loaded['openmw.self'] = actor
package.loaded['openmw.interfaces'] = {RequiemAttackTempo={getPowerMovementLockState=function()return state end}}
package.loaded['scripts.Requiem.debug_log'] = {print=function()end,enabled=function()return false end}
local controller = dofile('scripts/Requiem/power_attack_walk_player.lua')
local function step() controller.engineHandlers.onFrame(.016);return actor.controls end
local c=step();assert(c.movement==1 and c.sideMovement==0 and c.run==true and c.yawChange==0)
state.forwardLungeSpeed=180;c=step();assert(c.movement==1 and c.sideMovement==0 and not c.run)
state.forwardLungeSpeed=0;c=step();assert(c.movement==0 and not c.run)
state.forwardLungeSpeed=nil
-- Burst expiry restores the existing committed walk, without extending it.
state.runBurstActive=false;c=step();assert(c.movement==.7 and c.sideMovement==.3 and c.run==false)
-- Native Recovery boundary wins even if a burst timer has time left.
state.runBurstActive=true;state.phase='RECOVERY_STAND';c=step()
assert(c.movement==0 and c.sideMovement==0 and c.run==false)
state.phase='FINAL_STOP';c=step();assert(c.movement==0 and c.run==false)
state.runBurstActive=false;state.kind='STANDING';state.phase='STRIKE_RECOVERY'
c=step();assert(c.movement==0 and c.sideMovement==0 and c.run==false)
state.kind='CHARGE';state.chargeActive=true;c=step()
assert(c.movement==.7 and c.sideMovement==.3 and c.run==true)
state.locked=false;actor.controls={movement=-1,sideMovement=1,run=true,yawChange=.5};c=step()
assert(c.movement==-1 and c.sideMovement==1 and c.run and c.yawChange==.5)
assert(balance.combat.powerAttackMovement.runningPowerBurst.durationSeconds==.18)
assert(balance.combat.powerAttackMovement.runningPowerBurst.speedMultiplier==1.85)
report('running Power burst controls: OK')
local function read(path)local f=assert(io.open(path));local t=f:read('*a');f:close();return t end
-- Execute the actual release gate with mocked native state for negative cases.
local source=read('scripts/Requiem/attack_tempo.lua')
local gate=assert(source:match('(                        local burst = moveCfg.runningPowerBurst.-)\n                        if moveCfg.debugLogging'))
local function duration(run,sprint,swim,ground,canMove,enabled,strike,forward,side)
 local env=setmetatable({moveCfg={runningPowerBurst={enabled=enabled,durationSeconds=.18}},
  powerFixedMovement=forward or 1,powerFixedSideMovement=side or 0,
  attackStartedRunning=run,sprintRequested=function()return sprint end,
  Actor={isSwimming=function()return swim end,isOnGround=function()return ground end,
   canMove=function()return canMove end},self={},strike=strike or .3,powerMovingStepRemaining=0,
  number=function(x,d)return tonumber(x)or d end},{__index=_G})
 local fn=assert(loadstring(gate));setfenv(fn,env);fn();return env.powerMovingStepRemaining
end
assert(duration(true,false,false,true,true,true)==.18)
assert(duration(true,false,false,true,true,true,.1)==.1)
assert(duration(false,false,false,true,true,true)==0)
assert(duration(true,true,false,true,true,true)==0)
assert(duration(true,false,true,true,true,true)==0)
assert(duration(true,false,false,false,true,true)==0)
assert(duration(true,false,false,true,false,true)==0)
assert(duration(true,false,false,true,true,false)==0)
-- Actual shared speed-adapter branch: 1.85 times ordinary run, not Sprint.
local movement=read('scripts/Requiem/movement.lua')
local boost=assert(movement:match('(    if powerBurst then\n        local burst =.-)\n\n'))
local env=setmetatable({powerBurst=true,balance=balance,controls={},baseTargetWalk=100,
 desiredPlayerRun=2.4,engineRunMultiplier=1.6,desiredEngineWalk=100,
 number=function(x,d)return tonumber(x)or d end},{__index=_G})
local fn=assert(loadstring(boost));setfenv(fn,env);fn()
assert(math.abs(env.desiredEngineWalk-277.5)<1e-8 and env.controls.run)
report('running Power burst release eligibility and shared speed adapter: OK')

-- Only straight-forward commitment qualifies, including direction changes
-- between windup start and Power release.
assert(duration(true,false,false,true,true,true,.3,0,1)==0)
assert(duration(true,false,false,true,true,true,.3,0,-1)==0)
assert(duration(true,false,false,true,true,true,.3,-1,0)==0)
assert(duration(true,false,false,true,true,true,.3,.7,.7)==0)
local capture=assert(source:match('(            attackStartedRunning =.-)\n            activeAttack = true'))
local function starts(forward,side)
 local env=setmetatable({self={controls={run=true,movement=forward,sideMovement=side}},
  moveCfg={},sprintRequested=function()return false end,
  number=function(x,d)return tonumber(x)or d end},{__index=_G})
 local fn=assert(loadstring(capture));setfenv(fn,env);fn();return env.attackStartedRunning
end
assert(starts(1,0))
assert(not starts(0,1) and not starts(0,-1) and not starts(-1,0))
assert(not starts(.7,.7) and not starts(.7,-.7))
report('forward-only burst: start and release direction gates OK')
