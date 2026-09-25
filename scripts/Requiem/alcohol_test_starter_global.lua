---@omw-context global
-- Morrowind Requiem v0.96z81az alcohol-only test starter.
-- Automatically grants the complete base-game alcohol set; no console setup.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local world = require('openmw.world')
local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')

local Actor = types.Actor
local cfg = ((balance.alcohol or {}).testBootstrap or {})
local drinks = ((balance.alcohol or {}).drinks or {})
local TAG = '[Requiem:AlcoholTest] '

local function ensure(inv, id, target)
    local have = tonumber(inv:countOf(id)) or 0
    if have >= target then return 0 end
    local add = target - have
    local ok, object = pcall(world.createObject, id, add)
    if not ok or not object then
        if requiemDebugEnabled() then print(string.format('%sSKIP | id=%s | error=%s', TAG, tostring(id), tostring(object))) end
        return 0
    end
    local moved = pcall(object.moveInto, object, inv)
    if not moved then pcall(object.remove, object); return 0 end
    return add
end

local function onPlayerAdded(player)
    if cfg.enabled ~= true or not player then return end
    local inv = Actor.inventory(player)
    if not inv then return end
    local target = math.max(1, math.floor(tonumber(cfg.countPerDrink) or 3))
    local ids = {}
    for id in pairs(drinks) do ids[#ids + 1] = id end
    table.sort(ids)
    local added = 0
    for _, id in ipairs(ids) do added = added + ensure(inv, id, target) end
    if requiemDebugEnabled() then print(string.format('%sREADY | v0.96z81az | drinks=%d | targetEach=%d | added=%d | Ancient Dagoth Brandy=max intoxication', TAG, #ids, target, added)) end
end

return { engineHandlers = { onPlayerAdded = onPlayerAdded } }
