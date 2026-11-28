-- Actual GLOBAL record creation plus actual Bound classification. Native-shaped
-- immutable records distinguish item-only tanto/katana models from base spells.
local report=print
local function copy(value)
 if type(value)~='table' then return value end
 local result={};for key,entry in pairs(value)do result[key]=copy(entry)end;return result
end
local recordData=setmetatable({},{__mode='k'})
local function record(fields)
 local value=newproxy(true);recordData[value]=fields
 getmetatable(value).__index=fields
 getmetatable(value).__newindex=function()error('native records are read-only')end
 return value
end
local names={BoundTantoName='Bound Tanto',BoundKatanaName='Bound Katana',
 SpellBoundDaggerName='Bound Dagger',SpellBoundLongswordName='Bound Longsword'}
local core={l10n=function(_,locale)
 assert(locale=='en');return function(key)return names[key] or key end
end,magic={effects={records={}},RANGE={Self=0,Touch=1,Target=2},ENCHANTMENT_TYPE={CastOnStrike=1,CastOnUse=2},
 enchantments={records={},createRecordDraft=function(data)return {kind='enchantment',fields=copy(data)}end}}}
local Weapon={TYPE={ShortBladeOneHand=0,LongBladeOneHand=1,LongBladeTwoHand=2,
 BluntOneHand=3,BluntTwoClose=4,BluntTwoWide=5,SpearTwoWide=6,AxeOneHand=7,AxeTwoHand=8,
 MarksmanBow=9,MarksmanCrossbow=10,MarksmanThrown=11,Arrow=12,Bolt=13},records={}}
Weapon.objectIsInstance=function(value)return value and Weapon.records[value.recordId]~=nil end
local templates={
 ['daedric tanto']={type=0,model='native/tanto.nif',icon='native/tanto.dds'},
 ['daedric dagger']={type=0,model='native/dagger.nif',icon='native/dagger.dds'},
 ['daedric katana']={type=1,model='native/katana.nif',icon='native/katana.dds'},
 ['daedric longsword']={type=1,model='native/longsword.nif',icon='native/longsword.dds'},
}
for id,fields in pairs(templates)do
 fields.id=id;fields.name=id;fields.enchant='';fields.value=4000;fields.weight=11
 Weapon.records[id]=record(copy(fields))
end
local drafts,weaponCreates,enchantCreates={},0,0
Weapon.createRecordDraft=function(data)
 assert(recordData[data.template],'createRecordDraft needs native template')
 local allowed={template=true,name=true,value=true,isMagical=true,enchant=true,speed=true,reach=true}
 local fields=copy(recordData[data.template])
 for key,value in pairs(data)do assert(allowed[key],key);if key~='template' then fields[key]=value end end
 drafts[#drafts+1]={template=data.template,fields=copy(fields)}
 return {kind='weapon',fields=fields}
end
Weapon.record=function(value)
 if type(value)=='string' then return Weapon.records[value]end
 if type(value)=='table' and value.recordId then return Weapon.records[value.recordId]end
 error('Weapon.record expects an ID or GameObject, not a native record view')
end
local items,values,events={},{},{}
local actor={id='player',isValid=function()return true end}
local inventory={getAll=function()
 local all={};for _,item in ipairs(items)do if item:isValid() then all[#all+1]=item end end;return all
end}
local world={createRecord=function(draft)
 local id
 if draft.kind=='weapon' then
  weaponCreates=weaponCreates+1;id='Generated:weapon:'..weaponCreates
  draft.fields.id=id;Weapon.records[id]=record(copy(draft.fields));return Weapon.records[id]
 end
 assert(draft.kind=='enchantment');enchantCreates=enchantCreates+1;id='Generated:enchantment:'..enchantCreates
 draft.fields.id=id;core.magic.enchantments.records[id]=record(copy(draft.fields))
 return core.magic.enchantments.records[id]
end,createObject=function(id,count)
 assert(Weapon.records[id] and count==1)
 local item={id='object:'..(#items+1),recordId=id,count=count,valid=true,
  isValid=function(object)return object.valid end,
  moveInto=function(object,inv)assert(inv==inventory);object.parentContainer=actor end,
  remove=function(object,n)assert(n==object.count);object.count=0;object.valid=false end}
 items[#items+1]=item;values[item]={};return item
end}
function actor:sendEvent(name,data)events[#events+1]={name=name,data=data}end
package.loaded['openmw.core']=core
package.loaded['openmw.world']=world
package.loaded['openmw.interfaces']={}
package.loaded['openmw.types']={Weapon=Weapon,Armor={record=function()return nil end},
 Actor={inventory=function(value)assert(value==actor);return inventory end},
 Item={itemData=function(item)return assert(values[item])end}}
local storageSections={}
package.loaded['openmw.storage']={globalSection=function(name)
 storageSections[name]=storageSections[name] or {}
 local data=storageSections[name]
 return {get=function(_,key)return data[key]end,getCopy=function(_,key)return copy(data[key])end,
  set=function(_,key,value)data[key]=copy(value)end}
end}
package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end}
local owner=dofile('scripts/Requiem/bound_weapons_global.lua')
local classifier=require('scripts.Requiem.bound_equipment')
local registry=require('scripts.Requiem.bound_weapon_records')
local function create(logical,maelstrom,banishment)
 local before=#events
 owner.eventHandlers.RequiemBoundWeaponCreate({actor=actor,token='cast:'..(#items+1),
  itemId=logical,spellId='same-base-spell',activeSpellId='marker',
  mysticMaelstrom=maelstrom,mysticBanishment=banishment,mysticDisruption=true})
 assert(#events==before+1)
 local reply=events[#events];assert(reply.name=='RequiemBoundWeaponCreated' and reply.data.ok)
 return reply.data.item,reply.data
end
for _,shape in ipairs({{'tanto','dagger',0,'BoundTantoName'},{'katana','longsword',1,'BoundKatanaName'}})do
 local kind,base,nativeType,nameKey=unpack(shape)
 for _,flags in ipairs({{false,false},{true,false},{false,true},{true,true}})do
  local maelstrom,banishment=unpack(flags)
  local object,reply=create('requiem_bound_'..kind,maelstrom,banishment)
  local actual=assert(Weapon.record(object))
  assert(actual.model==templates['daedric '..kind].model and actual.icon==templates['daedric '..kind].icon)
  assert(actual.model~=templates['daedric '..base].model,'item shape fell back to its learned spell template')
  assert(actual.name==names[nameKey] and actual.type==nativeType and actual.value==0 and actual.isMagical)
  assert(values[object].enchantmentCharge==100000 and object.parentContainer==actor)
  for _,input in ipairs({object,actual,object.recordId})do
   local state=assert(classifier.weaponState(input),'item/record/ID lost Bound classification')
   assert(state.isBoundWeapon and state.material=='bound' and state.mysticMaelstrom==maelstrom)
   assert(state.damageMaterial==(maelstrom and 'ebony' or 'orcish'))
  end
  local enchant=actual.enchant~='' and core.magic.enchantments.records[actual.enchant] or nil
  if not maelstrom and not banishment then assert(not enchant)
  else
   assert(enchant.type==2 and enchant.charge==100000 and enchant.cost==1)
   assert(#enchant.effects>0)
   for _,effect in ipairs(enchant.effects)do
    assert(require('scripts.Requiem.equipment_display_effects').isDisplayEffect(effect),
     'held Bound selector contains a real native AI payload')
   end
   local entry=assert(registry.get(object.recordId))
   local payload=assert(core.magic.enchantments.records[entry.payloadEnchantmentId])
   assert(entry.enchantmentId==actual.enchant and entry.payloadEnchantmentId~=actual.enchant,
    'Bound payload must be separate from the held selector')
   assert(payload.charge==enchant.charge and payload.cost==enchant.cost)
   local ids={};for _,effect in ipairs(payload.effects)do ids[effect.id]=true end
   assert((ids.soultrap==true)==maelstrom)
   assert((ids.requiem_banish_daedra_weapon==true)==banishment)
   assert((ids.requiem_turn_undead_weapon==true)==banishment)
   assert(#payload.effects==(maelstrom and 1 or 0)+(banishment and 2 or 0) and not ids.reflect)
  end
  -- Current-save GLOBAL cache reuses the existing generated record, without
  -- replacing live items or restoring any health/charge/lifetime.
  local saved=owner.engineHandlers.onSave();local createdBefore=weaponCreates
  local enchantsBefore=enchantCreates
  values[object].enchantmentCharge=72
  owner=dofile('scripts/Requiem/bound_weapons_global.lua');owner.engineHandlers.onLoad(saved)
  local same=create('requiem_bound_'..kind,maelstrom,banishment)
  assert(same.recordId==object.recordId and weaponCreates==createdBefore and enchantCreates==enchantsBefore,
   'current-save cache recreated a weapon, selector or logical payload')
  assert(values[object].enchantmentCharge==72,'cache load refilled the current item')
  owner.eventHandlers.RequiemBoundWeaponCleanup({actor=actor,token=reply.token,item=object})
  assert(not object:isValid() and same:isValid())
 end
 -- The learned base spell still generates its original dagger/longsword model.
 local ordinary=create('requiem_bound_'..base,false,false)
 assert(Weapon.record(ordinary).model==templates['daedric '..base].model)
end
assert(weaponCreates==10 and enchantCreates==6,'bounded per-shape/per-trait selector/payload cache changed')
for id,fields in pairs(templates)do
 local actual=Weapon.records[id]
 assert(actual.id==id and actual.name==id and actual.enchant=='' and actual.value==4000)
 assert(actual.model==fields.model and actual.icon==fields.icon,'native template mutated')
end
owner.eventHandlers.RequiemBoundWeaponPurge({actor=actor,reply=true})
for _,object in ipairs(items)do assert(not object:isValid(),'owned generated item survived purge')end
assert(events[#events].name=='RequiemBoundWeaponPurged')
report('PASS actual GLOBAL item-only Bound Tanto/Katana: distinct native template/model/icon/name, immutable source, base/Maelstrom/Banishment signatures, item/native-record/ID Bound identity, current-save cache/no refill, ordinary base spells unchanged, cleanup/purge')
local blade=create('requiem_bound_katana',true,false)
local bladeEntry=assert(registry.get(blade.recordId))
assert(bladeEntry.melee and bladeEntry.logicalId=='requiem_bound_katana')
assert(bladeEntry.enchantmentId==Weapon.record(blade).enchant)
assert(bladeEntry.payloadEnchantmentId~=bladeEntry.enchantmentId)
assert(registry.get('Generated:foreign-bound-name-copy')==nil)
local strikeRules=require('scripts.Requiem.bow_enchantments')
local _,bladeEnchant,descriptor=strikeRules.meleeSource(blade)
assert(descriptor.generic and descriptor.free and descriptor.sourceKind=='bound'
 and descriptor.effects==bladeEnchant.effects and strikeRules.shotCost(bladeEnchant,.4,descriptor)==0,
 'registered Bound lost its free owned payload')
assert(require('scripts.Requiem.equipment_display_effects').matchesContact(
 core.magic.enchantments.records[bladeEntry.enchantmentId].effects,bladeEnchant.effects)
 and bladeEnchant.effects==core.magic.enchantments.records[bladeEntry.payloadEnchantmentId].effects,
 'Bound source resolved the empty held selector instead of its logical payload')
local sourceFields=copy(recordData[Weapon.record(blade)])
sourceFields.id='Generated:foreign-bound-name-copy'
Weapon.records[sourceFields.id]=record(sourceFields)
local foreign={recordId=sourceFields.id,isValid=function()return true end}
assert(classifier.weaponState(foreign),'name fixture should still classify its physical Bound shape')
assert(not strikeRules.meleeSource(foreign),'name/ENCH clone gained free Bound enchantment authority')
local policies=require('scripts.Requiem.enchanting_item_overrides')
assert(policies.resolvePolicy(blade,Weapon.record(blade)).disenchantable==false,
 'temporary registered Bound became a learning source')
local learn=require('scripts.Requiem.enchanting_rules').disenchantPlan(blade)
assert(not learn.allowed and learn.reason=='item-blocked','Bound Soultrap could teach a permanent archetype')
local transformed='Generated:bound-tempered'
local transformedFields=copy(recordData[Weapon.record(blade)]);transformedFields.id=transformed
Weapon.records[transformed]=record(transformedFields)
storageSections.RequiemSmithingUpgradeCache.variants={
 [transformed:lower()]={originalRecordId=blade.recordId,multiplier=1.2}}
local derivative={recordId=transformed,isValid=function()return true end}
assert(select(3,strikeRules.meleeSource(derivative)).free
 and not require('scripts.Requiem.enchanting_rules').disenchantPlan(derivative).allowed,
 'registered transformation lost Bound payment/learning policy')
for _,row in ipairs({{'heavy_bow','daedric long bow',Weapon.TYPE.MarksmanBow},
 {'heavy_crossbow','t_dae_regular_crossbow_01',Weapon.TYPE.MarksmanCrossbow}})do
 Weapon.records[row[2]]=record({id=row[2],name=row[2],type=row[3],enchant='',speed=1,reach=1,
  model='native/'..row[1]..'.nif',icon='native.dds',weight=10,value=100})
 local ranged=create('requiem_bound_'..row[1],true,false)
 local rec=Weapon.record(ranged)
 local rangedEnchant=core.magic.enchantments.records[rec.enchant]
 assert(rangedEnchant.type==core.magic.ENCHANTMENT_TYPE.CastOnStrike
  and #rangedEnchant.effects==1 and rangedEnchant.effects[1].id=='soultrap')
 assert(not strikeRules.meleeSource(ranged),'ranged Bound entered melee source selection')
 if row[3]==Weapon.TYPE.MarksmanBow then assert(strikeRules.source(ranged))end
 assert(rec.enchant~=bladeEntry.enchantmentId,'melee/ranged reused the same trait ENCH')
 local entry=assert(registry.get(ranged.recordId))
 assert(not entry.melee and entry.logicalId=='requiem_bound_'..row[1] and entry.enchantmentId==rec.enchant)
 assert(not entry.payloadEnchantmentId or entry.payloadEnchantmentId=='',
  'native ranged Bound acquired a separate melee payload')
end
local saved=copy(owner.engineHandlers.onSave())
local melee,ranged=0,0
for key in pairs(saved.generatedEnchantments)do
 if key:match('^melee:')then melee=melee+1 elseif key:match('^ranged:')then ranged=ranged+1 end
end
assert(melee==3 and ranged==1,'trait cache must be explicitly partitioned by transport')
values[blade].enchantmentCharge=19
owner.engineHandlers.onNewGame();assert(registry.get(blade.recordId)==nil)
owner.engineHandlers.onLoad(saved)
assert(registry.get(blade.recordId).enchantmentId==bladeEntry.enchantmentId
 and registry.get(blade.recordId).payloadEnchantmentId==bladeEntry.payloadEnchantmentId
 and values[blade].enchantmentCharge==19)
report('PASS Bound paid-source registry derives from existing save state; empty held melee selector/real logical payload and native ranged isolation, false-name rejection, new-game clearing and current-load projection/no refill')
return {Weapon=Weapon,core=core,record=record,create=create,values=values,items=items,storageSections=storageSections,
 owner=function()return owner end,reload=function(state)
  owner=dofile('scripts/Requiem/bound_weapons_global.lua');owner.engineHandlers.onLoad(state)
 end}
