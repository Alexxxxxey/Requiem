-- Real LOAD Illusion registration; native data remains immutable.
local cfg=require('scripts.Requiem.balance_config')
local catalog=require('scripts.Requiem.spell_catalog')
local function stringsFor(lang)
    local file=assert(io.open('l10n/Requiem/'..lang..'.yaml'));local text=file:read('*a');file:close()
    local strings={}
    for key,value in text:gmatch('\n([%w_]+): "([^\n]*)"')do
        assert(not strings[key],'duplicate locale key '..key)
        strings[key]=value:gsub('\\n','\n'):gsub('\\"','"')
    end
    return strings
end
local locales={ru=stringsFor('ru'),en=stringsFor('en')}
local locale=locales.ru
local f=assert(io.open('scripts/Requiem/content.lua'));local source=f:read('*a');f:close()
local body=assert(source:match('(local function registerCuratedIllusionSpell%b().-)\nlocal function registerCuratedAlterationSpell'))
local carrier=assert(source:match('(local function registerProjectileCarrier%b().-)\nlocal function registerCuratedRestorationSpell'))
local templates={}
for _,effect in ipairs({'calmhumanoid','calmcreature','demoralizehumanoid','demoralizecreature',
        'frenzyhumanoid','frenzycreature','rallyhumanoid','rallycreature','paralyze','damagehealth','reflect'})do
    templates[effect]={id=effect,harmful=effect=='paralyze' or effect=='damagehealth',speed=1.3}
end
local nativeRecords={}
for id,template in pairs(templates)do nativeRecords[id]=template end
local content={magicEffects={records=nativeRecords},
    spells={records={},TYPE={Spell='spell'}},RANGE={Self=0,Touch=1,Target=2}}
local loader=assert(loadstring(carrier..'\n'..body..'\nreturn registerCuratedIllusionSpell'))
setfenv(loader,setmetatable({balance=cfg,content=content,LPreferred=function(key)return key end},{__index=_G}))
local register=loader()
getfenv(register).LPreferred=function(key)return assert(locale[key],'missing control locale '..key)end
local expectedEffects={
    requiem_illusion_calm_touch={'calmhumanoid','calmcreature'},
    requiem_illusion_calm_target={'calmhumanoid','calmcreature'},
    requiem_illusion_calm_mass={'calmhumanoid','calmcreature'},
    requiem_illusion_fear_touch={'demoralizehumanoid','demoralizecreature'},
    requiem_illusion_fear_target={'demoralizehumanoid','demoralizecreature'},
    requiem_illusion_fear_mass={'demoralizehumanoid','demoralizecreature'},
    requiem_illusion_frenzy_target={'frenzyhumanoid','frenzycreature'},
    requiem_illusion_frenzy_mass={'frenzyhumanoid','frenzycreature'},
    requiem_illusion_sleep_touch={'paralyze','paralyze'},
    requiem_illusion_sleep_target={'paralyze','paralyze'},
    requiem_illusion_sleep_mass={'paralyze','paralyze'},
    requiem_illusion_nightmare={'damagehealth','damagehealth'},
    requiem_illusion_courage_touch={'rallyhumanoid','rallycreature'},
}
local ids={'requiem_illusion_calm_touch','requiem_illusion_calm_target','requiem_illusion_fear_touch',
    'requiem_illusion_fear_target','requiem_illusion_frenzy_target','requiem_illusion_courage_touch',
    'requiem_illusion_sleep_touch','requiem_illusion_sleep_target','requiem_illusion_calm_mass','requiem_illusion_fear_mass','requiem_illusion_frenzy_mass',
    'requiem_illusion_sleep_mass','requiem_illusion_nightmare'}
local ownedIds={}
for _,id in ipairs(ids)do
    local def=assert(cfg.illusion.controls[id])
    local ranged=def.delivery=='projectile'
    assert(def.humanoidEffectId==expectedEffects[id][1] and def.creatureEffectId==expectedEffects[id][2])
    local entry=assert(catalog.get(id))
    assert(entry.school=='illusion' and entry.rank==((id=='requiem_illusion_sleep_mass' or id=='requiem_illusion_nightmare') and 'expert'
            or (id=='requiem_illusion_sleep_target' or id=='requiem_illusion_calm_mass' or id=='requiem_illusion_fear_mass' or id=='requiem_illusion_frenzy_mass') and 'adept'
            or (ranged or def.kind=='sleep') and 'apprentice' or 'novice')
        and entry.lifetime=='timed')
    assert(entry.tags.illusionControl and entry.tags.illusionFamily==def.family and entry.tags.target==(def.impactArea and 'area' or ranged and 'target' or 'touch'))
    assert(register(entry))
    local record=content.spells.records[id]
    assert(record.name==locale[def.nameKey] and record.cost==def.baseCost and not record.isAutocalc)
    assert(record.alwaysSucceedFlag and not record.starterSpellFlag)
    assert(#record.effects==1 and record.effects[1].id==def.markerEffectId)
    assert(record.effects[1].range==(ranged and content.RANGE.Target or content.RANGE.Touch) and record.effects[1].duration==def.durationSeconds)
    local marker=content.magicEffects.records[def.markerEffectId]
    assert(marker.template==templates[def.humanoidEffectId])
    assert(marker.school=='illusion' and not marker.harmful and not marker.allowsSpellmaking)
    assert(marker.hasDuration and marker.unreflectable and marker.hasMagnitude==(def.kind~='courage'))
    assert(marker.name==locale[def.nameKey] and marker.description==locale[def.descriptionKey])
    assert(marker.baseCost==0 and not marker.allowsEnchanting and not marker.hasAttribute and not marker.hasSkill)
    assert(marker.onTarget==ranged and marker.onSelf==not ranged and marker.onTouch==not ranged)
    assert(record.effects[1].magnitudeMin==1 and record.effects[1].magnitudeMax==1 and record.effects[1].area==0)
    assert(not ownedIds[def.markerEffectId],'controls shared a selector ID');ownedIds[def.markerEffectId]=true
    for payload,effect in pairs({[def.humanoidPayloadId]=def.humanoidEffectId,
            [def.creaturePayloadId]=def.creatureEffectId}) do
        local private=assert(content.spells.records[payload]);assert(private.cost==0 and not private.starterSpellFlag)
        assert(private.alwaysSucceedFlag and not private.isAutocalc and private.name==locale[def.nameKey])
        assert(#private.effects==1 and private.effects[1].id==((def.nativeKnockout or def.inertPayload) and def.markerEffectId or effect))
        assert(private.effects[1].area==0 and private.effects[1].range==content.RANGE.Self
            and private.effects[1].duration==(def.maxDurationSeconds or def.durationSeconds))
        assert(private.effects[1].magnitudeMin==def.nativeMagnitude and
            private.effects[1].magnitudeMax==def.nativeMagnitude)
        assert(not catalog.get(payload),'private payload must not become a learned starter spell')
        assert(not ownedIds[payload],'controls shared a private payload ID');ownedIds[payload]=true
    end
    if ranged then
        local carrierSpell=assert(content.spells.records[id..'_projectile'])
        local visual=assert(content.magicEffects.records[id..'_projectile_visual'])
        assert(visual.template==templates[def.vfxEffectId] and not visual.harmful and visual.unreflectable)
        assert(visual.speed==1.3*1.5 and templates[def.vfxEffectId].speed==1.3)
        assert(not visual.hasDuration and not visual.hasMagnitude and visual.onTarget)
        assert(not visual.allowsSpellmaking and not visual.allowsEnchanting and visual.baseCost==0)
        assert(carrierSpell.cost==0 and not carrierSpell.starterSpellFlag and #carrierSpell.effects==1)
        local effect=carrierSpell.effects[1]
        assert(effect.id==id..'_projectile_visual' and effect.range==content.RANGE.Target
            and effect.duration==0 and effect.magnitudeMin==0 and effect.magnitudeMax==0)
        assert(not catalog.get(id..'_projectile'),'inert carrier became a learned spell')
        assert(not ownedIds[id..'_projectile'] and not ownedIds[id..'_projectile_visual'])
        ownedIds[id..'_projectile']=true;ownedIds[id..'_projectile_visual']=true
        if id=='requiem_illusion_fear_target' then
            assert(def.kind=='fear' and def.nativeMagnitude==1000 and not def.breakOnDamage)
            assert(def.basePower==20 and def.durationSeconds==30 and def.baseCost==35
                and def.wardPower==35 and def.preparationSeconds==.5)
            assert(visual.template==templates.demoralizehumanoid)
        elseif id=='requiem_illusion_calm_mass' then
            assert(def.kind=='calm' and def.family=='emotions' and def.familyPerkKey=='emotional_manipulation')
            assert(def.requiredEmpowerPerk=='requiem.illusion.emotional_manipulation' and def.breakOnDamage)
            assert(def.impactArea and def.radiusFeet==20 and def.nativeMagnitude==100)
            assert(def.basePower==30 and def.durationSeconds==30 and def.baseCost==75
                and def.wardPower==75 and def.preparationSeconds==.5 and def.xpPerSecond==.1)
            local profile=require('scripts.Requiem.spell_cast_profiles').get(id)
            assert(profile.impactArea and profile.radiusFeet==20 and profile.projectileCommitOnLaunch
                and profile.projectileAim=='reticle' and profile.deferTargetCost and profile.effectTimeXp)
            assert(visual.template==templates.calmhumanoid and (effect.area==nil or effect.area==0))
        elseif id=='requiem_illusion_fear_mass' then
            assert(def.kind=='fear' and def.family=='emotions' and def.familyPerkKey=='emotional_manipulation')
            assert(def.requiredEmpowerPerk=='requiem.illusion.emotional_manipulation' and not def.breakOnDamage)
            assert(def.impactArea and def.radiusFeet==20 and def.nativeMagnitude==1000)
            assert(def.basePower==30 and def.durationSeconds==30 and def.baseCost==75
                and def.wardPower==75 and def.preparationSeconds==.5 and def.xpPerSecond==.1)
            assert(def.empoweredCostMultiplier==1.5 and def.experienceMechanicsKey=='IllusionFearMassExperience')
            local profile=require('scripts.Requiem.spell_cast_profiles').get(id)
            assert(profile.impactArea and profile.radiusFeet==20 and profile.projectileCommitOnLaunch
                and profile.projectileAim=='reticle' and profile.deferTargetCost and profile.effectTimeXp)
            assert(visual.template==templates.demoralizehumanoid and (effect.area==nil or effect.area==0))
        elseif id=='requiem_illusion_frenzy_mass' then
            assert(def.kind=='frenzy' and def.family=='mind' and def.familyPerkKey=='mind_manipulation')
            assert(def.requiredEmpowerPerk=='requiem.illusion.mind_manipulation' and not def.breakOnDamage)
            assert(def.impactArea and def.radiusFeet==20 and def.nativeMagnitude==1000)
            assert(def.basePower==30 and def.durationSeconds==30 and def.baseCost==75
                and def.wardPower==75 and def.preparationSeconds==.5 and def.xpPerSecond==.1)
            assert(def.empoweredCostMultiplier==1.5 and def.experienceMechanicsKey=='IllusionFrenzyMassExperience')
            local profile=require('scripts.Requiem.spell_cast_profiles').get(id)
            assert(profile.impactArea and profile.radiusFeet==20 and profile.projectileCommitOnLaunch
                and profile.projectileAim=='reticle' and profile.deferTargetCost and profile.effectTimeXp)
            assert(visual.template==templates.frenzyhumanoid and (effect.area==nil or effect.area==0))
        elseif id=='requiem_illusion_sleep_mass' then
            assert(def.kind=='sleep' and def.family=='mind' and def.familyPerkKey=='mind_manipulation')
            assert(def.requiredEmpowerPerk=='requiem.illusion.mind_manipulation' and def.onlyOutOfCombat)
            assert(def.impactArea and def.radiusFeet==20 and def.nativeMagnitude==1 and def.nativeKnockout)
            assert(not def.breakOnDamage and not def.inertPayload)
            assert(def.basePower==30 and def.durationSeconds==30 and def.baseCost==100
                and def.wardPower==100 and def.preparationSeconds==.5 and def.xpPerSecond==.1)
            assert(def.empoweredCostMultiplier==1.5 and def.experienceMechanicsKey=='IllusionSleepMassExperience')
            local profile=require('scripts.Requiem.spell_cast_profiles').get(id)
            assert(profile.impactArea and profile.radiusFeet==20 and profile.projectileCommitOnLaunch
                and profile.projectileAim=='reticle' and profile.deferTargetCost and profile.effectTimeXp)
            assert(visual.template==templates.paralyze and templates.paralyze.harmful
                and (effect.area==nil or effect.area==0))
            assert(not marker.harmful and def.markerEffectId~='paralyze')
        elseif id=='requiem_illusion_nightmare' then
            assert(def.kind=='nightmare' and def.slot=='nightmare' and def.family=='pain'
                and def.familyPerkKey=='pain_and_suffering')
            assert(def.requiredEmpowerPerk=='requiem.illusion.pain_and_suffering')
            assert(def.inertPayload and not def.nativeKnockout and not def.onlyOutOfCombat and not def.impactArea)
            assert(def.nativeMagnitude==1 and not def.breakOnDamage)
            assert(def.basePower==5 and def.durationSeconds==15 and def.baseCost==75
                and def.wardPower==75 and def.preparationSeconds==.5 and def.xpPerSecond==.1)
            assert(cfg.illusion.nightmareTickIntervalSeconds==.25)
            assert(def.empoweredPowerMultiplier==2 and def.empoweredCostMultiplier==1.5)
            assert(def.scalingMechanicsKey=='IllusionPainScalingMechanics')
            local profile=require('scripts.Requiem.spell_cast_profiles').get(id)
            assert(not profile.impactArea and profile.projectileCommitOnLaunch and profile.projectileAim=='reticle'
                and profile.deferTargetCost and profile.effectTimeXp)
            assert(profile.resultReasonMessages['not-sleeping']=='IllusionNightmareSleepingRequired')
            assert(visual.template==templates.damagehealth and templates.damagehealth.harmful
                and (effect.area==nil or effect.area==0))
            assert(not marker.harmful and def.markerEffectId~='damagehealth',
                'Nightmare must use only an inert lifetime source; runtime owns real Health damage')
        elseif id=='requiem_illusion_sleep_target' then
            assert(def.kind=='sleep' and def.family=='mind' and def.familyPerkKey=='mind_manipulation')
            assert(def.requiredEmpowerPerk=='requiem.illusion.mind_manipulation')
            assert(def.nativeMagnitude==1 and def.onlyOutOfCombat and def.nativeKnockout and not def.breakOnDamage)
            assert(def.basePower==30 and def.durationSeconds==30 and def.baseCost==50
                and def.wardPower==50 and def.preparationSeconds==.5 and def.xpPerSecond==.1)
            assert(visual.template==templates.paralyze and templates.paralyze.harmful)
            assert(not marker.harmful and def.markerEffectId~='paralyze')
        elseif id=='requiem_illusion_frenzy_target' then
            assert(def.kind=='frenzy' and def.family=='mind' and def.familyPerkKey=='mind_manipulation')
            assert(def.requiredEmpowerPerk=='requiem.illusion.mind_manipulation')
            assert(def.nativeMagnitude==1000 and not def.breakOnDamage)
            assert(def.basePower==20 and def.durationSeconds==30 and def.baseCost==35
                and def.wardPower==35 and def.preparationSeconds==.5)
            assert(visual.template==templates.frenzyhumanoid)
        end
    elseif def.kind=='sleep' then
        assert(def.family=='mind' and def.familyPerkKey=='mind_manipulation')
        assert(def.requiredEmpowerPerk=='requiem.illusion.mind_manipulation')
        assert(def.delivery~='projectile' and def.nativeMagnitude==1 and def.onlyOutOfCombat and def.nativeKnockout)
        assert(cfg.magicCasting.touchRange==320)
        assert(def.basePower==20 and def.durationSeconds==30 and def.baseCost==35
            and def.wardPower==35 and def.preparationSeconds==.5)
        assert(templates.paralyze.harmful,'stock Paralyze must retain its native harmful flag')
        assert(not marker.harmful and def.markerEffectId~='paralyze',
            'Sleep payload must use the harmless Requiem marker, without native Paralyze')
        assert(not content.spells.records[id..'_projectile']
            and not content.magicEffects.records[id..'_projectile_visual'],'Sleep Touch registered a ranged carrier')
    end
    local count=0
    for _,spell in ipairs(catalog.implemented())do if spell.id==id then count=count+1 end end
    assert(count==1,'curated starter must include each public control once')
end
for lang,strings in pairs(locales)do
    locale=strings
    for _,id in ipairs(ids)do
        assert(register(catalog.get(id)))
        local def=cfg.illusion.controls[id]
        assert(content.spells.records[id].name==strings[def.nameKey])
        assert(content.magicEffects.records[def.markerEffectId].description==strings[def.descriptionKey])
    end
    assert(content.spells.records.requiem_illusion_fear_target.name==(lang=='ru' and 'Страх' or 'Fear'))
    assert(content.spells.records.requiem_illusion_frenzy_target.name==(lang=='ru' and 'Ярость' or 'Frenzy'))
    assert(content.spells.records.requiem_illusion_sleep_touch.name==(lang=='ru' and 'Усыпляющее касание' or 'Sleep Touch'))
    assert(content.spells.records.requiem_illusion_sleep_target.name==(lang=='ru' and 'Сон' or 'Sleep'))
    assert(content.spells.records.requiem_illusion_calm_mass.name==(lang=='ru' and 'Массовое успокоение' or 'Mass Calm'))
    assert(content.spells.records.requiem_illusion_fear_mass.name==(lang=='ru' and 'Массовый страх' or 'Mass Fear'))
    assert(content.spells.records.requiem_illusion_frenzy_mass.name==(lang=='ru' and 'Массовая ярость' or 'Mass Frenzy'))
    assert(content.spells.records.requiem_illusion_sleep_mass.name==(lang=='ru' and 'Массовый сон' or 'Mass Sleep'))
    assert(content.spells.records.requiem_illusion_nightmare.name==(lang=='ru' and 'Кошмар' or 'Nightmare'))
end
for id,template in pairs(templates)do
    assert(content.magicEffects.records[id]==template and not template.template
        and template.harmful==(id=='paralyze' or id=='damagehealth'))
end
assert(cfg.magic.alteration.testBootstrap.enabled)
assert(cfg.magic.alteration.testBootstrap.debugCarryWeightBonus==50000)
assert(#catalog.implemented()+#cfg.magic.alteration.testBootstrap.additionalSpellIds==131)
local illusionCount=0
for _,spell in ipairs(catalog.implemented())do if spell.school=='illusion' then illusionCount=illusionCount+1 end end
assert(illusionCount==21)
for _,id in ipairs(ids)do
    local def=cfg.illusion.controls[id]
    for _,missing in ipairs({def.humanoidEffectId,def.creatureEffectId})do
        content.magicEffects.records={}
        for native,template in pairs(templates)do content.magicEffects.records[native]=template end
        content.magicEffects.records[missing]=nil
        content.spells.records={}
        local registered,reason=register(catalog.get(id))
        assert(not registered and reason=='native-control-template-missing')
        assert(next(content.spells.records)==nil and not content.magicEffects.records[def.markerEffectId],
            'missing native template must fail before registering any selector or spell')
        assert(not content.magicEffects.records[id..'_projectile_visual'],
            'missing native control template registered a projectile carrier')
        content.magicEffects.records[missing]=templates[missing]
    end
end
print('PASS: thirteen control LOAD Touch/Target selectors, harmless Sleep/Nightmare lifetime sources, real native control sources, RU/EN names, inert carriers and native DamageHealth/Paralyze/Reflect preservation')
print('PASS: curated starter131 includes the thirteen preceding controls once, twenty-one Illusion spells and retained testing carry; missing templates fail before selector/payload/carrier registration')
