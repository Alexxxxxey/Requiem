-- Straight-segment geometry for owned shots and SFP's finite motionPath adapter.
-- SFP owns collision and payloads for casts using the adapter.
local M={}
-- Trace the full straight segment, including frames long enough to cross a wall.
function M.traceStep(castRay, origin, direction, distance, options)
    local destination=origin+direction*distance
    local ray=castRay(origin,destination,options)
    return ray.hit and ray.hitPos or destination,ray
end
function M.validate(c)assert(c.speed>0 and c.range>0,'Invalid stream path')end
function M.create(c,initial)
    M.validate(c)
    local pos,dir,left=initial.position,initial.direction,c.range
    return {
        velocity=function()return dir*c.speed end,
        stepDuration=function(_,dt)return dt end,
        advance=function(_,dt)
            local distance=math.min(left,c.speed*dt)
            pos=pos+dir*distance;left=math.max(0,left-distance)
            return pos,dir*c.speed
        end,
        redirect=function(_,p,v)pos=p;dir=v:normalize()end,
        warp=function(_,p)pos=p end,
    }
end
return M
