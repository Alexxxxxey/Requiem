---@omw-context player
-- Native sleep gate and handoff into the single Requiem perk window.
-- Reward rendering/selection lives there; permanent state stays in leveling.
local I = require('openmw.interfaces')
local DEBUG_LOGGING = true
local LEVEL_UP_MODE = 'Interface'
local print = require('scripts.Requiem.debug_log').print
local requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

-- Native sleep/rest level-up interception.
local nativeLevelUpWindow = nil
local nativeLevelUpWindowKey = nil
local nativeLevelUpRequested = false
local nativeLevelUpRegistrationOk = false
local nativeInterceptCooldownFrames = 0

-- Performance: outside an actual level-up window/request, the fallback UI
-- detector does not need to clone the full leveling state every frame.
local idleLevelUpPollElapsed = 0.0
local IDLE_LEVELUP_POLL_SECONDS = 0.20
local presentedLevel = nil

local function levelingInterface()
    return I.RequiemLeveling
end

local function getLevelingState()
    local interface = levelingInterface()
    if not interface or not interface.getState then
        return nil
    end
    return interface.getState()
end


local function containsLevelWord(value)
    if value == nil then
        return false
    end
    return tostring(value):lower():find('level', 1, true) ~= nil
end

local function discoverNativeLevelUpWindow()
    -- OpenMW exports WINDOW as iterable read-only userdata, not a plain table.
    -- Register before sleep can show LevelUp; the delayed mode fallback cannot
    -- prevent the vanilla window from being drawn in the meantime.
    if not I.UI or I.UI.WINDOW == nil then
        return nil, nil
    end

    local bestKey = nil
    local bestValue = nil

    for key, value in pairs(I.UI.WINDOW) do
        if containsLevelWord(key) or containsLevelWord(value) then
            -- Prefer an explicit "up" match when multiple future windows
            -- contain the word "level".
            local text =
                (tostring(key) .. ' ' .. tostring(value)):lower()
            if bestValue == nil or text:find('up', 1, true) then
                bestKey = key
                bestValue = value
                if text:find('up', 1, true) then
                    break
                end
            end
        end
    end

    return bestKey, bestValue
end

local function nativeLevelUpShow()
    -- registerWindow callbacks run in the UI machinery. Do not create/destroy
    -- UI or remove modes from this callback; just queue work for onUpdate.
    nativeLevelUpRequested = true

    if DEBUG_LOGGING then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:SleepLevelUpUI] Native LevelUp window requested | Key: %s | Window: %s | Mode: %s',
            tostring(nativeLevelUpWindowKey),
            tostring(nativeLevelUpWindow),
            tostring(I.UI and I.UI.getMode and I.UI.getMode() or nil)
        )) end
    end
end

local function nativeLevelUpHide()
    if DEBUG_LOGGING then
        if requiemDebugEnabled() then print(
            '[Requiem:SleepLevelUpUI] Native LevelUp window hide callback.'
        ) end
    end
end

local function registerNativeLevelUpOverride()
    if not I.UI or not I.UI.registerWindow then
        if requiemDebugEnabled() then print(
            '[Requiem:SleepLevelUpUI] registerWindow unavailable; using mode-detection fallback.'
        ) end
        return false
    end

    local key, window = discoverNativeLevelUpWindow()
    if window == nil then
        if requiemDebugEnabled() then print(
            '[Requiem:SleepLevelUpUI] No LevelUp-like I.UI.WINDOW entry discovered; using mode-detection fallback.'
        ) end
        return false
    end

    local ok, err = pcall(
        I.UI.registerWindow,
        window,
        nativeLevelUpShow,
        nativeLevelUpHide
    )
    if not ok then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:SleepLevelUpUI] Failed to register native LevelUp override for %s=%s: %s | using mode fallback.',
            tostring(key),
            tostring(window),
            tostring(err)
        )) end
        return false
    end

    nativeLevelUpWindowKey = key
    nativeLevelUpWindow = window
    nativeLevelUpRegistrationOk = true

    if DEBUG_LOGGING then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:SleepLevelUpUI] Registered native LevelUp override | Key: %s | Window: %s',
            tostring(key),
            tostring(window)
        )) end
    end

    return true
end

local function activeModeLooksLikeNativeLevelUp()
    if not I.UI or not I.UI.getMode then
        return false, nil
    end

    local mode = I.UI.getMode()
    if mode == nil or mode == LEVEL_UP_MODE then
        return false, mode
    end

    return containsLevelWord(mode), mode
end

local function interceptNativeSleepLevelUp(trigger)
    local state = getLevelingState()
    if not state then
        return false
    end

    if state.classProfileConfirmed ~= true then
        return false
    end

    local ready =
        state.levelReady == true
        or (
            (tonumber(state.levelXp) or 0.0)
            + 1e-9
            >= (tonumber(state.levelXpRequired) or math.huge)
        )

    if not ready then
        if DEBUG_LOGGING then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:SleepLevelUpUI] Native trigger ignored: Requiem Level is not ready | Trigger: %s',
                tostring(trigger)
            )) end
        end
        return false
    end

    local interface = levelingInterface()
    if not interface or not interface.commitReadyCharacterLevel then
        if requiemDebugEnabled() then print(
            '[Requiem:SleepLevelUpUI] ERROR: commitReadyCharacterLevel interface is unavailable.'
        ) end
        return false
    end

    local nativeMode =
        I.UI and I.UI.getMode and I.UI.getMode() or nil

    local ok, committed = pcall(
        interface.commitReadyCharacterLevel
    )
    if not ok or not committed then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:SleepLevelUpUI] Native trigger reached but commit failed | Trigger: %s | Error/Result: %s',
            tostring(trigger),
            tostring(ok and committed or committed)
        )) end
        return false
    end

    -- The native LevelUp mode was only used as the sleep gate. Drop it before
    -- the Requiem perk window opens its reward page.
    if nativeMode
        and nativeMode ~= LEVEL_UP_MODE
        and I.UI
        and I.UI.removeMode
    then
        pcall(I.UI.removeMode, nativeMode)
    end

    nativeInterceptCooldownFrames = 10

    if DEBUG_LOGGING then
        local after = getLevelingState()
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:SleepLevelUpUI] Intercepted native sleep level-up | Trigger: %s | Removed mode: %s | Character Level: %d | Pending Attr: %d | Pending Resource: %d',
            tostring(trigger),
            tostring(nativeMode),
            after and math.floor(
                tonumber(after.characterLevel) or -1
            ) or -1,
            after and math.floor(
                tonumber(after.pendingAttributePoints) or -1
            ) or -1,
            after and math.floor(
                tonumber(after.pendingResourceChoices) or -1
            ) or -1
        )) end
    end

    return true
end

local function onUpdate(dt)
    if nativeInterceptCooldownFrames > 0 then nativeInterceptCooldownFrames = nativeInterceptCooldownFrames - 1 end
    idleLevelUpPollElapsed = idleLevelUpPollElapsed + math.max(0, tonumber(dt) or 0)
    if not nativeLevelUpRequested and idleLevelUpPollElapsed < IDLE_LEVELUP_POLL_SECONDS then return end
    idleLevelUpPollElapsed = 0
    if nativeLevelUpRequested then
        nativeLevelUpRequested = false
        interceptNativeSleepLevelUp('registerWindow')
    elseif nativeInterceptCooldownFrames <= 0 then
        local native, mode = activeModeLooksLikeNativeLevelUp()
        if native then interceptNativeSleepLevelUp('mode:' .. tostring(mode)) end
    end
    local state = getLevelingState()
    if not state or state.classProfileConfirmed ~= true then return end
    if (tonumber(state.pendingAttributePoints) or 0) + (tonumber(state.pendingResourceChoices) or 0) <= 0 then
        presentedLevel = nil
        return
    end
    if presentedLevel == state.characterLevel then return end
    local menu = I.RequiemPerkMenu
    if menu and menu.isOpen and menu.isOpen() then
        presentedLevel = state.characterLevel
    elseif menu and menu.show and I.UI and I.UI.getMode() == nil then
        if menu.show() then presentedLevel = state.characterLevel end
    end
end
registerNativeLevelUpOverride()
return {engineHandlers={onUpdate=onUpdate,
    onLoad=function()presentedLevel=nil;nativeLevelUpRequested=false;nativeInterceptCooldownFrames=0 end,
    onInactive=function()presentedLevel=nil end}}
