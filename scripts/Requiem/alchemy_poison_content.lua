---@omw-context load
-- A distinct inert marker keeps poison paralysis separate from magical Paralysis.
local content = require('openmw.content')
local core = require('openmw.core')
local L = core.l10n('Requiem')
content.magicEffects.records.requiem_poison_paralysis = {
    template = content.magicEffects.records.paralyze,
    name = L('AlchemyPoisonParalysisName'),
    description = L('AlchemyPoisonParalysisDescription'),
    school = 'destruction', baseCost = 1,
    -- An inert custom marker must not receive native Resist Magic scaling.
    -- The victim adapter alone resolves poison resistance and paralysis.
    harmful = false, hasAttribute = false, hasSkill = false,
    hasMagnitude = false, hasDuration = true, isAppliedOnce = false,
    nonRecastable = false, casterLinked = false, unreflectable = true,
    onSelf = true, onTouch = true, onTarget = true,
    allowsSpellmaking = false, allowsEnchanting = false,
}
-- Bottle selectors expose strength/duration but have no native gameplay payload.
for _, key in ipairs({ 'damageHealth', 'lingeringDamageHealth', 'paralysis' }) do
    local def = require('scripts.Requiem.alchemy_mvp_effects').get(key)
    content.magicEffects.records[def.bottleEffectId] = {
        template = content.magicEffects.records[def.magicEffectId],
        name = L(def.nameKey or 'AlchemyPoisonParalysisName'),
        description = L('AlchemyPoisonBottleDescription'),
        school = 'destruction', baseCost = 1, harmful = false,
        hasAttribute = false, hasSkill = false, hasMagnitude = key ~= 'paralysis',
        hasDuration = true, isAppliedOnce = false, nonRecastable = false,
        casterLinked = false, unreflectable = true, onSelf = true,
        onTouch = false, onTarget = false, allowsSpellmaking = false, allowsEnchanting = false,
    }
end
-- The Scrib's contact spell needs the inert marker registered above first.
require('scripts.Requiem.actor_traits_content').registerPoisonSpells(content, L)
return {}
