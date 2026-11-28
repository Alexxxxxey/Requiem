-- Exercise the actual native-name stage before the separate Requiem class confirmation.
local function read(path)
    local file = assert(io.open(path))
    local text = file:read('*a')
    file:close()
    return text
end

local source = read('scripts/Requiem/chargen_post_editor.lua')
local first = assert(source:find('local function requestNativeClassMenu()', 1, true))
local last = assert(source:find('local function finishCreation()', first, true))
local controllerSource = source:sub(first, last - 1)
local target = assert(source:match("local NATIVE_CLASS_MENU_MODE = '([^']+)'"))
assert(target == 'ChargenClassCreate', 'normal chargen must open native name entry directly')
local modeTables = {}
for name, literal in source:gmatch('local (NATIVE_CLASS_[%w_]+) = (%b{})') do
    modeTables[name] = assert(loadstring('return ' .. literal))()
end

local function editor()
    local env = setmetatable({}, { __index = _G })
    local events, opened, messages = {}, {}, {}
    env.mode = nil
    env.finished = false
    env.snapshot = { id = 'native_class', name = 'Странник', majorSkills = {}, minorSkills = {} }
    env.nativeFirstActive = false
    env.flowStarted, env.classConfirmed, env.completed = false, false, false
    env.nativeNameConfirmed = false
    env.nativeFirstSeen = false
    env.nativeTerminalSeen = false
    env.nativeFirstFrames = 0
    env.nativeFirstExitFrames = 0
    env.NATIVE_CLASS_MENU_MODE = target
    for name, value in pairs(modeTables) do env[name] = value end
    env.DEBUG_CHARGEN_DETAILS = false
    env.requiemDebugEnabled = function() return false end
    env.isFinished = function() return env.finished end
    env.nativeClassSnapshot = function() return env.snapshot, 'unavailable' end
    env.l10n = function(key) return key end
    env.ui = { showMessage = function(message) messages[#messages + 1] = message end }
    env.core = { sendGlobalEvent = function(name, data) events[#events + 1] = { name = name, data = data } end }
    env.I = { UI = {
        getMode = function() return env.mode end,
        setMode = function(mode)
            if env.openError then error('mock native window failed') end
            opened[#opened + 1] = mode
            env.mode = mode
        end,
    } }
    local chunk = assert(loadstring(controllerSource .. '\nreturn { request=requestNativeClassMenu, update=updateNativeFirst }'))
    setfenv(chunk, env)
    local api = chunk()
    local function frame(mode, count)
        env.mode = mode
        for _ = 1, count or 1 do api.update() end
    end
    return env, api, frame, events, opened, messages
end

-- A real Create visit and stable closed frames stage the name, then open our class choices.
do
    local env, api, frame, events, opened = editor()
    api.request()
    assert(opened[1] == target and env.nativeFirstActive)
    api.request()
    assert(#opened == 1, 'duplicate requests must not replace the active dialog')
    frame(target)
    assert(env.nativeTerminalSeen)
    frame(nil, 2)
    assert(#events == 0, 'one transient closed frame must not finish creation')
    frame('Console')
    frame(nil, 2)
    assert(#events == 0, 'other UI modes must reset the stable-exit counter')
    frame(nil)
    assert(#events == 0, 'native name alone must keep GLOBAL class state held')
    assert(env.nativeNameConfirmed and not env.flowStarted,
        'The native-name observer stages the name for the next editor update')
    assert(env.nativeClassId == 'native_class' and env.nativeClassName == 'Странник')
    assert(env.draftClassName == 'Странник' and not env.nativeFirstActive)
    frame(nil, 5)
    api.request()
    assert(env.nativeNameConfirmed and #events == 0 and #opened == 1,
        'active custom class choices must not restart naming or release the held native step')
end

-- Native Back, ready-class and questionnaire routes cannot satisfy name entry.
for _, backwards in ipairs({ 'ChargenClass', 'ChargenClassPick', 'ChargenClassGenerate' }) do
    local env, api, frame, events, opened = editor()
    api.request()
    frame(target)
    frame(backwards)
    assert(opened[#opened] == target and #opened == 2, backwards .. ' must return to name entry')
    assert(not env.nativeTerminalSeen, 'old Create visit must not survive native Back')
    frame(nil, 3)
    assert(#events == 1 and events[1].name == 'Requiem_NativeChargenClassRetry',
        backwards .. ' cancellation must not commit the already-created/default class')
end

-- Returning from the redirected editor can commit; a failed redirect retries.
do
    local env, api, frame, events = editor()
    api.request()
    frame(target)
    frame('ChargenClass')
    frame(target)
    frame(nil, 3)
    assert(#events == 0 and env.nativeNameConfirmed)
    assert(not env.nativeFirstActive)
end
do
    local env, api, frame, events = editor()
    api.request()
    frame(target)
    env.openError = true
    frame('ChargenClass')
    assert(not env.nativeFirstActive and not env.nativeTerminalSeen)
    assert(#events == 1 and events[1].name == 'Requiem_NativeChargenClassRetry')
end

-- Race/Name are allowed navigation, but do not themselves commit a class.
for _, other in ipairs({ 'ChargenRace', 'ChargenName' }) do
    local env, api, frame, events, opened = editor()
    api.request()
    frame(target)
    assert(env.nativeTerminalSeen)
    frame(other)
    assert(#opened == 1 and not env.nativeTerminalSeen)
    frame(nil, 3)
    assert(events[1].name == 'Requiem_NativeChargenClassRetry')
end

-- A whitespace-only name or unavailable record keeps GLOBAL state 11 held.
for _, badName in ipairs({ '', '   \t\n' }) do
    local env, api, frame, events, _, messages = editor()
    env.snapshot.name = badName
    api.request()
    frame(target)
    frame(nil, 3)
    assert(#events == 1 and events[1].name == 'Requiem_NativeChargenClassRetry')
    assert(#messages == 1 and not env.nativeFirstActive)
end
do
    local env, api, frame, events = editor()
    api.request()
    frame(target)
    env.snapshot = nil
    frame(nil, 3)
    assert(events[1].name == 'Requiem_NativeChargenClassRetry')
end

-- Opening errors and timeout retry; completed vanilla creation cannot reopen.
do
    local env, api, _, events = editor()
    env.openError = true
    api.request()
    assert(not env.nativeFirstActive and events[1].name == 'Requiem_NativeChargenClassRetry')
end
do
    local env, api, frame, events = editor()
    api.request()
    frame(nil, 181)
    assert(not env.nativeFirstActive and events[1].name == 'Requiem_NativeChargenClassRetry')
end
do
    local env, api, _, events, opened = editor()
    env.finished = true
    api.request()
    assert(#events == 0 and #opened == 0 and not env.nativeFirstActive)
end

print('PASS: actual native name entry, backward/cancel/blank-name gates and stable exit stage the class name without releasing GLOBAL class hold')
