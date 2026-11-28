-- Drive the real PLAYER admission after a menu left Inventory hidden.
local sounds={}
package.loaded['scripts.Requiem.inventory_sounds']={play=function(id,down)
    sounds[#sounds+1]={id,down}
end}
local I,UI={}, {modes={}}
local cell={isInSameSpace=function(self,target)return self==target.cell end}
local point=setmetatable({}, {__sub=function()return {length=function()return 0 end}end})
local function target(id,kind) return {id=id,kind=kind,cell=cell,position=point,enabled=true,
    isValid=function(self)return not self.removed end} end
local player=target('p','player')
local a,b,actor=target('a','chest'),target('b','chest'),target('npc','actor')
local accept, lastSession
local shown,spec,lastOpen,prepared,hiddenMask
local releasedMasks, directFilters, opens=0,0,0
local containerVisible, nativeCloseFocus=false,false
local windows={Inventory='Inventory',Map='Map'}
local allowed=true
function UI.getWindowsForMode(mode)
    if mode=='QuickKeysMenu' then return {QuickKeys='QuickKeys'} end
    if mode=='Alchemy' then return {Alchemy='Alchemy'} end
    assert(mode=='Interface');return allowed and windows or {}
end
function UI.isWindowVisible(w)
    if w=='Container' then return containerVisible end
    return w=='Map'
end

local function setContainerVisible(visible)
    -- MyGUI unlinks its focused descendants on a visible-to-hidden transition.
    if containerVisible and not visible then nativeCloseFocus=false end
    containerVisible=visible
end

I.UI=UI
function UI.getMode()return UI.modes[#UI.modes] end
function UI.addMode(mode,options)
    if mode=='Container' or mode=='Companion' then
        setContainerVisible(not options.windows)
        -- setPtr focuses Close even if the caller hid the native window.
        nativeCloseFocus=true
    else
        setContainerVisible(false)
    end
    if mode=='Interface' and not options then
        assert(not UI.getMode(),'only release the filter after a full stack clear')
        releasedMasks=releasedMasks+1
    elseif mode=='Container' or mode=='Companion' then
        assert(options.target)
        if UI.getMode()==mode then
            if options.windows then
                assert(#options.windows==0)
                directFilters=directFilters+1
                -- omw/ui.lua appends the mode until the engine consolidates it.
                UI.modes[#UI.modes+1]=mode
            end
            return
        end
        if options.windows and UI.getMode() then
            assert(UI.getMode()=='Interface' or UI.getMode()=='QuickKeysMenu')
            directFilters=directFilters+1
        end
    elseif (mode=='Interface' or mode=='QuickKeysMenu') and UI.getMode()==mode then
        hiddenMask=options.windows
        return
    else
        assert((mode=='Interface' or mode=='QuickKeysMenu' or mode=='Alchemy') and #options.windows==0)
    end
    for _,old in ipairs(UI.modes) do assert(old~=mode,'must preserve a lower mode') end
    UI.modes[#UI.modes+1]=mode
end
function UI.removeMode(mode)
    assert(UI.getMode()==mode)
    repeat table.remove(UI.modes) until UI.getMode()~=mode
    setContainerVisible(UI.getMode()=='Container')
end
package.loaded['openmw.interfaces']=I
local tabDown=false
package.loaded['openmw.input']={KEY={Tab=43},isKeyPressed=function()return tabDown end}
package.loaded['openmw.self']=setmetatable({object=player},{__index=player})
package.loaded['openmw.ui']={}
package.loaded['openmw.core']={
    l10n=function()return function(k)return k end end,
    getGMST=function()return 192 end,getRealTime=os.clock,
    sendGlobalEvent=function(name,data)
        if name=='RequiemChestOpened' then lastSession=data.session;lastOpen=data.chest;opens=opens+1 end
        if name=='RequiemChestCandidates' then prepared=data.chests end
    end}
package.loaded['openmw.animation']={hasAnimation=function(t)return not t.noModel end,hasGroup=function(t,g)assert(g=='containeropen');return t.animated end}
package.loaded['openmw.nearby']={containers={a,b}}
local kind={record=function(o)return o.record end}
a.type,b.type=kind,kind
a.record,b.record={name='Supply chest'},{name='Crate'}
local races={dunmer={name='Dunmer'}}
package.loaded['openmw.types']={Actor={isDead=function(t)return t.dead end,objectIsInstance=function(t)return t.kind=='actor' end},NPC={
    isWerewolf=function()return false end,objectIsInstance=function(t)return t==actor and not t.creature end,races={records=races}},Container={
    objectIsInstance=function(t)return t.kind=='chest'end,
    record=function(t)return t.record end,isLocked=function()return false end,getTrapSpell=function()end}}
package.loaded['scripts.Requiem.carried_item']={}
package.loaded['scripts.Requiem.item_picker_ui']={
    registerKeyboardMenu=function()end,unregisterKeyboardMenu=function()end,
    keyboardAllowed=function() return true end}
package.loaded['scripts.Requiem.loadout_window_view']={new=function(s)
    spec=s;return {show=function()shown=true end,hide=function()shown=false end,
        confirm=function(_,yes)accept=yes;return true end,
        isOpen=function()return shown end,onFrame=function()end,refresh=function()end,
        onKeyPress=function(e)
            assert(e.code==8)
            s.actions(s.rows('player')[1],'player')[1].run(1)
        end}
end}
local identity=dofile('scripts/Requiem/actor_identity_player.lua')
I.RequiemActorIdentity=identity.interface
local script=require('scripts.Requiem.chest_player')
local frame=script.engineHandlers.onFrame
local function transition(modes,arg)
    local old=UI.getMode()
    UI.modes=modes
    if old~=UI.getMode() then
        setContainerVisible(UI.getMode()=='Container')
        if containerVisible and arg then nativeCloseFocus=true end
    end
    script.eventHandlers.UiModeChanged{oldMode=old,newMode=UI.getMode(),arg=arg}
end
local function reset()
    transition({});script.engineHandlers.onLoad();lastOpen=nil
    nativeCloseFocus=false
end
local function pressActivate()
    -- A_Activate (E in the player's profile) injects a native Return. Its
    -- focused Close button can remove Container from below an Interface host.
    if nativeCloseFocus then
        local modes={}
        for _,mode in ipairs(UI.modes) do if mode~='Container' then modes[#modes+1]=mode end end
        transition(modes)
    end
    script.engineHandlers.onKeyPress{code=8}
    frame(0)
end
reset()
b.animated=true
frame(0)
assert(#prepared==1 and prepared[1]==a,'unknown and animated objects keep standard activation')
script.eventHandlers.RequiemChestActivate{chest=b,reach=192};assert(not UI.getMode())
allowed=false
script.eventHandlers.RequiemChestActivate{chest=a,reach=192};assert(not UI.getMode(),'permission rechecked')
allowed=true
script.eventHandlers.RequiemChestActivate{chest=a,reach=192};assert(UI.getMode()=='Container','native widgets filtered on the first push')
assert(not containerVisible and nativeCloseFocus,'the hidden native Close begins with focus')
assert(not shown,'wait for confirmation of the real mode and reference')
transition({'Container'},a);frame(0)
assert(shown and lastOpen==a and UI.getMode()=='Interface','first chest after a blank Interface')
assert(spec.panes[2].label()=='Supply chest','ordinary containers retain their native title')
do
    local types=require('openmw.types')
    local core=require('openmw.core')
    local oldSend=core.sendGlobalEvent
    local message,request,transfers=nil,nil,0
    local recordType={record=function(o)return o.record end}
    local gear={id='gear',type=recordType,record={},owner={},count=2,isValid=function()return true end}
    a.record,a.owner,a.type={}, {recordId='fargoth'},recordType
    types.Item={isCarriable=function()return true end}
    types.Actor.inventory=function()return {getAll=function()return {gear} end} end
    types.Container.inventory=types.Actor.inventory
    require('scripts.Requiem.carried_item').visible=function()return true end
    package.loaded['scripts.Requiem.inventory_catalog']={detail=function()return 'item description' end}
    require('openmw.ui').showMessage=function(s) message=s end
    core.sendGlobalEvent=function(name,data)
        if name=='RequiemChestTransfer' then request=data; transfers=transfers+1 else oldSend(name,data) end
    end
    local row=spec.rows('player')[1]
    assert(row.detail()=='item description')
    assert(spec.actions(row,'player')[1].label=='Put','deposit must not advertise stealing')
    pressActivate()
    assert(transfers==1 and request.action=='put' and request.count==1 and request.item==gear and request.chest==a,
        'physical Activate submits a single player-to-chest transfer')
    assert(shown and spec.active() and UI.modes[1]=='Container' and UI.getMode()=='Interface',
        'the native Return must not remove the chest beneath the tables')
    script.eventHandlers.RequiemChestResult{session=request.session,request=request.request,reason='Done',action='put',soundItem='gear'}
    assert(#sounds==1 and sounds[1][1]=='gear' and sounds[1][2])
    gear.owner.recordId='other'
    local hot=spec.rows('chest')[1]
    assert(hot.theftRisk and not spec.rows('player')[1].theftRisk)
    assert(spec.actions(hot,'chest')[1].quantity==2 and spec.actions(hot,'chest')[1].label=='Steal')
    spec.actions(hot,'chest')[1].run(2)
    assert(request.action=='take' and request.count==2 and request.item==gear and request.theftRisk and spec.active())
    assert(spec.offerActions()[1].label=='StealAll' and not spec.offerActions()[1].enabled,
        'pending transfer must disable the bulk command without changing its theft caption')
    script.eventHandlers.RequiemChestResult{session=request.session,request=request.request,reason='Done',action='take',soundItem='gear'}
    assert(#sounds==2 and sounds[2][1]=='gear' and not sounds[2][2])
    assert(#spec.offerActions()==1 and spec.offerActions()[1].label=='StealAll')
    spec.offerActions()[1].run()
    assert(request.action=='all' and request.theftRisk)
    script.eventHandlers.RequiemChestResult{session=request.session,request=request.request,reason='Bound',action='all'}
    assert(#sounds==2 and message=='Bound' and shown and spec.active(),'a refusal leaves both tables open')
    a.globalVariable='permission'
    assert(#spec.rows('chest')==0)
    script.eventHandlers.RequiemChestPermission{chest=b,session=request.session,released=true}
    assert(#spec.rows('chest')==0,'foreign permission must be ignored')
    script.eventHandlers.RequiemChestPermission{chest=a,session=request.session,released=true}
    assert(not spec.rows('chest')[1].theftRisk,'quest releases ownership')
    assert(spec.actions(spec.rows('chest')[1],'chest')[1].label=='Take' and spec.offerActions()[1].label=='TakeAll')
    a.globalVariable=nil
    script.eventHandlers.RequiemChestPermission{chest=a,session=request.session,released=false}
    a.owner={}
    assert(spec.actions(spec.rows('chest')[1],'chest')[1].label=='Take' and spec.offerActions()[1].label=='TakeAll')
    types.NPC.getFactionRank=function()return 1 end
    a.owner={factionId='guild',factionRank=1}
    assert(spec.actions(spec.rows('chest')[1],'chest')[1].label=='Take' and spec.offerActions()[1].label=='TakeAll')
    a.owner.factionRank=2
    assert(spec.actions(spec.rows('chest')[1],'chest')[1].label=='Steal' and spec.offerActions()[1].label=='StealAll')
    a.owner={recordId='fargoth'}
    a.recordId='stolen_goods'
    assert(spec.rows('chest')[1].theftRisk,'evidence chest always warns')
    assert(spec.actions(spec.rows('chest')[1],'chest')[1].label=='Steal' and spec.offerActions()[1].label=='StealAll')
    a.recordId,a.globalVariable=nil,nil
    core.sendGlobalEvent=oldSend
end
spec.close()
assert(not shown and not UI.getMode())
transition({});transition({'Container'},a);frame(0);assert(shown,'same target reopens as tables')
reset()
transition({'Container'},a);transition({'Container'},actor);frame(0)
assert(not lastOpen,'only the latest target in a batch can open a session')
transition({'Container'},a);frame(0)
transition({'Container'},actor);frame(0)
assert(not shown and UI.getMode()=='Container','an actor keeps its native window')
transition({'Container'},b);frame(0)
assert(shown and lastOpen==b,'a new container supersedes the old target')
reset()
transition({'Interface'});frame(0)
transition({'Interface','Container'},b);frame(0)
assert(lastOpen==b and spec.active() and UI.getMode()=='QuickKeysMenu')
assert(not nativeCloseFocus,'covering an originally visible stock chest also releases its Close button')
spec.close()
assert(not shown and #UI.modes==1 and UI.getMode()=='Interface','close restores the lower Interface')
assert(#hiddenMask==1 and hiddenMask[1]=='Map','restore its previously visible widgets')
transition({'Interface','Container'},a);frame(0);assert(shown)
transition({'Interface','Container'});frame(0)
assert(UI.getMode()=='Interface' and #UI.modes==1,'Escape popped the host, leave only its owner')
reset()
transition({'Container'},a);frame(0)
transition({});frame(0);frame(0)
assert(not shown and not UI.getMode() and releasedMasks==1,'a forced full clear releases the mask exactly once')
transition({'Container'},actor);frame(0)
assert(not shown and UI.getMode()=='Container' and releasedMasks==1,'a following living actor keeps its native controller')
reset()
transition({'Container'},a);frame(0);a.removed=true;frame(0)
assert(not shown and not UI.getMode(),'removed container closes without rebinding a dead target')
reset()
script.eventHandlers.UiModeChanged{newMode='Container',arg=b};frame(0)
assert(not shown and not UI.getMode(),'a stale open event cannot resurrect a closed target')
for _,lower in ipairs({{'Interface','QuickKeysMenu'}, {'QuickKeysMenu','Interface'}}) do
    reset()
    transition({lower[1]});frame(0)
    transition({lower[1],lower[2]});frame(0)
    tabDown=true
    transition({lower[1],lower[2],'Container'},b);frame(0)
    assert(shown and spec.active() and UI.getMode()=='Alchemy' and not nativeCloseFocus)
    tabDown=false
    script.engineHandlers.onKeyRelease{code=43}
    pressActivate()
    assert(shown and spec.active() and #UI.modes==4,'nested chest keeps focus on physical E')
    script.engineHandlers.onKeyRelease{code=43}
    assert(not shown and #UI.modes==2 and UI.modes[1]==lower[1] and UI.modes[2]==lower[2])
end
for _,lower in ipairs({{'Interface','QuickKeysMenu'}, {'QuickKeysMenu','Interface'}}) do
    reset()
    local deep={'Alchemy',lower[1],lower[2],'Container'}
    transition({'Alchemy',lower[1]});frame(0)
    transition({'Alchemy',lower[1],lower[2]});frame(0)
    local before=opens
    transition(deep,b);frame(0)
    assert(shown and spec.active() and opens==before+1 and UI.getMode()=='Container')
    transition({'Alchemy',lower[1],lower[2],'Container'},b);frame(0)
    assert(opens==before+1 and spec.active(),'filter notification keeps the same session')
    transition({'Alchemy',lower[1],lower[2],'Container','Journal'});frame(0)
    assert(not shown)
    transition({'Alchemy',lower[1],lower[2],'Container'});frame(0)
    assert(shown and spec.active() and opens==before+1,'uncover same chest after a modal')
    transition({'Alchemy',lower[1],lower[2],'Container'},b);frame(0)
    if lower[2]=='Interface' then
        spec.close()
        assert(#hiddenMask==1 and hiddenMask[1]=='Map')
    else
        -- The registered Favorites callback removes a visible nested QuickKeys
        -- before the public mode-change event is delivered to the chest.
        UI.modes={'Alchemy',lower[1]}
        script.eventHandlers.UiModeChanged{oldMode='Container',newMode=lower[2]}
        frame(0)
        assert(#hiddenMask==0,'restore the hidden QuickKeys host on Escape')
    end
    assert(not shown and #UI.modes==3 and UI.modes[1]=='Alchemy' and UI.modes[2]==lower[1] and UI.modes[3]==lower[2])
end
reset()
actor.type,actor.record,actor.dead=kind,{name='Tanisie Verethi',race='dunmer'},true
require('openmw.types').Actor.isDeathFinished=function(t)return t.dead end
local contact=0
package.loaded['scripts.Requiem.disease_contact']=function(_,target)assert(target==actor);contact=contact+1 end
script.eventHandlers.RequiemChestActivate{chest=actor,reach=192}
assert(UI.getMode()=='Container' and not containerVisible and contact==1)
transition({'Container'},actor);frame(0)
assert(shown and spec.active() and spec.title()=='CorpseTitle' and spec.panes[2].label()=='Dunmer',
    'searching an unknown corpse must not disclose its personal name')
assert(not next(identity.engineHandlers.onSave()),'searching a corpse introduced its owner')
races.dunmer.name='Тёмный эльф'
assert(spec.panes[2].label()=='Тёмный эльф','corpse heading bypassed the localized race')
races.dunmer.name='Dunmer'
actor.record.name='Ordinator'
assert(spec.panes[2].label()=='Ordinator','unnamed corpse lost its role title')
actor.creature=true;actor.record.name='Rat'
assert(spec.panes[2].label()=='Rat','creature corpse must retain its native name')
actor.creature=nil;actor.record.name='Tanisie Verethi'
assert(#spec.rows('chest')==1 and spec.rows('chest')[1].theftRisk==false)
assert(spec.actions(spec.rows('chest')[1],'chest')[1].label=='Take','corpse loot is legal')
assert(#spec.offerActions()==1 and spec.offerActions()[1].label=='TakeAll',
    'corpse search must not offer a native disposal handoff')
spec.close();frame(0)
assert(not shown and not containerVisible and not UI.getMode(),
    'closing a corpse search must not leave a native window open')
assert(actor:isValid(),'closing the search must preserve the body')
transition({'Container'},actor);frame(0)
assert(shown,'reopening the same corpse restores paired tables')
actor.dead=false;frame(0)
assert(not shown,'resurrection ends the search')
reset()
transition({'Dialogue'},actor)
identity.eventHandlers.UiModeChanged{newMode='Dialogue',arg=actor}
local introductions=identity.engineHandlers.onSave()
reset();identity.engineHandlers.onLoad(introductions)
actor.dead=true
transition({'Container'},actor);frame(0)
assert(shown and spec.panes[2].label()=='Tanisie Verethi','previously introduced corpse lost its known name')
reset();identity.engineHandlers.onLoad(nil)
transition({'Container'},actor);frame(0)
assert(shown and spec.panes[2].label()=='Dunmer','new identity state retained a previous character\'s name')
reset()

assert(directFilters==4,'one filter on first open and one on resuming each direct overlay')
print('PASS: chest/corpse admission, transfers, nested menus and shared unknown/known NPC, role and creature captions')

reset()
actor.dead=false
local actorType=require('openmw.types').Actor
actorType.getCapacity=function()return 250 end
actorType.getEncumbrance=function()return 40 end
transition({'Dialogue','Companion'},actor);frame(0)
assert(shown and lastOpen==actor and spec.title()=='CompanionTitle' and UI.getMode()=='Interface')
spec.close();assert(shown,'wait for the initial contract before leaving')
script.eventHandlers.RequiemCompanionAccount{chest=actor,session=lastSession,profit=-20}
frame(0);assert(accept and spec.status():find('-20',1,true))
accept=nil
UI.removeMode('Interface');frame(0)
assert(accept and UI.getMode()=='Interface','Escape must retain a negative contract for confirmation')
accept();assert(not UI.getMode() and not shown,'accepting debt also ends the underlying dialogue')
transition({'Dialogue','Companion'},actor);frame(0)
script.eventHandlers.RequiemCompanionAccount{chest=actor,session=lastSession,profit=false}
spec.close();assert(UI.getMode()=='Dialogue' and not shown)
print('PASS shared companion table, debt warning, Escape and underlying dialogue')
