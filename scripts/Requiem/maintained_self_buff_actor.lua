---@omw-context player npc
local self = require('openmw.self')
local core = require('openmw.core')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local maintained = require('scripts.Requiem.maintained_self_buff').new(self)
local player = types.Player and type(types.Player.objectIsInstance) == 'function'
    and types.Player.objectIsInstance(self)
-- input/async are PLAYER packages; the shared NPC provider never imports them.
local input = player and require('openmw.input') or nil

local function worldControlsAllowed()
    if core.isWorldPaused() or types.Actor.isDead(self) then return false end
    if I.UI and I.UI.getMode and I.UI.getMode() then return false end
    return not (types.Player.getControlSwitch and types.Player.CONTROL_SWITCH)
        or types.Player.getControlSwitch(self, types.Player.CONTROL_SWITCH.Controls)
end

local function weaponAttempt()
    if not worldControlsAllowed() or types.Actor.getStance(self) ~= types.Actor.STANCE.Weapon then return end
    if types.Player.getControlSwitch and types.Player.CONTROL_SWITCH
        and not types.Player.getControlSwitch(self, types.Player.CONTROL_SWITCH.Fighting) then return end
    maintained.interrupt('attack')
end

if input and type(input.registerTriggerHandler) == 'function' then
    local async = require('openmw.async')
    input.registerTriggerHandler('Activate', async:callback(function()
        if worldControlsAllowed() then maintained.interrupt('interaction') end
    end))
end

local function onInputAction(action)
    if not input then return end
    if action == input.ACTION.Activate then
        if worldControlsAllowed() then maintained.interrupt('interaction') end
    elseif action == input.ACTION.Use then weaponAttempt() end
end

local function onFrame()
    if not input or not worldControlsAllowed() then return end
    -- Resolved Use includes gamepad input. Inspect it before native attack
    -- dispatch, so empty swings and arrows fired into the world also reveal.
    if type(input.getBooleanActionValue) == 'function'
        and input.getBooleanActionValue('Use') then weaponAttempt() end
end

return {
    interfaceName='RequiemMaintainedSelfBuff',
    interface={canRelease=maintained.canRelease, applied=maintained.applied,
        isActive=maintained.isActive, stop=maintained.stop,
        interrupt=maintained.interrupt, onCast=maintained.onCast,
        isConcealed=maintained.isConcealed,setExternalActive=maintained.setExternalActive},
    engineHandlers={onUpdate=maintained.update, onSave=maintained.save,
        onLoad=maintained.load, onInit=function() maintained.load(nil) end,
        onInactive=function() maintained.stop(nil, 'inactive') end,
        onInputAction=player and onInputAction or nil,
        onFrame=player and onFrame or nil},
}
