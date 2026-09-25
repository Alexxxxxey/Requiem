-- Morrowind Requiem v0.96z81gl
-- Shared victim-side hook for perk-empowered Requiem summons.
-- Summon actors carry a hidden Ability marker, so any target can inspect the
-- attacker synchronously inside the ordinary Combat.onHit chain.

local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')

local Actor = types.Actor
local cfg = ((balance.perks or {}).conjuration or {})
local M = {}

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback or 0.0 end
    return v
end

local function effectActive(actor, effectId)
    if not actor or tostring(effectId or '') == '' then return false end
    local okEffects, effects = pcall(Actor.activeEffects, actor)
    if not okEffects or not effects then return false end
    local okEffect, effect = pcall(effects.getEffect, effects, effectId)
    return okEffect and effect ~= nil and number(effect.magnitude, 0.0) > 0.0
end

local function multiplierFor(actor)
    local variants = cfg.summonVariants or {}
    local superior = variants.superior or {}
    if effectActive(actor, superior.markerEffectId or 'requiem_summon_variant_superior') then
        return math.max(1.0, number(superior.damageMultiplier, 1.40)), 'summon-variant-superior'
    end
    local potent = variants.potent or {}
    if effectActive(actor, potent.markerEffectId or 'requiem_summon_variant_potent') then
        return math.max(1.0, number(potent.damageMultiplier, 1.25)), 'summon-variant-potent'
    end

    -- Compatibility with creatures already present in saves made by z81gg-gk.
    local legacyElemental = cfg.legacyElementalBinding or {}
    if effectActive(actor, legacyElemental.markerEffectId or 'requiem_summon_elemental_binding') then
        return math.max(1.0, number(legacyElemental.damageMultiplier, 1.25)), 'elemental-binding-legacy'
    end
    local dark = cfg.darkInfusion or {}
    if effectActive(actor, dark.markerEffectId or 'requiem_summon_dark_infusion') then
        return math.max(1.0, number(dark.damageMultiplier, 1.20)), 'dark-infusion'
    end
    return 1.0, nil
end

function M.apply(attack)
    if not attack or attack.successful == false or not attack.attacker or not attack.damage then return end
    local raw = tonumber(attack.damage.health)
    if not raw or raw <= 0.0 then return end
    local mult = multiplierFor(attack.attacker)
    if mult <= 1.0001 then return end
    attack.damage.health = raw * mult
end

return M
