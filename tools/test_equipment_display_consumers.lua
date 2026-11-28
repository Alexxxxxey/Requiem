-- Exercise the actual source analysis and active-source validator with extra
-- world summary rows, rather than testing the filter in isolation alone.
local report=print
local f=dofile('tools/test_staff_enchanting.lua')
local balance=require('scripts.Requiem.balance_config')
local descriptionKey='blockMirror' -- An explicitly Self property for the range-rejection check.
local display=require('scripts.Requiem.equipment_display_effects')
local profile
for _,entry in ipairs(balance.enchantingMvp.shieldPassives.profiles)do
    if entry.disenchantable and entry.teaches then profile=entry;break end
end
assert(profile)
f.records[profile.recordId]={id=profile.recordId,name=profile.recordId,kind='armor',
    type=profile.sourceArmorType,enchant=profile.enchantmentId}
local effects={}
for _,entry in ipairs(profile.effects)do
    effects[#effects+1]={id=entry.id or balance.pureBonuses.effects[entry.key].id,
        range=0,area=0,duration=0,magnitudeMin=entry.magnitude,magnitudeMax=entry.magnitude}
end
local enchant={id=profile.enchantmentId,type=f.core.magic.ENCHANTMENT_TYPE.ConstantEffect,
    effects=effects,cost=0,charge=0,isAutocalc=false}
f.enchants[profile.enchantmentId]=enchant
local item=f.object(profile.recordId)
local before=assert(f.rules.disenchantPlan(item))
assert(before.allowed)
effects[#effects+1]=display.descriptionEffect(descriptionKey)
local after=assert(f.rules.disenchantPlan(item))
assert(after.allowed and after.unsupported==0 and #after.teaches==#before.teaches)
for index,key in ipairs(before.teaches)do assert(after.teaches[index]==key)end
assert(#enchant.effects==#profile.effects+1,'read-only learning removed native summaries')
effects[#effects].magnitudeMin=1
assert(not f.rules.disenchantPlan(item).allowed,'malformed display row bypassed exact payload validation')
local active=require('scripts.Requiem.active_item_enchanting')
local selected=balance.channelItems.profiles[1]
local primary={id=selected.markerEffectId,
    range=selected.markerRange=='target'and f.core.magic.RANGE.Target or f.core.magic.RANGE.Self,
    area=0,duration=0,magnitudeMin=0,magnitudeMax=0}
local activeEnchant={type=f.core.magic.ENCHANTMENT_TYPE.CastOnUse,
    charge=selected.maxCharge,cost=selected.chargeCost,
    effects={primary,display.descriptionEffect(descriptionKey)}}
assert(active.payloadMatches(selected,activeEnchant))
activeEnchant.effects[2].range=f.core.magic.RANGE.Touch
assert(not active.payloadMatches(selected,activeEnchant),'malformed active summary bypassed primary-selector validation')
report('PASS: actual constant learning and active source validation ignore only exact inert world summaries; payloads, grants, counts and malformed-row rejection preserved')
