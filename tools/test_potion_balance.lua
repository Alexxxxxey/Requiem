-- Independent accepted-value oracle exercised through the production LOAD adapter.
local report=print
local balance=require('scripts.Requiem.balance_config')
local catalog=require('scripts.Requiem.potion_catalog')
local effects=require('scripts.Requiem.alchemy_mvp_effects')
local rules=require('scripts.Requiem.potion_balance_rules')
local expected={
 restoreHealth={magnitudes={3,5,8,10,12},durations={20,20,20,20,20},values={20,40,60,80,100}},
 restoreMagicka={magnitudes={3,5,8,10,12},durations={20,20,20,20,20},values={15,30,50,70,85}},
 restoreStamina={magnitudes={3,5,8,10,12},durations={20,20,20,20,20},values={20,30,50,75,85}},
 fortifyHealth={magnitudes={10,20,30,40,50},durations={300,300,300,300,300},values={20,40,70,110,150}},
 fortifyMagicka={magnitudes={10,20,30,40,50},durations={300,300,300,300,300},values={15,35,60,90,130}},
 fortifyStamina={magnitudes={10,20,30,40,50},durations={300,300,300,300,300},values={15,30,50,80,110}},
 healthRegeneration={magnitudes={50,80,100,150,200},durations={300,300,300,300,300},values={20,40,70,110,150}},
 magickaRegeneration={magnitudes={50,60,70,80,100},durations={300,300,300,300,300},values={30,60,90,130,180}},
 staminaRegeneration={magnitudes={50,60,70,80,100},durations={300,300,300,300,300},values={20,40,60,90,130}},
 resistFire={magnitudes={10,20,30,40,50},durations={60,120,180,240,300},values={20,40,70,110,160}},
 resistFrost={magnitudes={10,20,30,40,50},durations={60,120,180,240,300},values={20,40,70,110,160}},
 resistShock={magnitudes={10,20,30,40,50},durations={60,120,180,240,300},values={20,40,70,110,160}},
 resistMagic={magnitudes={5,10,15,20,25},durations={60,120,180,240,300},values={30,60,100,150,220}},
 resistPoison={magnitudes={10,20,30,40,50},durations={60,120,180,240,300},values={20,40,70,110,180}},
 meleeDamage={magnitudes={5,10,15,20,25},durations={60,120,180,240,300},values={15,35,60,100,150}},
 shortBladeDamage={magnitudes={5,10,15,20,25},durations={60,120,180,240,300},values={15,35,60,100,150}},
 marksmanDamage={magnitudes={5,10,15,20,25},durations={60,120,180,240,300},values={15,35,60,100,150}},
 block={magnitudes={5,10,15,20,25},durations={60,120,180,240,300},values={10,25,45,75,110}},
 impactResistance={magnitudes={5,10,15,20,25},durations={60,120,180,240,300},values={15,35,60,100,150}},
 spellCostReduction={magnitudes={5,10,15,20,25},durations={60,120,180,240,300},values={25,60,110,175,250}},
 spellAbsorption={magnitudes={5,10,15,20,25},durations={60,120,180,240,300},values={30,70,125,200,300}},
 movementSpeed={magnitudes={5,10,15,20,25},durations={60,120,180,240,300},values={20,45,80,130,200}},
 lockpickingPrecision={magnitudes={10,20,30,40,50},durations={60,60,60,60,60},values={10,20,35,50,70}},
 pickpocketExpertise={magnitudes={1,2,3,4,5},durations={60,60,60,60,60},values={20,40,60,90,130}},
 invisibility={magnitudes={0,0,0,0,0},durations={10,15,20,30,45},values={40,70,110,170,250}},
 waterBreathing={magnitudes={0,0,0,0,0},durations={30,45,60,90,120},values={10,20,35,50,70}},
 carryWeight={magnitudes={25,50,75,100,150},durations={300,300,300,300,300},values={20,40,70,120,200}},
 cureCommonDisease={magnitudes={0},durations={0},values={50}},
 cureBlightDisease={magnitudes={0},durations={0},values={150}},
 curePoison={magnitudes={0},durations={0},values={150}},
}
local function copy(t)
 if type(t)~='table' then return t end
 local out={} for k,v in pairs(t) do out[k]=copy(v) end return out
end
local records,writes={},0
local protected={id='p_cure_common_unique',name='Unique cure',value=1234,effects={{id='curecommondisease'}}}
records[protected.id]=protected
local store=setmetatable({},{__index=function(_,id) return records[id] end,
 __newindex=function(_,id,draft)
  local row=copy(draft.template or {})
  for k,v in pairs(draft) do if k~='template' then row[k]=copy(v) end end
  row.id=id;records[id]=row;writes=writes+1
 end})
package.loaded['scripts.Requiem.debug_log']={print=function() end,enabled=function() return false end}
package.loaded['openmw.core']={l10n=function() return function(k) return k end end}
package.loaded['openmw.content']={RANGE={Self=0},magicEffects={records={}},potions={records=store}}
local loader=dofile('scripts/Requiem/potion_catalog_content.lua')
loader.engineHandlers.onContentFilesLoaded()
assert(writes==168 and records[protected.id]==protected,'153 canonical bottles plus 15 internal adverse payloads')
local tiers={'bargain','cheap','standard','quality','exclusive'}
local weights={.5,.5,.5,.5,.5}
local positive=0
for key,row in pairs(expected) do
 local def=assert(effects.get(key))
 for i,tier in ipairs(catalog.tiers(key)) do
  local index=catalog.isFixed(key) and 3 or i
  local rec=assert(records[catalog.recordId(key,tier)])
  local payload=assert(rec.effects[1])
  assert(#rec.effects==1 and payload.id==def.magicEffectId,key)
  assert(payload.range==0 and payload.duration==row.durations[i],key..' duration')
  assert((payload.magnitudeMin or 0)==row.magnitudes[i] and (payload.magnitudeMax or 0)==row.magnitudes[i],key..' strength')
  assert(rec.value==row.values[i] and rec.isAutocalc==false,key..' price')
  assert(rec.weight==weights[index],key..' weight')
  local visual=catalog.visual(tier)
  assert(rec.model==visual.model and rec.icon==visual.icon,key..' appearance')
  positive=positive+1
 end
end
assert(positive==138)
local poisonExpected={
 damageHealth={magnitudes={5,10,15,20,30},durations={1,1,1,1,1}},
 lingeringDamageHealth={magnitudes={1,2,3,4,6},durations={5,5,5,5,5}},
 paralysis={magnitudes={0,0,0,0,0},durations={1,2,3,4,5}}
}
local oldValues={5,15,35,80,175}
for key,row in pairs(poisonExpected) do
 local def=effects.get(key)
 for i,tier in ipairs(tiers) do
  local rec=records[catalog.recordId(key,tier)];local e=rec.effects[1]
  assert(e.id==def.bottleEffectId and e.duration==row.durations[i] and (e.magnitudeMin or 0)==row.magnitudes[i])
  assert(rec.value==oldValues[i] and rec.weight==weights[i],'poison price or uniform weight mismatch')
  local drink=assert(records[catalog.drinkPayloadRecordId(key,tier)])
  local active=assert(drink.effects[1])
  assert(active.id==def.magicEffectId and active.duration==row.durations[i]
   and (active.magnitudeMin or 0)==row.magnitudes[i] and (active.magnitudeMax or 0)==row.magnitudes[i],
   'internal adverse payload must exactly match the authored poison strength and duration')
  if key=='paralysis' then
   local witness=assert(drink.effects[2])
   assert(#drink.effects==2 and witness.id=='poison' and witness.magnitudeMin==0 and witness.magnitudeMax==0
    and witness.duration==active.duration and witness.range==active.range,
    'internal paralysis payload requires its same-source Cure Poison witness')
  else assert(#drink.effects==1) end
 end
end
assert(rules.mixtureValue({'restoreHealth','restoreMagicka'},'standard')==85)
assert(rules.mixtureValue({'restoreMagicka','restoreHealth'},'standard')==85,'order-dependent price')
assert(rules.mixtureValue({'restoreHealth','restoreHealth','restoreMagicka'},'standard')==85,'duplicate surcharge')
assert(rules.mixtureValue({'restoreHealth','magickaRegeneration'},'standard')==120)
assert(rules.mixtureValue({'curePoison','restoreHealth'},'standard')==180)
assert(rules.mixtureValue({'curePoison','cureBlightDisease','cureCommonDisease'},'bargain')==250)
assert(rules.mixtureValue({'restoreMagicka','fortifyMagicka'},'bargain')==25,'round once, half up')
assert(rules.mixtureValue({'damageHealth','paralysis'},'standard')==35,'poison mixture changed')
assert(rules.mixtureValue({'damageHealth','restoreHealth'},'standard')==60,'harmful effects must not increase a potion price')
assert(rules.mixtureValue({'damageHealth','restoreHealth','paralysis','restoreMagicka'},'standard')==85,
 'mixed potion price must use the existing beneficial-effect formula')
assert(rules.mixtureValue({},'standard')==nil and rules.mixtureValue({'unknown'},'standard')==nil)
local poisonRules=require('scripts.Requiem.weapon_poison_rules')
local function mixture(keys,tier)
 local sorted=copy(keys);table.sort(sorted)
 local first=sorted[1]
 for _,key in ipairs(sorted) do if not catalog.isFixed(key) then first=key;break end end
 local record=copy(records[catalog.recordId(first,tier)])
 record.id='test.mixed';record.effects=assert(rules.mixtureEffects(keys,tier,records))
 record.value=rules.mixtureValue(keys,tier)
 return record
end
for index,tier in ipairs(tiers) do
 local allKeys={'restoreHealth','damageHealth','lingeringDamageHealth','paralysis'}
 local mixed=mixture(allKeys,tier)
 assert(#mixed.effects==4 and not poisonRules.bottle(mixed),
  'Good+bad mixtures retain all canonical selectors and are never weapon coating')
 assert(mixed.value==expected.restoreHealth.values[index])
 assert(rules.tierForRecord(mixed,records)==tier,'mixed effects must retain exact canonical tier recognition')
 local damage,lingering,paralysis,restore=0,0,0,0
 for _,effect in ipairs(mixed.effects) do
  if effect.id=='restorehealth' then restore=restore+1
  elseif effect.id==effects.get('paralysis').bottleEffectId then
   paralysis=paralysis+1;assert(effect.duration==poisonExpected.paralysis.durations[index])
  elseif effect.id==effects.get('damageHealth').bottleEffectId then
   damage=damage+1;assert(effect.magnitudeMin==poisonExpected.damageHealth.magnitudes[index])
   assert(effect.duration==1)
  elseif effect.id==effects.get('lingeringDamageHealth').bottleEffectId then
   lingering=lingering+1;assert(effect.magnitudeMin==poisonExpected.lingeringDamageHealth.magnitudes[index])
   assert(effect.duration==5)
  else error('unexpected mixed payload') end
 end
 assert(damage==1 and lingering==1 and paralysis==1 and restore==1)
 local reversed=copy(mixed);reversed.effects={}
 for i=#mixed.effects,1,-1 do reversed.effects[#reversed.effects+1]=copy(mixed.effects[i]) end
 assert(rules.tierForRecord(reversed,records)==tier,'recognition must use an exact multiset, not payload order')
 for _,bad in ipairs({function(r)r.value=r.value+1 end,
  function(r)r.effects[1].magnitudeMin=r.effects[1].magnitudeMin+1 end,
  function(r)r.effects[#r.effects]=nil end,
  function(r)r.effects[#r.effects+1]=copy(r.effects[#r.effects]) end,
  function(r)r.effects[#r.effects].duration=r.effects[#r.effects].duration+1 end,
  function(r)r.effects[1].id='poison' end}) do
  local forged=copy(mixed);bad(forged)
  assert(rules.tierForRecord(forged,records)==nil,'price, damage, missing/extra/changed effects and active native poison must reject recognition')
 end
 local pure=mixture({'damageHealth','lingeringDamageHealth','paralysis'},tier)
 assert(#pure.effects==3 and poisonRules.bottle(pure) and pure.value==oldValues[index])
 assert(rules.tierForRecord(pure,records)==nil,'weapon-poison selectors are not drinkable priority sources')
 local noParalysis=mixture({'damageHealth','lingeringDamageHealth','restoreHealth'},tier)
 assert(#noParalysis.effects==3 and rules.tierForRecord(noParalysis,records)==tier)
 local fixed=mixture({'cureCommonDisease','damageHealth'},tier)
 assert(rules.tierForRecord(fixed,records)==tier and fixed.value==50)
 -- Composition reads authored records without turning their inert payloads
 -- into self-poisoning records globally.
 assert(records[catalog.recordId('damageHealth',tier)].effects[1].id==effects.get('damageHealth').bottleEffectId)
end
assert(rules.mixtureEffects({},'standard',records)==nil)
assert(rules.mixtureEffects({'unknown'},'standard',records)==nil)
assert(rules.mixtureEffects({'restoreHealth'},'standard',{})==nil)
local before=writes
balance.alchemyMvp.enabled=false
loader.engineHandlers.onContentFilesLoaded()
assert(writes==before,'disabled LOAD wrote records')
report('PASS potion balance: canonical positive/poison LOAD records unchanged; beneficial-only mixed prices; complete canonical mixed selectors, exact multiset tier recognition, forged/active payload rejection, no mixed weapon coating and feature-off')
