-- Independent game-model checks for policy, lease ownership and interrupted AI.
local propertyMessages={}
local stdoutPrint=print
print=function(...)
    local message=select(1,...)
    if type(message)=='string' and message:find('[Requiem:PropertyWatch]',1,true) then
        propertyMessages[#propertyMessages+1]=message
    end
    stdoutPrint(...)
end
local manifest=assert(io.open('Requiem.omwscripts')):read('*a')
assert(manifest:find('GLOBAL: scripts/Requiem/property_watch_global.lua',1,true))
assert(manifest:find('PLAYER: scripts/Requiem/property_watch_player.lua',1,true))
assert(manifest:find('NPC: scripts/Requiem/property_watch_npc.lua',1,true))
assert(manifest:find('NPC, CREATURE: scripts/Requiem/stealth_observer.lua',1,true)<manifest:find('NPC: scripts/Requiem/property_watch_npc.lua',1,true))
local cfg=require('scripts.Requiem.balance_config').propertyWatch
assert(cfg.runEnabled==true and cfg.runOnLostSight==true and cfg.matchPlayerRun==nil)
assert(cfg.runStartDistance>cfg.runStopDistance and cfg.runStopDistance==cfg.outerDistance)
-- The original policy/perception/native-Wander checks deliberately exercise
-- ordinary native walking. Distance-driven run has its own safety cases below.
cfg.runEnabled=false
local rules=require('scripts.Requiem.property_watch_rules')
local catalog=require('scripts.Requiem.property_catalog')
local cell={id='ald-ruhn, venim manor private quarters',isExterior=false}
assert(rules.restricted(catalog.lookup(cell.id),cell.id,cfg,'player'))
for _,id in ipairs({'ald-ruhn, manor district','ald-ruhn, sarethi manor','ald-ruhn, guild of mages','ald-ruhn, guard tower 1','unlisted house'}) do
    assert(not rules.restricted(catalog.lookup(id),id,cfg,'player'))
end
assert(not rules.restricted({reviewStatus='PROPOSED',access='PRIVATE'},'other',cfg,'player'))
assert(not rules.restricted({reviewStatus='STALE_REVIEW',access='PRIVATE'},'other',cfg,'player'))
cfg.permittedCells[cell.id]=true
assert(not rules.restricted(catalog.lookup(cell.id),cell.id,cfg,'player'))
cfg.permittedCells[cell.id]=nil
assert(not rules.confirmed({visualContact=true,awarenessScore=74},75))
assert(not rules.confirmed({visualContact=true,awarenessScore=100,invisibilityActive=true},75))
assert(not rules.confirmed({visualContact=true,awarenessScore=100,engineCombat=true},75))

local vector={};vector.__index=vector
function vector:length() return math.sqrt(self.x*self.x+self.y*self.y+self.z*self.z) end
local function v(x,y,z) return setmetatable({x=x,y=y,z=z or 0},vector) end
function vector.__sub(a,b) return v(a.x-b.x,a.y-b.y,a.z-b.z) end
function vector.__add(a,b) return v(a.x+b.x,a.y+b.y,a.z+b.z) end
function vector.__mul(a,b) return v(a.x*b,a.y*b,a.z*b) end
local queue,global,now={},nil,0
local pathCalls,pathStatus,pathThrows,rayBlocked,rayFault,rayDoor={},'Success',false,false,nil,nil
local function send(event,data,actor) queue[#queue+1]={event=event,data=data,actor=actor} end
local function actor(id,rid,x)
    local a={id=id,recordId=rid,position=v(x,0),cell=cell,enabled=true,
        packages={{type='Wander',tag='original routine'}},dead=false,fatigue=100,fight=30,
        -- Real neutral observer has current pulse sight but a false victim-local snapshot.
        awareness={awarenessVisualContact=true,visualContact=true,awarenessScore=100,state='UNAWARE'},
        victimSnapshot={visualContact=false,awarenessScore=100,state='UNAWARE'},started=0,holds=0,
        aiEnabled=true,aiTransitions={},facingYaw=0,controlWrites={}}
    a.controlsData={movement=0,sideMovement=0,yawChange=0,run=false,jump=false}
    a.controls=setmetatable({},{__index=a.controlsData,__newindex=function(_,key,value)
        a.controlsData[key]=value;a.controlsChanged=true;a.controlWrites[key]=value
    end})
    a.ATTACK_TYPE={NoAttack=0}
    a.bounds={shapeType=0,halfExtents=v(16,16,64)}
    a.object=a
    function a:isValid() return not self.invalid end
    function a:sendEvent(event,data) send(event,data,self) end
    function a:enableAI(enabled)
        if enabled and self.aiRestoreFault then error('injected native AI restoration failure') end
        self.aiEnabled=enabled;self.aiTransitions[#self.aiTransitions+1]=enabled
    end
    a.rotation={inverse=function()
        return setmetatable({},{__mul=function(_,value)
            local c,s=math.cos(a.facingYaw),math.sin(a.facingYaw)
            return v(c*value.x-s*value.y,s*value.x+c*value.y,value.z)
        end})
    end,getYaw=function() return a.facingYaw end}
    return a
end
local p=actor('p','player',0);p.isPlayer=true
local owner=actor('owner','bolvyn venim',900)
local guard=actor('guard','nidryne redas',500)
local outsider=actor('guest','caius cosades',50)
local types={Door={objectIsInstance=function(a) return a.isDoor==true end,
    isTeleport=function(a) return a.teleport==true end,
    isClosed=function(a) return a.closed==true and not a.opening end},
    Lockable={isLocked=function(a) return a.locked==true end,
        getTrapSpell=function(a) return a.trap end},
    Player={objectIsInstance=function(a) return a.isPlayer end},
    NPC={objectIsInstance=function(a) return not a.isPlayer end,
        record=function(a) if a.recordFault then error('record unavailable') end;return {class=a.classId} end},Actor={
    isDead=function(a) return a.dead end,
    canMove=function(a) return not a.dead and not a.cannotMove end,
    isSwimming=function(a) return a.swimming==true end,
    getPathfindingAgentBounds=function(a) return a.bounds end,
    activeEffects=function(a) return {getEffect=function() return {magnitude=a.paralyzed and 1 or 0} end} end,
    stats={dynamic={fatigue=function(a) return {current=a.fatigue} end},
        ai={fight=function(a) return {base=a.fight} end}}}}
package.loaded['openmw.core']={sendGlobalEvent=function(event,data) send(event,data) end,
    getSimulationTime=function() return now end}
package.loaded['openmw.world']={players={p}}
package.loaded['openmw.types']=types
package.loaded['openmw.util']={vector3=v}
package.loaded['openmw.nearby']={actors={p,owner,guard,outsider},
    FIND_PATH_STATUS={Success='Success',Partial='Partial',NavMeshNotFound='NavMeshNotFound'},
    NAVIGATOR_FLAGS={Walk=1,Swim=2,OpenDoor=4,UsePathgrid=8},
    COLLISION_TYPE={World=1,Door=2,Actor=4,HeightMap=8,Default=15},
    findPath=function(from,destination,options)
        pathCalls[#pathCalls+1]={from=v(from.x,from.y,from.z),
            destination=v(destination.x,destination.y,destination.z),options=options}
        if pathThrows then error('temporary navmesh failure') end
        return pathStatus,{v(from.x,from.y,from.z),v(destination.x,destination.y,destination.z)}
    end,
    castRay=function(from,to,options)
        assert(options.ignore==guard.object or options.ignore==owner.object or options.ignore==outsider.object)
        assert(not options.radius,'three supported point rays must not combine radius with ignore')
        if rayFault=='throws' then error('injected ray diagnostic failure') end
        if rayFault=='missing' then return nil end
        if rayDoor and rayDoor.closed then
            return {hit=true,hitObject=rayDoor,hitPos=v(rayDoor.position.x,rayDoor.position.y,from.z)}
        end
        return {hit=rayBlocked}
    end}
local function script(a)
    package.loaded['openmw.self']=a
    local ai={}
    ai.getActivePackage=function() return a.packages[1] end
    ai.isFleeing=function() return a.fleeing end
    ai.forEachPackage=function(fn) for _,pkg in ipairs(a.packages) do fn(pkg) end end
    ai.filterPackages=function(fn)
        local kept={};for _,pkg in ipairs(a.packages) do if fn(pkg) then kept[#kept+1]=pkg end end;a.packages=kept
    end
    ai.startPackage=function(options)
        assert(options.cancelOther==false and options.isRepeat==false)
        if options.type=='Travel' then
            a.started=a.started+1
            table.insert(a.packages,1,{type=options.type,destPosition=options.destPosition})
        else
            assert(options.type=='Wander' and options.distance==0 and options.duration==cfg.holdDurationSeconds)
            a.holds=a.holds+1
            table.insert(a.packages,1,{type='Wander',distance=0,duration=options.duration/3600,
                idle=options.idle,isRepeat=false})
        end
    end
    package.loaded['openmw.interfaces']={AI=ai,
        RequiemChair={isUsingChair=function()return a.chairUse==true end},
        RequiemIllusionControl={isUsingBed=function()return a.bedUse==true end},RequiemStealthObserver={
        getAwarenessSnapshot=function() return a.victimSnapshot end,
        getControlOwnershipSnapshot=function() return {version=1,ownsControls=a.observerOwns==true} end}}
    a.script=dofile('scripts/Requiem/property_watch_npc.lua')
end
script(owner);script(guard);script(outsider)
package.loaded['openmw.self']=p
local relay=dofile('scripts/Requiem/property_watch_player.lua')
global=dofile('scripts/Requiem/property_watch_global.lua')
local bootstrapLegacy=false
local function drain()
    local loops=0
    while #queue>0 do
        loops=loops+1;assert(loops<100)
        local item=table.remove(queue,1)
        local handlers=item.actor and item.actor.script.eventHandlers or global.eventHandlers
        assert(handlers[item.event],item.event)
        -- The legacy fixtures isolate downstream routes/controls; current cross-NPC
        -- sight coordination is exercised by the default policy cases below.
        if not (bootstrapLegacy and item.event=='RequiemPropertyWatchSight') then handlers[item.event](item.data) end
    end
end
local function tick(dt)
    now=now+dt
    for _,a in ipairs({owner,guard,outsider}) do
        if a.pulsesEnabled~=false then
            local pulse={sourceId=tostring(a.id),ttl=require('scripts.Requiem.balance_config').stealthPrototype.pulseTtlSeconds}
            for key,value in pairs(a.awareness) do pulse[key]=value end
            assert(relay.eventHandlers.Requiem_ThreatPulse(pulse)==nil,'do not consume the shared pulse')
        end
    end
    drain()
    for _,a in ipairs({owner,guard,outsider}) do
        a.controlWrites={}
        a.script.engineHandlers.onUpdate(dt)
    end
    drain();global.engineHandlers.onUpdate(dt);drain()
    -- Older route/control regressions begin with an already investigating NPC.
    -- Build that fixture through real seen -> lost -> grant -> reacquired events;
    -- no production start-on-sight switch or fabricated lease is introduced.
    if bootstrapLegacy and dt>0 then
        local startedCandidates={}
        for _,a in ipairs({owner,guard,outsider}) do
            if a.pulsesEnabled~=false and a.awareness.visualContact==true and not a.script.engineHandlers.onSave().home then
                startedCandidates[#startedCandidates+1]=a
                relay.eventHandlers.Requiem_ThreatPulse({sourceId=a.id,ttl=.9,awarenessVisualContact=false,
                    visualContact=false,lineOfSight=false,awarenessScore=100,state=a.awareness.state,
                    engineCombat=a.awareness.engineCombat,invisibilityActive=a.awareness.invisibilityActive})
                drain();a.script.engineHandlers.onUpdate(cfg.pollSeconds);drain()
            end
        end
        global.engineHandlers.onUpdate(cfg.pollSeconds);drain()
        for _,a in ipairs(startedCandidates) do
            local positive={sourceId=a.id,ttl=.9}
            for k,value in pairs(a.awareness) do positive[k]=value end
            relay.eventHandlers.Requiem_ThreatPulse(positive);drain()
            if not a.script.engineHandlers.onSave().home then a.script.engineHandlers.onLoad(nil) end
        end
    end
    if dt>0 then
        for _,a in ipairs({owner,guard,outsider}) do
            -- Native Travel clears Run every frame. Shared mChanged applies the
            -- complete cached input, so a run-only setter still risks old movement.
            local active=a.packages[1]
            if a.aiEnabled and active and active.type=='Travel' then
                a.controlsData.run=false
            end
            if a.controlsChanged then
                a.appliedMovement=a.controlsData.movement
                a.appliedSideMovement=a.controlsData.sideMovement
                a.appliedRun=a.controlsData.run
                a.facingYaw=a.facingYaw+(a.controlsData.yawChange or 0)
                a.controlsChanged=false
            end
        end
    end
end
local function sight(a,value)
    a.awareness.visualContact=value;a.awareness.awarenessVisualContact=value;a.awareness.lineOfSight=value
end
-- New user policy is checked with default production delays and no fixture bootstrap.
local originalCell=cell
local function resetVisitor()
    queue={};global.engineHandlers.onLoad(global.engineHandlers.onSave())
    for _,a in ipairs({owner,guard,outsider}) do
        a.script.engineHandlers.onLoad(nil);a.enabled=false;a.pulsesEnabled=false
        a.packages={{type='Wander',tag='original routine'}};a.controlWrites={};a.controlsChanged=false
        a.controlsData.movement=0;a.controlsData.sideMovement=0;a.controlsData.run=false
        a.observerOwns=false;a.started=0;a.holds=0;a.cell=cell;a.chairUse=nil;a.bedUse=nil
        a.awareness={visualContact=true,awarenessVisualContact=true,awarenessScore=100,state='UNAWARE'}
    end
    guard.enabled=true;guard.pulsesEnabled=true;guard.dead=false;guard.fatigue=100;guard.fight=30
    guard.position=v(500,0);guard.recordId='nidryne redas';guard.classId=nil
    p.cell=cell;p.position=v(0,0)
end
local function hideVisitor()
    local prior=p.position;rawset(p,'position',nil)
    setmetatable(p,{__index=function(_,key) if key=='position' then error('lost visitor current position read') end end})
    return function(position) setmetatable(p,nil);rawset(p,'position',position or prior) end
end
local function loseVisitor()
    sight(guard,false)
    for i=1,math.ceil(cfg.sightLossDelaySeconds/cfg.pollSeconds)+2 do tick(cfg.pollSeconds) end
end
resetVisitor()
for i=1,32 do tick(cfg.pollSeconds) end
assert(guard.started==0 and guard.holds==0 and #guard.packages==1
    and not guard.script.engineHandlers.onSave().home,'visible entrance preserves routine indefinitely')
sight(guard,false);tick(cfg.pollSeconds);tick(cfg.pollSeconds)
assert(guard.started==0 and not guard.script.engineHandlers.onSave().home,'brief loss cannot start checking')
sight(guard,true);tick(cfg.pollSeconds)
sight(guard,false);tick(cfg.pollSeconds);tick(cfg.pollSeconds)
assert(not guard.script.engineHandlers.onSave().home,'reacquisition resets continuous loss delay')
sight(guard,true);tick(cfg.pollSeconds)
local showVisitor=hideVisitor();loseVisitor()
assert(guard.script.engineHandlers.onSave().home and guard.packages[1].destPosition.x==0,
    'sustained loss starts at copied seen point without hidden coordinates')
assert(owner.started==0 and outsider.started==0)
showVisitor(v(0,0));sight(guard,true);guard.position=v(220,0)
for i=1,math.ceil(cfg.visibleSettleSeconds/cfg.pollSeconds)+2 do tick(cfg.pollSeconds) end
assert(not guard.script.engineHandlers.onSave().ownedHoldHours and guard.packages[1].type=='Travel'
    and guard.packages[1].destPosition.x==500,'reacquisition releases watch immediately and returns to work')
guard.position=v(500,0);tick(cfg.pollSeconds)
for i=1,12 do tick(cfg.pollSeconds) end
assert(#guard.packages==1 and not guard.script.engineHandlers.onSave().home,'visible visitor cannot retrigger after return')
loseVisitor();assert(guard.script.engineHandlers.onSave().home,'later hiding can start another check')
-- No seen visitor: silent invisible entry cannot arm from proximity or current position.
resetVisitor();sight(guard,false);guard.awareness.invisibilityActive=true
showVisitor=hideVisitor()
for i=1,12 do tick(cfg.pollSeconds) end
assert(not guard.script.engineHandlers.onSave().home and guard.started==0)
showVisitor()
-- A head turn / FOV-only negative while LoS remains clear is not hiding.
resetVisitor();tick(cfg.pollSeconds);sight(guard,false);guard.awareness.lineOfSight=true
for i=1,8 do tick(cfg.pollSeconds) end
assert(guard.started==0 and not guard.script.engineHandlers.onSave().home,'clear LoS FOV loss never starts a movement check')
-- Seeing the visitor through another household witness suppresses lost-point offers.
resetVisitor();owner.enabled=true;owner.pulsesEnabled=true;owner.position=v(900,0);tick(cfg.pollSeconds)
loseVisitor()
assert(not guard.script.engineHandlers.onSave().home and guard.started==0,'another confirmed household witness keeps visitor covered')
sight(owner,false)
for i=1,5 do tick(cfg.pollSeconds) end
assert(guard.script.engineHandlers.onSave().home and not owner.script.engineHandlers.onSave().home,'all witnesses losing sight selects one closest checker')
-- Another household witness reacquires the visitor: immediately release the checker.
sight(owner,true);tick(cfg.pollSeconds)
assert(not guard.script.engineHandlers.onSave().home,'another seeing witness ends active approach')
-- A zero-TTL seeing-witness clear unblocks selection immediately, not after TTL.
resetVisitor();owner.enabled=true;owner.pulsesEnabled=true;tick(cfg.pollSeconds);loseVisitor()
owner.pulsesEnabled=false
relay.eventHandlers.Requiem_ThreatPulse({sourceId=owner.id,ttl=0,awarenessVisualContact=false});drain()
tick(cfg.pollSeconds)
assert(guard.script.engineHandlers.onSave().home,'zero-TTL other witness clear removes view coverage immediately')
-- Expired witness pulses cannot permanently suppress checking.
resetVisitor();owner.enabled=true;owner.pulsesEnabled=true;tick(cfg.pollSeconds)
owner.pulsesEnabled=false;loseVisitor()
assert(guard.script.engineHandlers.onSave().home,'expired other-witness sight no longer blocks a lost-point lease')
-- Missing/expired contact does not fabricate negative visual evidence.
for _,lifecycle in ipairs({'expiry','load','inactive','public','busy'}) do
    resetVisitor();tick(cfg.pollSeconds)
    if lifecycle=='expiry' then guard.pulsesEnabled=false
    elseif lifecycle=='load' then guard.script.engineHandlers.onLoad(guard.script.engineHandlers.onSave())
    elseif lifecycle=='inactive' then guard.script.engineHandlers.onInactive();drain()
    elseif lifecycle=='public' then p.cell={id='ald-ruhn, manor district',isExterior=false}
    else table.insert(guard.packages,1,{type='Escort'}) end
    sight(guard,false)
    for i=1,8 do tick(cfg.pollSeconds) end
    assert(not guard.script.engineHandlers.onSave().home,lifecycle..' clears unstarted visitor memory')
end
-- At game frame rates the delay measures simulation time, not only poll-frame dt.
resetVisitor();tick(cfg.pollSeconds);sight(guard,false)
showVisitor=hideVisitor()
for i=1,44 do tick(1/60) end
assert(not guard.script.engineHandlers.onSave().home,'continuous loss delay cannot be shortened at 60 fps')
for i=1,24 do tick(1/60) end
assert(guard.script.engineHandlers.onSave().home,'loss delay advances between polls at 60 fps')
showVisitor()
-- Reacquiring sight at long range ends a check before further approach.
resetVisitor();tick(cfg.pollSeconds);loseVisitor()
local initialRoutes=guard.started
sight(guard,true);tick(cfg.pollSeconds)
assert(not guard.script.engineHandlers.onSave().home and guard.started==initialRoutes and #guard.packages==1,
    'distant sight reacquisition ends checking before player-relative Travel')
-- A guard hearing a visitor in open LoS only turns; seeing them then ends attention.
resetVisitor();guard.classId='guard';sight(guard,false);guard.awareness.lineOfSight=true
for k,value in pairs({noiseRate=10,heardX=0,heardY=0,heardZ=0}) do guard.awareness[k]=value end
for i=1,6 do tick(cfg.pollSeconds) end
assert(guard.started==0 and not guard.script.engineHandlers.onSave().home,
    'open-view hearing cannot start approach before recognition')
guard.classId=nil
-- Clear pulses discard idle memory even if a new negative pulse follows immediately.
resetVisitor();tick(cfg.pollSeconds)
relay.eventHandlers.Requiem_ThreatPulse({sourceId=guard.id,ttl=0,awarenessVisualContact=false});drain()
sight(guard,false);loseVisitor()
assert(not guard.script.engineHandlers.onSave().home,'clear pulse cannot turn into a lost-visitor investigation')
-- A queued lost offer must be rejected after actual sight returns.
resetVisitor();tick(cfg.pollSeconds);sight(guard,false)
for i=1,3 do tick(cfg.pollSeconds) end
now=now+cfg.pollSeconds
relay.eventHandlers.Requiem_ThreatPulse({sourceId=guard.id,ttl=.9,awarenessVisualContact=false,lineOfSight=false,awarenessScore=100,state='UNAWARE'})
drain();guard.script.engineHandlers.onUpdate(cfg.pollSeconds);drain()
relay.eventHandlers.Requiem_ThreatPulse({sourceId=guard.id,ttl=.9,awarenessVisualContact=true,awarenessScore=100,state='UNAWARE'})
drain();global.engineHandlers.onUpdate(cfg.pollSeconds);drain()
assert(not guard.script.engineHandlers.onSave().home,'grant revalidates lost contact instead of trusting queued point')
-- Deliver a selected grant after contact returns: the NPC must reject it too.
resetVisitor();tick(cfg.pollSeconds);sight(guard,false)
for i=1,3 do tick(cfg.pollSeconds) end
now=now+cfg.pollSeconds
relay.eventHandlers.Requiem_ThreatPulse({sourceId=guard.id,ttl=.9,awarenessVisualContact=false,lineOfSight=false,awarenessScore=100,state='UNAWARE'})
drain();guard.script.engineHandlers.onUpdate(cfg.pollSeconds);drain()
global.engineHandlers.onUpdate(cfg.pollSeconds)
local queuedGrant
for _,event in ipairs(queue) do if event.event=='RequiemPropertyWatchGrant' then queuedGrant=event.data end end
assert(queuedGrant,'coordinator selected the lost candidate before queued delivery')
queue={}
relay.eventHandlers.Requiem_ThreatPulse({sourceId=guard.id,ttl=.9,awarenessVisualContact=true,awarenessScore=100,state='UNAWARE'})
drain();guard.script.eventHandlers.RequiemPropertyWatchGrant(queuedGrant);drain()
assert(not guard.script.engineHandlers.onSave().home,'actual queued grant cannot override reacquired vision')
-- Reviewed public/mixed SHOP owner scope has no whole-cell access/crime change.
for _,id in ipairs({'ald-ruhn, cienne sintieve: alchemist','balmora, clagius clanler: outfitter','balmora, dralasa nithryon: pawnbroker'}) do
    local entry=catalog.lookup(id)
    assert(rules.watchable(entry,id,cfg,'player') and not rules.restricted(entry,id,cfg,'player'))
    assert(rules.witness(entry,entry.ownerNpcIds[1],cfg) and not rules.witness(entry,'guest',cfg))
    assert(not rules.watchable(entry,id,cfg,entry.ownerNpcIds[1]))
    cfg.permittedCells[id]=true;assert(not rules.watchable(entry,id,cfg,'player'));cfg.permittedCells[id]=nil
end
assert(rules.watchable(catalog.lookup('ald-ruhn, sarethi manor'),'ald-ruhn, sarethi manor',cfg,'player'))
assert(rules.witness(catalog.lookup('ald-ruhn, sarethi manor'),'athyn sarethi',cfg))
assert(not rules.watchable({kind='SHOP',reviewStatus='PROPOSED',access='PUBLIC'},'x',cfg,'player'))
assert(not rules.watchable(catalog.lookup('ald-ruhn, ald skar inn'),'ald-ruhn, ald skar inn',cfg,'player'))
cell={id='balmora, dralasa nithryon: pawnbroker',isExterior=false}
resetVisitor();guard.recordId='dralasa nithryon';guard.classId='guard'
for i=1,8 do tick(cfg.pollSeconds) end
assert(guard.started==0 and guard.holds==0,'shop owner remains at work while visitor is visible')
showVisitor=hideVisitor();loseVisitor()
assert(guard.packages[1].destPosition.x==0 and guard.script.engineHandlers.onSave().home,'shop owner checks lost visitor')
showVisitor()
resetVisitor();guard.recordId='dralasa nithryon';guard.classId='guard';sight(guard,false)
guard.awareness.noiseRate=10;guard.awareness.heardX=0;guard.awareness.heardY=0;guard.awareness.heardZ=0
showVisitor=hideVisitor();for i=1,8 do tick(cfg.pollSeconds) end
assert(guard.started==0 and guard.holds==0 and not guard.script.engineHandlers.onSave().home,
    'shop sound cannot create a PRIVATE guard investigation or a pre-vision turn')
showVisitor()
cell={id='pelagiad, mebestien ence: trader',isExterior=false}
resetVisitor();guard.recordId='mebestian ence'
outsider.enabled=true;outsider.pulsesEnabled=true;outsider.recordId='imperial guard';outsider.cell=cell
for i=1,8 do tick(cfg.pollSeconds) end
assert(guard.started==0 and outsider.started==0,'live Pelagiad merchant remains at work while visible')
showVisitor=hideVisitor();loseVisitor()
assert(guard.script.engineHandlers.onSave().home and guard.packages[1].destPosition.x==0
    and not outsider.script.engineHandlers.onSave().home,'Pelagiad owner checks hiding; non-owner resident guard cannot substitute')
showVisitor();outsider.recordId='caius cosades'
cell=originalCell;resetVisitor()
-- The older tests below isolate downstream mechanics using a long settled interval
-- and zero loss delay; the real default entry/delay/settle policy was verified above.
cfg.sightLossDelaySeconds=0;cfg.visibleSettleSeconds=1000000
bootstrapLegacy=true
owner.enabled=true;owner.pulsesEnabled=true;outsider.enabled=true;outsider.pulsesEnabled=true
owner.position=v(900,0);guard.position=v(500,0)

-- These existing sight factors are diagnostics only. They must be relayed
-- unchanged, without becoming additional property-watch confirmation gates.
guard.awareness.lineOfSight=false;guard.awareness.inFront=false
guard.awareness.fovFactor=0;guard.awareness.visibilityFactor=0
relay.eventHandlers.Requiem_ThreatPulse({sourceId=tostring(guard.id),ttl=.9,
    awarenessVisualContact=true,visualContact=false,awarenessScore=100,state='UNAWARE',
    lineOfSight=false,inFront=false,fovFactor=0,visibilityFactor=0})
local diagnosticRelay=queue[#queue].data
assert(diagnosticRelay.lineOfSight==false and diagnosticRelay.inFront==false
    and diagnosticRelay.fovFactor==0 and diagnosticRelay.visibilityFactor==0)
drain()
tick(cfg.pollSeconds);tick(cfg.pollSeconds)
assert(guard.started==1 and owner.started==0 and outsider.started==0,
    'nearest resident only; diagnostic sight factors must not override confirmed contact')
assert(guard.victimSnapshot.visualContact==false,'neutral snapshot regression must use real false field')
assert(#guard.packages==2 and guard.packages[2].tag=='original routine')
assert(guard.packages[1].destPosition.x==cfg.desiredDistance)
sight(owner,false)
-- Reaching the band must suspend original Wander, not resume its walking.
local original=guard.packages[2]
original.distance=0;original.duration=0;original.isRepeat=false;original.idle={}
for i=2,9 do original.idle['idle'..i]=0 end
local routes=guard.started
for i=1,6 do tick(cfg.pollSeconds) end
assert(guard.started==routes,'unchanged destination must not restart native navigation')
guard.position=v(220,0)
local previousYaw=guard.controls.yawChange
tick(cfg.pollSeconds)
assert(guard.packages[1].type=='Wander' and guard.packages[1].duration==cfg.holdDurationSeconds/3600)
assert(guard.packages[2]==original and #guard.packages==2,'preserve an original zero-distance Wander')
assert(guard.controls.yawChange==previousYaw,'do not apply cached Travel controls in first hold frame')
local holds=guard.holds
guard.controls.movement=1
tick(cfg.pollSeconds)
assert(guard.controls.yawChange==previousYaw,'yaw must wait for zero cached movement')
guard.controls.movement=0
for i=1,3 do tick(cfg.pollSeconds) end
assert(guard.holds==holds and #guard.packages==2,'hold package must remain single and active')
assert(guard.controls.yawChange~=nil,'established stationary hold can face visible player')
local foreignDuringHold={type='Travel',destPosition=v(9000,9000)}
table.insert(guard.packages,1,foreignDuringHold)
local yawBeforeInterrupt=guard.controls.yawChange
tick(cfg.pollSeconds)
assert(#guard.packages==2 and guard.packages[1]==foreignDuringHold and guard.packages[2]==original,
    'foreign interruption must remove own hold and preserve foreign/original packages')
assert(guard.controls.yawChange==yawBeforeInterrupt,'hold interruption must not write a yaw reset')
guard.packages={original};guard.position=v(500,0)
for i=1,4 do tick(cfg.pollSeconds) end
guard.position=v(220,0)
for i=1,3 do tick(cfg.pollSeconds) end
local savedHold=guard.script.engineHandlers.onSave();assert(savedHold.ownedHoldHours)
global.engineHandlers.onLoad(global.engineHandlers.onSave())
guard.script.engineHandlers.onLoad(savedHold)
tick(cfg.pollSeconds)
assert(#guard.packages==2 and guard.packages[1].type=='Travel' and guard.packages[2]==original,'load removes saved hold and returns home')
guard.position=v(500,0);tick(cfg.pollSeconds)
assert(#guard.packages==1 and guard.packages[1]==original)
for i=1,4 do tick(cfg.pollSeconds) end
guard.position=v(220,0);tick(cfg.pollSeconds)
assert(guard.packages[1].type=='Wander' and #guard.packages==2)
p.position=v(-400,0)
tick(cfg.pollSeconds)
assert(guard.packages[1].type=='Travel' and guard.packages[2]==original and #guard.packages==2,'follow after leaving band removes own hold only')
p.position=v(0,0);guard.position=v(500,0)
sight(owner,false)
local foreign={type='Travel',destPosition=v(1234,5678)}
table.insert(guard.packages,1,foreign)
tick(cfg.pollSeconds)
assert(guard.packages[1]==foreign and #guard.packages==2,'foreign AI must interrupt and survive cleanup')
guard.packages={{type='Wander',tag='original routine'}}
for i=1,4 do tick(cfg.pollSeconds) end
assert(guard.started>=2)
local count=guard.started
guard.position=v(300,0);sight(guard,false);p.position=v(8000,8000)
for i=1,3 do tick(cfg.pollSeconds) end
assert(guard.started==count+1 and #guard.packages==2 and guard.packages[1].type=='Travel'
    and guard.packages[1].destPosition.x==0 and guard.packages[1].destPosition.y==0,
    'lost sight may route only to the copied last-seen point')
for i=1,math.ceil(cfg.lostSightSeconds/cfg.pollSeconds)+1 do tick(cfg.pollSeconds) end
assert(guard.packages[1].type=='Travel' and guard.packages[1].destPosition.x==500,'return to initial position')
guard.position=v(500,0);tick(cfg.pollSeconds)
assert(#guard.packages==1 and guard.packages[1].tag=='original routine')
-- Reacquire only after seeing player, then save/load cleanup and restore original home.
p.position=v(0,0);sight(guard,true)
for i=1,4 do tick(cfg.pollSeconds) end
local saved=guard.script.engineHandlers.onSave();assert(saved.home and saved.ownedDestination)
local gsaved=global.engineHandlers.onSave()
global.engineHandlers.onLoad(gsaved)
guard.script.engineHandlers.onLoad(saved)
guard.position=v(300,0)
tick(cfg.pollSeconds)
assert(#guard.packages==2 and guard.packages[1].destPosition.x==500,'save/load home recovery')
guard.position=v(500,0);tick(cfg.pollSeconds)
-- Exit and inactivation clear the lease without following through a door.
for i=1,4 do tick(cfg.pollSeconds) end
p.cell={id='ald-ruhn, manor district',isExterior=false}
tick(cfg.pollSeconds)
for _,pkg in ipairs(guard.packages) do assert(pkg.type~='Follow' and pkg.type~='Combat' and pkg.type~='Pursue') end
p.cell=cell;guard.position=v(500,0)
for i=1,4 do tick(cfg.pollSeconds) end
guard.script.engineHandlers.onInactive();drain()
assert(guard.script.engineHandlers.onSave().home)
tick(cfg.pollSeconds)
-- Dead/unconscious/hostile and busy quest actors cannot acquire.
guard.dead=true;owner.fatigue=0
local before=guard.started
for i=1,6 do tick(cfg.pollSeconds) end
assert(guard.started==before)
guard.dead=false;guard.paralyzed=true
for i=1,4 do tick(cfg.pollSeconds) end
assert(guard.started==before)
guard.paralyzed=false;guard.fight=cfg.hostileFightThreshold
for i=1,4 do tick(cfg.pollSeconds) end
assert(guard.started==before)
guard.fight=30;guard.fleeing=true
for i=1,4 do tick(cfg.pollSeconds) end
assert(guard.started==before)
guard.fleeing=false;guard.packages={{type='Escort',target=p}}
for i=1,4 do tick(cfg.pollSeconds) end
assert(guard.started==before and guard.packages[1].type=='Escort')
local events=#queue;tick(0);assert(#queue==events and guard.started==before)
-- The relay is scoped to reviewed private cells and the actual object ID, not recordId.
local public=p.cell;p.cell={id='ald-ruhn, manor district',isExterior=false}
assert(relay.eventHandlers.Requiem_ThreatPulse({sourceId=tostring(guard.id),awarenessVisualContact=true})==nil)
assert(#queue==0,'public control must not relay')
p.cell=public
assert(relay.eventHandlers.Requiem_ThreatPulse({sourceId=guard.recordId,awarenessVisualContact=true})==nil)
assert(#queue==0,'NPC recordId must not stand in for object ID')
-- Unexpired NPC relay cannot survive a valid zero-TTL clear or an unrelated payload.
guard.packages={{type='Wander',tag='original routine'}};guard.pulsesEnabled=false
guard.script.engineHandlers.onLoad(nil)
local seen={sourceId=tostring(guard.id),player=p,cellId=cell.id,expiresAt=now+100,
    visualContact=true,awarenessScore=100,state='UNAWARE'}
guard.script.eventHandlers.RequiemPropertyWatchPerception(seen)
local pulse={sourceId=tostring(guard.id),ttl=0,awarenessScore=0,awarenessVisualContact=false,visualContact=false,state='UNAWARE'}
assert(relay.eventHandlers.Requiem_ThreatPulse(pulse)==nil);drain()
before=guard.started
for i=1,6 do tick(cfg.pollSeconds) end
assert(guard.started==before,'zero-TTL clear must remove positive contact')
seen.expiresAt=now+100
guard.script.eventHandlers.RequiemPropertyWatchPerception(seen)
-- Cache lifetime is bounded by the existing observer TTL, even for a malformed long expiry.
now=now+require('scripts.Requiem.balance_config').stealthPrototype.pulseTtlSeconds
for i=1,6 do tick(cfg.pollSeconds) end
assert(guard.started==before,'expired contact cannot acquire or route')
for _,bad in ipairs({
    {sourceId='another instance',player=p,cellId=cell.id},
    {sourceId=tostring(guard.id),player=outsider,cellId=cell.id},
    {sourceId=tostring(guard.id),player=p,cellId='ald-ruhn, manor district'},
}) do
    bad.expiresAt=now+100;bad.visualContact=true;bad.awarenessScore=100;bad.state='UNAWARE'
    guard.script.eventHandlers.RequiemPropertyWatchPerception(bad)
end
for i=1,6 do tick(cfg.pollSeconds) end
assert(guard.started==before,'wrong source/player/cell cannot acquire')
-- Inactive/load must require new perception, even if a prior pulse has not expired.
seen.expiresAt=now+100;guard.script.eventHandlers.RequiemPropertyWatchPerception(seen)
guard.script.engineHandlers.onInactive();drain()
for i=1,2 do tick(cfg.pollSeconds) end
assert(guard.started==before,'inactivation clears perception')
seen.expiresAt=now+100;guard.script.eventHandlers.RequiemPropertyWatchPerception(seen)
guard.script.engineHandlers.onLoad(nil)
for i=1,2 do tick(cfg.pollSeconds) end
assert(guard.started==before,'load clears perception')
-- A preexisting identical hold belongs to someone else and cannot be adopted/deleted.
local foreignHold={type='Wander',distance=0,duration=cfg.holdDurationSeconds/3600,isRepeat=false,idle={}}
for i=2,9 do foreignHold.idle['idle'..i]=0 end
guard.packages={foreignHold};guard.pulsesEnabled=true;guard.position=v(220,0)
for i=1,6 do tick(cfg.pollSeconds) end
assert(guard.started==before and guard.packages[1]==foreignHold and #guard.packages==1,
    'preexisting exact hold must be preserved and block watch')

-- Independent memory scenarios keep other residents out of selection so a hidden
-- player.position getter traps watcher reads, rather than unrelated nearest-pick work.
local function memoryScenario()
    queue={}
    global.engineHandlers.onLoad(global.engineHandlers.onSave())
    for _,a in ipairs({owner,guard,outsider}) do
        a.script.engineHandlers.onLoad(nil)
        a.packages={{type='Wander',tag='memory original routine'}}
        a.enabled=false;a.pulsesEnabled=false
    end
    guard.enabled=true;guard.pulsesEnabled=true;guard.dead=false;guard.paralyzed=false
    guard.fatigue=100;guard.fight=30;guard.fleeing=false;guard.position=v(500,0)
    guard.controls.movement=0;guard.controls.sideMovement=0
    guard.awareness={visualContact=true,awarenessVisualContact=true,awarenessScore=100,state='UNAWARE'}
    p.cell=cell;p.dead=false;p.position=v(0,0)
    tick(cfg.pollSeconds);tick(cfg.pollSeconds)
    assert(guard.packages[1].type=='Travel' and guard.packages[1].destPosition.x==cfg.desiredDistance)
    return guard.packages[2]
end
local function hidePosition()
    local prior=rawget(p,'position')
    rawset(p,'position',nil)
    setmetatable(p,{__index=function(_,key)
        if key=='position' then error('PROPERTY WATCH read the hidden actual player position') end
    end})
    return function(nextPosition)
        setmetatable(p,nil);rawset(p,'position',nextPosition or prior)
    end
end
local function memoryDestination(x,y)
    local package=guard.packages[1]
    assert(package.type=='Travel' and package.destPosition.x==x and package.destPosition.y==(y or 0),
        'memory destination must stay at the exact last confirmed point')
end

-- Loss during native Travel replaces the spacing goal with an immutable copy.
local memoryOriginal=memoryScenario()
local priorPosition=p.position
priorPosition.x=8000;priorPosition.y=9000 -- catches aliasing even before replacing the object field
sight(guard,false)
local reveal=hidePosition()
local memoryYaw=guard.controls.yawChange
tick(cfg.pollSeconds)
memoryDestination(0)
assert(guard.packages[2]==memoryOriginal and #guard.packages==2)
assert(guard.controls.yawChange==memoryYaw,'memory Travel must not write cached movement via yaw')
local memoryRoutes=guard.started
for i=1,3 do tick(cfg.pollSeconds) end
memoryDestination(0)
assert(guard.started==memoryRoutes,'unchanged memory point must not restart native navigation')
reveal(v(0,0))

-- Loss from a stationary watch must resume native navigation; arrival latches hold.
memoryOriginal=memoryScenario()
guard.position=v(220,0);tick(cfg.pollSeconds)
assert(guard.packages[1].type=='Wander' and guard.packages[2]==memoryOriginal)
priorPosition=p.position;priorPosition.x=9000
sight(guard,false);reveal=hidePosition()
tick(cfg.pollSeconds)
memoryDestination(0)
guard.position=v(cfg.lostSightArrivalDistance,0)
table.remove(guard.packages,1) -- native Travel may complete before the script's next update
tick(cfg.pollSeconds)
assert(guard.packages[1].type=='Wander' and guard.packages[2]==memoryOriginal,
    'arrival at remembered point must stop native Travel and hold')
memoryRoutes=guard.started
guard.position=v(cfg.lostSightArrivalDistance+100,0);tick(cfg.pollSeconds)
assert(guard.packages[1].type=='Wander' and guard.started==memoryRoutes,
    'arrival remains latched until confirmed reacquisition, even after displacement')

-- Confirmed reacquisition replaces memory and restarts the entire grace period.
reveal(v(-400,0));sight(guard,true);tick(cfg.pollSeconds)
assert(guard.packages[1].type=='Travel')
priorPosition=p.position;priorPosition.x=9999
sight(guard,false);reveal=hidePosition()
tick(cfg.pollSeconds)
memoryDestination(-400)
local graceSteps=math.floor(cfg.lostSightSeconds/cfg.pollSeconds)
assert(graceSteps>3)
for i=1,graceSteps-2 do tick(cfg.pollSeconds) end
memoryDestination(-400) -- previous loss duration must not shorten the refreshed timer
tick(cfg.pollSeconds)
assert(guard.packages[1].type=='Travel' and guard.packages[1].destPosition.x==500,
    'grace expiry must release memory and return to the saved home point')
reveal(v(0,0))

-- An expired/zero-TTL perception cache permits only prior memory, never fresh sight.
memoryOriginal=memoryScenario()
guard.pulsesEnabled=false
now=now+require('scripts.Requiem.balance_config').stealthPrototype.pulseTtlSeconds
reveal=hidePosition();tick(cfg.pollSeconds)
memoryDestination(0)
reveal(v(0,0))
memoryOriginal=memoryScenario()
guard.pulsesEnabled=false
assert(relay.eventHandlers.Requiem_ThreatPulse({sourceId=tostring(guard.id),ttl=0,
    awarenessScore=0,awarenessVisualContact=false,visualContact=false,state='UNAWARE'})==nil)
drain();reveal=hidePosition();tick(cfg.pollSeconds)
memoryDestination(0)
reveal(v(0,0))
memoryOriginal=memoryScenario()
guard.awareness.awarenessScore=74 -- visual contact below confirmation cannot refresh memory
priorPosition=p.position;priorPosition.x=9999
reveal=hidePosition();tick(cfg.pollSeconds)
memoryDestination(0)
reveal(v(0,0))

-- Invisible targets may be approached at the frozen memory point; hostile control yields.
memoryOriginal=memoryScenario()
sight(guard,false);guard.awareness.invisibilityActive=true;reveal=hidePosition()
tick(cfg.pollSeconds);memoryDestination(0)
guard.position=v(300,0)
guard.awareness.engineCombat=true;guard.awareness.state='COMBAT';tick(cfg.pollSeconds)
assert(#guard.packages==1 and guard.packages[1]==memoryOriginal,
    'observer combat must remove owned navigation immediately before native Combat appears')
reveal(v(0,0))
for _,state in ipairs({'SEARCHING','WARNING'}) do
    memoryOriginal=memoryScenario()
    sight(guard,false);guard.awareness.state=state;guard.position=v(300,0);reveal=hidePosition()
    tick(cfg.pollSeconds)
    assert(#guard.packages==1 and guard.packages[1]==memoryOriginal,
        'observer '..state..' must yield without starting a return route')
    reveal(v(0,0))
end

-- Foreign AI and dead witnesses always take precedence over a valid memory lease.
memoryOriginal=memoryScenario()
sight(guard,false);reveal=hidePosition();tick(cfg.pollSeconds);memoryDestination(0)
local memoryForeign={type='Travel',destPosition=v(4321,6789)}
table.insert(guard.packages,1,memoryForeign);tick(cfg.pollSeconds)
assert(#guard.packages==2 and guard.packages[1]==memoryForeign and guard.packages[2]==memoryOriginal)
reveal(v(0,0))
memoryOriginal=memoryScenario()
sight(guard,false);reveal=hidePosition();tick(cfg.pollSeconds);memoryDestination(0)
guard.dead=true;tick(cfg.pollSeconds)
assert(#guard.packages==1 and guard.packages[1]==memoryOriginal,'a dead watcher must not retain memory Travel')
reveal(v(0,0))

-- Memory is transient. A load/inactive reset cannot acquire or route without new sight.
for _,reset in ipairs({'load','inactive'}) do
    memoryOriginal=memoryScenario()
    sight(guard,false);reveal=hidePosition();tick(cfg.pollSeconds);memoryDestination(0)
    local memorySaved=guard.script.engineHandlers.onSave()
    guard.pulsesEnabled=false
    if reset=='load' then
        global.engineHandlers.onLoad(global.engineHandlers.onSave())
        guard.script.engineHandlers.onLoad(memorySaved)
    else
        guard.script.engineHandlers.onInactive();drain()
    end
    guard.position=v(500,0)
    tick(cfg.pollSeconds)
    for i=1,3 do tick(cfg.pollSeconds) end
    assert(#guard.packages==1 and guard.packages[1]==memoryOriginal,
        reset..' must require new confirmed sight and clear stale last-seen memory')
    reveal(v(0,0))
end
-- Initial distant recognition stays walking, including transient sight loss.
-- Each independent scenario resets ownership and initializes a fresh lease.
local function walkingEntry()
    guard.observerOwns=false;guard.script.engineHandlers.onInactive();drain()
    pathStatus='Success';pathThrows=false;rayBlocked=false;rayFault=nil;rayDoor=nil
    cfg.runEnabled=true;cfg.runOnLostSight=true;guard.facingYaw=-math.pi/2
    local routine=memoryScenario();pathCalls={}
    assert(guard.aiEnabled and guard.packages[1].type=='Travel')
    return routine
end
local walkOriginal=walkingEntry()
assert(guard.script.interfaceName=='RequiemPropertyWatch' and not guard.script.interface.getAttentionSnapshot().mode)
for i=1,math.ceil(cfg.runRetreatSampleSeconds/cfg.pollSeconds)*3 do tick(cfg.pollSeconds) end
assert(guard.aiEnabled and #pathCalls==0 and next(guard.controlWrites)==nil,
    'standing at a distant entry cannot cause an NPC to run')
guard.position=v(700,0)
for i=1,math.ceil(cfg.runRetreatSampleSeconds/cfg.pollSeconds) do tick(cfg.pollSeconds) end
assert(guard.aiEnabled and #pathCalls==0,'NPC moving away from stationary player cannot trigger a run')
sight(guard,false);local entryReveal=hidePosition();tick(cfg.pollSeconds)
assert(not guard.aiEnabled and #pathCalls==1 and guard.packages[1].destPosition.x==0,
    'an existing lost-visitor check may hurry to the remembered point without hidden coordinate reads')
local attention=guard.script.interface.getAttentionSnapshot()
assert(attention.mode=='searching' and attention.player==p,'quiet remembered-point approach must report HUD-only searching')
entryReveal(v(0,0))
-- Actual outward player movement must outpace the walking watcher enough to
-- grow separation for the configured window. Approaching/slow/tangential and
-- equal-speed following must not trigger an initial run.
for _,kind in ipairs({'approach','slow','tangent','matched'}) do
    walkingEntry()
    local steps=math.ceil(cfg.runRetreatSampleSeconds/cfg.pollSeconds)
    for i=1,steps do
        local distance=i*cfg.runRetreatMinSpeed*cfg.pollSeconds*(kind=='slow' and .5 or 2)
        if kind=='approach' then p.position=v(distance,0)
        elseif kind=='tangent' then p.position=v(0,distance)
        else p.position=v(-distance,0) end
        if kind=='matched' then guard.position=v(500-distance,0) end
        tick(cfg.pollSeconds)
        assert(guard.aiEnabled and #pathCalls==0,kind..' must not start running')
    end
end
walkingEntry()
local steps=math.ceil(cfg.runRetreatSampleSeconds/cfg.pollSeconds)
for i=1,steps do
    p.position=v(-i*cfg.runRetreatMinSpeed*2*cfg.pollSeconds,0)
    tick(cfg.pollSeconds)
    if i<steps then assert(guard.aiEnabled,'brief retreat must wait for the observation window') end
end
assert(not guard.aiEnabled and guard.appliedRun==true,'sustained fast retreat starts a catch-up run')
-- The same motion inside the distance gate remains walking.
walkingEntry();guard.position=v(cfg.outerDistance+1,0)
for i=1,steps do tick(cfg.pollSeconds) end
for i=1,steps do
    p.position=v(-i*cfg.runRetreatMinSpeed*2*cfg.pollSeconds,0);tick(cfg.pollSeconds)
    assert(guard.aiEnabled,'nearby fast movement must not bypass the separation gate')
end
cfg.runEnabled=false

-- Running starts from sustained visible retreat plus separation, never the player's pulse movement
-- mode. No simulated movement hides stale cached inputs: inspect the complete
-- input actually applied each frame while native AI is disabled.
local function runScenario(mode)
    guard.observerOwns=false
    guard.script.engineHandlers.onInactive();drain()
    pathStatus='Success';pathThrows=false;rayBlocked=false;rayFault=nil;cfg.runEnabled=false;cfg.runOnLostSight=true
    local routine=memoryScenario()
    guard.facingYaw=-math.pi/2 -- face the route's negative X direction
    guard.awareness.noiseMode=mode
    cfg.runEnabled=true
    pathCalls={}
    p.position=v(100,0);tick(cfg.pollSeconds) -- first observation after enabling run: walk
    assert(guard.aiEnabled and next(guard.controlWrites)==nil,'initial approach must walk')
    p.position=v(0,0);tick(cfg.runRetreatSampleSeconds) -- genuine fast outward motion
    assert(not guard.aiEnabled and guard.controls.run==true and guard.appliedRun==true,
        'confirmed fast retreat with sufficient separation must apply Run')
    assert(guard.controls.movement>0 and guard.appliedMovement>0,
        'run must include current forward movement, not stale cached movement')
    for _,field in ipairs({'movement','sideMovement','yawChange','pitchChange','run','sneak','jump','use'}) do
        assert(guard.controlWrites[field]~=nil,'exclusive run must rewrite complete cached control '..field)
    end
    assert(guard.controls.sideMovement==0 and guard.controls.sneak==false
        and guard.controls.jump==false and guard.controls.use==guard.ATTACK_TYPE.NoAttack)
    assert(guard.packages[1].type=='Travel' and guard.packages[2]==routine and #guard.packages==2,
        'run keeps its own Travel marker and the original routine')
    assert(#pathCalls==1 and pathCalls[1].destination.x==cfg.desiredDistance)
    assert(pathCalls[1].options.agentBounds==guard.bounds)
    assert(pathCalls[1].options.includeFlags==13 and pathCalls[1].options.destinationTolerance==cfg.runPathDestinationTolerance,
        'navigation must request Walk, OpenDoor, UsePathgrid and configured tolerance')
    return routine
end
local function restoredRun(message)
    assert(guard.aiEnabled and guard.controls.run==false and guard.controls.movement==0
        and guard.controls.sideMovement==0,message)
    assert(guard.aiTransitions[#guard.aiTransitions]==true,'restoration must explicitly enable native AI')
end

local runOriginal=runScenario('walk')
local transitions=#guard.aiTransitions
local queries=#pathCalls
tick(0)
assert(#guard.aiTransitions==transitions and #pathCalls==queries and next(guard.controlWrites)==nil,
    'paused zero-dt update must not touch controls, AI or navigation')
local middleDistance=(cfg.runStartDistance+cfg.runStopDistance)/2
guard.position=v(middleDistance,0);guard.awareness.noiseMode='still';tick(cfg.pollSeconds)
assert(not guard.aiEnabled and guard.appliedRun==true,'distance hysteresis must retain running between the two thresholds')
guard.position=v(cfg.runStopDistance,0);tick(cfg.pollSeconds)
restoredRun('the stop-distance boundary must restore native AI before stationary hold')
assert(guard.packages[1].type=='Wander' and guard.packages[2]==runOriginal)
guard.position=v(cfg.runStartDistance-1,0)
for i=1,3 do tick(cfg.pollSeconds) end
assert(guard.aiEnabled and guard.controls.run==false and guard.packages[1].type=='Travel',
    'after stopping, separation below the start boundary must remain native walking')
guard.position=v(cfg.runStartDistance,0);tick(cfg.pollSeconds)
assert(guard.aiEnabled and guard.controls.run==false,'distance alone cannot restart running after a hold')
guard.position=v(cfg.runStopDistance,0);tick(cfg.pollSeconds)
guard.position=v(cfg.runStartDistance,0);p.position=v(100,0);tick(cfg.pollSeconds)
p.position=v(0,0);tick(cfg.runRetreatSampleSeconds)
assert(not guard.aiEnabled and guard.appliedRun==true,'fast retreat at the exact start-distance boundary must start running')
for _,mode in ipairs({'walk','run','sprint','still'}) do
    runOriginal=runScenario(mode)
    guard.awareness.noiseMode=mode=='walk' and 'sprint' or 'walk';tick(cfg.pollSeconds)
    assert(not guard.aiEnabled and guard.appliedRun==true,
        'noiseMode '..mode..' must neither select nor cancel distance-driven running')
end
runOriginal=runScenario() -- absence of noiseMode is equally valid

runOriginal=runScenario()
cfg.runEnabled=false;tick(cfg.pollSeconds)
restoredRun('developer configuration must disable real running without suspending native Travel')
assert(guard.packages[1].type=='Travel' and guard.packages[2]==runOriginal)
cfg.runEnabled=true

-- Losing sight always runs toward the copied point, even if the last confirmed
-- approach was native walking. Hidden actual coordinates remain inaccessible.
guard.script.engineHandlers.onInactive();drain();cfg.runEnabled=false
runOriginal=memoryScenario()
guard.position=v(cfg.desiredDistance,0);tick(cfg.pollSeconds) -- an established nearby watch
guard.position=v(middleDistance,0);guard.facingYaw=-math.pi/2;cfg.runEnabled=true
guard.awareness.noiseMode='run';tick(cfg.pollSeconds)
assert(guard.aiEnabled and guard.packages[1].type=='Travel',
    'a new visible approach inside the hysteresis interval must begin with native walking')
priorPosition=p.position;priorPosition.x=8000;priorPosition.y=9000
sight(guard,false);guard.awareness.noiseMode='still';reveal=hidePosition();pathCalls={}
tick(cfg.pollSeconds);memoryDestination(0)
assert(not guard.aiEnabled and guard.appliedRun==true and #pathCalls==1
    and pathCalls[1].destination.x==0 and pathCalls[1].destination.y==0,
    'memory approach must run independently of the prior native-walk leg or pulse mode')
cfg.runOnLostSight=false;tick(cfg.pollSeconds)
restoredRun('runOnLostSight developer switch must restore native memory navigation')
memoryDestination(0)
cfg.runOnLostSight=true;tick(cfg.pollSeconds)
assert(not guard.aiEnabled and guard.appliedRun==true)
guard.position=v(cfg.lostSightArrivalDistance,0);tick(cfg.pollSeconds)
restoredRun('memory arrival from a prior walking leg must restore native hold')
assert(guard.packages[1].type=='Wander' and guard.packages[2]==runOriginal)
reveal(v(0,0))

-- A running spacing goal must be replaced immediately by the exact immutable
-- last-seen point; a changed hidden pulse cannot retarget it.
runOriginal=runScenario()
priorPosition=p.position;priorPosition.x=8000;priorPosition.y=9000
sight(guard,false);guard.awareness.noiseMode='walk';reveal=hidePosition()
queries=#pathCalls;tick(cfg.pollSeconds)
memoryDestination(0)
assert(not guard.aiEnabled and guard.appliedRun==true,'memory approach must run regardless of hidden pulse mode')
assert(#pathCalls==queries+1 and pathCalls[#pathCalls].destination.x==0 and pathCalls[#pathCalls].destination.y==0,
    'run must immediately replan from spacing goal to the exact copied memory point')
for _,route in ipairs(pathCalls) do
    assert(route.destination.x==cfg.desiredDistance or route.destination.x==0,
        'hidden current coordinates must never reach the navigation API')
end
guard.position=v(cfg.lostSightArrivalDistance,0);tick(cfg.pollSeconds)
restoredRun('memory arrival must stop manual run and return control to native hold')
assert(guard.packages[1].type=='Wander' and guard.packages[2]==runOriginal)
reveal(v(0,0))

-- The existing memory timer still bounds running. Returning home always uses
-- ordinary native walking, even when a hidden pulse reports sprinting.
runOriginal=runScenario('sprint')
sight(guard,false);reveal=hidePosition();tick(cfg.pollSeconds)
for i=1,math.ceil(cfg.lostSightSeconds/cfg.pollSeconds)-1 do
    guard.position=v(i%2==1 and 360 or 400,0) -- real progress prevents the unrelated stuck fallback
    tick(cfg.pollSeconds)
end
restoredRun('memory timeout must release manual run before returning home')
assert(guard.packages[1].type=='Travel' and guard.packages[1].destPosition.x==500
    and guard.packages[2]==runOriginal,'home return must retain its native-walk route and original routine')
reveal(v(0,0))

-- Partial/missing paths and a blocked swept segment degrade to ordinary native
-- walking. The retry limit prevents every-frame failures from hanging an actor.
local function fallbackMessages()
    local messages={}
    for _,message in ipairs(propertyMessages) do
        if message:find('RUN_FALLBACK | reason=',1,true) then messages[#messages+1]=message end
    end
    return messages
end
for _,failure in ipairs({'Partial','NavMeshNotFound','throws','blocked','ray-throws','ray-missing'}) do
    runOriginal=runScenario()
    if failure=='throws' then pathThrows=true
    elseif failure=='blocked' then rayBlocked=true
    elseif failure=='ray-throws' then rayFault='throws'
    elseif failure=='ray-missing' then rayFault='missing'
    else pathStatus=failure end
    p.position=v(-400,0) -- force an immediate route refresh through a visible retarget
    tick(cfg.travelRefreshSeconds)
    restoredRun('navigation failure '..failure..' must restore native walking')
    assert(guard.packages[1].type=='Travel' and guard.packages[2]==runOriginal and #guard.packages==2)
    local failures=fallbackMessages()
    if failure=='blocked' or failure=='ray-throws' or failure=='ray-missing' then
        local reason=failure=='blocked' and 'path-segment-blocked'
            or failure=='ray-throws' and 'path-segment-query-error' or 'path-segment-query-missing'
        local diagnostic=failures[#failures]
        assert(diagnostic:find('RUN_FALLBACK | reason='..reason,1,true))
        for _,field in ipairs({'ray=centre','pathPoint=2','record=-','object=-','type=-','hit=-',
            'from=','to=','point=','bounds=','radius='}) do
            assert(diagnostic:find(field,1,true),'blocked-ray diagnostic is missing '..field)
        end
    end
    queries=#pathCalls;tick(cfg.pollSeconds)
    assert(#pathCalls==queries,'failed run path must observe configured retry delay')
    assert(#fallbackMessages()==#failures,'retry cooldown must suppress repeated fallback diagnostics')
end

-- Native Combat and a foreign quest route retain their complete package stack
-- while the watcher removes only its own route and restores exclusive inputs.
for _,kind in ipairs({'Combat','Escort','Travel'}) do
    runOriginal=runScenario()
    local interrupted={type=kind,target=p,destPosition=v(1234,5678),tag='foreign task'}
    table.insert(guard.packages,1,interrupted)
    if kind=='Combat' then guard.awareness.engineCombat=true;guard.awareness.state='COMBAT' end
    tick(cfg.pollSeconds)
    restoredRun('foreign '..kind..' must restore native AI and cancel only watcher input')
    assert(#guard.packages==2 and guard.packages[1]==interrupted and guard.packages[2]==runOriginal,
        'foreign '..kind..' and original routine must both survive run cleanup')
end

-- A fresh ownership query overrides even an UNAWARE pulse. Once the observer
-- owns controls, watcher cleanup must not zero its input or reenable native AI.
runOriginal=runScenario()
guard.observerOwns=true
local sentinel={movement=.37,sideMovement=-.23,yawChange=.19,pitchChange=.11,
    run=false,sneak=true,jump=true,use=7}
for field,value in pairs(sentinel) do guard.controls[field]=value end
transitions=#guard.aiTransitions;tick(cfg.pollSeconds)
assert(next(guard.controlWrites)==nil and #guard.aiTransitions==transitions and not guard.aiEnabled,
    'manual observer takeover must have no watcher controls or enableAI writes')
for field,value in pairs(sentinel) do assert(guard.controls[field]==value,'observer sentinel overwritten: '..field) end
assert(#guard.packages==1 and guard.packages[1]==runOriginal,
    'manual observer takeover removes owned Travel without replacing its original AI')
assert(guard.script.engineHandlers.onSave().runOwned==false,'watcher ownership ends at observer handoff')
guard.observerOwns=false;guard:enableAI(true) -- the observer later releases its own manual ownership

-- Recovery persists only a pending restoration marker. Routes, the run latch and
-- confirmed memory remain transient; the first unpaused update restores AI.
runOriginal=runScenario()
local runSaved=guard.script.engineHandlers.onSave()
assert(runSaved.runOwned==true and runSaved.ownedDestination)
assert(not runSaved.memoryPoint and not runSaved.runningRequested and not runSaved.path
    and not runSaved.runSamplePoint and not runSaved.watchEstablished)
guard.pulsesEnabled=false
global.engineHandlers.onLoad(global.engineHandlers.onSave())
transitions=#guard.aiTransitions
guard.script.engineHandlers.onLoad(runSaved)
assert(not guard.aiEnabled and #guard.aiTransitions==transitions,'onLoad defers manual restoration until active update')
tick(0)
assert(not guard.aiEnabled and #guard.aiTransitions==transitions,'paused recovery must not restore controls')
guard.position=v(500,0);tick(cfg.pollSeconds)
restoredRun('saved manual run ownership must recover native AI on reactivation')
assert(#guard.packages==1 and guard.packages[1]==runOriginal)
assert(guard.script.engineHandlers.onSave().runOwned==false)
tick(cfg.pollSeconds)
assert(#guard.packages==1,'saved run marker must not recreate a route without fresh sight')
guard.position=v(middleDistance,0);guard.pulsesEnabled=true;guard.awareness.noiseMode='sprint'
for i=1,4 do tick(cfg.pollSeconds) end
assert(guard.aiEnabled and guard.controls.run==false and guard.packages[1].type=='Travel',
    'a load must clear the running latch before fresh sight inside the hysteresis interval')
guard.position=v(700,0)
for i=1,math.ceil(cfg.runRetreatSampleSeconds/cfg.pollSeconds)+1 do tick(cfg.pollSeconds) end
assert(guard.aiEnabled,'load must require fresh retreat even at a large gap')

runOriginal=runScenario()
guard.pulsesEnabled=false;guard.script.engineHandlers.onInactive();drain()
restoredRun('inactivation must immediately release manual run input')
assert(guard.script.engineHandlers.onSave().runOwned==false)
guard.position=v(500,0);tick(cfg.pollSeconds)
assert(#guard.packages==1 and guard.packages[1]==runOriginal,'inactive recovery keeps the original AI and requires new sight')
guard.position=v(middleDistance,0);guard.pulsesEnabled=true;guard.awareness.noiseMode='run'
for i=1,4 do tick(cfg.pollSeconds) end
assert(guard.aiEnabled and guard.controls.run==false and guard.packages[1].type=='Travel',
    'inactivation must clear the running latch before fresh sight inside the hysteresis interval')
guard.position=v(700,0)
for i=1,math.ceil(cfg.runRetreatSampleSeconds/cfg.pollSeconds)+1 do tick(cfg.pollSeconds) end
assert(guard.aiEnabled,'inactivation must clear old retreat samples at a large gap')

-- Attempting forward input without any progress must time out even when valid
-- path refreshes keep succeeding. Ordinary native walking can then resolve it.
runOriginal=runScenario()
for i=1,math.ceil(cfg.runStuckSeconds/cfg.pollSeconds) do tick(cfg.pollSeconds) end
restoredRun('no-progress timeout must release manual movement rather than leave an actor frozen')
assert(#guard.packages==2 and guard.packages[1].type=='Travel' and guard.packages[2]==runOriginal)
queries=#pathCalls;tick(cfg.pollSeconds)
assert(#pathCalls==queries and guard.aiEnabled,'no-progress fallback must wait before retrying manual run')

-- Failed native-AI restoration cannot silently discard its ownership marker.
-- The next active update retries cleanup and preserves foreign/original AI.
runOriginal=runScenario()
local restoreForeign={type='Combat',target=p,tag='foreign during restoration fault'}
table.insert(guard.packages,1,restoreForeign)
guard.aiRestoreFault=true;tick(cfg.pollSeconds)
local pendingRestore=guard.script.engineHandlers.onSave()
assert(not guard.aiEnabled and pendingRestore.runOwned==true and pendingRestore.ownedDestination,
    'failed restoration must remain saveable and recoverable')
assert(guard.controls.movement==0 and guard.controls.run==false,
    'failed native restoration must still cancel the watcher forward/run inputs')
assert(#guard.packages==3 and guard.packages[1]==restoreForeign and guard.packages[3]==runOriginal,
    'failed restoration must retain owned-route metadata while preserving foreign/original packages')
guard.aiRestoreFault=false;tick(cfg.pollSeconds)
restoredRun('next active update must retry failed restoration and restore native AI')
assert(guard.script.engineHandlers.onSave().runOwned==false)
assert(#guard.packages==2 and guard.packages[1]==restoreForeign and guard.packages[2]==runOriginal,
    'recovery must remove only the watcher route, never the interrupting native Combat')

-- A closed same-cell door on the observed route must be activated normally,
-- including loss from walking; hidden coordinates remain inaccessible.
local function door()
    local d={id='test door',recordId='in_r_s_door_01',isDoor=true,closed=true,cell=cell,
        position=v(0,0),requests=0}
    function d:isValid() return not self.invalid end
    function d:activateBy(a)
        assert(a==guard,'the watcher must be the activating actor')
        self.requests=self.requests+1;self.opening=true
    end
    return d
end
cfg.runEnabled=false
memoryOriginal=memoryScenario();guard.position=v(220,0);tick(cfg.pollSeconds)
rayDoor=door();sight(guard,false);reveal=hidePosition()
tick(cfg.pollSeconds)
assert(rayDoor.requests==1 and guard.packages[1].type=='Travel',
    'walking/lost sight must open the obstructing door on the frozen route')
for i=1,math.floor(cfg.lostSightSeconds/cfg.pollSeconds) do tick(cfg.pollSeconds) end
assert(rayDoor.requests==1 and guard.packages[1].destPosition.x==0,
    'opening animation must not toggle shut; a bounded sight grace extends this loss')
for i=1,math.ceil(cfg.doorSightGraceSeconds/cfg.pollSeconds) do tick(cfg.pollSeconds) end
assert(guard.packages[1].destPosition.x==500 and guard.aiEnabled,
    'door grace must expire without hidden coordinate tracking or infinite pursuit')
reveal(v(0,0));rayDoor=nil

-- Reaching the last-seen tolerance beside a door still probes past that point.
memoryOriginal=memoryScenario();guard.position=v(100,0);sight(guard,false)
rayDoor=door();rayDoor.position=v(-50,0);reveal=hidePosition()
tick(cfg.pollSeconds)
assert(rayDoor.requests==1 and guard.packages[1].type=='Wander')
tick(cfg.pollSeconds)
assert(guard.packages[1].type=='Wander','hold faces only the frozen point while waiting for sight')
reveal(v(-400,0));rayDoor.closed=false;rayDoor=nil;sight(guard,true);tick(cfg.pollSeconds)
assert(guard.packages[1].type=='Travel','new confirmed sight must resume following through the opened doorway')

-- No teleport, lock/trap bypass, remote/invalid/disabled door interaction or
-- activation from a merely nearby door behind a first-hit wall.
local doors=require('scripts.Requiem.property_watch_doors')
local util=package.loaded['openmw.util']
local helper=doors.new(guard,package.loaded['openmw.nearby'],types,util,cfg,function() end)
guard.position=v(100,0)
for _,kind in ipairs({'teleport','locked','trapped','invalid','disabled','different-cell','opening','open','far'}) do
    local d=door()
    if kind=='trapped' then d.trap={} elseif kind=='different-cell' then d.cell={id='other'}
    elseif kind=='disabled' then d.enabled=false elseif kind=='open' then d.closed=false
    else d[kind]=true end
    local hit=kind=='far' and v(1000,0,64) or v(0,0,64)
    helper.reset();assert(not helper.tryOpen(d,hit),kind)
    assert(d.requests==0,kind..' must not activate a door')
end
helper.reset();rayDoor=door();rayDoor.isDoor=false
assert(not helper.probe(v(0,0),cfg.doorProbeSeconds) and rayDoor.requests==0,
    'a first world hit must not activate a door behind it')
rayDoor=nil
cfg.openDoors=false;helper.reset();local d=door()
assert(not helper.tryOpen(d,v(0,0,64)));cfg.openDoors=true

-- Running uses OpenDoor path flags and requests opening the actual blocked
-- navmesh segment, then restores native walking until geometry clears.
runOriginal=runScenario();rayDoor=door();rayDoor.position=v(guard.position.x-100,0)
tick(cfg.pollSeconds)
assert(rayDoor.requests==1 and guard.aiEnabled and guard.packages[2]==runOriginal)
rayDoor.closed=false;rayDoor=nil
for i=1,math.ceil(cfg.runRetrySeconds/cfg.pollSeconds)+1 do tick(cfg.pollSeconds) end
assert(not guard.aiEnabled and guard.controls.run==true,'running retries after the door geometry clears')

-- Native door avoidance temporarily owns locomotion without ending an existing
-- watcher lease. Heartbeats must continue past the ordinary lease duration.
-- The live door avoidance lasted about 3 seconds, longer than the former 2s cap.
guard.script.engineHandlers.onInactive();drain();cfg.runEnabled=false
memoryOriginal=memoryScenario()
sight(guard,false);reveal=hidePosition();tick(cfg.pollSeconds)
local avoidance={type='AvoidDoor',tag='native door animation'}
table.insert(guard.packages,1,avoidance)
local leaseSerial=global.engineHandlers.onSave().serial
for i=1,math.ceil(3.25/cfg.pollSeconds) do
    tick(cfg.pollSeconds)
    assert(guard.packages[1]==avoidance and guard.packages[2] and guard.packages[2].type=='Travel'
        and guard.packages[2].destPosition.x==0
        and guard.packages[3]==memoryOriginal and next(guard.controlWrites)==nil,
        'AvoidDoor preserves route/lease and owns all native movement')
end
assert(global.engineHandlers.onSave().serial==leaseSerial)
tick(0);assert(guard.packages[1]==avoidance and next(guard.controlWrites)==nil,'paused avoidance must preserve native movement')
table.remove(guard.packages,1);tick(cfg.pollSeconds);memoryDestination(0)
assert(guard.packages[2]==memoryOriginal and global.engineHandlers.onSave().serial==leaseSerial,
    'after a full native door avoidance, resume the same route under the same lease')
reveal(v(0,0))
-- A stalled native avoidance cannot hold a watcher forever; foreign combat
-- alongside it must still interrupt immediately and survive cleanup.
for _,kind in ipairs({'timeout','Combat'}) do
    memoryOriginal=memoryScenario();sight(guard,false);tick(cfg.pollSeconds)
    avoidance={type='AvoidDoor'};table.insert(guard.packages,1,avoidance)
    if kind=='Combat' then table.insert(guard.packages,1,{type='Combat',target=p}) end
    for i=1,kind=='timeout' and math.ceil(cfg.doorAvoidTimeoutSeconds/cfg.pollSeconds) or 1 do tick(cfg.pollSeconds) end
    assert(guard.packages[1].type==(kind=='Combat' and 'Combat' or 'AvoidDoor'))
    for _,pkg in ipairs(guard.packages) do assert(pkg.type~='Travel','abort must remove only owned Travel') end
end

-- Arriving late still gets a separate bounded inspection, with safe turning
-- only on an established stationary hold and no hidden-coordinate reads.
memoryOriginal=memoryScenario();sight(guard,false);reveal=hidePosition()
for i=1,math.floor(cfg.lostSightSeconds/cfg.pollSeconds)-2 do tick(cfg.pollSeconds) end
memoryDestination(0)
guard.position=v(cfg.lostSightArrivalDistance,0)
local firstYaw=guard.controls.yawChange
tick(cfg.pollSeconds)
assert(guard.packages[1].type=='Wander' and guard.controls.yawChange==firstYaw)
for i=1,math.ceil(cfg.searchInspectSeconds/cfg.pollSeconds)-1 do
    tick(cfg.pollSeconds)
    assert(guard.packages[1].type=='Wander','arrival must get a full separate inspection interval')
    assert(guard.controlWrites.yawChange and guard.controlWrites.yawChange>0,'stationary inspection must look around')
end
tick(cfg.pollSeconds)
assert(guard.packages[1].type=='Travel' and guard.packages[1].destPosition.x==500)
reveal(v(0,0))
-- Native inputs that never settle must not create an infinite inspection.
memoryOriginal=memoryScenario();sight(guard,false);guard.position=v(100,0)
guard.controls.movement=1;reveal=hidePosition()
for i=1,math.ceil(cfg.searchInspectSeconds/cfg.pollSeconds) do
    tick(cfg.pollSeconds);assert(not guard.controlWrites.yawChange,'unsafe cached movement prohibits yaw')
end
tick(cfg.pollSeconds)
assert(guard.packages[1].type=='Travel' and guard.packages[1].destPosition.x==500)
guard.controls.movement=0;reveal(v(0,0))

-- A heard source legitimately replaces the remembered point, without reading
-- the hidden live player position. Silence freezes it and restores the timeout.
memoryOriginal=memoryScenario();sight(guard,false);reveal=hidePosition()
guard.awareness.noiseRate=10;guard.awareness.heardX=-400;guard.awareness.heardY=50;guard.awareness.heardZ=0
tick(cfg.pollSeconds);memoryDestination(-400,50)
local heardRoutes=guard.started
tick(cfg.pollSeconds);assert(guard.started==heardRoutes,'same audible point must retain native route')
-- Small individual steps must accumulate against the issued route, rather than
-- resetting the retarget reference each perception poll.
for i=1,4 do guard.awareness.heardX=-400-i*cfg.travelRetargetDistance/2;tick(cfg.pollSeconds) end
assert(guard.started>heardRoutes and guard.packages[1].destPosition.x<-400,
    'gradual audible movement must eventually retarget the issued native route')
guard.awareness.noiseRate=0;guard.awareness.heardX=nil;guard.awareness.heardY=nil;guard.awareness.heardZ=nil
for i=1,math.ceil(cfg.lostSightSeconds/cfg.pollSeconds) do tick(cfg.pollSeconds) end
assert(#guard.packages==1 and guard.packages[1]==memoryOriginal,'quiet finishes watch at its original home')
reveal(v(0,0))

local function idleHearingScenario()
    guard.script.engineHandlers.onInactive();drain();cfg.runEnabled=false
    memoryOriginal=memoryScenario()
    guard.script.engineHandlers.onInactive();drain()
    guard.packages={memoryOriginal};guard.script.engineHandlers.onLoad(nil)
    global.engineHandlers.onLoad(global.engineHandlers.onSave())
    guard.awareness={visualContact=false,awarenessVisualContact=false,awarenessScore=0,state='UNAWARE',
        noiseRate=10,heardX=500,heardY=-200,heardZ=0}
    guard.facingYaw=0;guard.controls.movement=0;guard.controls.sideMovement=0
    return global.engineHandlers.onSave().serial
end
leaseSerial=idleHearingScenario();reveal=hidePosition()
tick(cfg.pollSeconds)
assert(guard.packages[1].type=='Wander' and #guard.packages==2)
assert(guard.script.interface.getAttentionSnapshot().mode=='heard' and guard.script.interface.getAttentionSnapshot().player==p)
assert(not guard.controlWrites.yawChange,'first heard hold frame must not touch cached native controls')
tick(cfg.pollSeconds)
assert(guard.controlWrites.yawChange and guard.controlWrites.yawChange~=0,
    'a resident turns toward footsteps behind without visible contact')
assert(global.engineHandlers.onSave().serial==leaseSerial and not guard.script.engineHandlers.onSave().home,
    'hearing alone never grants a watcher lease or starts pursuit')
guard.awareness.noiseRate=0
for i=1,math.ceil(cfg.heardLookSeconds/cfg.pollSeconds)+1 do tick(cfg.pollSeconds) end
assert(#guard.packages==1 and guard.packages[1]==memoryOriginal,'quiet restores original routine')
assert(not guard.script.interface.getAttentionSnapshot().mode,'expired sound turn clears HUD attention')
reveal(v(0,0))
for _,gate in ipairs({'quiet','no-coordinates','WARNING','SEARCHING','COMBAT','observer','foreign','permitted','public','nonresident'}) do
    leaseSerial=idleHearingScenario()
    if gate=='quiet' then guard.awareness.noiseRate=0
    elseif gate=='no-coordinates' then guard.awareness.heardX=nil
    elseif gate=='observer' then guard.observerOwns=true
    elseif gate=='foreign' then guard.packages={{type='AvoidDoor'},memoryOriginal}
    elseif gate=='permitted' then cfg.permittedCells[cell.id]=true
    elseif gate=='public' then p.cell={id='ald-ruhn, manor district',isExterior=false}
    elseif gate=='nonresident' then guard.recordId='caius cosades'
    else guard.awareness.state=gate end
    for i=1,3 do tick(cfg.pollSeconds) end
    assert(not guard.script.engineHandlers.onSave().ownedHoldHours and next(guard.controlWrites)==nil,
        gate..' must not react to civilian hearing')
    assert(global.engineHandlers.onSave().serial==leaseSerial)
    cfg.permittedCells[cell.id]=nil;p.cell=cell;guard.recordId='nidryne redas';guard.observerOwns=false
end
-- Scope change and lifecycle cleanup remove a heard hold without importing it
-- as a watch or touching original/foreign packages.
for _,reset in ipairs({'permitted','load','inactive'}) do
    idleHearingScenario();tick(cfg.pollSeconds)
    local heardSaved=guard.script.engineHandlers.onSave();assert(heardSaved.ownedHoldHours and not heardSaved.home)
    guard.pulsesEnabled=false
    if reset=='load' then guard.script.engineHandlers.onLoad(heardSaved)
    elseif reset=='inactive' then guard.script.engineHandlers.onInactive();drain()
    else cfg.permittedCells[cell.id]=true end
    tick(cfg.pollSeconds)
    assert(#guard.packages==1 and guard.packages[1]==memoryOriginal,reset..' must clean a heard hold')
    assert(not guard.script.interface.getAttentionSnapshot().mode,reset..' clears HUD attention')
    cfg.permittedCells[cell.id]=nil
end

-- A guard may acquire the same single lease from an audible sample, without
-- any previous visual contact or reading the hidden player's current position.
local function soundInvestigation()
    idleHearingScenario()
    guard.classId='guard';guard.awareness.invisibilityActive=true
    guard.awareness.heardX=-400;guard.awareness.heardY=50
    cfg.runEnabled=true
    return hidePosition()
end
reveal=soundInvestigation()
tick(cfg.pollSeconds)
local soundHome=guard.script.engineHandlers.onSave().home
assert(soundHome and guard.script.interface.getAttentionSnapshot().mode=='searching',
    'audible guard lease starts HUD search without visual confirmation')
local soundLease=global.engineHandlers.onSave().serial
tick(cfg.pollSeconds)
assert(guard.packages[1].type=='Travel' and guard.packages[1].destPosition.x==-400
    and guard.packages[1].destPosition.y==50,'guard walks to copied audible point')
assert(guard.aiEnabled and not guard.controls.run,'initial sound approach does not rush the player')
local soundRoutes=guard.started
guard.awareness.noiseRate=0;guard.awareness.heardX=nil;guard.awareness.heardY=nil;guard.awareness.heardZ=nil
tick(cfg.pollSeconds)
assert(guard.started==soundRoutes and guard.script.interface.getAttentionSnapshot().mode=='searching',
    'quiet search keeps frozen evidence and partial eye, not hidden tracking')
guard.position=v(-400,50);tick(cfg.pollSeconds)
assert(guard.packages[1].type=='Wander','arrival enters existing bounded inspection')
for i=1,math.ceil(cfg.searchInspectSeconds/cfg.pollSeconds)+1 do tick(cfg.pollSeconds) end
assert(not guard.script.interface.getAttentionSnapshot().mode and guard.packages[1].type=='Travel'
    and guard.packages[1].destPosition==soundHome,'quiet expiry returns home and clears attention')
guard.position=soundHome;tick(cfg.pollSeconds)
assert(#guard.packages==1 and guard.packages[1]==memoryOriginal,'return restores original routine')
reveal(v(0,0))

reveal=soundInvestigation();tick(cfg.pollSeconds);tick(cfg.pollSeconds)
guard.awareness.heardX=-600;tick(cfg.pollSeconds)
assert(guard.packages[1].destPosition.x==-600,'fresh sound retargets ongoing investigation')
guard.awareness.noiseRate=0;guard.awareness.heardX=nil
guard.awareness.heardY=nil;guard.awareness.heardZ=nil
for i=1,math.ceil(cfg.lostSightSeconds/cfg.pollSeconds)+1 do tick(cfg.pollSeconds) end
assert(not guard.script.interface.getAttentionSnapshot().mode,'unreachable quiet sound approach times out')
reveal(v(0,0))

reveal=soundInvestigation();tick(cfg.pollSeconds);tick(cfg.pollSeconds)
local acquiredSoundLease=global.engineHandlers.onSave().serial
reveal(v(guard.position.x-cfg.desiredDistance,guard.position.y))
guard.awareness.invisibilityActive=false;guard.awareness.awarenessScore=100;sight(guard,true)
tick(cfg.pollSeconds)
assert(global.engineHandlers.onSave().serial==acquiredSoundLease and not guard.script.interface.getAttentionSnapshot().mode,
    'visual reacquisition continues the same sound lease as ordinary watching')
assert(guard.packages[1].type=='Wander','confirmed nearby player switches to normal watch hold')

-- Both coordinator and NPC recheck role, scope, current evidence and interruption.
for _,gate in ipairs({'disabled','civilian','record-fault','quiet','no-coordinates','below-minimum',
    'WARNING','SEARCHING','COMBAT','engine-combat','observer','foreign','permitted','public','nonresident','expired'}) do
    reveal=soundInvestigation()
    local serialBefore=global.engineHandlers.onSave().serial
    if gate=='disabled' then cfg.heardInvestigationEnabled=false
    elseif gate=='civilian' then guard.classId='commoner'
    elseif gate=='record-fault' then guard.recordFault=true
    elseif gate=='quiet' then guard.awareness.noiseRate=0
    elseif gate=='no-coordinates' then guard.awareness.heardX=nil
    elseif gate=='below-minimum' then guard.awareness.noiseRate=.01
    elseif gate=='engine-combat' then guard.awareness.engineCombat=true
    elseif gate=='observer' then guard.observerOwns=true
    elseif gate=='foreign' then guard.packages={{type='Follow'},memoryOriginal}
    elseif gate=='permitted' then cfg.permittedCells[cell.id]=true
    elseif gate=='public' then p.cell={id='ald-ruhn, manor district',isExterior=false};guard.cell=p.cell
    elseif gate=='nonresident' then guard.recordId='caius cosades'
    elseif gate=='expired' then guard.pulsesEnabled=false
    else guard.awareness.state=gate end
    for i=1,2 do tick(cfg.pollSeconds) end
    assert(not guard.script.engineHandlers.onSave().home and global.engineHandlers.onSave().serial==serialBefore,
        gate..' cannot start an auditory investigation')
    reveal(v(0,0));cfg.heardInvestigationEnabled=true;cfg.permittedCells[cell.id]=nil
    p.cell=cell;guard.cell=cell
    guard.recordId='nidryne redas';guard.recordFault=false;guard.observerOwns=false;guard.classId=nil
end
assert(rules.guard({recordId='bolyn elval',classId='archer'},types,cfg),'authored named guard need not use Guard class')
assert(rules.guard({recordId='other',classId='ordinator guard'},types,cfg))
cfg.heardInvestigationNpcIds['bolyn elval']=false
assert(not rules.guard({recordId='bolyn elval',classId='guard'},types,cfg),'explicit false exclusion wins over class')
cfg.heardInvestigationNpcIds['bolyn elval']=true

for _,reset in ipairs({'load','inactive','permitted','foreign','observer','role','chair','bed'}) do
    reveal=soundInvestigation();tick(cfg.pollSeconds);tick(cfg.pollSeconds)
    local saved=guard.script.engineHandlers.onSave();assert(saved.home and saved.ownedDestination)
    guard.pulsesEnabled=false
    if reset=='load' then guard.script.engineHandlers.onLoad(saved)
    elseif reset=='inactive' then guard.script.engineHandlers.onInactive();drain()
    elseif reset=='permitted' then cfg.permittedCells[cell.id]=true
    elseif reset=='foreign' then table.insert(guard.packages,1,{type='Combat'})
    elseif reset=='role' then guard.classId='commoner'
    elseif reset=='chair' then guard.chairUse=true;guard.aiEnabled=false
    elseif reset=='bed' then guard.bedUse=true;guard.aiEnabled=false
    else guard.observerOwns=true end
    tick(cfg.pollSeconds)
    assert(not guard.script.interface.getAttentionSnapshot().mode,reset..' clears auditory investigation')
    for _,pkg in ipairs(guard.packages) do
        assert(not (pkg.type=='Travel' and pkg.destPosition.x==-400),reset..' removes only owned sound route')
    end
    if reset=='chair' or reset=='bed' then
        assert(not guard.aiEnabled,reset..' keeps the furniture owner in control')
    else assert(guard.aiEnabled,reset..' restores native AI') end
    reveal(v(0,0));cfg.permittedCells[cell.id]=nil;guard.observerOwns=false;guard.classId=nil
    guard.chairUse=nil;guard.bedUse=nil;guard.aiEnabled=true
end

-- Competing auditory guards get only one lease, ranked by sampled sound distance.
idleHearingScenario();guard.chairUse=true;guard.aiEnabled=false
local seatedHolds=guard.holds
for i=1,3 do tick(cfg.pollSeconds) end
assert(guard.holds==seatedHolds and not guard.controlWrites.yawChange
    and not guard.aiEnabled and not guard.script.interface.getAttentionSnapshot().mode,
    'heard footsteps cannot rotate or replace a seated actor hold')
guard.chairUse=nil;guard.aiEnabled=true
reveal=soundInvestigation();owner.enabled=true;owner.pulsesEnabled=true;owner.classId='guard'
owner.fatigue=100;owner.dead=false;owner.paralyzed=false;owner.fleeing=false;owner.position=v(-400,60)
owner.awareness={visualContact=false,awarenessVisualContact=false,awarenessScore=0,state='UNAWARE',
    noiseRate=10,heardX=-400,heardY=50,heardZ=0,invisibilityActive=true}
tick(cfg.pollSeconds)
assert(owner.script.engineHandlers.onSave().home and not guard.script.engineHandlers.onSave().home,
    'nearest sampled sound wins a single investigative lease')
tick(cfg.pollSeconds)
assert(not guard.script.engineHandlers.onSave().home,'another guard cannot preempt an active investigator')
reveal(v(0,0));owner.script.engineHandlers.onInactive();drain();owner.classId=nil

-- A lost known visitor takes priority over a competing sound, without introducing combat.
reveal=soundInvestigation();reveal(v(0,0));owner.enabled=true;owner.pulsesEnabled=true
owner.position=v(1200,0)
owner.awareness={visualContact=true,awarenessVisualContact=true,awarenessScore=100,state='UNAWARE'}
bootstrapLegacy=false;guard.awareness.noiseRate=0;tick(cfg.pollSeconds)
sight(owner,false);guard.awareness.noiseRate=10;tick(cfg.pollSeconds)
bootstrapLegacy=true
assert(owner.script.engineHandlers.onSave().home and not guard.script.engineHandlers.onSave().home,
    'lost known visitor takes precedence over an auditory candidate')
owner.script.engineHandlers.onInactive();drain();guard.classId=nil

-- A queued sound offer does not authorize a route once its evidence is quiet.
reveal=soundInvestigation()
relay.eventHandlers.Requiem_ThreatPulse({sourceId=guard.id,ttl=.9,noiseRate=10,
    heardX=-400,heardY=50,heardZ=0,awarenessScore=0,awarenessVisualContact=false,
    invisibilityActive=true,state='UNAWARE'})
drain();guard.script.engineHandlers.onUpdate(cfg.pollSeconds);drain()
relay.eventHandlers.Requiem_ThreatPulse({sourceId=guard.id,ttl=.9,noiseRate=0,
    awarenessScore=0,awarenessVisualContact=false,invisibilityActive=true,state='UNAWARE'})
drain();global.engineHandlers.onUpdate(cfg.pollSeconds);drain()
assert(not guard.script.engineHandlers.onSave().home,'grant rechecks sound instead of trusting a stale offer')
reveal(v(0,0));guard.classId=nil

-- Live Bolyn regression: a short nearby sound refreshed the inspection timer
-- after most of a turn, causing a second blind circle before quiet give-up.
reveal=soundInvestigation();tick(cfg.pollSeconds);tick(cfg.pollSeconds)
guard.position=v(-400,50)
local function quietSound()
    guard.awareness.noiseRate=0;guard.awareness.heardX=nil;guard.awareness.heardY=nil;guard.awareness.heardZ=nil
end
local function sameSound(x)
    guard.awareness.noiseRate=10;guard.awareness.heardX=x or -400
    guard.awareness.heardY=50;guard.awareness.heardZ=0
end
local blindAngle=0
local function quietTurn()
    quietSound();tick(cfg.pollSeconds)
    blindAngle=blindAngle+(guard.controlWrites.yawChange or 0)
end
local sweepEndsBefore=0
for _,line in ipairs(propertyMessages) do if line:find('SEARCH_SWEEP_END',1,true) then sweepEndsBefore=sweepEndsBefore+1 end end
quietTurn();quietTurn()
for i=1,10 do
    sameSound();tick(cfg.pollSeconds) -- same-place cue extends quiet timeout only
    for j=1,3 do quietTurn() end
    assert(guard.script.interface.getAttentionSnapshot().mode=='searching','audible investigation remains active')
    assert(blindAngle<=math.rad(cfg.searchSweepDegrees)+1e-8,'timer refresh cannot cause repeated blind circles')
end
assert(math.abs(blindAngle-math.rad(cfg.searchSweepDegrees))<1e-8,'one inspection sweep spends the configured angular budget')
assert(guard.controlWrites.yawChange==0 and guard.controls.yawChange==0,
    'spent sweep explicitly stops cached yaw on the settled hold')
local sweepEndsAfter=0
for _,line in ipairs(propertyMessages) do if line:find('SEARCH_SWEEP_END',1,true) then sweepEndsAfter=sweepEndsAfter+1 end end
assert(sweepEndsAfter==sweepEndsBefore+1,'log sweep completion once per checked point')

-- A genuinely displaced audible point needs a new approach and inspection.
cfg.runEnabled=false;sameSound(-600);tick(cfg.pollSeconds)
assert(guard.packages[1].type=='Travel' and guard.packages[1].destPosition.x==-600)
guard.position=v(-600,50);quietSound();tick(cfg.pollSeconds);tick(cfg.pollSeconds)
assert((guard.controlWrites.yawChange or 0)>0,'new checked point resets the sweep budget')
for i=1,math.ceil(cfg.searchInspectSeconds/cfg.pollSeconds)+1 do tick(cfg.pollSeconds) end
assert(not guard.script.interface.getAttentionSnapshot().mode,'quiet completion still returns after bounded inspection')
reveal(v(0,0));guard.classId=nil

-- A fresh lease/load recovery must not inherit an already spent sweep budget.
reveal=soundInvestigation();tick(cfg.pollSeconds);tick(cfg.pollSeconds)
guard.position=v(-400,50);quietSound();tick(cfg.pollSeconds);tick(cfg.pollSeconds)
assert((guard.controlWrites.yawChange or 0)>0,'fresh investigation gets its own sweep')
local sweepSaved=guard.script.engineHandlers.onSave();assert(sweepSaved.inspectSweepDegrees==nil)
guard.script.engineHandlers.onLoad(sweepSaved);guard.pulsesEnabled=false;tick(cfg.pollSeconds)
assert(not guard.script.interface.getAttentionSnapshot().mode,'load clears inspection and resumes native recovery only')
reveal(v(0,0));guard.classId=nil

-- Test the actual narrow ownership getter, including manual states that cannot
-- be inferred from the public awareness state or searchPhase alone.
local observerSource=assert(io.open('scripts/Requiem/stealth_observer.lua')):read('*a')
local getterBody=assert(observerSource:match('local function getControlOwnershipSnapshot%(%)(.-)\nend'))
assert(observerSource:find('getControlOwnershipSnapshot = getControlOwnershipSnapshot',1,true))
local flags={'searchManualControlActive','suspiciousManualControlActive','warningManualControlActive',
    'postWarningSheatheControlActive','debugFixtureLockActive'}
local actualGetter=assert(loadstring('return function('..table.concat(flags,',')..')'..getterBody..'\nend'))()
for combination=0,31 do
    local values={}
    for i=1,5 do values[i]=math.floor(combination/2^(i-1))%2==1 end
    local ownership=actualGetter(unpack(values))
    assert(ownership.version==1 and ownership.ownsControls==(combination~=0),
        'actual observer ownership getter must include every manual state')
end
print=stdoutPrint
print('property watch: shared confirmed witnesses suppress checks / release active routes; LoS-only FOV loss cannot trigger movement; distant reacquisition releases before approach; open-view guard sound only turns; Pelagiad shop authored review; visible entry keeps original routine; sustained loss/queued grant revalidation/brief loss reset; sampled hidden-safe checking/settled return/repeat check; public/mixed shops owners and mixed manor witnesses/access unchanged; missing evidence and lifecycle clear; one bounded blind sweep despite same-point sound refresh, cached yaw stop/new-point and lifecycle reset; guard sound-first single lease, sampled-point ranking, walking approach/quiet expiry/retarget/visual handoff, roles/scope/stale grant/lifecycle and HUD attention; walking entry and initial-loss, sustained player retreat/gap growth, slow/approach/tangent/matched motion gates, PRIVATE audible turns, native AvoidDoor lease/preservation/timeout, separate bounded safe inspection, hidden getter traps, distance-run hysteresis, memory run/expiry, complete controls/native AI restoration, path/ray fallback/retry, observer handoff, actual32 ownership combinations and original AI preservation pass')
