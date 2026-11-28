#!/usr/bin/env python3
"""Exercise the installed public UI interface with a small native-host model.

No game, saves or network are used. The model follows OpenMW0.51's
WindowManager::pushGuiMode/GuiModeState::update and WindowBase::setVisible:
only Interface is refused before native permissions; disabled Alchemy never
opens. Native rendering and focus still need separate in-game acceptance.
"""
import json
import os
from pathlib import Path
import tempfile

from check_project import library_runner


BUILTIN = Path(os.environ.get(
    'REQUIEM_OPENMW_RESOURCES', '/Applications/OpenMW.app/Contents/Resources/resources'
)) / 'vfs/scripts/omw/ui.lua'


def main():
    if not BUILTIN.is_file():
        print('SKIP: installed OpenMW public UI implementation unavailable')
        return
    source = BUILTIN.read_text()
    impl = source.split('local function setMode(mode, options)', 1)[1].split('local function addMode', 1)[0]
    assert impl.index('updateHidden(mode, options)') < impl.index('ui._setUiModeStack')
    assert 'for _, w in pairs(ui._getAllowedWindows(mode))' in source
    script = r'''
local queue, trace, events = {}, {}, {}
local stack, disabled = {}, {}
local native = {Alchemy=false, MainMenu=false, alchemyOpens=0, inventoryAllowed=false}
local handlers
local engineUi = {
    _getAllUiModes=function() return {Interface='Interface', MainMenu='MainMenu', Alchemy='Alchemy'} end,
    _getAllWindowIds=function() return {Alchemy='Alchemy'} end,
    _getAllowedWindows=function(mode) return mode == 'Alchemy' and {Alchemy='Alchemy'} or {} end,
    _getUiModeStack=function() return stack end,
    _isWindowVisible=function(name) return native[name] == true end,
}
engineUi._setWindowDisabled = function(name, state)
    queue[#queue+1] = function()
        trace[#trace+1] = 'disable:'..name..':'..tostring(state)
        disabled[name] = state
    end
end
engineUi._setUiModeStack = function(modes)
    local nextStack = {}; for i, mode in ipairs(modes) do nextStack[i] = mode end
    queue[#queue+1] = function()
        trace[#trace+1] = 'stack'
        native.Alchemy, native.MainMenu = false, false
        stack = {}
        for _, mode in ipairs(nextStack) do
            if mode ~= 'Interface' or native.inventoryAllowed then stack[#stack+1] = mode end
        end
        local mode = stack[#stack]
        native.MainMenu = mode == 'MainMenu'
        native.Alchemy = mode == 'Alchemy' and not disabled.Alchemy
        if native.Alchemy then native.alchemyOpens = native.alchemyOpens + 1 end
    end
end
package.loaded['openmw.ui'] = engineUi
package.loaded['openmw.util'] = {makeStrictReadOnly=function(v) return v end, makeReadOnly=function(v) return v end}
package.loaded['openmw.self'] = {sendEvent=function() end}
package.loaded['openmw.core'] = {sendGlobalEvent=function(name, tag) events[#events+1] = {name,tag} end}
package.loaded['openmw.ambient'] = {playSound=function() error('host must not play menu sounds') end}
local loaded = dofile(BUILTIN_PATH)
local api = loaded.interface
handlers = loaded.engineHandlers
local function flush()
    for _, action in ipairs(queue) do action() end
    queue = {}
    handlers._onUiModeChanged(true)
end
api.setMode('Interface', {windows={}})
flush()
assert(api.getMode() == nil and not native.inventoryAllowed, 'unfinished native Inventory permission must stay closed')

api.setMode('MainMenu', {windows={}})
flush()
assert(api.getMode() == 'MainMenu' and native.MainMenu, 'reproduce unfilterable native Escape menu')

-- Requiem's ordinary gameplay-menu policy makes Alchemy real time. A chargen
-- owner must acquire its own Pause tag, not change that shared policy.
api.setPauseOnMode('Alchemy', false)
trace = {}
api.setMode('Alchemy', {windows={}})
assert(#queue == 2, 'window disable must be queued separately before mode push')
flush()
assert(trace[1] == 'disable:Alchemy:true' and trace[2] == 'stack')
assert(api.getMode() == 'Alchemy' and not native.MainMenu and not native.Alchemy)
assert(native.alchemyOpens == 0 and not native.inventoryAllowed, 'hidden host must not initialize gameplay or grant permissions')
assert(events[#events][1] == 'Unpause' and events[#events][2] == 'ui')

api.removeMode('Alchemy')
flush()
assert(api.getMode() == nil and not native.Alchemy and not native.MainMenu)
api.setMode('Alchemy')
flush()
assert(native.Alchemy and native.alchemyOpens == 1, 'ordinary later Alchemy must be restored by the public API')
print('PASS: installed public UI hides Alchemy before native push; MainMenu counterexample, native permissions, pause-policy caveat and later ordinary Alchemy preserved')
'''.replace('BUILTIN_PATH', json.dumps(str(BUILTIN)))
    with tempfile.TemporaryDirectory(prefix='requiem-chargen-host-') as directory:
        path = Path(directory) / 'host.lua'
        path.write_text(script)
        library_runner()(path, True)


if __name__ == '__main__':
    main()
