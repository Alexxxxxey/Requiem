-- Actual LOAD registration for consumed arrows, bolts and thrown weapons.
-- Native hit delivery stays outside the shared melee/bow/staff casting owners.
local balance=require('scripts.Requiem.balance_config')
local cfg=assert(balance.enchantingMvp.projectileEnchantments)
assert(cfg.durationSeconds==1 and cfg.area==0 and #cfg.profiles==56)
local expected={}
local function expect(element,magnitude,ids)
 for id in ids:gmatch('[^\n]+')do
  assert(not expected[id],id);expected[id]={element=element,magnitude=magnitude}
 end
end
expect('firedamage',10,[=[firebite star
flame arrow
flame_bolt
flamestar]=])
expect('frostdamage',10,[=[shard arrow
shard_bolt
shardstar
viper arrow
viper_bolt
viperstar]=])
expect('shockdamage',10,[=[spark arrow
spark_bolt
sparkstar]=])
expect('firedamage',15,[=[arrow of wasting flame
cruel flame bolt
cruel flamearrow
cruel flamestar]=])
expect('frostdamage',15,[=[arrow of wasting shard
arrow of wasting viper
cruel frostarrow
cruel shard bolt
cruel shardarrow
cruel shardstar
cruel viper bolt
cruel viperarrow
cruel viperstar]=])
expect('shockdamage',15,[=[arrow of wasting spark
cruel spark bolt
cruel sparkarrow
cruel sparkstar]=])
expect('firedamage',20,[=[dire flame bolt
dire flamearrow]=])
expect('frostdamage',20,[=[dire frostarrow
dire shard bolt
dire shardarrow
dire viper bolt
dire viperarrow]=])
expect('shockdamage',20,[=[dire spark bolt
dire sparkarrow]=])
expect('frostdamage',25,[=[grey shaft of holding
iron_arrow_uniq_judgement
spite_dart
steel arrow_carnius]=])
expect('shockdamage',25,[=[centurion_projectile_dart_shock
flying viper
grey shaft of nonsense
grey shaft of unraveling]=])
expect('firedamage',35,[=[bleeder dart
bm_ebonyarrow_s
fine bleeder dart]=])
expect('frostdamage',35,[=[black dart
ebony arrow_sadri
fine black dart]=])
expect('shockdamage',35,[=[carmine dart
fine carmine dart
her dart]=])
for tier,magnitude in pairs({weak=10,cruel=15,dire=20,special=25,exceptional=35})do
 assert(cfg.tiers[tier]==magnitude,'projectile tier changed: '..tier)
end
local function copy(value)
 if type(value)~='table' then return value end
 local out={};for key,entry in pairs(value)do out[key]=copy(entry)end;return out
end
local function equal(a,b)
 if type(a)~=type(b)then return false end
 if type(a)~='table'then return a==b end
 for key,value in pairs(a)do if not equal(value,b[key])then return false end end
 for key in pairs(b)do if a[key]==nil then return false end end;return true
end
local function count(rows)local n=0;for _ in pairs(rows)do n=n+1 end;return n end
local file=assert(io.open('scripts/Requiem/content.lua'))
local source=file:read('*a');file:close()
local body=assert(source:match('(local function registerSupernaturalWeaponEffects.-)\nlocal function registerDaedraControlSpells'))
local function load(profiles)
 local templates={}
 for _,id in ipairs({'firedamage','frostdamage','shockdamage','restorehealth','dispel',
  'demoralizecreature','demoralizehumanoid',balance.pureBonuses.effects.attackSpeed.id})do
  templates[id]={id=id,name='native '..id,original=true,baseCost=7,hasMagnitude=true,hasDuration=true}
 end
 local oldEnchants={unrelated_native={name='unreviewed native name',type=2,cost=17,charge=85,
  effects={{id='paralyze',range=0,area=10,duration=60,magnitudeMin=1,magnitudeMax=1}}}}
 for _,profile in ipairs(cfg.profiles)do
  oldEnchants[profile.sourceEnchantmentId]={name='native '..profile.sourceEnchantmentId,
   type=1,isAutocalc=true,cost=51,charge=102,effects={
    {id='poison',range=2,area=20,duration=120,magnitudeMin=1,magnitudeMax=50},
    {id='fortifyluck',range=0,area=0,duration=30,magnitudeMin=1,magnitudeMax=50}}}
 end
 local content={magicEffects={records=templates},enchantments={records=oldEnchants,
  TYPE={CastOnStrike=1,CastOnUse=2,ConstantEffect=3}},spells={records={},TYPE={Spell=1}},
  RANGE={Self=0,Touch=1,Target=2}}
 local enchantCfg=setmetatable({remainingMeleeOnStrike={profiles={}},elementalMelee={profiles={}},
  projectileEnchantments={profiles=profiles,durationSeconds=1}},{__index=balance.enchantingMvp})
 local testBalance=setmetatable({enchantingMvp=enchantCfg},{__index=balance})
 local chunk=assert(loadstring(body..'\nreturn registerSupernaturalWeaponEffects'))
 setfenv(chunk,setmetatable({content=content,balance=testBalance,LPreferred=function(key)return key end},{__index=_G}))
 return content,chunk()()
end
local baseline,baselineEffects=load({})
local actual,registeredEffects=load(cfg.profiles)
assert(registeredEffects==baselineEffects,'projectiles added a custom MagicEffect owner')
assert(equal(actual.magicEffects.records,baseline.magicEffects.records),'native/custom effects or names changed')
assert(equal(actual.spells.records,baseline.spells.records),'projectiles created a parallel spell payload')
for id,original in pairs(baseline.enchantments.records)do
 assert(equal(actual.enchantments.records[id],original),'existing/shared ENCH changed: '..id)
end
assert(count(actual.enchantments.records)==count(baseline.enchantments.records)+56)
local seen,byRecord,classes={},{},{}
for _,profile in ipairs(cfg.profiles)do
 local power=assert(expected[profile.recordId],'unexpected projectile source '..profile.recordId)
 assert(not byRecord[profile.recordId] and not seen[profile.enchantmentId])
 assert(cfg.byRecord[profile.recordId]==profile)
 assert(profile.element==power.element and profile.magnitude==power.magnitude,
  'projectile potency/mapping changed: '..profile.recordId)
 assert(profile.cost==0 and profile.charge==0 and profile.trigger=='on_strike')
 assert(profile.sourceWeaponType==11 or profile.sourceWeaponType==12 or profile.sourceWeaponType==13)
 assert(profile.enchantmentId~=profile.sourceEnchantmentId and not baseline.enchantments.records[profile.enchantmentId])
 classes[profile.sourceWeaponType]=true;byRecord[profile.recordId]=profile;seen[profile.enchantmentId]=true
 local native=assert(actual.enchantments.records[profile.enchantmentId],profile.recordId)
 assert(native.type==1 and native.isAutocalc==false and native.cost==0 and native.charge==0
  and #native.effects==1 and not native.template and not native.name)
 assert(not actual.enchantments.records[profile.enchantmentId..'_payload'],'projectile acquired a melee carrier')
 local effect=native.effects[1]
 assert(effect.id==power.element and effect.range==1 and effect.area==0 and effect.duration==1)
 assert(effect.magnitudeMin==power.magnitude and effect.magnitudeMax==power.magnitude)
 assert(not effect.attribute and not effect.skill)
end
assert(count(expected)==56 and count(byRecord)==56 and classes[11] and classes[12] and classes[13])
for _,id in ipairs({'reflect','poison','paralyze','damagefatigue'})do
 local invalid=copy(cfg.profiles[1]);invalid.element=id;invalid.effects[1].id=id
 local ok,reason=pcall(load,{invalid})
 assert(not ok and tostring(reason):find('Unsupported projectile enchantment',1,true),
  'LOAD accepted a non-elemental projectile: '..id)
end

-- Use the actual shared plans and source APIs: no new learning prohibition or
-- empty charge meter may be inferred from a consumed native projectile.
local records={}
local function no()return false end
local types={Weapon={TYPE={ShortBladeOneHand=0,LongBladeOneHand=1,LongBladeTwoHand=2,
 BluntOneHand=3,BluntTwoClose=4,BluntTwoWide=5,SpearTwoWide=6,AxeOneHand=7,AxeTwoHand=8,
 MarksmanBow=9,MarksmanCrossbow=10,MarksmanThrown=11,Arrow=12,Bolt=13},
 objectIsInstance=function(object)return object.weapon==true end,
 record=function(object)return records[type(object)=='string' and object or object.recordId]end},
 Armor={objectIsInstance=no},Clothing={objectIsInstance=no},Book={objectIsInstance=no},
 Item={itemData=function(item)return item.data end}}
package.loaded['openmw.types']=types
package.loaded['openmw.core']={magic={RANGE=actual.RANGE,ENCHANTMENT_TYPE=actual.enchantments.TYPE,
 enchantments={records=actual.enchantments.records},effects={records=actual.magicEffects.records}},
 l10n=function()return function(key)return key end end}
package.loaded['openmw.storage']={globalSection=function()return {getCopy=function()return {}end}end}
local catalog=require('scripts.Requiem.enchantment_catalog')
local rules=require('scripts.Requiem.enchanting_rules')
local bows=require('scripts.Requiem.bow_enchantments')
local staff=require('scripts.Requiem.staff_profiles')
local learnedBefore=table.concat(catalog.learnableKeys(),'|')
local function object(id,weaponType,enchant,script)
 records[id]={id=id,type=weaponType,enchant=enchant,mwscript=script or '',enchantCapacity=100}
 return {recordId=id,weapon=true,data={enchantmentCharge=999},isValid=function()return true end}
end
for _,profile in ipairs(cfg.profiles)do
 local item=object(profile.recordId,profile.sourceWeaponType,profile.enchantmentId)
 assert(not bows.source(item) and not bows.meleeSource(item) and not bows.isMeleeWeapon(item)
  and not bows.isOwnedMeleeSelector(item) and not staff.forItem(item),
  'native projectile entered an owned weapon casting/contact route: '..profile.recordId)
 assert(not rules.rechargeInfo(item),'zero-pool projectile exposed rechargeable charge')
 local allowed,reason=rules.canEnchantItem(item)
 assert(not allowed and reason=='unsupported-weapon-type','projectile entered ordinary item creation')
end
local flame=assert(byRecord['flame arrow'])
local ordinary=object(flame.recordId,12,flame.enchantmentId)
local nativeId='fixture_native_fire_arrow'
actual.enchantments.records[nativeId]={type=1,charge=10,cost=1,isAutocalc=false,
 effects={{id='firedamage',range=1,area=0,duration=2,magnitudeMin=1,magnitudeMax=4}}}
records[ordinary.recordId].enchant=nativeId
local before=assert(rules.disenchantPlan(ordinary))
records[ordinary.recordId].enchant=flame.enchantmentId
local after=assert(rules.disenchantPlan(ordinary))
assert(before.allowed and after.allowed and #before.teaches==1 and #after.teaches==1
 and before.teaches[1]=='fire_damage' and after.teaches[1]=='fire_damage',
 'native elemental ammo learning changed with its new fixed-power ENCH')
for _,case in ipairs({
 {'projectile_fixture_unique',12,'','unique-or-quest-id'},
 {'keening',0,'','unique-or-quest-id'},
 {'projectile_fixture_scripted',12,'native_fixture_script','script-sensitive'},
})do
 local plan=assert(rules.disenchantPlan(object(case[1],case[2],flame.enchantmentId,case[3])))
 assert(not plan.allowed and plan.reason==case[4],'native source policy was bypassed: '..case[1])
end
assert(table.concat(catalog.learnableKeys(),'|')==learnedBefore,'projectile LOAD added a learned archetype')
print('PASS actual projectile LOAD:56 private native Strike ENCH, independent Fire/Frost/Shock tiers/mappings, fixedTouch1s/area0/zeroPool, old/shared effects/names/ENCH/spells preserved, non-element rejection, native source isolation, existing learning guards and no creation/recharge')
