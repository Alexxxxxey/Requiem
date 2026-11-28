-- Actual LOAD, source/charge/contact/learning owners and the common AP consumer.
-- Native effect execution/equipment aggregation are represented by public-API
-- shaped fixtures; this model does not establish OpenMW gameplay.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function copy(t)if type(t)~='table'then return t end;local r={};for k,v in pairs(t)do r[k]=copy(v)end;return r end
local function equal(a,b)
 if type(a)~=type(b)then return false end;if type(a)~='table'then return a==b end
 for k,v in pairs(a)do if not equal(v,b[k])then return false end end
 for k in pairs(b)do if a[k]==nil then return false end end;return true
end
local function near(a,b)assert(math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b))end
local balance=require('scripts.Requiem.balance_config')
local cfg=assert(balance.enchantingMvp.reviewedUniqueMelee)
local expected={
 trueflame={'nerevarblade_01_flame',1,1000,10,{{'firedamage',40,1}}},
 hopesfire={'sword of almalexia',1,1000,10,{{'shockdamage',40,1}}},
 aevar={'bm_mace_aevar_uni',3,1000,10,{{'frostdamage',30,1},{'damagefatigue',20,1}}},
 veloth={'daedric warhammer_ttgd',4,1200,12,{{'firedamage',25,1},{'requiem_turn_undead_weapon',20,1}}},
 felms={'cleaverstfelms',7,1000,10,{{'absorbmagicka',25,1}}},
 magebane={'glass claymore_magebane',2,1000,10,{{'damagemagicka',60,1}}},
 crescent={'daedric_crescent_unique',2,0,0,{{'requiem_fortify_two_handed_armor_penetration',25,0}}},
 skullcrusher={'warhammer_crusher_unique',3,0,0,{{'requiem_fortify_attack_speed',15,0}}},
 umbra={'longsword_umbra_unique',2,1200,12,{{'soultrap',1,15},{'absorbhealth',15,1}}},
 stendarr={'stendar_hammer_unique',4,1500,15,{{'damagefatigue',50,1},{'requiem_turn_undead_weapon',20,1}}},
 bitterMercy={'spear_mercy_unique',6,1500,10,{{'shockdamage',30,1}},'bitter_mercy'},
 shimsil={'we_shimsil',0,800,8,{{'frostdamage',20,1}}},
 illkurok={'we_illkurok',6,1000,10,{{'shockdamage',25,1}}},
 stormforge={'we_stormforge',6,1000,10,{{'shockdamage',30,1}}},
 conoon={'conoon_chodala_axe_unique',7,1000,10,{{'firedamage',25,1}}},
 spiritSpear={"airan_ahhe's_spirit_spear_uniq",6,1000,10,{{'frostdamage',25,1}},'spirit_spear'},
 widowmaker={'widowmaker_unique',8,1000,10,{{'firedamage',30,1}}},
 temreki={'we_temreki',2,1200,12,{{'soultrap',1,15},{'absorbfatigue',25,1}}},
 blackHands={'daedric dagger_mtas',0,1200,12,{{'absorbhealth',15,1},{'requiem_slow_movement',20,3}},'black_hands'},
 aneTeria={'ane_teria_mace_unique',3,1000,10,{{'requiem_slow_movement',20,5},{'requiem_slow_attacks',15,5}},'ane_teria'},
 queenBats={'axe_queen_of_bats_unique',8,1000,10,{{'absorbhealth',20,1}},'queen_bats'},
 slurring={'mace of slurring',3,1000,10,{{'damagemagicka',40,1}}},
 snowPrince={'steel spear snow prince',6,1000,10,{{'frostdamage',35,1}},'snow_prince'},
 heartfang={'bm_axe_heartfang_unique',8,1000,10,{{'frostdamage',40,1}}},
 gravedigger={'gravedigger',2,1200,12,{{'absorbhealth',20,1},{'damagefatigue',30,1}}},
 stormfang={'nordic claymore_stormfang',2,1000,10,{{'shockdamage',35,1}}},
 rammekald={'warhammer_rammekald_unique',4,1000,10,{{'frostdamage',30,1},{'damagefatigue',20,1}}},
 frostgore={'bm frostgore',0,1000,10,{{'frostdamage',25,1}}},
 hunterspear={'bm_hunterspear_unique',6,0,0,{}},
 bipolar={'bipolar blade',2,1000,10,{}},
 lightofday={'lightofday_unique',3,1200,12,{{'firedamage',25,1},{'requiem_turn_undead_weapon',30,1}}},
 bloodskal={'bm_nordic_silver_lgswd_bloodska',1,1000,10,{{'frostdamage',35,1}}},
 seasplitter={'bm_saber_seasplitter',1,1000,10,{{'damagefatigue',40,1}}},
 kingsOath={"king's_oath",2,1200,12,{{'firedamage',40,1},{'damagefatigue',30,1}},'kings_oath'},
 kingsOathPc={"king's_oath_pc",2,1200,12,{{'firedamage',40,1},{'damagefatigue',30,1}},'kings_oath_pc'},
 symmachus={'glass dagger_symmachus_unique',0,0,0,{{'requiem_fortify_attack_speed',15,0},{'resistmagicka',10,0}}},
 blessedSpear={'ebony spear_blessed_unique',6,1000,10,{{'requiem_turn_undead_weapon',30,1}},'blessed_spear'},
 fury={'fury',2,0,0,{{'requiem_fortify_attack_speed',10,0}}},
 greed={'greed',6,1000,10,{{'absorbmagicka',25,1}}},
 airanAmmu={'war_axe_airan_ammu',7,1000,10,{{'firedamage',25,1}},'airan_ammu'},
 hunterAxe={'bm_hunter_battleaxe_unique',8,0,0,{{'requiem_fortify_two_handed_armor_penetration',25,0}},'hunter_axe'},
 sunder={'sunder',3,1200,12,{{'shockdamage',40,1}}},
 keening={'keening',0,0,0,{{'requiem_fortify_attack_speed',20,0},{'requiem_fortify_max_magicka',50,0}}},
 fork={'fork_horripilation_unique',0,0,0,{}},
 solvistapp={'solvistapp',1,1200,12,{{'frostdamage',30,1},{'requiem_slow_movement',20,3}}},
 agustas={'claymore_agustas',2,1200,12,{{'damagefatigue',40,1},{'requiem_slow_attacks',15,5}}},
 windAhaz={'wind of ahaz',7,0,0,{{'requiem_fortify_movement_speed',10,0},{'requiem_fortify_attack_speed',10,0}},'wind_ahaz'},
 clutterbane={'clutterbane',3,1000,10,{{'absorbfatigue',30,1}}},
 racerbeak={'racerbeak',0,1000,10,{{'damagefatigue',25,1}}},
 karpal={"karpal's friend",7,1000,10,{{'damagefatigue',35,1}}},
 dagothDagger={'dagoth dagger',0,1200,12,{{'absorbhealth',15,1},{'absorbfatigue',20,1}},'dagoth_dagger'},
 adamantiumWounds={'adamantium_shortsword_db',0,1000,10,{{'damagefatigue',40,1}},'adamantium_wounds'},
 shadowsting={'bm_ebonylongsword_s',1,1200,12,{{'absorbhealth',20,1},{'requiem_slow_movement',20,3}}},
 stalhrimFlame={'bm ice longsword_fg_unique',1,1000,10,{{'firedamage',35,1}},'stalhrim_flame'},
 herScimitar={'ebony scimitar_her',1,1200,12,{{'frostdamage',30,1},{'damagefatigue',30,1}},'her_scimitar'},
 soscean={'ebony shortsword_soscean',0,0,0,{{'requiem_fortify_one_handed_armor_penetration',20,0}}},
 elanande={'ebony war axe_elanande',7,1000,10,{{'firedamage',25,1}}},
 suldreni={'dwarven mace_salandas',3,1000,10,{}},
 severio={'imperial shortsword severio',0,1000,10,{{'firedamage',25,1}}},
 clanblade={'bm nordic silver longsword_cft',1,1000,10,{{'frostdamage',30,1}}},
 uvenim={'silver spear_uvenim',6,1000,10,{{'requiem_turn_undead_weapon',20,1}}},
 bloodAxe={'bm reaver battle axe',8,1200,12,{{'absorbhealth',20,1},{'damagefatigue',30,1}},'blood_axe'},
 winterwound={'bm winterwound dagger',0,1200,12,{{'frostdamage',30,1},{'requiem_slow_movement',20,3}}},
 judgementDagger={'dagger of judgement',0,1000,10,{{'damagefatigue',30,1}},'judgement'},
 flawedJinksword={'dwe_jinksword_curse_unique',0,1000,10,{{'damagefatigue',40,1}},'flawed_jinksword'},
 velothMalison={'ebony spear_hrce_unique',6,1200,12,{{'firedamage',30,1},{'damagefatigue',20,1}},'veloth_malison'},
 erudDanSpear={'erur_dan_spear_unique',6,1000,10,{{'damagefatigue',30,1}},'erud_dan_spear'},
 ancientSilverDagger={'silver dagger_hanin cursed',0,1000,10,{{'damagefatigue',30,1}},'ancient_silver_dagger'},
 barDagger={'daedric dagger_bar',0,1000,10,{{'firedamage',40,1}},'daedric_bite'},
 trackerSword={'bm nordic_longsword_tracker',1,1000,10,{{'frostdamage',30,1}},'tracker_sword'},
 spuriusAxe={'bm nordic silver axe_spurius',7,1000,10,{{'damagefatigue',40,1}},'spurius_axe'},
 berserkerAxe={'bm nordic silver axe_ber',7,1000,10,{{'firedamage',25,1}},'berserker_axe'},
 berserkerBattleaxe={'bm nordic silver battleaxe_ber',8,1000,10,{{'firedamage',35,1}},'berserker_battleaxe'},
 berserkerClaymore={'bm nordic silver claymore_ber',2,1000,10,{{'firedamage',35,1}},'berserker_claymore'},
 berserkerLongsword={'bm nordic silver longsword_ber',1,1000,10,{{'firedamage',25,1}},'berserker_longsword'},
 soulDrinker={'daedric dagger_soultrap',0,1200,12,{{'soultrap',1,15},{'absorbmagicka',25,1}},'souldrinker'},
 dwemerSoulAxe={'dwarven axe_soultrap',8,1200,12,{{'soultrap',1,15},{'absorbfatigue',25,1}},'dwemer_soul_axe'},
 bthuangthScythe={'dwarven halberd_soultrap',6,1200,12,{{'soultrap',1,15},{'damagemagicka',40,1}},'bthuangth_scythe'},
 silverFatigueAxe={'silver axe of paralysis',7,1000,10,{{'damagefatigue',35,1}},'silver_fatigue_axe'},
 silverFatigueStaff={'silver staff of paralysis',5,1000,10,{{'damagefatigue',30,1}},'silver_fatigue_staff'},
 silverFatigueSword={'silver sword of paralysis',1,1000,10,{{'damagefatigue',30,1}},'silver_fatigue_sword'},
}
local learnable={
 ['adamantium_shortsword_db']={'damage_stamina'},
 ['ebony scimitar_her']={'frost_damage','damage_stamina'},
 ['bm winterwound dagger']={'frost_damage'},
 ['bm nordic_longsword_tracker']={'frost_damage'},
 ['bm nordic silver axe_ber']={'fire_damage'},
 ['bm nordic silver battleaxe_ber']={'fire_damage'},
 ['bm nordic silver claymore_ber']={'fire_damage'},
 ['bm nordic silver longsword_ber']={'fire_damage'},
 ['silver axe of paralysis']={'damage_stamina'},
 ['silver staff of paralysis']={'damage_stamina'},
 ['silver sword of paralysis']={'damage_stamina'},
}
assert(#cfg.profiles==81 and cfg.durationSeconds==1)
local body=assert(read('scripts/Requiem/content.lua'):match('(local function registerSupernaturalWeaponEffects.-)\nlocal function registerDaedraControlSpells'))
local function loadContent(profiles)
 local templates={}
 for _,id in ipairs({'firedamage','frostdamage','shockdamage','restorehealth','dispel',
  'demoralizecreature','demoralizehumanoid'})do templates[id]={id=id,baseCost=7}end
 for _,def in pairs(balance.pureBonuses.effects)do templates[def.id]={id=def.id}end
 for _,p in ipairs(balance.enchantingMvp.remainingMeleeOnStrike.profiles)do
  for _,e in ipairs(p.effects)do templates[e.id]=templates[e.id] or {id=e.id,baseCost=7,hasMagnitude=true,hasDuration=true}end
 end
 local records={}
 for _,p in ipairs(cfg.profiles)do
  records[p.sourceEnchantmentId]={id=p.sourceEnchantmentId,cost=43,charge=91,
   effects={{id='untouched-original',magnitudeMin=2,magnitudeMax=9}}}
  if p.hybridActivation then
   -- The staff LOAD owner is covered independently. Supply its already
   -- registered selector and verify the contact LOAD owner preserves it.
   local activation=assert(balance.staffTest[p.key])
   records[p.enchantmentId]={type=2,isAutocalc=false,charge=activation.maxCharge,cost=activation.chargeCost,
    effects={{id=activation.markerEffectId,range=0,duration=0,area=0}}}
  end
 end
 local c={magicEffects={records=templates},enchantments={records=records,
  TYPE={CastOnStrike=1,CastOnUse=2,ConstantEffect=3}},
  spells={records={},TYPE={Spell=1}},gameSettings={records={fEffectCostMult=1,iMagicItemChargeStrike=5}},
  RANGE={Self=0,Touch=1,Target=2}}
 local ec=setmetatable({reviewedUniqueMelee={profiles=profiles,durationSeconds=1}},{__index=balance.enchantingMvp})
 local b=setmetatable({enchantingMvp=ec},{__index=balance})
 local chunk=assert(loadstring(body..'\nreturn registerSupernaturalWeaponEffects'))
 setfenv(chunk,setmetatable({content=c,balance=b,LPreferred=function(key)return key end},{__index=_G}))
 chunk()();return c
end
local baseline,actual=loadContent({}),loadContent(cfg.profiles)
assert(equal(baseline.magicEffects.records,actual.magicEffects.records),'reviewed rows created another effect owner')
assert(equal(baseline.spells.records,actual.spells.records),'reviewed rows created another spell payload')
for id,row in pairs(baseline.enchantments.records)do
 assert(equal(row,actual.enchantments.records[id]),'existing/shared ENCH changed: '..id)
end
local seen,contacts,constants,physicalCount={},0,0,0
for _,p in ipairs(cfg.profiles)do
 local e=assert(expected[p.key],p.key);assert(not seen[p.key]);seen[p.key]=true
 assert(p.recordId==e[1] and p.sourceWeaponType==e[2] and p.charge==e[3] and p.cost==e[4])
 assert(p.disenchantable==(learnable[p.recordId]~=nil)
  and p.enchantmentId=='requiem_unique_'..(e[6]or p.key)..'_en')
 if learnable[p.recordId]then
  assert(equal(type(p.teaches)=='table'and p.teaches or {p.teaches},learnable[p.recordId]))
 end
 local physical=p.key=='hunterspear'
 local ce=e[3]==0 and not physical
 assert(p.trigger==(physical and 'physical'or ce and 'constant'or'on_strike'))
 local selector=assert(actual.enchantments.records[p.enchantmentId])
 assert(selector.charge==e[3] and selector.isAutocalc==false)
 assert(selector.cost==(p.hybridActivation and balance.staffTest[p.key].chargeCost or e[4]))
 local payload=(ce or physical)and selector or assert(actual.enchantments.records[p.enchantmentId..'_payload'])
 assert(selector.type==((ce or physical)and 3 or 2))
 if p.hybridActivation then
  assert(p.key=='bitterMercy' and #selector.effects==1)
  assert(selector.effects[1].id=='requiem_bitter_mercy_selector' and selector.effects[1].range==0)
 else assert(ce or #selector.effects==0)end
 if ce then constants=constants+1;assert(not actual.enchantments.records[p.enchantmentId..'_payload'])
 elseif physical then physicalCount=physicalCount+1;assert(not actual.enchantments.records[p.enchantmentId..'_payload'])
 else contacts=contacts+1;assert(payload.type==2 and payload.charge==e[3] and payload.cost==e[4])end
 assert(#payload.effects==#e[5])
 for i,wanted in ipairs(e[5])do
  local row=payload.effects[i]
  assert(row.id==wanted[1] and row.id~='reflect' and row.id~='paralyze' and row.range==(ce and 0 or 1) and row.area==0)
  assert(row.magnitudeMin==wanted[2] and row.magnitudeMax==wanted[2] and row.duration==wanted[3])
 end
end
assert(contacts==71 and constants==9 and physicalCount==1 and cfg.byKey.skullcrusher.weight==1)
assert(equal(cfg.byKey.magebane.passive,{effectId='resistmagicka',magnitude=15}))
assert(equal(cfg.byKey.bipolar.mentalSequence,{power=30,fearDurationSeconds=15,courageDurationSeconds=15}))
assert(equal(cfg.byKey.suldreni.mentalControl,{kind='frenzy',power=30,durationSeconds=5}))
assert(cfg.byKey.symmachus.passive==nil,'Symmachus native MR acquired a second passive owner')
assert(cfg.byKey.kingsOath.recordId~=cfg.byKey.kingsOathPc.recordId)
assert(equal(actual.enchantments.records[cfg.byKey.kingsOath.enchantmentId..'_payload'],
 actual.enchantments.records[cfg.byKey.kingsOathPc.enchantmentId..'_payload']),
 'the two King forms disagree on their paid effect balance')

-- Reuse the public-API fixture, not its assertions or a second contact owner.
local prefix=assert(read('tools/test_bow_enchantments.lua'):match('^(.-)\nlocal a=attack%(%)'))
-- That bow-only fixture aliases ShortBlade to1 for a ranged exclusion case;
-- reviewed Shimsil/BlackHands need the real native ShortBladeOneHand=0.
prefix=prefix:gsub('types.Weapon.TYPE.ShortBladeOneHand=1','types.Weapon.TYPE.ShortBladeOneHand=0',1)
local run=assert(loadstring(prefix..'\n'..[=[
local rules=require('scripts.Requiem.bow_enchantments')
core.isWorldPaused=function()return false end
local resumed=0
I.Combat.onHit=function(a)assert(a.requiemMeleeEnchantment and not a.requiemMeleePending);resumed=resumed+1 end
local mentalCalls={}
I.RequiemIllusionControl={onWeaponContact=function(attack,contactId)
 assert(attack.successful and attack.requiemMeleeEnchantment and attack.requiemMeleePending
  and attack.sourceType==I.Combat.ATTACK_SOURCE_TYPES.Melee and attack.attacker==shooter)
 local record,logical,profile=rules.meleeSource(attack.weapon)
 assert(record and #logical.effects==0)
 if profile.key=='bipolar'then
  assert(profile.mentalSequence.power==30 and profile.mentalSequence.fearDurationSeconds==15
   and profile.mentalSequence.courageDurationSeconds==15)
 else
  assert(profile.key=='suldreni' and profile.mentalControl.kind=='frenzy'
   and profile.mentalControl.power==30 and profile.mentalControl.durationSeconds==5)
 end
 local receipt=assert(global.save().meleeResults[tostring(shooter.id)..':'..contactId])
 assert(receipt.paid and receipt.target==victim and receipt.weapon==attack.weapon
  and receipt.recordId==attack.weapon.recordId and receipt.enchantId==profile.enchantmentId)
 assert(attack.requiemContactId==contactId and attack.hitPos==victim.position)
 mentalCalls[#mentalCalls+1]={attack=attack,contactId=contactId}
 return true
end}
local latest,results,staffPayment
local function drainContact()
 while #queue>0 do
  local e=table.remove(queue,1)
  if e.name=='RequiemMeleeEnchantContact'then latest=e.data;localBow.meleeContact(e.target,e.data)
  elseif e.name=='RequiemMeleeEnchantHit'then global.meleeHit(e.data)
  elseif e.name=='RequiemMeleeEnchantPrepared'then localBow.prepared(e.target,e.data)
  elseif e.name=='RequiemBowEnchantPayload'then localBow.payload(e.target,e.data)
  elseif e.name=='RequiemEnchantingDisenchantResult'then results=e.data
  elseif e.name=='RequiemStaffTestPaid'then staffPayment=e.data
  else error(e.name)end
 end
end
local function origin(id,original,kind)
 if kind=='poison'then
  local s=f.storageSections.RequiemWeaponPoisonCache;s.origins=s.origins or {};s.origins[id:lower()]=original
 else
  local s=f.storageSections.RequiemSmithingUpgradeCache;s.variants=s.variants or {};s.variants[id:lower()]={originalRecordId=original}
 end
end
local function source(p,id)
 id=id or p.recordId
 f.records[id]={id=id,name=id,kind='weapon',type=expected[p.key][2],enchant=p.enchantmentId,weight=15}
 local item=f.object(id);item.data.enchantmentCharge=p.charge;return item
end
for _,p in ipairs(cfg.profiles)do
 for _,suffix in ipairs({'','_payload'})do
  local id=p.enchantmentId..suffix;local record=actual.enchantments.records[id]
  if record then
   enchantments[id]=copy(record);enchantments[id].id=id
   enchantments[id].type=record.type==3 and core.magic.ENCHANTMENT_TYPE.ConstantEffect or core.magic.ENCHANTMENT_TYPE.CastOnUse
  end
 end
end
local serial=0
local function contact(item)
 serial=serial+1
 local a={successful=true,attacker=shooter,weapon=item,sourceType='melee',hitPos=victim.position,
  damage={health=10},strength=.5,requiemOwnedMelee=true,requiemContactId='reviewed:'..serial}
 local result=localBow.observeHit(victim,a);drainContact()
 localBow.update(victim,.016);drainContact();localBow.update(victim,.016);drainContact()
 return result,a
end
local oldRows=balance.enchantingMvp.remainingMeleeOnStrike.profiles
local overlaps=0
for _,p in ipairs(cfg.profiles)do
 for _,old in ipairs(oldRows)do if old.recordId==p.recordId then overlaps=overlaps+1 end end
 for _,kind in ipairs({'original','poison','temper'})do
  local id=kind=='original'and p.recordId or 'Generated:reviewed-'..kind..':'..p.key
  if kind~='original'then origin(id,p.recordId,kind)end
  local item=source(p,id)
  local record,logical,descriptor=rules.meleeSource(item)
  local before,count,prior,mentalBefore=item.data.enchantmentCharge,#spells,resumed,#mentalCalls
  if p.trigger=='on_strike'then
   local mental=p.mentalSequence~=nil or p.mentalControl~=nil
   assert(record and descriptor.sourceKind=='reviewed-unique' and descriptor.generic)
   assert(logical.id==p.enchantmentId and #logical.effects==#expected[p.key][5])
   if not mental then assert(logical.effects[1].id==expected[p.key][5][1][1])end
   near(rules.values(logical),p.cost)
   near(rules.shotCost(logical,0,descriptor),p.cost)
   local nativeIncrement,mentalIncrement=mental and 0 or 1,mental and 1 or 0
   contact(item);assert(#spells==count+nativeIncrement and #mentalCalls==mentalBefore+mentalIncrement and resumed==prior+1)
   near(item.data.enchantmentCharge,before-p.cost)
   if mental then
    assert((p.key=='bipolar' or p.key=='suldreni') and not global.save().meleeCarriers[p.enchantmentId..'_payload'],
     'mental contact acquired a native payload carrier')
   else
    local applied=spells[#spells];local carrier=f.records[applied.params.id]
    assert(applied.target==victim and applied.params.item==item and applied.params.caster==shooter)
    assert(carrier.enchant==p.enchantmentId..'_payload' and applied.params.id~=id)
    assert(#applied.params.effects==#p.effects)
    for i=1,#p.effects do assert(applied.params.effects[i]==i-1)end
   end
   localBow.meleeContact(shooter,latest);drainContact()
   near(item.data.enchantmentCharge,before-p.cost)
   assert(#spells==count+nativeIncrement and #mentalCalls==mentalBefore+mentalIncrement,'replayed paid contact')
   reduction=.4;count=#spells;mentalBefore=#mentalCalls;contact(item);reduction=0
   near(item.data.enchantmentCharge,before-p.cost*1.6)
   assert(#spells==count+nativeIncrement and #mentalCalls==mentalBefore+mentalIncrement)
   item.data.enchantmentCharge=p.cost-1;count=#spells;mentalBefore=#mentalCalls;contact(item)
   near(item.data.enchantmentCharge,p.cost-1)
   assert(#spells==count and #mentalCalls==mentalBefore,'empty charge supplied payload')
   -- Exactly the final paid contact must still deliver once after its debit
   -- leaves zero charge; later replay/empty contacts cannot recreate it.
   item.data.enchantmentCharge=p.cost;count=#spells;mentalBefore=#mentalCalls;prior=resumed
   contact(item);near(item.data.enchantmentCharge,0)
   assert(#spells==count+nativeIncrement and #mentalCalls==mentalBefore+mentalIncrement and resumed==prior+1)
   localBow.meleeContact(shooter,latest);drainContact()
   near(item.data.enchantmentCharge,0)
   assert(#spells==count+nativeIncrement and #mentalCalls==mentalBefore+mentalIncrement and resumed==prior+1)
   contact(item);near(item.data.enchantmentCharge,0)
   assert(#spells==count+nativeIncrement and #mentalCalls==mentalBefore+mentalIncrement,'zero charge replayed final payload')
  else
   assert(not record and rules.isOwnedMeleeSelector(item),'constant retained its old paid source')
   contact(item);near(item.data.enchantmentCharge,before)
   assert(#spells==count and #mentalCalls==mentalBefore and resumed==prior,'constant/physical entered paid contact')
  end
  local plan=assert(f.rules.disenchantPlan(item))
  local teaches=learnable[p.recordId]
  assert(plan.allowed==(teaches~=nil),'reviewed source learning permission differs: '..p.key)
  if teaches then assert(equal(plan.teaches,teaches),'faction source taught wrong archetypes')end
  results=nil
  f.global.eventHandlers.RequiemEnchantingDisenchant({actor=shooter,item=item,token=serial,
   hasFundamentals=true,teaches={'fire_damage','attack_speed'},recordId=id,enchantId=p.enchantmentId})
  drainContact();assert(results)
  if teaches then
   assert(results.ok and item.count==0 and equal(results.teaches,teaches),'GLOBAL trusted forged faction learning keys')
  else assert(not results.ok and item.count==1,'GLOBAL learned/destroyed a protected unique')end
 end
 local foreign=source(p,'foreign-reviewed-'..p.key)
 assert(not rules.meleeSource(foreign),'foreign item borrowed a private power')
 local count,mentalBefore=#spells,#mentalCalls;local paid=foreign.data.enchantmentCharge;contact(foreign)
 assert(#spells==count and #mentalCalls==mentalBefore);near(foreign.data.enchantmentCharge,paid)
end
assert(overlaps==59,'immutable original manifest overlap changed')
-- A missing private payload cannot re-enable the old preserved unique power.
local p=cfg.byKey.trueflame;local item=source(p);local payload=enchantments[p.enchantmentId..'_payload']
enchantments[p.enchantmentId..'_payload']=nil
assert(not rules.meleeSource(item));contact(item);near(item.data.enchantmentCharge,p.charge)
enchantments[p.enchantmentId..'_payload']=payload

-- The actual staff-charge owner and contact transaction debit the same
-- ItemData pool. A3-point held interval must not inherit contact cost10.
local mercy=cfg.byKey.bitterMercy
local activation=balance.staffTest.bitterMercy
assert(mercy.hybridActivation and activation.hybridActivation and activation.maxCharge==1500
 and activation.chargeCost==3 and activation.enchantmentId==mercy.enchantmentId)
local charge=require('scripts.Requiem.staff_charge')
for _,kind in ipairs({'original','poison','temper'})do
 local id=kind=='original'and mercy.recordId or 'Generated:reviewed-'..kind..':'..mercy.key
 local item=source(mercy,id)
 local _,logical,descriptor=rules.meleeSource(item)
 near(rules.shotCost(logical,0,descriptor),10)
 local cost,capacity=rules.values(enchantments[mercy.enchantmentId]);near(cost,10);near(capacity,1500)
 contact(item);near(item.data.enchantmentCharge,1490)
 local receipt=assert(charge.reserve(item));assert(receipt.data==item.data and receipt.refundCost==3)
 near(item.data.enchantmentCharge,1487)
 contact(item);near(item.data.enchantmentCharge,1477)
 item.data.enchantmentCharge=9;assert(charge.reserve(item));near(item.data.enchantmentCharge,6)
 local count=#spells;contact(item);assert(#spells==count);near(item.data.enchantmentCharge,6)
end

-- A real outstanding GLOBAL payment survives save/load, then refunds only
-- its own3 points after the actual contact owner has independently spent10.
local function saveState(value)
 if type(value)~='table' or type(value.isValid)=='function'then return value end
 local result={};for k,v in pairs(value)do result[k]=saveState(v)end;return result
end
local priorEquipment=types.Actor.getEquipment
local equipped
types.Actor.getEquipment=function(actor,slot)
 assert(actor==shooter and slot==types.Actor.EQUIPMENT_SLOT.CarriedRight);return equipped
end
local staffGlobal=dofile('scripts/Requiem/staff_test_global.lua')
for index,kind in ipairs({'original','poison','temper'})do
 local id=kind=='original'and mercy.recordId or 'Generated:reviewed-'..kind..':'..mercy.key
 equipped=source(mercy,id);equipped.data.enchantmentCharge=nil
 local request={actor=shooter,item=equipped,recordId=id,cellId=shooter.cell.id,token=tostring(index)}
 staffPayment=nil;staffGlobal.eventHandlers.RequiemStaffTestPay(request);drainContact()
 assert(staffPayment and staffPayment.ok);near(equipped.data.enchantmentCharge,1497)
 local before=#spells;contact(equipped)
 assert(#spells==before+1);near(equipped.data.enchantmentCharge,1487)
 local saved=saveState(staffGlobal.engineHandlers.onSave())
 local pending=assert(saved.ledger[tostring(shooter.id)..':'..request.token])
 assert(pending.item==equipped and pending.actor==shooter and pending.before==nil
  and pending.refundCost==3 and pending.maxCharge==1500)
 staffGlobal=dofile('scripts/Requiem/staff_test_global.lua');staffGlobal.engineHandlers.onLoad(saved)
 staffGlobal.eventHandlers.RequiemStaffTestCancel(request)
 near(equipped.data.enchantmentCharge,1490)
 assert(not next(staffGlobal.engineHandlers.onSave().ledger),'cancel retained a refundable receipt')
 -- The terminal watermark itself must survive a subsequent current load.
 saved=saveState(staffGlobal.engineHandlers.onSave())
 staffGlobal=dofile('scripts/Requiem/staff_test_global.lua');staffGlobal.engineHandlers.onLoad(saved)
 staffGlobal.eventHandlers.RequiemStaffTestCancel(request);near(equipped.data.enchantmentCharge,1490)
 staffPayment=nil;staffGlobal.eventHandlers.RequiemStaffTestPay(request);drainContact()
 assert(staffPayment and not staffPayment.ok and staffPayment.reason=='terminal')
 near(equipped.data.enchantmentCharge,1490);assert(#spells==before+1)
end
types.Actor.getEquipment=priorEquipment

-- The existing supernatural owner consumes the resolved native marker from
-- this exact paid item/caster. Authored20 is neither the Bound-perk30 nor a
-- second full-strength application after native resistance/absorption.
local nativeActiveSpells=types.Actor.activeSpells
local level,health,undead,fears=20,{current=1000},true,{}
local live={}
setmetatable(live,{__index={add=function(_,options)fears[#fears+1]=options end}})
types.Actor.activeSpells=function(target)assert(target==victim);return live end
types.Actor.stats={level=function()return {current=level}end,dynamic={health=function()return health end}}
types.NPC={objectIsInstance=function(a)return a==victim end}
types.Creature.objectIsInstance=function()return false end
I.RequiemActorTags={has=function(tag)return tag=='undead'and undead end}
local supernatural=require('scripts.Requiem.weapon_supernatural_effects')
local markerSerial=0
local function marker(item,power)
 markerSerial=markerSerial+1
 live[1]={activeSpellId='reviewed-turn:'..markerSerial,item=item,caster=shooter,
  effects={{id='requiem_turn_undead_weapon',magnitudeThisFrame=power}}}
end
local function turnHit(item)
 local a={attacker=shooter,weapon=item,successful=true,requiemOwnedMelee=true}
 supernatural.apply(victim,a);return a
end
for _,key in ipairs({'veloth','stendarr','lightofday','blessedSpear','uvenim'})do
 local power=(key=='veloth'or key=='stendarr'or key=='uvenim')and 20 or 30
 local item=source(cfg.byKey[key]);item.data.enchantmentCharge=0
 level=power;local before=health.current;local count=#fears;marker(item,power)
 local a=turnHit(item);near(health.current,before-power);assert(#fears==count+1)
 assert(fears[#fears].id=='requiem_turn_undead_humanoid_proc')
 assert(fears[#fears].ignoreResistances and fears[#fears].ignoreSpellAbsorption and fears[#fears].ignoreReflect)
 supernatural.apply(victim,a);near(health.current,before-power)
 supernatural.load(supernatural.save());turnHit(item);near(health.current,before-power)
 level=power+1;before=health.current;count=#fears;marker(item,power);turnHit(item)
 near(health.current,before-power);assert(#fears==count)
 level=9;before=health.current;marker(item,8);turnHit(item)
 near(health.current,before-8);assert(#fears==count,'resolved power did not govern the fear ceiling')
 undead=false;before=health.current;marker(item,power);turnHit(item)
 near(health.current,before);undead=true
 live[1]=nil;turnHit(item);near(health.current,before,'absent/absorbed marker supplied damage')
end
types.Actor.activeSpells=nativeActiveSpells

-- Existing pure-stat reader and full production AP calculation, not an item
-- special case. The fixture represents native equipped CE aggregation only.
I.Combat.ATTACK_TYPES={Chop=1,Slash=2,Thrust=3}
local pure=require('scripts.Requiem.pure_bonuses')
local specs=require('scripts.Requiem.weapon_specializations')
local profiles={};for _,s in pairs(specs.all())do profiles[s.weaponType]={name=s.name,skill=s.skill,subtype=s.id,penetratingAttack=s.penetratingAttack}end
shooter.type=types.Player
local perk=0;I.RequiemPerks.armorPenetrationPercent=function()return perk end
local combat=read('scripts/Requiem/combat.lua')
local funcs=assert(combat:match('(local function getGenericMeleeArmorPenetrationPercent.-)\nlocal function getRangedExpertise'))
 ..'\n'..assert(combat:match('(local function getMeleeTooltipAP.-)\nlocal function getAmmoTooltipAP'))
 ..'\n'..assert(combat:match('(local function getMeleeArmorPenetrationMode.-)\nlocal function logFailedMeleeAttack_UNUSED'))
local env=setmetatable({self=shooter,Player=types.Player,Creature={objectIsInstance=function()return false end},
 pure=pure,I=I,WEAPON_PROFILES=profiles,damageInfoByAttack={},rescuedAttacks={},glancingAttacks={},
 attackModeCfg=balance.combat.attackModes,NORMAL_MELEE_AP_MULTIPLIER=balance.combat.armorPenetration.normalMeleeMultiplier,
 POWER_MELEE_AP_MULTIPLIER=balance.combat.armorPenetration.powerMeleeMultiplier,
 MAX_ARMOR_PENETRATION=balance.characterSheet.caps.armorPenetrationPercent/100,ARMOR_PENETRATION_ENABLED=true,
 clamp=function(v,a,b)return math.max(a,math.min(b,v))end,getSourceTypeName=tostring,getAttackTypeName=tostring,
 tryGetLiveWeaponRecord=function(w)return types.Weapon.record(w)end,
 getExpertise=function()return 1,100,100 end,getBoundDisruptionPercent=function()return 0 end},{__index=_G})
local chunk=assert(loadstring(funcs..'\nreturn buildPenetrationInfo,getMeleeTooltipAP'));setfenv(chunk,env)
local penetration,tooltip=chunk()
local cp=cfg.byKey.crescent
assert(cp.penetratingAttack=='slash')
local ce=enchantments[cfg.byKey.crescent.enchantmentId].effects[1]
shooter.effects={[ce.id]=ce.magnitudeMin}
local function checkDirection(item,direction,magicPercent)
 magicPercent=magicPercent or 25
 local record=types.Weapon.record(item)
 assert(specs.penetratingAttack(record,item)==direction)
 local ui=tooltip(record,item);assert(ui.penetratingAttack==direction)
 near(ui.magicPercent,magicPercent);near(ui.totalPercent,magicPercent+perk)
 for _,d in ipairs({'chop','slash','thrust'})do
  local allowed=d==direction
  near(ui[d].min,allowed and math.min(.8,(magicPercent+perk)*.005)or 0)
  near(ui[d].max,allowed and math.min(.8,(magicPercent+perk)*.01)or 0)
  for _,power in ipairs({false,true})do
   local a={attacker=shooter,weapon=item,sourceType='melee',
    type=I.Combat.ATTACK_TYPES[d=='chop'and'Chop'or d=='slash'and'Slash'or'Thrust'],strength=power and 1 or .5}
   local info=penetration(a);near(info.magicPenPercent,magicPercent)
   assert(info.penetratingAttack==direction and info.attackMatchesPenetratingDirection==allowed)
   near(info.finalPen,ui[d][power and'max'or'min'])
  end
 end
end
for _,kind in ipairs({'original','poison','temper'})do
 local id=kind=='original'and cp.recordId or 'Generated:reviewed-'..kind..':'..cp.key
 if kind~='original'then origin(id,cp.recordId,kind)end
 local item=source(cp,id);checkDirection(item,'slash')
 perk=200;checkDirection(item,'slash');perk=0
end
local axe=cfg.byKey.hunterAxe
assert(axe.penetratingAttack==nil,'Hunter Axe acquired an unnecessary direction exception')
local axeCe=enchantments[axe.enchantmentId].effects[1]
shooter.effects={[axeCe.id]=axeCe.magnitudeMin}
for _,kind in ipairs({'original','poison','temper'})do
 local id=kind=='original'and axe.recordId or 'Generated:reviewed-'..kind..':'..axe.key
 if kind~='original'then origin(id,axe.recordId,kind)end
 local item=source(axe,id);checkDirection(item,'chop')
 perk=200;checkDirection(item,'chop');perk=0
end
assert(specs.forWeaponType(types.Weapon.TYPE.AxeTwoHand).penetratingAttack=='chop')
local soscean=cfg.byKey.soscean
assert(soscean.penetratingAttack==nil,'Soscean changed the ordinary short-blade Thrust direction')
local sosceanCe=enchantments[soscean.enchantmentId].effects[1]
shooter.effects={[sosceanCe.id]=sosceanCe.magnitudeMin}
for _,kind in ipairs({'original','poison','temper'})do
 local id=kind=='original'and soscean.recordId or 'Generated:reviewed-'..kind..':'..soscean.key
 if kind~='original'then origin(id,soscean.recordId,kind)end
 local item=source(soscean,id);checkDirection(item,'thrust',20)
 perk=200;checkDirection(item,'thrust',20);perk=0
end
shooter.effects={[ce.id]=ce.magnitudeMin}
for _,id in ipairs({'ordinary-greatsword','foreign-crescent','daedric_crescent_unique_x','Generated:unregistered-crescent'})do
 local item=source(cp,id)
 if id=='ordinary-greatsword'then f.records[id].enchant=nil end
 checkDirection(item,'thrust')
end
assert(specs.forWeaponType(types.Weapon.TYPE.LongBladeTwoHand).penetratingAttack=='thrust',
 'item exception mutated the shared greatsword family')
local crescent=source(cp)
f.records[cp.recordId].type=types.Weapon.TYPE.BluntOneHand
assert(specs.penetratingAttack(f.records[cp.recordId],crescent)=='chop','override ignored native handedness/family')
source(cp)
shooter.effects={};perk=0
local a={attacker=shooter,weapon=crescent,sourceType='melee',type=I.Combat.ATTACK_TYPES.Slash,strength=.5}
near(penetration(a).finalPen,0)
local skull=source(cfg.byKey.skullcrusher);local haste=enchantments[cfg.byKey.skullcrusher.enchantmentId].effects[1]
shooter.effects={[haste.id]=haste.magnitudeMin};near(pure.effectMagnitude(shooter,'attackSpeed'),15)
for _,entry in ipairs({{'symmachus',15,.9},{'fury',10,1}})do
 local enchant=enchantments[cfg.byKey[entry[1]].enchantmentId]
 shooter.effects={}
 for _,effect in ipairs(enchant.effects)do shooter.effects[effect.id]=effect.magnitudeMin end
 near(pure.effectMagnitude(shooter,'attackSpeed'),entry[2])
 near(require('scripts.Requiem.elemental_hit_resolver').magicMultiplier(shooter),entry[3])
end
for _,entry in ipairs({{'keening',20,50,0},{'windAhaz',10,0,10}})do
 shooter.effects={}
 for _,effect in ipairs(enchantments[cfg.byKey[entry[1]].enchantmentId].effects)do
  shooter.effects[effect.id]=effect.magnitudeMin
 end
 local derived=pure.get(shooter,'attackSpeedPercent','maxMagicka','movementSpeedPercent')
 near(derived.attackSpeedPercent,entry[2]);near(derived.maxMagicka,entry[3]);near(derived.movementSpeedPercent,entry[4])
end
local fork=enchantments[cfg.byKey.fork.enchantmentId]
assert(fork.type==core.magic.ENCHANTMENT_TYPE.ConstantEffect and #fork.effects==0
 and cfg.byKey.fork.passive==nil
 and fork.charge==0 and fork.cost==0,'Fork must have an inert, free private identity without Silence')

-- Public native ActiveSpells snapshots feed the real strongest-source reader.
-- Native expiry itself is an engine check: remove the expiring3s/5s sources
-- here and verify the consumer does not retain or compound their penalties.
local priorSlowSpells=types.Actor.activeSpells
local slowSources={}
types.Actor.activeSpells=function(actor)
 if actor==shooter then return slowSources end
 return priorSlowSpells(actor)
end
local function slowSnapshot(keys)
 slowSources={};shooter.effects={}
 for _,key in ipairs(keys)do
  local rows={}
  for _,effect in ipairs(enchantments[cfg.byKey[key].enchantmentId..'_payload'].effects)do
   rows[#rows+1]={id=effect.id,magnitudeThisFrame=effect.magnitudeMin}
   shooter.effects[effect.id]=(shooter.effects[effect.id]or 0)+effect.magnitudeMin
  end
  slowSources[#slowSources+1]={effects=rows}
 end
 return pure.get(shooter,'movementSlowMultiplier','attackSlowMultiplier')
end
local slowed=slowSnapshot({'solvistapp','agustas','blackHands','aneTeria','shadowsting','winterwound'})
near(slowed.movementSlowMultiplier,.8);near(slowed.attackSlowMultiplier,.85)
slowed=slowSnapshot({'winterwound'}) -- Only the paid dagger's3s source remains.
near(slowed.movementSlowMultiplier,.8);near(slowed.attackSlowMultiplier,1)
slowed=slowSnapshot({'agustas','aneTeria'}) --3s movement sources expired.
near(slowed.movementSlowMultiplier,.8);near(slowed.attackSlowMultiplier,.85)
slowed=slowSnapshot({}) --5s Agustas/Ane Teria expired.
near(slowed.movementSlowMultiplier,1);near(slowed.attackSlowMultiplier,1)
types.Actor.activeSpells=priorSlowSpells
package.loaded['scripts.Requiem.equipment_stats']=nil
types.Armor.TYPE={Helmet=0,Cuirass=1,LPauldron=2,RPauldron=3,Greaves=4,Boots=5,
 LGauntlet=6,RGauntlet=7,Shield=8,LBracer=9,RBracer=10}
local stats=require('scripts.Requiem.equipment_stats')
near(stats.getLogicalWeight(skull),1)
local skullStats=stats.getWeaponStats(skull)
assert(skullStats.record.type==types.Weapon.TYPE.BluntOneHand)
near(skullStats.weight,1);assert(specs.forWeaponType(types.Weapon.record(skull).type).skill=='onehanded')

-- Sunder's paid Shock is covered above. Its additional physical exception
-- goes through the same actual Impact model as Volendrung/Hunter's Spear.
shooter.effects={}
local impact=require('scripts.Requiem.impact_model')
local force=balance.combat.impact.artifactWeapons.volendrung
local sunder=cfg.byKey.sunder
for _,key in ipairs({'sunder','hunterspear'})do
 local profile=cfg.byKey[key]
 local configured=balance.combat.impact.artifactWeapons[key]
 assert(configured.recordId==profile.recordId and configured.descriptionKey==profile.descriptionKey)
 near(configured.staggerForceMultiplier,1.5);near(configured.knockdownForceMultiplier,1.5)
 near(configured.staggerForceMultiplier,force.staggerForceMultiplier)
 near(configured.knockdownForceMultiplier,force.knockdownForceMultiplier)
 for _,kind in ipairs({'original','poison','temper'})do
  local id=kind=='original'and profile.recordId or 'Generated:reviewed-'..kind..':'..key
  if kind~='original'then origin(id,profile.recordId,kind)end
  local item=source(profile,id)
  local found,artifactKey=impact.artifactItemProfile(item)
  assert(found==configured and artifactKey==key)
  local attack={attacker=shooter,weapon=item,sourceType='melee',successful=true,strength=.5}
  assert(not impact.calculateArtifactKnockdown(victim,attack,{attackMode='NORMAL'},2))
  attack.strength=1
  local knock=assert(impact.calculateArtifactKnockdown(victim,attack,{attackMode='POWER'},2))
  assert(knock.artifactWeaponKey==key and knock.allowed and knock.succeeds)
  near(knock.artifactForceMultiplier,1.5)
 end
 local foreign=source(profile,'foreign-impact-'..key)
 assert(not impact.artifactItemProfile(foreign),'foreign private ENCH acquired physical Impact')
end
local artifact=source(sunder)
local mundane=source(sunder,'ordinary-mace-without-artifact-impact')
f.records[mundane.recordId].enchant=nil
local hit={attacker=shooter,weapon=artifact,sourceType='melee',successful=true,strength=1}
local info={attackMode='POWER',weaponSubtype='mace_1h'}
local stagger=impact.calculateOrdinaryStagger(victim,hit,info,100,1000)
hit.weapon=mundane
local ordinary=impact.calculateOrdinaryStagger(victim,hit,info,100,1000)
assert(stagger.artifactWeaponKey=='sunder' and ordinary.artifactWeaponKey==nil)
near(stagger.artifactStaggerMultiplier,1.5);near(ordinary.artifactStaggerMultiplier,1)
near(stagger.rawForce,ordinary.rawForce*1.5)
]=]))
setfenv(run,setmetatable({actual=actual,cfg=cfg,expected=expected,learnable=learnable,
 copy=copy,equal=equal,read=read},{__index=_G}));run()
report('PASS reviewed sources: actual LOAD all81profiles/80weapons,69 native contacts+2 ownedmental/9CE/1physical; last/empty charge,replay/perk/original+poison+temper,70protected+11exactlearning; finalFire25/35,SilverFatigue35/30/30 includingphysicalstaff,Soultrap15first+resource effects; prior payloads retained except removed Fork Silence, existingpassive/AP/slow/mental/Mercy/current-save consumers; native gameplay UNTESTED')
