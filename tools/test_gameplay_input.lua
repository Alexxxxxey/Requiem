-- Separate attached-script module instances share one live PLAYER input owner.
local f=assert(io.open('scripts/Requiem/gameplay_input.lua'))
local source=f:read('*a');f:close()
local common=require('scripts.Requiem.guard_common')
local values,mode,paused={},nil,false
local input={getBooleanActionValue=function(key)return values[key]==true end}
local UI={getMode=function()return mode end}
local I={UI=UI}
local core={isWorldPaused=function()return paused end}
local native={finished=true,paperReady=false,controls=true,magic=true,window=true}
I.RequiemLeveling={isGameplayReady=function()return native.finished or native.paperReady end}
local Player={CONTROL_SWITCH={Controls='controls',Magic='magic'},
    isCharGenFinished=function()return native.finished end,
    getControlSwitch=function(_,key)return native[key]end}
local function module()
    local progress
    local env=setmetatable({require=function(name)
        if name=='openmw.input'then return input end
        if name=='openmw.core'then return core end
        if name=='openmw.interfaces'then return I end
        if name=='scripts.Requiem.guard_common'then return common end
        if name=='scripts.Requiem.chargen_progress'then return progress end
        if name=='openmw.types'then return {Player=Player}end
        if name=='openmw.self'then return {}end
        error(name)
    end},{__index=_G})
    local chunk=assert(loadfile('scripts/Requiem/chargen_progress.lua'));setfenv(chunk,env);progress=chunk()
    local chunk=assert(loadstring(source));setfenv(chunk,env);return chunk()
end
local function publish(owner)
    owner.own()
    I.RequiemSprintInput={
        isGameplayInputAllowed=owner.allowed,readGameplayAction=owner.booleanAction,
        isCastingInputAllowed=owner.castingAllowed,registerCastingGameplayAction=owner.registerCastingAction,
        isMenuNavigationAllowed=owner.menuAllowed,
        filterGameplayInput=owner.filter,registerGameplayMenu=owner.registerMenu,
        unregisterGameplayMenu=owner.unregisterMenu,registerPhysicalGameplayInput=owner.registerPhysical,
        resetGameplayInput=owner.reset,
    }
end
local owner=module();publish(owner)
local a,b=module(),module()
local action=common.perkMenuActionKey
values[action]=true
assert(a.booleanAction(action)and b.booleanAction(action))
values[action]=false;owner.sample()

for _,name in ipairs({'Interface','Barter','Console','Journal','Dialogue','MainMenu',
    'ChargenName','ChargenRace','ChargenClassCreate','ChargenBirthSign','ChargenReview',
    'Alchemy','Repair','Enchanting','Container','SpellBuying','LevelUp','UnknownForeignMenu'})do
    mode=name;values[action]=true
    -- Only the shared frame owner runs here. The paused onUpdate consumer does not.
    owner.sample()
    assert(not a.allowed()and not b.booleanAction(action),name)
    assert(input.getBooleanActionValue(action),'reader modified native/raw input')
    mode=nil
    assert(a.allowed()and not a.booleanAction(action)and not b.booleanAction(action),'held replay: '..name)
    values[action]=false;owner.sample();assert(not a.booleanAction(action))
    values[action]=true;assert(b.booleanAction(action),'fresh press lost: '..name)
    values[action]=false;owner.sample()
end

-- Strict read-only userdata UI is valid; do not gate on type(UI)=='table'.
local proxy=newproxy(true)
getmetatable(proxy).__index=function(_,key)if key=='getMode'then return UI.getMode end end
I.UI=proxy;assert(a.allowed())
mode='Console';assert(not a.allowed());mode=nil;I.UI=UI
I.UI=nil;assert(not a.allowed());I.UI=UI
local getMode=UI.getMode;UI.getMode=function()error('unavailable mode')end
assert(not a.allowed());UI.getMode=getMode
paused=true;values[action]=true;owner.sample();paused=false
assert(not b.booleanAction(action));values[action]=false;owner.sample()

-- A custom window blocks immediately, before Interface propagates to the UI.
local open=true
a.registerMenu('crafting',function()return open end)
values[action]=true
assert(not b.allowed()and not b.booleanAction(action))
open=false
assert(a.allowed()and not b.booleanAction(action))
values[action]=false;owner.sample()
a.unregisterMenu('crafting')

-- Native tutorial UI is governed by native window permissions, independently
-- of the later gameplay-action unlock. Ordinary custom windows still exclude it.
local finished=false
owner.registerMenu('native-chargen',function()return not finished end,true)
values[action]=true;owner.sample()
assert(not a.allowed() and not b.booleanAction(action))
assert(a.menuAllowed() and b.menuAllowed(),'native UI should not wait for tutorial completion')
mode='ChargenClassCreate';assert(not a.menuAllowed());mode=nil
open=true;a.registerMenu('early-class',function()return open end)
assert(not b.menuAllowed(),'custom editor before native mode propagation must still block navigation')
open=false;assert(b.menuAllowed());a.unregisterMenu('early-class')
paused=true;assert(not a.menuAllowed());paused=false
finished=true;owner.sample();assert(not b.booleanAction(action),'unlock replayed a held gameplay action')
values[action]=false;owner.sample();values[action]=true;assert(a.booleanAction(action))
values[action]=false;owner.sample();owner.unregisterMenu('native-chargen')

-- Physical providers are sampled separately from their unbound Boolean actions.
local physicalDown=false
local physicalKey=common.meleeContactMarkActionKey..':physical'
a.registerPhysical(physicalKey,function()return physicalDown end)
values[common.meleeContactMarkActionKey]=false
physicalDown=true;mode='Console';owner.sample();mode=nil;owner.sample()
assert(not b.filter(physicalKey,true),'Boolean sample cleared physical latch')
physicalDown=false;owner.sample();physicalDown=true
assert(b.filter(physicalKey,true))
mode='ChargenClassCreate'
assert(not a.allowed()) -- live gate absorbs held input even before sample()
mode=nil;assert(not b.filter(physicalKey,true))
physicalDown=false;owner.sample()

-- Registration before publication and after owner reload reaches the new owner.
I.RequiemSprintInput=nil
local early=module();local pending=true
early.registerMenu('early',function()return pending end)
local nextOwner=module();publish(nextOwner)
assert(not early.allowed())
pending=false;assert(b.allowed())
early.unregisterMenu('early')
values[action]=true;a.reset();assert(not b.booleanAction(action))
values[action]=false;nextOwner.sample();values[action]=true;assert(a.booleanAction(action))

-- Reset also re-arms caller-filtered aliases without Boolean-sampling them.
assert(a.filter('raw-callback-alias',true))
a.reset();nextOwner.sample()
assert(not b.filter('raw-callback-alias',true),'reset forgot a filter-only held key')
assert(not b.filter('raw-callback-alias',false))
assert(a.filter('raw-callback-alias',true),'fresh alias press after reset was lost')

-- Papers unlock ordinary actions, while native Magic access still gates spell
-- input. Test both frame orders and both action classes during the same hold.
do
    native.finished=false;native.paperReady=false;native.controls=true;native.magic=true;native.window=true
    UI.WINDOW={Magic='Magic'}
    UI.getWindowsForMode=function()return native.window and {Magic='Magic'}or {}end
    local shared=module();publish(shared)
    local cast,other=module(),module()
    shared.registerMenu('native-chargen',function()return not I.RequiemLeveling.isGameplayReady() end,true)
    cast.registerCastingAction(common.quickCastActionKey)
    local use=false
    cast.registerPhysical('tutorial-ready-use',function()return use end,true)
    values[common.quickCastActionKey]=true;use=true
    shared.sample()
    assert(cast.castingBlocked() and not cast.booleanAction(common.quickCastActionKey))
    assert(not other.allowed(),'native Magic access alone cannot bypass the paper-stage commit')
    native.window=false;native.paperReady=true
    assert(other.allowed() and cast.castingBlocked(),'paper-stage action unlock must preserve the ring Magic permission')
    values[action]=false;shared.sample();values[action]=true
    assert(cast.castingBlocked() and other.booleanAction(action),
        'blocked pre-ring spell input relatched an allowed ordinary action')
    values[action]=false;shared.sample()
    native.window=true
    assert(cast.castingAllowed() and not cast.booleanAction(common.quickCastActionKey)
        and not cast.filter('tutorial-ready-use',use),'unlock must not replay a held casting key')
    values[common.quickCastActionKey]=false;use=false;shared.sample()
    for _,ownerFirst in ipairs({true,false})do
        values[common.quickCastActionKey]=true;use=true
        if ownerFirst then shared.sample()end
        assert(other.allowed() and not other.blocked(),'ordinary shortcuts must unlock after the paper-stage commit')
        assert(cast.castingAllowed() and cast.booleanAction(common.quickCastActionKey)
            and cast.filter('tutorial-ready-use',use),'generic gate relatched a permitted tutorial cast')
        if not ownerFirst then shared.sample()end
        assert(cast.booleanAction(common.quickCastActionKey) and cast.filter('tutorial-ready-use',use))
        values[common.quickCastActionKey]=false;use=false;shared.sample()
    end
    values[common.quickCastActionKey]=true;use=true;native.magic=false;shared.sample()
    assert(cast.castingBlocked())
    native.magic=true
    assert(not cast.booleanAction(common.quickCastActionKey) and not cast.filter('tutorial-ready-use',use))
    values[common.quickCastActionKey]=false;use=false;shared.sample()
    for _,missing in ipairs({'window','controls','magic'})do
        native[missing]=false
        assert(cast.castingBlocked(),'missing native casting permission: '..missing)
        native[missing]=true
    end
    shared.registerMenu('another-gameplay-only',function()return true end,true)
    assert(cast.castingBlocked(),'casting must not bypass an unrelated gameplay-only guard')
    shared.unregisterMenu('another-gameplay-only')
    local custom=true;other.registerMenu('starting-spell-window',function()return custom end)
    assert(cast.castingBlocked(),'class/starting spell custom windows remain blocked before native mode propagates')
    custom=false;other.unregisterMenu('starting-spell-window')
    mode='Console';values[common.quickCastActionKey]=true;use=true;shared.sample()
    assert(cast.castingBlocked())
    mode=nil;assert(not cast.booleanAction(common.quickCastActionKey)and not cast.filter('tutorial-ready-use',use))
    values[common.quickCastActionKey]=false;use=false;shared.sample()
    native.finished=true;native.paperReady=false;shared.unregisterMenu('native-chargen')
end
print('PASS: isolated script caches, central paused-frame sampling, all menu modes, text/raw preservation, live focus, physical latches and owner reload')
print('PASS paper-stage input: ordinary unlock, additional native Magic window/control permissions, both sampler orders, unlock/control/menu held-key latches and custom/foreign guards')
