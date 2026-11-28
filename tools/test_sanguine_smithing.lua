-- Actual personal/GLOBAL tempering owners; native APIs are modeled.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local fixture=assert(read('tools/test_projectile_smithing_policy.lua'):match('^(.-)\nfor _,obj in ipairs%(excluded%)do'))
local run=assert(loadstring(fixture..'\n'..[=[
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function near(a,b)assert(math.abs(a-b)<1e-9,tostring(a)..' ~= '..tostring(b))end
package.loaded['scripts.Requiem.pure_bonuses']={effectMagnitude=function(actor,key)
 assert(key=='smithingImprovement');return actor.bonus or 0
end}
local cfg=balance.perks.smithing.tempering
local tier=cfg.tiers[3]
local owner={bonus=5}
local rule={}
near(rules.improvementMultiplier(owner,rule,tier,false),1+(tier.multiplier-1)*1.05)
near(rules.improvementMultiplier(owner,rule,tier,true),tier.multiplier)
near(rules.improvementMultiplier(owner,{fixedMultiplier=1.25},tier,false),1.25)
owner.bonus=0;near(rules.improvementMultiplier(owner,rule,tier,false),tier.multiplier)
owner.bonus=5
assert(rules.canImprove({tier=3,multiplier=tier.multiplier},3,rules.improvementMultiplier(owner,rule,tier,false)))
assert(not rules.canImprove({tier=3,multiplier=1.3},3,1.126),'never downgrade')
assert(not rules.canImprove({tier=4,multiplier=1.03},3,1.126),'never lower quality tier')

-- Execute the real PLAYER admission, quote/preview and mutation requests.
local source=read('scripts/Requiem/smithing_upgrade.lua')
local function slice(a,b)return assert(source:match('('..a..'.-)\n'..b))end
local current,skill,missing,shortage,toolOk={},50,nil,nil,true
local itemObject=item(melee);local player=actorWithInventory(itemObject);player.bonus=5
local sent={}
local env=setmetatable({self=player,cfg=cfg,rules=rules,serviceMode=false,
 currentEntry=function()return current end,armorerBase=function()return skill end,
 bestTier=function(value)local best=0;for i,t in ipairs(cfg.tiers)do if value>=t.skill then best=i end end;return best end,
 missingPerk=function()return missing end,perkName=function(id)return id end,
 l10n=function(key)return key end,materialRequirements=function()return {{recordId='iron_ingot',count=1}}end,
 firstMissingMaterial=function()return shortage,0 end,materialName=function()return 'iron'end,
 materialSummary=function()return 'iron'end,copy=copy,pendingUpgrade=false,
 hammerStateForTarget=function()return {},{recordId='repair_master_01'},toolOk,{quality=1.3}end,
 ui={showMessage=function()end},I={Combat={getRequiemWeaponDisplayStats=function()
  return {mode='ranged',minDamage=100,maxDamage=100}
 end}},Weapon=Weapon,Armor=Armor,displayName=function()return 'Iron'end,
 captureEquipmentUse=function()return {},false end,
 core={sendGlobalEvent=function(name,data)sent[#sent+1]={name=name,data=data}end},
 playerGold=function()return 999 end,temperServiceValues=function()return 0,0 end,
 servicePricing=require('scripts.Requiem.service_pricing'),
 itemPicker={itemTooltipSpec=function(item,opts)
  assert(item==itemObject and opts.weaponSummary and opts.damageMultiplier>0)
  return {title=opts.title,rows={}}
 end},
 requestProtectedUpgrade=function(...)error('ordinary test used protected route')end}, {__index=_G})
local body=slice('local function statusFor%(item%)','local function assessTemperDisplay')..'\n'
 ..slice('local function futureTemperPreview%(item,rule,target%)','local function improve')..'\n'
 ..slice('local function improve%(item%)','local function buildTemperLayout')
local chunk=assert(loadstring(body..'\nreturn statusFor,futureTemperPreview,improve'));setfenv(chunk,env)
local status,preview,improve=chunk()
local resolved,target,_,consume,requirements,allowed=status(itemObject)
assert(resolved.upgradeable and target==3 and consume and #requirements==1 and allowed)
local enhanced=1+(tier.multiplier-1)*1.05
near(preview(itemObject,resolved,target).multiplier,enhanced)
current={tier=3,multiplier=tier.multiplier}
assert(select(2,status(itemObject))==3,'belt enables same-tier retempering')
improve(itemObject);assert(#sent==1 and sent[1].name=='RequiemSmithingApplyVariant')
near(sent[1].data.multiplier,enhanced);assert(sent[1].data.tier==3 and #sent[1].data.ingredients==1,'tier='..tostring(sent[1].data.tier)..' materials='..#sent[1].data.ingredients)
env.pendingUpgrade=false;current={tier=3,multiplier=enhanced,displayVersion=3};assert(select(2,status(itemObject))==nil)
player.bonus=0;assert(select(2,status(itemObject))==nil,'removing belt never downgrades improved gear')
current={};player.bonus=5
missing='requiem.smithing.basic';assert(select(2,status(itemObject))==nil);missing=nil
skill=0;assert(select(2,status(itemObject))==nil);skill=50
shortage={recordId='iron_ingot',count=1};assert(select(6,status(itemObject))==false);shortage=nil
toolOk=false;improve(itemObject);assert(#sent==1,'belt bypassed hammer');toolOk=true

-- GLOBAL revalidates worn bonus before consuming resources; both routes persist
-- the calculated result instead of reading the belt again when using the item.
for _,handler in ipairs({'RequiemSmithingApplyVariant','RequiemSmithingConsumeProtectedMaterials'})do
 local obj=item(melee);local actor=actorWithInventory(obj);actor.bonus=5
 local data=request(actor,obj,false);data.tier=3;data.multiplier=enhanced
 server.eventHandlers[handler](data)
 local result=actor.events[#actor.events]
 assert(result and (result.name=='RequiemSmithingVariantApplied' or result.data.ok))
 near(result.data.multiplier,enhanced)
 if handler=='RequiemSmithingApplyVariant'then
  near(require('scripts.Requiem.smithing_upgrade_cache').multiplier(result.data.newItem),enhanced)
  local saved=server.engineHandlers.onSave();actor.bonus=0
  server.engineHandlers.onLoad(saved)
  near(require('scripts.Requiem.smithing_upgrade_cache').multiplier(result.data.newItem),enhanced)
 else
  -- The actual protected apply function stores the validated reply in the
  -- existing PLAYER ledger and publishes it to GLOBAL, then survives load.
  local ledger={}
  local protectedEnv=setmetatable({ledger=ledger,copy=copy,serviceMode=false,DEBUG=false,
   l10n=function(key)return key end,displayName=function()return 'Iron'end,ui={showMessage=function()end},I={},
   awardTemperingXp=function()end,rebuild=function()end,
   syncCache=function(token)server.eventHandlers.RequiemSmithingUpgradeLedger({actor=actor,entries=copy(ledger),protectedToolToken=token})end}, {__index=_G})
  local fn=assert(loadstring(slice('local function applyProtectedUpgrade%b()','local function requestProtectedUpgrade')..'\nreturn applyProtectedUpgrade'))
  setfenv(fn,protectedEnv);fn()(obj,rules.resolve(obj),3,tier,result.data.multiplier,data.token,result.data)
  near(ledger[tostring(obj.id)].multiplier,enhanced)
  local saved=server.engineHandlers.onSave();server.engineHandlers.onLoad(saved)
  near(require('scripts.Requiem.smithing_upgrade_cache').multiplier(obj),enhanced)
 end
 local stale=item(melee);local a=actorWithInventory(stale);a.bonus=0
 local invalid=request(a,stale,false);invalid.tier=3;invalid.multiplier=enhanced
 local count=a.inventory:countOf('iron_ingot');server.eventHandlers[handler](invalid)
 assert(a.events[#a.events].data.reason=='improvement_changed' and a.inventory:countOf('iron_ingot')==count)
 local npc=item(melee);local client=actorWithInventory(npc);client.bonus=5
 local service=request(client,npc,true);service.tier=3;service.multiplier=tier.multiplier
 server.eventHandlers[handler](service)
 near(client.events[#client.events].data.multiplier,tier.multiplier)
end
report('PASS Sanguine smithing: personal5% excess-only, same-tier improvement/no downgrade, unchanged skill/perk/tool/material/tier gates, service/fixed isolation, actual preview/request/GLOBAL revalidation, ordinary/protected current-save cache')
]=]));run()
