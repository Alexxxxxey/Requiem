-- Exercise the real LOAD registrar, without mocking its transport decision.
-- Payload/charge facts survive conversion; contact execution is tested elsewhere.
local balance=require('scripts.Requiem.balance_config')
local original=require('scripts.Requiem.melee_on_strike_sources')
local function copy(v)
 if type(v)~='table'then return v end
 local out={};for k,x in pairs(v)do out[k]=copy(x)end;return out
end
local function equal(a,b)
 if type(a)~=type(b)then return false end
 if type(a)~='table'then return a==b end
 for k,v in pairs(a)do if not equal(v,b[k])then return false end end
 for k in pairs(b)do if a[k]==nil then return false end end
 return true
end
local file=assert(io.open('scripts/Requiem/content.lua'))
local text=file:read('*a');file:close()
local body=assert(text:match('(local function registerSupernaturalWeaponEffects.-)\nlocal function registerDaedraControlSpells'))
local templates={}
for _,id in ipairs({'firedamage','frostdamage','shockdamage','damagehealth','restorehealth',
 'dispel','demoralizecreature','demoralizehumanoid','soultrap','absorbmagicka','absorbfatigue'})do
 templates[id]={id=id,hasDuration=true,hasMagnitude=true,baseCost=7}
end
local speedId=balance.pureBonuses.effects.attackSpeed.id
templates[speedId]={id=speedId,hasDuration=false,hasMagnitude=true,baseCost=7}
local sourceRecords={}
for _,p in ipairs(original.profiles)do
 assert(not sourceRecords[p.enchantmentId])
 if sourceRecords[p.sourceEnchantmentId]then
  assert(equal(sourceRecords[p.sourceEnchantmentId].effects,p.effects),'shared source metadata disagrees')
 else
  sourceRecords[p.sourceEnchantmentId]={type=1,isAutocalc=p.isAutocalc,charge=p.charge,cost=p.cost,effects=copy(p.effects)}
 end
 for _,effect in ipairs(p.effects)do
  templates[effect.id]=templates[effect.id]or{id=effect.id,baseCost=7,hasMagnitude=true,hasDuration=true}
 end
end
local mercy=assert(balance.staffTest.bitterMercy)
sourceRecords[mercy.enchantmentId]={type=2,isAutocalc=false,charge=1500,cost=3,
 effects={{id='requiem_bitter_mercy_selector',range=0,duration=0,area=0}}}
local activationBefore=copy(sourceRecords[mercy.enchantmentId])
local originals=copy(sourceRecords)
local beforeTemplates=copy(templates)
local gmst={fEffectCostMult=1.25,iMagicItemChargeStrike=10,iMagicItemChargeUse=5}
local content={gameSettings={records=gmst},magicEffects={records=templates},enchantments={TYPE={CastOnStrike=1,CastOnUse=2,ConstantEffect=3},records=sourceRecords},
 spells={records={},TYPE={Spell=1}},RANGE={Self=0,Touch=1,Target=2}}
local run=assert(loadstring(body..'\nreturn registerSupernaturalWeaponEffects'))
setfenv(run,setmetatable({balance=balance,content=content,LPreferred=function(key)return key end},{__index=_G}))
run()()
local managed={}
local function verify(p,effects)
 -- Independent original Strike oracle: private Use records must materialize
 -- this pool, while their immutable original source still stores raw ENDT.
 local cost,charge=p.cost,p.charge
 if p.isAutocalc then
  cost=0
  for _,row in ipairs(p.effects)do
   local native=assert(templates[row.id])
   local magnitude=native.hasMagnitude and (row.magnitudeMin+row.magnitudeMax)/2 or 1
   local duration=native.hasDuration and row.duration or 1
   if not native.isAppliedOnce then duration=math.max(duration,1)end
   local subtotal=math.max(0,(magnitude*duration/10+row.area/20)*native.baseCost*gmst.fEffectCostMult)
   cost=cost+subtotal*(row.range==2 and 1.5 or 1)
  end
  charge=math.floor(cost+.5)*gmst.iMagicItemChargeStrike
 end
 assert(not managed[p.recordId]and not managed[p.enchantmentId],p.recordId)
 managed[p.recordId]=true;managed[p.enchantmentId]=true
 local visible=assert(content.enchantments.records[p.enchantmentId],p.recordId)
 assert(visible.type==2 and visible.isAutocalc==false and #visible.effects==0,
  p.recordId..' advertises an NPC-use effect')
 assert(visible.charge==charge and visible.cost==math.floor(cost))
 local payloadId=p.enchantmentId..'_payload'
 assert(not managed[payloadId]);managed[payloadId]=true
 local actual=assert(content.enchantments.records[payloadId],payloadId)
 assert(actual.type==2,'native strike still owns '..p.recordId)
 assert(actual.charge==charge and actual.cost==math.floor(cost) and actual.isAutocalc==false,
  p.recordId..' original Strike pool/native integer quote changed')
 assert(equal(actual.effects,effects),p.recordId..' real effect rows changed')
 for _,effect in ipairs(actual.effects)do assert(effect.id~='reflect','native Reflect enrolled')end
end
local count=0
for _,p in ipairs(balance.enchantingMvp.elementalMelee.profiles)do
 verify(p,{{id=p.element,range=1,area=0,duration=1,magnitudeMin=p.damage,magnitudeMax=p.damage}},false)
 count=count+1
end
assert(count==111)
for _,p in ipairs(balance.enchantingMvp.standardMelee.profiles)do
 local effects={}
 for _,effect in ipairs(p.effects)do effects[#effects+1]={id=effect.id,range=1,area=0,
  duration=effect.duration or balance.enchantingMvp.standardMelee.durationSeconds,
  magnitudeMin=effect.magnitude,magnitudeMax=effect.magnitude}end
 verify(p,effects,false);count=count+1
end
assert(count==163)
local molag=balance.enchantingMvp.weaponOnStrike.molagBal
verify(molag,{{id='soultrap',range=1,area=0,duration=3,magnitudeMin=1,magnitudeMax=1},
 {id='absorbmagicka',range=1,area=0,duration=1,magnitudeMin=25,magnitudeMax=25},
 {id='absorbfatigue',range=1,area=0,duration=1,magnitudeMin=25,magnitudeMax=25}},false)
count=count+1;assert(count==164 and #original.profiles==67)
local museums,autocalc,selfEffects,areaEffects,attributes,skills=0,0,0,0,0,0
for _,p in ipairs(original.profiles)do
 verify(p,p.effects,p.isAutocalc);count=count+1
 assert(p.enchantmentId:match('^requiem_contact_')and p.enchantmentId~=p.sourceEnchantmentId)
 if p.recordId:match('_x$')then museums=museums+1 end
 if p.isAutocalc then autocalc=autocalc+1 end
 for _,effect in ipairs(p.effects)do
  if effect.range==0 then selfEffects=selfEffects+1 end
  if effect.area>0 then areaEffects=areaEffects+1 end
  if effect.affectedAttribute then attributes=attributes+1 end
  if effect.affectedSkill then skills=skills+1 end
 end
end
assert(count==231 and museums==8 and autocalc==40)
assert(selfEffects>0 and areaEffects>0 and attributes>0 and skills>0,'original mixed payload coverage missing')
for id,record in pairs(originals)do assert(equal(content.enchantments.records[id],record),'shared native ENCH changed: '..id)end
for id,record in pairs(beforeTemplates)do assert(equal(content.magicEffects.records[id],record),'native effect mutated: '..id)end
for _,p in ipairs(balance.enchantingMvp.constantMelee.profiles)do
 local enchant=assert(content.enchantments.records[p.enchantmentId])
 assert(enchant.type==3 and enchant.charge==0 and enchant.cost==0)
 assert(#enchant.effects==1 and enchant.effects[1].id==speedId and enchant.effects[1].range==0)
end
for _,key in ipairs({'bonebiter','auriel'})do
 local p=balance.enchantingMvp.bowOnStrike[key]
 assert(content.enchantments.records[p.enchantmentId].type==1,'ranged transport changed: '..key)
end
for _,key in ipairs({'goldbrand','eltonbrand','razor'})do
 local p=balance.enchantingMvp.weaponOnStrike[key]
 local enchant=assert(content.enchantments.records[p.enchantmentId])
 assert(enchant.type==2 and enchant.isAutocalc==false and #enchant.effects==0,
  key..' held selector advertises an inert effect')
 assert(enchant.charge==p.charge and enchant.cost==p.cost)
 assert(content.magicEffects.records[p.effectId],'Keep the private effect identity declaration')
end
assert(balance.enchantingMvp.weaponOnStrike.scourge.hybridActivation==true)
-- Independent reviewed balance oracle. Original source/payload records above
-- remain unchanged; only the new private identities are linked by the builder.
local reviewedExpected={
 trueflame={'nerevarblade_01_flame',1000,10,{'firedamage',1,40}},
 hopesfire={'sword of almalexia',1000,10,{'shockdamage',1,40}},
 aevar={'bm_mace_aevar_uni',1000,10,{'frostdamage',1,30},{'damagefatigue',1,20}},
 veloth={'daedric warhammer_ttgd',1200,12,{'firedamage',1,25},{'requiem_turn_undead_weapon',1,20}},
 felms={'cleaverstfelms',1000,10,{'absorbmagicka',1,25}},
 magebane={'glass claymore_magebane',1000,10,{'damagemagicka',1,60}},
 crescent={'daedric_crescent_unique',0,0,{'requiem_fortify_two_handed_armor_penetration',0,25}},
 skullcrusher={'warhammer_crusher_unique',0,0,{'requiem_fortify_attack_speed',0,15}},
 umbra={'longsword_umbra_unique',1200,12,{'soultrap',15,1},{'absorbhealth',1,15}},
 stendarr={'stendar_hammer_unique',1500,15,{'damagefatigue',1,50},{'requiem_turn_undead_weapon',1,20}},
 bitterMercy={'spear_mercy_unique',1500,10,{'shockdamage',1,30}},
 shimsil={'we_shimsil',800,8,{'frostdamage',1,20}},
 illkurok={'we_illkurok',1000,10,{'shockdamage',1,25}},
 stormforge={'we_stormforge',1000,10,{'shockdamage',1,30}},
 conoon={'conoon_chodala_axe_unique',1000,10,{'firedamage',1,25}},
 spiritSpear={"airan_ahhe's_spirit_spear_uniq",1000,10,{'frostdamage',1,25}},
 widowmaker={'widowmaker_unique',1000,10,{'firedamage',1,30}},
 temreki={'we_temreki',1200,12,{'soultrap',15,1},{'absorbfatigue',1,25}},
 blackHands={'daedric dagger_mtas',1200,12,{'absorbhealth',1,15},{'requiem_slow_movement',3,20}},
 aneTeria={'ane_teria_mace_unique',1000,10,{'requiem_slow_movement',5,20},{'requiem_slow_attacks',5,15}},
 queenBats={'axe_queen_of_bats_unique',1000,10,{'absorbhealth',1,20}},
 bipolar={'bipolar blade',1000,10},
 slurring={'mace of slurring',1000,10,{'damagemagicka',1,40}},
 hunterspear={'bm_hunterspear_unique',0,0},
 snowPrince={'steel spear snow prince',1000,10,{'frostdamage',1,35}},
 heartfang={'bm_axe_heartfang_unique',1000,10,{'frostdamage',1,40}},
 gravedigger={'gravedigger',1200,12,{'absorbhealth',1,20},{'damagefatigue',1,30}},
 stormfang={'nordic claymore_stormfang',1000,10,{'shockdamage',1,35}},
 rammekald={'warhammer_rammekald_unique',1000,10,{'frostdamage',1,30},{'damagefatigue',1,20}},
 frostgore={'bm frostgore',1000,10,{'frostdamage',1,25}},
 lightofday={'lightofday_unique',1200,12,{'firedamage',1,25},{'requiem_turn_undead_weapon',1,30}},
 bloodskal={'bm_nordic_silver_lgswd_bloodska',1000,10,{'frostdamage',1,35}},
 seasplitter={'bm_saber_seasplitter',1000,10,{'damagefatigue',1,40}},
 kingsOath={"king's_oath",1200,12,{'firedamage',1,40},{'damagefatigue',1,30}},
 kingsOathPc={"king's_oath_pc",1200,12,{'firedamage',1,40},{'damagefatigue',1,30}},
 symmachus={'glass dagger_symmachus_unique',0,0,{'requiem_fortify_attack_speed',0,15},{'resistmagicka',0,10}},
 blessedSpear={'ebony spear_blessed_unique',1000,10,{'requiem_turn_undead_weapon',1,30}},
 fury={'fury',0,0,{'requiem_fortify_attack_speed',0,10}},
 greed={'greed',1000,10,{'absorbmagicka',1,25}},
 airanAmmu={'war_axe_airan_ammu',1000,10,{'firedamage',1,25}},
 hunterAxe={'bm_hunter_battleaxe_unique',0,0,{'requiem_fortify_two_handed_armor_penetration',0,25}},
 sunder={'sunder',1200,12,{'shockdamage',1,40}},
 keening={'keening',0,0,{'requiem_fortify_attack_speed',0,20},{'requiem_fortify_max_magicka',0,50}},
 fork={'fork_horripilation_unique',0,0},
 solvistapp={'solvistapp',1200,12,{'frostdamage',1,30},{'requiem_slow_movement',3,20}},
 agustas={'claymore_agustas',1200,12,{'damagefatigue',1,40},{'requiem_slow_attacks',5,15}},
 windAhaz={'wind of ahaz',0,0,{'requiem_fortify_movement_speed',0,10},{'requiem_fortify_attack_speed',0,10}},
 clutterbane={'clutterbane',1000,10,{'absorbfatigue',1,30}},
 racerbeak={'racerbeak',1000,10,{'damagefatigue',1,25}},
 karpal={"karpal's friend",1000,10,{'damagefatigue',1,35}},
 dagothDagger={'dagoth dagger',1200,12,{'absorbhealth',1,15},{'absorbfatigue',1,20}},
 adamantiumWounds={'adamantium_shortsword_db',1000,10,{'damagefatigue',1,40}},
 shadowsting={'bm_ebonylongsword_s',1200,12,{'absorbhealth',1,20},{'requiem_slow_movement',3,20}},
 stalhrimFlame={'bm ice longsword_fg_unique',1000,10,{'firedamage',1,35}},
 herScimitar={'ebony scimitar_her',1200,12,{'frostdamage',1,30},{'damagefatigue',1,30}},
 soscean={'ebony shortsword_soscean',0,0,{'requiem_fortify_one_handed_armor_penetration',0,20}},
 elanande={'ebony war axe_elanande',1000,10,{'firedamage',1,25}},
 suldreni={'dwarven mace_salandas',1000,10},
 severio={'imperial shortsword severio',1000,10,{'firedamage',1,25}},
 clanblade={'bm nordic silver longsword_cft',1000,10,{'frostdamage',1,30}},
 uvenim={'silver spear_uvenim',1000,10,{'requiem_turn_undead_weapon',1,20}},
 bloodAxe={'bm reaver battle axe',1200,12,{'absorbhealth',1,20},{'damagefatigue',1,30}},
 winterwound={'bm winterwound dagger',1200,12,{'frostdamage',1,30},{'requiem_slow_movement',3,20}},
 judgementDagger={'dagger of judgement',1000,10,{'damagefatigue',1,30}},
 flawedJinksword={'dwe_jinksword_curse_unique',1000,10,{'damagefatigue',1,40}},
 velothMalison={'ebony spear_hrce_unique',1200,12,{'firedamage',1,30},{'damagefatigue',1,20}},
 erudDanSpear={'erur_dan_spear_unique',1000,10,{'damagefatigue',1,30}},
 ancientSilverDagger={'silver dagger_hanin cursed',1000,10,{'damagefatigue',1,30}},
 barDagger={'daedric dagger_bar',1000,10,{'firedamage',1,40}},
 trackerSword={'bm nordic_longsword_tracker',1000,10,{'frostdamage',1,30}},
 spuriusAxe={'bm nordic silver axe_spurius',1000,10,{'damagefatigue',1,40}},
 berserkerAxe={'bm nordic silver axe_ber',1000,10,{'firedamage',1,25}},
 berserkerBattleaxe={'bm nordic silver battleaxe_ber',1000,10,{'firedamage',1,35}},
 berserkerClaymore={'bm nordic silver claymore_ber',1000,10,{'firedamage',1,35}},
 berserkerLongsword={'bm nordic silver longsword_ber',1000,10,{'firedamage',1,25}},
 soulDrinker={'daedric dagger_soultrap',1200,12,{'soultrap',15,1},{'absorbmagicka',1,25}},
 dwemerSoulAxe={'dwarven axe_soultrap',1200,12,{'soultrap',15,1},{'absorbfatigue',1,25}},
 bthuangthScythe={'dwarven halberd_soultrap',1200,12,{'soultrap',15,1},{'damagemagicka',1,40}},
 silverFatigueAxe={'silver axe of paralysis',1000,10,{'damagefatigue',1,35}},
 silverFatigueStaff={'silver staff of paralysis',1000,10,{'damagefatigue',1,30}},
 silverFatigueSword={'silver sword of paralysis',1000,10,{'damagefatigue',1,30}},
}
local reviewed=assert(balance.enchantingMvp.reviewedUniqueMelee)
assert(#reviewed.profiles==81 and reviewed.testGrantCount==1)
local contacts,constants,physicalSources=0,0,0
for _,p in ipairs(reviewed.profiles)do
 local expected=assert(reviewedExpected[p.key],p.key)
 assert(p.recordId==expected[1] and p.charge==expected[2] and p.cost==expected[3])
 if p.key=='adamantiumWounds' or p.key=='herScimitar' or p.key=='winterwound' or p.key=='trackerSword'
  or p.key:match('^berserker') or p.key:match('^silverFatigue') then
  assert(p.disenchantable==true and p.reason=='reviewed-standard-weapon')
 else
  local reason=({soulDrinker='quest-item',dwemerSoulAxe='special-unique',bthuangthScythe='special-unique'})[p.key]
  assert(p.disenchantable==false and p.reason==(reason or 'reviewed-unique-weapon'))
 end
 local suffix=({judgementDagger='judgement',barDagger='daedric_bite',soulDrinker='souldrinker'})[p.key]
  or p.key:gsub('%u',function(c)return'_'..c:lower()end)
 assert(reviewed.byKey[p.key]==p and p.enchantmentId=='requiem_unique_'..suffix..'_en')
 local isConstant=p.key=='crescent' or p.key=='skullcrusher' or p.key=='symmachus'
  or p.key=='fury' or p.key=='hunterAxe' or p.key=='keening' or p.key=='fork' or p.key=='windAhaz' or p.key=='soscean'
 local isPhysical=p.key=='hunterspear'
 local visible=assert(content.enchantments.records[p.enchantmentId])
 local actual=visible
 if isConstant or isPhysical then
  if isPhysical then
   physicalSources=physicalSources+1
   assert(p.trigger=='physical' and #visible.effects==0,'intrinsic Impact advertised native magic')
  else constants=constants+1;assert(p.trigger=='constant')end
  assert(visible.type==3 and visible.charge==0 and visible.cost==0)
  assert(not content.enchantments.records[p.enchantmentId..'_payload'],'constant gained paid contact')
 else
  contacts=contacts+1
  assert(p.trigger=='on_strike' and visible.type==2)
  if p.hybridActivation then
   assert(p.key=='bitterMercy' and equal(visible,activationBefore),'contact overwrote held activation')
  else assert(#visible.effects==0)end
  actual=assert(content.enchantments.records[p.enchantmentId..'_payload'])
  assert(actual.type==2 and actual.isAutocalc==false)
 end
 assert(visible.charge==expected[2] and visible.cost==(p.hybridActivation and 3 or expected[3]))
 assert(actual.charge==expected[2] and actual.cost==expected[3])
 assert(#actual.effects==#expected-3)
 for index,row in ipairs(actual.effects)do
  local exp=expected[index+3]
  assert(row.id==exp[1] and row.duration==exp[2] and row.magnitudeMin==exp[3] and row.magnitudeMax==exp[3])
  assert(row.area==0 and row.range==(isConstant and 0 or 1))
 end
end
assert(contacts==71 and constants==9 and physicalSources==1)
assert(reviewed.byKey.skullcrusher.weight==1.0)
assert(balance.economy.weaponUniqueBalance.overrides.warhammer_crusher_unique.weight==1.0)
assert(reviewed.byKey.magebane.passive.effectId=='resistmagicka' and reviewed.byKey.magebane.passive.magnitude==15)
local bipolar=reviewed.byKey.bipolar
assert(#bipolar.effects==0 and bipolar.descriptionKey=='BipolarEnchantDescription')
assert(bipolar.mentalSequence.power==30 and bipolar.mentalSequence.fearDurationSeconds==15
 and bipolar.mentalSequence.courageDurationSeconds==15)
assert(#content.enchantments.records[bipolar.enchantmentId..'_payload'].effects==0,'Bipolar advertised native Fear/Rally')
local suldreni=reviewed.byKey.suldreni
assert(#suldreni.effects==0 and suldreni.descriptionKey=='SuldreniEnchantDescription')
assert(suldreni.mentalControl.kind=='frenzy' and suldreni.mentalControl.power==30
 and suldreni.mentalControl.durationSeconds==5)
assert(#content.enchantments.records[suldreni.enchantmentId..'_payload'].effects==0,
 'Suldreni advertised a second native Frenzy transport')
assert(reviewed.byKey.soscean.penetratingAttack==nil,'Soscean must keep ordinary short-blade Thrust AP')
assert(reviewed.byKey.adamantiumWounds.teaches=='damage_stamina'
 and equal(reviewed.byKey.herScimitar.teaches,{'frost_damage','damage_stamina'}))
assert(reviewed.byKey.winterwound.teaches=='frost_damage' and reviewed.byKey.trackerSword.teaches=='frost_damage',
 'Ordinary witch/tracker sources must teach only the standard Frost archetype')
local hunter=reviewed.byKey.hunterspear
local impact=balance.combat.impact.artifactWeapons
assert(impact.hunterspear.recordId==hunter.recordId and impact.hunterspear.descriptionKey=='HunterSpearImpactDescription')
assert(impact.hunterspear.staggerForceMultiplier==impact.volendrung.staggerForceMultiplier
 and impact.hunterspear.knockdownForceMultiplier==impact.volendrung.knockdownForceMultiplier)
assert(impact.sunder.recordId==reviewed.byKey.sunder.recordId and impact.sunder.descriptionKey=='SunderImpactDescription')
assert(impact.sunder.staggerForceMultiplier==impact.volendrung.staggerForceMultiplier
 and impact.sunder.knockdownForceMultiplier==impact.volendrung.knockdownForceMultiplier)
assert(#reviewed.byKey.fork.effects==0 and reviewed.byKey.fork.passive==nil,
 'Fork must carry neither a native magic payload nor an owned equipped curse')
assert(equal(reviewed.byKey.kingsOath.effects,reviewed.byKey.kingsOathPc.effects)
 and reviewed.byKey.kingsOath.enchantmentId~=reviewed.byKey.kingsOathPc.enchantmentId)
assert(reviewed.byKey.bloodskal.sourceWeaponType==1,'Bloodskal changed to a different native construction')
assert(reviewed.byKey.hunterAxe.penetratingAttack==nil,'Hunter axe must retain its native family AP direction')
assert(reviewed.byKey.symmachus.passive==nil,'Symmachus must use its native constant MR row exactly once')
-- Exercise the actual held marker registrar in both LOAD orders. It exclusively
-- owns the activation ENCH, while contact retains a distinct cost10 payload.
local loadedContent,loadedCore,loadedProfiles=package.loaded['openmw.content'],package.loaded['openmw.core'],
 package.loaded['scripts.Requiem.staff_profiles']
package.loaded['openmw.content']=content
package.loaded['openmw.core']={l10n=function()return function(key)return key end end}
package.loaded['scripts.Requiem.staff_profiles']={all=function()return{mercy}end,descriptionParams=function()return{}end}
local staff=assert(loadfile('scripts/Requiem/staff_test_content.lua'))()
staff.engineHandlers.onContentFilesLoaded()
assert(equal(content.enchantments.records[mercy.enchantmentId],activationBefore))
run()()
assert(equal(content.enchantments.records[mercy.enchantmentId],activationBefore),'late contact LOAD replaced activation')
content.enchantments.records[mercy.enchantmentId]=nil
run()()
assert(content.enchantments.records[mercy.enchantmentId]==nil,'early contact LOAD authored a hybrid held selector')
assert(content.enchantments.records[mercy.enchantmentId..'_payload'].cost==10)
staff.engineHandlers.onContentFilesLoaded()
assert(equal(content.enchantments.records[mercy.enchantmentId],activationBefore),'late staff LOAD lost activation quote')
package.loaded['openmw.content'],package.loaded['openmw.core'],package.loaded['scripts.Requiem.staff_profiles']=
 loadedContent,loadedCore,loadedProfiles
print('PASS actual LOAD:231 immutable original selector/payload pairs;81 reviewed sources/80 weapons use71 paid contacts+9 constants+1 physical; finalten exactFire/SilverFatigue/Soultrap15first+resources with11learning exceptions; prior payloads retained except removed Fork Silence; mental payloads empty; Mercy both LOAD orders')
return {content=content,balance=balance}
