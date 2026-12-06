-- Actual observer -> finite animal response -> flying tactic -> shared runner
-- and attack executor. Public perception/physics/animation APIs are modeled;
-- these checks do not replace native flight/animation acceptance.
local report=print
local shipped=require('scripts.Requiem.balance_config')
local function clone(value)
    if type(value)~='table'then return value end
    local result={};for key,item in pairs(value)do result[key]=clone(item)end;return result
end
local vector={};vector.__index=vector
local function v(x,y,z)return setmetatable({x=x,y=y,z=z or 0},vector)end
function vector.__add(a,b)return v(a.x+b.x,a.y+b.y,a.z+b.z)end
function vector.__sub(a,b)return v(a.x-b.x,a.y-b.y,a.z-b.z)end
function vector.__mul(a,b)if type(a)=='number'then return b*a end;return v(a.x*b,a.y*b,a.z*b)end
function vector.__div(a,b)return v(a.x/b,a.y/b,a.z/b)end
function vector:length()return math.sqrt(self.x*self.x+self.y*self.y+self.z*self.z)end
function vector:normalize()return self/self:length()end
local rotation={};rotation.__index=rotation
local function rot(yaw,pitch)return setmetatable({yaw=yaw or 0,pitch=pitch or 0},rotation)end
function rotation:getYaw()return self.yaw end
function rotation:getPitch()return self.pitch end
function rotation:inverse()return rot(-self.yaw,-self.pitch)end
function rotation.__mul(a,b)
    local sy,cy,sp,cp=math.sin(a.yaw),math.cos(a.yaw),math.sin(a.pitch),math.cos(a.pitch)
    return v(cy*b.x+sy*cp*b.y+sy*sp*b.z,-sy*b.x+cy*cp*b.y+cy*sp*b.z,-sp*b.y+cp*b.z)
end
local function upvalue(fn,wanted)
    for index=1,100 do
        local name,value=debug.getupvalue(fn,index)
        if not name then break end
        if name==wanted then return value end
    end
    error('missing actual implementation upvalue '..wanted)
end
local function same(a,b)return a and b and (a-b):length()<1e-6 end
local fixtureId=0
local function fixture(distance,recordId)
    fixtureId=fixtureId+1
    local f={now=0,paused=false,inRange=true,sameSpace=true,front=true,los=true,light=1,
        controlled=false,noisy=false,pulses={},events={},paths={},logs={},packages={},starts={},
        plays={},playing={},packets={},phases={},hitGeometry={},autoKeys=true,observerCombatCalls=0,groundQueries=0,
        playerPose=.7,playerWeaponType=1,playerStance=1}
    f.balance=clone(shipped)
    local cell={id='flying-observer-test',isExterior=true,worldspace='Vvardenfell'}
    function cell:isInSameSpace(actor)
        return f.sameSpace and (actor.cell==self or (f.adjacentExterior==true and self.isExterior
            and actor.cell and actor.cell.isExterior and self.worldspace==actor.cell.worldspace))
    end
    function f.neighborCell(id,isExterior,worldspace)
        return{id=id,isExterior=isExterior==true,worldspace=worldspace or cell.worldspace,
            isInSameSpace=cell.isInSameSpace}
    end
    local types={Actor={},Creature={},NPC={},Player={},Weapon={}}
    local function actor(id,rid,kind,position)
        local a={id=id,recordId=rid,kind=kind,type=types[kind],cell=cell,position=position,
            enabled=true,rotation=rot(),controls={},aiEnabled=true,ATTACK_TYPE={NoAttack=0}}
        a.object=a
        function a:isValid()return not self.invalid end
        function a:enableAI(value)self.aiEnabled=value end
        function a:sendEvent(event,data)
            f.events[#f.events+1]={event=event,data=data,actor=self}
            if event=='Requiem_PredatorAttackContact'then f.packets[#f.packets+1]=data end
        end
        return a
    end
    f.actor=actor('flying-observer-'..fixtureId,recordId or 'cliff racer','Creature',v(0,0,300))
    f.player=actor('player','player','Player',v(0,distance or 650,0))
    f.npc=actor('npc-attacker','test_npc','NPC',v(0,100,0))
    function f.player:sendEvent(event,data)
        if event=='Requiem_ThreatPulse'then f.pulses[#f.pulses+1]=data
        else f.events[#f.events+1]={event=event,data=data,actor=self}
            if event=='Requiem_PredatorAttackContact'then f.packets[#f.packets+1]=data end end
    end
    for _,kind in ipairs({'Creature','NPC','Player'})do
        types[kind].objectIsInstance=function(a)return a and a.kind==kind end
        types[kind].record=function(a)return{name=a.recordId}end
    end
    local fatigue={base=150,current=150,modified=150}
    f.fatigue=fatigue
    types.Actor.isDead=function(a)return a.dead==true end
    types.Actor.canMove=function(a)return not a.dead and not a.immobile end
    types.Actor.isSwimming=function(a)return a.swimming==true end
    types.Actor.isInActorsProcessingRange=function()return f.inRange end
    types.Actor.getPathfindingAgentBounds=function()return{halfExtents=v(20,20,30)}end
    types.Actor.getCapacity=function()return 100 end
    types.Actor.getEncumbrance=function()return 0 end
    types.Actor.EQUIPMENT_SLOT={CarriedRight=1};types.Actor.STANCE={Weapon=1,Spell=2}
    types.Actor.getStance=function(a)return a==f.player and f.playerStance or 0 end
    types.Actor.getEquipment=function(a)
        if a==f.player and f.playerWeaponType then return{record={type=f.playerWeaponType,reach=1}}end
    end
    types.Weapon.TYPE={LongBladeOneHand=1,MarksmanBow=2,MarksmanCrossbow=3,MarksmanThrown=4,Arrow=5,Bolt=6}
    types.Weapon.objectIsInstance=function(item)return item and item.record~=nil end
    types.Weapon.record=function(item)return item.record end
    types.Actor.activeEffects=function()return{getEffect=function()return nil end}end
    types.Actor.stats={ai={fight=function()return{base=0,modified=0}end},
        dynamic={health=function()return{base=100,current=100,modified=100}end,
            fatigue=function()return fatigue end}}
    local function targets(kind)
        local out={};for _,p in ipairs(f.packages)do if p.type==kind then out[#out+1]=p.target end end;return out
    end
    local AI={getActivePackage=function()return f.packages[1]end,
        forEachPackage=function(callback)for _,p in ipairs(f.packages)do callback(p)end end,
        getTargets=targets,isFleeing=function()return false end,
        startPackage=function(p)f.starts[#f.starts+1]=p;table.insert(f.packages,1,p)end,
        filterPackages=function(keep)
            local out={};for _,p in ipairs(f.packages)do if keep(p)then out[#out+1]=p end end;f.packages=out
        end}
    AI.removePackages=function(kind)AI.filterPackages(function(p)return p.type~=kind end)end
    local hit,keys,ends,plays=nil,{},{},{}
    local I={AI=AI,Combat={addOnHitHandler=function(fn)hit=fn end},
        RequiemIllusionControl={isControlled=function()return f.controlled end,
            isCalmed=function()return f.controlled end},
        AnimationController={addTextKeyHandler=function(_,fn)keys[#keys+1]=fn end,
            addAnimationEndedHandler=function(fn)ends[#ends+1]=fn end,
            addPlayBlendedAnimationHandler=function(fn)plays[#plays+1]=fn end,
            playBlendedAnimation=function(group,options)
                for _,fn in ipairs(plays)do fn(group,options)end
                f.plays[#f.plays+1]={group=group,options=options}
                f.playing[group]={start=f.now,speed=options.speed or 1,
                    offset=(options.startPoint or 0)*((f.animationStopKey or 3)-(f.animationStartKey or 0))}
            end}}
    local function sphere(from,to,centre,radius)
        local d=to-from;local relative=from-centre
        local length=d:length()^2
        if length<1e-9 then return end
        local dot=relative.x*d.x+relative.y*d.y+relative.z*d.z
        local discriminant=dot*dot-length*(relative:length()^2-radius*radius)
        if discriminant<0 then return end
        local time=(-dot-math.sqrt(discriminant))/length
        if time>=0 and time<=1 then return time,from+d*time end
    end
    local nearby={players={f.player},actors={f.actor,f.player,f.npc},
        NAVIGATOR_FLAGS={Walk=1,Swim=2,OpenDoor=4,UsePathgrid=8},FIND_PATH_STATUS={Success=1},
        COLLISION_TYPE={World=1,HeightMap=2,Door=4},
        findPath=function(from,to)f.paths[#f.paths+1]={from=from,to=to};return 1,{from,to}end,
        castRay=function(from,to,options)
            if options and options.collisionType then
                f.groundQueries=f.groundQueries+1;return{hit=true,hitPos=v(from.x,from.y,0)}
            end
            if f.wall then return{hit=true,hitObject={},hitPos=(from+to)*.5}end
            local best,point,object
            for _,body in ipairs({f.player,f.npc})do
                if body~=options.ignore then
                    local radius=body==f.player and (f.playerCollisionRadius or 35) or 35
                    local fraction,at=sphere(from,to,body.position+v(0,0,65),radius)
                    if fraction and (not best or fraction<best)then best,point,object=fraction,at,body end
                end
            end
            return{hit=object~=nil,hitObject=object,hitPos=point}
        end}
    package.loaded['openmw.core']={getSimulationTime=function()return f.now end,
        isWorldPaused=function()return f.paused end,
        getGMST=function(name)return name=='fFatigueAttackBase'and 5 or name=='fCombatDistance'and 128 or 0 end,
        sendGlobalEvent=function(event,data)f.events[#f.events+1]={event=event,data=data}end}
    package.loaded['openmw.self']=f.actor;package.loaded['openmw.types']=types
    package.loaded['openmw.nearby']=nearby;package.loaded['openmw.util']={vector3=v}
    package.loaded['openmw.interfaces']=I
    package.loaded['openmw.animation']={PRIORITY={Weapon=7},BLEND_MASK={All=15},BONE_GROUP={RightArm=4},
        isPlaying=function(_,group)return f.playing[group]~=nil end,
        getActiveGroup=function(a)
            assert(a==f.player);f.playerPoseReads=(f.playerPoseReads or 0)+1;return'weapononehand'
        end,
        getCurrentTime=function(a,group)
            if a==f.player then return f.playerPose end
            assert(a==f.actor)
            local playing=f.playing[group]
            return playing and (f.animationStartKey or 0)+(f.now-playing.start)*playing.speed+(playing.offset or 0) or nil
        end,
        getSpeed=function(a,group)
            assert(a==f.actor)
            local playing=f.playing[group]
            return playing and playing.speed or nil
        end,
        hasGroup=function()return true end,getTextKeyTime=function(a,key)
            if a==f.player then
                if key=='weapononehand: chop start'then return .1 end
                if key=='weapononehand: chop max attack'then return .6 end
                return -1
            end
            if key:find('hit') then return f.animationHitKey or 1.1 end
            if key:find('stop') then return f.animationStopKey or 3 end
            return f.animationStartKey or 0
        end,
        cancel=function(_,group)f.playing[group]=nil end}
    package.loaded['scripts.Requiem.balance_config']=f.balance
    package.loaded['scripts.Requiem.creature_attack_profiles']=nil
    package.loaded['scripts.Requiem.creature_balance_rules']=nil
    package.loaded['scripts.Requiem.debug_log']={enabled=function()return true end,
        print=function(message)
            f.logs[#f.logs+1]=message
            local phase=type(message)=='string' and message:match('FLIGHT_PHASE | (%w+)')
            if phase then f.phases[phase]=true end
        end}
    package.loaded['scripts.Requiem.stealth_noise']={movementRate=function(hearing,proximity,mode,emission,occlusion)
        return hearing*proximity*mode*emission*occlusion
    end}
    local helper=dofile('scripts/Requiem/small_animal_behavior.lua')
    package.loaded['scripts.Requiem.small_animal_behavior']={new=function(...)
        f.constructed=(f.constructed or 0)+1
        local controller=assert(helper.new(...));f.helper=controller
        f.flight=assert(upvalue(controller.update,'flight'),'real flying tactic required')
        f.attacks=assert(upvalue(controller.update,'attacks'),'real shared attack executor required')
        return controller
    end}
    local observer=dofile('scripts/Requiem/stealth_observer.lua');f.observer=observer
    local deps=upvalue(upvalue(observer.engineHandlers.onUpdate,'updateObserver'),'UPDATE')
    deps.findPlayer=function()return f.player end;deps.sameSpace=function()return f.sameSpace end
    deps.distanceTo=function()return(f.player.position-f.actor.position):length()end
    local actualFovFactor=deps.playerFovFactor
    deps.playerFovFactor=function(player)
        if f.realFov then
            local front,factor=actualFovFactor(player)
            if not front then f.rearSightRejects=(f.rearSightRejects or 0)+1 end
            return front,factor
        end
        return f.front,f.front and 1.7 or 0
    end
    deps.hasLineOfSight=function()return f.los end
    deps.playerLightingVisibilityFactor=function()return f.light end
    deps.movementNoiseProfile=function()return{visualMove=0,mode=f.noisy and 'walk'or 'still',
        modeMultiplier=f.noisy and 1 or 0,speed=f.noisy and 200 or 0}end
    deps.playerNoiseProfile=function()return{baseMultiplier=1}end
    deps.soundOcclusionFactor=function()return 1,false end
    deps.combatTargetsPlayer=function()for _,target in ipairs(targets('Combat'))do if target==f.player then return true end end;return false end
    deps.startRequiemCombat=function()f.observerCombatCalls=f.observerCombatCalls+1;return true end
    deps.applyPendingGroupAlert=function()error('Cliff Racers must not inherit humanoid group escalation')end
    for _,name in ipairs({'syncThreatStance','maybeBroadcastGroupAlert','syncDebugFixtureLock',
        'snapshotPlayerPosition','logState'})do deps[name]=function()end end
    function f.profile(invisible)
        observer.eventHandlers.RequiemPlayerStealthProfileSnapshot({version=1,invisibilityActive=invisible==true,
            sneaking=false,sneakMastery=true,visualDetectionMultiplier=1})
    end
    function f.key(group,key)
        if key=='hit' then
            local delta=f.player.position+v(0,0,65)-f.actor.position
            local yaw=math.atan2(delta.x,delta.y)-f.actor.rotation.yaw
            yaw=(yaw+math.pi)%(2*math.pi)-math.pi
            f.hitGeometry[#f.hitGeometry+1]={position=f.actor.position,delta=delta,
                yaw=math.deg(yaw),pitch=math.deg(f.actor.rotation.pitch),distance=delta:length()}
        end
        for _,fn in ipairs(keys)do fn(group,key)end
    end
    function f.foreign(group)
        for _,fn in ipairs(plays)do fn(group,{})end;f.playing[group]={start=f.now,speed=1}
    end
    function f.step(count,dt,move)
        for _=1,count or 1 do
            dt=dt or .1;f.now=f.now+dt
            if f.playerVelocity then f.player.position=f.player.position+f.playerVelocity*dt end
            observer.engineHandlers.onUpdate(dt)
            f.phases[f.flight.state().phase]=true
            if move then
                local controls=f.actor.controls
                f.actor.rotation=rot(f.actor.rotation.yaw+(controls.yawChange or 0),
                    f.actor.rotation.pitch+(controls.pitchChange or 0))
                if not f.nativePin or not f.playing.attack2 then
                    local nextPoint=f.actor.position+f.actor.rotation*v(0,(controls.movement or 0)*(f.flightSpeed or 300)*dt,0)
                    local bodyRadius=f.bodyRadius or (f.actorCollisionRadius and f.playerCollisionRadius
                        and f.actorCollisionRadius+f.playerCollisionRadius)
                    local delta=nextPoint+v(0,0,f.bodyOffset or 0)-(f.player.position+v(0,0,65))
                    if bodyRadius and delta:length()<bodyRadius then
                        f.bodyStops=(f.bodyStops or 0)+1
                    else f.actor.position=nextPoint end
                else f.windupPins=(f.windupPins or 0)+1 end
            end
            if f.autoKeys then
                for group,play in pairs(f.playing)do
                    local age=(f.now-play.start)*play.speed+(play.offset or 0)
                    if age>=(f.animationHitKey or 1.1)-(f.animationStartKey or 0) and not play.hit then play.hit=true;f.key(group,'hit')end
                    if age>=(f.animationStopKey or 3)-(f.animationStartKey or 0) then
                        f.key(group,'stop');f.playing[group]=nil
                        for _,fn in ipairs(ends)do fn(group,{completion=1})end
                    end
                end
            end
        end
    end
    function f.combatTarget()return targets('Combat')[1]end
    function f.count(fragment)
        local n=0;for _,line in ipairs(f.logs)do if line:find(fragment,1,true)then n=n+1 end end;return n
    end
    function f.hit(attacker)assert(hit);hit({attacker=attacker})end
    observer.engineHandlers.onInit()
    return f
end

local watch=fixture(1800);watch.balance.creatures.cliffRacers.profiles.normal.watchSeconds=0
watch.profile();watch.step(160,.1,true)
assert(watch.constructed==1 and watch.helper.state().mode=='aware' and watch.helper.isOwned(),
    watch.helper.state().mode..' | '..table.concat(watch.logs,'\n'))
assert(not watch.combatTarget() and #watch.starts==0 and #watch.plays==0)
assert(watch.flight.state().phase=='circle' and watch.flight.state().goal)
assert(#watch.paths==0 and watch.groundQueries==0,'flying watch must not request ground navmesh or projection')
assert(watch.observerCombatCalls==0)
watch.step(250,.1,true)
assert(not watch.combatTarget() and #watch.plays==0,'normal watch circle must not move itself inside its attack zone')
-- Native turns/collision avoidance can cut inside the nominal watch radius.
-- Moving the observer near a stationary visitor is not a territorial intrusion:
-- ordinary flight uses its original episode anchor for attack admission.
local territory=fixture(1800);territory.balance.creatures.cliffRacers.profiles.normal.watchSeconds=0
territory.profile();territory.step(80,.1)
assert(territory.helper.state().mode=='aware' and not territory.combatTarget())
territory.actor.position=v(0,1100,300);territory.step(4,.1)
assert((territory.player.position-territory.actor.position):length()
    <territory.balance.creatures.cliffRacers.profiles.normal.attackDistance)
assert(territory.helper.state().mode=='aware' and not territory.combatTarget()
    and #territory.starts==0 and #territory.plays==0,
    'observer entering melee distance during its turn must not provoke its own stationary visitor')
territory.player.position=v(0,900,0);territory.step(4,.1)
assert(territory.helper.state().mode=='combat' and territory.combatTarget()==territory.player,
    'freshly confirmed visitor approaching the original territory must admit Combat')

-- The shipped watch duration, unlike the disabled anchor-only fixture above,
-- admits an attack against a continuously confirmed visitor outside intrusion
-- range. Hidden/heard time alone cannot expire that warning into an attack.
local finite=fixture(1800);finite.profile()
for _=1,100 do finite.step(1,.1);if finite.helper.state().mode=='aware'then break end end
assert(finite.helper.state().mode=='aware' and not finite.combatTarget(),'ordinary warning should allow a short observation period')
finite.step(60,.1)
assert(finite.helper.state().mode=='combat' and finite.combatTarget()==finite.player,
    'continuous confirmed watch must expire into an attack rather than circle forever')
local interrupted=fixture(1800);interrupted.profile()
for _=1,100 do interrupted.step(1,.1);if interrupted.helper.state().mode=='aware'then break end end
interrupted.step(5,.1)
interrupted.front=false;interrupted.los=false;interrupted.step(30,.1)
assert(not interrupted.combatTarget(),'hidden time expired the warning into Combat')
interrupted.front=true;interrupted.los=true;interrupted.step(10,.1)
assert(not interrupted.combatTarget(),'interrupted watch retained old confirmed duration')

local rear=fixture(180);rear.player.position=v(0,-180,0)
rear.front=false;rear.noisy=true;rear.profile();rear.step(12,.1)
assert(rear.helper.state().mode=='aware' and rear.helper.isOwned(),'qualified hearing must claim stationary attention')
assert(rear.actor.controls.movement==0 and rear.actor.controls.sideMovement==0)
assert(rear.actor.controls.use==rear.actor.ATTACK_TYPE.NoAttack and not rear.actor.aiEnabled)
assert(not rear.flight.state().goal and #rear.starts==0 and #rear.plays==0,
    'first hearing cannot create a new orbit, approach or attack')
assert(rear.actor.controls.yawChange~=0 or rear.actor.controls.pitchChange~=0,'heard cue must produce an actual turn')
rear.step(60,.1)
assert(not rear.combatTarget() and #rear.plays==0,'hearing-only warning expiry cannot authorize an attack')

local attack=fixture(650);attack.profile();attack.step(650,.05,true)
for _,phase in ipairs({'approach','attack','clearance'})do
    local state=attack.helper.state()
    assert(attack.phases[phase],'actual observer/response/tactic/runner never reached '..phase
        ..' | mode='..state.mode..' | reason='..state.reason..' | starts='..#attack.starts..' | plays='..#attack.plays
        ..' | pos='..attack.actor.position.x..','..attack.actor.position.y..','..attack.actor.position.z
        ..'\n'..table.concat(attack.logs,'\n'))
end
assert(#attack.plays>0 and attack.observerCombatCalls==0,'confirmed near sight must use the shared owned attack')
local details={}
for _,hit in ipairs(attack.hitGeometry)do
    details[#details+1]=string.format('distance=%.1f yaw=%.1f pitch=%.1f delta=(%.1f,%.1f,%.1f)',
        hit.distance,hit.yaw,hit.pitch,hit.delta.x,hit.delta.y,hit.delta.z)
end
assert(#attack.packets>0,'modeled full pass never physically connected at the actual Hit | '..table.concat(details,' | '))
assert(attack.helper.state().mode=='combat' and attack.combatTarget()==attack.player)
assert(#attack.paths==0 and attack.groundQueries==0 and attack.actor.controls.sideMovement==0)
local blighted=fixture(1500,'cliff racer_blighted');blighted.profile();blighted.step(80,.1,true)
assert(blighted.combatTarget()==blighted.player,'blighted profile must admit Combat earlier than the normal watch radius')

-- Already admitted Combat must resume throughout its finite leash. The close
-- intrusion range admits the episode; it cannot strand later reacquisition
-- in another permanent observation orbit after the visitor retreats.
local reacquire=fixture(650);reacquire.profile();reacquire.step(8,.1)
assert(reacquire.helper.state().mode=='combat' and reacquire.combatTarget()==reacquire.player)
local reacquireAnchor=reacquire.helper.save().anchor
reacquire.front=false;reacquire.los=false;reacquire.step(4,.1)
assert(reacquire.helper.state().mode=='combat' and not reacquire.combatTarget(),
    'brief lost sight must revoke native tracking while preserving the finite Combat episode')
reacquire.player.position=v(0,2200,0)
assert((reacquireAnchor-reacquire.player.position):length()>reacquire.balance.creatures.cliffRacers.profiles.normal.attackDistance)
reacquire.front=true;reacquire.los=true;reacquire.step(6,.1)
assert(reacquire.combatTarget()==reacquire.player and reacquire.helper.state().mode=='combat',
    'confirmed distant reacquisition inside leash failed to resume admitted Combat')
local renewedApproach=false
for _=1,120 do
    reacquire.step(1,.05,true)
    local phase=reacquire.flight.state().phase
    if phase=='approach' or phase=='attack'then renewedApproach=true;break end
end
assert(renewedApproach and same(reacquire.helper.save().anchor,reacquireAnchor),
    'reacquisition restarted watch/moved territory instead of preparing another approach')

-- Adjacent exterior cells share one world and do not restart the response or
-- move its original territorial anchor. Interior/different-world transitions
-- still release the old episode and its owned Combat/controls.
local crossing=fixture(650);crossing.profile();crossing.step(8,.1)
local crossingSave=crossing.helper.save();local crossingStarts=#crossing.starts
crossing.adjacentExterior=true
crossing.actor.cell=crossing.neighborCell('flying-observer-neighbor',true)
crossing.step(3,.1,true)
local crossedSave=crossing.helper.save()
assert(crossing.helper.state().mode=='combat' and crossing.helper.isOwned()
    and crossing.combatTarget()==crossing.player and #crossing.starts==crossingStarts,
    'crossing a neighboring exterior cell dropped/restarted owned Combat')
assert(same(crossedSave.anchor,crossingSave.anchor) and crossedSave.cellId==crossingSave.cellId,
    'neighboring exterior travel moved the territory anchor or reset episode identity')
for _,kind in ipairs({'interior','different-world'})do
    local f=fixture(650);f.profile();f.step(8,.1);assert(f.helper.isOwned())
    f.adjacentExterior=true
    f.actor.cell=f.neighborCell('flying-boundary-'..kind,kind~='interior',kind=='different-world'and 'Solstheim'or nil)
    if kind=='interior'then f.player.cell=f.actor.cell end -- Same current room, but the old exterior episode must end.
    f.step(1,.01)
    assert(not f.helper.isOwned() and not f.combatTarget() and f.actor.aiEnabled,
        kind..' transition retained the prior exterior flight episode')
end

local function evadeFixture()
    local f=fixture(180)
    f.actor.position=v(0,0,70);f.player.rotation=rot(math.pi)
    f.balance.creatures.cliffRacers.flightTactics.evasion.chance=1
    f.profile();f.step(8,.05)
    assert(f.helper.isOwned() and f.combatTarget()==f.player,'visible melee reaction fixture did not enter owned Combat')
    return f
end

-- Full observer flow: a newly visible melee windup preempts only an unsettled
-- approach, flies out/up through the common runner, then prepares an actual
-- counter-approach. Evasion itself cannot allocate a contact serial or damage.
local evade=evadeFixture();local serial=evade.attacks.save().serial
local fatigueBefore=evade.fatigue.current;local startPosition=evade.actor.position
evade.playerPose=.2
for _=1,12 do evade.step(1,.05,true);if evade.count('EVADE_START')>0 then break end end
assert(evade.count('EVADE_PENDING')==1 and evade.count('EVADE_START')==1,
    'visible melee windup did not reach common flight evasion\n'..table.concat(evade.logs,'\n'))
assert(evade.attacks.save().serial==serial and #evade.packets==0,'evasion emitted an attack receipt/damage')
assert(evade.fatigue.current==fatigueBefore-evade.balance.creatures.cliffRacers.flightTactics.evasion.fatigueCost,
    'evade launch did not charge Fatigue exactly once')
for _=1,40 do evade.step(1,.04,true);if evade.count('EVADE_END')>0 then break end end
assert(evade.count('EVADE_END')==1 and evade.count('EVADE_START')==1,
    'a held windup replayed or never completed its escape')
assert(math.abs(evade.actor.position.x-startPosition.x)>40 and evade.actor.position.z>startPosition.z+20,
    'full observer flow failed to produce real forward-flight lateral/upward displacement')
assert(evade.actor.controls.sideMovement==0 and evade.actor.controls.use==evade.actor.ATTACK_TYPE.NoAttack)
assert(evade.flight.state().phase=='approach','finished evasion must immediately resume a counter-approach')
assert(evade.attacks.save().serial==serial and #evade.packets==0,'escape/counter-approach invented contact')

for _,case in ipairs({'idle-weapon','bow','hidden'})do
    local f=evadeFixture();local oldSerial=f.attacks.save().serial
    if case=='idle-weapon'then f.playerPose=.7
    elseif case=='bow'then f.playerPose=.2;f.playerWeaponType=2
    else f.playerPose=.2;f.front=false;f.los=false end
    f.step(10,.05)
    assert(f.count('EVADE_PENDING')==0 and f.count('EVADE_START')==0,
        case..' incorrectly supplied a new evasion cue')
    assert(#f.packets==0 and f.attacks.save().serial==oldSerial,case..' reaction allocated a contact')
end

-- A20ms hidden windup entirely between two combat observer polls never
-- becomes a new animation cue through the old cached visible pose. This is
-- narrower than the lost-sight case above: no new perception sample occurs.
local transient=evadeFixture()
local oldObservation=upvalue(transient.helper.observe,'observationSerial')
for _=1,20 do
    transient.step(1,.01)
    if upvalue(transient.helper.observe,'observationSerial')~=oldObservation then break end
end
local currentObservation=upvalue(transient.helper.observe,'observationSerial')
assert(currentObservation~=oldObservation,'short-windup fixture failed to align after a real observer poll')
local poseReads=transient.playerPoseReads or 0
transient.front=false;transient.los=false;transient.playerPose=.2
transient.step(1,.02)
transient.front=true;transient.los=true;transient.playerPose=.7
transient.step(1,.02)
assert(upvalue(transient.helper.observe,'observationSerial')==currentObservation,
    'short hidden windup crossed an actual visibility poll instead of remaining between polls')
assert((transient.playerPoseReads or 0)==poseReads and transient.count('EVADE_PENDING')==0,
    'cached visible evidence read a new20ms hidden windup between observer polls')

-- A committed swoop keeps its single frozen Hit opportunity even when the
-- opponent now winds up; a reaction cannot repeatedly cancel an imminent bite.
local committed=fixture(650);committed.profile()
for _=1,1200 do committed.step(1,.04,true);if committed.flight.state().committed then break end end
assert(committed.flight.state().committed,'committed evasion-priority fixture did not reach an attack')
local committedSerial=committed.attacks.save().serial
committed.playerPose=.2
for _=1,5 do committed.step(1,.04)end
assert(committed.count('EVADE_PENDING')==0 and committed.count('reason=committed-or-busy')>0,
    'new enemy windup cancelled a committed contact leg')
assert(committed.attacks.save().serial==committedSerial and committed.attacks.isActive(),
    'committed cue replaced/cancelled its existing attack receipt')

-- The existing Calm/lifecycle owner cancels the evade without an extra hit;
-- current save/load aborts transient controls but preserves its consumed cue
-- and remaining cooldown rather than replaying movement/cost.
local calm=evadeFixture();calm.playerPose=.2
for _=1,12 do calm.step(1,.05,true);if calm.count('EVADE_START')>0 then break end end
local calmSerial=calm.attacks.save().serial
calm.controlled=true;calm.step(3,.05,true)
assert(not calm.helper.isOwned() and calm.actor.aiEnabled and not calm.combatTarget())
assert(#calm.packets==0 and calm.attacks.save().serial==calmSerial,'Calm cancellation emitted a new receipt')
local evadeLoad=evadeFixture();evadeLoad.playerPose=.2
for _=1,12 do evadeLoad.step(1,.05,true);if evadeLoad.count('EVADE_START')>0 then break end end
local evadeSaved=evadeLoad.observer.engineHandlers.onSave()
local evadeCost=evadeLoad.fatigue.current
local beforeLoad=evadeLoad.helper.save().flight.evasion.remaining
assert(beforeLoad>0,'flight save omitted its active evasion cooldown')
evadeLoad.observer.engineHandlers.onLoad(evadeSaved)
local afterLoad=evadeLoad.helper.save().flight.evasion.remaining
assert(math.abs(afterLoad-beforeLoad)<1e-6 and not evadeLoad.helper.isOwned()
    and not evadeLoad.attacks.isActive(),'load replayed a flying action or lost the evasion cooldown')
evadeLoad.profile();evadeLoad.step(8,.05)
assert(evadeLoad.count('EVADE_START')==1 and evadeLoad.fatigue.current==evadeCost,
    'fresh post-load sight replayed the consumed windup/cost')

-- Hiding cancels Combat/new strikes and freezes the already selected leg. A
-- quiet unseen relocation cannot become a new goal, even when the current leg
-- has finished. The admitted episode stays in finite reacquisition, not watch.
local lost=fixture(650);lost.profile();lost.step(20,.1,true)
lost.front=false;lost.los=false;lost.noisy=false
lost.step(2,.1)
local copiedGoal=lost.flight.state().goal
local plays=#lost.plays
lost.player.position=v(1800,-700,0);lost.step(8,.1)
assert(not lost.combatTarget() and #lost.plays==plays,'lost sight must revoke native tracking and new attacks')
if copiedGoal and lost.flight.state().goal then assert(same(copiedGoal,lost.flight.state().goal),'hidden relocation retargeted a frozen leg')end
lost.step(100,.1)
assert(lost.helper.state().mode=='idle' and not lost.helper.isOwned() and lost.actor.aiEnabled,
    'finite lost-evidence lease must end')
local approachLost=fixture(650);approachLost.profile()
for _=1,10 do
    approachLost.step(1,.1,true)
    if approachLost.flight.state().phase=='approach' then break end
end
assert(approachLost.flight.state().phase=='approach','loss-of-approach precondition')
approachLost.front=false;approachLost.los=false;approachLost.player.position=v(1800,-700,0)
local oldPlays=#approachLost.plays
approachLost.step(10,.1,true)
assert(not approachLost.combatTarget() and #approachLost.plays==oldPlays)
assert(approachLost.helper.state().mode=='combat' and approachLost.flight.state().phase=='reacquire',
    'lost sight must retain finite admitted attention without watch circles or new hidden attacks')

for _,reason in ipairs({'calm','inactive','disabled','dead','different-space','leash','foreign-work'})do
    local f=fixture(650);f.profile();f.step(8,.1)
    assert(f.helper.isOwned(),reason..' precondition')
    if reason=='calm'then f.controlled=true
    elseif reason=='inactive'then f.inRange=false
    elseif reason=='disabled'then f.actor.enabled=false
    elseif reason=='dead'then f.actor.dead=true
    elseif reason=='different-space'then f.sameSpace=false
    elseif reason=='leash'then f.actor.position=v(6000,0,300)
    else f.packages={{type='Follow',target=f.npc}}end
    f.step(3,.1)
    assert(not f.helper.isOwned() and f.actor.aiEnabled and not f.combatTarget(),reason..' did not release flight/Combat')
    if reason=='foreign-work'then assert(f.packages[1].type=='Follow','foreign authored work was removed')end
end
local loaded=fixture(650);loaded.profile();loaded.step(8,.1)
local saved=loaded.observer.engineHandlers.onSave()
loaded.observer.engineHandlers.onLoad(saved)
assert(not loaded.helper.isOwned() and not loaded.combatTarget() and loaded.actor.aiEnabled)
assert(not loaded.attacks.isActive(),'current load must abort in-flight strike')
loaded.step(4,.1);assert(not loaded.helper.isOwned(),'load must await a current Player profile')
loaded.profile();loaded.step(8,.1);assert(loaded.helper.isOwned(),'fresh current profile can start a new episode')

-- NPC provocation cannot borrow Player sight. The existing native controller
-- retains its movement; the shared observed Hit still owns physical damage.
local npc=fixture(650);npc.profile();npc.hit(npc.npc);npc.step(2,.1)
assert(npc.combatTarget()==npc.npc and npc.helper.state().target==npc.npc)
assert(not npc.helper.isOwned() and npc.actor.aiEnabled and #npc.plays==0,
    'non-Player provocation must retain native navigation/animation choice')
npc.actor.position=v(0,0,65);npc.actor.rotation=rot();npc.npc.position=v(0,100,0)
npc.foreign('attack1');npc.key('attack1','hit');npc.key('attack1','hit')
assert(#npc.packets==1 and npc.packets[1].nativeObserved,'native opponent contact must reach the shared once-only Hit observer')
report('Cliff Racer observer: PASS (real perception/helper/tactic/runner/attacks/evasion, finite confirmed watch, fresh melee windup/forward escape/commit priority/cooldown save, hearing/frozen loss/lifecycle and native NPC retaliation)')
return {fixture=fixture,vector=v,rotation=rot}
