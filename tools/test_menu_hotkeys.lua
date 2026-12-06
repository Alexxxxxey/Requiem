-- Production opener handlers + the real shared gameplay-input filter. The
-- renderer/service payloads are spies; they retain their independent tests.
local function read(path)
    local file=assert(io.open(path));local source=file:read('*a');file:close();return source
end
local cases={
    {name='perks',path='scripts/Requiem/perk_stats_autopen.lua',handler='onUpdate',next='return {',action='perkMenuActionKey'},
    {name='smithing',path='scripts/Requiem/smithing_upgrade.lua',handler='onFrame',next='local function onMouseWheel',action='smithingActionKey'},
    {name='enchanting',path='scripts/Requiem/enchanting_player.lua',handler='onUpdate',next='local interface=',action='enchantingActionKey'},
    {name='cooking',path='scripts/Requiem/cooking_player.lua',handler='onUpdate',next='local interface=',action='cookingActionKey'},
}
local modes={'ChargenName','ChargenRace','ChargenClass','ChargenClassCreate','ChargenBirth','ChargenReview',
    'Interface','Inventory','Container','Barter','Journal','Console','Dialogue','Alchemy','Enchanting',
    'SpellBuying','SpellCreation','Repair','MerchantRepair','Recharge','Training','Travel',
    'QuickKeysMenu','MainMenu','Settings','LevelUp','Book','Scroll','FutureUnknownMenu'}

local function fixture(case)
    local state={pressed=false,paused=false,finished=true,mode=nil,opens=0,closes=0}
    local core={isWorldPaused=function()return state.paused end,
        getRealTime=function()return 0 end,getSimulationTime=function()return 0 end}
    local input={getBooleanActionValue=function()return state.pressed end}
    local I={UI={getMode=function()return state.mode end,
        addMode=function(mode)state.mode=mode end},
        RequiemLeveling={getState=function()return {classProfileConfirmed=state.finished}end}}
    local common={[case.action]=case.name}
    local modules={['openmw.core']=core,['openmw.input']=input,['openmw.interfaces']=I,
        ['scripts.Requiem.guard_common']=common,
        ['openmw.self']={},['openmw.types']={Player={isCharGenFinished=function()return state.finished end}}}
    local function module(path)
        local chunk=assert(loadfile(path))
        setfenv(chunk,setmetatable({require=function(name)return assert(modules[name],'Unexpected module '..name)end},{__index=_G}))
        return chunk()
    end
    local gameplayInput=module('scripts/Requiem/gameplay_input.lua')
    state.sample=gameplayInput.sample
    local env={enabled=true,gameplayInput=gameplayInput,common=common,I=I,core=core,
        hubHints={onFrame=function()end},windows={onFrame=function()end},
        craftingUi={},logicalViewport=function()return {x=800,y=600} end,layoutViewportWidth=800,layoutViewportHeight=600,
        staffProfilesReady=true,applyWeaponChargeEfficiency=function()end,
        keyWasDown=false,enchantKeyWasDown=false,portablePressedLastFrame=false,wasPressed=false,
        ownsMode=false,ownsInterfaceMode=false,modeGuardUntil=0,
        portableModeEnabled=function()return true end,chargenReady=function()return state.finished end,
        requiemDebugEnabled=function()return false end}
    local function open()
        state.opens=state.opens+1;state.mode='Interface';env.element={layout={}}
    end
    env.destroyUi=function()state.closes=state.closes+1;env.element=nil end
    env.openMenu,env.openHub=open,open
    env.menu={show=function()if env.element then env.destroyUi()else open()end end}
    local source=read(case.path)
    local start=assert(source:find('local function '..case.handler..'()',1,true))
    local stop=assert(source:find('\n'..case.next,start,true))
    local chunk=assert(loadstring(source:sub(start,stop-1)..'\nreturn '..case.handler,case.path..':'..case.handler))
    setfenv(chunk,setmetatable(env,{__index=_G}))
    local handler=chunk()
    local function tick(pressed,mode)
        state.pressed=pressed
        if mode~=false then state.mode=mode end
        handler()
    end
    return state,env,tick
end

for _,case in ipairs(cases)do
    for _,mode in ipairs(modes)do
        local state,env,tick=fixture(case)
        tick(false,nil)
        tick(true,mode)
        assert(state.opens==0 and state.closes==0 and state.mode==mode,case.name..' handled a gameplay hotkey in '..mode)
        tick(true,nil)
        assert(state.opens==0,case.name..' replayed a menu press after closing '..mode)
        tick(false,nil);tick(true,nil)
        assert(state.opens==1 and state.mode=='Interface',case.name..' did not resume on a fresh gameplay press')
        tick(false,false);tick(true,false)
        assert(state.opens==1 and state.closes==0 and env.element,case.name..' toggled its own open window')
    end
    local state,_,tick=fixture(case)
    tick(false,nil)
    state.paused=true;tick(true,nil)
    assert(state.opens==0,case.name..' opened while paused')
    state.paused=false;tick(true,nil)
    assert(state.opens==0,case.name..' replayed a paused press')
    tick(false,nil);tick(true,nil);assert(state.opens==1)
    -- onUpdate may not run while paused: the common PLAYER frame sampler must
    -- consume the action even when this opener never observes the menu frame.
    state,_,tick=fixture(case)
    tick(false,nil)
    state.mode='Console';state.pressed=true;state.sample()
    tick(true,nil)
    assert(state.opens==0,case.name..' replayed a sampled menu press without an onUpdate')
    tick(false,nil);tick(true,nil);assert(state.opens==1)
end
print('PASS: four production menu-hotkey handlers ignore every menu, own-window toggles and pause; blocked holds require release before fresh gameplay input')
