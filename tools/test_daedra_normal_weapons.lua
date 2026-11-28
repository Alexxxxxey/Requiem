-- Execute the complete existing derived-effects owner, with real canonical
-- tag rules and native aggregate-effect/stat services mocked. No game test.
local report=print
local balance=require('scripts.Requiem.balance_config')
local tagRules=require('scripts.Requiem.actor_tag_rules')
local config=balance.creatures.daedraBalance
local interval=balance.derivedAttributes.updateIntervalSeconds
local Player,NPC,Creature={},{},{}
local ids=setmetatable({},{__index=function(_,id)return id end})
local Actor={stats={attributes={},dynamic={}},EQUIPMENT_SLOT={CarriedRight=1}}
Actor.isInActorsProcessingRange=function(a)return a.processing~=false end
Actor.objectIsInstance=function(a)return a.actor==true end
Actor.activeEffects=function(a)return a.effects end
Actor.getEquipment=function(a,slot)return slot and a.equipment[slot] or a.equipment end
Actor.inventory=function()return {getAll=function()return {}end}end
for _,id in ipairs({'strength','intelligence','willpower','agility','speed','endurance'})do
 local key=id;Actor.stats.attributes[key]=function(a)return a.attributes[key]end
end
for _,id in ipairs({'health','magicka','fatigue'})do
 local key=id;Actor.stats.dynamic[key]=function(a)return a.resources[key]end
end
package.loaded['openmw.types']={Actor=Actor,Player=Player,NPC=NPC,Creature=Creature}
package.loaded['openmw.core']={magic={EFFECT_TYPE=ids},getGMST=function(id)
 if id=='fEncumbranceStrMult' then return 5 end
end}
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
package.loaded['scripts.Requiem.pure_bonuses']={
 get=function()return setmetatable({movementSlowMultiplier=1,attackSlowMultiplier=1},
  {__index=function()return 0 end})end,
 effectMagnitude=function()return 0 end,
 getDamageTakenReductions=function()return {sources={},effective={}}end}
package.loaded['scripts.Requiem.armor_weight']={getInventoryTotals=function()return {totalCorrection=0}end}
package.loaded['scripts.Requiem.native_knockout']={isActive=function()return false end}
local function near(a,b)assert(math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b))end
local function snapshot(value)
 if type(value)~='table' then return value end
 local out={};for k,v in pairs(value)do out[k]=snapshot(v)end;return out
end
local function install(a,saved)
 package.loaded['openmw.self']=a
 package.loaded['openmw.interfaces']={RequiemActorTags={has=function(tag)return tagRules.has(a.tags,tag)end}}
 local runtime=dofile('scripts/Requiem/attribute_effects.lua')
 if saved then runtime.engineHandlers.onLoad(saved)end
 return runtime
end
local function fixture(descriptor,kind)
 local a={actor=true,type=kind or Creature,recordId=descriptor.id,processing=true,
  values={ResistNormalWeapons=100,Reflect=40,ResistFire=30},changes={},attributes={},resources={},equipment={}}
 a.tags=tagRules.classify(descriptor)
 for _,id in ipairs({'strength','intelligence','willpower','agility','speed','endurance'})do
  a.attributes[id]={base=50,modifier=0,modified=50}
 end
 for _,id in ipairs({'health','magicka','fatigue'})do
  a.resources[id]={base=100,modifier=0,current=100}
 end
 a.effects={getEffect=function(_,id)return {magnitude=a.values[id] or 0}end,
  modify=function(_,delta,id)
   a.values[id]=(a.values[id] or 0)+delta
   a.changes[#a.changes+1]={id=id,delta=delta}
  end}
 return a,install(a)
end
local function changed(a,id)
 local count=0;for _,row in ipairs(a.changes)do if row.id==id then count=count+1 end end;return count
end
local function tick(runtime)runtime.engineHandlers.onUpdate(interval)end

-- Ordinary, quest/unique and generated Daedra all use the canonical tag. None
-- of these permissions depends on an ordinary balance source-profile whitelist.
for _,descriptor in ipairs({
 {kind='creature',id='scamp',name='Scamp',creatureType='daedra'},
 {kind='creature',id='unique_daedra_quest_actor',name='Unique fixture',creatureType='daedra'},
 {kind='creature',id='generated:daedra:fixture',name='Generated fixture',creatureType='daedra'},
})do
 local a,runtime=fixture(descriptor)
 assert(tagRules.has(a.tags,'daedra'))
 if descriptor.id~='scamp' then assert(config.sourceProfiles[descriptor.id]==nil)end
 runtime.engineHandlers.onUpdate(interval*.5)
 near(a.values.ResistNormalWeapons,100)
 runtime.engineHandlers.onUpdate(interval*.5)
 near(a.values.ResistNormalWeapons,0);near(a.values.Reflect,0);near(a.values.ResistFire,30)
 local saved=runtime.engineHandlers.onSave()
 near(saved.applied.nativeNormalWeaponSuppression,-100)
 near(saved.applied.nativeReflectSuppression,-40)
 local changes=changed(a,'ResistNormalWeapons')
 for _=1,8 do tick(runtime)end
 assert(changed(a,'ResistNormalWeapons')==changes,'stable sources accumulated another offset')

 -- A new +25 source and partial/complete expiry follow the existing source,
 -- even when the aggregate becomes negative because only our offset remains.
 a.values.ResistNormalWeapons=a.values.ResistNormalWeapons+25;tick(runtime)
 near(a.values.ResistNormalWeapons,0)
 near(runtime.engineHandlers.onSave().applied.nativeNormalWeaponSuppression,-125)
 a.values.ResistNormalWeapons=a.values.ResistNormalWeapons-100;tick(runtime)
 near(a.values.ResistNormalWeapons,0)
 near(runtime.engineHandlers.onSave().applied.nativeNormalWeaponSuppression,-25)
 a.values.ResistNormalWeapons=a.values.ResistNormalWeapons-25;tick(runtime)
 near(a.values.ResistNormalWeapons,0)
 near(runtime.engineHandlers.onSave().applied.nativeNormalWeaponSuppression,0)
 a.values.ResistNormalWeapons=100;tick(runtime)

 -- The engine restores the aggregate and our ledger together. Load changes no
 -- effect itself, and the next defense tick neither double-subtracts nor drifts.
 saved=snapshot(runtime.engineHandlers.onSave())
 changes=changed(a,'ResistNormalWeapons')
 runtime=install(a,saved)
 near(a.values.ResistNormalWeapons,0);assert(changed(a,'ResistNormalWeapons')==changes)
 tick(runtime);assert(changed(a,'ResistNormalWeapons')==changes)
 a.values.ResistNormalWeapons=a.values.ResistNormalWeapons+20;tick(runtime)
 near(a.values.ResistNormalWeapons,0)
 near(runtime.engineHandlers.onSave().applied.nativeNormalWeaponSuppression,-120)

 -- Config/tag removal restores our correction only. Existing native sources
 -- remain real, and this operation never restores or grants native Reflect.
 config.removeNormalWeaponImmunity=false;tick(runtime)
 near(a.values.ResistNormalWeapons,120);near(a.values.Reflect,0)
 near(runtime.engineHandlers.onSave().applied.nativeNormalWeaponSuppression,0)
 config.removeNormalWeaponImmunity=true;tick(runtime);near(a.values.ResistNormalWeapons,0)
 a.tags.daedra=nil;tick(runtime)
 near(a.values.ResistNormalWeapons,120);near(a.values.Reflect,0)
 a.tags.daedra=true;tick(runtime);near(a.values.ResistNormalWeapons,0)
 config.enabled=false;tick(runtime);near(a.values.ResistNormalWeapons,120)
 config.enabled=true;tick(runtime);near(a.values.ResistNormalWeapons,0)
 a.values.Reflect=a.values.Reflect-40;tick(runtime)
 near(a.values.Reflect,0);near(runtime.engineHandlers.onSave().applied.nativeReflectSuppression,0)
end

-- Ordinary creatures, humanoid NPCs and the normal Player retain all of their
-- normal-weapon resistance. Their existing separate Reflect rule still runs.
for _,row in ipairs({
 {{kind='creature',id='nix-hound',name='Nix-Hound',creatureType='creature'},Creature},
 {{kind='npc',id='ordinary-npc',race='dark elf'},NPC},
 {{kind='player',id='player',race='nord'},Player},
})do
 local a,runtime=fixture(row[1],row[2]);assert(not tagRules.has(a.tags,'daedra'))
 tick(runtime);near(a.values.ResistNormalWeapons,100)
 assert(changed(a,'ResistNormalWeapons')==0)
 near(a.values.Reflect,0)
end

-- Like existing defense caps, suppression waits for the next eligible update;
-- outside processing range nothing is modified. This models the documented
-- tick gap, not a synchronous native pre-hit immunity intercept.
local a,runtime=fixture({kind='creature',id='other_unique_daedra',creatureType='daedra'})
a.processing=false;tick(runtime);near(a.values.ResistNormalWeapons,100)
a.processing=true;tick(runtime);near(a.values.ResistNormalWeapons,0)
assert(config.enabled and config.removeNormalWeaponImmunity)
report('PASS: complete derived-effects owner with real tags neutralizes ordinary/unique/generated Daedra normal-weapon resistance once per defense tick; new/expired sources, no drift, current load, config/tag restoration, unaffected other creatures/NPC/Player, existing native Reflect suppression without grants; native pre-hit timing remains UNTESTED')
