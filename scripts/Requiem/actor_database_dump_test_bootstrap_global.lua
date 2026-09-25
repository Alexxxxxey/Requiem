-- Morrowind Requiem v0.90e ACTOR DATABASE DUMP
-- Dedicated startup bootstrap for this test iteration.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local config = require('scripts.Requiem.balance_config')

local TAG = '[Requiem:ActorDBBootstrap]'

local function onPlayerAdded(_player)
    local debug = (config and config.debug) or {}
    if debug.enableActorDatabaseDump ~= true then return end

    if requiemDebugEnabled() then print(TAG .. ' requesting official NPC + creature database dump') end
    core.sendGlobalEvent('RequiemActorDatabaseDumpStart', {})
end

return {
    engineHandlers = {
        onPlayerAdded = onPlayerAdded,
    },
}
