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

local function activeEffects(actor)
    if actor and Actor.objectIsInstance(actor) then return Actor.activeEffects(actor) end
end

local function effectMagnitude(effects, id)
    if not effects or not id then return 0.0 end

    -- A custom effect may be queried during the first local-script update
    -- before a failed/foreign LOAD override would otherwise leave it absent.
    -- Never let a missing magic-effect record cascade into gameplay/UI errors.
    local ok, effect = pcall(effects.getEffect, effects, id)
    if not ok or not effect then return 0.0 end
    return math.max(0.0, number(effect.magnitude, 0.0))
end

local function magnitude(actor, id)
    return effectMagnitude(activeEffects(actor), id)
end

local function sourceMagnitude(effect)
    local value = tonumber(effect.magnitudeThisFrame)
    if value == nil then value = tonumber(effect.maxMagnitude) end
    if value == nil then value = tonumber(effect.minMagnitude) end
    return math.max(0.0, value or 0.0)
end

-- Read every live source separately. Actor.activeEffects() exposes only the
-- aggregate magnitude, which is correct for additive effects but would lose the
-- source boundaries required for Requiem-style multiplicative reductions.
local function sourceMagnitudes(actor, id, aggregate)
    local result = {}
    if not actor or not id or not Actor.objectIsInstance(actor) then return result end

    local scannedSum = 0.0
    local okSpells, activeSpells = pcall(Actor.activeSpells, actor)
    if okSpells and activeSpells then
        for _, spell in pairs(activeSpells) do
            for _, effect in pairs((spell and spell.effects) or {}) do
                if tostring(effect.id or '') == tostring(id) then
                    local value = sourceMagnitude(effect)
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
    aggregate = aggregate or magnitude(actor, id)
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

local function bonusMagnitude(effects, key)
    local value=effectMagnitude(effects, effectId(key))
    for _,alias in ipairs(require('scripts.Requiem.timed_self_buff').effectAliases(key))do
        value=value+effectMagnitude(effects,alias)
    end
    return value
end

function M.effectMagnitude(actor, key)
    return bonusMagnitude(activeEffects(actor), key)
end

function M.rangedArmorPenetration(actor)
    return M.effectMagnitude(actor, 'rangedArmorPenetration') / 100
end

local spellArmorLastState
local function appendSpellArmor(actor, values)
    -- Derived live source: no persistent modifier, no duplicate spell IDs.
    local okSelf, self = pcall(require, 'openmw.self')
    local okI, I = pcall(require, 'openmw.interfaces')
    if okSelf and okI and actor == self then
        local perks = I.RequiemActorPerks or I.RequiemPerks
        local enabled = perks and perks.isActive and perks.isActive('requiem.alteration.spell_armor')
        local armorState = require('scripts.Requiem.mage_armor_state')
        local active = armorState.raw(actor, M.effectMagnitude) > 0
        local armored = armorState.armored(actor)
        local c = balance.perks.alteration.spellArmor
        local value = enabled and active and (armored and c.armoredElementalSpecialProtection
            or c.unarmoredElementalSpecialProtection) * 100 or 0
        if value > 0 then values[#values + 1] = value end
        local state = tostring(active)..':'..tostring(armored)..':'..value
        if state ~= spellArmorLastState then
            spellArmorLastState = state
            require('scripts.Requiem.debug_log').print(string.format(
                '[Requiem:SpellArmor] STATE | mageArmor=%s | armored=%s | elementalSpecial=%.1f%%',
                tostring(active), tostring(armored), value))
        end
    end
    return values
end

function M.effectSourceMagnitudes(actor, key)
    local values = sourceMagnitudes(actor, effectId(key))
    if key == 'lessElementalDamage' then appendSpellArmor(actor, values) end
    return values
end

function M.multiplicativeReduction(actor, key)
    return composeReduction(M.effectSourceMagnitudes(actor, key))
end

local reductionKeys = {
    'lessPhysicalDamage', 'lessMagicDamage', 'lessElementalDamage',
    'lessFireDamage', 'lessFrostDamage', 'lessShockDamage', 'lessPoisonDamage',
}

-- One current enumeration retains each effect's native source boundary and
-- order. Nothing from this call (including native handles) is cached per actor.
local function damageReductionSources(actor)
    local values, ids, sums, keysById = {}, {}, {}, {}
    for _, key in ipairs(reductionKeys) do
        values[key], sums[key] = {}, 0.0
        local id = effectId(key)
        ids[key] = id
        if id then
            local normalized = tostring(id)
            local previous = keysById[normalized]
            if not previous then keysById[normalized] = key
            elseif type(previous) == 'table' then previous[#previous + 1] = key
            else keysById[normalized] = { previous, key } end
        end
    end
    if not actor or not Actor.objectIsInstance(actor) or not next(keysById) then return values end

    local function append(key, value)
        local list = values[key]
        list[#list + 1] = value
        sums[key] = sums[key] + value
    end
    local okSpells, spells = pcall(Actor.activeSpells, actor)
    if okSpells and spells then
        for _, spell in pairs(spells) do
            for _, effect in pairs((spell and spell.effects) or {}) do
                local key = keysById[tostring(effect.id or '')]
                if key then
                    local value = sourceMagnitude(effect)
                    if value > 0.0 then
                        if type(key) == 'table' then
                            for _, sharedKey in ipairs(key) do append(sharedKey, value) end
                        else append(key, value) end
                    end
                end
            end
        end
    end

    local effects = activeEffects(actor)
    for _, key in ipairs(reductionKeys) do
        if ids[key] then
            local unscanned = effectMagnitude(effects, ids[key]) - sums[key]
            if unscanned > 0.001 then
                local list = values[key]
                list[#list + 1] = unscanned
            end
        end
    end
    return values
end

function M.getDamageTakenReductions(actor)
    local values = damageReductionSources(actor)
    appendSpellArmor(actor, values.lessElementalDamage)
    local physical = composeReduction(values.lessPhysicalDamage)
    local magic = composeReduction(values.lessMagicDamage)
    local elemental = composeReduction(values.lessElementalDamage)
    local fire = composeReduction(values.lessFireDamage)
    local frost = composeReduction(values.lessFrostDamage)
    local shock = composeReduction(values.lessShockDamage)
    local poison = composeReduction(values.lessPoisonDamage)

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

local fields = {
    {'movementSlowMultiplier', 'movementSlow'},
    {'attackSlowMultiplier', 'attackSlow'},
    {'meleeDamagePercent', 'meleeDamage'},
    {'carryWeight', 'carryWeight'},
    {'handToHandDamage', 'handToHandDamage'},
    {'fatigueRegenerationPercent', 'fatigueRegeneration'},
    {'healthRegenerationPenaltyPercent', 'healthRegenerationPenalty'},
    {'fatigueRegenerationPenaltyPercent', 'fatigueRegenerationPenalty'},
    {'visualDetectionReductionPercent', 'visualDetectionReduction'},
    {'spellPreparationPenaltyPercent', 'spellPreparationPenalty'},
    {'rangedDamagePercent', 'rangedDamage'},
    {'bowDrawSpeedPercent', 'bowDrawSpeed'},
    {'shortBladeDamagePercent', 'shortBladeDamage'},
    {'attackSpeedPercent', 'attackSpeed'},
    {'staminaCostReductionPercent', 'staminaCostReduction'},
    {'armorSpellPenaltyReductionPercent', 'armorSpellPenaltyReduction'},
    {'swimSpeedPercent', 'swimSpeed'},
    {'swimStaminaCostReductionPercent', 'swimStaminaCostReduction'},
    {'fallDamageReductionPercent', 'fallDamageReduction'},
    {'oneHandedArmorPenetrationPercent', 'oneHandedArmorPenetration'},
    {'twoHandedArmorPenetrationPercent', 'twoHandedArmorPenetration'},
    {'movementSpeedPercent', 'movementSpeed'},
    {'magickaRegenerationPercent', 'magickaRegeneration'},
    {'maxHealth', 'maxHealth'},
    {'maxMagicka', 'maxMagicka'},
    {'maxMagickaPenalty', 'maxMagickaPenalty'},
    {'maxFatigue', 'maxFatigue'},
    {'barterPercent', 'barter'},
    {'speechCheckBonus', 'speechChecks'},
    {'dispositionBonus', 'disposition'},
    {'spellAbsorptionPercent', 'spellAbsorption'},
}
local effectKeys = {}
for _, field in ipairs(fields) do effectKeys[field[1]] = field[2] end

local function readBonus(actor, effects, key, context)
    local drug=balance.alchemyMvp.skooma
    local extra=drug.bonuses[key] or 0
    if extra>0 then
        if context.skooma==nil then context.skooma=effectMagnitude(effects,drug.effectId)>0 end
        if not context.skooma then extra=0 end
    end
    if key == 'movementSpeed' then
        -- A worn item's drawback is a fixed signed stat, not a hostile slow
        -- that Magic Resistance can reduce. Existing movement owners read it.
        return bonusMagnitude(effects, key) - bonusMagnitude(effects, 'movementSpeedPenalty') + extra
    end
    if key ~= 'movementSlow' and key ~= 'attackSlow' then
        return bonusMagnitude(effects, key) + extra
    end
    -- Read strongest sources, not the aggregate: duplicate bows/casters can
    -- refresh the native duration but must never compound these penalties.
    local aggregate = effectMagnitude(effects, effectId(key))
    if aggregate <= 0 then return 1 end
    local strongest = 0
    for _, value in ipairs(sourceMagnitudes(actor, effectId(key), aggregate)) do
        strongest = math.max(strongest, value)
    end
    strongest = strongest * require('scripts.Requiem.elemental_hit_resolver').magicMultiplier(actor)
    return 1 - clamp(strongest, 0, 100) / 100
end

-- Omit field names for the full mutable breakdown; hot consumers can request
-- only what they use. Each call reads current effects, with no frame/actor cache.
function M.get(actor, ...)
    local effects = activeEffects(actor)
    local result = {}
    local context={}
    local count = select('#', ...)
    if count == 0 then
        for _, field in ipairs(fields) do
            result[field[1]] = readBonus(actor, effects, field[2], context)
        end
    else
        for i = 1, count do
            local field = select(i, ...)
            local key = effectKeys[field]
            if not key then error('Unknown pure bonus field: ' .. tostring(field)) end
            result[field] = readBonus(actor, effects, key, context)
        end
    end
    return result
end

M.effects = defs
M.combineReductions = combineReductions

return M
