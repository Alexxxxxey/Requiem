-- Real global/player/item scripts with native move receipts, soul restacking,
-- menu-time scanning, public IE provenance and cached inventory rows modeled.
local report=print
local replacements=require('scripts.Requiem.potion_replacements')
local catalog=require('scripts.Requiem.potion_catalog')
local effects=require('scripts.Requiem.alchemy_mvp_effects')
local balance=require('scripts.Requiem.balance_config')
local cfg=balance.alchemyMvp.normalization
local function copy(value)
 if type(value)~='table' then return value end
 local out={};for k,v in pairs(value) do out[k]=copy(v) end;return out
end
local function count(map) local n=0;for _ in pairs(map) do n=n+1 end;return n end
local function harness()
 local now,serial,markerRecords,objectCreations=0,0,0,0
 local nativeActions,nativeConsumes,globalEvents,localEvents={},{},{},{}
 local sectionData,records,creatures={},{},{rat={id='rat',name='Rat'}}
 local global,playerScript
 local types={Actor={},Player={},NPC={},Potion={},Item={},Creature={records=creatures}}
 for key in pairs(catalog.lines) do
  for _,tier in ipairs(catalog.tiers(key)) do
   local id=catalog.recordId(key,tier)
   records[id]={id=id,name=key..':'..tier,weight=1,value=25,effects={{id=effects.get(key).magicEffectId,
    duration=1,magnitudeMin=1,magnitudeMax=1}}}
  end
 end
 for id in pairs(replacements.aliases) do
  records[id]=copy(assert(records[replacements.targetId(id)]));records[id].id=id;records[id].name='Alias '..id;records[id].mwscript=''
 end
 for id in pairs(replacements.protected) do records[id]={id=id,name='Protected '..id,weight=1,value=25,effects={}} end
 records.unknown_named_potion={id='unknown_named_potion',name='Named special potion'}
 local player={id='player',recordId='player',type=types.Player}
 player.object=player
 function player:isValid() return true end
 function player:sendEvent(name,data) localEvents[#localEvents+1]={name=name,data=data} end
 local function inventory(owner)
  local inv={owner=owner,objects={}}
  function inv:getAll(kind)
   local out={}
   for _,o in ipairs(self.objects) do if o:isValid() and o.count>0 and (not kind or o.type==kind) then out[#out+1]=o end end
   return out
  end
  function inv:findAll(id)
   local out={};for _,o in ipairs(self:getAll()) do if o.recordId:lower()==id:lower() then out[#out+1]=o end end;return out
  end
  function inv:find(id) return self:findAll(id)[1] end
  function inv:countOf(id) local n=0;for _,o in ipairs(self:findAll(id)) do n=n+o.count end;return n end
  owner.inv=inv;return inv
 end
 inventory(player)
 local function newItem(id,n,data,owner)
  assert(records[id],'unknown potion fixture '..tostring(id))
  serial=serial+1
  local ownerFields=copy(owner or {})
  local nativeOwner=setmetatable({},{__index=ownerFields,__newindex=function(_,key,value)
   -- OpenMW's nil rank setter means minimum rank1, not an unrestricted getter.
   ownerFields[key]=(key=='factionRank' and value==nil) and 1 or value
  end})
  local nativeData=setmetatable(copy(data or {}),{__newindex=function(t,key,value)
   if key=='soul' and value then value=value:lower() end
   rawset(t,key,value)
  end})
  local o={id='item:'..serial,recordId=id,count=n,type=types.Potion,data=nativeData,owner=nativeOwner,scripts={}}
  o.object=o
  function o:isValid() return not self.invalid end
  function o:remove(n)
   assert(self:isValid() and self.count>=(n or self.count),'invalid native removal')
   self.count=self.count-(n or self.count)
  end
  function o:hasScript(path) return self.scripts[path]~=nil end
  function o:addScript(path,data) self.scripts[path]=copy(data or {}) end
  function o:removeScript(path) self.scripts[path]=nil end
  function o:moveInto(dest)
   dest=dest.inv or dest
   local amount=self.count
   assert(self:isValid() and amount>0)
   self.count=0;self.invalid=true -- The old move handle is not its destination.
   nativeActions[#nativeActions+1]=function()
    local moved=newItem(self.recordId,amount,self.data,{}) -- native move clears owner
    moved.scripts=copy(self.scripts);moved.parentContainer=dest.owner
    local equivalent
    for _,existing in ipairs(dest:getAll()) do
     -- Native ContainerStore ignores attached Lua scripts; sentinel soul matters.
     if existing.recordId==moved.recordId and existing.data.soul==moved.data.soul then equivalent=existing;break end
    end
    if equivalent then
     equivalent.count=equivalent.count+amount;moved.count=0;moved.invalid=true
     equivalent.owner=moved.owner -- moveInto clears the returned shared owner.
     self.destination=equivalent
    else dest.objects[#dest.objects+1]=moved;self.destination=moved end
    local target=self.destination
    for path,data in pairs(target.scripts) do
     package.loaded['openmw.self']=target
     local itemScript=dofile(path)
     if itemScript.engineHandlers.onInit then itemScript.engineHandlers.onInit(data) end
     if itemScript.engineHandlers.onActive then itemScript.engineHandlers.onActive() end
    end
   end
  end
  return o
 end
 types.Actor.inventory=function(a) return a.inv end
 types.Actor.objectIsInstance=function(a) return a and (a.type==types.Player or a.type==types.NPC) end
 types.Player.objectIsInstance=function(a) return a and a.type==types.Player end
 types.Potion.objectIsInstance=function(o) return o and o.type==types.Potion end
 types.Potion.records=records
 types.Potion.record=function(o) return records[type(o)=='string' and o:lower() or o.recordId:lower()] end
 types.Item.itemData=function(o) return o.data end
 types.Creature.createRecordDraft=function(t) assert(t.template==creatures.rat);return copy(t) end
 local usage,activation,useRow,pickupRow,cellModifiers={},{},{},{},{}
 local context={stolenItems={}}
 local view={rows={},updates=0}
 local function captureRows()
  view.rows={}
  for _,o in ipairs(player.inv:getAll()) do
   local row={item=o,recordId=o.recordId,count=o.count,visible=true}
   for _,modifier in pairs(cellModifiers) do
    local replacement=modifier({},row)
    if replacement and replacement.props and replacement.props.visible==false then row.visible=false end
   end
   view.rows[#view.rows+1]=row
  end
 end
 local I={ItemUsage={addHandlerForType=function(kind,fn) assert(kind==types.Potion);usage[#usage+1]=fn end},
  Activation={addHandlerForType=function(kind,fn) assert(kind==types.Potion);activation[#activation+1]=fn end},
  InventoryExtender={getContext=function() return context end,
   update=function() view.updates=view.updates+1;captureRows() end,
   registerCellContentModifier=function(id,fn) cellModifiers[id]=fn end,
   registerRowUseHandler=function(id,fn) useRow[id]=fn end,
   registerRowPickupHandler=function(id,fn) pickupRow[id]=fn end}}
 local storage={globalSection=function()
  return {get=function(_,key) return sectionData[key] end,set=function(_,key,value) sectionData[key]=copy(value) end,
   getCopy=function(_,key) return copy(sectionData[key]) end}
 end}
 local core={getRealTime=function() return now end,isWorldPaused=function() return false end,
  sendGlobalEvent=function(name,data) globalEvents[#globalEvents+1]={name=name,data=data} end}
 local world={players={player},activeActors={player},getSimulationTime=function() return 0 end,
  createRecord=function(draft)
   markerRecords=markerRecords+1
   assert(draft.template and draft.template.id=='rat','only the private never-spawned Creature marker is needed')
   local r=copy(draft);r.id='Generated:Marker:'..markerRecords;creatures[r.id]=r;return r
  end,
  createObject=function(id,n)
   assert(not creatures[id],'marker Creature must never be spawned');objectCreations=objectCreations+1;return newItem(id,n)
  end}
 package.loaded['openmw.types']=types
 package.loaded['openmw.core']=core
 package.loaded['openmw.world']=world
 package.loaded['openmw.interfaces']=I
 package.loaded['openmw.storage']=storage
 package.loaded['openmw.ui']={TYPE={Widget='Widget'},content=function(value) return value end}
 local function loadScripts(saved)
  package.loaded['openmw.self']=player
  global=dofile('scripts/Requiem/potion_normalization_global.lua')
  I[global.interfaceName]=global.interface
  playerScript=dofile('scripts/Requiem/potion_normalization_player.lua')
  if saved then global.engineHandlers.onLoad(saved.global);playerScript.engineHandlers.onLoad(saved.player) end
 end
 loadScripts()
 local function deliver()
  for _=1,16 do
   if #globalEvents==0 and #localEvents==0 then return end
   local gs,ls=globalEvents,localEvents;globalEvents,localEvents={},{}
   for _,event in ipairs(gs) do assert(global.eventHandlers[event.name],event.name)(event.data) end
   for _,event in ipairs(ls) do assert(playerScript.eventHandlers[event.name],event.name)(event.data) end
  end
  error('event feedback loop')
 end
 local function applyNative()
  local actions=nativeActions;nativeActions={}
  for _,action in ipairs(actions) do action() end
 end
 local api={player=player,records=records,context=context,view=view,types=types,I=I}
 function api.own(id,n,data,owner,actor)
  actor=actor or player
  local o=newItem(id,n or 1,data,owner);o.parentContainer=actor;actor.inv.objects[#actor.inv.objects+1]=o;return o
 end
 function api.otherActor()
  local a={id='other',type=types.NPC};function a:isValid() return true end;inventory(a);return a
 end
 function api.frame(apply)
  now=now+cfg.scanIntervalSeconds
  package.loaded['openmw.self']=player
  playerScript.engineHandlers.onFrame(0);deliver();global.engineHandlers.onUpdate(0);deliver()
  if apply~=false then applyNative();deliver() end
 end
 function api.settle(n) for _=1,n or 10 do api.frame() end end
 function api.native() applyNative();deliver() end
 function api.snapshot() captureRows() end
 function api.pending() return global.engineHandlers.onSave().pending end
 function api.abandoned() return global.engineHandlers.onSave().abandoned end
 function api.marker() return sectionData.markerId end
 function api.markerRecords() return markerRecords end
 function api.objectCreations() return objectCreations end
 function api.global() return global end
 function api.localScript() return playerScript end
 function api.scan() global.eventHandlers.RequiemNormalizePotionsScan({actor=player}) end
 function api.update() global.engineHandlers.onUpdate(0);deliver() end
 function api.refresh() playerScript.eventHandlers.RequiemNormalizationInventoryChanged({});playerScript.engineHandlers.onFrame(0);deliver() end
 function api.save()
  -- Verified StateManager::saveGame drains delayed native actions before Lua
  -- onSave and world serialization. Do not invent a dropped queue at this point.
  -- Lua event queues remain queued/serialized, rather than recursively executing
  -- script callbacks from native saveGame. Keep their payloads across reload.
  applyNative()
  return {global=global.engineHandlers.onSave(),player=playerScript.engineHandlers.onSave()}
 end
 function api.reload(saved) loadScripts(saved);deliver() end
 function api.receipt(data) playerScript.eventHandlers.RequiemNormalizedPotions(data) end
 function api.queuedPayload(name)
  for _,event in ipairs(globalEvents) do if event.name==name then return event.data end end
 end
 function api.sendGlobal(name,data) globalEvents[#globalEvents+1]={name=name,data=data} end
 function api.queueConsume(item,n)
  -- Actor::consume queues the same reference, then decrements one unit. Multiple
  -- callbacks can therefore all observe the final cumulative remaining count.
  for _=1,n or 1 do nativeConsumes[#nativeConsumes+1]=item;item:remove(1) end
 end
 function api.consumeReceipts(flush)
  local items=nativeConsumes;nativeConsumes={}
  for _,item in ipairs(items) do playerScript.engineHandlers.onConsume(item) end
  if flush~=false then deliver() end
 end
 function api.consume(item)
  api.queueConsume(item);api.consumeReceipts()
 end
 function api.allowed(item)
  for _,fn in ipairs(usage) do if fn(item,player)==false then return false end end
  for _,fn in pairs(useRow) do if fn({item=item})==false then return false end end
  for _,fn in pairs(pickupRow) do if fn({item=item})==false then return false end end
  return true
 end
 function api.activation(item) for _,fn in ipairs(activation) do fn(item,player) end end
 function api.unpaused() core.isWorldPaused=function() return false end end
 function api.paused() core.isWorldPaused=function() return true end end
 function api.observe()
  -- IE's theft observer gets three unpaused updates for newly seen stock.
  api.unpaused();api.scan()
  for _=1,3 do global.engineHandlers.onUpdate(0);deliver() end
 end
 function api.advance(seconds) now=now+seconds end
 return api
end

local sourceId='p_reflection_q'
local targetId=assert(replacements.targetId(sourceId))
local normal=harness()
normal.own(targetId,5)
local source=normal.own(sourceId,3)
normal.snapshot();normal.observe();normal.paused();normal.scan();normal.native()
local carrier
for _,o in ipairs(normal.player.inv:findAll(targetId)) do if o.data.soul==normal.marker():lower() then carrier=o end end
assert(carrier and carrier.count==3,'distinct sentinel lot must prove arrival beside an existing canonical stack')
assert(not normal.allowed(carrier),'all normal use/pickup paths reject provisional bottles')
normal.refresh() -- IE can legitimately snapshot temporary rows before commit.
for _,row in ipairs(normal.view.rows) do if row.item==carrier then assert(not row.visible,'public IE cell adapter must hide provisional content') end end
normal.settle()
assert(normal.player.inv:countOf(sourceId)==0 and normal.player.inv:countOf(targetId)==8)
assert(#normal.player.inv:findAll(targetId)==1,'unowned canonical bottles must actually restack after commit')
assert(#normal.view.rows==1 and normal.view.rows[1].recordId==targetId and normal.view.rows[1].count==8,'public IE rebuild removes the ghost source row')
assert(normal.allowed(normal.player.inv:find(targetId)))
assert(normal.markerRecords()==1 and count(normal.pending())==0 and count(normal.abandoned())==0)

-- A source with ownership or an existing legal Creature soul keeps those fields;
-- canonical destination provenance sums across victims exactly once.
local stolen=harness()
local transferred=0
stolen.I.RequiemTheft={
 beforeReplacement=function(actor,id) assert(actor==stolen.player and id==sourceId);return actor.inv:countOf(id) end,
 transfer=function(actor,from,to,n,before)
  assert(actor==stolen.player and from==sourceId and to==targetId and before==3 and n==3)
  assert(actor.inv:countOf(from)==0,'provenance requires the actual source debit')
  transferred=transferred+1
 end,
}
stolen.own(targetId,2)
local owned=stolen.own(sourceId,3,{soul='rat'},{recordId='victima',factionId='magesguild',factionRank=2})
stolen.context.stolenItems[sourceId]={victima=2,victimb=1}
stolen.context.stolenItems[targetId]={victima=4}
stolen.settle()
assert(stolen.player.inv:countOf(sourceId)==0 and stolen.player.inv:countOf(targetId)==5)
local preserved
for _,o in ipairs(stolen.player.inv:findAll(targetId)) do if o.owner.recordId=='victima' then preserved=o end end
assert(preserved and preserved.count==3 and preserved.data.soul=='rat')
assert(preserved.owner.factionId=='magesguild' and preserved.owner.factionRank==2)
assert(stolen.context.stolenItems[sourceId]==nil)
assert(stolen.context.stolenItems[targetId].victima==6 and stolen.context.stolenItems[targetId].victimb==1)
local saved=stolen.save();stolen.reload(saved);stolen.settle()
assert(transferred==1,'own provenance changes exactly once across paid receipt/load')
assert(stolen.player.inv:countOf(targetId)==5 and stolen.context.stolenItems[targetId].victima==6,'current load must not duplicate physical/provenance payment')

-- Potion native merging ignores ownership and can clear it on the shared
-- destination. Preserve a preexisting owned canonical lot by avoiding that move.
local ownedTarget=harness()
local existingOwned=ownedTarget.own(targetId,2,nil,{recordId='victimcanonical',factionId='fightersguild'})
ownedTarget.own(sourceId,3);ownedTarget.settle()
assert(existingOwned.count==2 and existingOwned.owner.recordId=='victimcanonical')
assert(existingOwned.owner.factionId=='fightersguild' and existingOwned.owner.factionRank==nil)
assert(ownedTarget.player.inv:countOf(targetId)==5 and #ownedTarget.player.inv:findAll(targetId)==2)
for _,o in ipairs(ownedTarget.player.inv:findAll(targetId)) do if o~=existingOwned then assert(o.count==3 and o.owner.recordId==nil and o.owner.factionRank==nil) end end

-- Two authored aliases to the same target serialize their provisional lots;
-- marker-only arrival cannot coalesce them or debit a preexisting stack.
local shared=harness()
local alias2='t_com_potion_reflectdamage_q'
assert(replacements.targetId(alias2)==targetId)
shared.own(sourceId,2);shared.own(alias2,4);shared.own(targetId,7)
shared.observe();shared.scan();assert(count(shared.pending())==1)
shared.settle(10)
assert(shared.player.inv:countOf(sourceId)==0 and shared.player.inv:countOf(alias2)==0 and shared.player.inv:countOf(targetId)==13)
assert(#shared.player.inv:findAll(targetId)==1)

local protected=harness()
protected.own('p_heroism_s',2);protected.own('unknown_named_potion',1)
protected.records.p_light_s.mwscript='QuestSideEffect'
protected.own('p_light_s',3)
protected.settle()
assert(protected.player.inv:countOf('p_heroism_s')==2 and protected.player.inv:countOf('unknown_named_potion')==1)
assert(protected.player.inv:countOf('p_light_s')==3,'scripted source alias must remain untouched at runtime too')

-- Save flushes a queued unpaid arrival; the restored marker pays the source once.
local loading=harness()
loading.own(sourceId,4);loading.own(targetId,9)
loading.observe();loading.scan();local save=loading.save();loading.reload(save);loading.settle()
assert(loading.player.inv:countOf(sourceId)==0 and loading.player.inv:countOf(targetId)==13)
assert(loading.markerRecords()==1)

-- Saving after payment but before the final reinsert drains that native move.
-- Loading this phase sends the receipt, without manufacturing paid units again.
local paid=harness()
paid.own(sourceId,4);paid.own(targetId,9);paid.observe();paid.scan();paid.native();paid.frame(false)
assert(paid.player.inv:countOf(sourceId)==0,'source has already paid before the final native restack')
local psave=paid.save()
assert(paid.player.inv:countOf(targetId)==13)
paid.reload(psave);paid.settle()
assert(paid.player.inv:countOf(targetId)==13 and #paid.player.inv:findAll(targetId)==1)
assert(paid.markerRecords()==1 and count(paid.pending())==0)

-- A saved unpaid marker that vanished cannot be a missing native queue: native
-- save flushed that queue. Release the old transaction without recreating it.
local absent=harness()
absent.own(sourceId,2);absent.own(targetId,5);absent.observe();absent.scan();absent.native()
for _,o in ipairs(absent.player.inv:findAll(targetId)) do if o.data.soul==absent.marker():lower() then o:remove() end end
local asave=absent.save();absent.reload(asave);absent.update()
assert(absent.player.inv:countOf(sourceId)==2 and absent.player.inv:countOf(targetId)==5)
assert(absent.objectCreations()==1,'current load must not recreate an absent unpaid sentinel')
assert(count(absent.pending())==0 and count(absent.abandoned())==0,'absent load sentinel must release its old target lock')

-- The earlier source-change branch must release the same restored absent lock,
-- both for changed quantity and a native transfer that invalidated the handle.
for _,change in ipairs({'quantity','transfer'}) do
 local lost=harness()
 local lostSource=lost.own(sourceId,3);lost.own(targetId,5);local lostRecipient=lost.otherActor()
 lost.observe();lost.scan();lost.native()
 for _,o in ipairs(lost.player.inv:findAll(targetId)) do if o.data.soul==lost.marker():lower() then o:remove();o.invalid=true end end
 if change=='quantity' then lostSource:remove(1) else lostSource:moveInto(lostRecipient.inv) end
 local lsave=lost.save();lost.reload(lsave);lost.update()
 assert(count(lost.pending())==0 and count(lost.abandoned())==0,'changed source and absent saved sentinel must release the target lock: '..change)
 assert(lost.objectCreations()==1 and lost.player.inv:countOf(targetId)==5,'loaded cancellation must never remake lost units')
 if change=='quantity' then assert(lost.player.inv:countOf(sourceId)==2)
 else assert(lost.player.inv:countOf(sourceId)==0 and lostRecipient.inv:countOf(sourceId)==3) end
end

-- Count-zero native objects are omitted from world serialization. A real player
-- callback's queued payload retains its marker proof and remaining snapshot,
-- so loading pays the consumed last unit once despite its invalid item handle.
local depleted=harness()
depleted.own(sourceId,1);depleted.own(targetId,2);depleted.observe();depleted.scan();depleted.native()
local depletedBottle
for _,o in ipairs(depleted.player.inv:findAll(targetId)) do if o.data.soul==depleted.marker():lower() then depletedBottle=o end end
depleted.queueConsume(depletedBottle);depleted.consumeReceipts(false)
local captured=assert(depleted.queuedPayload('RequiemNormalizationCarrierConsumed'))
assert(captured.remaining==0 and captured.markerId==depleted.marker(),'actual local callback must serialize its sentinel proof')
local depletedSave=depleted.save();depletedBottle.invalid=true;depleted.reload(depletedSave)
assert(depleted.player.inv:countOf(sourceId)==0 and depleted.player.inv:countOf(targetId)==2)
depleted.sendGlobal('RequiemNormalizationCarrierConsumed',captured);depleted.update()
assert(depleted.objectCreations()==1 and count(depleted.pending())==0 and count(depleted.abandoned())==0,'serialized last-unit receipt pays once without recreating its vanished bottle')

-- An invalid handle without proof from the actual callback cannot charge a
-- source, even if its record/native identity happens to match a saved request.
local unproved=harness()
unproved.own(sourceId,1);unproved.own(targetId,2);unproved.observe();unproved.scan();unproved.native()
local unprovedBottle
for _,o in ipairs(unproved.player.inv:findAll(targetId)) do if o.data.soul==unproved.marker():lower() then unprovedBottle=o end end
unprovedBottle:remove();unprovedBottle.invalid=true
unproved.sendGlobal('RequiemNormalizationCarrierConsumed',{item=unprovedBottle,itemId=unprovedBottle.id,targetRecordId=targetId,remaining=0})
local unprovedSave=unproved.save();unproved.reload(unprovedSave);unproved.update()
assert(unproved.player.inv:countOf(sourceId)==1 and unproved.player.inv:countOf(targetId)==2,'unproved invalid receipt must fail closed')
assert(unproved.objectCreations()==1 and count(unproved.pending())==0 and count(unproved.abandoned())==0)

-- A source consumed/changed during the queued move cancels. The late sentinel
-- lot is removed without touching the preexisting canonical stack or refunding.
local cancel=harness()
local original=cancel.own(sourceId,3);cancel.own(targetId,6)
cancel.observe();cancel.scan();original:remove(1);cancel.frame(false)
assert(cancel.player.inv:countOf(sourceId)==2 and cancel.player.inv:countOf(targetId)==6)
cancel.native();cancel.settle()
assert(cancel.player.inv:countOf(sourceId)==0 and cancel.player.inv:countOf(targetId)==8,'late cleanup must preserve the externally consumed unit exactly')
assert(count(cancel.pending())==0 and count(cancel.abandoned())==0)

-- Moving the original to another actor invalidates its source handle. Canceling
-- its pending arrival must not reclaim or duplicate the transferred originals.
local moved=harness()
local movedSource=moved.own(sourceId,2);moved.own(targetId,5)
local recipient=moved.otherActor()
moved.observe();moved.scan();movedSource:moveInto(recipient.inv);moved.frame(false)
moved.native();moved.settle()
assert(moved.player.inv:countOf(sourceId)==0 and moved.player.inv:countOf(targetId)==5)
assert(recipient.inv:countOf(sourceId)==2 and recipient.inv:countOf(targetId)==0)
assert(count(moved.pending())==0 and count(moved.abandoned())==0)

local timeout=harness()
timeout.own(sourceId,2);timeout.own(targetId,5);timeout.observe();timeout.scan()
timeout.advance(cfg.arrivalTimeoutSeconds+0.1);timeout.frame(false)
assert(count(timeout.pending())==0 and count(timeout.abandoned())==1)
timeout.native();timeout.settle()
assert(timeout.player.inv:countOf(sourceId)==0 and timeout.player.inv:countOf(targetId)==7)

local quick=harness()
quick.own(sourceId,3);quick.own(targetId,2);quick.observe();quick.scan();quick.native()
local pendingBottle
for _,o in ipairs(quick.player.inv:findAll(targetId)) do if o.data.soul==quick.marker():lower() then pendingBottle=o end end
assert(pendingBottle);quick.consume(pendingBottle);quick.settle()
assert(quick.player.inv:countOf(sourceId)==0 and quick.player.inv:countOf(targetId)==4,'quick-key provisional consumption must debit exactly one original')
assert(count(quick.pending())==0 and count(quick.abandoned())==0)

local last=harness()
last.own(sourceId,1);last.own(targetId,2);last.observe();last.scan();last.native()
for _,o in ipairs(last.player.inv:findAll(targetId)) do if o.data.soul==last.marker():lower() then last.consume(o) end end
last.settle()
assert(last.player.inv:countOf(sourceId)==0 and last.player.inv:countOf(targetId)==2,'consuming the last provisional unit must clear its transaction')
assert(count(last.pending())==0 and count(last.abandoned())==0)

-- Native callbacks can arrive after quantity-mismatch cleanup removed the
-- remaining carrier. Only the actually consumed unit pays the untouched source.
local late=harness()
late.own(sourceId,3);late.own(targetId,2);late.observe();late.scan();late.native()
local lateBottle
for _,o in ipairs(late.player.inv:findAll(targetId)) do if o.data.soul==late.marker():lower() then lateBottle=o end end
-- Local callback runs before global onUpdate; its outbound global event arrives
-- only after onUpdate has discarded the remainder.
late.queueConsume(lateBottle);late.consumeReceipts(false);late.update()
assert(late.player.inv:countOf(sourceId)==2 and late.player.inv:countOf(targetId)==2,'late positive consume must not charge the discarded remainder')
late.settle();assert(late.player.inv:countOf(targetId)==4)

local rapid=harness()
rapid.own(sourceId,3);rapid.own(targetId,2);rapid.observe();rapid.scan();rapid.native()
local rapidBottle
for _,o in ipairs(rapid.player.inv:findAll(targetId)) do if o.data.soul==rapid.marker():lower() then rapidBottle=o end end
rapid.queueConsume(rapidBottle,2);rapid.consumeReceipts(false);rapid.update()
assert(rapid.player.inv:countOf(sourceId)==1,'two cumulative callbacks must pay exactly two positive uses')
rapid.settle();assert(rapid.player.inv:countOf(targetId)==3)

local foreign=harness()
local foreignSource=foreign.own(sourceId,3);foreign.own(targetId,2)
local foreignActor=foreign.otherActor()
foreign.observe();foreign.scan();foreign.native()
local foreignBottle
for _,o in ipairs(foreign.player.inv:findAll(targetId)) do if o.data.soul==foreign.marker():lower() then foreignBottle=o end end
foreign.queueConsume(foreignBottle);foreign.consumeReceipts(false);foreignSource:moveInto(foreignActor.inv);foreign.update();foreign.native()
assert(foreignActor.inv:countOf(sourceId)==3,'late consume must not debit originals moved out of the player inventory')
assert(foreign.player.inv:countOf(targetId)==2)

-- Pending poison has an inert native selector, and marker guards prevent weapon
-- coating. Quick use cancels its provisional lot and preserves the real bottle.
local inert=harness()
local poisonId='p_burden_s';local poisonTarget=assert(replacements.targetId(poisonId))
inert.own(poisonId,3);inert.own(poisonTarget,2);inert.observe();inert.scan();inert.native()
local inertBottle
for _,o in ipairs(inert.player.inv:findAll(poisonTarget)) do if o.data.soul==inert.marker():lower() then inertBottle=o end end
inert.queueConsume(inertBottle);inert.consumeReceipts(false);inert.update()
assert(inert.player.inv:countOf(poisonId)==3 and inert.player.inv:countOf(poisonTarget)==2,'inert provisional poison must not spend a real original')
assert(count(inert.pending())==0 and count(inert.abandoned())==0)
inert.settle();assert(inert.player.inv:countOf(poisonTarget)==5)

-- Transaction limits operate on distinct canonical targets and source scripts,
-- absent targets and NPC inventories all remain outside the conversion path.
local limited=harness()
local limit=cfg.maxTransactionsPerScan;cfg.maxTransactionsPerScan=2
local selected,chosenTargets={},{}
for id in pairs(replacements.aliases) do
 local target=replacements.targetId(id)
 if not chosenTargets[target] then selected[#selected+1]=id;chosenTargets[target]=true;if #selected==3 then break end end
end
for _,id in ipairs(selected) do limited.own(id,1) end
limited.observe();limited.scan();assert(count(limited.pending())==2,'configured transaction budget must limit each scan')
cfg.maxTransactionsPerScan=limit;limited.settle()
for _,id in ipairs(selected) do assert(limited.player.inv:countOf(id)==0 and limited.player.inv:countOf(replacements.targetId(id))==1) end
local guards=harness()
guards.own(sourceId,2);guards.records[targetId]=nil;guards.settle()
assert(guards.player.inv:countOf(sourceId)==2 and count(guards.pending())==0,'missing target records cannot manufacture bottles')
guards.records[targetId]={id=targetId,mwscript='QuestTarget'};guards.settle()
assert(guards.player.inv:countOf(sourceId)==2,'scripted target records must remain protected')
local npc=guards.otherActor();guards.own('p_light_s',3,nil,nil,npc)
guards.global().eventHandlers.RequiemNormalizePotionsScan({actor=npc})
assert(npc.inv:countOf('p_light_s')==3,'normalization only scans the player inventory')

-- World-pickup theft gets its original-ID observer window before normalization.
local pickup=harness()
local worldItem=pickup.own(sourceId,1,nil,{recordId='victima'})
worldItem.parentContainer=nil
pickup.activation(worldItem);worldItem.parentContainer=pickup.player
pickup.unpaused();pickup.scan();assert(count(pickup.pending())==0)
pickup.frame();pickup.context.stolenItems[sourceId]={victima=1}
pickup.settle(8)
assert(pickup.context.stolenItems[sourceId]==nil and pickup.context.stolenItems[targetId].victima==1)
assert(pickup.player.inv:countOf(targetId)==1)

-- Serial receipt deduplication is retained on current load independently of IE.
local dedup=harness()
dedup.context.stolenItems[sourceId]={victima=5}
local receipt={sourceRecordId=sourceId,targetRecordId=targetId,count=2,serial=99}
dedup.receipt(receipt);dedup.receipt(receipt);dedup.frame()
assert(dedup.context.stolenItems[sourceId].victima==3 and dedup.context.stolenItems[targetId].victima==2)
local dsave=dedup.save();dedup.reload(dsave);dedup.receipt(receipt);dedup.frame()
assert(dedup.context.stolenItems[sourceId].victima==3 and dedup.context.stolenItems[targetId].victima==2)
local generated=require('scripts.Requiem.reqtificator_generated')
generated.consumables={[sourceId]={kind='potion',preserve={model=true},keepSourceId=true}}
local kept=harness()
kept.own(sourceId,3);kept.snapshot();kept.observe();kept.scan();kept.settle()
assert(kept.player.inv:countOf(sourceId)==3 and kept.player.inv:countOf(targetId)==0
    and kept.objectCreations()==0 and next(kept.pending())==nil,'Reqtificator identity was lost in normalization')
generated.consumables=nil
report('PASS: queued normalization, soul/restacking/ownership, provenance, menu/IE, paid/unpaid/absent saves, cancellation/late arrival, delayed/cumulative positive consumption, inert poison and source guards')
