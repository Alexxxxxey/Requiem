-- Actual catalog, LOAD records and crafting authority; synthetic ingredient
-- potency rows isolate all five caps without altering production ingredient data.
local report=print
local balance=require('scripts.Requiem.balance_config')
local cfg=balance.alchemyMvp
local catalog=require('scripts.Requiem.potion_catalog')
local effects=require('scripts.Requiem.alchemy_mvp_effects')
local potionRules=require('scripts.Requiem.potion_balance_rules')
local data=require('scripts.Requiem.alchemy_mvp_data')
local cures={'curePoison','cureCommonDisease','cureBlightDisease'}
local cureIds={curePoison='p_cure_poison_s',cureCommonDisease='p_cure_common_s',cureBlightDisease='p_cure_blight_s'}
local records,apparatus,events={},{},{}
local serial,generated=0,0
local function copy(t) local out={} for k,v in pairs(t or {}) do out[k]=v end return out end
local tierNames={AlchemyMvpTierBargain='TIER_bargain',AlchemyMvpTierCheap='TIER_cheap',
 AlchemyMvpTierStandard='TIER_standard',AlchemyMvpTierQuality='TIER_quality',AlchemyMvpTierExclusive='TIER_exclusive'}
local function L(key,params)
 if params then
  local text=params.effects or params.effect or key
  if key:find('Fixed',1,true) then return text end -- fixed localization omits the quality parameter
  return params.quality and (params.quality..': '..text) or text
 end
 return tierNames[key] or key
end
local core={l10n=function() return L end,magic={effects={records={}}}}
local loaderWrites=0
local loadStore=setmetatable({},{__index=function(_,id) return records[id] end,
 __newindex=function(_,id,value) loaderWrites=loaderWrites+1;records[id]=value end})
local content={RANGE={Self=0},magicEffects={records={}},potions={records=loadStore}}
local types={Actor={},Player={},NPC={stats={skills={}}},Apparatus={},Potion={records=records}}
types.Player.objectIsInstance=function(a) return a and a.isPlayer==true end
types.Actor.inventory=function(a) return a.inv end
types.NPC.stats.skills.alchemy=function(a) return a.skill end
types.Apparatus.record=function(id) return apparatus[id] end
types.Apparatus.records=apparatus
types.Apparatus.objectIsInstance=function(o) return o and o.type==types.Apparatus end
types.Potion.createRecordDraft=function(t)
 assert(t.template,'native dynamic potion needs its catalog template')
 local draft=copy(t.template)
 for k,v in pairs(t) do if k~='template' then draft[k]=v end end
 return draft
end
local world={}
world.createRecord=function(draft)
 generated=generated+1
 local rec=copy(draft);rec.id='Generated:cure:'..generated;records[rec.id]=rec;return rec
end
world.createObject=function(id,count)
 assert(records[id] or data.get(id) or apparatus[id],'unknown native fixture record '..tostring(id))
 serial=serial+1
 local o={id='object:'..serial,recordId=id,count=count,type=apparatus[id] and types.Apparatus or nil}
 function o:isValid() return self.count>0 end
 function o:remove(n) assert(self.count>=(n or self.count));self.count=self.count-(n or self.count) end
 function o:moveInto(inv) self.parentContainer=inv.actor;inv.objects[#inv.objects+1]=self end
 return o
end
package.loaded['openmw.core']=core
package.loaded['openmw.content']=content
package.loaded['openmw.types']=types
package.loaded['openmw.world']=world
package.loaded['openmw.interfaces']={}
package.loaded['scripts.Requiem.debug_log']={enabled=function() return false end,print=function() end}
local questOriginal={id='p_cure_common_unique',name='Trebonius special cure',effects={{id='curecommondisease',duration=0}},value=1000}
records.p_cure_common_unique=questOriginal
dofile('scripts/Requiem/potion_catalog_content.lua').engineHandlers.onContentFilesLoaded()
local count=0
for id in pairs(records) do if id~='p_cure_common_unique' then count=count+1 end end
assert(count==168 and loaderWrites==168,'catalog LOAD writes 153 canonical bottles and 15 internal adverse payloads')
assert(records.p_cure_common_unique==questOriginal,'unique quest cure remains untouched')
for _,key in ipairs(cures) do
 assert(catalog.isFixed(key) and #catalog.tiers(key)==1 and catalog.tiers(key)[1]=='standard')
 local rec=assert(records[cureIds[key]])
 assert(#rec.effects==1 and rec.effects[1].id==effects.get(key).magicEffectId)
 assert(rec.effects[1].duration==0 and (rec.effects[1].magnitudeMin or 0)==0)
 assert(not rec.name:find('TIER_',1,true),'fixed cure name has no quality label')
 local visual=catalog.visual('standard')
 assert(rec.value==potionRules.value(key,'standard') and rec.weight==cfg.tierWeights.standard)
 assert(rec.model==visual.model and rec.icon==visual.icon, 'fixed cure appearance must use its retained Standard record')
 for _,tier in ipairs(catalog.tierOrder) do
  assert(catalog.recordId(key,tier)==cureIds[key] and catalog.effectiveTier(key,tier)=='standard')
 end
end
assert(not catalog.isFixed('restoreHealth') and #catalog.tiers('restoreHealth')==5)
assert(not catalog.isFixedResult({}),'empty effects are not an all-fixed result')
assert(catalog.resultTier({},'exclusive')=='exclusive')
assert(catalog.isFixedResult({{key='curePoison'},{key='cureBlightDisease'}}))
assert(not catalog.isFixedResult({{key='curePoison'},{key='restoreHealth'}}))
local actor={isPlayer=true,recordId='player',skill={base=100,modified=100}}
actor.inv={actor=actor,objects={}}
function actor.inv:countOf(id)
 local total=0;for _,o in ipairs(self.objects) do if o.recordId==id then total=total+o.count end end;return total
end
function actor.inv:findAll(id)
 local out={};for _,o in ipairs(self.objects) do if o.recordId==id then out[#out+1]=o end end;return out
end
function actor:sendEvent(name,result) assert(name=='RequiemAlchemyMvpCraftResult');events[#events+1]=result end
local global=dofile('scripts/Requiem/alchemy_mvp_global.lua')
local function own(id,n) world.createObject(id,n or 1):moveInto(actor.inv) end
local toolIds={}
for _,tier in ipairs(catalog.tierOrder) do
 toolIds[tier]={}
 for _,kind in ipairs({'mortar','retort','alembic','calcinator'}) do
  local id='test_'..kind..'_'..tier
  apparatus[id]={id=id,quality=1};cfg.apparatusTierCaps[id]=tier
  toolIds[tier][kind]=id;own(id)
 end
end
local potencies={bargain={1,1},cheap={1,2},standard={2,2},quality={1,3},exclusive={3,3}}
local function fixture(keys,tier,slot)
 serial=serial+1
 local a,b='test_cure_a_'..serial,'test_cure_b_'..serial
 for index,id in ipairs({a,b}) do
  local row={effects={}}
  for k,key in ipairs(keys) do row.effects[k]={key=key,slot=slot or k,potency=potencies[tier][index]} end
  data.ingredients[id]=row;own(id)
 end
 return {a,b}
end
local function perk(enabled,tier)
 global.eventHandlers.RequiemAlchemyPerkCapChanged({actor=actor,canBrew=enabled,potionTierKey=tier,poisonTierKey=tier})
end
local function request(ids,tier,overrides)
 local tools=toolIds[tier]
 local req={actor=actor,token=serial,ingredients=ids,apparatusId=tools.mortar,
  toolIds={retort=tools.retort,alembic=tools.alembic,calcinator=tools.calcinator},craftKind='potion'}
 for key,value in pairs(overrides or {}) do req[key]=value end
 global.eventHandlers.RequiemAlchemyMvpCraft(req);return assert(events[#events])
end
local function craft(keys,tier,kind)
 perk(true,tier)
 local ids=fixture(keys,tier);local result=request(ids,tier,{craftKind=kind or 'potion'})
 assert(result.ok,tostring(result.reason))
 assert(result.ingredientTier==tier and result.perkTier==tier and result.mortarTier==tier)
 for _,id in ipairs(ids) do assert(actor.inv:countOf(id)==0,'craft consumes one unit of each ingredient') end
 assert(actor.inv:countOf(result.potionId)>0)
 local rec=assert(records[result.potionId])
 assert(rec.weight==0.5,'every brewed single or mixed bottle must weigh 0.5')
 return result,rec
end
for _,key in ipairs(cures) do
 for _,tier in ipairs(catalog.tierOrder) do
  local result,rec=craft({key},tier)
  assert(result.potionId==cureIds[key] and result.tierKey=='standard')
  assert(not rec.name:find('TIER_',1,true))
 end
end
-- Both poison singles and mixtures inherit the same weight at every quality.
for _,tier in ipairs(catalog.tierOrder) do
 for _,keys in ipairs({{'damageHealth'},{'lingeringDamageHealth'},{'paralysis'},
  {'damageHealth','lingeringDamageHealth','paralysis'}}) do
  local result,rec=craft(keys,tier,'poison')
  assert(result.tierKey==tier and rec.value==cfg.tierValues[tier])
  if #keys>1 then
   local saved,beforeGenerated=global.engineHandlers.onSave(),generated
   global=dofile('scripts/Requiem/alchemy_mvp_global.lua');global.engineHandlers.onLoad(saved)
   local repeated=craft({'paralysis','lingeringDamageHealth','damageHealth'},tier,'poison')
   assert(repeated.potionId==result.potionId and generated==beforeGenerated,
    'current poison mixture cache must survive reload without new records')
  end
 end
end

-- Complete common-effect groups decide the result. A forged obsolete UI mode
-- cannot filter out adverse effects or turn a drinkable mixture into coating.
local poisonRules=require('scripts.Requiem.weapon_poison_rules')
for _,tier in ipairs(catalog.tierOrder) do
 local keys={'restoreHealth','damageHealth','lingeringDamageHealth','paralysis'}
 local result,rec=craft(keys,tier,'poison')
 assert(#result.effectKeys==3 and #rec.effects==3 and #result.discovery==6 and not poisonRules.bottle(rec))
 assert(potionRules.tierForRecord(rec,records)==tier and rec.value==potionRules.value('restoreHealth',tier))
 local seen={}
 for _,effect in ipairs(rec.effects) do
  assert(effect.id~='poison' and effect.id~='requiem_poison_paralysis',
   'adverse components stay inert until the existing potion owner applies them once')
  seen[effect.id]=(seen[effect.id] or 0)+1
 end
 assert(seen.restorehealth==1 and seen[effects.get('damageHealth').bottleEffectId]==1
  and seen[effects.get('lingeringDamageHealth').bottleEffectId]==1 and not seen[effects.get('paralysis').bottleEffectId],
  'only the first three common effects enter the result')
 local saved,beforeGenerated=global.engineHandlers.onSave(),generated
 global=dofile('scripts/Requiem/alchemy_mvp_global.lua');global.engineHandlers.onLoad(saved)
 local repeated=craft(keys,tier,'potion')
 assert(repeated.potionId==result.potionId and generated==beforeGenerated,
  'current mixed cache survives reload independently of obsolete modes')
 local pureResult,pureRecord=craft({'damageHealth','paralysis'},tier,'potion')
 assert(#pureResult.effectKeys==2 and poisonRules.bottle(pureRecord),
  'all-harmful result remains weapon poison even if a request claims potion mode')
end
-- Bottle blending goes through the same craft authority and inventory transaction.
local savedBeforeScriptTemplate=global.engineHandlers.onSave()
global=dofile('scripts/Requiem/alchemy_mvp_global.lua');perk(true,'exclusive')
local scriptTemplate=records[catalog.recordId('restoreHealth','standard')]
local templateScript=scriptTemplate.mwscript
scriptTemplate.mwscript='ThirdPartyQuest'
local scriptResult,scriptRecord=craft({'restoreHealth','restoreMagicka','restoreStamina'},'standard','potion')
assert(scriptResult.ok and scriptRecord.mwscript=='' and scriptTemplate.mwscript=='ThirdPartyQuest',
 'new owned mixtures must not inherit a foreign quest script from their appearance template')
scriptTemplate.mwscript=templateScript
global=dofile('scripts/Requiem/alchemy_mvp_global.lua');global.engineHandlers.onLoad(savedBeforeScriptTemplate)
perk(true,'exclusive')
local function bottle(key,tier) return catalog.recordId(key,tier or 'standard') end
local function mix(a,b,tier) return request({},tier or 'exclusive',{bottles={a,b}}) end
local health=bottle('restoreHealth')
local before=actor.inv:countOf(health)
own(health,2)
assert(mix(health,health).potionId==bottle('restoreHealth','quality') and actor.inv:countOf(health)==before)
own(health);local stamina=bottle('restoreStamina');own(stamina)
local pair=mix(health,stamina);assert(pair.ok and #pair.effectKeys==2)
local ice=bottle('resistFrost');own(ice)
local triple=mix(pair.potionId,ice);assert(triple.ok and #triple.effectKeys==3)
local fire=bottle('resistFire');own(fire)
local limited=mix(fire,triple.potionId)
assert(limited.ok and table.concat(limited.effectKeys,',')=='resistFire,restoreHealth,restoreStamina')
local wrong=bottle('restoreMagicka','cheap');own(wrong);own(health)
local count=actor.inv:countOf(health)
assert(mix(health,wrong).reason=='AlchemyMixEqualQuality' and actor.inv:countOf(health)==count)
assert(mix(health,health,'standard').ok==false)
local cure=bottle('curePoison');own(cure,2)
assert(mix(cure,cure).reason=='AlchemyMixNoUpgrade')
local top=bottle('healthRegeneration','exclusive');own(top,2)
assert(mix(top,top).reason=='AlchemyMixNoUpgrade')
local d,par=bottle('damageHealth'),bottle('paralysis');own(d);own(par)
local poison=mix(d,par);assert(poison.ok and poisonRules.bottle(records[poison.potionId]))
assert(mix(health,poison.potionId).ok,'pure generated poisons are valid mixing inputs')
assert(not potionRules.bottle('p_cure_common_unique',records))
for _,caps in ipairs({{potion='standard',poison='exclusive'},{potion='exclusive',poison='bargain'}}) do
 global.eventHandlers.RequiemAlchemyPerkCapChanged({actor=actor,canBrew=true,
  potionTierKey=caps.potion,poisonTierKey=caps.poison})
 local mixedIds=fixture({'restoreHealth','paralysis'},'exclusive')
 local result=request(mixedIds,'exclusive',{craftKind='poison'})
 assert(result.ok and result.perkTier==caps.potion and result.tierKey==caps.potion,
  'drinkable mixed recipes use the potion perk cap, not a caller-controlled mode')
 local pureIds=fixture({'paralysis','damageHealth'},'exclusive')
 result=request(pureIds,'exclusive',{craftKind='potion'})
 assert(result.ok and result.perkTier==caps.poison and result.tierKey==caps.poison,
  'pure-poison recipes retain the poison perk cap')
end
perk(true,'exclusive')
local limitedIds=fixture({'restoreHealth','paralysis'},'exclusive')
local limited=request(limitedIds,'exclusive',{toolIds={retort=toolIds.cheap.retort,
 alembic=toolIds.exclusive.alembic,calcinator=toolIds.exclusive.calcinator}})
assert(limited.ok and limited.tierKey=='cheap','automatic result classification cannot bypass apparatus limits')

-- All-fixed multi-effect caches normalize before creation and survive current saves.
for _,keys in ipairs({{'curePoison','cureCommonDisease'},cures}) do
 local firstId
 for index,tier in ipairs(catalog.tierOrder) do
  local result,rec=craft(keys,tier);firstId=firstId or result.potionId
  assert(result.potionId==firstId and result.tierKey=='standard')
  assert(rec.value==potionRules.mixtureValue(keys,'standard'))
  assert(potionRules.tierForRecord(rec,records)=='standard','actual all-fixed draft must retain its canonical tier')
  assert(#rec.effects==#keys and not rec.name:find('TIER_',1,true))
  for _,effect in ipairs(rec.effects) do assert(effect.duration==0 and effect.magnitudeMin==0 and effect.magnitudeMax==0) end
  if index==2 then
   local saved=global.engineHandlers.onSave()
   assert(saved.schema==4,'current crafting cache must use schema 4')
   global=dofile('scripts/Requiem/alchemy_mvp_global.lua');global.engineHandlers.onLoad(saved)
  end
 end
end
local previousScaled
for _,tier in ipairs(catalog.tierOrder) do
 local result,rec=craft({'curePoison','restoreHealth'},tier)
 local scaled=assert(records[catalog.recordId('restoreHealth',tier)])
 assert(result.tierKey==tier)
 assert(rec.value==potionRules.mixtureValue({'curePoison','restoreHealth'},tier),
  'a mixed cure must contribute its approved fixed price')
 assert(potionRules.tierForRecord(rec,records)==tier,'actual mixed draft must match the canonical tier payload')
 assert(rec.model==scaled.model and rec.icon==scaled.icon and rec.weight==scaled.weight,
  'a fixed cure must not lend Standard appearance to a scalable mixture')
 assert(rec.name:find('TIER_'..tier,1,true))
 local foundCure,foundScaled=false,false
 for _,effect in ipairs(rec.effects) do
  if effect.id==effects.get('curePoison').magicEffectId then
   foundCure=true;assert(effect.duration==0 and effect.magnitudeMin==0 and effect.magnitudeMax==0)
  elseif effect.id==effects.get('restoreHealth').magicEffectId then
   foundScaled=true;assert(effect.magnitudeMin==scaled.effects[1].magnitudeMin and effect.duration==scaled.effects[1].duration)
  else error('unexpected mixed effect') end
 end
 assert(foundCure and foundScaled)
 if previousScaled then assert(result.potionId~=previousScaled,'scaled combinations retain distinct tier caches') end
 previousScaled=result.potionId
 local saved,beforeGenerated=global.engineHandlers.onSave(),generated
 assert(saved.schema==4)
 global=dofile('scripts/Requiem/alchemy_mvp_global.lua');global.engineHandlers.onLoad(saved)
 local repeated,repeatedRecord=craft({'restoreHealth','curePoison'},tier)
 assert(repeated.potionId==result.potionId and generated==beforeGenerated,
  'priced mixture cache must survive current save/load and reordered effects')
 assert(repeatedRecord.value==rec.value)
end
local resourceKeys={'healthRegeneration','carryWeight','fortifyHealth'}
local resourceMix,resourceRecord=craft(resourceKeys,'exclusive')
assert(#resourceRecord.effects==3 and resourceRecord.value==potionRules.mixtureValue(resourceKeys,'exclusive'))
assert(potionRules.tierForRecord(resourceRecord,records)=='exclusive')
local resourceSave,beforeResourceGenerated=global.engineHandlers.onSave(),generated
assert(resourceSave.schema==4)
global=dofile('scripts/Requiem/alchemy_mvp_global.lua');global.engineHandlers.onLoad(resourceSave)
local resourceRepeated=craft(resourceKeys,'exclusive')
assert(resourceRepeated.potionId==resourceMix.potionId and generated==beforeResourceGenerated)
-- Earlier cache schemas are rejected; an existing older bottle is not rewritten.
local earlierSave=copy(resourceSave);earlierSave.schema=3
resourceRecord.effects[1].duration=600
global=dofile('scripts/Requiem/alchemy_mvp_global.lua');global.engineHandlers.onLoad(earlierSave)
assert(next(global.engineHandlers.onSave().potionCache)==nil)
local rebuilt,rebuiltRecord=craft(resourceKeys,'exclusive')
assert(rebuilt.potionId~=resourceMix.potionId and generated==beforeResourceGenerated+1,
 'a rejected earlier cache must not reuse its existing generated bottle')
assert(rebuiltRecord.value==potionRules.mixtureValue(resourceKeys,'exclusive')
 and rebuiltRecord.effects[1].duration==300 and resourceRecord.effects[1].duration==600,
 'new crafting must use the current duration and leave existing bottles alone')
-- Output normalization does not bypass brewing, equipment, stock or knowledge gates.
local gateIngredients=fixture({'curePoison'},'exclusive')
perk(false,'exclusive')
local denied=request(gateIngredients,'exclusive')
assert(not denied.ok and denied.reason=='alchemy_fundamentals_required')
for _,id in ipairs(gateIngredients) do assert(actor.inv:countOf(id)==1) end
perk(true,'exclusive');denied=request(gateIngredients,'exclusive',{apparatusId=''})
assert(not denied.ok and denied.reason=='apparatus_missing')
actor.inv:findAll(gateIngredients[1])[1]:remove(1)
denied=request(gateIngredients,'exclusive');assert(not denied.ok and denied.reason=='ingredients_missing')
local locked=fixture({'curePoison'},'exclusive',4)
actor.skill.modified=0;denied=request(locked,'exclusive')
assert(not denied.ok and denied.reason=='no_common_effect')
for _,id in ipairs(locked) do assert(actor.inv:countOf(id)==1) end
actor.skill.modified=100
local empty=fixture({},'exclusive');local beforeGenerated=generated
denied=request(empty,'exclusive')
assert(not denied.ok and denied.reason=='no_common_effect' and generated==beforeGenerated)
for _,id in ipairs(empty) do assert(actor.inv:countOf(id)==1) end
-- Execute actual preview helpers, preserving unknown-effect secrecy and choosing
-- tier metadata from known scalable effects rather than a cure sorted first.
local handle=assert(io.open('scripts/Requiem/alchemy_mvp_player.lua','r'))
local source=handle:read('*a');handle:close()
local previewBody=assert(source:match('(local function previewResultTier.-)\nlocal function resultPanel'))
local preview=assert(loadstring(previewBody..'\nreturn previewPotionName,resultTooltipSpec'))
local env={potionCatalog=catalog,potionRules=potionRules,effectCatalog=effects,Potion=types.Potion,L=L,selectedIngredients={'a','b'},
 tierLabel=function(tier) return 'TIER_'..tier end,
 resultEffectStrength=function(group,tier) return group.key..':'..tier end,
 itemPicker={recordTooltipSpec=function(id,spec)
  local rec=assert(records[id]);spec.sourceId=id;spec.model=rec.model
  local rows={{label=L('requiemWeight'),value=tostring(rec.weight)},
   {label=L('ItemPickerValue'),value=tostring(rec.value)}}
  for _,row in ipairs(spec.rows or {}) do rows[#rows+1]=row end
  spec.rows=rows
  return spec
 end}}
setmetatable(env,{__index=_G});setfenv(preview,env)
local previewName,previewSpec=preview()
local function previewValue(spec)
 for _,row in ipairs(spec.rows or {}) do if row.label==L('ItemPickerValue') then return tonumber(row.value) end end
end
local knownCure={key='curePoison',name='Known cure'}
local knownScaled={key='restoreHealth',name='Known restore'}
local pure={known={knownCure},previewTier='exclusive'}
local hiddenScaled={known={knownCure},eligible={knownCure,knownScaled},previewTier='exclusive'}
assert(previewName(pure)=='Known cure' and previewName(hiddenScaled)==previewName(pure))
local pureSpec,hiddenSpec=previewSpec(pure),previewSpec(hiddenScaled)
assert(pureSpec.sourceId==cureIds.curePoison and previewValue(pureSpec)==records[cureIds.curePoison].value)
assert(hiddenSpec.sourceId==pureSpec.sourceId and previewValue(hiddenSpec)==previewValue(pureSpec) and #hiddenSpec.rows==3)
assert(pureSpec.rows[3].value=='curePoison:standard')
local mixed={known={knownCure,knownScaled},previewTier='exclusive'}
local mixedSpec=previewSpec(mixed)
assert(previewName(mixed):find('TIER_exclusive',1,true))
assert(mixedSpec.sourceId==catalog.recordId('restoreHealth','exclusive')
 and previewValue(mixedSpec)==potionRules.mixtureValue({'curePoison','restoreHealth'},'exclusive'))
assert(mixedSpec.rows[4].value=='restoreHealth:exclusive')
local secondCure={key='cureCommonDisease',name='Known second cure'}
local pureMixSpec=previewSpec({known={knownCure,secondCure},previewTier='exclusive'})
assert(previewValue(pureMixSpec)==potionRules.mixtureValue({'curePoison','cureCommonDisease'},'standard'))
local hiddenThird=previewSpec({known={knownCure,knownScaled},eligible={knownCure,knownScaled,secondCure},previewTier='exclusive'})
assert(previewValue(hiddenThird)==previewValue(mixedSpec) and #hiddenThird.rows==#mixedSpec.rows,
 'hidden shared effects must not increase the preview price or expose extra rows')
local unknown={known={},eligible={knownCure,knownScaled},previewTier='exclusive'}
assert(previewName(unknown)=='AlchemyUiUnknownPotionName' and previewSpec(unknown).sourceId==nil)
-- Actual success text selects its quality-free key for all-fixed outputs and
-- retains the normal tier label for a mixture with any scalable effect.
local successBody=assert(source:match('(local function onCraftResult.-)\nlocal function onIngredientTasted'))
local messages={}
local success=assert(loadstring(successBody..'\nreturn onCraftResult'))
local successEnv={potionCatalog=catalog,tokenSerial=42,pending=true,selectedIngredients={},cfg=cfg,
 L=L,tierLabel=env.tierLabel,effectName=function(key) return key end,Actor=types.Actor,self=actor,
 learnSlot=function() return false end,element=nil,ui={showMessage=function(text) messages[#messages+1]=text end}}
setmetatable(successEnv,{__index=_G});setfenv(success,successEnv)
local onSuccess=success()
onSuccess({ok=true,token=42,tierKey='standard',effectKeys=cures,discovery={}})
assert(not messages[#messages]:find('TIER_',1,true) and successEnv.pending==false)
onSuccess({ok=true,token=42,tierKey='exclusive',effectKeys={'curePoison','restoreHealth'},discovery={}})
assert(messages[#messages]:find('TIER_exclusive',1,true))
report('PASS brewing: canonical LOAD records and fixed cures; complete mixed selectors and beneficial pricing; automatic drink/coating classification despite forged modes; separate perk/apparatus caps and current-save caches; actual previews and price-safe hidden effects')
