-- Actual Use binding, frame interruption and cleanup functions, with the real
-- shared input helper. Cast executors/animation/payment are counted boundaries.
local file=assert(io.open('scripts/Requiem/casting_controller_player.lua'))
local source=file:read('*a');file:close()
local makeInput=dofile('tools/gameplay_input_test_fixture.lua')
local function fixture(tutorial)
    local s={mode=nil,paused=false,quick=false,use=false,quickStarts=0,readyStarts=0,
        quickEnds=0,readyEnds=0,releases=0,refunds={},cancels=0,finishes=0,pulses=0}
    local I={UI={getMode=function()return s.mode end},
        RequiemChannelScrolls={selected=function()return nil end,
            finish=function()s.finishes=s.finishes+1 end}}
    local core={isWorldPaused=function()return s.paused end}
    local input={getBooleanActionValue=function(key)return key=='quick'and s.quick or key=='Use'and s.use or false end,
        bindAction=function(key,fn)assert(key=='Use');s.useBinding=fn end}
    local env={I=I,core=core,input=input,common={quickCastActionKey='quick'},READY_USE_INPUT='RequiemPreparedUse',
        cfg={},currentCastMode='none',nativePulsePhase=0,rawQuickCast=false,lastRawQuickCast=false,
        rawReadyCast=false,lastRawReadyCast=false,rawResolvedUse=false,
        self={controls={use=7},ATTACK_TYPE={NoAttack=0}},
        profiles={get=function()return {type='release'}end},spellStance=function()return true end,
        selectedSpellId=function()return 'fixture-spell'end,selectedStaffEnchantment=function()return false end,
        channelSpellProvider=function()return nil end,async={callback=function(_,fn)return fn end},
        requiemDebugEnabled=function()return false end,nativeOsscQuickCastPressed=function()return false end,
        osscApiReady=function()return true end,castingStatus={blocksMagic=function()return false end,magicAttempt=function()return true end,blocksSpell=function()return false end},
        updateScrollRelease=function()end,number=function(value,default)return tonumber(value)or default end,
        updateHeld=function()end,updateReadyHeld=function()end,
        stopPreparedAudio=function()end,stopCastingVfx=function()end,
        setRitualMovementLocked=function()end}
    local native
    if tutorial then
        s.finished,s.paperReady,s.controls,s.magic,s.magicWindow=false,false,true,true,false
        I.RequiemLeveling={isGameplayReady=function()return s.finished or s.paperReady end}
        I.UI.WINDOW={Magic='Magic'}
        I.UI.getWindowsForMode=function()return s.magicWindow and {Magic='Magic'}or {}end
        native={self=env.self,types={Player={CONTROL_SWITCH={Controls='controls',Magic='magic'},
            isCharGenFinished=function()return s.finished end,
            getControlSwitch=function(_,key)return s[key]end}}}
    end
    env.gameplayInput=makeInput(I,core,input,env.common,native)
    if tutorial then env.gameplayInput.registerMenu('native-chargen',function()return not I.RequiemLeveling.isGameplayReady() end,true)end
    env.gameplayInput.registerCastingAction(env.common.quickCastActionKey)
    env.gameplayInput.registerPhysical(env.READY_USE_INPUT,function()return env.rawResolvedUse end,true)
    env.setChannel=function(active)
        assert(active==false,'menu cleanup started a channel')
        s.cancels=s.cancels+1;env.channelPreparation=nil
    end
    env.stopPreparationAnimation=function(_,release)
        assert(release==false,'menu cleanup released a prepared animation');s.cancels=s.cancels+1
    end
    env.refundReservedMagicCost=function(token)
        s.refunds[token]=(s.refunds[token]or 0)+1
    end
    env.setCastMode=function(mode,reason)env.currentCastMode=mode;s.reason=reason end
    env.beginPress=function()s.quickStarts=s.quickStarts+1 end
    env.beginReadyPress=function()s.readyStarts=s.readyStarts+1 end
    env.endPress=function()s.quickEnds=s.quickEnds+1;s.releases=s.releases+1 end
    env.endReadyPress=function()s.readyEnds=s.readyEnds+1;s.releases=s.releases+1 end
    env.applyNativePulse=function()s.pulses=s.pulses+1 end
    setmetatable(env,{__index=_G})
    local function install(first,last)
        local body=assert(source:match('(local function '..first..'%b().-)\nlocal function '..last),first)
        local chunk=assert(loadstring(body..'\nreturn '..first));setfenv(chunk,env);env[first]=chunk()
    end
    for _,pair in ipairs({{'actionValue','readRequiemQuickCast'},
        {'readRequiemQuickCast','nativeOsscQuickCastPressed'},
        {'bindReadyAction','setCastMode'},{'resetPressState','beginPress'},
        {'resetReadyState','beginReadyPress'},{'resetInput','parseCastingState'},
        {'onFrame','onUpdate'}})do install(pair[1],pair[2])end
    local gate=assert(source:match('local function blocksMagickaRegeneration%(%)\n(.-)\nend\n\nreturn {'))
    local gateChunk=assert(loadstring('return function()\n'..gate..'\nend'));setfenv(gateChunk,env)
    env.blocksMagickaRegeneration=gateChunk()
    assert(env.bindReadyAction())
    local function frame(quick,use)
        s.quick,s.use=quick,use
        local native=s.useBinding(nil,use)
        env.onFrame(.01)
        return native
    end
    return s,env,frame
end
local modes={'ChargenName','ChargenRace','ChargenClass','ChargenClassCreate','ChargenBirth','ChargenReview',
    'Interface','Container','Barter','Journal','Console','Dialogue','Alchemy','Enchanting',
    'SpellBuying','SpellCreation','Repair','MerchantRepair','Recharge','Training','Travel',
    'QuickKeysMenu','MainMenu','Settings','LevelUp','Book','Scroll','UnknownFutureMenu'}
-- Run the actual Use/controller frame during unfinished native chargen. The
-- paper-stage commit and ring's Magic-window permission own the early unlock.
for _,route in ipairs({'quick','ready'})do
    local s,e,frame=fixture(true)
    frame(true,true)
    assert(s.quickStarts==0 and s.readyStarts==0)
    s.paperReady=true;frame(true,true)
    assert(e.gameplayInput.allowed() and s.quickStarts==0 and s.readyStarts==0,
        'paper-stage gameplay unlock bypassed native Magic access')
    s.magicWindow=true;frame(true,true)
    assert(s.quickStarts==0 and s.readyStarts==0,'Magic-menu unlock replayed a prior held input')
    frame(false,false)
    assert(e.gameplayInput.allowed(),'ordinary gameplay shortcuts should unlock at the committed paper stage')
    frame(route=='quick',route=='ready')
    assert((route=='quick' and s.quickStarts==1 and s.readyStarts==0)
        or (route=='ready' and s.readyStarts==1 and s.quickStarts==0),
        'Casting remained blocked after the native tutorial Magic unlock: '..route)
    s.mode='Console';frame(true,true)
    local quick,ready=s.quickStarts,s.readyStarts
    s.mode=nil;frame(true,true)
    assert(s.quickStarts==quick and s.readyStarts==ready,'a tutorial menu hold replayed casting')
end
for _,mode in ipairs(modes)do
    local s,e,frame=fixture()
    s.mode=mode
    assert(frame(true,true)==true,'native Use must remain available for text/UI input: '..mode)
    assert(not e.rawReadyCast and not e.rawQuickCast and s.quickStarts==0 and s.readyStarts==0
        and s.releases==0 and s.pulses==0 and next(s.refunds)==nil,'typing started/paid/released magic: '..mode)
    s.mode=nil;frame(true,true)
    assert(s.quickStarts==0 and s.readyStarts==0,'menu hold replayed after closing '..mode)
    frame(false,false);frame(true,false);assert(s.quickStarts==1)
    -- A distinct fixture isolates the ordinary Use hold from Quick release.
    s,e,frame=fixture();s.mode=mode;frame(false,true);s.mode=nil;frame(false,true)
    assert(s.readyStarts==0);frame(false,false);frame(false,true);assert(s.readyStarts==1)
end
-- A different UI handler may acquire a mode after action resolution but before
-- this controller's frame. The interruption must latch that already-read Use.
do
    local s,e,frame=fixture()
    s.quick,s.use=true,true
    assert(s.useBinding(nil,true)==false and e.rawReadyCast)
    s.mode='Console';e.onFrame(.01)
    s.mode=nil;frame(true,true)
    assert(s.quickStarts==0 and s.readyStarts==0,'mode opened between Use resolution and onFrame replayed a held cast')
    frame(false,false);frame(false,true);assert(s.readyStarts==1)
end
do
    local s,e,frame=fixture()
    e.currentCastMode='ready';e.rawReadyCast,e.lastRawReadyCast=true,true
    s.mode='Console';frame(false,false) -- physical key-up was seen in the menu
    s.mode=nil;frame(false,true)
    assert(s.readyStarts==1,'a genuine fresh Use after a menu-observed release was swallowed')
end
for _,kind in ipairs({'quick','ready','channel','scroll','pulse'})do
    local s,e,frame=fixture()
    e.currentCastMode='empowered-ready'
    e.rawQuickCast,e.lastRawQuickCast,e.rawReadyCast,e.lastRawReadyCast=true,true,true,true
    if kind=='quick'then
        e.pressSpellId='fixture';e.pressKind='profiled-release';e.preparationAnimationStarted=true
        e.pressCostReservation='quick-reservation'
    elseif kind=='ready'then
        e.readySpellId='fixture';e.readyProfile={};e.readyAnimationStarted=true
        e.readyCostReservation='ready-reservation'
    elseif kind=='channel'then
        e.pressKind='channel';e.pressProvider='fixture';e.readyChannelProvider='fixture'
        e.channelPreparation={}
    elseif kind=='scroll'then
        e.readyScrollSource={kind='scroll'};e.pendingScrollRelease={};e.readyReleasePending=true
    else e.nativePulsePhase=1 end
    s.mode='ChargenClassCreate'
    assert(frame(false,false)==false)
    assert(e.currentCastMode=='none' and e.nativePulsePhase==0 and not e.pendingScrollRelease
        and not e.readyReleasePending and not e.rawReadyCast and not e.lastRawReadyCast
        and not e.rawQuickCast and not e.lastRawQuickCast and e.self.controls.use==0)
    assert(s.quickEnds==0 and s.readyEnds==0 and s.releases==0 and s.pulses==0,
        'menu interruption became a cast release: '..kind)
    if kind=='quick'or kind=='ready'then assert(s.refunds[kind..'-reservation']==1)end
    if kind=='scroll'then assert(s.finishes==1)end
    frame(false,false)
    if kind=='quick'or kind=='ready'then assert(s.refunds[kind..'-reservation']==1,'refunded twice')end
end
do
    local s,e=fixture()
    local weapon={recordId='fixture-staff'}
    local applications=0
    e.Actor={EQUIPMENT_SLOT={CarriedRight=1},STANCE={Weapon=2},
        getEquipment=function()return weapon end,getStance=function()return 2 end}
    e.require=function(name)
        assert(name=='scripts.Requiem.staff_profiles')
        return {forItem=function()return {kind='spell',spellId='fixture-spell'}end}
    end
    e.executeProfiledRelease=function()applications=applications+1;return true end
    local body=assert(source:match('releaseStaff=(function%b().-)\n        end,\n        interrupt'))..'\nend'
    local chunk=assert(loadstring('return '..body));setfenv(chunk,e)
    local release=chunk()
    for _,mode in ipairs(modes)do
        s.mode=mode;assert(release(weapon,weapon.recordId)==false and applications==0,
            'staff direct release escaped the menu interruption: '..mode)
    end
    s.mode=nil;assert(release(weapon,weapon.recordId)==true and applications==1)
end
local s,e,frame=fixture()
s.paused=true;assert(frame(true,true)==true);s.paused=false;frame(true,true)
assert(s.quickStarts==0 and s.readyStarts==0 and s.releases==0,'pause hold replayed')
frame(false,false);frame(false,true);assert(s.readyStarts==1)
print('PASS: actual casting Use/frame/reset preserve UI input, reject all menus, never release casts on interruption, refund once and require fresh Quick/Use presses')

-- Actual menu/input cancellation must release the same ownership predicate
-- read by Magicka regeneration; a held key alone cannot reacquire it.
do
    for _,kind in ipairs({'quick','prepared','channel'})do
        local s,e,frame=fixture()
        if kind=='quick'then
            e.pressKind='profiled-release';e.pressSpellId='fixture-spell';e.preparationAnimationStarted=true
        elseif kind=='prepared'then
            e.readyProfile={type='release'};e.readyPrepared=true;e.readySpellId='fixture-spell'
        else
            e.pressKind='channel';e.pressProvider='fixture'
            e.channelPreparation={provider='fixture',cancel=function()end};e.currentCastMode='channel'
        end
        assert(e.blocksMagickaRegeneration())
        s.mode='Interface';frame(true,true)
        assert(not e.blocksMagickaRegeneration(),'Menu cancellation left a stale Magicka gate: '..kind)
        s.mode=nil;frame(true,true)
        assert(not e.blocksMagickaRegeneration(),'A held opening key reacquired regeneration suppression')
    end
end
print('PASS actual casting reset/menu lifecycle clears percentage Magicka regeneration suppression for Quick, Prepared READY and channels without replay from a held key')
