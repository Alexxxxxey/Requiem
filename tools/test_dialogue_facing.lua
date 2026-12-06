-- Actual PLAYER dialogue host -> queued actor event -> actual NPC observer and
-- greeting adapter. Only engine UI, native AI controls and physics are modelled.
local report = print
local balance = require('scripts.Requiem.balance_config')
local cfg = balance.stealthPrototype.nativeGreeting.dialogue
assert(cfg.enabled and cfg.turnDegreesPerSecond == 180)
-- Perception has its own real-observer regression; isolate conversation here.
balance.stealthPrototype.pollSeconds = 1000000
package.loaded['scripts.Requiem.debug_log'] = {print=function() end,enabled=function() return false end}
local now, paused, uiModes, queue = 0, false, nil, {}
local types = {Actor={},NPC={},Creature={},Player={}}
local vector={};vector.__index=vector
local function position(x,y,z) return setmetatable({x=x,y=y,z=z or 0},vector) end
function vector.__sub(a,b) return position(a.x-b.x,a.y-b.y,a.z-b.z) end
function vector:length() return math.sqrt(self.x*self.x+self.y*self.y+self.z*self.z) end
local cell = {}; function cell:isInSameSpace(a) return a.cell == self end
local function actor(id, kind, x, y)
    local a = {id=id,recordId=id,type=kind,enabled=true,cell=cell,position=position(x,y),yaw=0,
        hello={base=30,modifier=0},controls={movement=1,sideMovement=.2,yawChange=0,use='unchanged'},
        packages={{type='Wander',marker='original'}},active=true}
    a.object=a; a.rotation={getYaw=function() return a.yaw end}
    function a:isValid() return not self.invalid end
    function a:sendEvent(event,data) queue[#queue+1]={actor=self,event=event,data=data} end
    function a:enableAI() error('conversation must not toggle native AI') end
    return a
end
local player = actor('player',types.Player,0,-100)
local a, b = actor('a',types.NPC,0,0), actor('b',types.NPC,100,0)
types.NPC.objectIsInstance=function(o) return o and o.type==types.NPC end
types.Player.objectIsInstance=function(o) return o and o.type==types.Player end
types.Creature.objectIsInstance=function() return false end
types.Actor.isDead=function(o) return o.dead==true end
types.Actor.canMove=function(o) return not o.paralyzed end
types.Actor.isInActorsProcessingRange=function(o) return o.active end
types.Actor.stats={ai={hello=function(o) return o.hello end}}
local core={getSimulationTime=function() return now end,isWorldPaused=function() return paused end,
    getGMST=function(id) assert(id=='iGreetDistanceMultiplier');return 10 end,
    contentFiles={has=function(id) return id==uiModes end},sendGlobalEvent=function() end}
local function npc(o)
    local AI={isFleeing=function() return o.fleeing==true end,
        getTargets=function(kind) return o.busy==kind and {player} or {} end}
    o.I={AI=AI,RequiemIllusionControl={isControlled=function() return o.controlled==true end}}
    package.loaded['openmw.interfaces']=o.I;package.loaded['openmw.self']=o
    package.loaded['openmw.types']=types;package.loaded['openmw.core']=core
    package.loaded['openmw.nearby']={players={player},actors={player,a,b}}
    package.loaded['openmw.util']={}
    package.loaded['scripts.Requiem.stealth_noise']={}
    o.script=dofile('scripts/Requiem/stealth_observer.lua')
end
npc(a);npc(b)
local UI={modes={}}
function UI.getWindowsForMode(mode) assert(mode=='SpellCreation'); return {SpellCreationDialog='SpellCreationDialog'} end
function UI.registerWindow(window, show, hide)
    assert(window=='SpellCreationDialog' and type(show)=='function' and type(hide)=='function')
end
function UI.getMode() return UI.modes[#UI.modes] end
function UI.removeMode(mode)
    for i=#UI.modes,1,-1 do if UI.modes[i]==mode then table.remove(UI.modes,i) end end
end
local smith, enchant = 0, 0
local I={UI=UI,RequiemSmithingUpgrade={openServiceHub=function(data)
    assert(data.serviceActor==a);smith=smith+1;table.insert(UI.modes,'Interface') end},
    RequiemEnchanting={openService=function(data)
    assert(data.serviceActor==a);enchant=enchant+1;table.insert(UI.modes,'Interface') end}}
package.loaded['openmw.interfaces']=I;package.loaded['openmw.self']=player
local host=dofile('scripts/Requiem/dialogue_service_redirect.lua')
local function drain()
    local pending=queue;queue={}
    for _,event in ipairs(pending) do
        assert(event.event=='RequiemDialogueFacing')
        event.actor.script.eventHandlers[event.event](event.data)
    end
end
local function modes(stack, target, old)
    old=old or UI.getMode();UI.modes=stack
    host.eventHandlers.UiModeChanged({oldMode=old,newMode=UI.getMode(),arg=target})
end
local function step(dt, noRelay)
    now=now+dt
    if not noRelay then host.engineHandlers.onUpdate() end
    drain()
    for _,o in ipairs({a,b}) do
        -- Native AI writes fresh controls each frame; the adapter does not stop it.
        o.controls.movement=1;o.controls.sideMovement=.2;o.controls.yawChange=0
        local previous=o.yaw
        o.script.engineHandlers.onUpdate(dt)
        if not paused then o.yaw=o.yaw+o.controls.yawChange end
        assert(math.abs(o.yaw-previous)<=math.rad(cfg.turnDegreesPerSecond)*dt+1e-8)
        assert(o.controls.use=='unchanged' and o.packages[1].marker=='original')
    end
end
local function owned(o) return o.script.interface.getControlOwnershipSnapshot().ownsControls end
local function errorAngle(o)
    local desired=math.atan2(player.position.x-o.position.x,player.position.y-o.position.y)
    return math.abs((desired-o.yaw+math.pi)%(2*math.pi)-math.pi)
end

-- Standing behind without conversation retains the rear Hello gate and never turns.
for _=1,60 do step(1/60) end
assert(a.yaw==0 and a.hello.modifier==-30 and not owned(a))
modes({'Container'},a);step(.05);assert(a.yaw==0 and not owned(a),'pickpocket is not conversation')
for _,fps in ipairs({30,60,144}) do
    modes({});step(1/fps);a.yaw=0
    modes({'Dialogue'},a)
    for _=1,math.ceil(1.1*fps) do step(1/fps) end
    assert(errorAngle(a)<=math.rad(cfg.finishAngleDegrees)+1e-6,'actual smooth 180-degree turn at '..fps)
    assert(owned(a) and a.controls.movement==0 and a.controls.sideMovement==0)
    assert(not owned(b) and b.yaw==0,'only the conversation actor may turn')
    assert(a.hello.base==30 and a.hello.modifier==0,'ordinary front Hello recovers after the turn')
end
-- Service stack and the original Smithing/Enchanting redirects keep the actor.
modes({'Dialogue','Barter'},a);step(.1);assert(owned(a))
modes({'Dialogue'},a);modes({'Dialogue','MerchantRepair'},a,'Dialogue');step(.1)
assert(smith==1 and UI.getMode()=='Interface' and owned(a))
modes({'Dialogue'},a);modes({'Dialogue','Enchanting'},a,'Dialogue');step(.1)
assert(enchant==1 and UI.getMode()=='Interface' and owned(a))
paused=true;local before=a.yaw;player.position.x=100
modes({'Dialogue','MainMenu'});step(.2);assert(a.yaw==before,'system pause prevents facing')
paused=false;modes({'Dialogue'},a);step(.1);assert(owned(a))

-- Closing/foreign UI releases the movement hold and does not leave residual yaw.
modes({'Interface'});step(.05);assert(not owned(a) and a.controls.movement==1 and a.controls.yawChange==0)
host.eventHandlers.UiModeChanged({newMode='Dialogue',arg=a});step(.05)
assert(not owned(a),'stale Dialogue event cannot reacquire a closed conversation')
modes({'Dialogue'},a);step(.05);assert(owned(a))
modes({'Dialogue'},b);step(.05);assert(not owned(a) and owned(b),'switch interlocutor')
modes({});step(.05);assert(not owned(b))

-- Authored Hello=0 still turns on explicit talk. Ambient suppression can be off.
a.hello.base=0;a.hello.modifier=0;a.yaw=0
balance.stealthPrototype.nativeGreeting.enabled=false
modes({'Dialogue'},a);step(.1);assert(owned(a) and a.yaw~=0 and a.hello.modifier==0)
balance.stealthPrototype.nativeGreeting.enabled=true
for _,condition in ipairs({'Combat','Pursue','fleeing','paralyzed','controlled'}) do
    if condition=='Combat' or condition=='Pursue' then a.busy=condition else a[condition]=true end
    step(.05);assert(not owned(a) and a.controls.yawChange==0,'yield to '..condition)
    a.busy=nil;a[condition]=nil
    if condition=='controlled' then
        -- Calm recovery intentionally forces a perception poll; that consumer
        -- has its own test. Recover the actual observer's transient state here.
        a.script.engineHandlers.onLoad(a.script.engineHandlers.onSave())
        step(cfg.refreshSeconds)
    else step(.05) end
    assert(owned(a))
end

-- Stop/lease/lifecycle failure paths cannot strand a held NPC.
step(cfg.leaseSeconds+.01,true);assert(not owned(a),'lost relay expires')
a.script.eventHandlers.RequiemDialogueFacing({player=player,active=true,expiresAt=now-.1})
step(.01,true);assert(not owned(a),'late expired pulse must not revive a turn')
step(cfg.refreshSeconds);assert(owned(a))
a.script.engineHandlers.onInactive();assert(not owned(a))
step(cfg.refreshSeconds);assert(owned(a))
local saved=a.script.engineHandlers.onSave();assert(type(saved.greeting)=='number')
a.script.engineHandlers.onLoad(saved);assert(not owned(a),'conversation itself is transient on load')
host.engineHandlers.onLoad();drain();step(.05);assert(not owned(a),'PLAYER load clears cached partner')
modes({'Dialogue'},a);step(.05);assert(owned(a))
host.engineHandlers.onInactive();drain();assert(not owned(a))
for _,condition in ipairs({'dead','invalid','enabled','cell'}) do
    modes({'Dialogue'},a);step(.05);assert(owned(a))
    local previous=a[condition]
    if condition=='enabled' then a.enabled=false
    elseif condition=='cell' then a.cell={isInSameSpace=function() return false end}
    else a[condition]=true end
    if condition=='invalid' then a.script.engineHandlers.onInactive() end
    step(.05);assert(not owned(a),'release on '..condition)
    a[condition]=previous
end
for _,entry in ipairs({'UiModes.omwscripts','UiModes.omwscripts.esp'}) do
    uiModes=entry;modes({'Dialogue'},a);step(.05);assert(not owned(a),'external NPC owner: '..entry)
end
uiModes=nil;cfg.enabled=false;modes({'Dialogue'},a);step(.05);assert(not owned(a))
cfg.enabled=true;modes({'Dialogue'},a);step(.05);assert(owned(a))
for _,gate in ipairs({'observer-disabled','processing-range'}) do
    if gate=='observer-disabled' then balance.stealthPrototype.enabled=false else a.active=false end
    step(.05);assert(not owned(a),gate)
    balance.stealthPrototype.enabled=true;a.active=true;step(cfg.refreshSeconds);assert(owned(a))
end
a.controls.yawChange=.123
modes({});drain()
assert(a.controls.yawChange==.123,'release cannot clear a yaw now owned by another controller')
modes({});step(.05)
report('PASS: actual dialogue host/queued NPC observer, FPS rear turn, service redirects, pause, target/close/stale/expiry/load/inactive gates, threats and UiModes ownership; no AI package changes')
