---@omw-context local
-- Read the existing PLAYER progression owner; never advance chargen here.
local I = require('openmw.interfaces')
local types = require('openmw.types')
local self = require('openmw.self')

local M = {}

function M.isGameplayReady()
    local leveling = I.RequiemLeveling
    if leveling and type(leveling.isGameplayReady) == 'function' then
        local ok, ready = pcall(leveling.isGameplayReady)
        return ok and ready == true
    end
    local finished = types.Player and types.Player.isCharGenFinished
    if type(finished) ~= 'function' then return false end
    local ok, ready = pcall(finished, self)
    return ok and ready == true
end

return M
