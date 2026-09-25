---@omw-context global
-- Morrowind Requiem v0.96z80w contextual security/action test fixture.
-- Keep it deliberately small: real world stations/containers/apparatus should
-- remain real so that distance/ownership/native Activate coexistence are tested.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local world = require('openmw.world')
local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')

local cfg = (((balance or {}).contextActions or {}).testBootstrap or {})
local Actor = types.Actor
local TAG = '[Requiem:ContextActionTest] '

local function ensure(inv, id, target)
    local have = tonumber(inv:countOf(id)) or 0
    if have >= target then return 0 end
    local add = target - have
    local ok, object = pcall(world.createObject, id, add)
    if not ok or not object then
        if requiemDebugEnabled() then print(string.format('%sSKIP | missing=%s | err=%s', TAG, tostring(id), tostring(object))) end
        return 0
    end
    object:moveInto(inv)
    return add
end

local function onPlayerAdded(player)
    if cfg.enabled ~= true or not player then return end
    local inv = Actor.inventory(player)
    if not inv then return end
    local added = 0
    for _, id in ipairs(cfg.probes or {}) do
        added = added + ensure(inv, tostring(id), 1)
    end
    local picksAdded = 0
    for _, id in ipairs(cfg.lockpicks or {}) do
        picksAdded = picksAdded + ensure(inv, tostring(id), 1)
    end
    if requiemDebugEnabled() then print(string.format('%sREADY | probesAdded=%d | lockpicksAdded=%d | real-world targets retained', TAG, added, picksAdded)) end
end

return { engineHandlers = { onPlayerAdded = onPlayerAdded } }
