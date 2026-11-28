-- Actual canonical victim detector -> existing GLOBAL removal authority.
-- Native actor/record APIs are modeled; gameplay is not inferred from mocks.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local fixture=assert(read('tools/test_conjuration_global_save.lua'):match('^(.-)\nspawn%(script,'))
local run=assert(loadstring(fixture..'\n'..[=[
local core=require('openmw.core')
local types=require('openmw.types')
local loadouts=require('scripts.Requiem.daedra_loadouts')
types.Creature.TYPE={Creatures=0,Daedra=1,Undead=2,Humanoid=3}
types.Creature.objectIsInstance=function(a)return a and a.recordId and not a.npc and records[a.recordId]~=nil end
types.Creature.record=function(a)return records[a.recordId]end
types.NPC={objectIsInstance=function(a)return a and a.npc==true end,
 record=function()return {name='Ordinary NPC',race='dunmer',class='warrior'}end}
types.Player={objectIsInstance=function(a)return a==owner end}
records.scamp.type=1;records.scamp.model='r/scamp.nif'
records.staada={id='staada',name='Staada',type=0,model='r/Golden Saint.nif'}
records.skeleton={id='skeleton',name='Skeleton',type=2}
Actor.activeSpells=function(a)return a.nativeSpells or {}end
local serial=0
local function worldActor(level,id)
 serial=serial+1
 local a=actor('world:'..serial);a.recordId=id or 'scamp';a.level.current=level
 a.health.current=1000
 return a
end
local function tagVictim(a,summoned,extra)
 package.loaded['openmw.self']=a
 local tags=dofile('scripts/Requiem/actor_tags.lua')
 locally(a,tags.engineHandlers.onInit)
 local add={}
 if summoned then add[#add+1]='summoned'end
 for _,tag in ipairs(extra or {})do add[#add+1]=tag end
 locally(a,tags.eventHandlers.RequiemActorTagsSet,{add=add})
 package.loaded['openmw.interfaces']={RequiemActorTags=tags.interface}
 return tags.interface
end
local function cast(a,summoned,extra)
 local tags=tagVictim(a,summoned,extra)
 serial=serial+1
 a.nativeSpells={{id='requiem_conj_banish_daedra',activeSpellId='banish:'..serial,caster=owner}}
 local detector=dofile('scripts/Requiem/conjuration_daedra_control.lua')
 locally(a,detector.engineHandlers.onInit)
 locally(a,detector.engineHandlers.onUpdate,.05)
 local n,hp=#queue,a.health.current
 locally(a,detector.engineHandlers.onUpdate,.05)
 assert(#queue==n and a.health.current==hp,'same active spell replayed before GLOBAL removal')
 local event
 for _,e in ipairs(queue)do
  if e.name=='RequiemBanishSummonedActor'then
   assert(not event,'one accepted marker emitted multiple removals');event=e.data
  end
 end
 return event,tags
end
local function gearState(a)
 -- Model an already-applied current-save loadout registry entry. Its actual
 -- assignment logic has a separate inventory/LOCAL-equipment consumer test.
 loadouts.save()[a.id]={family='dremora',tier='base'}
end
local removesBefore=objectRemoves
local ownerGoneBefore=eventCount(owner,'RequiemConjurationSummonGone')
for _,summoned in ipairs({false,true})do
 for _,level in ipairs({1,19,20})do
  local a=worldActor(level);gearState(a)
  local packet=assert(cast(a,summoned),'ordinary/unregistered low-level Daedra did not emit removal')
  assert(packet.actor==a and packet.source==owner and packet.power==20 and packet.allowWorldDaedra==true)
  assert(a.valid and a.health.current==1000,'LOCAL detector must leave removal to GLOBAL')
  drain()
  assert(not a.valid and not loadouts.save()[a.id],'world removal/gear registry cleanup missing')
  assert(eventCount(owner,'RequiemConjurationSummonGone')==ownerGoneBefore,
   'world removal invented a Requiem summon lifecycle notification')
  local removed=objectRemoves
  script.eventHandlers.RequiemBanishSummonedActor(packet)
  assert(objectRemoves==removed,'duplicate world removal was applied twice')
 end
 for _,level in ipairs({21,30,50})do
  local a=worldActor(level);gearState(a)
  assert(not cast(a,summoned),'strong Daedra incorrectly entered removal')
  drain();assert(a.valid and a.health.current==800 and loadouts.save()[a.id])
 end
 for _,level in ipairs({1,20,21})do
  local a=worldActor(level,'skeleton')
  assert(not cast(a,summoned));drain()
  assert(a.valid and a.health.current==1000,'non-Daedra changed')
 end
end
assert(objectRemoves==removesBefore+6)
-- GLOBAL rechecks current native level and caps a flagged request at the
-- central spell threshold, including changes after LOCAL admission.
local changed=worldActor(20);gearState(changed)
assert(cast(changed,false));changed.level.current=21;drain()
assert(changed.valid and changed.health.current==1000 and loadouts.save()[changed.id],
 'stale low-level world receipt removed a now-stronger target')
script.eventHandlers.RequiemBanishSummonedActor({actor=changed,power=100,source=owner,allowWorldDaedra=true})
assert(changed.valid,'event power expanded Banish beyond the central20 cap')
changed.level.current=20
script.eventHandlers.RequiemBanishSummonedActor({actor=changed,power=19,source=owner,allowWorldDaedra=true})
assert(changed.valid,'GLOBAL ignored a lower admitted source power')
assert(cast(changed,false));drain();assert(not changed.valid)
-- Canonical tag facts, rather than only native Creature.TYPE, admit named
-- model-classified Daedra and explicit runtime Daedra tags on NPC records.
local named=worldActor(20,'staada');assert(cast(named,false));drain();assert(not named.valid)
local taggedNpc=worldActor(20);taggedNpc.npc=true
assert(cast(taggedNpc,false,{'daedra'}));drain();assert(not taggedNpc.valid)
-- Removing a previously commanded world target clears the temporary authority
-- without trying to restore AI packages on an object that no longer exists.
local commanded=worldActor(20);gearState(commanded)
script.eventHandlers.RequiemCommandDaedra({actor=commanded,owner=owner,duration=.3,power=30})
drain();assert(script.engineHandlers.onSave().daedraCommands[commanded.id])
local commandEvents=#commanded.events
assert(cast(commanded,false));drain()
assert(not commanded.valid and not script.engineHandlers.onSave().daedraCommands[commanded.id]
 and not loadouts.save()[commanded.id])
script.engineHandlers.onUpdate(.31);drain()
assert(#commanded.events==commandEvents,'removed world target received a later command restore/rebind')

-- A managed summon keeps the ordinary removal owner, Gone notification and
-- saved registry cleanup. No actor/status/cache respawn follows reload.
spawn(script,'managed-spell',owner,nil)
local managed=script.engineHandlers.onSave().summons['managed-spell'].actor
managed.level.current=20;managed.health.current=1000;gearState(managed)
assert(cast(managed,true));managed.level.current=21;drain()
assert(managed.valid and script.engineHandlers.onSave().summons['managed-spell'].actor==managed
 and loadouts.save()[managed.id] and eventCount(owner,'RequiemConjurationSummonGone')==ownerGoneBefore,
 'flagged managed path bypassed the current-level guard')
managed.level.current=20
local managedPacket=assert(cast(managed,true));drain()
assert(not managed.valid and not script.engineHandlers.onSave().summons['managed-spell'])
assert(not loadouts.save()[managed.id])
assert(eventCount(owner,'RequiemConjurationSummonGone')==ownerGoneBefore+1)
assert(lastEvent(owner,'RequiemConjurationSummonGone').data.instanceId=='managed-spell'
 and lastEvent(owner,'RequiemConjurationSummonGone').data.reason=='banished')
script.eventHandlers.RequiemBanishSummonedActor(managedPacket)
assert(eventCount(owner,'RequiemConjurationSummonGone')==ownerGoneBefore+1)
spawn(script,'managed-strong',owner,nil)
local strong=script.engineHandlers.onSave().summons['managed-strong'].actor
strong.level.current=21;strong.health.current=1000;gearState(strong)
assert(not cast(strong,true));drain()
assert(strong.valid and strong.health.current==800 and loadouts.save()[strong.id]
 and script.engineHandlers.onSave().summons['managed-strong'].actor==strong,
 'strong registered summon must retain its lifecycle/gear and receive only200 damage')
local createdBefore,recordsBefore=creates,recordCreates
script=reload(script)
assert(not script.engineHandlers.onSave().summons['managed-spell'])
assert(creates==createdBefore and recordCreates==recordsBefore)
assert(strong.valid and strong.health.current==800
 and script.engineHandlers.onSave().summons['managed-strong'].actor==strong)

-- Actual legacy weapon emitter has no world-removal permission. An external
-- summon outside Requiem's registry remains protected from that expansion.
local external=worldActor(20);external.npc=true
local tags=tagVictim(external,true,{'daedra'});assert(tags.has('daedra') and tags.has('summoned'))
gearState(external)
local weapons=dofile('scripts/Requiem/weapon_supernatural_effects.lua')
locally(external,function()weapons.applyEnchantmentPowers(external,owner,0,30)end)
assert(#queue==1 and queue[1].name=='RequiemBanishSummonedActor')
local weaponPacket=queue[1].data
assert(weaponPacket.allowWorldDaedra==nil,'legacy weapon inherited the spell permission')
drain();assert(external.valid and external.health.current==1000 and loadouts.save()[external.id])
weaponPacket.allowWorldDaedra=1
script.eventHandlers.RequiemBanishSummonedActor(weaponPacket)
assert(external.valid,'truthy non-boolean expanded a weapon event to world removal')
-- Registered summons still honor the old weapon-only event and cleanup path.
spawn(script,'managed-weapon',owner,nil)
local oldManaged=script.engineHandlers.onSave().summons['managed-weapon'].actor
oldManaged.level.current=25;gearState(oldManaged)
local oldTags=tagVictim(oldManaged,true)
assert(oldTags.has('daedra'))
weapons=dofile('scripts/Requiem/weapon_supernatural_effects.lua')
locally(oldManaged,function()weapons.applyEnchantmentPowers(oldManaged,owner,0,30)end)
assert(#queue==1 and queue[1].data.allowWorldDaedra==nil)
drain()
assert(not oldManaged.valid and not script.engineHandlers.onSave().summons['managed-weapon']
 and not loadouts.save()[oldManaged.id])
assert(lastEvent(owner,'RequiemConjurationSummonGone').data.instanceId=='managed-weapon')
report('PASS: actual canonical detector -> GLOBAL Banish all ordinary/named/runtime-tagged/unregistered summoned Daedra<=20; above20 damage200/non-Daedra untouched; world+managed gearforget, managed Gone/save/dedup; actual legacy weapon emitter remains registry-only')
]=]))
setfenv(run,setmetatable({read=read},{__index=_G}));assert(xpcall(run,debug.traceback))
