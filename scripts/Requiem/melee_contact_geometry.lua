-- Shared physical-surface witness. Render bounds choose ray heights only;
-- neither visual dimensions nor navigator defaults grant melee reach.
local M={}

local function finite(value)
    return type(value)=='number' and value==value and math.abs(value)<math.huge
end
local function vectorFinite(value)
    local ok,result=pcall(function()
        return finite(value.x) and finite(value.y) and finite(value.z)
    end)
    return ok and result
end
local function reference(actor)
    local ok,object=pcall(function() return actor.object end)
    return ok and object or actor
end

function M.surfaceGap(nearby,source,target,from,to)
    if not vectorFinite(from) or not vectorFinite(to) then return nil,nil,'ray-error' end
    local sourceRef=reference(source)
    local okForward,forward=pcall(nearby.castRay,from,to,{ignore=sourceRef})
    if not okForward then return nil,nil,'ray-error' end
    if not forward or forward.hit~=true or forward.hitObject~=target or not forward.hitPos then
        return nil,nil,'target-surface'
    end
    if not vectorFinite(forward.hitPos) then return nil,nil,'ray-error' end
    local okReverse,reverse=pcall(nearby.castRay,to,from,{ignore=target})
    if not okReverse then return nil,nil,'ray-error' end
    if not reverse or reverse.hit~=true or reverse.hitObject~=sourceRef or not reverse.hitPos then
        return nil,nil,'source-surface'
    end
    if not vectorFinite(reverse.hitPos) then return nil,nil,'ray-error' end
    local x=forward.hitPos.x-reverse.hitPos.x
    local y=forward.hitPos.y-reverse.hitPos.y
    local z=forward.hitPos.z-reverse.hitPos.z
    local gap=math.sqrt(x*x+y*y+z*z)
    if not finite(gap) then return nil,nil,'ray-error' end
    return gap,forward.hitPos,nil,{sourceSurface=reverse.hitPos,targetSurface=forward.hitPos}
end

function M.creatureContact(nearby,source,target,point,util,cfg)
    if not cfg or cfg.contactGeometry~='surfaceGap' then return nil,'unsupported-geometry' end
    if not vectorFinite(point) then return nil,'target-point' end
    local ok,position,bottom,top=pcall(function()
        local at=source.position
        local box=source:getBoundingBox()
        if not vectorFinite(at) or not box or not vectorFinite(box.center)
            or not vectorFinite(box.halfSize) or box.halfSize.x<=0
            or box.halfSize.y<=0 or box.halfSize.z<=0 then return end
        return at,box.center.z-box.halfSize.z,box.center.z+box.halfSize.z
    end)
    if not ok or not position or not finite(bottom) or not finite(top) or top<=bottom then
        return nil,'source-bounds'
    end
    if type(cfg.contactHeightFractions)~='table' then return nil,'height-samples' end
    local best,reason=nil,'height-samples'
    for _,fraction in ipairs(cfg.contactHeightFractions) do
        if finite(fraction) and fraction>0 and fraction<1 then
            local height=bottom+(top-bottom)*fraction
            -- The supplied point is copied perception/contact evidence. Never
            -- read the target's current position, camera or first-person box.
            local from=util.vector3(position.x,position.y,height)
            local to=util.vector3(point.x,point.y,point.z+height-position.z)
            local gap,hitPos,failure,witness=M.surfaceGap(nearby,source,target,from,to)
            if gap then
                if not best or gap<best.gap then
                    best={gap=gap,hitPos=hitPos,sourceSurface=witness.sourceSurface,
                        targetSurface=witness.targetSurface}
                end
            else reason=failure end
        end
    end
    if best then return best end
    return nil,reason
end

return M
