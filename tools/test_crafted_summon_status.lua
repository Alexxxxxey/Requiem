-- Actual local/GLOBAL summon owners, public generated Spell API, native status
-- queue and current-save state. No enlarged LOAD duration cross-product.
local file=assert(io.open('tools/test_conjuration_global_save.lua'));local source=file:read('*a');file:close()
local fixture=assert(source:match('^(.-)\nspawn%(script,'))
local body=[=[
local core=require('openmw.core')
local world=require('openmw.world')
local types=require('openmw.types')
local balance=require('scripts.Requiem.balance_config')
local catalog=require('scripts.Requiem.spell_catalog')
local status=require('scripts.Requiem.conjuration_status')
local spell='requiem_conj_summon_ancestral_ghost'
local meta=assert(catalog.get(spell))
local Player={};types.Player=Player;types.NPC={};owner.type=Player
local spellRecords={[spell]={id=spell,name='Summon Ancestral Ghost'}}
records.ghost={id='ghost',name='Ancestral Ghost',combatSkill=20,magicSkill=15}
core.getGMST=function(key)assert(key=='sMagicAncestralGhostID');return 'ghost'end
local createsBefore=recordCreates
local oldCreate=world.createRecord
local spellCreates=0
local failSpellCreate=false
world.createRecord=function(draft)
 if draft.kind~='spell' then return oldCreate(draft)end
 if failSpellCreate then error('transient Spell creation failure')end
 spellCreates=spellCreates+1
 local rec=snapshot(draft);rec.id='Generated:summon-status-'..spellCreates
 spellRecords[rec.id]=rec
 return rec
end
core.magic={SPELL_TYPE={Spell=1},RANGE={Self=0},spells={records=spellRecords,
 createRecordDraft=function(data)data.kind='spell';return data end}}
local effects={}
Actor.objectIsInstance=function()return true end
Actor.activeEffects=function(a)return {getEffect=function(_,id)return {magnitude=(a==owner and effects[id])or 0}end}end
local active,nativeQueue,nativeAdds={}, {},0
local serial=0
Actor.activeSpells=function(a)
 if a~=owner then return {}end
 return setmetatable(active,{__index={
  add=function(_,options)
   nativeAdds=nativeAdds+1;assert(options.effects[1]==0 and options.stackable==true)
   nativeQueue[#nativeQueue+1]=options
  end,
  remove=function(_,id)active[id]=nil;return true end,
 }})
end
package.loaded['scripts.Requiem.pure_bonuses']=nil
local pure=require('scripts.Requiem.pure_bonuses')
local limit=3
local statusRequests=0
local oldSend=core.sendGlobalEvent
core.sendGlobalEvent=function(name,data)
 if name=='RequiemConjurationStatusRequest'then statusRequests=statusRequests+1 end
 oldSend(name,data)
end
local function localInstall(saved)
 package.loaded['openmw.self']=owner
 package.loaded['openmw.interfaces']={RequiemActorPerks={
  isActive=function()return false end,getConjurationSummonLimit=function()return limit end}}
 local runtime=dofile('scripts/Requiem/conjuration.lua')
 if saved then runtime.engineHandlers.onLoad(saved)else runtime.engineHandlers.onInit()end
 return runtime
end
local client=localInstall()
local function flushNative()
 for _,options in ipairs(nativeQueue)do
  serial=serial+1;local id='native-status-'..serial
  active[id]={id=options.id,activeSpellId=id,effects=spellRecords[options.id].effects}
 end
 nativeQueue={}
end
local held={}
local function pump(hold)
 while #queue>0 do
  local e=table.remove(queue,1)
  if e.actor==owner then
   if e.name=='RequiemConjurationStatusReady' and hold then held[#held+1]=e
   elseif client.eventHandlers[e.name]then client.eventHandlers[e.name](e.data)end
  elseif e.actor then
   if e.actor:isValid() and e.name=='RequiemConjurationBindOwner' then
    local runtime=localScripts[e.actor] or installLocal(e.actor)
    locally(e.actor,runtime.eventHandlers[e.name],e.data)
   end
  else
   assert(script.eventHandlers[e.name],e.name)(e.data)
  end
 end
end
local function tick(dt)
 client.engineHandlers.onUpdate(dt);script.engineHandlers.onUpdate(dt);pump()
 flushNative();client.engineHandlers.onUpdate(0)
end
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))end
local function first()return assert(client.interface.getActiveSummons()[1])end
local function clear()
 client.engineHandlers.onInit();script.engineHandlers.onInit()
 queue={};held={};active={};nativeQueue={};limit=3;effects={};owner.events={}
end
local function cast(percent)
 effects[balance.pureBonuses.effects.summonDuration.id]=percent
 assert(client.interface.castDirect(spell,{source='ordinary',spawnX=10,spawnY=20,spawnZ=30}))
 return client.interface.getActiveSummons()[#client.interface.getActiveSummons()]
end
local function ready(instance)
 for _,e in ipairs(owner.events)do
  if e.name=='RequiemConjurationStatusReady' and e.data.instanceId==instance then return e.data end
 end
end
-- Arbitrary created +17% is not one of the authored LOAD combinations.
local expected=balance.magic.conjuration.spells[spell].duration*1.17
local known={};for _,seconds in ipairs(status.possibleDurations(meta))do known[seconds]=true end
assert(not known[status.durationSeconds(expected)])
local row=cast(17);near(row.duration,expected)
assert(nativeAdds==0 and spellCreates==0)
pump();assert(spellCreates==1 and nativeAdds==1)
flushNative();client.engineHandlers.onUpdate(0)
row=first();assert(row.statusActiveSpellId)
local rec=spellRecords[active[row.statusActiveSpellId].id]
assert(rec.type==core.magic.SPELL_TYPE.Spell and rec.cost==0 and not rec.isAutocalc and rec.alwaysSucceedFlag)
assert(#rec.effects==1 and rec.effects[1].id==meta.markerEffectId
 and rec.effects[1].duration==status.durationSeconds(expected)
 and rec.effects[1].range==core.magic.RANGE.Self and rec.effects[1].magnitudeMin==1
 and rec.effects[1].magnitudeMax==1 and rec.effects[1].area==0)
-- Same spell/lifetime reuses the engine record, while independent native
-- instances still bind to their respective logical summons.
local second=cast(17);pump();flushNative();client.engineHandlers.onUpdate(0)
assert(spellCreates==1 and nativeAdds==2 and #client.interface.getActiveSummons()==2)
assert(first().statusActiveSpellId~=client.interface.getActiveSummons()[2].statusActiveSpellId)
-- Current save reload retains cache, world objects, native statuses and spent
-- lifetime. No respawn, new status or another generated record on restore.
tick(13)
local remaining=first().remaining
local savedLocal=snapshot(client.engineHandlers.onSave())
local savedGlobal=snapshot(script.engineHandlers.onSave())
local oldAdds,oldCreates,oldObjects=nativeAdds,spellCreates,creates
script=install();script.engineHandlers.onLoad(savedGlobal);client=localInstall(savedLocal)
tick(.05)
near(first().remaining,remaining-.05)
assert(nativeAdds==oldAdds and spellCreates==oldCreates and creates==oldObjects)
-- Reusing the same full-lifetime cache remains possible after load.
cast(17);pump();assert(spellCreates==oldCreates and nativeAdds==oldAdds+1)
flushNative();client.engineHandlers.onUpdate(0)
-- A save made with GLOBAL's generated reply still in flight is recovered from
-- the existing summon instance and its remaining lifetime, not a UI duration.
clear();row=cast(19);pump(true)
assert(#held==1 and #nativeQueue==0)
client.engineHandlers.onUpdate(9);script.engineHandlers.onUpdate(9);pump(true)
savedLocal=snapshot(client.engineHandlers.onSave());savedGlobal=snapshot(script.engineHandlers.onSave())
local beforePendingAdds=nativeAdds
script=install();script.engineHandlers.onLoad(savedGlobal);client=localInstall(savedLocal)
client.engineHandlers.onUpdate(.05)
pump();flushNative();client.engineHandlers.onUpdate(0)
assert(nativeAdds==beforePendingAdds+1 and first().statusActiveSpellId)
local resumed=spellRecords[active[first().statusActiveSpellId].id]
assert(math.abs(resumed.effects[1].duration-status.durationSeconds(first().remaining))<=1,
 'restoring in-flight timer restarted full native duration')
client.eventHandlers.RequiemConjurationStatusReady(held[1].data)
assert(nativeAdds==beforePendingAdds+1,'late original reply duplicated a resumed timer')
-- A response delayed beyond its one-second duration tolerance cannot latch
-- the request. The bounded reconciliation clock obtains a fresh timer without
-- loading, and the old response stays harmless after the new one is applied.
clear();row=cast(17);pump(true)
local delayed=held[1].data
local addsBeforeDelay=nativeAdds
client.engineHandlers.onUpdate(2.5);script.engineHandlers.onUpdate(2.5)
client.eventHandlers.RequiemConjurationStatusReady(delayed)
assert(nativeAdds==addsBeforeDelay,'outdated timer was applied')
pump();flushNative();client.engineHandlers.onUpdate(0)
assert(nativeAdds==addsBeforeDelay+1 and first().statusActiveSpellId)
client.eventHandlers.RequiemConjurationStatusReady(delayed)
assert(nativeAdds==addsBeforeDelay+1,'old delayed response duplicated the fresh status')
-- A transient public-API failure sends no Ready response. Reconciliation
-- retries at the central timeout, never once per frame; recovery is automatic.
clear();failSpellCreate=true;row=cast(13);pump()
local requestsBeforeFailure=statusRequests
local addsBeforeFailure=nativeAdds
local retry=balance.magic.conjuration.statusRecordRetrySeconds
for _=1,5 do tick(retry/20)end
assert(statusRequests==requestsBeforeFailure and nativeAdds==addsBeforeFailure,
 'failed creation caused per-frame retries')
for _=1,20 do tick(retry/20)end
assert(statusRequests>=requestsBeforeFailure+1 and statusRequests<=requestsBeforeFailure+2
 and nativeAdds==addsBeforeFailure,'retry clock is unbounded or failed request was applied')
failSpellCreate=false
for _=1,25 do tick(retry/20)end
assert(nativeAdds==addsBeforeFailure+1 and first().statusActiveSpellId,
 'transient creation failure stayed latched without a reload')
assert(statusRequests<=requestsBeforeFailure+3,'recovery emitted unbounded requests')
-- Stale responses for capped, dead and expired summons never add a status.
for _,mode in ipairs({'cap','dead','expiry'})do
 clear();limit=1
 local old=cast(23);pump(true);local response=held[#held].data
 if mode=='cap'then cast(27);pump()
 elseif mode=='dead'then client.eventHandlers.RequiemConjurationSummonGone({instanceId=old.instanceId,reason='dead'})
 else client.engineHandlers.onUpdate(old.duration+1)end
 local adds=nativeAdds
 client.eventHandlers.RequiemConjurationStatusReady(response)
 assert(nativeAdds==adds,'stale timer applied after '..mode)
end
-- Owner/instance checks reject a fabricated request and ignore client-provided
-- spell/lifetime arguments. Only the successful spawn's snapshot is consulted.
clear();row=cast(31);pump(true)
local n=spellCreates
script.eventHandlers.RequiemConjurationStatusRequest({instanceId='missing',caster=owner,duration=9999})
script.eventHandlers.RequiemConjurationStatusRequest({instanceId=row.instanceId,caster=npc,duration=9999})
assert(spellCreates==n)
script.eventHandlers.RequiemConjurationStatusRequest({instanceId=row.instanceId,caster=owner,
 duration=9999,spellId='requiem_conj_banish_daedra'})
pump();assert(spellCreates==n)
local message=ready(row.instanceId)
assert(message and message.spellId==spell and message.duration==status.durationSeconds(row.duration))
-- Generated status ownership participates in the same orphan cleanup even
-- when the summon disappears before the native activeSpellId is observable.
clear();row=cast(29);pump();assert(#nativeQueue==1)
client.eventHandlers.RequiemConjurationSummonGone({instanceId=row.instanceId,reason='dead'})
flushNative();client.engineHandlers.onUpdate(0)
assert(next(active)==nil,'generated orphan survived deferred cleanup')
-- A dangling owned native status in the current saved engine state is also
-- removed by the established bootstrap cleanup after its logical owner is gone.
clear();row=cast(37);pump();flushNative();client.engineHandlers.onUpdate(0)
savedLocal=snapshot(client.engineHandlers.onSave());savedLocal.activeSummons={}
client=localInstall(savedLocal);client.engineHandlers.onUpdate(0)
assert(next(active)==nil,'generated orphan was not recognized on current load')
-- Authored timers still use their original immediate path and create nothing.
clear()
local base=balance.magic.conjuration.spells[spell].duration
local originalId=status.recordId(spell,base)
spellRecords[originalId]={id=originalId,name='Authored timer'}
n=spellCreates;cast(0)
assert(#nativeQueue==1);pump();assert(spellCreates==n)
report('PASS crafted summon status: actual local/GLOBAL on-demand exact neutral native timer, cache/current load/in-flight remaining, bounded retry after stale replies or transient API failure, distinct instances, stale/cap/death/expiry/foreign rejection, Generated orphan cleanup; authored immediate path and LOAD census unchanged')
]=]
assert(xpcall(assert(loadstring(fixture..'\n'..body)),debug.traceback))
