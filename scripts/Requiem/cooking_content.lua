---@omw-context load
-- Morrowind Requiem v0.96z81bg — cooked-food record registration.
-- Cooked food remains INGR for compatibility and deliberately inherits the raw
-- source's native effect array. RequiemFoodUsage suppresses those legacy effects
-- at runtime and uses them only to keep normal inventory Use/tooltip routing.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local content = require('openmw.content')
local data = require('scripts.Requiem.cooking_data')

local L = core.l10n('Requiem')
local TAG = '[Requiem:CookingContent] '

local function sourceId(recipe)
    local first = recipe and recipe.ingredients and recipe.ingredients[1]
    return first and first.recordId or nil
end

local function onContentFilesLoaded()
    local created, existing, missing, failed = 0, 0, 0, 0
    for _, recipe in ipairs(data.recipes or {}) do
        if recipe.createResult == false then
            if content.ingredients.records[recipe.resultId] then existing = existing + 1 else missing = missing + 1 end
        else
        local templateId = sourceId(recipe)
        local source = templateId and content.ingredients.records[templateId] or nil
        if not source then
            missing = missing + 1
            if requiemDebugEnabled() then print(string.format('%sMISSING TEMPLATE | ingredient=%s | result=%s', TAG, tostring(templateId), tostring(recipe.resultId))) end
        else
            local ok, err = pcall(function()
                content.ingredients.records[recipe.resultId] = {
                    template = source,
                    name = L(recipe.resultNameKey),
                    -- DO NOT clear effects here. Ingredient records need a real
                    -- effect array so OpenMW routes normal Use through ItemUsage.
                }
            end)
            if ok then created = created + 1 else
                failed = failed + 1
                if requiemDebugEnabled() then print(string.format('%sCREATE FAILED | result=%s | %s', TAG, tostring(recipe.resultId), tostring(err))) end
            end
        end
        end
    end
    if requiemDebugEnabled() then print(string.format('%sv0.96z81bl READY | cookedRecords=%d | existingDishRecords=%d | missing=%d | failed=%d | sameModels=true | nativeUseRoutingPreserved=true', TAG, created, existing, missing, failed)) end
end

return { engineHandlers = { onContentFilesLoaded = onContentFilesLoaded } }
