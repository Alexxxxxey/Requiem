-- Morrowind Requiem v0.60
-- Canonical ingredient metadata + explicit gameplay classification resolver.

local catalog = require('scripts.Requiem.ingredient_catalog')
local classification = require('scripts.Requiem.ingredient_classification_catalog')

local M = {}

local function lower(value)
    return string.lower(tostring(value or ''))
end

local function recordId(value)
    if type(value) == 'string' then return lower(value) end
    if value == nil then return '' end

    -- GameObject.id identifies the concrete runtime object.  Classification is
    -- record-based, so recordId MUST win whenever it is available.
    local ok, id = pcall(function() return value.recordId end)
    if ok and id ~= nil and tostring(id) ~= '' then return lower(id) end

    -- Fallback for record-like tables that expose only `id`. Never preferred
    -- for GameObjects because their `id` is not the ESM record id.
    ok, id = pcall(function() return value.id end)
    if ok and id ~= nil then return lower(id) end

    return ''
end

function M.getEntry(value)
    local id = recordId(value)
    if id == '' then return nil end
    return catalog.items[id]
end

function M.isKnown(value)
    return M.getEntry(value) ~= nil
end

function M.sourceInfo(value)
    local entry = M.getEntry(value)
    if not entry then return nil end
    return {
        source = entry.source,
        sourceGroup = entry.sourceGroup,
        seenIn = entry.seenIn,
    }
end

function M.classification(value)
    local id = recordId(value)
    if id == '' then return nil end
    return classification.items[id]
end

function M.category(value)
    local entry = M.classification(value)
    return entry and entry.category or nil
end

function M.isNonAlchemy(value)
    return M.classification(value) ~= nil
end

function M.isFood(value)
    return M.category(value) == 'food'
end

function M.isGemstone(value)
    return M.category(value) == 'gemstone'
end

function M.isSmithingResource(value)
    return M.category(value) == 'smithingResource'
end

function M.isCraftingResource(value)
    return M.category(value) == 'craftingResource'
end

function M.isMiscRouted(value)
    local category = M.category(value)
    return category == 'gemstone'
        or category == 'smithingResource'
        or category == 'craftingResource'
end

function M.resourceCategory(value)
    return require('scripts.Requiem.resource_categories')[recordId(value)]
end

-- Same curated matrix used by the alchemy UI, not engine INGR alone.
function M.isAlchemyIngredient(value)
    return not M.isNonAlchemy(value) and require('scripts.Requiem.alchemy_mvp_data').get(recordId(value)) ~= nil
end

M.catalog = catalog
M.classificationCatalog = classification

return M
