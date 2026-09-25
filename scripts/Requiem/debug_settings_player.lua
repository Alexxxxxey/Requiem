---@omw-context player
-- Synchronizes the Settings checkbox with the cross-context debug-log gate.

local async = require('openmw.async')
local core = require('openmw.core')
local storage = require('openmw.storage')
local common = require('scripts.Requiem.guard_common')

local settings = storage.playerSection(common.debugSettingsGroupKey)
local lastValue = nil

local function readEnabled()
    if not settings then return false end
    return settings:get(common.debugLoggingSettingKey) == true
end

local function sync(force)
    local enabled = readEnabled()
    if force or enabled ~= lastValue then
        lastValue = enabled
        core.sendGlobalEvent(common.debugLoggingEvent, { enabled = enabled })
    end
end

if settings and settings.subscribe then
    settings:subscribe(async:callback(function(_, key)
        if key == nil or key == common.debugLoggingSettingKey then
            sync(false)
        end
    end))
end

return {
    engineHandlers = {
        onInit = function() sync(true) end,
        onLoad = function() sync(true) end,
    },
}
