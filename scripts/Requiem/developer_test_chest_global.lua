---@omw-context global
-- Morrowind Requiem v0.96z81df
-- Consolidated developer test chest for Character Stuff Wonderland.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local world = require('openmw.world')
local types = require('openmw.types')
local util = require('openmw.util')
local balance = require('scripts.Requiem.balance_config')
local catalog = require('scripts.Requiem.developer_test_chest_catalog')

local Container = types.Container
local Weapon = types.Weapon
local Armor = types.Armor
local Ingredient = types.Ingredient
local Potion = types.Potion

local cfg = balance.developerTestChest or {}
local TAG = '[Requiem:TestChest] '
local player = nil
local wasInTarget = false
local activeFill = nil

local function lower(v) return string.lower(tostring(v or '')) end
local function valid(obj)
    if not obj then return false end
    local ok, value = pcall(function() return obj:isValid() end)
    return ok and value == true
end

local function currentCellName(actor)
    if not actor or not actor.cell then return '' end
    local ok, name = pcall(function() return actor.cell.name end)
    return ok and lower(name) or ''
end

local function isTargetCell(actor)
    return currentCellName(actor) == lower(cfg.cellName or 'Character Stuff Wonderland')
end

local function recordExists(id)
    return Weapon.records[id] ~= nil
        or Armor.records[id] ~= nil
        or Ingredient.records[id] ~= nil
        or Potion.records[id] ~= nil
end

local function chestMatches(object)
    if not object or not Container.objectIsInstance(object) then return false end
    local ok, rec = pcall(Container.record, object)
    return ok and rec and tostring(rec.name or '') == tostring(cfg.chestName or 'Requiem Test Chest')
end

local function findChest(cell)
    if not cell then return nil end
    local ok, list = pcall(function() return cell:getAll(Container) end)
    if not ok or not list then return nil end
    for _, object in ipairs(list) do
        if chestMatches(object) then return object end
    end
    return nil
end

local function createChestRecord()
    local templateId = lower(cfg.templateId or 'chest_small_01')
    local template = Container.records[templateId]
    if not template then return nil, 'missing-template:' .. templateId end
    local okDraft, draft = pcall(Container.createRecordDraft, {
        name = tostring(cfg.chestName or 'Requiem Test Chest'),
        template = template,
        isRespawning = false,
        weight = math.max(1000.0, tonumber(cfg.capacity) or 1000000.0),
    })
    if not okDraft or not draft then return nil, 'draft:' .. tostring(draft) end
    local okRecord, record = pcall(world.createRecord, draft)
    if not okRecord or not record then return nil, 'create-record:' .. tostring(record) end
    return record
end

local function spawnChest(actor)
    local record, err = createChestRecord()
    if not record then
        if requiemDebugEnabled() then print(TAG .. 'CREATE FAILED | ' .. tostring(err)) end
        return nil
    end
    local okObj, chest = pcall(world.createObject, record.id, 1)
    if not okObj or not chest then
        if requiemDebugEnabled() then print(TAG .. 'SPAWN FAILED | ' .. tostring(chest)) end
        return nil
    end
    local rotation = actor.rotation
    local forward = rotation * util.vector3(0, tonumber(cfg.spawnForward) or 150.0, 0)
    local side = rotation * util.vector3(tonumber(cfg.spawnSide) or 95.0, 0, 0)
    local dz = util.vector3(0, 0, tonumber(cfg.spawnHeight) or 0.0)
    local okTp, errTp = pcall(chest.teleport, chest, actor.cell, actor.position + forward + side + dz, rotation)
    if not okTp then
        if requiemDebugEnabled() then print(TAG .. 'TELEPORT FAILED | ' .. tostring(errTp)) end
        pcall(chest.remove, chest)
        return nil
    end
    if requiemDebugEnabled() then print(string.format('%sSPAWNED | cell=%s | record=%s | position=near-player', TAG, tostring(cfg.cellName), tostring(record.id))) end
    return chest
end

local function prepareFill(chest)
    if not valid(chest) then return end
    local inv = Container.inventory(chest)
    if not inv then return end
    local queue = {}
    local missingUnits = 0
    local unavailable = 0
    for _, row in ipairs(catalog.targets or {}) do
        if recordExists(row.id) then
            local have = 0
            local okCount, value = pcall(inv.countOf, inv, row.id)
            if okCount then have = math.max(0, math.floor(tonumber(value) or 0)) end
            local missing = math.max(0, row.count - have)
            if missing > 0 then
                queue[#queue + 1] = { id = row.id, count = missing, category = row.category }
                missingUnits = missingUnits + missing
            end
        else
            unavailable = unavailable + 1
        end
    end
    activeFill = {
        chest = chest,
        inventory = inv,
        queue = queue,
        index = 1,
        addedRecords = 0,
        addedUnits = 0,
        failed = 0,
        unavailable = unavailable,
        nextProgress = math.max(1, math.floor(tonumber(cfg.progressLogEvery) or 200)),
    }
    if requiemDebugEnabled() then print(string.format(
        '%sREFILL QUEUED | targets=%d | missingRecords=%d | missingUnits=%d | unavailable=%d | equipment=%d | food=%d | alcohol=%d | potion=%d',
        TAG, #(catalog.targets or {}), #queue, missingUnits, unavailable,
        tonumber((catalog.counts or {}).equipment) or 0,
        tonumber((catalog.counts or {}).food) or 0,
        tonumber((catalog.counts or {}).alcohol) or 0,
        tonumber((catalog.counts or {}).potion) or 0
    )) end
end

local function processFill()
    local state = activeFill
    if not state then return end
    if not valid(state.chest) then
        if requiemDebugEnabled() then print(TAG .. 'REFILL CANCELLED | chest invalid') end
        activeFill = nil
        return
    end
    local batch = math.max(1, math.floor(tonumber(cfg.refillBatchSize) or 40))
    local processed = 0
    while state.index <= #state.queue and processed < batch do
        local row = state.queue[state.index]
        local okObj, object = pcall(world.createObject, row.id, row.count)
        if okObj and object then
            local okMove = pcall(object.moveInto, object, state.inventory)
            if okMove then
                state.addedRecords = state.addedRecords + 1
                state.addedUnits = state.addedUnits + row.count
            else
                state.failed = state.failed + 1
                pcall(object.remove, object)
            end
        else
            state.failed = state.failed + 1
        end
        state.index = state.index + 1
        processed = processed + 1
    end

    if state.addedRecords >= state.nextProgress and state.index <= #state.queue then
        if requiemDebugEnabled() then print(string.format('%sREFILL PROGRESS | addedRecords=%d/%d', TAG, state.addedRecords, #state.queue)) end
        state.nextProgress = state.nextProgress + math.max(1, math.floor(tonumber(cfg.progressLogEvery) or 200))
    end

    if state.index > #state.queue then
        if requiemDebugEnabled() then print(string.format('%sREADY | addedRecords=%d | addedUnits=%d | failed=%d | unavailable=%d',
            TAG, state.addedRecords, state.addedUnits, state.failed, state.unavailable)) end
        activeFill = nil
    end
end

local function ensureChest(actor)
    if not actor or not actor.cell then return end
    local chest = findChest(actor.cell)
    if not chest then chest = spawnChest(actor) end
    if chest then prepareFill(chest) end
end

local function onPlayerAdded(actor)
    player = actor
    wasInTarget = false
    activeFill = nil
    if cfg.enabled == true then
        if requiemDebugEnabled() then print(string.format('%sARMED | v0.96z81df | cell=%s | one equipment each | consumables x%d | auto-refill-on-entry',
            TAG, tostring(cfg.cellName or 'Character Stuff Wonderland'), math.max(1, math.floor(tonumber(cfg.consumableCount) or 5)))) end
    end
end

local function onUpdate()
    if cfg.enabled ~= true or not player then return end
    local inside = isTargetCell(player)
    if inside and not wasInTarget then
        ensureChest(player)
    elseif not inside and wasInTarget then
        activeFill = nil
    end
    wasInTarget = inside
    if inside then processFill() end
end

return { engineHandlers = { onPlayerAdded = onPlayerAdded, onUpdate = onUpdate } }
