print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local self = require('openmw.self')
local types = require('openmw.types')

local Actor = types.Actor
local STANCE = Actor.STANCE
local BACKWARD_THRESHOLD = -0.05
local wasRestricted = false

local function enforceBackpedalWalk()
    local controls = self.controls
    if not controls then return end

    local stance = Actor.getStance(self)
    local combatStance = stance ~= STANCE.Nothing
    local movingBackward = controls.movement < BACKWARD_THRESHOLD
    local restricted = combatStance and movingBackward and controls.run

    if restricted then
        controls.run = false
    end

    if restricted ~= wasRestricted then
        if restricted then
            if requiemDebugEnabled() then print('[Requiem:Backpedal] BLOCK | PLAYER'
                .. ' | stance=' .. tostring(stance)
                .. ' | movement=' .. string.format('%.3f', controls.movement)
                .. ' | run forced false') end
        elseif wasRestricted then
            if requiemDebugEnabled() then print('[Requiem:Backpedal] RELEASE | PLAYER'
                .. ' | stance=' .. tostring(stance)
                .. ' | movement=' .. string.format('%.3f', controls.movement)) end
        end
        wasRestricted = restricted
    end
end

return {
    engineHandlers = {
        -- Player input is processed immediately before onFrame.
        onFrame = function(_dt)
            enforceBackpedalWalk()
        end,
    },
}
