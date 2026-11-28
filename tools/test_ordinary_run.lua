-- Execute the real regeneration owner + movement state/drain, modelling only
-- OpenMW's native natural/flat restoration boundary. Native order/feel is separate.
local function read(p)local f=assert(io.open(p));local s=f:read('*a');f:close();return s end
local suite=assert(loadstring(read('tools/test_regeneration_penalties.lua')..'\n'..[=[
local source=read('scripts/Requiem/movement.lua')
local function block(s,a,z)return assert(s:match('(local function '..a..'.-)\nlocal function '..z),a)end
local chunk=block(source,'armorFatigueMultiplier','movementMagnitude')..'\n'
 ..block(source,'ordinaryRunState','logNpcState')
local function movement(a)
 local interfaces=package.loaded['openmw.interfaces']
 Actor.canMove=function(x)return not x.immobile end
 Actor.isSwimming=function(x)return x.swimming==true end
 local core=package.loaded['openmw.core'];core.isWorldPaused=function()return a.paused==true end
 local env=setmetatable({self=a,Player=Player,types={Creature=Creature},Actor=Actor,I=interfaces,
  cfg=balance.movement,core=core,pure=pure,nativeKnockout=package.loaded['scripts.Requiem.native_knockout'],
  number=function(v,d)return tonumber(v)or d or 0 end,
  clamp=function(v,l,h)return math.max(l,math.min(h,v))end,
  isMoving=function()return not a.still end,
  athleticsFatigueMultiplier=function()return 1 end,
  getEquippedArmorWeights=function()return a.eaw or 0,a.eaw or 0 end}, {__index=_G})
 local loader=assert(loadstring(chunk..'\nreturn ordinaryRunState,drainMovementFatigue'))
 setfenv(loader,env);local state,drain=loader()
 interfaces.RequiemMovement={getOrdinaryRunState=state}
 interfaces.RequiemDerivedAttributes=a.attributesOwner.interface
 return state,drain,env
end
local a=fixture(Player)
a.attributes.endurance.base=30;a.attributes.endurance.modified=30
a.resources.fatigue={base=100,modifier=0,current=50};a.restMultiplier=2
a.controls={run=true,movement=1,sideMovement=0}
local state,drain,env=movement(a)
local function snapshot(context)return a.attributesOwner.interface.getFatigueRegeneration(nil,nil,context)end
local function tick(seconds,flat)
 local f=a.resources.fatigue
 f.current=f.current+(nativeRate(a)+(flat or 0))*seconds
 local rate=drain(seconds,0,a.eaw or 0,env.sprintActive,env.dodgeActive)
 a.attributesOwner.engineHandlers.onUpdate(seconds)
 return rate
end
near(state().regenPenaltyPercent,100)
near(snapshot().pointsPerSecond,0);near(snapshot().runExhaustionPerSecond,.25)
near(tick(1),.25);near(a.resources.fatigue.current,49.75)
-- Flat bread restoration survives the entire native correction unscaled.
near(tick(1,1),.25);near(a.resources.fatigue.current,50.5)
a.eaw=40;near(state().regenPenaltyPercent,140);near(tick(1),.35)
near(a.resources.fatigue.current,50.15)
-- Bonuses offset the additive running suppression, before out-of-combat x2.
a.eaw=0;effect(a,'fatigueRegeneration',50)
near(snapshot().pointsPerSecond,.8);near(snapshot().runExhaustionPerSecond,0)
local before=a.resources.fatigue.current;near(tick(1),0);near(a.resources.fatigue.current,before+.8)
effect(a,'fatigueRegeneration',0)
effect(a,'fatigueRegeneration',.001)
assert(snapshot().pointsPerSecond>0);near(snapshot().runExhaustionPerSecond,0)
effect(a,'fatigueRegeneration',0)
a.attributes.endurance.modified=40
local expected=.8*derived.enduranceFatigueRegenBonusPercent(40)/100*2
near(snapshot().pointsPerSecond,expected);near(tick(1),0)
a.eaw=70;near(snapshot().pointsPerSecond,0);near(tick(1),.425)
a.eaw=0;a.attributes.endurance.modified=30
effect(a,'ordinaryMovementCostReduction',100)
near(state().regenPenaltyPercent,0);near(snapshot().pointsPerSecond,1.6);near(tick(1),0)
effect(a,'ordinaryMovementCostReduction',0)
-- Other final penalties remain non-damaging; flat restores remain independent.
effect(a,'fatigueRegeneration',50);effect(a,'fatigueRegenerationPenalty',50)
near(snapshot().pointsPerSecond,.4);near(snapshot().runExhaustionPerSecond,0)
effect(a,'fatigueRegenerationPenalty',100);near(snapshot().pointsPerSecond,0);near(tick(1),.25)
effect(a,'fatigueRegenerationPenalty',0);effect(a,'fatigueRegeneration',0)
-- Walk/stop/sneak/swim/Sprint/Dodge/flight/rest/pause do not inherit Run suppression.
local function inactive()assert(not state().active);near(snapshot().pointsPerSecond,1.6)end
a.controls.run=false;inactive();near(tick(1),0);a.controls.run=true
a.still=true;inactive();a.still=false
a.controls.sneak=true;inactive();near(tick(1),0);a.controls.sneak=false
a.swimming=true;inactive();near(tick(1),7);a.swimming=false
env.sprintActive=true;inactive();near(tick(1),10);env.sprintActive=false
env.dodgeActive=true;inactive();near(tick(1),0);env.dodgeActive=false
a.magnitudes.levitate=1;inactive();a.magnitudes.levitate=0
a.immobile=true;inactive();a.immobile=false
a.paused=true;inactive();a.paused=false
near(snapshot({resting=true}).pointsPerSecond,1.6)
a.restMultiplier=1;near(snapshot().pointsPerSecond,0);near(snapshot().runExhaustionPerSecond,.25)
a.controls.run=false;near(snapshot().pointsPerSecond,.8);a.restMultiplier=2
-- Current save/load owns the same native correction; no persisted running lock.
local saved=a.attributesOwner.engineHandlers.onSave()
install(a,saved);state,drain,env=movement(a)
near(snapshot().pointsPerSecond,1.6);a.controls.run=true;near(snapshot().pointsPerSecond,0)
-- Guard's natural-regeneration credit uses the same owner while moving.
local guardSrc=read('scripts/Requiem/guard.lua')
local loader=assert(loadstring(block(guardSrc,'naturalFatigueRegenRate','getBlockSkill')..'\nreturn naturalFatigueRegenRate'))
setfenv(loader,setmetatable({self=a,Actor=Actor,I=package.loaded['openmw.interfaces'],cfg={}}, {__index=_G}))
local credit=loader();near(credit(a.resources.fatigue),0)
a.controls.run=false;near(credit(a.resources.fatigue),1.6)
-- Actual selected-stat tooltip, with the real owner snapshot, in both locales.
for _,locale in ipairs({'ru','en'})do
 local strings=read('l10n/Requiem/'..locale..'.yaml')
 local function L(key,params)
  local value=assert(strings:match('\n'..key..': "(.-)"'),key)
  return (value:gsub('{(%w+)}',params or {}))
 end
 local function tooltip()
  local b=a.attributesOwner.interface.getBreakdown()
  return require('scripts.Requiem.character_stat_tooltips').describe('StatsFatigueRegenerationLabel',{
   L=L,derived=b,balance=balance,types={Actor=Actor,Player=Player,NPC={}},actor=a,
   read=function()return b.runtime.regeneration end})
 end
 a.controls.run=true
 local text=tooltip();assert(text:find(L('StatsRunningRegenerationSource')..': %-0%.8'))
 assert(not text:find('{%w+}') and not text:find('StatsUnavailable',1,true))
 a.controls.run=false;assert(not tooltip():find(L('StatsRunningRegenerationSource')..': ',1,true))
end
-- Exercise the real .1s correction cadence against native per-frame regen.
-- The native boundary clamps its restoration to the current maximum.
for _,fps in ipairs({30,60,144})do
 a.controls.run=true;a.resources.fatigue.current=50
 local previous=a.resources.fatigue.current
 for _=1,fps*60 do
  local dt=1/fps
  a.resources.fatigue.current=math.min(100,a.resources.fatigue.current+nativeRate(a)*dt)
  drain(dt,0,0,false,false);a.attributesOwner.engineHandlers.onUpdate(dt)
 end
 assert(math.abs(a.resources.fatigue.current-(previous-15))<.4,'ordinary Run drift at '..fps..'FPS')
 a.controls.run=false
 previous=a.resources.fatigue.current
 for _=1,fps*10 do
  local dt=1/fps
  a.resources.fatigue.current=math.min(100,a.resources.fatigue.current+nativeRate(a)*dt)
  a.attributesOwner.engineHandlers.onUpdate(dt)
 end
 assert(math.abs(a.resources.fatigue.current-(previous+16))<.4,'Walk did not resume recovery at '..fps..'FPS')
end
-- Existing NPC regeneration is not rebalanced by the Player travel change.
local npc=fixture(NPC);npc.controls={run=true,movement=1,sideMovement=0}
state,drain,env=movement(npc);assert(not state().active)
near(npc.attributesOwner.interface.getFatigueRegeneration().runRegenPenaltyPercent,0)
report('PASS actual ordinary Run: movement/regen round trip, .25 exhaustion only at zero natural rate, armor scaling, END/item offsets, bread independent, Lady immunity, final penalties, all mode/rest/pause exclusions, combat x2 boundary, current save/load and Guard credit; native order/feel UNTESTED')
]=]))
setfenv(suite,setmetatable({read=read},{__index=_G}));suite()
