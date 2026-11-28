-- Actual GLOBAL summon/inventory owner and LOCAL equipment bridge. Engine
-- inventory realization, object creation and current-save references are mocked.
local report=print
local nativeType=type
-- Model the native ObjectList type as well as its potentially live contents.
-- ipairs still uses the backing indexed fixture; consumers cannot require a
-- Lua-table return from the actual engine API.
type=function(value)
 if nativeType(value)=='table' and rawget(value,'nativeObjectList') then return 'userdata'end
 return nativeType(value)
end
local balance=require('scripts.Requiem.balance_config')
local cfg=balance.creatures.humanoidEquipment
local identity=require('scripts.Requiem.daedra_equipment_rules')
local items,actors,records={},{},{}
local nextItem,nextActor,nextRecord=0,0,0
local missing,failMove
local paused=false
local failTeleport=false
local localScripts={}
local types={Actor={},Creature={},Weapon={},Armor={TYPE={Shield=4}}}
local Actor=types.Actor
Actor.EQUIPMENT_SLOT={CarriedRight=1,CarriedLeft=2,Helmet=3}
Actor.objectIsInstance=function(a)return a and a.kind=='creature'end
Actor.isDead=function(a)return a.health.current<=0 end
Actor.getEquipment=function(a)local out={};for k,v in pairs(a.equipment)do out[k]=v end;return out end
Actor.setEquipment=function(a,eq)
 a.equips=(a.equips or 0)+1
 if a.rejectEquipment then error('engine equipment unavailable')end
 if a.deferEquipment then a.queuedEquipment=eq else a.equipment=eq end
end
Actor.inventory=function(a)a.inventoryReads=(a.inventoryReads or 0)+1;return a.inventory end
Actor.spells=function(a)return {add=function(_,id)a.learned[id]=true end,
 remove=function(_,id)a.learned[id]=nil;a.removedSpells[#a.removedSpells+1]=id end}end
Actor.activeSpells=function(a)return setmetatable(a.active,{__index={remove=function(_,id)
 for key,entry in pairs(a.active)do if entry.activeSpellId==id then a.active[key]=nil end end
end}})end
Actor.stats={dynamic={},ai={}}
Actor.stats.level=function(a)return a.level end
for _,key in ipairs({'health','magicka','fatigue'})do local k=key;Actor.stats.dynamic[k]=function(a)return a[k]end end
for _,key in ipairs({'fight','alarm','flee','hello'})do local k=key;Actor.stats.ai[k]=function(a)return a.ai[k]end end
types.Creature.objectIsInstance=function(a)return a and a.kind=='creature'end
types.Creature.record=function(a)return records[a.recordId]end
types.Creature.records=records
types.Creature.createRecordDraft=function(d)return d end
types.Weapon.objectIsInstance=function(a)return a and a.itemKind=='weapon'end
types.Armor.objectIsInstance=function(a)return a and a.itemKind=='armor'end
types.Armor.record=function(a)return {type=a.shield and 4 or 1}end
local function item(id,kind,shield)
 nextItem=nextItem+1
 local o={id='item:'..nextItem,recordId=id,itemKind=kind,shield=shield,count=1,valid=true}
 function o:isValid()return self.valid end
 function o:remove(n)assert(n==self.count);self.valid=false;self.count=0 end
 function o:moveInto(inv)
  if failMove==self.recordId then error('move failed')end
  self.parent=inv;inv.items[#inv.items+1]=self
  if inv.view then inv.view[#inv.view+1]=self end
 end
 items[#items+1]=o;return o
end
local function addRecord(id,name)
 local r={id=id,name=name or id,combatSkill=30,magicSkill=25,isEssential=false}
 records[id]=r;records[#records+1]=r;return r
end
for id in pairs(cfg.sourceProfiles)do addRecord(id)end
records.ab_dae_darkseducer.name='Dark Seducer'
addRecord('dremora_unique','Dremora unique')
addRecord('nix-hound','Nix-Hound')
local function actor(id,recordId)
 local a={id=id,recordId=recordId,kind='creature',cell={},position={x=0,y=0,z=0},valid=true,
  level={current=1},health={base=200,current=200,modifier=0},magicka={base=100,current=100,modifier=0},
  fatigue={base=200,current=200,modifier=0},ai={},learned={['bound longsword']=true,['fire storm']=true},
  removedSpells={},active={{id='bound longsword',activeSpellId=21}},equipment={},events={}}
 for _,key in ipairs({'fight','alarm','flee','hello'})do a.ai[key]={base=50,modifier=0}end
 a.inventory={items={}}
 function a.inventory:getAll()
  local out=self.view or {nativeObjectList=true};self.view=out
  for i=#out,1,-1 do out[i]=nil end
  for _,o in ipairs(self.items)do if o.valid and o.parent==self then out[#out+1]=o end end
  return out
 end
 function a:isValid()return self.valid end
 function a:teleport(cell,pos)
  if failTeleport then error('placement failed')end
  self.cell=cell;self.position=pos
 end
 function a:remove()self.valid=false;self.removes=(self.removes or 0)+1 end
 function a:sendEvent(name,data)
  self.events[#self.events+1]={name=name,data=data}
  local script=localScripts[self]
  if script and script.eventHandlers[name]then script.eventHandlers[name](data)end
 end
 local oldWeapon=item('resolved random weapon','weapon');oldWeapon:moveInto(a.inventory)
 local oldShield=item('resolved random shield','armor',true);oldShield:moveInto(a.inventory)
 local heart=item('ingred_daedras_heart_01','ingredient');heart.stolen=true;heart:moveInto(a.inventory)
 local helmet=item('keep helmet','armor');helmet:moveInto(a.inventory)
 a.original={oldWeapon,oldShield,heart,helmet};a.equipment={[1]=oldWeapon,[2]=oldShield,[3]=helmet}
 actors[#actors+1]=a
 package.loaded['openmw.self']=a
 localScripts[a]=dofile('scripts/Requiem/conjuration_summon_ai.lua')
 return a
end
local world={}
world.createObject=function(id)
 if missing==id then error('missing record')end
 if records[id]then nextActor=nextActor+1;return actor('summon:'..nextActor,id)end
 local info=identity.sourceInfo(id)
 assert(info,'unreviewed native item '..tostring(id))
 return item(id,info.kind,info.kind=='armor')
end
world.createRecord=function(d)
 nextRecord=nextRecord+1;local r={id='generated:'..nextRecord}
 for k,v in pairs(d.template)do if k~='id'then r[k]=v end end
 for k,v in pairs(d)do if k~='template'then r[k]=v end end
 records[r.id]=r;records[#records+1]=r;return r
end
package.loaded['openmw.types']=types
package.loaded['openmw.interfaces']={AI={}}
package.loaded['openmw.world']=world
package.loaded['openmw.util']={vector3=function(x,y,z)return {x=x,y=y,z=z}end}
package.loaded['openmw.core']={l10n=function()return function(k)return k end end,
 isWorldPaused=function()return paused end,
 getGMST=function(id)return ({sMagicDremoraID='dremora_summon',sMagicGoldenSaintID='golden saint_summon'})[id]end}
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
local registry={}
package.loaded['openmw.storage']={globalSection=function()return {
 set=function(_,key,value)registry[key]=value end,get=function(_,key)return registry[key]end}
end}
local owner=actor('player','player');world.players={owner}
local runtime=dofile('scripts/Requiem/conjuration_global.lua')
runtime.engineHandlers.onInit()
local loadouts=require('scripts.Requiem.daedra_loadouts')
local function check(a,family,tier)
 local state=runtime.engineHandlers.onSave().daedraEquipment[a.id]
 assert(state and state.family==family and state.tier==tier)
 local expected=cfg.loadouts[family][tier]
 local equipped=a.equipment[1]
 local ordinary=identity.originalId(equipped)
 local allowed=false;for _,id in ipairs(expected.weapons)do if id==ordinary then allowed=true end end
 assert(allowed,'wrong rank weapon '..tostring(ordinary))
 if expected.shield then assert(identity.originalId(a.equipment[2])==expected.shield)
 else assert(a.equipment[2]==nil)end
 assert(a.equipment[3]==a.original[4],'other equipment changed')
 assert(not a.original[1].valid and not a.original[2].valid)
 assert(a.original[3].valid and a.original[3].stolen and a.original[4].valid,'ordinary loot/provenance lost')
 assert(#a.inventory:getAll()==(expected.shield and 4 or 3))
 return ordinary
end

-- Ordinary sources are exact records. Native dremora_lord is not a new named
-- elite rank; unknown, unique, essential and non-weapon forms stay untouched.
for id,profile in pairs(cfg.sourceProfiles)do
 local a=actor('world:'..id,id)
 runtime.engineHandlers.onObjectActive(a);check(a,profile.family,profile.tier)
 if profile.removeSpellIds then
  assert(not a.learned['bound longsword'] and #a.removedSpells==1 and #a.active==0)
 else assert(a.learned['bound longsword'] and #a.removedSpells==0)end
 assert(a.learned['fire storm'],'unrelated magic removed')
 local before=#items;runtime.engineHandlers.onObjectActive(a);assert(#items==before and a.equips==1)
end
for _,id in ipairs({'dremora_unique','nix-hound','generated:foreign'})do
 if not records[id]then addRecord(id)end
 local a=actor('protected:'..id,id);local before=#items
 runtime.engineHandlers.onObjectActive(a);assert(#items==before and not a.equips)
 assert(a.original[1].valid and a.original[2].valid)
end
records.dremora.isEssential=true
local essential=actor('essential','dremora');runtime.engineHandlers.onObjectActive(essential)
assert(not essential.equips and essential.original[1].valid);records.dremora.isEssential=false

-- Missing/misplaced staged gear leaves native equipment and spells intact.
for _,failure in ipairs({'missing','move'})do
 local a=actor('failed:'..failure,'t_dae_cre_seducdark_02')
 local expected=identity.cursedId('daedric_shield')
 if failure=='missing'then missing=expected else failMove=expected end
 runtime.engineHandlers.onObjectActive(a)
 assert(a.original[1].valid and a.original[2].valid and a.learned['bound longsword'] and not a.equips)
 assert(#a.inventory:getAll()==4 and not runtime.engineHandlers.onSave().daedraEquipment[a.id])
 missing=nil;failMove=nil;runtime.engineHandlers.onObjectActive(a);check(a,'darkSeducer','base')
end

-- Every requested rank flows through actual generated-summon creation. Repeated
-- instances of dual-choice ranks must contain both approved alternatives.
local observed={}
for family,tiers in pairs(cfg.loadouts)do for tier in pairs(tiers)do
 for repetition=1,4 do
  local suffix=({dremora='dremora',goldenSaint='golden_saint',darkSeducer='dark_seducer'})[family]
  local instance=family..':'..tier..':'..repetition
  runtime.eventHandlers.RequiemConjurationSpawn({instanceId=instance,
   spellId='requiem_conj_summon_'..suffix,caster=owner,variantTier=tier=='base' and nil or tier,
   spawnX=0,spawnY=100,spawnZ=0})
  local entry=runtime.engineHandlers.onSave().summons[instance]
  assert(entry and entry.actor.recordId:find('generated:',1,true)==1)
  local weapon=check(entry.actor,family,tier)
  observed[family..tier]=observed[family..tier]or{};observed[family..tier][weapon]=true
 end
 for _,id in ipairs(tiers[tier].weapons)do assert(observed[family..tier][id],'unused alternative '..id)end
end end

-- Variant copies derived from an owned ordinary record retain the reviewed
-- original TD policy, rather than inheriting its native Bound Longsword.
local inherited=actor('fallback-source','generated:foreign')
assert(loadouts.summon(inherited,'requiem_conj_summon_dark_seducer','superior',
 'generated:ordinary','t_dae_cre_seducdark_02'))
check(inherited,'darkSeducer','superior');assert(not inherited.learned['bound longsword'])

-- Save/load keeps actor/item identities. Looting, death or another activation
-- cannot refill an applied warrior. Existing summon death cleanup still owns
-- actor disappearance, without producing a second corpse or item creation.
local worldActor=actor('world:loot-test','dremora')
runtime.engineHandlers.onObjectActive(worldActor);local saved=runtime.engineHandlers.onSave()
local loot=worldActor.equipment[1];loot.parent={};worldActor.equipment[1]=nil
local before=#items
local restored=dofile('scripts/Requiem/conjuration_global.lua');restored.engineHandlers.onLoad(saved)
restored.engineHandlers.onObjectActive(worldActor)
assert(#items==before and worldActor.equipment[1]==nil)
worldActor.health.current=0;restored.engineHandlers.onObjectActive(worldActor);assert(#items==before)
local entry=saved.summons['dremora:base:1'];local summon=entry.actor
local recordCount=nextRecord;local actorCount=nextActor
summon.health.current=0;restored.engineHandlers.onUpdate(.06)
assert(not summon.valid and summon.removes==1 and restored.engineHandlers.onSave().summons['dremora:base:1']==nil)
assert(#items==before and nextRecord==recordCount and nextActor==actorCount)

-- LOCAL submission may be deferred by the engine. Preserve the exact pending
-- item references/current timeout through load and confirm without recreating
-- items; errors retry only until the central bounded deadline.
local deferred=actor('world:deferred','golden saint');deferred.deferEquipment=true
restored.engineHandlers.onObjectActive(deferred)
local localRuntime=localScripts[deferred]
local localSaved=localRuntime.engineHandlers.onSave()
assert(localSaved.pendingEquipment and deferred.queuedEquipment)
local savedWeapon=localSaved.pendingEquipment.weapon
local beforeItems=#items
package.loaded['openmw.self']=deferred
local reloaded=dofile('scripts/Requiem/conjuration_summon_ai.lua')
reloaded.engineHandlers.onLoad(localSaved)
paused=true;reloaded.engineHandlers.onUpdate(100);paused=false
assert(reloaded.engineHandlers.onSave().pendingEquipment.remaining==cfg.equipTimeoutSeconds)
deferred.equipment=deferred.queuedEquipment;deferred.deferEquipment=false
reloaded.engineHandlers.onUpdate(.1)
assert(not reloaded.engineHandlers.onSave().pendingEquipment and deferred.equipment[1]==savedWeapon)
assert(#items==beforeItems)
local rejected=actor('world:reject','golden saint');rejected.rejectEquipment=true
restored.engineHandlers.onObjectActive(rejected)
local rejectedRuntime=localScripts[rejected]
rejectedRuntime.engineHandlers.onUpdate(cfg.equipRetrySeconds)
assert(rejected.equips>=2)
rejectedRuntime.engineHandlers.onUpdate(cfg.equipTimeoutSeconds)
assert(not rejectedRuntime.engineHandlers.onSave().pendingEquipment)
local attempted=rejected.equips;rejectedRuntime.engineHandlers.onUpdate(100)
assert(rejected.equips==attempted,'an equipment failure must not become an ongoing poll')
assert(not restored.engineHandlers.onSave().daedraEquipment[summon.id],
 'removed owned summons must release their once-only registry entry')
failTeleport=true
restored.eventHandlers.RequiemConjurationSpawn({instanceId='failed-placement',
 spellId='requiem_conj_summon_dremora',caster=owner,spawnX=0,spawnY=100,spawnZ=0})
failTeleport=false
local failed=actors[#actors]
assert(not failed.valid and failed.removes==1)
assert(not restored.engineHandlers.onSave().summons['failed-placement'])
assert(not restored.engineHandlers.onSave().daedraEquipment[failed.id],
 'a failed-placement removal must forget the staged loadout too')
type=nativeType
report('PASS: actual exact-source world loadouts and all seven generated summon ranks; both alternatives, cursed identities/shields, LOCAL equip, unrelated/stolen loot retained, supported bound spell removal/fallback source, protected forms, atomic staging, instance-keyed current save/no refill after loot/death/load, unchanged summon removal')
