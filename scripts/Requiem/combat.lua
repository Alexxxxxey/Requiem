-- Morrowind Requiem v0.96z43
-- v0.47n: fixes record-only armor previews on OpenMW 0.51/API 129.
--
-- Armor rework + compressed melee/ranged damage + explicit-source combat effects.
--
-- BALANCE BASELINE:
--   OpenMW Difficulty = 0
--
-- v0.63g PHYSICAL CONTACT AUTHORITY:
--   OpenMW still performs the real melee reach / projectile collision test, but
--   the secondary Morrowind RPG hit roll is neutralized by combat_accuracy.lua.
--   A physical contact therefore reaches the normal successful-hit pipeline.
--
--   Requiem then owns a separate explicit Avoidance layer. Its baseline is 0%;
--   only named Requiem effects/perks/spells may add a chance to avoid a contact.
--   Raw Weapon Skill / AGI / Luck / Fatigue / Sanctuary never become hidden
--   accuracy/evasion coefficients again.
--
-- v0.67: Armor Penetration is explicit-source-only; raw Weapon Skill grants none.
-- Melee weapon profiles only choose the one penetrating attack direction.
-- Weapon-focus perks + generic One-/Two-Handed magic effects provide the AP.
-- Standard melee attacks use 50% AP; Power Attacks use 100%, like Requiem.
-- v0.63g: legacy failed-roll Rescue/Glancing conversion is disabled.
--
-- Debug logging is ON by default in v0.9 test builds.
--
-- v0.6 core:
--   1) Armor DR cap is applied BEFORE penetration:
--        BaseDR  = clamp(AR * 0.005, 0, 0.80)
--        FinalDR = BaseDR * (1 - FinalPen)
--      This preserves weapon-role differences even against extremely high AR.
--
--   2) Melee weapon family/handedness selects exactly one penetrating direction.
--      The weapon itself grants 0 AP; explicit perks/effects provide the value.
--
--   3) v0.63g raw Weapon Skill no longer changes Requiem damage/AP/Fatigue/accuracy.
--      Skill remains progression + a perk requirement only for Requiem formulas.
--
--   4) Melee AP follows Requiem's discrete attack rule:
--        Normal Attack = 50% of explicit AP; Power Attack = 100%.
--
--   5) Failed melee attacks are logged in debug mode, but v0.6 does NOT convert them
--      to damage. This intentionally avoids duplicating N'Garde's optional Glancing
--      Blows system when both mods are installed.
--
-- v0.5 melee raw-damage normalization is preserved unchanged.
--
-- IMPORTANT:
--   * Melee weapon material affects raw damage only mildly.
--   * Melee weapon material DOES NOT affect Armor Penetration.
--   * Armor material has no extra resistance matrix.
--   * Ranged/ammunition penetration is implemented in v0.9.
--   * v0.63g neutralizes the vanilla/OpenMW secondary physical hit roll.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local I = require('openmw.interfaces')
local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local smithingUpgradeCache = require('scripts.Requiem.smithing_upgrade_cache')
local auxUtil = require('openmw_aux.util')
local derived = require('scripts.Requiem.derived_attributes')
local pure = require('scripts.Requiem.pure_bonuses')
local balance = require('scripts.Requiem.balance_config')
local armorClass = require('scripts.Requiem.armor_class')
local equipmentStats = require('scripts.Requiem.equipment_stats')
local defenseTraining = require('scripts.Requiem.defense_training')
local impactModel = require('scripts.Requiem.impact_model')

local Actor = types.Actor
local Armor = types.Armor
local Creature = types.Creature
local NPC = types.NPC
local Weapon = types.Weapon
local impactCfg = balance.combat.impact
local defenseSkillTrainingCfg = balance.combat.defenseSkillTraining or {}
local characterCaps = (balance.characterSheet and balance.characterSheet.caps) or {}
local armorRatingCfg = (balance.combat and balance.combat.armorRating) or {}
local armorClassCfg = armorRatingCfg.classMultiplier or {}
local playerMeleeOffenseSnapshot = nil
local marksmanActorSnapshots = {}

local function marksmanActorKey(actor)
    if not actor then return nil end
    local ok, value = pcall(function() return actor.id end)
    if ok and value ~= nil then return tostring(value) end
    return tostring(actor)
end

local function getMarksmanActorSnapshot(actor)
    if not actor then return nil end
    if actor == self then
        local actorMarksman = I.RequiemMarksmanActor
        if actorMarksman and type(actorMarksman.getStatus) == 'function' then
            local ok, status = pcall(actorMarksman.getStatus)
            if ok and type(status) == 'table' then return status end
        end
    end
    local key = marksmanActorKey(actor)
    return key and marksmanActorSnapshots[key] or nil
end

-- OpenMW 0.51 armor-rating slot weights.
local ARMOR_RATING_SLOTS = {
    { slot = Actor.EQUIPMENT_SLOT.Cuirass,       weight = 0.30 },
    { slot = Actor.EQUIPMENT_SLOT.CarriedLeft,   weight = 0.10 },
    { slot = Actor.EQUIPMENT_SLOT.Helmet,        weight = 0.10 },
    { slot = Actor.EQUIPMENT_SLOT.Greaves,       weight = 0.10 },
    { slot = Actor.EQUIPMENT_SLOT.Boots,         weight = 0.10 },
    { slot = Actor.EQUIPMENT_SLOT.LeftPauldron,  weight = 0.10 },
    { slot = Actor.EQUIPMENT_SLOT.RightPauldron, weight = 0.10 },
    { slot = Actor.EQUIPMENT_SLOT.LeftGauntlet,  weight = 0.05 },
    { slot = Actor.EQUIPMENT_SLOT.RightGauntlet, weight = 0.05 },
}

-- ===== TUNING =====

-- Enable while testing. Output goes to openmw.log.
local DEBUG_LOGGING = true

-- Armor normalization.
local ARMOR_CURVE_SCALE = tonumber(armorRatingCfg.curveScale) or 17.4
local ARMOR_CURVE_EXPONENT = tonumber(armorRatingCfg.curveExponent) or 0.441

-- v0.63e: Armor skill itself no longer scales Requiem AR.
-- Explicit Requiem perks/effects provide any future armor-rating multiplier.
local BASE_ARMOR_MULTIPLIER = tonumber(armorRatingCfg.baseMultiplier) or 1.0

-- Armor class.
local LIGHT_ARMOR_MULTIPLIER = tonumber(armorClassCfg.light) or 0.75
local MEDIUM_ARMOR_MULTIPLIER = tonumber(armorClassCfg.medium) or 1.00
local HEAVY_ARMOR_MULTIPLIER = tonumber(armorClassCfg.heavy) or 1.20

-- Protection.
local DAMAGE_REDUCTION_PER_AR = tonumber(armorRatingCfg.damageReductionPerAR) or 0.005
local MAX_DAMAGE_REDUCTION = (tonumber(characterCaps.physicalDamageReductionPercent) or 80.0) / 100.0

-- Penetration.
local MAX_ARMOR_PENETRATION = (tonumber(characterCaps.armorPenetrationPercent) or 80.0) / 100.0
local ARMOR_PENETRATION_ENABLED = balance.combat
    and balance.combat.armorPenetration
    and balance.combat.armorPenetration.enabled == true
local NORMAL_MELEE_AP_MULTIPLIER = math.max(0.0, tonumber(balance.combat.armorPenetration.normalMeleeMultiplier) or 0.50)
local POWER_MELEE_AP_MULTIPLIER = math.max(0.0, tonumber(balance.combat.armorPenetration.powerMeleeMultiplier) or 1.00)

-- Raw weapon skills are diagnostics/requirements only. No skill-derived AP.

-- v0.13 thrown identity:
-- useful against soft targets, intentionally almost useless against armor.
-- Material, Marksman, Agility, and attack charge do not increase this thrown AP.
local THROWN_PENETRATION = 0.02

-- No-weapon fallbacks.
local UNARMED_PENETRATION = 0.00
local CREATURE_UNARMED_PENETRATION = 0.10
local UNKNOWN_WEAPON_PENETRATION = 0.00

-- Legacy v0.8 melee Rescue / Glancing system (disabled in v0.63g).
--
-- OpenMW 0.51 reports failed attacks with damage/strength unusable for normal
-- combat processing. We therefore reconstruct a deliberately weak physical
-- hit from our own normalized weapon profile.
local FAILED_MELEE_RESCUE_ENABLED = false

-- Of vanilla failed melee weapon rolls:
-- 65% become a medium-power rescued contact, 35% remain glancing.
local FAILED_MELEE_RESCUE_CHANCE = 0.65

-- OpenMW 0.51 does not expose usable attack.strength for a failed attack.
-- A rescued hit therefore uses a conservative synthetic mid-charge.
local RESCUED_ATTACK_STRENGTH = 0.50

-- Remaining failed rolls become weak glancing blows.
local GLANCING_DAMAGE_FACTOR = 0.20
local GLANCING_ATTACK_STRENGTH = 0.00

-- v0.17.1: converted engine-failed melee contacts should train the player's
-- weapon skill partially. OpenMW only emits Weapon_SuccessfulHit for a native
-- successful roll; Requiem Rescue/Glance happens later in the victim's
-- onHit chain.
local CONVERTED_MELEE_RESCUE_SKILL_XP_SCALE = 0.65
local CONVERTED_MELEE_GLANCE_SKILL_XP_SCALE = 0.20
local CONVERTED_CONTACT_SKILL_EVENT =
    'Requiem_ConvertedContactSkillUse'

-- v0.14 human Hand-to-Hand.
--
-- Successful unarmed hits keep OpenMW/Morrowind's native fatigue-vs-health
-- behavior. Failed human unarmed rolls get the same 65/35 contact philosophy
-- as weapon attacks, but reconstructed contacts deal FATIGUE ONLY.
local FAILED_UNARMED_RESCUE_ENABLED = false
local FAILED_UNARMED_RESCUE_CHANCE = 0.65
local UNARMED_RESCUED_ATTACK_STRENGTH = 0.50
local UNARMED_GLANCING_DAMAGE_FACTOR = 0.20
local UNARMED_GLANCING_ATTACK_STRENGTH = 0.00

-- v0.14.1 softer Hand-to-Hand tuning.
--
-- The tested OpenMW/Morrowind full-charge H2H 100 punch produced 125 fatigue,
-- which is much too fast for Requiem's intended control role.
local UNARMED_FATIGUE_DAMAGE_SCALE = 0.20
local UNARMED_HEALTH_DAMAGE_SCALE = 0.25

-- v0.63e: H2H damage no longer scales from the raw Hand-to-Hand skill value.
-- 100 is retained only as the fixed reference behind the accepted old master
-- damage baseline (full raw 50 -> 10 Fatigue / 12.5 Health before STR/effects).
local UNARMED_REFERENCE_SKILL_EQUIVALENT = 100.0

-- v0.15 Unarmored -> Evasion.
--
-- Unarmored no longer creates Armor Rating for empty equipment slots.
-- Instead, a completely armor-free NPC/player can occasionally downgrade an
-- already-successful physical CLEAN contact.
--
-- v0.63e: raw Unarmored skill grants no Evasion by itself; explicit Requiem
-- effects provide rescue/glance chances. Wearing even one equipped Armor item
-- disables this layer completely. Historical neutral constants were removed in
-- v0.96z81bt so combat.lua stays below Lua 5.1's 200-local chunk limit.
local EVASION_RESCUED_DAMAGE_FACTOR = 0.65
local EVASION_GLANCING_DAMAGE_FACTOR = 0.20
local EVASION_RESCUED_PENETRATION_FACTOR = 0.75
local EVASION_GLANCING_PENETRATION_FACTOR = 0.50

-- v0.68f: hit progression is no longer replayed through native Unarmored.
-- One final-damage observer awards Evasion/Armor XP consistently for all
-- equipment states after Guard + Armor/AP prediction.

-- Legacy v0.10 ranged failed-contact system (disabled in v0.63g).
--
-- IMPORTANT: this only runs after OpenMW has already delivered a failed Ranged
-- onHit to a specific victim. A projectile that physically misses the actor and
-- therefore creates no victim onHit is never touched by Requiem.
local FAILED_RANGED_CONTACT_ENABLED = false
local FAILED_RANGED_RESCUE_CHANCE = 0.65

-- OpenMW 0.51 does not expose usable strength/damage for failed attacks.
-- Reconstruct from the normalized full-power ranged profile.
local RANGED_RESCUED_DAMAGE_FACTOR = 0.65
local RANGED_GLANCING_DAMAGE_FACTOR = 0.20

-- Poor contact quality also reduces armor penetration independently of ammo.
local RANGED_RESCUED_PENETRATION_FACTOR = 0.75
local RANGED_GLANCING_PENETRATION_FACTOR = 0.50

-- OpenMW 0.51 does not expose usable bow draw strength on a failed ranged hit.
-- Reconstruct failed bow contacts as a representative 75% draw rather than
-- full power, preventing rapid tap-shots from being rewarded as full draws.
local FAILED_BOW_SYNTHETIC_CHARGE = 0.75


-- v0.9 ranged damage normalization.
--
-- OpenMW 0.51 computes successful ranged raw damage from:
--   launcher chop damage + projectile chop damage
-- and only after that applies launcher tempering and Strength.
--
-- We normalize the pre-Strength/base part by ratio, preserving those engine
-- multipliers and any percentage modifiers already present in attack.damage.
local RANGED_DAMAGE_PROFILES = {
    [Weapon.TYPE.MarksmanBow] = {
        name = 'Bow',
        maxBase = 40.0,
        minRatio = 0.25,
        ammoMaxBase = tonumber(((((balance.combat or {}).rangedAmmo or {}).referenceMaxDamage or {}).arrow)) or 12.0,
        ammoMinRatio = tonumber(((((balance.combat or {}).rangedAmmo or {}).minDamageRatio or {}).arrow)) or 0.30,
    },

    [Weapon.TYPE.MarksmanCrossbow] = {
        name = 'Crossbow',
        maxBase = 50.0,
        minRatio = 0.65,
        ammoMaxBase = tonumber(((((balance.combat or {}).rangedAmmo or {}).referenceMaxDamage or {}).bolt)) or 14.0,
        ammoMinRatio = tonumber(((((balance.combat or {}).rangedAmmo or {}).minDamageRatio or {}).bolt)) or 0.60,
    },

    [Weapon.TYPE.MarksmanThrown] = {
        name = 'Thrown',
        maxBase = 24.0,
        minRatio = 0.35,
        thrown = true,
    },
}

-- v0.96z41: ammunition damage/AP is fully developer-configured in
-- balance_config.lua. Keep the implementation in one table because combat.lua
-- is close to Lua 5.1's 200-local limit.
local ammoBalance = {
    cfg = ((balance.combat or {}).rangedAmmo or {}),
    referenceMax = (((balance.combat or {}).rangedAmmo or {}).referenceMaxDamage or { arrow = 12.0, bolt = 14.0 }),
    materials = {},
    crossbowPenetration = {},
}

function ammoBalance.makeStats(materialKey, row)
    row = row or {}
    return {
        name = tostring(row.display or equipmentStats.materialDisplayName(materialKey)),
        arrowMaxDamage = math.max(0.0, tonumber(row.arrowMaxDamage) or 10.5),
        boltMaxDamage = math.max(0.0, tonumber(row.boltMaxDamage) or 12.5),
        penetration = math.max(0.0, tonumber(row.arrowArmorPenetration) or 0.10),
        boltPenetration = math.max(0.0, tonumber(row.boltArmorPenetration) or 0.16),
    }
end

ammoBalance.fallbackKey = string.lower(tostring(ammoBalance.cfg.fallbackMaterial or 'basic'))
for materialKey, row in pairs(ammoBalance.cfg.materials or {}) do
    ammoBalance.materials[string.lower(tostring(materialKey))] = ammoBalance.makeStats(materialKey, row)
end
ammoBalance.default = ammoBalance.materials[ammoBalance.fallbackKey]
    or ammoBalance.makeStats(ammoBalance.fallbackKey, nil)
ammoBalance.crossbowPenetration.Neutral = ammoBalance.default.boltPenetration
for _, row in pairs(ammoBalance.materials) do
    ammoBalance.crossbowPenetration[row.name] = row.boltPenetration
end
ammoBalance.crossbowPenetration.Basic = ammoBalance.default.boltPenetration

function ammoBalance.forValue(value)
    local materialKey = ammoBalance.fallbackKey
    if value then
        materialKey = select(1, equipmentStats.materialKey(value)) or ammoBalance.fallbackKey
        materialKey = string.lower(tostring(materialKey))
    end
    return materialKey, ammoBalance.materials[materialKey] or ammoBalance.default
end

local RANGED_LAUNCHER_PEN_FACTOR = {
    [Weapon.TYPE.MarksmanBow] = 1.00,
    [Weapon.TYPE.MarksmanCrossbow] = 1.00,
    [Weapon.TYPE.MarksmanThrown] = 1.00,
}

-- v0.67 explicit-source melee AP profiles.
-- Each melee family has a stable Requiem subtype and exactly ONE direction on
-- which explicit AP sources can work. The profile itself contributes 0 AP.
local WEAPON_PROFILES = {}
for _, spec in pairs(require('scripts.Requiem.weapon_specializations').all()) do
    WEAPON_PROFILES[spec.weaponType] = {
        name = spec.name,
        skill = spec.skill,
        subtype = spec.id,
        penetratingAttack = spec.penetratingAttack,
    }
end

WEAPON_PROFILES[Weapon.TYPE.MarksmanBow] = {
    name = 'Bow', skill = 'marksman', ranged = true, useCharge = true,
}
WEAPON_PROFILES[Weapon.TYPE.MarksmanCrossbow] = {
    name = 'Crossbow', skill = 'marksman', ranged = true, useCharge = false,
}
WEAPON_PROFILES[Weapon.TYPE.MarksmanThrown] = {
    name = 'Thrown', skill = 'marksman', ranged = true, useCharge = false,
}
WEAPON_PROFILES[Weapon.TYPE.Arrow] = {
    name = 'Arrow', skill = 'marksman', ranged = true, useCharge = true,
}
WEAPON_PROFILES[Weapon.TYPE.Bolt] = {
    name = 'Bolt', skill = 'marksman', ranged = true, useCharge = false,
}

-- v0.56: all tunable melee damage numbers live in balance_config.lua.
-- Keep this mapping local-count neutral: combat.lua is already close to Lua 5.1's
-- 200-local main-chunk limit, so the runtime type mapping reads config directly.
local MELEE_DAMAGE_PROFILES = {
    [Weapon.TYPE.ShortBladeOneHand] = { name = 'ShortBlade1H', maxBase = balance.combat.meleeDamage.profiles.shortBlade1H.maxBase, minRatio = balance.combat.meleeDamage.profiles.shortBlade1H.minRatio },
    [Weapon.TYPE.LongBladeOneHand]  = { name = 'LongBlade1H',  maxBase = balance.combat.meleeDamage.profiles.longBlade1H.maxBase,  minRatio = balance.combat.meleeDamage.profiles.longBlade1H.minRatio },
    [Weapon.TYPE.LongBladeTwoHand]  = { name = 'LongBlade2H',  maxBase = balance.combat.meleeDamage.profiles.longBlade2H.maxBase,  minRatio = balance.combat.meleeDamage.profiles.longBlade2H.minRatio },
    [Weapon.TYPE.AxeOneHand]        = { name = 'Axe1H',        maxBase = balance.combat.meleeDamage.profiles.axe1H.maxBase,        minRatio = balance.combat.meleeDamage.profiles.axe1H.minRatio },
    [Weapon.TYPE.AxeTwoHand]        = { name = 'Axe2H',        maxBase = balance.combat.meleeDamage.profiles.axe2H.maxBase,        minRatio = balance.combat.meleeDamage.profiles.axe2H.minRatio },
    [Weapon.TYPE.BluntOneHand]      = { name = 'Blunt1H',      maxBase = balance.combat.meleeDamage.profiles.blunt1H.maxBase,      minRatio = balance.combat.meleeDamage.profiles.blunt1H.minRatio },
    [Weapon.TYPE.BluntTwoClose]     = { name = 'Blunt2HClose', maxBase = balance.combat.meleeDamage.profiles.warhammer2H.maxBase,  minRatio = balance.combat.meleeDamage.profiles.warhammer2H.minRatio },
    [Weapon.TYPE.BluntTwoWide]      = { name = 'Blunt2HWide',  maxBase = balance.combat.meleeDamage.profiles.staff2H.maxBase,      minRatio = balance.combat.meleeDamage.profiles.staff2H.minRatio },
    [Weapon.TYPE.SpearTwoWide]      = { name = 'Spear',         maxBase = balance.combat.meleeDamage.profiles.spear2H.maxBase,      minRatio = balance.combat.meleeDamage.profiles.spear2H.minRatio },
}

-- Weapon material lookup is centralized in equipment_stats.lua (v0.57b).


-- ==================

local baseCombat = nil
local currentAttack = nil
local damageInfoByAttack = setmetatable({}, { __mode = 'k' })
local rescuedAttacks = setmetatable({}, { __mode = 'k' })
local glancingAttacks = setmetatable({}, { __mode = 'k' })
local equipmentRuntime = {}

-- Canonical armor class hook. Known DB entries may explicitly override the
-- Light/Medium/Heavy skill; unknown records preserve the previous Combat
-- interface/engine answer. Record-only preview callers fall back to the shared
-- weight-based resolver when the engine interface cannot answer.
equipmentRuntime.getArmorSkill = function(itemOrRecordId)
    local explicit = equipmentStats.getArmorSkillOverride(itemOrRecordId)
    if explicit then return explicit end

    if baseCombat and baseCombat.getArmorSkill then
        local ok, skillId = pcall(baseCombat.getArmorSkill, itemOrRecordId)
        -- IMPORTANT: OpenMW's built-in applyArmor() also asks this hook for
        -- uncovered hit locations and expects the native 'unarmored' skill id.
        -- Returning nil here aborts the stock Hit pipeline inside skillhandlers.lua.
        if ok and (skillId == 'lightarmor'
            or skillId == 'mediumarmor'
            or skillId == 'heavyarmor'
            or skillId == 'unarmored')
        then
            return skillId
        end
    end

    return armorClass.getSkillIdFromRecord(itemOrRecordId)
end

equipmentRuntime.getResolvedArmorBase = function(itemOrRecordId, record)
    local stats = equipmentStats.getArmorStats(itemOrRecordId)
    if stats then return stats.baseArmor, stats.weight end
    return tonumber(record and record.baseArmor) or 0.0, tonumber(record and record.weight) or 0.0
end

local function clamp(value, low, high)
    if value < low then
        return low
    elseif value > high then
        return high
    end
    return value
end


-- v0.49: player/NPC melee charge is no longer a continuous gameplay value.
-- OpenMW still reports attack.strength, but Requiem snaps successful melee
-- attacks to NORMAL or POWER and uses only the discrete synthetic strength
-- downstream (Armor Penetration / Impact / diagnostics).
local attackModeCfg = balance.combat.attackModes or {}

local function getPowerAttackStrengthThreshold()
    local full = math.max(0.05, tonumber(attackModeCfg.nativeFullChargeSeconds) or 0.80)
    local hold = math.max(0.0, tonumber(attackModeCfg.powerHoldSeconds) or 0.35)
    return clamp(hold / full, 0.05, 0.95)
end

local function classifyMeleeAttack(rawStrength)
    rawStrength = clamp(tonumber(rawStrength) or 0.0, 0.0, 1.0)
    local isPower = attackModeCfg.enabled ~= false
        and rawStrength >= getPowerAttackStrengthThreshold()
    if isPower then
        return 'POWER',
            tonumber(attackModeCfg.powerDamageMultiplier) or 1.50,
            clamp(tonumber(attackModeCfg.powerSyntheticStrength) or 1.0, 0.0, 1.0)
    end
    return 'NORMAL',
        tonumber(attackModeCfg.normalDamageMultiplier) or 1.00,
        clamp(tonumber(attackModeCfg.normalSyntheticStrength) or 0.50, 0.0, 1.0)
end

local function getActorAttribute(actor, id, fallback)
    if not actor or not Actor.objectIsInstance(actor) then
        return fallback or 0.0
    end
    local getter = Actor.stats.attributes[id]
    if not getter then
        return fallback or 0.0
    end
    local stat = getter(actor)
    return tonumber(stat and stat.modified) or fallback or 0.0
end

local function getStrength(actor)
    return getActorAttribute(actor, 'strength', 30.0)
end

local function getAgility(actor)
    return getActorAttribute(actor, 'agility', 30.0)
end

local function getNativeStrengthDamageMultiplier(actor)
    if not actor or not Actor.objectIsInstance(actor) then
        return 1.0
    end

    local strength = getStrength(actor)
    local base = tonumber(core.getGMST('fDamageStrengthBase')) or 0.5
    local mult = tonumber(core.getGMST('fDamageStrengthMult')) or 1.0
    return math.max(0.0001, base + strength * mult * 0.1)
end

local function getMeleeAttributeDamageData(actor, weaponType)
    local bonuses = pure.get(actor)
    if weaponType == Weapon.TYPE.ShortBladeOneHand then
        local agility = getAgility(actor)
        local attributeBonus = derived.agilityShortBladeBonusPercent(agility)
        local totalBonus = attributeBonus + bonuses.shortBladeDamagePercent
        return 1.0 + totalBonus / 100.0,
            totalBonus,
            'Agility', agility
    end

    local strength = getStrength(actor)
    local attributeBonus = derived.strengthMeleeBonusPercent(strength)
    local totalBonus = attributeBonus + bonuses.meleeDamagePercent
    return 1.0 + totalBonus / 100.0,
        totalBonus,
        'Strength', strength
end

local function getRangedAttributeDamageData(actor)
    local agility = getAgility(actor)
    local bonuses = pure.get(actor)
    local attributeBonus = derived.agilityRangedBonusPercent(agility)
    local totalBonus = attributeBonus + bonuses.rangedDamagePercent
    return 1.0 + totalBonus / 100.0,
        totalBonus,
        'Agility', agility
end

local function getHandToHandFlatBonus(actor)
    local strength = getStrength(actor)
    return derived.strengthHandToHandFlatBonus(strength)
        + pure.get(actor).handToHandDamage, strength
end

local function resolveArmorRecord(itemOrRecordId)
    if not itemOrRecordId then
        return nil
    end

    local candidate = itemOrRecordId
    if type(candidate) == 'table' and candidate.id then
        candidate = candidate.id
    end

    local ok, record = pcall(Armor.record, candidate)
    if ok then
        return record
    end

    return nil
end

local function resolveWeaponRecordForDisplay(itemOrRecordId)
    if not itemOrRecordId then
        return nil, nil
    end

    local item = nil
    local candidate = itemOrRecordId

    local okInstance, isInstance = pcall(Weapon.objectIsInstance, candidate)
    if okInstance and isInstance then
        item = candidate
    elseif type(candidate) == 'table' and candidate.id then
        candidate = candidate.id
    end

    local okRecord, record = pcall(Weapon.record, candidate)
    if not okRecord then
        return nil, nil
    end

    return record, item
end

local function normalizeBaseArmor(baseArmor)
    if not baseArmor or baseArmor <= 0 then
        return 0
    end
    return ARMOR_CURVE_SCALE * (baseArmor ^ ARMOR_CURVE_EXPONENT)
end

local function getArmorClassMultiplierForSkill(skillId)
    if skillId == 'lightarmor' then
        return LIGHT_ARMOR_MULTIPLIER
    elseif skillId == 'mediumarmor' then
        return MEDIUM_ARMOR_MULTIPLIER
    elseif skillId == 'heavyarmor' then
        return HEAVY_ARMOR_MULTIPLIER
    end

    return 1.0
end

local function getArmorClassMultiplier(itemOrRecordId)
    return getArmorClassMultiplierForSkill(equipmentRuntime.getArmorSkill(itemOrRecordId))
end

local function getRecordPreviewArmorRating(record, actor, skillId)
    if not record then return 0.0 end
    local baseArmor, logicalWeight = equipmentRuntime.getResolvedArmorBase(record.id, record)
    if logicalWeight == 0 then return baseArmor end

    skillId = skillId or equipmentRuntime.getArmorSkill(record.id)
    if not skillId or not NPC.objectIsInstance(actor) then
        return 0.0
    end

    local normalizedBaseArmor = normalizeBaseArmor(baseArmor)
    local classMultiplier = getArmorClassMultiplierForSkill(skillId)
    local effectMultiplier = require('scripts.Requiem.explicit_skill_effects').armorRatingMultiplier(actor, require('scripts.Requiem.skill_model').canonical(skillId) or skillId)

    return normalizedBaseArmor * classMultiplier * BASE_ARMOR_MULTIPLIER * effectMultiplier
end

local function getBaseSkillAdjustedArmorRating(itemOrRecordId, actor)
    actor = actor or self

    -- Preserve engine behavior for creatures; v0.15 Evasion is NPC/player only.
    if Creature.objectIsInstance(actor) then
        return baseCombat.getSkillAdjustedArmorRating(itemOrRecordId, actor)
    end

    -- OpenMW's Combat interface accepts an Armor object, Armor record, or
    -- Armor record ID here. Supporting all three also lets Requiem Crafting
    -- preview the exact full-condition AR of an item before it exists.
    local record = resolveArmorRecord(itemOrRecordId)
    if not record then
        return 0.0
    end

    if not NPC.objectIsInstance(actor) then
        return baseCombat.getSkillAdjustedArmorRating(itemOrRecordId, actor)
    end

    local baseArmor, logicalWeight = equipmentRuntime.getResolvedArmorBase(itemOrRecordId, record)
    if logicalWeight == 0 then
        return baseArmor
    end

    local skillId = equipmentRuntime.getArmorSkill(itemOrRecordId)
    if not skillId then
        return baseCombat.getSkillAdjustedArmorRating(itemOrRecordId, actor)
    end

    local normalizedBaseArmor = normalizeBaseArmor(baseArmor)
    local classMultiplier = getArmorClassMultiplier(itemOrRecordId)
    local effectMultiplier = require('scripts.Requiem.explicit_skill_effects').armorRatingMultiplier(actor, require('scripts.Requiem.skill_model').canonical(skillId) or skillId)

    return normalizedBaseArmor * classMultiplier * BASE_ARMOR_MULTIPLIER * effectMultiplier
end

-- v0.52b: in the player context, read tempering directly from the player-local
-- upgrade ledger. This avoids waiting for the global bridge when Inventory Extender
-- rebuilds its cells/tooltips immediately after an upgrade. NPC/other actor contexts
-- do not have the player interface, so they fall back to the global read cache.
local function getSmithingTemperingMultiplier(item)
    if not item then return 1.0 end

    local upgrade = I.RequiemSmithingUpgrade
    if upgrade and type(upgrade.getMultiplier) == 'function' then
        local ok, value = pcall(upgrade.getMultiplier, item)
        value = ok and tonumber(value) or nil
        if value and value >= 1.0 then
            return value
        end
    end

    return smithingUpgradeCache.multiplier(item)
end

-- v0.96z81br: OpenMW's native armor tooltip reads Combat.getSkillAdjustedArmorRating.
-- Requiem tempering is an inherent per-instance improvement (durability is disabled),
-- so expose the final tempered AR through that UI-facing hook as well. Record/ID
-- previews remain untempered because there is no live upgraded item instance yet.
local function getSkillAdjustedArmorRating(itemOrRecordId, actor)
    actor = actor or self

    local rating = getBaseSkillAdjustedArmorRating(itemOrRecordId, actor)
    local okInstance, isInstance = pcall(Armor.objectIsInstance, itemOrRecordId)
    if NPC.objectIsInstance(actor) and okInstance and isInstance then
        rating = rating * getSmithingTemperingMultiplier(itemOrRecordId)
    end

    return rating
end

local function getEffectiveArmorRating(itemOrRecordId, actor)
    actor = actor or self

    if Creature.objectIsInstance(actor) then
        return baseCombat.getEffectiveArmorRating(itemOrRecordId, actor)
    end

    local record = resolveArmorRecord(itemOrRecordId)
    if not record then
        return 0.0
    end

    -- Keep this calculation independent of the UI-facing hook above so tempering
    -- is applied exactly once.
    local rating = getBaseSkillAdjustedArmorRating(itemOrRecordId, actor)

    -- v0.52: durability no longer affects Requiem armor. A live improved
    -- instance receives its per-instance tempering multiplier from the
    -- cross-context Smithing ledger cache.
    local okInstance, isInstance = pcall(Armor.objectIsInstance, itemOrRecordId)
    if okInstance and isInstance then
        rating = rating * getSmithingTemperingMultiplier(itemOrRecordId)
    end

    return rating
end

local function getRequiemArmorDisplayStats(itemOrRecordId, actor)
    actor = actor or self

    local record = resolveArmorRecord(itemOrRecordId)
    if not record then
        return nil
    end

    local okInstance, isInstance = pcall(Armor.objectIsInstance, itemOrRecordId)
    isInstance = okInstance and isInstance == true

    -- OpenMW 0.51/API 129 only guarantees Combat armor helpers for live item
    -- objects. Crafting previews have a record ID but no object yet, so resolve
    -- the implicit Light/Medium/Heavy class from the ArmorRecord and GMSTs.
    local skillId
    if isInstance then
        skillId = equipmentRuntime.getArmorSkill(itemOrRecordId)
    else
        skillId = equipmentRuntime.getArmorSkill(record.id)
    end

    local skillValue = 0.0
    if skillId and NPC.objectIsInstance(actor) then
        local getter = NPC.stats.skills[skillId]
        if getter then
            local okSkill, stat = pcall(getter, actor)
            if okSkill and stat then
                skillValue = tonumber(stat.modified) or 0.0
            end
        end
    end

    local fullConditionRating
    local effectiveRating
    if isInstance then
        -- Keep the legacy "fullCondition" field as the skill/class-adjusted base
        -- value; the final armorRating below includes Requiem tempering.
        fullConditionRating = getBaseSkillAdjustedArmorRating(itemOrRecordId, actor)
        effectiveRating = getEffectiveArmorRating(itemOrRecordId, actor)
    else
        fullConditionRating = getRecordPreviewArmorRating(record, actor, skillId)
        effectiveRating = fullConditionRating
    end

    local resolvedArmor = equipmentStats.getArmorStats(itemOrRecordId)
    return {
        kind = 'armor',
        recordId = record.id,
        armorSkillId = skillId,
        armorSkill = skillValue,
        baseArmor = resolvedArmor and resolvedArmor.baseArmor or (tonumber(record.baseArmor) or 0.0),
        rawWeight = resolvedArmor and resolvedArmor.weight or (tonumber(record.weight) or 0.0),
        material = resolvedArmor and resolvedArmor.material or 'basic',
        databaseKnown = resolvedArmor and resolvedArmor.known or false,
        fullConditionArmorRating = fullConditionRating,
        armorRating = effectiveRating,
    }
end

local mageArmorRuntime = {}

function mageArmorRuntime.getActorBaseSkill(actor, skillId)
    if actor == self and I.RequiemLeveling and type(I.RequiemLeveling.getSkillBase) == 'function' then
        local ok, value = pcall(I.RequiemLeveling.getSkillBase, skillId)
        if ok and tonumber(value) then return math.max(0.0, tonumber(value)) end
    end
    if not actor or not NPC.objectIsInstance(actor) then return 0.0 end
    local getter = NPC.stats and NPC.stats.skills and NPC.stats.skills[skillId]
    if not getter then return 0.0 end
    local ok, stat = pcall(getter, actor)
    if not ok or not stat then return 0.0 end
    return math.max(0.0, tonumber(stat.base) or 0.0)
end

function mageArmorRuntime.perkActive(actor)
    if actor ~= self then return false end
    local perks = I.RequiemActorPerks or I.RequiemPerks
    if not perks or type(perks.isActive) ~= 'function' then return false end
    local ok, value = pcall(perks.isActive, 'requiem.alteration.improved_mage_armor')
    return ok and value == true
end

function mageArmorRuntime.perkMultiplier(actor, anyArmor)
    if not mageArmorRuntime.perkActive(actor) then
        return 1.0, 0.0, mageArmorRuntime.getActorBaseSkill(actor, 'alteration')
    end
    local cfg = (((balance.perks or {}).alteration or {}).improvedMageArmor or {})
    local skillMin = tonumber(cfg.skillMinimum) or 25.0
    local skillMax = math.max(skillMin + 0.001, tonumber(cfg.skillMaximum) or 100.0)
    local skill = math.max(skillMin, math.min(skillMax, mageArmorRuntime.getActorBaseSkill(actor, 'alteration')))
    local t = (skill - skillMin) / (skillMax - skillMin)
    local minBonus, maxBonus
    if anyArmor then
        minBonus = tonumber(cfg.armoredBonusAtMinimum) or 0.10
        maxBonus = tonumber(cfg.armoredBonusAtMaximum) or 0.30
    else
        minBonus = tonumber(cfg.unarmoredBonusAtMinimum) or 0.25
        maxBonus = tonumber(cfg.unarmoredBonusAtMaximum) or 0.75
    end
    local bonus = minBonus + (maxBonus - minBonus) * t
    return math.max(0.0, 1.0 + bonus), bonus, skill
end

function mageArmorRuntime.getRating(actor, anyArmor)
    local raw = math.max(
        pure.effectMagnitude(actor, 'mageArmor1'),
        pure.effectMagnitude(actor, 'mageArmor2'),
        pure.effectMagnitude(actor, 'mageArmor3')
    )
    if raw <= 0.0 then return 0.0, raw, 1.0, 0.0 end
    local multiplier, bonus, skill = mageArmorRuntime.perkMultiplier(actor, anyArmor)
    return raw * multiplier, raw, multiplier, bonus, skill
end

local function getArmorRating(actor)
    actor = actor or self

    if Creature.objectIsInstance(actor) then
        return baseCombat.getArmorRating(actor)
    end

    if not NPC.objectIsInstance(actor) then
        return baseCombat.getArmorRating(actor)
    end

    local magicShield = 0.0
    local okEffects, effects = pcall(Actor.activeEffects, actor)
    if okEffects and effects then
        local okShield, shield = pcall(
            effects.getEffect,
            effects,
            core.magic.EFFECT_TYPE.Shield
        )
        if okShield and shield and type(shield.magnitude) == 'number' then
            magicShield = shield.magnitude
        end
    end

    local okEquipment, equipment = pcall(Actor.getEquipment, actor)
    if not okEquipment or type(equipment) ~= 'table' then
        return baseCombat.getArmorRating(actor)
    end

    local total = magicShield
    local physicalArmor = 0.0
    local anyArmor = false

    for _, entry in ipairs(ARMOR_RATING_SLOTS) do
        local item = equipment[entry.slot]
        if item then
            local okArmor, isArmor = pcall(Armor.objectIsInstance, item)
            if okArmor and isArmor then
                anyArmor = true
                local contribution =
                    I.Combat.getEffectiveArmorRating(item, actor) * entry.weight
                physicalArmor = physicalArmor + contribution
                total = total + contribution
            end
        end
    end

    local mageArmor, mageArmorRaw, mageArmorMult, mageArmorBonus, alterationSkill = mageArmorRuntime.getRating(actor, anyArmor)
    total = total + mageArmor

    if DEBUG_LOGGING and mageArmor > 0.001 and requiemDebugEnabled() then
        print(string.format(
            '[Requiem:MageArmor] rawAR=%.2f | finalAR=%.2f | Improved=%s | Alteration=%.1f | wearingArmor=%s | multiplier=x%.3f | bonus=%.1f%%',
            mageArmorRaw, mageArmor, tostring(mageArmorMult > 1.0001), tonumber(alterationSkill) or 0.0,
            tostring(anyArmor), mageArmorMult, mageArmorBonus * 100.0
        ))
    end

    if DEBUG_LOGGING and not anyArmor then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:ArmorRating] Armor-free NPC/player | Physical AR: %.2f | Magic Shield: %.2f | Mage Armor: %.2f | Total AR: %.2f',
            physicalArmor,
            magicShield,
            mageArmor,
            total
        )) end
    end

    return total
end

local function getRequiemDefenseDisplayStats(actor)
    actor = actor or self
    local armorRating = math.max(0.0, tonumber(getArmorRating(actor)) or 0.0)
    local rawReduction = math.max(0.0, armorRating * DAMAGE_REDUCTION_PER_AR)
    local effectiveReduction = math.min(rawReduction, MAX_DAMAGE_REDUCTION)
    return {
        armorRating = armorRating,
        rawDamageReductionPercent = rawReduction * 100.0,
        damageReductionPercent = effectiveReduction * 100.0,
        damageReductionCapPercent = MAX_DAMAGE_REDUCTION * 100.0,
        damageReductionOvercapPercent = math.max(0.0, rawReduction - MAX_DAMAGE_REDUCTION) * 100.0,
        armorPenetrationCapPercent = MAX_ARMOR_PENETRATION * 100.0,
    }
end

local function getAttackTypeName(attackType)
    if attackType == I.Combat.ATTACK_TYPES.Chop then
        return 'Chop'
    elseif attackType == I.Combat.ATTACK_TYPES.Slash then
        return 'Slash'
    elseif attackType == I.Combat.ATTACK_TYPES.Thrust then
        return 'Thrust'
    end
    return 'N/A'
end

local function getSourceTypeName(sourceType)
    if sourceType == I.Combat.ATTACK_SOURCE_TYPES.Melee then
        return 'Melee'
    elseif sourceType == I.Combat.ATTACK_SOURCE_TYPES.Ranged then
        return 'Ranged'
    elseif sourceType == I.Combat.ATTACK_SOURCE_TYPES.Magic then
        return 'Magic'
    end
    return 'Unspecified'
end

local function getRecordAttackRange(record, attackType)
    if attackType == I.Combat.ATTACK_TYPES.Chop then
        return record.chopMinDamage, record.chopMaxDamage
    elseif attackType == I.Combat.ATTACK_TYPES.Slash then
        return record.slashMinDamage, record.slashMaxDamage
    elseif attackType == I.Combat.ATTACK_TYPES.Thrust then
        return record.thrustMinDamage, record.thrustMaxDamage
    end
    return nil, nil
end

equipmentRuntime.detectWeaponMaterial = function(value)
    local stats = equipmentStats.getWeaponStats(value)
    local displayKey = stats and tostring(stats.material or 'basic')
        or select(1, equipmentStats.materialKey(value))
    local damageKey = stats and tostring(stats.damageMaterial or displayKey) or displayKey
    local multipliers = balance.combat.meleeDamage.materialMultipliers or {}
    local multiplier = tonumber(multipliers[damageKey])
        or tonumber(multipliers.basic)
        or tonumber(multipliers.iron)
        or 1.0
    return equipmentStats.materialDisplayName(displayKey), multiplier, displayKey
end

equipmentRuntime.detectAmmoMaterial = function(value)
    local materialKey, data = ammoBalance.forValue(value)
    local record = nil
    if value then
        local ok, rec = pcall(Weapon.record, value)
        if ok then record = rec end
    end
    local isBolt = record and record.type == Weapon.TYPE.Bolt
    local maxDamage = isBolt and data.boltMaxDamage or data.arrowMaxDamage
    local reference = isBolt and ammoBalance.referenceMax.bolt or ammoBalance.referenceMax.arrow
    local rawMult = reference > 0 and (maxDamage / reference) or 1.0
    return data.name, rawMult, data.penetration, materialKey
end

-- Canonical Light/Heavy ranged class. Ordinary supported records carry an
-- explicit value in equipment_set_manifest.lua; material fallback exists only
-- for unlisted/modded launchers.
equipmentRuntime.getRangedClass = function(record, value)
    if not record then return nil end
    if record.type ~= Weapon.TYPE.MarksmanBow
        and record.type ~= Weapon.TYPE.MarksmanCrossbow
    then
        return nil
    end

    local stats = equipmentStats.getWeaponStats(value or record) or {}
    local explicit = string.lower(tostring(stats.rangedClass or ''))
    if explicit == 'light' or explicit == 'heavy' then return explicit end

    local material = string.lower(tostring(stats.material or 'basic'))
    local classCfg = ((((balance.perks or {}).marksman or {}).rangedClass) or {})
    local byMaterial
    local fallback
    if record.type == Weapon.TYPE.MarksmanCrossbow then
        byMaterial = classCfg.crossbowByMaterial or {}
        fallback = classCfg.defaultCrossbow or 'heavy'
    else
        byMaterial = classCfg.bowByMaterial or {}
        fallback = classCfg.defaultBow or 'heavy'
    end
    local resolved = string.lower(tostring(byMaterial[material] or fallback))
    return resolved == 'light' and 'light' or 'heavy'
end

-- Database damage is a literal canonical max base for a true record-specific
-- override. Otherwise melee uses archetype x material, while bows/crossbows use
-- the dedicated Requiem Light/Heavy launcher progression from balance_config.
equipmentRuntime.getTargetWeaponMax = function(record, profile, value)
    if not record or not profile then return 0.0 end
    local stats = equipmentStats.getWeaponStats(value or record)
    if stats and stats.damage then
        return math.max(0.0, tonumber(stats.damage) or 0.0)
    end

    if record.type == Weapon.TYPE.MarksmanBow
        or record.type == Weapon.TYPE.MarksmanCrossbow
    then
        local rangedCfg = (balance.combat or {}).rangedDamage or {}
        local weaponKind = record.type == Weapon.TYPE.MarksmanCrossbow and 'crossbow' or 'bow'
        local rangedClass = equipmentRuntime.getRangedClass(record, value or record) or 'heavy'
        local material = string.lower(tostring(stats and (stats.damageMaterial or stats.material) or 'basic'))
        local byKind = (rangedCfg.launcherMaxByClass or {})[weaponKind] or {}
        local byClass = byKind[rangedClass] or {}
        local configured = tonumber(byClass[material])
        if configured then return math.max(0.0, configured) end
        local fallbackKind = (rangedCfg.fallbackLauncherMax or {})[weaponKind] or {}
        local fallback = tonumber(fallbackKind[rangedClass])
        if fallback then return math.max(0.0, fallback) end
    end

    local configuredProfile = profile
    local explicitProfile = stats and (stats.combatProfile or stats.bladeProfile) or nil
    if explicitProfile then
        local candidate = ((balance.combat or {}).meleeDamage or {}).profiles
        candidate = candidate and candidate[explicitProfile] or nil
        if candidate then configuredProfile = candidate end
    end

    local _, materialMultiplier = equipmentRuntime.detectWeaponMaterial(value or record)
    return math.max(0.0, tonumber(configuredProfile.maxBase) or 0.0) * materialMultiplier
end

equipmentRuntime.getTargetWeaponMinRatio = function(record, profile, value)
    local stats = equipmentStats.getWeaponStats(value or record)
    if stats and stats.minRatio then
        return math.max(0.0, math.min(1.0, tonumber(stats.minRatio) or 0.0))
    end
    local configuredProfile = profile
    local explicitProfile = stats and (stats.combatProfile or stats.bladeProfile) or nil
    if explicitProfile then
        local candidate = ((balance.combat or {}).meleeDamage or {}).profiles
        candidate = candidate and candidate[explicitProfile] or nil
        if candidate then configuredProfile = candidate end
    end
    return math.max(0.0, math.min(1.0, tonumber(configuredProfile and configuredProfile.minRatio) or 0.0))
end

equipmentRuntime.getTargetAmmoMax = function(record, fallbackMax)
    local stats = equipmentStats.getWeaponStats(record)
    if stats and stats.damage then
        return math.max(0.0, tonumber(stats.damage) or 0.0)
    end
    if record then
        local _, data = ammoBalance.forValue(record)
        if record.type == Weapon.TYPE.Arrow then
            return data.arrowMaxDamage
        elseif record.type == Weapon.TYPE.Bolt then
            return data.boltMaxDamage
        end
    end
    return math.max(0.0, tonumber(fallbackMax) or ammoBalance.default.arrowMaxDamage)
end


local function getAmmoRecord(attack)
    if not attack or not attack.ammo then
        return nil
    end

    local ok, record = pcall(Weapon.record, attack.ammo)
    if not ok then
        return nil
    end

    return record
end

local function interpolateChopDamage(record, charge)
    if not record then
        return 0.0
    end

    local minDamage = record.chopMinDamage or 0.0
    local maxDamage = record.chopMaxDamage or 0.0
    return minDamage + (maxDamage - minDamage) * charge
end

local function interpolateTargetBase(maxBase, minRatio, charge)
    local minBase = maxBase * minRatio
    return minBase + (maxBase - minBase) * charge
end

local function tryGetWeaponRecordById(recordId)
    if not recordId or type(recordId) ~= 'string' or recordId == '' then
        return nil
    end

    local ok, record = pcall(Weapon.record, recordId)
    if ok then
        return record
    end
    return nil
end

local function tryGetLiveWeaponRecord(weaponObject)
    if not weaponObject then
        return nil, false, 'missing-weapon-object'
    end

    local okIsWeapon, isWeapon = pcall(Weapon.objectIsInstance, weaponObject)
    if not okIsWeapon then
        return nil, false, 'weapon-object-unavailable'
    end
    if not isWeapon then
        return nil, false, 'weapon-object-not-weapon'
    end

    local okRecord, record = pcall(Weapon.record, weaponObject)
    if not okRecord or not record then
        return nil, false, 'weapon-record-unavailable'
    end

    return record, true, 'live-weapon-object'
end

local function resolveRangedWeaponRecord(attack)
    if not attack then
        return nil, nil, 'missing-attack'
    end

    -- OpenMW 0.51 may invalidate a thrown projectile GameObject before local
    -- Hit handlers run. AttackInfo.ammo is a record ID, so resolve thrown
    -- weapons from that ID before touching attack.weapon.
    local ammoRecord = tryGetWeaponRecordById(attack.ammo)
    if ammoRecord and ammoRecord.type == Weapon.TYPE.MarksmanThrown then
        return ammoRecord, nil, 'ammo-record-thrown'
    end

    local record, usable, mode = tryGetLiveWeaponRecord(attack.weapon)
    if record then
        return record, attack.weapon, mode
    end

    return nil, nil, mode
end

local function logThrownProbe(attack, record, phase, resolutionMode)
    if not DEBUG_LOGGING or not record or record.type ~= Weapon.TYPE.MarksmanThrown then
        return
    end

    local weaponObjectState = 'missing'
    if attack and attack.weapon then
        local ok, isWeapon = pcall(Weapon.objectIsInstance, attack.weapon)
        if ok then
            weaponObjectState = isWeapon and 'usable' or 'not-weapon'
        else
            weaponObjectState = 'unavailable'
        end
    end

    if requiemDebugEnabled() then print(string.format(
        '[Requiem:ThrownProbe] Phase: %s | Ammo field: %s | Resolved record: %s (%s) | Resolution: %s | Weapon object: %s | HitPos: %s',
        tostring(phase or 'unknown'),
        tostring(attack and attack.ammo or 'nil'),
        record.name or record.id or 'Unknown thrown',
        record.id or 'unknown',
        tostring(resolutionMode or 'unknown'),
        weaponObjectState,
        attack and attack.hitPos and 'yes' or 'no'
    )) end
end

local function normalizeRangedDamage(attack)
    if rescuedAttacks[attack] or glancingAttacks[attack] then
        return
    end

    if not attack
        or not attack.successful
        or attack.sourceType ~= I.Combat.ATTACK_SOURCE_TYPES.Ranged
        or not attack.damage
        or type(attack.damage.health) ~= 'number'
        or attack.damage.health <= 0
    then
        return
    end

    local weaponRecord, liveWeapon, resolutionMode =
        resolveRangedWeaponRecord(attack)
    if not weaponRecord then
        if DEBUG_LOGGING then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:RangedRecordMiss] Phase: successful | Ammo field: %s | Resolution: %s',
                tostring(attack.ammo or 'nil'),
                tostring(resolutionMode or 'unknown')
            )) end
        end
        return
    end

    logThrownProbe(attack, weaponRecord, 'successful', resolutionMode)

    local profile = RANGED_DAMAGE_PROFILES[weaponRecord.type]
    if not profile then
        return
    end

    local charge = clamp(attack.strength or 1.0, 0.0, 1.0)

    -- OpenMW 0.51 reports a varying attack.strength for crossbow projectile hits.
    -- For our target raw this is not meaningful: a loaded crossbow releases a
    -- mechanically fixed shot. Keep the real charge only for the VANILLA
    -- denominator so the ratio cancels the engine variation.
    local targetCharge = charge
    if weaponRecord.type == Weapon.TYPE.MarksmanCrossbow then
        targetCharge = 1.0
    end

    local launcherMaterialName, launcherMaterialMult = equipmentRuntime.detectWeaponMaterial(liveWeapon or weaponRecord)

    local originalRaw = attack.damage.health
    local vanillaBase = 0.0
    local targetBase = 0.0

    local ammoRecord = nil
    local ammoName = 'None'
    local ammoId = 'none'
    local ammoMaterialName = 'None'
    local ammoRawMult = 1.0
    local ammoPen = 0.0
    local vanillaAmmoBase = 0.0
    local targetAmmoBase = 0.0

    local vanillaLauncherBase = interpolateChopDamage(weaponRecord, charge)
    local targetLauncherMax = equipmentRuntime.getTargetWeaponMax(weaponRecord, profile, liveWeapon or weaponRecord)
    local targetLauncherBase =
        interpolateTargetBase(targetLauncherMax, equipmentRuntime.getTargetWeaponMinRatio(weaponRecord, profile, liveWeapon or weaponRecord), targetCharge)

    if profile.thrown then
        -- OpenMW 0.51 applies thrown weapon base damage twice because the
        -- projectile and launcher are the same weapon. Normalize that engine
        -- quirk into one explicit target profile instead of preserving x2.
        vanillaBase = vanillaLauncherBase * 2.0
        targetBase = targetLauncherBase

        ammoRecord = weaponRecord
        ammoName = weaponRecord.name or weaponRecord.id or 'Thrown weapon'
        ammoId = weaponRecord.id or 'unknown'
        ammoMaterialName, ammoRawMult, ammoPen = equipmentRuntime.detectAmmoMaterial(weaponRecord)
        ammoPen = THROWN_PENETRATION

        -- Thrown raw damage uses the normal weapon-material multiplier already
        -- contained in targetLauncherBase; ammoRawMult is informational only.
        -- Penetration is fixed and ignores material.
    else
        ammoRecord = getAmmoRecord(attack)
        if ammoRecord then
            ammoName = ammoRecord.name or ammoRecord.id or 'Unknown ammo'
            ammoId = ammoRecord.id or tostring(attack.ammo or 'unknown')
            ammoMaterialName, ammoRawMult, ammoPen = equipmentRuntime.detectAmmoMaterial(ammoRecord)

            vanillaAmmoBase = interpolateChopDamage(ammoRecord, charge)

            local ammoMaxBase = equipmentRuntime.getTargetAmmoMax(ammoRecord, profile.ammoMaxBase)
            targetAmmoBase =
                interpolateTargetBase(ammoMaxBase, profile.ammoMinRatio, targetCharge)
        else
            ammoName = tostring(attack.ammo or 'Unknown ammo')
            ammoId = tostring(attack.ammo or 'unknown')
            ammoMaterialName = ammoBalance.default.name
            local missingIsBolt = weaponRecord and weaponRecord.type == Weapon.TYPE.MarksmanCrossbow
            local ammoMaxBase = missingIsBolt and ammoBalance.default.boltMaxDamage or ammoBalance.default.arrowMaxDamage
            local reference = missingIsBolt and ammoBalance.referenceMax.bolt or ammoBalance.referenceMax.arrow
            ammoRawMult = reference > 0 and (ammoMaxBase / reference) or 1.0
            ammoPen = ammoBalance.default.penetration

            targetAmmoBase =
                interpolateTargetBase(ammoMaxBase, profile.ammoMinRatio, targetCharge)
        end

        vanillaBase = vanillaLauncherBase + vanillaAmmoBase
        targetBase = targetLauncherBase + targetAmmoBase
    end

    if vanillaBase <= 0 then
        return
    end

    local scale = targetBase / vanillaBase
    local nativeStrengthMultiplier = getNativeStrengthDamageMultiplier(attack.attacker)
    local attributeMultiplier, attributeBonusPercent, attributeName, attributeValue =
        getRangedAttributeDamageData(attack.attacker)
    local attributeCorrection = attributeMultiplier / nativeStrengthMultiplier
    local temperingMultiplier = liveWeapon and getSmithingTemperingMultiplier(liveWeapon) or 1.0
    local actorMarksman = getMarksmanActorSnapshot(attack.attacker)
    local effectDamageMultiplier = actorMarksman
        and math.max(0.0, tonumber(actorMarksman.damageMultiplier) or 1.0)
        or require('scripts.Requiem.explicit_skill_effects').attackDamageMultiplier(attack.attacker, 'marksman')
    local normalizedRaw = originalRaw * scale * attributeCorrection * temperingMultiplier * effectDamageMultiplier
    attack.damage.health = normalizedRaw

    local info = {
        ranged = true,
        weaponId = weaponRecord.id or 'unknown',
        weaponName = weaponRecord.name or weaponRecord.id or 'Unknown launcher',
        weaponClass = profile.name,
        rangedClass = equipmentRuntime.getRangedClass(weaponRecord, liveWeapon or weaponRecord),
        materialName = launcherMaterialName,
        materialMultiplier = launcherMaterialMult,
        ammoName = ammoName,
        ammoId = ammoId,
        ammoMaterialName = ammoMaterialName,
        ammoRawMultiplier = ammoRawMult,
        ammoPenetration = ammoPen,
        charge = charge,
        targetCharge = targetCharge,
        vanillaLauncherBase = vanillaLauncherBase,
        vanillaAmmoBase = vanillaAmmoBase,
        vanillaBase = vanillaBase,
        targetLauncherBase = targetLauncherBase,
        targetAmmoBase = targetAmmoBase,
        targetBase = targetBase,
        scale = scale,
        originalRaw = originalRaw,
        normalizedRaw = normalizedRaw,
        nativeStrengthMultiplier = nativeStrengthMultiplier,
        attributeMultiplier = attributeMultiplier,
        attributeBonusPercent = attributeBonusPercent,
        attributeName = attributeName,
        attributeValue = attributeValue,
        attributeCorrection = attributeCorrection,
        conditionMultiplier = temperingMultiplier,
        effectDamageMultiplier = effectDamageMultiplier,
    }

    damageInfoByAttack[attack] = info

    if DEBUG_LOGGING then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:RangedDamage] Launcher: %s (%s, %s/%s) | Launcher material: %s x%.2f | Temper x%.3f | Ammo: %s (%s) | Ammo material: %s raw x%.2f AP %.1f%% | Engine Charge: %.2f | Target Charge: %.2f | Vanilla base: launcher %.2f + ammo %.2f = %.2f | Target base: launcher %.2f + ammo %.2f = %.2f | Scale x%.3f | Engine raw: %.2f | Native STR x%.3f cancelled | Agility %.1f => +%.1f%% x%.3f | Normalized raw: %.2f',
            info.weaponName,
            info.weaponId,
            info.weaponClass,
            tostring(info.rangedClass or '-'),
            info.materialName,
            info.materialMultiplier,
            info.conditionMultiplier or 1.0,
            info.ammoName,
            info.ammoId,
            info.ammoMaterialName,
            info.ammoRawMultiplier,
            info.ammoPenetration * 100,
            info.charge,
            info.targetCharge,
            info.vanillaLauncherBase,
            info.vanillaAmmoBase,
            info.vanillaBase,
            info.targetLauncherBase,
            info.targetAmmoBase,
            info.targetBase,
            info.scale,
            info.originalRaw,
            info.nativeStrengthMultiplier,
            info.attributeValue,
            info.attributeBonusPercent,
            info.attributeMultiplier,
            info.normalizedRaw
        )) end
    end
end


local function getWeaponSkillValue(actor, skillId)
    if not actor or not skillId then
        return 100.0
    end

    if Creature.objectIsInstance(actor) then
        local record = Creature.record(actor)
        return record.combatSkill or 100.0
    end

    if actor == self and I.RequiemLeveling and type(I.RequiemLeveling.getSkillBase) == 'function' then
        local okVirtual, value = pcall(I.RequiemLeveling.getSkillBase, skillId)
        if okVirtual and tonumber(value) then return tonumber(value) end
    end

    if NPC.objectIsInstance(actor) then
        local getter = NPC.stats.skills[skillId]
        if getter then
            return getter(actor).modified
        end
    end

    return 100.0
end

local function getExpertise(actor, skillId)
    -- Raw skill never realizes additional AP. Keep the diagnostic value only so
    -- logs/tooltips can state which skill gates future weapon-focus perks.
    local weaponSkill = getWeaponSkillValue(actor, skillId)
    return 1.0, weaponSkill, getAgility(actor)
end

local function getGenericMeleeArmorPenetrationPercent(actor, skillId)
    if skillId == 'onehanded' then
        return pure.effectMagnitude(actor, 'oneHandedArmorPenetration')
    elseif skillId == 'twohanded' then
        return pure.effectMagnitude(actor, 'twoHandedArmorPenetration')
    end
    return 0.0
end

local function getMeleeExplicitArmorPenetrationPercent(actor, profile)
    if not profile or profile.ranged then return 0.0, 0.0, 0.0 end
    local perk = 0.0
    if actor and actor.type == Player and actor ~= self
        and type(playerMeleeOffenseSnapshot) == 'table'
        and type(playerMeleeOffenseSnapshot.armorPenetration) == 'table'
    then
        perk = math.max(0.0, tonumber(playerMeleeOffenseSnapshot.armorPenetration[profile.subtype]) or 0.0)
    else
        perk = require('scripts.Requiem.explicit_skill_effects')
            .armorPenetrationPercent(actor, profile.subtype, profile.skill)
    end
    local magic = getGenericMeleeArmorPenetrationPercent(actor, profile.skill)
    return math.max(0.0, perk + magic), math.max(0.0, perk), math.max(0.0, magic)
end

local function getRangedExpertise(actor, weaponType)
    local marksman = getWeaponSkillValue(actor, 'marksman')
    if weaponType == Weapon.TYPE.MarksmanThrown then
        return 1.0, marksman, getAgility(actor), 'Thrown-fixed'
    end

    local status = getMarksmanActorSnapshot(actor)
    if status then
        local mult = math.max(0.0, tonumber(status.ammoArmorPenetrationMultiplier) or 0.0)
        local mode = status.rangedCombatTraining == true
            and 'Marksman-perk-ammo' or 'Marksman-untrained-ammo'
        return mult, marksman, getAgility(actor), mode
    end

    -- Fail closed for every actor while the actor-specific perk snapshot is
    -- still pending. This removes the old NPC-only free ammo-AP fallback.
    return 0.0, marksman, getAgility(actor), 'Marksman-actor-state-pending'
end


local getWeaponConditionMultiplier

-- v0.16 Inventory Extender weapon tooltip integration.
--
-- Inventory Extender 1.x exposes registerTooltipModifier(). Its item tooltip
-- gives the weapon damage rows stable names: chop/slash/thrust/attack.
-- We replace those vanilla record values with Requiem's normalized base
-- values and insert current-player AP from explicit perks/effects only.
--
-- Displayed DAMAGE is current-player Requiem raw damage before armor/AP:
-- melee shows discrete Normal / Power Attack values; ranged keeps its current
-- draw/shot range. Both include derived attributes and current Smithing tempering.
-- Bow/Crossbow values also include currently equipped compatible ammunition.
--
-- Displayed melee AP uses the current player's explicit weapon-focus/general
-- AP sources. Only the weapon family's penetrating direction is non-zero;
-- the range is Normal (50%) -> Power (100%). Ranged keeps its ammo model.
local function tooltipRound(value)
    if not value then
        return 0
    end
    return math.floor(value + 0.5)
end

local function tooltipFormatRange(minValue, maxValue)
    local minRounded = tooltipRound(minValue)
    local maxRounded = tooltipRound(maxValue)

    if minRounded == maxRounded then
        return tostring(maxRounded)
    end

    return string.format('%d–%d', minRounded, maxRounded)
end

local function tooltipFormatPercent(value)
    return string.format('%d%%', tooltipRound((value or 0.0) * 100.0))
end

local function tooltipFormatPercentRange(minValue, maxValue, normalPowerPair)
    local minRounded = tooltipRound((minValue or 0.0) * 100.0)
    local maxRounded = tooltipRound((maxValue or 0.0) * 100.0)

    if normalPowerPair then
        return string.format('%d%% / %d%%', minRounded, maxRounded)
    end

    if minRounded == maxRounded then
        return string.format('%d%%', maxRounded)
    end

    return string.format('%d–%d%%', minRounded, maxRounded)
end

local function tooltipRangePositive(range)
    if type(range) ~= 'table' then return false end
    return math.max(
        math.abs(tonumber(range.min) or 0.0),
        math.abs(tonumber(range.max) or 0.0)
    ) > 0.000001
end

local function getMeleeTooltipDamageRange(record, item)
    local profile = record and MELEE_DAMAGE_PROFILES[record.type]
    if not profile then
        return nil
    end

    local maxBase = equipmentRuntime.getTargetWeaponMax(record, profile, item or record)
    local minBase = maxBase * equipmentRuntime.getTargetWeaponMinRatio(record, profile, item or record)

    return minBase, maxBase, profile
end

local function getAmmoTooltipDamageRange(record)
    if not record then
        return nil
    end

    if record.type == Weapon.TYPE.Arrow then
        local profile = RANGED_DAMAGE_PROFILES[Weapon.TYPE.MarksmanBow]
        local maxBase = equipmentRuntime.getTargetAmmoMax(record, profile.ammoMaxBase)

        -- v0.96z42 UI policy: arrows expose only their full-draw contribution.
        -- Partial-draw scaling remains active in the combat pipeline, but the
        -- intermediate minimum is deliberately hidden from inventory/crafting.
        return maxBase, maxBase, 'Bow'
    end

    if record.type == Weapon.TYPE.Bolt then
        local profile = RANGED_DAMAGE_PROFILES[Weapon.TYPE.MarksmanCrossbow]
        local maxBase = equipmentRuntime.getTargetAmmoMax(record, profile.ammoMaxBase)

        -- v0.9.1+: a normal crossbow shot always targets full base damage.
        return maxBase, maxBase, 'Crossbow'
    end

    return nil
end

local function getEquippedAmmoRecordForTooltip(launcherType)
    if not Actor.objectIsInstance(self) then
        return nil
    end

    local okAmmo, ammoObject = pcall(
        Actor.getEquipment,
        self,
        Actor.EQUIPMENT_SLOT.Ammunition
    )
    if not okAmmo or not ammoObject then
        return nil
    end

    local okIsWeapon, isWeapon = pcall(Weapon.objectIsInstance, ammoObject)
    if not okIsWeapon or not isWeapon then
        return nil
    end

    local okRecord, record = pcall(Weapon.record, ammoObject)
    if not okRecord or not record then
        return nil
    end

    if launcherType == Weapon.TYPE.MarksmanBow
        and record.type == Weapon.TYPE.Arrow
    then
        return record
    end

    if launcherType == Weapon.TYPE.MarksmanCrossbow
        and record.type == Weapon.TYPE.Bolt
    then
        return record
    end

    return nil
end

local function getRangedTooltipDamageRange(record, ammoRecord, item)
    local profile = record and RANGED_DAMAGE_PROFILES[record.type]
    if not profile then
        return nil
    end

    local launcherMax = equipmentRuntime.getTargetWeaponMax(record, profile, item or record)

    if profile.thrown then
        return launcherMax * profile.minRatio, launcherMax, profile, nil
    end

    -- Bow preserves its charge range. Crossbow target damage is fixed at full
    -- charge by the hidden-charge cancellation introduced in v0.9.1.
    local launcherMin
    if record.type == Weapon.TYPE.MarksmanCrossbow then
        launcherMin = launcherMax
    else
        launcherMin = launcherMax * profile.minRatio
    end

    if not ammoRecord then
        return launcherMin, launcherMax, profile, nil
    end

    local _, ammoRawMultiplier = equipmentRuntime.detectAmmoMaterial(ammoRecord)
    local ammoMax = equipmentRuntime.getTargetAmmoMax(ammoRecord, profile.ammoMaxBase)
    local ammoMin

    if record.type == Weapon.TYPE.MarksmanCrossbow then
        ammoMin = ammoMax
    else
        ammoMin = ammoMax * profile.ammoMinRatio
    end

    return launcherMin + ammoMin,
        launcherMax + ammoMax,
        profile,
        ammoRecord
end


local function getCurrentRequiemWeaponDamageRange(item, record)
    if not record then
        return nil
    end

    local meleeMin, meleeMax = getMeleeTooltipDamageRange(record, item)
    if meleeMin then
        local attributeMultiplier, attributeBonusPercent, attributeName, attributeValue =
            getMeleeAttributeDamageData(self, record.type)
        local conditionMultiplier = getWeaponConditionMultiplier
            and getWeaponConditionMultiplier(item, record)
            or 1.0
        local weaponProfile = WEAPON_PROFILES[record.type] or {}
        local skillId = weaponProfile.skill
        local effectDamageMultiplier = require('scripts.Requiem.explicit_skill_effects')
            .attackDamageMultiplier(self, skillId, weaponProfile.subtype)

        return meleeMin * attributeMultiplier * conditionMultiplier * effectDamageMultiplier,
            meleeMax * attributeMultiplier * conditionMultiplier * effectDamageMultiplier,
            {
                attributeMultiplier = attributeMultiplier,
                attributeBonusPercent = attributeBonusPercent,
                attributeName = attributeName,
                attributeValue = attributeValue,
                conditionMultiplier = conditionMultiplier,
                effectDamageMultiplier = effectDamageMultiplier,
                mode = 'melee',
            }
    end

    local rangedProfile = RANGED_DAMAGE_PROFILES[record.type]
    if rangedProfile then
        local equippedAmmo = getEquippedAmmoRecordForTooltip(record.type)
        local minDamage, maxDamage, _, usedAmmo =
            getRangedTooltipDamageRange(record, equippedAmmo, item)

        if not minDamage then
            return nil
        end

        local attributeMultiplier, attributeBonusPercent, attributeName, attributeValue =
            getRangedAttributeDamageData(self)
        local conditionMultiplier = getWeaponConditionMultiplier
            and getWeaponConditionMultiplier(item, record)
            or 1.0
        local effectDamageMultiplier = require('scripts.Requiem.explicit_skill_effects')
            .attackDamageMultiplier(self, 'marksman')

        return minDamage * attributeMultiplier * conditionMultiplier * effectDamageMultiplier,
            maxDamage * attributeMultiplier * conditionMultiplier * effectDamageMultiplier,
            {
                attributeMultiplier = attributeMultiplier,
                attributeBonusPercent = attributeBonusPercent,
                attributeName = attributeName,
                attributeValue = attributeValue,
                conditionMultiplier = conditionMultiplier,
                effectDamageMultiplier = effectDamageMultiplier,
                mode = rangedProfile.thrown and 'thrown' or 'ranged',
                usedAmmo = usedAmmo,
                needsAmmo = not rangedProfile.thrown and not usedAmmo,
            }
    end

    local ammoMin, ammoMax, ammoMode = getAmmoTooltipDamageRange(record)
    if ammoMin then
        -- Standalone ammunition displays its current-player contribution.
        -- On a real launched shot, launcher tempering is applied to the whole
        -- launcher+ammo normalized raw damage by the combat pipeline.
        local attributeMultiplier, attributeBonusPercent, attributeName, attributeValue =
            getRangedAttributeDamageData(self)
        local effectDamageMultiplier = require('scripts.Requiem.explicit_skill_effects')
            .attackDamageMultiplier(self, 'marksman')

        return ammoMin * attributeMultiplier * effectDamageMultiplier,
            ammoMax * attributeMultiplier * effectDamageMultiplier,
            {
                attributeMultiplier = attributeMultiplier,
                attributeBonusPercent = attributeBonusPercent,
                attributeName = attributeName,
                attributeValue = attributeValue,
                conditionMultiplier = 1.0,
                effectDamageMultiplier = effectDamageMultiplier,
                mode = 'ammo',
                ammoMode = ammoMode,
            }
    end

    return nil
end

local function getCurrentRequiemMeleeAttackDamageValues(item, record)
    if not record or not MELEE_DAMAGE_PROFILES[record.type] then
        return nil
    end

    -- v0.49+ melee combat is discrete: the weapon's normalized current-player
    -- maximum is the Normal Attack value, and Power Attack applies the fixed
    -- attack-mode multiplier. There is no longer a min/max swing-charge range.
    local _, normalDamage, info = getCurrentRequiemWeaponDamageRange(item, record)
    if not normalDamage then
        return nil
    end

    local powerMultiplier = math.max(0.0,
        tonumber(attackModeCfg.powerDamageMultiplier) or 1.50)
    local weaponSubtype = (WEAPON_PROFILES[record.type] or {}).subtype
    local evasionPowerMultiplier = require('scripts.Requiem.explicit_skill_effects')
        .powerAttackDamageMultiplier(self, weaponSubtype)
    if info then
        info.powerAttackEffectMultiplier = evasionPowerMultiplier
        info.directionMultipliers, info.directionProfile =
            require('scripts.Requiem.directional_melee').multipliers(record)
    end
    return normalDamage, normalDamage * powerMultiplier * evasionPowerMultiplier, info
end

local function modifyInventoryExtenderDamageCell(cell, row)
    if not cell
        or cell.name ~= 'Damage'
        or not row
        or not row.item
        or not cell.props
    then
        return cell
    end

    local okWeapon, isWeapon = pcall(Weapon.objectIsInstance, row.item)
    if not okWeapon or not isWeapon then
        return cell
    end

    local okRecord, record = pcall(Weapon.record, row.item)
    if not okRecord or not record then
        return cell
    end

    local normalDamage, powerDamage, meleeInfo =
        getCurrentRequiemMeleeAttackDamageValues(row.item, record)
    if normalDamage then
        -- Compact table value = the weapon's strongest direction, Normal / Power.
        -- Hover/crafting tooltips expose all three directional values.
        local dm = meleeInfo and meleeInfo.directionMultipliers or { chop = 1.0, slash = 1.0, thrust = 1.0 }
        local best = math.max(dm.chop or 1.0, dm.slash or 1.0, dm.thrust or 1.0)
        cell.props.text = string.format(
            '%d / %d',
            tooltipRound(normalDamage * best),
            tooltipRound(powerDamage * best)
        )
        return cell
    end

    local _, maxDamage = getCurrentRequiemWeaponDamageRange(row.item, record)
    if not maxDamage then
        return cell
    end

    -- Ranged weapons keep the existing current-shot maximum convention.
    cell.props.text = tostring(tooltipRound(maxDamage))
    return cell
end

local getBoundDisruptionPercent

local function getMeleeTooltipAP(record, item)
    if not ARMOR_PENETRATION_ENABLED then return nil end
    local profile = record and WEAPON_PROFILES[record.type]
    if not profile or profile.ranged then return nil end

    local totalPercent, perkPercent, magicPercent =
        getMeleeExplicitArmorPenetrationPercent(self, profile)
    -- Mystic Disruption is an intrinsic Bound Weapon AP source.  Fold it into
    -- the normal weapon AP pipeline so the standard directional AP row is the
    -- single source of truth in both UI and combat.
    local disruptionPercent = getBoundDisruptionPercent(item)
    totalPercent = totalPercent + disruptionPercent
    local powerPen = clamp(
        totalPercent / 100.0 * POWER_MELEE_AP_MULTIPLIER,
        0.0,
        MAX_ARMOR_PENETRATION
    )
    local normalPen = clamp(
        totalPercent / 100.0 * NORMAL_MELEE_AP_MULTIPLIER,
        0.0,
        MAX_ARMOR_PENETRATION
    )

    local function directionRange(direction)
        if direction ~= profile.penetratingAttack then
            return { min = 0.0, max = 0.0 }
        end
        return { min = normalPen, max = powerPen }
    end

    return {
        chop = directionRange('chop'),
        slash = directionRange('slash'),
        thrust = directionRange('thrust'),
        subtype = profile.subtype,
        penetratingAttack = profile.penetratingAttack,
        perkPercent = perkPercent,
        magicPercent = magicPercent,
        disruptionPercent = disruptionPercent,
        totalPercent = totalPercent,
    }
end

local function getAmmoTooltipAP(record)
    if not ARMOR_PENETRATION_ENABLED then return nil end
    if not record then
        return nil
    end

    local ammoMaterialName, _, genericPenetration = equipmentRuntime.detectAmmoMaterial(record)

    if record.type == Weapon.TYPE.Arrow then
        local expertise = getRangedExpertise(self, Weapon.TYPE.MarksmanBow)
        local maxPen = clamp(
            genericPenetration * expertise,
            0.0,
            MAX_ARMOR_PENETRATION
        )
        -- v0.96z42 UI policy: show only full-draw arrow penetration.
        return {
            min = maxPen,
            max = maxPen,
        }, 'Bow'
    end

    if record.type == Weapon.TYPE.Bolt then
        local expertise = getRangedExpertise(self, Weapon.TYPE.MarksmanCrossbow)
        local nominal =
            ammoBalance.crossbowPenetration[ammoMaterialName]
            or ammoBalance.crossbowPenetration.Neutral

        local fixedPen = clamp(
            nominal * expertise,
            0.0,
            MAX_ARMOR_PENETRATION
        )
        return {
            min = fixedPen,
            max = fixedPen,
        }, 'Crossbow'
    end

    return nil
end

local function getRangedTooltipAP(record, ammoRecord, item)
    if not ARMOR_PENETRATION_ENABLED then return nil end
    if not record then
        return nil
    end

    if record.type == Weapon.TYPE.MarksmanThrown then
        return {
            min = THROWN_PENETRATION,
            max = THROWN_PENETRATION,
        }, 'Thrown'
    end

    if record.type ~= Weapon.TYPE.MarksmanBow
        and record.type ~= Weapon.TYPE.MarksmanCrossbow
    then
        return nil
    end

    if not ammoRecord then
        return nil, 'NeedsAmmo'
    end

    local ammoMaterialName, _, genericPenetration =
        equipmentRuntime.detectAmmoMaterial(ammoRecord)

    local expertise = getRangedExpertise(self, record.type)
    local nominalPenetration

    if record.type == Weapon.TYPE.MarksmanCrossbow then
        nominalPenetration =
            ammoBalance.crossbowPenetration[ammoMaterialName]
            or ammoBalance.crossbowPenetration.Neutral
    else
        nominalPenetration = genericPenetration
    end

    local launcherFactor =
        RANGED_LAUNCHER_PEN_FACTOR[record.type] or 1.0

    local disruptionPercent = getBoundDisruptionPercent(item)
    local maxPen = clamp(
        nominalPenetration
            * launcherFactor
            * expertise
            + disruptionPercent / 100.0,
        0.0,
        MAX_ARMOR_PENETRATION
    )

    if record.type == Weapon.TYPE.MarksmanCrossbow then
        return {
            min = maxPen,
            max = maxPen,
        }, 'Crossbow'
    end

    -- v0.96z42 UI policy: bow penetration is displayed at full draw only.
    -- The actual hit pipeline still scales penetration for partial draws.
    return {
        min = maxPen,
        max = maxPen,
    }, 'Bow'
end

local function getRequiemWeaponDisplayStats(itemOrRecordId, actor)
    actor = actor or self

    -- Weapon preview is player-facing in v0.47m. The existing tooltip helpers
    -- already use this local player's live stats; `actor` is accepted for API
    -- symmetry with the armor preview and future NPC tooling.
    local record, item = resolveWeaponRecordForDisplay(itemOrRecordId)
    if not record then
        return nil
    end

    local minDamage, maxDamage, damageInfo =
        getCurrentRequiemWeaponDamageRange(item, record)

    if not minDamage then
        return nil
    end

    local resolvedWeapon = equipmentStats.getWeaponStats(item or record)
    local result = {
        kind = 'weapon',
        recordId = record.id,
        minDamage = minDamage,
        maxDamage = maxDamage,
        damageInfo = damageInfo,
        material = resolvedWeapon and resolvedWeapon.material or 'basic',
        databaseKnown = resolvedWeapon and resolvedWeapon.known or false,
        logicalWeight = resolvedWeapon and resolvedWeapon.weight or (tonumber(record.weight) or 0.0),
        logicalReach = resolvedWeapon and resolvedWeapon.reach or (tonumber(record.reach) or 0.0),
        speedProfile = resolvedWeapon and resolvedWeapon.speedProfile or nil,
    }

    local meleeBaseMin = getMeleeTooltipDamageRange(record, item)
    if meleeBaseMin then
        result.mode = 'melee'
        local normalDamage, powerDamage, meleeInfo =
            getCurrentRequiemMeleeAttackDamageValues(item, record)
        result.normalAttackDamage = normalDamage
        result.powerAttackDamage = powerDamage
        local dm = meleeInfo and meleeInfo.directionMultipliers
            or require('scripts.Requiem.directional_melee').multipliers(record)
        result.directionalDamage = {
            chop = { normal = normalDamage * dm.chop, power = powerDamage * dm.chop },
            slash = { normal = normalDamage * dm.slash, power = powerDamage * dm.slash },
            thrust = { normal = normalDamage * dm.thrust, power = powerDamage * dm.thrust },
        }
        result.directionProfile = meleeInfo and meleeInfo.directionProfile or nil
        result.armorPenetration = getMeleeTooltipAP(record, item)
        return result
    end

    local rangedProfile = RANGED_DAMAGE_PROFILES[record.type]
    if rangedProfile then
        result.mode = rangedProfile.thrown and 'thrown' or 'ranged'
        local equippedAmmo = getEquippedAmmoRecordForTooltip(record.type)
        local ap, apMode = getRangedTooltipAP(record, equippedAmmo, item)
        result.armorPenetration = ap
        result.armorPenetrationMode = apMode
        return result
    end

    local ammoAp, ammoMode = getAmmoTooltipAP(record)
    result.mode = 'ammo'
    result.armorPenetration = ammoAp
    result.armorPenetrationMode = ammoMode
    return result
end

local function tooltipPrefix(text, fallback)
    if type(text) == 'string' then
        local prefix = text:match('^(.-):')
        if prefix and prefix ~= '' then
            return prefix
        end
    end
    return fallback or ''
end

local function tooltipGetNamedContent(content, name)
    if not content or not name then
        return nil
    end

    local ok, value = pcall(function()
        return content[name]
    end)

    if ok then
        return value
    end

    return nil
end

local function tooltipSetValue(line, value)
    if not line or not line.props then
        return
    end

    local prefix = tooltipPrefix(line.props.text, '')
    if prefix ~= '' then
        line.props.text = prefix .. ': ' .. value
    else
        line.props.text = value
    end
end

local function tooltipTextLine(referenceLine, name, text)
    return {
        name = name,
        template = referenceLine and referenceLine.template
            or (I.MWUI and I.MWUI.templates and I.MWUI.templates.textNormal),
        props = {
            text = text,
        },
    }
end

local function modifyInventoryExtenderWeaponTooltip(item, layout, ui, l10n)
    local okWeapon, isWeapon = pcall(Weapon.objectIsInstance, item)
    if not okWeapon or not isWeapon then
        return layout
    end

    local okRecord, record = pcall(Weapon.record, item)
    if not okRecord or not record then
        return layout
    end

    local okContent, inner = pcall(function()
        return layout.content.padding.content.tooltip.content
    end)
    if not okContent or not inner then
        return layout
    end

    local insertAfterName = nil
    local extraLines = {}
    local referenceLine = nil

    -- ===== Melee =====
    local meleeBaseMin = getMeleeTooltipDamageRange(record, item)
    if meleeBaseMin then
        local normalDamage, powerDamage, meleeInfo =
            getCurrentRequiemMeleeAttackDamageValues(item, record)
        local chopLine = tooltipGetNamedContent(inner, 'chop')
        local slashLine = tooltipGetNamedContent(inner, 'slash')
        local thrustLine = tooltipGetNamedContent(inner, 'thrust')
        local dm = meleeInfo and meleeInfo.directionMultipliers
            or require('scripts.Requiem.directional_melee').multipliers(record)

        -- v0.90: all three attack directions are real Requiem gameplay values.
        -- Every row is Normal / Power, never a random damage range.
        referenceLine = chopLine or slashLine or thrustLine
        if chopLine and chopLine.props and normalDamage then
            chopLine.props.text = l10n('requiemDamageChop') .. ': '
                .. tostring(tooltipRound(normalDamage * dm.chop)) .. ' / '
                .. tostring(tooltipRound(powerDamage * dm.chop))
        end
        if slashLine and slashLine.props and normalDamage then
            slashLine.props.text = l10n('requiemDamageSlash') .. ': '
                .. tostring(tooltipRound(normalDamage * dm.slash)) .. ' / '
                .. tostring(tooltipRound(powerDamage * dm.slash))
        end
        if thrustLine and thrustLine.props and normalDamage then
            thrustLine.props.text = l10n('requiemDamageThrust') .. ': '
                .. tostring(tooltipRound(normalDamage * dm.thrust)) .. ' / '
                .. tostring(tooltipRound(powerDamage * dm.thrust))
        end

        local ap = getMeleeTooltipAP(record, item)
        if ap and referenceLine then
            local directions = {
                chop = { range = ap.chop, name = 'requiemPenChop', key = 'requiemApChop' },
                slash = { range = ap.slash, name = 'requiemPenSlash', key = 'requiemApSlash' },
                thrust = { range = ap.thrust, name = 'requiemPenThrust', key = 'requiemApThrust' },
            }
            local entry = directions[ap.penetratingAttack]
            if entry then
                local range = entry.range or { min = 0.0, max = 0.0 }
                table.insert(extraLines, tooltipTextLine(
                    referenceLine,
                    entry.name,
                    l10n(entry.key) .. ': '
                        .. tooltipFormatPercentRange(range.min, range.max, true)
                ))
            end
        end

        insertAfterName = thrustLine and 'thrust' or (slashLine and 'slash' or 'chop')
    else
        -- ===== Bow / Crossbow / Thrown =====
        local rangedProfile = RANGED_DAMAGE_PROFILES[record.type]
        if rangedProfile then
            local attackLine = tooltipGetNamedContent(inner, 'attack')
            referenceLine = attackLine

            local equippedAmmo =
                getEquippedAmmoRecordForTooltip(record.type)

            if rangedProfile.thrown then
                local minDamage, maxDamage =
                    getCurrentRequiemWeaponDamageRange(item, record)
                if minDamage then
                    tooltipSetValue(
                        attackLine,
                        tooltipFormatRange(minDamage, maxDamage)
                    )
                end
            else
                -- v0.39: launcher and ammunition damage are deliberately
                -- displayed as separate contributions. The Inventory Extender
                -- Damage column remains the total current shot maximum.
                local launcherMin, launcherMax =
                    getRangedTooltipDamageRange(record, nil)
                if launcherMin then
                    local attributeMultiplier = getRangedAttributeDamageData(self)
                    local conditionMultiplier = getWeaponConditionMultiplier
                        and getWeaponConditionMultiplier(item, record)
                        or 1.0
                    local perkDamageMultiplier = require('scripts.Requiem.explicit_skill_effects')
                        .attackDamageMultiplier(self, 'marksman')
                    launcherMin = launcherMin * attributeMultiplier * conditionMultiplier * perkDamageMultiplier
                    launcherMax = launcherMax * attributeMultiplier * conditionMultiplier * perkDamageMultiplier
                    -- Inventory-facing bow damage shows only the fully drawn
                    -- value. The partial-draw minimum remains an internal combat
                    -- value but is not useful enough to clutter the tooltip.
                    if record.type == Weapon.TYPE.MarksmanBow then
                        tooltipSetValue(attackLine, tostring(tooltipRound(launcherMax)))
                    else
                        tooltipSetValue(
                            attackLine,
                            tooltipFormatRange(launcherMin, launcherMax)
                        )
                    end

                    if equippedAmmo then
                        local ammoMin, ammoMax = getAmmoTooltipDamageRange(equippedAmmo)
                        if ammoMin then
                            -- Combat applies launcher tempering to the complete
                            -- normalized launcher+ammo raw hit, so applying the
                            -- same factor here makes the two displayed rows sum
                            -- to the exact current Requiem raw damage.
                            ammoMin = ammoMin * attributeMultiplier * conditionMultiplier * perkDamageMultiplier
                            ammoMax = ammoMax * attributeMultiplier * conditionMultiplier * perkDamageMultiplier
                            local ammoDisplay = record.type == Weapon.TYPE.MarksmanBow
                                and tostring(tooltipRound(ammoMax))
                                or tooltipFormatRange(ammoMin, ammoMax)
                            table.insert(extraLines, tooltipTextLine(
                                referenceLine,
                                'requiemCurrentAmmo',
                                l10n('CurrentAmmo') .. ': '
                                    .. (equippedAmmo.name or equippedAmmo.id or '?')
                                    .. ' — '
                                    .. ammoDisplay
                            ))
                        end
                    else
                        table.insert(extraLines, tooltipTextLine(
                            referenceLine,
                            'requiemCurrentAmmo',
                            l10n('CurrentAmmo') .. ': ' .. l10n('NoAmmoEquipped')
                        ))
                    end
                end
            end

            local ap, apMode =
                getRangedTooltipAP(record, equippedAmmo, item)

            if tooltipRangePositive(ap) then
                table.insert(extraLines, tooltipTextLine(
                    referenceLine,
                    'requiemPenRanged',
                    l10n('ArmorPenetration')
                        .. ': '
                        .. tooltipFormatPercentRange(ap.min, ap.max)
                ))
            elseif apMode == 'NeedsAmmo' then
                table.insert(extraLines, tooltipTextLine(
                    referenceLine,
                    'requiemPenRanged',
                    l10n('ArmorPenetration') .. ': '
                        .. l10n('DependsOnAmmo')
                ))
            end

            insertAfterName = 'attack'
        else
            -- ===== Arrow / Bolt tooltip contribution =====
            local ammoMin, ammoMax, ammoInfo =
                getCurrentRequiemWeaponDamageRange(item, record)
            local ammoMode = ammoInfo and ammoInfo.ammoMode

            if ammoMin then
                local attackLine = tooltipGetNamedContent(inner, 'attack')
                referenceLine = attackLine

                tooltipSetValue(
                    attackLine,
                    tooltipFormatRange(ammoMin, ammoMax)
                )

                local ap, apType = getAmmoTooltipAP(record)
                if tooltipRangePositive(ap) then
                    local label = apType == 'Bow'
                        and l10n('ArmorPenetrationBow')
                        or l10n('ArmorPenetrationCrossbow')

                    table.insert(extraLines, tooltipTextLine(
                        referenceLine,
                        'requiemPenAmmo',
                        label .. ': '
                            .. tooltipFormatPercentRange(ap.min, ap.max)
                    ))
                end

                insertAfterName = 'attack'
            end
        end
    end

    if (not meleeBaseMin and #extraLines <= 0) or not referenceLine then
        return layout
    end

    -- Rebuild the inner ui.content so AP appears immediately after all three
    -- directional damage rows instead of below weight/value/enchantments.
    local rebuilt = ui.content {}
    local inserted = false

    for _, child in ipairs(inner) do
        rebuilt:add(child)

        if not inserted and child.name == insertAfterName then
            for _, extra in ipairs(extraLines) do
                rebuilt:add(extra)
            end
            inserted = true
        end
    end

    if not inserted then
        for _, extra in ipairs(extraLines) do
            rebuilt:add(extra)
        end
    end

    layout.content.padding.content.tooltip.content = rebuilt
    return layout
end

local function registerInventoryExtenderTooltipIntegration()
    if not I.InventoryExtender
        or not I.InventoryExtender.registerTooltipModifier
    then
        return
    end

    local okUi, ui = pcall(require, 'openmw.ui')
    if not okUi or not ui then
        if DEBUG_LOGGING then
            if requiemDebugEnabled() then print(
                '[Requiem:Tooltip] Inventory Extender detected, but openmw.ui is unavailable in this script context'
            ) end
        end
        return
    end

    local l10n = core.l10n('Requiem')

    I.InventoryExtender.registerTooltipModifier(
        'Requiem.WeaponStats',
        function(item, layout)
            local ok, result = pcall(
                modifyInventoryExtenderWeaponTooltip,
                item,
                layout,
                ui,
                l10n
            )

            if not ok then
                if DEBUG_LOGGING then
                    if requiemDebugEnabled() then print(
                        '[Requiem:TooltipError] '
                        .. tostring(result)
                    ) end
                end
                return layout
            end

            return result or layout
        end
    )

    if I.InventoryExtender.registerCellContentModifier then
        I.InventoryExtender.registerCellContentModifier(
            'Requiem.WeaponDamageColumn',
            function(cell, row)
                local ok, result = pcall(
                    modifyInventoryExtenderDamageCell,
                    cell,
                    row
                )
                if not ok then
                    if DEBUG_LOGGING then
                        if requiemDebugEnabled() then print('[Requiem:InventoryExtender:DamageCellError] ' .. tostring(result)) end
                    end
                    return cell
                end
                return result or cell
            end
        )
    end

    if DEBUG_LOGGING then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:Tooltip] Inventory Extender directional Normal/Power melee damage + tooltip integration registered | IE API version: %s',
            tostring(I.InventoryExtender.VERSION or 'unknown')
        )) end
    end
end


local function logDamageNormalization(info)
    if not DEBUG_LOGGING or not info then
        return
    end

    if requiemDebugEnabled() then print(string.format(
        '[Requiem:Damage] Weapon: %s (%s, %s) | Material: %s x%.2f | Temper x%.3f | Attack: %s x%.2f | Mode: %s | RawCharge %.2f -> Synthetic %.2f | Damage x%.2f | Vanilla base: %.2f | Target base: %.2f | Scale x%.3f | Engine raw: %.2f | Native STR x%.3f cancelled | %s %.1f => +%.1f%% x%.3f | Evasion Power x%.3f | Evasion Run x%.3f | Normalized raw: %.2f',
        info.weaponName,
        info.weaponId,
        info.weaponClass,
        info.materialName,
        info.materialMultiplier,
        info.conditionMultiplier or 1.0,
        info.attackName,
        info.directionMultiplier or 1.0,
        info.attackMode or 'NORMAL',
        info.rawCharge or info.charge,
        info.charge,
        info.attackModeDamageMultiplier or 1.0,
        info.vanillaBase,
        info.targetBase,
        info.scale,
        info.originalRaw,
        info.nativeStrengthMultiplier,
        info.attributeName,
        info.attributeValue,
        info.attributeBonusPercent,
        info.attributeMultiplier,
        info.powerAttackEffectMultiplier or 1.0,
        info.runningMeleeEffectMultiplier or 1.0,
        info.normalizedRaw
    )) end
end

local function normalizeMeleeDamage(attack)
    if rescuedAttacks[attack] or glancingAttacks[attack] then
        return
    end

    if not attack
        or not attack.successful
        or attack.sourceType ~= I.Combat.ATTACK_SOURCE_TYPES.Melee
        or not attack.weapon
        or not Weapon.objectIsInstance(attack.weapon)
        or not attack.damage
        or type(attack.damage.health) ~= 'number'
        or attack.damage.health <= 0
    then
        return
    end

    local record = Weapon.record(attack.weapon)
    local profile = MELEE_DAMAGE_PROFILES[record.type]

    if not profile then
        return
    end

    local vanillaMin, vanillaMax = getRecordAttackRange(record, attack.type)
    if type(vanillaMin) ~= 'number' or type(vanillaMax) ~= 'number' then
        return
    end

    local rawCharge = clamp(attack.strength or 1.0, 0.0, 1.0)
    local attackMode, modeDamageMultiplier, syntheticStrength =
        classifyMeleeAttack(rawCharge)
    local vanillaBase = vanillaMin + (vanillaMax - vanillaMin) * rawCharge

    if vanillaBase <= 0 then
        return
    end

    local materialName, materialMultiplier = equipmentRuntime.detectWeaponMaterial(attack.weapon)

    local targetMax = equipmentRuntime.getTargetWeaponMax(record, profile, attack.weapon)
    local directionMultiplier = require('scripts.Requiem.directional_melee')
        .multiplier(record, attack.type, I.Combat)
    -- v0.90: Normal/Power remains discrete, while Chop/Slash/Thrust now scales
    -- the normalized Requiem base according to the weapon's physical archetype.
    local targetBase = targetMax * math.max(0.0, modeDamageMultiplier)
        * directionMultiplier

    local scale = targetBase / vanillaBase
    local originalRaw = attack.damage.health
    local nativeStrengthMultiplier = getNativeStrengthDamageMultiplier(attack.attacker)
    local attributeMultiplier, attributeBonusPercent, attributeName, attributeValue =
        getMeleeAttributeDamageData(attack.attacker, record.type)
    local attributeCorrection = attributeMultiplier / nativeStrengthMultiplier
    local temperingMultiplier = getSmithingTemperingMultiplier(attack.weapon)
    local weaponProfile = WEAPON_PROFILES[record.type] or {}
    local skillId = weaponProfile.skill
    local weaponSubtype = weaponProfile.subtype
    local explicitEffects = require('scripts.Requiem.explicit_skill_effects')
    local bridged = attack.attacker and attack.attacker.type == Player and attack.attacker ~= self
        and playerMeleeOffenseSnapshot or nil
    local effectDamageMultiplier = bridged and type(bridged.attackDamage) == 'table'
        and math.max(0.0, tonumber(bridged.attackDamage[weaponSubtype]) or 1.0)
        or explicitEffects.attackDamageMultiplier(attack.attacker, skillId, weaponSubtype)
    local powerAttackEffectMultiplier = 1.0
    if attackMode == 'POWER' then
        powerAttackEffectMultiplier = bridged and type(bridged.powerDamage) == 'table'
            and math.max(0.0, tonumber(bridged.powerDamage[weaponSubtype]) or 1.0)
            or explicitEffects.powerAttackDamageMultiplier(attack.attacker, weaponSubtype)
    end
    local runningMeleeEffectMultiplier = bridged
        and math.max(0.0, tonumber(bridged.runningMeleeDamageMultiplier) or 1.0)
        or explicitEffects.runningMeleeDamageMultiplier(attack.attacker)
    local normalizedRaw = originalRaw * scale * attributeCorrection * temperingMultiplier
        * effectDamageMultiplier * powerAttackEffectMultiplier * runningMeleeEffectMultiplier

    attack.damage.health = normalizedRaw
    -- Snap downstream charge users (notably Armor Penetration) to two states.
    attack.strength = syntheticStrength

    local info = {
        weaponId = record.id or 'unknown',
        weaponName = record.name or record.id or 'Unknown weapon',
        weaponClass = profile.name,
        materialName = materialName,
        materialMultiplier = materialMultiplier,
        attackName = getAttackTypeName(attack.type),
        attackMode = attackMode,
        rawCharge = rawCharge,
        attackModeDamageMultiplier = modeDamageMultiplier,
        directionMultiplier = directionMultiplier,
        charge = syntheticStrength,
        vanillaBase = vanillaBase,
        targetBase = targetBase,
        scale = scale,
        originalRaw = originalRaw,
        normalizedRaw = normalizedRaw,
        nativeStrengthMultiplier = nativeStrengthMultiplier,
        attributeMultiplier = attributeMultiplier,
        attributeBonusPercent = attributeBonusPercent,
        attributeName = attributeName,
        attributeValue = attributeValue,
        attributeCorrection = attributeCorrection,
        conditionMultiplier = temperingMultiplier,
        effectDamageMultiplier = effectDamageMultiplier,
        powerAttackEffectMultiplier = powerAttackEffectMultiplier,
        runningMeleeEffectMultiplier = runningMeleeEffectMultiplier,
    }

    damageInfoByAttack[attack] = info
    logDamageNormalization(info)
end


getWeaponConditionMultiplier = function(weapon, record)
    -- v0.52: physical weapon durability is disabled. This historical helper is
    -- retained because many damage/tooltip paths already call it, but its value
    -- now means the per-instance Smithing tempering multiplier.
    if not weapon or not record then return 1.0 end
    return getSmithingTemperingMultiplier(weapon)
end

local function buildFailedRangedContactInfo(attack)
    if not attack
        or attack.successful
        or attack.sourceType ~= I.Combat.ATTACK_SOURCE_TYPES.Ranged
    then
        return nil, 'not-eligible'
    end

    local weaponRecord, liveWeapon, resolutionMode =
        resolveRangedWeaponRecord(attack)
    if not weaponRecord then
        return nil, resolutionMode or 'missing-ranged-record'
    end

    logThrownProbe(attack, weaponRecord, 'failed', resolutionMode)

    local profile = RANGED_DAMAGE_PROFILES[weaponRecord.type]
    if not profile then
        return nil, 'unsupported-launcher'
    end

    local launcherMaterialName, launcherMaterialMult =
        equipmentRuntime.detectWeaponMaterial(liveWeapon or weaponRecord)

    local ammoRecord = nil
    local ammoName = 'None'
    local ammoId = 'none'
    local ammoMaterialName = 'None'
    local ammoRawMult = 1.0
    local ammoBasePen = 0.0

    if profile.thrown then
        ammoRecord = weaponRecord
    else
        -- For bow/crossbow failed contacts we require an actual ammo record.
        -- If OpenMW/mod interaction does not provide one, leave the failed
        -- attack untouched rather than guessing which projectile struck.
        ammoRecord = getAmmoRecord(attack)
        if not ammoRecord then
            return nil, 'missing-ammo'
        end
    end

    ammoName = ammoRecord.name or ammoRecord.id or 'Unknown ammo'
    ammoId = ammoRecord.id or tostring(attack.ammo or 'unknown')
    ammoMaterialName, ammoRawMult, ammoBasePen = equipmentRuntime.detectAmmoMaterial(ammoRecord)

    local targetLauncherMax = equipmentRuntime.getTargetWeaponMax(weaponRecord, profile, liveWeapon or weaponRecord)

    local failedTargetCharge = 1.0
    if weaponRecord.type == Weapon.TYPE.MarksmanBow then
        failedTargetCharge = FAILED_BOW_SYNTHETIC_CHARGE
    end

    local fullTargetBase = targetLauncherMax

    if profile.thrown then
        -- Failed thrown contacts use the compact v0.13 target profile.
        -- OpenMW 0.51 does not expose usable failed attack charge.
        fullTargetBase = targetLauncherMax
    else
        local targetLauncherBase =
            interpolateTargetBase(
                targetLauncherMax,
                equipmentRuntime.getTargetWeaponMinRatio(weaponRecord, profile, liveWeapon or weaponRecord),
                failedTargetCharge
            )

        local ammoMaxBase = equipmentRuntime.getTargetAmmoMax(ammoRecord, profile.ammoMaxBase)
        local targetAmmoBase =
            interpolateTargetBase(
                ammoMaxBase,
                profile.ammoMinRatio,
                failedTargetCharge
            )

        fullTargetBase = targetLauncherBase + targetAmmoBase
    end

    local attributeMultiplier, attributeBonusPercent, attributeName, attributeValue =
        getRangedAttributeDamageData(attack.attacker)

    local conditionMultiplier = 1.0
    local conditionMode = 'assumed-full'
    if liveWeapon then
        conditionMultiplier =
            getWeaponConditionMultiplier(liveWeapon, weaponRecord)
        conditionMode = 'live-object'
    elseif weaponRecord.type == Weapon.TYPE.MarksmanThrown then
        -- Failed thrown projectiles have no usable live GameObject on the
        -- tested OpenMW 0.51 build, so item condition cannot be read here.
        conditionMultiplier = 1.0
        conditionMode = 'thrown-no-live-object'
    end

    local effectDamageMultiplier = require('scripts.Requiem.explicit_skill_effects').attackDamageMultiplier(attack.attacker, 'marksman')
    local fullNormalizedRaw =
        fullTargetBase
        * attributeMultiplier
        * conditionMultiplier
        * effectDamageMultiplier

    local rescuedRaw =
        fullNormalizedRaw
        * RANGED_RESCUED_DAMAGE_FACTOR

    local glancingRaw =
        fullNormalizedRaw
        * RANGED_GLANCING_DAMAGE_FACTOR

    local profileInfo = WEAPON_PROFILES[weaponRecord.type]
    local skillId = profileInfo and profileInfo.skill or 'marksman'
    local weaponSkill = getWeaponSkillValue(attack.attacker, skillId)
    local agility = getAgility(attack.attacker)

    local nominalPen = ammoBasePen
    if weaponRecord.type == Weapon.TYPE.MarksmanCrossbow then
        nominalPen = ammoBalance.crossbowPenetration[ammoMaterialName]
            or ammoBalance.crossbowPenetration.Neutral
    elseif weaponRecord.type == Weapon.TYPE.MarksmanThrown then
        nominalPen = THROWN_PENETRATION
    end

    return {
        ranged = true,
        weaponId = weaponRecord.id or 'unknown',
        weaponName = weaponRecord.name or weaponRecord.id or 'Unknown launcher',
        weaponClass = profile.name,
        materialName = launcherMaterialName,
        materialMultiplier = launcherMaterialMult,
        ammoName = ammoName,
        ammoId = ammoId,
        ammoMaterialName = ammoMaterialName,
        ammoRawMultiplier = ammoRawMult,
        nominalPen = nominalPen,
        skillId = skillId,
        weaponSkill = weaponSkill,
        agility = agility,
        attributeMultiplier = attributeMultiplier,
        attributeBonusPercent = attributeBonusPercent,
        attributeName = attributeName,
        attributeValue = attributeValue,
        conditionMultiplier = conditionMultiplier,
        conditionMode = conditionMode,
        effectDamageMultiplier = effectDamageMultiplier,
        failedTargetCharge = failedTargetCharge,
        fullTargetBase = fullTargetBase,
        fullNormalizedRaw = fullNormalizedRaw,
        rescuedRaw = rescuedRaw,
        glancingRaw = glancingRaw,
        hitPosPresent = attack.hitPos ~= nil,
    }, nil
end

local function logUnconvertedFailedRangedAttack(attack, reason)
    if not DEBUG_LOGGING
        or not attack
        or attack.successful
        or attack.sourceType ~= I.Combat.ATTACK_SOURCE_TYPES.Ranged
    then
        return
    end

    local weaponName = 'None'
    local weaponId = 'none'
    local record = resolveRangedWeaponRecord(attack)
    if record then
        weaponName = record.name or record.id or 'Unknown launcher'
        weaponId = record.id or 'unknown'
    end

    if requiemDebugEnabled() then print(string.format(
        '[Requiem:RangedMiss] Unconverted failed projectile contact | Launcher: %s (%s) | Ammo field: %s | HitPos: %s | Reason: %s | WeaponSkillDiag(marksman): %.1f | Agility: %.1f',
        weaponName,
        weaponId,
        tostring(attack.ammo or 'nil'),
        attack.hitPos and 'yes' or 'no',
        tostring(reason or 'unknown'),
        getWeaponSkillValue(attack.attacker, 'marksman'),
        getAgility(attack.attacker)
    )) end
end

local function convertFailedRangedContact(attack)
    if not FAILED_RANGED_CONTACT_ENABLED then
        return
    end

    if not attack
        or attack.successful
        or attack.sourceType ~= I.Combat.ATTACK_SOURCE_TYPES.Ranged
    then
        return
    end

    local info, reason = buildFailedRangedContactInfo(attack)
    if not info then
        logUnconvertedFailedRangedAttack(attack, reason)
        return
    end

    local roll = math.random()
    info.rescueRoll = roll
    info.rescueChance = FAILED_RANGED_RESCUE_CHANCE

    attack.damage = attack.damage or {}

    if roll < FAILED_RANGED_RESCUE_CHANCE then
        if info.rescuedRaw <= 0 then
            logUnconvertedFailedRangedAttack(attack, 'rescued-raw<=0')
            return
        end

        info.penetrationQualityFactor = RANGED_RESCUED_PENETRATION_FACTOR
        rescuedAttacks[attack] = info

        attack.damage.health = info.rescuedRaw

        -- Failed attack strength is not usable in OpenMW 0.51. For ranged
        -- reconstructed contacts, penetration quality is represented by the
        -- explicit quality factor instead of pretending we know bow wind-up.
        attack.strength = 1.0
        attack.successful = true

        if DEBUG_LOGGING then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:RangedRescue] Launcher: %s (%s, %s) | Ammo: %s (%s, %s) | HitPos: %s | WeaponSkillDiag(marksman): %.1f | Agility %.1f => +%.1f%% damage | Rescue roll: %.3f < %.2f | DerivedDamage x%.3f | Temper x%.3f (%s) | Failed target charge: %.2f | Reconstructed target base: %.2f | Reconstructed normalized raw: %.2f | Rescued %.0f%%: %.2f | Pen quality x%.2f',
                info.weaponName,
                info.weaponId,
                info.weaponClass,
                info.ammoName,
                info.ammoId,
                info.ammoMaterialName,
                info.hitPosPresent and 'yes' or 'no',
                info.weaponSkill,
                info.attributeValue,
                info.attributeBonusPercent,
                roll,
                FAILED_RANGED_RESCUE_CHANCE,
                info.attributeMultiplier,
                info.conditionMultiplier,
                info.conditionMode or 'unknown',
                info.failedTargetCharge,
                info.fullTargetBase,
                info.fullNormalizedRaw,
                RANGED_RESCUED_DAMAGE_FACTOR * 100,
                info.rescuedRaw,
                info.penetrationQualityFactor
            )) end
        end

        return
    end

    if info.glancingRaw <= 0 then
        logUnconvertedFailedRangedAttack(attack, 'glancing-raw<=0')
        return
    end

    info.penetrationQualityFactor = RANGED_GLANCING_PENETRATION_FACTOR
    glancingAttacks[attack] = info

    attack.damage.health = info.glancingRaw
    attack.strength = 1.0
    attack.successful = true

    if DEBUG_LOGGING then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:RangedGlance] Launcher: %s (%s, %s) | Ammo: %s (%s, %s) | HitPos: %s | WeaponSkillDiag(marksman): %.1f | Agility %.1f => +%.1f%% damage | Rescue roll: %.3f >= %.2f | DerivedDamage x%.3f | Temper x%.3f (%s) | Failed target charge: %.2f | Reconstructed target base: %.2f | Reconstructed normalized raw: %.2f | Glancing %.0f%%: %.2f | Pen quality x%.2f',
            info.weaponName,
            info.weaponId,
            info.weaponClass,
            info.ammoName,
            info.ammoId,
            info.ammoMaterialName,
            info.hitPosPresent and 'yes' or 'no',
            info.weaponSkill,
            info.attributeValue,
            info.attributeBonusPercent,
            roll,
            FAILED_RANGED_RESCUE_CHANCE,
            info.attributeMultiplier,
            info.conditionMultiplier,
            info.conditionMode or 'unknown',
            info.failedTargetCharge,
            info.fullTargetBase,
            info.fullNormalizedRaw,
            RANGED_GLANCING_DAMAGE_FACTOR * 100,
            info.glancingRaw,
            info.penetrationQualityFactor
        )) end
    end
end


local function getUnarmoredSkill(actor)
    if not actor or not NPC.objectIsInstance(actor) then
        return 0.0
    end

    -- Player diagnostics follow the merged Requiem Evasion skill. NPCs still
    -- expose their native Unarmored value until NPC perk progression exists.
    if actor.type == Player and I.RequiemLeveling and type(I.RequiemLeveling.getSkillBase) == 'function' then
        local ok, value = pcall(I.RequiemLeveling.getSkillBase, 'evasion')
        if ok and value ~= nil then return clamp(tonumber(value) or 0.0, 0.0, 100.0) end
    end

    local getter = NPC.stats.skills.unarmored
    if not getter then
        return 0.0
    end

    local ok, stat = pcall(getter, actor)
    if not ok or not stat then
        return 0.0
    end

    return clamp(tonumber(stat.modified) or 0.0, 0.0, 100.0)
end

local function hasAnyEquippedArmor(actor)
    if not actor or not NPC.objectIsInstance(actor) then
        return true
    end

    local okEquipment, equipment = pcall(Actor.getEquipment, actor)
    if not okEquipment or type(equipment) ~= 'table' then
        -- Fail closed: inability to inspect equipment never grants Evasion.
        return true
    end

    for _, item in pairs(equipment) do
        if item then
            local okArmor, isArmor = pcall(Armor.objectIsInstance, item)
            if okArmor and isArmor then
                return true
            end
        end
    end

    return false
end

local function getUnarmoredEvasionChances(actor)
    local skill = getUnarmoredSkill(actor) -- diagnostics / perk requirement only
    local rescueChance = 0.0
    local glanceChance = 0.0

    if actor and actor.type == Player then
        local perks = I.RequiemPerks
        if perks and type(perks.unarmoredEvasionChances) == 'function' then
            local ok, rescue, glance = pcall(perks.unarmoredEvasionChances)
            if ok then
                rescueChance = math.max(0.0, tonumber(rescue) or 0.0)
                glanceChance = math.max(0.0, tonumber(glance) or 0.0)
            end
        end
    end

    return skill, rescueChance, glanceChance
end

local function scalePhysicalAttackDamage(attack, factor)
    if not attack or not attack.damage then
        return 0.0, 0.0, 0.0, 0.0
    end

    local oldHealth = 0.0
    local oldFatigue = 0.0

    if type(attack.damage.health) == 'number' and attack.damage.health > 0 then
        oldHealth = attack.damage.health
        attack.damage.health = attack.damage.health * factor
    end

    if type(attack.damage.fatigue) == 'number' and attack.damage.fatigue > 0 then
        oldFatigue = attack.damage.fatigue
        attack.damage.fatigue = attack.damage.fatigue * factor
    end

    local newHealth =
        type(attack.damage.health) == 'number' and attack.damage.health or 0.0
    local newFatigue =
        type(attack.damage.fatigue) == 'number' and attack.damage.fatigue or 0.0

    return oldHealth, newHealth, oldFatigue, newFatigue
end

local function suppressVanillaUnarmoredProgression(skillId, options)
    if skillId ~= 'unarmored'
        or not options
        or not I.SkillProgression
        or not I.SkillProgression.SKILL_USE_TYPES
        or options.useType ~= I.SkillProgression.SKILL_USE_TYPES.Armor_HitByOpponent
    then
        return
    end

    if DEBUG_LOGGING then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:EvasionXP] Suppressed vanilla Unarmored hit XP | Original gain: %.4f',
            tonumber(options.skillGain) or 0.0
        )) end
    end

    return false
end

local function applyUnarmoredEvasion(attack)
    if not attack
        or not attack.successful
        or not attack.attacker
        or not NPC.objectIsInstance(self)
        or rescuedAttacks[attack]
        or glancingAttacks[attack]
    then
        return
    end

    if attack.sourceType ~= I.Combat.ATTACK_SOURCE_TYPES.Melee
        and attack.sourceType ~= I.Combat.ATTACK_SOURCE_TYPES.Ranged
    then
        return
    end

    -- Evasion exists only for a genuinely armor-free target.
    if hasAnyEquippedArmor(self) then
        return
    end

    local skill, rescueChance, glanceChance =
        getUnarmoredEvasionChances(self)

    if rescueChance <= 0.0 and glanceChance <= 0.0 then
        return
    end

    local roll = math.random()
    local outcome = nil
    local damageFactor = 1.0
    local penetrationQualityFactor = 1.0

    -- The rarer/better Glancing outcome occupies the first slice.
    if roll < glanceChance then
        outcome = 'GLANCING'
        damageFactor = EVASION_GLANCING_DAMAGE_FACTOR
        penetrationQualityFactor = EVASION_GLANCING_PENETRATION_FACTOR
    elseif roll < glanceChance + rescueChance then
        outcome = 'RESCUED'
        damageFactor = EVASION_RESCUED_DAMAGE_FACTOR
        penetrationQualityFactor = EVASION_RESCUED_PENETRATION_FACTOR
    else
        return
    end

    local oldHealth, newHealth, oldFatigue, newFatigue =
        scalePhysicalAttackDamage(attack, damageFactor)

    if oldHealth <= 0.0 and oldFatigue <= 0.0 then
        return
    end

    local info = {
        evasion = true,
        ranged = attack.sourceType == I.Combat.ATTACK_SOURCE_TYPES.Ranged,
        penetrationQualityFactor = penetrationQualityFactor,
        unarmoredSkill = skill,
        evasionRoll = roll,
        rescueChance = rescueChance,
        glanceChance = glanceChance,
        damageFactor = damageFactor,
    }

    if outcome == 'GLANCING' then
        glancingAttacks[attack] = info
    else
        rescuedAttacks[attack] = info
    end

    if DEBUG_LOGGING then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:Evasion] Outcome: %s | Evasion: %.1f | Roll: %.3f | RescueChance: %.1f%% | GlanceChance: %.1f%% | Damage x%.2f | Health %.2f->%.2f | Fatigue %.2f->%.2f | ContactQ x%.2f | Equipped Armor: no',
            outcome,
            skill,
            roll,
            rescueChance * 100,
            glanceChance * 100,
            damageFactor,
            oldHealth,
            newHealth,
            oldFatigue,
            newFatigue,
            penetrationQualityFactor
        )) end
    end
end

local function isHumanUnarmedAttack(attack)
    if not attack
        or attack.sourceType ~= I.Combat.ATTACK_SOURCE_TYPES.Melee
        or attack.weapon
        or not attack.attacker
        or not NPC.objectIsInstance(attack.attacker)
    then
        return false
    end

    -- Werewolves intentionally keep the engine's special claw behavior.
    if NPC.isWerewolf(attack.attacker) then
        return false
    end

    return true
end

local function getHandToHandDamageForCharge(attacker, charge)
    local skill = getWeaponSkillValue(attacker, 'handtohand') -- diagnostics only

    local minMult = tonumber(core.getGMST('fMinHandToHandMult')) or 0.10
    local maxMult = tonumber(core.getGMST('fMaxHandToHandMult')) or 0.50

    charge = clamp(charge or 0.0, 0.0, 1.0)
    local strikeMult = minMult + (maxMult - minMult) * charge
    local effectMult = require('scripts.Requiem.explicit_skill_effects').attackDamageMultiplier(attacker, 'handtohand')

    return UNARMED_REFERENCE_SKILL_EQUIVALENT * strikeMult * effectMult, skill, minMult, maxMult
end

local function normalizeHumanUnarmedDamage(attack)
    if not attack
        or not attack.successful
        or not isHumanUnarmedAttack(attack)
        or rescuedAttacks[attack]
        or glancingAttacks[attack]
        or not attack.damage
    then
        return
    end

    local oldFatigue = 0.0
    local oldHealth = 0.0

    local flatBonus, strength = getHandToHandFlatBonus(attack.attacker)
    local rawCharge = clamp(attack.strength or 1.0, 0.0, 1.0)
    local attackMode, modeDamageMultiplier, syntheticStrength =
        classifyMeleeAttack(rawCharge)

    -- v0.63e: replace native skill-derived H2H magnitude with a fixed Requiem
    -- reference, then let explicit Requiem effects and Strength provide growth.
    local maxMult = tonumber(core.getGMST('fMaxHandToHandMult')) or 0.50
    local effectMult = require('scripts.Requiem.explicit_skill_effects').attackDamageMultiplier(attack.attacker, 'handtohand')
    local referenceRawFull = UNARMED_REFERENCE_SKILL_EQUIVALENT * maxMult * effectMult
    local discreteFlatBonus = flatBonus * modeDamageMultiplier

    if type(attack.damage.fatigue) == 'number' and attack.damage.fatigue > 0 then
        oldFatigue = attack.damage.fatigue
        attack.damage.fatigue =
            referenceRawFull * UNARMED_FATIGUE_DAMAGE_SCALE * modeDamageMultiplier
            + discreteFlatBonus
    end

    if type(attack.damage.health) == 'number' and attack.damage.health > 0 then
        oldHealth = attack.damage.health
        attack.damage.health =
            referenceRawFull * UNARMED_HEALTH_DAMAGE_SCALE * modeDamageMultiplier
            + discreteFlatBonus
    end

    attack.strength = syntheticStrength

    if DEBUG_LOGGING and (oldFatigue > 0 or oldHealth > 0) then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:UnarmedNorm] Mode %s | RawCharge %.2f -> Synthetic %.2f | Damage x%.2f | STR %.1f | H2H flat +%.1f -> +%.1f | Fatigue %.2f -> %.2f | Health %.2f -> %.2f',
            attackMode,
            rawCharge,
            syntheticStrength,
            modeDamageMultiplier,
            strength,
            flatBonus,
            discreteFlatBonus,
            oldFatigue,
            type(attack.damage.fatigue) == 'number' and attack.damage.fatigue or 0.0,
            oldHealth,
            type(attack.damage.health) == 'number' and attack.damage.health or 0.0
        )) end
    end
end

local function convertFailedUnarmedAttack(attack)
    if not FAILED_UNARMED_RESCUE_ENABLED
        or not attack
        or attack.successful
        or not isHumanUnarmedAttack(attack)
    then
        return
    end

    local rescuedFatigue, skill, minMult, maxMult =
        getHandToHandDamageForCharge(
            attack.attacker,
            UNARMED_RESCUED_ATTACK_STRENGTH
        )
    local flatBonus, strength = getHandToHandFlatBonus(attack.attacker)
    rescuedFatigue = rescuedFatigue * UNARMED_FATIGUE_DAMAGE_SCALE
        + flatBonus * UNARMED_RESCUED_ATTACK_STRENGTH

    local fullFatigue =
        getHandToHandDamageForCharge(attack.attacker, 1.0)
    fullFatigue = fullFatigue * UNARMED_FATIGUE_DAMAGE_SCALE
        + flatBonus

    local glancingFatigue =
        fullFatigue * UNARMED_GLANCING_DAMAGE_FACTOR

    local agility = getAgility(attack.attacker)
    local roll = math.random()

    attack.damage = attack.damage or {}
    attack.damage.health = nil
    attack.damage.magicka = nil

    if roll < FAILED_UNARMED_RESCUE_CHANCE then
        if rescuedFatigue <= 0 then
            return
        end

        local info = {
            unarmed = true,
            weaponId = 'none',
            weaponName = 'Unarmed',
            weaponClass = 'Unarmed',
            attackName = getAttackTypeName(attack.type),
            skillId = 'handtohand',
            weaponSkill = skill,
            agility = agility,
            rescuedFatigue = rescuedFatigue,
        }
        rescuedAttacks[attack] = info

        attack.damage.fatigue = rescuedFatigue
        attack.strength = UNARMED_RESCUED_ATTACK_STRENGTH
        attack.successful = true

        if DEBUG_LOGGING then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:UnarmedRescue] HandToHandSkill(diag): %.1f | Agility: %.1f | Rescue roll: %.3f < %.2f | GMST mult %.3f..%.3f | Synthetic Charge: %.2f | FatigueScale x%.2f | Fatigue: %.2f | Health: 0.00 | AP: 0.0%%',
                skill,
                agility,
                roll,
                FAILED_UNARMED_RESCUE_CHANCE,
                minMult,
                maxMult,
                UNARMED_RESCUED_ATTACK_STRENGTH,
                UNARMED_FATIGUE_DAMAGE_SCALE,
                rescuedFatigue
            )) end
        end

        return
    end

    if glancingFatigue <= 0 then
        return
    end

    local info = {
        unarmed = true,
        weaponId = 'none',
        weaponName = 'Unarmed',
        weaponClass = 'Unarmed',
        attackName = getAttackTypeName(attack.type),
        skillId = 'handtohand',
        weaponSkill = skill,
        agility = agility,
        glancingFatigue = glancingFatigue,
    }
    glancingAttacks[attack] = info

    attack.damage.fatigue = glancingFatigue
    attack.strength = UNARMED_GLANCING_ATTACK_STRENGTH
    attack.successful = true

    if DEBUG_LOGGING then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:UnarmedGlance] HandToHandSkill(diag): %.1f | Agility: %.1f | Rescue roll: %.3f >= %.2f | Scaled full fatigue: %.2f | Glancing %.0f%%: %.2f | FatigueScale x%.2f | Health: 0.00 | AP: 0.0%%',
            skill,
            agility,
            roll,
            FAILED_UNARMED_RESCUE_CHANCE,
            fullFatigue,
            UNARMED_GLANCING_DAMAGE_FACTOR * 100,
            glancingFatigue,
            UNARMED_FATIGUE_DAMAGE_SCALE
        )) end
    end
end

local function logUnarmedContact(attack)
    if not DEBUG_LOGGING
        or not attack
        or not attack.successful
        or not isHumanUnarmedAttack(attack)
    then
        return
    end

    local skill = getWeaponSkillValue(attack.attacker, 'handtohand')
    local agility = getAgility(attack.attacker)
    local charge = clamp(attack.strength or 0.0, 0.0, 1.0)

    local health = 0.0
    local fatigue = 0.0
    if attack.damage then
        if type(attack.damage.health) == 'number' then
            health = attack.damage.health
        end
        if type(attack.damage.fatigue) == 'number' then
            fatigue = attack.damage.fatigue
        end
    end

    local outcome = 'CLEAN'
    if rescuedAttacks[attack] then
        outcome = 'RESCUED'
    elseif glancingAttacks[attack] then
        outcome = 'GLANCING'
    end

    if requiemDebugEnabled() then print(string.format(
        '[Requiem:Unarmed] Outcome: %s | HandToHandSkill(diag): %.1f | Agility: %.1f | Charge: %.2f | Incoming Health: %.2f | Incoming Fatigue: %.2f | Human fist AP: 0.0%%',
        outcome,
        skill,
        agility,
        charge,
        health,
        fatigue
    )) end
end

local function buildFailedMeleeContactInfo(attack)
    if not attack
        or attack.successful
        or attack.sourceType ~= I.Combat.ATTACK_SOURCE_TYPES.Melee
        or not attack.weapon
        or not Weapon.objectIsInstance(attack.weapon)
    then
        return nil
    end

    local record = Weapon.record(attack.weapon)
    local damageProfile = MELEE_DAMAGE_PROFILES[record.type]
    if not damageProfile then
        return nil
    end

    local penProfile = WEAPON_PROFILES[record.type]
    local skillId = penProfile and penProfile.skill or 'none'
    local weaponSkill = penProfile and getWeaponSkillValue(attack.attacker, skillId) or 0.0
    local agility = getAgility(attack.attacker)

    local materialName, materialMultiplier = equipmentRuntime.detectWeaponMaterial(attack.weapon)
    local attributeMultiplier, attributeBonusPercent, attributeName, attributeValue =
        getMeleeAttributeDamageData(attack.attacker, record.type)
    local conditionMultiplier = getWeaponConditionMultiplier(attack.weapon, record)

    local directionMultiplier = require('scripts.Requiem.directional_melee')
        .multiplier(record, attack.type, I.Combat)
    local targetMax = equipmentRuntime.getTargetWeaponMax(record, damageProfile, attack.weapon)
        * directionMultiplier

    local targetMin =
        targetMax
        * equipmentRuntime.getTargetWeaponMinRatio(record, damageProfile, attack.weapon)

    local rescuedTargetBase =
        targetMin
        + (targetMax - targetMin) * RESCUED_ATTACK_STRENGTH

    local rescuedRaw =
        rescuedTargetBase
        * attributeMultiplier
        * conditionMultiplier

    local fullNormalizedRaw =
        targetMax
        * attributeMultiplier
        * conditionMultiplier

    local glancingRaw =
        fullNormalizedRaw
        * GLANCING_DAMAGE_FACTOR

    return {
        weaponId = record.id or 'unknown',
        weaponName = record.name or record.id or 'Unknown weapon',
        weaponClass = damageProfile.name,
        attackName = getAttackTypeName(attack.type),
        skillId = skillId,
        weaponSkill = weaponSkill,
        agility = agility,
        materialName = materialName,
        materialMultiplier = materialMultiplier,
        attributeMultiplier = attributeMultiplier,
        attributeBonusPercent = attributeBonusPercent,
        attributeName = attributeName,
        attributeValue = attributeValue,
        conditionMultiplier = conditionMultiplier,
        directionMultiplier = directionMultiplier,
        targetMin = targetMin,
        targetMax = targetMax,
        rescuedTargetBase = rescuedTargetBase,
        rescuedRaw = rescuedRaw,
        fullNormalizedRaw = fullNormalizedRaw,
        glancingRaw = glancingRaw,
    }
end

local function sendConvertedContactSkillUse(
    attack,
    skillId,
    scale,
    outcome
)
    if not attack
        or not attack.attacker
        or not skillId
        or not scale
        or scale <= 0
    then
        return
    end

    local okPlayer, isPlayer = pcall(
        types.Player.objectIsInstance,
        attack.attacker
    )
    if not okPlayer or not isPlayer then
        return
    end

    local okSend, err = pcall(
        attack.attacker.sendEvent,
        attack.attacker,
        CONVERTED_CONTACT_SKILL_EVENT,
        {
            skillId = skillId,
            scale = scale,
            outcome = outcome,
            source = 'melee',
        }
    )

    if DEBUG_LOGGING then
        if okSend then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:ConvertedSkillXP] Queued | Skill: %s | Outcome: %s | Scale x%.2f',
                tostring(skillId),
                tostring(outcome),
                scale
            )) end
        else
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:ConvertedSkillXPError] Skill: %s | Outcome: %s | %s',
                tostring(skillId),
                tostring(outcome),
                tostring(err)
            )) end
        end
    end
end

local function convertFailedMeleeAttack(attack)
    if not FAILED_MELEE_RESCUE_ENABLED then
        return
    end

    local info = buildFailedMeleeContactInfo(attack)
    if not info then
        return
    end

    local roll = math.random()
    info.rescueRoll = roll
    info.rescueChance = FAILED_MELEE_RESCUE_CHANCE

    attack.damage = attack.damage or {}

    if roll < FAILED_MELEE_RESCUE_CHANCE then
        if info.rescuedRaw <= 0 then
            return
        end

        rescuedAttacks[attack] = info

        -- OpenMW 0.51 ignores failed-attack damage/strength, so we reconstruct a
        -- conservative medium-power contact and promote it before stock onHit.
        attack.damage.health = info.rescuedRaw
        attack.strength = RESCUED_ATTACK_STRENGTH
        attack.successful = true

        sendConvertedContactSkillUse(
            attack,
            info.skillId,
            CONVERTED_MELEE_RESCUE_SKILL_XP_SCALE,
            'RESCUED'
        )

        if DEBUG_LOGGING then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:Rescue] Weapon: %s (%s, %s) | Attack: %s | WeaponSkillDiag(%s): %.1f | %s %.1f => +%.1f%% damage | Rescue roll: %.3f < %.2f | Material: %s x%.2f | DerivedDamage x%.3f | Temper x%.3f | Synthetic Charge: %.2f | Target base: %.2f | Rescued raw: %.2f',
                info.weaponName,
                info.weaponId,
                info.weaponClass,
                info.attackName,
                info.skillId,
                info.weaponSkill,
                info.attributeName,
                info.attributeValue,
                info.attributeBonusPercent,
                roll,
                FAILED_MELEE_RESCUE_CHANCE,
                info.materialName,
                info.materialMultiplier,
                info.attributeMultiplier,
                info.conditionMultiplier,
                RESCUED_ATTACK_STRENGTH,
                info.rescuedTargetBase,
                info.rescuedRaw
            )) end
        end

        return
    end

    if info.glancingRaw <= 0 then
        return
    end

    glancingAttacks[attack] = info

    attack.damage.health = info.glancingRaw
    attack.strength = GLANCING_ATTACK_STRENGTH
    attack.successful = true

    sendConvertedContactSkillUse(
        attack,
        info.skillId,
        CONVERTED_MELEE_GLANCE_SKILL_XP_SCALE,
        'GLANCING'
    )

    if DEBUG_LOGGING then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:Glance] Weapon: %s (%s, %s) | Attack: %s | WeaponSkillDiag(%s): %.1f | %s %.1f => +%.1f%% damage | Rescue roll: %.3f >= %.2f | Material: %s x%.2f | DerivedDamage x%.3f | Temper x%.3f | Full normalized raw: %.2f | Glancing %.0f%%: %.2f | Penetration charge uses x%.2f',
            info.weaponName,
            info.weaponId,
            info.weaponClass,
            info.attackName,
            info.skillId,
            info.weaponSkill,
            info.attributeName,
            info.attributeValue,
            info.attributeBonusPercent,
            roll,
            FAILED_MELEE_RESCUE_CHANCE,
            info.materialName,
            info.materialMultiplier,
            info.attributeMultiplier,
            info.conditionMultiplier,
            info.fullNormalizedRaw,
            GLANCING_DAMAGE_FACTOR * 100,
            info.glancingRaw,
            0.5 + 0.5 * GLANCING_ATTACK_STRENGTH
        )) end
    end
end


local function getRangedPenetrationData(attack, weaponRecord)
    local ammoRecord = nil
    local ammoName = 'None'
    local ammoId = 'none'
    local ammoMaterialName = ammoBalance.default.name
    local ammoPen = ammoBalance.default.penetration

    if weaponRecord and weaponRecord.type == Weapon.TYPE.MarksmanThrown then
        ammoRecord = weaponRecord
    else
        ammoRecord = getAmmoRecord(attack)
    end

    if ammoRecord then
        ammoName = ammoRecord.name or ammoRecord.id or 'Unknown ammo'
        ammoId = ammoRecord.id or tostring(attack and attack.ammo or 'unknown')
        local _
        ammoMaterialName, _, ammoPen = equipmentRuntime.detectAmmoMaterial(ammoRecord)
    elseif attack and attack.ammo then
        ammoName = tostring(attack.ammo)
        ammoId = tostring(attack.ammo)
    end

    local launcherFactor = 1.0
    if weaponRecord then
        launcherFactor = RANGED_LAUNCHER_PEN_FACTOR[weaponRecord.type] or 1.0

        if weaponRecord.type == Weapon.TYPE.MarksmanCrossbow then
            ammoPen = ammoBalance.crossbowPenetration[ammoMaterialName]
                or ammoBalance.crossbowPenetration.Neutral
        elseif weaponRecord.type == Weapon.TYPE.MarksmanThrown then
            ammoPen = THROWN_PENETRATION
            launcherFactor = 1.0
        end
    end

    return {
        ammoName = ammoName,
        ammoId = ammoId,
        ammoMaterialName = ammoMaterialName,
        ammoPen = ammoPen,
        launcherFactor = launcherFactor,
    }
end

local function getNominalPenetration(profile, _attackType)
    if not profile then return UNKNOWN_WEAPON_PENETRATION end
    if profile.ranged then return ammoBalance.default.penetration end
    -- Melee weapon profiles never grant AP by themselves in v0.67.
    return 0.0
end

getBoundDisruptionPercent = function(weapon)
    if not weapon or not Weapon.objectIsInstance(weapon) then return 0.0 end
    local api = I.RequiemBoundWeapons
    if not api or type(api.getTraitsForItem) ~= 'function' then return 0.0 end
    local ok, traits = pcall(api.getTraitsForItem, weapon)
    if not ok or type(traits) ~= 'table' or traits.mysticDisruption ~= true then return 0.0 end
    local cfg = (((balance.perks or {}).conjuration or {}).mysticDisruption or {})
    return math.max(0.0, tonumber(cfg.armorPenetrationPercent) or 20.0)
end

local function getMeleeArmorPenetrationMode(attack)
    local damageInfo = attack and damageInfoByAttack[attack]
    if damageInfo and damageInfo.attackMode == 'POWER' then
        return 'POWER', POWER_MELEE_AP_MULTIPLIER
    elseif damageInfo and damageInfo.attackMode == 'NORMAL' then
        return 'NORMAL', NORMAL_MELEE_AP_MULTIPLIER
    end

    -- Fallback for reconstructed/custom melee hits. Successful normal combat
    -- has damageInfoByAttack, so this only interprets our synthetic strengths.
    local strength = clamp(attack and attack.strength or 0.0, 0.0, 1.0)
    local normalStrength = clamp(tonumber(attackModeCfg.normalSyntheticStrength) or 0.50, 0.0, 1.0)
    local powerStrength = clamp(tonumber(attackModeCfg.powerSyntheticStrength) or 1.00, 0.0, 1.0)
    local midpoint = (normalStrength + powerStrength) * 0.5
    if strength >= midpoint then
        return 'POWER', POWER_MELEE_AP_MULTIPLIER
    end
    return 'NORMAL', NORMAL_MELEE_AP_MULTIPLIER
end

local function getChargeFactor(profile, charge)
    if profile and profile.useCharge == false then
        return 1.0
    end

    charge = clamp(charge or 1.0, 0.0, 1.0)
    return 0.5 + 0.5 * charge
end

local function buildPenetrationInfo(attack)
    local info = {
        sourceName = 'None',
        weaponId = 'none',
        weaponName = 'Unarmed',
        weaponClass = 'Unarmed',
        attackName = 'N/A',
        charge = 1.0,
        nominalPen = 0.0,
        chargeFactor = 1.0,
        expertise = 1.0,
        expertiseMode = 'None',
        weaponSkill = 100.0,
        agility = 100.0,
        skillId = 'none',
        weaponSubtype = 'none',
        penetratingAttack = 'none',
        attackMatchesPenetratingDirection = false,
        perkPenPercent = 0.0,
        magicPenPercent = 0.0,
        totalExplicitPenPercent = 0.0,
        attackMode = 'N/A',
        finalPen = 0.0,
        penetrationCapped = false,
        ammoName = 'None',
        ammoId = 'none',
        ammoMaterialName = 'None',
        launcherFactor = 1.0,
        qualityFactor = 1.0,
        rescued = false,
        glancing = false,
        evasion = false,
        unarmoredSkill = 0.0,
    }

    if not attack then
        return info
    end

    info.sourceName = getSourceTypeName(attack.sourceType)
    info.attackName = getAttackTypeName(attack.type)
    info.charge = clamp(attack.strength or 1.0, 0.0, 1.0)
    info.rescued = rescuedAttacks[attack] ~= nil
    info.glancing = glancingAttacks[attack] ~= nil

    local reconstructedOutcome = rescuedAttacks[attack] or glancingAttacks[attack]
    if reconstructedOutcome
        and reconstructedOutcome.penetrationQualityFactor
    then
        info.qualityFactor = reconstructedOutcome.penetrationQualityFactor
    end

    info.evasion = reconstructedOutcome and reconstructedOutcome.evasion == true or false
    info.unarmoredSkill =
        reconstructedOutcome and reconstructedOutcome.unarmoredSkill or 0.0

    if attack.sourceType == I.Combat.ATTACK_SOURCE_TYPES.Magic then
        info.weaponName = 'Magic'
        info.weaponClass = 'Magic'
        return info
    end

    local profile = nil

    local record = nil
    if attack.sourceType == I.Combat.ATTACK_SOURCE_TYPES.Ranged then
        record = resolveRangedWeaponRecord(attack)
    else
        record = select(1, tryGetLiveWeaponRecord(attack.weapon))
    end

    if record then
        info.weaponId = record.id or 'unknown'
        info.weaponName = record.name or record.id or 'Unknown weapon'

        profile = WEAPON_PROFILES[record.type]

        if profile then
            info.weaponClass = profile.name
            info.skillId = profile.skill or 'none'

            if attack.sourceType == I.Combat.ATTACK_SOURCE_TYPES.Ranged and profile.ranged then
                local rangedPen = getRangedPenetrationData(attack, record)
                local disruptionPercent = getBoundDisruptionPercent(attack.weapon)
                info.nominalPen = rangedPen.ammoPen + disruptionPercent / 100.0
                info.totalExplicitPenPercent = disruptionPercent
                info.magicPenPercent = 0.0
                info.boundWeaponPenPercent = disruptionPercent
                info.ammoName = rangedPen.ammoName
                info.ammoId = rangedPen.ammoId
                info.ammoMaterialName = rangedPen.ammoMaterialName
                info.launcherFactor = rangedPen.launcherFactor
            elseif attack.sourceType == I.Combat.ATTACK_SOURCE_TYPES.Melee then
                info.weaponSubtype = profile.subtype or 'unknown'
                info.penetratingAttack = profile.penetratingAttack or 'none'
                local attackKey = require('scripts.Requiem.weapon_specializations')
                    .attackKey(attack.type, I.Combat)
                info.attackMatchesPenetratingDirection =
                    attackKey ~= nil and attackKey == profile.penetratingAttack

                local totalPercent, perkPercent, magicPercent =
                    getMeleeExplicitArmorPenetrationPercent(attack.attacker, profile)
                local disruptionPercent = getBoundDisruptionPercent(attack.weapon)
                local combinedPercent = totalPercent + disruptionPercent
                info.totalExplicitPenPercent = combinedPercent
                info.perkPenPercent = perkPercent
                info.magicPenPercent = magicPercent
                info.boundWeaponPenPercent = disruptionPercent
                info.nominalPen = info.attackMatchesPenetratingDirection
                    and combinedPercent / 100.0 or 0.0
            else
                info.nominalPen = getNominalPenetration(profile, attack.type)
            end
        else
            info.weaponClass = 'UnknownWeaponType'
            info.nominalPen = UNKNOWN_WEAPON_PENETRATION
        end

        -- Melee keeps the stronger melee Expertise model.
        if attack.sourceType == I.Combat.ATTACK_SOURCE_TYPES.Melee and profile then
            info.expertise, info.weaponSkill, info.agility =
                getExpertise(attack.attacker, profile.skill)
            info.expertiseMode = 'Melee'
        elseif attack.sourceType == I.Combat.ATTACK_SOURCE_TYPES.Ranged and profile then
            info.expertise,
            info.weaponSkill,
            info.agility,
            info.expertiseMode =
                getRangedExpertise(attack.attacker, record.type)
        end
    else
        if attack.attacker and Creature.objectIsInstance(attack.attacker) then
            info.weaponName = 'Creature natural attack'
            info.weaponClass = 'CreatureUnarmed'
            info.nominalPen = CREATURE_UNARMED_PENETRATION
        else
            info.weaponName = 'Unarmed'
            info.weaponClass = 'Unarmed'
            info.skillId = 'handtohand'
            info.weaponSkill = getWeaponSkillValue(attack.attacker, 'handtohand')
            info.agility = getAgility(attack.attacker)
            info.expertise = 1.0
            info.expertiseMode = 'Unarmed-fixed'
            info.nominalPen = UNARMED_PENETRATION
        end
    end

    if attack.sourceType == I.Combat.ATTACK_SOURCE_TYPES.Melee then
        info.attackMode, info.chargeFactor = getMeleeArmorPenetrationMode(attack)
    else
        info.chargeFactor = getChargeFactor(profile, info.charge)
    end

    local damageInfo = attack and damageInfoByAttack[attack] or nil
    local sneakInfo = damageInfo and damageInfo.sneakAttack or nil
    local sneakPen = sneakInfo and sneakInfo.eligible == true
        and math.max(0.0, tonumber(sneakInfo.armorPenetrationPercent) or 0.0) / 100.0
        or 0.0
    info.sneakAttack = sneakInfo
    info.sneakPenetration = sneakPen

    local uncappedPen =
        info.nominalPen
        * info.launcherFactor
        * info.chargeFactor
        * info.expertise
        * info.qualityFactor
        + sneakPen
    if ARMOR_PENETRATION_ENABLED then
        info.finalPen = clamp(uncappedPen, 0.0, MAX_ARMOR_PENETRATION)
        info.penetrationCapped = uncappedPen > MAX_ARMOR_PENETRATION
    else
        info.finalPen = 0.0
        info.penetrationCapped = false
    end

    return info
end

local function logFailedMeleeAttack_UNUSED(attack)
    if not DEBUG_LOGGING
        or not attack
        or attack.successful
        or attack.sourceType ~= I.Combat.ATTACK_SOURCE_TYPES.Melee
    then
        return
    end

    local weaponName = 'Unarmed'
    local weaponId = 'none'
    local weaponClass = 'Unarmed'
    local skillId = 'none'
    local weaponSkill = 0.0

    if attack.weapon and Weapon.objectIsInstance(attack.weapon) then
        local record = Weapon.record(attack.weapon)
        local profile = WEAPON_PROFILES[record.type]
        weaponName = record.name or record.id or 'Unknown weapon'
        weaponId = record.id or 'unknown'
        weaponClass = profile and profile.name or 'UnknownWeaponType'
        skillId = profile and profile.skill or 'none'
        weaponSkill = profile and getWeaponSkillValue(attack.attacker, profile.skill) or 0.0
    end

    local agility = getAgility(attack.attacker)
    local healthDamage = 0.0
    if attack.damage and type(attack.damage.health) == 'number' then
        healthDamage = attack.damage.health
    end

    if requiemDebugEnabled() then print(string.format(
        '[Requiem:Miss] Weapon: %s (%s, %s) | Attack: %s | ChargeField: %.2f | WeaponSkillDiag(%s): %.1f | Agility: %.1f | Incoming health field: %.2f | v0.6 leaves failed attack untouched',
        weaponName,
        weaponId,
        weaponClass,
        getAttackTypeName(attack.type),
        clamp(attack.strength or 0.0, 0.0, 1.0),
        skillId,
        weaponSkill,
        agility,
        healthDamage
    )) end
end

local function logArmorHit(rawDamage, armorRating, baseDR, finalDR, formulaDamage, appliedDamage, penInfo)
    if not DEBUG_LOGGING then
        return
    end

    local drCapTag = ''
    if baseDR >= MAX_DAMAGE_REDUCTION then
        drCapTag = ' [BASE DR CAP]'
    end

    local penCapTag = ''
    if penInfo.penetrationCapped then
        penCapTag = ' [PEN CAP]'
    end

    local outcomeTag = ''
    if penInfo.evasion and penInfo.rescued then
        outcomeTag = string.format(
            ' | EVASION-RESCUED(Unarmored %.1f)',
            penInfo.unarmoredSkill
        )
    elseif penInfo.evasion and penInfo.glancing then
        outcomeTag = string.format(
            ' | EVASION-GLANCING(Unarmored %.1f)',
            penInfo.unarmoredSkill
        )
    elseif penInfo.rescued then
        outcomeTag = ' | RESCUED'
    elseif penInfo.glancing then
        outcomeTag = ' | GLANCING'
    end

    local rangedTag = ''
    if penInfo.sourceName == 'Ranged' then
        rangedTag = string.format(
            ' | Ammo: %s (%s, %s) | Launcher AP x%.2f | ContactQ x%.2f | RangedExpertise(%s) x%.3f',
            penInfo.ammoName,
            penInfo.ammoId,
            penInfo.ammoMaterialName,
            penInfo.launcherFactor,
            penInfo.qualityFactor,
            penInfo.expertiseMode,
            penInfo.expertise
        )
    end

    local meleePenTag = ''
    if penInfo.sourceName == 'Melee' then
        meleePenTag = string.format(
            ' | APMode %s x%.2f | Subtype %s | PenDir %s match=%s | Sources perk %.1f + magic %.1f = %.1f',
            tostring(penInfo.attackMode),
            penInfo.chargeFactor,
            tostring(penInfo.weaponSubtype),
            tostring(penInfo.penetratingAttack),
            tostring(penInfo.attackMatchesPenetratingDirection),
            tonumber(penInfo.perkPenPercent) or 0.0,
            tonumber(penInfo.magicPenPercent) or 0.0,
            tonumber(penInfo.totalExplicitPenPercent) or 0.0
        )
    end

    local normTag = ''
    if currentAttack then
        local damageInfo = damageInfoByAttack[currentAttack]
        if damageInfo then
            if damageInfo.ranged then
                normTag = string.format(
                    ' | RangedNorm: %s/%s + %s/%s | AGI %.1f +%.1f%% | %.2f->%.2f',
                    damageInfo.weaponClass,
                    damageInfo.materialName,
                    damageInfo.ammoName,
                    damageInfo.ammoMaterialName,
                    damageInfo.attributeValue,
                    damageInfo.attributeBonusPercent,
                    damageInfo.originalRaw,
                    damageInfo.normalizedRaw
                )
            else
                normTag = string.format(
                    ' | DamageNorm: %s/%s x%.2f | %s %.1f +%.1f%% | %.2f->%.2f',
                    damageInfo.weaponClass,
                    damageInfo.materialName,
                    damageInfo.materialMultiplier,
                    damageInfo.attributeName,
                    damageInfo.attributeValue,
                    damageInfo.attributeBonusPercent,
                    damageInfo.originalRaw,
                    damageInfo.normalizedRaw
                )
            end
            if type(damageInfo.sneakAttack) == 'table' and damageInfo.sneakAttack.eligible == true then
                normTag = normTag .. string.format(
                    ' | SneakAuth x%.2f AP+%.1f%% native=%s',
                    tonumber(damageInfo.sneakAttack.damageMultiplier) or 1.0,
                    tonumber(damageInfo.sneakAttack.armorPenetrationPercent) or 0.0,
                    tostring(damageInfo.sneakAttack.nativeCriticalStatus or '?')
                )
            end
        end
    end

    if requiemDebugEnabled() then print(string.format(
        '[Requiem:Armor] Source: %s | Weapon: %s (%s, %s) | Attack: %s | Charge: %.2f | Nominal Pen: %.1f%% | Factor x%.2f | WeaponSkillDiag(%s): %.1f | ExplicitScale x%.3f | Final Pen: %.1f%%%s | AR: %.2f | Base DR: %.1f%%%s | Final DR: %.1f%% | Raw: %.2f | After formula: %.2f | Applied: %.2f%s%s%s%s',
        penInfo.sourceName,
        penInfo.weaponName,
        penInfo.weaponId,
        penInfo.weaponClass,
        penInfo.attackName,
        penInfo.charge,
        penInfo.nominalPen * 100,
        penInfo.chargeFactor,
        penInfo.skillId,
        penInfo.weaponSkill,
        penInfo.expertise,
        penInfo.finalPen * 100,
        penCapTag,
        armorRating,
        baseDR * 100,
        drCapTag,
        finalDR * 100,
        rawDamage,
        formulaDamage,
        appliedDamage,
        normTag,
        outcomeTag,
        rangedTag,
        meleePenTag
    )) end
end

function mageArmorRuntime.wardPhysicalReduction(actor)
    -- Arcane Ward physical protection is a multiplicative layer applied after
    -- armor. It is therefore unaffected by armor penetration, matching the
    -- Requiem-style ward behavior we are adapting.
    if actor ~= self then return 0.0 end
    local iface = I.RequiemReflectChannel
    if not iface or type(iface.getPhysicalDamageReductionPercent) ~= 'function' then return 0.0 end
    local ok, percent = pcall(iface.getPhysicalDamageReductionPercent)
    if not ok then return 0.0 end
    return clamp((tonumber(percent) or 0.0) / 100.0, 0.0, 0.95)
end

function mageArmorRuntime.specialPhysicalReduction(actor)
    local pureReduction = pure.multiplicativeReduction(actor, 'lessPhysicalDamage')
    local pureDR = clamp((tonumber(pureReduction and pureReduction.reductionPercent) or 0.0) / 100.0, 0.0, 0.99)
    local wardDR = mageArmorRuntime.wardPhysicalReduction(actor)
    local combined = 1.0 - (1.0 - pureDR) * (1.0 - wardDR)
    return clamp(combined, 0.0, 0.99), pureDR, wardDR
end

local function adjustDamageForArmor(damage, actor)
    actor = actor or self

    if damage <= 0 then
        return damage
    end

    local armorRating = I.Combat.getArmorRating(actor)
    local penInfo = buildPenetrationInfo(currentAttack)

    -- v0.6 core change:
    -- cap armor protection first, THEN penetration reduces that protection.
    local baseDR = clamp(
        armorRating * DAMAGE_REDUCTION_PER_AR,
        0.0,
        MAX_DAMAGE_REDUCTION
    )

    local finalDR = baseDR * (1.0 - penInfo.finalPen)
    local armorDamage = damage * (1.0 - finalDR)

    local specialDR, purePhysicalDR, wardDR = mageArmorRuntime.specialPhysicalReduction(actor)
    local formulaDamage = armorDamage * (1.0 - specialDR)

    if DEBUG_LOGGING and specialDR > 0.0001 then
        if requiemDebugEnabled() then print(string.format('[Requiem:SpecialPhysical] pure=%.1f%% | ward=%.1f%% | combined=%.1f%% | before=%.2f | after=%.2f | armorPenetrationAffectsSpecial=false',
            purePhysicalDR * 100.0, wardDR * 100.0, specialDR * 100.0, armorDamage, formulaDamage)) end
    end

    local appliedDamage = formulaDamage
    if currentAttack then
        appliedDamage = math.max(formulaDamage, 1.0)
    end

    logArmorHit(
        damage,
        armorRating,
        baseDR,
        finalDR,
        formulaDamage,
        appliedDamage,
        penInfo
    )

    return formulaDamage
end

local function applyArmor(attack)
    local previousAttack = currentAttack
    currentAttack = attack

    local ok, err = pcall(baseCombat.applyArmor, attack)

    currentAttack = previousAttack
    damageInfoByAttack[attack] = nil
    rescuedAttacks[attack] = nil
    glancingAttacks[attack] = nil

    if not ok then
        error(err)
    end
end

-- v0.43 physical hit response -------------------------------------------------
--
-- OpenMW 0.51 does not expose CreatureStats hit-recovery/knockdown setters to
-- Lua. We therefore keep Actor._onHit as the authority for damage, hostility,
-- death attribution and hit side effects, while controlling its visible
-- physical response in two engine-safe layers:
--   * stock AGI knockdown is disabled by neutral GMST iKnockDownOddsBase=100;
--   * unwanted stock hit-recovery animations are accelerated to near-instant;
--   * a chosen stagger keeps normal hit-animation speed;
--   * ordinary Impact never rolls knockdown (v0.86+);
--   * explicit knockdowns temporarily push Fatigue below zero, letting the
--     stock character controller enter its real knockout/ground state, then
--     restore exactly the injected Fatigue after a short duration.
--
-- This avoids writing movement controls and does not replay damage.

local pendingImpactOutcome = nil
local pendingImpactTtl = 0.0
local customKnockdownTimer = 0.0
local injectedKnockdownFatigue = 0.0
local pendingBullRushImpact = nil
local ordinaryStaggerLockout = 0.0
-- OpenMW 0.51 has no Lua setter for CreatureStats.knockedDown. Alcohol falls
-- therefore use the stock humanoid `knockdown` animation as an exclusive
-- scripted group. v0.96z81by deliberately does NOT write player controls while
-- the group is active: playQueued itself owns lower-body movement. A watchdog
-- cancels/clears only our knockdown at the requested recovery time so the
-- scripted animation can never leave the player movement-locked afterwards.
-- v0.96z81bz also slows the full recovery animation and reserves this path for
-- the final (severe) alcohol stage; strong intoxication no longer requests falls.
local scriptedAlcoholFallTimer = 0.0
local scriptedAlcoholFallGroup = nil

local function getDynamicMaximum(stat)
    if not stat then
        return 0.0
    end
    return math.max(
        0.0,
        (tonumber(stat.base) or 0.0) + (tonumber(stat.modifier) or 0.0)
    )
end

local function predictFinalPhysicalHealthDamage(attack)
    if not attack or not attack.damage then
        return 0.0
    end
    local rawDamage = tonumber(attack.damage.health) or 0.0
    if rawDamage <= 0.0 then
        return 0.0
    end

    -- This mirrors Requiem adjustDamageForArmor without triggering its armor
    -- condition/sound/skill side effects a second time. Difficulty is assumed
    -- to be 0 throughout this project, so no difficulty term is needed here.
    local armorRating = I.Combat.getArmorRating(self)
    local penInfo = buildPenetrationInfo(attack)
    local baseDR = clamp(
        armorRating * DAMAGE_REDUCTION_PER_AR,
        0.0,
        MAX_DAMAGE_REDUCTION
    )
    local finalDR = baseDR * (1.0 - penInfo.finalPen)
    local specialDR = mageArmorRuntime.specialPhysicalReduction(self)
    return math.max(rawDamage * (1.0 - finalDR) * (1.0 - specialDR), 1.0)
end

local function awardDefensiveTrainingFromHit(attack)
    if self.type ~= Player
        or defenseSkillTrainingCfg.enabled == false
        or not attack
        or not attack.successful
        or not attack.attacker
        or (attack.sourceType ~= I.Combat.ATTACK_SOURCE_TYPES.Melee
            and attack.sourceType ~= I.Combat.ATTACK_SOURCE_TYPES.Ranged)
    then
        return
    end

    local finalHealthDamage = predictFinalPhysicalHealthDamage(attack)
    local minimum = math.max(0.0, tonumber(defenseSkillTrainingCfg.minimumHealthDamage) or 1.0)
    if finalHealthDamage + 1e-9 < minimum then return end

    local cappedDamage = math.min(
        finalHealthDamage,
        math.max(minimum, tonumber(defenseSkillTrainingCfg.healthDamageCap) or 50.0)
    )
    local rawXp = cappedDamage
        * math.max(0.0, tonumber(defenseSkillTrainingCfg.xpPerHealthDamage) or 0.010)
    if rawXp <= 0.0 then return end

    local profile = defenseTraining.getProfile(self)
    local skillId = profile.skillId or 'evasion'
    local leveling = I.RequiemLeveling
    if not leveling or type(leveling.addSkillUseXp) ~= 'function' then return end

    local ok, success, awarded, category, learningMult = pcall(
        leveling.addSkillUseXp,
        skillId,
        rawXp,
        'physical-hit'
    )
    if not ok or success ~= true then return end

    if defenseSkillTrainingCfg.debug == true then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:DefenseSkillXP] %s | final health damage %.2f (cap %.1f) | raw %.3f | learning %s x%.2f | awarded %.3f | body armor effective %.1f',
            tostring(skillId), finalHealthDamage,
            tonumber(defenseSkillTrainingCfg.healthDamageCap) or 50.0,
            rawXp, tostring(category or 'Other'), tonumber(learningMult) or 1.0,
            tonumber(awarded) or rawXp,
            tonumber(profile.effectiveBodyArmorWeight) or 0.0
        )) end
    end
end

local function startCustomKnockdown(durationOverride)
    local fatigue = Actor.stats.dynamic.fatigue(self)
    if not fatigue then
        return false
    end

    local current = tonumber(fatigue.current) or 0.0
    if current < 0.0 then
        -- Already knocked out by genuine Fatigue loss (e.g. Hand-to-Hand).
        return false
    end

    local maximum = getDynamicMaximum(fatigue)
    local reserve = math.max(
        tonumber(impactCfg.knockdownFatigueReserveMinimum) or 25.0,
        maximum * math.max(
            0.0,
            tonumber(impactCfg.knockdownFatigueReserveMaxMultiplier) or 1.0
        )
    )
    local floorValue = -math.max(0.001, reserve)
    injectedKnockdownFatigue = current - floorValue
    fatigue.current = floorValue
    customKnockdownTimer = math.max(
        0.05,
        tonumber(durationOverride) or tonumber(impactCfg.knockdownDurationSeconds) or 1.50
    )
    return true
end

local function queueImpactOutcome(outcome)
    pendingImpactOutcome = outcome
    pendingImpactTtl = math.max(
        0.05,
        tonumber(impactCfg.pendingAnimationWindowSeconds) or 0.75
    )
end

local function prepareImpactResponse(attack)
    -- v0.70c Bull Rush enters the normal OpenMW Hit path with Fatigue-only
    -- damage solely to get the engine-owned hit-recovery/knockout state. Its
    -- stagger decision was already resolved from the mass ratio by the player
    -- controller, so do not run Guard/Armor/normal random Impact again.
    if pendingBullRushImpact then
        local outcome = tostring(pendingBullRushImpact.outcome or 'STAGGER')
        if pendingBullRushImpact.kind == 'ALCOHOL_FALL' then
            -- A direct Lua write to Fatigue below zero does NOT make OpenMW 0.51
            -- enter the knockout state by itself. Alcohol therefore uses a harmless
            -- synthetic Fatigue-only hit. The native hit pipeline sees Fatigue cross
            -- below zero and starts the real knockout animation/state; the exact
            -- synthetic Fatigue amount is restored when customKnockdownTimer expires.
            queueImpactOutcome('KNOCKDOWN')
        elseif outcome == 'KNOCKDOWN' then
            if startCustomKnockdown() then
                queueImpactOutcome('KNOCKDOWN')
            else
                queueImpactOutcome('STAGGER')
            end
        else
            queueImpactOutcome('STAGGER')
        end
        if DEBUG_LOGGING then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:BullRushVictim] IMPACT RESPONSE | kind=%s | outcome=%s | attackerMass=%.1f targetMass=%.1f | fatigueDamage=%.1f',
                tostring(pendingBullRushImpact.kind or 'BULL_RUSH'), outcome,
                tonumber(pendingBullRushImpact.attackerMass) or 0.0,
                tonumber(pendingBullRushImpact.targetMass) or 0.0,
                tonumber(pendingBullRushImpact.fatigueDamage) or 0.0
            )) end
        end
        pendingBullRushImpact = nil
        return
    end

    if impactCfg.replaceNativePhysicalHitResponse == false
        or not attack
        or not attack.successful
        or not attack.attacker
        or (attack.sourceType ~= I.Combat.ATTACK_SOURCE_TYPES.Melee
            and attack.sourceType ~= I.Combat.ATTACK_SOURCE_TYPES.Ranged)
    then
        return
    end

    -- v0.44 Guard lives after Requiem contact/damage normalization but before
    -- Armor/AP and Impact. prepareImpactResponse is intentionally the last
    -- Requiem onHit handler, so RESCUED/GLANCING/CLEAN RAW is already final
    -- when the Guard interface sees it. Guard mutates attack.damage in-place;
    -- base Combat.applyArmor later receives only the surviving RAW.
    if I.RequiemGuard and I.RequiemGuard.applyToAttack then
        I.RequiemGuard.applyToAttack(attack)
    end

    local health = Actor.stats.dynamic.health(self)
    if not health then
        return
    end

    local currentHealth = tonumber(health.current) or 0.0
    local maxHealth = getDynamicMaximum(health)
    local finalHealthDamage = predictFinalPhysicalHealthDamage(attack)
    if finalHealthDamage <= 0.0 or maxHealth <= 0.0 then
        -- Physical contacts that deal only Fatigue (normal Hand-to-Hand before
        -- knockout) have zero Requiem health-impact, so suppress the stock
        -- always-on hit-recovery. If the Fatigue hit itself crosses below zero,
        -- the character controller will choose its knockout state instead.
        queueImpactOutcome('NONE')
        return
    end

    -- Lethal blows transition to death; a recoil/knockdown roll is irrelevant.
    if finalHealthDamage >= currentHealth then
        queueImpactOutcome('NONE')
        return
    end

    local fatigue = Actor.stats.dynamic.fatigue(self)
    if fatigue and (tonumber(fatigue.current) or 0.0) < 0.0 then
        -- Preserve genuine exhaustion/Hand-to-Hand knockout behavior.
        return
    end

    local staggerData = impactModel.calculateOrdinaryStagger(
        self, attack, damageInfoByAttack[attack], finalHealthDamage, maxHealth
    )
    local staggerChance = staggerData.chance

    -- v0.72 Juggernaut: classic 90% incoming stagger resistance is adapted to
    -- the custom Requiem Impact system as a multiplier on ordinary stagger
    -- chance. v0.87 Impact Resistance is already included in staggerData; Juggernaut
    -- remains a separate capstone multiplier and also helps special knockdown.
    local victimStaggerMultiplier = 1.0
    local victimPerks = I.RequiemPerks
    if victimPerks and type(victimPerks.incomingStaggerChanceMultiplier) == 'function' then
        local ok, value = pcall(victimPerks.incomingStaggerChanceMultiplier)
        if ok then victimStaggerMultiplier = math.max(0.0, tonumber(value) or 1.0) end
    end
    staggerChance = staggerChance * victimStaggerMultiplier

    -- v0.96z43 Power Shot: an actor's Marksman 75 control perk contributes a
    -- strong ranged stagger roll. Keep the generic Impact model as the floor so
    -- crossbows/heavy impacts still retain their physical identity. The perk roll
    -- is reduced by the same Impact Resistance / body-size logic, and creatures
    -- above the configured size threshold receive no Power Shot bonus at all.
    local marksmanCfg = ((balance.perks or {}).marksman or {})
    local powerShotCfg = marksmanCfg.powerShot or {}
    local attackerMarksman = getMarksmanActorSnapshot(attack.attacker)
    local actorPowerShot = attack.sourceType == I.Combat.ATTACK_SOURCE_TYPES.Ranged
        and type(attackerMarksman) == 'table'
        and attackerMarksman.powerShot == true
    local powerShotChance = 0.0
    if actorPowerShot then
        local maximumSize = math.max(0.0, tonumber(powerShotCfg.maximumTargetBodySizeFactor) or 2.0)
        local sizeFactor = tonumber(staggerData.sizeFactor) or 1.0
        if sizeFactor <= maximumSize then
            powerShotChance = math.max(0.0, tonumber(powerShotCfg.staggerChancePercent) or 70.0)
                * math.min(1.0, math.max(0.0, tonumber(staggerData.sizeMultiplier) or 1.0))
                * math.max(0.0, tonumber(staggerData.impactResistanceMultiplier) or 1.0)
                * victimStaggerMultiplier
            staggerChance = math.max(staggerChance, powerShotChance)
        end
    end

    -- Requiem exhaustion: a physical attacker at critically low Fatigue can
    -- still deal damage, but no longer has the body control to stagger or
    -- knock an opponent down. This applies equally to the player and NPCs.
    local attackerExhausted, attackerFatigueRatio, exhaustionThreshold =
        impactModel.getAttackerExhaustion(attack)
    if attackerExhausted then
        staggerChance = 0.0
    end
    if ordinaryStaggerLockout > 0.0 then
        staggerChance = 0.0
    end

    -- v0.87 melee capstones are explicit knockdown ATTEMPTS. They resolve only
    -- after Guard/Armor confirms a surviving health hit; exhaustion suppresses
    -- them; Impact Resistance/size can resist the fall into guaranteed stagger,
    -- and targets >2.5x attacker body size can never be knocked down.
    local forcedKnockdownReason = require('scripts.Requiem.melee_perk_specials')
        .forcedKnockdownReason(attack, damageInfoByAttack[attack], playerMeleeOffenseSnapshot)
    if forcedKnockdownReason and not attackerExhausted then
        local special = impactModel.calculateSpecialKnockdown(self, attack.attacker)
        local roll = math.random() * 100.0
        local outcome = 'STAGGER'
        if special.allowed and roll < (tonumber(special.chance) or 0.0) and startCustomKnockdown() then
            outcome = 'KNOCKDOWN'
        end
        queueImpactOutcome(outcome)
        if DEBUG_LOGGING then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:MeleePerkImpact] %s | predicted health damage %.2f | attacker Fatigue %.0f%% | ImpactRes %.0f%% | KDRes %.0f%% | bodySize target/attacker %.2f x%.2f (hard max %.2f) | knockdown %.1f%%->%.1f%% Acrobatics x%.2f roll %.1f | %s%s%s',
                tostring(forcedKnockdownReason), finalHealthDamage, attackerFatigueRatio * 100.0,
                (tonumber(special.impactResistance) or 0.0) * 100.0,
                (tonumber(special.effectiveKnockdownResistance) or 0.0) * 100.0,
                tonumber(special.sizeRatio) or 1.0, tonumber(special.sizeMultiplier) or 0.0,
                tonumber(special.maximumRatio) or 2.50,
                tonumber(special.chanceBeforeAcrobatics) or tonumber(special.chance) or 0.0,
                tonumber(special.chance) or 0.0,
                tonumber(special.acrobaticsKnockdownMultiplier) or 1.0,
                roll,
                outcome,
                special.allowed and '' or ' [TOO_LARGE=>STAGGER]',
                special.juggernaut and ' [JUGGERNAUT]' or ''
            )) end
        end
        return
    end

    local staggerRoll = math.random() * 100.0
    local outcome = 'NONE'
    local stunningPrecisionTriggered = false
    if staggerChance > 0.0 and staggerRoll < staggerChance then
        outcome = 'STAGGER'
        ordinaryStaggerLockout = math.max(
            ordinaryStaggerLockout,
            math.max(0.0, tonumber(impactCfg.ordinaryStaggerLockoutSeconds) or 0.35)
        )

        local stunningCfg = marksmanCfg.stunningPrecision or {}
        local actorStunningPrecision = attack.sourceType == I.Combat.ATTACK_SOURCE_TYPES.Ranged
            and type(attackerMarksman) == 'table'
            and attackerMarksman.stunningPrecision == true
        if actorStunningPrecision then
            local duration = math.max(0.05, tonumber(stunningCfg.stunDurationSeconds) or 1.0)
            if startCustomKnockdown(duration) then
                outcome = 'KNOCKDOWN'
                stunningPrecisionTriggered = true
                ordinaryStaggerLockout = math.max(ordinaryStaggerLockout, duration)
            end
        end
    end

    queueImpactOutcome(outcome)

    if DEBUG_LOGGING and actorPowerShot then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:MarksmanImpact] Power Shot | baseBonus=%.1f%% finalBonus=%.1f%% totalStagger=%.1f%% roll=%.1f | size=%.2f max=%.2f | ImpactRes=%.0f%% | StunningPrecision=%s | outcome=%s',
            math.max(0.0, tonumber(powerShotCfg.staggerChancePercent) or 70.0),
            powerShotChance, staggerChance, staggerRoll,
            tonumber(staggerData.sizeFactor) or 1.0,
            math.max(0.0, tonumber(powerShotCfg.maximumTargetBodySizeFactor) or 2.0),
            (tonumber(staggerData.impactResistance) or 0.0) * 100.0,
            tostring(stunningPrecisionTriggered), outcome
        )) end
    end

    if DEBUG_LOGGING then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:Impact] Source %s | damage %.2f / max %.2f = %.1f%% | weapon %s x%.2f | mode %s x%.2f | damageImpact x%.2f | victim Fatigue %.0f%% x%.2f | bodySize %.2f x%.2f | ImpactRes %.0f%% x%.2f [coverage %.0f%% mass %.0f%% training %.0f%% rawWeightedMass %.1f pieces %.0f] | attacker Fatigue %.0f%% (<= %.0f%% exhausted=%s) | Juggernaut stagger x%.2f | lockout %.2fs | stagger %.1f%% roll %.1f | PowerShot=%s bonus=%.1f%% | StunningPrecision=%s | %s | ordinaryKnockdown=OFF',
            getSourceTypeName(attack.sourceType), finalHealthDamage, maxHealth,
            tonumber(staggerData.impactPercent) or 0.0,
            tostring(staggerData.weaponKey or '?'), tonumber(staggerData.weaponRating) or 0.0,
            tostring(staggerData.mode or '?'), tonumber(staggerData.modeMultiplier) or 0.0,
            tonumber(staggerData.impactMultiplier) or 0.0,
            (tonumber(staggerData.fatigueRatio) or 1.0) * 100.0,
            tonumber(staggerData.fatigueMultiplier) or 1.0,
            tonumber(staggerData.sizeFactor) or 1.0,
            tonumber(staggerData.sizeMultiplier) or 1.0,
            (tonumber(staggerData.impactResistance) or 0.0) * 100.0,
            tonumber(staggerData.impactResistanceMultiplier) or 1.0,
            (tonumber((staggerData.impactResistanceData or {}).coverageResistance) or 0.0) * 100.0,
            (tonumber((staggerData.impactResistanceData or {}).massResistance) or 0.0) * 100.0,
            (tonumber((staggerData.impactResistanceData or {}).trainingResistance) or 0.0) * 100.0,
            tonumber((staggerData.impactResistanceData or {}).weightedArmorMass) or 0.0,
            tonumber((staggerData.impactResistanceData or {}).armoredPieces) or 0.0,
            attackerFatigueRatio * 100.0, exhaustionThreshold * 100.0,
            attackerExhausted and 'YES' or 'no', victimStaggerMultiplier,
            ordinaryStaggerLockout, staggerChance, staggerRoll, tostring(actorPowerShot), powerShotChance, tostring(stunningPrecisionTriggered), outcome
        )) end
    end
end

local function isNativeHitRecoveryGroup(groupName)
    local name = string.lower(tostring(groupName or ''))
    return name:match('^hit%d*$') ~= nil
        or name:match('^swimhit%d*$') ~= nil
end

local function isNativeKnockoutGroup(groupName)
    local name = string.lower(tostring(groupName or ''))
    return name:match('^knockout') ~= nil
        or name:match('^swimknockout') ~= nil
end

local function modifyImpactAnimation(groupName, options)
    if not pendingImpactOutcome or type(options) ~= 'table' then
        return
    end

    if pendingImpactOutcome == 'KNOCKDOWN' then
        if isNativeKnockoutGroup(groupName) then
            pendingImpactOutcome = nil
            pendingImpactTtl = 0.0
        end
        return
    end

    if not isNativeHitRecoveryGroup(groupName) then
        return
    end

    local baseSpeed = tonumber(options.speed) or 1.0
    if pendingImpactOutcome == 'STAGGER' then
        options.speed = baseSpeed * math.max(
            0.05,
            tonumber(impactCfg.customStaggerAnimationSpeed) or 1.0
        )
    else
        -- The stock engine sets HitRecovery for every damaging hit. At high
        -- speed the animation/state clears almost immediately, approximating a
        -- true "no stagger" result without touching character controls.
        options.speed = baseSpeed * math.max(
            1.0,
            tonumber(impactCfg.nativeHitRecoverySuppressionSpeed) or 20.0
        )
    end

    if DEBUG_LOGGING and self.type == Player then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:ImpactAnim] %s | group %s | speed x%.2f',
            pendingImpactOutcome,
            tostring(groupName),
            options.speed / math.max(0.0001, baseSpeed)
        )) end
    end

    pendingImpactOutcome = nil
    pendingImpactTtl = 0.0
end

local function updateImpactResponse(dt)
    dt = math.max(0.0, tonumber(dt) or 0.0)

    if scriptedAlcoholFallTimer > 0.0 then
        scriptedAlcoholFallTimer = math.max(0.0, scriptedAlcoholFallTimer - dt)
        if scriptedAlcoholFallTimer <= 0.0 then
            local animation = require('openmw.animation')
            local groupName = scriptedAlcoholFallGroup or 'knockdown'
            local wasPlaying = false
            local okPlaying, playing = pcall(animation.isPlaying, self, groupName)
            if okPlaying then wasPlaying = playing == true end

            -- playQueued is exclusive until its animation/queue entry ends.  In
            -- z81bx the configured 1.30/1.75 s lock expired before vanilla
            -- Knockdown:Stop, so the queued group continued suppressing normal
            -- locomotion even though our timer had already printed RELEASE.
            -- Cancel the exact group and clear the scripted queue lane here.
            local okCancel, cancelErr = pcall(animation.cancel, self, groupName)
            local okClear, clearErr = pcall(animation.clearAnimationQueue, self, true)
            local stillPlaying = false
            local okAfter, after = pcall(animation.isPlaying, self, groupName)
            if okAfter then stillPlaying = after == true end
            scriptedAlcoholFallGroup = nil

            if DEBUG_LOGGING and self.type == Player then
                if requiemDebugEnabled() then print(string.format(
                    '[Requiem:AlcoholFall] RELEASE | group=%s | wasPlaying=%s | cancel=%s | clearQueue=%s | stillPlaying=%s | canMove=%s%s%s',
                    tostring(groupName), tostring(wasPlaying), tostring(okCancel), tostring(okClear),
                    tostring(stillPlaying), tostring(Actor.canMove(self)),
                    okCancel and '' or (' | cancelErr=' .. tostring(cancelErr)),
                    okClear and '' or (' | clearErr=' .. tostring(clearErr))
                )) end
            end
        end
    end

    if ordinaryStaggerLockout > 0.0 then
        ordinaryStaggerLockout = math.max(0.0, ordinaryStaggerLockout - dt)
    end

    if pendingImpactTtl > 0.0 then
        pendingImpactTtl = math.max(0.0, pendingImpactTtl - dt)
        if pendingImpactTtl <= 0.0 then
            pendingImpactOutcome = nil
        end
    end

    if customKnockdownTimer <= 0.0 then
        return
    end

    customKnockdownTimer = math.max(0.0, customKnockdownTimer - dt)
    if customKnockdownTimer > 0.0 then
        return
    end

    if injectedKnockdownFatigue > 0.0 then
        local fatigue = Actor.stats.dynamic.fatigue(self)
        if fatigue then
            local maximum = getDynamicMaximum(fatigue)
            fatigue.current = math.min(
                maximum,
                (tonumber(fatigue.current) or 0.0) + injectedKnockdownFatigue
            )
        end
    end
    injectedKnockdownFatigue = 0.0
end

local function onBullRushImpact(data)
    if type(data) ~= 'table' then return end
    local outcome = tostring(data.outcome or 'STAGGER')
    if outcome ~= 'KNOCKDOWN' then outcome = 'STAGGER' end

    local fatigueDamage = math.max(0.0, tonumber(data.fatigueDamage) or 0.0)
    if outcome == 'STAGGER' then
        -- A failed mass knockdown should remain a stagger, not accidentally
        -- become a Fatigue knockout simply because the victim was already low.
        local fatigue = Actor.stats.dynamic.fatigue(self)
        if fatigue then
            fatigueDamage = math.min(
                fatigueDamage,
                math.max(0.0, (tonumber(fatigue.current) or 0.0) - 1.0)
            )
        end
    end

    pendingBullRushImpact = {
        outcome = outcome,
        fatigueDamage = fatigueDamage,
        attackerMass = tonumber(data.attackerMass) or 0.0,
        targetMass = tonumber(data.targetMass) or 0.0,
    }

    local attack = {
        attacker = data.attacker,
        sourceType = I.Combat.ATTACK_SOURCE_TYPES.Unspecified,
        strength = 1.0,
        damage = { fatigue = fatigueDamage },
        successful = true,
    }
    local ok, err = pcall(I.Combat.onHit, attack)
    if pendingBullRushImpact then pendingBullRushImpact = nil end
    if not ok then
        if requiemDebugEnabled() then print('[Requiem:BullRushVictim] HIT PIPELINE FAILED | ' .. tostring(err)) end
    end
end

local function onShieldChargeImpact(data)
    if type(data) ~= 'table' or not data.attacker then return end
    local special = impactModel.calculateSpecialKnockdown(self, data.attacker)
    local roll = math.random() * 100.0
    local knockdown = special.allowed == true and roll < math.max(0.0, tonumber(special.chance) or 0.0)
    local fatigueDamage = math.max(0.0, tonumber(data.fatigueDamage) or 0.0)
    if not knockdown then
        local fatigue = Actor.stats.dynamic.fatigue(self)
        if fatigue then fatigueDamage = math.min(fatigueDamage, math.max(0.0, (tonumber(fatigue.current) or 0.0) - 1.0)) end
    end
    pendingBullRushImpact = {
        kind = 'SHIELD_CHARGE',
        outcome = knockdown and 'KNOCKDOWN' or 'STAGGER',
        fatigueDamage = fatigueDamage,
        attackerMass = tonumber(special.attackerSizeFactor) or 0.0,
        targetMass = tonumber(special.targetSizeFactor) or 0.0,
    }
    local attack={attacker=data.attacker,sourceType=I.Combat.ATTACK_SOURCE_TYPES.Unspecified,strength=1.0,damage={fatigue=fatigueDamage},successful=true}
    local ok,err=pcall(I.Combat.onHit,attack)
    if pendingBullRushImpact then pendingBullRushImpact=nil end
    if DEBUG_LOGGING then
        if requiemDebugEnabled() then print(string.format('[Requiem:ShieldChargeVictim] IMPACT | allowed=%s chance=%.1f->%.1f Acrobatics x%.2f roll=%.1f resistance=%.1f%% => %s',
            tostring(special.allowed),
            tonumber(special.chanceBeforeAcrobatics) or tonumber(special.chance) or 0.0,
            tonumber(special.chance) or 0.0,
            tonumber(special.acrobaticsKnockdownMultiplier) or 1.0,
            roll,(tonumber(special.impactResistance) or 0.0)*100.0,knockdown and 'KNOCKDOWN' or 'STAGGER')) end
    end
    if not ok then if requiemDebugEnabled() then print('[Requiem:ShieldChargeVictim] HIT PIPELINE FAILED | '..tostring(err)) end end
end

local function onBullRushBackfire(data)
    local started = startCustomKnockdown()
    if DEBUG_LOGGING then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:BullRushVictim] BACKFIRE | target=%s | attackerMass=%.1f targetMass=%.1f | knockdown=%s',
            tostring(type(data) == 'table' and data.target or '?'),
            tonumber(type(data) == 'table' and data.attackerMass) or 0.0,
            tonumber(type(data) == 'table' and data.targetMass) or 0.0,
            tostring(started)
        )) end
    end
end

local function saveImpactResponse()
    return {
        customKnockdownTimer = customKnockdownTimer,
        injectedKnockdownFatigue = injectedKnockdownFatigue,
    }
end

local function loadImpactResponse(data)
    pendingImpactOutcome = nil
    pendingImpactTtl = 0.0
    pendingBullRushImpact = nil
    ordinaryStaggerLockout = 0.0
    if type(data) == 'table' then
        customKnockdownTimer = math.max(
            0.0,
            tonumber(data.customKnockdownTimer) or 0.0
        )
        injectedKnockdownFatigue = math.max(
            0.0,
            tonumber(data.injectedKnockdownFatigue) or 0.0
        )
    else
        customKnockdownTimer = 0.0
        injectedKnockdownFatigue = 0.0
    end
end

-- Handler order is intentional.
--
-- v0.63g disables the legacy failed-roll Rescue/Glancing converters because
-- combat_accuracy.lua makes physical contacts native-successful. They remain
-- registered only as inert compatibility code for easy rollback/debugging.
--
-- Under the observed OpenMW 0.51 handler chain, later registrations execute
-- earlier. Explicit Avoidance therefore runs before damage normalization.
--
-- v0.44 Guard ownership:
--   N'Garde gameplay scripts must be disabled. Requiem Guard uses only the
--   external N'Garde animation assets and owns the complete Guard calculation.
-- prepareImpactResponse runs last in this handler set, applies Guard, then
-- predicts Impact from the surviving RAW before Armor/AP.
-- Registered before prepareImpactResponse so OpenMW's reverse handler order
-- makes this the final read-only observer after Guard and damage normalization.
I.Combat.addOnHitHandler(awardDefensiveTrainingFromHit)
I.Combat.addOnHitHandler(prepareImpactResponse)
-- Registered after prepareImpactResponse and before the normalizers in source
-- because OpenMW executes later registrations first: melee normalization runs,
-- then Cleave/Stunning special logic, then Guard/Impact.
I.Combat.addOnHitHandler(function(attack)
    require('scripts.Requiem.melee_perk_specials')
        .afterMeleeNormalization(self, attack, damageInfoByAttack[attack], playerMeleeOffenseSnapshot)
end)
I.Combat.addOnHitHandler(logUnarmedContact)
I.Combat.addOnHitHandler(applyUnarmoredEvasion)
-- v0.96z81gg: after offensive normalization/sneak logic but before target-side
-- Evasion/Guard/Armor, scale attacks from perk-empowered Requiem summons.
I.Combat.addOnHitHandler(function(attack)
    require('scripts.Requiem.summon_combat').apply(attack)
end)
-- v0.96z81ha: shared Turn Undead / Banish Daedra weapon effects.
I.Combat.addOnHitHandler(function(attack)
    require('scripts.Requiem.weapon_supernatural_effects').apply(self, attack)
end)
-- v0.96z1 executes after the melee/ranged normalizers (OpenMW runs handlers in
-- reverse registration order) but before defensive Evasion/Guard/Armor. The
-- victim-local observer supplies target-specific Awareness and the shared
-- module strips a confidently identified native critical before applying ours.
I.Combat.addOnHitHandler(function(attack)
    local info = damageInfoByAttack[attack]
    local resolved = require('scripts.Requiem.sneak_attack_combat').apply(self, attack, I, info)
    if info and type(resolved) == 'table' then info.sneakAttack = resolved end
end)
I.Combat.addOnHitHandler(normalizeHumanUnarmedDamage)
I.Combat.addOnHitHandler(normalizeMeleeDamage)
I.Combat.addOnHitHandler(normalizeRangedDamage)
-- Registered after normalizers because OpenMW 0.51 executes later registrations
-- first. Explicit Avoidance therefore cancels the contact before normalization,
-- Guard, Armor/AP and Impact can act on it.
I.Combat.addOnHitHandler(function(attack)
    return require('scripts.Requiem.physical_avoidance').apply(self, attack)
end)
I.Combat.addOnHitHandler(convertFailedMeleeAttack)
I.Combat.addOnHitHandler(convertFailedRangedContact)
I.Combat.addOnHitHandler(convertFailedUnarmedAttack)
-- v0.87b: execute first (OpenMW reverses registration order) so the player-side
-- Charge fallback learns that a genuine native melee contact arrived even if a
-- later explicit Avoidance layer cancels its damage.
I.Combat.addOnHitHandler(function(attack)
    require('scripts.Requiem.charge_contact_fallback').notifyNative(self, attack)
end)

if I.SkillProgression and I.SkillProgression.addSkillUsedHandler then
    I.SkillProgression.addSkillUsedHandler(suppressVanillaUnarmoredProgression)
end

if I.AnimationController and I.AnimationController.addPlayBlendedAnimationHandler then
    I.AnimationController.addPlayBlendedAnimationHandler(modifyImpactAnimation)
end

registerInventoryExtenderTooltipIntegration()

if requiemDebugEnabled() then print('[Requiem:MeleeDamage] v0.96z81dn armed | EquipmentDB resolver + v0.56 Steel anchors Dagger 30 / Sword 48 / War Axe 54 / Mace 60 / Greatsword 102 / Battleaxe 108 / Warhammer 120 | Power x'
    .. string.format('%.2f', tonumber(attackModeCfg.powerDamageMultiplier) or 1.50)) end

if requiemDebugEnabled() then print('[Requiem:EquipmentDB] v0.57b explicit catalog armed | 2357 weapons + 2027 armor = 4384 records | runtime material guessing OFF | unknown future record => Basic material / native armor class') end
if requiemDebugEnabled() then print('[Requiem:SkillEffects] v0.68h armed | explicit-effect combat policy | merged Evasion/Armor skill model | movement/final-hit progression authority | Athletics/Acrobatics OFF | Hand-to-Hand progression OFF | contact authority ON | active Dodge perk-gated | passive Avoidance sources ON') end
if requiemDebugEnabled() then print('[Requiem:NativeArmorTooltip] v0.96z81br | Combat.getSkillAdjustedArmorRating now includes per-instance Requiem tempering for native world/UI armor AR') end

local interface = auxUtil.shallowCopy(I.Combat)

-- Database class override is authoritative for known armor. Unknown armor is
-- delegated to the previous Combat implementation/OpenMW.
interface.getArmorSkill = equipmentRuntime.getArmorSkill
interface.getSkillAdjustedArmorRating = getSkillAdjustedArmorRating
interface.getEffectiveArmorRating = getEffectiveArmorRating
interface.getArmorRating = getArmorRating
interface.getRequiemArmorDisplayStats = getRequiemArmorDisplayStats
interface.getRequiemWeaponDisplayStats = getRequiemWeaponDisplayStats

-- v0.67 Character Sheet: expose explicit Armor Penetration for every Morrowind
-- weapon family instead of only the currently equipped weapon. Melee values
-- are the actual current-player range across that skill's Requiem weapon
-- profiles (normal/full attack and all attack directions). Ranged AP also
-- depends on ammunition, so both a neutral reference and the currently
-- equipped compatible ammunition are exposed.
interface.getRequiemArmorPenetrationSummary = function(actor)
    if not ARMOR_PENETRATION_ENABLED then
        return { enabled = false, capPercent = MAX_ARMOR_PENETRATION * 100.0, melee = {}, ranged = {} }
    end
    actor = actor or self

    local result = {
        capPercent = MAX_ARMOR_PENETRATION * 100.0,
        melee = {},
        ranged = {},
    }

    local skillIds = { 'onehanded', 'twohanded' }
    for _, skillId in ipairs(skillIds) do
        local _, weaponSkill = getExpertise(actor, skillId)
        local minPen, maxPen = nil, nil
        local genericMagic = getGenericMeleeArmorPenetrationPercent(actor, skillId)
        for _, profile in pairs(WEAPON_PROFILES) do
            if profile and not profile.ranged and profile.skill == skillId then
                local totalPercent = getMeleeExplicitArmorPenetrationPercent(actor, profile)
                local power = clamp(
                    totalPercent / 100.0 * POWER_MELEE_AP_MULTIPLIER,
                    0.0,
                    MAX_ARMOR_PENETRATION
                )
                local normal = clamp(
                    totalPercent / 100.0 * NORMAL_MELEE_AP_MULTIPLIER,
                    0.0,
                    MAX_ARMOR_PENETRATION
                )
                minPen = minPen and math.min(minPen, normal) or normal
                maxPen = maxPen and math.max(maxPen, power) or power
            end
        end
        result.melee[skillId] = {
            skill = weaponSkill,
            genericMagicPercent = genericMagic,
            min = minPen or 0.0,
            max = maxPen or 0.0,
        }
    end

    local bowExpertise, marksman = getRangedExpertise(actor, Weapon.TYPE.MarksmanBow)
    local crossbowExpertise = getRangedExpertise(actor, Weapon.TYPE.MarksmanCrossbow)
    local neutralBowMax = clamp(ammoBalance.default.penetration * bowExpertise, 0.0, MAX_ARMOR_PENETRATION)
    local neutralCrossbowMax = clamp((ammoBalance.crossbowPenetration.Neutral or ammoBalance.default.boltPenetration) * crossbowExpertise, 0.0, MAX_ARMOR_PENETRATION)

    result.ranged.marksmanSkill = marksman
    result.ranged.bow = { min = neutralBowMax * 0.50, max = neutralBowMax, reference = 'neutral' }
    result.ranged.crossbow = { min = neutralCrossbowMax, max = neutralCrossbowMax, reference = 'neutral' }
    result.ranged.thrown = { min = THROWN_PENETRATION, max = THROWN_PENETRATION, reference = 'fixed' }

    local bowAmmo = getEquippedAmmoRecordForTooltip(Weapon.TYPE.MarksmanBow)
    if bowAmmo then
        local _, _, genericPenetration = equipmentRuntime.detectAmmoMaterial(bowAmmo)
        local maxPen = clamp(genericPenetration * bowExpertise, 0.0, MAX_ARMOR_PENETRATION)
        result.ranged.bow = { min = maxPen * 0.50, max = maxPen, reference = 'equipped' }
    end

    local crossbowAmmo = getEquippedAmmoRecordForTooltip(Weapon.TYPE.MarksmanCrossbow)
    if crossbowAmmo then
        local ammoMaterialName = equipmentRuntime.detectAmmoMaterial(crossbowAmmo)
        local nominal = ammoBalance.crossbowPenetration[ammoMaterialName] or ammoBalance.crossbowPenetration.Neutral
        local maxPen = clamp(nominal * crossbowExpertise, 0.0, MAX_ARMOR_PENETRATION)
        result.ranged.crossbow = { min = maxPen, max = maxPen, reference = 'equipped' }
    end

    return result
end

interface.getRequiemDefenseDisplayStats = getRequiemDefenseDisplayStats
interface.getRequiemPhysicalAvoidance = function(actor)
    return require('scripts.Requiem.physical_avoidance').getBreakdown(actor or self, nil)
end
interface.adjustDamageForArmor = adjustDamageForArmor
interface.applyArmor = applyArmor


function interface._onDurabilityReequipBroken(data)
    if type(data) ~= 'table' or type(data.slots) ~= 'table' then return end
    local okEquipment, equipment = pcall(Actor.getEquipment, self)
    if not okEquipment or type(equipment) ~= 'table' then return end

    local changed = 0
    for slot, item in pairs(data.slots) do
        if item then
            local okValid, valid = pcall(function() return item:isValid() end)
            if okValid and valid == true and equipment[slot] == nil then
                equipment[slot] = item
                changed = changed + 1
            end
        end
    end
    if changed <= 0 then return end

    local okSet, err = pcall(Actor.setEquipment, self, equipment)
    if okSet then
        if requiemDebugEnabled() then print(string.format('[Requiem:Durability] BROKEN EQUIPMENT RE-EQUIPPED | actor=%s | slots=%d',
            tostring(self), changed)) end
    else
        if requiemDebugEnabled() then print(string.format('[Requiem:Durability] RE-EQUIP FAILED | actor=%s | slots=%d | %s',
            tostring(self), changed, tostring(err))) end
    end
end

return {
    interfaceName = 'Combat',
    interface = interface,
    engineHandlers = {
        onInterfaceOverride = function(base)
            baseCombat = base
        end,
        onUpdate = updateImpactResponse,
        onSave = saveImpactResponse,
        onLoad = loadImpactResponse,
        onActive = function()
            core.sendGlobalEvent('RequiemPlayerMeleeOffenseRequest', { actor = self })
            core.sendGlobalEvent('RequiemMarksmanActorOffenseRequest', { actor = self })
        end,
    },
    eventHandlers = {
        RequiemPlayerMeleeOffenseSnapshot = function(data)
            if type(data) == 'table' and tonumber(data.version) == 1 then
                playerMeleeOffenseSnapshot = data
            end
        end,
        RequiemMarksmanActorOffenseSnapshot = function(data)
            if type(data) ~= 'table' or tonumber(data.version) ~= 2 then return end
            if not data.actor or type(data.status) ~= 'table' then return end
            local key = marksmanActorKey(data.actor)
            if key then marksmanActorSnapshots[key] = data.status end
        end,
        RequiemBullRushImpact = onBullRushImpact,
        RequiemShieldChargeImpact = onShieldChargeImpact,
        RequiemBullRushBackfire = onBullRushBackfire,
        RequiemAlcoholFall = function(data)
            local duration = type(data) == 'table' and tonumber(data.duration) or nil
            duration = math.max(0.05, duration or tonumber(impactCfg.knockdownDurationSeconds) or 1.50)

            -- OpenMW 0.51/API 129 exposes no Actor.setKnockedDown equivalent.
            -- A synthetic onHit only enters HitRecovery in this version (the
            -- v0.96z81bw log showed Fatigue unchanged), so do not replay a hit.
            -- playQueued is the engine-supported way to run an exclusive
            -- scripted animation; the vanilla knockdown group gives us the
            -- actual fall-to-the-ground visual without touching Health/Fatigue.
            local animation = require('openmw.animation')
            local groupName = 'knockdown'
            local started = false
            local reason = 'unknown'
            local timingSource = 'fallback'
            local alcoholCfg = balance.alcohol or {}
            local nominalDuration = math.max(0.05, tonumber(alcoholCfg.fallAnimationNominalDurationSeconds) or 2.67)
            -- Default to a deliberately slower complete knockdown/recovery. If
            -- animation text keys are available below, they replace this nominal
            -- duration so replacers still finish at the configured gameplay time.
            local playSpeed = math.max(0.05, nominalDuration / duration)

            local okHas, hasGroup = pcall(animation.hasGroup, self, groupName)
            if okHas and hasGroup == true then
                -- Remove only a stale copy of our target group, and clear the
                -- ordinary queued-animation lane while preserving any scripted
                -- animation another mod may currently own.
                pcall(animation.cancel, self, groupName)
                pcall(animation.clearAnimationQueue, self, false)
                -- Vanilla Knockdown is roughly 2.67 s on the base humanoid
                -- animation. Scale the complete group to the configured recovery
                -- duration instead of truncating it mid-queue. This keeps the
                -- full fall/recovery motion while ensuring locomotion returns at
                -- the same moment as the gameplay lock.
                local keyPairs = {
                    { 'KnockDown: Start', 'KnockDown: Stop' },
                    { 'Knockdown: Start', 'Knockdown: Stop' },
                    { 'knockdown: start', 'knockdown: stop' },
                }
                for _, keys in ipairs(keyPairs) do
                    local okStartKey, startTime = pcall(animation.getTextKeyTime, self, keys[1])
                    local okStopKey, stopTime = pcall(animation.getTextKeyTime, self, keys[2])
                    if okStartKey and okStopKey
                        and type(startTime) == 'number' and type(stopTime) == 'number'
                        and stopTime > startTime
                    then
                        playSpeed = math.max(0.05, (stopTime - startTime) / duration)
                        timingSource = keys[1]
                        break
                    end
                end

                local okPlay, playErr = pcall(animation.playQueued, self, groupName, {
                    loops = 0,
                    speed = playSpeed,
                })
                if okPlay then
                    started = true
                    reason = 'playQueued'
                    scriptedAlcoholFallTimer = duration
                    scriptedAlcoholFallGroup = groupName
                    pendingImpactOutcome = nil
                    pendingImpactTtl = 0.0
                    pendingBullRushImpact = nil
                else
                    reason = 'play-failed:' .. tostring(playErr)
                end
            else
                reason = okHas and 'group-missing' or ('hasGroup-failed:' .. tostring(hasGroup))
            end

            if DEBUG_LOGGING then
                if requiemDebugEnabled() then print(string.format('[Requiem:AlcoholFall] SCRIPTED KNOCKDOWN | stage=%s | level=%.1f | group=%s | started=%s | durationLock=%.2f | speed=%.2f | timing=%s | reason=%s',
                    tostring(type(data) == 'table' and data.stage or '?'),
                    tonumber(type(data) == 'table' and data.level) or 0.0,
                    groupName, tostring(started), duration, playSpeed, tostring(timingSource), reason)) end
            end
        end,
        RequiemMeleeCleaveSecondary = function(data)
            require('scripts.Requiem.melee_perk_specials').onCleaveSecondary(self, data)
        end,
        RequiemChargeContactFallback = function(data)
            require('scripts.Requiem.charge_contact_fallback').onFallback(self, data)
        end,
        RequiemDurabilityReequipBroken = interface._onDurabilityReequipBroken,
    },
}
