---@omw-context load
-- Native charged ENCH/display markers; gameplay remains in the owned spell executors.
local content=require('openmw.content')
local core=require('openmw.core')
local cfg=require('scripts.Requiem.balance_config').staffTest
local profiles=require('scripts.Requiem.staff_profiles')
local iconArt=require('scripts.Requiem.magic_icon_catalog')
local summaries=require('scripts.Requiem.item_activation_summaries')
local L=core.l10n('Requiem')
return {engineHandlers={onContentFilesLoaded=function()
    if not cfg.enabled then return end
    for _,profile in ipairs(profiles.all()) do
        local template=assert(content.magicEffects.records[profile.markerTemplate or 'firedamage'])
        local selfTarget=profile.kind=='self' or profile.targetSelf==true
        assert(profile.maxCharge>0 and profile.chargeCost>0 and profile.chargeCost<=profile.maxCharge)
        if profile.kind=='channel' then
            assert(profile.tickSeconds>0 and math.abs(profile.chargePerSecond*profile.tickSeconds-profile.chargeCost)<0.000001)
        end
        content.magicEffects.records[profile.markerEffectId]={
            template=template,name=summaries.name(profile,L),description=L(profile.descriptionKey,profiles.descriptionParams(profile)),
            icon=iconArt.effects[profile.markerEffectId],
            school=profile.school or 'destruction',baseCost=0,harmful=false,
            hasDuration=false,hasMagnitude=false,hasAttribute=false,hasSkill=false,
            isAppliedOnce=true,nonRecastable=false,casterLinked=false,
            onSelf=selfTarget,onTouch=false,onTarget=not selfTarget,
            allowsSpellmaking=false,allowsEnchanting=false,
        }
        if profile==cfg.magnus then
            -- The staff-only provider needs an inert Self selector, not a
            -- learnable spell or a native Absorb Magicka payload.
            content.magicEffects.records[profile.spellId..'_selector']={
                template=template,name=L(profile.effectNameKey),school=profile.school,baseCost=0,
                harmful=false,hasDuration=false,hasMagnitude=false,hasAttribute=false,hasSkill=false,
                onSelf=true,onTouch=false,onTarget=false,allowsSpellmaking=false,allowsEnchanting=false,
            }
        end
        content.enchantments.records[profile.enchantmentId]={
            type=content.enchantments.TYPE.CastOnUse,isAutocalc=false,
            cost=profile.chargeCost,charge=profile.maxCharge,
            effects={{id=profile.markerEffectId,range=selfTarget and content.RANGE.Self or content.RANGE.Target,duration=0,area=0}},
        }
        if profile.maintainedBuff then
            -- A private dispellable lifetime marker feeds the existing maintained
            -- owner. Never apply native Invisibility or Fortify Attribute here.
            local marker=profile.spellId..'_active'
            content.magicEffects.records[marker]={
                template=template,name=L(profile.effectNameKey),school=profile.school,baseCost=0,
                harmful=false,hasDuration=true,hasMagnitude=true,hasAttribute=false,hasSkill=false,
                isAppliedOnce=false,casterLinked=false,nonRecastable=false,
                onSelf=true,onTouch=false,onTarget=false,allowsSpellmaking=false,allowsEnchanting=false,
            }
            content.spells.records[profile.spellId]={
                name=L(profile.effectNameKey),type=content.spells.TYPE.Spell,cost=0,
                isAutocalc=false,alwaysSucceedFlag=true,starterSpellFlag=false,
                effects={{id=marker,range=content.RANGE.Self,area=0,
                    duration=require('scripts.Requiem.balance_config').illusion.markerDurationSeconds,
                    magnitudeMin=1,magnitudeMax=1}},
            }
        end
        if profile.boundMarkerSpellId then
            -- Exact item duration, without a native Bound payload or a second
            -- equipment owner. The ordinary Requiem bound marker drives cleanup.
            local spell=assert(require('scripts.Requiem.spell_catalog').get(profile.spellId))
            assert(content.magicEffects.records[spell.markerEffectId])
            content.spells.records[profile.boundMarkerSpellId]={
                name=L(profile.effectNameKey),type=content.spells.TYPE.Spell,
                cost=0,isAutocalc=false,alwaysSucceedFlag=true,starterSpellFlag=false,
                effects={{id=spell.markerEffectId,range=content.RANGE.Self,area=0,
                    duration=profile.durationSeconds,magnitudeMin=1,magnitudeMax=1}},
            }
        end
    end
    local soul=cfg.soultrap
    content.spells.records[soul.payloadId]={
        name=L('StaffSoultrapEffectName'),type=content.spells.TYPE.Spell,
        cost=0,isAutocalc=false,alwaysSucceedFlag=true,starterSpellFlag=false,
        effects={{id='soultrap',range=content.RANGE.Target,area=0,
            duration=soul.durationSeconds,magnitudeMin=1,magnitudeMax=1}},
    }
end}}
