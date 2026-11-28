-- Actual LOAD payload records. Owned contact controls strike timing/payment;
-- real native effect rows remain available to learning and presentation.
local balance=require('scripts.Requiem.balance_config')
local cfg=assert(balance.enchantingMvp.elementalMelee,'elemental melee config missing')
assert(cfg.durationSeconds==1 and #cfg.profiles==111)
local function copy(value)
 if type(value)~='table' then return value end
 local result={};for key,entry in pairs(value)do result[key]=copy(entry)end;return result
end
local function equal(a,b)
 if type(a)~=type(b) then return false end
 if type(a)~='table' then return a==b end
 for key,value in pairs(a)do if not equal(value,b[key])then return false end end
 for key in pairs(b)do if a[key]==nil then return false end end
 return true
end
local function count(map)local n=0;for _ in pairs(map)do n=n+1 end;return n end
local file=assert(io.open('scripts/Requiem/content.lua'))
local source=file:read('*a');file:close()
local body=assert(source:match('(local function registerSupernaturalWeaponEffects.-)\nlocal function registerDaedraControlSpells'))
local effects={firedamage='fire_damage',frostdamage='frost_damage',shockdamage='shock_damage'}
local sourceEnchant={type=1,cost=51,charge=102,effects={{id='firedamage',duration=2,magnitudeMin=1,magnitudeMax=17}}}
local function load(profiles)
 local templates={}
 for _,id in ipairs({'firedamage','frostdamage','shockdamage','restorehealth','dispel',
  'demoralizecreature','demoralizehumanoid'})do
  templates[id]={id=id,original=true,baseCost=7,hasMagnitude=true,hasDuration=true}
 end
 local attackSpeedId=balance.pureBonuses.effects.attackSpeed.id
 templates[attackSpeedId]={id=attackSpeedId,original=true}
 local content={magicEffects={records=templates},enchantments={TYPE={CastOnStrike=1,CastOnUse=2,ConstantEffect=3},
  records={shared_native_fire=copy(sourceEnchant),shared_native_frost=copy(sourceEnchant),
   shared_native_shock=copy(sourceEnchant)}},spells={records={},TYPE={Spell=1}},RANGE={Self=0,Touch=1,Target=2}}
 local enchantCfg=setmetatable({remainingMeleeOnStrike={profiles={}},elementalMelee={profiles=profiles,durationSeconds=1}},{__index=balance.enchantingMvp})
 local testBalance=setmetatable({enchantingMvp=enchantCfg},{__index=balance})
 local chunk=assert(loadstring(body..'\nreturn registerSupernaturalWeaponEffects'))
 setfenv(chunk,setmetatable({content=content,balance=testBalance,LPreferred=function(key)return key end},{__index=_G}))
 return content,chunk()()
end
local baseline,baselineEffects=load({})
local actual,registeredEffects=load(cfg.profiles)
assert(registeredEffects==baselineEffects,'native ENCH must not add a custom MagicEffect owner')
assert(equal(actual.magicEffects.records,baseline.magicEffects.records),'native effect templates/old effects changed')
assert(equal(actual.spells.records,baseline.spells.records),'ordinary contact created a parallel spell payload')
for id,original in pairs(baseline.enchantments.records)do
 assert(equal(actual.enchantments.records[id],original),'shared source/artifact ENCH overwritten: '..id)
end
local seen,byRecord,seenElements={},{},{}
local learnable,protected=0,0
local ordinaryValues={['5/200/2']=true,['10/400/4']=true,['15/600/6']=true,
 ['20/800/8']=true,['25/1000/10']=true}
local protectedValues={['20/600/6']=1,['25/1000/10']=2,['30/1000/10']=1,
 ['35/1000/10']=1,['40/1000/10']=1}
for _,profile in ipairs(cfg.profiles)do
 assert(type(profile.recordId)=='string' and not byRecord[profile.recordId])
 assert(type(profile.enchantmentId)=='string' and not seen[profile.enchantmentId])
 assert(not baseline.enchantments.records[profile.enchantmentId],'private ENCH collides with an existing owner')
 assert(effects[profile.element],'unexpected native element: '..tostring(profile.element))
 local values=table.concat({profile.damage,profile.charge,profile.cost},'/')
 if profile.disenchantable then
  learnable=learnable+1;assert(ordinaryValues[values],'ordinary contact has an unexpected tier: '..values)
 else
  protected=protected+1;assert(protectedValues[values] and protectedValues[values]>0,'protected contact balance changed: '..values)
  protectedValues[values]=protectedValues[values]-1
 end
 byRecord[profile.recordId]=profile;seen[profile.enchantmentId]=true;seenElements[profile.element]=true
 local visible=assert(actual.enchantments.records[profile.enchantmentId],profile.recordId)
 assert(visible.type==2 and not visible.isAutocalc and #visible.effects==0)
 assert(visible.cost==profile.cost and visible.charge==profile.charge)
 local enchant=assert(actual.enchantments.records[profile.enchantmentId..'_payload'],profile.recordId)
 assert(enchant.type==2 and enchant.isAutocalc==false and #enchant.effects==1)
 assert(enchant.charge==profile.charge and enchant.cost==profile.cost and enchant.cost>0 and enchant.charge>=enchant.cost)
 local effect=enchant.effects[1]
 assert(effect.id==profile.element and effect.range==1 and effect.area==0 and effect.duration==1)
 assert(effect.magnitudeMin==profile.damage and effect.magnitudeMax==profile.damage and profile.damage>0)
 assert(not effect.attribute and not effect.skill and not enchant.template)
end
assert(seenElements.firedamage and seenElements.frostdamage and seenElements.shockdamage)
assert(learnable==105 and protected==6)
assert(count(actual.enchantments.records)==count(baseline.enchantments.records)+#cfg.profiles*2)
-- Real native aliases continue to teach the same archetypes. No custom marker
-- aliases or learnable variants are needed; prepared casting stays excluded.
local core={magic={enchantments={records=actual.enchantments.records},
 ENCHANTMENT_TYPE=actual.enchantments.TYPE},l10n=function()return function(key)return key end end}
local records={}
local types={Weapon={TYPE={MarksmanBow=9},objectIsInstance=function(object)return object.weapon==true end,
 record=function(object)return records[object.recordId]end}}
package.loaded['openmw.core']=core;package.loaded['openmw.types']=types
local catalog=require('scripts.Requiem.enchantment_catalog')
local rules=require('scripts.Requiem.bow_enchantments')
local staff=require('scripts.Requiem.staff_profiles')
local learnedBefore=table.concat(catalog.learnableKeys(),'|')
for _,profile in ipairs(cfg.profiles)do
 records[profile.recordId]={id=profile.recordId,type=0,enchant=profile.enchantmentId}
 local object={recordId=profile.recordId,weapon=true,isValid=function()return true end}
 local effect=actual.enchantments.records[profile.enchantmentId..'_payload'].effects[1]
 local nativeEffect=newproxy(true);getmetatable(nativeEffect).__index=effect
 local def,key,status=catalog.resolveEffect(nativeEffect)
 assert(key==effects[profile.element] and status=='catalogue' and def.policy=='learnable')
 assert(not rules.source(object),'ordinary melee entered the bow-ammunition route')
 assert(not staff.forItem(object),'ordinary contact entered prepared weapon casting')
end
assert(table.concat(catalog.learnableKeys(),'|')==learnedBefore,'LOAD added a learned archetype')
print('PASS actual elemental melee LOAD: '..#cfg.profiles..' empty private selectors plus isolated real Touch payloads, fixed1s/magnitude/cost/capacity, three unchanged learnable aliases, no new custom effect/spell or prepared route, shared/artifact ENCH preservation')
