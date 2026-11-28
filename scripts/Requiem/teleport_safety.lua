-- PLAYER: physical placement is separate from origin-to-destination reachability.
local nearby=require('openmw.nearby')
local types=require('openmw.types')
local util=require('openmw.util')
local cfg=require('scripts.Requiem.balance_config').spatialTeleport
local M={}
local Z=util.vector3(0,0,1)
function M.bounds(actor)
    local b=types.Actor.getPathfindingAgentBounds(actor)
    local h=b.halfExtents
    -- Circumscribed footprint is conservative even for box-shaped actors.
    return math.sqrt(h.x*h.x+h.y*h.y)+cfg.clearanceMargin,h.z*2,b
end
function M.ray(actor,from,to,radius)
    local options=radius and {radius=radius} or {ignore=actor.object}
    local ok,hit=pcall(nearby.castRay,from,to,options)
    if not ok or not hit then return nil end
    return hit
end
function M.loadingDoor(hit)
    return hit and hit.hitObject and types.Door.objectIsInstance(hit.hitObject)
        and types.Door.isTeleport(hit.hitObject)
end
function M.navOptions(actor)
    return {includeFlags=nearby.NAVIGATOR_FLAGS.Walk,agentBounds=types.Actor.getPathfindingAgentBounds(actor)}
end
-- A roof alone is not an invalid exterior destination (bridges, trees, porches).
-- Reject a roofed, almost fully enclosed volume instead. Probes start above
-- the actor, not at footprint edges where uneven ground caused false positives.
function M.exteriorLanding(actor,feet,radius,height)
    if not actor.cell.isExterior then return true end
    local function blocked(from,to)
        local result=false
        for _,ends in ipairs({{from,to},{to,from}}) do
            local physical=M.ray(actor,ends[1],ends[2])
            if not physical then return nil end
            local ok,visual=pcall(nearby.castRenderingRay,ends[1],ends[2],{ignore=actor.object})
            if not ok or not visual then return nil end
            result=result or physical.hit or visual.hit
        end
        return result
    end
    local head=feet+Z*(height+cfg.probeEpsilon)
    local roof=blocked(head,head+Z*cfg.exteriorSkyProbeHeight)
    if roof==nil then return false,'exterior-query-failed' end
    if not roof then return true end
    local chest=feet+Z*(height/2)
    local walls=0
    for i=0,7 do
        local angle=i*math.pi/4
        local direction=util.vector3(math.cos(angle),math.sin(angle),0)
        local wall=blocked(chest,chest+direction*cfg.exteriorEnclosureRadius)
        if wall==nil then return false,'exterior-query-failed' end
        if wall then walls=walls+1 end
    end
    if walls>=cfg.exteriorEnclosureBlockedDirections then return false,'enclosed-exterior' end
    return true
end
local function supportedFloor(actor,desired,checkEnclosure)
    local radius,height=M.bounds(actor)
    if not actor.cell then return nil,'no-cell' end
    local floor=M.ray(actor,desired+Z*cfg.floorSearchUp,desired-Z*cfg.floorSearchDown)
    if not floor or not floor.hit or not floor.hitNormal or floor.hitNormal.z<cfg.minFloorNormalZ then return nil,'no-floor' end
    if floor.hitObject and types.Actor.objectIsInstance(floor.hitObject) then return nil,'actor-floor' end
    local slopeLift=radius*(1/math.min(1,floor.hitNormal.z)-1)
    local feet=floor.hitPos+Z*(cfg.landingLift+slopeLift)
    if actor.cell.hasWater and floor.hitPos.z<=actor.cell.waterLevel then return nil,'water' end
    if checkEnclosure then
        local outdoors,outdoorReason=M.exteriorLanding(actor,feet,radius,height)
        if not outdoors then return nil,outdoorReason end
    end
    -- Local navmesh fit is an additional conservative occupancy certificate,
    -- NOT a path query from the caster. Disconnected islands are permitted.
    local options=M.navOptions(actor)
    options.searchAreaHalfExtents=util.vector3(cfg.localFitTolerance,cfg.localFitTolerance,cfg.localFitVerticalTolerance)
    local nav=nearby.findNearestNavMeshPosition(floor.hitPos,options)
    if not nav then return nil,'no-local-fit' end
    local delta=nav-floor.hitPos
    if math.sqrt(delta.x*delta.x+delta.y*delta.y)>cfg.localFitTolerance
        or math.abs(delta.z)>cfg.localFitVerticalTolerance then return nil,'no-local-fit' end
    local clearance=M.ray(actor,feet+Z*radius,feet+Z*math.max(radius+cfg.probeEpsilon,height-radius),radius)
    if not clearance or clearance.hit then return nil,'blocked-clearance' end
    -- Support the whole footprint, not a single ray onto a ledge or spike.
    for _,offset in ipairs({{1,0},{-1,0},{0,1},{0,-1},{.707,.707},{-.707,.707},{.707,-.707},{-.707,-.707}}) do
        local dx,dy=offset[1]*radius,offset[2]*radius
        local expectedZ=floor.hitPos.z-(floor.hitNormal.x*dx+floor.hitNormal.y*dy)/floor.hitNormal.z
        local p=util.vector3(feet.x+dx,feet.y+dy,expectedZ)
        local support=M.ray(actor,p+Z*cfg.supportStep,p-Z*cfg.supportStep)
        if not support or not support.hit or not support.hitNormal or support.hitNormal.z<cfg.minFloorNormalZ
            or math.abs(support.hitPos.z-expectedZ)>cfg.supportStep then return nil,'unsupported-footprint' end
    end
    return feet,'safe'
end
function M.safe(actor,desired)
    return supportedFloor(actor,desired,true)
end
-- A furniture exit in the same aisle needs floor and body clearance.
-- It can be sheltered, including when queried from an NPC update.
function M.standing(actor,desired)
    return supportedFloor(actor,desired,false)
end
function M.clearSegment(actor,from,to)
    local hit=M.ray(actor,from,to)
    return hit~=nil and not hit.hit
end
function M.reachable(actor,pos)
    -- Route connectivity may include swimming; destination placement still
    -- uses WALK-only navmesh and rejects water in M.safe.
    local options=M.navOptions(actor)
    options.includeFlags=options.includeFlags+nearby.NAVIGATOR_FLAGS.Swim
    local status,path=nearby.findPath(actor.position,pos,options)
    local details={distance=(pos-actor.position):length(),pathStatus=tostring(status),pathPoints=path and #path or 0}
    for name,value in pairs(nearby.FIND_PATH_STATUS) do
        if value==status then details.pathStatus=name;break end
    end
    if status~=nearby.FIND_PATH_STATUS.Success then return false,'path-status-'..details.pathStatus,details end
    if not path or #path==0 then return false,'path-empty',details end
    details.pathEndGap=(path[#path]-pos):length()
    if details.pathEndGap>cfg.pathEndTolerance then return false,'path-end-gap',details end
    local _,height=M.bounds(actor)
    -- Navigation paths can be stale around moving physical doors. Check actual
    -- path segments too; no loading-door or closed-door shortcut.
    local previous=actor.position+Z*(height/2)
    for index,point in ipairs(path) do
        local nextPoint=point+Z*(height/2)
        if not M.clearSegment(actor,previous,nextPoint) then
            details.blockedSegment=index
            return false,'path-segment-obstructed',details
        end
        previous=nextPoint
    end
    return true
end
-- Shared final gate for non-phasing directed movement, including Mystic Dodge.
function M.directed(actor,pos,options)
    local safe,reason=M.safe(actor,pos)
    if not safe then return nil,reason end
    local _,height=M.bounds(actor)
    local z=Z*(height/2)
    if not M.clearSegment(actor,actor.position+z,safe+z) then return nil,'obstructed' end
    if not options or options.requirePath ~= false then
        local reachable,pathReason,details=M.reachable(actor,safe)
        if not reachable then return nil,'unreachable-'..pathReason,details end
    end
    return safe,'visible-navmesh'
end
return M
