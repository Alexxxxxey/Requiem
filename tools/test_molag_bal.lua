-- Actual LOAD/source/learning/charge-observer consumers. Contact delivery and
-- prelethal ordering belong to the shared transaction model, not this fixture.
local report=print
local f=dofile('tools/test_staff_enchanting.lua')
local balance=require('scripts.Requiem.balance_config')
local profile=assert(balance.enchantingMvp.weaponOnStrike.molagBal)
local core,types=f.core,f.types
local function read(path)local file=assert(io.open(path));local text=file:read('*a');file:close();return text end
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))end
assert(profile.recordId=='mace of molag bal_unique' and profile.charge==1500 and profile.cost==15)
assert(profile.soulTrapDurationSeconds==3 and profile.absorbMagicka==25
 and profile.absorbFatigue==25 and profile.absorbDurationSeconds==1)
assert(not profile.hitSpellId and not profile.effectId,'Molag gained a parallel private payload')
local contentSource=read('scripts/Requiem/content.lua')
local registerBody=assert(contentSource:match(
 '(local function registerSupernaturalWeaponEffects.-)\nlocal function registerDaedraControlSpells'))
local templates={}
for _,id in ipairs({'firedamage','restorehealth','demoralizecreature','demoralizehumanoid',
 'dispel','soultrap','absorbmagicka','absorbfatigue','absorbstrength'})do
 templates[id]={id=id,harmful=true,hasDuration=true,hasMagnitude=true,original=true}
end
local attackSpeedId=balance.pureBonuses.effects.attackSpeed.id
templates[attackSpeedId]={id=attackSpeedId,original=true}
local original={id='molag bal',type=core.magic.ENCHANTMENT_TYPE.CastOnStrike,
 cost=100,charge=2500,effects={{id='absorbstrength',duration=30,magnitudeMin=20,magnitudeMax=20}}}
local content={magicEffects={records=templates},
 enchantments={records={['molag bal']=original},TYPE=core.magic.ENCHANTMENT_TYPE},
 spells={records={},TYPE={Spell=1}},RANGE=core.magic.RANGE}
-- This artifact fixture excludes the independently tested original-payload registrar.
local loadBalance=setmetatable({enchantingMvp=setmetatable({remainingMeleeOnStrike={profiles={}}},
 {__index=balance.enchantingMvp})},{__index=balance})
local register=assert(loadstring(registerBody..'\nreturn registerSupernaturalWeaponEffects'))
setfenv(register,setmetatable({balance=loadBalance,content=content,LPreferred=function(key)return key end},{__index=_G}))
register()()
local visible=assert(content.enchantments.records[profile.enchantmentId])
assert(visible.type==core.magic.ENCHANTMENT_TYPE.CastOnUse and #visible.effects==0
 and visible.isAutocalc==false and visible.cost==15 and visible.charge==1500,
 'Molag selector advertises native NPC-use effects or changed its fixed reserve')
local enchant=assert(content.enchantments.records[profile.enchantmentId..'_payload'])
assert(enchant.type==core.magic.ENCHANTMENT_TYPE.CastOnUse and enchant.isAutocalc==false
 and enchant.cost==15 and enchant.charge==1500 and #enchant.effects==3)
local expected={soultrap={duration=3,magnitude=1},absorbmagicka={duration=1,magnitude=25},
 absorbfatigue={duration=1,magnitude=25}}
local found={}
for _,effect in ipairs(enchant.effects)do
 local wanted=assert(expected[effect.id],'unexpected or inherited effect: '..effect.id)
 assert(not found[effect.id],'duplicate effect');found[effect.id]=true
 assert(effect.range==core.magic.RANGE.Touch and effect.area==0
  and effect.duration==wanted.duration and effect.magnitudeMin==wanted.magnitude
  and effect.magnitudeMax==wanted.magnitude)
end
assert(found.soultrap and found.absorbmagicka and found.absorbfatigue)
assert(enchant.effects[1].id=='soultrap','Soultrap must precede potentially lethal resource effects')
assert(content.enchantments.records['molag bal']==original and original.effects[1].id=='absorbstrength'
 and original.effects[1].duration==30 and original.cost==100 and original.charge==2500,
 'LOAD mutated the shared source enchantment')
for id in pairs(expected)do
 local template=templates[id]
 assert(template.id==id and template.original and template.harmful and template.hasMagnitude
  and template.hasDuration and not template.template,'LOAD mutated native effect templates')
end
for id in pairs(content.spells.records)do
 assert(id=='requiem_turn_undead_creature_proc' or id=='requiem_turn_undead_humanoid_proc',
  'authored a second spell payload: '..id)
end
visible.id=profile.enchantmentId;enchant.id=profile.enchantmentId..'_payload'
f.enchants[profile.enchantmentId]=visible;f.enchants[enchant.id]=enchant
f.records[profile.recordId]={id=profile.recordId,kind='weapon',type=types.Weapon.TYPE.BluntOneHand,
 enchant=profile.enchantmentId}
local mace=f.object(profile.recordId);mace.data.enchantmentCharge=1500
local rules=require('scripts.Requiem.bow_enchantments')
local rec,actual,descriptor=rules.meleeProfile(mace)
assert(rec==f.records[profile.recordId] and actual.id==profile.enchantmentId
 and actual.effects==enchant.effects and descriptor.payloadEnchantmentId==enchant.id and descriptor.generic
 and descriptor.nativeStrike==false and descriptor.enchantmentId==profile.enchantmentId)
assert(actual.cost==visible.cost and actual.charge==visible.charge
 and actual.isAutocalc==false and #visible.effects==0,
 'logical source changed selector payment or restored native AI-use effects')
assert(rules.meleeSource(mace) and rules.ownsPhysicalContact(mace) and not rules.source(mace))
assert(not rules.weaponDefinition(nil) and not rules.weaponDefinition(''))
near(rules.shotCost(actual,.4,descriptor),9);near(enchant.cost,15)
for _,id in ipairs({'foreign_molag',profile.recordId..'_x'})do
 f.records[id]={id=id,kind='weapon',type=3,enchant=profile.enchantmentId}
 assert(not rules.meleeProfile(f.object(id)),'same ENCH admitted another source: '..id)
end
local poison=f.storageSections.RequiemWeaponPoisonCache
local smithing=f.storageSections.RequiemSmithingUpgradeCache
poison.origins={['$molag_poisoned']='$molag_tempered'}
smithing.variants={['$molag_tempered']={originalRecordId=profile.recordId,multiplier=1.2}}
f.records['$molag_poisoned']={id='$molag_poisoned',kind='weapon',type=3,enchant=profile.enchantmentId}
local derivative=f.object('$molag_poisoned')
assert(select(3,rules.meleeSource(derivative))==descriptor,'registered origin lost the shared source')
local savedEnchant=f.records[profile.recordId].enchant
f.records[profile.recordId].enchant=balance.enchantingMvp.weaponOnStrike.goldbrand.enchantmentId
assert(not rules.meleeProfile(mace),'identity admitted a different owned ENCH')
f.records[profile.recordId].enchant=savedEnchant
for _,item in ipairs({mace,derivative})do
 local plan=assert(f.rules.disenchantPlan(item))
 assert(plan.enchant.effects==enchant.effects,'learning analyzed the empty selector instead of the protected payload')
 assert(not plan.allowed and plan.reason=='unique-or-quest-id','artifact effect rows became a learning source')
 f.global.eventHandlers.RequiemEnchantingDisenchant({actor=f.actor,item=item,hasFundamentals=true,
  recordId=item.recordId,enchantId=profile.enchantmentId,teaches={'soul_trap','absorb_magicka'}})
 assert(not f.last('RequiemEnchantingDisenchantResult').ok and item.count==1,
  'GLOBAL trusted client-supplied learning policy')
end
-- Invalid owned selectors must fail source authentication while retaining the
-- artifact's permanent learning protection.
local heldEffects=visible.effects
visible.effects=f.copy(enchant.effects)
assert(not rules.meleeSource(mace),'nonempty native selector gained owned source authority')
local malformed=f.rules.disenchantPlan(mace)
assert(not malformed.allowed and malformed.reason=='unique-or-quest-id' and #malformed.teaches==0,
 'malformed selector bypassed artifact learning protection: '..tostring(malformed.reason))
visible.effects=heldEffects
local payloadId=enchant.id
f.enchants[payloadId]=nil
assert(not rules.meleeSource(mace),'missing real payload fell back to the held selector')
local missing=f.rules.disenchantPlan(mace)
assert(not missing.allowed and missing.reason=='unique-or-quest-id' and #missing.teaches==0,
 'missing logical payload bypassed artifact learning protection: '..tostring(missing.reason))
f.enchants[payloadId]=enchant

-- Execute the actual observer. Shared owned payment must never be refunded a
-- second time; an untouched foreign native strike retains the old observer.
local observer=assert(read('scripts/Requiem/enchanting_player.lua'):match(
 '(local function applyWeaponChargeEfficiency%b().-)\nlocal function onMouseWheel'))
local writes,reads=0,0
local equipped=mace
local status={fundamentals=true,weaponChargeCostReduction=.4}
local observerEnv=setmetatable({self=f.actor,cfg={debugLogging=false},
 enchantingPerkStatus=function()return status end,
 Actor={EQUIPMENT_SLOT=types.Actor.EQUIPMENT_SLOT,getEquipment=function()return equipped end},
 Weapon=types.Weapon,require=require,
 rules={rechargeInfo=function(item)reads=reads+1;return f.rules.rechargeInfo(item)end},
 objKey=function(item)return item.id end,
 Item={itemData=function(item)return setmetatable({},{__newindex=function(_,key,value)
  assert(key=='enchantmentCharge');writes=writes+1;item.data.enchantmentCharge=value
 end})end}},{__index=_G})
local observe=assert(loadstring(observer..'\nreturn applyWeaponChargeEfficiency'))
setfenv(observe,observerEnv);observe=observe()
observe();mace.data.enchantmentCharge=1491;observe();observe()
assert(reads==0 and writes==0 and mace.data.enchantmentCharge==1491,'owned debit received a second refund')
f.enchants.foreign_native={type=core.magic.ENCHANTMENT_TYPE.CastOnStrike,isAutocalc=false,
 charge=1500,cost=15,effects=enchant.effects}
f.records.foreign_native={id='foreign_native',kind='weapon',type=3,enchant='foreign_native'}
local foreign=f.object('foreign_native');foreign.data.enchantmentCharge=1500
equipped=foreign;observe();foreign.data.enchantmentCharge=1485;observe()
near(foreign.data.enchantmentCharge,1491);assert(writes==1)
observe();near(foreign.data.enchantmentCharge,1491);assert(writes==1)
assert(not rules.ownsPhysicalContact(foreign),'unreviewed native strike acquired the synthetic contact owner')
mace.data.condition=37
local saved=f.copy(f.global.engineHandlers.onSave())
f.global.engineHandlers.onLoad(saved)
near(mace.data.enchantmentCharge,1491);near(mace.data.condition,37)
assert(select(3,rules.meleeSource(mace))==descriptor)
report('PASS: Molag actual empty held selector/three real Touch payload rows, original/template preservation, exact/registered-source auth, 15->9 shared quote, protected learning including malformed/missing payload, owned no-refund/foreign native observer, current ItemData unchanged; native gameplay untested')
