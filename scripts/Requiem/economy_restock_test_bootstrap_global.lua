-- Morrowind Requiem v0.94e dedicated restock test bootstrap.
-- Keeps the player funded and provides a small buyback payload so restock/buyback
-- can be tested without console setup.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local I = require('openmw.interfaces')
local types = require('openmw.types')
local world = require('openmw.world')
local balance = require('scripts.Requiem.balance_config')

local TAG = '[Requiem:RestockTest] '
local Actor = types.Actor

local function ensure(inventory, recordId, target)
    target = math.max(0, math.floor(tonumber(target) or 0))
    local current = inventory:countOf(recordId) or 0
    if current >= target then return 0 end
    local missing = target - current
    local ok = pcall(function() world.createObject(recordId, missing):moveInto(inventory) end)
    return ok and missing or 0
end

local function onPlayerAdded(player)
    local cfg = ((balance.economy or {}).restock or {})
    if cfg.enabled ~= true or cfg.testBootstrap ~= true or not player then return end
    local inv = Actor.inventory(player)
    if not inv then return end
    local addedGold = ensure(inv, 'gold_001', 20000)
    local addedBread = ensure(inv, 'ingred_bread_01', 4)
    if requiemDebugEnabled() then print(TAG .. 'READY|v0.94e|goldTarget=20000|buybackTestBreadTarget=4|addedGold=' .. tostring(addedGold)
        .. '|addedBread=' .. tostring(addedBread)
        .. '|TEST=type-first classifier + delayed Base Stock + 3d buyback') end

    local api = I.RequiemRestock
    if api and type(api.classifyRecord) == 'function' then
        for _, recordId in ipairs({
            'hammer_repair',          -- repair => mass/3d
            'iron bolt',              -- ammunition => mass/3d
            'steel longsword',        -- ordinary weapon => equipment/7d
            'ingred_raw_ebony_01',    -- explicit scarce material => rare/14d
            'mace of molag bal_unique', -- artifact DB => finite
        }) do
            local ok, row = pcall(api.classifyRecord, recordId)
            if ok and type(row) == 'table' then
                if requiemDebugEnabled() then print(TAG .. 'CLASSIFY|record=' .. tostring(recordId)
                    .. '|found=' .. tostring(row.found) .. '|tier=' .. tostring(row.tier)
                    .. '|days=' .. tostring(row.delayDays) .. '|class=' .. tostring(row.class)
                    .. '|value=' .. tostring(row.value) .. '|reason=' .. tostring(row.reason)) end
            else
                if requiemDebugEnabled() then print(TAG .. 'CLASSIFY_ERROR|record=' .. tostring(recordId) .. '|error=' .. tostring(row)) end
            end
        end
    else
        if requiemDebugEnabled() then print(TAG .. 'CLASSIFY_ERROR|RequiemRestock interface unavailable') end
    end
end

return { engineHandlers = { onPlayerAdded = onPlayerAdded } }
