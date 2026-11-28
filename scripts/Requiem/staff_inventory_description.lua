-- Equipment-only factual descriptions. Existing spell owners provide power;
-- this adapter never changes casts, payment, normal spell text or their records.
local balance=require('scripts.Requiem.balance_config')
local M={}
local supported={
    StaffFireballEnchantDescription=true,StaffFiresparksEnchantDescription=true,
    StaffHealingEnchantDescription=true,StaffLuckyBreakDescription=true,
    StaffRosterReleaseDescription=true,StaffRosterChannelDescription=true,
    StaffWeakerSunDescription=true,StaffDawnDescription=true,
    StaffPeacemakerDescription=true,StaffHerderDescription=true,
    StaffTreboniusDescription=true,StaffForefathersDescription=true,
    StaffFleshChannelDescription=true,StaffSoultrapDescription=true,
    ScourgeEnchantDescription=true,
}
local function number(value)
    if type(value)~='number' or value~=value or math.abs(value)==math.huge then return nil end
    return (string.format('%.2f',value):gsub('0+$',''):gsub('%.$',''))
end
local function optional(name)
    local ok,value=pcall(require,name)
    return ok and value or nil
end
local function hasPerk(id)
    local I=require('openmw.interfaces')
    local api=I.RequiemActorPerks or I.RequiemPerks
    return api and type(api.isActive)=='function' and api.isActive(id)==true or false
end
local function fact(L,key,values)
    local formatted={}
    for key,value in pairs(values or {})do formatted[key]=type(value)=='number' and number(value) or value end
    return L('StaffEnchantFact'..key,formatted)
end
local function elemental(id,health,resource)
    local owner=optional('scripts.Requiem.elemental_caster_profile')
    if not owner or type(owner.payload)~='function' then return nil end
    return owner.payload(id,health or 0,resource or 0)
end
local damageKeys={fire='FireDamage',frost='FrostDamage',shock='ShockDamage'}
local rateKeys={fire='FireRate',frost='FrostRate',shock='ShockRate'}
local function appendArea(lines,L,def)
    if (def.radiusFeet or 0)>0 then lines[#lines+1]=fact(L,'Radius',{value=def.radiusFeet})end
    if (def.maxTargets or 0)>1 then lines[#lines+1]=fact(L,'Targets',{value=def.maxTargets})end
end
local function elementalDescription(profile,id,L)
    local stream=balance.destructionStreams.spells[id]
    local def=stream or balance.destructionProjectiles.spells[id] or balance.destructionAdept.spells[id]
    if not def or not damageKeys[def.element]then return nil end
    local rate=stream~=nil or def.delivery=='moving-zone' or def.dotDuration~=nil
    local health=stream and (stream.dps or balance.destructionStreams.dps)
        or def.healthDps or def.dotHealthDps or def.healthElemental or 0
    local resource=stream and (stream.resourceDps or (stream.resourceEffect and balance.destructionStreams.resourceDps) or 0)
        or def.fatigueDps or def.dotMagickaDps or def.fatigueDamage or def.magickaDamage or 0
    -- Staff stream/zone/DoT dispatch keeps the spell's rate; only direct
    -- projectiles apply the item's damage multiplier.
    local scale=rate and 1 or profile.damageMultiplier or 1
    local actualHealth,actualResource,caster=elemental(id,health*scale,resource*scale)
    if actualHealth==nil then return nil end
    local lines={fact(L,rate and rateKeys[def.element]or damageKeys[def.element],{value=actualHealth})}
    if actualResource>0 then
        local fatigue=def.resourceEffect=='damagefatigue' or def.fatigueDamage~=nil or def.fatigueDps~=nil
        lines[#lines+1]=fact(L,fatigue and (rate and 'FatigueRate'or'FatigueDamage')
            or(rate and'MagickaRate'or'MagickaDamage'),{value=actualResource})
    end
    if (def.healthPhysical or 0)>0 then
        lines[#lines+1]=fact(L,'PhysicalDamage',{value=def.healthPhysical*scale})
    end
    if def.dotDuration then lines[#lines+1]=fact(L,'Duration',{value=def.dotDuration})end
    if def.element=='fire' and balance.destructionStreams.burningEnabled then
        local meta=require('scripts.Requiem.spell_catalog').get(id)
        local rules=require('scripts.Requiem.destruction_perk_rules')
        if meta and rules.controlUnlocked(caster,meta.rank)then
            local burn=elemental(id,def.burnDps or balance.destructionStreams.burnDps,0)
            lines[#lines+1]=fact(L,'Burn',{value=burn,
                duration=def.burnDuration or balance.destructionStreams.burnDuration})
        end
    end
    appendArea(lines,L,def)
    if def.piercing then lines[#lines+1]=fact(L,'Piercing')end
    return table.concat(lines,' ')
end
local function restorationDescription(profile,id,L)
    local perks=optional('scripts.Requiem.restoration_perks')
    local caster=optional('openmw.self')
    if not perks or not caster then return nil end
    local sun=balance.restorationSun.spells[id]
    if sun then
        local lines={fact(L,'SunDamage',{value=sun.healthSun*perks.sunMultiplier(caster,hasPerk)
            *(profile.damageMultiplier or 1)})}
        appendArea(lines,L,sun)
        return table.concat(lines,' ')
    end
    local healing=balance.restorationHealing
    for _,def in pairs(healing)do
        if type(def)=='table' and def.spellId==id then
            local power=perks.snapshot(caster,hasPerk,id)
            local value=(def.restoreHealth or def.healthPerSecond or 0)*power.healingMultiplier
            if value<=0 then return nil end
            local rate=def.healthPerSecond~=nil
            local lines={fact(L,rate and 'HealingRate'or'Healing',{value=value})}
            if power.respiteEnabled then
                lines[#lines+1]=fact(L,rate and 'RestoreFatigueRate'or'RestoreFatigue',{
                    value=value*balance.restorationPerks.respite.staminaToHealingRatio})
            end
            if def.durationSeconds then lines[#lines+1]=fact(L,'Duration',{value=def.durationSeconds})end
            return table.concat(lines,' ')
        end
    end
end
local function illusionDescription(profile,id,L)
    local rules=optional('scripts.Requiem.illusion_control_rules')
    local caster=optional('openmw.self')
    local def=rules and rules.definition(id)
    if not def or not caster then return nil end
    local keys={calm='Calm',fear='Fear',sleep='Sleep',frenzy='Frenzy'}
    if not keys[def.kind]then return nil end
    local preview=rules.preview(caster,id,false,hasPerk)
    if not preview then return nil end
    local lines={fact(L,keys[def.kind],{power=preview.power*(profile.powerMultiplier or 1),duration=preview.durationSeconds})}
    if profile.animalsOnly then lines[#lines+1]=fact(L,'AnimalsOnly')end
    if def.onlyOutOfCombat then lines[#lines+1]=fact(L,'OutOfCombat')end
    if def.nativeKnockout then lines[#lines+1]=fact(L,'WakeOnHit')
    elseif def.breakOnDamage then lines[#lines+1]=fact(L,'BreakOnDamage')end
    appendArea(lines,L,def)
    return table.concat(lines,' ')
end
local function summonDescription(profile,id,L)
    local catalog=require('scripts.Requiem.spell_catalog')
    local meta=catalog.get(id)
    if not meta or not catalog.hasTag(meta,'summon')then return nil end
    local I=require('openmw.interfaces')
    local api=I.RequiemConjuration
    if not api or type(api.getDurationPreview)~='function'then return nil end
    local ok,preview=pcall(api.getDurationPreview,id)
    if not ok or type(preview)~='table'or not number(preview.normalDuration)
        or preview.normalDuration<0 then return nil end
    local duration=preview.normalDuration*(profile.durationMultiplier or 1)
    return fact(L,'Summon',{effect=L(meta.nameKey),duration=duration}),
        {summonDuration=true,duration=duration}
end
local function simpleDescription(profile,id,L)
    if id==balance.staffTest.soultrap.spellId then
        return fact(L,'Soultrap',{duration=balance.staffTest.soultrap.durationSeconds})
    end
    if id=='requiem_alt_burden'then
        local def=balance.mobilityMagic.burden
        local duration=require('scripts.Requiem.alteration_perks').duration(id,def.duration,hasPerk)
        return fact(L,'Burden',{value=def.normal,duration=duration,jump=(1-def.jumpNormal)*100})
    end
    local def=balance.magic.alteration.spells[id]
    if id=='requiem_alt_light'and def then
        local duration=require('scripts.Requiem.alteration_perks').duration(id,def.duration,hasPerk)
        return fact(L,'Light',{value=def.magnitude,duration=duration})
    end
end

-- nil leaves a unique item's existing authored paragraph authoritative. Never
-- replace a hybrid/ward/binding description with only its ordinary base spell.
function M.description(profile,L)
    if type(profile)~='table' or not supported[profile.descriptionKey]then return nil end
    if profile.descriptionKey=='ScourgeEnchantDescription'then
        local _,metadata=summonDescription(profile,profile.spellId,L)
        if not metadata then return nil end
        local params=require('scripts.Requiem.staff_profiles').descriptionParams(profile)
        params.duration=number(metadata.duration)
        return L(profile.descriptionKey,params),metadata
    end
    if profile.hybridActivation then return nil end
    local function describe(id)
        local text,meta=summonDescription(profile,id,L)
        if text then return text,meta end
        return elementalDescription(profile,id,L)or restorationDescription(profile,id,L)
            or illusionDescription(profile,id,L)or simpleDescription(profile,id,L)
    end
    local text,meta=describe(profile.spellId)
    if not text then return nil end
    for _,id in ipairs(profile.extraSpellIds or{})do
        local extra=describe(id)
        if not extra then return nil end
        text=text..'\n'..extra
    end
    return text,meta
end
return M
