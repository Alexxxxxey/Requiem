-- One active combat approach inside the existing animal response. The shared
-- runner owns physical movement; the existing attack executor owns the Hit.
-- Target motion comes from copied, confirmed perception samples only.
local M={}
function M.new(self,util,core,cfg,runner,attacks,log,types)
    local anim=require('openmw.animation')
    local report=log or function()end
    local evasion=types and require('scripts.Requiem.predator_evasion').new(
        self,types,util,core,anim,cfg.evasion,runner,report)
    local phase,elapsed,goal='circle',0,nil
    local point,target,lastVisualTime,observedSerial,motionPoint,motionTime,motionSerial,velocity
    local probeTime,probeRange,arcUntil,arcRetry=0,nil,0,0
    local reacquireLeg,clearanceCenter
    local hash=0
    for i=1,#tostring(self.id)do hash=hash+string.byte(tostring(self.id),i)end
    local side=hash%2==0 and 1 or -1
    local function now()return core.getSimulationTime()end
    local function canEvade()return not (attacks and attacks.isActive())end
    local function copy(p)return util.vector3(p.x,p.y,p.z)end
    local function flat(p)return util.vector3(p.x,p.y,0)end
    local function change(value)
        phase=value;elapsed=0;goal=nil;clearanceCenter=nil;probeTime=now();probeRange=nil
        report('FLIGHT_PHASE | '..value)
    end
    local function resetMotion()
        motionPoint=nil;motionTime=nil;motionSerial=nil;velocity=nil;arcUntil=0
    end
    local function cancel(reason)
        if attacks then attacks.cancel(reason or 'flight-reset')end
        if evasion then evasion.cancel(reason or 'flight-reset');evasion.observe(nil)end
        phase='circle';elapsed=0;goal=nil;point=nil;target=nil;lastVisualTime=nil
        observedSerial=nil;reacquireLeg=nil;clearanceCenter=nil;probeTime=now();probeRange=nil;arcRetry=0
        resetMotion()
    end
    local function reaction()
        for _,group in ipairs({'hit1','hit2','hit3','knockdown','knockout','spellcast'})do
            if anim.isPlaying(self,group)then return true end
        end
        return false
    end
    local function observeMotion(sample,fresh)
        if not fresh then resetMotion();return end
        if sample.serial~=nil and sample.serial==motionSerial then return end
        local time=now();velocity=nil
        if motionPoint and motionTime then
            local gap=time-motionTime;local delta=sample.point-motionPoint
            local rules=cfg.tracking
            if gap>=rules.minSampleSeconds and gap<=rules.maxSampleSeconds
                and delta:length()<=rules.maxSampleDistance then
                local measured=delta*(1/gap)
                if measured:length()<=rules.maxObservedSpeed then velocity=measured end
            end
        end
        motionPoint=copy(sample.point);motionTime=time;motionSerial=sample.serial;lastVisualTime=time
    end
    local function prediction(seconds,bounded)
        local age=motionTime and math.max(0,now()-motionTime)or 0
        local horizon=seconds+age
        if bounded then horizon=math.min(horizon,cfg.tracking.maxLeadSeconds)end
        local lead=(velocity or util.vector3(0,0,0))*horizon
        if bounded and lead:length()>cfg.tracking.maxLeadDistance then
            lead=lead*(cfg.tracking.maxLeadDistance/lead:length())
        end
        return point+lead+util.vector3(0,0,cfg.targetAimHeight)
    end
    local function facing(destination)
        local delta=destination-self.position
        if delta:length()==0 then return false end
        local forward=self.rotation*util.vector3(0,1,0)
        return (forward.x*delta.x+forward.y*delta.y+forward.z*delta.z)/delta:length()
            >=math.cos(math.rad(cfg.attackAimDegrees))
    end
    local function move(destination,dt,speed,turn,contactTarget)
        local owned=runner.update(destination,dt,nil,turn,contactTarget,speed)
        if runner.isBlocked and runner.isBlocked()then
            if attacks then attacks.cancel('flight-obstacle')end
            arcUntil=0;change('blocked')
            report('FLIGHT_OBSTACLE | '..tostring(runner.getFailureReason and runner.getFailureReason()))
        end
        return owned
    end
    local function radial(center)
        local d=flat(self.position-(center or point))
        if d:length()==0 then d=flat(self.rotation*util.vector3(0,-1,0))end
        return d*(1/d:length())
    end
    local function orbitGoal(center,radius,height,step)
        local d=radial(center);local angle=math.rad(step)*side
        return center+util.vector3((d.x*math.cos(angle)-d.y*math.sin(angle))*radius,
            (d.x*math.sin(angle)+d.y*math.cos(angle))*radius,height)
    end
    local function beginClearance(reason,dt)
        if attacks then attacks.cancel('flight-contact-consumed')end
        runner.hold(dt)
        change('clearance');arcUntil=0
        clearanceCenter=copy(point)
        goal=orbitGoal(clearanceCenter,cfg.clearanceRadius,cfg.clearanceHeight,cfg.clearanceStepDegrees)
        report('FLIGHT_CLEARANCE | reason='..reason..' | from='..tostring(self.position)..' | goal='..tostring(goal))
    end
    local function beginReacquire(dt)
        local previous=goal and copy(goal)
        if attacks then attacks.cancel('flight-reacquire')end
        runner.hold(dt);change('reacquire');reacquireLeg=nil
        if previous then
            local delta=previous-self.position
            if delta:length()>0 then
                reacquireLeg=self.position+delta*(math.min(delta:length(),cfg.reacquireTravelDistance)/delta:length())
            end
        end
    end
    local function optionalArc()
        local rules=cfg.closeArc
        if not velocity or flat(velocity):length()<cfg.tracking.minMovingSpeed then
            arcUntil=0;probeRange=nil;return nil
        end
        local current=prediction(0,false);local offset=flat(self.position-current)
        local distance=offset:length();local course=flat(velocity);course=course*(1/course:length())
        local forward=distance>0 and (offset.x*course.x+offset.y*course.y)/distance or 1
        if forward>=rules.forwardFraction then arcUntil=0 end
        if probeRange and now()-probeTime>=rules.probeSeconds then
            local closing=(probeRange-distance)/(now()-probeTime)
            if distance<=rules.startDistance and closing<rules.minClosingSpeed and forward<rules.forwardFraction
                and now()>=arcRetry and now()>=arcUntil then
                arcUntil=now()+rules.maxSeconds;arcRetry=arcUntil+rules.retrySeconds
                report('FLIGHT_CLOSE_ARC | range='..string.format('%.1f',distance))
            end
            probeRange=nil
        end
        if not probeRange then probeRange=distance;probeTime=now()end
        if now()>=arcUntil or distance==0 then return nil end
        local d=offset*(1/distance)
        local cross=d.x*course.y-d.y*course.x
        local dot=math.max(-1,math.min(1,d.x*course.x+d.y*course.y))
        local turn=math.atan2(cross,dot)
        local sign=turn>0 and 1 or turn<0 and -1 or side
        if math.abs(cross)<rules.directionEpsilon and dot<0 then sign=side end
        local angle=sign*math.min(math.abs(turn),math.rad(rules.stepDegrees))
        local destination=current+util.vector3(d.x*math.cos(angle)-d.y*math.sin(angle),
            d.x*math.sin(angle)+d.y*math.cos(angle),0)*rules.radius
        local advance=destination-self.position
        local along=advance.x*course.x+advance.y*course.y
        if along<rules.minForwardDistance then destination=destination+course*(rules.minForwardDistance-along)end
        return destination
    end
    local function update(sample,dt,combat,fresh)
        if not sample or not sample.point or not sample.target then cancel('no-flight-evidence');return false end
        if target and target~=sample.target then cancel('flight-target-change')end
        target=sample.target
        if fresh then point=copy(sample.point)end
        if not point then runner.hold(dt,sample.point);return true end
        observeMotion(sample,fresh)
        local sight=fresh and lastVisualTime and now()-lastVisualTime<=cfg.tracking.maxSampleSeconds
        if not sight then velocity=nil end
        elapsed=elapsed+dt
        if reaction()then
            if attacks then attacks.cancel('flight-hit-reaction')end
            if evasion then evasion.cancel('flight-hit-reaction');evasion.observe(nil)end
            arcUntil=0;change('recover');runner.hold(dt);return true
        end
        if attacks then attacks.updateFlight({target=target,point=point,fresh=sight==true},dt)end
        if evasion then
            local context={target=target,point=point,facing=sample.facing,turnMemory=not sight}
            if sample.serial~=observedSerial or not sight then
                evasion.observe(sight and type(sample.facing)=='number'and context or nil)
                observedSerial=sample.serial
            end
            local handled,finished=evasion.update(context,dt,canEvade)
            if handled then
                if phase~='evade'then change('evade')end
                return true
            end
            if finished or phase=='evade'then
                if runner.isBlocked and runner.isBlocked()then change('blocked')
                else change(combat and 'approach'or 'circle')end
            end
        end
        if not combat then
            if phase~='circle'then
                if attacks then attacks.cancel('flight-no-combat')end
                change('circle')
            end
            if not sight then runner.hold(dt,point);return true end
            if not goal or runner.hasArrived()or elapsed>=cfg.legTimeoutSeconds then
                goal=orbitGoal(point,cfg.watchRadius,cfg.cruiseHeight,cfg.circleStepDegrees);elapsed=0
            end
            return move(goal,dt,cfg.watchSpeed)
        end
        if phase=='circle'then change('approach')end
        if phase=='blocked'then
            runner.hold(dt,point+util.vector3(0,0,cfg.targetAimHeight),cfg.reacquireTurnDegreesPerSecond)
            if elapsed>=cfg.blockedRetrySeconds then change('approach')end
            return true
        end
        if phase=='recover'then
            runner.hold(dt,point+util.vector3(0,0,cfg.targetAimHeight))
            if elapsed>=cfg.recoverSeconds then change('approach')end
            return true
        end
        if phase=='clearance'then
            if elapsed>=cfg.clearanceSeconds then
                change(sight and 'approach'or 'reacquire');reacquireLeg=nil
                runner.hold(dt,point+util.vector3(0,0,cfg.targetAimHeight),cfg.reacquireTurnDegreesPerSecond)
                return true
            end
            -- Advance with actual angular travel, rather than arriving and
            -- hovering or chasing a waypoint that the flyer has already passed.
            -- This finite circuit uses only its center copied at the contact.
            goal=orbitGoal(clearanceCenter,cfg.clearanceRadius,cfg.clearanceHeight,cfg.clearanceStepDegrees)
            return move(goal,dt,cfg.clearanceSpeed,cfg.clearanceTurnDegreesPerSecond,target)
        end
        if phase=='attack'then
            local status=attacks.status()
            if status.hit then beginClearance(status.connected and 'hit'or 'miss',dt);return true end
            if not status.active then
                if sight then change('approach');runner.hold(dt)
                else beginReacquire(dt)end
                return true
            end
            -- The point is frozen: let an actual visible dodge win its Hit,
            -- rather than canceling it simply to roll another attack attempt.
            return runner.hold(dt,goal,cfg.approachTurnDegreesPerSecond)
        end
        if not sight then
            if phase~='reacquire'then beginReacquire(dt)end
            if reacquireLeg and elapsed<=cfg.reacquireTravelSeconds and not runner.hasArrived()then
                return move(reacquireLeg,dt,cfg.approachSpeed,cfg.approachTurnDegreesPerSecond,target)
            end
            reacquireLeg=nil
            -- The parent owns finite last-known attention/lost-evidence expiry.
            -- Neither a new attack nor a hidden trajectory follows this turn.
            return runner.hold(dt,point+util.vector3(0,0,cfg.targetAimHeight),cfg.reacquireTurnDegreesPerSecond)
        end
        if phase=='reacquire'then change('approach');reacquireLeg=nil end
        local moving=velocity and flat(velocity):length()>=cfg.tracking.minMovingSpeed
        local plan=attacks and attacks.flightPlan and attacks.flightPlan({moving=moving==true})
        local seconds=plan and plan.secondsToHit or 0
        local predicted=prediction(seconds,false)
        local distance=(predicted-self.position):length()
        local aim=prediction(seconds+cfg.tracking.extraLeadSeconds,true)
        goal=optionalArc()or aim
        local slow=not moving
        local physical=slow and distance>cfg.strikeStartDistance and distance<=cfg.physicalStartProbeDistance
            and elapsed>=cfg.telegraphSeconds and facing(predicted)and attacks and attacks.canFlightContact
            and attacks.canFlightContact({target=target,fresh=true})
        if plan and (distance<=cfg.strikeStartDistance or physical)then
            runner.hold(dt,predicted,cfg.approachTurnDegreesPerSecond)
            if facing(predicted)and elapsed>=cfg.telegraphSeconds then
                if attacks.strike({target=target,point=copy(point),fresh=true,moving=moving==true})then
                    change('attack');goal=copy(predicted);arcUntil=0
                    report('FLIGHT_INTERCEPT | windup='..string.format('%.3f',seconds)
                        ..' | predictedDistance='..string.format('%.1f',distance))
                end
            end
            return true
        end
        return move(goal,dt,cfg.approachSpeed,cfg.approachTurnDegreesPerSecond,target)
    end
    return{update=update,cancel=cancel,
        save=function()return{evasion=evasion and evasion.save()}end,
        recover=function(data)cancel('load');if evasion then evasion.recover(type(data)=='table'and data.evasion)end end,
        state=function()return{phase=phase,committed=phase=='attack',goal=goal and copy(goal)}end}
end
return M
