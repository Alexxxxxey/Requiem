-- Morrowind Requiem v0.96z79b ALCHEMY MAGIC EFFECT FOUNDATION
-- OpenMW 0.51 LOAD-context custom magic effects.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local content = require('openmw.content')
local balance = require('scripts.Requiem.balance_config')
local spellCatalog = require('scripts.Requiem.spell_catalog')
local conjurationDuration = require('scripts.Requiem.conjuration_duration')
local abilityCatalog = require('scripts.Requiem.ability_catalog')
local racialTraits = require('scripts.Requiem.racial_traits')
local craftingRecords = require('scripts.Requiem.crafting_records')
local conjurationStatus = require('scripts.Requiem.conjuration_status')

local L = core.l10n('Requiem', 'en')
local LPreferred = core.l10n('Requiem')
local pureCfg = balance.pureBonuses or {}
local pureEffects = pureCfg.effects or {}
local testSpells = pureCfg.testSpells or {}

-- v0.91: bridge globals used by the generated mass Speechcraft dialogue INFOs.
-- Dialogue records themselves remain native ESM3 INFOs; Lua computes the
-- deterministic social outcome and publishes 0/1 values here for MWScript
-- Choice conditions.
content.globals.records.req_soc_persuade = 0
content.globals.records.req_soc_bribe = 0
content.globals.records.req_soc_intimidate = 0
content.globals.records.req_soc_context = 0

-- v0.94d: native Dialogue INFO bridge for Merchant investment.
content.globals.records.req_invest_available = 0

local effectLocalization = {
    meleeDamage = { name = 'PureMeleeDamageEffectName', description = 'PureMeleeDamageEffectDescription' },
    carryWeight = { name = 'PureCarryWeightEffectName', description = 'PureCarryWeightEffectDescription' },
    handToHandDamage = { name = 'PureHandToHandEffectName', description = 'PureHandToHandEffectDescription' },
    fatigueRegeneration = { name = 'PureFatigueRegenEffectName', description = 'PureFatigueRegenEffectDescription' },
    rangedDamage = { name = 'PureRangedDamageEffectName', description = 'PureRangedDamageEffectDescription' },
    shortBladeDamage = { name = 'PureShortBladeDamageEffectName', description = 'PureShortBladeDamageEffectDescription' },

    attackSpeed = { name = 'PureAttackSpeedEffectName', description = 'PureAttackSpeedEffectDescription' },
    staminaCostReduction = { name = 'StaminaCostReductionEffectName', description = 'StaminaCostReductionEffectDescription' },
    armorSpellPenaltyReduction = { name = 'ArmorSpellPenaltyReductionEffectName', description = 'ArmorSpellPenaltyReductionEffectDescription' },
    swimSpeed = { name = 'SwimSpeedEffectName', description = 'SwimSpeedEffectDescription' },
    swimStaminaCostReduction = { name = 'SwimStaminaCostReductionEffectName', description = 'SwimStaminaCostReductionEffectDescription' },
    fallDamageReduction = { name = 'FallDamageReductionEffectName', description = 'FallDamageReductionEffectDescription' },

    healthRegeneration = { name = 'AlchemyHealthRegenEffectName', description = 'AlchemyHealthRegenEffectDescription' },
    block = { name = 'AlchemyFortifyBlockEffectName', description = 'AlchemyFortifyBlockEffectDescription' },
    lockpickingPrecision = { name = 'AlchemyLockpickingPrecisionEffectName', description = 'AlchemyLockpickingPrecisionEffectDescription' },
    pickpocketExpertise = { name = 'AlchemyPickpocketExpertiseEffectName', description = 'AlchemyPickpocketExpertiseEffectDescription' },
    spellCostReduction = { name = 'AlchemySpellCostReductionEffectName', description = 'AlchemySpellCostReductionEffectDescription' },
    impactResistance = { name = 'AlchemyImpactResistanceEffectName', description = 'AlchemyImpactResistanceEffectDescription' },
    oneHandedArmorPenetration = { name = 'OneHandedArmorPenetrationEffectName', description = 'OneHandedArmorPenetrationEffectDescription' },
    twoHandedArmorPenetration = { name = 'TwoHandedArmorPenetrationEffectName', description = 'TwoHandedArmorPenetrationEffectDescription' },
    movementSpeed = { name = 'PureMovementSpeedEffectName', description = 'PureMovementSpeedEffectDescription' },
    magickaRegeneration = { name = 'MagickaRegenEffectName', description = 'MagickaRegenEffectDescription' },
    maxHealth = { name = 'PureMaxHealthEffectName', description = 'PureMaxHealthEffectDescription' },
    maxMagicka = { name = 'PureMaxMagickaEffectName', description = 'PureMaxMagickaEffectDescription' },
    maxFatigue = { name = 'PureMaxFatigueEffectName', description = 'PureMaxFatigueEffectDescription' },
    barter = { name = 'FortifyBarterEffectName', description = 'FortifyBarterEffectDescription' },
    speechChecks = { name = 'FortifySpeechEffectName', description = 'FortifySpeechEffectDescription' },
    muffle = { name = 'MuffleEffectName', description = 'MuffleEffectDescription' },
    spellAbsorption = { name = 'PureSpellAbsorptionEffectName', description = 'PureSpellAbsorptionEffectDescription' },
    mageArmor1 = { name = 'MageArmorEffectName', description = 'MageArmorEffectDescription' },
    mageArmor2 = { name = 'MageArmorEffectName', description = 'MageArmorEffectDescription' },
    mageArmor3 = { name = 'MageArmorEffectName', description = 'MageArmorEffectDescription' },
    lessPhysicalDamage = { name = 'LessPhysicalDamageEffectName', description = 'LessPhysicalDamageEffectDescription' },
    lessMagicDamage = { name = 'LessMagicDamageEffectName', description = 'LessMagicDamageEffectDescription' },
    lessElementalDamage = { name = 'LessElementalDamageEffectName', description = 'LessElementalDamageEffectDescription' },
    lessFireDamage = { name = 'LessFireDamageEffectName', description = 'LessFireDamageEffectDescription' },
    lessFrostDamage = { name = 'LessFrostDamageEffectName', description = 'LessFrostDamageEffectDescription' },
    lessShockDamage = { name = 'LessShockDamageEffectName', description = 'LessShockDamageEffectDescription' },
    lessPoisonDamage = { name = 'LessPoisonDamageEffectName', description = 'LessPoisonDamageEffectDescription' },
}

local testSpellLocalization = {
    meleeDamage = 'PureMeleeDamageTestSpellName',
    carryWeight = 'PureCarryWeightTestSpellName',
    handToHandDamage = 'PureHandToHandTestSpellName',
    fatigueRegeneration = 'PureFatigueRegenTestSpellName',
    rangedDamage = 'PureRangedDamageTestSpellName',
    shortBladeDamage = 'PureShortBladeDamageTestSpellName',

    healthRegeneration = 'AlchemyHealthRegenTestSpellName',
    block = 'AlchemyFortifyBlockTestSpellName',
    lockpickingPrecision = 'AlchemyLockpickingPrecisionTestSpellName',
    pickpocketExpertise = 'AlchemyPickpocketExpertiseTestSpellName',
    spellCostReduction = 'AlchemySpellCostReductionTestSpellName',
    impactResistance = 'AlchemyImpactResistanceTestSpellName',
    oneHandedArmorPenetration = 'OneHandedArmorPenetrationTestSpellName',
    twoHandedArmorPenetration = 'TwoHandedArmorPenetrationTestSpellName',
    movementSpeed = 'PureMovementSpeedTestSpellName',
    maxHealth = 'PureMaxHealthTestSpellName',
    maxMagicka = 'PureMaxMagickaTestSpellName',
    maxFatigue = 'PureMaxFatigueTestSpellName',
    barter = 'FortifyBarterTestSpellName',
    speechChecks = 'FortifySpeechTestSpellName',
    spellAbsorption = 'PureSpellAbsorptionTestSpellName',
    lessMagicDamage = 'LessMagicDamageTestSpellName',
    lessElementalDamage = 'LessElementalDamageTestSpellName',
    lessFireDamage = 'LessFireDamageTestSpellName',
    lessFrostDamage = 'LessFrostDamageTestSpellName',
    lessShockDamage = 'LessShockDamageTestSpellName',
    lessPoisonDamage = 'LessPoisonDamageTestSpellName',
}


local attributeDescriptionLocalization = {
    sStrDesc = 'AttributeStrengthDescriptionRequiem',
    sEndDesc = 'AttributeEnduranceDescriptionRequiem',
    sAgiDesc = 'AttributeAgilityDescriptionRequiem',
    sSpdDesc = 'AttributeSpeedDescriptionRequiem',
    sWilDesc = 'AttributeWillpowerDescriptionRequiem',
    sIntDesc = 'AttributeIntelligenceDescriptionRequiem',
    sPerDesc = 'AttributePersonalityDescriptionRequiem',
    sLucDesc = 'AttributeLuckDescriptionRequiem',
}

local function applyAttributeDescriptions()
    local applied = 0
    for gmstId, l10nKey in pairs(attributeDescriptionLocalization) do
        content.gameSettings.records[gmstId] = L(l10nKey)
        applied = applied + 1
    end
    return applied
end

local function applyRangedBallistics()
    local cfg = ((balance.combat or {}).rangedBallistics or {})
    if cfg.enabled ~= true then
        return false, nil, nil, nil, nil
    end

    local minId = 'fProjectileMinSpeed'
    local maxId = 'fProjectileMaxSpeed'
    local oldMin = tonumber(content.gameSettings.records[minId])
    local oldMax = tonumber(content.gameSettings.records[maxId])
    local newMin = math.max(1.0, tonumber(cfg.projectileMinSpeed) or oldMin or 400.0)
    local newMax = math.max(newMin, tonumber(cfg.projectileMaxSpeed) or oldMax or 3000.0)

    content.gameSettings.records[minId] = newMin
    content.gameSettings.records[maxId] = newMax
    return true, oldMin, oldMax, newMin, newMax
end

local function registerPureEffect(key, def)
    if not def or not def.id then return false end
    local loc = effectLocalization[key]
    if not loc then return false end
    local requestedTemplateId = def.template or 'fortifymagicka'
    local template = content.magicEffects.records[requestedTemplateId]
    local actualTemplateId = requestedTemplateId
    if not template then
        -- Custom effects are data-only Requiem effects. A missing cosmetic
        -- template must never prevent the effect itself (and every runtime
        -- consumer) from loading. Fortify Magicka is a known-good 0.51
        -- template already used by Arcane Flow since v0.38.
        actualTemplateId = 'fortifymagicka'
        template = content.magicEffects.records[actualTemplateId]
    end
    if not template then
        error(string.format('[Requiem:Content] known-good template fortifymagicka missing for %s', tostring(def.id)))
    end
    if actualTemplateId ~= requestedTemplateId then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:Content] template fallback | effect=%s | requested=%s | using=%s',
            tostring(def.id), tostring(requestedTemplateId), tostring(actualTemplateId)
        )) end
    end

    local translate = (key == 'mageArmor1' or key == 'mageArmor2' or key == 'mageArmor3' or key == 'lessPhysicalDamage')
        and LPreferred or L
    content.magicEffects.records[def.id] = {
        template = template,
        name = translate(loc.name),
        description = translate(loc.description),
        baseCost = 0.1,
        school = def.school or 'restoration',
        harmful = def.harmful == true,
        hasAttribute = false,
        hasSkill = false,
        hasDuration = true,
        hasMagnitude = true,
        isAppliedOnce = false,
        nonRecastable = false,
        casterLinked = false,
        unreflectable = false,
        onSelf = true,
        onTouch = true,
        onTarget = true,
        allowsSpellmaking = def.allowsSpellmaking ~= false,
        allowsEnchanting = def.allowsEnchanting ~= false,
    }
    return true
end

local function registerTestSpell(key, effectKey, effectDef, spellDef)
    if not effectDef or not effectDef.id or not spellDef or not spellDef.id then return false end
    local nameKey = testSpellLocalization[effectKey] or testSpellLocalization[key]
    if not nameKey then return false end
    local duration = tonumber(spellDef.durationSeconds) or tonumber(pureCfg.testDurationSeconds) or 60
    local magnitude = tonumber(spellDef.magnitude) or 25
    local unit = effectDef.unit == 'percent' and '%' or ''
    local displayName = string.format('%s (+%g%s)', L(nameKey), magnitude, unit)
    if spellDef.labelSuffix then displayName = displayName .. ' [' .. tostring(spellDef.labelSuffix) .. ']' end
    content.spells.records[spellDef.id] = {
        name = displayName,
        type = content.spells.TYPE.Spell,
        cost = 0,
        starterSpellFlag = false,
        isAutocalc = false,
        alwaysSucceedFlag = true,
        effects = {
            {
                id = effectDef.id,
                range = content.RANGE.Self,
                duration = duration,
                magnitudeMin = magnitude,
                magnitudeMax = magnitude,
            },
        },
    }
    return true
end

local function registerMagicResistanceTestSpell()
    local spellDef = testSpells.magicResistance
    if not spellDef or not spellDef.id then return false end
    local duration = tonumber(pureCfg.testDurationSeconds) or 60
    local magnitude = tonumber(spellDef.magnitude) or 25
    content.spells.records[spellDef.id] = {
        name = string.format('%s (+%g%%)', L('MagicResistanceBridgeTestSpellName'), magnitude),
        type = content.spells.TYPE.Spell,
        cost = 0,
        starterSpellFlag = false,
        isAutocalc = false,
        alwaysSucceedFlag = true,
        effects = {
            {
                id = 'resistmagicka',
                range = content.RANGE.Self,
                duration = duration,
                magnitudeMin = magnitude,
                magnitudeMax = magnitude,
            },
        },
    }
    return true
end

local function registerLegacyArcaneFlowAlias()
    local cfg = balance.magickaRegen
    local spellCfg = cfg and cfg.debugSpell
    local effectDef = pureEffects.magickaRegeneration
    if not spellCfg or not effectDef then return false end
    content.spells.records[spellCfg.id] = {
        name = L('MagickaRegenTestSpellName'),
        type = content.spells.TYPE.Spell,
        cost = spellCfg.magickaCost,
        starterSpellFlag = false,
        isAutocalc = false,
        alwaysSucceedFlag = spellCfg.alwaysSucceed,
        effects = {
            {
                id = effectDef.id,
                range = content.RANGE.Self,
                duration = spellCfg.durationSeconds,
                magnitudeMin = spellCfg.bonusPercent,
                magnitudeMax = spellCfg.bonusPercent,
            },
        },
    }
    return true
end



local function registerConjurationSummonPerkMarkers()
    local conjCfg = ((balance.perks or {}).conjuration or {})
    local variants = conjCfg.summonVariants or {}
    local defs = {
        -- z81gl qualitative Daedric summon variants.
        {
            cfg = variants.potent or {},
            fallbackEffect = 'requiem_summon_variant_potent',
            fallbackAbility = 'requiem_summon_variant_potent_ability',
            name = 'Requiem Potent Summon Variant [internal]',
        },
        {
            cfg = variants.superior or {},
            fallbackEffect = 'requiem_summon_variant_superior',
            fallbackAbility = 'requiem_summon_variant_superior_ability',
            name = 'Requiem Superior Summon Variant [internal]',
        },
        -- Legacy z81gg marker: retain so old debug-save summons are harmless.
        {
            cfg = conjCfg.legacyElementalBinding or {},
            fallbackEffect = 'requiem_summon_elemental_binding',
            fallbackAbility = 'requiem_summon_elemental_binding_ability',
            name = 'Requiem Elemental Binding Legacy [internal]',
        },
        {
            cfg = conjCfg.darkInfusion or {},
            fallbackEffect = 'requiem_summon_dark_infusion',
            fallbackAbility = 'requiem_summon_dark_infusion_ability',
            name = 'Requiem Dark Infusion [internal]',
        },
        {
            cfg = conjCfg.mysticBanishment or {},
            fallbackEffect = 'requiem_mystic_banishment_marker',
            fallbackAbility = 'requiem_mystic_banishment_marker_ability',
            name = 'Requiem Mystic Banishment [internal]',
        },
    }

    local effectCount, spellCount = 0, 0
    local template = content.magicEffects.records.fortifymagicka
    if not template then
        if requiemDebugEnabled() then print('[Requiem:Content:WARN] summon perk marker template fortifymagicka missing') end
        return effectCount, spellCount
    end

    for _, def in ipairs(defs) do
        local effectId = tostring(def.cfg.markerEffectId or def.fallbackEffect)
        local abilityId = tostring(def.cfg.markerAbilityId or def.fallbackAbility)
        content.magicEffects.records[effectId] = {
            template = template,
            name = def.name,
            description = def.name,
            baseCost = 0.0,
            school = 'conjuration',
            harmful = false,
            hasAttribute = false,
            hasSkill = false,
            hasDuration = false,
            hasMagnitude = true,
            isAppliedOnce = false,
            nonRecastable = true,
            casterLinked = false,
            unreflectable = true,
            onSelf = true,
            onTouch = false,
            onTarget = false,
            allowsSpellmaking = false,
            allowsEnchanting = false,
        }
        content.spells.records[abilityId] = {
            name = def.name,
            type = content.spells.TYPE.Ability,
            cost = 0,
            starterSpellFlag = false,
            isAutocalc = false,
            alwaysSucceedFlag = true,
            effects = {
                {
                    id = effectId,
                    range = content.RANGE.Self,
                    duration = 0,
                    magnitudeMin = 1,
                    magnitudeMax = 1,
                },
            },
        }
        effectCount = effectCount + 1
        spellCount = spellCount + 1
    end
    return effectCount, spellCount
end


-- Bound Weapon item records are runtime-generated in bound_weapons_global.lua.
-- openmw.content 0.51 does not expose mutable Weapon records.

local function conjurationSpellBalance(spell)
    local magicCfg = balance.magic or {}
    local conjCfg = magicCfg.conjuration or {}
    local spellCfg = (conjCfg.spells or {})[spell.id] or {}
    local cost = tonumber(spellCfg.cost) or 1
    local duration = tonumber(spellCfg.duration) or 60
    return math.max(1, math.floor(cost + 0.5)), math.max(1, math.floor(duration + 0.5))
end

local function registerCuratedConjurationSpell(spell)
    if not spell or spell.implemented == false or not spell.id or not spell.effectId or not spell.markerEffectId then
        return false, 'not-implemented'
    end
    local template = content.magicEffects.records[spell.effectId]
    if not template then
        return false, 'missing-magic-effect:' .. tostring(spell.effectId)
    end

    -- v0.69b: never use the native Summon* effect itself. OpenMW stores native
    -- summons by magic-effect id, which means a second Summon Scamp replaces the
    -- first even if Requiem's global cap is 2 or 3. A custom marker cloned from
    -- the original effect preserves the icon/VFX/description but has no native
    -- summoning mechanics. Lua creates and owns each creature instance instead.
    content.magicEffects.records[spell.markerEffectId] = {
        template = template,
        name = L(spell.nameKey),
        baseCost = 0.1,
        school = 'conjuration',
        harmful = false,
        hasAttribute = false,
        hasSkill = false,
        hasDuration = true,
        hasMagnitude = false,
        isAppliedOnce = false,
        nonRecastable = false,
        casterLinked = false,
        unreflectable = true,
        onSelf = true,
        onTouch = false,
        onTarget = false,
        allowsSpellmaking = false,
        allowsEnchanting = false,
    }

    local cost, duration = conjurationSpellBalance(spell)
    content.spells.records[spell.id] = {
        name = L(spell.nameKey),
        type = content.spells.TYPE.Spell,
        cost = cost,
        starterSpellFlag = false,
        isAutocalc = false,
        -- Requiem magic has no vanilla cast-chance RNG. Resource economy and
        -- perks determine whether a spell is practical, never a dice roll.
        alwaysSucceedFlag = true,
        effects = {
            {
                id = spell.markerEffectId,
                range = content.RANGE.Self,
                duration = duration,
                magnitudeMin = 1,
                magnitudeMax = 1,
            },
        },
    }
    -- Mystic Binding duration is skill-scaled (+2% per Conjuration point)
    -- and deliberately ignores the spell's rank/mastery. ActiveSpell duration
    -- comes from the spell record, so pre-create one hidden marker per integer
    -- skill value. Casting selects the matching marker at release time.
    if spellCatalog.hasTag(spell, 'boundWeapon') then
        for skill = 0, 100 do
            local markerId = conjurationDuration.boundMarkerId(spell.id, skill)
            content.spells.records[markerId] = {
                name = L(spell.nameKey),
                type = content.spells.TYPE.Spell,
                cost = 0, starterSpellFlag = false, isAutocalc = false, alwaysSucceedFlag = true,
                effects = {{
                    id = spell.markerEffectId, range = content.RANGE.Self,
                    duration = conjurationDuration.boundDuration(duration, skill),
                    magnitudeMin = 1, magnitudeMax = 1,
                }},
            }
        end
        -- Old debug-save compatibility only; new casts never select this id.
        content.spells.records[spell.id .. '_mystic_binding'] = {
            name = L(spell.nameKey),
            type = content.spells.TYPE.Spell,
            cost = 0, starterSpellFlag = false, isAutocalc = false, alwaysSucceedFlag = true,
            effects = {{
                id = spell.markerEffectId, range = content.RANGE.Self,
                duration = conjurationDuration.boundDuration(duration, 50),
                magnitudeMin = 1, magnitudeMax = 1,
            }},
        }
    end
    if spellCatalog.hasTag(spell, 'boundArmor') or spellCatalog.hasTag(spell, 'boundShield') then
        local isShield = spellCatalog.hasTag(spell, 'boundShield')
        for skill = 0, 100 do
            local markerId = isShield
                and conjurationDuration.boundShieldMarkerId(spell.id, skill)
                or conjurationDuration.boundArmorMarkerId(spell.id, skill)
            local markerDuration = isShield
                and conjurationDuration.boundShieldDuration(duration, skill)
                or conjurationDuration.boundArmorDuration(duration, skill)
            content.spells.records[markerId] = {
                name = L(spell.nameKey),
                type = content.spells.TYPE.Spell,
                cost = 0, starterSpellFlag = false, isAutocalc = false, alwaysSucceedFlag = true,
                effects = {{
                    id = spell.markerEffectId, range = content.RANGE.Self,
                    duration = markerDuration,
                    magnitudeMin = 1, magnitudeMax = 1,
                }},
            }
        end
    end
    return true
end

local function alterationSpellBalance(spell)
    local magicCfg = balance.magic or {}
    local altCfg = magicCfg.alteration or {}
    local spellCfg = (altCfg.spells or {})[spell.id] or {}
    return {
        cost = math.max(1, math.floor((tonumber(spellCfg.cost) or 1) + 0.5)),
        duration = math.max(1, math.floor((tonumber(spellCfg.duration) or 1) + 0.5)),
        armorRating = math.max(0, tonumber(spellCfg.armorRating) or 0),
        lessPhysicalDamagePercent = math.max(0, math.min(100, tonumber(spellCfg.lessPhysicalDamagePercent) or 0)),
    }
end

local function registerCuratedAlterationSpell(spell)
    if not spell or spell.implemented == false or not spell.id or not spell.effectKey then
        return false, 'not-implemented'
    end
    local effectDef = pureEffects[spell.effectKey]
    if not effectDef or not effectDef.id or not content.magicEffects.records[effectDef.id] then
        return false, 'missing-mage-armor-effect:' .. tostring(spell.effectKey)
    end

    local b = alterationSpellBalance(spell)
    local effects = {{
        id = effectDef.id,
        range = content.RANGE.Self,
        duration = b.duration,
        magnitudeMin = b.armorRating,
        magnitudeMax = b.armorRating,
    }}
    if b.lessPhysicalDamagePercent > 0 then
        local lessDef = pureEffects.lessPhysicalDamage
        if not lessDef or not lessDef.id or not content.magicEffects.records[lessDef.id] then
            return false, 'missing-less-physical-damage-effect'
        end
        effects[#effects + 1] = {
            id = lessDef.id,
            range = content.RANGE.Self,
            duration = b.duration,
            magnitudeMin = b.lessPhysicalDamagePercent,
            magnitudeMax = b.lessPhysicalDamagePercent,
        }
    end

    content.spells.records[spell.id] = {
        name = LPreferred(spell.nameKey),
        type = content.spells.TYPE.Spell,
        cost = b.cost,
        starterSpellFlag = false,
        isAutocalc = false,
        alwaysSucceedFlag = true,
        effects = effects,
    }
    return true
end

local function registerConjurationStatusSpells(spell)
    if not spell or spell.implemented == false or not spell.id or not spell.markerEffectId then return 0 end
    local count = 0
    for _, duration in ipairs(conjurationStatus.possibleDurations(spell)) do
        local recordId = conjurationStatus.recordId(spell.id, duration)
        content.spells.records[recordId] = {
            name = L(spell.nameKey),
            type = content.spells.TYPE.Spell,
            cost = 0,
            starterSpellFlag = false,
            isAutocalc = false,
            alwaysSucceedFlag = true,
            effects = {
                {
                    id = spell.markerEffectId,
                    range = content.RANGE.Self,
                    duration = duration,
                    magnitudeMin = 1,
                    magnitudeMax = 1,
                },
            },
        }
        count = count + 1
    end
    return count
end

local function registerAbilitySelectors()
    local defs = abilityCatalog.all()
    if #defs == 0 then return 0 end

    local fallbackTemplate = content.magicEffects.records.nighteye
        or content.magicEffects.records.restorefatigue
        or content.magicEffects.records.fortifymagicka
    if not fallbackTemplate then return 0 end

    local count = 0
    for _, def in ipairs(defs) do
        local effectId = 'requiem_ability_selector_' .. tostring(def.id)
        local template = def.effectId and content.magicEffects.records[def.effectId] or fallbackTemplate
        template = template or fallbackTemplate

        content.magicEffects.records[effectId] = {
            template = template,
            name = LPreferred(def.nameKey),
            description = LPreferred(def.descriptionKey),
            baseCost = 0.1,
            school = tostring(def.selectorSchool or 'illusion'),
            harmful = false,
            hasAttribute = false,
            hasSkill = false,
            hasDuration = false,
            hasMagnitude = false,
            isAppliedOnce = true,
            nonRecastable = true,
            casterLinked = false,
            unreflectable = true,
            onSelf = true,
            onTouch = false,
            onTarget = false,
            allowsSpellmaking = false,
            allowsEnchanting = false,
        }

        content.spells.records[def.spellId] = {
            name = LPreferred(def.nameKey),
            type = (def.selectorType == 'power') and content.spells.TYPE.Power or content.spells.TYPE.Spell,
            cost = 0,
            starterSpellFlag = false,
            isAutocalc = false,
            alwaysSucceedFlag = true,
            effects = {
                {
                    id = effectId,
                    range = content.RANGE.Self,
                    duration = 0,
                    magnitudeMin = 1,
                    magnitudeMax = 1,
                },
            },
        }
        count = count + 1
    end
    return count
end


local function registerRacialTraitSpells()
    if (balance.racialTraits or {}).enabled == false then return 0 end
    local count = 0
    for _, profile in pairs(racialTraits.races()) do
        for _, spellDef in ipairs(profile.spells or {}) do
            local effects = {}
            local valid = true
            for _, e in ipairs(spellDef.effects or {}) do
                local id = e.id
                local resolvedFromNativeSpell = false

                -- Native Morrowind MagicEffect record IDs are not guaranteed to
                -- use the same textual key as OpenMW's EFFECT_TYPE name. For
                -- racial traits that must use a vanilla effect, resolve the ID
                -- from a known vanilla spell first.
                if e.nativeSpellId then
                    local nativeSpell = content.spells.records[tostring(e.nativeSpellId)]
                    local nativeEffect = nativeSpell and nativeSpell.effects and nativeSpell.effects[1] or nil
                    if nativeEffect and nativeEffect.id ~= nil then
                        id = nativeEffect.id
                        resolvedFromNativeSpell = true
                    elseif e.effectTypeKey and core.magic and core.magic.EFFECT_TYPE then
                        id = core.magic.EFFECT_TYPE[e.effectTypeKey]
                        resolvedFromNativeSpell = id ~= nil
                    end
                end

                if id == nil or (not resolvedFromNativeSpell and content.magicEffects.records[id] == nil) then
                    valid = false
                    if requiemDebugEnabled() then print(string.format(
                        '[Requiem:Races:WARN] missing effect %s for %s',
                        tostring(id), tostring(spellDef.id)
                    )) end
                    break
                end

                local magnitude = math.max(0, tonumber(e.magnitude) or 0)
                effects[#effects + 1] = {
                    id = id, range = content.RANGE.Self, duration = 0,
                    magnitudeMin = magnitude, magnitudeMax = magnitude,
                }
            end
            if valid and #effects > 0 then
                content.spells.records[spellDef.id] = {
                    name = LPreferred(spellDef.nameKey),
                    type = content.spells.TYPE.Ability,
                    cost = 0, starterSpellFlag = false, isAutocalc = false,
                    alwaysSucceedFlag = true, effects = effects,
                }
                count = count + 1
            end
        end
    end
    return count
end

local function registerPowerOfTheCombatant()
    local pcfg = ((((balance.perks or {}).armor or {}).powerOfTheCombatant) or {})
    local spellId = tostring(pcfg.spellId or '')
    local effectId = tostring(pcfg.markerEffectId or '')
    if spellId == '' or effectId == '' then return false end

    local template = content.magicEffects.records.restorefatigue or content.magicEffects.records.fortifyfatigue
        or content.magicEffects.records.fortifymagicka
    if not template then return false end

    content.magicEffects.records[effectId] = {
        template = template,
        name = LPreferred('PowerOfTheCombatantEffectName'),
        description = LPreferred('PowerOfTheCombatantEffectDescription', {
            instant = tonumber(pcfg.instantFatigueRestore) or 100,
            perSecond = tonumber(pcfg.fatigueRestorePerSecond) or 25,
            duration = tonumber(pcfg.durationSeconds) or 30,
        }),
        baseCost = 0.1,
        school = 'restoration',
        harmful = false,
        hasAttribute = false,
        hasSkill = false,
        hasDuration = true,
        hasMagnitude = true,
        isAppliedOnce = false,
        nonRecastable = true,
        casterLinked = false,
        unreflectable = true,
        onSelf = true,
        onTouch = false,
        onTarget = false,
        allowsSpellmaking = false,
        allowsEnchanting = false,
    }

    content.spells.records[spellId] = {
        name = LPreferred('PowerOfTheCombatantPowerName'),
        type = content.spells.TYPE.Power,
        cost = 0,
        starterSpellFlag = false,
        isAutocalc = false,
        alwaysSucceedFlag = true,
        effects = {
            {
                id = effectId,
                range = content.RANGE.Self,
                duration = math.max(1, math.floor((tonumber(pcfg.durationSeconds) or 30) + 0.5)),
                magnitudeMin = 1,
                magnitudeMax = 1,
            },
        },
    }
    return true
end

local function registerConjurationTestMagickaSpell()
    local conjCfg = ((balance.magic or {}).conjuration or {})
    local testCfg = conjCfg.testBootstrap or {}
    if testCfg.enabled ~= true or testCfg.grantMaxMagickaTestSpell ~= true then return false end
    local spellId = tostring(testCfg.maxMagickaTestSpellId or '')
    if spellId == '' then return false end
    local effectDef = pureEffects.maxMagicka
    if not effectDef or not effectDef.id then return false end

    local magnitude = math.max(1, tonumber(testCfg.maxMagickaMagnitude) or 1000)
    local duration = math.max(1, tonumber(testCfg.maxMagickaDurationSeconds) or 3600)
    content.spells.records[spellId] = {
        name = string.format('%s (+%g)', L('ConjurationTestMagickaSpellName'), magnitude),
        type = content.spells.TYPE.Spell,
        cost = 0,
        starterSpellFlag = false,
        isAutocalc = false,
        alwaysSucceedFlag = true,
        effects = {
            {
                id = effectDef.id,
                range = content.RANGE.Self,
                duration = duration,
                magnitudeMin = magnitude,
                magnitudeMax = magnitude,
            },
        },
    }
    return true
end


local function registerStealthInvisibilityTestSpell()
    local testCfg = ((balance.stealthPrototype or {}).stealthSkillTestBootstrap or {})
    if testCfg.enabled ~= true or testCfg.grantInvisibilityTestSpell ~= true then return false end
    local spellId = tostring(testCfg.invisibilityTestSpellId or '')
    if spellId == '' then return false end
    local duration = math.max(1, math.floor((tonumber(testCfg.invisibilityTestSpellDurationSeconds) or 120) + 0.5))
    local visualChameleon = math.max(0, math.min(74, tonumber(testCfg.invisibilityVisualChameleonMagnitude) or 74))

    content.spells.records[spellId] = {
        name = LPreferred('StealthInvisibilityTestSpellName'),
        type = content.spells.TYPE.Spell,
        cost = 0,
        starterSpellFlag = false,
        isAutocalc = false,
        alwaysSucceedFlag = true,
        effects = {
            {
                -- v0.96z9: 74% Chameleon reproduces the near-transparent
                -- appearance without tripping OpenMW's >=75% magical-hidden
                -- gate that prevents scripted Combat from engaging the target.
                id = 'chameleon',
                range = content.RANGE.Self,
                duration = duration,
                magnitudeMin = visualChameleon,
                magnitudeMax = visualChameleon,
            },
        },
    }
    return true
end



local function registerMuffleSpellAndTenPaceEnchant()
    local stealthCfg = balance.stealthPrototype or {}
    local muffleCfg = stealthCfg.muffle or {}
    local effectDef = pureEffects.muffle
    if not effectDef or not effectDef.id then return false, false end

    local spellId = tostring(muffleCfg.spellId or 'requiem_illusion_muffle')
    local magnitude = math.max(0, math.min(100, tonumber(muffleCfg.spellMagnitude) or 50))
    local duration = math.max(1, math.floor((tonumber(muffleCfg.spellDurationSeconds) or 60) + 0.5))
    local cost = math.max(0, math.floor((tonumber(muffleCfg.spellCost) or 30) + 0.5))
    local spellRegistered = false
    if spellId ~= '' then
        content.spells.records[spellId] = {
            name = LPreferred('MuffleSpellName'),
            type = content.spells.TYPE.Spell,
            cost = cost,
            starterSpellFlag = false,
            isAutocalc = false,
            alwaysSucceedFlag = (((balance.stealthPrototype or {}).stealthSkillTestBootstrap or {}).testSpellsAlwaysSucceed ~= false),
            effects = {
                {
                    id = effectDef.id,
                    range = content.RANGE.Self,
                    duration = duration,
                    magnitudeMin = magnitude,
                    magnitudeMax = magnitude,
                },
            },
        }
        spellRegistered = true
    end

    local enchantId = 'tenpaceboots_en'
    local oldEnchant = content.enchantments.records[enchantId]
    local bootsRegistered = false
    if oldEnchant then
        local bootsMagnitude = math.max(0, math.min(100, tonumber(muffleCfg.tenPaceBootsMagnitude) or 100))
        content.enchantments.records[enchantId] = {
            template = oldEnchant,
            type = content.enchantments.TYPE.ConstantEffect,
            cost = 0,
            charge = 0,
            isAutocalc = false,
            effects = {
                {
                    id = effectDef.id,
                    range = content.RANGE.Self,
                    duration = 0,
                    magnitudeMin = bootsMagnitude,
                    magnitudeMax = bootsMagnitude,
                },
            },
        }
        bootsRegistered = true
    else
        if requiemDebugEnabled() then print('[Requiem:Content] WARNING | tenpaceboots_en missing; Ten Pace Boots Muffle override skipped') end
    end
    return spellRegistered, bootsRegistered
end


local smithingRecipeBookContent = {
    basicSmithing = { name='SmithingRecipeBookBasicName', text='SmithingRecipeBookBasicText' },
    chitinCrafting = { name='SmithingRecipeBookChitinName', text='SmithingRecipeBookChitinText' },
    bonemoldCrafting = { name='SmithingRecipeBookBonemoldName', text='SmithingRecipeBookBonemoldText' },
    dwemerMetallurgy = { name='SmithingRecipeBookDwemerName', text='SmithingRecipeBookDwemerText' },
    orcishSmithing = { name='SmithingRecipeBookOrcishName', text='SmithingRecipeBookOrcishText' },
    adamantiumSmithing = { name='SmithingRecipeBookAdamantiumName', text='SmithingRecipeBookAdamantiumText' },
    glassSmithing = { name='SmithingRecipeBookGlassName', text='SmithingRecipeBookGlassText' },
    ebonySmithing = { name='SmithingRecipeBookEbonyName', text='SmithingRecipeBookEbonyText' },
    stalhrimSmithing = { name='SmithingRecipeBookStalhrimName', text='SmithingRecipeBookStalhrimText' },
    daedricSmithing = { name='SmithingRecipeBookDaedricName', text='SmithingRecipeBookDaedricText' },
    dreughCrafting = { name='SmithingRecipeBookDreughName', text='SmithingRecipeBookDreughText' },
    indorilCrafting = { name='SmithingRecipeBookIndorilName', text='SmithingRecipeBookIndorilText' },
    bearArmor = { name='SmithingRecipeBookBearName', text='SmithingRecipeBookBearText' },
    wolfArmor = { name='SmithingRecipeBookWolfName', text='SmithingRecipeBookWolfText' },
    snowBearArmor = { name='SmithingRecipeBookSnowBearName', text='SmithingRecipeBookSnowBearText' },
    snowWolfArmor = { name='SmithingRecipeBookSnowWolfName', text='SmithingRecipeBookSnowWolfText' },
}

local function registerSmithingRecipeBooks()
    local books = (craftingRecords or {}).books or {}
    local baseId = books.basicSmithing
    local baseTemplate = baseId and content.books.records[baseId] or nil
    local count = 0
    local created = 0
    for key, loc in pairs(smithingRecipeBookContent) do
        local recordId = books[key]
        if recordId then
            local existing = content.books.records[recordId]
            local template = existing or baseTemplate
            if template then
                content.books.records[recordId] = {
                    template = template,
                    name = LPreferred(loc.name),
                    text = LPreferred(loc.text),
                }
                count = count + 1
                if not existing then created = created + 1 end
            else
                if requiemDebugEnabled() then print('[Requiem:Content:WARN] Smithing recipe book template unavailable | id=' .. tostring(recordId)) end
            end
        end
    end
    return count, created
end

local function registerSupernaturalWeaponEffects()
    local defs = {
        {
            id = 'requiem_turn_undead_weapon',
            template = 'demoralizecreature',
            name = 'TurnUndeadWeaponEffectName',
            description = 'TurnUndeadWeaponEffectDescription',
            school = 'restoration',
        },
        {
            id = 'requiem_banish_daedra_weapon',
            template = 'dispel',
            name = 'BanishDaedraWeaponEffectName',
            description = 'BanishDaedraWeaponEffectDescription',
            school = 'conjuration',
        },
    }
    local count = 0
    for _, def in ipairs(defs) do
        local template = content.magicEffects.records[def.template] or content.magicEffects.records.damagehealth
        if template then
            content.magicEffects.records[def.id] = {
                template = template,
                name = LPreferred(def.name),
                description = LPreferred(def.description),
                baseCost = 1.0,
                school = def.school,
                harmful = true,
                hasAttribute = false,
                hasSkill = false,
                hasDuration = true,
                hasMagnitude = true,
                isAppliedOnce = false,
                nonRecastable = false,
                casterLinked = false,
                unreflectable = false,
                onSelf = false,
                onTouch = true,
                onTarget = false,
                allowsSpellmaking = false,
                allowsEnchanting = true,
            }
            count = count + 1
        else
            if requiemDebugEnabled() then print('[Requiem:Content:WARN] supernatural weapon effect template unavailable | ' .. tostring(def.id)) end
        end
    end
    local turnDuration = tonumber(((((balance.perks or {}).conjuration or {}).mysticBanishment or {}).turnUndeadDurationSeconds)) or 6
    local function procSpell(id, effectId, name)
        if content.magicEffects.records[effectId] then
            content.spells.records[id] = {
                name = name,
                type = content.spells.TYPE.Spell,
                cost = 0, starterSpellFlag = false, isAutocalc = false, alwaysSucceedFlag = true,
                effects = {{ id=effectId, range=content.RANGE.Self, duration=turnDuration, magnitudeMin=100, magnitudeMax=100 }},
            }
        end
    end
    procSpell('requiem_turn_undead_creature_proc', 'demoralizecreature', 'Requiem Turn Undead Creature [internal]')
    procSpell('requiem_turn_undead_humanoid_proc', 'demoralizehumanoid', 'Requiem Turn Undead Humanoid [internal]')
    return count
end

local function registerDaedraControlSpells()
    local cfg = ((((balance.perks or {}).conjuration or {}).daedraControl) or {})
    local defs = {
        {
            effectId = 'requiem_banish_daedra_spell_effect',
            spellId = 'requiem_conj_banish_daedra',
            template = 'dispel',
            nameKey = 'SpellBanishDaedraName',
            descKey = 'SpellBanishDaedraDescription',
            cost = tonumber(cfg.banishCost) or 80,
            duration = 1,
            magnitude = tonumber(cfg.banishPower) or 30,
        },
        {
            effectId = 'requiem_command_daedra_spell_effect',
            spellId = 'requiem_conj_command_daedra',
            template = 'commandcreature',
            nameKey = 'SpellCommandDaedraName',
            descKey = 'SpellCommandDaedraDescription',
            cost = tonumber(cfg.commandCost) or 120,
            duration = math.max(1, math.floor((tonumber(cfg.commandDurationSeconds) or 60) + 0.5)),
            magnitude = tonumber(cfg.commandPower) or 30,
        },
    }
    local effects, spells = 0, 0
    for _, def in ipairs(defs) do
        local template = content.magicEffects.records[def.template] or content.magicEffects.records.dispel
        if template then
            content.magicEffects.records[def.effectId] = {
                template = template,
                name = LPreferred(def.nameKey),
                description = LPreferred(def.descKey),
                baseCost = 1.0,
                school = 'conjuration',
                harmful = true,
                hasAttribute = false,
                hasSkill = false,
                hasDuration = true,
                hasMagnitude = true,
                isAppliedOnce = false,
                nonRecastable = false,
                casterLinked = false,
                unreflectable = false,
                onSelf = false,
                onTouch = false,
                onTarget = true,
                allowsSpellmaking = false,
                allowsEnchanting = false,
            }
            content.spells.records[def.spellId] = {
                name = LPreferred(def.nameKey),
                type = content.spells.TYPE.Spell,
                cost = math.max(1, math.floor(def.cost + 0.5)),
                starterSpellFlag = false,
                isAutocalc = false,
                alwaysSucceedFlag = true,
                effects = {{
                    id = def.effectId,
                    range = content.RANGE.Target,
                    duration = def.duration,
                    magnitudeMin = def.magnitude,
                    magnitudeMax = def.magnitude,
                }},
            }
            effects = effects + 1
            spells = spells + 1
        else
            if requiemDebugEnabled() then print('[Requiem:Content:WARN] Daedra control template unavailable | ' .. tostring(def.spellId)) end
        end
    end
    return effects, spells
end

local function onContentFilesLoaded()
    local smithingBookCount, smithingBooksCreated = registerSmithingRecipeBooks()
    -- v0.96z81cn: the engine-owned Repair service row is now the native entry
    -- point for Requiem's paid smithing service hub.
    content.gameSettings.records.sRepair = LPreferred('NpcSmithingTitle')
    local attributeDescriptionCount = applyAttributeDescriptions()
    local ballisticsApplied, oldProjectileMin, oldProjectileMax, newProjectileMin, newProjectileMax = applyRangedBallistics()
    local effectCount = 0
    local spellCount = 0
    effectCount = effectCount + registerSupernaturalWeaponEffects()
    local daedraControlEffects, daedraControlSpells = registerDaedraControlSpells()
    effectCount = effectCount + daedraControlEffects
    spellCount = spellCount + daedraControlSpells
    local summonMarkerEffects, summonMarkerSpells = registerConjurationSummonPerkMarkers()
    effectCount = effectCount + summonMarkerEffects
    spellCount = spellCount + summonMarkerSpells
    for key, def in pairs(pureEffects) do
        if registerPureEffect(key, def) then effectCount = effectCount + 1 end
    end
    for key, spellDef in pairs(testSpells) do
        if key ~= 'magicResistance' then
            local effectKey = spellDef.effectKey or key
            local effectDef = pureEffects[effectKey]
            if registerTestSpell(key, effectKey, effectDef, spellDef) then spellCount = spellCount + 1 end
        end
    end
    if registerMagicResistanceTestSpell() then spellCount = spellCount + 1 end
    if registerLegacyArcaneFlowAlias() then spellCount = spellCount + 1 end
    local racialSpellCount = registerRacialTraitSpells()
    spellCount = spellCount + racialSpellCount
    spellCount = spellCount + registerAbilitySelectors()
    if registerPowerOfTheCombatant() then spellCount = spellCount + 1 end
    if registerConjurationTestMagickaSpell() then spellCount = spellCount + 1 end
    if registerStealthInvisibilityTestSpell() then spellCount = spellCount + 1 end
    local muffleSpellRegistered, tenPaceEnchantRegistered = registerMuffleSpellAndTenPaceEnchant()
    if muffleSpellRegistered then spellCount = spellCount + 1 end

    local conjRegistered, conjStatusRegistered, conjSkipped = 0, 0, {}
    local alterationRegistered, alterationSkipped = 0, {}
    for _, spell in ipairs(spellCatalog.forSchool('alteration', true)) do
        local ok, reason = registerCuratedAlterationSpell(spell)
        if ok then
            alterationRegistered = alterationRegistered + 1
        else
            alterationSkipped[#alterationSkipped + 1] = tostring(spell.id) .. ':' .. tostring(reason)
        end
    end
    for _, spell in ipairs(spellCatalog.forSchool('conjuration', true)) do
        local ok, reason = registerCuratedConjurationSpell(spell)
        if ok then
            conjRegistered = conjRegistered + 1
            if spellCatalog.hasTag(spell, 'summon') then
                conjStatusRegistered = conjStatusRegistered + registerConjurationStatusSpells(spell)
            end
        else
            conjSkipped[#conjSkipped + 1] = tostring(spell.id) .. ':' .. tostring(reason)
        end
    end

    if requiemDebugEnabled() then print(string.format(
        '[Requiem:Content] v0.96z81hp5 READY | customEffects=%d | spells=%d | racialSpells=%d | alterationSpells=%d | conjurationSpells=%d | summonStatusSpells=%d | attributeDescriptions=%d | smithingRecipeBooks=%d(created=%d) | startupBootstrap=%s | muffleSpell=%s | tenPaceMuffle=%s',
        effectCount, spellCount, racialSpellCount, alterationRegistered, conjRegistered, conjStatusRegistered, attributeDescriptionCount,
        smithingBookCount, smithingBooksCreated,
        tostring((((balance.magic or {}).conjuration or {}).testBootstrap or {}).enabled == true),
        tostring(muffleSpellRegistered), tostring(tenPaceEnchantRegistered)
    )) end
    if requiemDebugEnabled() then print('[Requiem:BoundWeapons] LOAD | spells registered; item records are runtime-generated by global authority') end
    local foundationIds, foundationSeen = {}, {}
    for key, spellDef in pairs(testSpells) do
        if spellDef.alchemyFoundation == true then
            local effectKey = spellDef.effectKey or key
            local def = pureEffects[effectKey]
            if def and def.id and not foundationSeen[def.id] then
                foundationSeen[def.id] = true
                foundationIds[#foundationIds + 1] = tostring(def.id)
            end
        end
    end
    table.sort(foundationIds)
    if requiemDebugEnabled() then print(string.format('[Requiem:AlchemyEffects] v0.96z79b FOUNDATION READY | custom=%d | ids=%s', #foundationIds, table.concat(foundationIds, ','))) end

    if ballisticsApplied then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:RangedBallistics] ACTIVE | fProjectileMinSpeed %.0f -> %.0f | fProjectileMaxSpeed %.0f -> %.0f | thrown unchanged | OpenMW native gravity retained',
            tonumber(oldProjectileMin) or -1, tonumber(newProjectileMin) or -1,
            tonumber(oldProjectileMax) or -1, tonumber(newProjectileMax) or -1
        )) end
    end
    if #conjSkipped > 0 then
        if requiemDebugEnabled() then print('[Requiem:Content:WARN] Conjuration records skipped | ' .. table.concat(conjSkipped, ' | ')) end
    end
end

return {
    engineHandlers = {
        onContentFilesLoaded = onContentFilesLoaded,
    },
}
