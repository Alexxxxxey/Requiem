-- Morrowind Requiem v0.90c EQUIPMENT COMPATIBILITY TEST
-- Dedicated startup setup for shield/weapon compatibility testing.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local types = require('openmw.types')
local world = require('openmw.world')
local balance = require('scripts.Requiem.balance_config')

local Actor = types.Actor
local TAG = '[Requiem:EquipmentCompatibilityTest]'

local TEST_ITEMS = {
    { 'iron_shield', 1 },
    { 'steel longsword', 1 },
    { 'steel claymore', 1 },
    { 'long bow', 1 },
}

local function addMissing(inventory, id, target)
    local have = inventory:countOf(id)
    if have >= target then return true, 0 end
    local count = target - have
    local ok, err = pcall(function() world.createObject(id, count):moveInto(inventory) end)
    if not ok then return false, tostring(err) end
    return true, count
end

local function onPlayerAdded(player)
    local cfg = ((balance.perks or {}).weaponFocusTestBootstrap or {})
    if cfg.enabled ~= true then return end
    local inventory = Actor.inventory(player)
    local added, failed = 0, 0
    for _, spec in ipairs(TEST_ITEMS) do
        local ok, result = addMissing(inventory, spec[1], spec[2])
        if ok then added = added + (tonumber(result) or 0)
        else
            failed = failed + 1
            if requiemDebugEnabled() then print(string.format('%s ITEM FAILED | id=%s | %s', TAG, tostring(spec[1]), tostring(result))) end
        end
    end
    if requiemDebugEnabled() then print(string.format(
        '%s READY | v0.90c | added=%d failed=%d | START: existing bootstrap equips Steel Longsword + Iron Shield. TEST 1: equip Steel Claymore -> shield must auto-unequip. TEST 2: equip Long Bow -> shield must remain unequipped. TEST 3: switch to bare hands -> shield cannot stay equipped. TEST 4: with Claymore/Bow/bare hands try to equip Iron Shield -> it must be rejected. TEST 5: equip Steel Longsword then Iron Shield -> valid.',
        TAG, added, failed
    )) end
end

return { engineHandlers = { onPlayerAdded = onPlayerAdded } }
