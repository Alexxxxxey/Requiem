-- Morrowind Requiem v0.95a SPEECHCRAFT PERKS + MAGIC
-- Shared reader for direct/pure Requiem magic bonuses.
--
-- Attribute-independent bonuses are consumed by the same gameplay systems as
-- derived Attribute bonuses. Ordinary bonuses add in their native unit.
-- Special "less damage taken" effects are different: every active source keeps
-- its own remaining-damage multiplier, so two 15% sources become
--   0.85 * 0.85 = 0.7225 => 27.75% less damage,
-- not 30%.

local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')

local Actor = types.Actor
local cfg = balance.pureBonuses or {}
local defs = cfg.effects or {}

local M = {}

local function number(value, fallback)
    value = tonumber(value)
    if value == nil then return fallback or 0.0 end
    return value
end

local function clamp(value, minValue, maxValue)
    return math.max(minValue, math.min(maxValue, value))
end

local function effectId(key)
    local def = defs[key]
    return def and def.id or nil
end

local function magnitude(actor, id)
    if not actor or not id or not Actor.objectIsInstance(actor) then
        return 0.0
    end
    local effects = Actor.activeEffects(actor)
    if not effects then return 0.0 end

    -- A custom effect may be queried during the first local-script update
    -- before a failed/foreign LOAD override would otherwise leave it absent.
    -- Never let a missing magic-effect record cascade into gameplay/UI errors.
    local ok, effect = pcall(function()
        return effects:getEffect(id)
    end)
    if not ok or not effect then return 0.0 end
    return math.max(0.0, number(effect.magnitude, 0.0))
end

-- Read every live source separately. Actor.activeEffects() exposes only the
-- aggregate magnitude, which is correct for additive effects but would lose the
-- source boundaries required for Requiem-style multiplicative reductions.
local function sourceMagnitudes(actor, id)
    local result = {}
    if not actor or not id or not Actor.objectIsInstance(actor) then return result end

    local scannedSum = 0.0
    local okSpells, activeSpells = pcall(Actor.activeSpells, actor)
    if okSpells and activeSpells then
        for _, spell in pairs(activeSpells) do
            for _, effect in pairs((spell and spell.effects) or {}) do
                if tostring(effect.id or '') == tostring(id) then
                    local value = tonumber(effect.magnitudeThisFrame)
                    if value == nil then value = tonumber(effect.maxMagnitude) end
                    if value == nil then value = tonumber(effect.minMagnitude) end
                    value = math.max(0.0, value or 0.0)
                    if value > 0.0 then
                        result[#result + 1] = value
                        scannedSum = scannedSum + value
                    end
                end
            end
        end
    end

    -- Console/MWScript/Lua modifiers may exist without an ActiveSpell source.
    -- Preserve them as one additional source instead of silently dropping them.
    local aggregate = magnitude(actor, id)
    local unscanned = aggregate - scannedSum
    if unscanned > 0.001 then
        result[#result + 1] = unscanned
    end
    return result
end

local function composeReduction(values)
    local remaining = 1.0
    for _, value in ipairs(values or {}) do
        local reduction = clamp(number(value, 0.0), 0.0, 100.0) / 100.0
        remaining = remaining * (1.0 - reduction)
    end
    return {
        sources = values or {},
        remainingMultiplier = remaining,
        reductionPercent = (1.0 - remaining) * 100.0,
    }
end

local function combineReductions(...)
    local remaining = 1.0
    for i = 1, select('#', ...) do
        local reduction = clamp(number(select(i, ...), 0.0), 0.0, 100.0) / 100.0
        remaining = remaining * (1.0 - reduction)
    end
    return (1.0 - remaining) * 100.0
end

function M.effectId(key)
    return effectId(key)
end

function M.effectMagnitude(actor, key)
    return magnitude(actor, effectId(key))
end

function M.effectSourceMagnitudes(actor, key)
    return sourceMagnitudes(actor, effectId(key))
end

function M.multiplicativeReduction(actor, key)
    return composeReduction(M.effectSourceMagnitudes(actor, key))
end

function M.getDamageTakenReductions(actor)
    local physical = M.multiplicativeReduction(actor, 'lessPhysicalDamage')
    local magic = M.multiplicativeReduction(actor, 'lessMagicDamage')
    local elemental = M.multiplicativeReduction(actor, 'lessElementalDamage')
    local fire = M.multiplicativeReduction(actor, 'lessFireDamage')
    local frost = M.multiplicativeReduction(actor, 'lessFrostDamage')
    local shock = M.multiplicativeReduction(actor, 'lessShockDamage')
    local poison = M.multiplicativeReduction(actor, 'lessPoisonDamage')

    return {
        sources = {
            physical = physical,
            magic = magic,
            elemental = elemental,
            fire = fire,
            frost = frost,
            shock = shock,
            poison = poison,
        },
        effective = {
            physical = physical.reductionPercent,
            -- "less magic damage" here means non-elemental hostile magic.
            magic = magic.reductionPercent,
            fire = combineReductions(elemental.reductionPercent, fire.reductionPercent),
            frost = combineReductions(elemental.reductionPercent, frost.reductionPercent),
            shock = combineReductions(elemental.reductionPercent, shock.reductionPercent),
            poison = poison.reductionPercent,
        },
    }
end

function M.get(actor)
    return {
        meleeDamagePercent = M.effectMagnitude(actor, 'meleeDamage'),
        carryWeight = M.effectMagnitude(actor, 'carryWeight'),
        handToHandDamage = M.effectMagnitude(actor, 'handToHandDamage'),
        fatigueRegenerationPercent = M.effectMagnitude(actor, 'fatigueRegeneration'),
        rangedDamagePercent = M.effectMagnitude(actor, 'rangedDamage'),
        shortBladeDamagePercent = M.effectMagnitude(actor, 'shortBladeDamage'),
        attackSpeedPercent = M.effectMagnitude(actor, 'attackSpeed'),
        staminaCostReductionPercent = M.effectMagnitude(actor, 'staminaCostReduction'),
        armorSpellPenaltyReductionPercent = M.effectMagnitude(actor, 'armorSpellPenaltyReduction'),
        swimSpeedPercent = M.effectMagnitude(actor, 'swimSpeed'),
        swimStaminaCostReductionPercent = M.effectMagnitude(actor, 'swimStaminaCostReduction'),
        fallDamageReductionPercent = M.effectMagnitude(actor, 'fallDamageReduction'),
        oneHandedArmorPenetrationPercent = M.effectMagnitude(actor, 'oneHandedArmorPenetration'),
        twoHandedArmorPenetrationPercent = M.effectMagnitude(actor, 'twoHandedArmorPenetration'),
        movementSpeedPercent = M.effectMagnitude(actor, 'movementSpeed'),
        magickaRegenerationPercent = M.effectMagnitude(actor, 'magickaRegeneration'),
        maxHealth = M.effectMagnitude(actor, 'maxHealth'),
        maxMagicka = M.effectMagnitude(actor, 'maxMagicka'),
        maxFatigue = M.effectMagnitude(actor, 'maxFatigue'),
        barterPercent = M.effectMagnitude(actor, 'barter'),
        speechCheckBonus = M.effectMagnitude(actor, 'speechChecks'),
        spellAbsorptionPercent = M.effectMagnitude(actor, 'spellAbsorption'),
    }
end

M.effects = defs
M.combineReductions = combineReductions

return M
