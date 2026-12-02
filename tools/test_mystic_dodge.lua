-- Real ability controller and extracted Dodge state machine; engine geometry needs gameplay tests.
local balance=require('scripts.Requiem.balance_config')
local mode,physical,owned=false,false,true
local magicka,fatigue={current=100},{current=100}
local spells={add=function(t,r)t[r.id]=r end,remove=function(t,id)t[id]=nil end}
local player={controls={movement=0,sideMovement=1},type='player',sendEvent=function()error('No cast/event needed')end}
local moving,swimming,ground,canMove,heavy=true,false,true,true,false
local Actor={stats={dynamic={magicka=function()return magicka end,fatigue=function()return fatigue end}},
 canMove=function()return canMove end,isSwimming=function()return swimming end,isOnGround=function()return ground end,
 getStance=function()return 1 end,STANCE={Nothing=0,Spell=2},spells=function()return spells end}
local I={RequiemPerks={isActive=function(id)return id=='requiem.mysticism.mystic_dodge' and owned end,canDodge=function()return physical end}}
package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=print}
package.loaded['openmw.core']={isWorldPaused=function()return false end,l10n=function()return function(k)return k end end,
 magic={spells={records={requiem_mystic_dodge={id='requiem_mystic_dodge'}}}}}
package.loaded['openmw.input']={}
package.loaded['openmw.self']=player
package.loaded['openmw.types']={Actor=Actor,NPC={}}
package.loaded['openmw.ui']={showMessage=function()end}
package.loaded['openmw.interfaces']=I
local ability=dofile('scripts/Requiem/ability_system.lua')
I.RequiemAbilities=ability.interface
local spatial=dofile('scripts/Requiem/spatial_teleport_player.lua')
I.RequiemSpatialTeleport=spatial.interface
ability.engineHandlers.onUpdate(0)
assert(spells.requiem_mystic_dodge)
assert(I.RequiemAbilities.activateById('mystic_dodge'))
assert(magicka.current==100 and fatigue.current==100)
local saved=ability.engineHandlers.onSave();ability.engineHandlers.onLoad(saved)
assert(I.RequiemAbilities.isToggleActive('mystic_dodge'))
local src=assert(io.open('scripts/Requiem/movement.lua')):read('*a')
local section=assert(src:match('(local function resolveDodgeMode.-)\nlocal function isPlayerSprintRequested'))
local env=setmetatable({I=I,self=player,Player='player',Actor=Actor,core=package.loaded['openmw.core'],
 dodgeCfg=balance.movement.dodge,number=function(v,f)return tonumber(v) or f end,
 mysticSequence=0,dodgeActive=false,dodgeTimer=0,dodgeInvulnerabilityTimer=0,dodgeCooldownTimer=0,mysticDodgeCooldownTimer=0,
 isMoving=function()return moving end,isWearingRestrictedEvasionArmor=function()return heavy end,
 dodgeUnlocked=function()return physical end,currentDodgeInputSource=function()return 'DEDICATED' end,
 requiemDebugEnabled=function()return false end}, {__index=_G})
env.Player={isCharGenFinished=function()return true end};player.type=env.Player
local paperReady=true
env.chargenProgress={isGameplayReady=function()return paperReady end}
local chunk=assert(loadstring(section..'\nreturn updateDodgeState,resolveDodgeMode,canStartDodge,stopPhysicalDodge'));setfenv(chunk,env);local update;update,env.resolveDodgeMode,env.canStartDodge,env.stopPhysicalDodge=chunk()
paperReady=false;assert(not env.canStartDodge(env.resolveDodgeMode()))
paperReady=true;assert(env.canStartDodge(env.resolveDodgeMode()),'paper-stage Dodge stayed blocked')
player.position=setmetatable({}, {__sub=function()return {length=function()return 0 end}end})
player.cell={id='room'};player.object=player
local submitted,resolveAllowed,lastDistance
package.loaded['scripts.Requiem.mystic_dodge_destination']=function(_,_,_,distance)
 lastDistance=distance
 if resolveAllowed==false then return nil,'unreachable' end
 return player.position,'safe'
end
env.balance=balance;env.cfg=balance.movement
package.loaded['openmw.util']={vector3=function(x,y,z)return {x=x,y=y,z=z} end}
package.loaded['openmw.animation']={hasAnimation=function()return false end}
package.loaded['scripts.Requiem.bed_motion']={actorScales=function()return 1,1 end}
player.rotation={getYaw=function()return 0 end}
env.nativeKnockout={isActive=function()return false end}
do
 local dodge=require('scripts.Requiem.standing_dodge')
 local yaw=math.pi/2
 local actor={cell=player.cell,position=player.position,rotation={getYaw=function()return yaw end},
   controls={movement=1,sideMovement=-1}}
 local step=dodge.start(actor,balance.movement.dodge)
 assert(step.name=='forward' and step.duration==1)
 local diagonal=math.sqrt(.5)
 assert(math.abs(step.direction.x-diagonal)<1e-8 and math.abs(step.direction.y-diagonal)<1e-8)
 yaw=0
 actor.controls.movement,actor.controls.sideMovement=0,0
 local f,x=dodge.axes(actor,step)
 assert(math.abs(f-diagonal)<1e-8 and math.abs(x-diagonal)<1e-8,'turning or releasing input redirected the step')
end
local frameText=assert(src:match('(local function mysticDodgeFrame.-)\nreturn {'))
local frameChunk=assert(loadstring(frameText..'\nreturn mysticDodgeFrame,mysticDodgeResult'));setfenv(frameChunk,env)
local frame,result=frameChunk()
env.concentrationMovement=function()return nil end
env.ritualMovementLocked=function()return false end
env.calculateMovementTarget=function()return 1,0,1,1,100 end
env.getSourceSpeed=function()return 50 end
env.core.sendGlobalEvent=function(_,data)submitted=data end
local rawUpdate=update
update=function(dt)
 spatial.engineHandlers.onUpdate(dt);rawUpdate(dt);frame()
 if submitted then local data=submitted;submitted=nil;result({token=data.token,success=true}) end
end
heavy=true;update(0)
assert(not env.dodgeActive and magicka.current==75 and fatigue.current==100 and I.RequiemSpatialTeleport.getRemaining()==3)
assert(lastDistance==100*balance.movement.playerRunSpeedMultiplier*1.85*.18*1.3)
I.RequiemAbilities.activateById('mystic_dodge');I.RequiemAbilities.activateById('mystic_dodge')
update(.2);assert(not env.dodgeActive and magicka.current==75 and I.RequiemSpatialTeleport.getRemaining()>2)
-- No physical perk, mode OFF does nothing.
I.RequiemAbilities.activateById('mystic_dodge');update(2)
assert(not env.dodgeActive and fatigue.current==100)
physical=true;update(0);assert(not env.dodgeActive) -- heavy blocks only physical
heavy=false;update(0);assert(env.dodgeActive and fatigue.current==85 and env.dodgeCooldownTimer==29/30 and env.dodgeStep.name=='right')
I.RequiemAbilities.activateById('mystic_dodge');I.RequiemAbilities.activateById('mystic_dodge')
update(.2);assert(env.dodgeActive and env.dodgeInvulnerabilityTimer==0 and fatigue.current==85)
local remaining=env.dodgeTimer
local edge=env.currentDodgeInputSource
env.currentDodgeInputSource=function() return nil end
update(remaining+.001);assert(not env.dodgeActive and not env.dodgeStep and fatigue.current==85)
env.currentDodgeInputSource=edge
-- Both perks, no fallback when Magicka fails; movement locks shared.
I.RequiemAbilities.activateById('mystic_dodge');magicka.current=24;update(2)
assert(not env.dodgeActive and fatigue.current==85 and magicka.current==24)
magicka.current=100
swimming=true;update(0);assert(not env.dodgeActive)
swimming=false;ground=false;update(0);assert(not env.dodgeActive)
ground=true;canMove=false;update(0);assert(not env.dodgeActive)
canMove=true;heavy=true;update(0);assert(not env.dodgeActive and magicka.current==75 and fatigue.current==85)
assert(env.dodgeTimer==0 and env.dodgeInvulnerabilityTimer==.16)
-- Replenishing Magicka does not clear cooldown.
magicka.current=100;update(.2);assert(not env.dodgeActive and magicka.current==100)
-- Unsafe destination costs nothing; global rejection refunds; duplicate replies inert.
resolveAllowed=false;update(3);assert(magicka.current==100 and not env.mysticWaiting)
resolveAllowed=true;rawUpdate(0);frame();assert(magicka.current==75 and submitted)
local token=submitted.token;submitted=nil;result({token=token,success=false});result({token=token,success=false})
assert(magicka.current==100 and I.RequiemSpatialTeleport.getRemaining()==0)
owned=false;ability.engineHandlers.onUpdate(0)
assert(not spells.requiem_mystic_dodge and not I.RequiemAbilities.isToggleActive('mystic_dodge'))
assert(not I.RequiemAbilities.activateById('mystic_dodge'))
print('PASS: free persistent toggle/selector ownership; heavy/no-Evasion/both-perks routing; fixed payment/no fallback; independent cooldowns survive toggles; swim/air/locks; teleport dispatch/no burst/shared iframe')
-- Actual movement save/load retains both cooldowns and clears transient burst/i-frame.
env.EPSILON=.0001;env.MOVEMENT_STATE_VERSION=8
env.isNpcActor=function()return false end
env.clearMovementControlOwnership=function()end;env.resetNpcAdapterCache=function()end
env.migrateLegacyMovementState=function()error('No migration expected')end
env.dodgeCooldownTimer=1.3
local saveChunk=assert(loadstring(assert(src:match('(local function onSave.-)\nlocal function migrateLegacyMovementState'))..'\nreturn onSave'))
setfenv(saveChunk,env);local movementSave=saveChunk()()
local loadChunk=assert(loadstring(assert(src:match('(local function onLoad.-)\nreturn {'))..'\nreturn onLoad'))
setfenv(loadChunk,env);local restore=loadChunk();restore(movementSave)
assert(env.dodgeCooldownTimer==1.3)
assert(not env.dodgeActive and env.dodgeInvulnerabilityTimer==0)
movementSave.dodgeCooldownRemaining=-1;restore(movementSave);assert(env.dodgeCooldownTimer==0)
print('PASS: movement save/load retains physical timer and ends transient iframe; shared teleport timer owned separately')

-- The frame handler sees OpenMW's latest axes before the Dodge writes its own.
local dodge=require('scripts.Requiem.standing_dodge')
local controls=player.controls
local function frameInput(forward,side,run,sneak)
 controls.movement,controls.sideMovement,controls.run,controls.sneak=forward,side,run,sneak
 dodge.inputFrame(player,env.dodgeStep,balance.movement.movementInputThreshold)
end
local function beginPhysical(forward,side)
 controls.movement,controls.sideMovement,controls.run,controls.sneak=forward,side,true,false
 heavy,ground,canMove,swimming=false,true,true,false
 fatigue.current=100
 env.dodgeCooldownTimer,env.runMomentum=0,nil
 env.currentDodgeInputSource=edge
 rawUpdate(0)
 assert(env.dodgeActive and fatigue.current==85)
 return env.dodgeStep
end
for _,axes in ipairs({{1,0},{-1,0},{0,-1},{0,1}}) do
 local step=beginPhysical(unpack(axes))
 frameInput(axes[1],axes[2],true)
 rawUpdate(step.runResumeTime-.01)
 assert(env.dodgeActive,'Run interrupted the airborne clip')
 frameInput(.25,-.75,true)
 rawUpdate(.011)
 assert(not env.dodgeActive and env.runMomentum.run==1 and env.runMomentum.sprint==0)
 assert(controls.movement==.25 and controls.sideMovement==-.75,'resumed the old heading')
 assert(env.dodgeCooldownTimer>0 and env.dodgeInvulnerabilityTimer==0 and fatigue.current==85)
end
local step=beginPhysical(-1,0)
frameInput(-1,0,true)
rawUpdate(step.runResumeTime-.02)
for _,axes in ipairs({{0,0,true},{.001,0,true},{-1,0,false},{-1,0,true,true}}) do
 frameInput(unpack(axes))
 rawUpdate(.03)
 assert(env.dodgeActive and not env.runMomentum,'released input, Walk or Sneak started a run')
end
frameInput(0,1,true)
rawUpdate(.01)
assert(not env.dodgeActive and controls.sideMovement==1 and env.runMomentum.run==1)
step=beginPhysical(1,0)
frameInput(1,0,true)
ground=false
rawUpdate(step.runResumeTime)
assert(not env.dodgeActive and not env.runMomentum,'lost ground started a run')
print('PASS: held Run resumes at each landing on current axes; release, late input, original cooldown and interruption')
