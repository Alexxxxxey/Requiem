---@omw-context load
local content = require('openmw.content')
local cfg = require('scripts.Requiem.balance_config').alchemyMvp
local catalog = require('scripts.Requiem.potion_catalog')
local effects = require('scripts.Requiem.alchemy_mvp_effects')
local rules = require('scripts.Requiem.potion_balance_rules')
local quality = require('scripts.Requiem.alchemy_quality')
local poison = require('scripts.Requiem.poison_payload_rules')

local function register()
    if not cfg.enabled then return end
    for key in pairs(catalog.lines) do
        local def = effects.get(key)
        local tier = quality.index(catalog.effectiveTier(key, 'bargain'))
        local profile = rules.profile(key)
        local duration = profile.durations[tier]
        local effect = {id=def.magicEffectId, range=content.RANGE.Self, duration=duration}
        if def.noMagnitude then
            -- ESM durations are whole seconds. The paralysis receiver enforces
            -- the fractional end inside the last record second.
            effect.duration = math.ceil(duration * cfg.ingredientTasteMultiplier)
        else
            -- ESM magnitude bounds are integers. Preserve the half-point
            -- midpoint for odd strengths instead of rounding every dose up.
            local magnitude = profile.magnitudes[tier] * cfg.ingredientTasteMultiplier
            effect.magnitudeMin = math.floor(magnitude)
            effect.magnitudeMax = math.ceil(magnitude)
        end
        content.spells.records[catalog.tasteSpellId(key)] = {
            name=content.magicEffects.records[def.magicEffectId].name,
            type=content.spells.TYPE.Spell, cost=0, starterSpellFlag=false,
            isAutocalc=false, alwaysSucceedFlag=true, effects=poison.withParalysisWitness({effect}),
        }
    end
end

return {engineHandlers={onContentFilesLoaded=register}}
