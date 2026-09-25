---@omw-context player
-- Morrowind Requiem v0.90a
-- Player-only input bridge for Guard + Sprint + Dodge.
-- OpenMW resolves Action values immediately before onFrame; cache both held
-- state and rising-edge pulses here so movement.lua owns gameplay movement.

local input = require('openmw.input')
local common = require('scripts.Requiem.guard_common')

local guardPressed = false
local customPressed = false
local runPressed = false
local dodgePressed = false
local guardJustPressed = false
local customJustPressed = false
local runJustPressed = false
local dodgeJustPressed = false

local function onFrame()
    local nextGuard = input.getBooleanActionValue(common.guardActionKey) == true
    local nextCustom = input.getBooleanActionValue(common.sprintActionKey) == true
    local nextRun = input.getBooleanActionValue('Run') == true
    local nextDodge = input.getBooleanActionValue(common.dodgeActionKey) == true

    guardJustPressed = nextGuard and not guardPressed
    customJustPressed = nextCustom and not customPressed
    runJustPressed = nextRun and not runPressed
    dodgeJustPressed = nextDodge and not dodgePressed

    guardPressed = nextGuard
    customPressed = nextCustom
    runPressed = nextRun
    dodgePressed = nextDodge
end

local function onInactive()
    guardPressed = false
    customPressed = false
    runPressed = false
    dodgePressed = false
    guardJustPressed = false
    customJustPressed = false
    runJustPressed = false
    dodgeJustPressed = false
end

return {
    interfaceName = 'RequiemSprintInput',
    interface = {
        version = 3,
        isGuardPressed = function() return guardPressed end,
        isGuardJustPressed = function() return guardJustPressed end,
        isCustomPressed = function() return customPressed end,
        isRunPressed = function() return runPressed end,
        isDodgePressed = function() return dodgePressed end,
        isCustomJustPressed = function() return customJustPressed end,
        isRunJustPressed = function() return runJustPressed end,
        isDodgeJustPressed = function() return dodgeJustPressed end,
    },
    engineHandlers = {
        onFrame = onFrame,
        onInactive = onInactive,
    },
}
