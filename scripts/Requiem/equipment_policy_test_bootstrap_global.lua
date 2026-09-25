-- Morrowind Requiem v0.95d EQUIPMENT LINEUP AUDIT bootstrap
-- Automatic startup validation/setup for the supported equipment pass.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local types = require('openmw.types')
local world = require('openmw.world')
local manifest = require('scripts.Requiem.equipment_set_manifest')
local catalog = require('scripts.Requiem.equipment_catalog')
local recipeData = require('scripts.Requiem.crafting_recipe_data')
local records = require('scripts.Requiem.crafting_records')

local Actor = types.Actor
local Weapon = types.Weapon
local Armor = types.Armor
local TAG = '[Requiem:EquipmentPolicyTest]'

local function lower(value)
    return string.lower(tostring(value or ''))
end

local function recordExists(id, kind)
    local ok, record
    if kind == 'weapon' then
        ok, record = pcall(Weapon.record, id)
    elseif kind == 'armor' then
        ok, record = pcall(Armor.record, id)
    else
        return false
    end
    return ok and record ~= nil
end

local function ensureCount(inventory, recordId, target)
    recordId = lower(recordId)
    target = math.max(1, math.floor(tonumber(target) or 1))
    if recordId == '' then return false, 'empty-id' end

    local current = inventory:countOf(recordId)
    if current >= target then return true, 'present' end

    local ok, err = pcall(function()
        world.createObject(recordId, target - current):moveInto(inventory)
    end)
    if not ok then return false, tostring(err) end
    return true, 'added'
end

local function auditPolicy()
    local selected, craftable, upgradeable = 0, 0, 0
    local missingRecord, missingCatalog, badFields, badSource = 0, 0, 0, 0
    local recipeCounts = {}

    for _, recipe in ipairs(recipeData.smithing or {}) do
        local id = lower(recipe.result)
        recipeCounts[id] = (recipeCounts[id] or 0) + 1
    end

    for id, policy in pairs(manifest.items or {}) do
        selected = selected + 1
        if policy.craftable == true then craftable = craftable + 1 end
        if policy.upgradeable == true then upgradeable = upgradeable + 1 end

        if policy.supported ~= true or not policy.material or policy.upgradeable == nil
            or policy.craftable == nil or not policy.kind or not policy.family then
            badFields = badFields + 1
            if requiemDebugEnabled() then print(string.format('%s BAD_FIELDS|id=%s', TAG, tostring(id))) end
        end

        local cat = (catalog.items or {})[id]
        if not cat then
            missingCatalog = missingCatalog + 1
            if requiemDebugEnabled() then print(string.format('%s MISSING_CATALOG|id=%s', TAG, tostring(id))) end
        else
            local sourceGroup = lower(cat.sourceGroup)
            if sourceGroup ~= 'base' and sourceGroup ~= 'oaab' and sourceGroup ~= 'td' then
                badSource = badSource + 1
                if requiemDebugEnabled() then print(string.format('%s BAD_SOURCE|id=%s|source=%s|sourceGroup=%s',
                    TAG, tostring(id), tostring(cat.source), tostring(cat.sourceGroup))) end
            end
        end

        if not recordExists(id, policy.kind) then
            missingRecord = missingRecord + 1
            if requiemDebugEnabled() then print(string.format('%s MISSING_RECORD|id=%s|kind=%s', TAG, tostring(id), tostring(policy.kind))) end
        end

        local recipes = recipeCounts[id] or 0
        if policy.craftable == true and recipes ~= 1 then
            if requiemDebugEnabled() then print(string.format('%s BAD_RECIPE_COUNT|id=%s|craftable=true|count=%d', TAG, tostring(id), recipes)) end
        elseif policy.craftable == false and recipes ~= 0 then
            if requiemDebugEnabled() then print(string.format('%s BAD_RECIPE_COUNT|id=%s|craftable=false|count=%d', TAG, tostring(id), recipes)) end
        end
    end

    if requiemDebugEnabled() then print(string.format(
        '%s AUDIT|selected=%d|craftable=%d|upgradeable=%d|missingRecord=%d|missingCatalog=%d|badFields=%d|badSource=%d|sourcePolicy=BASE_OAAB_TD_ONLY',
        TAG, selected, craftable, upgradeable, missingRecord, missingCatalog, badFields, badSource
    )) end
end

local function setupPlayer(player)
    local inventory = player and Actor.inventory(player)
    if not inventory then
        if requiemDebugEnabled() then print(TAG .. ' SETUP_FAILED|no_inventory') end
        return
    end

    local samples = {
        { 'steel longsword', 1 },           -- craftable + upgradeable
        { 'steel_cuirass_ancient', 1 },     -- upgradeable, NOT craftable
        { 'iron arrow', 25 },                -- craftable, NOT upgradeable
        { 'ab_w_chitinlongbow', 1 },         -- OAAB selected dependency record
        { 't_orc_regular_crossbow_01', 1 },  -- TD selected dependency record
        { 't_orc_regular_waraxe_01', 1 },    -- new TD Orcish 1H axe
        { 't_de_ebony_battleaxe_01', 1 },    -- new TD Ebony 2H axe
        { 'ab_w_nordicmace', 1 },             -- new OAAB Nordic blunt
        { 'ab_w_nordiclongaxe', 1 },          -- new OAAB Nordic halberd-like polearm
        { 't_nor_ancient_longbow_01', 1 },    -- supported+temperable, found-only/no Craft
        { records.materials.ironIngot, 50 },
        { records.materials.steelIngot, 50 },
        { records.materials.chitin, 50 },
        { records.materials.orichalcumIngot, 50 },
    }

    local failed = 0
    for _, sample in ipairs(samples) do
        local ok, result = ensureCount(inventory, sample[1], sample[2])
        if not ok then
            failed = failed + 1
            if requiemDebugEnabled() then print(string.format('%s SETUP_ITEM_FAILED|id=%s|error=%s', TAG, tostring(sample[1]), tostring(result))) end
        end
    end

    if requiemDebugEnabled() then print(string.format(
        '%s READY|v0.95d|setupFailed=%d|TEST=New Nordic Mace/Long Axe + Orcish War Axe + Ebony Battle Axe must Craft+Temper; Ancient Nordic Long Bow must Temper but stay absent from Craft; no selected item may use a source outside base/OAAB/TD',
        TAG, failed
    )) end
end

local audited = false
local function onPlayerAdded(player)
    if not audited then
        audited = true
        auditPolicy()
    end
    setupPlayer(player)
end

return {
    engineHandlers = {
        onPlayerAdded = onPlayerAdded,
    },
}
