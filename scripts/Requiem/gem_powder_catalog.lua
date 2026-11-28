-- Requiem gem powders: four ordinary Morrowind gems and thirteen OAAB gems.
-- Stable ingredient identities shared by grinding content and the alchemy matrix.
-- source/inputValue describe the original gemstone; powders belong to Requiem.
local M = {}

M.powders = {
    {
        key = 'diamond', inputId = 'ingred_diamond_01',
        resultId = 'requiem_gem_powder_diamond', nameKey = 'GemPowderDiamond',
        source = 'Morrowind', inputValue = 250,
        effects = {
            { key = 'fortifyMagicka', slot = 1, potency = 3 },
            { key = 'lockpickingPrecision', slot = 2, potency = 3 },
            { key = 'resistMagic', slot = 3, potency = 2 },
            { key = 'spellAbsorption', slot = 4, potency = 1 },
        },
    },
    {
        key = 'ruby', inputId = 'ingred_ruby_01',
        resultId = 'requiem_gem_powder_ruby', nameKey = 'GemPowderRuby',
        source = 'Morrowind', inputValue = 200,
        effects = {
            { key = 'restoreHealth', slot = 1, potency = 3 },
            { key = 'restoreStamina', slot = 2, potency = 3 },
            { key = 'meleeDamage', slot = 3, potency = 2 },
            { key = 'resistFire', slot = 4, potency = 2 },
        },
    },
    {
        key = 'emerald', inputId = 'ingred_emerald_01',
        resultId = 'requiem_gem_powder_emerald', nameKey = 'GemPowderEmerald',
        source = 'Morrowind', inputValue = 150,
        effects = {
            { key = 'staminaRegeneration', slot = 1, potency = 3 },
            { key = 'waterBreathing', slot = 2, potency = 3 },
            { key = 'restoreStamina', slot = 3, potency = 2 },
            { key = 'resistPoison', slot = 4, potency = 2 },
        },
    },
    {
        key = 'pearl', inputId = 'ingred_pearl_01',
        resultId = 'requiem_gem_powder_pearl', nameKey = 'GemPowderPearl',
        source = 'Morrowind', inputValue = 100,
        effects = {
            { key = 'waterBreathing', slot = 1, potency = 2 },
            { key = 'resistPoison', slot = 2, potency = 2 },
            { key = 'restoreHealth', slot = 3, potency = 1 },
            { key = 'magickaRegeneration', slot = 4, potency = 1 },
        },
    },
    {
        key = 'amber', inputId = 'ab_ingmine_amber_01',
        resultId = 'requiem_gem_powder_amber', nameKey = 'GemPowderAmber',
        source = 'OAAB Data', inputValue = 75,
        effects = {
            { key = 'fortifyHealth', slot = 1, potency = 2 },
            { key = 'healthRegeneration', slot = 2, potency = 2 },
            { key = 'resistShock', slot = 3, potency = 1 },
            { key = 'lingeringDamageHealth', slot = 4, potency = 1 },
        },
    },
    {
        key = 'amethyst', inputId = 'ab_ingmine_amethyst_01',
        resultId = 'requiem_gem_powder_amethyst', nameKey = 'GemPowderAmethyst',
        source = 'OAAB Data', inputValue = 200,
        effects = {
            { key = 'magickaRegeneration', slot = 1, potency = 3 },
            { key = 'spellCostReduction', slot = 2, potency = 3 },
            { key = 'resistMagic', slot = 3, potency = 2 },
            { key = 'fortifyMagicka', slot = 4, potency = 2 },
        },
    },
    {
        key = 'blackpearl', inputId = 'ab_ingmine_blackpearl_01',
        resultId = 'requiem_gem_powder_blackpearl', nameKey = 'GemPowderBlackpearl',
        source = 'OAAB Data', inputValue = 300,
        effects = {
            { key = 'spellAbsorption', slot = 1, potency = 3 },
            { key = 'invisibility', slot = 2, potency = 3 },
            { key = 'waterBreathing', slot = 3, potency = 2 },
            { key = 'lingeringDamageHealth', slot = 4, potency = 2 },
        },
    },
    {
        key = 'blacktourmaline', inputId = 'ab_ingmine_blacktourmaline_01',
        resultId = 'requiem_gem_powder_blacktourmaline', nameKey = 'GemPowderBlacktourmaline',
        source = 'OAAB Data', inputValue = 125,
        effects = {
            { key = 'resistPoison', slot = 1, potency = 3 },
            { key = 'resistMagic', slot = 2, potency = 2 },
            { key = 'impactResistance', slot = 3, potency = 2 },
            { key = 'spellAbsorption', slot = 4, potency = 1 },
        },
    },
    {
        key = 'bluediamond', inputId = 'ab_ingmine_bluediamond',
        resultId = 'requiem_gem_powder_bluediamond', nameKey = 'GemPowderBluediamond',
        source = 'OAAB Data', inputValue = 300,
        effects = {
            { key = 'restoreMagicka', slot = 1, potency = 3 },
            { key = 'magickaRegeneration', slot = 2, potency = 3 },
            { key = 'resistFrost', slot = 3, potency = 2 },
            { key = 'fortifyMagicka', slot = 4, potency = 2 },
        },
    },
    {
        key = 'firejade', inputId = 'ab_ingmine_firejade_01',
        resultId = 'requiem_gem_powder_firejade', nameKey = 'GemPowderFirejade',
        source = 'OAAB Data', inputValue = 150,
        effects = {
            { key = 'resistFire', slot = 1, potency = 3 },
            { key = 'fortifyHealth', slot = 2, potency = 2 },
            { key = 'impactResistance', slot = 3, potency = 2 },
            { key = 'restoreHealth', slot = 4, potency = 1 },
        },
    },
    {
        key = 'garnet', inputId = 'ab_ingmine_garnet_01',
        resultId = 'requiem_gem_powder_garnet', nameKey = 'GemPowderGarnet',
        source = 'OAAB Data', inputValue = 125,
        effects = {
            { key = 'fortifyStamina', slot = 1, potency = 3 },
            { key = 'meleeDamage', slot = 2, potency = 2 },
            { key = 'restoreStamina', slot = 3, potency = 2 },
            { key = 'lingeringDamageHealth', slot = 4, potency = 1 },
        },
    },
    {
        key = 'goldpearl', inputId = 'ab_ingmine_goldpearl_01',
        resultId = 'requiem_gem_powder_goldpearl', nameKey = 'GemPowderGoldpearl',
        source = 'OAAB Data', inputValue = 200,
        effects = {
            { key = 'healthRegeneration', slot = 1, potency = 3 },
            { key = 'fortifyHealth', slot = 2, potency = 3 },
            { key = 'waterBreathing', slot = 3, potency = 2 },
            { key = 'resistMagic', slot = 4, potency = 1 },
        },
    },
    {
        key = 'peridot', inputId = 'ab_ingmine_peridot_01',
        resultId = 'requiem_gem_powder_peridot', nameKey = 'GemPowderPeridot',
        source = 'OAAB Data', inputValue = 150,
        effects = {
            { key = 'marksmanDamage', slot = 1, potency = 3 },
            { key = 'movementSpeed', slot = 2, potency = 2 },
            { key = 'restoreStamina', slot = 3, potency = 2 },
            { key = 'resistPoison', slot = 4, potency = 1 },
        },
    },
    {
        key = 'reddiamond', inputId = 'ab_ingmine_reddiamond',
        resultId = 'requiem_gem_powder_reddiamond', nameKey = 'GemPowderReddiamond',
        source = 'OAAB Data', inputValue = 300,
        effects = {
            { key = 'meleeDamage', slot = 1, potency = 3 },
            { key = 'impactResistance', slot = 2, potency = 3 },
            { key = 'fortifyHealth', slot = 3, potency = 2 },
            { key = 'fortifyStamina', slot = 4, potency = 2 },
        },
    },
    {
        key = 'sapphire', inputId = 'ab_ingmine_sapphire_01',
        resultId = 'requiem_gem_powder_sapphire', nameKey = 'GemPowderSapphire',
        source = 'OAAB Data', inputValue = 150,
        effects = {
            { key = 'resistFrost', slot = 1, potency = 3 },
            { key = 'restoreMagicka', slot = 2, potency = 2 },
            { key = 'magickaRegeneration', slot = 3, potency = 2 },
            { key = 'waterBreathing', slot = 4, potency = 1 },
        },
    },
    {
        key = 'topaz', inputId = 'ab_ingmine_topaz_01',
        resultId = 'requiem_gem_powder_topaz', nameKey = 'GemPowderTopaz',
        source = 'OAAB Data', inputValue = 125,
        effects = {
            { key = 'resistShock', slot = 1, potency = 3 },
            { key = 'block', slot = 2, potency = 2 },
            { key = 'carryWeight', slot = 3, potency = 2 },
            { key = 'lockpickingPrecision', slot = 4, potency = 1 },
        },
    },
    {
        key = 'tourmaline', inputId = 'ab_ingmine_tourmaline_01',
        resultId = 'requiem_gem_powder_tourmaline', nameKey = 'GemPowderTourmaline',
        source = 'OAAB Data', inputValue = 125,
        effects = {
            { key = 'resistPoison', slot = 1, potency = 2 },
            { key = 'resistShock', slot = 2, potency = 2 },
            { key = 'impactResistance', slot = 3, potency = 2 },
            { key = 'staminaRegeneration', slot = 4, potency = 2 },
        },
    },
}

return M
