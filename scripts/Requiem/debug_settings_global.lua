---@omw-context global
-- Mirrors the user-facing player setting into a global storage section so every
-- Requiem context (GLOBAL/PLAYER/NPC/CREATURE/LOAD helpers) can use one gate.

local storage = require('openmw.storage')
local common = require('scripts.Requiem.guard_common')

local section = storage.globalSection('RequiemDebugSettings')

local function onChanged(data)
    local enabled = type(data) == 'table' and data.enabled == true
    section:set('enabled', enabled)
end

return {
    eventHandlers = {
        [common.debugLoggingEvent] = onChanged,
    },
}
