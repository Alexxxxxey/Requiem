-- Real shared tool rules and GLOBAL transactions with modeled native instances.
local report=print
local function copy(t)
 if type(t)~='table' then return t end
 local out={};for k,v in pairs(t) do out[k]=copy(v) end;return out
end
local balance=require('scripts.Requiem.balance_config')
local toolCfg=balance.perks.smithing.tools
assert(toolCfg.useCost==1 and toolCfg.consumeUseOnCraft and toolCfg.consumeUseOnTemper)
balance.perks.smithing.tempering.disableDurability=false
local Weapon,Armor,Repair,Item={},{},{},{}
local records={iron_sword={id='iron_sword',health=100,name='Iron Sword',kind=Weapon},
 arrows={id='arrows',kind=Weapon},iron_ingot={id='iron_ingot'},gold_001={id='gold_001'}}
for _,def in ipairs(toolCfg.hammers) do
 records[def.recordId]={id=def.recordId,kind=Repair,quality=def.quality,maxCondition=20,name=def.recordId}
end
for _,kind in ipairs({Weapon,Armor,Repair}) do
 kind.record=function(value)return records[type(value)=='table' and value.recordId or value] end
 kind.objectIsInstance=function(value)return value and value.type==kind end
 kind.createRecordDraft=function(data)return data end
end
local serial,created,logs=0,{},{}
local failCreate,failResultMove=false,false
local function newItem(id,count,current)
 serial=serial+1
 local record=assert(records[id],id)
 local object={id='object:'..serial,recordId=id,type=record.kind,count=count or 1,
  owner={},values={condition=current==nil and -1 or current},writes=0,removes=0}
 object.data=setmetatable({}, {__index=object.values,__newindex=function(_,key,value)
  if object.failWrite then object.failWrite=object.failWrite-1;if object.failWrite==0 then object.failWrite=nil end;error('native write failed') end
  object.values[key]=value;object.writes=object.writes+1
 end})
 function object:isValid()return not self.invalid and self.count>0 end
 function object:remove(amount)
  if self.failRemove then error('native remove failed') end
  self.count=self.count-(amount or self.count);self.removes=self.removes+1
 end
 function object:moveInto(target)
  if self.failMove then self.failMove=self.failMove-1;if self.failMove==0 then self.failMove=nil end;error('native move failed') end
  local inv=target.inventory or target
  self.parentContainer=inv.actor
  local present=false;for _,entry in ipairs(inv.items) do if entry==self then present=true end end
  if not present then inv.items[#inv.items+1]=self end
 end
 function object:split(amount)
  if self.failSplit then self.failSplit=nil;error('native split failed') end
  assert(amount>0 and amount<self.count)
  local rest=newItem(self.recordId,amount,self.values.condition)
  self.count=self.count-amount
  rest.failMove=self.failRemainderMove;self.failRemainderMove=nil
  self.splitRemainder=rest
  return rest
 end
 return object
end
Item.itemData=function(item)return item.data end
local function newActor()
 local actor={events={},id='actor:'..tostring(serial)}
 actor.inventory={actor=actor,items={}}
 function actor:isValid()return true end
 function actor:sendEvent(name,data)self.events[#self.events+1]={name=name,data=data} end
 function actor.inventory:findAll(id)
  local out={};for _,item in ipairs(self.items) do
   if item.parentContainer==self.actor and item.count>0 and item.recordId==id then out[#out+1]=item end
  end;return out
 end
 function actor.inventory:countOf(id)
  local n=0;for _,item in ipairs(self:findAll(id)) do n=n+item.count end;return n
 end
 function actor.inventory:getAll(kind)
  local out={};for _,item in ipairs(self.items) do
   if item.parentContainer==self.actor and item.count>0 and item.type==kind then out[#out+1]=item end
  end;return out
 end
 return actor
end
local function add(actor,id,count,current)local item=newItem(id,count,current);item:moveInto(actor);return item end
package.loaded['openmw.types']={Weapon=Weapon,Armor=Armor,Repair=Repair,Item=Item,
 Actor={inventory=function(actor)return actor.inventory end}}
package.loaded['openmw.core']={l10n=function()return function(key)return key end end}
package.loaded['openmw.interfaces']={}
package.loaded['openmw.storage']={globalSection=function()return {set=function()end} end}
package.loaded['scripts.Requiem.debug_log']={print=function(text)logs[#logs+1]=text end,enabled=function()return false end}
package.loaded['scripts.Requiem.equipment_stats']={isTemperingExcludedWeapon=function(item)return item.recordId=='arrows' end}
package.loaded['scripts.Requiem.smithing_upgrade_rules']={resolve=function()return {upgradeable=true} end,
 improvementMultiplier=function(_,_,tier)return tier.multiplier end}
package.loaded['scripts.Requiem.service_pricing']={smithingTemperValue=function()return 150 end,
 smithingCraftValue=function()return 100 end,serviceCost=function()return 10 end}
package.loaded['openmw.world']={createRecord=function(draft)
 local rec={};for k,v in pairs(draft.template) do rec[k]=v end
 serial=serial+1;rec.id='generated:'..serial;rec.name=draft.name;records[rec.id]=rec;return rec
end,createObject=function(id,count)
 if failCreate then failCreate=false;error('native create failed') end
 local item=newItem(id,count);created[#created+1]=item
 if failResultMove then item.failMove=1;failResultMove=false end
 return item
end}
local tools=require('scripts.Requiem.smithing_tools')
local server=dofile('scripts/Requiem/smithing_upgrade_global.lua')
local handlers=server.eventHandlers
local function setup(current,count)
 server.engineHandlers.onNewGame()
 local actor=newActor()
 local hammer=add(actor,'repair_master_01',count or 1,current or 8)
 add(actor,'iron_ingot',30);add(actor,'gold_001',100)
 return actor,hammer
end
local function craft(actor,hammer)
 return {actor=actor,token=7,profession='smithing',resultId='arrows',resultCount=20,
  toolRecordId='repair_master_01',toolItem=hammer,requiredToolQuality=1.3,
  ingredients={{recordId='iron_ingot',count=2}}}
end
local function temper(actor,hammer,item)
 return {actor=actor,item=item,token=8,originalRecordId=item.recordId,tier=1,
  multiplier=balance.perks.smithing.tempering.tiers[1].multiplier,
  toolRecordId='repair_master_01',toolItem=hammer,requiredToolQuality=1.3,
  ingredients={{recordId='iron_ingot',count=2}}}
end
local function pending()return server.engineHandlers.onSave().pendingToolUses end
local function reload()server.engineHandlers.onLoad(server.engineHandlers.onSave()) end
local function event(actor,name,ok)
 local last=actor.events[#actor.events];assert(last and last.name==name,name)
 if ok~=nil then assert(last.data.ok==ok) end
 return last.data
end
local function ack(data,overrides)
 local result={actor=data.actor,protectedToolToken=data.token,entries={
  [tostring(data.item.id)]={recordId=data.item.recordId,tier=data.tier,multiplier=data.multiplier}}}
 for k,v in pairs(overrides or {}) do result[k]=v end
 handlers.RequiemSmithingUpgradeLedger(result)
end

-- Preview chooses the actual most-used viable copy, and admission never wears.
do
 local actor,hammer=setup(9,3)
 local worn=add(actor,'repair_master_01',1,3)
 add(actor,'repair_master_01',1,0)
 local list=tools.inventoryHammers(actor)
 assert(#list==1 and list[1].item==worn and list[1].count==4)
 assert(list[1].condition==3 and list[1].maxCondition==20)
 local receipt=assert(tools.prepareUse(actor,hammer.recordId,1.3,hammer,'craft'))
 assert(receipt.cost==1 and hammer.values.condition==9 and hammer.count==3)
 assert(not tools.prepareUse(newActor(),hammer.recordId,1.3,hammer,'craft'))
 assert(not tools.prepareUse(actor,'hammer_repair',0.8,hammer,'craft'))
 assert(not tools.prepareUse(actor,hammer.recordId,1.7,hammer,'craft'))
 local full=add(actor,'hammer_repair',1,-1)
 local fullRow=tools.inventoryHammers(actor)[1]
 assert(fullRow.item==full and fullRow.condition==20 and fullRow.maxCondition==20)
end
-- One use for an entire output batch, exact-instance stack isolation and break.
for _,initial in ipairs({8,1}) do
 local actor,hammer=setup(initial,3)
 handlers.RequiemSmithingCraftRequest(craft(actor,hammer))
 event(actor,'RequiemSmithingCraftResult',true)
 assert(actor.inventory:countOf('arrows')==20 and actor.inventory:countOf('iron_ingot')==28)
 assert(hammer.count==(initial==1 and 0 or 1))
 assert(hammer.splitRemainder.count==2 and hammer.splitRemainder.values.condition==initial)
 assert(hammer.splitRemainder.parentContainer==actor and next(pending())==nil)
 if initial==1 then assert(hammer.writes==0 and hammer.removes==1)
 else assert(hammer.values.condition==7 and hammer.writes==1) end
end
-- Every admission/transaction failure remains free of hammer wear.
for _,failure in ipairs({'foreign','wrong-record','stale','weak','materials','create','move'}) do
 local actor,hammer=setup()
 local data=craft(actor,hammer)
 if failure=='foreign' then hammer:moveInto(newActor())
 elseif failure=='wrong-record' then data.toolRecordId='hammer_repair'
 elseif failure=='stale' then hammer.invalid=true;add(actor,'repair_master_01',1,15)
 elseif failure=='weak' then data.requiredToolQuality=1.7
 elseif failure=='materials' then data.ingredients[1].count=99
 elseif failure=='create' then failCreate=true
 elseif failure=='move' then failResultMove=true end
 handlers.RequiemSmithingCraftRequest(data)
 event(actor,'RequiemSmithingCraftResult',false)
 assert(hammer.writes==0 and hammer.removes==0 and hammer.values.condition==8,failure)
 assert(actor.inventory:countOf('arrows')==0 and actor.inventory:countOf('iron_ingot')==30,failure)
 assert(next(pending())==nil)
end
-- NPC services and processing are intentionally tool-free.
for _,mode in ipairs({'service','processing'}) do
 local actor,hammer=setup()
 local data=craft(actor,nil)
 data.serviceMode=mode=='service';if mode=='processing' then data.profession='smelting' end
 handlers.RequiemSmithingCraftRequest(data)
 event(actor,'RequiemSmithingCraftResult',true)
 assert(hammer.writes==0 and hammer.values.condition==8)
 assert(actor.inventory:countOf('gold_001')==(mode=='service' and 90 or 100))
end
-- Ordinary tempering pays once only after the source replacement succeeds.
for _,mode in ipairs({'success','service','materials','remove'}) do
 local actor,hammer=setup()
 local source=add(actor,'iron_sword',2)
 local data=temper(actor,hammer,source)
 if mode=='service' then data.serviceMode=true;data.toolItem=nil end
 if mode=='materials' then data.ingredients[1].count=99 end
 if mode=='remove' then source.failRemove=true end
 handlers.RequiemSmithingApplyVariant(data)
 if mode=='success' or mode=='service' then
  local result=event(actor,'RequiemSmithingVariantApplied')
  assert(result.newItem.count==1 and source.count==1)
  assert(hammer.values.condition==(mode=='success' and 7 or 8))
 else
  event(actor,'RequiemSmithingVariantFailed')
  assert(source.count==2 and hammer.values.condition==8 and hammer.writes==0)
  assert(actor.inventory:countOf('iron_ingot')==30)
 end
end
-- Protected material acknowledgement alone is not a completed improvement.
do
 local actor,hammer=setup()
 local source=add(actor,'iron_sword',1)
 local data=temper(actor,hammer,source)
 handlers.RequiemSmithingConsumeProtectedMaterials(data)
 event(actor,'RequiemSmithingProtectedMaterialsResult',true)
 assert(hammer.writes==0 and actor.inventory:countOf('iron_ingot')==28)
 ack(data,{actor=newActor()});ack(data,{protectedToolToken=999})
 local wrong={entries={[source.id]={recordId=source.recordId,tier=2,multiplier=data.multiplier}}}
 ack(data,wrong)
 assert(hammer.writes==0 and next(pending())~=nil)
 ack(data);assert(hammer.values.condition==7 and hammer.writes==1 and next(pending())==nil)
 ack(data);server.engineHandlers.onUpdate(0)
 assert(hammer.writes==1 and actor.inventory:countOf('iron_ingot')==28)
end
-- Current save before protected application replays only the material result;
-- after local application the saved entry token acknowledges without a UI token.
for _,phase in ipairs({'before-local-apply','after-local-apply'}) do
 local actor,hammer=setup()
 local source=add(actor,'iron_sword',1);local data=temper(actor,hammer,source)
 handlers.RequiemSmithingConsumeProtectedMaterials(data)
 reload()
 local before=#actor.events
 if phase=='before-local-apply' then
  server.engineHandlers.onUpdate(0)
  assert(#actor.events==before+1 and actor.events[#actor.events].data.token==data.token)
  server.engineHandlers.onUpdate(0);assert(#actor.events==before+1)
  ack(data)
 else
  handlers.RequiemSmithingUpgradeLedger({actor=actor,entries={[source.id]={recordId=source.recordId,
   tier=data.tier,multiplier=data.multiplier,protectedToolToken=data.token}}})
  server.engineHandlers.onUpdate(0);assert(#actor.events==before)
 end
 assert(hammer.writes==1 and hammer.values.condition==7 and actor.inventory:countOf('iron_ingot')==28)
 reload();server.engineHandlers.onUpdate(0);assert(hammer.writes==1)
end
-- A failed native write is retried after current save, never output/materials.
do
 local actor,hammer=setup(8,3)
 hammer.failWrite=1
 handlers.RequiemSmithingCraftRequest(craft(actor,hammer))
 assert(#actor.events==0 and hammer.count==1 and hammer.values.condition==8 and next(pending()))
 assert(actor.inventory:countOf('arrows')==20)
 reload();server.engineHandlers.onUpdate(0)
 event(actor,'RequiemSmithingCraftResult',true)
 assert(hammer.values.condition==7 and hammer.writes==1 and hammer.splitRemainder.count==2)
 assert(actor.inventory:countOf('iron_ingot')==28 and actor.inventory:countOf('arrows')==20)
 server.engineHandlers.onUpdate(0);assert(#actor.events==1 and hammer.writes==1)
end
-- Returning the unspent stack may fail after accepted wear: do not wear twice.
do
 local actor,hammer=setup(8,3);hammer.failRemainderMove=1
 handlers.RequiemSmithingCraftRequest(craft(actor,hammer))
 assert(hammer.writes==1 and #actor.events==0 and next(pending()))
 reload();server.engineHandlers.onUpdate(0)
 assert(hammer.writes==1 and hammer.splitRemainder.parentContainer==actor)
 event(actor,'RequiemSmithingCraftResult',true)
 assert(actor.inventory:countOf('repair_master_01')==3 and next(pending())==nil)
end
-- Post-commit transfers retain the exact live handle; known removal is paid,
-- while an ambiguous invalid native handle reports failure and returns copies.
for _,mode in ipairs({'transfer','removed','invalid'}) do
 local actor,hammer=setup(8,3);hammer.failWrite=1
 handlers.RequiemSmithingCraftRequest(craft(actor,hammer))
 local other=newActor();local spare=add(actor,'repair_master_01',1,16)
 if mode=='transfer' then hammer:moveInto(other)
 elseif mode=='removed' then hammer:remove(1)
 else hammer.invalid=true;hammer.splitRemainder.failMove=1 end
 server.engineHandlers.onUpdate(0)
 if mode=='invalid' then
  assert(next(pending())~=nil and #actor.events==0)
  server.engineHandlers.onUpdate(0)
  assert(event(actor,'RequiemSmithingCraftResult',false).reason=='missing_tool')
  assert(hammer.writes==0)
 else
  event(actor,'RequiemSmithingCraftResult',true)
  assert(hammer.writes==(mode=='transfer' and 1 or 0))
 end
 assert(spare.values.condition==16 and spare.writes==0)
 assert(hammer.splitRemainder.parentContainer==actor and next(pending())==nil)
end
-- A new game drops old receipts; no old action resumes there.
do
 local actor,hammer=setup();hammer.failWrite=1
 handlers.RequiemSmithingCraftRequest(craft(actor,hammer));assert(next(pending()))
 server.engineHandlers.onNewGame();server.engineHandlers.onUpdate(0)
 assert(next(pending())==nil and server.engineHandlers.onSave().toolUseSerial==0)
 assert(hammer.writes==0 and #actor.events==0)
 handlers.RequiemSmithingUpgradeLedger(nil)
end
-- Actual PLAYER save/load/apply callbacks retain the pending identity before
-- application and the acknowledgement token afterward. Never serialize native
-- record handles from a rule, reopen UI on a replay, or award XP twice.
do
 local f=assert(io.open('scripts/Requiem/smithing_upgrade.lua'));local source=f:read('*a');f:close()
 local function slice(a,b)return assert(source:match('('..a..'.-)\n'..b))end
 local actor,hammer=setup();local object=add(actor,'iron_sword',1);local data=temper(actor,hammer,object)
 handlers.RequiemSmithingConsumeProtectedMaterials(data)
 local queued,xp,cleaned={},0,0
 local env=setmetatable({self=actor,copy=copy,cfg=balance.perks.smithing.tempering,DEBUG=false,I={},
  ledger={},protectedRequestSerial=data.token,pendingUpgrade=true,element=true,
  pendingProtectedUpgrade={token=data.token,item=object,target=data.tier,mult=data.multiplier,rule={nativeRecord=true}},
  rules={resolve=function(item)return {record=records[item.recordId],originalRecordId=item.recordId,material='iron'}end},
  core={sendGlobalEvent=function(name,payload)queued[#queued+1]={name=name,data=payload}end},
  craftingUi={loadState=function()cleaned=cleaned+1 end,saveState=function()return {requestSerial=4}end},
  registerCraftingXpPreview=function()end,registerCraftingXpAuthority=function()end,
  craftingTooltips={register=function()end},resetInteractionState=function()end,
  ui={showMessage=function()end},l10n=function(key)return key end,displayName=function()return 'Iron Sword'end,
  awardTemperingXp=function()xp=xp+1 end,rebuild=function()error('loaded transaction reopened UI')end}, {__index=_G})
 env.destroyUi=function()env.element=nil;cleaned=cleaned+1 end
 local body=slice('local function syncCache%b()','local function armorerBase')..'\n'
  ..slice('local function applyProtectedUpgrade%b()','local function requestProtectedUpgrade')..'\n'
  ..slice('local function onProtectedMaterialsResult%b()','local function onVariantApplied')..'\n'
  ..slice('local function onLoad%b()','local function onRepairDisabled')
 local chunk=assert(loadstring(body..'\nreturn onSave,onLoad,onProtectedMaterialsResult'));setfenv(chunk,env)
 local savePlayer,loadPlayer,receive=chunk()
 local saved=savePlayer()
 assert(saved.pendingProtectedUpgrade.item==object and saved.pendingProtectedUpgrade.rule==nil)
 reload();loadPlayer(saved);server.engineHandlers.onUpdate(0)
 assert(env.pendingUpgrade and cleaned==2 and env.element==nil)
 receive(actor.events[#actor.events].data)
 assert(xp==1 and not env.pendingUpgrade and env.pendingProtectedUpgrade==nil and hammer.writes==0)
 local after=savePlayer()
 assert(after.ledger[object.id].protectedToolToken==data.token)
 reload();loadPlayer(after)
 handlers.RequiemSmithingUpgradeLedger(queued[#queued].data)
 assert(hammer.writes==1 and next(pending())==nil and not env.pendingUpgrade)
 receive({token=data.token,ok=true,multiplier=data.multiplier})
 for _,event in ipairs(queued)do handlers[event.name](event.data)end
 assert(hammer.writes==1 and xp==1 and env.element==nil)
end
report('PASS smithing tool uses: exact instances, preview/admission, batches/stacks/breakage, craft/temper/protected ACK, services/processing, actual PLAYER/GLOBAL current saves and native retry/terminal failure')
