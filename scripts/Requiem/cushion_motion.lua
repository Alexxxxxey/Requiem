-- Geometry/admission helper for the shared chair owner, not another furniture owner.
local util=require('openmw.util')
local cfg=require('scripts.Requiem.balance_config').chairs.cushions
local M={}
function M.upright(chair)
    return (chair.rotation*util.vector3(0,0,1)).z>=math.cos(math.rad(cfg.maxTiltDegrees))
end
local function inside(row,x,y)
    return row.round and (x/row.halfX)^2+(y/row.halfY)^2<=1
        or not row.round and math.abs(x)<=row.halfX and math.abs(y)<=row.halfY
end
function M.clear(chair,row,fit,nearby,shift)
    if not M.upright(chair) then return false end
    local origin=chair.position
    local yaw=chair.rotation:getYaw()
    local rot,inv=util.transform.rotateZ(yaw),util.transform.rotateZ(-yaw)
    local scale=chair.scale
    local base=origin.z+row[3]*scale
    local top=fit.seat.z+(shift and shift.z or 0)
    local mask=nearby.COLLISION_TYPE.World+nearby.COLLISION_TYPE.Door+nearby.COLLISION_TYPE.VisualOnly
    -- Loose items can have no collision, and a small ring can fall between
    -- surface rays. Check their world bounds against the entire pad footprint.
    local function occupied(object)
        if object==chair or object.id==fit.actorId or not object.enabled or not object:isValid() then return false end
        local box=object:getBoundingBox()
        local p=inv*(box.center-origin)
        local c,s=math.abs(math.cos(yaw)),math.abs(math.sin(yaw))
        local hx,hy=c*box.halfSize.x+s*box.halfSize.y,s*box.halfSize.x+c*box.halfSize.y
        local x=math.max(0,math.abs(p.x)-hx)/scale
        local y=math.max(0,math.abs(p.y)-hy)/scale
        return inside(row,x,y) and box.center.z+box.halfSize.z>base+cfg.topMargin
            and box.center.z-box.halfSize.z<top+cfg.clearHeight*fit.height
    end
    for _,list in ipairs({nearby.items,nearby.actors}) do
        for _,object in ipairs(list) do if occupied(object) then return false end end
    end
    local nx,ny=math.ceil(2*row.halfX*scale/cfg.probeSpacing),math.ceil(2*row.halfY*scale/cfg.probeSpacing)
    for ix=0,nx do for iy=0,ny do
        local x,y=row.halfX*(2*ix/nx-1),row.halfY*(2*iy/ny-1)
        if inside(row,x,y) then
            local p=origin+rot*util.vector3(x*scale,y*scale,0)
            local ray=nearby.castRay(util.vector3(p.x,p.y,top+cfg.clearHeight*fit.height),
                util.vector3(p.x,p.y,base+cfg.topMargin),{collisionType=mask})
            if ray.hit and ray.hitObject~=chair then return false end
        end
    end end
    -- A tall side wall has no top in that band. Sweep across its faces too.
    for _,height in ipairs(cfg.sideProbeHeights) do
        local a=util.vector3(origin.x,origin.y,top+height*fit.height)
        for _,point in ipairs({{-1,0},{1,0},{0,-1},{0,1},{-.7,-.7},{-.7,.7},{.7,-.7},{.7,.7}}) do
            local b=a+rot*util.vector3(point[1]*row.halfX*scale,point[2]*row.halfY*scale,0)
            local options={ignore=chair,collisionType=mask}
            if nearby.castRay(a,b,options).hit or nearby.castRay(b,a,options).hit then return false end
        end
    end
    -- The centre and four corners must be supported, rather than suspended
    -- from a wall or balanced across a gap. Ignore the pad itself.
    local options={ignore=chair,collisionType=nearby.COLLISION_TYPE.World+nearby.COLLISION_TYPE.Door+nearby.COLLISION_TYPE.HeightMap}
    for _,point in ipairs({{0,0},{-1,-1},{-1,1},{1,-1},{1,1}}) do
        local p=origin+rot*util.vector3(point[1]*row.halfX*scale*cfg.supportInset,
            point[2]*row.halfY*scale*cfg.supportInset,0)
        local ray=nearby.castRay(util.vector3(p.x,p.y,base+cfg.supportTolerance),
            util.vector3(p.x,p.y,base-cfg.supportTolerance),options)
        if not ray.hit then return false end
    end
    return true
end
return M
