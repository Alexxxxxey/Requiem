-- The player does not run NPC Travel packages. Follow a short walkable path
-- with the player's normal movement controls and let physics perform each step.
local nearby = require('openmw.nearby')
local types = require('openmw.types')
local util = require('openmw.util')
local motion = require('scripts.Requiem.bed_motion')
local landing = require('scripts.Requiem.teleport_safety')
local cfg = require('scripts.Requiem.balance_config').nightRest
local M = {}

local function flat(d)
    return math.sqrt(d.x*d.x+d.y*d.y)
end

local function clearSegment(a,b,bounds)
    local d=b-a
    if math.abs(d.z)>cfg.walkStepHeight or flat(d)>cfg.walkMaxLength then return false end
    if d:length()<1 then return true end
    local mask=nearby.COLLISION_TYPE.World+nearby.COLLISION_TYPE.Door
    local radius=math.min(bounds.halfExtents.x,bounds.halfExtents.y)*cfg.walkClearanceFraction
    for _,height in ipairs({bounds.halfExtents.z, cfg.walkStepHeight+radius}) do
        local lift=util.vector3(0,0,height)
        if nearby.castRay(a+lift,b+lift,{collisionType=mask,radius=radius}).hit then return false end
    end
    -- A clear chest-height ray can span a hole in a deck. Check support on
    -- short connections not covered by the navmesh, including the last step.
    local steps=math.ceil(flat(d)/cfg.walkFloorSpacing)
    local height=util.vector3(0,0,cfg.walkStepHeight)
    for i=1,steps do
        local sample=a+d*(i/steps)
        if not nearby.castRay(sample+height,sample-height,{collisionType=mask+nearby.COLLISION_TYPE.HeightMap}).hit then return false end
    end
    return true
end

function M.pathTo(actor,goal,bounds)
    local start=actor.position
    local delta=goal-start
    if delta:length()>cfg.walkMaxLength then return end
    local points={}
    if flat(delta)>cfg.walkArrival or math.abs(delta.z)>cfg.walkStepHeight then
        local status,path=nearby.findPath(start,goal,{agentBounds=bounds,
            includeFlags=nearby.NAVIGATOR_FLAGS.Walk,destinationTolerance=cfg.walkEndpointTolerance})
        local last=status==nearby.FIND_PATH_STATUS.Success and path[#path]
        if last and flat(goal-last)<=cfg.walkEndpointTolerance and math.abs(goal.z-last.z)<=cfg.walkStepHeight
            and clearSegment(last,goal,bounds) then
            for _,point in ipairs(path) do points[#points+1]=point end
        elseif not clearSegment(start,goal,bounds) then return end
    end
    points[#points+1]=goal
    local length,previous=0,start
    for _,point in ipairs(points) do
        length=length+(point-previous):length()
        previous=point
    end
    if length<=cfg.walkMaxLength then return {points=points,length=length,index=1} end
end

local function route(actor,bed,north,bounds,along)
    local fit=motion.fit(bed,north,actor,nearby,along)
    local goal=motion.aisle(bed,north,fit)
    local delta=goal-actor.position
    local close=flat(delta)<=cfg.walkArrival and math.abs(delta.z)<=cfg.walkStepHeight
    if not motion.clearEdge(bed,north,actor,fit,nearby,close) then return end
    local path=M.pathTo(actor,goal,bounds)
    if path then path.north,path.fit=north,fit end
    return path
end

-- Let ordinary walking cover the clear part of the last gap. Retain the
-- admitted aisle if its extension is obstructed or the actor is already there.
function M.finishBedPath(actor,bed,north,fit,path,bounds)
    if not path then return end
    local points=path.points
    local aisle=points[#points]
    if flat(actor.position-aisle)<=cfg.walkFinalArrival then return path end
    local target=motion.standingKey(bed,north,actor,fit,nil,motion.anchor(bed,north,fit))
    local delta=util.vector3(target.x-aisle.x,target.y-aisle.y,0)
    local gap=flat(delta)
    if gap<=cfg.walkFinalArrival then return path end
    local reach=math.min(gap/2,cfg.bedsideWalkExtension,cfg.walkArrival-cfg.walkFinalArrival)
    local goal=aisle+delta*(reach/gap)
    if not clearSegment(aisle,goal,bounds) then return path end
    local cut=#points
    while cut>0 do
        local previous=points[cut-1] or actor.position
        if flat(previous-aisle)>cfg.bedsideTurnDistance or not clearSegment(previous,goal,bounds) then break end
        cut=cut-1
    end
    for i=#points,cut+1,-1 do points[i]=nil end
    points[#points+1]=goal
    path.aisle=aisle
    return path
end

function M.choose(actor,bed)
    local bounds=types.Actor.getPathfindingAgentBounds(actor)
    local best
    for _,side in ipairs({false,true}) do
        for _,along in ipairs(cfg.walkAisleOffsets) do
            local path=route(actor,bed,side,bounds,along)
            if path and (not best or path.length<best.length) then best=path end
        end
    end
    if best then return M.finishBedPath(actor,bed,best.north,best.fit,best,bounds) end
end

-- A missing route says nothing about whether the actor can stand at the bed.
-- Prefer a supported landing, then a clear animation side if neither aisle fits.
function M.shortcut(actor,bed)
    local best,bestRank,bestDistance
    local radius=landing.bounds(actor)
    local function consider(side,along,outset)
        local fit=motion.fit(bed,side,actor,nearby,along,outset)
        local aisle=motion.aisle(bed,side,fit)
        local rank=3
        if motion.clearEdge(bed,side,actor,fit,nearby,false) then
            rank=2
            local feet=landing.safe(actor,aisle)
            if feet and math.abs(feet.z-aisle.z)<=cfg.walkStepHeight then rank=1 end
        end
        local distance=(aisle-actor.position):length()
        if not best or rank<bestRank or (rank==bestRank and distance<bestDistance) then
            best,bestRank,bestDistance={north=side,fit=fit},rank,distance
        end
        return rank==1
    end
    for _,side in ipairs({false,true}) do
        for _,along in ipairs(cfg.walkAisleOffsets) do
            if not consider(side,along) and radius>cfg.aisleBodyClearance then
                consider(side,along,radius-cfg.aisleBodyClearance)
            end
        end
    end
    if bestRank~=1 then best.fit.returnPosition=actor.position end
    return best
end

function M.stop(actor)
    actor.controls.movement=0
    actor.controls.sideMovement=0
    actor.controls.yawChange=0
end

-- Close the sideways gap first, so the last footfall runs along the bed's
-- facing axis. OpenMW's visual leg yaw can otherwise keep rotating a large
-- pelvis offset after the physical actor has already turned and arrived.
local function bedsideTravel(actor,point,d,yaw)
    local fx,fy=math.sin(yaw),math.cos(yaw)
    local along=d.x*fx+d.y*fy
    local side=d.x*fy-d.y*fx
    if math.abs(side)<=cfg.bedsideLaneTolerance then side=0
    else side=side*cfg.bedsideLateralLead end
    local x,y=along*fx+side*fy,along*fy-side*fx
    local length=math.sqrt(x*x+y*y)
    if length==0 then return end
    local reach=math.min(cfg.walkArrival,flat(d))
    local ahead=actor.position+util.vector3(x/length*reach,y/length*reach,d.z*reach/flat(d))
    local bounds=types.Actor.getPathfindingAgentBounds(actor)
    if clearSegment(actor.position,ahead,bounds) and clearSegment(ahead,point,bounds) then
        return math.atan2(x,y)
    end
end

function M.settleTurn(path,dt)
    if not path or not path.legTurn then return true end
    path.legTurn=math.max(0,path.legTurn-dt)
    return path.legTurn==0
end

function M.step(actor,path,dt,finalYaw)
    local pos=actor.position
    if finalYaw then
        -- Physical yaw is already correct on some side entries while OpenMW
        -- is still unwinding its visual leg yaw. Finish that pivot on the
        -- floor, where it cannot swing the long mattress offset around.
        M.settleTurn(path,dt)
        if path.lastPosition then
            local move=pos-path.lastPosition
            if flat(move)>1e-4 then
                if path.lead then path.lead.stillSeconds=0 end
                local fx,fy=math.sin(finalYaw),math.cos(finalYaw)
                local angle=math.deg(math.atan2(math.abs(move.x*fy-move.y*fx),math.abs(move.x*fx+move.y*fy)))
                path.legTurn=math.max(path.legTurn or 0,(angle-cfg.bedsideLegTurnTolerance)/cfg.bedsideLegTurnRate)
            elseif path.lead then
                path.lead.stillSeconds=(path.lead.stillSeconds or 0)+dt
            end
        end
        path.lastPosition=pos
    end
    local point=path.points[path.index]
    while point do
        local d=point-pos
        local arrival=path.index==#path.points and cfg.walkFinalArrival or cfg.walkArrival
        if flat(d)>arrival or math.abs(d.z)>cfg.walkStepHeight then break end
        path.index=path.index+1
        point=path.points[path.index]
        path.best=nil
    end
    if not point then M.stop(actor);return 'arrived' end
    local d=point-pos
    local distance=d:length()
    local lastLeg=path.index==#path.points
    local aisleDelta=pos-(path.aisle or path.points[#path.points])
    local inAisle=lastLeg and flat(aisleDelta)<=cfg.walkArrival and math.abs(aisleDelta.z)<=cfg.walkStepHeight
    -- On animation-driven actors the in-place lead can stop physical travel.
    -- Once admitted, take the next step from the actual feet on that floor.
    if inAisle and path.lead and (path.lead.stillSeconds or 0)>=cfg.bedsideWalk.leadStopSeconds then
        M.stop(actor)
        return 'arrived'
    end
    if not path.best or distance<path.best-cfg.walkProgress then
        path.best,path.stalled=distance,0
    else path.stalled=path.stalled+dt end
    if path.stalled>=cfg.walkStallSeconds then
        M.stop(actor)
        if path.aisle and inAisle then return 'arrived' end
        return 'blocked'
    end
    local yaw=actor.rotation:getYaw()
    local travelTurn=util.normalizeAngle(math.atan2(d.x,d.y)-yaw)
    local turn=travelTurn
    local facingWeight=0
    local backing=false
    local walk=finalYaw and cfg.bedsideWalk
    local brakingDistance=flat(d)
    if finalYaw then
        -- Measure along the walkable route so a nearby bed across a partition
        -- doesn't turn the actor away from a doorway they still need to pass.
        local remaining=distance
        for i=path.index+1,#path.points do
            if remaining>=math.max(cfg.bedsideTurnDistance,cfg.bedsideReverseDistance) then break end
            remaining=remaining+(path.points[i]-path.points[i-1]):length()
        end
        if path.index<#path.points then brakingDistance=remaining end
        local u=util.clamp((cfg.bedsideTurnDistance-remaining)/(cfg.bedsideTurnDistance-cfg.bedsideFacingDistance),0,1)
        facingWeight=u*u*(3-2*u)
        backing=remaining<=cfg.bedsideReverseDistance and flat(point-path.points[#path.points])<=cfg.walkArrival
            and math.cos(math.atan2(d.x,d.y)-finalYaw)<-cfg.bedsideReverseProjection
        if backing then
            facingWeight=1
            turn=util.normalizeAngle(finalYaw-yaw)
        elseif facingWeight>0 then
            local arc=util.normalizeAngle(finalYaw-yaw-travelTurn)
            -- Keep the same turning side when the route is nearly opposite
            -- the final heading and a physics step crosses the +/-pi seam.
            if path.bedsideArc then arc=path.bedsideArc+util.normalizeAngle(arc-path.bedsideArc) end
            path.bedsideArc=arc
            turn=util.normalizeAngle(travelTurn+arc*facingWeight)
        else
            path.bedsideArc=nil
        end
    end
    local turnRate=math.abs(turn)*(walk and walk.turnResponse or cfg.walkTurnResponse)
    if walk then turnRate=math.max(turnRate,math.rad(walk.finishTurnSpeed)*facingWeight) end
    local step=math.min(math.rad(walk and walk.turnSpeed or cfg.walkTurnSpeed),turnRate)*dt
    actor.controls.yawChange=util.clamp(turn,-step,step)
    -- Keep walking through intermediate waypoints. Brake for the actual
    -- endpoint while the feet are already taking up the bedside stride.
    local speedFraction=math.min(1,brakingDistance/(walk and walk.slowDistance or cfg.walkSlowDistance))
    local wanted=math.max(0,math.cos(turn))*speedFraction
    if backing then
        -- Start the backward footfall as the body turns into it. A short
        -- forward clip here can otherwise reverse the swinging leg mid-step.
        local u=util.clamp((-math.cos(travelTurn)-cfg.bedsideReverseStart)/(cfg.bedsideReverseFull-cfg.bedsideReverseStart),0,1)
        wanted=speedFraction*u*u*(3-2*u)
    end
    local move=path.movement or 0
    local gain=(walk and walk.acceleration or cfg.walkAcceleration)*dt
    move=move+util.clamp(wanted-move,-gain,gain)
    path.movement=move
    if finalYaw and path.index==#path.points and distance<=cfg.bedsideFacingDistance then
        local heading=bedsideTravel(actor,point,d,finalYaw)
        if heading then travelTurn=util.normalizeAngle(heading-yaw) end
    end
    actor.controls.movement=move*(1-facingWeight+facingWeight*math.cos(travelTurn))
    actor.controls.sideMovement=move*facingWeight*math.sin(travelTurn)
    actor.controls.jump=false
    actor.controls.run=false
    actor.controls.sneak=false
end
return M
