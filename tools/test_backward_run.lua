-- Real movement owner with mocked engine boundaries. Native locomotion remains
-- an in-game check; do not replace this with a copied directional formula.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local suite=assert(loadstring(read('tools/test_mobility_magic.lua')..'\n'..[=[
local ty=package.loaded['openmw.types']
local core=package.loaded['openmw.core']
local stance, rightHand='sheathed',nil
ty.Actor.STANCE={Nothing='sheathed',Weapon='weapon',Spell='spell'}
ty.Actor.EQUIPMENT_SLOT.CarriedRight=16
ty.Actor.getStance=function()return stance end
ty.Actor.getEquipment=function(_,slot)if slot==ty.Actor.EQUIPMENT_SLOT.CarriedRight then return rightHand end end
ty.Weapon={objectIsInstance=function(item)return item.type=='weapon' end}
local mult=b.movement.backwardRunSpeedMultiplier
assert(mult>0 and mult<1)
local gmst={fMinWalkSpeed=0,fMaxWalkSpeed=200,fBaseRunMultiplier=1.6}
core.getGMST=function(id)return gmst[id]end
package.loaded['scripts.Requiem.armor_weight'].getEquippedTotals=function()
 return {rawWeight=0,effectiveWeight=0,reduction=0}
end
target.type='npc';target.controls={movement=1,sideMovement=0,run=true}
speed.base=100;speed.damage=5;speed.modifier=0;spells[target]={};swimming=false
local owner=dofile('scripts/Requiem/movement.lua')
owner.engineHandlers.onLoad();owner.engineHandlers.onActive();owner.engineHandlers.onUpdate(1)
local normal=speed.modified
target.controls.movement=-1;owner.engineHandlers.onUpdate(.25)
near(speed.modified,normal*mult)
assert(target.controls.run and target.controls.movement==-1 and target.controls.sideMovement==0,
 'backward Run must not force Walk or rewrite AI axes')
assert(owner.interface.getBreakdown().npcSpeedAdapterReason=='RUN_DIRECTION_CHANGED')
local revision=owner.interface.getBreakdown().npcSpeedAdapterRevision
for _=1,12 do owner.engineHandlers.onUpdate(.25);near(speed.modified,normal*mult)end
assert(owner.interface.getBreakdown().npcSpeedAdapterRevision==revision,'unchanged direction rewrote NPC adapter')
-- Current save/load preserves only the owned delta; no accumulated slowdown.
local saved=owner.engineHandlers.onSave()
owner=dofile('scripts/Requiem/movement.lua');owner.engineHandlers.onLoad(saved)
owner.engineHandlers.onActive();owner.engineHandlers.onUpdate(.25);near(speed.modified,normal*mult)
-- Every transition is noticed on the coarse tick, before the .75s source poll.
target.controls.movement=1;owner.engineHandlers.onUpdate(.25);near(speed.modified,normal)
target.controls.movement=-1;owner.engineHandlers.onUpdate(.25);near(speed.modified,normal*mult)
target.controls.run=false;owner.engineHandlers.onUpdate(.25);near(speed.modified,normal)
target.controls.run=true;target.controls.sneak=true;owner.engineHandlers.onUpdate(.25);near(speed.modified,normal)
target.controls.sneak=false;swimming=true;owner.engineHandlers.onUpdate(.25);near(speed.modified,normal)
swimming=false;owner.engineHandlers.onUpdate(.25);near(speed.modified,normal*mult)
-- Drawing a weapon during a strafe leaves the ordinary NPC speed in place.
target.controls.movement=0;target.controls.sideMovement=-1
rightHand={type='weapon'};owner.engineHandlers.onUpdate(.25);near(speed.modified,normal)
stance='weapon';owner.engineHandlers.onUpdate(.25);near(speed.modified,normal)
local armedRevision=owner.interface.getBreakdown().npcSpeedAdapterRevision
owner.engineHandlers.onUpdate(.25);assert(owner.interface.getBreakdown().npcSpeedAdapterRevision==armedRevision)
target.controls.movement=-1;target.controls.sideMovement=0
owner.engineHandlers.onUpdate(.25);near(speed.modified,normal*mult)
target.controls.movement=0;target.controls.sideMovement=1
owner.engineHandlers.onUpdate(.25);near(speed.modified,normal)
stance='sheathed';owner.engineHandlers.onUpdate(.25);near(speed.modified,normal)
rightHand=nil;target.controls.movement=-1;target.controls.sideMovement=0
owner.engineHandlers.onInactive();near(speed.damage,5);near(speed.modifier,0)
-- Preserve the existing native minimum Speed/Walk floor, including on NPCs.
gmst.fMinWalkSpeed=100
owner=dofile('scripts/Requiem/movement.lua');owner.engineHandlers.onActive();owner.engineHandlers.onUpdate(1)
near(speed.modified,0);assert(target.controls.run)
stance='weapon';rightHand={type='weapon'}
target.controls.movement=0;target.controls.sideMovement=-1
owner.engineHandlers.onUpdate(.25);local equippedSide=speed.modified
stance='sheathed';owner.engineHandlers.onUpdate(.25);near(speed.modified,equippedSide)
stance='sheathed';rightHand=nil;target.controls.movement=-1;target.controls.sideMovement=0
owner.engineHandlers.onInactive();near(speed.damage,5)
-- Direction is not a new creature rule.
target.type=ty.Creature;gmst.fMinWalkSpeedCreature=0;gmst.fMaxWalkSpeedCreature=200
owner=dofile('scripts/Requiem/movement.lua');owner.engineHandlers.onActive();owner.engineHandlers.onUpdate(1)
near(speed.modified,95);assert(target.controls.run and target.controls.movement==-1)
owner.engineHandlers.onInactive()

-- Execute the actual Player adapter and native Walk/Run inversion. Its engine
-- boundary records the desired Speed; controls remain raw in every case.
gmst.fMinWalkSpeed=100;gmst.fMinFlySpeed=100;gmst.fMaxFlySpeed=500;gmst.fEncumberedMoveEffect=0
local source=read('scripts/Requiem/movement.lua')
local chunk=assert(source:match('(local function sprintDirectionAllowed.-)\nlocal function isPlayerSprintRequested'))
 ..'\n'..assert(source:match('(local function runDirectionMultiplier.-)\nlocal function npcRunDirectionMultiplier'))
 ..'\n'..assert(source:match('(local function desiredModifiedSpeedForWalk.-)\nlocal function npcMagicInputsChanged'))
 ..'\n'..assert(source:match('(local function applyMovementSpeed.-)\nlocal function snapshotTrainingPosition'))
local controls={movement=1,sideMovement=0,run=true}
local assigned,flight,nativeLevitate
local grounded=true
local env=setmetatable({self={type=ty.Player,controls=controls},types=ty,Player=ty.Player,I={},
 cfg=b.movement,dodgeCfg=b.movement.dodge,core=core,number=number,clamp=clamp,EPSILON=.0001,
 Actor={STANCE=ty.Actor.STANCE,EQUIPMENT_SLOT=ty.Actor.EQUIPMENT_SLOT,getStance=ty.Actor.getStance,
  getEquipment=ty.Actor.getEquipment,canMove=function()return true end,isOnGround=function()return grounded end,
  activeEffects=function()return {getEffect=function()return {magnitude=(flight or nativeLevitate) and 1 or 0}end}end,
  getCapacity=function()return 500 end,getEncumbrance=function()return 0 end},
 isNpcActor=function()return false end,calculateMovementTarget=function()return 1,0,1,1,130,130 end,
 recoverPlayerMovementInput=function()return controls.movement,controls.sideMovement,'RAW'end,
 concentrationMovement=function()return flight end,
 setPlayerSpeedAdapter=function(_,value)assigned=math.max(0,value);return 0,0 end,
 clearPlayerSpeedAdapter=function()assigned=nil end,clearMovementControlOwnership=function()end}, {__index=_G})
local loader=assert(loadstring(chunk..'\nreturn applyMovementSpeed'));setfenv(loader,env);local apply=loader()
local function run(forward,side,running,sprinting,dodging,swim,sneak)
 controls.movement=forward;controls.sideMovement=side;controls.run=running;controls.sneak=sneak
 -- This suite checks the settled mode/direction target; timing has its own suite.
 apply(30,0,sprinting,dodging,swim,1)
 assert(controls.movement==forward and controls.sideMovement==side,'player direction was rewritten')
 if running then assert(controls.run,'backward Run forced Walk')end
 return (100+assigned)*(controls.run and not swim and 1.6 or 1)
end
local referenceRun=130*b.movement.playerRunSpeedMultiplier
local normalRun=130*b.movement.ordinaryRun.playerSpeedMultiplier
near(run(1,0,true),normalRun);near(run(0,1,true),normalRun)
near(run(-1,0,true),normalRun*mult)
near(run(-.5,0,true),normalRun*mult) -- analog magnitude cannot escape the rule
near(run(-1,1,true),normalRun*(1-(1-mult)/math.sqrt(2)))
near(run(-1,0,false),130)
local sneakRun=referenceRun*b.movement.sneakRunSpeedScale
for _,axes in ipairs({{1,0},{0,-1},{0,1},{1,-1}}) do
 near(run(axes[1],axes[2],true,false,false,false,true),sneakRun)
end
near(run(-1,0,true,false,false,false,true),sneakRun*mult)
for _,side in ipairs({-1,1}) do
 near(run(-1,side,true,false,false,false,true),sneakRun*(1-(1-mult)/math.sqrt(2)))
end
near(run(-1,0,false,false,false,false,true),130)
near(run(-1,0,true,false,false,true,true),130)
rightHand={type='weapon'};stance='weapon'
for _,side in ipairs({-1,1}) do
 near(run(0,side,true),normalRun)
 near(run(0,side*.5,true),normalRun)
 near(run(.015,side,true),normalRun)
 near(run(1,side,true),normalRun)
 near(run(-1,side,true),normalRun*(1-(1-mult)/math.sqrt(2)))
 near(run(0,side,true,false,false,false,true),sneakRun)
 near(run(0,side,false),130)
 near(run(0,side,true,false,true),referenceRun*b.movement.dodge.speedMultiplier)
 near(run(0,side,true,false,false,true),130)
end
nativeLevitate=true;near(run(0,1,true),referenceRun);nativeLevitate=false
stance='spell';near(run(0,1,true),normalRun)
stance='sheathed';near(run(0,1,true),normalRun)
stance='weapon';rightHand=nil;near(run(0,1,true),normalRun)
rightHand={type='lockpick'};near(run(0,-1,true),normalRun)
stance='sheathed';rightHand=nil
grounded=false;near(run(-1,0,true,false,false,false,true),referenceRun);grounded=true
nativeLevitate=true;near(run(-1,0,true,false,false,false,true),referenceRun);nativeLevitate=false
near(run(-1,0,true,true),normalRun*mult)
near(run(-1,1,true,true),normalRun*(1-(1-mult)/math.sqrt(2)))
near(run(-1,-1,true,true),normalRun*(1-(1-mult)/math.sqrt(2)))
near(run(-1,0,true,false,true),referenceRun*b.movement.dodge.speedMultiplier)
near(run(-1,0,true,false,false,true),130)
-- Committed lunge speed comes from the current strike clock, including when
-- entering from Run. Reaching the travel limit releases the Speed adapter.
local lunge={locked=true,forwardLungeSpeed=28/.18}
env.I.RequiemAttackTempo={getPowerMovementLockState=function()return lunge end}
controls.movement,controls.sideMovement,controls.run=1,.25,true
apply(30,0,false,false,false,.016)
near(100+assigned,28/.18)
assert(controls.movement==1 and controls.sideMovement==0 and not controls.run)
lunge.forwardLungeSpeed=0
apply(30,0,false,false,false,.016)
assert(controls.movement==0 and assigned==nil)
env.I.RequiemAttackTempo=nil
-- Native flight owns the final target independently of Run and its direction.
flight={mode='levitation',multiplier=.6};run(-1,0,true)
near(100+(assigned+1)*4,referenceRun*.6)
flight=nil
nativeLevitate=true;near(run(-1,0,true),referenceRun);nativeLevitate=false
-- Central balance tuning is live; the player adapter does not duplicate .70.
local original=b.movement.backwardRunSpeedMultiplier;b.movement.backwardRunSpeedMultiplier=.8
near(run(-1,0,true),normalRun*.8);b.movement.backwardRunSpeedMultiplier=original
-- Execute the actual bindable-action/fallback request policy for all rear
-- directions, including small negative analog components.
local held={custom=true,run=false,fallback=true}
env.input={};env.chargenProgress={isGameplayReady=function()return true end}
env.isMoving=function()return math.abs(controls.movement)+math.abs(controls.sideMovement)>0 end
env.Actor.stats={dynamic={fatigue=function()return {current=100}end}}
env.common={sprintRunFallbackSettingKey='fallback'}
env.sprintSettings={get=function()return held.fallback end}
env.I.RequiemSprintInput={isCustomPressed=function()return held.custom end,isRunPressed=function()return held.run end}
local requestChunk=assert(source:match('(local function sprintDirectionAllowed.-)\nlocal function intoxicationMovementMultipliers'))
loader=assert(loadstring(requestChunk..'\nreturn isPlayerSprintRequested,sprintDirectionAllowed'));setfenv(loader,env)
local request,allowedDirection=loader();env.isPlayerSprintRequested=request;env.sprintDirectionAllowed=allowedDirection
for _,binding in ipairs({'custom','run'})do
 held.custom=binding=='custom';held.run=binding=='run'
 for _,axis in ipairs({{-1,0},{-1,-1},{-1,1},{-.001,1},{1,-1},{1,1},{0,1},{0,-1},{1,.051},{.04,0}})do
  controls.movement,controls.sideMovement=axis[1],axis[2]
  local allowed,reason=request();assert(not allowed and reason=='DIRECTION',binding)
 end
 for _,axis in ipairs({{1,0},{.6,.02},{.6,-.05}})do
  controls.movement,controls.sideMovement=axis[1],axis[2];assert(request(),binding)
  controls.run=false
  local allowed,reason=request()
  assert(not allowed and reason=='WALK' and controls.run==false,'walking promoted to Sprint: '..binding)
  controls.run=true
  assert(request(),'Run did not allow Sprint after Walk rejection: '..binding)
 end
end
-- A direction reversal must discard the forward Sprint braking tail even
-- when the key is released on that same frame (source NONE).
env.sprintInputSource='NONE';env.runMomentum=nil
controls.movement=1;controls.sideMovement=0;controls.run=true
apply(30,0,true,false,false,1);assert(env.runMomentum.sprint==1)
controls.movement=-1;controls.sideMovement=1
apply(30,0,false,false,false,.001)
near(env.runMomentum.sprint,0)
near((100+assigned)*1.6,normalRun*(1-(1-mult)/math.sqrt(2)))
-- Actual final owner permission reaches both speed and Fatigue/training;
-- a Power Charge override cannot re-enable a backward Sprint afterward.
local charged=false
env.actorRelevant=function()return true end;env.ritualMovementLocked=function()return false end
env.readSourceSpeed=function()return {sourceSpeed=30}end
env.getEquippedArmorWeights=function()return 0,0 end
env.getAthletics=function()return 0 end;env.Actor.isSwimming=function()return false end
env.updateDodgeState=function()end;env.powerAttackMovementLocked=function()return false end
env.chargePowerAttackActive=function()return charged end
env.applyMovementSpeed=apply;env.armorSpeedPenaltyPercent=function()return 0 end
env.athleticsFatigueMultiplier=function()return 1 end
local paid,trained
env.drainMovementFatigue=function(_,_,_,sprinting)paid=sprinting;return 0 end
env.updateMovementSkillTraining=function(_,sprinting)trained=sprinting end
for _,name in ipairs({'logMobilityEffects','logPlayerState','logNpcState'})do env[name]=function()end end
loader=assert(loadstring(assert(source:match('(local function updateMovement%(%s*dt%).-)\nlocal function updateSprintPose'))..'\nreturn updateMovement'))
setfenv(loader,env);local update=loader();held.custom=true;held.run=false
for _,override in ipairs({false,true})do
 charged=override
 for _,axis in ipairs({{-1,0},{-1,-1},{-1,1},{1,-1},{1,1},{0,-1},{0,1}})do
  controls.movement,controls.sideMovement=1,0;update(1)
  assert(env.sprintActive and paid and trained)
  controls.movement,controls.sideMovement=axis[1],axis[2];update(.016)
  assert(not env.sprintActive and env.sprintInputSource=='DIRECTION' and not paid and not trained)
  assert(not env.runMomentum or env.runMomentum.sprint==0,'direction retained Sprint acceleration')
 end
end
charged=false;controls.movement=1;controls.sideMovement=0;update(.2)
assert(env.sprintActive and paid and trained,'straight forward Sprint did not resume')
-- A last payable Sprint tick can reach zero before the animation owners run.
-- Model a queued stat write, native regeneration pulses and both input binds.
local fatigue = {current=1}
env.Actor.stats.dynamic.fatigue = function() return fatigue end
for _,binding in ipairs({'custom','run'}) do
 held.custom,held.run = binding=='custom',binding=='run'
 env.sprintExhausted=false
 env.drainMovementFatigue=function(_,_,_,sprinting) paid=sprinting;return 0,0 end
 fatigue.current=1
 update(.05)
 assert(paid and not env.sprintActive and env.sprintInputSource=='EXHAUSTED')
 assert(env.runMomentum.sprint==0,'spent tick retained Sprint braking momentum')
 env.drainMovementFatigue=function(_,_,_,sprinting) paid=sprinting;return 0,fatigue.current end
 for i=1,90 do
  fatigue.current=({0,.05,.11,.34})[(i-1)%4+1]
  update(1/60)
  assert(not paid and not trained and not env.sprintActive and env.runMomentum.sprint==0)
 end
 fatigue.current=b.movement.sprintResumeFatigue
 update(.016)
 assert(paid and trained and env.sprintActive,'held Sprint did not resume after recovery')
 fatigue.base,fatigue.modifier=3,-1.5
 fatigue.current=0;update(.016)
 fatigue.current=1.49;update(.016)
 assert(not env.sprintActive,'held Sprint resumed before refilling the reduced pool')
 fatigue.current=1.5;update(.016)
 assert(env.sprintActive,'held Sprint never recovered at reduced maximum')
 fatigue.base,fatigue.modifier=nil,nil
 fatigue.current=0;update(.016)
 held.custom,held.run=false,false;update(.016)
 held.custom,held.run=binding=='custom',binding=='run'
 fatigue.current=b.movement.sprintMinimumFatigue+.02;update(.016)
 assert(env.sprintActive,'fresh press did not use ordinary minimum')
end
held.custom,held.run=true,false;fatigue.current=100
-- After a 360° camera turn the axes may be straight while strafe is held.
for _,action in ipairs({'MoveLeft','MoveRight','MoveBackward'}) do
 env.input.getRangeActionValue=function(name)return name==action and 1 or 0 end
 update(.016)
 assert(not env.sprintActive and not paid and not trained and env.runMomentum.sprint==0)
end
env.input.getRangeActionValue=nil
env.sprintInputSource=nil
-- The actual same native Speed adapter receives a ramped target, while input
-- directions remain owned by the engine. No extra Speed or controls owner.
env.runMomentum=nil
controls.movement=1;controls.sideMovement=0;controls.run=true;controls.sneak=false
apply(30,0,false,false,false,0);near((100+assigned)*1.6,160) -- native minimum Run floor
apply(30,0,false,false,false,.15);near((100+assigned)*1.6,(130+normalRun)/2)
apply(30,0,false,false,false,.15);near((100+assigned)*1.6,normalRun)
apply(30,0,true,false,false,.3);near((100+assigned)*1.6,(normalRun+referenceRun*b.movement.sprintSpeedMultiplier)/2)
apply(30,0,true,false,false,.3);near((100+assigned)*1.6,referenceRun*b.movement.sprintSpeedMultiplier)
controls.movement=0;apply(30,0,false,false,false,.016);assert(env.runMomentum==nil and assigned==nil)
controls.movement=1;apply(30,0,false,false,false,0);near((100+assigned)*1.6,160)
assert(controls.movement==1 and controls.sideMovement==0 and controls.run)
local registration=read('Requiem.omwscripts')
assert(not registration:find('backpedal_',1,true),'obsolete force-Walk controller remains registered')
report('PASS backward Run, armed lateral Run, NPC stance changes and forward-only Sprint')
]=]))
suite()
