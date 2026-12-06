-- Mock OpenMW boundaries; execute actual spell application/resolver and movement formulas.
-- This is not an in-game test.
local report=print
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))end
local function read(p)local f=assert(io.open(p));local s=f:read('*a');f:close();return s end
local b=require('scripts.Requiem.balance_config')
local spells,queue,results={}, {}, {}
local paused=false
local function actor()
 local a={alive=true,equipment={}}
 a.isValid=function()return a.alive end
 a.sendEvent=function(_,_,r)results[#results+1]=r end
 return a
end
local caster,target=actor(),actor()
local seq=0
local Actor={objectIsInstance=function(a)return a and a.alive~=nil end,isDead=function(a)return a.dead end}
Actor.activeEffects=function(a)return {getEffect=function(_,id)return {magnitude=(a.effects or {})[id] or 0}end}end
Actor.activeSpells=function(a)
 spells[a]=spells[a] or {}
 return setmetatable(spells[a],{__index={
  add=function(_,options)queue[#queue+1]={actor=a,options=options}end,
  remove=function(_,id)spells[a][id]=nil end,
 }})
end
package.loaded['openmw.types']={Actor=Actor}
package.loaded['openmw.core']={isWorldPaused=function()return paused end}
local rules=require('scripts.Requiem.mobility_load')
local runtime=require('scripts.Requiem.mobility_spells')
local function flush(factor,reflect)
 for _,q in ipairs(queue)do
  local c=b.mobilityMagic[rules.kind(q.options.id)]
  local a=reflect and q.options.caster or q.actor
  Actor.activeSpells(a);seq=seq+1
  local m=c[q.options.effects[1]==1 and 'empowered' or 'normal']*(factor or 1)
  spells[a][seq]={id=q.options.id,activeSpellId=seq,effects={{id=q.options.id..'_mobility',magnitudeThisFrame=m,durationLeft=c.duration}}}
 end
 queue={}
end
local token=0
local function cast(kind,empowered,who,factor,reflect)
 token=token+1
 local id='requiem_alt_'..kind
 local out=runtime.apply(who,id,empowered,{actor=caster,token=token})
 if out.result=='PENDING' then flush(factor,reflect);runtime.update(1.1) end
 return out
end
for _,row in ipairs({{60,0,0,60},{60,40,0,36},{60,60,0,24},{0,60,0,0},{0,0,40,40},{0,0,60,60},{60,0,40,100},{60,0,60,120},{60,40,40,76}})do
 near(rules.resolve(row[1],row[2],row[3]).load,row[4])
end
cast('feather',false,target);near(rules.get(target,60).load,36)
cast('feather',true,target);near(rules.get(target,60).load,24)
assert(#rules.instances(target,'feather')==1)
assert(cast('feather',false,target).result=='UNCHANGED');near(rules.get(target,60).load,24)
for _,v in pairs(spells[target])do v.effects[1].durationLeft=1 end
cast('feather',true,target);local _,remaining=rules.strength(target,'feather');near(remaining,60)
cast('burden',false,target);near(rules.get(target,60).load,64)
cast('burden',true,target);near(rules.get(target,60).load,84)
-- Current MR scales load and jump together, not duration or Feather.
target.effects={resistmagicka=50}
near(rules.get(target,60).load,54)
near(rules.get(target).jumpMultiplier,1.35*.8125)
assert(cast('burden',false,target).result=='UNCHANGED','compare raw source potency')
local _,remaining=rules.strength(target,'burden');near(remaining,20)
target.effects.resistmagicka=100;near(rules.get(target,60).load,24)
near(rules.get(target).jumpMultiplier,1.35)
target.effects.weaknesstomagicka=50;near(rules.get(target,60).load,54)
target.effects={}

near(rules.get(target).jumpMultiplier,1.35*.55);near(rules.get(target).fallMultiplier,.5)
spells[target]={};near(rules.get(target,60).load,60);near(rules.get(target).jumpMultiplier,1)
cast('burden',false,target,0);assert(results[#results].result=='NO_EFFECT')
cast('burden',false,target,1,true);near(rules.get(caster,0).load,40);assert(results[#results].result=='NO_EFFECT')
assert(cast('burden',false,nil).result=='INVALID_TARGET')
-- Native application options preserve defensive processing; no native cast.
local out=runtime.apply(target,'requiem_alt_burden',true,{actor=caster,token=999})
assert(out.result=='PENDING' and queue[1].options.effects[1]==1)
assert(not queue[1].options.ignoreReflect and not queue[1].options.ignoreSpellAbsorption)
paused=true;runtime.update(5);assert(#queue==1);paused=false;flush();runtime.update(.1)
local count=#results;runtime.update(1);assert(#results==count)
-- Actual movement formula functions, existing caps.
local source=read('scripts/Requiem/movement.lua')
local number=function(v,d)return tonumber(v) or d end
local clamp=function(v,l,h)return math.max(l,math.min(h,v))end
local function extract(name,nextName)
 local code=assert(source:match('(local function '..name..'.-)\nlocal function '..nextName))
 local f=assert(loadstring(code..'\nreturn '..name));setfenv(f,setmetatable({cfg=b.movement,number=number,clamp=clamp},{__index=_G}));return f()
end
local penalty=extract('armorSpeedPenaltyPercent','armorSpeedMultiplier')
local fatigue=extract('armorFatigueMultiplier','movementMagnitude')
for _,eaw in ipairs({0,60})do
 local base=rules.resolve(eaw,0,0)
 local feather=rules.resolve(eaw,40,0)
 local empowered=rules.resolve(eaw,60,0)
 assert(penalty(empowered.load,false)<=penalty(feather.load,false))
 assert(penalty(feather.load,false)<=penalty(base.load,false))
 assert(fatigue(feather.load,true)<=fatigue(base.load,true))
 for _,burden in ipairs({40,60})do
  local load=rules.resolve(eaw,0,burden).load
  near(penalty(load,false),math.min(20,load*.3))
  near(penalty(load,true),math.min(70,load*.875))
  near(fatigue(load,false),1+math.min(250,load)/100)
 end
end
local profiles=require('scripts.Requiem.spell_cast_profiles')
local catalog=require('scripts.Requiem.spell_catalog')
for _,kind in ipairs({'feather','burden'})do
 local id='requiem_alt_'..kind;local p=profiles.get(id)
 assert(catalog.get(id).rank=='apprentice' and p.type=='release')
 assert(profiles.quickCastEnabled(p) and profiles.empoweredDefinition(p).magickaMultiplier==1.5)
 assert(profiles.prepareTime(p,false)>0 and p.targetEffect=='mobility')
end
report('PASS: Mobility Load matrix, naked/heavy, normal/empowered, native payload selection, strongest/equal/weaker stacking, reflection/no-effect/one reply, pause, expiry, movement/swim/fatigue caps, shared casting profiles')
-- Execute the whole existing NPC/creature movement adapter with native stat mocks.
local speed={base=100,damage=0,modifier=0}
setmetatable(speed,{__index=function(t,k)if k=='modified' then return math.max(0,t.base-t.damage+t.modifier)end end})
local fatigueStat={base=1000,modifier=0,current=1000}
local NPC={objectIsInstance=function(a)return a.type=='npc' end}
local Creature={}
target.type='npc';target.controls={movement=1,sideMovement=0,run=true}
local swimming=false
Actor.EQUIPMENT_SLOT={Helmet=1,Cuirass=2,Greaves=3,Boots=4,LeftPauldron=5,RightPauldron=6,LeftGauntlet=7,RightGauntlet=8}
Actor.stats={attributes={speed=function()return speed end},dynamic={fatigue=function()return fatigueStat end}}
Actor.isInActorsProcessingRange=function()return true end
Actor.isSwimming=function()return swimming end
Actor.canMove=function()return true end
Actor.getCurrentSpeed=function()return 100 end
Actor.getWalkSpeed=function()return 100+speed.modified end
Actor.getRunSpeed=Actor.getWalkSpeed
Actor.activeEffects=function()return {getEffect=function()return {magnitude=0}end}end
package.loaded['openmw.types']={Actor=Actor,NPC=NPC,Creature=Creature,Player={},Armor={},}
package.loaded['openmw.self']=target
package.loaded['openmw.interfaces']={}
package.loaded['openmw.core']={isWorldPaused=function()return false end,getGMST=function(id)
 return ({fMinWalkSpeed=0,fMaxWalkSpeed=200,fMinWalkSpeedCreature=0,fMaxWalkSpeedCreature=200})[id] end}
package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end}
package.loaded['scripts.Requiem.derived_attributes']={speedMovementBonusPercent=function()return 0 end}
package.loaded['scripts.Requiem.pure_bonuses']={get=function()return {movementSpeedPercent=0}end,
 effectMagnitude=function()return 0 end}
package.loaded['scripts.Requiem.armor_weight']={getEquippedTotals=function()return {rawWeight=80,effectiveWeight=60,reduction=20}end}
package.loaded['scripts.Requiem.defense_training']={}
package.loaded['scripts.Requiem.guard_common']={}
local movement=dofile('scripts/Requiem/movement.lua')
spells[target]={}
movement.engineHandlers.onActive();movement.engineHandlers.onUpdate(1)
local state=movement.interface.getBreakdown()
near(state.equippedArmorWeight,60);near(state.mobilityLoad,60)
cast('feather',false,target);movement.engineHandlers.onUpdate(1)
state=movement.interface.getBreakdown();near(state.equippedArmorWeight,60);near(state.mobilityLoad,36)
near(state.landArmorSpeedPenaltyPercent,10.8);near(state.landArmorFatigueMultiplier,1.36)
cast('burden',false,target);movement.engineHandlers.onUpdate(1)
state=movement.interface.getBreakdown();near(state.mobilityLoad,76);near(state.landArmorSpeedPenaltyPercent,20)
swimming=true;movement.engineHandlers.onUpdate(1)
state=movement.interface.getBreakdown();near(state.armorSpeedPenaltyPercent,66.5)
local snapshot=movement.engineHandlers.onSave()
movement.engineHandlers.onLoad(snapshot);movement.engineHandlers.onUpdate(1)
near(movement.interface.getBreakdown().mobilityLoad,76)
spells[target]={};movement.engineHandlers.onUpdate(1);near(movement.interface.getBreakdown().mobilityLoad,60)
-- A stationary NPC keeps its sampled adapter but still sees fresh mobility
-- magic on the normal four polls per second, even with no diagnostics.
do
 local core=package.loaded['openmw.core']
 local pure=package.loaded['scripts.Requiem.pure_bonuses']
 local getGMST,getSpells,getBonus=core.getGMST,Actor.activeSpells,pure.get
 local getWalk,getRun,controls=Actor.getWalkSpeed,Actor.getRunSpeed,target.controls
 target.controls={movement=0,sideMovement=0,run=false}
 local gmsts,spellLists,bonusReads,nativeSpeeds=0,0,0,0
 core.getGMST=function(...)gmsts=gmsts+1;return getGMST(...)end
 Actor.activeSpells=function(...)spellLists=spellLists+1;return getSpells(...)end
 pure.get=function(actor,...)
    if select('#',...)==3 then bonusReads=bonusReads+1 end
    return getBonus(actor,...)
 end
 Actor.getWalkSpeed=function(...)nativeSpeeds=nativeSpeeds+1;return getWalk(...)end
 Actor.getRunSpeed=function(...)nativeSpeeds=nativeSpeeds+1;return getRun(...)end
 for i=1,4 do movement.engineHandlers.onUpdate(.25) end
 assert(gmsts==0 and spellLists==4 and bonusReads==4 and nativeSpeeds==0,
    ('steady NPC polls: GMST=%d activeSpells=%d bonuses=%d nativeSpeeds=%d'):format(gmsts,spellLists,bonusReads,nativeSpeeds))
 core.getGMST,Actor.activeSpells,pure.get=getGMST,getSpells,getBonus
 Actor.getWalkSpeed,Actor.getRunSpeed,target.controls=getWalk,getRun,controls
end
movement.engineHandlers.onInactive();near(speed.damage,0);near(speed.modifier,0)
report('PASS: whole movement NPC adapter consumes Mobility Load, preserves reported EAW, applies land/swim caps and Fatigue, save/load and cleanup')
-- Creature baseline is untouched; reuse the adapter only for mobility load.
target.type=Creature;swimming=false;speed.base=100;fatigueStat.current=1000
package.loaded['scripts.Requiem.armor_weight'].getEquippedTotals=function()return {rawWeight=0,effectiveWeight=0,reduction=0}end
local creature=dofile('scripts/Requiem/movement.lua')
creature.engineHandlers.onLoad();creature.engineHandlers.onActive();creature.engineHandlers.onUpdate(1)
near(speed.modified,100);near(fatigueStat.current,1000)
cast('burden',true,target);creature.engineHandlers.onUpdate(1)
near(creature.interface.getBreakdown().mobilityLoad,60);near(speed.modified,82)
near(fatigueStat.current,997) -- existing run5/s * extra .60 load multiplier
spells[target]={};creature.engineHandlers.onUpdate(1);near(speed.modified,100)
creature.engineHandlers.onInactive();near(speed.damage,0)
report('PASS: creature native baseline preserved, Burden applies existing movement/fatigue load and expires cleanly')
