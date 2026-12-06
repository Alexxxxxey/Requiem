-- Actual shared pure reader and Combat damage/AR paths, plus NPC animation and
-- bow stamina-clock isolation. Native effects/equipment are modeled aggregates.
local report=print
local function read(p)local f=assert(io.open(p));local s=f:read('*a');f:close();return s end
local function near(a,b)assert(type(a)=='number'and math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b))end
local function between(s,a,b)local i=assert(s:find(a,1,true),a);local j=assert(s:find(b,i+#a,true),b);return s:sub(i,j-1)end
local source=read('scripts/Requiem/combat.lua')
local balance=require('scripts.Requiem.balance_config')
local defs=balance.pureBonuses.effects
for _,key in ipairs({'axeDamage','longBladeDamage','spearDamage','bluntDamage','shortBladeAttackSpeed',
 'lightArmorPerPiece','mediumArmorPerPiece','heavyArmorPerPiece','unarmoredArmor'})do assert(defs[key],key)end
local W={ShortBladeOneHand=0,LongBladeOneHand=1,LongBladeTwoHand=2,BluntOneHand=3,
 BluntTwoClose=4,BluntTwoWide=5,SpearTwoWide=6,AxeOneHand=7,AxeTwoHand=8,
 MarksmanBow=9,MarksmanCrossbow=10,MarksmanThrown=11,Arrow=12,Bolt=13}
local slots={Cuirass=1,CarriedLeft=2,Helmet=3,Greaves=4,Boots=5,LeftPauldron=6,
 RightPauldron=7,LeftGauntlet=8,RightGauntlet=9,CarriedRight=10}
local Player,NPC,Creature,Weapon,Armor={},{},{},{TYPE=W},{}
local actor={type=Player,effects={},equipment={},strength=30,agility=30}
local Actor={isSwimming=function()return false end,EQUIPMENT_SLOT=slots,objectIsInstance=function(a)return a==actor end,
 getEquipment=function(a,slot)assert(a==actor);return slot and a.equipment[slot]or a.equipment end,
 activeEffects=function(a)return {getEffect=function(_,id)return {magnitude=a.effects[id]or 0}end}end,
 activeSpells=function()return {}end}
NPC.objectIsInstance=function(a)return a==actor end
Player.objectIsInstance=function(a)return a==actor and a.type==Player end
Creature.objectIsInstance=function()return false end
Weapon.objectIsInstance=function(o)return o and o.weapon==true end
Weapon.record=function(o)return o.record end
Armor.objectIsInstance=function(o)return o and o.armor==true end
package.loaded['openmw.types']={Actor=Actor,Weapon=Weapon,Armor=Armor,Player=Player,NPC=NPC,Creature=Creature}
package.loaded['openmw.self']=actor
local I={Combat={ATTACK_SOURCE_TYPES={Melee='melee'},ATTACK_TYPES={Chop=0}},
 RequiemPerks={isActive=function()return false end},AnimationController={}}
package.loaded['openmw.interfaces']=I
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
local pure=require('scripts.Requiem.pure_bonuses')
local armorState=require('scripts.Requiem.mage_armor_state')
local function effect(key,value)actor.effects[assert(defs[key],key).id]=value end
local function clear()actor.effects={};actor.equipment={}end
local explicit={attackDamageMultiplier=function()return 1 end,powerAttackDamageMultiplier=function()return 1 end,
 runningMeleeDamageMultiplier=function()return 1 end}
local directions={multiplier=function()return 1 end,multipliers=function()return {chop=1,slash=1,thrust=1}end}
local env=setmetatable({types=package.loaded['openmw.types'],Actor=Actor,NPC=NPC,Player=Player,Creature=Creature,Weapon=Weapon,Armor=Armor,
 number=function(v,f)return tonumber(v)or f or 0 end,
 self=actor,I=I,balance=balance,pure=pure,derived=require('scripts.Requiem.derived_attributes'),
 getStrength=function(a)return a.strength end,getAgility=function(a)return a.agility end,
 getWeaponSkillValue=function()return 100 end,getAttackTypeName=function()return 'Chop'end,
 getNativeStrengthDamageMultiplier=function()return 1 end,getSmithingTemperingMultiplier=function()return 1 end,
 getWeaponConditionMultiplier=function()return 1 end,logDamageNormalization=function()end,
 clamp=function(v,a,b)return math.max(a,math.min(b,v))end,
 classifyMeleeAttack=function()return 'NORMAL',1,0 end,attackModeCfg=balance.combat.attackModes,
 rescuedAttacks={},glancingAttacks={},damageInfoByAttack={},DEBUG_LOGGING=false,
 MELEE_DAMAGE_PROFILES={},WEAPON_PROFILES={},RANGED_DAMAGE_PROFILES={},
 RESCUED_ATTACK_STRENGTH=.5,GLANCING_DAMAGE_FACTOR=.5,
 equipmentRuntime={detectWeaponMaterial=function()return 'Steel',1 end,
  getTargetWeaponMax=function()return 100 end,getTargetWeaponMinRatio=function()return 1 end,
  getArmorSkill=function(o)return o.class end},
 getRecordAttackRange=function()return 100,100 end,
 getMeleeTooltipDamageRange=function(r)if r.type<=8 then return 100,100 end end,
 getEquippedAmmoRecordForTooltip=function()end,getAmmoTooltipDamageRange=function()end,
 core={magic={EFFECT_TYPE={Shield='shield'}}},
 baseCombat={getArmorRating=function()return 0 end},ARMOR_RATING_SLOTS=armorState.slots,
 mageArmorRuntime={getRating=function()return 40 end,specialPhysicalReduction=function()return 0 end},
 DAMAGE_REDUCTION_PER_AR=balance.combat.armorRating.damageReductionPerAR,
 MAX_DAMAGE_REDUCTION=balance.characterSheet.caps.physicalDamageReductionPercent/100,
 MAX_ARMOR_PENETRATION=balance.characterSheet.caps.armorPenetrationPercent/100,
 buildPenetrationInfo=function()return {finalPen=0}end,
 require=function(name)
  if name=='scripts.Requiem.explicit_skill_effects'then return explicit end
  if name=='scripts.Requiem.directional_melee'then return directions end
  return require(name)
 end},{__index=_G})
local function compile(code,result)local f=assert(loadstring(code..'\nreturn '..result));setfenv(f,env);return f()end
local attributes=compile(between(source,'local function getMeleeAttributeDamageData','local function resolveArmorRecord'),
 '{melee=getMeleeAttributeDamageData,ranged=getRangedAttributeDamageData,unarmed=getHandToHandFlatBonus}')
env.getMeleeAttributeDamageData=attributes.melee;env.getRangedAttributeDamageData=attributes.ranged
local normalize=compile(between(source,'local function normalizeMeleeDamage','getWeaponConditionMultiplier = function'),
 'normalizeMeleeDamage')
local failed=compile(between(source,'local function buildFailedMeleeContactInfo','local function sendConvertedContactSkillUse'),
 'buildFailedMeleeContactInfo')
env.getCurrentRequiemWeaponDamageRange=compile(between(source,'local function getCurrentRequiemWeaponDamageRange',
 'local function getCurrentRequiemMeleeAttackDamageValues'),'getCurrentRequiemWeaponDamageRange')
local display=compile(between(source,'local function getCurrentRequiemMeleeAttackDamageValues',
 'local function modifyInventoryExtenderDamageCell'),'getCurrentRequiemMeleeAttackDamageValues')
local families={axeDamage={7,8},longBladeDamage={1,2},spearDamage={6},bluntDamage={3,4,5}}
local familyForType={}
for key,types in pairs(families)do for _,kind in ipairs(types)do familyForType[kind]=key end end
for kind=0,8 do
 env.MELEE_DAMAGE_PROFILES[kind]={name='fixture'}
 env.WEAPON_PROFILES[kind]={skill='onehanded',subtype='fixture'}
end
for _,role in ipairs({Player,NPC})do actor.type=role
 for key,types in pairs(families)do
  clear();effect('meleeDamage',20);effect('shortBladeDamage',8);effect(key,15)
  for kind=0,8 do
   local expected=kind==0 and 1.08 or (familyForType[kind]==key and 1.35 or 1.20)
   near(attributes.melee(actor,kind),expected)
   local weapon={weapon=true,record={id='fixture:'..kind,type=kind}}
   local attack={attacker=actor,sourceType='melee',weapon=weapon,type=0,strength=1,
    successful=true,damage={health=100}}
   normalize(attack);near(attack.damage.health,100*expected)
   local n,p=display(weapon,weapon.record);near(n,100*expected)
   near(p,n*balance.combat.attackModes.powerDamageMultiplier)
   attack.successful=false;near(failed(attack).fullNormalizedRaw,n)
  end
  near(attributes.ranged(actor),1);near(attributes.unarmed(actor),0)
 end
 clear();for key in pairs(families)do effect(key,15)end
 for kind=1,8 do near(attributes.melee(actor,kind),1.15)end
 effect('handToHandDamage',5);effect('rangedDamage',15);effect('shortBladeDamage',15)
 near(attributes.unarmed(actor),5);near(attributes.ranged(actor),1.15);near(attributes.melee(actor,0),1.15)
 clear();near(attributes.melee(actor,7),1)
end

-- Real aggregate AR owner: fixed additions after coverage-weighted ordinary AR.
I.Combat.getEffectiveArmorRating=function(o)return o.rating end
env.getArmorRating=compile(between(source,'local function getArmorRating(actor','local function getRequiemDefenseDisplayStats'),
 'getArmorRating')
I.Combat.getArmorRating=env.getArmorRating
local defense=compile(between(source,'local function getRequiemDefenseDisplayStats','local function getAttackTypeName'),
 'getRequiemDefenseDisplayStats')
local predict=compile(between(source,'local function predictFinalPhysicalHealthDamage','local function awardDefensiveTrainingFromHit'),
 'predictFinalPhysicalHealthDamage')
for _,role in ipairs({Player,NPC})do actor.type=role
 for _,key in ipairs({'light','medium','heavy'})do
  clear();effect(key..'ArmorPerPiece',2);effect('unarmoredArmor',15)
  actor.effects.shield=20
  -- A zero-rated matching helmet still adds exactly2, never slotweight*.2.
  actor.equipment[slots.Helmet]={armor=true,class=key..'armor',rating=0}
  near(env.getArmorRating(actor),62)
  -- Nine occupied matching slots (including shield) add18, not2 and not20%.
  for _,entry in ipairs(armorState.slots)do actor.equipment[entry.slot]={armor=true,class=key..'armor',rating=100}end
  near(env.getArmorRating(actor),178)
  actor.equipment[slots.CarriedLeft]=nil;near(env.getArmorRating(actor),166)
  clear();effect(key..'ArmorPerPiece',2)
  for i,entry in ipairs(armorState.slots)do
   actor.equipment[entry.slot]={armor=true,class=({'lightarmor','mediumarmor','heavyarmor'})[(i-1)%3+1],rating=0}
  end
  near(env.getArmorRating(actor),46) --3 matching slots, regardless of coverage.
 end
 clear();effect('unarmoredArmor',15);actor.effects.shield=20
 near(env.getArmorRating(actor),75)
 actor.equipment[slots.Cuirass]={clothing=true};near(env.getArmorRating(actor),75)
 actor.equipment[slots.Helmet]={armor=true,recordId='req_ash_road_headwrap',rating=0,class='unarmored'}
 assert(not armorState.armored(actor))
 near(env.getArmorRating(actor),75)
 actor.equipment[slots.CarriedLeft]={armor=true,class='lightarmor',rating=0};near(env.getArmorRating(actor),60)
 actor.equipment[slots.CarriedLeft]=nil;near(env.getArmorRating(actor),75)
 effect('unarmoredArmor',0);near(env.getArmorRating(actor),60)
 -- Both character-sheet defense and existing damage prediction use that AR.
 effect('unarmoredArmor',15);near(defense(actor).armorRating,75)
 near(predict({damage={health=100}}),62.5)
 actor.effects.shield=1000;near(defense(actor).damageReductionPercent,80)
 near(predict({damage={health=100}}),20)
end

-- Composite source profiles enter both existing owners. Native aggregation is
-- modeled here; the separate LOAD model authenticates each resulting ENCH row.
local byRecord={}
for _,profile in ipairs(balance.enchantingMvp.sanguineArtifacts.profiles)do byRecord[profile.recordId]=profile end
local function wearProfile(id)
 actor.effects={}
 for _,e in ipairs(assert(byRecord[id]).effects)do
  local nativeId=e.key and assert(defs[e.key]).id or e.id
  actor.effects[nativeId]=(actor.effects[nativeId]or 0)+e.magnitude
 end
end
env.cfg=balance.combat.impact
env.armorWeightModel={getItemBreakdown=function(_,item)return{skillId=item.class,rawWeight=0}end}
local impact=compile('local M={}\n'..between(read('scripts/Requiem/impact_model.lua'),
 'local IMPACT_BODY_SLOTS','local function targetSizeMultiplier'),'M.calculateImpactResistance')
for _,role in ipairs({Player,NPC})do actor.type=role
 for _,profile in ipairs({{'sanguinebeltbalancedarmor','mediumarmor'}, {'sanguinebeltstolidarmor','heavyarmor'}})do
  for _,count in ipairs({0,1,4,8,9})do
   for _,mixed in ipairs({false,true})do
    clear();local matched=0
    for index,entry in ipairs(armorState.slots)do
     if index<=count then
      local class=mixed and index%2==0 and'lightarmor'or profile[2]
      actor.equipment[entry.slot]={armor=true,class=class,rating=0}
      if class==profile[2]then matched=matched+1 end
     end
    end
    actor.effects.shield=7
    local baseArmor=env.getArmorRating(actor);local baseImpact=impact(actor).resistance
    wearProfile(profile[1]);actor.effects.shield=7
    near(pure.effectMagnitude(actor,profile[2]=='mediumarmor'and'mediumArmorPerPiece'or'heavyArmorPerPiece'),2)
    near(env.getArmorRating(actor),baseArmor+2*matched)
    local result=impact(actor)
    near(result.externalResistance,.1);near(result.resistance,math.min(.75,baseImpact+.1))
    near(result.forceMultiplier,1-result.resistance)
    effect('impactResistance',80);near(impact(actor).resistance,.75)
    actor.effects={shield=7}
    near(env.getArmorRating(actor),baseArmor);near(impact(actor).resistance,baseImpact)
   end
  end
 end
end

-- The changed primary specialties retain their existing units and scope.
env.mini=balance.security.overhaul.minigame
env.valid=function(a)return a==actor end
local strain=compile(between(read('scripts/Requiem/security_lockpicking_global.lua'),
 'local function lockpickingPrecision','local function applyStrain'),'strainDamageRate')
env.tradeCfg=balance.economy.trade;env.pureBonuses=pure
local barter=compile(between(read('scripts/Requiem/economy_barter_probe.lua'),
 'local function fortifyBarterPercent','local function tradeFactor'),'fortifyBarterPercent')
local silver=false
env.cfg=balance.speechcraft;env.playerSkill=function()return 30 end
env.speechcraftPerks=function()return{silverTongue=silver}end
local speech=compile(between(read('scripts/Requiem/speechcraft.lua'),
 'local function effectiveDialogueSpeech','local function playerCombatThreat'),'effectiveDialogueSpeech')
local session={player=actor,tier=2,record={quality=1}}
clear();local baseStrain=strain(session)
for _,role in ipairs({Player,NPC})do actor.type=role
 wearProfile('sanguinelglovesafekeeping');near(strain(session),baseStrain*.7)
 effect('lockpickingPrecision',40);near(strain(session),baseStrain*.6)
 wearProfile('sanguineamuletenterprise');near(barter(),20)
 effect('barter',30);near(barter(),30)
 wearProfile('sanguineamuletglibspeech')
 for _,owned in ipairs({false,true})do
  silver=owned;local total,raw,skill,perk,bonus=speech()
  near(raw,30);near(skill,owned and 30 or 0);near(bonus,20);near(total,skill+perk+20)
 end
 clear();near(barter(),0);near(select(5,speech()),0);near(strain(session),baseStrain)
end

-- Horny Fist8 adds flat Health from either native resource input and receives the
-- same Power multiplier; it adds neither armed nor ranged damage.
env.UNARMED_REFERENCE_SKILL_EQUIVALENT=assert(tonumber(balance.combat.handToHand.referenceSkillEquivalent))
env.core.getGMST=function(id)return id=='fMinHandToHandMult'and .1 or .5 end
env.getHandToHandDamageForCharge=compile(between(source,'local function getHandToHandDamageForCharge',
 'local function normalizeHumanUnarmedDamage'),'getHandToHandDamageForCharge')
env.getHandToHandFlatBonus=attributes.unarmed;NPC.isWerewolf=function()return false end
env.UNARMED_HEALTH_DAMAGE_SCALE=assert(tonumber(balance.combat.handToHand.healthDamageScale))
env.UNARMED_FATIGUE_DAMAGE_SCALE=assert(tonumber(source:match('local UNARMED_FATIGUE_DAMAGE_SCALE = ([%d%.]+)')))
env.classifyMeleeAttack=compile(between(source,'local attackModeCfg = balance.combat.attackModes',
 'local function getActorAttribute'),'classifyMeleeAttack')
local normalizeUnarmed=compile(between(source,'local function isHumanUnarmedAttack','local function getHandToHandDamageForCharge')
 ..'\n'..between(source,'local function normalizeHumanUnarmedDamage','local function convertFailedUnarmedAttack'),'normalizeHumanUnarmedDamage')
local function punch(resource,power)
 local attack={attacker=actor,sourceType='melee',successful=true,strength=power and 1 or 0,damage={[resource]=100}}
 normalizeUnarmed(attack);near(attack.damage.fatigue,0);return attack.damage.health
end
for _,role in ipairs({Player,NPC})do actor.type=role
 for _,resource in ipairs({'health','fatigue'})do
  for _,power in ipairs({false,true})do
   clear();local baseline=punch(resource,power);near(baseline,punch('health',power))
   wearProfile('sanguinerglovehornyfist');near(attributes.unarmed(actor),8)
   near(punch(resource,power),baseline+(power and 12 or 8))
   for kind=0,8 do near(attributes.melee(actor,kind),1)end;near(attributes.ranged(actor),1)
   clear();near(punch(resource,power),baseline)
  end
 end
end

-- NPC native melee and unrelated ranged timers use the same existing owners.
local hook
I.AnimationController.addPlayBlendedAnimationHandler=function(fn)hook=fn end
I.AnimationController.addAnimationEndedHandler=function()end
I.AnimationController.addTextKeyHandler=function()end
package.loaded['openmw.animation']={}
package.loaded['scripts.Requiem.bow_enchantments']={ownsNpcContact=function()return false end}
package.loaded['scripts.Requiem.marksman_weapon_class']={classify=function()return 'heavy'end}
dofile('scripts/Requiem/ranged_handling.lua');assert(hook)
local function playback(kind,role,first,last)
 actor.type=role;actor.equipment[slots.CarriedRight]={weapon=true,record={type=kind}}
 local o={speed=1,startKey=first or 'chop start',stopKey=last or 'chop hit'}
 hook('weapononehand',o);return o.speed
end
clear();effect('attackSpeed',20);effect('attackSlow',25);effect('shortBladeAttackSpeed',10)
near(playback(0,NPC),1.3*.75);near(playback(1,NPC),1.2*.75);near(playback(0,Player),1)
local before=playback(W.MarksmanBow,NPC,'shoot start','shoot max attack')
effect('shortBladeAttackSpeed',0);near(playback(W.MarksmanBow,NPC,'shoot start','shoot max attack'),before)
effect('shortBladeAttackSpeed',10)
local stamina=read('scripts/Requiem/combat_stamina.lua')
env.cfg=balance.combat.attackStamina;env.marksmanStatus=function()return {}end
local drawSeconds=compile(between(stamina,'local function rangedFullDrawSeconds','local function rangedInitialCosts'),
 'rangedFullDrawSeconds')
local profile={rangedKind='bow',rangedClass='heavy'}
local seconds=drawSeconds(profile);effect('shortBladeAttackSpeed',0);near(drawSeconds(profile),seconds)
report('PASS Sanguine combat bonuses: actual profiles/pure/owners PlayerNPC; unchanged fixed2/full18 matching/mixed/shield AR plus independent Impact10/cap75/removal; Precision30 strain, Barter20/Speech20 scope; HornyFist8 Normal/Power Health-only from either native resource input and armed/ranged isolation; family damage/prediction/display/unarmored15/ShortBlade speed and bow stamina preserved')
