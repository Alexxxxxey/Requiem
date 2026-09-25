-- Morrowind Requiem v0.90a GUARD INPUT BRIDGE HOTFIX
-- Dedicated startup bootstrap for manual Guard input testing.
-- Existing delayed RequiemMeleeTestSetup remains authoritative for skills/equipment.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local types = require('openmw.types')
local world = require('openmw.world')

local Actor = types.Actor
local TAG = '[Requiem:GuardInputTest]'

local targets = {
    { 'steel longsword', 1 },
    { 'iron_shield', 1 },
}

local function ensureCount(inventory, recordId, target)
    local current = inventory:countOf(recordId)
    if current >= target then return true, 0 end
    local missing = target - current
    local ok, err = pcall(function()
        world.createObject(recordId, missing):moveInto(inventory)
    end)
    if not ok then return false, tostring(err) end
    return true, missing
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

    local added, failed = 0, 0
    for _, entry in ipairs(targets) do
        local ok, result = ensureCount(inventory, entry[1], entry[2])
        if ok then
            added = added + (tonumber(result) or 0)
        else
            failed = failed + 1
            if requiemDebugEnabled() then print(string.format('%s ITEM FAILED | id=%s | %s', TAG, entry[1], tostring(result))) end
        end
    end

    if requiemDebugEnabled() then print(string.format(
        '%s READY | v0.90a | added=%d failed=%d | Existing delayed bootstrap equips Steel Longsword + Iron Shield. Hold the configured Guard binding; expect [Requiem:GuardInput] PRESSED source=PLAYER_BRIDGE then [Requiem:GuardState] IDLE -> RAISING.',
        TAG, added, failed
    )) end
end

return { engineHandlers = { onPlayerAdded = onPlayerAdded } }
