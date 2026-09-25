-- Morrowind Requiem v0.90 DIRECTIONAL MELEE DAMAGE
-- Dedicated startup bootstrap for directional Chop/Slash/Thrust testing.
-- Existing delayed RequiemMeleeTestSetup remains authoritative for skills/perks.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local types = require('openmw.types')
local world = require('openmw.world')

local Actor = types.Actor
local TAG = '[Requiem:DirectionalDamageTest]'

local targets = {
    { 'steel dagger', 1 },
    { 'steel longsword', 1 },
    { 'steel claymore', 1 },
    { 'steel war axe', 1 },
    { 'steel battle axe', 1 },
    { 'steel mace', 1 },
    { 'steel warhammer', 1 },
    { 'steel staff', 1 },
    { 'steel spear', 1 },
    { 'steel halberd', 1 },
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
        '%s READY | v0.90 | added=%d failed=%d | Tooltip values are Normal / Power. Test Chop/Slash/Thrust in combat and compare [Requiem:Damage] Attack ... x<direction> logs. Spear 0.40/0.40/1.00; Halberd 1.00/0.90/0.80.',
        TAG, added, failed
    )) end
end

return { engineHandlers = { onPlayerAdded = onPlayerAdded } }
