-- Morrowind Requiem v0.90h DIALOGUE / DISPOSITION AUDIT
-- Dedicated startup bootstrap for this test iteration.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local config = require('scripts.Requiem.balance_config')

local TAG = '[Requiem:DialogueAuditBootstrap]'

local function onPlayerAdded(_player)
    local debug = (config and config.debug) or {}
    if debug.enableDialogueDispositionAudit ~= true then return end
    if requiemDebugEnabled() then print(TAG .. ' requesting official dialogue disposition audit') end
    core.sendGlobalEvent('RequiemDialogueDispositionAuditStart', {})
end

return {
    engineHandlers = { onPlayerAdded = onPlayerAdded },
}
