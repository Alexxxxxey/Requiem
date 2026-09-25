-- Morrowind Requiem v0.95h startup audit: Crafting catalogue cleanup + Smithing tree + Adamantium no-perk policy.
print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local recipes = require('scripts.Requiem.crafting_recipe_data').smithing or {}
local smithing = require('scripts.Requiem.smithing_perk_common')
local craftingBalance = require('scripts.Requiem.crafting_balance')
local upgradeRules = require('scripts.Requiem.smithing_upgrade_rules')

local completionCategories = 0
local dwemerCrossbows = 0
local categories = {}
for _, recipe in ipairs(recipes) do
    local category = tostring(recipe.category or '')
    categories[category] = true
    if string.find(string.lower(category), 'completion', 1, true) then
        completionCategories = completionCategories + 1
    end
    local result = string.lower(tostring(recipe.result or ''))
    if recipe.material == 'dwemer'
        and (string.find(result, 'crossbow', 1, true) or string.find(result, 'arbalest', 1, true)) then
        dwemerCrossbows = dwemerCrossbows + 1
    end
end

local expectedParents = {
    ['requiem.smithing.chitin'] = 'requiem.smithing.basic',
    ['requiem.smithing.glass'] = 'requiem.smithing.chitin',
    ['requiem.smithing.bonemold'] = 'requiem.smithing.basic',
    ['requiem.smithing.orcish'] = 'requiem.smithing.bonemold',
    ['requiem.smithing.dwemer'] = 'requiem.smithing.basic',
    ['requiem.smithing.ebony'] = 'requiem.smithing.dwemer',
    ['requiem.smithing.daedric'] = 'requiem.smithing.ebony',
}

local badParents = 0
for perkId, parent in pairs(expectedParents) do
    local group = smithing.byPerkId[perkId]
    if not group or not group.ui or group.ui.parent ~= parent then
        badParents = badParents + 1
    end
end

local adamantiumRecipes = 0
local adamantiumLevels = {}
local badAdamantiumRequirement = 0
for _, recipe in ipairs(recipes) do
    if recipe.material == 'adamantium' then
        adamantiumRecipes = adamantiumRecipes + 1
        local base = tonumber((craftingBalance.armorer.materialBase or {}).adamantium) or -1
        local add = tonumber((craftingBalance.armorer.difficulty or {})[recipe.complexity]) or -999
        local actual = tonumber(recipe.armorerRequirement) or (base + add)
        adamantiumLevels[actual] = true
        local expected = recipe.complexity == 'complex' and 85 or (recipe.complexity == 'normal' and 80 or 75)
        if actual ~= expected then badAdamantiumRequirement = badAdamantiumRequirement + 1 end
    end
end
local hasAdamantiumPerk = smithing.byPerkId['requiem.smithing.adamantium'] ~= nil
local adamantiumTemperingPerk = (((upgradeRules.materials or {}).adamantium or {}).perkId)
local adamantiumLevelsOk = adamantiumLevels[75] and adamantiumLevels[80] and adamantiumLevels[85]

local categoryCount = 0
for _ in pairs(categories) do categoryCount = categoryCount + 1 end
local ok = completionCategories == 0 and dwemerCrossbows == 1 and badParents == 0
    and not hasAdamantiumPerk and adamantiumRecipes > 0 and badAdamantiumRequirement == 0
    and adamantiumLevelsOk and adamantiumTemperingPerk == 'requiem.smithing.basic'
if requiemDebugEnabled() then print(string.format(
    '[Requiem:CraftingCleanupTest] READY|v0.95h|recipes=%d|categories=%d|completion=%d|dwemerCrossbows=%d|badPerkParents=%d|adamantiumRecipes=%d|adamantiumPerk=%s|adamantiumSkill=75/80/85|adamantiumTemperPerk=%s|status=%s',
    #recipes, categoryCount, completionCategories, dwemerCrossbows, badParents,
    adamantiumRecipes, tostring(hasAdamantiumPerk), tostring(adamantiumTemperingPerk), ok and 'OK' or 'FAIL'
)) end
