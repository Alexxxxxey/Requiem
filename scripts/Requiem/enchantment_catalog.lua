-- Morrowind Requiem v0.96z81h
-- Canonical player-enchanting knowledge catalogue v2.
-- This module describes WHAT can be learned. Item-specific exceptions live in
-- enchanting_item_overrides.lua; actual enchanting/capacity formulas come later.

local balance = require('scripts.Requiem.balance_config')

local foundSources = require('scripts.Requiem.enchanting_found_sources')
local pure = ((balance.pureBonuses or {}).effects or {})
local detect = balance.detectLife or {}
local detectObjects = balance.detectObjects or {}

local M = {}

local entries = {
    fire_damage = {
        nameKey = 'EnchantingArchetypeFireDamage', policy = 'learnable',
        aliases = { 'firedamage' }, applyTo = { weapon = true },
    },
    frost_damage = {
        nameKey = 'EnchantingArchetypeFrostDamage', policy = 'learnable',
        aliases = { 'frostdamage' }, applyTo = { weapon = true },
    },
    shock_damage = {
        nameKey = 'EnchantingArchetypeShockDamage', policy = 'learnable',
        aliases = { 'shockdamage' }, applyTo = { weapon = true },
    },
    damage_magicka = {
        nameKey = 'EnchantingArchetypeDamageMagicka', policy = 'learnable',
        aliases = { 'damagemagicka' }, applyTo = { weapon = true },
    },
    damage_stamina = {
        nameKey = 'EnchantingArchetypeDamageStamina', policy = 'learnable',
        aliases = { 'damagefatigue' }, applyTo = { weapon = true },
    },
    absorb_magicka = {
        nameKey = 'EnchantingArchetypeAbsorbMagicka', policy = 'learnable',
        aliases = { 'absorbmagicka' }, applyTo = { weapon = true },
    },
    absorb_stamina = {
        nameKey = 'EnchantingArchetypeAbsorbStamina', policy = 'learnable',
        aliases = { 'absorbfatigue' }, applyTo = { weapon = true },
    },
    attack_speed = {
        nameKey = 'EnchantingArchetypeAttackSpeed', policy = 'nontransferable',
        aliases = { (pure.attackSpeed or {}).id }, applyTo = { weapon = true, armor = true, clothing = true },
        weaponTrigger = 'constant', ordinaryPassive = true,
    },
    shield = {
        nameKey = 'EnchantingArchetypeShield', policy = 'learnable',
        aliases = { 'shield' }, applyTo = { armor = true, clothing = true },
    },
    fortify_health = {
        nameKey = 'EnchantingArchetypeFortifyHealth', policy = 'learnable',
        aliases = { (pure.maxHealth or {}).id, 'fortifyhealth' },
        applyTo = { armor = true, clothing = true },
    },
    fortify_magicka = {
        nameKey = 'EnchantingArchetypeFortifyMagicka', policy = 'learnable',
        aliases = { (pure.maxMagicka or {}).id, 'fortifymagicka' },
        applyTo = { armor = true, clothing = true },
    },
    fortify_stamina = {
        nameKey = 'EnchantingArchetypeFortifyStamina', policy = 'learnable',
        aliases = { (pure.maxFatigue or {}).id, 'fortifyfatigue' },
        applyTo = { armor = true, clothing = true },
    },
    magicka_regeneration = {
        nameKey = 'EnchantingArchetypeMagickaRegeneration', policy = 'learnable',
        aliases = { (pure.magickaRegeneration or {}).id },
        applyTo = { armor = true, clothing = true },
    },
    movement_speed = {
        nameKey = 'EnchantingArchetypeMovementSpeed', policy = 'learnable',
        aliases = { (pure.movementSpeed or {}).id },
        applyTo = { armor = true, clothing = true },
    },

    -- Retained from the current enchanting design. They are in the catalogue now
    -- even though the first MVP fixture focuses on the nine effects above.
    soul_trap = {
        nameKey = 'EnchantingArchetypeSoulTrap', policy = 'learnable',
        aliases = { 'soultrap' }, applyTo = { weapon = true },
    },
    turn_undead = {
        nameKey = 'EnchantingArchetypeTurnUndead', policy = 'learnable',
        aliases = { 'requiem_turn_undead_weapon' }, applyTo = { weapon = true },
    },
    banish_daedra = {
        nameKey = 'EnchantingArchetypeBanishDaedra', policy = 'learnable',
        aliases = { 'requiem_banish_daedra_weapon' }, applyTo = { weapon = true },
    },

    -- Unique/artifact-only effects. They can exist on authored items but never
    -- enter the player's learned archetype library.
    detect_life = {
        nameKey = 'EnchantingArchetypeDetectLife', policy = 'unique',
        aliases = { detect.effectId or 'requiem_detect_life' },
    },
    detect_key = {
        nameKey = 'EnchantingArchetypeDetectKey', policy = 'unique',
        aliases = { ((detectObjects.key or {}).effectId) or 'requiem_detect_key' },
    },
    detect_enchantment = {
        nameKey = 'EnchantingArchetypeDetectEnchantment', policy = 'unique',
        aliases = { ((detectObjects.enchantment or {}).effectId) or 'requiem_detect_enchantment' },
    },
    absorb_health = {
        nameKey = 'EnchantingArchetypeAbsorbHealth', policy = 'unique', aliases = { 'absorbhealth' },
    },
    poison_aura = {
        nameKey = 'ItemPoisonAuraEffectName', policy = 'unique', aliases = { (pure.poisonAura or {}).id },
    },
    guard_healing = {
        nameKey = 'ItemGuardHealingEffectName', policy = 'unique', aliases = { (pure.guardHealing or {}).id },
    },
    guard_fatigue_restore = {
        nameKey = 'ItemGuardFatigueRestoreEffectName', policy = 'unique', aliases = { (pure.guardFatigueRestore or {}).id },
    },
    guard_health_absorb = {
        nameKey = 'ItemGuardHealthAbsorbEffectName', policy = 'unique', aliases = { (pure.guardHealthAbsorb or {}).id },
    },

    -- Ordinary authored bonuses explicitly excluded from transfer. Their source
    -- can contain another reviewed teachable component without making this
    -- component (or the whole item) a unique artifact power.
    max_magicka_penalty = {
        nameKey = 'ItemMaxMagickaPenaltyEffectName', policy = 'nontransferable', aliases = { (pure.maxMagickaPenalty or {}).id },
    },
    fortify_barter = {
        nameKey = 'EnchantingArchetypeBarter', policy = 'nontransferable', aliases = { (pure.barter or {}).id },
    },
    fortify_speech = {
        nameKey = 'EnchantingArchetypeSpeech', policy = 'nontransferable', aliases = { (pure.speechChecks or {}).id },
    },
    smithing_improvement = {
        nameKey = 'ItemSmithingImprovementEffectName', policy = 'nontransferable', aliases = { (pure.smithingImprovement or {}).id },
    },
    light = {
        nameKey = 'SpellLightName', policy = 'nontransferable', aliases = { 'light' },
    },

    -- Reserved name for the later unified poison enchantment. It intentionally
    -- has no active alias until that custom MagicEffect is authored.
    poison_damage = {
        nameKey = 'EnchantingArchetypePoisonDamage', policy = 'unique', aliases = { 'requiem_poison_damage' },
    },
}

-- Ordinary positive apparel bonuses use their existing native/pure data IDs.
-- An effect being ordinary never authorizes dismantling a protected source.
local apparelPassives = {
    all_melee_damage = {nameKey='EnchantingArchetypeAllMeleeDamage', aliases={(pure.allMeleeDamage or {}).id}},
    axe_damage = {nameKey='EnchantingArchetypeAxeDamage', aliases={(pure.axeDamage or {}).id}},
    block = {nameKey='EnchantingArchetypeBlock', aliases={(pure.block or {}).id}},
    blunt_damage = {nameKey='EnchantingArchetypeBluntDamage', aliases={(pure.bluntDamage or {}).id}},
    bow_draw_speed = {policy='nontransferable', nameKey='EnchantingArchetypeBowDrawSpeed', aliases={(pure.bowDrawSpeed or {}).id}},
    carry_weight = {nameKey='EnchantingArchetypeCarryWeight', aliases={(pure.carryWeight or {}).id}},
    daedra_summon_duration = {policy='nontransferable', nameKey='EnchantingArchetypeDaedraSummonDuration', aliases={(pure.daedraSummonDuration or {}).id}},
    fall_damage_reduction = {nameKey='EnchantingArchetypeFallDamageReduction', aliases={(pure.fallDamageReduction or {}).id}},
    fatigue_regeneration = {nameKey='EnchantingArchetypeFatigueRegeneration', aliases={(pure.fatigueRegeneration or {}).id}},
    fire_spell_damage = {policy='nontransferable', nameKey='EnchantingArchetypeFireSpellDamage', aliases={(pure.fireSpellDamage or {}).id}},
    hand_to_hand_damage = {nameKey='EnchantingArchetypeHandToHandDamage', aliases={(pure.handToHandDamage or {}).id}},
    health_regeneration = {nameKey='EnchantingArchetypeHealthRegeneration', aliases={(pure.healthRegeneration or {}).id}},
    heavy_armor_per_piece = {nameKey='EnchantingArchetypeHeavyArmorPerPiece', aliases={(pure.heavyArmorPerPiece or {}).id}},
    impact_resistance = {policy='nontransferable', nameKey='EnchantingArchetypeImpactResistance', aliases={(pure.impactResistance or {}).id}},
    jump_height = {nameKey='EnchantingArchetypeJumpHeight', aliases={(pure.jumpHeight or {}).id}},
    light_armor_per_piece = {nameKey='EnchantingArchetypeLightArmorPerPiece', aliases={(pure.lightArmorPerPiece or {}).id}},
    lockpicking_precision = {nameKey='EnchantingArchetypeLockpickingPrecision', aliases={(pure.lockpickingPrecision or {}).id}},
    long_blade_damage = {nameKey='EnchantingArchetypeLongBladeDamage', aliases={(pure.longBladeDamage or {}).id}},
    medium_armor_per_piece = {nameKey='EnchantingArchetypeMediumArmorPerPiece', aliases={(pure.mediumArmorPerPiece or {}).id}},
    melee_damage = {nameKey='EnchantingArchetypeMeleeDamage', aliases={(pure.meleeDamage or {}).id}},
    muffle = {policy='nontransferable', nameKey='EnchantingArchetypeMuffle', aliases={(pure.muffle or {}).id}},
    one_handed_armor_penetration = {policy='nontransferable', nameKey='EnchantingArchetypeOneHandedArmorPenetration', aliases={(pure.oneHandedArmorPenetration or {}).id}},
    pickpocket_expertise = {nameKey='EnchantingArchetypePickpocketExpertise', aliases={(pure.pickpocketExpertise or {}).id}},
    ranged_damage = {nameKey='EnchantingArchetypeRangedDamage', aliases={(pure.rangedDamage or {}).id}},
    resistblightdisease = {policy='nontransferable', nameKey='EnchantingArchetypeResistblightdisease', aliases={'resistblightdisease'}},
    resistcommondisease = {policy='nontransferable', nameKey='EnchantingArchetypeResistcommondisease', aliases={'resistcommondisease'}},
    resistfire = {nameKey='EnchantingArchetypeResistfire', aliases={'resistfire'}},
    resistfrost = {nameKey='EnchantingArchetypeResistfrost', aliases={'resistfrost'}},
    resistmagicka = {nameKey='EnchantingArchetypeResistmagicka', aliases={'resistmagicka'}},
    resistpoison = {nameKey='EnchantingArchetypeResistpoison', aliases={'resistpoison'}},
    resistshock = {nameKey='EnchantingArchetypeResistshock', aliases={'resistshock'}},
    short_blade_attack_speed = {policy='nontransferable', nameKey='EnchantingArchetypeShortBladeAttackSpeed', aliases={(pure.shortBladeAttackSpeed or {}).id}},
    short_blade_damage = {nameKey='EnchantingArchetypeShortBladeDamage', aliases={(pure.shortBladeDamage or {}).id}},
    spear_damage = {nameKey='EnchantingArchetypeSpearDamage', aliases={(pure.spearDamage or {}).id}},
    spell_absorption = {policy='nontransferable', nameKey='EnchantingArchetypeSpellAbsorption', aliases={(pure.spellAbsorption or {}).id}},
    spell_cost_reduction = {nameKey='EnchantingArchetypeSpellCostReduction', aliases={(pure.spellCostReduction or {}).id}},
    spell_cost_reduction_alteration = {nameKey='EnchantingArchetypeSpellCostReductionAlteration', aliases={(pure.spellCostReductionAlteration or {}).id}},
    spell_cost_reduction_conjuration = {nameKey='EnchantingArchetypeSpellCostReductionConjuration', aliases={(pure.spellCostReductionConjuration or {}).id}},
    spell_cost_reduction_destruction = {nameKey='EnchantingArchetypeSpellCostReductionDestruction', aliases={(pure.spellCostReductionDestruction or {}).id}},
    spell_cost_reduction_illusion = {nameKey='EnchantingArchetypeSpellCostReductionIllusion', aliases={(pure.spellCostReductionIllusion or {}).id}},
    spell_cost_reduction_mysticism = {nameKey='EnchantingArchetypeSpellCostReductionMysticism', aliases={(pure.spellCostReductionMysticism or {}).id}},
    spell_cost_reduction_restoration = {nameKey='EnchantingArchetypeSpellCostReductionRestoration', aliases={(pure.spellCostReductionRestoration or {}).id}},
    stamina_cost_reduction = {policy='nontransferable', nameKey='EnchantingArchetypeStaminaCostReduction', aliases={(pure.staminaCostReduction or {}).id}},
    summon_duration = {nameKey='EnchantingArchetypeSummonDuration', aliases={(pure.summonDuration or {}).id}},
    two_handed_armor_penetration = {policy='nontransferable', nameKey='EnchantingArchetypeTwoHandedArmorPenetration', aliases={(pure.twoHandedArmorPenetration or {}).id}},
    unarmored_armor = {nameKey='EnchantingArchetypeUnarmoredArmor', aliases={(pure.unarmoredArmor or {}).id}},
    undead_summon_duration = {policy='nontransferable', nameKey='EnchantingArchetypeUndeadSummonDuration', aliases={(pure.undeadSummonDuration or {}).id}},
    visual_detection_reduction = {nameKey='EnchantingArchetypeVisualDetectionReduction', aliases={(pure.visualDetectionReduction or {}).id}},
    weapon_charge_cost_reduction = {policy='nontransferable', nameKey='EnchantingArchetypeWeaponChargeCostReduction', aliases={(pure.weaponChargeCostReduction or {}).id}},
}
for key, def in pairs(apparelPassives) do
    def.policy = def.policy or 'learnable'
    def.ordinaryPassive = true
    def.applyTo = {armor=true, clothing=true}
    if key=='muffle' then def.footwearOnly=true end
    entries[key]=def
end
for _,key in ipairs({'shield','fortify_health','fortify_magicka','fortify_stamina',
    'magicka_regeneration','movement_speed'}) do entries[key].ordinaryPassive=true end

-- Effects deliberately excluded from player enchanting. Keeping this policy in
-- the same module prevents accidental future learning when generic item scanning
-- is expanded.
local removedEffects = {
    -- Paralysis belongs to weapon poisons, not transferable enchantments.
    -- Keep the native effect available to its existing non-enchanting users.
    paralyze=true,
    reflect=true, nighteye=true, sanctuary=true, chameleon=true, invisibility=true,
    resistnormalweapons=true,
    damagehealth=true,
    weaknesscommonDisease=true, weaknessblightdisease=true, weaknesscorprusdisease=true,
    weaknesspoison=true, weaknessfire=true, weaknessfrost=true, weaknessshock=true,
    weaknessmagicka=true, weaknessnormalweapons=true,
    fortifyattribute=true, damageattribute=true, absorbattribute=true,
    fortifyskill=true, damageskill=true, drainskill=true, absorbskill=true,
    silence=true, dispel=true, blind=true, burden=true,
    commandcreature=true, commandhumanoid=true,
    calmcreature=true, calmhumanoid=true,
    frenzycreature=true, frenzyhumanoid=true,
    demoralizecreature=true, demoralizehumanoid=true,
}

-- Staff forms have their own inert marker aliases and never broaden the
-- ordinary weapon/constant-effect archetype policies.
for key,def in pairs(require('scripts.Requiem.staff_enchanting').entries) do entries[key]=def end
-- Active apparel knowledge follows an authenticated selected-item profile,
-- never an old native effect or a selector shared by unrelated forms.
for key,def in pairs(require('scripts.Requiem.active_item_enchanting').entries)do entries[key]=def end

local byEffect = {}
local function norm(v)
    if v == nil then return '' end
    return string.lower(tostring(v))
end

for key, def in pairs(entries) do
    def.key = key
    if def.policy == 'learnable' and not foundSources[key] then def.policy = 'nontransferable' end
    for _, alias in ipairs(def.aliases or {}) do
        local id = norm(alias)
        if id ~= '' then byEffect[id] = key end
    end
end

local normalizedRemoved = {}
for id, value in pairs(removedEffects) do
    if value then normalizedRemoved[norm(id)] = true end
end

M.entries = entries

function M.get(key)
    return entries[tostring(key or '')]
end

function M.resolveEffect(effectOrId)
    -- OpenMW record lists expose MagicEffectWithParams as strongly typed values,
    -- not necessarily as ordinary Lua tables. Reading `.id` only when
    -- type(value) == 'table' makes every runtime enchantment look unsupported.
    local id = effectOrId
    if effectOrId ~= nil and type(effectOrId) ~= 'string' and type(effectOrId) ~= 'number' then
        local ok, value = pcall(function() return effectOrId.id end)
        if ok and value ~= nil then id = value end
    end
    id = norm(id)
    local key = byEffect[id]
    if key then return entries[key], key, 'catalogue' end
    if normalizedRemoved[id] then return nil, nil, 'removed' end
    return nil, nil, 'unsupported'
end

function M.isLearnable(key)
    local def = M.get(key)
    return def ~= nil and def.policy == 'learnable'
end

function M.learnableKeys()
    local out = {}
    for key, def in pairs(entries) do
        if def.policy == 'learnable' then out[#out + 1] = key end
    end
    table.sort(out)
    return out
end

return M
