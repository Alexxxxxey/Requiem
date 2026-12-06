-- Requiem gem powders: four Morrowind, five OAAB and three Tamriel Data gems.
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
        key = 'onyx', inputId = 't_ingmine_onyx_01',
        resultId = 'requiem_gem_powder_onyx', nameKey = 'GemPowderOnyx',
        source = 'Tamriel Data', inputValue = 100,
        effects = {
            { key = 'resistPoison', slot = 1, potency = 3 },
            { key = 'resistMagic', slot = 2, potency = 2 },
            { key = 'impactResistance', slot = 3, potency = 2 },
            { key = 'spellAbsorption', slot = 4, potency = 1 },
        },
    },
    {
        key = 'moonstone', inputId = 't_ingmine_moonstone_01',
        resultId = 'requiem_gem_powder_moonstone', nameKey = 'GemPowderMoonstone',
        source = 'Tamriel Data', inputValue = 200,
        effects = {
            { key = 'restoreMagicka', slot = 1, potency = 3 },
            { key = 'magickaRegeneration', slot = 2, potency = 3 },
            { key = 'resistFrost', slot = 3, potency = 2 },
            { key = 'fortifyMagicka', slot = 4, potency = 2 },
        },
    },
    {
        key = 'jade', inputId = 't_ingmine_jade_01',
        resultId = 'requiem_gem_powder_jade', nameKey = 'GemPowderJade',
        source = 'Tamriel Data', inputValue = 100,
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
}

for _, gem in ipairs(M.powders) do
    gem.flawlessId = 'requiem_gem_' .. gem.key .. '_flawless'
    gem.inputNameKey = gem.nameKey:gsub('^GemPowder', 'Gem')
    gem.flawlessNameKey = gem.nameKey:gsub('^GemPowder', 'GemFlawless')
end

return M
