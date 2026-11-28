-- Actual resolver/native Bound drafts. Handling must remain independent of
-- damage identity; sources are reviewed IDs, never runtime mesh/name guesses.
local report=print
local f=dofile('tools/test_bound_weapon_item_records.lua')
local Weapon,W=f.Weapon,f.Weapon.TYPE
local armor=package.loaded['openmw.types'].Armor
armor.TYPE={}
for index,name in ipairs({'Helmet','Cuirass','LPauldron','RPauldron','LGauntlet','RGauntlet',
 'LBracer','RBracer','Greaves','Boots','Shield'})do armor.TYPE[name]=index end
local sections=f.storageSections
sections.RequiemSmithingUpgradeCache=sections.RequiemSmithingUpgradeCache or {}
sections.RequiemSmithingUpgradeCache.entries={};sections.RequiemSmithingUpgradeCache.variants={}
sections.RequiemWeaponPoisonCache=sections.RequiemWeaponPoisonCache or {}
sections.RequiemWeaponPoisonCache.origins={}
sections.RequiemEnchantingOrigins=sections.RequiemEnchantingOrigins or {}
sections.RequiemEnchantingOrigins.origins={}
sections.RequiemEnchantingOrigins.kinds={}
local originReads,originCopies=0,0
package.loaded['openmw.storage']={globalSection=function(name)
 local data=assert(sections[name],name)
 return {set=function(_,key,value)data[key]=value end,get=function(_,key)
  if name=='RequiemEnchantingOrigins'then originReads=originReads+1 end
  return data[key]
 end,getCopy=function(_,key)
  if name=='RequiemEnchantingOrigins'then originCopies=originCopies+1 end
  return data[key]
 end}
end}
package.loaded['openmw.interfaces']={}
local balance=require('scripts.Requiem.balance_config')
local cfg=balance.combat.meleeHandling
local helper=require('scripts.Requiem.melee_handling_rules')
local stats=require('scripts.Requiem.equipment_stats')
local mapping=require('scripts.Requiem.equipment_weapon_handling').items
local expected={
 dagger1H={1.30,.50,'shortBlade1H',2.50,1.30,W.ShortBladeOneHand},
 tanto1H={1.25,.50,'shortBlade1H',2.50,1.30,W.ShortBladeOneHand},
 shortsword1H={1.15,.55,'shortBlade1H',2.50,1.30,W.ShortBladeOneHand},
 wakizashi1H={1.20,.55,'shortBlade1H',2.50,1.30,W.ShortBladeOneHand},
 straightSword1H={1,.60,'longBlade1H',1.35,1,W.LongBladeOneHand},
 broadsword1H={.95,.60,'longBlade1H',1.35,1,W.LongBladeOneHand},
 sabre1H={1.05,.60,'longBlade1H',1.35,1,W.LongBladeOneHand},
 katana1H={1.10,.60,'longBlade1H',1.35,1,W.LongBladeOneHand},
 club1H={.90,.60,'blunt1H',1.30,.80,W.BluntOneHand},
 mace1H={.80,.60,'blunt1H',1.30,.80,W.BluntOneHand},
 axe1H={.90,.60,'axe1H',1.25,.90,W.AxeOneHand},
 claymore2H={.75,.75,'longBlade2H',1.25,.75,W.LongBladeTwoHand},
 daiKatana2H={.80,.75,'longBlade2H',1.25,.75,W.LongBladeTwoHand},
 axe2H={.70,.75,'axe2H',1,.70,W.AxeTwoHand},
 warhammer2H={.60,.75,'warhammer2H',1,.60,W.BluntTwoClose},
 staff2H={.85,.90,'staff2H',1.75,.85,W.BluntTwoWide},
 spear2H={.85,.90,'spear2H',1,.85,W.SpearTwoWide},
 halberd2H={.80,.90,'spear2H',1,.85,W.SpearTwoWide},
 longSpear2H={.80,1,'spear2H',1,.85,W.SpearTwoWide},
}
local function close(actual,wanted,label)
 assert(type(actual)=='number' and math.abs(actual-wanted)<1e-6,
  tostring(label)..': '..tostring(actual)..' expected '..wanted)
end
local function native(id,kind,extra)
 local fields={id=id,type=kind,name=id,speed=6.25,reach=3.25,weight=10,value=100,enchant='',
  model='native/'..id..'.nif',icon='native.dds',health=900,
  chopMinDamage=1,chopMaxDamage=12,slashMinDamage=2,slashMaxDamage=14,thrustMinDamage=3,thrustMaxDamage=16}
 for key,value in pairs(extra or {})do fields[key]=value end
 local record=f.record(fields);Weapon.records[id]=record
 return record
end
local n=0
for key,reference in pairs(expected)do
 n=n+1
 local profile=assert(helper.get(key))
 close(profile.speedRating,reference[1],key..' rating');close(profile.reach,reference[2],key..' reach')
 assert(profile.tempoProfile==reference[3])
 close(profile.nativeSpeed,reference[4]*reference[1]/reference[5],key..' native speed')
end
assert(n==19 and helper.get('unmanaged')==nil)
local count,seen=0,{}
for id,row in pairs(mapping)do
 count=count+1
 local fieldCount=0;for key in pairs(row)do fieldCount=fieldCount+1;assert(key=='handlingProfile')end
 assert(fieldCount==1,'handling layer wrote unrelated properties')
 local reference=assert(expected[row.handlingProfile],id)
 local rec=native(id,reference[6])
 local meta=assert(stats.getWeaponStats(rec))
 assert(meta.handlingProfile==row.handlingProfile and meta.handlingTempoProfile==reference[3],id)
 close(meta.handlingSpeedRating,reference[1],id);close(meta.reach,reference[2],id)
 close(meta.handlingNativeSpeed,reference[4]*reference[1]/reference[5],id)
 cfg.enabled=false
 local previous=assert(stats.getWeaponStats(rec))
 cfg.enabled=true
 for _,field in ipairs({'material','damageMaterial','bladeProfile','combatProfile','damage','minRatio','weight','rangedClass'})do
  assert(meta[field]==previous[field],id..' handling changed '..field)
 end
 assert(previous.handlingProfile==nil,'disabled handling retained an override')
 seen[row.handlingProfile]=true
end
assert(count==518)
for key in pairs(expected)do assert(seen[key],'unexercised handling subtype '..key)end
assert(originReads==0,'native metadata queries opened the generated enchanting origin projection')
local storm=stats.getWeaponStats(Weapon.records.we_stormforge)
assert(storm.handlingProfile=='halberd2H' and storm.combatProfile~='halberd2H',
 'Stormforge handling silently changed damage construction')
local unknown=native('excluded-external-fixture',W.SpearTwoWide)
assert(stats.getWeaponStats(unknown).handlingProfile==nil and stats.getWeaponStats(unknown).reach==3.25)
local bow=native('steel longbow',W.MarksmanBow)
assert(stats.getWeaponStats(bow).handlingProfile==nil and stats.getWeaponStats(bow).rangedClass=='heavy')
local iron=Weapon.records['iron longsword']
native('Generated:tempered',W.LongBladeOneHand)
sections.RequiemSmithingUpgradeCache.variants['generated:tempered']={originalRecordId=iron.id,multiplier=1.25}
native('Generated:enchanted',W.LongBladeOneHand)
local beforeOrigin=stats.getWeaponStats('Generated:enchanted')
local beforeValue=stats.getRequiemValue('Generated:enchanted')
sections.RequiemEnchantingOrigins.origins['generated:enchanted']='Generated:tempered'
sections.RequiemEnchantingOrigins.kinds['generated:enchanted']='weapon'
native('Generated:coated',W.LongBladeOneHand)
sections.RequiemWeaponPoisonCache.origins['generated:coated']='Generated:enchanted'
for _,id in ipairs({'Generated:tempered','Generated:enchanted','Generated:coated','rq_cursed_daedric_longsword'})do
 local rec=Weapon.records[id] or native(id,W.LongBladeOneHand)
 local meta=assert(stats.getWeaponStats(rec))
 assert(meta.handlingProfile=='straightSword1H',id)
 close(meta.reach,.60,id)
end
local afterOrigin=stats.getWeaponStats('Generated:enchanted')
assert(afterOrigin.recordId==beforeOrigin.recordId and afterOrigin.recordId=='generated:enchanted')
for _,field in ipairs({'known','entry','material','damageMaterial','bladeProfile','combatProfile','damage','minRatio','weight'})do
 assert(afterOrigin[field]==beforeOrigin[field],'handling-only origin changed '..field)
end
assert(stats.getRequiemValue('Generated:enchanted')==beforeValue,'handling-only origin changed created value')
assert(originReads>0 and originCopies==0,'runtime origin lookup copied a complete shared registry')
report('PASS:19 independent handling targets/all518 reviewed metadata identities; native/disabled/unmanaged/ranged behavior, unchanged damage/skills metadata, Stormforge isolation and actual temper/enchant/poison/cursed origins')

local bound={
 {'dagger','daedric dagger','dagger1H'},{'tanto','daedric tanto','tanto1H'},
 {'shortsword','daedric shortsword','shortsword1H'},{'longsword','daedric longsword','straightSword1H'},
 {'katana','daedric katana','katana1H'},{'greatsword','daedric claymore','claymore2H'},
 {'waraxe','daedric war axe','axe1H'},{'battleaxe','daedric battle axe','axe2H'},
 {'mace','daedric mace','mace1H'},{'warhammer','daedric warhammer','warhammer2H'},
 {'staff','daedric staff','staff2H'},{'spear','daedric spear','spear2H'},
}
-- Existing fixture has cached four shape records; reset its current-version
-- record cache to exercise every new draft against the native templates below.
f.reload(nil)
for _,row in ipairs(bound)do
 local reference=expected[row[3]]
 local template=native(row[2],reference[6])
 for _,maelstrom in ipairs({false,true})do
  local item=f.create('requiem_bound_'..row[1],maelstrom,false)
  local rec=assert(Weapon.record(item))
  close(rec.speed,reference[4]*reference[1]/reference[5],row[1]..' draft speed')
  close(rec.reach,reference[2],row[1]..' draft reach')
  assert(rec.model==template.model and rec.chopMaxDamage==template.chopMaxDamage and template.speed==6.25)
  for _,value in ipairs({item,rec,rec.id})do
   local meta=assert(stats.getWeaponStats(value))
   assert(meta.boundWeapon and meta.handlingProfile==row[3])
   close(meta.handlingNativeSpeed,rec.speed,row[1]..' native/metadata parity')
   assert(meta.damageMaterial==(maelstrom and 'ebony' or 'orcish'))
  end
 end
end
for _,row in ipairs({{'heavy_bow','daedric long bow',W.MarksmanBow},
 {'heavy_crossbow','t_dae_regular_crossbow_01',W.MarksmanCrossbow}})do
 native(row[2],row[3])
 local item=f.create('requiem_bound_'..row[1],false,false)
 local rec=Weapon.record(item)
 assert(rec.speed==6.25 and rec.reach==3.25 and stats.getWeaponStats(rec).handlingProfile==nil)
end
local save=f.owner().engineHandlers.onSave()
local first=f.create('requiem_bound_spear',false,false)
f.values[first].enchantmentCharge=17
f.reload(save)
local second=f.create('requiem_bound_spear',false,false)
assert(second.recordId==first.recordId and f.values[first].enchantmentCharge==17,
 'current Bound cache load changed records or refilled an existing item')
report('PASS:actual GLOBAL drafts for all12 Bound melee forms/base+Maelstrom; item/native-record/ID classifier parity, immutable source/native damage, unchanged Bound bow/crossbow and current-save record cache/no refill')
