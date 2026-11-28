---@omw-context load
-- SFP needs an inert Target effect to transport the physical projectile. This private effect
-- has no gameplay handler, magnitude, duration, damage, light or learned source.
local content=require('openmw.content')
local core=require('openmw.core')
local cfg=require('scripts.Requiem.balance_config').offhandThrowTest
if not cfg.enabled then return end
local L=core.l10n('Requiem')
content.magicEffects.records[cfg.effectId]={
    template=content.magicEffects.records.firedamage,
    name=L('SettingsOffhandThrowTestName'),description='',school='alteration',baseCost=0,
    harmful=false,hasDuration=false,hasMagnitude=false,hasAttribute=false,hasSkill=false,
    isAppliedOnce=true,casterLinked=false,nonRecastable=false,unreflectable=true,
    onSelf=false,onTouch=false,onTarget=true,allowsSpellmaking=false,allowsEnchanting=false,
}
content.spells.records[cfg.spellId]={
    name=L('SettingsOffhandThrowTestName'),type=content.spells.TYPE.Spell,cost=0,
    starterSpellFlag=false,isAutocalc=false,alwaysSucceedFlag=true,
    effects={{id=cfg.effectId,range=content.RANGE.Target,duration=0,
        magnitudeMin=0,magnitudeMax=0,area=0}},
}
