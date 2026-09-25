-- Morrowind Requiem v0.96z75b
-- Runtime application of non-damage derived attribute effects.
-- PLAYER + NPC local script.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local balance = require('scripts.Requiem.balance_config')
local derived = require('scripts.Requiem.derived_attributes')
local pure = require('scripts.Requiem.pure_bonuses')
local armorWeightModel = require('scripts.Requiem.armor_weight')

local Actor = types.Actor
local Player = types.Player
local cfg = balance.derivedAttributes
local capCfg = (balance.characterSheet and balance.characterSheet.caps) or {}
local EFFECT = core.magic.EFFECT_TYPE

local UPDATE_INTERVAL = cfg.updateIntervalSeconds or 0.10
local EPSILON = 0.0001

local accumulatedDt = 0.0
local applied = {
    feather = 0.0,
    burden = 0.0,
    diseaseCommon = 0.0,
    diseaseBlight = 0.0,
    poison = 0.0,
    magic = 0.0,
    magicFire = 0.0,
    magicFrost = 0.0,
    magicShock = 0.0,
    capDiseaseCommon = 0.0,
    capDiseaseBlight = 0.0,
    capPoison = 0.0,
    capMagic = 0.0,
    capFire = 0.0,
    capFrost = 0.0,
    capShock = 0.0,
    postMagic = 0.0,
    postFire = 0.0,
    postFrost = 0.0,
    postShock = 0.0,
    postPoison = 0.0,
    spellAbsorptionOwned = 0.0,
}

local ownedResourceModifier = {
    health = 0.0,
    magicka = 0.0,
    fatigue = 0.0,
}

-- Permanent Alchemy mutation perks alter the real character attributes rather
-- than emulating their downstream effects. Track only the modifier portion
-- owned by Requiem so external Fortify/Damage Attribute sources remain intact.
local ownedAttributeModifier = {
    strength = 0.0,
    intelligence = 0.0,
}

local lastAttributeSignature = nil
local spellCostWarningPrinted = false

local function number(value, fallback)
    value = tonumber(value)
    if value == nil then
        return fallback or 0.0
    end
    return value
end

local function clamp(value, minValue, maxValue)
    return math.max(minValue, math.min(maxValue, value))
end

local function getAttribute(id)
    -- v0.39 movement temporarily uses its own Speed.modifier to replace the
    -- engine's native linear Speed scaling. Ask that layer for the true source
    -- Speed so derived UI/logging never reads Requiem's hidden engine adapter.
    if id == 'speed' then
        local movement = I.RequiemMovement
        if movement and movement.getSourceSpeed then
            local ok, value = pcall(movement.getSourceSpeed)
            if ok then
                return number(value, 0.0)
            end
        end
    end

    local getter = Actor.stats.attributes[id]
    if not getter then
        return 0.0
    end
    local stat = getter(self)
    return number(stat and stat.modified, 0.0)
end

local function getAttributes()
    return {
        strength = getAttribute('strength'),
        endurance = getAttribute('endurance'),
        agility = getAttribute('agility'),
        speed = getAttribute('speed'),
        intelligence = getAttribute('intelligence'),
        willpower = getAttribute('willpower'),
    }
end

local function mutationAttributeBonuses()
    if self.type ~= Player then
        return { strength=0.0, intelligence=0.0 }
    end
    local perks = I.RequiemPerks
    if not perks or type(perks.getAlchemyMutationBonuses) ~= 'function' then
        return { strength=0.0, intelligence=0.0 }
    end
    local ok, mutation = pcall(perks.getAlchemyMutationBonuses)
    if not ok or type(mutation) ~= 'table' then
        return { strength=0.0, intelligence=0.0 }
    end
    return {
        strength = math.max(0.0, number(mutation.strength, 0.0)),
        intelligence = math.max(0.0, number(mutation.intelligence, 0.0)),
    }
end

local function applyOwnedAttributeBonus(attributeId, desiredBonus)
    desiredBonus = math.max(0.0, number(desiredBonus, 0.0))
    local getter = Actor.stats.attributes[attributeId]
    if not getter then return end
    local stat = getter(self)
    if not stat then return end

    local oldOwned = number(ownedAttributeModifier[attributeId], 0.0)
    local externalModifier = number(stat.modifier, 0.0) - oldOwned
    local desiredModifier = externalModifier + desiredBonus
    if math.abs(number(stat.modifier, 0.0) - desiredModifier) > EPSILON then
        stat.modifier = desiredModifier
    end
    ownedAttributeModifier[attributeId] = desiredBonus
end

local function applyAlchemyMutationAttributes()
    if self.type ~= Player then return end
    local mutation = mutationAttributeBonuses()
    applyOwnedAttributeBonus('strength', mutation.strength)
    applyOwnedAttributeBonus('intelligence', mutation.intelligence)
end

local function actorRelevant()
    if self.type == Player then
        return true
    end
    return Actor.isInActorsProcessingRange(self)
end

local function modifyEffectTo(key, effectId, desired)
    desired = number(desired, 0.0)
    local old = number(applied[key], 0.0)
    local delta = desired - old
    if math.abs(delta) <= EPSILON then
        return
    end

    local effects = Actor.activeEffects(self)
    if not effects then
        return
    end

    local ok, err = pcall(function()
        effects:modify(delta, effectId)
    end)
    if not ok then
        if self.type == Player then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:Derived:ERROR] activeEffects.modify failed | %s | delta %.3f | %s',
                tostring(effectId), delta, tostring(err)
            )) end
        end
        return
    end

    applied[key] = desired
end

local function effectMagnitude(effectId)
    local effects = Actor.activeEffects(self)
    if not effects then return 0.0 end
    local ok, effect = pcall(effects.getEffect, effects, effectId)
    if not ok or not effect then return 0.0 end
    return number(effect.magnitude, 0.0)
end

local function positiveEffectMagnitude(effectId)
    return math.max(0.0, effectMagnitude(effectId))
end

-- Return a positive source value before Requiem-owned cap/post-cap
-- corrections. Positive gameplay sources such as the Magic->Element bridge are
-- intentionally NOT subtracted: they are genuine resistance sources.
local function rawPositiveEffectMagnitude(effectId, ...)
    local value = effectMagnitude(effectId)
    for i = 1, select('#', ...) do
        local key = select(i, ...)
        if key then value = value - number(applied[key], 0.0) end
    end
    return math.max(0.0, value)
end

local function resistanceSnapshot(effectId, weaknessEffectId, capKey, postKey, capPercent)
    local raw = rawPositiveEffectMagnitude(effectId, capKey, postKey)
    local weakness = weaknessEffectId and positiveEffectMagnitude(weaknessEffectId) or 0.0
    local rawNet = raw - weakness
    local cap = math.max(0.0, number(capPercent, 100.0))
    local effective = math.min(rawNet, cap)
    return {
        raw = raw,
        weakness = weakness,
        rawNet = rawNet,
        cap = cap,
        effective = effective,
        ordinaryEffective = effective,
        overcap = math.max(0.0, rawNet - cap),
        capCorrection = effective - rawNet,
        postCapCorrection = postKey and number(applied[postKey], 0.0) or 0.0,
        specialReductionPercent = 0.0,
        finalProtectionPercent = effective,
    }
end

local function capResistance(effectId, weaknessEffectId, capKey, postKey, capPercent)
    local result = resistanceSnapshot(effectId, weaknessEffectId, capKey, postKey, capPercent)
    modifyEffectTo(capKey, effectId, result.capCorrection)
    return result
end

local function postCapReductionSnapshot(defense, reductionPercent)
    defense = defense or {}
    local ordinary = number(defense.ordinaryEffective, defense.effective or 0.0)
    local reduction = clamp(number(reductionPercent, 0.0), 0.0, 100.0)
    -- Separate multiplicative layer:
    -- final damage = damage * (1 - ordinaryResistance) * (1 - reduction)
    local final = 100.0 - (100.0 - ordinary) * (1.0 - reduction / 100.0)
    final = math.min(100.0, final)
    defense.specialReductionPercent = reduction
    defense.finalProtectionPercent = final
    defense.postCapCorrection = final - ordinary
    return defense
end

local function applyPostCapReduction(defense, effectId, postKey, reductionPercent)
    defense = postCapReductionSnapshot(defense, reductionPercent)
    -- Represent the separate layer to OpenMW as an equivalent final resistance
    -- so engine gameplay and the Character Sheet are mathematically identical.
    modifyEffectTo(postKey, effectId, defense.postCapCorrection)
    return defense
end

local function spellAbsorptionSnapshot()
    local raw = math.max(0.0, pure.effectMagnitude(self, 'spellAbsorption'))
    local cap = math.max(0.0, number(capCfg.spellAbsorptionPercent, 80.0))
    local effective = math.min(raw, cap)
    return {
        raw = raw,
        weakness = 0.0,
        rawNet = raw,
        cap = cap,
        effective = effective,
        ordinaryEffective = effective,
        overcap = math.max(0.0, raw - cap),
        capCorrection = 0.0,
        specialReductionPercent = 0.0,
        finalProtectionPercent = effective,
    }
end

local function applyPooledSpellAbsorption()
    local result = spellAbsorptionSnapshot()
    -- All content-record sources were migrated to requiem_spell_absorption.
    -- This is the sole native Spell Absorption source Requiem owns, producing
    -- exactly one engine roll at the pooled/capped chance.
    modifyEffectTo('spellAbsorptionOwned', EFFECT.SpellAbsorption, result.effective)
    return result
end

local function combineReductionPercent(first, second)
    first = clamp(number(first, 0.0), 0.0, 100.0)
    second = clamp(number(second, 0.0), 0.0, 100.0)
    return 100.0 - (100.0 - first) * (1.0 - second / 100.0)
end

local function buildDamageTakenSnapshot()
    local result = pure.getDamageTakenReductions(self)
    result.sources = result.sources or {}
    result.effective = result.effective or {}

    -- v0.88a temporary 0.51 implementation of Elemental Protection: the Guard
    -- interface contributes another true multiplicative reduction source while
    -- a shield is fully raised. With no projectile-hit API in 0.51 this is
    -- deliberately non-directional and therefore also protects against AoE.
    local guardMultiplier = 1.0
    local guard = I.RequiemGuard
    if guard and type(guard.elementalProtectionDamageTakenMultiplier) == 'function' then
        local ok, value = pcall(guard.elementalProtectionDamageTakenMultiplier)
        if ok then guardMultiplier = clamp(number(value, 1.0), 0.0, 1.0) end
    end
    local guardReduction = (1.0 - guardMultiplier) * 100.0
    result.sources.guardElementalProtection = {
        remainingMultiplier = guardMultiplier,
        reductionPercent = guardReduction,
    }
    if guardReduction > 0.0 then
        result.effective.fire = combineReductionPercent(result.effective.fire, guardReduction)
        result.effective.frost = combineReductionPercent(result.effective.frost, guardReduction)
        result.effective.shock = combineReductionPercent(result.effective.shock, guardReduction)
    end
    return result
end

local function applyMaximumResourceBonus(resourceId, desiredBonus)
    desiredBonus = math.max(0.0, number(desiredBonus, 0.0))
    local getter = Actor.stats.dynamic[resourceId]
    if not getter then return 0.0 end
    local stat = getter(self)
    if not stat then return 0.0 end

    local oldOwned = number(ownedResourceModifier[resourceId], 0.0)
    local externalModifier = number(stat.modifier, 0.0) - oldOwned
    local desiredModifier = externalModifier + desiredBonus
    local ownedDelta = desiredBonus - oldOwned

    if math.abs(number(stat.modifier, 0.0) - desiredModifier) > EPSILON then
        stat.modifier = desiredModifier
    end

    -- Skyrim-like semantics: Fortify Health/Magicka/Stamina adds the same flat
    -- amount to current and maximum resource. When the Requiem-owned bonus is
    -- removed, the same amount is removed from current resource again. Health
    -- is protected from dropping below 1 solely because a fortify buff expired.
    if math.abs(ownedDelta) > EPSILON then
        local oldCurrent = number(stat.current, 0.0)
        local current = oldCurrent + ownedDelta
        if resourceId == 'health' then
            -- Never resurrect a dead actor by adding/removing a fortify layer.
            if oldCurrent <= 0.0 then
                current = 0.0
            else
                current = math.max(1.0, current)
            end
        else
            current = math.max(0.0, current)
        end
        stat.current = current
    end

    ownedResourceModifier[resourceId] = desiredBonus

    local maximum = math.max(0.0, number(stat.base, 0.0) + desiredModifier)
    if number(stat.current, 0.0) > maximum then
        stat.current = maximum
    end
    return maximum
end

local function applyPureMaximumResources(bonuses)
    return {
        health = applyMaximumResourceBonus('health', bonuses.maxHealth),
        magicka = applyMaximumResourceBonus('magicka', bonuses.maxMagicka),
        fatigue = applyMaximumResourceBonus('fatigue', bonuses.maxFatigue),
    }
end

local function applyCarryReplacement(strength, bonuses)
    local encumbrancePerStrength = number(core.getGMST('fEncumbranceStrMult'), 5.0)
    local nativeCapacity = strength * encumbrancePerStrength

    -- v0.38c: do not rebalance NPC encumbrance with Burden/Feather.
    -- NPC inventories/loadouts are authored against vanilla carrying capacity;
    -- lowering it can over-encumber scripted actors and freeze AI packages
    -- (including the chargen guard on the prison ship). Carry is a player
    -- progression/economy stat, so the replacement is intentionally PLAYER-only.
    if self.type ~= Player then
        modifyEffectTo('feather', EFFECT.Feather, 0.0)
        modifyEffectTo('burden', EFFECT.Burden, 0.0)
        return nativeCapacity, 0.0, 0.0
    end

    local targetCapacity = derived.strengthCarryCapacity(strength) + math.max(0.0, number(bonuses and bonuses.carryWeight, 0.0))
    local armorTotals = armorWeightModel.getInventoryTotals(self)
    local armorWeightCorrection = number(armorTotals.totalCorrection, 0.0)

    -- The Strength replacement changes the threshold. Separately, Requiem may
    -- own a logical armor weight without replacing the ARMOR record (v0.96z81cq
    -- Dreugh Light conversion), and equipped armor perks may reduce that logical
    -- weight further. Represent both differences as the same net Feather/Burden
    -- correction so native over-encumbrance agrees with the Requiem weight model.
    local correction = targetCapacity - nativeCapacity + armorWeightCorrection

    -- Positive correction is Feather, negative correction is Burden. Keeping
    -- the two effects separate lets normal spell/enchantment Feather/Burden
    -- continue to stack without being overwritten by Requiem.
    local feather = math.max(0.0, correction)
    local burden = math.max(0.0, -correction)

    modifyEffectTo('feather', EFFECT.Feather, feather)
    modifyEffectTo('burden', EFFECT.Burden, burden)

    return targetCapacity, correction, armorWeightCorrection
end

local function applyResistances(endurance, willpower, bonuses)
    bonuses = bonuses or {}
    local attributeDisease = derived.enduranceDiseaseResistancePercent(endurance)
    local disease = attributeDisease + math.max(0.0, number(bonuses.mutationCommonDiseaseResistancePercent, 0.0))
    local blightDisease = (cfg.endurance.affectBlightDisease and attributeDisease or 0.0)
        + math.max(0.0, number(bonuses.mutationBlightDiseaseResistancePercent, 0.0))
    local poison = derived.endurancePoisonResistancePercent(endurance)
        + math.max(0.0, number(bonuses.mutationPoisonResistancePercent, 0.0))
    local magic = derived.willpowerMagicResistancePercent(willpower)

    modifyEffectTo('diseaseCommon', EFFECT.ResistCommonDisease, disease)
    modifyEffectTo('diseaseBlight', EFFECT.ResistBlightDisease, blightDisease)
    modifyEffectTo('poison', EFFECT.ResistPoison, poison)
    modifyEffectTo('magic', EFFECT.ResistMagicka, magic)

    -- Ordinary Resist Magicka is a source of Fire/Frost/Shock resistance too.
    -- Read it before Requiem-owned cap and post-cap corrections so raw overcap
    -- remains useful against Weakness and never recursively feeds itself.
    local rawMagicSource = rawPositiveEffectMagnitude(EFFECT.ResistMagicka, 'capMagic', 'postMagic')
    modifyEffectTo('magicFire', EFFECT.ResistFire, rawMagicSource)
    modifyEffectTo('magicFrost', EFFECT.ResistFrost, rawMagicSource)
    modifyEffectTo('magicShock', EFFECT.ResistShock, rawMagicSource)

    local damageTaken = buildDamageTakenSnapshot()
    local reductions = damageTaken.effective or {}

    local defenses = {
        magic = capResistance(EFFECT.ResistMagicka, EFFECT.WeaknessToMagicka, 'capMagic', 'postMagic', capCfg.magicResistancePercent or 90.0),
        fire = capResistance(EFFECT.ResistFire, EFFECT.WeaknessToFire, 'capFire', 'postFire', capCfg.elementalResistancePercent or 90.0),
        frost = capResistance(EFFECT.ResistFrost, EFFECT.WeaknessToFrost, 'capFrost', 'postFrost', capCfg.elementalResistancePercent or 90.0),
        shock = capResistance(EFFECT.ResistShock, EFFECT.WeaknessToShock, 'capShock', 'postShock', capCfg.elementalResistancePercent or 90.0),
        poison = capResistance(EFFECT.ResistPoison, EFFECT.WeaknessToPoison, 'capPoison', 'postPoison', capCfg.poisonResistancePercent or 100.0),
        diseaseCommon = capResistance(EFFECT.ResistCommonDisease, EFFECT.WeaknessToCommonDisease, 'capDiseaseCommon', nil, capCfg.diseaseResistancePercent or 100.0),
        diseaseBlight = capResistance(EFFECT.ResistBlightDisease, EFFECT.WeaknessToBlightDisease, 'capDiseaseBlight', nil, capCfg.diseaseResistancePercent or 100.0),
        spellAbsorption = applyPooledSpellAbsorption(),
    }

    applyPostCapReduction(defenses.magic, EFFECT.ResistMagicka, 'postMagic', reductions.magic)
    applyPostCapReduction(defenses.fire, EFFECT.ResistFire, 'postFire', reductions.fire)
    applyPostCapReduction(defenses.frost, EFFECT.ResistFrost, 'postFrost', reductions.frost)
    applyPostCapReduction(defenses.shock, EFFECT.ResistShock, 'postShock', reductions.shock)
    applyPostCapReduction(defenses.poison, EFFECT.ResistPoison, 'postPoison', reductions.poison)

    -- Reflection is intentionally untouched in v0.63. No cap, normalization,
    -- pooling, or hidden correction is applied to the vanilla mechanic.
    return disease, poison, magic, rawMagicSource, defenses, damageTaken
end

local function getFatigueRegenCap(fatigue)
    -- v0.62 maximum-only Fortify Fatigue is a real maximum increase, so natural
    -- regeneration must be able to refill the enlarged pool.
    return math.max(0.0, number(fatigue.base, 0.0) + number(fatigue.modifier, 0.0))
end

local function baseFatigueRegenPercent()
    local regenCfg = balance.fatigueRegen or {}
    if self.type == Player and I.RequiemLeveling and I.RequiemLeveling.getResourceBreakdown then
        local ok, resources = pcall(I.RequiemLeveling.getResourceBreakdown)
        local startingFatigue = ok and resources and resources.fatigue and tonumber(resources.fatigue.startingBase) or nil
        if startingFatigue ~= nil then
            return math.max(0.0,
                number(regenCfg.basePercentConstant, 0.70)
                + startingFatigue * number(regenCfg.percentPerStartingFatigue, 0.001)
            )
        end
    end
    return math.max(0.0, number(regenCfg.npcFallbackPercentMaxFatiguePerSecond, 0.80))
end

local function resourceRegenMultiplier()
    if self.type ~= Player then return 1.0 end
    local resourceRegen = I.RequiemResourceRegen
    if resourceRegen and type(resourceRegen.getMultiplier) == 'function' then
        local ok, value = pcall(resourceRegen.getMultiplier)
        if ok then return math.max(1.0, number(value, 1.0)) end
    end
    return 1.0
end

local function fatigueRegenSnapshot(endurance, bonuses)
    local fatigue = Actor.stats.dynamic.fatigue(self)
    local maximum = getFatigueRegenCap(fatigue)
    local basePercent = baseFatigueRegenPercent()
    local bonusPercent = derived.enduranceFatigueRegenBonusPercent(endurance)
        + math.max(0.0, number(bonuses and bonuses.fatigueRegenerationPercent, 0.0))
    local combatPercent = basePercent * (1.0 + bonusPercent / 100.0)
    local resourceMultiplier = resourceRegenMultiplier()
    -- Order is deliberate: first resolve every percentage-based Fatigue regen
    -- bonus, then apply the out-of-combat multiplier. Flat-point restores from
    -- spells/perks/potions are separate additions and are never multiplied here.
    local finalPercent = combatPercent * resourceMultiplier
    return {
        maximum = maximum,
        basePercentPerSecond = basePercent,
        bonusPercent = bonusPercent,
        combatPercentPerSecond = combatPercent,
        resourceMultiplier = resourceMultiplier,
        finalPercentPerSecond = finalPercent,
        pointsPerSecond = maximum * finalPercent / 100.0,
    }
end

local function applyFatigueRegenCorrection(endurance, bonuses, dt)
    local snapshot = fatigueRegenSnapshot(endurance, bonuses)
    if dt <= 0.0 then
        return 0.0, snapshot.pointsPerSecond, 0.0, snapshot
    end

    local health = Actor.stats.dynamic.health(self)
    if number(health.current, 0.0) <= 0.0 then
        return 0.0, snapshot.pointsPerSecond, 0.0, snapshot
    end

    local fatigue = Actor.stats.dynamic.fatigue(self)
    local regenCap = snapshot.maximum
    local current = number(fatigue.current, 0.0)
    if regenCap <= 0.0 or current >= regenCap then
        return 0.0, snapshot.pointsPerSecond, 0.0, snapshot
    end

    -- OpenMW still performs native Morrowind *natural* flat-point Fatigue
    -- regeneration. Requiem corrects only that natural baseline to its owned
    -- percentage rate. Independent Restore Fatigue effects remain additive and
    -- are intentionally not folded into (or multiplied by) the x2 pipeline.
    -- Requiem owns the final rate by correcting that native result to a
    -- percentage-of-maximum rate each update.
    local baseReturn = number(core.getGMST('fFatigueReturnBase'), 2.5)
    local enduranceReturn = number(core.getGMST('fFatigueReturnMult'), 0.02)
    local nativeRate = baseReturn + enduranceReturn * endurance
    local targetRate = snapshot.pointsPerSecond
    local correctionRate = targetRate - nativeRate

    if math.abs(correctionRate) > EPSILON then
        fatigue.current = clamp(
            current + correctionRate * dt,
            0.0,
            regenCap
        )
    end

    return nativeRate, targetRate, correctionRate, snapshot
end

local function printSpellCostCapabilityStatus(intelligence)
    if spellCostWarningPrinted or self.type ~= Player then return end
    spellCostWarningPrinted = true

    local reduction = derived.intelligenceSpellCostReductionPercent(intelligence)
    local active = I.RequiemMagicCost ~= nil
    if requiemDebugEnabled() then print(string.format(
        '[Requiem:Derived:INT] INT %.1f => Spell Cost -%.1f%% | RequiemMagicCost=%s | applied to curated Requiem spells',
        intelligence, reduction, tostring(active)
    )) end
end

local function logBreakdownIfChanged(values, runtime)
    if self.type ~= Player then
        return
    end

    local signature = string.format(
        '%.2f/%.2f/%.2f/%.2f/%.2f/%.2f',
        values.strength,
        values.endurance,
        values.agility,
        values.speed,
        values.intelligence,
        values.willpower
    )
    if signature == lastAttributeSignature then
        return
    end
    lastAttributeSignature = signature

    local b = derived.getBreakdown(values)
    if requiemDebugEnabled() then print(string.format(
        '[Requiem:Derived] STR %.1f: melee +%.1f%% carry +%.1f => capacity %.1f (native %.1f, correction %+.1f) H2H +%.1f | END %.1f: disease +%.1f%% poison +%.1f%% fatigue regen +%.1f%% | AGI %.1f: short +%.1f%% ranged +%.1f%% | SPD %.1f: move +%.1f%% (active) | WIL %.1f: magicka regen +%.1f%% MR +%.1f%% | INT %.1f: spell cost -%.1f%% (active)',
        values.strength,
        b.strength.meleeDamagePercent,
        b.strength.carryBonus,
        runtime.targetCapacity,
        values.strength * number(core.getGMST('fEncumbranceStrMult'), 5.0),
        runtime.carryCorrection,
        b.strength.handToHandFlatBonus,
        values.endurance,
        b.endurance.diseaseResistancePercent,
        b.endurance.poisonResistancePercent,
        b.endurance.fatigueRegenPercent,
        values.agility,
        b.agility.shortBladeDamagePercent,
        b.agility.rangedDamagePercent,
        values.speed,
        b.speed.movementPercent,
        values.willpower,
        b.willpower.magickaRegenPercent,
        b.willpower.magicResistancePercent,
        values.intelligence,
        b.intelligence.spellCostReductionPercent
    )) end
end

local function collectBonuses()
    local bonuses = pure.get(self)
    if self.type == Player then
        -- v0.90b DEBUG ONLY: the integrated equipment/crafting test bootstraps
        -- deliberately put a huge catalogue into the player's inventory. Apply a
        -- direct carry bonus while the developer bootstrap is enabled instead of
        -- depending on a temporary ActiveSpell, so over-encumbrance cannot disable
        -- movement or Guard during unrelated tests.
        local testCfg = (balance.perks and balance.perks.weaponFocusTestBootstrap) or {}
        local marksmanTestCfg = (((balance.perks or {}).marksman or {}).testBootstrap or {})
        local debugCarryWeight = 0.0
        if testCfg.enabled == true then
            debugCarryWeight = debugCarryWeight
                + math.max(0.0, number(testCfg.debugCarryWeightBonus, 0.0))
        end
        if marksmanTestCfg.enabled == true then
            debugCarryWeight = debugCarryWeight
                + math.max(0.0, number(marksmanTestCfg.debugCarryWeightBonus, 0.0))
        end
        if debugCarryWeight > 0.0 then
            bonuses.carryWeight = math.max(0.0, number(bonuses.carryWeight, 0.0)) + debugCarryWeight
            bonuses.debugCarryWeight = debugCarryWeight
        end

        local perks = I.RequiemPerks
        if perks and type(perks.getArmorPassiveBonuses) == 'function' then
            local ok, perkBonuses = pcall(perks.getArmorPassiveBonuses)
            if ok and type(perkBonuses) == 'table' then
                bonuses.maxFatigue = math.max(0.0, number(bonuses.maxFatigue, 0.0))
                    + math.max(0.0, number(perkBonuses.maxFatigue, 0.0))
                bonuses.carryWeight = math.max(0.0, number(bonuses.carryWeight, 0.0))
                    + math.max(0.0, number(perkBonuses.carryWeight, 0.0))
                bonuses.armorPerkMaxFatigue = math.max(0.0, number(perkBonuses.maxFatigue, 0.0))
                bonuses.armorPerkCarryWeight = math.max(0.0, number(perkBonuses.carryWeight, 0.0))
            end
        end

        -- Alchemy mutation attributes are applied directly to STR/INT before
        -- this function runs. Only the mutation effects that are genuinely
        -- separate from attributes belong in the bonus pipeline here.
        if perks and type(perks.getAlchemyMutationBonuses) == 'function' then
            local ok, mutation = pcall(perks.getAlchemyMutationBonuses)
            if ok and type(mutation) == 'table' then
                bonuses.fatigueRegenerationPercent = math.max(0.0, number(bonuses.fatigueRegenerationPercent, 0.0))
                    + math.max(0.0, number(mutation.fatigueRegenerationPercent, 0.0))
                bonuses.mutationCommonDiseaseResistancePercent = math.max(0.0, number(mutation.commonDiseaseResistancePercent, 0.0))
                bonuses.mutationBlightDiseaseResistancePercent = math.max(0.0, number(mutation.blightDiseaseResistancePercent, 0.0))
                bonuses.mutationPoisonResistancePercent = math.max(0.0, number(mutation.poisonResistancePercent, 0.0))
                bonuses.mutationFatigueRegenerationPercent = math.max(0.0, number(mutation.fatigueRegenerationPercent, 0.0))
                bonuses.mutationStrength = math.max(0.0, number(mutation.strength, 0.0))
                bonuses.mutationIntelligence = math.max(0.0, number(mutation.intelligence, 0.0))
            end
        end
    end
    return bonuses
end

local function getCurrentBreakdown()
    local values = getAttributes()
    local b = derived.getBreakdown(values)
    local bonuses = collectBonuses()
    local encumbrancePerStrength = number(core.getGMST('fEncumbranceStrMult'), 5.0)
    local nativeCapacity = values.strength * encumbrancePerStrength
    local attributeCarry = b.strength.carryBonus
    local targetCapacity = b.strength.carryBaseCapacity + attributeCarry + bonuses.carryWeight
    local armorReduction = 0.0
    if self.type == Player then
        armorReduction = number(armorWeightModel.getInventoryTotals(self).totalCorrection, 0.0)
    end

    -- Expose TOTAL effective bonuses to the Character Sheet. Attribute-only and
    -- pure-magic components are retained alongside them for tooltips/debugging.
    b.strength.attributeMeleeDamagePercent = b.strength.meleeDamagePercent
    b.strength.pureMeleeDamagePercent = bonuses.meleeDamagePercent
    b.strength.meleeDamagePercent = b.strength.meleeDamagePercent + bonuses.meleeDamagePercent
    b.strength.attributeCarryBonus = attributeCarry
    b.strength.pureCarryBonus = bonuses.carryWeight - math.max(0.0, number(bonuses.armorPerkCarryWeight, 0.0))
    b.strength.perkCarryBonus = math.max(0.0, number(bonuses.armorPerkCarryWeight, 0.0))
    b.strength.carryBonus = attributeCarry + bonuses.carryWeight
    b.strength.carryCapacity = targetCapacity
    b.strength.attributeHandToHandFlatBonus = b.strength.handToHandFlatBonus
    b.strength.pureHandToHandFlatBonus = bonuses.handToHandDamage
    b.strength.handToHandFlatBonus = b.strength.handToHandFlatBonus + bonuses.handToHandDamage
    b.strength.nativeCapacity = nativeCapacity
    b.strength.armorWeightReduction = armorReduction
    b.strength.carryCorrection = targetCapacity - nativeCapacity + armorReduction
    b.strength.carryMechanicsImplemented = self.type == Player

    -- Read-only Character Sheet snapshots: getters must never mutate gameplay.
    local damageTaken = buildDamageTakenSnapshot()
    local reductions = damageTaken.effective or {}
    local defenses = {
        magic = resistanceSnapshot(EFFECT.ResistMagicka, EFFECT.WeaknessToMagicka, 'capMagic', 'postMagic', capCfg.magicResistancePercent or 90.0),
        fire = resistanceSnapshot(EFFECT.ResistFire, EFFECT.WeaknessToFire, 'capFire', 'postFire', capCfg.elementalResistancePercent or 90.0),
        frost = resistanceSnapshot(EFFECT.ResistFrost, EFFECT.WeaknessToFrost, 'capFrost', 'postFrost', capCfg.elementalResistancePercent or 90.0),
        shock = resistanceSnapshot(EFFECT.ResistShock, EFFECT.WeaknessToShock, 'capShock', 'postShock', capCfg.elementalResistancePercent or 90.0),
        poison = resistanceSnapshot(EFFECT.ResistPoison, EFFECT.WeaknessToPoison, 'capPoison', 'postPoison', capCfg.poisonResistancePercent or 100.0),
        diseaseCommon = resistanceSnapshot(EFFECT.ResistCommonDisease, EFFECT.WeaknessToCommonDisease, 'capDiseaseCommon', nil, capCfg.diseaseResistancePercent or 100.0),
        diseaseBlight = resistanceSnapshot(EFFECT.ResistBlightDisease, EFFECT.WeaknessToBlightDisease, 'capDiseaseBlight', nil, capCfg.diseaseResistancePercent or 100.0),
        spellAbsorption = spellAbsorptionSnapshot(),
    }
    postCapReductionSnapshot(defenses.magic, reductions.magic)
    postCapReductionSnapshot(defenses.fire, reductions.fire)
    postCapReductionSnapshot(defenses.frost, reductions.frost)
    postCapReductionSnapshot(defenses.shock, reductions.shock)
    postCapReductionSnapshot(defenses.poison, reductions.poison)

    b.endurance.attributeDiseaseResistancePercent = b.endurance.diseaseResistancePercent
    b.endurance.attributePoisonResistancePercent = b.endurance.poisonResistancePercent
    b.endurance.attributeFatigueRegenPercent = b.endurance.fatigueRegenPercent
    b.endurance.pureFatigueRegenPercent = bonuses.fatigueRegenerationPercent
    b.endurance.mutationDiseaseResistancePercent = math.max(0.0, number(bonuses.mutationCommonDiseaseResistancePercent, 0.0))
    b.endurance.mutationBlightDiseaseResistancePercent = math.max(0.0, number(bonuses.mutationBlightDiseaseResistancePercent, 0.0))
    b.endurance.mutationPoisonResistancePercent = math.max(0.0, number(bonuses.mutationPoisonResistancePercent, 0.0))
    b.endurance.mutationFatigueRegenPercent = math.max(0.0, number(bonuses.mutationFatigueRegenerationPercent, 0.0))
    b.endurance.diseaseResistancePercent = defenses.diseaseCommon.effective
    b.endurance.blightDiseaseResistancePercent = defenses.diseaseBlight.effective
    b.endurance.poisonResistancePercent = defenses.poison.effective
    b.endurance.fatigueRegenPercent = b.endurance.fatigueRegenPercent + bonuses.fatigueRegenerationPercent

    b.agility.attributeShortBladeDamagePercent = b.agility.shortBladeDamagePercent
    b.agility.pureShortBladeDamagePercent = bonuses.shortBladeDamagePercent
    b.agility.shortBladeDamagePercent = b.agility.shortBladeDamagePercent + bonuses.shortBladeDamagePercent
    b.agility.attributeRangedDamagePercent = b.agility.rangedDamagePercent
    b.agility.pureRangedDamagePercent = bonuses.rangedDamagePercent
    b.agility.rangedDamagePercent = b.agility.rangedDamagePercent + bonuses.rangedDamagePercent

    local movement = I.RequiemMovement and I.RequiemMovement.getBreakdown and I.RequiemMovement.getBreakdown() or nil
    b.speed.attributeMovementPercent = b.speed.movementPercent
    b.speed.pureMovementPercent = bonuses.movementSpeedPercent
    b.speed.movementPercent = movement and number(movement.speedBonusPercent, b.speed.movementPercent + bonuses.movementSpeedPercent)
        or (b.speed.movementPercent + bonuses.movementSpeedPercent)
    b.speed.implemented = I.RequiemMovement ~= nil

    b.willpower.attributeMagickaRegenPercent = b.willpower.magickaRegenPercent
    b.willpower.pureMagickaRegenPercent = bonuses.magickaRegenerationPercent
    b.willpower.magickaRegenPercent = b.willpower.magickaRegenPercent + bonuses.magickaRegenerationPercent
    b.willpower.attributeMagicResistancePercent = b.willpower.magicResistancePercent
    b.willpower.magicResistancePercent = defenses.magic.effective
    b.willpower.elementalResistanceFromMagicPercent = rawPositiveEffectMagnitude(EFFECT.ResistMagicka, 'capMagic', 'postMagic')

    b.intelligence.implemented = I.RequiemMagicCost ~= nil
    local fatigueBonusPercent = b.endurance.fatigueRegenPercent
    local fatigueSnapshot = fatigueRegenSnapshot(values.endurance, bonuses)

    b.runtime = {
        movement = movement,
        defenses = defenses,
        damageTaken = damageTaken,
        regeneration = {
            fatigueBonusPercent = fatigueBonusPercent,
            fatigueBasePercentPerSecond = fatigueSnapshot.basePercentPerSecond,
            fatigueCombatPercentPerSecond = fatigueSnapshot.combatPercentPerSecond,
            resourceMultiplier = fatigueSnapshot.resourceMultiplier,
            fatiguePercentPerSecond = fatigueSnapshot.finalPercentPerSecond,
            fatiguePointsPerSecond = fatigueSnapshot.pointsPerSecond,
        },
        pureBonuses = bonuses,
        maxResources = {
            health = math.max(0.0, number(Actor.stats.dynamic.health(self).base, 0.0) + number(Actor.stats.dynamic.health(self).modifier, 0.0)),
            magicka = math.max(0.0, number(Actor.stats.dynamic.magicka(self).base, 0.0) + number(Actor.stats.dynamic.magicka(self).modifier, 0.0)),
            fatigue = math.max(0.0, number(Actor.stats.dynamic.fatigue(self).base, 0.0) + number(Actor.stats.dynamic.fatigue(self).modifier, 0.0)),
        },
        appliedEffects = {
            feather = applied.feather,
            burden = applied.burden,
            diseaseCommon = applied.diseaseCommon,
            diseaseBlight = applied.diseaseBlight,
            poison = applied.poison,
            magic = applied.magic,
            magicFire = applied.magicFire,
            magicFrost = applied.magicFrost,
            magicShock = applied.magicShock,
            capDiseaseCommon = applied.capDiseaseCommon,
            capDiseaseBlight = applied.capDiseaseBlight,
            capPoison = applied.capPoison,
            capMagic = applied.capMagic,
            capFire = applied.capFire,
            capFrost = applied.capFrost,
            capShock = applied.capShock,
            postMagic = applied.postMagic,
            postFire = applied.postFire,
            postFrost = applied.postFrost,
            postShock = applied.postShock,
            postPoison = applied.postPoison,
            spellAbsorptionOwned = applied.spellAbsorptionOwned,
        },
        ownedResourceModifier = {
            health = ownedResourceModifier.health,
            magicka = ownedResourceModifier.magicka,
            fatigue = ownedResourceModifier.fatigue,
        },
        ownedAttributeModifier = {
            strength = ownedAttributeModifier.strength,
            intelligence = ownedAttributeModifier.intelligence,
        },
        intelligenceSpellCostImplemented = I.RequiemMagicCost ~= nil,
    }
    return b
end

local function updateDerived(elapsed)
    if not actorRelevant() then
        return
    end

    applyAlchemyMutationAttributes()
    local values = getAttributes()
    local bonuses = collectBonuses()
    local maxResources = applyPureMaximumResources(bonuses)
    local targetCapacity, carryCorrection, armorWeightReduction = applyCarryReplacement(values.strength, bonuses)
    local disease, poison, magic, rawMagic, defenses, damageTaken = applyResistances(values.endurance, values.willpower, bonuses)
    local nativeFatigueRate, targetFatigueRate, fatigueCorrection =
        applyFatigueRegenCorrection(values.endurance, bonuses, elapsed)

    printSpellCostCapabilityStatus(values.intelligence)
    logBreakdownIfChanged(values, {
        targetCapacity = targetCapacity,
        carryCorrection = carryCorrection,
        armorWeightReduction = armorWeightReduction,
        disease = disease,
        poison = poison,
        magic = magic,
        totalMagic = rawMagic,
        defenses = defenses,
        damageTaken = damageTaken,
        maxResources = maxResources,
        nativeFatigueRate = nativeFatigueRate,
        targetFatigueRate = targetFatigueRate,
        fatigueCorrection = fatigueCorrection,
    })
end

local function onUpdate(dt)
    dt = math.max(0.0, number(dt, 0.0))

    accumulatedDt = accumulatedDt + dt
    if accumulatedDt < UPDATE_INTERVAL then
        return
    end

    local elapsed = accumulatedDt
    accumulatedDt = 0.0
    updateDerived(elapsed)
end

local function onSave()
    return {
        applied = applied,
        ownedResourceModifier = ownedResourceModifier,
        ownedAttributeModifier = ownedAttributeModifier,
    }
end

local function onLoad(data)
    if type(data) == 'table' and type(data.applied) == 'table' then
        for key, value in pairs(applied) do
            if data.applied[key] ~= nil then
                applied[key] = number(data.applied[key], value)
            end
        end
    end
    if type(data) == 'table' and type(data.ownedResourceModifier) == 'table' then
        for key, value in pairs(ownedResourceModifier) do
            if data.ownedResourceModifier[key] ~= nil then
                ownedResourceModifier[key] = number(data.ownedResourceModifier[key], value)
            end
        end
    end
    if type(data) == 'table' and type(data.ownedAttributeModifier) == 'table' then
        for key, value in pairs(ownedAttributeModifier) do
            if data.ownedAttributeModifier[key] ~= nil then
                ownedAttributeModifier[key] = number(data.ownedAttributeModifier[key], value)
            end
        end
    end
end

return {
    interfaceName = 'RequiemDerivedAttributes',
    interface = {
        version = 2,
        getBreakdown = getCurrentBreakdown,
        getMovementControlScale = function() return 1.0 end, -- legacy interface shim
        intelligenceSpellCostImplemented = true,
    },
    engineHandlers = {
        onUpdate = onUpdate,
        onSave = onSave,
        onLoad = onLoad,
    },
}
