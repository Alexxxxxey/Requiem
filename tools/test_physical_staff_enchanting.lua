-- Actual PLAYER menu -> shared rules -> GLOBAL transactions/current saves.
-- Native inventory/effect APIs are modeled; OpenMW gameplay remains UNTESTED.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local setup=assert(read('tools/test_staff_enchanting_ui.lua'):match('^(.-)\nfor _,case in ipairs'))
local run=assert(loadstring(setup..'\n'..[=[
local rules=f.rules
local staffs=require('scripts.Requiem.staff_enchanting')
local bows=require('scripts.Requiem.bow_enchantments')
local display=require('scripts.Requiem.equipment_display_effects')
local balance=require('scripts.Requiem.balance_config')
local p=assert(balance.enchantingMvp.reviewedUniqueMelee.byKey.silverFatigueStaff)
assert(p.recordId=='silver staff of paralysis' and p.sourceWeaponType==5
 and p.disenchantable and p.teaches=='damage_stamina' and p.charge==1000 and p.cost==10)
f.effects.damagefatigue={id='damagefatigue',hasMagnitude=true,hasDuration=true}
f.enchants[p.enchantmentId]={id=p.enchantmentId,type=core.magic.ENCHANTMENT_TYPE.CastOnUse,
 isAutocalc=false,charge=1000,cost=10,effects={}}
f.enchants[p.enchantmentId..'_payload']={id=p.enchantmentId..'_payload',
 type=core.magic.ENCHANTMENT_TYPE.CastOnUse,isAutocalc=false,charge=1000,cost=10,
 effects={{id='damagefatigue',range=core.magic.RANGE.Touch,area=0,duration=1,magnitudeMin=30,magnitudeMax=30}}}
-- Current held records expose inert contact summaries; the private payload
-- alone contains the real fatigue damage and remains the authenticated source.
f.enchants[p.enchantmentId].effects=display.contactEffects(f.enchants[p.enchantmentId..'_payload'].effects)
f.records[p.recordId]={id=p.recordId,name='Silver Staff of Paralysis',kind='weapon',
 type=5,enchant=p.enchantmentId,enchantCapacity=80,weight=10,value=500}
local function physical(item)
 local rec,kind=rules.recordAndKind(item)
 assert(kind=='weapon' and staffs.isStaff(rec) and not staffs.isStaff(rec,item))
 assert(bows.meleeSource(item) and not f.profiles.forItem(item))
 local plan=rules.disenchantPlan(item)
 assert(plan.allowed and #plan.teaches==1 and plan.teaches[1]=='damage_stamina')
 local known=rules.disenchantPlan(item,{damage_stamina=true})
 assert(not known.allowed and known.reason=='already-known')
 return rec
end
local original=f.object(p.recordId);physical(original)
local tempered,poisoned='Generated:physical-staff-temper','Generated:physical-staff-poison'
f.storageSections.RequiemSmithingUpgradeCache.variants={
 [tempered:lower()]={originalRecordId=p.recordId,multiplier=1.25}}
f.storageSections.RequiemWeaponPoisonCache.origins={[poisoned:lower()]=tempered}
for _,id in ipairs({tempered,poisoned})do
 f.records[id]=f.copy(f.records[p.recordId]);f.records[id].id=id
 physical(f.object(id))
end
-- An unrelated same-ENCH copy is not an authenticated physical source, and
-- missing/corrupt private payloads cannot become learning shortcuts.
f.records.foreign_staff=f.copy(f.records[p.recordId]);f.records.foreign_staff.id='foreign_staff'
local foreign=f.object('foreign_staff');assert(select(2,rules.recordAndKind(foreign))=='staff')
assert(not rules.disenchantPlan(foreign).allowed)
local payload=f.enchants[p.enchantmentId..'_payload'];f.enchants[p.enchantmentId..'_payload']=nil
assert(not rules.disenchantPlan(original).allowed and not bows.meleeSource(original))
f.enchants[p.enchantmentId..'_payload']=payload
local held=f.enchants[p.enchantmentId]
local summary=held.effects[1]
assert(display.matchesContact(held.effects,payload.effects)and display.isDisplayEffect(summary)
 and #display.strip(held.effects)==0 and not bows.allowed(summary))
held.effects={payload.effects[1]}
assert(not bows.meleeSource(original)and not rules.disenchantPlan(original).allowed,
 'a held real contact effect bypassed summary/private-payload authentication')
held.effects={summary}
-- All eight approved blank bases retain dedicated staff capacities/forms;
-- learning a physical archetype does not authorize it on a casting blank.
for id,base in pairs(staffs.bases)do
 local blank=f.object(id);local rec,kind=rules.recordAndKind(blank)
 assert(kind=='staff' and staffs.isStaff(rec,blank) and rules.capacity(blank)==base.capacity)
 local plan,reason=rules.creationPlan(blank,f.gem(100),{'damage_stamina'},{maxSoulPower=600})
 assert(not plan and reason=='incompatible-effect')
end
local war=f.object('steel staff of war')
assert(select(2,rules.recordAndKind(war))=='staff' and f.profiles.forItem(war))
assert(rules.disenchantPlan(war).teaches[1]=='staff_requiem_fireball')

clearInventory();clearState()
-- Actual learning selection and destruction: the physical staff teaches the
-- ordinary weapon archetype, not a staff spell or a school spell.
local source=f.object(p.recordId)
assert(client.interface.openDisenchant());choose(source)
click('EnchantingLearnButton');click('EnchantingConfirmDestroy');flush()
assert(source.count==0 and client.interface.isKnown('damage_stamina'))
assert(not client.interface.isKnown('staff_requiem_fireball'))
local cs,gs=f.copy(client.engineHandlers.onSave()),f.copy(f.global.engineHandlers.onSave())
client.engineHandlers.onLoad(cs);f.global.engineHandlers.onLoad(gs)
client.engineHandlers.onUpdate();flush();assert(client.interface.isKnown('damage_stamina'))

f.records['iron dagger']={id='iron dagger',name='Iron Dagger',kind='weapon',type=0,
 enchantCapacity=100,value=10,weight=2}
local base,soul=f.object('iron dagger'),f.gem(100)
local planned=assert(rules.creationPlan(base,soul,{'damage_stamina'},{maxSoulPower=600}))
local expected=assert(rules.weaponMagnitude('damage_stamina',planned.normalPowerValue))
assert(planned.magnitude==expected)
assert(client.interface.openEnchant());choose(base);tab('soul');choose(soul);tab('effect')
local row=assert(find(function(n)return n.tooltipKey=='enchant-effect|damage_stamina' end))
row.onClick()
assert(not find(function(n)return n.title=='EnchantingStaffSingleEffect' end),
 'ordinary weapon creation inherited casting-staff single-form restrictions')
click('EnchantingCreateButton');flush()
assert(base.count==0 and soul.count==0)
local created
for _,item in ipairs(f.objects)do
 if item.count>0 and item.recordId~=p.recordId then
  local _,_,owner=bows.meleeSource(item)
  if owner and owner.sourceKind=='created'then created=item end
 end
end
assert(created and select(2,rules.recordAndKind(created))=='weapon' and not f.profiles.forItem(created))
local generated=f.records[created.recordId]
assert(generated.type==0)
local entry=assert(f.global.engineHandlers.onSave().crafted[created.recordId])
assert(entry.kind=='weapon' and entry.baseId=='iron dagger' and entry.effectKey==nil)
local effect=f.enchants[entry.payloadEnchantmentId].effects[1]
assert(effect.id=='damagefatigue' and effect.range==core.magic.RANGE.Touch
 and effect.magnitudeMin==expected and effect.magnitudeMax==expected and effect.duration==1)
local createdHeld=f.enchants[generated.enchant]
assert(#createdHeld.effects==1 and display.matchesContact(createdHeld.effects,{effect})
 and display.isDisplayEffect(createdHeld.effects[1])and #display.strip(createdHeld.effects)==0
 and not bows.allowed(createdHeld.effects[1]),'created physical weapon lost inert world summary or isolated real payload')
-- Both the authored physical staff and the newly created weapon recharge with
-- ordinary soul units, without the crafted casting-staff x10 multiplier.
local function recharge(item,power,charge,expected)
 item.data.enchantmentCharge=charge
 local soul=f.gem(power)
 assert(client.interface.openRecharge());choose(item);tab('soul');choose(soul)
 click('EnchantingRechargeButton');flush()
 assert(soul.count==0 and item.data.enchantmentCharge==expected)
end
local physicalStaff=f.object(p.recordId)
recharge(physicalStaff,20,40,60);recharge(created,2,10,12)
assert(rules.rechargeInfo(physicalStaff).kind=='weapon')
cs,gs=f.copy(client.engineHandlers.onSave()),f.copy(f.global.engineHandlers.onSave())
client.engineHandlers.onLoad(cs);f.global.engineHandlers.onLoad(gs)
client.engineHandlers.onUpdate();flush()
assert(client.interface.isKnown('damage_stamina') and physicalStaff.data.enchantmentCharge==60
 and created.data.enchantmentCharge==12 and bows.meleeSource(created))
physical(physicalStaff)
assert(f.global.engineHandlers.onSave().crafted[created.recordId].kind=='weapon')
-- Existing casting-staff learning/creation continues through the same menu.
learn('steel staff of war','staff_requiem_fireball')
local caster=create('silver staff',90,'staff_requiem_fireball')
assert(select(2,rules.recordAndKind(caster))=='staff' and f.profiles.forItem(caster).craftedEffectKey)
recharge(caster,2,10,30)
assert(client.interface.isKnown('damage_stamina') and client.interface.isKnown('staff_requiem_fireball'))
print('PASS physical staff: exact owned source/poison/temper classification; actual UI→GLOBAL ordinary learning/create/recharge/current save; foreign/missing-payload rejection, casting blanks/forms and old staff menu isolated')
]=]))
setfenv(run,setmetatable({read=read},{__index=_G}));run()
