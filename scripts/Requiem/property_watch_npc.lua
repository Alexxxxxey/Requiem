---@omw-context local
-- Requiem-owned observation adapter; consumes shared visual and audible evidence.
-- Uses temporary Travel packages and an exclusive run adapter; no follower/combat/crime behavior.
local core=require('openmw.core')
local self=require('openmw.self')
local nearby=require('openmw.nearby')
local types=require('openmw.types')
local util=require('openmw.util')
local I=require('openmw.interfaces')
local balance=require('scripts.Requiem.balance_config')
local cfg=balance.propertyWatch
local catalog=require('scripts.Requiem.property_catalog')
local rules=require('scripts.Requiem.property_watch_rules')
local lease,target,cellId,home,homeCell,ownedDestination=nil,nil,nil,nil,nil,nil
local ownedHoldHours=nil
local poll,lost,leaseElapsed,travelElapsed,returnElapsed=0,0,0,0,0
local returning,recover=false,false
local perception,lastWaitReason,lastPhase=nil,nil,nil
local memoryPoint,memoryStarted,memoryArrived,memoryRouteIssued=nil,false,false,false
local memoryDoorOpened=false
local inspectElapsed,doorAvoidElapsed=0,0
local inspectSweepDegrees=0
local memorySource='visual'
local cuePoint,cueRemaining,cueLooking,lastHeardAt=nil,0,false,nil
local runningRequested,lastRunRequest,lastRunReason=false,nil,nil
local runSamplePoint,runSampleOffset,runSampleDistance=nil,nil,nil
local runSampleElapsed,runGapSpeed,runAwaySpeed=0,0,0
local watchEstablished=false
local investigatingSound=false
local visitor={settled=0}
local function clearArming()
    visitor.player=nil;visitor.cell=nil;visitor.point=nil;visitor.seenAt=nil;visitor.lostAt=nil
end
local function arm(actor,id)
    local position=actor.position -- confirmed visual contact only
    visitor.player=actor;visitor.cell=id;visitor.point=util.vector3(position.x,position.y,position.z)
    visitor.seenAt=core.getSimulationTime();visitor.lostAt=nil
end
local function resetCatchUp()
    runningRequested=false
    runSamplePoint=nil;runSampleOffset=nil;runSampleDistance=nil
    runSampleElapsed=0;runGapSpeed=0;runAwaySpeed=0
end
local function log(text)
    if cfg.debugLogging then print('[Requiem:PropertyWatch] '..text..' | npc='..tostring(self.recordId)..' | actor='..tostring(self.id)) end
end
local doorController=require('scripts.Requiem.property_watch_doors').new(self,nearby,types,util,cfg,log)
local function openRouteDoor(door,hitPosition)
    local opened=doorController.tryOpen(door,hitPosition)
    if opened and memoryStarted then memoryDoorOpened=true end
    return opened
end
local runController=require('scripts.Requiem.property_watch_run').new(self,nearby,types,util,I,cfg,log,openRouteDoor)
local function valid(obj) return obj and obj:isValid() end
local function holdSignature(package,hours)
    if package.type~='Wander' or package.distance~=0 or package.duration~=hours
        or package.isRepeat~=false or not package.idle then return false end
    for i=2,9 do if package.idle['idle'..i]~=0 then return false end end
    return true
end
local function ownPackage(package)
    return (ownedDestination and package.type=='Travel' and package.destPosition
        and (package.destPosition-ownedDestination):length()<=cfg.packagePositionTolerance)
        or (ownedHoldHours and holdSignature(package,ownedHoldHours))
end
local function clearTravel()
    if not ownedDestination and not ownedHoldHours then return true end
    local removedTravel,removedHold=false,false
    local ok,err=pcall(I.AI.filterPackages,function(package)
        if ownedHoldHours and not removedHold and holdSignature(package,ownedHoldHours) then
            removedHold=true;return false
        end
        if ownedDestination and not removedTravel and package.type=='Travel' and ownPackage(package) then
            removedTravel=true;return false
        end
        return true
    end)
    if ok then ownedDestination=nil;ownedHoldHours=nil else log('CLEANUP_ERROR | '..tostring(err)) end
    return ok
end
local function busy()
    if not I.AI or not I.AI.forEachPackage or not I.AI.filterPackages or not I.AI.getActivePackage then return true end
    if I.AI.isFleeing() then return true end
    local observer=I.RequiemStealthObserver
    if observer and type(observer.getControlOwnershipSnapshot)=='function' then
        local ok,state=pcall(observer.getControlOwnershipSnapshot)
        if not ok or type(state)~='table' or state.ownsControls~=false then return true end
    end
    local blocked=false
    I.AI.forEachPackage(function(package)
        -- Only suspend idle/Wander. Do not override combat, escorts, quests or another mod's route.
        local routeAvoidance=package.type=='AvoidDoor' and ownedDestination and (lease or returning)
        if not ownPackage(package) and not routeAvoidance and (package.type~='Wander'
            or holdSignature(package,math.floor(cfg.holdDurationSeconds/3600))) then blocked=true end
    end)
    return blocked
end
local function usingFurniture()
    local control=I.RequiemIllusionControl
    local chair=I.RequiemChair
    return (control and control.isUsingBed and control.isUsingBed())
        or (chair and chair.isUsingChair and chair.isUsingChair())
end
local function capable()
    if usingFurniture() then return false end
    if self.enabled==false or types.Actor.isDead(self) then return false end
    local fight=types.Actor.stats.ai.fight(self)
    if fight and fight.base>=cfg.hostileFightThreshold then return false end
    local fatigue=types.Actor.stats.dynamic.fatigue(self)
    if fatigue and fatigue.current<=0 then return false end
    local paralysis=types.Actor.activeEffects(self):getEffect('paralyze')
    if paralysis and paralysis.magnitude>0 then return false end
    return true
end
local function player()
    for _,actor in ipairs(nearby.actors) do
        if types.Player.objectIsInstance(actor) then return actor end
    end
end
local function context(actor)
    if not valid(actor) or types.Actor.isDead(actor) or not self.cell or not actor.cell
        or self.cell.isExterior or self.cell.id~=actor.cell.id then return nil end
    local id=self.cell.id
    local entry=catalog.lookup(id)
    if not rules.watchable(entry,id,cfg,actor.recordId) or not rules.witness(entry,self.recordId,cfg) then return nil end
    return id
end
local function audibleGuard(actor)
    local entry=self.cell and catalog.lookup(self.cell.id)
    return entry and rules.restricted(entry,self.cell.id,cfg,actor and actor.recordId)
        and rules.guard(self,types,cfg)
end
local function snapshot()
    if not perception then return nil end
    if context(perception.player)~=perception.cellId or core.getSimulationTime()>=perception.expiresAt then
        perception=nil;clearArming();return nil
    end
    return perception
end
local function onPerception(data)
    if type(data)~='table' or tostring(data.sourceId or '')~=tostring(self.id)
        or not valid(data.player) or not types.Player.objectIsInstance(data.player)
        or context(data.player)~=data.cellId then return end
    local now=core.getSimulationTime()
    local expiresAt=tonumber(data.expiresAt)
    if not expiresAt or expiresAt<=now then
        perception=nil;clearArming()
        core.sendGlobalEvent('RequiemPropertyWatchSight',{actor=self.object,player=data.player,cellId=data.cellId,visible=false})
        return
    end
    perception={player=data.player,cellId=data.cellId,
        expiresAt=math.min(expiresAt,now+balance.stealthPrototype.pulseTtlSeconds),
        visualContact=data.visualContact==true,awarenessScore=tonumber(data.awarenessScore) or 0,
        invisibilityActive=data.invisibilityActive==true,state=data.state,engineCombat=data.engineCombat==true,
        lineOfSight=data.lineOfSight,inFront=data.inFront,
        fovFactor=tonumber(data.fovFactor),visibilityFactor=tonumber(data.visibilityFactor),
        noiseRate=tonumber(data.noiseRate) or 0}
    if rules.confirmed(perception,cfg.confirmationThreshold or balance.stealthPrototype.warningThreshold) then
        local wasLost=visitor.lostAt~=nil
        visitor.lostAt=nil
        if not lease and wasLost then
            core.sendGlobalEvent('RequiemPropertyWatchRelease',{actor=self.object,reason='visitor-visible'})
        end
    elseif rules.checkNeeded(perception) and visitor.player==data.player and visitor.cell==data.cellId and not visitor.lostAt then
        visitor.lostAt=now
    elseif not rules.checkNeeded(perception) then
        visitor.lostAt=nil
    end
    core.sendGlobalEvent('RequiemPropertyWatchSight',{actor=self.object,player=data.player,cellId=data.cellId,
        expiresAt=perception.expiresAt,
        visible=rules.confirmed(perception,cfg.confirmationThreshold or balance.stealthPrototype.warningThreshold)==true})
    local x,y,z=tonumber(data.heardX),tonumber(data.heardY),tonumber(data.heardZ)
    if perception.noiseRate>0 and perception.noiseRate>=balance.stealthPrototype.noiseMinimumEffectiveRate and x and y and z then
        perception.heardPoint=util.vector3(x,y,z);perception.heardAt=now
    end
end
local function visible()
    local threshold=cfg.confirmationThreshold or balance.stealthPrototype.warningThreshold
    return rules.confirmed(snapshot(),threshold)
end
local function lostVisitor(actor,id)
    local seen=snapshot()
    local now=core.getSimulationTime()
    return seen and seen.player==actor and not visible() and visitor.player==actor and visitor.cell==id
        and rules.checkNeeded(seen) and visitor.point and (self.position-visitor.point):length()<=cfg.pickRange
        and visitor.lostAt and now-visitor.lostAt>=cfg.sightLossDelaySeconds
        and now-visitor.seenAt<cfg.lostSightSeconds and seen.engineCombat~=true
        and seen.state~='COMBAT' and seen.state~='SEARCHING' and seen.state~='WARNING'
end
local function wait(reason)
    if reason==lastWaitReason then return end
    lastWaitReason=reason
    if not cfg.debugLogging then return end
    local seen=snapshot()
    local packages={}
    if I.AI and I.AI.forEachPackage then
        I.AI.forEachPackage(function(package) packages[#packages+1]=tostring(package.type) end)
    end
    log(string.format('WAIT | reason=%s | cell=%s | score=%.1f | visual=%s | ai=%s | los=%s | front=%s | fov=%s | visibility=%s',
        reason,tostring(self.cell and self.cell.id),(seen and seen.awarenessScore) or 0,
        tostring(seen and seen.visualContact==true or false),table.concat(packages,','),
        seen and seen.lineOfSight~=nil and tostring(seen.lineOfSight) or '-',
        seen and seen.inFront~=nil and tostring(seen.inFront) or '-',
        seen and seen.fovFactor and string.format('%.2f',seen.fovFactor) or '-',
        seen and seen.visibilityFactor and string.format('%.2f',seen.visibilityFactor) or '-'))
end
local function travel(destination)
    if ownedDestination and (destination-ownedDestination):length()<cfg.travelRetargetDistance then
        local present=false
        I.AI.forEachPackage(function(package)
            if package.type=='Travel' and ownPackage(package) then present=true end
        end)
        if present then travelElapsed=0;return true end
    end
    if not clearTravel() then return nil end
    local ok,err=pcall(I.AI.startPackage,{type='Travel',destPosition=destination,cancelOther=false,isRepeat=false})
    if ok then ownedDestination=destination;travelElapsed=0 else log('TRAVEL_ERROR | '..tostring(err)) end
    return ok
end
local function hold()
    resetCatchUp()
    if not runController.release() then return nil end
    local active=I.AI.getActivePackage()
    if ownedHoldHours and active and holdSignature(active,ownedHoldHours) then return true end
    if not clearTravel() then return nil end
    -- API input is seconds; the package getter exposes integral game hours.
    local hours=math.floor(cfg.holdDurationSeconds/3600)
    if hours<=0 or cfg.holdDurationSeconds~=hours*3600 then wait('invalid-hold-duration');return nil end
    local collision=false
    I.AI.forEachPackage(function(package)
        if holdSignature(package,hours) then collision=true end
    end)
    if collision then wait('hold-package-collision');return nil end
    local idle={};for i=2,9 do idle['idle'..i]=0 end
    local ok,err=pcall(I.AI.startPackage,{type='Wander',distance=0,duration=cfg.holdDurationSeconds,
        idle=idle,cancelOther=false,isRepeat=false})
    if ok then ownedHoldHours=hours;travelElapsed=cfg.travelRefreshSeconds else log('HOLD_ERROR | '..tostring(err));return nil end
    -- No yaw write in the frame that switches native movement to standing.
    return false
end
local function phase(name,distance,source)
    if lastPhase==name then return end
    lastPhase=name
    local active=I.AI.getActivePackage()
    log(string.format('%s | distance=%s | displaced=%.0f | ai=%s | source=%s',name,
        distance and string.format('%.0f',distance) or '-',home and (self.position-home):length() or 0,
        active and active.type or 'none',source or '-'))
end
local function face(point,dt)
    -- Facing only on an established owned hold after native inputs settle.
    if not point or self.controls.movement~=0 or self.controls.sideMovement~=0 then return end
    local relative=self.rotation:inverse()*(point-self.position)
    local angle=math.atan2(relative.x,relative.y)
    local step=math.rad(cfg.turnDegreesPerSecond)*dt
    self.controls.yawChange=math.max(-step,math.min(step,angle))
end
local function endCueLook()
    if not cueLooking then return true end
    cueLooking=false;cuePoint=nil;cueRemaining=0;lastPhase=nil
    if not clearTravel() then recover=true;return false end
    return true
end
local function freshHeard(seen)
    if not seen or not seen.heardPoint or seen.heardAt==lastHeardAt then return nil end
    lastHeardAt=seen.heardAt
    return util.vector3(seen.heardPoint.x,seen.heardPoint.y,seen.heardPoint.z)
end
local function idleHeardLook(dt,seen)
    local entry=self.cell and catalog.lookup(self.cell.id)
    if not entry or not rules.restricted(entry,self.cell.id,cfg,seen and seen.player.recordId) then
        return endCueLook()
    end
    if seen and (seen.engineCombat or seen.state=='COMBAT' or seen.state=='SEARCHING' or seen.state=='WARNING') then
        return endCueLook()
    end
    local point=freshHeard(seen)
    if point then cuePoint=point;cueRemaining=cfg.heardLookSeconds end
    if not cuePoint or cueRemaining<=0 then return endCueLook() end
    cueLooking=true
    local standing=hold()
    if standing==nil then endCueLook();return false end
    if standing then face(cuePoint,dt) end
    phase('HEARD_TURN',(cuePoint-self.position):length(),'heard')
    cueRemaining=math.max(0,cueRemaining-dt)
    return true
end
local function clearMemory()
    memoryPoint=nil;memoryStarted=false;memoryArrived=false;memoryRouteIssued=false
    memoryDoorOpened=false;doorController.reset()
    inspectElapsed=0;inspectSweepDegrees=0;doorAvoidElapsed=0;memorySource='visual'
    cuePoint=nil;cueRemaining=0;cueLooking=false;lastHeardAt=nil
    resetCatchUp();watchEstablished=false;investigatingSound=false;lastRunRequest=nil;lastRunReason=nil
end
local function remember(actor)
    local position=actor.position
    -- Copy confirmed coordinates; no reference to a subsequently moved actor/vector.
    memoryPoint=util.vector3(position.x,position.y,position.z)
    memoryStarted=false;memoryArrived=false;memoryRouteIssued=false
    memoryDoorOpened=false
    inspectElapsed=0;inspectSweepDegrees=0;memorySource='visual'
end
local function returnHome()
    resetCatchUp()
    if not runController.release() then recover=true;return end
    if home and self.cell and self.cell.id==homeCell and capable() and not busy()
        and (self.position-home):length()>cfg.homeArrivalDistance then
        if travel(home) then returning=true;returnElapsed=0;log('RETURN | cell='..homeCell);return end
    end
    home=nil;homeCell=nil;returning=false
end
local function stop(reason,shouldReturn)
    clearArming();visitor.settled=0
    if lease then
        core.sendGlobalEvent('RequiemPropertyWatchRelease',{actor=self.object,lease=lease,reason=reason})
        log('STOP | reason='..reason)
    end
    lease=nil;target=nil;cellId=nil;lost=0;leaseElapsed=0
    lastPhase=nil
    clearMemory()
    perception=nil
    if not runController.release() or not clearTravel() then recover=true;return end
    if shouldReturn then returnHome() else home=nil;homeCell=nil;returning=false end
end
local function grant(data)
    if not data then return end
    if lease==data.lease then leaseElapsed=0;return end
    local seen=snapshot()
    local heard=data.mode=='heard' and audibleGuard(data.player)
        and seen and seen.player==data.player
        and rules.audible(seen,balance.stealthPrototype.noiseMinimumEffectiveRate) and rules.checkNeeded(seen)
        and (seen.heardPoint-self.position):length()<=cfg.pickRange
    if lease or returning or not context(data.player) or not capable() or busy()
        or (data.mode=='heard' and not heard) or (data.mode~='heard'
            and (data.mode~='lost' or not lostVisitor(data.player,data.cellId))) then
        core.sendGlobalEvent('RequiemPropertyWatchRelease',{actor=self.object,lease=data.lease,reason='grant-no-longer-eligible'})
        return
    end
    if data.cellId~=self.cell.id then
        core.sendGlobalEvent('RequiemPropertyWatchRelease',{actor=self.object,lease=data.lease,reason='wrong-cell'})
        return
    end
    lease=data.lease;target=data.player;cellId=data.cellId
    resetCatchUp();watchEstablished=data.mode=='lost';visitor.settled=0
    cuePoint=nil;cueRemaining=0;cueLooking=false;doorAvoidElapsed=0
    lastWaitReason=nil
    lastPhase=nil
    home=self.position;homeCell=self.cell.id;lost=0;leaseElapsed=0;travelElapsed=cfg.travelRefreshSeconds
    if heard then
        clearMemory()
        memoryPoint=util.vector3(seen.heardPoint.x,seen.heardPoint.y,seen.heardPoint.z)
        memorySource='heard';memoryStarted=true;lastHeardAt=seen.heardAt;investigatingSound=true
    else
        memoryPoint=util.vector3(visitor.point.x,visitor.point.y,visitor.point.z)
        memorySource='visual';memoryStarted=true;memoryArrived=false;memoryRouteIssued=false
        memoryDoorOpened=false;inspectElapsed=0;inspectSweepDegrees=0
        lost=math.max(0,core.getSimulationTime()-visitor.seenAt)
    end
    clearArming()
    log('START | cell='..cellId..' | lease='..lease..' | source='..(heard and 'heard' or 'lost-visual'))
end
local function catchUpRun(distance,position,dt)
    if cfg.runEnabled~=true or distance<=cfg.runStopDistance then
        resetCatchUp();return false
    end
    if runningRequested then return true end
    if not runSamplePoint then
        runSamplePoint=util.vector3(position.x,position.y,position.z)
        runSampleOffset=position-self.position;runSampleDistance=distance;runSampleElapsed=0
        return false -- First sight is a walking approach, regardless of distance.
    end
    runSampleElapsed=runSampleElapsed+dt
    if runSampleElapsed>=cfg.runRetreatSampleSeconds then
        local moved=position-runSamplePoint
        runGapSpeed=(distance-runSampleDistance)/runSampleElapsed
        -- Require actual outward player motion as well as a growing gap.
        -- NPC movement away from a stationary player must not trigger a run.
        runAwaySpeed=runSampleDistance>0 and (moved.x*runSampleOffset.x
            +moved.y*runSampleOffset.y+moved.z*runSampleOffset.z)/runSampleDistance/runSampleElapsed or 0
        if distance>=cfg.runStartDistance and runGapSpeed>=cfg.runRetreatMinSpeed
            and runAwaySpeed>=cfg.runRetreatMinSpeed then
            runningRequested=true;watchEstablished=true
        end
        runSamplePoint=util.vector3(position.x,position.y,position.z)
        runSampleOffset=position-self.position;runSampleDistance=distance;runSampleElapsed=0
    end
    return runningRequested
end
local function updateRun(wantsRun,dt,reason,distance)
    local requested=cfg.runEnabled==true and wantsRun==true
    if requested~=lastRunRequest or reason~=lastRunReason then
        lastRunRequest=requested;lastRunReason=reason
        log(string.format('RUN_REQUEST | run=%s | reason=%s | distance=%.0f | gapSpeed=%.0f | awaySpeed=%.0f',
            tostring(requested),tostring(reason),distance or 0,runGapSpeed,runAwaySpeed))
    end
    local active=I.AI.getActivePackage()
    if requested and ownedDestination and active and active.type=='Travel' and ownPackage(active) then
        runController.update(ownedDestination,dt)
    else
        runController.release()
    end
end
local function followMemory(dt)
    local heard=freshHeard(snapshot())
    if heard then
        local shifted=not memoryPoint
            or (ownedDestination and (heard-ownedDestination):length()>=cfg.travelRetargetDistance)
            or (memoryArrived and (heard-self.position):length()>cfg.lostSightArrivalDistance)
        memoryPoint=heard;memorySource='heard';lost=0;inspectElapsed=0
        if shifted then
            memoryArrived=false;memoryRouteIssued=false;memoryStarted=false
            inspectSweepDegrees=0
            memoryDoorOpened=false;lastPhase=nil
        end
    end
    -- Expiry is checked before issuing any further remembered-point route.
    local limit=cfg.lostSightSeconds+(memoryDoorOpened and cfg.doorSightGraceSeconds or 0)
    if (not memoryArrived and lost>=limit)
        or (memoryArrived and inspectElapsed>=cfg.searchInspectSeconds) then
        stop('search-ended',true);return false
    end
    if not memoryStarted then memoryStarted=true;travelElapsed=cfg.travelRefreshSeconds end
    if doorController.probe(memoryPoint,dt) then memoryDoorOpened=true end
    local distance=memoryPoint and (self.position-memoryPoint):length()
    if memoryPoint and not memoryArrived then
        if distance<=cfg.lostSightArrivalDistance then
            memoryArrived=true
        elseif memoryRouteIssued then
            local present=false
            I.AI.forEachPackage(function(package)
                if package.type=='Travel' and ownPackage(package) then present=true end
            end)
            -- Native arrival tolerance may finish Travel before the exact point.
            if not present then memoryArrived=true end
        end
    end
    if not memoryPoint or memoryArrived then
        watchEstablished=true
        -- Bound inspection by elapsed time even if native cached inputs never settle.
        inspectElapsed=inspectElapsed+dt
        local standing=hold()
        if standing==nil then stop('hold-unavailable',true);return false end
        if standing and self.controls.movement==0 and self.controls.sideMovement==0 then
            local seen=snapshot()
            if seen and seen.heardPoint then
                face(memoryPoint,dt)
            else
                -- Look around from an established native stand. No current
                -- hidden coordinates or partial writes during native Travel.
                -- Nearby repeated sounds may refresh the quiet timeout, but
                -- cannot restart a blind sweep around the same inspected point.
                local remaining=math.max(0,cfg.searchSweepDegrees-inspectSweepDegrees)
                local speed=math.min(cfg.turnDegreesPerSecond,cfg.searchSweepDegrees/cfg.searchInspectSeconds)
                local step=math.min(remaining,speed*dt)
                self.controls.yawChange=math.rad(step) -- zero after completion on the settled owned hold only
                inspectSweepDegrees=inspectSweepDegrees+step
                if remaining>0 and step>=remaining then
                    log(string.format('SEARCH_SWEEP_END | degrees=%.0f | source=%s',inspectSweepDegrees,memorySource))
                end
            end
            phase('MEMORY_SEARCH',distance,memorySource)
        else
            phase('MEMORY_WAIT',distance,memorySource)
        end
    else
        travelElapsed=travelElapsed+dt
        if not memoryRouteIssued and travelElapsed>=cfg.travelRefreshSeconds then
            memoryRouteIssued=travel(memoryPoint)==true
            travelElapsed=0
        end
        updateRun(cfg.runOnLostSight==true and watchEstablished,dt,'lost-visual',distance)
        phase('MEMORY_APPROACH',distance,memorySource)
    end
    return true
end
local function update(dt)
    if dt<=0 then return end
    if usingFurniture() then
        endCueLook()
        perception=nil
        clearArming()
        if lease then stop('furniture-rest',false) end
        return
    end
    if recover then
        if not runController.release() then return end
        if clearTravel() then recover=false;returnHome() end
        return
    end
    if returning then
        returnElapsed=returnElapsed+dt
        if not capable() or not self.cell or self.cell.id~=homeCell or busy()
            or returnElapsed>=cfg.returnTimeoutSeconds or (self.position-home):length()<=cfg.homeArrivalDistance then
            clearTravel();returning=false;home=nil;homeCell=nil;log('RETURN_END')
        end
        return
    end
    if not lease then
        -- Cheap scope gate before reading actor effects, AI or the nearby actor list.
        if cfg.enabled~=true or not self.cell or self.cell.isExterior then
            endCueLook()
            perception=nil;clearArming();lastWaitReason=nil;return
        end
        local entry=catalog.lookup(self.cell.id)
        if not rules.watchable(entry,self.cell.id,cfg,nil)
            or not rules.witness(entry,self.recordId,cfg) then
            endCueLook()
            perception=nil;clearArming();lastWaitReason=nil;return
        end
    end
    if lease then
        leaseElapsed=leaseElapsed+dt
        if not context(target) then
            perception=nil;stop('context-ended',true);return
        end
        if not capable() then stop('incapable',true);return end
        if investigatingSound and not audibleGuard(target) then stop('sound-role-ended',true);return end
        if busy() then stop('busy-ai',true);return end
        if leaseElapsed>cfg.leaseSeconds then stop('lease-expired',true);return end
        local seen=snapshot()
        if seen and (seen.engineCombat or seen.state=='COMBAT' or seen.state=='SEARCHING' or seen.state=='WARNING') then
            stop('hostile-perception',false);return
        end
        -- Renew the lease even while native AvoidDoor temporarily owns movement.
        poll=poll+dt
        if poll>=cfg.pollSeconds then
            poll=0
            core.sendGlobalEvent('RequiemPropertyWatchOffer',{actor=self.object,cellId=cellId,lease=lease})
        end
        local active=I.AI.getActivePackage()
        if ownedDestination and active and active.type=='AvoidDoor' then
            resetCatchUp()
            if not runController.release() then recover=true;return end
            doorAvoidElapsed=doorAvoidElapsed+dt
            if not visible() then lost=lost+dt end
            if doorAvoidElapsed>=cfg.doorAvoidTimeoutSeconds then stop('door-avoid-timeout',true);return end
            phase('DOOR_AVOID_WAIT',nil,memorySource)
            return
        end
        doorAvoidElapsed=0
        if not visible() then
            visitor.settled=0
            resetCatchUp()
            lost=lost+dt
            -- Navigate only to a copied confirmed point; never read hidden coordinates.
            if not followMemory(dt) then return end
        else
            if investigatingSound then log('VISUAL_ACQUIRED | cell='..cellId);investigatingSound=false end
            -- Reacquisition ends investigation before issuing a player-relative
            -- approach. A developer grace may retain the former short watch.
            if cfg.visibleSettleSeconds<=0 then
                local actor,id=target,cellId
                stop('visitor-visible',true)
                if context(actor)==id then arm(actor,id) end
                return
            end
            lost=0
            remember(target)
            local offset=self.position-target.position
            local distance=offset:length()
            if distance<=cfg.outerDistance then watchEstablished=true end
            local wantsRun=catchUpRun(distance,target.position,dt)
            travelElapsed=travelElapsed+dt
            if distance>cfg.outerDistance or distance<cfg.innerDistance then
                visitor.settled=0
                if travelElapsed>=cfg.travelRefreshSeconds and distance>0 then
                    local goal=target.position+offset*(cfg.desiredDistance/distance)
                    travel(util.vector3(goal.x,goal.y,self.position.z))
                end
                doorController.probe(ownedDestination,dt)
                updateRun(wantsRun,dt,'catch-up',distance)
                phase('FOLLOW',distance)
            else
                local standing=hold()
                if standing==nil then stop('hold-unavailable',true);return end
                phase('HOLD',distance)
                -- OpenMW yaw writes also apply cached movement. Wait for native hold
                -- to settle, and never write/reset controls during Travel or cleanup.
                if standing then
                    face(target.position,dt)
                    visitor.settled=visitor.settled+dt
                    if visitor.settled>=cfg.visibleSettleSeconds then
                        local actor,id=target,cellId
                        stop('visitor-visible',true)
                        -- Keep only current confirmed memory after releasing the lease.
                        if context(actor)==id then arm(actor,id) end
                        return
                    end
                end
            end
        end
        return
    end
    -- In reviewed PRIVATE zones only, a resident may turn toward an audible
    -- cue before vision; only a PRIVATE guard can investigate from sound alone.
    if cueLooking then
        if not capable() or busy() or not context(perception and perception.player) then
            endCueLook()
        else
            idleHeardLook(dt,snapshot())
        end
    end
    poll=poll+dt
    if poll<cfg.pollSeconds then return end
    poll=0
    if cfg.enabled then
        local actor=player();local id=context(actor)
        if not id then endCueLook();perception=nil;clearArming();lastWaitReason=nil;return end
        if not capable() then endCueLook();clearArming();wait('incapable');return end
        if busy() then endCueLook();clearArming();wait('busy-ai');return end
        local seen=snapshot()
        if not seen then clearArming();wait('no-current-perception');return end
        if not visible() then
            if seen.engineCombat or seen.state=='COMBAT' or seen.state=='SEARCHING' or seen.state=='WARNING' then
                clearArming();endCueLook();wait('hostile-state');return
            end
            if visitor.player~=actor or visitor.cell~=id or core.getSimulationTime()-visitor.seenAt>=cfg.lostSightSeconds then
                clearArming()
            elseif rules.checkNeeded(seen) and not visitor.lostAt then visitor.lostAt=core.getSimulationTime()
            elseif not rules.checkNeeded(seen) then visitor.lostAt=nil end
            if lostVisitor(actor,id) then
                core.sendGlobalEvent('RequiemPropertyWatchOffer',{actor=self.object,cellId=id,mode='lost',
                    observedPoint=visitor.point})
                wait('visitor-lost');return
            end
            if not visitor.point and audibleGuard(actor) and rules.checkNeeded(seen)
                and rules.audible(seen,balance.stealthPrototype.noiseMinimumEffectiveRate)
                and (seen.heardPoint-self.position):length()<=cfg.pickRange then
                core.sendGlobalEvent('RequiemPropertyWatchOffer',{actor=self.object,cellId=id,mode='heard',
                    heardPoint=seen.heardPoint})
            end
            if not cueLooking and not visitor.point then idleHeardLook(dt,seen) end
            wait(not rules.checkNeeded(seen) and 'visitor-in-open-view' or seen.invisibilityActive and 'invisible' or not seen.visualContact and 'no-visual'
                or (seen.engineCombat or seen.state=='COMBAT' or seen.state=='SEARCHING' or seen.state=='WARNING')
                and 'hostile-state' or 'confirmation-score')
            return
        end
        if (self.position-actor.position):length()>cfg.pickRange then clearArming();wait('out-of-range');return end
        endCueLook()
        local first=visitor.player~=actor or visitor.cell~=id
        arm(actor,id)
        if first then log('VISITOR_SEEN | cell='..id..' | routine=unchanged') end
        wait('visitor-visible')
    end
end
-- Read-only HUD attention. No detection scores, coordinates or hostile state
-- are exported. The shared observer carries this in its existing pulse/TTL.
local function getAttentionSnapshot()
    if lease and memoryStarted and context(target)==cellId then
        return {version=1,mode='searching',player=target}
    end
    if cueLooking and cueRemaining>0 and perception and context(perception.player)==perception.cellId then
        return {version=1,mode='heard',player=perception.player}
    end
    return {version=1}
end
return {interfaceName='RequiemPropertyWatch',interface={version=1,getAttentionSnapshot=getAttentionSnapshot},
    engineHandlers={onUpdate=update,
    onInactive=function()
        -- No nearby access while inactive; restore the saved home route on reactivation.
        if lease then core.sendGlobalEvent('RequiemPropertyWatchRelease',{actor=self.object,lease=lease,reason='inactive'}) end
        lease=nil;target=nil;cellId=nil
        if perception then
            core.sendGlobalEvent('RequiemPropertyWatchSight',{actor=self.object,player=perception.player,
                cellId=perception.cellId,visible=false})
        end
        perception=nil;lastWaitReason=nil;clearArming();visitor.settled=0
        clearMemory()
        runController.release()
        recover=home~=nil or ownedDestination~=nil or ownedHoldHours~=nil or runController.isOwned()
    end,
    onSave=function() return {home=home,homeCell=homeCell,ownedDestination=ownedDestination,
        ownedHoldHours=ownedHoldHours,runOwned=runController.isOwned()} end,
    onLoad=function(data)
        lease=nil;target=nil;cellId=nil;returning=false;poll=0;lost=0;leaseElapsed=0
        perception=nil;lastWaitReason=nil;clearArming();visitor.settled=0
        clearMemory()
        lastPhase=nil
        home=data and data.home;homeCell=data and data.homeCell;ownedDestination=data and data.ownedDestination
        ownedHoldHours=data and data.ownedHoldHours
        runController.recover(data and data.runOwned==true)
        recover=home~=nil or ownedDestination~=nil or ownedHoldHours~=nil or (data and data.runOwned==true)
    end},eventHandlers={RequiemPropertyWatchGrant=grant,RequiemPropertyWatchPerception=onPerception,
        RequiemPropertyWatchStop=function(data)
            if data and data.lease==lease then stop(data.reason or 'coordinator-stop',true) end
        end}}
