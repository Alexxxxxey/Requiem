-- Read-only water-entry prediction for the existing jump presentation owner.
-- No movement, input, gravity, damage or resource writes.
local nearby=require('openmw.nearby')
local util=require('openmw.util')
local swimDepth=require('scripts.Requiem.swim_depth')
local M={}

local function finite(n) return type(n)=='number' and n==n and math.abs(n)<math.huge end

function M.highestSwimmableFloor(actor,cfg)
    return actor.cell.waterLevel-swimDepth(actor)-cfg.standingFloorOffset
end

function M.predict(actor, velocity, cfg, gravity, active)
    local cell,p=actor.cell,actor.position
    if not cell or not cell.hasWater or not velocity then return nil,'no-water-or-motion' end
    local water=cell.waterLevel
    if not finite(water) or not finite(gravity) or gravity<=0 then return nil,'invalid-water-or-gravity' end
    for _,n in ipairs({velocity.x,velocity.y,velocity.z,p.x,p.y,p.z})do
        if not finite(n)then return nil,'invalid-motion' end
    end
    if active and p.z<=water+cfg.surfaceEpsilon then
        return {position=util.vector3(p.x,p.y,water),seconds=0,atSurface=true}
    end
    if p.z<=water then return nil,'underwater' end
    if not active and velocity.x^2+velocity.y^2<cfg.minimumHorizontalSpeed^2 then return nil,'slow-horizontal' end
    local t=(velocity.z+math.sqrt(velocity.z^2+2*gravity*(p.z-water)))/gravity
    if not finite(t) or t<=0 or t>cfg.maximumPredictionSeconds then return nil,'air-time' end
    local x,y=p.x+velocity.x*t,p.y+velocity.y*t
    local function ray(a,b,mask)
        local ok,hit=pcall(nearby.castRay,a,b,{ignore=actor.object,collisionType=mask})
        if not ok or not hit then return nil end
        return hit
    end
    local solid=nearby.COLLISION_TYPE.Default
    local bottomLimit=M.highestSwimmableFloor(actor,cfg)
    -- The feet must be able to pass below the swim line before grounding.
    -- Cast slightly past the limit so a floor exactly at it is detectable.
    for _,offset in ipairs({{0,0},{1,0},{-1,0},{0,1},{0,-1}})do
        local px,py=x+offset[1]*cfg.footprintRadius,y+offset[2]*cfg.footprintRadius
        local top=util.vector3(px,py,water+cfg.surfaceProbeHeight)
        local surface=ray(top,util.vector3(px,py,water-cfg.surfaceEpsilon),nearby.COLLISION_TYPE.Water)
        if not surface or not surface.hit or not surface.hitPos
            or math.abs(surface.hitPos.z-water)>cfg.surfaceEpsilon then return nil,'no-surface' end
        local depth=ray(top,util.vector3(px,py,bottomLimit-cfg.surfaceEpsilon),solid)
        if not depth or (depth.hit and not depth.hitPos) then return nil,'depth-query' end
        if depth.hit and depth.hitPos.z>=bottomLimit then return nil,'shallow-or-covered' end
    end
    -- Check the observed ballistic arc for a cliff face, bridge or other
    -- obstacle before the water. Actor physics still owns the real trajectory.
    local previous=p+util.vector3(0,0,cfg.pathHeightOffset)
    for i=1,cfg.pathSegments do
        local s=t*i/cfg.pathSegments
        local point=util.vector3(p.x+velocity.x*s,p.y+velocity.y*s,
            p.z+velocity.z*s-gravity*s*s/2+cfg.pathHeightOffset)
        local hit=ray(previous,point,solid)
        if not hit or hit.hit then return nil,hit and 'obstructed-arc' or 'arc-query' end
        previous=point
    end
    return {position=util.vector3(x,y,water),seconds=t}
end

return M
