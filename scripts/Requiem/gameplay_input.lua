---@omw-context player
-- Requiem gameplay shortcuts never act through an open menu. Keep native input
-- untouched: text entry, remapping and a window's own controls still receive it.
local input = require('openmw.input')
local core = require('openmw.core')
local I = require('openmw.interfaces')
local common = require('scripts.Requiem.guard_common')

local M = {}
local actions = { Use = true, Run = true }
local filterKeys = {}
local blockedUntilRelease = {}
local menus = {}
local physical = {}
local castingActions, castingPhysical = {}, {}
local owner, lastBridge = false, nil
for name, key in pairs(common) do
    if name:match('ActionKey$') then actions[key] = true end
end

-- Attached scripts have separate require caches. The existing SprintInput
-- PLAYER bridge owns the shared latch and samples it even in paused menus.
function M.own() owner = true end

local function bridge()
    if owner then return nil end
    local shared = I.RequiemSprintInput
    if not shared or type(shared.isGameplayInputAllowed) ~= 'function' then return nil end
    if shared ~= lastBridge then
        lastBridge = shared
        for key, entry in pairs(menus) do
            shared.registerGameplayMenu(key, entry.query, entry.gameplayOnly)
        end
        for key, read in pairs(physical) do shared.registerPhysicalGameplayInput(key, read, castingPhysical[key]) end
        for key in pairs(castingActions) do shared.registerCastingGameplayAction(key) end
    end
    return shared
end

function M.registerMenu(key, isOpen, gameplayOnly)
    assert(type(key) == 'string' and type(isOpen) == 'function')
    menus[key] = {query=isOpen,gameplayOnly=gameplayOnly==true}
    local shared = bridge()
    if shared then shared.registerGameplayMenu(key, isOpen, gameplayOnly) end
end

function M.unregisterMenu(key)
    menus[key] = nil
    local shared = bridge()
    if shared then shared.unregisterGameplayMenu(key) end
end

function M.registerPhysical(key, read, casting)
    assert(type(key) == 'string' and type(read) == 'function')
    physical[key] = read
    castingPhysical[key] = casting == true or nil
    local shared = bridge()
    if shared then shared.registerPhysicalGameplayInput(key, read, casting) end
end

function M.registerCastingAction(key)
    assert(type(key)=='string')
    actions[key], castingActions[key] = true, true
    local shared=bridge()
    if shared then shared.registerCastingGameplayAction(key) end
end

local function allowed(menuNavigation)
    if not I.UI or type(I.UI.getMode) ~= 'function' then return false end
    local ok, mode = pcall(I.UI.getMode)
    if not ok or mode ~= nil then return false end
    if type(core.isWorldPaused) ~= 'function' then return false end
    local pauseOk, paused = pcall(core.isWorldPaused)
    if not pauseOk or paused then return false end
    -- Custom windows can exist before their native Interface host propagates.
    for key, entry in pairs(menus) do
        if not (menuNavigation and entry.gameplayOnly) then
            local queryOk, open = pcall(entry.query)
            if not queryOk or open then return false end
        end
    end
    return true
end

local function hasCastingPermissions()
    local chargenProgress = require('scripts.Requiem.chargen_progress')
    if not chargenProgress.isGameplayReady() then return false end
    -- The committed paper-stage profile unlocks gameplay. Native Magic access
    -- remains separate: the engine exposes that window at the ring lesson.
    local Player=require('openmw.types').Player
    local self=require('openmw.self')
    local ok,finished=pcall(Player.isCharGenFinished,self)
    if not ok then return false end
    if finished==true then return true end
    local controls=Player.CONTROL_SWITCH
    if not controls or controls.Controls==nil or controls.Magic==nil
        or type(Player.getControlSwitch)~='function' then return false end
    for _,key in ipairs({controls.Controls,controls.Magic}) do
        local permitted,value=pcall(Player.getControlSwitch,self,key)
        if not permitted or value~=true then return false end
    end
    local native=I.UI
    local magic=native.WINDOW and native.WINDOW.Magic
    if not magic or type(native.getWindowsForMode)~='function' then return false end
    local windowsOK,windows=pcall(native.getWindowsForMode,'Interface')
    return windowsOK and windows and not not windows[magic] or false
end

local function filtered(key, raw, allowed)
    if raw ~= true then
        blockedUntilRelease[key] = nil
        return false
    end
    if not allowed then blockedUntilRelease[key] = true end
    return allowed and not blockedUntilRelease[key]
end

local function rawAction(key)
    if type(input.getBooleanActionValue) ~= 'function' then return false end
    local ok, value = pcall(input.getBooleanActionValue, key)
    return ok and value == true
end

local function rawPhysical(read)
    local ok, value = pcall(read)
    return ok and value == true
end

-- Called after a permission check failed. If ordinary gameplay is still
-- available, only casting keys need the release latch.
local function absorbBlocked(gameplayPermitted)
    for key in pairs(actions) do
        if (not gameplayPermitted or castingActions[key]) and rawAction(key) then blockedUntilRelease[key] = true end
    end
    for key, read in pairs(physical) do
        if (not gameplayPermitted or castingPhysical[key]) and rawPhysical(read) then blockedUntilRelease[key] = true end
    end
end

function M.allowed()
    local shared = bridge()
    if shared then return shared.isGameplayInputAllowed() end
    local permitted = allowed()
    if not permitted then absorbBlocked(false) end
    return permitted
end

function M.blocked() return not M.allowed() end

function M.castingAllowed()
    local shared=bridge()
    if shared then return shared.isCastingInputAllowed() end
    local gameplayPermitted=allowed()
    local permitted=gameplayPermitted and hasCastingPermissions()
    if not permitted then absorbBlocked(gameplayPermitted) end
    return permitted
end

function M.castingBlocked() return not M.castingAllowed() end

-- Native UI navigation follows the engine's window/control permissions, which
-- can become available before the entire tutorial ends. It still cannot open
-- over any current mode, pause or registered custom window.
function M.menuAllowed()
    local shared = bridge()
    if shared then return shared.isMenuNavigationAllowed() end
    return allowed(true)
end

-- Direct physical fallbacks use their own key, separate from a Boolean action.
function M.filter(key, raw, read)
    filterKeys[key] = true
    if read then M.registerPhysical(key, read) end
    local shared = bridge()
    if shared then return shared.filterGameplayInput(key, raw) end
    local permitted
    if castingPhysical[key] then permitted=M.castingAllowed() else permitted=M.allowed() end
    return filtered(key, raw, permitted)
end

function M.booleanAction(key)
    actions[key] = true
    local shared = bridge()
    if shared then return shared.readGameplayAction(key) end
    local permitted
    if castingActions[key] then permitted=M.castingAllowed() else permitted=M.allowed() end
    return filtered(key, rawAction(key), permitted)
end

-- Called every frame by the existing PLAYER input bridge, including paused
-- frames. onUpdate-only consumers must also absorb keys pressed in a menu.
function M.sample(sampledActions)
    if bridge() then return end
    local permitted = allowed()
    local castingPermitted=permitted and (next(castingActions) or next(castingPhysical)) and hasCastingPermissions() or false
    for key in pairs(actions) do
        local admitted=permitted
        if castingActions[key] then admitted=castingPermitted end
        local pressed=filtered(key, rawAction(key), admitted)
        if sampledActions then sampledActions[key]=pressed end
    end
    for key, read in pairs(physical) do
        local admitted=permitted
        if castingPhysical[key] then admitted=castingPermitted end
        filtered(key, rawPhysical(read), admitted)
    end
end

function M.reset()
    local shared = bridge()
    if shared then return shared.resetGameplayInput() end
    blockedUntilRelease = {}
    for key in pairs(actions) do blockedUntilRelease[key] = true end
    for key in pairs(physical) do blockedUntilRelease[key] = true end
    for key in pairs(filterKeys) do blockedUntilRelease[key] = true end
end

return M
