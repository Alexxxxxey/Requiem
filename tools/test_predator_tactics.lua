-- Actual tactic, shared locomotion, pack relay and observer warning closures.
local report=print
local balance=require('scripts.Requiem.balance_config')
local function copy(t)
    if type(t)~='table' then return t end
    local result={};for k,v in pairs(t) do result[k]=copy(v) end;return result
end
local vector={};vector.__index=vector
local function v(x,y,z) return setmetatable({x=x,y=y,z=z or 0},vector) end
function vector.__add(a,b) return v(a.x+b.x,a.y+b.y,a.z+b.z) end
function vector.__sub(a,b) return v(a.x-b.x,a.y-b.y,a.z-b.z) end
function vector.__mul(a,b) if type(a)=='number' then return b*a end;return v(a.x*b,a.y*b,a.z*b) end
function vector:length() return math.sqrt(self.x*self.x+self.y*self.y+self.z*self.z) end
local rotation={};rotation.__index=rotation
local function rot(yaw) return setmetatable({yaw=yaw},rotation) end
function rotation:inverse() return rot(-self.yaw) end
function rotation.__mul(a,b)
    return v(math.cos(a.yaw)*b.x-math.sin(a.yaw)*b.y,
        math.sin(a.yaw)*b.x+math.cos(a.yaw)*b.y,b.z)
end
local function near(a,b) assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b)) end
local now=0
local events,paths={},{}
local world={players={}}
local core={getSimulationTime=function() return now end,
    sendGlobalEvent=function(event,data) events[#events+1]={event,data} end}
local cell={id='outside',isExterior=true}
cell.isInSameSpace=function(_,a) return a.cell==cell end
local function actor(id,rid,position)
    local a={id=id,recordId=rid,type='Creature',enabled=true,cell=cell,position=position or v(0,700),
        rotation=rot(math.pi),controls={},aiEnabled=true}
    a.object=a
    function a:isValid() return not self.invalid end
    function a:enableAI(value) self.aiEnabled=value end
    function a:sendEvent(event,data) self.lastEvent=event;self.lastSlot=data end
    a.ATTACK_TYPE={NoAttack=0}
    return a
end
local target=actor('player','player',v(0,0));target.type='Player';target.rotation=rot(0)
world.players[1]=target
local types={Actor={
    isDead=function(a) return a.dead==true end,
    canMove=function(a) return not a.immobile and not a.dead end,
    isSwimming=function(a) return a.swimming==true end,
    getPathfindingAgentBounds=function() return {halfExtents=v(15,15,20)} end},
    Creature={objectIsInstance=function(a) return a.type=='Creature' end},
    NPC={objectIsInstance=function(a) return a.type=='NPC' end},
    Player={objectIsInstance=function(a) return a.type=='Player' end}}
local blocked,pathFailure,attacking,otherOwner=false,false,false,false
local projectedStart,laterVertical=false,false
local nearby={NAVIGATOR_FLAGS={Walk=1,Swim=2,OpenDoor=4,UsePathgrid=8},FIND_PATH_STATUS={Success=1},
    COLLISION_TYPE={World=1,HeightMap=2,Door=4},
    findPath=function(from,to,options)
        assert(options.includeFlags==9,'creatures cannot open doors or swim during a flank')
        paths[#paths+1]={from=from,destination=to}
        if pathFailure then return 2,{} end
        local start=projectedStart and v(from.x,from.y,from.z-100) or from
        if laterVertical then return 1,{start,v(from.x,from.y,from.z+500),to} end
        return 1,{start,projectedStart and v(to.x,to.y,to.z-200) or to}
    end,
    castRay=function(from,_,options)
        assert(options.ignore and not options.radius)
        if options.collisionType then
            assert(options.collisionType==7)
            return {hit=true,hitPos=v(from.x,from.y,from.z-20-(projectedStart and 100 or 0))}
        end
        return {hit=blocked}
    end}
local animation={isPlaying=function(_,group) return attacking and group=='attack1' end}
package.loaded['openmw.animation']=animation
local tactics=require('scripts.Requiem.predator_tactics')
local function scenario()
    now=0;events={};paths={};blocked=false;pathFailure=false;attacking=false;otherOwner=false
    projectedStart=false;laterVertical=false
    local a=actor('hound-a','nix-hound')
    local active={type='Combat',target=target}
    local fleeing=false
    local I={AI={getActivePackage=function() return active end,isFleeing=function() return fleeing end}}
    local cfg=copy(balance.creatures.predatorTactics)
    local t=tactics.new(a,nearby,types,{vector3=v},I,core,cfg,function() return otherOwner end)
    -- Any accidental hidden-target lookup fails rather than silently succeeding.
    local guarded=setmetatable({id=target.id,isValid=function() return true end},
        {__index=function(_,key)
            if key=='position' or key=='rotation' then error('hidden target getter: '..key) end
        end})
    active.target=guarded
    local function tick(dt,visible,point,facing)
        now=now+dt
        if visible==false then t.observe(nil)
        else t.observe({target=guarded,point=point or v(0,0),facing=facing or 0}) end
        t.update(dt)
    end
    local function flank()
        for _=1,8 do tick(.1);if t.isOwned() then break end end
        assert(t.isOwned() and not a.aiEnabled,'visible engaged hound must enter a short flank')
    end
    return a,t,tick,flank,cfg,I,active,guarded,function(value) fleeing=value end
end

local a,t,tick,flank,cfg,I,active,guarded,setFlee=scenario()
tick(.1);assert(a.aiEnabled and #paths==0,'native initial approach is preserved')
flank()
assert(math.abs(paths[1].destination.x)>1,'first leg is lateral, not a straight rush')
near(paths[1].destination:length(),math.max(cfg.circleRadius,a.position:length()-cfg.approachClosingDistance))
assert(a.controls.sideMovement==0 and a.controls.yawChange~=0
    and a.controls.movement>=0 and a.controls.movement<=1,
    'hound turns toward its route and uses only forward movement')
assert(a.controls.movement==0,'a sharp route turn finishes before forward movement begins')
local routeDirection=paths[1].destination-a.position
a.rotation=rot(math.atan2(-routeDirection.x,routeDirection.y))
tick(.02)
near(a.controls.movement,1);near(a.controls.sideMovement,0);near(a.controls.yawChange,0)
assert(a.controls.use==0 and a.controls.run and a.controls.jump==false
    and a.controls.sneak==false and a.controls.pitchChange==0,'complete exclusive controls')
local priorAngle=0
for _=1,4 do
    local point=paths[#paths].destination
    local angle=math.atan2(-point.x,point.y)
    assert(math.abs(angle-priorAngle)<=math.rad(cfg.circleStepDegrees)+1e-6,'bounded arc steps')
    priorAngle=angle
    a.position=v(point.x,point.y,point.z)
    local direction=v(0,0)-a.position
    a.rotation=rot(math.atan2(-direction.x,direction.y))
    tick(.2)
    if not t.isOwned() then break end
end
assert(a.aiEnabled and not t.isOwned(),'arrival hands back to native bites')
assert(math.abs(priorAngle)>=math.rad(cfg.soloFlankDegrees)-1e-6,'solo flank reaches the rear-side sector')
tick(.1);assert(a.aiEnabled,'native attack window prevents continuous circling')

a,t,tick,flank,cfg,I,active,guarded,setFlee=scenario()
attacking=true;for _=1,10 do tick(.1) end
assert(a.aiEnabled and #paths==0,'do not interrupt an ongoing bite')
attacking=false;flank()
local saved=t.save();assert(saved.owned)
tick(0);assert(t.isOwned(),'paused frames do not advance or release the tactic')
tick(.1,false);assert(a.aiEnabled and not t.isOwned(),'lost vision restores native AI')
assert(events[#events][2].active==false,'lost evidence withdraws the tactical intent')
t.recover(saved);assert(a.aiEnabled and not t.isOwned(),'current save restores disabled AI without a stale route')
assert(active.type=='Combat' and active.target==guarded,'native packages survive current-load recovery')

a,t,tick,flank,cfg=scenario();flank()
attacking=true;tick(.02)
assert(t.isOwned() and not a.aiEnabled,'a queued native bite cannot cancel a flank one frame after acquisition')
assert(a.controls.movement==0 and a.controls.sideMovement==0,'queued full-body bite cannot slide along the flank route')
attacking=false
a,t,tick,flank,cfg=scenario();projectedStart=true;flank()
assert(t.isOwned(),'ground-projected source with matching XY must not cause zero-horizontal fallback')
for _=1,5 do
    local goal=paths[#paths].destination
    a.position=v(goal.x,goal.y,goal.z-100)
    local direction=v(0,0)-a.position
    a.rotation=rot(math.atan2(-direction.x,direction.y))
    tick(.1)
    if t.isOwned() then tick(.1) end
    if not t.isOwned() then break end
end
assert(a.aiEnabled and not t.isOwned() and #paths>=3,
    'ground-projected arrival advances several arc legs and restores bites')
a,t,tick,flank,cfg=scenario();projectedStart=true;laterVertical=true
for _=1,4 do tick(.1) end
assert(a.aiEnabled and not t.isOwned(),'later vertically overlapping floor/stair nodes are never discarded')

-- Retreating target: conspicuous lateral approach at chase distance, short
-- bounded prediction from observed positions, and no live target getters.
a,t,tick,flank,cfg=scenario();a.position=v(0,1400)
tick(.1,true,v(0,0));tick(.1,true,v(0,-30))
assert(t.isOwned() and math.abs(paths[1].destination.x)>400,
    'pursuit must not collapse to a shallow straight rush toward a tiny melee circle')
local before=paths[#paths].destination
tick(.1,true,v(0,-60),math.pi)
assert(paths[#paths].destination.x*before.x>0,'turning the player does not instantly flip an established flank')
assert(a.controls.sideMovement==0 and a.controls.yawChange~=0
    and a.controls.movement>=0 and a.controls.movement<=1,
    'retreating target preserves the side route while the hound turns and runs forward')
tick(.1,false)
assert(a.aiEnabled and not t.isOwned(),'prediction ends immediately with lost visual evidence')

-- Only an already owned leg survives FOV-only loss. Its goal is frozen and
-- repeated requests cannot refresh the time budget or announce visual intent.
a,t,tick,flank,cfg=scenario()
assert(not t.keepTurnLeg(),'no perception bypass or memory before an owned flank')
flank();local frozen=paths[#paths].destination
assert(t.keepTurnLeg())
for _=1,4 do
    now=now+.1;a.position=a.position+v(10,-10)
    t.update(.1)
    assert(t.isOwned() and a.controls.sideMovement==0,'own turn may finish the frozen leg without strafing')
    near(paths[#paths].destination.x,frozen.x);near(paths[#paths].destination.y,frozen.y)
    assert(t.keepTurnLeg())
end
assert(events[#events][2].active==false,'FOV memory withdraws visible pack intent')
for _=1,math.floor((cfg.turnMemorySeconds-.4-.2)/.1) do
    now=now+.1;a.position=a.position+v(10,-10);t.keepTurnLeg();t.update(.1)
    assert(t.isOwned(),'frozen-leg permission lasts its own budget, including beyond visible-intent TTL')
end
now=now+.3;t.keepTurnLeg();t.update(.3)
assert(not t.isOwned() and a.aiEnabled and not t.keepTurnLeg(),'turn memory expires without repeated renewal')

-- Close circling must not expand back out to the distant approach radius.
a,t,tick,flank,cfg=scenario();a.position=v(0,180);flank()
assert(paths[1].destination:length()<=180+1e-6,'close flank stays at its current radius')

-- An arrived frozen leg faces the last seen point under the same lease. Fresh
-- sight can continue the arc without an AI toggle or hidden target lookup.
a,t,tick,flank,cfg=scenario();flank()
frozen=paths[#paths].destination
assert(t.keepTurnLeg());a.position=v(frozen.x,frozen.y,frozen.z)
now=now+.1;t.update(.1)
assert(t.isOwned() and not a.aiEnabled and a.controls.movement==0 and a.controls.yawChange~=0,
    'arrived frozen leg turns back toward last sight without handing AI back')
local routeCount=#paths
for _=1,3 do
    now=now+.1;assert(t.keepTurnLeg());t.update(.1)
    assert(t.isOwned() and #paths==routeCount,'no new route or pursuit while the opponent is outside FOV')
end
tick(.1);assert(t.isOwned() and #paths>routeCount,'confirmed vision resumes the latched arc with the same lease')

-- Losing real sight must not restart a flank every initial 0.2s window. The
-- cooldown elapses even with no evidence and survives current-version loading.
tick(.1,false);local cooldown=t.save()
assert(cooldown.flankRemaining>0)
t.recover(cooldown)
for _=1,math.floor(cfg.flankCooldownSeconds/.1)-1 do tick(.1);assert(not t.isOwned())end
tick(.2);assert(t.isOwned(),'a new flank is eligible after the saved cooldown')

-- Invalid motion samples cannot create unbounded teleport prediction.
a,t,tick,flank,cfg=scenario()
tick(.1,true,v(0,0));tick(.1,true,v(0,-2000))
assert(a.aiEnabled,'distant teleport sample falls outside the tactical range')

for _,gate in ipairs({'immobile','swimming','flee','foreign','target-dead'}) do
    a,t,tick,flank,cfg,I,active,guarded,setFlee=scenario();flank()
    if gate=='flee' then setFlee(true)
    elseif gate=='foreign' then active.type='Follow'
    elseif gate=='target-dead' then guarded.dead=true
    else a[gate]=true end
    tick(.1);assert(a.aiEnabled and not t.isOwned(),gate..' must release')
end
a,t,tick,flank=scenario();flank()
otherOwner=true;a.controls={movement=.4,use=17};a.aiEnabled=false
tick(.1);assert(not t.isOwned() and not a.aiEnabled and a.controls.use==17 and a.controls.movement==.4,
    'handoff cannot erase another observer control transaction or enable its AI')
a,t,tick,flank,cfg=scenario();flank();blocked=true;tick(.1)
assert(a.aiEnabled and not t.isOwned(),'blocked footprint yields to native routing')
blocked=false
for _=1,35 do tick(.1);if t.isOwned() then break end end
assert(t.isOwned(),'failed-route retry elapses during the native attack window')
a,t,tick,flank,cfg=scenario();pathFailure=true
for _=1,12 do tick(.1) end
assert(a.aiEnabled and not t.isOwned(),'missing navigation mesh uses native combat')

-- The existing global relay hosts the pack coordinator; only active intents
-- create slots. Neither a slot nor a peer starts Combat on an unaware hound.
local pack=require('scripts.Requiem.predator_pack').new(core,world,types,balance,
    function(obj) return obj and obj:isValid() end,function(x,y) return x.cell==y.cell end)
now=0
local h1,h2,h3=actor('a','nix-hound',v(0,100)),actor('b','nix-hound blighted',v(80,150)),actor('c','nix-hound',v(-80,150))
for _,h in ipairs({h3,h1,h2}) do pack.intent({source=h,target=target,active=true}) end
for i,h in ipairs({h1,h2,h3}) do
    assert(h.lastEvent=='Requiem_PredatorSlot' and h.lastSlot.count==3 and h.lastSlot.slot==i)
    near(h.lastSlot.angleDegrees,(i-1)*120)
end
local unrelated=actor('0','mudcrab');pack.intent({source=unrelated,target=target,active=true})
assert(unrelated.lastSlot==nil and h1.lastSlot.count==3,'exact authored predator scope')
pack.intent({source=h1,active=false});assert(h2.lastSlot.count==2 and h2.lastSlot.slot==1)
h2.dead=true;pack.intent({source=h3,target=target,active=true});assert(h3.lastSlot.count==1)
now=now+balance.creatures.predatorTactics.intentTtl+1
pack.intent({source=h1,active=false})
h2.dead=false;pack.intent({source=h2,target=target,active=true});assert(h2.lastSlot.count==1,'expired slots are removed')
pack.clear();pack.intent({source=h1,target=target,active=true});assert(h1.lastSlot.count==1,'new-game/load clears pack memory')
local distant=actor('d','nix-hound',v(6000,0));pack.intent({source=distant,target=target,active=true})
assert(distant.lastSlot.count==1 and h1.lastSlot.count==1,'no long relay chain across distant packs')

a,t,tick,flank,cfg,I,active,guarded=scenario()
tick(.1);t.slot({target=guarded,slot=1,count=3,angleDegrees=0,expiresAt=10})
for _=1,10 do tick(.1) end
assert(a.aiEnabled and #paths==0,'one pack member maintains frontal pressure')
t.slot({target=guarded,slot=2,count=3,angleDegrees=120,expiresAt=10})
tick(.1);assert(t.isOwned(),'a flanking pack member takes its side/rear route')
t.release()

-- Actual observer: native Fight0 must still recognize a territorial hound,
-- hold/facing replaces immediate Combat, proximity/provocation still attack.
local observerActor=actor('observer','nix-hound',v(0,1000))
target.type=types.Player
types.Player.objectIsInstance=function(obj) return obj==target end
nearby.players={target}
nearby.actors={observerActor,target}
local fight={base=0,modified=0}
types.Actor.stats={ai={fight=function() return fight end}}
types.Actor.isInActorsProcessingRange=function() return true end
types.Actor.STANCE={Nothing=0,Weapon=1}
types.Actor.setStance=function() end
types.Actor.getStance=function() return 0 end
types.Creature.record=function() return {name='Nix-Hound'} end
target.sendEvent=function() end
local observerI={AI={getTargets=function() return active and {active.target} or {} end,
    getActivePackage=function() return active end,
    isFleeing=function() return false end,startPackage=function(package) active=package end}}
local hit
observerI.Combat={addOnHitHandler=function(fn) hit=fn end}
package.loaded['openmw.core']=core;package.loaded['openmw.self']=observerActor
package.loaded['openmw.nearby']=nearby;package.loaded['openmw.types']=types
package.loaded['openmw.util']={vector3=v};package.loaded['openmw.interfaces']=observerI
package.loaded['scripts.Requiem.stealth_noise']={}
package.loaded['scripts.Requiem.debug_log']={enabled=function() return false end,print=function() end}
local observer=dofile('scripts/Requiem/stealth_observer.lua')
local function upvalue(fn,key)
    for i=1,100 do local name,value=debug.getupvalue(fn,i)
        if not name then break end;if name==key then return value end
    end
    error('missing upvalue '..key)
end
local update=upvalue(observer.engineHandlers.onUpdate,'updateObserver')
local deps=upvalue(update,'UPDATE')
deps.findPlayer=function() return target end
deps.playerFovFactor=function() return true,1.7 end
deps.hasLineOfSight=function() return true end
deps.playerLightingVisibilityFactor=function() return .3 end
deps.movementNoiseProfile=function() return {visualMove=0,mode='still',modeMultiplier=0,speed=0} end
deps.playerNoiseProfile=function() return {baseMultiplier=1} end
deps.combatTargetsPlayer=function() return active and active.type=='Combat' and active.target==target end
local function resetObserver(distance)
    active=nil;observerActor.position=v(0,distance);observerActor.rotation=rot(math.pi)
    observer.engineHandlers.onLoad()
    observer.eventHandlers.RequiemPlayerStealthProfileSnapshot({version=1,sneaking=false,
        invisibilityActive=false,visualDetectionMultiplier=1})
end
resetObserver(1800)
for _=1,50 do observer.engineHandlers.onUpdate(.2) end
local snapshot=observer.interface.getAwarenessSnapshot()
assert(snapshot.state=='WARNING' and not active and not observerActor.aiEnabled,
    'territorial Fight0 hound observes indefinitely without an attack timeout')
assert(observerActor.controls.movement==0 and observerActor.controls.sideMovement==0)
target.position=v(100,0)
observer.engineHandlers.onUpdate(.2);observer.engineHandlers.onUpdate(.1)
assert(observerActor.controls.yawChange~=0,'stand-off visibly tracks copied confirmed sight')
target.position=v(0,0)
observer.interface.setControlSuppressed(true);observer.engineHandlers.onUpdate(.2)
assert(observerActor.aiEnabled and not active,'Calm/control releases the territorial hold without starting Combat')
observer.interface.setControlSuppressed(false);observer.engineHandlers.onUpdate(.2)
target.cell={id='other'};observer.engineHandlers.onUpdate(.2)
assert(observerActor.aiEnabled,'leaving the same space releases the warning hold')
target.cell=cell
resetObserver(1800);observer.engineHandlers.onUpdate(.2)
observerActor.position=v(0,2200);observer.engineHandlers.onUpdate(.2)
assert(observerActor.aiEnabled and not active,'retreat accepted without a chase')
observerActor.position=v(0,2100);observer.engineHandlers.onUpdate(.2)
assert(observer.interface.getAwarenessSnapshot().state=='WARNING' and not active,
    'reapproach re-arms watching at a distance, not only next to the attack threshold')
resetObserver(2600);observer.engineHandlers.onUpdate(.2)
assert(observer.interface.getAwarenessSnapshot().state=='WARNING' and not active,'inclusive predator exposed sight range2600')
resetObserver(2601);observer.engineHandlers.onUpdate(.2)
assert(observer.interface.getAwarenessSnapshot().state~='WARNING','outside exposed range keeps ordinary accumulation')
observerActor.recordId='mudcrab'
assert(deps.visualAutoConfirmReason(2600,true,false)==nil,'other creatures retain the shared sight distance')
observerActor.recordId='nix-hound'
for _,gate in ipairs({'darkness','Sneak','Invisibility','FOV','LoS'}) do
    resetObserver(2400)
    if gate=='darkness' then deps.playerLightingVisibilityFactor=function() return 0 end
    elseif gate=='FOV' then deps.playerFovFactor=function() return false,0 end
    elseif gate=='LoS' then deps.hasLineOfSight=function() return false end
    else observer.eventHandlers.RequiemPlayerStealthProfileSnapshot({version=1,sneaking=gate=='Sneak',
        sneakMastery=true,invisibilityActive=gate=='Invisibility',visualDetectionMultiplier=.1}) end
    observer.engineHandlers.onUpdate(.2)
    assert(observer.interface.getAwarenessSnapshot().state~='WARNING' and not active,gate..' retains the perception gates')
    deps.playerLightingVisibilityFactor=function() return .3 end
    deps.playerFovFactor=function() return true,1.7 end
    deps.hasLineOfSight=function() return true end
end
resetObserver(1800);observer.engineHandlers.onUpdate(.2)
observerActor.position=v(0,balance.creatures.predatorTactics.warningAttackDistance)
observer.engineHandlers.onUpdate(.2)
assert(active and active.type=='Combat' and active.target==target,
    'inclusive proximity threshold releases the stand-off into native Combat')
for _=1,4 do
    if observer.interface.getControlOwnershipSnapshot().ownsControls then break end
    observer.engineHandlers.onUpdate(.1)
end
assert(observer.interface.getControlOwnershipSnapshot().ownsControls and not observerActor.aiEnabled,
    'observer ownership includes its active flank')
local currentSave=observer.engineHandlers.onSave()
assert(currentSave.predator.owned)
deps.playerFovFactor=function() return false,0 end
observer.engineHandlers.onUpdate(.2)
assert(not observerActor.aiEnabled and observer.interface.getControlOwnershipSnapshot().ownsControls,
    'observer keeps its selected leg when its own forward turn loses FOV only')
assert(not observer.interface.getAwarenessSnapshot().visualContact,'frozen-leg permission cannot forge visual evidence')
deps.hasLineOfSight=function() return false end
observer.engineHandlers.onUpdate(.2)
assert(observerActor.aiEnabled,'actual occlusion ends the frozen turn leg immediately')
deps.playerFovFactor=function() return true,1.7 end
deps.hasLineOfSight=function() return true end
observer.engineHandlers.onLoad(currentSave)
assert(observerActor.aiEnabled and active.type=='Combat','current observer load restores native Combat without stale steering')
resetObserver(1800);observer.engineHandlers.onUpdate(.2)
hit({attacker=target});observer.engineHandlers.onUpdate(.2)
assert(active and active.type=='Combat','player attack provokes a hound outside the distance threshold')
observer.engineHandlers.onInactive();assert(observerActor.aiEnabled,'inactive warning/tactic cannot strand disabled AI')
report('PASS: observed territorial stand-off/provocation, bounded flanks and native bite windows, pack slots, hidden-target isolation, navmesh fallback, ownership and current-save recovery')
