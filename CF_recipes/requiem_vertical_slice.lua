-- v0.96z80zy: recipe file must stay GLOBAL-safe; player-only tooltip integration is registered by smithing_upgrade.lua.
local I = require('openmw.interfaces')
local balance = require('scripts.Requiem.crafting_balance')
local records = require('scripts.Requiem.crafting_records')
local recipeData = require('scripts.Requiem.crafting_recipe_data')
local knowledge = require('scripts.Requiem.crafting_knowledge')
if I.CraftingFramework and I.CraftingFramework.registerProfession then
    I.CraftingFramework.registerProfession {
        name = 'Requiem Smelting',
        skillId = 'armorer',
        hidden = true,
        solo = true,
        priority = 100,
    }
    I.CraftingFramework.registerProfession {
        name = 'Requiem Smithing',
        skillId = 'armorer',
        hidden = true,
        solo = true,
        priority = 101,
    }
end

-- v0.65: Requiem core owns Smithing XP end-to-end. Crafting Framework
-- only provides recipes/UI; no recipe-local XP modifier is registered here.
local M = records.materials
local recipes = {}

local function addRecipe(r)
    recipes[#recipes + 1] = r
end

local function smelt(resultId, ingredients, order, count, craftingTime)
    addRecipe {
        id = '!' .. resultId,
        craftingCategory = string.format('{%d}Smelting', order or 1),
        level = 1, -- CF rejects level < 1; effectively ungated for normal characters.
        skill = 'armorer',
        profession = 'Requiem Smelting',
        ingredients = ingredients,
        count = count or 1,
        craftingSound = 'forging',
        craftingTime = craftingTime or 4,
        experience = 0,
        userData = { requiemSmelting = true },
    }
end

-- Resource processing has no knowledge/perk requirement and grants no Smithing XP.
smelt(M.ironIngot,       {{ id = M.ironOre,       count = 2 }}, 1)
smelt(M.silverIngot,     {{ id = M.silverOre,     count = 2 }}, 2)
smelt(M.goldIngot,       {{ id = M.goldOre,       count = 2 }}, 3)
smelt(M.orichalcumIngot, {{ id = M.orichalcumOre, count = 2 }}, 4)
smelt(M.adamantiumIngot, {{ id = M.adamantiumOre, count = 2 }}, 5)
smelt(M.ebonyIngot,      {{ id = M.rawEbony,      count = 2 }}, 6)
smelt(M.steelIngot, {
    { id = M.ironIngot, count = 1 },
    { id = M.coal,      count = 1 },
}, 7)
smelt(M.dwarvenIngot, {{ id = M.dwemerScrap, count = 1 }}, 8)
smelt(M.dwarvenIngot, {{ id = M.dwemerCog,   count = 1 }}, 8, 5, 8)
smelt(M.copperIngot, {{ id = M.copperOre, count = 2 }}, 10)
-- Raw Glass is intentionally a direct crafting material and is not smelted.
-- Share the native catalog's enabled gem recipes and configured batch yield.
for index, recipe in ipairs(require('scripts.Requiem.crafting_recipe_catalog').smelting) do
    if recipe.operation == 'gemGrinding' then
        local ingredients = {}
        for _, ingredient in ipairs(recipe.ingredients) do
            ingredients[#ingredients+1] = { id=ingredient.recordId, count=ingredient.count }
        end
        smelt(recipe.resultId, ingredients, index, recipe.resultCount, recipe.craftingTime)
    end
end

local function smith(meta)
    local base = assert(balance.armorer.materialBase[meta.material], 'Missing material base: ' .. tostring(meta.material))
    local complexityAdd = assert(balance.armorer.difficulty[meta.complexity], 'Missing complexity: ' .. tostring(meta.complexity))
    local knowledgeDef = assert(knowledge.definitions[meta.knowledge], 'Missing knowledge: ' .. tostring(meta.knowledge))

    local ingredients = {}
    for _, ingredient in ipairs(meta.ingredients or {}) do
        local recordId = assert(M[ingredient.key], 'Missing material key: ' .. tostring(ingredient.key))
        assert(ingredient.count and ingredient.count > 0, 'Bad ingredient count for ' .. tostring(meta.result))
        ingredients[#ingredients + 1] = { id = recordId, count = ingredient.count }
    end
    assert(#ingredients > 0, 'No ingredients for ' .. tostring(meta.result))


    addRecipe {
        id = '!' .. meta.result,
        craftingCategory = meta.category,
        level = meta.armorerRequirement or (base + complexityAdd),
        skill = 'armorer',
        profession = 'Requiem Smithing',
        ingredients = ingredients,
        hidden = knowledgeDef.hiddenPassword,
        craftingSound = 'forging',
        craftingTime = meta.ammunition and balance.ammunition.craftingTime
            or (meta.complexity == 'complex' and 10 or (meta.complexity == 'normal' and 7 or 5)),
        count = meta.ammunition and balance.ammunition.batchSize or 1,
        experience = 0,
        userData = {
            requiemKnowledge = meta.knowledge,
            requiemSmithingPerkKey = meta.perkKey,
            requiemAmmunition = meta.ammunition == true,
            -- Requiem core uses this metadata for the authoritative XP breakdown.
            requiemSmithingMaterial = meta.material,
            requiemSmithingComplexity = meta.complexity == 'normal' and 'ordinary' or meta.complexity,
        },
    }
end

for _, meta in ipairs(recipeData.smithing) do
    smith(meta)
end

return recipes
