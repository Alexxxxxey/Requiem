-- Morrowind Requiem v0.96z79b ALCHEMY MAGIC EFFECT FOUNDATION
-- OpenMW 0.51 LOAD-context custom magic effects.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local content = require('openmw.content')
local balance = require('scripts.Requiem.balance_config')
local spellCatalog = require('scripts.Requiem.spell_catalog')
local conjurationDuration = require('scripts.Requiem.conjuration_duration')
local mageArmorDuration = require('scripts.Requiem.mage_armor_duration')
local abilityCatalog = require('scripts.Requiem.ability_catalog')
local racialTraits = require('scripts.Requiem.racial_traits')
local craftingRecords = require('scripts.Requiem.crafting_records')
local conjurationStatus = require('scripts.Requiem.conjuration_status')

local L = core.l10n('Requiem', 'en')
local LPreferred = core.l10n('Requiem')
-- Vanilla Fire magic WAVs exist in the game VFS but have no SOUND records in
-- Morrowind.esm. Own only these two aliases; Frost/Shock use native SOUND IDs.
content.sounds.records.requiem_fire_cast={
    template=content.sounds.records['destruction cast'],
    fileName='sound/fx/magic/fireC.wav',
}
content.sounds.records.requiem_fire_hit={
    template=content.sounds.records['destruction hit'],
    fileName='sound/fx/magic/fireH.wav',
}
-- Keep the original Sound sample under our own ID, so ending this effect
-- cannot stop another source's native "magic sound" loop on the actor.
content.sounds.records[balance.illusion.soundLoop.soundId]={
    template=content.sounds.records['magic sound'],
}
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
    ordinaryMovementCostReduction={name='BirthEffectMovementName',description='BirthEffectMovementDescription'},
    rangedArmorPenetration={name='BirthEffectRangedAPName',description='BirthEffectRangedAPDescription'},
    lockpickingPerkBonus={name='BirthEffectLockPerkName',description='BirthEffectLockPerkDescription'},
    pickpocketPerkBonus={name='BirthEffectPickpocketPerkName',description='BirthEffectPickpocketPerkDescription'},
    lockpickingSweetSpot={name='BirthEffectSweetSpotName',description='BirthEffectSweetSpotDescription'},
    dialogueSkillUnlock={name='BirthEffectDialogueName',description='BirthEffectDialogueDescription'},
    oppositeSexSpeech={name='BirthEffectAffinityName',description='BirthEffectAffinityDescription'},
    undeadSummonSlots={name='BirthEffectUndeadName',description='BirthEffectUndeadDescription'},
    poisonStrength={name='BirthEffectPoisonStrengthName',description='BirthEffectPoisonStrengthDescription'},
    poisonCharges={name='BirthEffectPoisonChargesName',description='BirthEffectPoisonChargesDescription'},
    guardHealing = {name='ItemGuardHealingEffectName',description='ItemGuardHealingEffectDescription'},
    guardFatigueRestore = {name='ItemGuardFatigueRestoreEffectName',description='ItemGuardFatigueRestoreEffectDescription'},
    maxMagickaPenalty = {name='ItemMaxMagickaPenaltyEffectName',description='ItemMaxMagickaPenaltyEffectDescription'},
    guardHealthAbsorb = {name='ItemGuardHealthAbsorbEffectName',description='ItemGuardHealthAbsorbEffectDescription'},
    vampiricAura = {name='ItemVampiricAuraEffectName',description='ItemVampiricAuraEffectDescription'},
    poisonAura = {name='ItemPoisonAuraEffectName',description='ItemPoisonAuraEffectDescription'},
    undeadSummonDuration = {name='ItemUndeadSummonDurationEffectName',description='ItemUndeadSummonDurationEffectDescription'},
    daedraSummonDuration = {name='ItemDaedraSummonDurationEffectName',description='ItemDaedraSummonDurationEffectDescription'},
    allMeleeDamage = {name='ItemAllMeleeDamageEffectName',description='ItemAllMeleeDamageEffectDescription'},
    fireSpellDamage = {name='ItemFireSpellDamageEffectName',description='ItemFireSpellDamageEffectDescription'},
    summonDuration = {name='ItemSummonDurationEffectName',description='ItemSummonDurationEffectDescription'},
    movementSpeedPenalty = {name='ItemMovementSpeedPenaltyEffectName',description='ItemMovementSpeedPenaltyEffectDescription'},
    axeDamage = {name='ItemAxeDamageEffectName',description='ItemAxeDamageEffectDescription'},
    longBladeDamage = {name='ItemLongBladeDamageEffectName',description='ItemLongBladeDamageEffectDescription'},
    spearDamage = {name='ItemSpearDamageEffectName',description='ItemSpearDamageEffectDescription'},
    bluntDamage = {name='ItemBluntDamageEffectName',description='ItemBluntDamageEffectDescription'},
    shortBladeAttackSpeed = {name='ItemShortBladeAttackSpeedEffectName',description='ItemShortBladeAttackSpeedEffectDescription'},
    lightArmorPerPiece = {name='ItemLightArmorPerPieceEffectName',description='ItemLightArmorPerPieceEffectDescription'},
    mediumArmorPerPiece = {name='ItemMediumArmorPerPieceEffectName',description='ItemMediumArmorPerPieceEffectDescription'},
    heavyArmorPerPiece = {name='ItemHeavyArmorPerPieceEffectName',description='ItemHeavyArmorPerPieceEffectDescription'},
    unarmoredArmor = {name='ItemUnarmoredArmorEffectName',description='ItemUnarmoredArmorEffectDescription'},
    smithingImprovement = {name='ItemSmithingImprovementEffectName',description='ItemSmithingImprovementEffectDescription'},
    weaponChargeCostReduction = {name='ItemWeaponChargeCostReductionEffectName',description='ItemWeaponChargeCostReductionEffectDescription'},
    jumpHeight = {name='ItemJumpHeightEffectName',description='ItemJumpHeightEffectDescription'},
    spellCostReductionAlteration = {name='ItemSpellCostReductionAlterationEffectName',description='ItemSpellCostReductionAlterationEffectDescription'},
    spellCostReductionRestoration = {name='ItemSpellCostReductionRestorationEffectName',description='ItemSpellCostReductionRestorationEffectDescription'},
    spellCostReductionDestruction = {name='ItemSpellCostReductionDestructionEffectName',description='ItemSpellCostReductionDestructionEffectDescription'},
    spellCostReductionIllusion = {name='ItemSpellCostReductionIllusionEffectName',description='ItemSpellCostReductionIllusionEffectDescription'},
    spellCostReductionConjuration = {name='ItemSpellCostReductionConjurationEffectName',description='ItemSpellCostReductionConjurationEffectDescription'},
    spellCostReductionMysticism = {name='ItemSpellCostReductionMysticismEffectName',description='ItemSpellCostReductionMysticismEffectDescription'},
    movementSlow = { name='MovementSlowEffectName', description='MovementSlowEffectDescription' },
    attackSlow = { name='AttackSlowEffectName', description='AttackSlowEffectDescription' },
    meleeDamage = { name = 'PureMeleeDamageEffectName', description = 'PureMeleeDamageEffectDescription' },
    carryWeight = { name = 'PureCarryWeightEffectName', description = 'PureCarryWeightEffectDescription' },
    handToHandDamage = { name = 'PureHandToHandEffectName', description = 'PureHandToHandEffectDescription' },
    fatigueRegeneration = { name = 'PureFatigueRegenEffectName', description = 'PureFatigueRegenEffectDescription' },
    healthRegenerationPenalty = {name='HealthRegenPenaltyEffectName',description='HealthRegenPenaltyEffectDescription'},
    fatigueRegenerationPenalty = {name='FatigueRegenPenaltyEffectName',description='FatigueRegenPenaltyEffectDescription'},
    visualDetectionReduction = {name='VisualDetectionReductionEffectName',description='VisualDetectionReductionEffectDescription'},
    spellPreparationPenalty = {name='SpellPreparationPenaltyEffectName',description='SpellPreparationPenaltyEffectDescription'},
    rangedDamage = { name = 'PureRangedDamageEffectName', description = 'PureRangedDamageEffectDescription' },
    bowDrawSpeed = { name='BowDrawSpeedEffectName', description='BowDrawSpeedEffectDescription' },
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
    disposition = { name = 'FortifyDispositionEffectName', description = 'FortifyDispositionEffectDescription' },
    muffle = { name = 'MuffleEffectName', description = 'MuffleEffectDescription' },
    blur = { name = 'BlurEffectName', description = 'BlurEffectDescription' },
    spellAbsorption = { name = 'PureSpellAbsorptionEffectName', description = 'PureSpellAbsorptionEffectDescription' },
    mageArmor1 = { name = 'MageArmorEffectName', description = 'MageArmorEffectDescription' },
    mageArmor2 = { name = 'MageArmorEffectName', description = 'MageArmorEffectDescription' },
    mageArmor3 = { name = 'MageArmorEffectName', description = 'MageArmorEffectDescription' },
    mageArmorScroll = { name = 'MageArmorScrollFixedEffectName', description = 'MageArmorScrollFixedEffectDescription' },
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

local function registerPotionInvisibilityEffect()
    if (balance.alchemyMvp or {}).enabled~=true then return false end
    local def=require('scripts.Requiem.alchemy_mvp_effects').get('invisibility')
    local template=def and content.magicEffects.records[def.templateEffectId]
    if not template then return false,'native-invisibility-template-missing' end
    -- Native duration owns the potion lifetime; shared concealment owns sight,
    -- hearing-compatible rendering and reveal. Never apply native Invisibility.
    content.magicEffects.records[def.magicEffectId]={
        template=template,name=LPreferred(def.nameKey),
        description=LPreferred('AlchemyPotionInvisibilityEffectDescription'),
        school='illusion',baseCost=0,harmful=false,
        hasDuration=true,hasMagnitude=false,hasAttribute=false,hasSkill=false,
        isAppliedOnce=false,casterLinked=false,nonRecastable=false,unreflectable=true,
        onSelf=true,onTouch=false,onTarget=false,
        allowsSpellmaking=false,allowsEnchanting=false,
    }
    return true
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

    local translate = (key == 'mageArmor1' or key == 'mageArmor2' or key == 'mageArmor3'
        or key == 'mageArmorScroll' or key == 'lessPhysicalDamage' or key == 'blur'
        or key == 'movementSlow' or key == 'attackSlow' or key == 'bowDrawSpeed' or def.preferredLocale == true)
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
        unreflectable = def.unreflectable == true,
        onSelf = true,
        onTouch = true,
        onTarget = true,
        allowsSpellmaking = def.allowsSpellmaking ~= false,
        allowsEnchanting = def.allowsEnchanting ~= false,
    }
    return true
end

local function registerBlindPenaltyEffect()
    -- Spell and equipment sources expose the same inert public magnitude.
    -- Register before worn ENCH validation, independently of the spell roster.
    local penalty=balance.illusion.blindPenalty
    if not penalty or not penalty.effectId then return false end
    if content.magicEffects.records[penalty.effectId] then return true end
    local template=content.magicEffects.records.blind
    if not template then return false end
    content.magicEffects.records[penalty.effectId]={
        template=template,name=LPreferred(penalty.nameKey),
        description=LPreferred(penalty.descriptionKey),
        school='illusion',baseCost=0,harmful=false,
        hasDuration=true,hasMagnitude=true,hasAttribute=false,hasSkill=false,
        isAppliedOnce=false,casterLinked=false,nonRecastable=false,unreflectable=true,
        onSelf=true,onTouch=true,onTarget=true,
        allowsSpellmaking=false,allowsEnchanting=false,
    }
    return true
end

local function registerWornItemPassives(group)
    -- Keep item/quest identities. A separate target ENCH isolates a reviewed
    -- item when its original enchantment also belongs to unrelated equipment.
    local seen, count = {}, 0
    for _, profile in ipairs(group.profiles) do
        local id = profile.enchantmentId
        local sourceId = profile.sourceEnchantmentId or id
        local original = assert(content.enchantments.records[sourceId], 'Missing worn enchantment: '..sourceId)
        local effects = {}
        for _, effect in ipairs(profile.effects) do
            local def = effect.key and assert(pureEffects[effect.key], 'Missing worn bonus: '..effect.key)
            local effectId = def and def.id or effect.id
            assert(effectId and effectId ~= 'reflect' and effectId ~= 'fortifyskill')
            assert(content.magicEffects.records[effectId], 'Missing worn effect: '..effectId)
            effects[#effects + 1] = {id=effectId,range=content.RANGE.Self,area=0,duration=0,
                magnitudeMin=effect.magnitude,magnitudeMax=effect.magnitude}
            if effect.affectedAttribute~=nil then
                effects[#effects].affectedAttribute=effect.affectedAttribute
            end
        end
        assert(#effects > 0 and type(profile.disenchantable) == 'boolean')
        if seen[id] then
            -- Original alias items can share one ENCH, but must agree exactly.
            local previous = seen[id]
            assert(previous.sourceId == sourceId and #previous.effects == #effects,
                'Conflicting worn enchantment: '..id)
            for i, effect in ipairs(effects) do
                for key, value in pairs(effect) do
                    assert(previous.effects[i][key] == value, 'Conflicting worn effect: '..id)
                end
            end
        else
            content.enchantments.records[id] = {template=original,
                type=content.enchantments.TYPE.ConstantEffect,isAutocalc=false,cost=0,charge=0,
                effects=effects}
            seen[id], count = {sourceId=sourceId,effects=effects}, count + 1
        end
    end
    return count
end

local function registerSanguineArtifacts()
    return registerWornItemPassives(balance.enchantingMvp.sanguineArtifacts)
end

local function registerGlovePassives()
    return registerWornItemPassives(balance.enchantingMvp.glovePassives)
end

local function registerShoePassives()
    return registerWornItemPassives(balance.enchantingMvp.shoePassives)
end

local function registerBeltPassives()
    return registerWornItemPassives(balance.enchantingMvp.beltPassives)
end

local function registerRobePassives()
    return registerWornItemPassives(balance.enchantingMvp.robePassives)
end

local function registerAmuletPassives()
    return registerWornItemPassives(balance.enchantingMvp.amuletPassives)
end

local function registerRingPassives()
    return registerWornItemPassives(balance.enchantingMvp.ringPassives)
end

local function registerShieldPassives()
    return registerWornItemPassives(balance.enchantingMvp.shieldPassives)
end

local function registerBootPassives()
    return registerWornItemPassives(balance.enchantingMvp.bootPassives)
end

local function registerGreavesPassives()
    return registerWornItemPassives(balance.enchantingMvp.greavesPassives)
end

local function registerGauntletPassives()
    return registerWornItemPassives(balance.enchantingMvp.gauntletPassives)
end

local function registerHelmetPassives()
    return registerWornItemPassives(balance.enchantingMvp.helmetPassives)
end

local function registerCuirassPassives()
    return registerWornItemPassives(balance.enchantingMvp.cuirassPassives)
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
    if spell and spell.tags and spell.tags.daedraControl then
        return content.spells.records[spell.id] ~= nil, 'daedra-control-record'
    end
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

-- SFP transports an inert visual carrier; the shared executor selects exactly
-- one gameplay payload on collision. Never let SFP apply both normal/empowered.
local function registerProjectileCarrier(spell)
    local profile=spell and balance.magicCasting.spells[spell.id]
    if not profile or profile.delivery~='projectile' then return end
    local id=spell.id..'_projectile'
    local effectId=id..'_visual'
    local template=content.magicEffects.records[profile.vfxEffectId]
    content.magicEffects.records[effectId]={
        template=template,
        -- Scale only this carrier. SFP still resolves GMST/race-speed settings.
        speed=(tonumber(template.speed) or 1)*(tonumber(profile.projectileSpeedMultiplier) or 1),
        name=LPreferred(spell.nameKey), description='', school=spell.school,
        baseCost=0, harmful=false, hasDuration=false, hasMagnitude=false,
        hasAttribute=false, hasSkill=false, isAppliedOnce=true,
        casterLinked=false, nonRecastable=false, unreflectable=true,
        onSelf=false, onTouch=false, onTarget=true,
        allowsSpellmaking=false, allowsEnchanting=false,
    }
    content.spells.records[id]={
        name=LPreferred(spell.nameKey), type=content.spells.TYPE.Spell,
        cost=0, starterSpellFlag=false, isAutocalc=false, alwaysSucceedFlag=true,
        effects={{id=effectId,range=content.RANGE.Target,duration=0,magnitudeMin=0,magnitudeMax=0}},
    }
end
local function registerCuratedRestorationSpell(spell)
    local cfg=balance.restorationHealing
    local sun=balance.restorationSun.spells[spell.id]
    if sun then
        local marker=spell.id..'_selector'
        -- The public Restoration record is only a school/cost selector.
        -- The owned projectile delivers Sun damage; no native healing or
        -- elemental effect is applied alongside it.
        content.magicEffects.records[marker]={
            template=content.magicEffects.records.restorehealth,
            name=LPreferred(spell.nameKey),description=LPreferred(spell.descriptionKey),
            school='restoration',baseCost=0,harmful=false,
            hasDuration=false,hasMagnitude=false,hasAttribute=false,hasSkill=false,
            isAppliedOnce=true,onSelf=true,onTouch=false,onTarget=false,
            allowsSpellmaking=false,allowsEnchanting=false,
        }
        content.spells.records[spell.id]={
            name=LPreferred(spell.nameKey),type=content.spells.TYPE.Spell,
            cost=sun.cost,starterSpellFlag=false,isAutocalc=false,alwaysSucceedFlag=true,
            effects={{id=marker,range=content.RANGE.Self,duration=0}},
        }
        return true
    end
    if spell.id==cfg.healSelf1.spellId or spell.id==cfg.healingTouch1.spellId then
        local effectId=spell.id..'_selector'
        content.magicEffects.records[effectId]={
            template=content.magicEffects.records.restorehealth,
            name=LPreferred(spell.nameKey),description=LPreferred(spell.descriptionKey),
            school='restoration',baseCost=0,harmful=false,
            hasDuration=false,hasMagnitude=true,hasAttribute=false,hasSkill=false,
            isAppliedOnce=true,onSelf=true,onTouch=false,onTarget=false,
            allowsSpellmaking=false,allowsEnchanting=false,
        }
        content.spells.records[spell.id]={
            name=LPreferred(spell.nameKey),type=content.spells.TYPE.Spell,
            cost=0,starterSpellFlag=false,isAutocalc=false,alwaysSucceedFlag=true,
            effects={{id=effectId,range=content.RANGE.Self,duration=0,magnitudeMin=1,magnitudeMax=1}},
        }
        return true
    end
    if spell.id==cfg.healSelf2.spellId then
        local effectId=spell.id..'_selector'
        -- The release callback applies clamped Health once. This carrier is
        -- only Restoration school/cost metadata, never a native second heal.
        content.magicEffects.records[effectId]={
            template=content.magicEffects.records.restorehealth,
            name=LPreferred(spell.nameKey),description=LPreferred(spell.descriptionKey),
            school='restoration',baseCost=0,harmful=false,
            hasDuration=false,hasMagnitude=false,hasAttribute=false,hasSkill=false,
            isAppliedOnce=true,onSelf=true,onTouch=false,onTarget=false,
            allowsSpellmaking=false,allowsEnchanting=false,
        }
        content.spells.records[spell.id]={
            name=LPreferred(spell.nameKey),type=content.spells.TYPE.Spell,
            cost=cfg.healSelf2.baseCost,starterSpellFlag=false,isAutocalc=false,
            alwaysSucceedFlag=true,
            effects={{id=effectId,range=content.RANGE.Self,duration=0}},
        }
        return true
    end
    local poison=balance.restorationPoisonProtection.protection1
    if spell.id==poison.spellId then
        for _,variant in ipairs({
            {id=spell.id,multiplier=1},
            {id=poison.empoweredRecordId,
                multiplier=balance.restorationEmpowerment.magnitudeMultiplier},
        }) do
            local bonus=poison.bonusPercent*variant.multiplier
            content.spells.records[variant.id]={
                name=LPreferred(spell.nameKey),type=content.spells.TYPE.Spell,
                cost=poison.baseCost,starterSpellFlag=false,isAutocalc=false,alwaysSucceedFlag=true,
                effects={{id='resistpoison',range=content.RANGE.Self,
                    duration=poison.durationSeconds,magnitudeMin=bonus,magnitudeMax=bonus}},
            }
        end
        return true
    end
    for _,aura in pairs(cfg) do
        if type(aura)=='table' and aura.family=='restorationHealingAura'
            and (spell.id==aura.spellId or spell.id==aura.touchSpellId) then
        local touch=spell.id==aura.touchSpellId
        local effectId=touch and aura.markerEffectId..'_touch' or aura.markerEffectId
        -- Timed, inert Restoration source: Requiem owns healing; OpenMW owns
        -- source lifetime, Dispel and save/load. Native Restore Health is never
        -- applied alongside it.
        content.magicEffects.records[effectId]={
            template=content.magicEffects.records.restorehealth,
            name=LPreferred(spell.nameKey),description=LPreferred(spell.descriptionKey),
            school='restoration',baseCost=0,harmful=false,
            hasDuration=true,hasMagnitude=false,hasAttribute=false,hasSkill=false,
            isAppliedOnce=true,onSelf=true,onTouch=true,onTarget=false,
            allowsSpellmaking=false,allowsEnchanting=false,
        }
        content.spells.records[spell.id]={
            name=LPreferred(spell.nameKey),type=content.spells.TYPE.Spell,
            cost=touch and aura.touchBaseCost or aura.baseCost,
            starterSpellFlag=false,isAutocalc=false,
            alwaysSucceedFlag=true,
            effects={{id=effectId,range=touch and content.RANGE.Touch or content.RANGE.Self,
                duration=aura.durationSeconds}},
        }
        return true
        end
    end
    local function registerNativeCure(def)
        if type(def)~='table' then return false end
        local touch=spell.id==def.touchId
        if not touch and spell.id~=def.selfId then return false end
        -- Native Cure Common, Blight and Poison have distinct engine semantics.
        -- No Requiem purge, Health restoration or resistance source is added.
        content.spells.records[spell.id]={
            name=LPreferred(spell.nameKey),type=content.spells.TYPE.Spell,
            cost=touch and def.touchCost or def.selfCost,
            starterSpellFlag=false,isAutocalc=false,alwaysSucceedFlag=true,
            effects={{id=def.effectId,
                range=touch and content.RANGE.Touch or content.RANGE.Self,
                duration=0,magnitudeMin=0,magnitudeMax=0}},
        }
        return true
    end
    for _,def in pairs(balance.restorationDiseaseCure) do
        if registerNativeCure(def) then return true end
    end
    if registerNativeCure(balance.restorationPoisonCure) then return true end
    return false,'unknown-restoration-spell'
end

local function registerCuratedIllusionSpell(spell)
    local control=balance.illusion.controls[spell.id]
    if control and spell.tags.illusionControl then
        local humanoid=content.magicEffects.records[control.templateEffectId or control.humanoidEffectId]
        local creature=control.creatureEffectId
            and content.magicEffects.records[control.templateEffectId or control.creatureEffectId]
        if not humanoid or (not control.npcOnly and not creature) then
            return false,'native-control-template-missing'
        end
        if control.kind=='blind' then
            local penalty=balance.illusion.blindPenalty
            if not penalty or not penalty.effectId then return false,'blind-penalty-definition-missing' end
            if not registerBlindPenaltyEffect() then return false,'native-control-template-missing' end
        end
        local projectile=control.delivery=='projectile'
        if projectile then registerProjectileCarrier(spell) end
        content.magicEffects.records[control.markerEffectId]={
            template=humanoid,name=LPreferred(spell.nameKey),description=LPreferred(spell.descriptionKey),
            school='illusion',baseCost=0,harmful=false,
            hasDuration=true,hasMagnitude=control.markerHasMagnitude~=false and control.kind~='courage',hasAttribute=false,hasSkill=false,
            isAppliedOnce=false,casterLinked=false,nonRecastable=false,unreflectable=true,
            onSelf=not projectile,onTouch=not projectile,onTarget=projectile,
            allowsSpellmaking=false,allowsEnchanting=false,
        }
        -- The public custom effect is inert. The victim applies precisely one
        -- private control source after the owned eligibility/defense outcome.
        -- Knockout, scripted damage and disposition use a harmless lifetime marker.
        content.spells.records[spell.id]={name=LPreferred(spell.nameKey),type=content.spells.TYPE.Spell,
            cost=control.baseCost,starterSpellFlag=false,isAutocalc=false,alwaysSucceedFlag=true,
            effects={{id=control.markerEffectId,
                range=projectile and content.RANGE.Target or content.RANGE.Touch,area=0,
                duration=control.durationSeconds,magnitudeMin=1,magnitudeMax=1}}}
        local payloads={[control.humanoidPayloadId]=control.humanoidEffectId}
        if control.creaturePayloadId and control.creatureEffectId then
            payloads[control.creaturePayloadId]=control.creatureEffectId
        end
        -- Native Rally expires immediately on the player. Courage uses a dispellable marker.
        if control.playerPayloadId then payloads[control.playerPayloadId]=control.markerEffectId end
        for payload,effect in pairs(payloads) do
            content.spells.records[payload]={name=LPreferred(spell.nameKey),type=content.spells.TYPE.Spell,
                cost=0,starterSpellFlag=false,isAutocalc=false,alwaysSucceedFlag=true,
                effects={{id=(control.nativeKnockout or control.inertPayload) and control.markerEffectId or effect,range=content.RANGE.Self,area=0,
                    duration=control.maxDurationSeconds or control.durationSeconds,
                    magnitudeMin=control.nativeMagnitude,magnitudeMax=control.nativeMagnitude}}}
        end
        return true
    end
    local def=balance.illusion.spells[spell.id]
    if not def or not spell.tags.maintainedSelfBuff then return false,'unknown-illusion-spell' end
    local selectorId=spell.id..'_selector'
    -- Custom IDs are inert native markers. The maintained actor provider owns
    -- only its integer delta (vision, movement noise or weapon avoidance).
    content.magicEffects.records[selectorId]={
        template=content.magicEffects.records[def.effectId],
        name=LPreferred(spell.nameKey),description=LPreferred(spell.descriptionKey),
        school='illusion',baseCost=0,harmful=false,
        hasDuration=true,hasMagnitude=true,hasAttribute=false,hasSkill=false,
        isAppliedOnce=false,casterLinked=false,nonRecastable=false,
        onSelf=true,onTouch=false,onTarget=false,
        allowsSpellmaking=false,allowsEnchanting=false,
    }
    content.spells.records[spell.id]={
        name=LPreferred(spell.nameKey),type=content.spells.TYPE.Spell,
        cost=def.activationCost,starterSpellFlag=false,isAutocalc=false,alwaysSucceedFlag=true,
        effects={{id=selectorId,range=content.RANGE.Self,area=0,
            duration=balance.illusion.markerDurationSeconds,magnitudeMin=1,magnitudeMax=1}},
    }
    return true
end

local function registerCuratedAlterationSpell(spell)
    if spell and spell.tags and spell.tags.surfaceLight then
        local cfg=balance.magic.alteration.spells[spell.id]
        local selector=spell.id..'_selector'
        content.magicEffects.records[selector]={
            template=content.magicEffects.records.light, name=LPreferred(spell.nameKey),
            description=LPreferred(spell.descriptionKey),school='alteration',baseCost=0,harmful=false,
            hasDuration=false,hasMagnitude=false,isAppliedOnce=true,unreflectable=true,
            onSelf=false,onTouch=false,onTarget=true,allowsSpellmaking=false,allowsEnchanting=false,
        }
        content.spells.records[spell.id]={name=LPreferred(spell.nameKey),type=content.spells.TYPE.Spell,
            cost=cfg.cost,starterSpellFlag=false,isAutocalc=false,alwaysSucceedFlag=true,
            effects={{id=selector,range=content.RANGE.Target,duration=0}}}
        return true
    end
    registerProjectileCarrier(spell)
    if spell and spell.tags and spell.tags.nativeLight then
        local cfg=balance.magic.alteration.spells[spell.id]
        local profile=balance.magicCasting.spells[spell.id]
        local selectorId=spell.id..'_selector'
        -- The four timed variants share one marker. Only the hovering world
        -- light illuminates the scene. Native Light remains available to items.
        content.magicEffects.records[selectorId]={
            template=content.magicEffects.records.light,
            name=LPreferred(spell.nameKey),description=LPreferred(spell.descriptionKey),
            school='alteration',baseCost=0,harmful=false,
            hasDuration=false,hasMagnitude=false,hasAttribute=false,hasSkill=false,
            isAppliedOnce=true,onSelf=true,onTouch=false,onTarget=false,
            allowsSpellmaking=false,allowsEnchanting=false,
        }
        content.spells.records[spell.id]={
            name=LPreferred(spell.nameKey),type=content.spells.TYPE.Spell,
            cost=cfg.cost,starterSpellFlag=false,isAutocalc=false,alwaysSucceedFlag=true,
            effects={{id=selectorId,range=content.RANGE.Self,duration=0}},
        }
        local baseDuration=math.max(1,math.floor((tonumber(cfg.duration) or 1)+0.5))
        local magnitude=math.max(1,math.floor((tonumber(cfg.magnitude) or 1)+0.5))
        content.magicEffects.records[cfg.orb.effectId]={
            template=content.magicEffects.records.light, name=LPreferred(spell.nameKey),
            description=LPreferred(spell.descriptionKey),school='alteration',
            hasDuration=true,hasMagnitude=true,isAppliedOnce=false,continuousVfx=false,
            allowsSpellmaking=false,allowsEnchanting=false,
        }
        content.lights.records[cfg.orb.recordId]={
            name=LPreferred(spell.nameKey),model='meshes/requiem/light_wisp.nif',
            radius=magnitude*cfg.orb.radiusPerPoint,color=cfg.orb.color,
            duration=-1,isDynamic=true,
        }
        for key,recordId in pairs(profile.directSpellVariants) do
            local empowered=key=='empowered' or key=='empoweredStability'
            local stable=key=='normalStability' or key=='empoweredStability'
            local duration=empowered and math.floor(baseDuration*(tonumber(cfg.empoweredDurationMultiplier) or 1)+0.5) or baseDuration
            if stable then
                duration=require('scripts.Requiem.alteration_perks').duration(spell.id,duration,function()return true end)
            end
            content.spells.records[recordId]={
                name=LPreferred(spell.nameKey),type=content.spells.TYPE.Spell,
                cost=0,starterSpellFlag=false,isAutocalc=false,alwaysSucceedFlag=true,
                effects={{id=cfg.orb.effectId,range=content.RANGE.Self,duration=duration,
                    magnitudeMin=magnitude,magnitudeMax=magnitude}},
            }
        end
        return true
    end
    if spell and spell.tags and spell.tags.pureBuff then
        local cfg=require('scripts.Requiem.timed_self_buff').config(spell.id)
        -- School belongs to native effects, not to the catalog alone. Preserve
        -- generic Restoration sources; this spell owns school-specific aliases.
        for _,key in ipairs(cfg.effectKeys)do
            local baseId=balance.pureBonuses.effects[key].id
            local effectId=require('scripts.Requiem.timed_self_buff').effectId(spell.id,key)
            content.magicEffects.records[effectId]={
                template=content.magicEffects.records[baseId], school=spell.school,
                allowsSpellmaking=false, allowsEnchanting=false,
            }
        end
        content.spells.records[spell.id]={
            name=LPreferred(spell.nameKey),type=content.spells.TYPE.Spell,cost=cfg.cost,
            starterSpellFlag=false,isAutocalc=false,alwaysSucceedFlag=true,
            effects=require('scripts.Requiem.timed_self_buff').effects(spell.id,content.RANGE.Self),
        }
        return true
    end
    if spell and spell.tags and spell.tags.mobility then
        local kind = spell.tags.mobility
        local cfg = balance.mobilityMagic[kind]
        local effectId = spell.id .. '_mobility'
        content.magicEffects.records[effectId] = {
            template=content.magicEffects.records[kind],
            name=LPreferred(spell.nameKey), description=LPreferred(spell.descriptionKey),
            school='alteration', baseCost=0, harmful=kind=='burden',
            hasDuration=true, hasMagnitude=true, hasAttribute=false, hasSkill=false,
            isAppliedOnce=true, casterLinked=false, nonRecastable=false,
            onSelf=kind=='feather', onTouch=false, onTarget=kind=='burden',
            allowsSpellmaking=false, allowsEnchanting=false,
        }
        -- Build all payloads in Lua before registration. LOAD record getters
        -- expose read-only userdata, not mutable Lua effect tables.
        local range = kind=='feather' and content.RANGE.Self or content.RANGE.Target
        local effects = {
            {id=effectId, range=range, duration=cfg.duration, magnitudeMin=cfg.normal, magnitudeMax=cfg.normal},
            {id=effectId, range=range, duration=cfg.duration, magnitudeMin=cfg.empowered, magnitudeMax=cfg.empowered},
        }
        for i=1,2 do
            local copy={}
            for k,v in pairs(effects[i]) do copy[k]=v end
            copy.duration=require('scripts.Requiem.alteration_perks').duration(spell.id, copy.duration, function()return true end)
            effects[i+2]=copy
        end
        -- One public source, four alternatives; executor selects exactly one.
        content.spells.records[spell.id] = {
            name=LPreferred(spell.nameKey), type=content.spells.TYPE.Spell,
            cost=alterationSpellBalance(spell).cost, starterSpellFlag=false,
            isAutocalc=false, alwaysSucceedFlag=true, effects=effects,
        }
        return true
    end
    if spell and spell.tags and (spell.tags.concentration or spell.tags.jumpCharge) then
        local profile = balance.magicCasting.spells[spell.id]
        local effectId = spell.id .. '_selector'
        content.magicEffects.records[effectId] = {
            template = content.magicEffects.records[profile.channel and profile.channel.effectId or profile.vfxEffectId],
            name = LPreferred(spell.nameKey), description = LPreferred(spell.descriptionKey),
            school = spell.school, baseCost = 0, harmful = false,
            hasDuration = false, hasMagnitude = false, hasAttribute = false, hasSkill = false,
            isAppliedOnce = true, onSelf = true, onTouch = false, onTarget = false,
            allowsSpellmaking = false, allowsEnchanting = false,
        }
        content.spells.records[spell.id] = {
            name = LPreferred(spell.nameKey), type = content.spells.TYPE.Spell,
            cost = spell.tags.jumpCharge and alterationSpellBalance(spell).cost or 0, starterSpellFlag = false, isAutocalc = false, alwaysSucceedFlag = true,
            effects = {{ id = effectId, range = content.RANGE.Self, duration = 0 }},
        }
        return true
    end
    if spell and spell.tags and spell.tags.knock then
        -- Custom inert marker: never execute native Open or expose its magnitude.
        local effectId = spell.id .. '_effect'
        content.magicEffects.records[effectId] = {
            template = content.magicEffects.records.open,
            name = LPreferred(spell.nameKey), description = LPreferred(spell.descriptionKey),
            school = 'alteration', baseCost = 0, harmful = false,
            hasAttribute = false, hasSkill = false, hasDuration = false,
            hasMagnitude = false, isAppliedOnce = true, casterLinked = false,
            onSelf = false, onTouch = false, onTarget = true,
            allowsSpellmaking = false, allowsEnchanting = false,
        }
        content.spells.records[spell.id] = {
            name = LPreferred(spell.nameKey), type = content.spells.TYPE.Spell,
            cost = alterationSpellBalance(spell).cost,
            starterSpellFlag = false, isAutocalc = false, alwaysSucceedFlag = true,
            effects = {{ id = effectId, range = content.RANGE.Target, duration = 0 }},
        }
        return true
    end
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
    -- Both AR and the master's independent DR share the same lifetime.
    for skill = 0, 100 do
        local scaledEffects = {}
        for i, effect in ipairs(effects) do
            local copy = {}
            for key, value in pairs(effect) do copy[key] = value end
            copy.duration = mageArmorDuration.duration(b.duration, spell.rank, skill)
            scaledEffects[i] = copy
        end
        content.spells.records[mageArmorDuration.markerId(spell.id, skill)] = {
            name = LPreferred(spell.nameKey), type = content.spells.TYPE.Spell,
            cost = 0, starterSpellFlag = false, isAutocalc = false,
            alwaysSucceedFlag = true, effects = scaledEffects,
        }
        local function stabilityVariant(empowered, source)
            local result = {}
            for i, effect in ipairs(source) do
                local copy = {}
                for k,v in pairs(effect) do copy[k]=v end
                copy.duration = require('scripts.Requiem.alteration_perks').duration(spell.id, effect.duration, function()return true end)
                result[i]=copy
            end
            content.spells.records[mageArmorDuration.markerId(spell.id, skill, empowered, true)] = {
                name=LPreferred(spell.nameKey), type=content.spells.TYPE.Spell,
                cost=0, starterSpellFlag=false, isAutocalc=false, alwaysSucceedFlag=true, effects=result,
            }
        end
        stabilityVariant(false, scaledEffects)
        local empoweredEffects = {}
        for i, effect in ipairs(scaledEffects) do
            local copy = {}
            for key, value in pairs(effect) do copy[key] = value end
            copy.duration = mageArmorDuration.empoweredDuration(spell.id, effect.duration)
            empoweredEffects[i] = copy
        end
        content.spells.records[mageArmorDuration.markerId(spell.id, skill, true)] = {
            name = LPreferred(spell.nameKey), type = content.spells.TYPE.Spell,
            cost = 0, starterSpellFlag = false, isAutocalc = false,
            alwaysSucceedFlag = true, effects = empoweredEffects,
        }
        stabilityVariant(true, empoweredEffects)
    end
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
    local spellId = tostring(testCfg.invisibilityTestSpellId or '')
    local starter = balance.magic.alteration.testBootstrap
    local requestedByStarter = false
    if starter.enabled and starter.grantAllImplementedSpells then
        for _, id in ipairs(starter.additionalSpellIds or {}) do
            if id == spellId then requestedByStarter = true end
        end
    end
    if not requestedByStarter and (testCfg.enabled ~= true or testCfg.grantInvisibilityTestSpell ~= true) then return false end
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

    -- Curated maintained Muffle is registered through the Illusion catalog.
    -- Keep the existing boots' constant effect independent of that spell.
    local spellRegistered = false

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
    local count=1 -- Auriel's inert effect below, plus each reviewed melee power.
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
    local function emptyContactSelector(id,cost,charge,castType)
        content.enchantments.records[id]={
            type=castType or content.enchantments.TYPE.CastOnUse,isAutocalc=false,
            charge=charge,cost=cost,effects={},
        }
    end
    local function meleePayload(id,cost,charge,effects,preserveActivationSelector)
        -- The equipped source has no native AI-rated effects or native payment.
        -- A record-only carrier applies the isolated real payload at contact.
        if not preserveActivationSelector then
            emptyContactSelector(id,cost,charge)
        end
        content.enchantments.records[id..'_payload']={
            type=content.enchantments.TYPE.CastOnUse,isAutocalc=false,
            charge=charge,cost=cost,effects=effects,
        }
    end
    local elemental=balance.enchantingMvp.elementalMelee
    if elemental then
        -- Learning/presentation/contact use the isolated real payload; the
        -- equipped empty selector cannot become an NPC spell-use candidate.
        local allowed={firedamage=true,frostdamage=true,shockdamage=true}
        for _,profile in ipairs(elemental.profiles) do
            assert(allowed[profile.element],'Unsupported elemental contact: '..tostring(profile.element))
            meleePayload(profile.enchantmentId,profile.cost,profile.charge,
                {{id=profile.element,range=content.RANGE.Touch,area=0,
                    duration=elemental.durationSeconds,
                    magnitudeMin=profile.damage,magnitudeMax=profile.damage}})
        end
    end
    -- Ammunition and thrown weapons keep native impact delivery. Their
    -- single-use projectile class bypasses native Strike charge consumption;
    -- isolated real rows need neither melee selectors nor payload carriers.
    local projectileEnchantments=balance.enchantingMvp.projectileEnchantments
    if projectileEnchantments then
        local allowed={firedamage=true,frostdamage=true,shockdamage=true}
        for _,profile in ipairs(projectileEnchantments.profiles)do
            local effect=assert(profile.effects[1],'Missing projectile enchantment effect')
            assert(#profile.effects==1 and allowed[effect.id] and effect.id==profile.element,
                'Unsupported projectile enchantment: '..tostring(profile.recordId))
            assert(effect.magnitude==profile.magnitude and effect.duration==projectileEnchantments.durationSeconds,
                'Projectile enchantment differs from its central profile')
            content.enchantments.records[profile.enchantmentId]={
                type=content.enchantments.TYPE.CastOnStrike,isAutocalc=false,
                charge=profile.charge,cost=profile.cost,
                effects={{id=effect.id,range=content.RANGE.Touch,area=0,
                    duration=effect.duration,magnitudeMin=effect.magnitude,magnitudeMax=effect.magnitude}},
            }
        end
    end
    local standard=balance.enchantingMvp.standardMelee
    if standard then
        -- The shared owned contact route handles reviewed resource/mixed
        -- sources. Original shared ENCH and real payload rows stay untouched.
        local allowed={firedamage=true,frostdamage=true,shockdamage=true,
            damagemagicka=true,damagefatigue=true,absorbmagicka=true,absorbfatigue=true,soultrap=true,
            requiem_turn_undead_weapon=true,requiem_banish_daedra_weapon=true}
        for _,profile in ipairs(standard.profiles)do
            local effects={}
            for _,effect in ipairs(profile.effects)do
                assert(allowed[effect.id],'Unsupported standard contact: '..tostring(effect.id))
                effects[#effects+1]={id=effect.id,range=content.RANGE.Touch,area=0,
                    duration=effect.duration or standard.durationSeconds,
                    magnitudeMin=effect.magnitude,magnitudeMax=effect.magnitude}
            end
            meleePayload(profile.enchantmentId,profile.cost,profile.charge,effects)
        end
    end
    -- Other original on-hit weapons retain their exact authored payloads.
    -- Private links isolate shared ENCH used by clothing, ranged or quest items;
    -- source authentication belongs to the existing native weapon-link builder.
    local original=assert(balance.enchantingMvp.remainingMeleeOnStrike)
    local nativeValues=require('scripts.Requiem.native_enchantment_values')
    for _,profile in ipairs(original.profiles)do
        local effects={}
        for _,effect in ipairs(profile.effects)do
            assert(effect.id~='reflect','Native Reflect is forbidden for owned melee contact')
            local copy={};for key,value in pairs(effect)do copy[key]=value end
            effects[#effects+1]=copy
        end
        local cost,charge=nativeValues.values(profile,content.magicEffects.records,content.RANGE.Target,
            function(id)return assert(content.gameSettings.records[id],'Missing autocalc GMST: '..id)end)
        -- ENDT stores integers; the runtime quote keeps the source float.
        meleePayload(profile.enchantmentId,math.floor(cost),charge,effects)
    end
    local constant=balance.enchantingMvp.constantMelee
    if constant then
        -- Reuse native equipped lifetime and the existing pure Attack Speed
        -- stat. The custom carrier never grants native Fortify Attack/Skill.
        local attackSpeedId=balance.pureBonuses.effects.attackSpeed.id
        assert(content.magicEffects.records[attackSpeedId],'Attack Speed must register before its ENCH')
        for _,profile in ipairs(constant.profiles)do
            assert(profile.trigger=='constant' and profile.charge==0 and profile.cost==0)
            assert(#profile.effects==1 and profile.effects[1].id==attackSpeedId)
            local effect=profile.effects[1]
            content.enchantments.records[profile.enchantmentId]={
                type=content.enchantments.TYPE.ConstantEffect,isAutocalc=false,
                charge=profile.charge,cost=profile.cost,
                effects={{id=effect.id,range=content.RANGE.Self,area=0,duration=effect.duration,
                    magnitudeMin=effect.magnitude,magnitudeMax=effect.magnitude}},
            }
        end
    end
    -- Custom contact powers keep empty selectors; their fixed packets come
    -- from the shared Lua profile. Reviewed real native-effect payloads keep
    -- their separate effect rows. Both use CastOnUse so the shared melee
    -- owner alone pays and delivers contact, with manual activation rejected.
    for _,profile in pairs(balance.enchantingMvp.weaponOnStrike) do
        if profile.nativeStrike then
            -- Soultrap precedes physical damage through the common contact
            -- transaction, without advertising a native NPC-use payload.
            meleePayload(profile.enchantmentId,profile.cost,profile.charge,{
                {id='soultrap',range=content.RANGE.Touch,area=0,duration=profile.soulTrapDurationSeconds,
                    magnitudeMin=1,magnitudeMax=1},
                {id='absorbmagicka',range=content.RANGE.Touch,area=0,duration=profile.absorbDurationSeconds,
                    magnitudeMin=profile.absorbMagicka,magnitudeMax=profile.absorbMagicka},
                {id='absorbfatigue',range=content.RANGE.Touch,area=0,duration=profile.absorbDurationSeconds,
                    magnitudeMin=profile.absorbFatigue,magnitudeMax=profile.absorbFatigue},
            })
        elseif not profile.hybridActivation then
        content.magicEffects.records[profile.effectId]={
            template=assert(content.magicEffects.records[profile.markerTemplate or profile.effect]),
            name=LPreferred(profile.nameKey),
            description=LPreferred(profile.descriptionKey,{damage=profile.damage,chance=profile.procChancePercent}),
            school='destruction',baseCost=0,harmful=false,
            hasAttribute=false,hasSkill=false,hasDuration=false,hasMagnitude=false,
            isAppliedOnce=true,casterLinked=false,nonRecastable=false,
            onSelf=true,onTouch=false,onTarget=false,allowsSpellmaking=false,allowsEnchanting=false,
        }
        emptyContactSelector(profile.enchantmentId,profile.cost,profile.charge)
        count=count+1
        end
    end
    -- Reviewed unique weapons replace only their explicit private links. The
    -- old source manifest above remains immutable for native authentication.
    -- Contact powers use the same paid generic delivery; equipped bonuses use
    -- native lifetime and the existing Requiem pure-stat consumers.
    local reviewed=balance.enchantingMvp.reviewedUniqueMelee
    for _,profile in ipairs(reviewed and reviewed.profiles or {})do
        local effects={}
        local constant=profile.trigger=='constant'
        local physical=profile.trigger=='physical'
        assert(constant or physical or profile.trigger=='on_strike','Unsupported reviewed unique trigger')
        for _,effect in ipairs(profile.effects)do
            assert(effect.id~='reflect','Native Reflect is forbidden for reviewed unique weapons')
            effects[#effects+1]={id=effect.id,range=constant and content.RANGE.Self or content.RANGE.Touch,
                area=0,duration=effect.duration or reviewed.durationSeconds,
                magnitudeMin=effect.magnitude,magnitudeMax=effect.magnitude}
        end
        if constant or physical then
            assert(profile.charge==0 and profile.cost==0)
            if physical then assert(#effects==0,'Intrinsic physical artifact cannot carry a magic payload')end
            content.enchantments.records[profile.enchantmentId]={
                type=content.enchantments.TYPE.ConstantEffect,isAutocalc=false,
                charge=profile.charge,cost=profile.cost,effects=effects,
            }
        else
            -- Hybrid held selectors belong exclusively to staff_test_content.
            -- Its marker/cost is the channel activation quote; this separate
            -- private payload retains the contact quote from the same pool.
            meleePayload(profile.enchantmentId,profile.cost,profile.charge,effects,profile.hybridActivation)
        end
    end
    local bone=balance.enchantingMvp.bowOnStrike.bonebiter
    content.enchantments.records[bone.enchantmentId]={
        type=content.enchantments.TYPE.CastOnStrike,isAutocalc=false,charge=bone.charge,cost=bone.cost,
        effects={
            {id=balance.pureBonuses.effects.movementSlow.id,range=content.RANGE.Touch,
                area=0,duration=bone.duration,magnitudeMin=bone.movementSlowPercent,magnitudeMax=bone.movementSlowPercent},
            {id=balance.pureBonuses.effects.attackSlow.id,range=content.RANGE.Touch,
                area=0,duration=bone.duration,magnitudeMin=bone.attackSlowPercent,magnitudeMax=bone.attackSlowPercent},
        },
    }
    local sanguine=balance.combat.rangedHandling.sanguineBow
    content.enchantments.records[sanguine.enchantmentId]={
        type=content.enchantments.TYPE.ConstantEffect,isAutocalc=false,charge=0,cost=0,
        effects={{id=balance.pureBonuses.effects.bowDrawSpeed.id,range=content.RANGE.Self,
            area=0,duration=0,magnitudeMin=sanguine.drawSpeedPercent,magnitudeMax=sanguine.drawSpeedPercent}},
    }
    local bow=balance.enchantingMvp.bowOnStrike.auriel
    -- The artifact WEAP link lives in our addon. LOAD owns this inert ENCH;
    -- actual Sun damage is delivered by the shared paid bow/owned-magic route.
    content.magicEffects.records[bow.effectId]={
        template=assert(content.magicEffects.records.restorehealth),
        icon=require('scripts.Requiem.magic_icon_catalog').effects[bow.effectId],
        name=LPreferred('AurielBowEffectName'),
        description=LPreferred('AurielBowEffectDescription',{damage=bow.damage,radius=bow.radiusFeet}),
        school='restoration',baseCost=0,harmful=false,
        hasAttribute=false,hasSkill=false,hasDuration=false,hasMagnitude=false,
        isAppliedOnce=true,casterLinked=false,nonRecastable=false,
        onSelf=false,onTouch=true,onTarget=false,allowsSpellmaking=false,allowsEnchanting=false,
    }
    emptyContactSelector(bow.enchantmentId,bow.cost,bow.charge,content.enchantments.TYPE.CastOnStrike)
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
                description = LPreferred(def.descKey,{
                    power=def.magnitude,damage=tonumber(cfg.banishFallbackMagicDamage) or def.magnitude,
                }),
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

-- Selected clothing and armor use inert native selectors; the shared casting/provider
-- owners apply gameplay only after GLOBAL authorizes native charge.
local function registerChannelItems()
    local profiles = require('scripts.Requiem.channel_item_profiles')
    local activeItems=require('scripts.Requiem.active_item_enchanting')
    local snapshots, registered = {}, {}
    -- Native CLOT/ARMO links exist even when runtime channels are disabled. Keep
    -- their selectors defined and inert; only active authority/UI is gated.
    for _, profile in ipairs(balance.channelItems.profiles) do
        local original = content.enchantments.records[profile.sourceEnchantmentId]
        local effect = content.magicEffects.records[profile.nativeEffectId]
        assert(original and effect, '[Requiem:ChannelItem] missing native source '..profile.recordId)
        assert(content.enchantments.TYPE.CastOnUse ~= nil,
            '[Requiem:ChannelItem] missing native CastOnUse type')
        -- Museum variants share an authenticated profile and private selector.
        -- Preflight each source, then register that marker/ENCH once per LOAD.
        if not registered[profile.enchantmentId] then
            snapshots[#snapshots + 1] = {profile=profile, effect=effect}
            registered[profile.enchantmentId] = true
        end
    end
    local craftedMarkers={}
    for key in pairs(activeItems.entries)do
        local definition=activeItems.markerDefinition(key)
        local effect=content.magicEffects.records[definition.nativeEffectId]
        assert(effect,'[Requiem:ChannelItem] missing crafted native template '..key)
        craftedMarkers[#craftedMarkers+1]={definition=definition,effect=effect}
    end
    for _, snapshot in ipairs(snapshots) do
        local profile = snapshot.profile
        local targetMarker = profile.markerRange == 'target'
        local description = LPreferred(profile.descriptionKey,profiles.descriptionParams(profile))..'\n'
            ..LPreferred(profiles.chargeDescriptionKey(profile), profiles.descriptionParams(profile))
        content.magicEffects.records[profile.markerEffectId] = {
            template=snapshot.effect, name=LPreferred(profile.effectNameKey), description=description,
            school=profile.school or 'alteration', baseCost=0, harmful=false,
            hasDuration=false, hasMagnitude=false, hasAttribute=false, hasSkill=false,
            isAppliedOnce=true, nonRecastable=false, casterLinked=false,
            onSelf=not targetMarker, onTouch=false, onTarget=targetMarker,
            allowsSpellmaking=false, allowsEnchanting=false,
        }
        content.enchantments.records[profile.enchantmentId] = {
            type=content.enchantments.TYPE.CastOnUse,
            cost=profile.chargeCost, charge=profile.maxCharge, isAutocalc=false,
            effects={{id=profile.markerEffectId, range=targetMarker and content.RANGE.Target or content.RANGE.Self,
                area=0, duration=0, magnitudeMin=0, magnitudeMax=0}},
        }
        if profile.spellId==balance.channelItems.ashamanu.spellId then
            -- Runtime source/receipt owns the beneficial payload. This private
            -- selector spell supplies cast metadata only, never native healing.
            content.spells.records[profile.spellId]={name=LPreferred(profile.effectNameKey),
                type=content.spells.TYPE.Spell,cost=0,starterSpellFlag=false,
                isAutocalc=false,alwaysSucceedFlag=true,
                effects={{id=profile.markerEffectId,range=content.RANGE.Self,
                    area=0,duration=0,magnitudeMin=0,magnitudeMax=0}},
            }
        end
    end
    for _,snapshot in ipairs(craftedMarkers)do
        local def=snapshot.definition
        content.magicEffects.records[def.id]={template=snapshot.effect,
            name=LPreferred(def.effectNameKey),description=LPreferred(def.descriptionKey,
                {health=def.health,baseDuration=(balance.channelItems.boundArmor or {}).baseDuration}),
            school=def.school,baseCost=0,harmful=false,hasDuration=false,hasMagnitude=false,
            hasAttribute=false,hasSkill=false,isAppliedOnce=true,nonRecastable=false,casterLinked=false,
            onSelf=not def.target,onTouch=false,onTarget=def.target,allowsSpellmaking=false,allowsEnchanting=false}
    end
end

-- Item variants only select the traits of the existing Bound Armor owner.
-- They retain its marker lifetime, perk scaling, equipment and save cleanup.
local function registerBoundArmorItemMarkers()
    local cfg=balance.channelItems.boundArmor
    local meta=assert(spellCatalog.get(cfg.spellId))
    assert(content.magicEffects.records[meta.markerEffectId],'Missing Bound Armor lifetime marker')
    assert(cfg.baseDuration==balance.magic.conjuration.spells[cfg.spellId].duration,
        'Item and ordinary Bound Armor base durations differ')
    for _,bonus in pairs(cfg.bonuses)do
        local function register(id,duration)
            content.spells.records[id]={name=LPreferred(meta.nameKey),
                type=content.spells.TYPE.Spell,cost=0,starterSpellFlag=false,
                isAutocalc=false,alwaysSucceedFlag=true,
                effects={{id=meta.markerEffectId,range=content.RANGE.Self,area=0,
                    duration=duration,magnitudeMin=1,magnitudeMax=1}}}
        end
        register(bonus.markerSpellId,cfg.baseDuration)
        for skill=0,100 do
            register(conjurationDuration.boundArmorMarkerId(bonus.markerSpellId,skill),
                conjurationDuration.boundArmorDuration(cfg.baseDuration,skill))
        end
    end
end

local function disableNativeShieldVisuals()
    local shield = content.magicEffects.records.shield
    if not shield then return false end
    -- Empty hitStatic means VFX_DefaultHit in OpenMW. A real, model-less
    -- STATIC suppresses that fallback as well as the native oval/particles.
    local silent = 'requiem_shield_no_visual'
    content.statics.records[silent] = {model=''}
    content.magicEffects.records.shield = {
        template=shield, continuousVfx=false, particle='',
        castStatic=silent, hitStatic=silent, areaStatic=silent,
    }
    return true
end

local function onContentFilesLoaded()
    -- The stock Stunted Magicka record shares Damage Magicka's icon path.
    local stunted=content.magicEffects.records.stuntedmagicka
    if stunted then
        content.magicEffects.records.stuntedmagicka={
            template=stunted,icon=require('scripts.Requiem.magic_icon_catalog').effects.stuntedmagicka,
        }
    end
    local poisonTest = (balance.restorationPoisonCure or {}).testFixture or {}
    if poisonTest.enabled == true then
        content.spells.records[poisonTest.spellId] = {
            name=LPreferred('RestorationPoisonTestSpellName'),
            type=content.spells.TYPE.Spell,cost=0,starterSpellFlag=false,
            isAutocalc=false,alwaysSucceedFlag=true,
            effects={{id='poison',range=content.RANGE.Self,
                duration=poisonTest.poisonDurationSeconds,
                magnitudeMin=poisonTest.poisonMagnitude,
                magnitudeMax=poisonTest.poisonMagnitude}},
        }
    end
    local smithingBookCount, smithingBooksCreated = registerSmithingRecipeBooks()
    -- v0.96z81cn: the engine-owned Repair service row is now the native entry
    -- point for Requiem's paid smithing service hub.
    content.gameSettings.records.sRepair = LPreferred('NpcSmithingTitle')
    local attributeDescriptionCount = applyAttributeDescriptions()
    local ballisticsApplied, oldProjectileMin, oldProjectileMax, newProjectileMin, newProjectileMax = applyRangedBallistics()
    local effectCount = 0
    local potionInvisibilityRegistered,potionInvisibilityReason=registerPotionInvisibilityEffect()
    if potionInvisibilityRegistered then effectCount=effectCount+1
    elseif potionInvisibilityReason then
        print('[Requiem:PotionInvisibility] CONTENT SKIPPED | '..potionInvisibilityReason)
    end
    local spellCount = 0
    local daedraControlEffects, daedraControlSpells = registerDaedraControlSpells()
    effectCount = effectCount + daedraControlEffects
    spellCount = spellCount + daedraControlSpells
    local summonMarkerEffects, summonMarkerSpells = registerConjurationSummonPerkMarkers()
    effectCount = effectCount + summonMarkerEffects
    spellCount = spellCount + summonMarkerSpells
    for key, def in pairs(pureEffects) do
        if registerPureEffect(key, def) then effectCount = effectCount + 1 end
    end
    assert(registerBlindPenaltyEffect(),'Missing shared Blind penalty definition or template')
    registerSanguineArtifacts()
    registerGlovePassives()
    registerShoePassives()
    registerBeltPassives()
    registerRobePassives()
    registerAmuletPassives()
    registerRingPassives()
    registerShieldPassives()
    registerBootPassives()
    registerGreavesPassives()
    registerGauntletPassives()
    registerHelmetPassives()
    registerCuirassPassives()
    registerChannelItems()
    -- Bonebiter's ENCH references pure slow effects. OpenMW validates those IDs
    -- on assignment, so register their records before any dependent enchantment.
    effectCount = effectCount + registerSupernaturalWeaponEffects()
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
    spellCount = spellCount + require('scripts.Requiem.birthsign_catalog').register(content, core, LPreferred)
    spellCount = spellCount + require('scripts.Requiem.actor_traits_content').register(content, LPreferred)
    spellCount = spellCount + registerAbilitySelectors()
    if registerPowerOfTheCombatant() then spellCount = spellCount + 1 end
    if registerConjurationTestMagickaSpell() then spellCount = spellCount + 1 end
    if registerStealthInvisibilityTestSpell() then spellCount = spellCount + 1 end
    local muffleSpellRegistered, tenPaceEnchantRegistered = registerMuffleSpellAndTenPaceEnchant()
    if muffleSpellRegistered then spellCount = spellCount + 1 end

    for _,spell in ipairs(spellCatalog.implemented())do
        local def=balance.destructionStreams.spells[spell.id]
        if def then
            local marker=spell.id..'_selector'
            content.magicEffects.records[marker]={template=content.magicEffects.records[def.effect],
                name=LPreferred(spell.nameKey),school=spell.school,baseCost=0,harmful=false,
                hasMagnitude=false,hasDuration=false,onSelf=true,onTarget=false,onTouch=false,
                allowsSpellmaking=false,allowsEnchanting=false}
            content.spells.records[spell.id]={name=LPreferred(spell.nameKey),type=content.spells.TYPE.Spell,
                cost=0,isAutocalc=false,alwaysSucceedFlag=true,effects={{id=marker,range=content.RANGE.Self,duration=0}}}
            -- The owned stream transport uses these IDs as hit tokens only.
            -- No native Target payload is registered, so it cannot roll a
            -- second Spell Absorption or apply duplicate Health/Burning damage.
        else
            local bolt=balance.destructionProjectiles.spells[spell.id]
                or balance.destructionAdept.spells[spell.id]
                or (spell.id=='requiem_firenova' and balance.destructionExpert.firenova)
                or (spell.id=='requiem_fire_storm' and balance.masterDestruction.fireStorm)
            if bolt then
                local marker=spell.id..'_selector'
                content.magicEffects.records[marker]={template=content.magicEffects.records[bolt.effect],
                    name=LPreferred(spell.nameKey),school='destruction',baseCost=0,harmful=false,
                    hasMagnitude=false,hasDuration=false,onSelf=true,onTarget=false,onTouch=false,
                    allowsSpellmaking=false,allowsEnchanting=false}
                content.spells.records[spell.id]={name=LPreferred(spell.nameKey),type=content.spells.TYPE.Spell,
                    cost=bolt.cost,isAutocalc=false,alwaysSucceedFlag=true,
                    effects={{id=marker,range=content.RANGE.Self,duration=0}}}
            else
                local cloak=balance.destructionCloaks.spells[spell.id]
                if cloak then
                    local marker=spell.id..'_selector'
                    local defensiveRecord=content.magicEffects.records[cloak.defensiveEffect]
                    -- OpenMW chooses a multi-effect spell's school by the
                    -- lowest skill-minus-effect-cost score. A zero-magnitude
                    -- selector loses to the native Restoration Resist effect.
                    -- Give this inert Destruction selector magnitude 1 and a
                    -- dominant *effect* cost; the spell remains non-autocalc
                    -- and Requiem's actual cast price is unchanged.
                    local schoolSelectorCost=10*(tonumber(defensiveRecord and defensiveRecord.baseCost) or 1)+1000
                    content.magicEffects.records[marker]={
                        template=content.magicEffects.records[cloak.resistance],
                        name=LPreferred(spell.nameKey),school='destruction',baseCost=schoolSelectorCost,
                        harmful=false,hasMagnitude=true,hasDuration=true,
                        onSelf=true,onTarget=false,onTouch=false,
                        allowsSpellmaking=false,allowsEnchanting=false}
                    -- Only the ordinary native Resist effect has gameplay;
                    -- the selector is inert. Vanilla Shield is read only for
                    -- presentation, never placed in activeSpells.
                    content.spells.records[spell.id]={name=LPreferred(spell.nameKey),
                        type=content.spells.TYPE.Spell,
                        cost=balance.destructionCloaks.baseCost,isAutocalc=false,
                        alwaysSucceedFlag=true,
                        effects={{id=marker,range=content.RANGE.Self,
                            duration=balance.destructionCloaks.duration,
                            magnitudeMin=1,magnitudeMax=1},
                            {id=cloak.defensiveEffect,range=content.RANGE.Self,
                            duration=balance.destructionCloaks.duration,
                            magnitudeMin=cloak.defensiveBonus,magnitudeMax=cloak.defensiveBonus}}}
                end
            end
        end
    end
    local conjRegistered, conjStatusRegistered, conjSkipped = 0, 0, {}
    local alterationRegistered, alterationSkipped = 0, {}
    local restorationRegistered, restorationSkipped = 0, {}
    for _,spell in ipairs(spellCatalog.forSchool('illusion',true)) do
        local ok,reason=registerCuratedIllusionSpell(spell)
        if ok then
            spellCount=spellCount+1
            if spell.id==balance.stealthPrototype.muffle.spellId then muffleSpellRegistered=true end
        end
        if not ok then print('[Requiem:Illusion] CONTENT SKIPPED | '..spell.id..':'..tostring(reason)) end
    end
    for _,spell in ipairs(spellCatalog.forSchool('restoration',true)) do
        local ok,reason=registerCuratedRestorationSpell(spell)
        if ok then restorationRegistered=restorationRegistered+1
        else restorationSkipped[#restorationSkipped+1]=tostring(spell.id)..':'..tostring(reason) end
    end
    for _, spell in ipairs(spellCatalog.forSchool('alteration', true)) do
        local ok, reason = registerCuratedAlterationSpell(spell)
        if ok then
            alterationRegistered = alterationRegistered + 1
        else
            alterationSkipped[#alterationSkipped + 1] = tostring(spell.id) .. ':' .. tostring(reason)
        end
    end
    for _, spell in ipairs(spellCatalog.forSchool('conjuration', true)) do
        registerProjectileCarrier(spell)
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
    registerBoundArmorItemMarkers()

    if requiemDebugEnabled() then print(string.format(
        '[Requiem:Content] v0.96z81hp5 READY | customEffects=%d | spells=%d | racialSpells=%d | restorationSpells=%d | alterationSpells=%d | conjurationSpells=%d | summonStatusSpells=%d | attributeDescriptions=%d | smithingRecipeBooks=%d(created=%d) | startupBootstrap=%s | muffleSpell=%s | tenPaceMuffle=%s',
        effectCount, spellCount, racialSpellCount, restorationRegistered, alterationRegistered, conjRegistered, conjStatusRegistered, attributeDescriptionCount,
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
    -- All owned Mage Armor effects have already copied the original template.
    -- Their particle texture and private Lua presentation remain unchanged.
    disableNativeShieldVisuals()
end

return {
    engineHandlers = {
        onContentFilesLoaded = onContentFilesLoaded,
    },
}
