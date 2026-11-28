---@omw-context player
-- Morrowind Requiem v0.90a
-- Player-only input bridge for Guard + Sprint + Dodge.
-- OpenMW resolves Action values immediately before onFrame; cache both held
-- state and rising-edge pulses here so movement.lua owns gameplay movement.

local gameplayInput = require('scripts.Requiem.gameplay_input')
local common = require('scripts.Requiem.guard_common')
local chargenProgress = require('scripts.Requiem.chargen_progress')
gameplayInput.own()
gameplayInput.registerMenu('native-chargen', function()
    return not chargenProgress.isGameplayReady()
end, true) -- Native UI still follows its own earlier window permissions.

local guardPressed = false
local customPressed = false
local runPressed = false
local dodgePressed = false
local guardJustPressed = false
local customJustPressed = false
local runJustPressed = false
local dodgeJustPressed = false

local function onFrame()
    gameplayInput.sample()
    local nextGuard = gameplayInput.booleanAction(common.guardActionKey)
    local nextCustom = gameplayInput.booleanAction(common.sprintActionKey)
    local nextRun = gameplayInput.booleanAction('Run')
    local nextDodge = gameplayInput.booleanAction(common.dodgeActionKey)

    guardJustPressed = nextGuard and not guardPressed
    customJustPressed = nextCustom and not customPressed
    runJustPressed = nextRun and not runPressed
    dodgeJustPressed = nextDodge and not dodgePressed

    guardPressed = nextGuard
    customPressed = nextCustom
    runPressed = nextRun
    dodgePressed = nextDodge
end

local function live(value, key)
    -- A menu may open after this bridge sampled the frame. Consumers must not
    -- see its cached held state in that same frame or on the following update.
    return gameplayInput.allowed() and value and gameplayInput.booleanAction(key)
end

local function onInactive()
    gameplayInput.reset()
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
        version = 6,
        isGameplayInputAllowed = gameplayInput.allowed,
        isCastingInputAllowed = gameplayInput.castingAllowed,
        registerCastingGameplayAction = gameplayInput.registerCastingAction,
        isMenuNavigationAllowed = gameplayInput.menuAllowed,
        readGameplayAction = gameplayInput.booleanAction,
        filterGameplayInput = gameplayInput.filter,
        registerPhysicalGameplayInput = gameplayInput.registerPhysical,
        registerGameplayMenu = gameplayInput.registerMenu,
        unregisterGameplayMenu = gameplayInput.unregisterMenu,
        resetGameplayInput = gameplayInput.reset,
        isGuardPressed = function() return live(guardPressed, common.guardActionKey) end,
        isGuardJustPressed = function() return live(guardJustPressed, common.guardActionKey) end,
        isCustomPressed = function() return live(customPressed, common.sprintActionKey) end,
        isRunPressed = function() return live(runPressed, 'Run') end,
        isDodgePressed = function() return live(dodgePressed, common.dodgeActionKey) end,
        isCustomJustPressed = function() return live(customJustPressed, common.sprintActionKey) end,
        isRunJustPressed = function() return live(runJustPressed, 'Run') end,
        isDodgeJustPressed = function() return live(dodgeJustPressed, common.dodgeActionKey) end,
    },
    engineHandlers = {
        onFrame = onFrame,
        onLoad = onInactive,
        onInactive = onInactive,
    },
}
