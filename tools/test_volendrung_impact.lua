-- Real Impact/armor/origin modules; native-shaped records and actor stats.
-- No game animation, synthetic damage, charge payment or starter grants.
local function read(path)local f=assert(io.open(path));local text=f:read('*a');f:close();return text end
local fixture=assert(read('tools/test_charge_mass.lua'):match('^(.-)\nlocal a=actor%('))
local run=assert(loadstring(fixture..'\n'..[=[
local cfg=balance.combat.impact
local profiles=cfg.artifactWeapons
local profile=assert(profiles.volendrung)
assert(profile.recordId=='dwarven_hammer_volendrung' and profile.staggerForceMultiplier==1.5
 and profile.knockdownForceMultiplier==1.5)
assert(cfg.staggerThreshold==1 and cfg.knockdownThreshold==2 and cfg.specialKnockdownForceMultiplier==2)
local function copy(value)
 if type(value)~='table' then return value end
 local out={};for key,v in pairs(value)do out[key]=copy(v)end;return out
end
local origins,variants={},{}
local sections={RequiemWeaponPoisonCache={origins=origins,items={},coats={},recordTokens={}},
 RequiemSmithingUpgradeCache={entries={},variants=variants}}
package.loaded['openmw.storage']={globalSection=function(name)
 local section=assert(sections[name],name)
 return {getCopy=function(_,key)return copy(section[key])end}
end}
local records={}
types.Weapon.objectIsInstance=function(item)return item and item.weapon==true end
types.Weapon.record=function(item)return records[type(item)=='string' and item or item.recordId]end
types.Creature.objectIsInstance=function()return false end
I.Combat={ATTACK_SOURCE_TYPES={Melee='melee',Ranged='ranged',Magic='magic'}}
local function item(id)
 records[id]={id=id,model='same-model.nif',name='Volendrung'}
 return {recordId=id,weapon=true,isValid=function(self)return not self.invalid end}
end
local mace=item(profile.recordId)
local ordinary=item('steel warhammer')
local museum=item(profile.recordId..'_x')
local foreign=item('foreign_volendrung')
local attacker,victim=actor(),actor()
local attack={successful=true,sourceType='melee',attacker=attacker,weapon=mace,strength=1}
local normal={weaponSubtype='warhammer_2h',attackMode='NORMAL'}
local power={weaponSubtype='warhammer_2h',attackMode='POWER'}
local function noProfile(a)
 assert(not impact.artifactWeaponProfile(a) and not impact.calculateArtifactKnockdown(victim,a,power))
end
local selected,key=impact.artifactItemProfile(mace)
assert(selected==profile and key=='volendrung' and impact.artifactWeaponProfile(attack)==profile)
assert(not impact.artifactItemProfile(nil) and not impact.artifactWeaponProfile(nil))
for _,weapon in ipairs({ordinary,museum,foreign,{weapon=false,isValid=mace.isValid}})do
 noProfile({successful=true,sourceType='melee',attacker=attacker,weapon=weapon})
 assert(not impact.artifactItemProfile(weapon))
end
for _,source in ipairs({'ranged','magic','unspecified'})do
 noProfile({successful=true,sourceType=source,attacker=attacker,weapon=mace})
end
noProfile({successful=false,sourceType='melee',attacker=attacker,weapon=mace})
noProfile({successful=true,sourceType='melee',attacker=attacker})
mace.invalid=true;assert(not impact.artifactItemProfile(mace));noProfile(attack);mace.invalid=false
local poisoned=item('$volendrung_poisoned')
origins[poisoned.recordId]='$volendrung_tempered'
variants['$volendrung_tempered']={originalRecordId=profile.recordId,multiplier=1.2}
assert(impact.artifactItemProfile(poisoned)==profile)
local identity=require('scripts.Requiem.smithing_upgrade_cache')
assert(identity.originalRecordId(poisoned)==profile.recordId)
assert(not require('scripts.Requiem.weapon_poison_cache').entry(poisoned),
 'spent poison origin must remain authoritative without an active coating')
local derivativeAttack={successful=true,sourceType='melee',attacker=attacker,weapon=poisoned}
assert(impact.artifactWeaponProfile(derivativeAttack)==profile)

local function neutral(fn,...)
 cfg.artifactWeapons={}
 local result=fn(...)
 cfg.artifactWeapons=profiles
 return result
end
local function same(a,b)
 if type(a)~='table' then assert(a==b,tostring(a)..' ~= '..tostring(b));return end
 assert(type(b)=='table')
 for k,v in pairs(a)do same(v,b[k])end
 for k in pairs(b)do assert(a[k]~=nil,'unexpected field '..tostring(k))end
end
-- No Impact math may consume randomness. All boundaries below are exact.
local nativeRandom=math.random
math.random=function()error('physical Impact attempted RNG')end
local function noProbability(value)
 if type(value)~='table' then return end
 for key,v in pairs(value)do
  if type(key)=='string' then
   local lower=key:lower()
   assert(not lower:find('chance',1,true) and not lower:find('roll',1,true),
    'probability field survived: '..key)
  end
  noProbability(v)
 end
end
for _,info in ipairs({normal,power})do
 local base=neutral(impact.calculateOrdinaryStagger,victim,attack,info,10,100)
 local result=impact.calculateOrdinaryStagger(victim,attack,info,10,100)
 near(result.rawForce,base.rawForce*1.5);near(result.force,base.force*1.5)
 near(result.threshold,1);assert(result.succeeds==(result.force>=1))
 near(result.artifactStaggerMultiplier,1.5);assert(result.artifactWeaponKey=='volendrung')
 noProbability(result)
 -- Only the artifact multiplier and resulting force/outcome differ.
 result.rawForce=base.rawForce;result.force=base.force;result.succeeds=base.succeeds
 result.artifactStaggerMultiplier=base.artifactStaggerMultiplier
 result.artifactWeaponKey=base.artifactWeaponKey;same(base,result)
end
local ordinaryAttack={successful=true,sourceType='melee',attacker=attacker,weapon=ordinary,strength=1}
local baseNormal=impact.calculateOrdinaryStagger(victim,ordinaryAttack,normal,10,100)
local basePower=impact.calculateOrdinaryStagger(victim,ordinaryAttack,power,10,100)
near(baseNormal.rawForce,.91);assert(not baseNormal.succeeds)
near(basePower.rawForce,1.89);assert(basePower.succeeds)
local boostedNormal=impact.calculateOrdinaryStagger(victim,attack,normal,10,100)
local boostedPower=impact.calculateOrdinaryStagger(victim,attack,power,10,100)
near(boostedNormal.rawForce,1.365);assert(boostedNormal.succeeds)
near(boostedPower.rawForce,2.835);assert(boostedPower.succeeds)
assert(not impact.calculateArtifactKnockdown(victim,attack,normal,boostedNormal.rawForce),
 'authoritative NORMAL metadata was overridden by strength=1')
-- Exact >= threshold, no random near-boundary outcome or minimum floor.
local oldThreshold=cfg.staggerThreshold
cfg.staggerThreshold=baseNormal.force;assert(impact.calculateOrdinaryStagger(victim,ordinaryAttack,normal,10,100).succeeds)
cfg.staggerThreshold=baseNormal.force+1e-8;assert(not impact.calculateOrdinaryStagger(victim,ordinaryAttack,normal,10,100).succeeds)
cfg.staggerThreshold=oldThreshold
for _,damage in ipairs({0,-1})do
 local empty=impact.calculateOrdinaryStagger(victim,attack,power,damage,100)
 near(empty.rawForce,0);near(empty.force,0);assert(not empty.succeeds);noProbability(empty)
end
victim.fatigue={base=100,current=0,modifier=0}
local tired=impact.calculateOrdinaryStagger(victim,attack,power,20,100)
near(tired.rawForce,1.4*1.35*1.5*1.5*1.5);assert(tired.force>2)
victim.fatigue=nil
victim.resBonus=100
local stable=impact.calculateOrdinaryStagger(victim,attack,power,10,100)
near(stable.rawForce,boostedPower.rawForce);near(stable.force,stable.rawForce*.25)
assert(not stable.succeeds);near(stable.impactResistance,.75)
victim.resBonus=0
attack.strength=0
local result=impact.calculateArtifactKnockdown(victim,attack,power,boostedPower.rawForce)
assert(result.allowed and result.profile==profile and result.artifactWeaponKey=='volendrung')
near(result.rawImpactForce,2.835);near(result.sourceForceMultiplier,1.5)
near(result.rawForce,4.2525);near(result.force,4.2525)
near(result.threshold,2);assert(result.succeeds);noProbability(result)
-- A source's explicit multiplier is applied exactly once. Perk +artifact
-- arbitration belongs to Combat; this model never multiplies both sources.
local perk=impact.calculateSpecialKnockdown(victim,attacker,boostedPower.rawForce,2)
near(perk.force,5.67)
attack.strength=1
assert(impact.calculateArtifactKnockdown(victim,attack,nil,boostedPower.rawForce))
victim.resBonus=100
result=impact.calculateArtifactKnockdown(victim,attack,power,boostedPower.rawForce)
near(result.impactResistance,.75);near(result.force,4.2525*.25);assert(not result.succeeds)
I.RequiemPerks.sneakAcrobaticsKnockdownForceMultiplier=function()return .5 end
result=impact.calculateArtifactKnockdown(victim,attack,power,boostedPower.rawForce)
near(result.force,4.2525*.25*.5);near(result.forceBeforeAcrobatics,4.2525*.25)
I.RequiemPerks.sneakAcrobaticsKnockdownForceMultiplier=nil
victim.resBonus=0;victim.size=3
result=impact.calculateArtifactKnockdown(victim,attack,power,1000)
assert(not result.allowed and result.sizeRatio>cfg.specialKnockdownMaxTargetBodySizeRatio
 and not result.succeeds);near(result.force,0);noProbability(result)
victim.size=2
local shared=impact.calculateSpecialKnockdown(victim,attacker,boostedPower.rawForce,1.5)
result=impact.calculateArtifactKnockdown(victim,attack,power,boostedPower.rawForce)
near(result.force,shared.force);near(result.sizeMultiplier,shared.sizeMultiplier)
victim.size=1;victim.resBonus=100
I.RequiemPerks.getJuggernautSetStatus=function()return {owned=true,qualified=true}end
result=impact.calculateArtifactKnockdown(victim,attack,power,boostedPower.rawForce)
assert(result.juggernaut);near(result.effectiveKnockdownResistance,.9)
near(result.force,4.2525*.1);assert(not result.succeeds)
local juggernaut=impact.calculateOrdinaryStagger(victim,attack,power,10,100)
near(juggernaut.force,juggernaut.rawForce*.25*balance.perks.armor.juggernaut.incomingStaggerForceMultiplier)
I.RequiemPerks.getJuggernautSetStatus=nil
victim.resBonus=0
local boundary=impact.calculateSpecialKnockdown(victim,attacker,1,2)
near(boundary.force,2);assert(boundary.succeeds)
assert(not impact.calculateSpecialKnockdown(victim,attacker,1-1e-8,2).succeeds)
near(impact.calculateSpecialKnockdown(victim,attacker,0,2).force,0)
for _,info in ipairs({normal,power})do
 same(neutral(impact.calculateOrdinaryStagger,victim,ordinaryAttack,info,10,100),
  impact.calculateOrdinaryStagger(victim,ordinaryAttack,info,10,100))
end
same(neutral(impact.calculateSpecialKnockdown,victim,attacker,1,2),impact.calculateSpecialKnockdown(victim,attacker,1,2))
same(neutral(impact.calculateChargeKnockdown,victim,attacker,'armorRush'),
 impact.calculateChargeKnockdown(victim,attacker,'armorRush'))
noProbability(impact.calculateChargeKnockdown(victim,attacker,'armorRush'))
noProbability(impact.calculateImpactResistance(victim))
math.random=nativeRandom
report('PASS: deterministic physical Impact, exact Volendrung/generated source guards, ordinary/power force and exact thresholds, no ordinary KD, shared special source multiplier once, IR75/size/Juggernaut/Acrobatics, no probability fields or RNG, unrelated artifact-neutral terms preserved; native gameplay untested')
]=]))
run()
