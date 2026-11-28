-- Shared area geometry. Callers supply local ray/actor APIs; global consumers
-- can use the same bounds validation without importing a local-only module.
local types=require('openmw.types')
local util=require('openmw.util')
local M={}
local function finite(v)return type(v)=='number' and v==v and v>-math.huge and v<math.huge end
function M.finitePoint(point)
    local ok,value=pcall(function()return finite(point.x) and finite(point.y) and finite(point.z)end)
    return ok and value==true
end
function M.actorPoints(actor)
    local points={actor.position}
    local ok,box=pcall(function()return actor:getBoundingBox()end)
    if ok and box and box.center and box.halfSize then
        points={box.center,box.center+util.vector3(0,0,box.halfSize.z*.75),
            box.center-util.vector3(0,0,box.halfSize.z*.75)}
    end
    return points
end
function M.withinRadius(from,actor,radius)
    local extent=0
    local ok,box=pcall(function()return actor:getBoundingBox()end)
    if ok and box and box.halfSize then extent=box.halfSize:length() end
    return (actor.position-from):length()<=radius+extent
end
function M.pointBelongsToActor(point,actor,tolerance)
    local ok,box=pcall(function()return actor:getBoundingBox()end)
    if ok and box and box.center and box.halfSize then
        return (point-box.center):length()<=box.halfSize:length()+tolerance
    end
    return (point-actor.position):length()<=tolerance
end
function M.visiblePoint(from,actor,options)
    local best,bestDistance
    for _,point in ipairs(M.actorPoints(actor)) do
        local distance=(point-from):length()
        if not bestDistance or distance<bestDistance then
            local ray=distance>.01 and options.castRay(from,point,{collisionType=options.collisionType})
            if not ray or not ray.hit
                or (ray.hitPos-point):length()<options.endpointTolerance then
                best,bestDistance=point,distance
            end
        end
    end
    return best,bestDistance
end
function M.collect(options)
    assert(M.finitePoint(options.center) and finite(options.radius) and options.radius>0,
        'Invalid area geometry')
    assert(type(options.castRay)=='function' and finite(options.collisionType)
        and finite(options.endpointTolerance) and options.endpointTolerance>=0,
        'Area visibility API unavailable')
    local result,seen={},{}
    for _,actor in ipairs(options.actors) do
        local key=actor and tostring(actor.id)
        local caster=options.caster
        if key and not seen[key] and actor:isValid() and types.Actor.objectIsInstance(actor)
            and not types.Actor.isDead(actor) and actor~=caster
            and key~=tostring(caster.id) and caster.cell and caster.cell:isInSameSpace(actor)
            and M.withinRadius(options.center,actor,options.radius)
            and (not options.eligible or options.eligible(actor)) then
            local point,distance=M.visiblePoint(options.center,actor,options)
            if point and distance<=options.radius then
                seen[key]=true;result[#result+1]={target=actor,point=point}
            end
        end
    end
    return result
end
return M
