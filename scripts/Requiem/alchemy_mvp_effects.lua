-- Morrowind Requiem v0.96z80c ALCHEMY EFFECT CATALOG
-- Metadata only. All balance numbers live in balance_config.lua.

local M = {}

M.effects = {
    restoreHealth = { magicEffectId = 'restorehealth', profile = 'restore', supported = true },
    restoreMagicka = { magicEffectId = 'restoremagicka', profile = 'restore', supported = true },
    restoreStamina = { magicEffectId = 'restorefatigue', profile = 'restore', supported = true },

    fortifyHealth = { magicEffectId = 'requiem_fortify_max_health', profile = 'fortifyResource', supported = true },
    fortifyMagicka = { magicEffectId = 'requiem_fortify_max_magicka', profile = 'fortifyResource', supported = true },
    fortifyStamina = { magicEffectId = 'requiem_fortify_max_fatigue', profile = 'fortifyResource', supported = true },

    healthRegeneration = { magicEffectId = 'requiem_fortify_health_regeneration', profile = 'regeneration', supported = true },
    magickaRegeneration = { magicEffectId = 'requiem_fortify_magicka_regeneration', profile = 'regeneration', supported = true },
    staminaRegeneration = { magicEffectId = 'requiem_fortify_fatigue_regeneration', profile = 'regeneration', supported = true },

    curePoison = { magicEffectId = 'curepoison', profile = 'cure', supported = true, noMagnitude = true },
    cureCommonDisease = { magicEffectId = 'curecommondisease', profile = 'cure', supported = true, noMagnitude = true },
    cureBlightDisease = { magicEffectId = 'cureblightdisease', profile = 'cure', supported = true, noMagnitude = true },

    resistFire = { magicEffectId = 'resistfire', profile = 'resistance', supported = true },
    resistFrost = { magicEffectId = 'resistfrost', profile = 'resistance', supported = true },
    resistShock = { magicEffectId = 'resistshock', profile = 'resistance', supported = true },
    resistMagic = { magicEffectId = 'resistmagicka', profile = 'resistance', supported = true },
    resistPoison = { magicEffectId = 'resistpoison', profile = 'resistance', supported = true },

    meleeDamage = { magicEffectId = 'requiem_fortify_melee_damage', profile = 'damageBuff', supported = true },
    shortBladeDamage = { magicEffectId = 'requiem_fortify_short_blade_damage', profile = 'damageBuff', supported = true },
    marksmanDamage = { magicEffectId = 'requiem_fortify_ranged_damage', profile = 'damageBuff', supported = true },

    block = { magicEffectId = 'requiem_fortify_block', profile = 'block', supported = true },
    movementSpeed = { magicEffectId = 'requiem_fortify_movement_speed', profile = 'movement', supported = true },
    carryWeight = { magicEffectId = 'requiem_fortify_carry_weight', profile = 'carry', supported = true },
    impactResistance = { magicEffectId = 'requiem_fortify_impact_resistance', profile = 'impactResistance', supported = true },
    spellCostReduction = { magicEffectId = 'requiem_spell_cost_reduction', profile = 'spellCost', supported = true },
    spellAbsorption = { magicEffectId = 'requiem_spell_absorption', profile = 'spellAbsorption', supported = true },
    invisibility = { magicEffectId = 'invisibility', profile = 'invisibility', supported = true, noMagnitude = true },
    lockpickingPrecision = { magicEffectId = 'requiem_lockpicking_precision', profile = 'lockpickingPrecision', supported = true },
    pickpocketExpertise = { magicEffectId = 'requiem_pickpocket_expertise', profile = 'pickpocketExpertise', supported = true },
    waterBreathing = { magicEffectId = 'waterbreathing', profile = 'waterBreathing', supported = true, noMagnitude = true },

    -- Weapon poisons are a separate gameplay pass. Drinking these as ordinary
    -- potions would damage/paralyse the player, so the MVP intentionally hides them.
    damageHealth = { magicEffectId = 'damagehealth', profile = 'poison', supported = false },
    damageMagicka = { magicEffectId = 'damagemagicka', profile = 'poison', supported = false },
    damageStamina = { magicEffectId = 'damagefatigue', profile = 'poison', supported = false },
    lingeringDamageHealth = { magicEffectId = 'damagehealth', profile = 'poison', supported = false },
    lingeringDamageMagicka = { magicEffectId = 'damagemagicka', profile = 'poison', supported = false },
    lingeringDamageStamina = { magicEffectId = 'damagefatigue', profile = 'poison', supported = false },
    paralysis = { magicEffectId = 'paralyze', profile = 'poison', supported = false },
}

M.tierOrder = { 'bargain', 'cheap', 'standard', 'quality', 'exclusive' }

function M.get(key) return M.effects[key] end
function M.isSupported(key)
    local e = M.effects[key]
    return e ~= nil and e.supported == true
end
function M.potionRecordId(effectKey, tierKey)
    return string.format('requiem_alchemy_%s_%s', tostring(effectKey), tostring(tierKey))
end

return M
