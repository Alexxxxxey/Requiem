-- Morrowind Requiem v0.96z81cq
-- Recipe visibility = learned recipe knowledge AND technical perk capability.
-- Books and perks are intentionally independent axes.

local I = require('openmw.interfaces')
local knowledgeDefs = require('scripts.Requiem.crafting_knowledge').definitions

local M = {}

local installed = false
local recipeCount = 0
local lastError = nil

local knowledgeOrder = {
    'basic_smithing', 'chitin_crafting', 'dreugh_crafting', 'bonemold_crafting',
    'indoril_crafting', 'dwemer_metallurgy', 'orcish_smithing',
    'adamantium_smithing', 'glass_smithing', 'ebony_smithing',
    'stalhrim_smithing', 'daedric_smithing',
}

local function rebuildCount()
    recipeCount = 0
    for _, knowledge in ipairs(knowledgeOrder) do
        local def = knowledgeDefs[knowledge]
        recipeCount = recipeCount + #(def and def.recipes or {})
    end
end
rebuildCount()

function M.install()
    if installed then return true, recipeCount, lastError end
    local cf = I.CraftingFramework
    if not cf then
        lastError = 'CraftingFramework interface unavailable'
        return false, 0, lastError
    end
    if type(cf.discoverRecipe) ~= 'function' or type(cf.forgetRecipe) ~= 'function' then
        lastError = 'CraftingFramework discoverRecipe/forgetRecipe unavailable'
        return false, 0, lastError
    end
    if recipeCount <= 0 then
        lastError = 'integrated Requiem smithing catalogue is empty'
        return false, 0, lastError
    end
    installed = true
    lastError = nil
    return true, recipeCount, nil
end

local function callBoth(cfFn, recipeId, password)
    pcall(cfFn, recipeId, password)
    pcall(cfFn, '!' .. recipeId, password)
end

local function recipeUnlocked(rule, learned, activeByPerk)
    return learned == true and rule and activeByPerk[tostring(rule.perkKey or '')] == true
end

function M.syncKnowledge(knowledge, activeByPerk, learnedByKnowledge)
    local ok = M.install()
    if not ok then return 0 end
    local def = knowledgeDefs[knowledge]
    if not def then return 0 end

    local learned = type(learnedByKnowledge) == 'table' and learnedByKnowledge[knowledge] == true
    local cf = I.CraftingFramework
    local count = 0
    for _, rule in ipairs(def.recipes or {}) do
        local fn = recipeUnlocked(rule, learned, activeByPerk or {}) and cf.discoverRecipe or cf.forgetRecipe
        callBoth(fn, rule.id, def.hiddenPassword)
        count = count + 1
    end
    return count
end

function M.syncAll(activeByPerk, learnedByKnowledge)
    local ok = M.install()
    if not ok then return 0 end
    local total = 0
    for _, knowledge in ipairs(knowledgeOrder) do
        total = total + M.syncKnowledge(knowledge, activeByPerk or {}, learnedByKnowledge or {})
    end
    return total
end

function M.counts()
    local out = {}
    for _, knowledge in ipairs(knowledgeOrder) do
        out[knowledge] = #(knowledgeDefs[knowledge] and knowledgeDefs[knowledge].recipes or {})
    end
    return out, recipeCount, lastError
end

return M
