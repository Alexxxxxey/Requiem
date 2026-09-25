-- Morrowind Requiem v0.96b TEST INVENTORY CLEANUP
-- One-time migration for development saves polluted by older startup harnesses.
-- Removes only records that the immediately preceding v0.95d-v0.96a test
-- bootstraps auto-granted. The result is persisted so ordinary items acquired
-- after this cleanup are never removed on later loads.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local types = require('openmw.types')

local Actor = types.Actor
local TAG = '[Requiem:TestInventoryCleanup]'

local state = { cleaned = false }

local TEST_GRANTS = {
    -- v0.95d equipment-policy audit
    { 'steel longsword', 1 },
    { 'steel_cuirass_ancient', 1 },
    { 'iron arrow', 25 },
    { 'ab_w_chitinlongbow', 1 },
    { 't_orc_regular_crossbow_01', 1 },
    { 't_orc_regular_waraxe_01', 1 },
    { 't_de_ebony_battleaxe_01', 1 },
    { 'ab_w_nordicmace', 1 },
    { 'ab_w_nordiclongaxe', 1 },
    { 't_nor_ancient_longbow_01', 1 },
    { 'RQ_ingot_iron_01', 50 },
    { 'RQ_ingot_steel_01', 50 },
    { 'AB_Misc_KwamaChitin', 50 },
    { 'RQ_ingot_orichalcum_01', 50 },

    -- v0.95b Speechcraft test harness
    { 'moon_and_star', 1 },
}

local function removeUpTo(inventory, recordId, limit)
    local remaining = math.max(0, math.floor(tonumber(limit) or 0))
    local removed = 0
    if remaining <= 0 then return 0 end

    local okFind, stacks = pcall(function() return inventory:findAll(recordId) end)
    if not okFind or not stacks then return 0 end

    for _, stack in ipairs(stacks) do
        if remaining <= 0 then break end
        if stack and stack:isValid() then
            local count = math.max(0, math.floor(tonumber(stack.count) or 0))
            local take = math.min(remaining, count)
            if take > 0 then
                local ok = pcall(function() stack:remove(take) end)
                if ok then
                    removed = removed + take
                    remaining = remaining - take
                end
            end
        end
    end
    return removed
end

local function onPlayerAdded(player)
    if state.cleaned or not player then return end
    local inventory = Actor.inventory(player)
    if not inventory then
        if requiemDebugEnabled() then print(TAG .. ' FAILED|no_inventory') end
        return
    end

    local totalRemoved = 0
    local touched = 0
    for _, entry in ipairs(TEST_GRANTS) do
        local removed = removeUpTo(inventory, entry[1], entry[2])
        if removed > 0 then
            totalRemoved = totalRemoved + removed
            touched = touched + 1
            if requiemDebugEnabled() then print(string.format('%s REMOVE|id=%s|count=%d', TAG, tostring(entry[1]), removed)) end
        end
    end

    state.cleaned = true
    if requiemDebugEnabled() then print(string.format('%s DONE|v0.96b|stacks=%d|items=%d|persistent=true', TAG, touched, totalRemoved)) end
end

local function onLoad(data)
    if type(data) == 'table' then
        state.cleaned = data.cleaned == true
    else
        state.cleaned = false
    end
end

local function onSave()
    return { cleaned = state.cleaned == true }
end

return {
    engineHandlers = {
        onPlayerAdded = onPlayerAdded,
        onLoad = onLoad,
        onSave = onSave,
    },
}
