-- Morrowind Requiem v0.89b CRAFTING RANGED STATS HOTFIX
-- Separate startup bootstrap for this UI test iteration.
--
-- v0.89 already grants Smithing resources. This bootstrap adds a few ordinary
-- reference items so Inventory Extender can be checked immediately as well.
-- Do NOT auto-buy AP perks: zero-AP visibility is part of this test. The
-- existing debug bootstrap grants ample perk points so the player can then buy
-- a melee penetration perk and verify that only Chop OR Thrust appears.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local types = require('openmw.types')
local world = require('openmw.world')

local Actor = types.Actor
local TAG = '[Requiem:CraftingUITest]'

local targets = {
    { 'steel longsword', 1 }, -- Thrust is the only AP direction for swords.
    { 'steel warhammer', 1 }, -- Chop is the only AP direction for warhammers.
    { 'steel spear', 1 },     -- Thrust reference for two-handed AP.
    { 'iron_cuirass', 1 },    -- Armor tooltip reference.
    { 'long bow', 1 },        -- Ranged weapon tooltip reference.
    { 'iron arrow', 20 },     -- Ammunition tooltip reference.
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
        '%s READY | v0.89b | reference items added=%d failed=%d | TEST A: Smithing menu must show Requiem stats for melee, Long Bow and Iron Arrow; TEST B: native weapon/ammo stat block must be absent; TEST C: before buying AP melee tooltips have no AP row, after buying AP only the non-zero direction appears',
        TAG, added, failed
    )) end
end

return { engineHandlers = { onPlayerAdded = onPlayerAdded } }
