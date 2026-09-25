local types = require('openmw.types')
local records = require('scripts.Requiem.crafting_records')
local recipeData = require('scripts.Requiem.crafting_recipe_data')

-- Recipe knowledge is intentionally independent from perk capability.
-- Each definition is one readable knowledge source. A book may unlock any
-- number of recipes, and those recipes may point at different perk keys.
local defs = {
    basic_smithing = {
        book = records.books.basicSmithing,
        hiddenPassword = 'requiem_basic_smithing',
        learnedMessageKey = 'learnedBasicSmithing',
        displayNameKey = 'SmithingRecipeBookBasicName',
        tokens = { 'basic', 'basics', 'fundament', 'основ' },
    },
    chitin_crafting = {
        book = records.books.chitinCrafting,
        hiddenPassword = 'requiem_chitin_crafting',
        learnedMessageKey = 'learnedChitinCrafting',
        displayNameKey = 'SmithingRecipeBookChitinName',
        tokens = { 'chitin', 'хитин' },
    },
    bonemold_crafting = {
        book = records.books.bonemoldCrafting,
        hiddenPassword = 'requiem_bonemold_crafting',
        learnedMessageKey = 'learnedBonemoldCrafting',
        displayNameKey = 'SmithingRecipeBookBonemoldName',
        tokens = { 'bonemold', 'bone mold', 'bone-mold', 'костян' },
    },
    dwemer_metallurgy = {
        book = records.books.dwemerMetallurgy,
        hiddenPassword = 'requiem_dwemer_metallurgy',
        learnedMessageKey = 'learnedDwemerMetallurgy',
        displayNameKey = 'SmithingRecipeBookDwemerName',
        tokens = { 'dwemer', 'dwarven', 'двемер' },
    },
    orcish_smithing = {
        book = records.books.orcishSmithing,
        hiddenPassword = 'requiem_orcish_smithing',
        learnedMessageKey = 'learnedOrcishSmithing',
        displayNameKey = 'SmithingRecipeBookOrcishName',
        tokens = { 'orcish', 'orc ', 'ороч', 'оркск' },
    },
    adamantium_smithing = {
        book = records.books.adamantiumSmithing,
        hiddenPassword = 'requiem_adamantium_smithing',
        learnedMessageKey = 'learnedAdamantiumSmithing',
        displayNameKey = 'SmithingRecipeBookAdamantiumName',
        tokens = { 'adamantium', 'adamant', 'адамант' },
    },
    glass_smithing = {
        book = records.books.glassSmithing,
        hiddenPassword = 'requiem_glass_smithing',
        learnedMessageKey = 'learnedGlassSmithing',
        displayNameKey = 'SmithingRecipeBookGlassName',
        tokens = { 'glass', 'стекл' },
    },
    ebony_smithing = {
        book = records.books.ebonySmithing,
        hiddenPassword = 'requiem_ebony_smithing',
        learnedMessageKey = 'learnedEbonySmithing',
        displayNameKey = 'SmithingRecipeBookEbonyName',
        tokens = { 'ebony', 'эбон' },
    },
    stalhrim_smithing = {
        book = records.books.stalhrimSmithing,
        hiddenPassword = 'requiem_stalhrim_smithing',
        learnedMessageKey = 'learnedStalhrimSmithing',
        displayNameKey = 'SmithingRecipeBookStalhrimName',
        tokens = { 'stalhrim', 'stahrim', 'сталгрим', 'сталрим' },
    },
    daedric_smithing = {
        book = records.books.daedricSmithing,
        hiddenPassword = 'requiem_daedric_smithing',
        learnedMessageKey = 'learnedDaedricSmithing',
        displayNameKey = 'SmithingRecipeBookDaedricName',
        tokens = { 'daedric', 'daedra', 'даэдр' },
    },

    -- Specialized recipe books are independent from technical smithing perks.
    -- Dreugh and Indoril recipes are now assigned to their own knowledge keys.
    dreugh_crafting = {
        book = records.books.dreughCrafting,
        hiddenPassword = 'requiem_dreugh_crafting',
        learnedMessageKey = 'learnedDreughCrafting',
        displayNameKey = 'SmithingRecipeBookDreughName',
        tokens = { 'dreugh', 'дреуг' },
    },
    indoril_crafting = {
        book = records.books.indorilCrafting,
        hiddenPassword = 'requiem_indoril_crafting',
        learnedMessageKey = 'learnedIndorilCrafting',
        displayNameKey = 'SmithingRecipeBookIndorilName',
        tokens = { 'indoril', 'ordinator', 'индори', 'ординатор' },
    },
    bear_armor = {
        book = records.books.bearArmor,
        hiddenPassword = 'requiem_bear_armor',
        learnedMessageKey = 'learnedBearArmor',
        displayNameKey = 'SmithingRecipeBookBearName',
        tokens = { 'bear armor', 'bear', 'медвеж' },
    },
    wolf_armor = {
        book = records.books.wolfArmor,
        hiddenPassword = 'requiem_wolf_armor',
        learnedMessageKey = 'learnedWolfArmor',
        displayNameKey = 'SmithingRecipeBookWolfName',
        tokens = { 'wolf armor', 'wolf', 'волч' },
    },
    snow_bear_armor = {
        book = records.books.snowBearArmor,
        hiddenPassword = 'requiem_snow_bear_armor',
        learnedMessageKey = 'learnedSnowBearArmor',
        displayNameKey = 'SmithingRecipeBookSnowBearName',
        tokens = { 'snow bear', 'snowbear', 'снежн', 'медвед' },
    },
    snow_wolf_armor = {
        book = records.books.snowWolfArmor,
        hiddenPassword = 'requiem_snow_wolf_armor',
        learnedMessageKey = 'learnedSnowWolfArmor',
        displayNameKey = 'SmithingRecipeBookSnowWolfName',
        tokens = { 'snow wolf', 'snowwolf', 'снежн', 'волк' },
    },
}

for _, def in pairs(defs) do
    def.recipes = {}
    def.recipeIds = {}
end

for _, r in ipairs(recipeData.smithing or {}) do
    local def = defs[r.knowledge]
    if def then
        def.recipeIds[#def.recipeIds + 1] = r.result
        def.recipes[#def.recipes + 1] = {
            id = r.result,
            perkKey = r.perkKey,
        }
    end
end

local bookToKnowledge = {}
for knowledgeId, def in pairs(defs) do
    if def.book then bookToKnowledge[string.lower(def.book)] = knowledgeId end
end

-- Legacy dev IDs accepted so old test saves continue to teach the same recipes.
local legacyBookIds = {
    ['req_book_basic_smithing'] = 'basic_smithing',
    ['req_book_chitin_crafting'] = 'chitin_crafting',
    ['req_book_bonemold_crafting'] = 'bonemold_crafting',
    ['req_book_dwemer_metallurgy'] = 'dwemer_metallurgy',
    ['req_book_orcish_smithing'] = 'orcish_smithing',
    ['req_book_adamantium_smithing'] = 'adamantium_smithing',
    ['req_book_glass_smithing'] = 'glass_smithing',
    ['req_book_ebony_smithing'] = 'ebony_smithing',
    ['req_book_daedric_smithing'] = 'daedric_smithing',
}

local function lower(value)
    return string.lower(tostring(value or ''))
end

local function containsAny(text, tokens)
    for _, token in ipairs(tokens or {}) do
        if token ~= '' and string.find(text, token, 1, true) then return true end
    end
    return false
end

local function identifyBook(book)
    if not book then return nil end
    local recordId = lower(book.recordId)
    local exact = bookToKnowledge[recordId] or legacyBookIds[recordId]
    if exact then return exact end

    local name = ''
    local ok, record = pcall(types.Book.record, book)
    if ok and record then name = lower(record.name) end
    local haystack = recordId .. ' ' .. name
    local looksLikeOurBook = string.find(recordId, 'rq_book_', 1, true)
        or string.find(recordId, 'req_book_', 1, true)
        or string.find(recordId, 'smith', 1, true)
        or string.find(recordId, 'craftbook', 1, true)
    if not looksLikeOurBook then return nil end

    -- Prefer the most specific recipe books before the basic fallback.
    local order = {
        'snow_bear_armor', 'snow_wolf_armor', 'bear_armor', 'wolf_armor',
        'indoril_crafting', 'dreugh_crafting', 'stalhrim_smithing',
        'daedric_smithing', 'ebony_smithing', 'glass_smithing',
        'adamantium_smithing', 'orcish_smithing', 'dwemer_metallurgy',
        'bonemold_crafting', 'chitin_crafting', 'basic_smithing',
    }
    for _, knowledgeId in ipairs(order) do
        local def = defs[knowledgeId]
        if def and containsAny(haystack, def.tokens) then return knowledgeId end
    end
    return nil
end

return {
    definitions = defs,
    bookToKnowledge = bookToKnowledge,
    identifyBook = identifyBook,
}
