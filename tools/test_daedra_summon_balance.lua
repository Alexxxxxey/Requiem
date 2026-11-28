-- Actual GLOBAL spawn -> queued bind -> LOCAL self initialization. Engine
-- setters reject GLOBAL/other-actor writes and commit at a local boundary;
-- Creature drafts cannot author unsupported level/Health properties.
local report=print
local balance=require('scripts.Requiem.balance_config')
local cfg=assert(balance.creatures.daedraBalance)
local catalog=require('scripts.Requiem.spell_catalog')
local records,nativeStats,actors,drafts={},{},{},{}
local nextRecord,nextActor,removed=0,0,0
local equipmentCalls,forgotten={},{}
local registry={}
local queue,localScripts={},{}
local localSelf,lastDeniedWrite,deniedWrites=nil,nil,0
local pendingNativeWrites={}
local function commitNativeWrites()
 for stat,row in pairs(pendingNativeWrites)do for key,value in pairs(row)do stat[key]=value end end
 pendingNativeWrites={}
end
local function locally(a,fn,...)
 assert(localSelf==nil,'nested local engine dispatch')
 localSelf=a
 local ok,result=pcall(fn,...)
 commitNativeWrites();localSelf=nil
 assert(ok,result)
 return result
end
package.loaded['openmw.storage']={globalSection=function(name)
 assert(name=='RequiemCreatureBalanceRecords')
 return {set=function(_,key,value)registry[key]=value end,get=function(_,key)return registry[key]end}
end}
local function near(a,b)assert(math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b))end
local function copy(t)local out={};for k,v in pairs(t)do out[k]=v end;return out end
local function addRecord(id,name,health,level)
 local r={id=id,name=name,combatSkill=40,magicSkill=30,attack={10,20,30,40,50,60},
  model='keep.nif',canFly=false,canUseWeapons=false}
 records[id]=r;records[#records+1]=r
 nativeStats[id]={health=health or 71,level=level or 3,magicka=83,fatigue=137}
 return r
end
local gmsts={}
for spell,family in pairs(cfg.summonProfiles)do
 local meta=assert(catalog.get(spell))
 local id=family=='darkSeducer' and 'ab_dae_darkseducer' or family=='ogrim' and 'ogrim' or 'source_'..family
 addRecord(id,family=='darkSeducer' and 'Dark Seducer' or family=='ogrim' and 'Ogrim' or family)
 nativeStats[id].family=family
 if meta.creatureGmst then gmsts[meta.creatureGmst]=id end
end
addRecord('ogrim titan','Ogrim Titan',9000,94)
addRecord('dremora markynaz','Dremora Markynaz',7000,87)
addRecord('dremora valkynaz','Dremora Valkynaz',8000,91)
nativeStats['ogrim titan'].magicka=777;nativeStats['ogrim titan'].fatigue=999
nativeStats['dremora markynaz'].magicka=333;nativeStats['dremora markynaz'].fatigue=555
nativeStats['ogrim titan'].family='ogrim'
nativeStats['dremora markynaz'].family='dremora';nativeStats['dremora valkynaz'].family='dremora'
addRecord('skeleton','Skeleton',53,7);gmsts.sMagicSkeletalMinionID='skeleton'
local function actor(id,recordId)
 local s=assert(nativeStats[recordId])
 local a={id=id,recordId=recordId,valid=true,cell={},position={x=0,y=0,z=0},events={},abilities={},
  level={current=s.level},health={base=s.health,current=s.health,modifier=0},
  magicka={base=s.magicka,current=s.magicka,modifier=0},fatigue={base=s.fatigue,current=s.fatigue,modifier=0},ai={},
  statWrites={},packages={}}
 a.object=a
 for _,k in ipairs({'fight','alarm','flee','hello'})do a.ai[k]={base=30,modifier=0}end
 function a:isValid()return self.valid end
 function a:sendEvent(name,data)
  self.events[#self.events+1]={name=name,data=data}
  queue[#queue+1]={actor=self,name=name,data=data}
 end
 function a:teleport(cell,pos)
  self.cell=cell;self.position=pos
  self.statsAtActivation={level=self.level.current,health=self.health.base+self.health.modifier,current=self.health.current}
 end
 function a:remove()self.valid=false;removed=removed+1 end
 actors[#actors+1]=a;return a
end
local function writableStat(a,stat,label)
 return setmetatable({},{__index=stat,__newindex=function(_,key,value)
  if localSelf~=a then
   lastDeniedWrite='Allowed only in local scripts for openmw.self'
   deniedWrites=deniedWrites+1
   error(lastDeniedWrite)
  end
  if a.rejectStats and label=='health' then error('native health setter rejected')end
  local id=label..'.'..key;a.statWrites[id]=(a.statWrites[id] or 0)+1
  -- Reads in the same handler retain the native snapshot until its setter
  -- requests commit. Initialization cannot rely on sequential multiplier reads.
  pendingNativeWrites[stat]=pendingNativeWrites[stat] or {}
  pendingNativeWrites[stat][key]=value
 end})
end
local Actor={stats={dynamic={},ai={}},spells=function(a)return {add=function(_,id)a.abilities[id]=true end}end}
Actor.stats.level=function(a)return writableStat(a,a.level,'level')end
for _,key in ipairs({'health','magicka','fatigue'})do local k=key;Actor.stats.dynamic[k]=function(a)return writableStat(a,a[k],k)end end
for _,key in ipairs({'fight','alarm','flee','hello'})do local k=key;Actor.stats.ai[k]=function(a)return writableStat(a,a.ai[k],'ai.'..k)end end
Actor.isDead=function(a)return a.health.current<=0 end
local allowedDraft={template=true,name=true,combatSkill=true,magicSkill=true,
 isEssential=true,isPersistent=true,isRespawning=true}
local Creature={records=records,createRecordDraft=function(data)
 for key in pairs(data)do assert(allowedDraft[key],'unsupported OpenMW 0.51 CreatureRecord field '..key)end
 drafts[#drafts+1]=data;return data
end}
local world={createRecord=function(data)
 nextRecord=nextRecord+1
 local r=copy(data.template);r.id='generated:'..nextRecord
 for k,v in pairs(data)do if k~='template'then r[k]=v end end
 records[r.id]=r;records[#records+1]=r
 nativeStats[r.id]=copy(nativeStats[data.template.id])
 return r
end,createObject=function(id)
 if nativeStats[id].family then
  local profile=require('scripts.Requiem.creature_balance_rules').profile(id)
  assert(profile and profile.family==nativeStats[id].family,
   'shared balance identity must be published before creating the actor')
 end
 nextActor=nextActor+1;return actor('actor:'..nextActor,id)
end}
package.loaded['openmw.types']={Actor=Actor,Creature=Creature}
package.loaded['openmw.world']=world
local core={l10n=function()return function(k)return k end end,getGMST=function(id)return gmsts[id]end,
 isWorldPaused=function()return false end,
 sendGlobalEvent=function(name,data)
  queue[#queue+1]={name=name,data=data}
 end}
package.loaded['openmw.core']=core
package.loaded['openmw.util']={vector3=function(x,y,z)return {x=x,y=y,z=z}end}
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
package.loaded['scripts.Requiem.daedra_loadouts']={
 summon=function(a,spell,tier)equipmentCalls[a.id]={spell=spell,tier=tier}end,
 world=function()end,save=function()return {}end,load=function()end,reset=function()end,
 forget=function(a)forgotten[type(a)=='table' and a.id or tostring(a)]=true end}
local owner=actor('owner','skeleton');world.players={owner}
local script=dofile('scripts/Requiem/conjuration_global.lua');script.engineHandlers.onInit()
local function installLocal(a,saved)
 package.loaded['openmw.self']=a
 package.loaded['openmw.interfaces']={AI={
  filterPackages=function(fn)
   assert(localSelf==a,'AI filtering outside LOCAL self')
   local keep={};for _,p in ipairs(a.packages)do if fn(p)then keep[#keep+1]=p end end;a.packages=keep
  end,
  forEachPackage=function(fn)for _,p in ipairs(a.packages)do fn(p)end end,
  startPackage=function(p)
   assert(localSelf==a,'AI start outside LOCAL self')
   a.followStats={level=a.level.current,health=a.health.base+a.health.modifier,
    current=a.health.current}
   a.packages[#a.packages+1]=p
  end}}
 local runtime=dofile('scripts/Requiem/conjuration_summon_ai.lua');localScripts[a]=runtime
 if saved then locally(a,runtime.engineHandlers.onLoad,saved)end
 return runtime
end
local function drain(localOnly)
 while #queue>0 do
  local e=table.remove(queue,1)
  if e.actor then
   if e.actor~=owner and e.actor:isValid()then
    local runtime=localScripts[e.actor] or installLocal(e.actor)
    local handler=runtime.eventHandlers[e.name]
    if handler then locally(e.actor,handler,e.data)
    elseif e.name=='StartAIPackage' then e.actor.packages[#e.actor.packages+1]=e.data
    elseif e.name~='RequiemActorTagsSet' and e.name~='RemoveAIPackages' then
     error('unexpected actor event '..e.name)
    end
   end
  else
   if localOnly then table.insert(queue,1,e);return end
   local handler=assert(script.eventHandlers[e.name],'unexpected GLOBAL event '..e.name)
   assert(localSelf==nil);handler(e.data)
  end
 end
end
local function spawn(spell,tier,instance,extra,defer)
 assert(localSelf==nil)
 local data={spellId=spell,variantTier=tier=='base' and nil or tier,
  caster=owner,instanceId=instance,spawnX=0,spawnY=100,spawnZ=0}
 for k,v in pairs(extra or {})do data[k]=v end
 script.eventHandlers.RequiemConjurationSpawn(data)
 local entry=script.engineHandlers.onSave().summons[instance]
 if entry then
  local a=entry.actor;assert(not localScripts[a],'new actor already initialized before LOCAL delivery')
  local bind
  for _,e in ipairs(a.events)do if e.name=='RequiemConjurationBindOwner'then bind=e.data;break end end
  assert(bind and bind.initialStats and bind.initialStats.spellId==spell,
   'GLOBAL spawn did not send its initial stat plan to the real LOCAL owner')
  assert(next(a.statWrites)==nil,'GLOBAL changed a protected native stat before actor dispatch')
 end
 if not defer then drain()end
 return script.engineHandlers.onSave().summons[instance]
end
local count=0
local samples={}
for spell,family in pairs(cfg.summonProfiles)do
 local definition=assert(cfg.families[family])
 for _,tier in ipairs({'base','potent','superior'})do
  local profile=definition[tier]
  if profile then
   local id=family..':'..tier
   local entry=assert(spawn(spell,tier,id),'missing approved variant '..id..': '..tostring(lastDeniedWrite))
   local a=entry.actor;samples[id]=a;count=count+1
   near(a.level.current,profile.level)
   near(a.health.base+a.health.modifier,profile.health);near(a.health.current,profile.health)
   local source=nativeStats[entry.creatureId]
   near(a.statsAtActivation.health,source.health);near(a.statsAtActivation.level,source.level)
   local localState=locally(a,localScripts[a].engineHandlers.onSave)
   assert(localState.statsInitialized==true and localState.bound==true and localState.owner==owner,
    'LOCAL owner did not acknowledge its one-time initialization in current-save state')
   for _,key in ipairs({'fight','alarm','flee','hello'})do
    assert(a.ai[key].base==0 and a.ai[key].modifier==0,'LOCAL aggression guard not ready after initialization')
   end
   for key,writes in pairs(a.statWrites)do
    if key:match('^level%.') or key:match('^health%.') or key:match('^magicka%.') or key:match('^fatigue%.')then
     assert(writes==1,'deferred native property initialized more than once: '..key)
    end
   end
   assert(a.health.modifier==0,'legacy tier HP multiplier ran over absolute HP')
   local selected=nativeStats[entry.creatureId]
   local variant=balance.perks.conjuration.summonVariants[tier]
   near(a.magicka.base+a.magicka.modifier,selected.magicka*(variant and variant.magickaMultiplier or 1))
   near(a.fatigue.base+a.fatigue.modifier,selected.fatigue*(variant and variant.fatigueMultiplier or 1))
   if variant then assert(a.abilities[variant.markerAbilityId],'damage/perk marker lost')end
   local rec=records[entry.creatureId]
   assert(rec.model=='keep.nif' and rec.canFly==false and rec.canUseWeapons==false)
   for i,v in ipairs({10,20,30,40,50,60})do near(rec.attack[i],v)end
   near(rec.combatSkill,40+(variant and variant.combatSkillBonus or 0))
   near(rec.magicSkill,30+(variant and variant.magicSkillBonus or 0))
   assert(rec.isEssential==false and rec.isPersistent==false and rec.isRespawning==false)
   assert(equipmentCalls[a.id].spell==spell,'equipment integration dropped')
   local saved=script.engineHandlers.onSave()
   local metadata=assert(saved.generatedDaedraProfiles[entry.creatureId])
   assert(metadata.family==family and metadata.tier==tier)
   local rules=require('scripts.Requiem.creature_balance_rules')
   local published,stats=rules.profile(a)
   assert(published.family==family and published.tier==tier and stats==profile)
   near(rules.naturalArmor(a),profile.naturalArmor or definition.naturalArmor or 0)
  end
 end
end
assert(count==34,'expected exactly34 approved versions')
assert(nextRecord==34,'duplicate or missing generated-record profiles')
assert(samples['ogrim:potent'].health.base==1620 and samples['ogrim:superior'].health.base==1920)
assert(nativeStats[samples['ogrim:potent'].recordId].health==9000,'Titan fixture was not selected')
assert(nativeStats[samples['dremora:potent'].recordId].health==7000,'strong Dremora fixture was not selected')

-- No unapproved intermediate Master rank or planned Dremora Lord is created.
local before=nextActor
assert(not spawn('requiem_conj_summon_golden_saint','potent','bad-golden'))
assert(not spawn('requiem_conj_summon_dark_seducer','potent','bad-dark'))
assert(not spawn('requiem_conj_summon_dremora_lord','base','future-lord'))
assert(nextActor==before)

-- Uncovered undead retain their existing HP/MP/FP multipliers and marker route.
local skeleton=assert(spawn('requiem_conj_summon_skeletal_minion','potent','undead')).actor
near(skeleton.health.base+skeleton.health.modifier,53*1.35)
near(skeleton.level.current,7)
local dark=assert(spawn('requiem_conj_summon_skeletal_minion','potent','dark-undead',{darkInfusion=true})).actor
near(dark.health.base+dark.health.modifier,53*1.35*balance.perks.conjuration.darkInfusion.healthMultiplier)
assert(dark.statWrites['health.modifier']==1 and dark.statWrites['health.current']==1,
 'tier and Dark Infusion must combine from one native snapshot before deferred setter requests')
assert(dark.abilities[balance.perks.conjuration.darkInfusion.markerAbilityId])

-- Current saves keep injured original actors and record identities. Loading
-- republishes metadata only; it never resets, refills, respawns or re-buffs.
local injured=samples['dremora:potent'];injured.health.current=17.25
injured.health.modifier=11;injured.level.current=41
local initializedSave=locally(injured,localScripts[injured].engineHandlers.onSave)
local writesBefore=copy(injured.statWrites)
local localReloaded=installLocal(injured,initializedSave)
near(injured.health.current,17.25);near(injured.health.modifier,11);near(injured.level.current,41)
-- A duplicate original first-bind and later ordinary follow reassert both keep
-- initialization consumed. Loading or binding cannot heal/rebuff an injury.
local originalBind
for _,e in ipairs(injured.events)do if e.name=='RequiemConjurationBindOwner'then originalBind=e.data;break end end
locally(injured,localReloaded.eventHandlers.RequiemConjurationBindOwner,originalBind)
for key,writes in pairs(writesBefore)do
 if not key:match('^ai%.')then assert(injured.statWrites[key]==writes,'local load/bind reapplied '..key)end
end
near(injured.health.current,17.25);near(injured.health.modifier,11);near(injured.level.current,41)
local saved=script.engineHandlers.onSave()
local recordBefore,actorBefore=nextRecord,nextActor
local restored=dofile('scripts/Requiem/conjuration_global.lua');restored.engineHandlers.onLoad(saved)
assert(registry.profiles==saved.generatedDaedraProfiles,'load must republish this exact generated registry')
assert(restored.engineHandlers.onSave().summons['dremora:potent'].actor==injured)
near(injured.health.current,17.25);near(injured.health.modifier,11);near(injured.level.current,41)
assert(nextRecord==recordBefore and nextActor==actorBefore)
restored.engineHandlers.onUpdate(.1);drain()
near(injured.health.current,17.25);near(injured.health.modifier,11);near(injured.level.current,41)
local knownId=injured.recordId
script=restored
local again=assert(spawn('requiem_conj_summon_dremora','potent','new-dremora')).actor
assert(again.recordId==knownId and nextRecord==recordBefore,'saved cache was not reused')
near(again.health.current,1012.5);near(again.level.current,40)
-- Engine event queues are transient in this model. A current save between
-- object placement and first LOCAL bind must retain/re-send its initial plan.
local staged=assert(spawn('requiem_conj_summon_scamp','base','saved-before-bind',nil,true)).actor
assert(next(staged.statWrites)==nil and staged.health.current==nativeStats[staged.recordId].health)
local emptyLocal=installLocal(staged)
local stagedLocalSave=locally(staged,emptyLocal.engineHandlers.onSave)
assert(stagedLocalSave.statsInitialized~=true)
local stagedSave=script.engineHandlers.onSave();queue={}
local createsBefore,recordsBefore=nextActor,nextRecord
installLocal(staged,stagedLocalSave)
script=dofile('scripts/Requiem/conjuration_global.lua');script.engineHandlers.onLoad(stagedSave)
assert(next(staged.statWrites)==nil,'load initialized stats outside a real LOCAL bind')
script.engineHandlers.onUpdate(.06);drain()
near(staged.health.current,cfg.families.scamp.base.health)
near(staged.level.current,cfg.families.scamp.base.level)
assert(nextActor==createsBefore and nextRecord==recordsBefore,'pending initialization respawned its actor/record')
assert(locally(staged,localScripts[staged].engineHandlers.onSave).statsInitialized==true)
-- A failure receipt from a different actor cannot remove a valid summon.
script.eventHandlers.RequiemConjurationStatsFailed({actor=owner,instanceId='saved-before-bind'})
assert(staged.valid and script.engineHandlers.onSave().summons['saved-before-bind'].actor==staged)
-- Real LOCAL native-setter failure is terminal through the existing GLOBAL
-- removal owner; no orphan registry/loadout or successful-looking summon stays.
local failed=assert(spawn('requiem_conj_summon_scamp','base','local-stats-rejected',nil,true)).actor
failed.rejectStats=true
local removedBefore=removed;drain(true)
assert(failed.valid and #queue==1 and queue[1].name=='RequiemConjurationStatsFailed')
local failedLocal=locally(failed,localScripts[failed].engineHandlers.onSave)
assert(failedLocal.statsInitializationFailed==true)
local failureWrites=copy(failed.statWrites)
local failedGlobal=script.engineHandlers.onSave();queue={}
local failedReloaded=installLocal(failed,failedLocal)
script=dofile('scripts/Requiem/conjuration_global.lua');script.engineHandlers.onLoad(failedGlobal)
script.engineHandlers.onUpdate(.06);drain()
assert(failed.valid,'lost failure receipt was invented during GLOBAL load')
locally(failed,failedReloaded.engineHandlers.onUpdate,.06);drain()
assert(not failed.valid and removed==removedBefore+1 and forgotten[failed.id])
for key,writes in pairs(failureWrites)do assert(failed.statWrites[key]==writes,'failed initialization retried partial native setters')end
assert(not script.engineHandlers.onSave().summons['local-stats-rejected'])
local notified=false
for _,e in ipairs(owner.events)do
 if e.name=='RequiemConjurationSummonGone' and e.data.instanceId=='local-stats-rejected'then
  assert(e.data.reason=='spawn-failed');notified=true
 end
end
assert(notified,'failed LOCAL initialization did not notify the existing caster lifecycle')
injured.health.current=0;script.engineHandlers.onUpdate(.06)
assert(not injured.valid and script.engineHandlers.onSave().summons['dremora:potent']==nil and forgotten[injured.id])
assert(removed==removedBefore+2)
assert(deniedWrites==0,'production still attempted a forbidden GLOBAL/other-actor stat setter: '..tostring(lastDeniedWrite))
report('PASS: actual GLOBAL queued bind -> LOCAL self initialization of34 approved level/absolute fractional HP profiles; strict draft/permission/deferred-setter API, strong Titan/Dremora sources, preserved MP/FP/attacks/skills/markers/gear, no intermediate/future ranks, combined undead multipliers once, local/global current-save and duplicate/follow binds without refill/rebuff, lost initial/failure events recover after save, terminal failure/death cleanup')
