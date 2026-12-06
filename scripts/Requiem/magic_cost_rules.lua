---@omw-context player npc
-- Morrowind Requiem v0.96z81gq ACTOR-SYMMETRIC MAGIC COST
-- Shared deterministic spell-cost rules for curated Requiem spells.
--
-- v0.73a follows modern Requiem 5.2+/6.0.x armored spellcasting:
-- Effective Armor Weight still produces the universal Mass Effect on spell cost,
-- while the additional UNTRAINED armor penalty is fixed by spell tier. Matching
-- casting perks remove only the tier penalty; physical weight-reduction perks
-- continue to mitigate the universal Mass Effect.

local clothingCategories = require('scripts.Requiem.clothing_categories')
local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local I = require('openmw.interfaces')

local balance = require('scripts.Requiem.balance_config')
local derived = require('scripts.Requiem.derived_attributes')
local catalog = require('scripts.Requiem.spell_catalog')
local armorWeight = require('scripts.Requiem.armor_weight')
local pure = require('scripts.Requiem.pure_bonuses')

local M = {}
local Actor = types.Actor
local cfg = balance.magic or {}
local armorCfg = cfg.armorCasting or {}
local conjPerkCfg = ((balance.perks or {}).conjuration or {})
local alterationPerkCfg = ((balance.perks or {}).alteration or {})
local EPSILON = 0.0001

-- Morrowind has eight main body-armor positions. Battle Mage set completion
-- deliberately ignores CarriedLeft/shields: seven of these eight must contain
-- Medium or Heavy armor, so exactly one body piece may be absent/replaced.
local ARMORED_BODY_SLOTS = {
    Actor.EQUIPMENT_SLOT.Helmet,
    Actor.EQUIPMENT_SLOT.Cuirass,
    Actor.EQUIPMENT_SLOT.Greaves,
    Actor.EQUIPMENT_SLOT.Boots,
    Actor.EQUIPMENT_SLOT.LeftPauldron,
    Actor.EQUIPMENT_SLOT.RightPauldron,
    Actor.EQUIPMENT_SLOT.LeftGauntlet,
    Actor.EQUIPMENT_SLOT.RightGauntlet,
}
local ARMORED_BODY_SLOT_SET = {}
for _, slot in ipairs(ARMORED_BODY_SLOTS) do
    ARMORED_BODY_SLOT_SET[slot] = true
end

local function number(value, fallback)
    value = tonumber(value)
    if value == nil then return fallback or 0.0 end
    return value
end

local function lower(value)
    return string.lower(tostring(value or ''))
end

local function recordFrom(value)
    if type(value) == 'string' then
        return core.magic.spells.records[lower(value)] or core.magic.spells.records[value]
    end
    if value ~= nil then return value end
    return nil
end

local function metaFrom(value)
    local record = recordFrom(value)
    if not record then return nil, nil end
    return catalog.get(record.id), record
end

local function currentIntelligence()
    local stat = Actor.stats.attributes.intelligence(self)
    return math.max(0.0, number(stat and stat.modified, 0.0))
end

local function hasMastery(meta)
    if not meta then return false end
    local perks = I.RequiemActorPerks or I.RequiemPerks
    if not perks or type(perks.hasMagicMastery) ~= 'function' then return false end
    local ok, result = pcall(perks.hasMagicMastery, meta.school, meta.rank)
    return ok and result == true
end

local function masteryMultiplier(meta)
    if hasMastery(meta) then
        if meta.school == 'conjuration' then
            return math.max(0.0, number(conjPerkCfg.masteryCostMultiplier, 0.45)), true
        elseif meta.school == 'destruction' then
            return balance.perks.destruction.masteryCostMultiplier, true
        elseif meta.school == 'mysticism' then
            return math.max(0.0, number(((balance.perks or {}).mysticism or {}).masteryCostMultiplier, 0.45)), true
        elseif meta.school == 'restoration' then
            return math.max(0.0, number(((balance.perks or {}).restoration or {}).masteryCostMultiplier, 0.45)), true
        elseif meta.school == 'illusion' then
            return math.max(0.0, number(((balance.perks or {}).illusion or {}).masteryCostMultiplier, 0.45)), true
        elseif meta.school == 'alteration' then
            return math.max(0.0, number(alterationPerkCfg.masteryCostMultiplier, 0.45)), true
        end
    end
    return 1.0, false
end

local function perkActive(perkId)
    local perks = I.RequiemActorPerks or I.RequiemPerks
    if not perks or type(perks.isActive) ~= 'function' then return false end
    local ok, result = pcall(perks.isActive, perkId)
    return ok and result == true
end

local function summonBindingCostMultiplier(meta)
    if not meta or meta.school ~= 'conjuration' or not catalog.hasTag(meta, 'summon') then return 1.0 end
    if not perkActive('requiem.conjuration.extended_binding') then return 1.0 end
    return math.max(0.0, number((conjPerkCfg.extendedBinding or {}).summonCostMultiplier, 0.75))
end

local function intelligenceMultiplier(intelligence)
    if type(derived.intelligenceSpellCostMultiplier) ~= 'function' then return 1.0 end
    return math.max(0.0, number(derived.intelligenceSpellCostMultiplier(intelligence), 1.0))
end

local function emptyArmorProfile()
    return {
        multiplier = 1.0,
        penaltyPercent = 0.0,
        lightEffectiveWeight = 0.0,
        mediumEffectiveWeight = 0.0,
        heavyEffectiveWeight = 0.0,
        totalEffectiveWeight = 0.0,
        massPenaltyPercent = 0.0,
        massMultiplier = 1.0,
        tierPenaltyPercent = 0.0,
        tierMultiplier = 1.0,
        lightPieces = 0,
        mediumPieces = 0,
        heavyPieces = 0,
        lightPenaltyPercentRaw = 0.0,
        armoredPenaltyPercentRaw = 0.0,
        lightPenaltyMultiplier = 1.0,
        armoredPenaltyMultiplier = 1.0,
        mitigationSource = 'none',
        armoredBodyPieces = 0,
        armoredBodyTotalSlots = #ARMORED_BODY_SLOTS,
        battleMagePerkActive = false,
        battleMageSetQualified = false,
        battleMageRequiredPieces = 7,
        battleMageMultiplier = 1.0,
        racialArmorPenaltyReductionPercent = 0.0,
    }
end

local function racialArmorPenaltyRemainingMultiplier()
    local bonus = pure.get(self)
    local reduction = math.max(0.0, math.min(100.0, number(bonus.armorSpellPenaltyReductionPercent, 0.0)))
    return 1.0 - reduction / 100.0, reduction
end

local function armorCastingProfile(meta)
    local result = emptyArmorProfile()
    if armorCfg.enabled == false then return result end

    local ok, equipment = pcall(Actor.getEquipment, self)
    if not ok or type(equipment) ~= 'table' then return result end

    local seen = {}
    local armoredBodySlots = {}
    for slot, item in pairs(equipment) do
        if item and not seen[item] and clothingCategories.isArmor(item) then
            seen[item] = true
            local b = armorWeight.getItemBreakdown(self, item, false)
            local weight = math.max(0.0, number(b and b.effectiveWeight, 0.0))
            local skillId = tostring((b and b.skillId) or armorWeight.getArmorSkillId(item) or '')
            if skillId == 'lightarmor' then
                result.lightEffectiveWeight = result.lightEffectiveWeight + weight
                result.lightPieces = result.lightPieces + 1
            elseif skillId == 'mediumarmor' then
                result.mediumEffectiveWeight = result.mediumEffectiveWeight + weight
                result.mediumPieces = result.mediumPieces + 1
                if ARMORED_BODY_SLOT_SET[slot] then armoredBodySlots[slot] = true end
            elseif skillId == 'heavyarmor' then
                result.heavyEffectiveWeight = result.heavyEffectiveWeight + weight
                result.heavyPieces = result.heavyPieces + 1
                if ARMORED_BODY_SLOT_SET[slot] then armoredBodySlots[slot] = true end
            end
        end
    end
    for _ in pairs(armoredBodySlots) do
        result.armoredBodyPieces = result.armoredBodyPieces + 1
    end

    result.totalEffectiveWeight = result.lightEffectiveWeight
        + result.mediumEffectiveWeight + result.heavyEffectiveWeight

    local rank = tostring((meta and meta.rank) or '')
    local lightByRank = armorCfg.lightUntrainedPenaltyPercentByRank or {}
    local armoredByRank = armorCfg.armoredUntrainedPenaltyPercentByRank or {}

    -- Modern Requiem keeps the universal Mass Effect and replaces only the
    -- old mass-scaled UNTRAINED armor penalty with a fixed spell-tier surcharge.
    -- In Morrowind Requiem the universal component uses the same Effective Armor
    -- Weight authority as movement/fatigue so physical armor perks naturally
    -- improve spellcasting without ever removing the separate training gate.
    local massPercentPerWeight = math.max(0.0, number(armorCfg.massPenaltyPercentPerEffectiveWeight, 1.0))
    local racialArmorRemaining, racialArmorReduction = racialArmorPenaltyRemainingMultiplier()
    result.racialArmorPenaltyReductionPercent = racialArmorReduction
    result.massPenaltyPercent = result.totalEffectiveWeight * massPercentPerWeight * racialArmorRemaining
    result.massMultiplier = 1.0 + result.massPenaltyPercent / 100.0

    local hasArmored = result.mediumPieces > 0 or result.heavyPieces > 0
    local hasLight = result.lightPieces > 0
    if hasArmored then
        result.armoredPenaltyPercentRaw = math.max(0.0, number(armoredByRank[rank], 0.0))
        result.lightPenaltyPercentRaw = 0.0
    elseif hasLight then
        result.lightPenaltyPercentRaw = math.max(0.0, number(lightByRank[rank], 0.0))
        result.armoredPenaltyPercentRaw = 0.0
    end

    local lightPenaltyMult, armoredPenaltyMult = 1.0, 1.0
    local perks = I.RequiemActorPerks or I.RequiemPerks
    if perks and type(perks.getArmorCastingPenaltyMultipliers) == 'function' then
        local okPerks, light, armored = pcall(
            perks.getArmorCastingPenaltyMultipliers,
            meta and meta.rank or nil
        )
        if okPerks then
            lightPenaltyMult = math.max(0.0, number(light, 1.0))
            armoredPenaltyMult = math.max(0.0, number(armored, 1.0))
        end
    end

    -- Agile Spellcasting is a Light-Armor discipline. Medium/Heavy armor
    -- switches to the Heavy Armor tier penalty and therefore cannot benefit
    -- from the Evasion casting perk.
    if hasArmored then lightPenaltyMult = 1.0 end

    result.lightPenaltyMultiplier = lightPenaltyMult
    result.armoredPenaltyMultiplier = armoredPenaltyMult

    local tierPenaltyPercent = result.lightPenaltyPercentRaw * lightPenaltyMult
        + result.armoredPenaltyPercentRaw * armoredPenaltyMult
    tierPenaltyPercent = math.min(
        math.max(0.0, number(armorCfg.untrainedPenaltyMaxPercent, 100.0)),
        math.max(0.0, tierPenaltyPercent)
    )
    tierPenaltyPercent = tierPenaltyPercent * racialArmorRemaining

    result.tierPenaltyPercent = tierPenaltyPercent
    result.tierMultiplier = 1.0 + tierPenaltyPercent / 100.0
    result.multiplier = result.massMultiplier * result.tierMultiplier
    result.penaltyPercent = math.max(0.0, (result.multiplier - 1.0) * 100.0)

    if armoredPenaltyMult < 0.9999 and result.armoredPenaltyPercentRaw > EPSILON then
        result.mitigationSource = 'armor'
    elseif lightPenaltyMult < 0.9999 and result.lightPenaltyPercentRaw > EPSILON then
        result.mitigationSource = 'evasion'
    elseif hasArmored then
        result.mitigationSource = 'untrained-armor'
    elseif hasLight then
        result.mitigationSource = 'untrained-evasion'
    end

    if perks and type(perks.getBattleMageSpellCostMultiplier) == 'function' then
        local okBattleMage, multiplier, qualified, required, owned, totalSlots = pcall(
            perks.getBattleMageSpellCostMultiplier,
            result.armoredBodyPieces
        )
        if okBattleMage then
            result.battleMageMultiplier = math.max(0.0, number(multiplier, 1.0))
            result.battleMageSetQualified = qualified == true
            result.battleMageRequiredPieces = math.max(0, math.floor(number(required, 7) + 0.5))
            result.battleMagePerkActive = owned == true
            result.armoredBodyTotalSlots = math.max(
                result.battleMageRequiredPieces,
                math.floor(number(totalSlots, #ARMORED_BODY_SLOTS) + 0.5)
            )
        end
    end

    return result
end

local SCHOOL_COST_REDUCTION_EFFECTS = {
    alteration = 'spellCostReductionAlteration',
    restoration = 'spellCostReductionRestoration',
    destruction = 'spellCostReductionDestruction',
    illusion = 'spellCostReductionIllusion',
    conjuration = 'spellCostReductionConjuration',
    mysticism = 'spellCostReductionMysticism',
}

local function spellCostReductionEffectPercent(meta)
    local raw = 0.0
    if pure and type(pure.effectMagnitude) == 'function' then
        raw = math.max(0.0, number(pure.effectMagnitude(self, 'spellCostReduction'), 0.0))
        local schoolKey = meta and SCHOOL_COST_REDUCTION_EFFECTS[meta.school]
        if schoolKey then
            raw = raw + math.max(0.0, number(pure.effectMagnitude(self, schoolKey), 0.0))
        end
    end
    -- Alchemical Intellect now increases the Intelligence characteristic
    -- itself, so its spell-cost benefit is already included by the ordinary
    -- Intelligence-derived multiplier and must not be added here again.
    local caps = ((balance.characterSheet or {}).caps or {})
    local cap = math.max(0.0, number(caps.spellCostReductionPercent, 80.0))
    return math.min(raw, cap)
end

local function intoxicationSpellCostMultiplier()
    local alcohol = I.RequiemAlcohol
    if not alcohol or type(alcohol.getState) ~= 'function' then return 1.0 end
    local ok, state = pcall(alcohol.getState)
    if not ok or type(state) ~= 'table' then return 1.0 end
    return math.max(1.0, number(state.spellCostMultiplier, 1.0))
end

local function otherExplicitMultiplier(meta)
    -- Explicit spell-cost effects and intoxication concentration penalty are
    -- focused modifiers. Alchemical Intellect is handled as real Intelligence.
    -- Extended Binding is summon-only and therefore belongs here rather than
    -- in the generic Conjuration mastery multiplier.
    local reduction = math.max(0.0, 1.0 - spellCostReductionEffectPercent(meta) / 100.0)
    local rules=require('scripts.Requiem.destruction_perk_rules')
    local elementalMastery=rules.costMultiplier(rules.profile(
        meta and meta.tags and meta.tags.element,0,perkActive))
    return reduction * intoxicationSpellCostMultiplier() * summonBindingCostMultiplier(meta)
        * elementalMastery
end

local function roundFinal(value)
    value = math.max(0.0, number(value, 0.0))
    if cfg.roundFinalCostUp == true then
        return math.ceil(value - EPSILON)
    end
    return value
end

function M.getCostBreakdown(spellOrId, nativeBaseCost)
    local meta, spell = metaFrom(spellOrId)
    if not meta or meta.implemented == false or not spell then return nil end

    -- Curated spells are explicit non-autocalc records. Keep nativeBaseCost as
    -- an extension point for any future engine/API path that can provide it.
    local baseCost = nativeBaseCost ~= nil and number(nativeBaseCost, 0.0) or number(spell.cost, 0.0)
    baseCost = math.max(0.0, baseCost)

    local masteredMult, mastered = masteryMultiplier(meta)
    local intelligence = currentIntelligence()
    local intMult = intelligenceMultiplier(intelligence)
    local armor = armorCastingProfile(meta)
    local armorMult = armor.multiplier
    local battleMageMult = armor.battleMageMultiplier or 1.0
    local otherMult = otherExplicitMultiplier(meta)

    local rawFinal = baseCost * masteredMult * intMult * armorMult * battleMageMult * otherMult
    local minimum = math.max(0.0, number(cfg.minimumFinalCost, 1.0))
    local finalCost
    if baseCost <= EPSILON then
        finalCost = 0.0
    else
        finalCost = math.max(minimum, roundFinal(rawFinal))
    end

    return {
        id = spell.id,
        name = spell.name,
        school = meta.school,
        rank = meta.rank,
        tags = meta.tags,
        baseCost = baseCost,
        finalCostRaw = rawFinal,
        finalCost = finalCost,
        masteryActive = mastered,
        masteryMultiplier = masteredMult,
        intelligence = intelligence,
        intelligenceReductionPercent = math.max(0.0, (1.0 - intMult) * 100.0),
        intelligenceMultiplier = intMult,
        armorMultiplier = armorMult,
        armorPenaltyPercent = armor.penaltyPercent,
        armorEffectiveWeight = armor.totalEffectiveWeight,
        armorMassPenaltyPercent = armor.massPenaltyPercent,
        armorMassMultiplier = armor.massMultiplier,
        armorTierPenaltyPercent = armor.tierPenaltyPercent,
        armorTierMultiplier = armor.tierMultiplier,
        lightArmorEffectiveWeight = armor.lightEffectiveWeight,
        mediumArmorEffectiveWeight = armor.mediumEffectiveWeight,
        heavyArmorEffectiveWeight = armor.heavyEffectiveWeight,
        lightArmorPieces = armor.lightPieces,
        mediumArmorPieces = armor.mediumPieces,
        heavyArmorPieces = armor.heavyPieces,
        lightArmorPenaltyPercentRaw = armor.lightPenaltyPercentRaw,
        armoredPenaltyPercentRaw = armor.armoredPenaltyPercentRaw,
        lightArmorPenaltyMultiplier = armor.lightPenaltyMultiplier,
        armoredPenaltyMultiplier = armor.armoredPenaltyMultiplier,
        armorMitigationSource = armor.mitigationSource,
        armoredBodyPieces = armor.armoredBodyPieces,
        armoredBodyTotalSlots = armor.armoredBodyTotalSlots,
        battleMagePerkActive = armor.battleMagePerkActive,
        battleMageSetQualified = armor.battleMageSetQualified,
        battleMageRequiredPieces = armor.battleMageRequiredPieces,
        battleMageMultiplier = battleMageMult,
        racialArmorPenaltyReductionPercent = armor.racialArmorPenaltyReductionPercent,
        spellCostReductionEffectPercent = spellCostReductionEffectPercent(meta),
        otherMultiplier = otherMult,
        netMultiplier = baseCost > EPSILON and (finalCost / baseCost) or 0.0,
    }
end

-- Continuous upkeep uses the same modifiers without per-frame integer rounding
-- or the minimum one-shot charge. nativeBaseCost here is a rate, not an upfront cost.
local stabilityUpkeepLog = {}
function M.getChannelCost(spellOrId, baseRate)
    local meta = metaFrom(spellOrId)
    if not meta then return nil end
    local telekinesis = balance.telekinesis
    if telekinesis and meta.id == telekinesis.spellId then
        baseRate = tonumber(telekinesis.magickaPerSecond)
        if telekinesis.enabled == false or not baseRate or baseRate ~= baseRate
            or baseRate < 0 or baseRate == math.huge then return nil end
    end
    local b = M.getCostBreakdown(spellOrId, baseRate)
    local mult = require('scripts.Requiem.alteration_perks').multiplier(meta and meta.id, 'channelled', perkActive)
    if b and meta then
        local signature = meta.id..':'..tostring(b.finalCostRaw)..':'..tostring(mult)
        if not stabilityUpkeepLog[signature] then
            stabilityUpkeepLog[signature] = true
            if mult ~= 1 then require('scripts.Requiem.debug_log').print(string.format(
                '[Requiem:Alteration:Stability] UPKEEP | spell=%s | base=%.2f/s | x%.2f | final=%.2f/s',
                meta.id, b.finalCostRaw, mult, b.finalCostRaw*mult)) end
        end
    end
    return b and b.finalCostRaw * mult or nil
end

function M.metaFrom(value)
    return metaFrom(value)
end

function M.isImplementedSpell(value)
    local meta = select(1, metaFrom(value))
    return meta ~= nil and meta.implemented ~= false
end

return M
