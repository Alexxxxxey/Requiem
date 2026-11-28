-- Shared exclusive locomotion, originally a Property Watch running leg.
-- The caller owns the lease/tactic, perception and destination. This
-- helper never reads the player or changes the actor's AI package sequence.
local M={}

function M.new(self,nearby,types,util,I,cfg,log,openDoor,otherOwner,partialPathValidator)
    local owned=false
    local path,index,goal,bounds,requestedGoal=nil,1,nil,nil,nil
    local arrived=false
    local refreshElapsed,retryRemaining,stuckElapsed=0,0,0
    local progressPosition,lastForward=nil,0
    local flightBlocked,flightFailure=false,nil
    local flightPreviousPosition,flightSpeed=nil,0
    local report=log or function() end

    local function copy(position)
        return util.vector3(position.x,position.y,position.z)
    end
    local function clearRoute()
        path=nil;index=1;goal=nil;bounds=nil;requestedGoal=nil
        arrived=false
        refreshElapsed=0;stuckElapsed=0;progressPosition=nil;lastForward=0
        flightBlocked=false;flightFailure=nil
        flightPreviousPosition=nil;flightSpeed=0
    end
    local function observerOwner()
        if otherOwner then return otherOwner() end
        local observer=I.RequiemStealthObserver
        if not observer or not observer.getControlOwnershipSnapshot then return nil end
        local ok,snapshot=pcall(observer.getControlOwnershipSnapshot)
        if not ok or type(snapshot)~='table' or snapshot.version~=1
            or type(snapshot.ownsControls)~='boolean' then return nil end
        return snapshot.ownsControls
    end
    local function controls(forward,yaw,running,side,pitch)
        -- OpenMW's changed bit applies the whole cached control state. Write
        -- every field deliberately, only inside our exclusive ownership.
        local control=self.controls
        control.movement=forward
        control.sideMovement=side or 0
        control.yawChange=yaw
        control.pitchChange=pitch or 0
        control.run=running
        control.sneak=false
        control.jump=false
        control.use=self.ATTACK_TYPE.NoAttack
    end
    local function release()
        clearRoute()
        if not owned then return true end
        local owner=observerOwner()
        if owner==true then
            -- The observer already took over this frame. Its setters and AI
            -- disable flag must survive the handoff untouched.
            owned=false
            report('RUN_CONTROL_HANDOFF | owner=stealth-observer')
            return true
        end
        -- A disappearing getter prevents new acquisition. If it disappears
        -- during our leg, restore the AI we disabled instead of freezing it.
        -- No valid observer handoff can be established in that exceptional case.
        local known=owner~=nil
        local stopped,stopError=pcall(controls,0,0,false)
        local restored,restoreError=pcall(self.enableAI,self,true)
        if not restored then
            report('RUN_RELEASE_ERROR | '..tostring(restoreError))
            -- Retain the marker so lifecycle recovery can retry restoration.
            return false
        end
        owned=false
        report('RUN_CONTROL_RELEASE'..(known and '' or ' | ownership-api-unavailable'))
        if not stopped then report('RUN_CONTROL_ERROR | '..tostring(stopError)) end
        return true
    end
    local function fallback(reason)
        report('RUN_FALLBACK | reason='..tostring(reason))
        retryRemaining=cfg.runRetrySeconds
        release()
        -- If restoring AI failed, retain ownership and suppress native routing
        -- until a later release succeeds.
        return owned
    end
    local function available()
        local shared=self.controls and self.ATTACK_TYPE and self.ATTACK_TYPE.NoAttack~=nil and self.enableAI
            and nearby.castRay and types.Actor.getPathfindingAgentBounds
            and types.Actor.canMove and types.Actor.isSwimming
        if cfg.flightEnabled==true then
            return shared and type(cfg.flight)=='table' and self.rotation.getYaw and self.rotation.getPitch
        end
        return shared and nearby.findPath and nearby.NAVIGATOR_FLAGS and nearby.FIND_PATH_STATUS
    end
    local function findRoute(destination)
        local ok,status,points=pcall(function()
            bounds=types.Actor.getPathfindingAgentBounds(self)
            local flags=nearby.NAVIGATOR_FLAGS
            return nearby.findPath(self.position,destination,{
                agentBounds=bounds,
                includeFlags=flags.Walk+flags.UsePathgrid
                    +(cfg.openDoors==true and (flags.OpenDoor or 0) or 0),
                destinationTolerance=cfg.runPathDestinationTolerance,
            })
        end)
        if not ok then return false,'path-query-error: '..tostring(status) end
        local partial=nearby.FIND_PATH_STATUS.PartialPath~=nil
            and status==nearby.FIND_PATH_STATUS.PartialPath
        if status~=nearby.FIND_PATH_STATUS.Success and not (partial
            and cfg.runAllowPartialPaths==true and type(partialPathValidator)=='function') then
            return false,'path-status-'..tostring(status)
        end
        if not points or #points==0 or not bounds or not bounds.halfExtents then return false,'empty-path' end
        local reachable=points[#points]
        if partial then
            local valid,accepted=pcall(partialPathValidator,copy(reachable),copy(destination))
            if not valid or accepted~=true then return false,'partial-path-rejected' end
        end
        path={}
        for i,point in ipairs(points) do path[i]=copy(point) end
        -- Arrival uses the reachable endpoint. Retargeting compares the
        -- caller's original request, so a partial route is not rebuilt on
        -- every frame merely because its endpoint is short of that request.
        index=1;goal=copy(partial and reachable or destination);requestedGoal=copy(destination)
        refreshElapsed=0;arrived=false
        return true
    end
    local function describeField(object,key)
        if not object then return '-' end
        local ok,value=pcall(function() return tostring(object[key] or '-') end)
        return ok and value or '-'
    end
    local function describePosition(position)
        if not position then return '-' end
        local ok,value=pcall(function()
            return string.format('(%.1f,%.1f,%.1f)',position.x,position.y,position.z)
        end)
        return ok and value or '-'
    end
    local function corridorRay(from,to,contactTarget)
        local ok,hit=pcall(nearby.castRay,from,to,{ignore=self.object})
        if ok and hit and hit.hit==true and contactTarget
            and hit.hitObject==contactTarget and hit.hitPos then
            -- Only the explicitly intended contact actor may be crossed. A
            -- second physical query must still prove the remaining corridor.
            ok,hit=pcall(nearby.castRay,hit.hitPos,to,{ignore=contactTarget})
        end
        return ok,hit
    end
    local function clamp(value,low,high)
        return math.max(low,math.min(high,value))
    end
    local function wrapped(angle)
        return (angle+math.pi)%(2*math.pi)-math.pi
    end
    local function flightAcquire()
        -- Recheck the same observer lease immediately before acquisition. A
        -- blocked flight must never hand native Combat an attack opportunity.
        local owner=observerOwner()
        if owner~=false then release();return false end
        if not owned then
            local ok,err=pcall(self.enableAI,self,false)
            if not ok then
                report('RUN_FLIGHT_ACQUIRE_ERROR | '..tostring(err))
                return false
            end
            owned=true
            report('RUN_CONTROL | flight=true')
        end
        return true
    end
    local function flightFallback(reason)
        if flightFailure~=reason or retryRemaining<=0 then
            report('RUN_FLIGHT_BLOCKED | reason='..tostring(reason))
        end
        flightBlocked=true;flightFailure=reason;arrived=false
        retryRemaining=cfg.runRetrySeconds
        progressPosition=nil;stuckElapsed=0;lastForward=0
        -- Keep the shared exclusive lease and deliberately suppress native
        -- attack controls while the caller cancels/replans its flying pass.
        if owned then pcall(controls,0,0,false) end
        return owned
    end
    local function flightAngles(point,dt,turnDegreesPerSecond)
        local flight=cfg.flight
        local delta=point-self.position
        local yawAngle=wrapped(math.atan2(delta.x,delta.y)-self.rotation:getYaw())
        local desiredPitch=-math.atan2(delta.z,math.sqrt(delta.x*delta.x+delta.y*delta.y))
        desiredPitch=clamp(desiredPitch,-math.rad(flight.maxPitchDegrees),math.rad(flight.maxPitchDegrees))
        local pitchAngle=desiredPitch-self.rotation:getPitch()
        local yawStep=math.rad(turnDegreesPerSecond or flight.turnDegreesPerSecond)*dt
        local pitchStep=math.rad(flight.pitchDegreesPerSecond)*dt
        return clamp(yawAngle,-yawStep,yawStep),clamp(pitchAngle,-pitchStep,pitchStep),yawAngle,pitchAngle
    end
    local function flightCorridor(yaw,pitch,distance,contactTarget)
        local flight=cfg.flight
        local direction=util.vector3(math.sin(yaw)*math.cos(pitch),
            math.cos(yaw)*math.cos(pitch),-math.sin(pitch))
        local right=util.vector3(math.cos(yaw),-math.sin(yaw),0)
        local up=util.vector3(0,0,1)
        local centre=self.position+util.vector3(0,0,bounds.halfExtents.z)
        local radius=flight.clearanceRadius
        local checks={
            {centre,centre+direction*distance,'centre'},
            {centre+right*radius,centre+right*radius+direction*distance,'right'},
            {centre-right*radius,centre-right*radius+direction*distance,'left'},
            {centre+up*radius,centre+up*radius+direction*distance,'roof'},
            {centre-up*radius,centre-up*radius+direction*distance,'ground'},
            {centre,centre+up*radius,'roof-clearance'},
            {centre,centre-up*radius,'ground-clearance'},
        }
        for _,ray in ipairs(checks) do
            local ok,hit=corridorRay(ray[1],ray[2],contactTarget)
            if not ok or not hit or hit.hit then
                local reason=not ok and 'query-error' or not hit and 'query-missing' or 'obstructed'
                return false,reason..' | ray='..ray[3]
                    ..' | object='..describeField(ok and hit and hit.hitObject,'id')
                    ..' | from='..describePosition(ray[1])..' | to='..describePosition(ray[2])
            end
        end
        return true
    end
    local function flightUpdate(destination,dt,facingPoint,turnDegreesPerSecond,contactTarget,forwardScale)
        if dt<=0 then return owned end
        retryRemaining=math.max(0,retryRemaining-dt)
        if cfg.runEnabled~=true or not destination or not available()
            or not types.Actor.canMove(self) or types.Actor.isSwimming(self) then
            release();return owned
        end
        if not flightAcquire() then return owned end
        if retryRemaining>0 then controls(0,0,false);return owned end
        local position=self.position
        if flightPreviousPosition then flightSpeed=(position-flightPreviousPosition):length()/dt end
        flightPreviousPosition=copy(position)
        bounds=types.Actor.getPathfindingAgentBounds(self)
        if not bounds or not bounds.halfExtents then return flightFallback('missing-bounds') end
        local delta=destination-position
        if delta:length()<=cfg.flight.arrivalDistance then
            arrived=true;flightBlocked=false;flightFailure=nil
            progressPosition=nil;stuckElapsed=0;lastForward=0
            controls(0,0,false)
            return true
        end
        arrived=false
        -- Flight always points into its movement. The ground runner's optional
        -- facingPoint/strafe mode deliberately has no flying equivalent.
        local yaw,pitch,yawAngle,pitchAngle=flightAngles(destination,dt,turnDegreesPerSecond)
        local forward=0
        local moveAngle=math.rad(cfg.flight.moveAngleDegrees)
        if math.abs(yawAngle)<=moveAngle and math.abs(pitchAngle)<=moveAngle then
            forward=math.max(0,math.cos(yawAngle))*math.max(0,math.cos(pitchAngle))
                *clamp(tonumber(forwardScale) or 1,0,1)
        end
        if forward>0 then
            local distance=math.min(delta:length(),cfg.flight.lookAheadDistance,
                math.max(cfg.flight.clearanceRadius,flightSpeed*cfg.flight.lookAheadSeconds))
            local clear,reason=flightCorridor(self.rotation:getYaw()+yaw,
                self.rotation:getPitch()+pitch,distance,contactTarget)
            if not clear then return flightFallback(reason) end
        end
        if progressPosition and (position-progressPosition):length()<cfg.runProgressDistance then
            if lastForward>0 then stuckElapsed=stuckElapsed+dt else stuckElapsed=0 end
        else progressPosition=copy(position);stuckElapsed=0 end
        if stuckElapsed>=cfg.runStuckSeconds then return flightFallback('no-progress') end
        if not flightAcquire() then return owned end
        flightBlocked=false;flightFailure=nil
        controls(forward,yaw,true,0,pitch)
        lastForward=forward
        return true
    end
    local function clearSegment(point,contactTarget)
        local position=self.position
        local delta=point-position
        local distance=math.sqrt(delta.x*delta.x+delta.y*delta.y)
        if distance==0 then
            return false,'path-segment-blocked | ray=none | rayStatus=zero-horizontal-distance'
                ..' | pathPoint='..tostring(index)..' | point='..describePosition(point)
                ..' | from='..describePosition(position)..' | bounds='..describePosition(bounds.halfExtents)
        end
        local half=bounds.halfExtents
        -- The navigator accounts for actor bounds. Physical footprint rays also
        -- reject stale routes through a newly closed door or moving obstacle.
        -- Sphere casts cannot ignore self in 0.51, so use centre and edge rays.
        local radius=math.sqrt(half.x*half.x+half.y*half.y)
        local perpendicular=util.vector3(-delta.y/distance,delta.x/distance,0)
        local chest=util.vector3(0,0,half.z)
        for _,ray in ipairs({{0,'centre'},{-1,'right'},{1,'left'}}) do
            local offset=chest+perpendicular*(radius*ray[1])
            local from,to=position+offset,point+offset
            local ok,hit=corridorRay(from,to,contactTarget)
            if not ok or not hit or hit.hit then
                -- Report only the failed transaction. Retry throttling prevents
                -- a diagnostic every frame while native walking is the fallback.
                local reason=not ok and 'path-segment-query-error'
                    or not hit and 'path-segment-query-missing' or 'path-segment-blocked'
                local object=ok and hit and hit.hitObject
                local hitPosition=ok and hit and hit.hitPos
                if object and openDoor then openDoor(object,hitPosition) end
                local detail=' | ray='..ray[2]..' | pathPoint='..tostring(index)
                    ..' | record='..describeField(object,'recordId')
                    ..' | object='..describeField(object,'id')
                    ..' | type='..describeField(object,'type')
                    ..' | hit='..describePosition(hitPosition)
                    ..' | from='..describePosition(from)..' | to='..describePosition(to)
                    ..' | point='..describePosition(point)
                    ..' | bounds='..describePosition(half)..string.format(' | radius=%.1f',radius)
                if not ok then detail=detail..' | queryError='..tostring(hit):gsub('[\r\n]',' ') end
                return false,reason..detail
            end
        end
        return true
    end
    local function pointReached(point,tolerance)
        local delta=point-self.position
        if delta:length()<=tolerance then return true end
        if cfg.runGroundPointArrival~=true or delta.x*delta.x+delta.y*delta.y>tolerance^2
            or not nearby.COLLISION_TYPE then return false end
        -- Navmesh heights can differ from actor roots on uneven ground. Only
        -- accept a vertically offset node when the physical surface directly
        -- below this actor matches it. Another floor/stair above or below does
        -- not pass this test. All other consumers retain full 3D arrival.
        local position=self.position
        local flags=nearby.COLLISION_TYPE
        local verticalTolerance=cfg.runGroundPointVerticalTolerance or tolerance
        local ok,hit=pcall(nearby.castRay,position+util.vector3(0,0,bounds.halfExtents.z),
            util.vector3(position.x,position.y,point.z-verticalTolerance),
            {ignore=self.object,collisionType=flags.World+flags.HeightMap+flags.Door})
        return ok and hit and hit.hit and hit.hitPos and math.abs(hit.hitPos.z-point.z)<=verticalTolerance or false
    end
    local function update(destination,dt,facingPoint,turnDegreesPerSecond,contactTarget,forwardScale,running)
        if dt<=0 then return owned end
        retryRemaining=math.max(0,retryRemaining-dt)
        if cfg.runEnabled~=true or not destination or not available() then
            release();return owned
        end
        local owner=observerOwner()
        if owner==true then release();return false end
        if owner==nil then release();return owned end
        if not types.Actor.canMove(self) or types.Actor.isSwimming(self) then
            release();return owned
        end
        if retryRemaining>0 then return owned end

        refreshElapsed=refreshElapsed+dt
        -- A changed watch leg (notably confirmed sight -> frozen memory point)
        -- must replace the old goal before any further movement along its route.
        if not path or not requestedGoal or (destination-requestedGoal):length()>=cfg.travelRetargetDistance
            or refreshElapsed>=cfg.runPathRefreshSeconds then
            local ok,reason=findRoute(destination)
            if not ok then return fallback(reason) end
        end
        local position=self.position
        while index<=#path and pointReached(path[index],cfg.runPathPointDistance) do
            index=index+1
        end
        if index>#path then
            local delta=goal-position
            if delta:length()<=cfg.runPathDestinationTolerance
                or (cfg.runGroundPointArrival==true
                    and delta.x*delta.x+delta.y*delta.y<=cfg.runPathDestinationTolerance^2) then
                if cfg.runHoldOnArrival==true then
                    arrived=true
                    if owned then controls(0,0,false) end
                    return owned
                end
                release();return owned
            end
            return fallback('path-exhausted')
        end
        local point=path[index]
        local segmentClear,segmentReason=clearSegment(point,contactTarget)
        if not segmentClear then return fallback(segmentReason) end
        if progressPosition and (position-progressPosition):length()<cfg.runProgressDistance then
            if lastForward>0 then stuckElapsed=stuckElapsed+dt else stuckElapsed=0 end
        else
            progressPosition=copy(position);stuckElapsed=0
        end
        if stuckElapsed>=cfg.runStuckSeconds then
            return fallback('no-progress | position='..describePosition(position)
                ..' | progressPosition='..describePosition(progressPosition)
                ..' | point='..describePosition(point)..' | pathPoint='..tostring(index)
                ..' | forward='..tostring(lastForward))
        end

        local relative=self.rotation:inverse()*(point-position)
        local angle=math.atan2(relative.x,relative.y)
        local movementAngle=angle
        if facingPoint then
            local facing=self.rotation:inverse()*(facingPoint-position)
            angle=math.atan2(facing.x,facing.y)
        end
        local step=math.rad(turnDegreesPerSecond or cfg.runTurnDegreesPerSecond)*dt
        local yaw=math.max(-step,math.min(step,angle))
        local forward,side=0,0
        if math.abs(angle)<=math.rad(cfg.runMoveAngleDegrees) then
            if facingPoint then
                forward,side=math.cos(movementAngle),math.sin(movementAngle)
            else forward=math.max(0,math.cos(angle)) end
        end

        -- Query immediately before each control transaction, including first
        -- acquisition. The observer's onUpdate runs before Property Watch.
        owner=observerOwner()
        if owner==true then release();return false end
        if owner==nil then release();return owned end
        if not owned then
            local ok,err=pcall(self.enableAI,self,false)
            if not ok then return fallback('ai-acquire-error: '..tostring(err)) end
            owned=true
            report('RUN_CONTROL | pathPoints='..tostring(#path))
        end
        controls(forward,yaw,running~=false,side)
        lastForward=math.sqrt(forward*forward+side*side)
        return true
    end

    local function hold(dt,facingPoint,turnDegreesPerSecond)
        if dt<=0 then return owned end
        if cfg.runEnabled~=true or not available() or (not cfg.holdImmobile and not types.Actor.canMove(self))
            or types.Actor.isSwimming(self) then release();return false end
        local owner=observerOwner()
        if owner~=false then release();return false end
        clearRoute()
        if not owned then
            local ok=pcall(self.enableAI,self,false)
            if not ok then return false end
            owned=true
        end
        local yaw,pitch=0,0
        if facingPoint then
            if cfg.flightEnabled==true then
                yaw,pitch=flightAngles(facingPoint,dt,turnDegreesPerSecond)
            else
                local relative=self.rotation:inverse()*(facingPoint-self.position)
                local angle=math.atan2(relative.x,relative.y)
                local step=math.rad(turnDegreesPerSecond or cfg.runTurnDegreesPerSecond)*dt
                yaw=math.max(-step,math.min(step,angle))
            end
        end
        controls(0,yaw,false,0,pitch)
        return true
    end

    return {
        -- A caller may keep this same lease during an attack/recovery, without
        -- a one-frame native-AI release between navigation and the strike.
        hold=function(dt,facingPoint,turnDegreesPerSecond)
            local ok,result=pcall(hold,dt,facingPoint,turnDegreesPerSecond)
            if ok then return result end
            if cfg.flightEnabled==true then return flightFallback('hold-error: '..tostring(result)) end
            return fallback('hold-error: '..tostring(result))
        end,
        update=function(destination,dt,facingPoint,turnDegreesPerSecond,contactTarget,forwardScale,running)
            local operation=cfg.flightEnabled==true and flightUpdate or update
            local ok,result=pcall(operation,destination,dt,facingPoint,turnDegreesPerSecond,contactTarget,forwardScale,running)
            if ok then return result end
            if cfg.flightEnabled==true then return flightFallback('controller-error: '..tostring(result)) end
            return fallback('controller-error: '..tostring(result))
        end,
        release=release,
        isOwned=function() return owned end,
        hasArrived=function() return arrived end,
        isBlocked=function() return flightBlocked end,
        getFailureReason=function() return flightFailure end,
        recover=function(savedOwned)
            -- Current-version saves retain only the restoration marker. Route,
            -- run intent and perception are transient and never resume on load.
            owned=owned or savedOwned==true
            clearRoute();retryRemaining=0
        end,
    }
end

return M
