-- Match the visible feet across a deferred collision move, then walk to the
-- first key of the furniture clip. State is plain, actor-local save data.
local anim=require('openmw.animation')
local core=require('openmw.core')
local util=require('openmw.util')
local types=require('openmw.types')
local I=require('openmw.interfaces')
local sampler=require('scripts.Requiem.chair_step')
local landing=require('scripts.Requiem.teleport_safety')
local balance=require('scripts.Requiem.balance_config')
local cfg=balance.furnitureStep
local walk=balance.nightRest
local leadGroup='requiembedlead'
local rayGap=1/64
local M={}

function M.turn(actor,rotation,dt,walkPace)
    local angle=util.normalizeAngle(rotation:getYaw()-actor.rotation:getYaw())
    local rate=math.abs(angle)*(walkPace and walkPace.turnResponse or cfg.finalTurnResponse)
    if walkPace then rate=math.max(math.rad(walkPace.finishTurnSpeed),rate) end
    local limit=math.min(math.rad(walkPace and walkPace.turnSpeed or cfg.finalTurnSpeed),rate)*dt
    actor.controls.yawChange=util.clamp(angle,-limit,limit)
    return math.abs(angle)<=math.rad(cfg.finalTurnTolerance)
end

local function skeletonOffset(rotation,delta,height,width)
    local d=rotation:inverse()*delta
    return util.vector3(d.x/width,d.y/width,d.z/height)
end
function M.begin(actor,rotation,anchor,goal,height,width)
    local from=actor.position
    width=width or height
    local lift=util.vector3(0,0,types.Actor.getPathfindingAgentBounds(actor).halfExtents.z)
    if not sampler.sample(skeletonOffset(rotation,from-anchor,height,width),0) or math.abs(from.z-goal.z)>walk.walkStepHeight
        or ((from-goal):length()>walk.walkArrival and not landing.clearSegment(actor,from+lift,goal+lift)) then
        return -- an unsafe/missing bridge is not permission to move the visible actor
    end
    if sampler.sample(skeletonOffset(rotation,from-anchor,height,width),0) then
        return {from=from,elapsed=0,height=height,width=width}
    end
end

function M.cancel(actor,bridge)
    if bridge and bridge.group then
        if anim.hasAnimation(actor) then anim.cancel(actor,bridge.group) end
        bridge.group,bridge.point=nil,nil
    end
end

function M.show(actor,bridge,rotation,root)
    local offset=skeletonOffset(rotation,(bridge.feet or bridge.from)-(root or actor.position),bridge.height,bridge.width)
    if bridge.leadDrop then offset=offset-util.vector3(0,0,bridge.leadDrop) end
    local group,point=sampler.sample(offset,bridge.lift or 0,bridge.keepGait)
    if not group then return false end
    if bridge.group==group and bridge.point==point and anim.isPlaying(actor,group) then return true end
    M.cancel(actor,bridge)
    local opts={autoDisable=false,speed=0,startKey='start',stopKey='stop',loops=0,
        priority=anim.PRIORITY.Scripted,startPoint=point}
    I.AnimationController.playBlendedAnimation(group,opts)
    if opts.skip or not anim.isPlaying(actor,group) then return false end
    bridge.group,bridge.point=group,point
    return true
end

local function stopProvisionalStride(actor,bridge)
    local stride=bridge.stride
    -- Recover the played distance on the packed ray before changing root or
    -- support tier. Native playback can trail the requested pace by a frame.
    local point=(stride.playing and anim.getCompletion(actor,stride.group)) or stride.point
    local t=point*(2*stride.ray+2)-2*stride.ray
    local distance=t>=1 and (2-t)*64 or 64+(1-t)*448/(1-rayGap)
    local fraction=util.clamp(distance/stride.pace.origin,0,1)
    bridge.from=bridge.target+(bridge.from-bridge.target)*fraction
    M.cancel(actor,bridge)
    bridge.leadDrop=nil
    bridge.stride,bridge.target,bridge.strideGroup,bridge.probing=nil,nil,nil,nil
end

-- The global owner commits the collision move on the update AFTER its cue.
-- A future-root pose on the cue frame visibly adds the transfer twice.
-- NPC updates precede the deferred world action. PLAYER instead has an
-- immediate onTeleported callback: keep its actual root until that callback,
-- even if the cue's simulation time has advanced.
function M.prepareBedTransfer(actor,bridge,rotation,root,immediateTeleportEvent)
    -- A new placement after loading can have a different support. Continue
    -- from the visible point of the saved ray when it has to be fitted again.
    if bridge.probing or (bridge.stride and not bridge.stride.playing and bridge.stride.pace) then
        stopProvisionalStride(actor,bridge)
    end
    bridge.transferFrom=actor.position
    bridge.transferRoot,bridge.transferAt=root,core.getSimulationTime()
    bridge.immediateTeleportEvent=immediateTeleportEvent
    if bridge.keepGait and bridge.riseGroup and anim.isPlaying(actor,bridge.riseGroup) then return true end
    return M.show(actor,bridge,rotation,actor.position)
end
function M.showBedTransfer(actor,bridge,rotation,groundedOnSeat)
    local root=actor.position
    if bridge.transferRoot then
        -- A wide capsule can already be resting on the backrest when the NPC
        -- owner first observes the move. Its measured height selects the pose.
        local settled=groundedOnSeat and (root-bridge.transferFrom):length()>walk.placementTolerance
        if settled or (root-bridge.transferRoot):length()<=walk.placementTolerance then
            bridge.transferRoot,bridge.transferAt,bridge.transferFrom=nil,nil,nil
        elseif not bridge.immediateTeleportEvent and core.getSimulationTime()>bridge.transferAt then
            root=bridge.transferRoot
        end
        -- The rise still owns the visible body until the capsule actually
        -- changes roots. Retain its last weight shift on the cue frame.
        if bridge.keepGait and bridge.riseGroup and bridge.transferFrom==root and anim.isPlaying(actor,bridge.riseGroup) then return true end
    end
    return M.show(actor,bridge,rotation,root)
end

-- One continuous native clip reaches each fitted bed/chair standing key.
-- The floor family matches the transfer after rising. Support height is part
-- of the endpoint; the saved ray/time remains shared across all families.
local elevations={-90,-75,-60,-45,-30,-20,-10,-5,0,5,10,20,30,45,60,75,90}
local nearSpeed,farSpeed=cfg.finalStepSpeed/64,cfg.finalStepSpeed*(1-rayGap)/448
local function strideRay(delta)
    local bearing=math.atan2(delta.y,delta.x)/(2*math.pi)
    local tilt=math.deg(math.atan2(delta.z,math.sqrt(delta.x*delta.x+delta.y*delta.y)))
    local index=0
    for i,degrees in ipairs(elevations) do
        local count=math.max(1,math.floor(64*math.cos(math.rad(degrees))+.5))
        if not elevations[i+1] or tilt<(degrees+elevations[i+1])/2 then
            return index+math.floor(bearing*count+.5)%count
        end
        index=index+count
    end
end

local function rayTime(distance)
    return distance<=64 and 2-distance/64 or math.max(rayGap,1-(distance-64)/448*(1-rayGap))
end

function M.endBedLead(actor,state,release)
    if not state or not state.lead then return end
    if anim.hasAnimation(actor) and anim.isPlaying(actor,leadGroup) then
        if release then anim.cancel(actor,leadGroup) else anim.setSpeed(actor,leadGroup,0) end
    end
    if release then state.lead=nil end
end

-- The ordinary controls still move the actor. Only the pose changes here:
-- the same planted feet are already on the fitted stride's clock when the
-- collision root moves. Never sample across the discontinuity between rays.
function M.leadBedWalk(actor,path,bed,north,fit,dt)
    if not path or not path.points or not path.points[path.index] or dt<=0 then return end
    local goal=path.points[#path.points]
    local diff=actor.position-(path.aisle or goal)
    if path.index~=#path.points or diff.x*diff.x+diff.y*diff.y>walk.walkArrival^2 or math.abs(diff.z)>walk.walkStepHeight then
        return M.endBedLead(actor,path,true)
    end
    local motion=require('scripts.Requiem.bed_motion')
    local rotation=motion.facing(bed,north)
    if math.abs(util.normalizeAngle(rotation:getYaw()-actor.rotation:getYaw()))>math.rad(walk.bedsideLeadAngle) then
        return M.endBedLead(actor,path,true)
    end
    local target=motion.standingKey(bed,north,actor,fit,nil,motion.anchor(bed,north,fit))
    local h,w=motion.actorScales(actor)
    local distance=skeletonOffset(rotation,actor.position-target,h,w):length()
    if distance>=64 or not anim.hasGroup(actor,leadGroup) then return M.endBedLead(actor,path,true) end
    if path.lead and anim.isPlaying(actor,leadGroup) then
        local current=anim.getCurrentTime(actor,leadGroup)-2*path.lead.ray
        anim.setSpeed(actor,leadGroup,math.max(0,(rayTime(distance)-current)/dt))
        return
    end
    local ray=strideRay(skeletonOffset(rotation,goal-target,h,w))
    local opts={autoDisable=false,speed=0,startKey='start',stopKey=string.format('e%03d',ray),
        loops=0,priority=anim.PRIORITY.Scripted,startPoint=(2*ray+rayTime(distance))/(2*ray+2)}
    I.AnimationController.playBlendedAnimation(leadGroup,opts)
    if not opts.skip and anim.isPlaying(actor,leadGroup) then path.lead={ray=ray} end
end

local function smoother(x)
    x=util.clamp(x,0,1)
    return x*x*x*(x*(x*6-15)+10)
end

function M.takeBedLead(actor,path,bridge)
    if not path or not path.lead then return end
    if not anim.isPlaying(actor,leadGroup) then path.lead=nil;return end
    M.endBedLead(actor,path,false)
    local time=anim.getCurrentTime(actor,leadGroup)-2*path.lead.ray
    local distance=math.max(0,(2-time)*64)
    local u=distance/walk.bedsideGaitSettle
    bridge.leadDrop=walk.bedsideGaitHipDrop*smoother(u)*smoother(2*u)
    bridge.lead,path.lead=path.lead,nil
end

local function stridePace(distance,up,down,speed)
    speed=speed or cfg.finalStepSpeed
    local ramp=speed*(up+down)/2
    local factor=math.min(1,math.sqrt(distance/ramp))
    return {elapsed=0,origin=distance,peak=speed*factor,up=up*factor,down=down*factor,
        cruise=math.max(0,(distance-ramp)/speed)}
end
local function travelled(pace,dt)
    pace.elapsed=pace.elapsed+dt
    local t=pace.elapsed
    if t>=pace.up+pace.cruise+pace.down then return pace.origin end
    -- Integrate a smooth velocity ramp. Short gaps lower the peak instead of
    -- demanding a full stride's speed and snapping to a halt at its endpoint.
    if t<pace.up then
        local u=t/pace.up
        return pace.peak*pace.up*(u^3-.5*u^4)
    end
    local distance=pace.peak*pace.up/2
    t=t-pace.up
    if t<pace.cruise then return distance+pace.peak*t end
    distance=distance+pace.peak*pace.cruise
    local u=math.min(1,(t-pace.cruise)/pace.down)
    return distance+pace.peak*pace.down*(u-u^3+.5*u^4)
end
function M.bedStride(actor,bridge,rotation,group,speedMultiplier,dt,timing)
    if dt<=0 then M.pauseBedStride(actor,bridge);return false end
    if not bridge.stride then
        local delta=skeletonOffset(rotation,bridge.from-bridge.target,bridge.height,bridge.width)
        local distance=delta:length()
        if distance<1 or not anim.hasGroup(actor,group) then return true end
        -- A ray runs from 512 units to 64 during its first second, then to
        -- zero during its second. The small time gap separates adjacent rays.
        local time=rayTime(distance)
        local ray=strideRay(delta)
        bridge.stride={group=group,ray=ray,point=(2*ray+time)/(2*ray+2),remaining=distance}
        if timing then
            local speed=timing.speed
            if timing.walkFraction then
                -- The fitted ray is in skeleton space. Race height/weight
                -- and placed scale also affect the world length of this step.
                local worldDistance=(bridge.from-bridge.target):length()
                local walkSpeed=types.Actor.getWalkSpeed(actor)*distance/worldDistance
                speed=util.clamp(walkSpeed*timing.walkFraction,timing.minSpeed,timing.maxSpeed)
            end
            local takeoff=bridge.riseGroup and timing==walk.bedsideStep and walk.bedsideRise.takeoffSeconds or timing.startSeconds
            bridge.stride.pace=stridePace(distance,takeoff,timing.stopSeconds,speed)
        elseif group:find('^requiemstridechair') then
            bridge.stride.pace=stridePace(distance,cfg.chairApproachStartSeconds,cfg.chairApproachStopSeconds)
        end
    end
    local stride=bridge.stride
    local nearPoint=(2*stride.ray+1)/(2*stride.ray+2)
    if stride.point>=1 and not stride.pace then return true end
    if stride.playing then
        local point=anim.getCompletion(actor,stride.group)
        if not point then return nil end
        if stride.pace then
            stride.remaining=math.max(0,stride.pace.origin-travelled(stride.pace,dt*(speedMultiplier or 1)))
            -- A rounded high-offset KF clock can reach its endpoint slightly
            -- before the double-precision braking curve; keep that final pose
            -- until the scheduled stop, rather than truncating the deceleration.
            if point>=1 then return stride.remaining==0 end
        elseif point>=1 then return true end
        if not anim.isPlaying(actor,stride.group) then return nil end
        -- Float KF clocks can repeat a sample. Counting repeated frames and
        -- multiplying speed loses elapsed time and accelerates the approach.
        -- Keep the desired distance in saved double-precision state; carry
        -- only the actual clock debt, without replaying/freeze-stepping poses.
        if not stride.pace then stride.remaining=math.max(0,stride.remaining-cfg.finalStepSpeed*(speedMultiplier or 1)*dt)end
        local start=anim.getTextKeyTime(actor,stride.group..': start')
        local current=anim.getCurrentTime(actor,stride.group)-start-2*stride.ray
        local speed=math.max(0,(rayTime(stride.remaining)-current)/dt)
        if speed~=stride.speed then anim.setSpeed(actor,stride.group,speed) end
        stride.point,stride.speed,stride.paused=point,speed,nil
        return false
    end
    local speed=(stride.point>=nearPoint and nearSpeed or farSpeed)*(speedMultiplier or 1)
    if stride.pace then speed=0 end
    local opts={autoDisable=false,speed=speed,startKey='start',stopKey=string.format('e%03d',stride.ray),
        loops=0,priority=anim.PRIORITY.Scripted,startPoint=stride.point}
    if bridge.group==stride.group and anim.getCompletion(actor,stride.group) then anim.cancel(actor,stride.group) end
    I.AnimationController.playBlendedAnimation(stride.group,opts)
    if opts.skip or not anim.isPlaying(actor,stride.group) then return nil end
    bridge.group,stride.playing=stride.group,true
    stride.speed,stride.paused=speed,nil
    return false
end
function M.pauseBedStride(actor,bridge)
    local stride=bridge and bridge.stride
    if stride and stride.playing and not stride.paused and anim.isPlaying(actor,stride.group) then
        anim.setSpeed(actor,stride.group,0)
        stride.paused,stride.speed=true,0
    end
end

local function ordinaryBed(group)
    return group:match('^requiembednorth') or group:match('^requiembedsouth')
end

function M.leavingRise(actor,group,seatWindow)
    if (not seatWindow and not ordinaryBed(group)) or not anim.isPlaying(actor,group) then return false end
    local stop=anim.getTextKeyTime(actor,group..': stop')
    if not stop or stop<0 then return false end
    local current=anim.getCurrentTime(actor,group)
    if not current or current<0 then return false end
    local remaining=stop-current
    return remaining>=0 and remaining<=(seatWindow or walk.bedsideRise.overlapSeconds)
        and anim.hasGroup(actor,'requiemstridefloor0') and anim.hasGroup(actor,'requiemchairstepbed4')
end

-- Only the supported step phase enters here. The near ray covers its last
-- 64 skeleton units in one KF second. Read the rendered gait clock: the
-- requested pace can be a frame ahead, particularly after a pause or load.
local function completeStep(actor,bridge,group,dt,done,prefix,timing)
    local stride=bridge.stride
    if done==nil or dt<=0 or not timing or not stride or not stride.playing or not stride.group:match(prefix) then return done end
    local point=anim.getCompletion(actor,stride.group)
    if not point or (1-point)*(2*stride.ray+2)*64>timing.remainingDistance then return done end
    local start=anim.getTextKeyTime(actor,group..': start')
    local stop=anim.getTextKeyTime(actor,group..': stop')
    if not start or start<0 or not stop or stop-start<=timing.entrySeconds then return done end
    return true,timing.entrySeconds/(stop-start)
end

function M.stepIntoBed(actor,bridge,rotation,group,dt)
    local done=M.bedStride(actor,bridge,rotation,bridge.strideGroup,nil,dt,walk.bedsideEntry)
    return completeStep(actor,bridge,group,dt,done,'^requiemstridebed',ordinaryBed(group) and walk.bedsideSit)
end

function M.stepIntoSeat(actor,bridge,rotation,group,dt,timing)
    local done=M.bedStride(actor,bridge,rotation,bridge.strideGroup,nil,dt)
    return completeStep(actor,bridge,group,dt,done,'^requiemstridechair',timing)
end

-- Play the actual planted step on a grounded support sample. The caller keeps
-- checking support throughout placement and only authorizes lying after both
-- the support window and the stride have completed.
function M.alignBedEntry(actor,bed,north,fit,bridge,dt)
    local motion=require('scripts.Requiem.bed_motion')
    local rotation=motion.facing(bed,north)
    if not bridge.stride and not M.showBedTransfer(actor,bridge,rotation) then return nil end
    if bridge.transferRoot and (actor.position-bridge.transferFrom):length()<=walk.placementTolerance then return false end
    local ready,contact=motion.refine(bed,north,actor,fit,dt,true)
    if not ready and (contact==nil or bridge.transferRoot) then
        if not M.loseSupport(actor,bridge,rotation) then return nil end
        return false
    end
    local target,group=motion.standingKey(bed,north,actor,fit,contact)
    return M.alignSupportedStride(actor,bridge,rotation,target,group,dt,ready,walk.bedsideEntry)
end

function M.alignSupportedStride(actor,bridge,rotation,target,group,dt,ready,timing)
    if bridge.stride then
        -- The endpoint is attached to the actor. A small vertical physics
        -- settle within the same height tier carries the playing feet with it.
        -- Restarting for each such sample would repeatedly reset the takeoff.
        local shift=target-bridge.target
        if group~=bridge.strideGroup or shift.x*shift.x+shift.y*shift.y>walk.supportEpsilon^2
            or math.abs(shift.z)>walk.placementTolerance then
            stopProvisionalStride(actor,bridge)
        end
    end
    if not bridge.stride then bridge.target,bridge.strideGroup=target,group end
    if M.bedStride(actor,bridge,rotation,group,nil,dt,timing)==nil then return nil end
    bridge.probing=not ready and bridge.stride~=nil
    return ready
end

function M.loseSupport(actor,bridge,rotation)
    if bridge and bridge.probing then
        stopProvisionalStride(actor,bridge)
        return M.showBedTransfer(actor,bridge,rotation)
    end
    return true
end
return M
