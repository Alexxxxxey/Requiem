-- Morrowind Requiem v0.89 EQUIPMENT SET CRAFTING AUDIT
-- Separate startup bootstrap for this test iteration.
-- Gives only crafting materials; equipment itself must be produced through
-- Requiem Smithing so missing/broken recipes are visible during testing.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local types = require('openmw.types')
local world = require('openmw.world')
local records = require('scripts.Requiem.crafting_records')

local Actor = types.Actor
local TAG = '[Requiem:EquipmentAuditTest]'

local targets = {
    { records.materials.ironIngot, 250 },
    { records.materials.steelIngot, 250 },
    { records.materials.silverIngot, 250 },
    { records.materials.netchLeather, 250 },
    { records.materials.chitin, 250 },
    { records.materials.boneMeal, 500 },
    { records.materials.shalkResin, 250 },
    { records.materials.dwarvenIngot, 250 },
    { records.materials.orichalcumIngot, 250 },
    { records.materials.adamantiumIngot, 250 },
    { records.materials.rawGlass, 500 },
    { records.materials.ebonyIngot, 250 },
    { records.materials.daedraHeart, 250 },
    { records.materials.rawStalhrim, 250 },
}

local function lower(value)
    return string.lower(tostring(value or ''))
end

local function ensureCount(inventory, recordId, target)
    recordId = lower(recordId)
    target = math.max(1, math.floor(tonumber(target) or 1))
    if recordId == '' then return false, 'empty-id', 0 end

    local current = inventory:countOf(recordId)
    if current >= target then return true, 'present', 0 end

    local missing = target - current
    local ok, err = pcall(function()
        world.createObject(recordId, missing):moveInto(inventory)
    end)
    if not ok then return false, tostring(err), 0 end
    return true, 'added', missing
end

local function onPlayerAdded(player)
    if not player then
        if requiemDebugEnabled() then print(TAG .. ' FAILED | no player') end
        return
    end

    local inventory = Actor.inventory(player)
    if not inventory then
        if requiemDebugEnabled() then print(TAG .. ' FAILED | no inventory') end
        return
    end

    local added, present, failed = 0, 0, 0
    for _, entry in ipairs(targets) do
        local ok, result, count = ensureCount(inventory, entry[1], entry[2])
        if ok then
            if result == 'added' then added = added + (tonumber(count) or 0)
            else present = present + 1 end
        else
            failed = failed + 1
            if requiemDebugEnabled() then print(string.format('%s MATERIAL FAILED | id=%s | %s', TAG, tostring(entry[1]), tostring(result))) end
        end
    end

    if requiemDebugEnabled() then print(string.format(
        '%s READY | v0.89 | Smithing books are granted by the existing debug path; Armorer is set to 100 by the delayed player bootstrap | material units added=%d present-stacks=%d failed=%d | craft the catalog at an anvil/forge; world/vendor distribution is intentionally TODO',
        TAG, added, present, failed
    )) end
end

return { engineHandlers = { onPlayerAdded = onPlayerAdded } }
