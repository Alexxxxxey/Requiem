-- Actual PLAYER controller and chord store. Menu/catalogue implementations have
-- separate tests; this fixture instruments their supported public boundaries.
package.path='optional/requiem_ui/?.lua;'..package.path
local chords=dofile('optional/requiem_ui/scripts/RequiemUI/favorites_bindings.lua')
-- Native enum lookups throw on unknown names. Grave is absent from the
-- installed input API; a permissive ordinary table concealed a startup error.
local KEY=setmetatable({Q=20,K=14,H=11,J=13,P=19,A=4,B=5,D=7,E=8,N=17,Escape=41,Enter=40,NP_Enter=88,
    Tab=43,F1=58,F5=62,F8=65,F9=66,PrintScreen=70,Pause=72,
    UpArrow=82,DownArrow=81,LeftArrow=80,RightArrow=79,W=26,S=22,Home=74,End=77,Delete=76,Backspace=42,
    LeftShift=225,RightShift=229,LeftCtrl=224,RightCtrl=228,LeftAlt=226,RightAlt=230,
    LeftSuper=227,RightSuper=231},{__index=function(_,name)
        error('Invalid native input.KEY name: '..tostring(name))
    end})
assert(rawget(KEY,'Grave')==nil and not pcall(function()return KEY.Grave end),
    'closed native enum fixture unexpectedly permits the absent Grave member')
local function event(name,modifiers)
    local value={code=assert(KEY[name],name),symbol='',withCtrl=false,withShift=false,withAlt=false,withSuper=false}
    for key,flag in pairs(modifiers or {})do value[key]=flag end
    -- OpenMW sends SDL_Keysym as read-only KeyEvent userdata, not a Lua table.
    -- Exercise that boundary through direct assignment, hotkeys and reload.
    local native=newproxy(true)
    getmetatable(native).__index=function(_,key)
        if value[key]~=nil then return value[key] end
        error('Unknown native KeyEvent member: '..tostring(key))
    end
    getmetatable(native).__newindex=function()error('KeyEvent is read-only')end
    return native
end
local function fixture(opts)
    opts=opts or {}
    local f={mode=nil,paused=false,dead=false,mobile=true,use=false,castMode='none',ready=true,werewolf=false,
        paralyze=0,fatigue={current=100,base=100},knockout=false,animations={},
        registrations=0,hides=0,adds=0,removes=0,
        staffBusy=false,osscBusy=false,channelBusy=false,guard='IDLE',controlSwitches={},keys={},custom={},
        actions={},messages={},open=false,shows=0,closes=0,refreshes=0,
        snapshots=0,menuKeys={},activations={},attempts={},sequence={},count=2,callbacks=nil}
    f.favoriteId='item:exact_sword_instance'
    f.entries={[f.favoriteId]={id=f.favoriteId,name='Sword',count=2,
        item={rawEngineObject=true}},['spell:fire']={id='spell:fire',name='Fire'}}
    f.actor={controls={use=0},ATTACK_TYPE={NoAttack=0,Any=1,Slash=2,Thrust=3}}
    local input={KEY=KEY,getKeyName=function(code)
        for name,value in pairs(KEY)do if value==code then return name end end
        return tostring(code)
    end,isKeyPressed=function(code)return f.keys[code]==true end,
        isCtrlPressed=function()return f.ctrl==true end,isAltPressed=function()return false end,
        isSuperPressed=function()return false end,isShiftPressed=function()return false end,
        getBooleanActionValue=function(name)
            assert(name=='Use','removed menu action must not be polled: '..tostring(name))
            return f.use
        end}
    local UI={getMode=function()return f.mode end,WINDOW={QuickKeys='QuickKeys'},modes={}}
    function UI.registerWindow(id,show,hide)
        assert(id=='QuickKeys' and type(show)=='function' and type(hide)=='function',
            'favorites must replace the public QuickKeys window with both lifecycle callbacks')
        f.registrations=f.registrations+1
        assert(f.registrations==1,'native replacement registered more than once')
        f.nativeShow,f.nativeHide=show,hide
    end
    function UI.addMode(mode)
        assert(mode=='QuickKeysMenu','favorites requested a parallel Interface host')
        if f.mode then UI.modes={f.mode,mode} else UI.modes={mode} end
        f.mode=mode;f.adds=f.adds+1
        f.nativeShow()
    end
    function UI.removeMode(mode)
        assert(mode=='QuickKeysMenu','favorites removed another native mode')
        f.removes=f.removes+1
        if f.mode==mode then f.mode=UI.modes[#UI.modes-1] end
        for i=#UI.modes,1,-1 do if UI.modes[i]==mode then table.remove(UI.modes,i) end end
        if f.open then f.nativeHide() end
    end
    local I={UI=UI,RequiemCastingController={getMode=function()return f.castMode end},
        Combat={requiemNativeKnockout={isActive=function()return f.knockout end}},
        RequiemStaffCasting={isBusy=function()return f.staffBusy end},
        RequiemGuard={getState=function()return f.guard end},
        RequiemChannelAnimation={isActive=function()return f.channelBusy end},
        OSSC={isCasting=function()return f.osscBusy end,cancelPendingQuickkey=function()
            f.sequence[#f.sequence+1]='veto'
            if f.vetoError then error('synthetic OSSC veto error')end
        end}}
    local menu={}
    local function active()return f.open and f.mode=='QuickKeysMenu' end
    function menu.configure(callbacks)
        assert(f.callbacks==nil,'controller configured the singleton menu twice')
        f.callbacks=callbacks
    end
    function menu.isOpen()return f.open end
    function menu.show()
        assert(f.mode=='QuickKeysMenu','favorite menu did not adopt its native mode')
        if f.openFailure then return false end
        if f.open then return true end
        f.open=true;f.shows=f.shows+1
        f.view=f.callbacks.snapshot();return true
    end
    function menu.hide()
        f.hides=f.hides+1;f.open=false
    end
    function menu.close()
        f.closes=f.closes+1
        local owned=f.open and f.mode=='QuickKeysMenu'
        menu.hide()
        if owned then UI.removeMode('QuickKeysMenu') end
    end
    function menu.onFrame()if f.open and not active()then menu.close()end end
    function menu.refresh()
        assert(active(),'controller refreshed a closed/foreign menu')
        f.refreshes=f.refreshes+1;f.view=f.callbacks.snapshot()
    end
    function menu.onMouseWheel()f.wheels=(f.wheels or 0)+1 end
    function menu.onKeyPress(value)
        if not active()then return end
        f.menuKeys[#f.menuKeys+1]=value.code
        f.lastMenuKey=value
        if value.code==KEY.Escape then
            menu.close()
        elseif (value.code==KEY.Enter or value.code==KEY.E)
            and not (value.withCtrl or value.withShift or value.withAlt or value.withSuper) then
            f.callbacks.activate(f.selected or f.favoriteId)
        elseif value.code~=KEY.LeftCtrl and value.code~=KEY.LeftShift and value.code~=KEY.LeftAlt then
            f.assignment={f.callbacks.assign(f.selected or f.favoriteId,value)}
        end
    end
    local catalog={snapshot=function()
        f.snapshots=f.snapshots+1
        local rows={}
        for id,entry in pairs(f.entries)do
            rows[#rows+1]={id=id,name=entry.name,count=f.count,item=entry.item,equipped=entry.equipped==true}
        end
        return {entries=rows,sources={inventory=true,magic=true}}
    end,activate=function(id)
        f.sequence[#f.sequence+1]='select';f.attempts[#f.attempts+1]=id
        if not f.entries[id]then return false,'missing'end
        if f.catalogFailure then return false,f.catalogFailure end
        f.activations[#f.activations+1]=id;return true
    end}
    function catalog.saveRestacks()return f.restacks end
    function catalog.loadRestacks(saved)f.restacks=saved end
    function catalog.finishRestacks(dt)f.restackUpdate=dt end
    function catalog.clearPendingRestacks()f.pendingRestack=nil end
    local storage={playerSection=function(name)
        assert(name=='OMWInputBindings','favorite chords leaked into global/custom input storage')
        return {get=function(_,id)return f.custom[id]end,asTable=function()return f.custom end,
            set=function()error('controller changed external input bindings')end}
    end}
    local modules={['openmw.core']={isWorldPaused=function()return f.paused end,
        l10n=function(context)assert(context=='RequiemUI');return function(key)return key end end},['openmw.input']=input,
        ['openmw.storage']=storage,['openmw.interfaces']=I,['openmw.self']=f.actor,
        ['openmw.ui']={showMessage=function(message)f.messages[#f.messages+1]=message end},
        ['openmw.animation']={isPlaying=function(actor,group)assert(actor==f.actor);return f.animations[group]==true end},
        ['openmw.types']={Actor={isDead=function()return f.dead end,canMove=function()return f.mobile end,
                activeEffects=function(actor)
                    assert(actor==f.actor)
                    return {getEffect=function(_,id)assert(id=='paralyze');return {magnitude=f.paralyze}end}
                end,
                stats={dynamic={fatigue=function(actor)assert(actor==f.actor);return f.fatigue end}}},
            Player={CONTROL_SWITCH={Controls='Controls',Fighting='Fighting',Magic='Magic'},
                getControlSwitch=function(_,name)return f.controlSwitches[name]~=false end,
                isWerewolf=function()return f.werewolf end}},
        ['scripts.Requiem.chargen_progress']={isGameplayReady=function()return f.ready end},['scripts.RequiemUI.favorites_bindings']=chords,
        ['scripts.RequiemUI.favorites_catalog']=catalog,['scripts.RequiemUI.favorites_menu']=menu}
    for name,value in pairs(modules)do package.loaded[name]=value end
    package.loaded['scripts.Requiem.gameplay_input']=nil
    package.loaded['scripts.Requiem.poll_menu_keys']=nil
    if opts.setup then opts.setup(f)end
    f.owner=dofile('optional/requiem_ui/scripts/RequiemUI/favorites_player.lua');f.h=f.owner.engineHandlers
    f.h.onInit()
    function f.press(name,modifiers)
        local value=event(name,modifiers);f.keys[value.code]=true
        -- Native GameMenu exits even a replaced QuickKeys window before Lua
        -- receives KeyPressed.
        if name=='Escape' and f.mode=='QuickKeysMenu' then UI.removeMode('QuickKeysMenu') end
        f.h.onKeyPress(value)
    end
    function f.release(name)
        f.keys[KEY[name]]=nil;f.h.onKeyRelease(event(name))
    end
    function f.tap(name,modifiers)f.press(name,modifiers);f.release(name);f.frame()end
    function f.frame(dt)f.h.onFrame(dt or 0)end
    function f.assign(id,name,modifiers)return f.callbacks.assign(id,event(name,modifiers))end
    function f.nativeOpen(inInputBatch) UI.addMode('QuickKeysMenu');if not inInputBatch then f.frame() end end
    function f.nativeClose(inInputBatch) UI.removeMode('QuickKeysMenu');if not inInputBatch then f.frame() end end
    f.UI=UI
    return f
end

local f=fixture()
assert(f.owner.interfaceName=='RequiemFavorites' and not f.open)
do
    local keys=fixture()
    keys.keys[KEY.W]=true
    keys.nativeOpen();keys.frame();assert(#keys.menuKeys==0,'held movement key at open')
    keys.release('W')
    for i,name in ipairs({'W','A','S','D'}) do
        keys.keys[KEY[name]]=true
        if i%2==0 then keys.press(name) end
        keys.frame();keys.press(name);keys.frame()
        assert(#keys.menuKeys==i and keys.menuKeys[i]==KEY[name],'missing or duplicate direction '..name)
        keys.keys[KEY[name]]=nil;keys.frame()
    end
    keys.ctrl=true;keys.keys[KEY.W]=true;keys.frame()
    assert(keys.lastMenuKey.withCtrl and #keys.menuKeys==5,'polled chord lost its modifier')
    keys.ctrl=false;keys.frame();assert(#keys.menuKeys==5)
    keys.nativeClose();keys.keys[KEY.S]=true;keys.frame()
    assert(#keys.menuKeys==5 and #keys.activations==0,'movement escaped the window')
end
-- Native callbacks adopt the original QuickKeysMenu mode regardless of the
-- physical key/controller selected by the engine. No Q/action shortcut remains.
assert(f.registrations==1)
f.tap('Q');f.tap('F1');assert(not f.open,'raw key dispatch opened a second menu shortcut')
f.nativeOpen();assert(f.open and f.mode=='QuickKeysMenu' and f.adds==1 and f.shows==1)
f.nativeClose();assert(not f.open and f.mode==nil)
for _,dismissal in ipairs({'Escape','QuickKeysMenu'}) do
    local closing=fixture()
    assert(closing.assign(closing.favoriteId,'K'))
    closing.nativeOpen();closing.selected='spell:fire'
    if dismissal=='Escape' then
        closing.press('Escape')
    else
        -- Native close can precede the raw remapped opener/closer.
        closing.nativeClose(true);closing.h.onKeyPress(event('K'));closing.release('K')
    end
    closing.frame()
    assert(not closing.open and closing.mode==nil
        and #closing.activations==0 and closing.assignment==nil and closing.adds==1,
        'native '..dismissal..' dismissal reopened, assigned, or used an entry')
    assert(#closing.menuKeys==0 and closing.callbacks.bindingLabel(closing.favoriteId)=='K'
        and closing.callbacks.bindingLabel('spell:fire')=='FavoritesNoBinding',
        'native close modified existing assignments')
    if dismissal=='Escape' then
        closing.press('Escape');closing.frame();closing.release('Escape')
        assert(not closing.open and closing.adds==1 and #closing.activations==0,
            'repeated Escape restored the dismissed native mode')
    end
end
for _,name in ipairs({'Enter','E','W','K','J'})do
    for _,nativeFirst in ipairs({true,false})do
        local handoff=fixture()
        handoff.assign(handoff.favoriteId,'K')
        handoff.keys[KEY[name]]=true
        -- In the earlier local-handler order, the native mode is already
        -- selected, but its replacement callback has not run yet.
        if not nativeFirst then
            handoff.mode='QuickKeysMenu';handoff.UI.modes={'QuickKeysMenu'}
            handoff.h.onKeyPress(event(name))
            handoff.nativeShow()
        else
            handoff.nativeOpen(true);handoff.h.onKeyPress(event(name))
        end
        handoff.frame();handoff.h.onKeyPress(event(name))
        assert(handoff.open and #handoff.activations==0 and #handoff.menuKeys==0
            and handoff.callbacks.bindingLabel(handoff.favoriteId)=='K',
            'native opening press fell through: '..name)
        handoff.release(name);handoff.tap('Enter')
        assert(handoff.open and #handoff.activations==1,
            'opening guard blocked a genuinely new confirmation')
    end
end
-- SDL can already report the opener released when Lua gets its queued keypress.
f=fixture();f.nativeOpen(true);f.h.onKeyPress(event('J'));f.release('J');f.frame()
assert(f.assignment==nil and #f.menuKeys==0,'a fast unbound opener assigned the first row')
f.h.onLoad(f.h.onSave())
assert(not f.open and f.registrations==1,'load duplicated native registration')
f.nativeOpen()
f.tap('LeftCtrl');assert(f.assignment==nil,'modifier-only press edited binding')
local modified={withCtrl=true,withAlt=true,withShift=true}
f.press('K',modified);f.press('K',modified);f.frame();f.press('K',modified)
assert(f.assignment[1] and #f.activations==0 and f.open,
    'assignment fell through into activation or closed menu')
assert(f.callbacks.bindingLabel(f.favoriteId)=='Ctrl+Alt+Shift+K')
f.selected='spell:fire';f.press('K',modified)
assert(f.callbacks.bindingLabel('spell:fire')=='FavoritesNoBinding','held key transferred to a newly focused row')
f.release('K');f.tap('K',modified)
assert(f.callbacks.bindingLabel('spell:fire')=='Ctrl+Alt+Shift+K'
    and f.callbacks.bindingLabel(f.favoriteId)=='FavoritesNoBinding','direct press did not transfer the chord')
f.tap('K',modified)
assert(f.callbacks.bindingLabel('spell:fire')=='FavoritesNoBinding','pressing its own chord did not clear it')
f.selected=f.favoriteId;f.tap('K',modified)
assert(f.assign('spell:fire','K',{withCtrl=true}),'exact favorite chord comparison rejected a distinct chord')
assert(f.callbacks.bindingLabel('item:unbound')=='FavoritesNoBinding')
for _,name in ipairs({'Escape','Enter','NP_Enter','Tab','F1','F5','F8','F9','PrintScreen','Pause','LeftCtrl'})do
    local accepted,reason=f.assign('spell:fire',name)
    assert(not accepted and reason=='FavoritesReservedKey','reserved key accepted: '..name)
end
for _,name in ipairs({'W','A','S','D','E'})do
    for _,modifiers in ipairs({{}, {withCtrl=true}, {withShift=true}, {withAlt=true}})do
        local accepted,reason=f.assign(f.favoriteId,name,modifiers)
        assert(not accepted and reason=='FavoritesReservedKey','menu chord accepted: '..name)
    end
end
assert(f.callbacks.bindingLabel(f.favoriteId)=='Ctrl+Alt+Shift+K','a menu key replaced a valid binding')
assert(not f.assign('spell:fire','H',{withSuper=true}))
f.custom.other={device='keyboard',button=KEY.H,key='OtherAction',type='action'}
local ok,why=f.assign('spell:fire','H',{withCtrl=true})
assert(not ok and why=='FavoritesControlConflict','custom inputBinding conflict missed modifiers')
f.custom.other={device='mouse',button=KEY.H,key='OtherAction',type='action'}
assert(f.assign('spell:fire','H',{withCtrl=true}),'unrelated mouse index rejected as keyboard conflict')
f.custom.other.device='keyboard'
assert(not f.assign(f.favoriteId,'H',{withCtrl=true}) and f.callbacks.bindingLabel('spell:fire')=='Ctrl+H'
    and f.callbacks.bindingLabel(f.favoriteId)=='Ctrl+Alt+Shift+K','a rejected transfer changed a working binding')
assert(f.assign('spell:fire','H',{withCtrl=true}) and f.callbacks.bindingLabel('spell:fire')=='FavoritesNoBinding',
    'an external conflict prevented clearing the existing assignment')
ok,why=f.assign('item:vanished','K',modified)
assert(not ok and why=='FavoritesMissing' and f.callbacks.bindingLabel(f.favoriteId)=='Ctrl+Alt+Shift+K',
    'a stale focused row took another favorite’s chord')
f.tap('Escape');assert(not f.open)
f.tap('K',{withCtrl=true,withAlt=true,withShift=true})
assert(#f.activations==1 and f.activations[1]==f.favoriteId
    and table.concat(f.sequence,',')=='veto,select','accepted favorite did not veto OSSC before selecting once')
f.press('K',{withCtrl=true,withAlt=true,withShift=true})
f.press('K',{withCtrl=true,withAlt=true,withShift=true});f.frame()
assert(#f.activations==2,'held favorite key selected more than once')
f.release('K');f.tap('K');assert(#f.activations==2,'plain key invoked modified favorite')

-- Public entry requests use the same native mode and profile/control gates.
f=fixture();assert(f.owner.interface.show() and f.open and f.adds==1)
assert(not f.owner.interface.show() and f.adds==1,'duplicate entry request changed the active mode')
f.nativeClose();assert(f.owner.eventHandlers.RequiemOpenFavorites() and f.open)
for _,gate in ipairs({'ready','dead','werewolf','Controls','pause'})do
    local denied=fixture()
    if gate=='ready' then denied.ready=false
    elseif gate=='Controls' then denied.controlSwitches.Controls=false
    elseif gate=='pause' then denied.paused=true
    else denied[gate]=true end
    assert(not denied.owner.interface.show() and denied.adds==0 and not denied.open,
        'public entry bypassed '..gate)
    if gate~='pause' then
        denied.nativeOpen()
        assert(not denied.open and denied.mode==nil and denied.removes==1,
            'native replacement bypassed '..gate)
    end
end
-- Native opening while another mode is underneath removes only QuickKeysMenu.
f=fixture();f.mode='Dialogue';f.nativeOpen()
assert(not f.open and f.mode=='Dialogue' and f.removes==1,'native replacement dropped a foreign underlying menu')
f=fixture();f.openFailure=true;f.nativeOpen()
assert(not f.open and f.mode==nil,'failed replacement left an invisible native modal')
f=fixture();assert(f.assign(f.favoriteId,'K'));f.ready=false
f.nativeOpen(true);f.tap('K')
assert(not f.open and #f.activations==0,'a rejected native opening replayed its key in gameplay')
-- Native hide is a view release only, including overlay and load lifecycle.
f=fixture();f.nativeOpen();f.mode='Console';f.nativeHide()
assert(not f.open and f.mode=='Console' and f.removes==0,'native hide removed another owner mode')
-- Native UI shows replacements before its deferred Unpause clears Console.
f.mode='QuickKeysMenu';f.UI.modes={'QuickKeysMenu'};f.paused=true;f.nativeShow();f.frame()
assert(f.open and f.mode=='QuickKeysMenu','native replacement did not return before deferred overlay unpause')
f.tap('Enter');assert(f.open and #f.activations==0,'selection bypassed the still-active pause')
f.paused=false
f.selected='spell:fire';f.nativeShow();f.tap('J')
assert(f.open and f.callbacks.bindingLabel('spell:fire')=='J','a repeated native show interrupted direct assignment')
f.nativeClose();f.h.onInactive();f.frame()
assert(f.registrations==1 and not f.open,'inactive/load lifecycle duplicated registration or reopened')

-- Save stable identities/chords, restore per character, suppress held load edges.
do
    local movement=fixture()
    local savedBindings={
        [movement.favoriteId]={code=KEY.W}, ['spell:fire']={code=KEY.A,ctrl=true},
        ['item:food']={code=KEY.S,shift=true}, ['item:ring']={code=KEY.D,alt=true},
        ['item:sword']={code=KEY.E}, ['spell:heal']={code=KEY.E,ctrl=true},
        ['item:book']={code=KEY.B,ctrl=true},
    }
    movement.h.onLoad({bindings=savedBindings})
    movement.tap('W');movement.tap('A',{withCtrl=true});movement.tap('S',{withShift=true});movement.tap('D',{withAlt=true})
    movement.tap('E');movement.tap('E',{withCtrl=true})
    assert(#movement.activations==0 and #movement.messages==0, 'a saved menu key intercepted gameplay')
    local restored=movement.h.onSave().bindings
    assert(restored['item:book'].code==KEY.B and restored['item:book'].ctrl)
    for id in pairs(savedBindings)do
        if id~='item:book' then
            assert(restored[id]==nil and movement.callbacks.bindingLabel(id)=='FavoritesNoBinding')
        end
    end
end
f=fixture();assert(f.assign(f.favoriteId,'K',{withCtrl=true}))
assert(f.h.onSave().restacks==nil)
f.h.onUpdate(0)
assert(f.restackUpdate==0 and not f.open and f.snapshots==1,
    'native update must reach pending restacks even when Favorites is closed')
local restacks={exact_sword_instance='surviving_stack'}
f.restacks=restacks
local saved=f.h.onSave()
local function savePrimitives(value)
    assert(type(value)=='table' or type(value)=='string' or type(value)=='number' or type(value)=='boolean',
        'raw engine object/function entered character binding save')
    if type(value)=='table'then
        for key,child in pairs(value)do assert(type(key)=='string');savePrimitives(child)end
    end
end
savePrimitives(saved)
assert(saved.bindings[f.favoriteId].code==KEY.K and saved.bindings[f.favoriteId].ctrl
    and saved.entries==nil and saved.bindings[f.favoriteId].item==nil and saved.restacks==restacks)
f.keys[KEY.K]=true;f.keys[KEY.Q]=true;f.h.onLoad(saved)
f.h.onKeyPress(event('K',{withCtrl=true}));f.h.onKeyPress(event('Q'));f.frame()
assert(#f.activations==0 and not f.open,'load while keys held created a favorite/menu edge')
f.release('K');f.release('Q');f.tap('K',{withCtrl=true});assert(#f.activations==1)
f.nativeOpen();assert(f.open);f.h.onLoad(nil)
assert(not f.open and next(f.h.onSave().bindings)==nil and f.restacks==nil,
    'new character retained previous bindings, restack aliases or UI')
f.tap('K',{withCtrl=true});assert(#f.activations==1)
f.h.onLoad(saved);f.nativeOpen();f.pendingRestack=true;f.h.onInactive()
assert(not f.open and not f.pendingRestack and f.restacks==restacks,
    'inactivity must clear outstanding observations and retain confirmed restacks')
f.frame();assert(not f.open and f.registrations==1,'inactive reinitialization replayed an opening')

-- Every blocked physical press is discarded, never queued for after the gate clears.
local blockers={
    {'foreign mode',function(s)s.mode='Dialogue'end,function(s)s.mode=nil end},
    {'console',function(s)s.mode='Console'end,function(s)s.mode=nil end},
    {'pause',function(s)s.paused=true end,function(s)s.paused=false end},
    {'dead',function(s)s.dead=true end,function(s)s.dead=false end},
    {'paralysis',function(s)s.paralyze=1 end,function(s)s.paralyze=0 end},
    {'negative Fatigue',function(s)s.fatigue.current=-1 end,function(s)s.fatigue.current=100 end},
    {'zero-base Fatigue',function(s)s.fatigue.base=0 end,function(s)s.fatigue.base=100 end},
    {'owned knockout',function(s)s.knockout=true end,function(s)s.knockout=false end},
    {'Controls',function(s)s.controlSwitches.Controls=false end,function(s)s.controlSwitches.Controls=true end},
    {'Fighting',function(s)s.controlSwitches.Fighting=false end,function(s)s.controlSwitches.Fighting=true end},
    {'Magic',function(s)s.controlSwitches.Magic=false end,function(s)s.controlSwitches.Magic=true end},
    {'Use action',function(s)s.use=true end,function(s)s.use=false end},
    {'explicit native attack',function(s)s.actor.controls.use=s.actor.ATTACK_TYPE.Thrust end,function(s)s.actor.controls.use=0 end},
    {'preparing',function(s)s.castMode='preparing'end,function(s)s.castMode='none'end},
    {'ready',function(s)s.castMode='ready'end,function(s)s.castMode='none'end},
    {'release',function(s)s.castMode='ready-releasing'end,function(s)s.castMode='none'end},
    {'staff',function(s)s.staffBusy=true end,function(s)s.staffBusy=false end},
    {'guard',function(s)s.guard='READY'end,function(s)s.guard='IDLE'end},
    {'OSSC',function(s)s.osscBusy=true end,function(s)s.osscBusy=false end},
    {'channel/recovery',function(s)s.channelBusy=true end,function(s)s.channelBusy=false end},
}
for _,group in ipairs({'knockdown','knockout','swimknockdown','swimknockout'})do
    local name=group
    blockers[#blockers+1]={name,function(s)s.animations[name]=true end,function(s)s.animations[name]=nil end}
end
for _,gate in ipairs(blockers)do
    f=fixture();assert(f.assign(f.favoriteId,'K'))
    gate[2](f);f.press('K');assert(#f.activations==0 and #f.sequence==0,gate[1]..' allowed selection')
    gate[3](f);f.frame();f.press('K')
    assert(#f.activations==0,gate[1]..' press replayed after unblocking')
    f.release('K');f.tap('K');assert(#f.activations==1,gate[1]..' did not recover on a new press')
end
-- Zero maximum speed is not an inventory restriction: native canMove also
-- returns false for overencumbrance. Both row activation and hotkeys must work.
for _,fromMenu in ipairs({true,false})do
    f=fixture();f.mobile=false
    if fromMenu then
        f.nativeOpen();assert(f.callbacks.activate(f.favoriteId))
    else assert(f.assign(f.favoriteId,'K'));f.tap('K') end
    assert(#f.activations==1 and #f.messages==0,'overencumbrance blocked favorite selection/use')
end
-- Mouse-release callbacks precede action resampling, and native playercontrols
-- does not clear controls.use inside a menu. Neither stale value is a cast.
for _,rawUse in ipairs({false,true})do
    for _,nativeUse in ipairs({0,3})do
        f=fixture();f.nativeOpen();f.use=rawUse;f.actor.controls.use=nativeUse
        assert(f.callbacks.activate(f.favoriteId) and #f.activations==1 and f.open,
            'owned menu confirmation was blocked by stale native/gameplay input')
        assert(f.use==rawUse and f.actor.controls.use==nativeUse,
            'favorites must not rewrite combat input to force its own activation')
    end
end
-- Actual incapacity and action owners still protect menu selection, with a
-- useful explanation instead of telling an encumbered idle player to wait.
local menuBlockers={
    {'paralysis',function(s)s.paralyze=1 end,'FavoritesParalyzed'},
    {'knockout',function(s)s.knockout=true end,'FavoritesKnockedDown'},
    {'knockdown',function(s)s.animations.knockdown=true end,'FavoritesKnockedDown'},
    {'Controls',function(s)s.controlSwitches.Controls=false end,'FavoritesControlsBlocked'},
    {'cast',function(s)s.castMode='ready' end,'FavoritesFinishCasting'},
    {'staff',function(s)s.staffBusy=true end,'FavoritesFinishCasting'},
    {'OSSC',function(s)s.osscBusy=true end,'FavoritesFinishCasting'},
    {'channel',function(s)s.channelBusy=true end,'FavoritesFinishCasting'},
    {'Guard',function(s)s.guard='READY' end,'FavoritesLowerGuard'},
    {'pause',function(s)s.paused=true end,'FavoritesUnavailableNow'},
    {'foreign',function(s)s.mode='Dialogue' end,'FavoritesUnavailableNow'},
}
for _,gate in ipairs(menuBlockers)do
    f=fixture();f.nativeOpen();f.use=true;f.actor.controls.use=f.actor.ATTACK_TYPE.Thrust
    gate[2](f)
    assert(not f.callbacks.activate(f.favoriteId) and #f.activations==0 and f.messages[#f.messages]==gate[3],
        'menu bypassed or misreported '..gate[1])
end
f=fixture();assert(f.assign(f.favoriteId,'K'));f.press('K');assert(#f.activations==1)
f.keys[KEY.K]=nil;f.frame();f.press('K');assert(#f.activations==2,
    'lost key-release event wedged a favorite chord after physical release')
for _,mode in ipairs({'Dialogue','Console','QuickKeysMenu','Container','Interface','Barter','Journal',
    'ChargenName','ChargenClassCreate','Alchemy','Enchanting'})do
    f=fixture();f.mode=mode;f.tap('Q');f.owner.interface.show();f.owner.eventHandlers.RequiemOpenFavorites()
    assert(not f.open and f.mode==mode,'menu was opened over '..mode)
end
-- A text field can swallow key events. Physical typing must still be latched,
-- including an eventual late event after the class-name window has closed.
f=fixture();assert(f.assign(f.favoriteId,'K'));f.mode='ChargenClassCreate'
f.keys[KEY.K]=true;f.keys[KEY.Q]=true;f.frame()
f.mode=nil;f.h.onKeyPress(event('K'));f.h.onKeyPress(event('Q'));f.frame()
assert(not f.open and #f.activations==0,'class-name typing replayed as optional gameplay keys')
f.release('K');f.release('Q');f.tap('K');assert(#f.activations==1)
f.owner.interface.show();assert(f.open,'fresh entry request failed after class-name entry')
f=fixture();f.paused=true;f.tap('Q');assert(not f.open)
f.paused=false;f.dead=true;f.tap('Q');assert(not f.open)

-- Actual callbacks re-check gates/membership when an open-menu selection fires.
f=fixture();f.nativeOpen();f.castMode='ready';f.tap('Enter')
assert(f.open and #f.activations==0 and f.messages[#f.messages]=='FavoritesFinishCasting')
f.castMode='none';f.tap('Enter');assert(f.open and #f.activations==1)
f=fixture();assert(f.assign(f.favoriteId,'K'));f.entries[f.favoriteId]=nil
f.entries['item:another_sword']={id='item:another_sword',name='Sword'}
f.tap('K');assert(#f.activations==0 and #f.attempts==1 and f.attempts[1]==f.favoriteId
    and f.messages[#f.messages]=='FavoritesMissing','vanished favorite was silently substituted')
f=fixture();assert(f.assign(f.favoriteId,'K'));f.vetoError=true;f.tap('K')
assert(#f.attempts==0 and f.messages[#f.messages]=='FavoritesActionFailed')
for reason,key in pairs({unsupported='FavoritesUnsupported',failed='FavoritesActionFailed'})do
    f=fixture();assert(f.assign(f.favoriteId,'K'));f.catalogFailure=reason;f.tap('K')
    assert(#f.activations==0 and f.messages[#f.messages]==key)
end
f=fixture();assert(f.assign(f.favoriteId,'K'))
f.custom.new={device='keyboard',button=KEY.K,key='NewlyBoundAction'};f.tap('K')
assert(#f.activations==0 and f.messages[#f.messages]=='FavoritesControlConflict',
    'later conflicting settings binding was ignored at dispatch')

-- Successful use leaves the native window/focus alive. A held confirmation
-- cannot repeat consumption even when queued gameplay changes arrive later.
for _,key in ipairs({'Enter','E'})do
    f=fixture();f.nativeOpen();f.selected=key=='E' and f.favoriteId or 'spell:fire'
    local closes,removes,snapshots=f.closes,f.removes,f.snapshots
    f.press(key);f.press(key);f.frame(.5);f.press(key)
    assert(#f.activations==1 and f.activations[1]==f.selected and f.open and f.mode=='QuickKeysMenu'
        and f.shows==1 and f.closes==closes and f.removes==removes,
        'selection/use closed or reacquired Favorites, or a held confirmation repeated it')
    assert(f.snapshots==snapshots+1,'open Favorites stopped its ordinary catalogue refresh')
    f.release(key);f.tap(key)
    assert(#f.activations==2 and f.open,'a fresh confirmation must permit another intentional use')
    f.tap('Escape');assert(not f.open and f.mode==nil,'explicit dismissal stopped working after use')
end

f=fixture();f.nativeOpen()
local function row(id)
    for _,entry in ipairs(f.view.entries)do if entry.id==id then return entry end end
end
assert(row(f.favoriteId).count==2 and not row(f.favoriteId).equipped)
assert(f.callbacks.activate(f.favoriteId) and f.open)
assert(row(f.favoriteId).count==2 and not row(f.favoriteId).equipped and f.refreshes==0,
    'a queued request must not invent a consumption/equipment result')
-- Model a later successful native UseItem commit, then its normal visible pulse.
f.count=1;f.entries[f.favoriteId].equipped=true;f.frame(.5)
assert(row(f.favoriteId).count==1 and row(f.favoriteId).equipped and f.open and f.shows==1,
    'deferred quantity/equipped changes did not refresh the retained menu')
f.entries[f.favoriteId]=nil
assert(not f.callbacks.activate(f.favoriteId) and f.open and f.messages[#f.messages]=='FavoritesMissing',
    'a vanished last item must remain revalidated without closing the menu')
f.frame(.5)
assert(row(f.favoriteId)==nil and f.open,'consumed exact entries must disappear on the next visible refresh')
f.catalogFailure='failed'
assert(not f.callbacks.activate('spell:fire') and f.open and f.messages[#f.messages]=='FavoritesActionFailed',
    'failed use must preserve the native view for another selection')
-- If using a book/tool opens another native UI, its mode still owns the view.
f.mode='Book';f.frame(.5)
assert(not f.open and f.mode=='Book' and f.removes==0,'retained Favorites stole a new item-owned mode')

-- Visible counts refresh periodically; hidden/foreign menus do no polling work.
f=fixture();f.frame(3);assert(f.refreshes==0 and f.snapshots==0)
f.nativeOpen();assert(f.snapshots==1)
f.count=1;f.frame(.25);assert(f.refreshes==0);f.frame(.25)
assert(f.refreshes==1 and f.snapshots==2 and f.view.entries[1].count==1)
f.frame(.49);assert(f.refreshes==1);f.owner.interface.close();f.frame(3)
assert(f.refreshes==1,'closed menu kept refreshing')
f.nativeOpen();f.mode='Dialogue';f.frame(1)
assert(not f.open and f.mode=='Dialogue' and f.refreshes==1,'foreign mode retained/polled favorite window')
print('PASS: native QuickKeys window and input handoff, direct assignment/transfer/toggle on native key events, exact once-only selection, OSSC veto, character saves and gameplay gates')
