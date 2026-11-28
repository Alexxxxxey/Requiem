-- Morrowind Requiem v0.61a
-- Pure derived-attribute math. No actor/world mutation belongs here.

local balance = require('scripts.Requiem.balance_config')
local cfg = balance.derivedAttributes

local M = {}

local function clampMinZero(value)
    return math.max(0.0, tonumber(value) or 0.0)
end

local function equivalent(attribute)
    return (tonumber(attribute) or 0.0) * cfg.equivalentPerAttribute
        + cfg.equivalentOffset
end

-- v0.61a: every derived bonus has its own explicit threshold.
-- At/below that threshold the bonus is exactly zero. Above it:
--   bonus = anchorBonus * sqrt((attribute-threshold)/(anchor-threshold))
-- The shared anchor remains Attribute 80, preserving every accepted v0.60b
-- target at 80 while allowing secondary bonuses to unlock at 35/40/45.
local function rootBonus(attribute, threshold, anchorBonus)
    local value = tonumber(attribute) or 0.0
    threshold = tonumber(threshold) or 30.0
    local anchor = tonumber(cfg.sharedRootAnchorAttribute) or 80.0
    local span = anchor - threshold

    if value <= threshold or span <= 0.0 then
        return 0.0
    end

    local progress = (value - threshold) / span
    return clampMinZero(anchorBonus) * math.sqrt(math.max(0.0, progress))
end

local function percentMultiplier(percent)
    return 1.0 + clampMinZero(percent) / 100.0
end

function M.equivalent(attribute)
    return equivalent(attribute)
end

function M.strengthMeleeBonusPercent(strength)
    return rootBonus(strength, cfg.strength.meleeDamageThresholdAttribute, cfg.strength.meleeDamagePercentAtAnchor)
end

function M.strengthMeleeMultiplier(strength)
    return percentMultiplier(M.strengthMeleeBonusPercent(strength))
end

function M.strengthCarryBonus(strength)
    return rootBonus(strength, cfg.strength.carryBonusThresholdAttribute, cfg.strength.carryBonusAtAnchor)
end

function M.strengthCarryCapacity(strength)
    return (tonumber(cfg.strength.carryBaseCapacity) or 150.0)
        + M.strengthCarryBonus(strength)
end

function M.strengthHandToHandFlatBonus(strength)
    return rootBonus(strength, cfg.strength.handToHandThresholdAttribute, cfg.strength.handToHandFlatBonusAtAnchor)
end

function M.enduranceDiseaseResistancePercent(endurance)
    return rootBonus(endurance, cfg.endurance.diseaseResistanceThresholdAttribute, cfg.endurance.diseaseResistancePercentAtAnchor)
end

function M.endurancePoisonResistancePercent(endurance)
    return rootBonus(endurance, cfg.endurance.poisonResistanceThresholdAttribute, cfg.endurance.poisonResistancePercentAtAnchor)
end

function M.enduranceFatigueRegenBonusPercent(endurance)
    return rootBonus(endurance, cfg.endurance.fatigueRegenThresholdAttribute, cfg.endurance.fatigueRegenPercentAtAnchor)
end

function M.agilityShortBladeBonusPercent(agility)
    return rootBonus(agility, cfg.agility.shortBladeDamageThresholdAttribute, cfg.agility.shortBladeDamagePercentAtAnchor)
end

function M.agilityShortBladeMultiplier(agility)
    return percentMultiplier(M.agilityShortBladeBonusPercent(agility))
end

function M.agilityRangedBonusPercent(agility)
    return rootBonus(agility, cfg.agility.rangedDamageThresholdAttribute, cfg.agility.rangedDamagePercentAtAnchor)
end

function M.agilityRangedMultiplier(agility)
    return percentMultiplier(M.agilityRangedBonusPercent(agility))
end

function M.speedMovementBonusPercent(speed)
    return rootBonus(speed, cfg.speed.movementThresholdAttribute, cfg.speed.movementPercentAtAnchor)
end

function M.speedMovementMultiplier(speed)
    return percentMultiplier(M.speedMovementBonusPercent(speed))
end

function M.willpowerMagickaRegenBonusPercent(willpower)
    return rootBonus(willpower, cfg.willpower.magickaRegenThresholdAttribute, cfg.willpower.magickaRegenPercentAtAnchor)
end

function M.willpowerMagicResistancePercent(willpower)
    return rootBonus(willpower, cfg.willpower.magicResistanceThresholdAttribute, cfg.willpower.magicResistancePercentAtAnchor)
end

function M.intelligenceSpellCostReductionPercent(intelligence)
    return rootBonus(intelligence, cfg.intelligence.spellCostReductionThresholdAttribute, cfg.intelligence.spellCostReductionPercentAtAnchor)
end

function M.intelligenceSpellCostMultiplier(intelligence)
    local reduction = M.intelligenceSpellCostReductionPercent(intelligence)
    return math.max(0.0, 1.0 - reduction / 100.0)
end

function M.personalityDispositionBonus(personality)
    return rootBonus(personality, cfg.personality.dispositionThresholdAttribute,
        cfg.personality.dispositionPointsAtAnchor)
end

-- Native disposition and activeEffects.modify use whole points. Apply and
-- present the same rounded contribution, without a fractional ownership debt.
function M.personalityDispositionPoints(personality)
    return math.floor(M.personalityDispositionBonus(personality) + 0.5)
end

function M.getBreakdown(values)
    values = values or {}
    local str = tonumber(values.strength) or 0.0
    local endurance = tonumber(values.endurance) or 0.0
    local agi = tonumber(values.agility) or 0.0
    local speed = tonumber(values.speed) or 0.0
    local wil = tonumber(values.willpower) or 0.0
    local int = tonumber(values.intelligence) or 0.0
    local per = tonumber(values.personality) or 0.0

    return {
        personality = {
            value = per,
            rawDispositionBonus = M.personalityDispositionBonus(per),
            dispositionBonus = M.personalityDispositionPoints(per),
        },
        strength = {
            value = str,
            equivalent = equivalent(str),
            meleeDamagePercent = M.strengthMeleeBonusPercent(str),
            carryBaseCapacity = tonumber(cfg.strength.carryBaseCapacity) or 150.0,
            carryBonus = M.strengthCarryBonus(str),
            carryCapacity = M.strengthCarryCapacity(str),
            handToHandFlatBonus = M.strengthHandToHandFlatBonus(str),
        },
        endurance = {
            value = endurance,
            equivalent = equivalent(endurance),
            diseaseResistancePercent = M.enduranceDiseaseResistancePercent(endurance),
            poisonResistancePercent = M.endurancePoisonResistancePercent(endurance),
            fatigueRegenPercent = M.enduranceFatigueRegenBonusPercent(endurance),
        },
        agility = {
            value = agi,
            equivalent = equivalent(agi),
            shortBladeDamagePercent = M.agilityShortBladeBonusPercent(agi),
            rangedDamagePercent = M.agilityRangedBonusPercent(agi),
        },
        speed = {
            value = speed,
            equivalent = equivalent(speed),
            movementPercent = M.speedMovementBonusPercent(speed),
        },
        willpower = {
            value = wil,
            equivalent = equivalent(wil),
            magickaRegenPercent = M.willpowerMagickaRegenBonusPercent(wil),
            magicResistancePercent = M.willpowerMagicResistancePercent(wil),
        },
        intelligence = {
            value = int,
            equivalent = equivalent(int),
            spellCostReductionPercent = M.intelligenceSpellCostReductionPercent(int),
        },
    }
end

return M
