-- Actual Combat Impact/charge/animation/current-save consumers with the actual
-- deterministic model, reaction state and native-knockout ledger. Gameplay UNTESTED.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local setup=assert(read('tools/test_charge_mass.lua'):match('^(.-)\nlocal a=actor%(81%.4'))
local run=assert(loadstring(setup..'\n'..[=[
local function between(source,first,last)
 local a=assert(source:find(first,1,true),first);local b=assert(source:find(last,a+1,true),last)
 return source:sub(a,b-1)
end
local source=read('scripts/Requiem/combat.lua')
local training=between(source,'local function awardDefensiveTrainingFromHit(','local function startCustomKnockdown(')
local start=between(source,'local function startCustomKnockdown(','local function queueImpactOutcome(')
local prepare=between(source,'local function queueImpactOutcome(','local function isNativeHitRecoveryGroup(')
local registrations=between(source,'I.Combat.addOnHitHandler(function(attack)\n    if self.type == NPC and attack.successful',
 '-- Registered after prepareImpactResponse')
local animation=between(source,'local function isNativeHitRecoveryGroup(','local function updateImpactResponse(')
local update=between(source,'local function updateImpactResponse(','local function onBullRushImpact(')
local charges=between(source,'local function onBullRushImpact(','local function saveImpactResponse(')
local reactionState=require('scripts.Requiem.impact_reaction_state')
local saveLoad=assert(source:match('(local function saveImpactResponse%b().-)\n%-%- Handler order'))
Actor.objectIsInstance=function(a)return a and a.isActor==true end
Actor.isDead=function(a)return a.health and a.health.current<=0 end
Actor.stats.dynamic.health=function(a)return a.health end
types.Creature.objectIsInstance=function(a)return a and a.type==types.Creature end
slots.CarriedRight=10
types.Weapon.TYPE={}
for index,key in ipairs({'ShortBladeOneHand','LongBladeOneHand','LongBladeTwoHand','BluntOneHand',
 'BluntTwoClose','BluntTwoWide','SpearTwoWide','AxeOneHand','AxeTwoHand','MarksmanBow','MarksmanCrossbow',
 'MarksmanThrown','Arrow','Bolt'})do types.Weapon.TYPE[key]=index end
local records={dwarven_hammer_volendrung={id='dwarven_hammer_volendrung',type=types.Weapon.TYPE.BluntTwoClose},
 foreign_hammer={id='foreign_hammer',type=types.Weapon.TYPE.BluntTwoClose},
 steel_dart={id='steel_dart',type=types.Weapon.TYPE.MarksmanThrown},
 dwarven_hammer_volendrung_x={id='dwarven_hammer_volendrung_x',type=types.Weapon.TYPE.BluntTwoClose}}
types.Weapon.objectIsInstance=function(o)return o and records[o.recordId]~=nil end
types.Weapon.record=function(o)return records[type(o)=='string' and o or o.recordId]end
local function weapon(id)return {id='object:'..id,recordId=id,isValid=function()return true end}end
local hammer=weapon('dwarven_hammer_volendrung')
local foreign=weapon('foreign_hammer')
local origins={['$volendrung_poisoned']='$volendrung_tempered'}
local sections={RequiemWeaponPoisonCache={origins=origins,items={},coats={},recordTokens={}},
 RequiemSmithingUpgradeCache={entries={},variants={['$volendrung_tempered']={originalRecordId=hammer.recordId,multiplier=1.2}}}}
package.loaded['openmw.storage']={globalSection=function(name)
 local section=assert(sections[name],name);return {getCopy=function(_,key)return section[key]end}
end}
records['$volendrung_poisoned']={id='$volendrung_poisoned',type=types.Weapon.TYPE.BluntTwoClose}
package.loaded['scripts.Requiem.weapon_poison_cache']=nil
package.loaded['scripts.Requiem.smithing_upgrade_cache']=nil
package.loaded['openmw.nearby']={}
package.loaded['openmw.util']={}
I.Combat={ATTACK_SOURCE_TYPES={Melee='melee',Ranged='ranged',Magic='magic',Unspecified='unspecified'},ATTACK_TYPES={Chop=0,Slash=1,Thrust=2}}
math.random=function()error('physical Impact used RNG')end
local specials=require('scripts.Requiem.melee_perk_specials')
local instance=0
local function scenario()
 instance=instance+1
 local s={paused=false,block=false,nativePlaying={},events={},hitCalls=0}
 s.victim=actor();s.victim.player=false;s.victim.type=types.NPC;s.victim.id='victim:'..instance
 s.attacker=actor();s.attacker.player=false;s.attacker.type=types.NPC;s.attacker.id='attacker:'..instance
 for _,o in ipairs({s.victim,s.attacker})do
  o.isActor=true;o.health={current=1000,base=1000,modifier=0}
  o.fatigue={current=100,base=100,modifier=0};o.object=o
  o.isValid=function()return true end
  o.sendEvent=function(_,name,data)s.events[#s.events+1]={actor=o,name=name,data=data}end
 end
 s.attacker.equipment[slots.CarriedRight]=hammer
 I.RequiemPerks={isActive=function()return false end,armorWeightMultiplier=function()return 1 end}
 I.RequiemGuard={applyToAttack=function(a)if s.block then a.damage.health=0 end end}
 local core={isWorldPaused=function()return s.paused end,getSimulationTime=function()return 0 end}
 package.loaded['openmw.self']=s.victim;package.loaded['openmw.core']=core
 package.loaded['scripts.Requiem.native_knockout']=nil
 s.ledger=require('scripts.Requiem.native_knockout').new()
 I.Combat.requiemNativeKnockout=s.ledger
 local env=setmetatable({self=s.victim,Actor=Actor,Player=Player,types=types,I=I,balance=balance,core=core,
  nativeKnockout=s.ledger,impactCfg=balance.combat.impact,impactModel=impact,DEBUG_LOGGING=false,
  damageInfoByAttack={},playerMeleeOffenseSnapshot={},equipmentRuntime={},
  getDynamicMaximum=function(stat)return stat.base+stat.modifier end,
  predictFinalPhysicalHealthDamage=function(a)return a.damage.health or 0 end,
  getMarksmanActorSnapshot=function()return s.marksman end,
  reactionState=reactionState,isPlaying=function(group)return s.nativePlaying[group]==true end,
  math=setmetatable({random=function()error('physical Combat used RNG')end},{__index=math}),
  require=function(name)
   if name=='scripts.Requiem.melee_perk_specials' then return specials end
   if name=='scripts.Requiem.predator_attack_contact' or name=='scripts.Requiem.bow_enchantments_actor' then
    return {save=function()return {}end,load=function()end,update=function()end,observeHit=function()end}
   end
   return require(name)
  end,
 },{__index=_G})
 local prelude='local customKnockdownTimer,scriptedAlcoholFallTimer,pendingImpactTtl=0,0,0\n'
  ..'local physicalControl=reactionState.new(impactCfg,isPlaying)\n'
  ..'local pendingImpactOutcome,pendingBullRushImpact,scriptedAlcoholFallGroup\n'
 local handlers={}
 I.Combat.addOnHitHandler=function(handler) table.insert(handlers,1,handler) end
 function s.contact(attack)
  for _,handler in ipairs(handlers) do handler(attack) end
 end
 local load=assert(loadstring(prelude..training..start..prepare..animation..update..charges..saveLoad..registrations..[==[
 return {prepare=prepareImpactResponse,tick=updateImpactResponse,save=saveImpactResponse,load=loadImpactResponse,
 start=startCustomKnockdown,animate=modifyImpactAnimation,bull=onBullRushImpact,shield=onShieldChargeImpact,
 backfire=onBullRushBackfire,pending=function()return pendingImpactOutcome end,
 canReact=function()return physicalControl:canReact()end}
 ]==]))
 setfenv(load,env);s.api=load();s.env=env
 I.Combat.onHit=function(attack)
  s.hitCalls=s.hitCalls+1;s.lastChargeAttack=attack;s.api.prepare(attack)
  s.victim.fatigue.current=s.victim.fatigue.current-(attack.damage.fatigue or 0)
 end
 function s.attack(mode,options,info)
  local a={attacker=s.attacker,successful=true,sourceType='melee',weapon=hammer,type=I.Combat.ATTACK_TYPES.Chop,
   strength=mode=='POWER' and 1 or .5,damage={health=100}}
  for k,v in pairs(options or {})do a[k]=v end
  env.damageInfoByAttack[a]=info or {attackMode=mode,weaponSubtype='warhammer_2h'}
  return a
 end
 function s.hit(mode,options,info)
  local a=s.attack(mode,options,info);s.api.prepare(a);return a
 end
 return s
end

-- Run the registered handlers in OpenMW order. Consecutive hits have their
-- own prediction; Guard, XP caps and Impact-disabled training retain theirs.
do
 local s=scenario()
 s.victim.player=true;s.victim.type=Player
 local predictions,marksmanReads,awards=0,0,{}
 s.env.defenseSkillTrainingCfg={minimumHealthDamage=1,healthDamageCap=50,xpPerHealthDamage=.01}
 s.env.defenseTraining={getProfile=function() return {skillId='evasion'} end}
 s.env.predictFinalPhysicalHealthDamage=function(attack)
  predictions=predictions+1
  return attack.damage.health*.5
 end
 s.env.getMarksmanActorSnapshot=function() marksmanReads=marksmanReads+1 end
 I.RequiemLeveling={addSkillUseXp=function(skill,xp,reason)
  assert(skill=='evasion' and reason=='physical-hit')
  awards[#awards+1]=xp
  return true,xp,'Other',1
 end}
 I.RequiemGuard.applyToAttack=function(attack) attack.damage.health=math.max(0,attack.damage.health-4) end
 for i=1,17 do
  s.contact(s.attack('NORMAL',{damage={health=4+2*i}}))
  near(awards[i],.01*i)
 end
 assert(predictions==17 and marksmanReads==0,'melee group contacts repeated damage or marksman lookups')
 s.contact(s.attack('NORMAL',{damage={health=4}}))
 assert(predictions==18 and #awards==17,'Guard-blocked contact granted XP or repeated prediction')
 s.victim.health.current=1
 s.contact(s.attack('NORMAL',{damage={health=204}}))
 near(awards[18],.50)
 s.victim.health.current=1000;s.victim.fatigue.current=-1
 s.contact(s.attack('NORMAL',{damage={health=6}}))
 assert(predictions==20);near(awards[19],.01)
 s.env.impactCfg=setmetatable({replaceNativePhysicalHitResponse=false},{__index=balance.combat.impact})
 s.contact(s.attack('NORMAL',{damage={health=10}}))
 assert(predictions==21);near(awards[20],.05)
 I.RequiemLeveling=nil
end

-- Identical force gives the same result without any random draw. Ordinary
-- weapons can stagger; crossing the KD threshold alone grants no special source.
for _=1,3 do
 local s=scenario();local hit=s.hit('NORMAL')
 assert(hit.damage.health==100 and s.api.pending()=='STAGGER' and not s.ledger.isActive())
 assert(not s.api.canReact())
 s=scenario();s.hit('NORMAL',{weapon=foreign});assert(s.api.pending()=='NONE' and s.api.canReact())
 s=scenario();s.hit('POWER',{weapon=foreign,damage={health=200}})
 assert(s.api.pending()=='STAGGER' and not s.ledger.isActive(),'ordinary high force invented a KD source')
 s=scenario();s.hit('POWER');assert(s.api.pending()=='KNOCKDOWN')
 assert(s.ledger.has('combat:knockdown') and s.victim.fatigue.current<0)
 near(s.api.save().customKnockdownTimer,1.5)
 assert(s.api.save().artifactKnockdownCooldown==nil,'obsolete artifact cooldown persisted')
end
-- Two contacts can arrive before native starts the first admitted reaction.
-- Keep that pending animation; only subsequent immune callbacks are skipped.
local s=scenario();s.hit('NORMAL');s.hit('POWER')
assert(s.api.pending()=='STAGGER' and not s.ledger.isActive(),'same-frame contact canceled the admitted stagger')
local firstAnimation={speed=1};s.nativePlaying.hit1=true;s.api.animate('hit1',firstAnimation)
assert(not firstAnimation.skip and s.api.pending()==nil,'first admitted stagger animation was skipped')
s.hit('NORMAL');assert(s.api.pending()=='NONE')
local immuneAnimation={speed=1};s.api.animate('hit1',immuneAnimation)
assert(immuneAnimation.skip==true and s.api.pending()==nil,'later immune contact replayed hit recovery')
s=scenario();s.hit('POWER')
s.api.bull({attacker=s.attacker,sourceType='armorRush',fatigueDamage=8})
assert(s.api.pending()=='KNOCKDOWN','same-frame charge canceled the admitted knockout')
firstAnimation={};s.api.animate('knockout',firstAnimation)
assert(not firstAnimation.skip and s.api.pending()==nil)
-- Every entry shares the same active reaction; recovery admits the next hit
-- immediately, even when that hit comes from a different physical source.
s=scenario();s.hit('NORMAL');s.nativePlaying.hit1=true;s.api.animate('hit1',{speed=1})
s.api.tick(3);assert(not s.api.canReact(),'active native stagger timed out after a fixed duration')
local before=s.api.save().physicalControl
s.hit('POWER');assert(not s.ledger.isActive(),'second physical source bypassed active stagger')
s.api.bull({attacker=s.attacker,fatigueDamage=8,sourceType='armorRush'})
s.attacker.equipment[slots.CarriedLeft]={armor=true,type='shield',weight=15}
s.api.shield({attacker=s.attacker,fatigueDamage=12,sourceType='shieldCharge'})
s.api.backfire({target=s.attacker});assert(not s.ledger.isActive(),'charge/backfire bypassed active stagger')
near(s.api.save().physicalControl.elapsed,before.elapsed)
s.nativePlaying.hit1=false;s.api.tick(.01);assert(s.api.canReact())
near(s.api.save().physicalControl.immunityRemaining,0)
s.hit('POWER');assert(s.ledger.isActive(),'completed stagger blocked immediate Power knockdown')
-- Guard-zero, zero Health, lethal, miss, magic, attacker exhaustion and genuine
-- victim depletion cannot create a physical reaction or its immunity.
for _,kind in ipairs({'guard','zero','lethal','miss','magic','exhausted','genuineKO'})do
 s=scenario();local options={}
 if kind=='guard' then s.block=true elseif kind=='zero' then options.damage={health=0}
 elseif kind=='lethal' then options.damage={health=1000}
 elseif kind=='miss' then options.successful=false elseif kind=='magic' then
  options.sourceType='magic';options.requiemResolvedElemental=true
 elseif kind=='exhausted' then s.attacker.fatigue.current=10
 elseif kind=='genuineKO' then s.victim.fatigue.current=-1 end
 s.hit('POWER',options);assert(not s.ledger.isActive(),kind)
 assert(s.api.canReact(),kind..' consumed physical immunity')
end
-- Actual Avoidance runs before physical Impact and cancels the contact.
s=scenario();local oldAvoidance=balance.combat.avoidance.enabled;balance.combat.avoidance.enabled=true
I.RequiemMovement={isDodgeInvulnerable=function()return true end}
local hookBody=assert(source:match("I.Combat.addOnHitHandler%(function%(attack%)\n(    if not attack.requiemAvoidanceResolved then.-)\nend%)"))
local loadHook=assert(loadstring('return function(attack)\n'..hookBody..'\nend'))
setfenv(loadHook,s.env);local hit=s.attack('POWER');loadHook()(hit);s.api.prepare(hit)
assert(not hit.successful and hit.damage.health==0 and not s.ledger.isActive() and s.api.canReact())
I.RequiemMovement=nil;balance.combat.avoidance.enabled=oldAvoidance
-- Exact registered spent-poison/temper origin and all actor wielders; no museum
-- suffix/foreign item inherits the special property.
s=scenario();s.hit('POWER',{weapon=weapon('$volendrung_poisoned')});assert(s.ledger.isActive())
s=scenario();s.attacker.type=types.Creature;s.hit('POWER');assert(s.ledger.isActive())
for _,item in ipairs({foreign,weapon('dwarven_hammer_volendrung_x')})do
 s=scenario();s.hit('POWER',{weapon=item});assert(not s.ledger.isActive())
end
-- Resistance and hard size gate do not guarantee stagger on a failed special.
s=scenario();s.victim.resBonus=75;s.hit('POWER')
assert(s.api.pending()=='NONE' and not s.ledger.isActive() and s.api.canReact())
s=scenario();s.victim.size=3;s.hit('POWER')
assert(not s.ledger.isActive() and s.api.pending()=='STAGGER')
local artifact=impact.calculateArtifactKnockdown;local calls=0
impact.calculateArtifactKnockdown=function(...)calls=calls+1;return artifact(...)end
s=scenario();s.attacker.player=true;s.attacker.type=Player;s.victim.resBonus=75
s.env.playerMeleeOffenseSnapshot={specials={devastatingCleave=true}}
s.hit('POWER',{type=I.Combat.ATTACK_TYPES.Slash})
assert(calls==0 and s.api.pending()=='NONE' and not s.ledger.isActive(),'perk priority/failure fallback changed')
impact.calculateArtifactKnockdown=artifact
-- Marksman uses the common force and target state, not a second random roll.
s=scenario();s.marksman={powerShot=true,stunningPrecision=true}
s.hit('NORMAL',{sourceType='ranged',weapon=foreign,damage={health=150}},{weaponSubtype='crossbow'})
assert(s.api.pending()=='KNOCKDOWN');near(s.api.save().customKnockdownTimer,1)
s=scenario();s.marksman={stunningPrecision=true}
s.hit('NORMAL',{sourceType='ranged',weapon=foreign,damage={health=150}},{weaponSubtype='crossbow'})
assert(s.api.pending()=='STAGGER' and not s.ledger.isActive(),'Stunning Precision ignored KD force threshold')
s=scenario();s.marksman={powerShot=true,stunningPrecision=true};s.victim.size=3
s.hit('NORMAL',{sourceType='ranged',weapon=foreign,damage={health=150}},{weaponSubtype='crossbow'})
assert(s.api.pending()=='NONE' and not s.ledger.isActive(),'oversized target retained Power Shot boost')
-- Staggering Throw multiplies only the admitted attacker's thrown stagger.
-- G has an immutable ammo identity and no live right-hand weapon; the native
-- route can still provide the actual thrown weapon. Both use the common gate.
local thrownMultiplier=balance.perks.marksman.staggeringThrow.staggerForceMultiplier
local function throwingPerk(extra)
 local state={staggeringThrow=true,thrownStaggerForceMultiplier=thrownMultiplier}
 for key,value in pairs(extra or {})do state[key]=value end
 return state
end
local function throwHit(state,damage,native)
 local a=state.attack('NORMAL',{sourceType='ranged',damage={health=damage or 24}},
  native and {} or {weaponClass='Thrown'})
 a.strength=1;a.ammo='steel_dart';a.weapon=native and weapon('steel_dart')or nil
 state.api.prepare(a);return a
end
-- Equal absolute post-armor damage gives equal force at every maximum Health,
-- while stronger hits remain stronger. A one-point hit has no chip-impact floor.
local thrownCases={{damage=1,multiplier=.025,force=.01875,outcome='NONE'},
 {damage=12,multiplier=.3,force=.225,outcome='NONE'},
 {damage=24,multiplier=.6,force=.45,outcome='STAGGER'},
 {damage=48,multiplier=1.2,force=.9,outcome='STAGGER'}}
for _,native in ipairs({false,true})do
 for _,maximum in ipairs({125,1000,100000})do for _,case in ipairs(thrownCases)do
  local damage=case.damage
  s=scenario();s.victim.health.base=maximum;s.victim.health.current=maximum
  local hit=throwHit(s,damage,native)
  local result=impact.calculateOrdinaryStagger(s.victim,hit,s.env.damageInfoByAttack[hit],damage,maximum)
  near(result.force,case.force)
  near(result.impactMultiplier,case.multiplier)
  assert(s.api.pending()=='NONE' and s.api.canReact())
  s=scenario();s.victim.health.base=maximum;s.victim.health.current=maximum;s.marksman=throwingPerk()
  hit=throwHit(s,damage,native)
  result=impact.calculateOrdinaryStagger(s.victim,hit,s.env.damageInfoByAttack[hit],damage,maximum)
  near(result.force,case.force)
  assert(hit.damage.health==damage and s.api.pending()==case.outcome and not s.ledger.isActive())
  if case.outcome=='NONE' then assert(s.api.canReact(),'chip damage consumed control immunity') end
 end end
end
for _,flags in ipairs({{}, {staggeringThrow=false,thrownStaggerForceMultiplier=99}, {staggeringThrow=true}})do
 s=scenario();s.marksman=flags;throwHit(s);assert(s.api.pending()=='NONE','missing ownership/status gave thrown force')
end
-- Config tuning is authoritative without touching the native damage inputs.
local oldReference=balance.combat.impact.thrownReferenceImpactDamage
balance.combat.impact.thrownReferenceImpactDamage=oldReference*2
s=scenario();s.marksman=throwingPerk();throwHit(s,24)
assert(s.api.pending()=='NONE' and s.api.canReact())
balance.combat.impact.thrownReferenceImpactDamage=oldReference
s=scenario();local cappedHit=throwHit(s,100)
local capped=impact.calculateOrdinaryStagger(s.victim,cappedHit,s.env.damageInfoByAttack[cappedHit],100,1000)
near(capped.impactMultiplier,balance.combat.impact.thrownImpactMultiplierMax)
-- Equal strong-target defenses distinguish ordinary Steel and stronger Daedric
-- physical damage; the hit amount already includes root training and material.
for _,case in ipairs({{damage=28.8,force=.81,outcome='NONE'},
 {damage=46.08,force=1.296,outcome='STAGGER'}})do
 s=scenario();s.marksman=throwingPerk();s.victim.resBonus=50
 local a=throwHit(s,case.damage)
 local result=impact.calculateOrdinaryStagger(s.victim,a,s.env.damageInfoByAttack[a],case.damage,1000)
 near(result.force*thrownMultiplier,case.force)
 assert(s.api.pending()==case.outcome and not s.ledger.isActive())
end
-- Resistance, Guard, Avoidance, zero/lethal damage, exhausted attackers and
-- genuine victim knockout retain their gates even for a stagger-capable hit.
for _,gate in ipairs({'resistance','guard','avoidance','zero','lethal','exhausted','genuineKO'})do
 s=scenario();s.marksman=throwingPerk()
 if gate=='resistance'then s.victim.resBonus=75 elseif gate=='guard'then s.block=true
 elseif gate=='exhausted'then s.attacker.fatigue.current=10
 elseif gate=='genuineKO'then s.victim.fatigue.current=-1 end
 if gate=='avoidance'then
  local old=balance.combat.avoidance.enabled;balance.combat.avoidance.enabled=true
  I.RequiemMovement={isDodgeInvulnerable=function()return true end}
  local a=s.attack('NORMAL',{sourceType='ranged',damage={health=24}},{weaponClass='Thrown'})
  a.strength=1;a.ammo='steel_dart';a.weapon=nil
  setfenv(loadHook,s.env);loadHook()(a);s.api.prepare(a)
  assert(not a.successful and a.damage.health==0)
  I.RequiemMovement=nil;balance.combat.avoidance.enabled=old
 else
  throwHit(s,gate=='zero'and 0 or gate=='lethal'and 1000 or 24)
 end
 assert(not s.ledger.isActive() and s.api.canReact(),gate..' ignored the ordinary control gate')
 assert(s.api.pending()==nil or s.api.pending()=='NONE',gate..' admitted a reaction')
end
-- Body size and victim Fatigue still change force independently of Health.
s=scenario();s.marksman=throwingPerk();s.victim.size=6
local hit=throwHit(s,48)
local large=impact.calculateOrdinaryStagger(s.victim,hit,s.env.damageInfoByAttack[hit],48,1000)
assert(large.force<.9 and s.api.pending()=='STAGGER')
s=scenario();s.marksman=throwingPerk();s.victim.size=6;s.victim.resBonus=50
throwHit(s,48);assert(s.api.pending()=='NONE' and s.api.canReact(),'large resistant target became guaranteed stagger')
s=scenario();s.victim.fatigue.current=0
hit=throwHit(s,24)
local tired=impact.calculateOrdinaryStagger(s.victim,hit,s.env.damageInfoByAttack[hit],24,1000)
near(tired.force,.45*balance.combat.impact.fatigueVulnerabilityAtZero)
-- A large stagger force adds no knockdown permission, and cannot increase the
-- separate Stunning Precision force even when that explicit perk is present.
s=scenario();s.marksman=throwingPerk({stunningPrecision=true});s.victim.fatigue.current=0
throwHit(s,48);assert(s.api.pending()=='STAGGER'and not s.ledger.isActive(),'throwing stagger became knockdown force')
s=scenario();s.marksman=throwingPerk({stunningPrecision=true,powerShot=true});s.victim.fatigue.current=0
throwHit(s,48);assert(s.api.pending()=='KNOCKDOWN'and s.ledger.isActive(),'existing separate ranged KD force stopped working')
for _,kind in ipairs({'bow','crossbow','warhammer_2h'})do
 s=scenario();s.marksman=throwingPerk()
 s.hit('NORMAL',{sourceType=kind=='warhammer_2h'and 'melee'or 'ranged',weapon=foreign,damage={health=100}},
  {weaponSubtype=kind})
 assert(s.api.pending()=='NONE','throwing perk changed '..kind)
end
-- Only Ranged+Thrown replaces the Health fraction. Other sources retain the
-- bounded multiplier, including a non-ranged attack with thrown metadata.
for _,case in ipairs({{'ranged','bow'},{'ranged','crossbow'},{'melee','warhammer_2h'},{'melee','thrown'}})do
 s=scenario()
 local a=s.attack('NORMAL',{sourceType=case[1],weapon=foreign},{weaponSubtype=case[2]})
 local low=impact.calculateOrdinaryStagger(s.victim,a,s.env.damageInfoByAttack[a],1,1000)
 local high=impact.calculateOrdinaryStagger(s.victim,a,s.env.damageInfoByAttack[a],150,1000)
 near(low.impactMultiplier,balance.combat.impact.staggerImpactMultiplierMin)
 near(high.impactMultiplier,balance.combat.impact.staggerImpactMultiplierMax)
 assert(high.force>low.force,'thrown Health isolation changed '..case[1]..'/'..case[2])
end
-- The new source cannot bypass another weapon's active reaction. It becomes
-- eligible immediately after recovery, including across current save/load.
s=scenario();s.marksman=throwingPerk();s.hit('NORMAL');s.nativePlaying.hit1=true;s.api.animate('hit1',{})
s.api.tick(.1)
local hit=throwHit(s);assert(hit.damage.health==24 and not s.ledger.isActive())
assert(s.api.pending()=='NONE')
local saved=s.api.save();s.api.load(saved);assert(not s.api.canReact())
s.nativePlaying.hit1=false;s.api.tick(.01);assert(s.api.canReact())
saved=s.api.save();s.api.load(saved);assert(s.api.canReact())
throwHit(s);assert(s.api.pending()=='STAGGER')
-- Current save/load keeps the active source without borrowing twice. Native
-- knockout/get-up must finish before readmission; paused time does not run.
s=scenario();s.hit('POWER');s.nativePlaying.knockout=true;s.api.animate('knockout',{})
local raw=s.victim.fatigue.current;local state=s.api.save();s.api.load(state)
near(s.victim.fatigue.current,raw);assert(not s.api.canReact())
s.paused=true;s.api.tick(20);near(s.api.save().customKnockdownTimer,1.5)
s.paused=false;assert(s.ledger.begin('sleep:parallel'));s.victim.fatigue.current=s.victim.fatigue.current-7
s.api.tick(1.51);assert(not s.ledger.has('combat:knockdown') and s.ledger.has('sleep:parallel'))
assert(not s.api.canReact(),'native knockout animation was still playing')
assert(s.ledger.finish('sleep:parallel'));near(s.victim.fatigue.current,93)
s.hit('POWER');assert(s.api.pending()=='NONE','active KD accepted a new contact')
s.nativePlaying.knockout=false;s.nativePlaying.knockoutgetup=true;s.api.animate('knockoutgetup',{})
s.api.tick(6);assert(not s.api.canReact(),'native get-up was ignored')
s.nativePlaying.knockoutgetup=false;s.api.tick(.01)
assert(s.api.canReact(),'completed get-up retained a physical immunity interval')
state=s.api.save();s.api.load(state);s.paused=true;s.api.tick(20);assert(s.api.canReact())
s.paused=false;s.hit('POWER');assert(s.ledger.isActive())
-- Charge events resolve their actual mass once at the victim, rather than
-- trusting preselected outcomes. NONE/immune Fatigue loss cannot cause KO.
s=scenario();s.api.bull({attacker=s.attacker,sourceType='armorRush',fatigueDamage=8})
assert(s.api.pending()=='STAGGER' and not s.ledger.isActive());near(s.victim.fatigue.current,92)
s=scenario();s.attacker.equipment[slots.Cuirass]={armor=true,type='cuirass',weight=200}
s.api.bull({attacker=s.attacker,sourceType='armorRush',fatigueDamage=8})
assert(s.api.pending()=='KNOCKDOWN' and s.ledger.isActive())
s=scenario();s.victim.equipment[slots.Cuirass]={armor=true,type='cuirass',weight=200};s.victim.fatigue.current=4
s.api.bull({attacker=s.attacker,sourceType='armorRush',fatigueDamage=40,outcome='KNOCKDOWN',force=999})
assert(s.api.pending()=='NONE' and not s.ledger.isActive());near(s.victim.fatigue.current,1)
assert(#s.events==1 and s.events[1].actor==s.attacker and s.events[1].name=='RequiemBullRushBackfire')
s=scenario();s.attacker.equipment[slots.CarriedLeft]={armor=true,type='shield',weight=15}
s.api.shield({attacker=s.attacker,sourceType='shieldCharge',fatigueDamage=12})
assert(s.api.pending()=='KNOCKDOWN' and s.ledger.isActive())
s=scenario();s.api.shield({attacker=s.attacker,fatigueDamage=12})
assert(s.hitCalls==0 and s.api.canReact(),'missing real shield admitted a charge')
s=scenario();s.hit('NORMAL');s.nativePlaying.hit1=true;s.api.animate('hit1',{})
s.api.tick(.1)
assert(not s.api.canReact(),'expected active-stagger victim protection')
s.victim.equipment[slots.Cuirass]={armor=true,type='cuirass',weight=200};s.victim.fatigue.current=4
s.api.bull({attacker=s.attacker,sourceType='armorRush',fatigueDamage=40})
assert(not s.ledger.isActive() and s.api.pending()=='NONE');near(s.victim.fatigue.current,1)
assert(#s.events==1 and s.events[1].actor==s.attacker and s.events[1].name=='RequiemBullRushBackfire',
 'victim immunity removed its physical mass/backfire')
local backfire=s.events[1].data
assert(backfire.target==s.victim and backfire.targetMass>backfire.attackerMass and backfire.force>=2)
-- The recipient uses its own real Combat owner: unprotected falls, active or
-- recovered recipients can fall immediately after their own reaction ends.
s=scenario();s.api.backfire(backfire)
assert(s.ledger.has('combat:knockdown') and s.api.pending()=='KNOCKDOWN')
s=scenario();s.hit('NORMAL');s.api.backfire(backfire)
assert(not s.ledger.isActive() and s.api.pending()=='STAGGER','backfire bypassed recipient active reaction')
s.nativePlaying.hit1=true;s.api.animate('hit1',{});s.api.tick(.1)
s.nativePlaying.hit1=false;s.api.tick(.1)
assert(s.api.canReact());near(s.api.save().physicalControl.immunityRemaining,0)
s.api.backfire(backfire)
assert(s.ledger.has('combat:knockdown'),'backfire stayed blocked after recipient recovery')
-- Each charge source can trigger the next reaction as soon as stagger ends.
for _,kind in ipairs({'armor','shield'})do
 s=scenario();s.hit('NORMAL');s.nativePlaying.hit1=true;s.api.animate('hit1',{})
 s.api.tick(.1);s.nativePlaying.hit1=false;s.api.tick(.01)
 assert(s.api.canReact())
 if kind=='shield' then
  s.attacker.equipment[slots.CarriedLeft]={armor=true,type='shield',weight=15}
  s.api.shield({attacker=s.attacker,sourceType='shieldCharge',fatigueDamage=12})
  assert(s.api.pending()=='KNOCKDOWN' and s.ledger.isActive())
 else
  s.api.bull({attacker=s.attacker,sourceType='armorRush',fatigueDamage=8})
  assert(s.api.pending()=='STAGGER' and not s.ledger.isActive())
 end
end
report('PASS actual physical Combat: deterministic control/zero RNG, source gates, same-frame pending reaction/animation skip, active-reaction protection with immediate recovery readmission, charge mass/backfire, current save/pause/native KO/Sleep conservation; gameplay UNTESTED')
]=]))
setfenv(run,setmetatable({read=read},{__index=_G}));run()
