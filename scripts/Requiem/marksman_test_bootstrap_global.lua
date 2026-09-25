---@omw-context global
-- Morrowind Requiem v0.96z43 Marksman test inventory bootstrap.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local world = require('openmw.world')
local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')
local manifest = require('scripts.Requiem.equipment_set_manifest')
local equipmentDb = require('scripts.Requiem.equipment_database')

local Actor = types.Actor
local TAG = '[Requiem:MarksmanTestBootstrap]'

local function lower(v) return string.lower(tostring(v or '')) end

local function addMissing(inv, id, target)
    id = lower(id)
    target = math.max(1, math.floor(tonumber(target) or 1))
    if id == '' then return false, 'empty-id', 0 end
    local have = inv:countOf(id)
    if have >= target then return true, 'present', 0 end
    local add = target - have
    local ok, err = pcall(function() world.createObject(id, add):moveInto(inv) end)
    return ok, ok and 'added' or tostring(err), ok and add or 0
end

local function onPlayerAdded(player)
    local cfg = (((balance.perks or {}).marksman or {}).testBootstrap or {})
    if cfg.enabled ~= true or not player then return end
    local inv = Actor.inventory(player)
    if not inv then return end

    -- Keep the test inventory synchronized with the canonical support policy.
    -- Any ordinary record explicitly selected as a supported light/heavy ranged
    -- weapon is granted automatically. Ranged artifacts are included from the
    -- separate artifact database as well, so future lineup edits do not require
    -- hand-maintaining this bootstrap list.
    local rangedIds = {}
    for id, meta in pairs((manifest and manifest.items) or {}) do
        if type(meta) == 'table' and meta.supported == true
            and (meta.rangedClass == 'light' or meta.rangedClass == 'heavy')
        then
            rangedIds[lower(id)] = true
        end
    end
    for id, meta in pairs((equipmentDb and equipmentDb.items) or {}) do
        if type(meta) == 'table' and meta.artifact == true
            and (meta.rangedClass == 'light' or meta.rangedClass == 'heavy')
        then
            rangedIds[lower(id)] = true
        end
    end

    local ids = {}
    for id in pairs(rangedIds) do ids[#ids + 1] = id end
    table.sort(ids)

    local entries = {}
    for _, id in ipairs(ids) do entries[#entries + 1] = { id, 1 } end

    local ammoIds = {}
    if cfg.grantAllCanonicalAmmo == true then
        for id, meta in pairs((manifest and manifest.items) or {}) do
            if type(meta) == 'table' and meta.supported == true
                and meta.note == 'ammunition-not-temperable'
            then
                ammoIds[#ammoIds + 1] = lower(id)
            end
        end
        table.sort(ammoIds)
        for _, id in ipairs(ammoIds) do
            entries[#entries + 1] = { id, cfg.ammoCount or 40 }
        end
    else
        entries[#entries + 1] = { cfg.arrowId, cfg.ammoCount or 40 }
        entries[#entries + 1] = { cfg.boltId, cfg.ammoCount or 40 }
    end

    local added, failed = 0, 0
    for _, row in ipairs(entries) do
        local ok, why, count = addMissing(inv, row[1], row[2])
        if ok then added = added + count else
            failed = failed + 1
            if requiemDebugEnabled() then print(string.format('%s ITEM FAILED | id=%s | %s', TAG, tostring(row[1]), tostring(why))) end
        end
    end
    if requiemDebugEnabled() then print(string.format('%s READY | canonical_ranged=%d canonical_ammo=%d ammoEach=%d added=%d failed=%d',
        TAG, #ids, #ammoIds, cfg.ammoCount or 40, added, failed)) end
end

return { engineHandlers = { onPlayerAdded = onPlayerAdded } }
