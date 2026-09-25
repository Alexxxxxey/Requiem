-- Shared Smithing perk metadata/helpers for Morrowind Requiem v0.96z81cq.
--
-- Canonical progression rule:
--   * perks represent technical capability and NEVER require recipe books;
--   * books teach recipe knowledge independently;
--   * a recipe is visible only when BOTH its required perk and its knowledge
--     book have been acquired.
--
-- Keep capability keys separate from knowledge keys: one book may unlock any
-- number of recipes, and those recipes may require different perk branches.

local M = {}

M.groups = {
    {
        key = 'basic_smithing',
        perkId = 'requiem.smithing.basic',
        configKey = 'basic',
        ui = { branch = 'root', order = 10 },
        nameKey = 'PerkSmithingBasicName',
        descriptionKey = 'PerkSmithingBasicDescription',
    },

    -- Light armor branch.
    {
        key = 'chitin_crafting',
        perkId = 'requiem.smithing.chitin',
        configKey = 'chitin',
        ui = { branch = 'light', order = 20, parent = 'requiem.smithing.basic' },
        nameKey = 'PerkSmithingChitinName',
        descriptionKey = 'PerkSmithingChitinDescription',
    },
    {
        key = 'dreugh_crafting',
        perkId = 'requiem.smithing.dreugh',
        configKey = 'dreugh',
        ui = { branch = 'light', order = 30, parent = 'requiem.smithing.chitin' },
        nameKey = 'PerkSmithingDreughName',
        descriptionKey = 'PerkSmithingDreughDescription',
    },
    {
        key = 'glass_smithing',
        perkId = 'requiem.smithing.glass',
        configKey = 'glass',
        ui = { branch = 'light', order = 40, parent = 'requiem.smithing.dreugh' },
        nameKey = 'PerkSmithingGlassName',
        descriptionKey = 'PerkSmithingGlassDescription',
    },

    -- Medium / heavy armor branch.
    {
        key = 'bonemold_crafting',
        perkId = 'requiem.smithing.bonemold',
        configKey = 'bonemold',
        ui = { branch = 'heavy', order = 50, parent = 'requiem.smithing.basic' },
        nameKey = 'PerkSmithingBonemoldName',
        descriptionKey = 'PerkSmithingBonemoldDescription',
    },
    {
        key = 'complex_metals',
        -- Reuse the old Dwemer perk id for save/UI continuity. The node now
        -- represents the shared Dwemer + Orcish + Adamantium capability.
        perkId = 'requiem.smithing.dwemer',
        configKey = 'complexMetals',
        ui = { branch = 'heavy', order = 60, parent = 'requiem.smithing.bonemold' },
        nameKey = 'PerkSmithingComplexMetalsName',
        descriptionKey = 'PerkSmithingComplexMetalsDescription',
    },
    {
        key = 'ebony_smithing',
        perkId = 'requiem.smithing.ebony',
        configKey = 'ebony',
        ui = { branch = 'heavy', order = 70, parent = 'requiem.smithing.dwemer' },
        nameKey = 'PerkSmithingEbonyName',
        descriptionKey = 'PerkSmithingEbonyDescription',
    },
    {
        key = 'daedric_smithing',
        perkId = 'requiem.smithing.daedric',
        configKey = 'daedric',
        ui = { branch = 'heavy', order = 80, parent = 'requiem.smithing.ebony' },
        nameKey = 'PerkSmithingDaedricName',
        descriptionKey = 'PerkSmithingDaedricDescription',
    },
}

M.byKey = {}
M.byPerkId = {}
for _, group in ipairs(M.groups) do
    M.byKey[group.key] = group
    M.byPerkId[group.perkId] = group
end

-- Compatibility alias for old scripts/saves that still mention the former
-- standalone Orcish node. New gameplay never requires this perk id.
M.legacyPerkAliases = {
    ['requiem.smithing.orcish'] = 'requiem.smithing.dwemer',
}

-- Compatibility facade: book recognition now belongs to crafting_knowledge,
-- because books and perks are deliberately independent systems.
function M.identifyBook(book)
    return require('scripts.Requiem.crafting_knowledge').identifyBook(book)
end

return M
