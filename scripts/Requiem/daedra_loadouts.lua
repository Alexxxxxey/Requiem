---@omw-context global
-- Inventory authority shared by exact ordinary sources and owned summons.
-- Equipment is installed by the existing creature-local owner, not a scan.
local types=require('openmw.types')
local world=require('openmw.world')
local balance=require('scripts.Requiem.balance_config')
local identity=require('scripts.Requiem.daedra_equipment_rules')
local log=require('scripts.Requiem.debug_log')
local cfg=balance.creatures.humanoidEquipment
local applied={}
local summonFamilies={
 requiem_conj_summon_dremora='dremora',
 requiem_conj_summon_golden_saint='goldenSaint',
 requiem_conj_summon_dark_seducer='darkSeducer',
}
local M={}
local function valid(object)return object and object.isValid and object:isValid()end
local function sourceProfile(id)return cfg.sourceProfiles[string.lower(tostring(id or ''))]end
local function shield(item)
 return types.Armor.objectIsInstance(item) and types.Armor.record(item).type==types.Armor.TYPE.Shield
end
local function removeStaged(items)
 for _,item in ipairs(items)do if valid(item)then pcall(item.remove,item,item.count or 1)end end
end
local function fail(actor,reason)
 log.print('[Requiem:DaedraEquipment] FAILED | actor='..tostring(actor and actor.id)..' | '..tostring(reason))
 return false
end
local function apply(actor,family,tier,sourceId)
 if cfg.enabled~=true or not valid(actor) or not types.Creature.objectIsInstance(actor)
  or types.Actor.isDead(actor) then return false end
 local key=tostring(actor.id)
 if applied[key] then return true end
 local familyLoadouts=cfg.loadouts[family]
 local loadout=familyLoadouts and familyLoadouts[tier]
 if not loadout or type(loadout.weapons)~='table' or #loadout.weapons==0 then return false end
 if type(types.Actor.inventory)~='function' then return fail(actor,'inventory-unavailable')end
 local ok,inventory=pcall(types.Actor.inventory,actor)
 if not ok or not inventory then return fail(actor,'inventory-unavailable')end
 local previous={}
 local okRows=pcall(function()
  -- getAll returns a native ObjectList. Snapshot it before inventory mutation;
  -- neither a Lua-table type check nor retaining a possibly live list is safe.
  for _,item in ipairs(inventory:getAll())do previous[#previous+1]=item end
 end)
 if not okRows then return fail(actor,'inventory-realization-failed')end

 -- Stable per-instance choice gives both alternatives without re-rolling on
 -- activation/load. Record identity alone would give every actor one weapon.
 local choice=0
 for i=1,#key do choice=(choice+string.byte(key,i))%#loadout.weapons end
 local weaponSource=loadout.weapons[choice+1]
 local requested={{source=weaponSource,kind='weapon'}}
 if loadout.shield then requested[#requested+1]={source=loadout.shield,kind='shield'}end
 local staged={}
 for _,request in ipairs(requested)do
  local id=identity.cursedId(request.source)
  if not id then removeStaged(staged);return fail(actor,'unreviewed-source:'..tostring(request.source))end
  local created,item=pcall(world.createObject,id,1)
  if not created or not valid(item) then removeStaged(staged);return fail(actor,'missing-item:'..tostring(id))end
  staged[#staged+1]=item
  if request.kind=='weapon' and not types.Weapon.objectIsInstance(item)
   or request.kind=='shield' and not shield(item) then
   removeStaged(staged);return fail(actor,'wrong-item-type:'..tostring(id))
  end
 end
 -- Stage every requested item before removing any native weapon, shield or
 -- bound spell. A missing owned record cannot leave the creature unarmed.
 for _,item in ipairs(staged)do
  local moved=pcall(item.moveInto,item,inventory)
  if not moved then removeStaged(staged);return fail(actor,'move-item-failed')end
 end
 local source=sourceProfile(sourceId)
 for _,id in ipairs(source and source.removeSpellIds or {})do
  if type(types.Actor.spells)=='function' then
   pcall(function()types.Actor.spells(actor):remove(id)end)
  end
  if type(types.Actor.activeSpells)=='function' then
   pcall(function()
    local active=types.Actor.activeSpells(actor)
    local remove={}
    for _,entry in pairs(active)do
     if string.lower(tostring(entry.id or ''))==string.lower(id) then
      remove[#remove+1]=entry.activeSpellId
     end
    end
    for _,activeId in ipairs(remove)do active:remove(activeId)end
   end)
  end
 end
 for _,item in ipairs(previous)do
  if valid(item) and (types.Weapon.objectIsInstance(item) or shield(item))then
   pcall(item.remove,item,item.count or 1)
  end
 end
 local sent=pcall(actor.sendEvent,actor,'RequiemDaedraEquipmentReady',{
  weapon=staged[1],shield=staged[2],family=family,tier=tier,
 })
 if not sent then return fail(actor,'equipment-event-failed')end
 applied[key]={family=family,tier=tier}
 if log.enabled()then log.print(string.format(
  '[Requiem:DaedraEquipment] READY | actor=%s | family=%s tier=%s | weapon=%s shield=%s',
  key,family,tier,tostring(staged[1].recordId),tostring(staged[2] and staged[2].recordId or '-')))end
 return true
end
function M.world(actor)
 if cfg.enabled~=true or not valid(actor) or not types.Creature.objectIsInstance(actor)then return false end
 local profile=sourceProfile(actor.recordId)
 if not profile then return false end
 local record=types.Creature.record(actor)
 if record.isEssential==true then return false end
 return apply(actor,profile.family,profile.tier,actor.recordId)
end
function M.summon(actor,spellId,tier,sourceId,ordinarySourceId)
 local family=summonFamilies[spellId]
 if not family then return false end
 tier=tostring(tier or '')
 if tier=='' then tier='base'end
 -- Master families have only their base and superior named ranks. Their old
 -- generic Potent marker does not create an eighth loadout or a new rank.
 if tier=='potent' and not cfg.loadouts[family].potent then tier='base'end
 -- A variant may inherit our generated ordinary record. Resolve the original
 -- reviewed native policy rather than treating that generated ID as a source.
 if not sourceProfile(sourceId) then sourceId=ordinarySourceId end
 return apply(actor,family,tier,sourceId)
end
function M.save()return applied end
function M.load(data)applied=type(data)=='table' and data or {}end
function M.reset()applied={}end
function M.forget(actor)
 local key=type(actor)=='string' and actor or actor and tostring(actor.id)
 if key then applied[key]=nil end
end
return M
