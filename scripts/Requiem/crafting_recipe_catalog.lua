-- Morrowind Requiem v0.96z80zl
-- Runtime-independent declarative smithing catalogue.
-- Crafting Framework may consume this data through its adapter, but Requiem's
-- own UI/runtime does not depend on Crafting Framework.

local balance = require('scripts.Requiem.crafting_balance')
local records = require('scripts.Requiem.crafting_records')
local recipeData = require('scripts.Requiem.crafting_recipe_data')

local M = records.materials

local function ing(key, count)
    return { key=key, recordId=assert(M[key], 'Missing material key: '..tostring(key)), count=count }
end

local function smithingRecipes()
    local out = {}
    for i, meta in ipairs(recipeData.smithing or {}) do
        local ingredients = {}
        for _, req in ipairs(meta.ingredients or {}) do
            ingredients[#ingredients+1] = ing(req.key, req.count)
        end
        local base = assert(balance.armorer.materialBase[meta.material], 'Missing material base: '..tostring(meta.material))
        local difficulty = assert(balance.armorer.difficulty[meta.complexity], 'Missing complexity: '..tostring(meta.complexity))
        out[#out+1] = {
            key='smith|'..tostring(meta.result),
            profession='smithing', resultId=meta.result,
            resultCount=meta.ammunition and balance.ammunition.batchSize or 1,
            material=meta.material, complexity=meta.complexity,
            category=meta.category, knowledge=meta.knowledge, perkKey=meta.perkKey,
            skillRequirement=meta.armorerRequirement or (base + difficulty),
            ingredients=ingredients,
            craftingTime=meta.ammunition and balance.ammunition.craftingTime
                or (meta.complexity == 'complex' and 10 or (meta.complexity == 'normal' and 7 or 5)),
        }
    end
    return out
end

local function smeltingRecipes()
    local out = {}
    local function add(key, resultId, material, ingredients, count, time)
        out[#out+1] = {
            key='smelt|'..key, profession='smelting', resultId=resultId,
            resultCount=count or 1, material=material, complexity='simple',
            category='smelting', knowledge=nil, skillRequirement=0,
            ingredients=ingredients, craftingTime=time or 4,
        }
    end
    add('iron', M.ironIngot, 'iron', {ing('ironOre',2)})
    add('copper', M.copperIngot, 'copper', {ing('copperOre',2)})
    add('silver', M.silverIngot, 'silver', {ing('silverOre',2)})
    add('gold', M.goldIngot, 'gold', {ing('goldOre',2)})
    add('orichalcum', M.orichalcumIngot, 'orcish', {ing('orichalcumOre',2)})
    add('adamantium', M.adamantiumIngot, 'adamantium', {ing('adamantiumOre',2)})
    add('ebony', M.ebonyIngot, 'ebony', {ing('rawEbony',2)})
    add('steel', M.steelIngot, 'steel', {ing('ironIngot',1), ing('coal',1)})
    add('dwemer_scrap', M.dwarvenIngot, 'dwemer', {ing('dwemerScrap',1)})
    add('dwemer_cog', M.dwarvenIngot, 'dwemer', {ing('dwemerCog',1)}, 5, 8)
    local powderCfg = balance.gemPowders or {}
    if powderCfg.enabled == true then
        local powders = require('scripts.Requiem.gem_powder_catalog').powders
        local yield = math.max(1, math.floor(assert(tonumber(powderCfg.yield), 'Missing gem powder yield')))
        local time = assert(tonumber(powderCfg.craftingTime), 'Missing gem grinding time')
        for _, powder in ipairs(powders or {}) do
            add('powder|'..powder.key, powder.resultId, 'gemstone', {
                { recordId=powder.inputId, count=1 },
            }, yield, time)
            out[#out].operation = 'gemGrinding'
            add('powder|'..powder.key..'|flawless', powder.resultId, 'gemstone', {
                { recordId=powder.flawlessId, count=1 },
            }, yield, time)
            out[#out].operation = 'gemGrinding'
            out[#out].flawlessInput = powder.flawlessId
        end
    end
    return out
end

return {
    smithing = smithingRecipes(),
    smelting = smeltingRecipes(),
}
