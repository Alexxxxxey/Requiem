---@omw-context global
-- Helper of the cumulative starter. Saved item grants are never replenished.
local world = require('openmw.world')
local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')
local cfg = balance.alchemyMvp
local catalog = require('scripts.Requiem.potion_catalog')
local effects = require('scripts.Requiem.alchemy_mvp_effects')
local gemPowders = require('scripts.Requiem.gem_powder_catalog')
local provisioned = {}
local craftingProvisioned = {}
local M = {}

function M.setup(player)
    local test = cfg.catalogTestBootstrap or {}
    local crafting = cfg.craftingTestBootstrap or {}
    local gems = cfg.gemPowderTestBootstrap or {}
    local consumables = cfg.consumableTestBootstrap or {}
    if cfg.enabled ~= true or (test.enabled ~= true and crafting.enabled ~= true
        and gems.enabled ~= true and consumables.enabled ~= true) then return end
    if not player or not player:isValid() then return end
    local inventory = types.Actor.inventory(player)
    local function grant(id, desiredCount, receipts)
        if not receipts[id] then
            local count = math.max(0, math.floor(tonumber(desiredCount) or 0))
            local missing = count - inventory:countOf(id)
            if missing > 0 then world.createObject(id, missing):moveInto(inventory) end
            -- moveInto may be queued: this receipt prevents another setup
            -- from observing stale counts and enqueueing the same grant.
            receipts[id] = true
        end
    end
    if test.enabled == true then
        local keys = {}
        for key in pairs(catalog.lines) do
            if effects.isSupported(key) and not effects.isPoison(key) then keys[#keys + 1] = key end
        end
        table.sort(keys)
        for _, key in ipairs(keys) do
            for _, tier in ipairs(catalog.tiers(key)) do
                grant(catalog.recordId(key, tier), test.count, provisioned)
            end
        end
    end
    if consumables.enabled == true then
        local selected = {}
        for id in pairs(balance.alcohol.drinks) do selected[id] = true end
        for _, id in ipairs(consumables.itemIds or {}) do selected[id] = true end
        local ids = {}
        for id in pairs(selected) do ids[#ids + 1] = id end
        table.sort(ids)
        for _, id in ipairs(ids) do
            local ok, record = pcall(types.Potion.record, id)
            if ok and record then grant(id, consumables.count, provisioned) end
        end
    end
    if crafting.enabled == true then
        for _, id in ipairs(crafting.apparatusIds or {}) do
            grant(id, crafting.apparatusCount, craftingProvisioned)
        end
        for _, id in ipairs(crafting.ingredientIds or {}) do
            grant(id, crafting.ingredientCount, craftingProvisioned)
        end
    end
    if gems.enabled == true then
        for _, powder in ipairs(gemPowders.powders) do
            local inputOk, input = pcall(types.Ingredient.record, powder.inputId)
            local outputOk, output = pcall(types.Ingredient.record, powder.resultId)
            -- Missing gemstone inputs have no matching powder record. Do not
            -- abort other grants or record an unavailable pair as provisioned.
            if inputOk and input and outputOk and output then
                grant(powder.inputId, gems.gemCount, craftingProvisioned)
                grant(powder.resultId, gems.powderCount, craftingProvisioned)
                local fineOk, fine = pcall(types.Ingredient.record, powder.flawlessId)
                if fineOk and fine then grant(powder.flawlessId, gems.flawlessCount, craftingProvisioned) end
            end
        end
    end
end

local function copyGrants(receipts)
    local grants = {}
    for id, granted in pairs(receipts) do grants[id] = granted end
    return grants
end

function M.save()
    return {provisioned = copyGrants(provisioned), craftingProvisioned = copyGrants(craftingProvisioned)}
end

local function loadGrants(grants)
    local receipts = {}
    if type(grants) == 'table' then
        for id, granted in pairs(grants) do
            if granted == true then receipts[id] = true end
        end
    end
    return receipts
end

function M.load(data)
    provisioned = loadGrants(type(data) == 'table' and data.provisioned)
    craftingProvisioned = loadGrants(type(data) == 'table' and data.craftingProvisioned)
end

function M.newGame() provisioned = {}; craftingProvisioned = {} end
return M
