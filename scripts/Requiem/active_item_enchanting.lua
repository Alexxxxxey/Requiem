-- Active apparel forms within the existing enchanting catalogue. Their native
-- enchantment is an inert selector; selected casting owns delivery and payment.
-- This module is pure data at LOAD and never creates a second spell transport.
local balance=require('scripts.Requiem.balance_config')
local foundSources=require('scripts.Requiem.enchanting_found_sources')
local cfg=balance.channelItems.creation
local M={entries={}}
local templates={}
for _,profile in ipairs(balance.channelItems.profiles)do templates[profile.recordId]=profile end
for key,form in pairs(cfg.forms)do
    local template=assert(templates[form.templateId],form.templateId)
    assert(type(form.minimumCapacity)=='number'and form.minimumCapacity>0)
    assert(type(form.minimumSoulPower)=='number'and form.minimumSoulPower>0)
    M.entries[key]={key=key,nameKey=form.nameKey or template.effectNameKey,
        policy=form.transferable~=false and foundSources[key] and 'learnable' or 'nontransferable',aliases={},applyTo={armor=true,clothing=true},
        activeItem=true,minimumCapacity=form.minimumCapacity,minimumSoulPower=form.minimumSoulPower}
end
function M.get(key)return M.entries[key]end
function M.markerEffect(key)
    return cfg.forms[key] and 'requiem_'..key
end
function M.markerDefinition(key)
    local form=cfg.forms[key]
    if not form then return nil end
    local template=templates[form.templateId]
    return{id=M.markerEffect(key),nativeEffectId=form.nativeEffectId or template.nativeEffectId,
        effectNameKey=form.nameKey or template.effectNameKey,descriptionKey=form.descriptionKey or template.descriptionKey,
        school=template.school or 'alteration',target=template.markerRange=='target',health=form.health}
end
function M.payloadMatches(profile,enchantment)
    local core=require('openmw.core')
    local effects=enchantment and require('scripts.Requiem.equipment_display_effects').strip(enchantment.effects)
    local effect=effects and effects[1]
    return enchantment and enchantment.type==core.magic.ENCHANTMENT_TYPE.CastOnUse
        and enchantment.cost==profile.chargeCost and enchantment.charge==profile.maxCharge
        and effects and #effects==1 and effect and effect.id==profile.markerEffectId
        and effect.range==(profile.markerRange=='target'and core.magic.RANGE.Target or core.magic.RANGE.Self)
        and (tonumber(effect.area)or 0)==0 and effect.duration==0
        and effect.magnitudeMin==0 and effect.magnitudeMax==0 or false
end
function M.learnableSource(item,record)
    if tostring(record and record.mwscript or '')~='' then return nil,'script-sensitive' end
    local profile=require('scripts.Requiem.channel_item_profiles').forItem(item)
    if not profile then return nil,'unsupported-effect' end
    local core=require('openmw.core')
    if not M.payloadMatches(profile,core.magic.enchantments.records[record.enchant])then return nil,'unsupported-effect'end
    local key=profile.craftedEffectKey or profile.teaches
    if profile.disenchantable~=true or not M.entries[key] then return nil,profile.reason or 'item-blocked' end
    if M.entries[key].policy~='learnable' then return nil,'nontransferable-effect' end
    return key,'ok'
end
function M.profile(entry)
    local form=entry and cfg.forms[entry.effectKey]
    if not form or (entry.sourceKind~='armor'and entry.sourceKind~='clothing')
        or type(entry.sourceType)~='number' or type(entry.baseId)~='string' or entry.baseId==''
        or type(entry.recordId)~='string' or entry.recordId:lower():sub(1,10)~='generated:'
        or type(entry.enchantmentId)~='string' or entry.enchantmentId==''
        or type(entry.charge)~='number' or entry.charge~=entry.charge or entry.charge>=math.huge then return nil end
    local template=templates[form.templateId]
    local cost=form.chargeCost or template.chargeCost
    if entry.charge<cost then return nil end
    local out={}
    for key,value in pairs(template)do out[key]=value end
    out.recordId,out.enchantmentId=entry.recordId,entry.enchantmentId
    out.baseId,out.sourceKind,out.sourceType=entry.baseId,entry.sourceKind,entry.sourceType
    out.sourceClothingType=nil
    out.maxCharge,out.chargeCost=entry.charge,cost
    out.effectiveSkill=cfg.effectiveSkill
    out.craftedEffectKey,out.teaches=entry.effectKey,entry.effectKey
    out.disenchantable,out.reason=true,'ok'
    out.effectNameKey=form.nameKey or template.effectNameKey
    out.descriptionKey=form.descriptionKey or template.descriptionKey
    out.markerEffectId=M.markerEffect(entry.effectKey)
    if form.health~=nil then
        out.health,out.cureEffectIds=form.health,form.cureEffectIds
    end
    if form.nativeEffectId then out.nativeEffectId=form.nativeEffectId end
    return out
end
-- Called only after common recipient/soul/catalogue compatibility checks. The
-- same plan reaches GLOBAL again; client fields never define a runtime profile.
function M.plan(context,item)
    local key=context.keys[1]
    local form,def=cfg.forms[key],M.entries[key]
    if not def or def.policy~='learnable' then return nil,'incompatible-effect' end
    local core=require('openmw.core')
    local marker=M.markerEffect(key)
    local effectRecord=core.magic.effects.records[marker]
    if not effectRecord then return nil,'missing-effect-record' end
    local template=templates[form.templateId]
    local cost=form.chargeCost or template.chargeCost
    local charge=math.floor(context.soul.power*cfg.chargeFromSoulMultiplier+0.5)
    if charge<cost then return nil,'active-item-soul-too-weak' end
    local budget=form.minimumCapacity
    local power=budget/balance.enchantingMvp.creation.budgetPerPowerPoint
    local effect={effectKey=key,effectDef=def,effectRecord=effectRecord,effectId=marker,
        range=template.markerRange=='target' and core.magic.RANGE.Target or core.magic.RANGE.Self,
        magnitude=0,duration=0,powerValue=power}
    return{item=item,record=context.record,kind=context.kind,itemRecordId=tostring(item.recordId),
        soul=context.soul,effectKeys=context.keys,effects={effect},effectCount=1,dualEffect=false,dualMultiplier=1,
        capacity=context.capacity,soulPower=context.soul.power,budget=budget,normalPowerValue=power,
        trigger='use',charge=charge,cost=cost,activeItem=true,
        effectKey=key,effectDef=def,effectRecord=effectRecord,effectId=marker,
        magnitude=0,duration=0,powerValue=power},'ok'
end
return M
