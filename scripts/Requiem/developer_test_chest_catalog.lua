-- Morrowind Requiem v0.96z81df
-- Developer test-chest catalog.
-- Equipment scope mirrors the material audit policy:
--   * all real equipment from Morrowind/Tribunal/Bloodmoon
--   * external OAAB/Tamriel Data only when explicitly supported by the
--     human-curated equipment_set_manifest.
-- Consumables use only Requiem-owned authoritative catalogs.

local equipmentCatalog = require('scripts.Requiem.equipment_catalog')
local equipmentManifest = require('scripts.Requiem.equipment_set_manifest')
local foodData = require('scripts.Requiem.food_effects_data')
local cookingData = require('scripts.Requiem.cooking_data')
local potionCatalog = require('scripts.Requiem.potion_catalog')
local balance = require('scripts.Requiem.balance_config')

local M = {}

local function lower(v) return string.lower(tostring(v or '')) end

local BASE_SOURCES = {
    ['morrowind.esm'] = true,
    ['tribunal.esm'] = true,
    ['bloodmoon.esm'] = true,
}

local function isTechnicalEquipment(id)
    id = lower(id)
    if id:match('^vfx_') then return true end
    if id:match('^centurion_projectile_') then return true end
    if id == 'magic_bolt' or id == 'shield_bolt' or id == 'shock_bolt' then return true end
    if id == 'false_sunder' or id == 'sunder_fake' then return true end
    return false
end

local targets = {}
local targetById = {}

local function add(id, count, category)
    id = lower(id)
    count = math.max(1, math.floor(tonumber(count) or 1))
    if id == '' then return end
    local existing = targetById[id]
    if existing then
        if count > existing.count then existing.count = count end
        return
    end
    local row = { id = id, count = count, category = category }
    targetById[id] = row
    targets[#targets + 1] = row
end

local eqCount = math.max(1, math.floor(tonumber(((balance.developerTestChest or {}).equipmentCount)) or 1))
local consumableCount = math.max(1, math.floor(tonumber(((balance.developerTestChest or {}).consumableCount)) or 5))
local manifestItems = equipmentManifest.items or {}

for id, row in pairs(equipmentCatalog.items or {}) do
    local kind = row and row.kind
    if (kind == 'weapon' or kind == 'armor') and not isTechnicalEquipment(id) then
        local source = lower(row.source)
        local manifestRow = manifestItems[lower(id)] or manifestItems[id]
        local inScope = BASE_SOURCES[source] == true
            or (manifestRow and manifestRow.supported == true)
        if inScope then add(id, eqCount, 'equipment') end
    end
end

-- Directly edible Requiem food. This list deliberately contains only foods
-- that have an explicit nutrient/effect profile in the current system.
for id in pairs(foodData.items or {}) do
    add(id, consumableCount, 'food')
end

-- Keep every cooking result available even if a future recipe result is not
-- yet duplicated in food_effects_data.
for _, recipe in ipairs(cookingData.recipes or {}) do
    if recipe and recipe.resultId then add(recipe.resultId, consumableCount, 'food') end
end

-- All nine drinks explicitly owned by the Requiem intoxication system.
for id in pairs((((balance.alcohol or {}).drinks) or {})) do
    add(id, consumableCount, 'alcohol')
end

-- Ordinary Requiem potion lines. Unique/quest potions and alcohol are excluded
-- by potion_catalog.lua itself.
for _, line in pairs(potionCatalog.lines or {}) do
    for _, id in pairs((line and line.records) or {}) do
        add(id, consumableCount, 'potion')
    end
end

local categoryCounts = {}
for _, row in ipairs(targets) do
    categoryCounts[row.category] = (categoryCounts[row.category] or 0) + 1
end

table.sort(targets, function(a, b)
    if a.category ~= b.category then return tostring(a.category) < tostring(b.category) end
    return a.id < b.id
end)

M.targets = targets
M.counts = categoryCounts
M.isTechnicalEquipment = isTechnicalEquipment

return M
