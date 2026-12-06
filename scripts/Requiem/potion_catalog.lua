-- Morrowind Requiem v0.96z80c
-- Canonical ordinary-potion catalog. Unique/quest potions, alcohol and skooma are intentionally excluded.
local M = {}

M.tierOrder = { 'bargain', 'cheap', 'standard', 'quality', 'exclusive' }

M.visuals = {
    bargain = { model = 'meshes/m/misc_potion_bargain_01.nif', icon = 'icons/m/tx_potion_bargain_01.dds' },
    cheap = { model = 'meshes/m/misc_potion_cheap_01.nif', icon = 'icons/m/tx_potion_cheap_01.dds' },
    standard = { model = 'meshes/m/misc_potion_standard_01.nif', icon = 'icons/m/tx_potion_standard_01.dds' },
    quality = { model = 'meshes/m/misc_potion_quality_01.nif', icon = 'icons/m/tx_potion_quality_01.dds' },
    exclusive = { model = 'meshes/m/misc_potion_exclusive_01.nif', icon = 'icons/m/tx_potion_exclusive_01.dds' },
}

M.lines = {
    restoreHealth = {
        vanillaFamily = 'Restore Health',
        records = {
            bargain = 'p_restore_health_b',
            cheap = 'p_restore_health_c',
            standard = 'p_restore_health_s',
            quality = 'p_restore_health_q',
            exclusive = 'p_restore_health_e',
        },
    },
    restoreMagicka = {
        vanillaFamily = 'Restore Magicka',
        records = {
            bargain = 'p_restore_magicka_b',
            cheap = 'p_restore_magicka_c',
            standard = 'p_restore_magicka_s',
            quality = 'p_restore_magicka_q',
            exclusive = 'p_restore_magicka_e',
        },
    },
    restoreStamina = {
        vanillaFamily = 'Restore Fatigue',
        records = {
            bargain = 'p_restore_fatigue_b',
            cheap = 'p_restore_fatigue_c',
            standard = 'p_restore_fatigue_s',
            quality = 'p_restore_fatigue_q',
            exclusive = 'p_restore_fatigue_e',
        },
    },
    fortifyHealth = {
        vanillaFamily = 'Fortify Health',
        records = {
            bargain = 'p_fortify_health_b',
            cheap = 'p_fortify_health_c',
            standard = 'p_fortify_health_s',
            quality = 'p_fortify_health_q',
            exclusive = 'p_fortify_health_e',
        },
    },
    fortifyMagicka = {
        vanillaFamily = 'Fortify Magicka',
        records = {
            bargain = 'p_fortify_magicka_b',
            cheap = 'p_fortify_magicka_c',
            standard = 'p_fortify_magicka_s',
            quality = 'p_fortify_magicka_q',
            exclusive = 'p_fortify_magicka_e',
        },
    },
    fortifyStamina = {
        vanillaFamily = 'Fortify Fatigue',
        records = {
            bargain = 'p_fortify_fatigue_b',
            cheap = 'p_fortify_fatigue_c',
            standard = 'p_fortify_fatigue_s',
            quality = 'p_fortify_fatigue_q',
            exclusive = 'p_fortify_fatigue_e',
        },
    },
    healthRegeneration = {
        vanillaFamily = 'Disease Resistance',
        records = {
            bargain = 'p_disease_resistance_b',
            cheap = 'p_disease_resistance_c',
            standard = 'p_disease_resistance_s',
            quality = 'p_disease_resistance_q',
            exclusive = 'p_disease_resistance_e',
        },
    },
    magickaRegeneration = {
        vanillaFamily = 'Fortify Willpower',
        records = {
            bargain = 'p_fortify_willpower_b',
            cheap = 'p_fortify_willpower_c',
            standard = 'p_fortify_willpower_s',
            quality = 'p_fortify_willpower_q',
            exclusive = 'p_fortify_willpower_e',
        },
    },
    staminaRegeneration = {
        vanillaFamily = 'Restore Endurance',
        records = {
            bargain = 'p_restore_endurance_b',
            cheap = 'p_restore_endurance_c',
            standard = 'p_restore_endurance_s',
            quality = 'p_restore_endurance_q',
            exclusive = 'p_restore_endurance_e',
        },
    },
    curePoison = {
        vanillaFamily = 'Cure Poison',
        fixedTier = 'standard',
        records = {
            standard = 'p_cure_poison_s',
        },
    },
    cureCommonDisease = {
        vanillaFamily = 'Cure Common Disease',
        fixedTier = 'standard',
        records = {
            standard = 'p_cure_common_s',
        },
    },
    cureBlightDisease = {
        vanillaFamily = 'Cure Blight Disease',
        fixedTier = 'standard',
        records = {
            standard = 'p_cure_blight_s',
        },
    },
    resistFire = {
        vanillaFamily = 'Fire Resistance',
        records = {
            bargain = 'p_fire_resistance_b',
            cheap = 'p_fire_resistance_c',
            standard = 'p_fire resistance_s',
            quality = 'p_fire_resistance_q',
            exclusive = 'p_fire_resistance_e',
        },
    },
    resistFrost = {
        vanillaFamily = 'Frost Resistance',
        records = {
            bargain = 'p_frost_resistance_b',
            cheap = 'p_frost_resistance_c',
            standard = 'p_frost_resistance_s',
            quality = 'p_frost_resistance_q',
            exclusive = 'p_frost_resistance_e',
        },
    },
    resistShock = {
        vanillaFamily = 'Shock Resistance',
        records = {
            bargain = 'p_shock_resistance_b',
            cheap = 'p_shock_resistance_c',
            standard = 'p_shock_resistance_s',
            quality = 'p_shock_resistance_q',
            exclusive = 'p_shock_resistance_e',
        },
    },
    resistMagic = {
        vanillaFamily = 'Magicka Resistance',
        records = {
            bargain = 'p_magicka_resistance_b',
            cheap = 'p_magicka_resistance_c',
            standard = 'p_magicka_resistance_s',
            quality = 'p_magicka_resistance_q',
            exclusive = 'p_magicka_resistance_e',
        },
    },
    resistPoison = {
        vanillaFamily = 'Poison Resistance',
        records = {
            bargain = 'p_poison_resistance_b',
            cheap = 'p_poison_resistance_c',
            standard = 'p_poison_resistance_s',
            quality = 'p_poison_resistance_q',
            exclusive = 'p_poison_resistance_e',
        },
    },
    meleeDamage = {
        vanillaFamily = 'Fortify Strength',
        records = {
            bargain = 'p_fortify_strength_b',
            cheap = 'p_fortify_strength_c',
            standard = 'p_fortify_strength_s',
            quality = 'p_fortify_strength_q',
            exclusive = 'p_fortify_strength_e',
        },
    },
    shortBladeDamage = {
        vanillaFamily = 'Fortify Agility',
        records = {
            bargain = 'p_fortify_agility_b',
            cheap = 'p_fortify_agility_c',
            standard = 'p_fortify_agility_s',
            quality = 'p_fortify_agility_q',
            exclusive = 'p_fortify_agility_e',
        },
    },
    marksmanDamage = {
        vanillaFamily = 'Night-Eye',
        records = {
            bargain = 'p_night-eye_b',
            cheap = 'p_night-eye_c',
            standard = 'p_night-eye_s',
            quality = 'p_night-eye_q',
            exclusive = 'p_night-eye_e',
        },
    },
    block = {
        vanillaFamily = 'Fire Shield',
        records = {
            bargain = 'p_fire_shield_b',
            cheap = 'p_fire_shield_c',
            standard = 'p_fire_shield_s',
            quality = 'p_fire_shield_q',
            exclusive = 'p_fire_shield_e',
        },
    },
    impactResistance = {
        vanillaFamily = 'Fortify Endurance',
        records = {
            bargain = 'p_fortify_endurance_b',
            cheap = 'p_fortify_endurance_c',
            standard = 'p_fortify_endurance_s',
            quality = 'p_fortify_endurance_q',
            exclusive = 'p_fortify_endurance_e',
        },
    },
    lockpickingPrecision = {
        vanillaFamily = 'Detect Key',
        records = {
            bargain = 'requiem_potion_lock_precision_b',
            cheap = 'requiem_potion_lock_precision_c',
            standard = 'p_detect_key_s',
            quality = 'requiem_potion_lock_precision_q',
            exclusive = 'requiem_potion_lock_precision_e',
        },
    },
    pickpocketExpertise = {
        vanillaFamily = 'Chameleon',
        records = {
            bargain = 'p_chameleon_b',
            cheap = 'p_chameleon_c',
            standard = 'p_chameleon_s',
            quality = 'p_chameleon_q',
            exclusive = 'p_chameleon_e',
        },
    },
    spellCostReduction = {
        vanillaFamily = 'Fortify Intelligence',
        records = {
            bargain = 'p_fortify_intelligence_b',
            cheap = 'p_fortify_intelligence_c',
            standard = 'p_fortify_intelligence_s',
            quality = 'p_fortify_intelligence_q',
            exclusive = 'p_fortify_intelligence_e',
        },
    },
    spellAbsorption = {
        vanillaFamily = 'Spell Absorption',
        records = {
            bargain = 'p_spell_absorption_b',
            cheap = 'p_spell_absorption_c',
            standard = 'p_spell_absorption_s',
            quality = 'p_spell_absorption_q',
            exclusive = 'p_spell_absorption_e',
        },
    },
    invisibility = {
        vanillaFamily = 'Invisibility',
        records = {
            bargain = 'p_invisibility_b',
            cheap = 'p_invisibility_c',
            standard = 'p_invisibility_s',
            quality = 'p_invisibility_q',
            exclusive = 'p_invisibility_e',
        },
    },
    waterBreathing = {
        vanillaFamily = 'Water Breathing',
        records = {
            bargain = 'requiem_potion_water_breathing_b',
            cheap = 'requiem_potion_water_breathing_c',
            standard = 'p_water_breathing_s',
            quality = 'requiem_potion_water_breathing_q',
            exclusive = 'requiem_potion_water_breathing_e',
        },
    },
    carryWeight = {
        vanillaFamily = 'Feather',
        records = {
            bargain = 'p_feather_b',
            cheap = 'p_feather_c',
            standard = 'requiem_potion_carry_weight_s',
            quality = 'p_feather_q',
            exclusive = 'p_feather_e',
        },
    },
    movementSpeed = {
        vanillaFamily = 'Fortify Speed',
        records = {
            bargain = 'p_fortify_speed_b',
            cheap = 'p_fortify_speed_c',
            standard = 'p_fortify_speed_s',
            quality = 'p_fortify_speed_q',
            exclusive = 'p_fortify_speed_e',
        },
    },
}

-- Requiem-owned poison bottles never replace ordinary world potions.
for _, key in ipairs({ 'damageHealth', 'lingeringDamageHealth', 'paralysis' }) do
    local records = {}
    for _, tier in ipairs(M.tierOrder) do records[tier] = 'requiem_poison_' .. string.lower(key) .. '_' .. tier end
    M.lines[key] = { records = records }
end

function M.get(effectKey)
    return M.lines[effectKey]
end

function M.recordId(effectKey, tierKey)
    local line = M.lines[effectKey]
    return line and line.records and line.records[M.effectiveTier(effectKey, tierKey)] or nil
end

-- Internal active payloads for adverse effects in drinkable mixtures. These
-- records are never distributed as bottles or accepted as weapon coatings.
function M.drinkPayloadRecordId(effectKey, tierKey)
    if effectKey ~= 'damageHealth' and effectKey ~= 'lingeringDamageHealth' and effectKey ~= 'paralysis' then return nil end
    if not M.recordId(effectKey, tierKey) then return nil end
    return 'requiem_drink_' .. string.lower(effectKey) .. '_' .. tierKey
end

function M.tasteSpellId(effectKey)
    return 'requiem_taste_' .. string.lower(effectKey)
end

-- Fixed cures have one record and one appearance/value at every brewing cap.
-- Standard is the retained bottle template, not an additional crafting gate.
function M.isFixed(effectKey)
    local line = M.lines[effectKey]
    return line ~= nil and line.fixedTier ~= nil
end

function M.effectiveTier(effectKey, tierKey)
    local line = M.lines[effectKey]
    return line and line.fixedTier or tierKey
end

function M.tiers(effectKey)
    local line = M.lines[effectKey]
    if not line then return {} end
    return line.fixedTier and { line.fixedTier } or M.tierOrder
end

function M.isFixedResult(groups)
    if not groups or #groups == 0 then return false end
    for _, group in ipairs(groups) do
        if not M.isFixed(group.key) then return false end
    end
    return true
end

function M.resultTier(groups, tierKey)
    if M.isFixedResult(groups) then return M.effectiveTier(groups[1].key, tierKey) end
    return tierKey
end

function M.visual(tierKey)
    return M.visuals[tierKey]
end

return M
