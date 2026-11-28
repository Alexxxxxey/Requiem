-- Execute the real optional closer against public storage/input/UI boundaries.
-- Native setMode intentionally leaves the Lua stack stale until its event.
-- GUI-consumed keys are represented by physical state without a native trigger.
local base='optional/requiem_ui/scripts/RequiemUI/'
local common=dofile(base..'common.lua')
local expectedDefaults={Interface=true,Container=true,Book=true,Scroll=true,
    Journal=true,Rest=true,QuickKeysMenu=true,Repair=true,Dialogue=true}
local expectedOptional={Barter=true,Companion=true,Alchemy=true,
    Enchanting=true,SpellBuying=true,SpellCreation=true,MerchantRepair=true,
    Recharge=true,Training=true,Travel=true}
local declared={}
assert(#common.closeModes==19)
for _,mode in ipairs(common.closeModes) do
    assert(not declared[mode.id],'duplicate closable mode')
    declared[mode.id]=true
    assert(expectedDefaults[mode.id] or expectedOptional[mode.id],'unexpected closable mode')
    assert((mode.default==true)==(expectedDefaults[mode.id]==true),'unexpected mode default: '..mode.id)
end

local function copy(value)
    if type(value)~='table' then return value end
    local result={};for key,item in pairs(value) do result[key]=copy(item) end;return result
end
local function fixture(saved)
    local f={stack={},pending={},calls=0,physical=false,action=false,reads=0}
    local values=copy(saved or {})
    local sections={}
    for _,name in ipairs({common.settingsGroupKey,common.closeModesGroupKey,'OMWInputBindings'}) do
        local section={values=values[name] or {},subscribers={}}
        values[name]=section.values;sections[name]=section
        function section:get(key) return self.values[key] end
        function section:subscribe(callback) self.subscribers[#self.subscribers+1]=callback end
    end
    f.sections=sections
    function f.change(name,key,value)
        local section=assert(sections[name]);section.values[key]=value
        for _,callback in ipairs(section.subscribers) do callback(name,key) end
    end
    function f.open(...)
        f.stack={...}
    end
    function f.mode() return f.stack[#f.stack] end
    function f.flush()
        for _,stack in ipairs(f.pending) do f.stack=copy(stack) end
        f.pending={}
    end
    function f.snapshot() return copy(values) end
    local keys=setmetatable({Tab=43},{__index=function(_,name)error('Invalid native KEY: '..name)end})
    local modules={
        ['openmw.core']={isWorldPaused=function() return false end},
        ['openmw.async']={callback=function(_,fn)return fn end},
        ['openmw.input']={KEY=keys,isKeyPressed=function(code)
            assert(code==keys.Tab);f.reads=f.reads+1;return f.physical
        end,getBooleanActionValue=function(key)
            assert(key==common.closeActionKey);f.reads=f.reads+1;return f.action
        end},
        ['openmw.storage']={playerSection=function(name)return assert(sections[name],name)end},
        ['openmw.interfaces']={UI={getMode=f.mode,setMode=function(mode)
            assert(mode==nil,'closer may only dismiss modes');f.calls=f.calls+1
            f.pending[#f.pending+1]={}
        end}},
        ['scripts.RequiemUI.common']=common,
        ['scripts.Requiem.guard_common']=dofile('scripts/Requiem/guard_common.lua'),
    }
    local env=setmetatable({require=function(name)return assert(modules[name],name)end},{__index=_G})
    local gate=assert(loadfile('scripts/Requiem/gameplay_input.lua'));setfenv(gate,env)
    modules['scripts.Requiem.gameplay_input']=gate()
    local chunk=assert(loadfile(base..'menu_closer.lua'));setfenv(chunk,env)
    f.closer=chunk()
    function f.frame()
        local closed=f.closer.onFrame();f.flush();return closed
    end
    return f
end

-- Absent settings use the published defaults; only the top mode determines
-- eligibility, but closing it clears the complete stack just like tabToClose.
for name in pairs(expectedDefaults) do
    local f=fixture();assert(f.closer.isEnabled())
    f.open('Dialogue','Interface',name)
    assert(f.closer.closeCurrent() and f.calls==1,name..' should close by default')
    assert(f.mode()==name and #f.stack==3,'public mode must remain stale until the engine event')
    f.flush();assert(f.mode()==nil and #f.stack==0,'all underlying modes must close')
end
for name in pairs(expectedOptional) do
    local f=fixture();f.open('Interface',name)
    assert(not f.closer.closeCurrent() and f.calls==0,name..' must require opt-in')
    f.change(common.closeModesGroupKey,common.closeModeSettingPrefix..name,true)
    assert(f.closer.closeCurrent());f.flush();assert(f.mode()==nil)
end
for name in pairs(expectedDefaults) do
    local f=fixture();f.open(name)
    f.change(common.closeModesGroupKey,common.closeModeSettingPrefix..name,false)
    assert(not f.closer.closeCurrent() and f.calls==0,'explicit false must override a true default')
    f.change(common.closeModesGroupKey,common.closeModeSettingPrefix..name,nil)
    assert(f.closer.closeCurrent(),'removing a mode preference must restore its default')
end
for _,name in ipairs({'Console','MainMenu','Settings','Loading','LoadingWallpaper',
    'CharacterCreation','Name','Race','Class','Birth','Review','LevelUp','RestInBed',
    'Resting','Jail','MessageBox','ConfirmationDialog','UnknownFutureMode'}) do
    local f=fixture();f.open('Interface',name)
    f.change(common.closeModesGroupKey,common.closeModeSettingPrefix..name,true)
    assert(not f.closer.closeCurrent() and f.mode()==name and f.calls==0,
        'an undeclared/system mode cannot become force-closeable: '..name)
    f.physical=true;assert(not f.frame() and f.mode()==name)
end
local f=fixture()
assert(not f.closer.closeCurrent() and f.calls==0,'gameplay without a mode must stay untouched')

-- Master close toggle is independent of the navigation selector and follows
-- current player storage without writes, migrations or an external owner.
f.change(common.settingsGroupKey,common.hubEnabledSettingKey,false)
f.open('Journal');assert(f.closer.closeCurrent(),'disabled hub must not disable menu dismissal')
f.flush();f.open('Journal')
f.change(common.settingsGroupKey,common.closeEnabledSettingKey,false)
assert(not f.closer.isEnabled() and not f.closer.closeCurrent() and f.mode()=='Journal')
f.physical=true;assert(not f.frame() and f.mode()=='Journal')
f.change(common.settingsGroupKey,common.closeEnabledSettingKey,true)
assert(f.closer.isEnabled() and not f.frame(),'enabling while held must not create a fresh press')
f.physical=false;f.frame();f.physical=true
assert(f.frame() and f.mode()==nil)

-- Polling physical state works when GUI swallowed all key/Inventory events.
-- Held input closes once; if another window appears while held it survives.
f=fixture();f.open('Book');f.physical=true
assert(f.frame() and f.mode()==nil and f.calls==1)
assert(not f.frame() and f.calls==1)
f.open('Journal');assert(not f.frame() and f.mode()=='Journal')
f.physical=false;f.frame();f.physical=true
assert(f.frame() and f.mode()==nil and f.calls==2)
f=fixture();f.physical=true;assert(not f.frame())
f.open('Book');assert(not f.frame(),'a press made before the window opened cannot dismiss it later')

-- Current inputBinding presence replaces the physical default. An explicitly
-- cleared binding remains present as an empty table and disables the fallback.
f=fixture();f.change('OMWInputBindings',common.closeBindingSettingKey,{})
f.open('Book');f.physical=true;assert(not f.frame() and f.mode()=='Book')
f.action=true;assert(not f.frame() and f.mode()=='Book','configured gameplay action cannot close an open menu')
f.open('Journal');assert(not f.frame(),'held custom action cannot repeat')
f.action=false;f.frame();f.action=true;assert(not f.frame() and f.mode()=='Journal')
f=fixture();f.open('Book');f.physical=true
f.change('OMWInputBindings',common.closeBindingSettingKey,{device='keyboard',button=14})
assert(not f.frame() and f.mode()=='Book','custom binding replaces initial physical Tab')
f.action=true;assert(not f.frame() and f.mode()=='Book')
f=fixture();f.open('Book');f.action=true
f.change('OMWInputBindings',common.closeBindingSettingKey,{device='keyboard',button=14})
assert(not f.frame(),'binding to an already-held custom action must latch it')
f.action=false;f.frame();f.action=true;assert(not f.frame() and f.mode()=='Book')
f=fixture();f.change('OMWInputBindings',common.closeBindingSettingKey,{})
f.open('Book');f.physical=true
f.change('OMWInputBindings',common.closeBindingSettingKey,nil)
assert(not f.frame(),'restoring default Tab while held must latch it')
f.physical=false;f.frame();f.physical=true;assert(f.frame())

-- Settings and mode callbacks also latch input; no settings notification can
-- turn a held press into an operation, including whole-section notifications.
for _,sectionName in ipairs({common.settingsGroupKey,common.closeModesGroupKey,'OMWInputBindings'}) do
    f=fixture();f.open('Book');f.physical=true
    for _,callback in ipairs(f.sections[sectionName].subscribers) do callback(sectionName,nil) end
    assert(not f.frame() and f.mode()=='Book','storage callback must latch current input')
    f.physical=false;f.frame();f.physical=true;assert(f.frame())
end
f=fixture();f.physical=true;f.closer.resetInput();f.open('Book')
assert(not f.frame(),'load/inactive reset cannot treat held input as a new press')
f.physical=false;f.frame();f.physical=true;assert(f.frame())

-- Recreate the current module using current per-player preferences; no legacy
-- import is required, and settings are read from their independent sections.
f=fixture();f.change(common.closeModesGroupKey,common.closeModeSettingPrefix..'Dialogue',false)
f.change(common.closeModesGroupKey,common.closeModeSettingPrefix..'Book',false)
f.change('OMWInputBindings',common.closeBindingSettingKey,{})
local loaded=fixture(f.snapshot());loaded.closer.resetInput()
loaded.open('Book');assert(not loaded.closer.closeCurrent())
loaded.open('Dialogue');assert(not loaded.closer.closeCurrent(),'a saved dialogue opt-out overrides the default')
loaded.open('Journal');loaded.physical=true
assert(not loaded.frame(),'current saved empty binding must still disable raw Tab')
loaded.action=true;assert(not loaded.frame() and loaded.mode()=='Journal')

-- Explicit configurable keys never dismiss menus, including class-name input.
-- They cannot fall through to default Tab; native Inventory may still call
-- closeCurrent directly for its ordinary UI dismissal route.
for _,mode in ipairs({'ChargenClassCreate','ChargenName','Console','Interface','Book','Barter',
    'Journal','Alchemy','Enchanting','QuickKeysMenu'}) do
    f=fixture();f.change('OMWInputBindings',common.closeBindingSettingKey,{device='keyboard',button=14})
    f.open(mode);f.action=true;f.physical=true
    assert(not f.frame() and f.mode()==mode and f.calls==0,'configured key affected '..mode)
    f.open();assert(not f.frame() and f.calls==0,'blocked close action replayed on menu exit')
end
print('PASS: actual optional menu closer, native/default dismissal, configurable-key menu suppression, full stack, GUI-consumed input, settings/lifecycle latches and current storage')
