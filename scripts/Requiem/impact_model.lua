---@omw-context local
-- Morrowind Requiem v0.96z75a
-- Weapon/attack-data-inspired stagger model + armor/training Impact Resistance.

local types = require('openmw.types')
local I = require('openmw.interfaces')
local balance = require('scripts.Requiem.balance_config')
local armorWeightModel = require('scripts.Requiem.armor_weight')

local Actor = types.Actor
local Armor = types.Armor
local Creature = types.Creature
local NPC = types.NPC
local Player = types.Player
local Weapon = types.Weapon
local cfg = ((balance.combat or {}).impact or {})

local M = {}

local function number(value, fallback)
    value = tonumber(value)
    if value == nil then return fallback or 0.0 end
    return value
end

local function clamp(value, low, high)
    return math.max(low, math.min(high, value))
end

local function dynamicMaximum(stat)
    if not stat then return 0.0 end
    return math.max(0.0, number(stat.base, 0.0) + number(stat.modifier, 0.0))
end

local function fatigueData(actor)
    if not actor then return 1.0, 1.0 end
    local ok, fatigue = pcall(Actor.stats.dynamic.fatigue, actor)
    if not ok or not fatigue then return 1.0, 1.0 end
    local maximum = dynamicMaximum(fatigue)
    local ratio = maximum > 0.0
        and clamp(number(fatigue.current, 0.0) / maximum, 0.0, 1.0)
        or 0.0
    local atZero = math.max(1.0, number(cfg.fatigueVulnerabilityAtZero, 1.50))
    return 1.0 + (1.0 - ratio) * (atZero - 1.0), ratio
end


function M.getAttackerExhaustion(attack)
    local staminaCfg = (balance.combat or {}).attackStamina or {}
    local threshold = clamp(number(staminaCfg.impactMinimumFatigueRatio, 0.10), 0.0, 1.0)
    local attacker = attack and attack.attacker or nil
    if not attacker or not Actor.objectIsInstance(attacker) then
        return false, 1.0, threshold
    end

    local ok, fatigue = pcall(Actor.stats.dynamic.fatigue, attacker)
    if not ok or not fatigue then return false, 1.0, threshold end
    local maximum = dynamicMaximum(fatigue)
    if maximum <= 0.0 then return true, 0.0, threshold end
    local ratio = clamp(number(fatigue.current, 0.0) / maximum, 0.0, 1.0)
    return ratio <= threshold, ratio, threshold
end

local function bodySizeFactor(actor)
    local reference = math.max(1.0, number(cfg.referenceBodyBoundsVolume, 55454.0))
    if not actor then return 1.0, reference end
    local ok, bounds = pcall(Actor.getPathfindingAgentBounds, actor)
    if not ok or type(bounds) ~= 'table' or not bounds.halfExtents then
        return 1.0, reference
    end
    local h = bounds.halfExtents
    local volume = math.abs(number(h.x, 0.0) * number(h.y, 0.0) * number(h.z, 0.0))
    if volume <= 0.001 then return 1.0, reference end
    return clamp(
        volume / reference,
        number(cfg.minimumBodySizeFactor, 0.45),
        number(cfg.maximumBodySizeFactor, 6.00)
    ), volume
end


local IMPACT_BODY_SLOTS = {
    [Actor.EQUIPMENT_SLOT.Helmet] = true,
    [Actor.EQUIPMENT_SLOT.Cuirass] = true,
    [Actor.EQUIPMENT_SLOT.Greaves] = true,
    [Actor.EQUIPMENT_SLOT.Boots] = true,
    [Actor.EQUIPMENT_SLOT.LeftPauldron] = true,
    [Actor.EQUIPMENT_SLOT.RightPauldron] = true,
    [Actor.EQUIPMENT_SLOT.LeftGauntlet] = true,
    [Actor.EQUIPMENT_SLOT.RightGauntlet] = true,
}

local function getBodyArmorClassTotals(actor)
    local result = {
        lightarmor = { count = 0, rawWeight = 0.0 },
        mediumarmor = { count = 0, rawWeight = 0.0 },
        heavyarmor = { count = 0, rawWeight = 0.0 },
    }
    local ok, equipment = pcall(Actor.getEquipment, actor)
    if not ok or type(equipment) ~= 'table' then return result end
    local seen = {}
    for slot, item in pairs(equipment) do
        if IMPACT_BODY_SLOTS[slot] and item and not seen[item] and Armor.objectIsInstance(item) then
            seen[item] = true
            local b = armorWeightModel.getItemBreakdown(actor, item, false)
            local bucket = result[tostring(b.skillId or '')]
            if bucket then
                bucket.count = bucket.count + 1
                bucket.rawWeight = bucket.rawWeight + math.max(0.0, number(b.rawWeight, 0.0))
            end
        end
    end
    return result
end

local function skillValue(actor, skillId)
    if not actor or not NPC.objectIsInstance(actor) then return 0.0 end
    if Player.objectIsInstance(actor) then
        local leveling = I.RequiemLeveling
        if leveling and type(leveling.getSkillBase) == 'function' then
            local virtualId = skillId == 'lightarmor' and 'evasion' or 'armor'
            local ok, value = pcall(leveling.getSkillBase, virtualId)
            if ok and value ~= nil then return clamp(number(value, 0.0), 0.0, 100.0) end
        end
    end
    local getter = NPC.stats and NPC.stats.skills and NPC.stats.skills[skillId]
    if not getter then return 0.0 end
    local ok, stat = pcall(getter, actor)
    if not ok or not stat then return 0.0 end
    return clamp(number(stat.modified, number(stat.base, 0.0)), 0.0, 100.0)
end

local function playerTrainingPerkAllows(actor, classId)
    if not actor or not Player.objectIsInstance(actor) then return true end
    local perks = I.RequiemPerks
    if not perks or type(perks.isActive) ~= 'function' then return false end
    local perkId = classId == 'lightarmor'
        and 'requiem.evasion.agility'
        or 'requiem.armor.conditioning'
    local ok, value = pcall(perks.isActive, perkId)
    return ok and value == true
end

local function juggernautQualified(actor)
    if not actor or not Player.objectIsInstance(actor) then return false end
    local perks = I.RequiemPerks
    if not perks or type(perks.getJuggernautSetStatus) ~= 'function' then return false end
    local ok, status = pcall(perks.getJuggernautSetStatus)
    return ok and type(status) == 'table' and status.owned == true and status.qualified == true
end

local function sneakAcrobaticsKnockdownMultiplier(actor)
    if not actor or not Player.objectIsInstance(actor) then return 1.0 end
    local perks = I.RequiemPerks
    if not perks or type(perks.sneakAcrobaticsKnockdownChanceMultiplier) ~= 'function' then return 1.0 end
    local ok, value = pcall(perks.sneakAcrobaticsKnockdownChanceMultiplier)
    if not ok then return 1.0 end
    return clamp(number(value, 1.0), 0.0, 1.0)
end

function M.calculateImpactResistance(actor)
    local rcfg = cfg.impactResistance or {}
    local totals = getBodyArmorClassTotals(actor)

    local slots = math.max(1.0, number(rcfg.armoredBodySlots, 8.0))
    local coverageCfg = rcfg.fullSetCoverageResistance or {}
    local massWeights = rcfg.classMassWeights or {}
    local trainingWeights = rcfg.classTrainingWeights or {}
    local coverageResistance = 0.0
    local weightedMass = 0.0
    local weightedTraining = 0.0
    local pieceCount = 0

    for _, classId in ipairs({ 'lightarmor', 'mediumarmor', 'heavyarmor' }) do
        local bucket = totals[classId] or {}
        local count = math.max(0.0, number(bucket.count, 0.0))
        local rawWeight = math.max(0.0, number(bucket.rawWeight, 0.0))
        pieceCount = pieceCount + count
        coverageResistance = coverageResistance
            + clamp(count / slots, 0.0, 1.0) * math.max(0.0, number(coverageCfg[classId], 0.0))
        weightedMass = weightedMass + rawWeight * math.max(0.0, number(massWeights[classId], 0.0))

        local tWeight = clamp(count / slots, 0.0, 1.0) * math.max(0.0, number(trainingWeights[classId], 0.0))
        if tWeight > 0.0 and playerTrainingPerkAllows(actor, classId) then
            weightedTraining = weightedTraining + tWeight * (skillValue(actor, classId) / 100.0)
        end
    end

    local massReference = math.max(1.0, number(rcfg.referenceWeightedArmorMass, 100.0))
    local massResistance = clamp(weightedMass / massReference, 0.0, 1.0)
        * math.max(0.0, number(rcfg.maximumMassResistance, 0.20))

    -- Coverage already controls how much of the body is trained. Do not normalize
    -- by totalTrainingWeight or a single heavy piece would receive full training.
    -- Player skill training is perk-gated: Agility unlocks Evasion training for
    -- Light Armor, Conditioning unlocks Armor training for Medium/Heavy. NPCs
    -- keep native-skill training because they do not use the player perk tree.
    local trainingResistance = clamp(weightedTraining, 0.0, 1.0)
        * math.max(0.0, number(rcfg.maximumTrainingResistance, 0.20))

    -- v0.96z80a: Alchemical Stability is one more source in the existing
    -- Impact Resistance pipeline, not a separate poise mechanic.
    local externalResistance = 0.0
    local okEffects, activeEffects = pcall(Actor.activeEffects, actor)
    if okEffects and activeEffects then
        local okEffect, effect = pcall(activeEffects.getEffect, activeEffects, 'requiem_fortify_impact_resistance')
        if okEffect and effect then externalResistance = math.max(0.0, number(effect.magnitude, 0.0)) / 100.0 end
    end

    local total = clamp(
        coverageResistance + massResistance + trainingResistance + externalResistance,
        0.0,
        math.max(0.0, number(rcfg.maximum, 0.75))
    )

    local juggernaut = juggernautQualified(actor)
    return {
        resistance = total,
        chanceMultiplier = math.max(0.0, 1.0 - total),
        coverageResistance = coverageResistance,
        massResistance = massResistance,
        trainingResistance = trainingResistance,
        externalResistance = externalResistance,
        weightedArmorMass = weightedMass,
        armoredPieces = pieceCount,
        juggernaut = juggernaut,
    }
end

local function targetSizeMultiplier(actor)
    local size = bodySizeFactor(actor)
    local exponent = math.max(0.0, number(cfg.staggerTargetSizeExponent, 0.30))
    return clamp(
        size ^ (-exponent),
        number(cfg.staggerTargetSizeMultiplierMin, 0.55),
        number(cfg.staggerTargetSizeMultiplierMax, 1.25)
    ), size
end

local function weaponKey(attack, info)
    if type(info) == 'table' and type(info.weaponSubtype) == 'string'
        and info.weaponSubtype ~= '' and info.weaponSubtype ~= 'unknown'
    then
        return info.weaponSubtype
    end

    if type(info) == 'table' then
        local cls = string.lower(tostring(info.weaponClass or ''))
        if cls:find('crossbow', 1, true) then return 'crossbow' end
        if cls:find('bow', 1, true) then return 'bow' end
        if cls:find('thrown', 1, true) then return 'thrown' end
        if cls:find('creature', 1, true) then return 'creature' end
        if cls:find('unarmed', 1, true) then return 'unarmed' end
        if cls:find('blunt2hwide', 1, true) or cls:find('staff', 1, true) then return 'staff_2h' end
    end

    if attack and attack.attacker and Creature.objectIsInstance(attack.attacker) then
        return 'creature'
    end
    if not attack or not attack.weapon then return 'unarmed' end
    if not Weapon.objectIsInstance(attack.weapon) then return 'unknown' end

    local ok, record = pcall(Weapon.record, attack.weapon)
    if not ok or not record then return 'unknown' end
    if record.type == Weapon.TYPE.MarksmanBow then return 'bow' end
    if record.type == Weapon.TYPE.MarksmanCrossbow then return 'crossbow' end
    if record.type == Weapon.TYPE.MarksmanThrown then return 'thrown' end
    return 'unknown'
end

local function attackMode(attack, info)
    if attack and attack.sourceType == I.Combat.ATTACK_SOURCE_TYPES.Ranged then
        return 'RANGED', 1.0
    end
    local mode = type(info) == 'table' and tostring(info.attackMode or '') or ''
    local power = mode == 'POWER'
    if mode == '' and attack then
        power = number(attack.strength, 0.0) >= 0.75
    end
    if power then
        return 'POWER', math.max(0.0, number(cfg.staggerPowerAttackMultiplier, 1.35))
    end
    return 'NORMAL', math.max(0.0, number(cfg.staggerNormalAttackMultiplier, 0.65))
end

function M.calculateOrdinaryStagger(victim, attack, info, finalHealthDamage, maxHealth)
    finalHealthDamage = math.max(0.0, number(finalHealthDamage, 0.0))
    maxHealth = math.max(0.0, number(maxHealth, 0.0))
    if finalHealthDamage <= 0.0 or maxHealth <= 0.0 then
        return { chance = 0.0, impactPercent = 0.0, weaponKey = 'none', weaponRating = 0.0,
            mode = 'NONE', modeMultiplier = 0.0, impactMultiplier = 0.0,
            fatigueMultiplier = 1.0, fatigueRatio = 1.0, sizeMultiplier = 1.0, sizeFactor = 1.0 }
    end

    local ratings = cfg.staggerWeaponRatings or {}
    local key = weaponKey(attack, info)
    local rating = math.max(0.0, number(ratings[key], number(ratings.unknown, 1.0)))
    local mode, modeMultiplier = attackMode(attack, info)
    local impactPercent = finalHealthDamage / maxHealth * 100.0
    local referenceImpact = math.max(0.01, number(cfg.staggerReferenceImpactPercent, 10.0))
    local impactMultiplier = clamp(
        impactPercent / referenceImpact,
        number(cfg.staggerImpactMultiplierMin, 0.50),
        number(cfg.staggerImpactMultiplierMax, 1.50)
    )
    local fatigueMultiplier, fatigueRatio = fatigueData(victim)
    local sizeMultiplier, sizeFactor = targetSizeMultiplier(victim)
    local resistance = M.calculateImpactResistance(victim)

    local chance = number(cfg.staggerBaseChancePercent, 30.0)
        * rating * modeMultiplier * impactMultiplier * fatigueMultiplier * sizeMultiplier
        * resistance.chanceMultiplier
    chance = clamp(chance, 0.0, number(cfg.staggerChanceMaxPercent, 90.0))

    return {
        chance = chance,
        impactPercent = impactPercent,
        weaponKey = key,
        weaponRating = rating,
        mode = mode,
        modeMultiplier = modeMultiplier,
        impactMultiplier = impactMultiplier,
        fatigueMultiplier = fatigueMultiplier,
        fatigueRatio = fatigueRatio,
        sizeMultiplier = sizeMultiplier,
        sizeFactor = sizeFactor,
        impactResistance = resistance.resistance,
        impactResistanceMultiplier = resistance.chanceMultiplier,
        impactResistanceData = resistance,
    }
end

function M.calculateSpecialKnockdown(victim, attacker)
    local victimSize, victimVolume = bodySizeFactor(victim)
    local attackerSize, attackerVolume = bodySizeFactor(attacker)
    local ratio = victimSize / math.max(0.001, attackerSize)
    local maximum = math.max(1.0, number(cfg.specialKnockdownMaxTargetBodySizeRatio, 2.50))
    local rcfg = cfg.impactResistance or {}
    local resistance = M.calculateImpactResistance(victim)

    if ratio > maximum then
        return {
            allowed = false,
            chance = 0.0,
            targetSizeFactor = victimSize,
            attackerSizeFactor = attackerSize,
            sizeRatio = ratio,
            maximumRatio = maximum,
            targetVolume = victimVolume,
            attackerVolume = attackerVolume,
            sizeMultiplier = 0.0,
            impactResistance = resistance.resistance,
            effectiveKnockdownResistance = 1.0,
            juggernaut = resistance.juggernaut,
            acrobaticsKnockdownMultiplier = sneakAcrobaticsKnockdownMultiplier(victim),
        }
    end

    local exponent = math.max(0.0, number(rcfg.specialKnockdownSizeExponent, 0.50))
    local sizeMultiplier = clamp(
        ratio ^ (-exponent),
        number(rcfg.specialKnockdownSizeMultiplierMin, 0.55),
        number(rcfg.specialKnockdownSizeMultiplierMax, 1.10)
    )
    local knockRes = resistance.resistance * math.max(0.0, number(rcfg.specialKnockdownResistanceScale, 1.0))
    if resistance.juggernaut then
        knockRes = knockRes + math.max(0.0, number(rcfg.juggernautSpecialKnockdownResistanceBonus, 0.20))
    end
    knockRes = clamp(knockRes, 0.0, number(rcfg.specialKnockdownResistanceCap, 0.90))
    local baseChance = math.max(0.0, number(rcfg.specialKnockdownBaseChancePercent, 100.0))
    local minChance = math.max(0.0, number(rcfg.specialKnockdownChanceMinimumPercent, 10.0))
    local chanceBeforeAcrobatics = clamp(baseChance * (1.0 - knockRes) * sizeMultiplier, minChance, 100.0)
    local acrobaticsMultiplier = sneakAcrobaticsKnockdownMultiplier(victim)
    local chance = clamp(chanceBeforeAcrobatics * acrobaticsMultiplier, 0.0, 100.0)

    return {
        allowed = true,
        chance = chance,
        chanceBeforeAcrobatics = chanceBeforeAcrobatics,
        acrobaticsKnockdownMultiplier = acrobaticsMultiplier,
        targetSizeFactor = victimSize,
        attackerSizeFactor = attackerSize,
        sizeRatio = ratio,
        maximumRatio = maximum,
        targetVolume = victimVolume,
        attackerVolume = attackerVolume,
        sizeMultiplier = sizeMultiplier,
        impactResistance = resistance.resistance,
        effectiveKnockdownResistance = knockRes,
        juggernaut = resistance.juggernaut,
        resistanceData = resistance,
    }
end

return M
