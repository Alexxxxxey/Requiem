---@omw-context player
-- Own close-on-press behavior. Native triggers can be consumed by GUI focus,
-- so also poll the configured physical action, just as other UI shortcuts do.
local async=require('openmw.async')
local input=require('openmw.input')
local storage=require('openmw.storage')
local I=require('openmw.interfaces')
local common=require('scripts.RequiemUI.common')
local gameplayInput=require('scripts.Requiem.gameplay_input')
local settings=storage.playerSection(common.settingsGroupKey)
local modes=storage.playerSection(common.closeModesGroupKey)
local bindings=storage.playerSection('OMWInputBindings')
local M={}
local wasPressed=false
local defaults={}
for _,mode in ipairs(common.closeModes) do defaults[mode.id]=mode.default==true end

local function pressed()
    -- The engine exposes no public getter for the native Inventory binding.
    -- Tab is the initial physical shortcut; a custom binding replaces it.
    if bindings:get(common.closeBindingSettingKey)==nil then return input.isKeyPressed(input.KEY.Tab) end
    -- Configurable mod keys are gameplay-only, including this former close
    -- action. Keep native Inventory/default Tab dismissal as UI navigation.
    return gameplayInput.booleanAction(common.closeActionKey)
end
function M.resetInput() wasPressed=pressed() end
function M.isEnabled() return settings:get(common.closeEnabledSettingKey)~=false end
function M.closeCurrent()
    if not M.isEnabled() then return false end
    local mode=I.UI.getMode()
    if defaults[mode]==nil then return false end
    local enabled=modes:get(common.closeModeSettingPrefix..mode)
    if enabled==nil then enabled=defaults[mode] end
    if not enabled then return false end
    -- Clear the whole stack, including e.g. Interface -> Book. setMode leaves
    -- the public Lua stack intact until the engine event, so a later builtin
    -- Inventory handler cannot mistake this press for a fresh opening.
    I.UI.setMode(nil)
    return true
end
function M.onFrame()
    local down=pressed()
    local rising=down and not wasPressed
    wasPressed=down
    return rising and M.closeCurrent() or false
end
settings:subscribe(async:callback(M.resetInput))
modes:subscribe(async:callback(M.resetInput))
bindings:subscribe(async:callback(M.resetInput))
return M
