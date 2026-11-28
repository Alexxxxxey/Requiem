-- Short native WORLD captions for existing owned activation selectors. Their
-- identities, payload rows, payment and full menu descriptions stay unchanged.
local balance=require('scripts.Requiem.balance_config')
local M={}
local staff=balance.staffTest
local items=balance.channelItems

local function number(value)
    if value==math.floor(value)then return tostring(math.floor(value))end
    return tostring(value)
end

local function profileFor(value)
    if value.kind or value.castType then return value end
    -- LOAD-created active apparel forms share their declared template's power,
    -- while the current created record/charge remains with its existing owner.
    for key,form in pairs(items.creation.forms)do
        if value.id=='requiem_'..key then
            for _,template in ipairs(items.profiles)do
                if template.recordId==form.templateId then
                    local out={}
                    for field,data in pairs(template)do out[field]=data end
                    out.craftedEffectKey=key
                    out.effectNameKey=form.nameKey or template.effectNameKey
                    if form.health~=nil then out.health,out.cureEffectIds=form.health,form.cureEffectIds end
                    return out
                end
            end
        end
    end
    return value
end

local descriptors={
    ItemSummaryActiveChrysamereHealing=function()
        return{value=number(staff.chrysamere.healingPerSecond)}
    end,
    ItemSummaryActiveChrysamereFireResistance=function()
        return{value=number(staff.chrysamere.passiveFireResistance)}
    end,
    ItemSummaryActiveShadowSpeed=function()
        return{value=number(staff.shadowBow.maintainedBuff.movementSpeedPercent)}
    end,
    ItemSummaryActiveHasedokiPhysicalProtection=function()
        return{value=number(staff.hasedoki.ward.physicalDamageReductionPercent)}
    end,
    ItemSummaryActiveBoundArmorMagicResistance=function()
        return{value=number(items.boundArmor.bonuses.magic.magicResistance)}
    end,
    ItemSummaryActiveBoundArmorAbsorption=function()
        return{value=number(items.boundArmor.bonuses.absorption.spellAbsorption)}
    end,
    ItemSummaryActiveBoundArmorShockResistance=function()
        return{value=number(items.boundArmor.bonuses.shock.shockResistance)}
    end,
    ItemSummaryActiveAshamanuCommonCure=function()return{}end,
    ItemSummaryActiveAshamanuBlightCure=function()return{}end,
}

function M.descriptionKeys()
    local keys={}
    for key in pairs(descriptors)do keys[#keys+1]=key end
    table.sort(keys)
    return keys
end

function M.description(key,L)
    local params=descriptors[key]
    if params then return L(key,params())end
end

function M.keys(value)
    local profile=profileFor(value)
    local keys={}
    if profile.ward and profile.healingPerSecond then
        keys[#keys+1]='ItemSummaryActiveChrysamereHealing'
    end
    if profile.passiveFireResistance then
        keys[#keys+1]='ItemSummaryActiveChrysamereFireResistance'
    end
    if profile.maintainedBuff and profile.maintainedBuff.movementSpeedPercent then
        keys[#keys+1]='ItemSummaryActiveShadowSpeed'
    end
    if profile.ward and profile.ward.physicalDamageReductionPercent>0 then
        keys[#keys+1]='ItemSummaryActiveHasedokiPhysicalProtection'
    end
    local bonus=profile.boundArmorBonus
    if bonus=='magic'then keys[#keys+1]='ItemSummaryActiveBoundArmorMagicResistance'
    elseif bonus=='absorption'then keys[#keys+1]='ItemSummaryActiveBoundArmorAbsorption'
    elseif bonus=='shock'then keys[#keys+1]='ItemSummaryActiveBoundArmorShockResistance'end
    local cures=profile.cureEffectIds
    if not cures and profile.spellId==items.ashamanu.spellId then cures=items.ashamanu.cureEffectIds end
    -- A single cure is already the primary caption of a created cure form.
    if (profile.health or profile.spellId==items.ashamanu.spellId and items.ashamanu.health or 0)>0 then
        for _,effect in ipairs(cures or{})do
            if effect=='curecommondisease'then keys[#keys+1]='ItemSummaryActiveAshamanuCommonCure'
            elseif effect=='cureblightdisease'then keys[#keys+1]='ItemSummaryActiveAshamanuBlightCure'end
        end
    end
    return keys
end

function M.name(value,L)
    local profile=profileFor(value)
    local effect=L(profile.effectNameKey)
    if profile.ward then
        return L(profile.ward.reflectsProjectiles and 'ItemSummaryActiveMirror' or 'ItemSummaryActiveWard',
            {value=number(profile.ward.maxPower)})
    end
    if profile.maintainedBuff then return L('ItemSummaryActiveInvisibility')end
    if profile.boundArmorBonus then
        return L('ItemSummaryActiveBoundArmor',{duration=number(items.boundArmor.baseDuration)})
    end
    if profile.boundMarkerSpellId or profile.durationSeconds then
        return L('ItemSummaryActiveTimedUse',{effect=effect,duration=number(profile.durationSeconds)})
    end
    if profile.castType then
        if profile.knockMaxTier then
            return L(profile.knockMaxTier==1 and 'ItemSummaryActiveOpenNovice' or 'ItemSummaryActiveOpenApprentice')
        end
        local health=profile.health
        if health==nil and profile.spellId==items.ashamanu.spellId then health=items.ashamanu.health end
        if health and health>0 then return L('ItemSummaryActiveHeal',{value=number(health)})end
        return L(profile.castType=='channel'and 'ItemSummaryActiveChannel'or 'ItemSummaryActiveUse',{effect=effect})
    end
    if profile.animalsOnly then return L('ItemSummaryActiveAnimals',{effect=effect})end
    local multiplier=profile.damageMultiplier or profile.powerMultiplier or profile.durationMultiplier
    if multiplier then
        local label=profile.durationMultiplier and 'ItemSummaryActiveDurationMultiplier'
            or profile.damageMultiplier and 'ItemSummaryActiveDamageMultiplier' or 'ItemSummaryActivePowerMultiplier'
        return L(label,{effect=effect,value=number(multiplier)})
    end
    if profile.spellId==staff.soultrap.spellId then
        return L('ItemSummaryActiveTimedUse',{effect=effect,duration=number(staff.soultrap.durationSeconds)})
    end
    return L(profile.kind=='channel'and 'ItemSummaryActiveChannel'or 'ItemSummaryActiveUse',{effect=effect})
end

return M
