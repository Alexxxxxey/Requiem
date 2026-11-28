-- Actual equipment metadata, smithing rules and GLOBAL handlers; mocked native records.
-- Native projectile type owns the exclusion; crafting and non-projectile upgrades remain.
local report=print
local function copy(value)
 if type(value)~='table'then return value end
 local out={};for key,entry in pairs(value)do out[key]=copy(entry)end;return out
end
local sections={RequiemSmithingUpgradeCache={entries={},variants={}},
 RequiemWeaponPoisonCache={origins={},items={},coats={}},RequiemEnchantingOrigins={origins={}},
 RequiemBoundWeaponRecords={},RequiemDaedraEquipmentOrigins={origins={}}}
local counters={}
local function touch(key)counters[key]=(counters[key]or 0)+1 end
local function resetCounters()counters={}end
package.loaded['openmw.storage']={globalSection=function(name)
 local data=assert(sections[name],name)
 return {get=function(_,key)return data[key]end,getCopy=function(_,key)return copy(data[key])end,
  set=function(_,key,value)touch('storage');data[key]=copy(value)end}
end}
local Weapon,Armor={TYPE={}},{TYPE={}}
for index,name in ipairs({'ShortBladeOneHand','LongBladeOneHand','LongBladeTwoHand',
 'BluntOneHand','BluntTwoClose','BluntTwoWide','SpearTwoWide','AxeOneHand','AxeTwoHand',
 'MarksmanBow','MarksmanCrossbow','MarksmanThrown','Arrow','Bolt'})do Weapon.TYPE[name]=index-1 end
for index,name in ipairs({'Helmet','Cuirass','LPauldron','RPauldron','Greaves','Boots',
 'LGauntlet','RGauntlet','Shield','LBracer','RBracer'})do Armor.TYPE[name]=index-1 end
local W=Weapon.TYPE
assert(W.MarksmanThrown==11 and W.Arrow==12 and W.Bolt==13)
local weapons,armors={},{}
local function lookup(records,value)
 local id=type(value)=='string'and value or value and(value.recordId or value.id)
 return id and records[id:lower()]or nil
end
Weapon.record=function(value)return lookup(weapons,value)end;Weapon.records=weapons
Armor.record=function(value)return lookup(armors,value)end;Armor.records=armors
Weapon.objectIsInstance=function(value)return type(value)=='table'and value.type==Weapon end
Armor.objectIsInstance=function(value)return type(value)=='table'and value.type==Armor end
local function record(id,kind,extra)
 local rec={id=id,name=id,type=kind,weight=3,value=100,health=400,speed=1,reach=1,
  model='meshes/weapons/native.nif',enchant='',chopMinDamage=1,chopMaxDamage=10,
  slashMinDamage=1,slashMaxDamage=10,thrustMinDamage=1,thrustMaxDamage=10}
 for key,value in pairs(extra or {})do rec[key]=value end
 weapons[id:lower()]=rec;return rec
end
local serial=0
local function item(rec,kind,count)
 serial=serial+1
 local obj={id='object:'..serial,recordId=rec.id,type=kind or Weapon,count=count or 2,data={enchantmentCharge=37}}
 function obj:isValid()return not self.invalid end
 function obj:remove(amount)touch('remove');self.count=self.count-(amount or self.count);self.invalid=self.count==0 end
 function obj:moveInto(inv)touch('move');inv.items[#inv.items+1]=self end
 return obj
end
local Actor={inventory=function(actor)touch('inventory');return actor.inventory end}
package.loaded['openmw.types']={Weapon=Weapon,Armor=Armor,Actor=Actor,
 Item={itemData=function(obj)touch('itemData');return obj.data end}}
package.loaded['openmw.interfaces']={}
-- This fixture has only the equipment under test, not the complete native
-- named-armor catalog needed by the independent exact-price import.
package.loaded['scripts.Requiem.equipment_armor_economy_balance']={items={}}
package.loaded['scripts.Requiem.pure_bonuses']={effectMagnitude=function()return 0 end}
package.loaded['openmw.core']={l10n=function()return function(key)return key end end,
 magic={enchantments={records={projectile_enchantment={effects={{id='firedamage'}}}}}}}
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}

local roster,rosterIds={},{}
local csv=assert(io.open('docs/data/thrown_damage_audit_20261019/included_weapons.csv'))
assert(csv:read('*l'):match('^id,name,source,scope,kind,material,craftable,'))
for line in csv:lines()do
 local id=assert(line:match('^([^,]+),'))
 assert(not rosterIds[id],id);rosterIds[id]=true
 local rec=record(id,W.MarksmanThrown);roster[#roster+1]=rec
end
csv:close();assert(#roster==52,'reviewed native/curated thrown roster changed')
local balance=require('scripts.Requiem.balance_config')
for _,profile in ipairs(balance.enchantingMvp.projectileEnchantments.profiles)do
 local rec=weapons[profile.recordId]
 if rec then rec.enchant=profile.enchantmentId end
end
local recipes,recipeCount={},0
for _,recipe in ipairs(require('scripts.Requiem.crafting_recipe_data').smithing)do
 if rosterIds[recipe.result]then
  assert(not recipes[recipe.result],'duplicate thrown recipe')
  recipes[recipe.result]=recipe;recipeCount=recipeCount+1
  assert(#recipe.ingredients>0 and recipe.perkKey,'thrown crafting requirements erased')
 end
end
assert(recipeCount==26,'projectile tempering exclusion changed the26 crafting recipes')

local melee=record('iron longsword',W.LongBladeOneHand)
local armor={id='iron_cuirass',name='Iron Cuirass',type=Armor.TYPE.Cuirass,
 weight=30,value=100,health=400,armor=10,enchant=''}
armors[armor.id]=armor
local stats=require('scripts.Requiem.equipment_stats')
local rules=require('scripts.Requiem.smithing_upgrade_rules')
local excluded={}
local function deny(rec,expectedCraftable)
 local obj=item(rec);excluded[#excluded+1]=obj
 for _,value in ipairs({obj,rec,rec.id})do
  assert(stats.isTemperingExcludedWeapon(value),'native projectile type was not excluded: '..rec.id)
  assert(not stats.isUpgradeable(value),'projectile remained upgradeable: '..rec.id)
  local entry=assert(stats.getEntry(value),'missing final projectile policy')
  assert(entry.kind=='weapon'and entry.upgradeable==false)
  assert(entry.craftable==expectedCraftable,'craftability changed: '..rec.id)
  local policy=expectedCraftable and 'craft_only'or 'excluded'
  assert(entry.smithingPolicy==policy and stats.smithingPolicy(value)==policy)
  local weaponStats=assert(stats.getWeaponStats(value))
  assert(weaponStats.entry.upgradeable==false and weaponStats.entry.smithingPolicy==policy,
   'combat metadata exposed a temperable projectile')
 end
 local resolved=rules.resolve(obj)
 assert(resolved.upgradeable==false and resolved.reason=='ammo','smithing resolver diverged: '..rec.id)
 return obj
end
for _,rec in ipairs(roster)do deny(rec,recipes[rec.id]~=nil)end
for _,id in ipairs({'centurion_projectile_dart','centurion_projectile_dart_shock'})do
 local rec=assert(weapons[id]);local observed=assert(stats.getWeaponStats(rec))
 assert(observed.material=='dwemer'and observed.damageMaterial=='dwemer'and observed.explicitMaterial==true)
 assert(stats.materialState(rec)=='known','Centurion darts lost physical material knowledge')
end
for _,pair in ipairs({{'iron arrow',W.Arrow},{'steel bolt',W.Bolt}})do
 local rec=record(pair[1],pair[2]);deny(rec,stats.isCraftable(rec))
end
for _,kind in ipairs({W.MarksmanThrown,W.Arrow,W.Bolt})do
 for _,prefix in ipairs({'external_unknown_','Generated:enchanted-'})do
  local rec=record(prefix..kind,kind,{enchant='projectile_enchantment'})
  deny(rec,false)
  local entry=stats.getEntry(rec);local material,known=stats.materialKey(rec)
  assert(entry.material==nil and material=='basic'and known==false,'unknown projectile acquired invented material')
 end
end
-- Provenance cannot smuggle an excluded runtime type through a temperable base.
local transformed=record('Generated:projectile-from-melee',W.Arrow,{enchant='projectile_enchantment'})
sections.RequiemWeaponPoisonCache.origins[transformed.id:lower()]=melee.id
deny(transformed,true)
for _,rec in ipairs({melee,armor})do
 local kind=rec==armor and Armor or Weapon
 for _,value in ipairs({item(rec,kind),rec,rec.id})do
  assert(not stats.isTemperingExcludedWeapon(value),'non-WEAP/projectile was rejected')
  assert(stats.isUpgradeable(value),'ordinary equipment lost tempering')
 end
 assert(rules.resolve(item(rec,kind)).upgradeable,'ordinary smithing rules regressed')
end

-- Exercise real backend admission before any tool, inventory, price, record or
-- item mutation. Helpers unrelated to the new type gate are narrow engine mocks.
package.loaded['scripts.Requiem.smithing_tools']={
 hasSelectedHammer=function()touch('tool');return true end,
 prepareUse=function()touch('tool');return {cost=0} end,
 consumeUse=function()return true end,
}
package.loaded['scripts.Requiem.service_pricing']={smithingTemperValue=function()touch('price');return 150 end,
 serviceCost=function()touch('price');return 10 end}
local function draft(kind,data)touch('draft');local out=copy(data);out.recordKind=kind;return out end
Weapon.createRecordDraft=function(data)return draft('weapon',data)end
Armor.createRecordDraft=function(data)return draft('armor',data)end
local generated=0
package.loaded['openmw.world']={createRecord=function(data)
 touch('createRecord');generated=generated+1
 local rec=copy(data.template);rec.id='Generated:smithing-test-'..generated;rec.name=data.name;rec.value=data.value
 local records=data.recordKind=='weapon'and weapons or armors
 records[rec.id:lower()]=rec;return rec
end,createObject=function(id,count)
 touch('createObject');local rec=weapons[id:lower()]or armors[id:lower()]or {id=id}
 return item(rec,armors[id:lower()]and Armor or Weapon,count or 1)
end}
local server=dofile('scripts/Requiem/smithing_upgrade_global.lua')
local function actorWithInventory(source)
 local actor={events={}};actor.inventory={items={source}}
 function actor:sendEvent(name,data)self.events[#self.events+1]={name=name,data=data}end
 function actor.inventory:getAll(kind)
  local out={};for _,obj in ipairs(self.items)do if obj.count>0 and obj.type==kind then out[#out+1]=obj end end;return out
 end
 function actor.inventory:findAll(id)
  touch('findAll');local out={}
  for _,obj in ipairs(self.items)do if obj.recordId==id and obj.count>0 then out[#out+1]=obj end end;return out
 end
 function actor.inventory:countOf(id)
  touch('countOf');local count=0
  for _,obj in ipairs(self.items)do if obj.recordId==id then count=count+obj.count end end;return count
 end
 actor.inventory.items[#actor.inventory.items+1]=item({id='iron_ingot'},nil,10)
 actor.inventory.items[#actor.inventory.items+1]=item({id='gold_001'},nil,100)
 return actor
end
local function request(actor,obj,service)
 return {actor=actor,item=obj,token=83,tier=1,multiplier=balance.perks.smithing.tempering.tiers[1].multiplier,material='iron',
  originalRecordId=melee.id,requiredToolQuality=1,toolRecordId='repair_master_01',serviceMode=service,
  ingredients={{recordId='iron_ingot',count=2}}}
end
for _,obj in ipairs(excluded)do
 for _,service in ipairs({false,true})do
  for _,handler in ipairs({'RequiemSmithingApplyVariant','RequiemSmithingConsumeProtectedMaterials'})do
   local actor=actorWithInventory(obj);local before=obj.count
   resetCounters();server.eventHandlers[handler](request(actor,obj,service))
   assert(#actor.events==1,'missing single negative smithing acknowledgement')
   local event=actor.events[1]
   assert(event.data.reason=='ammo'and obj.count==before,'backend accepted/spent a projectile')
   if handler=='RequiemSmithingApplyVariant'then assert(event.name=='RequiemSmithingVariantFailed')
   else assert(event.name=='RequiemSmithingProtectedMaterialsResult'and event.data.ok==false and event.data.token==83)end
   assert(next(counters)==nil,'projectile rejection touched tools/resources/records: '..obj.recordId)
  end
 end
end
-- A legitimate held source cannot request a projectile result record. The
-- service path also proves rejection precedes price/gold and variant creation.
do
 local obj=item(melee);local actor=actorWithInventory(obj);local data=request(actor,obj,true)
 data.originalRecordId='steel throwing knife'
 resetCounters();server.eventHandlers.RequiemSmithingApplyVariant(data)
 assert(#actor.events==1 and actor.events[1].name=='RequiemSmithingVariantFailed')
 assert(actor.events[1].data.reason=='ammo'and obj.count==2)
 assert(next(counters)==nil,'mixed projectile result touched resources/records/pricing')
end
-- Positive controls prove the negative backend checks did not pass because all
-- requests fail or because the fixture lacks inventory/record mutation support.
for _,rec in ipairs({melee,armor})do
 for _,handler in ipairs({'RequiemSmithingApplyVariant','RequiemSmithingConsumeProtectedMaterials'})do
  local kind=rec==armor and Armor or Weapon;local obj=item(rec,kind)
  local actor=actorWithInventory(obj);local data=request(actor,obj,false);data.originalRecordId=rec.id
  resetCounters();server.eventHandlers[handler](data)
  assert(#actor.events==1 and counters.tool==1,'legitimate smithing did not pass tool admission')
  assert(actor.inventory:countOf('iron_ingot')==8,'legitimate smithing did not consume its materials')
  local event=actor.events[1]
  if handler=='RequiemSmithingApplyVariant'then
   assert(event.name=='RequiemSmithingVariantApplied'and counters.createRecord==1 and counters.createObject==1)
   assert(obj.count==1 and event.data.newItem.count==1)
  else
   assert(event.name=='RequiemSmithingProtectedMaterialsResult'and event.data.ok==true)
   assert(obj.count==2 and not counters.createRecord and not counters.createObject)
  end
 end
end
report('PASS projectile smithing:52 thrown/26 preserved recipes; actual native type across records/objects/IDs, unknown/generated/enchanted, Dwemer darts; both GLOBAL gates mutation-free and ordinary weapon/armor upgrades intact')
