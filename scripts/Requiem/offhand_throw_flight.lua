-- Flight-only correction for original thrown models whose sharp end is -Y.
-- Unmapped models keep SFP's existing orientation, including unknown mod items.
local M={}
local function modelKey(model)
    if type(model)~='string' then return '' end
    return (model:gsub('\\','/'):lower():gsub('^meshes/',''))
end
function M.rotation(direction,model,yawDegrees)
    local degrees=yawDegrees and yawDegrees[modelKey(model)] or 0
    if not degrees or degrees==0 then return nil end
    -- Keep the public SFP +Y-facing basis, then turn the MODEL in that local
    -- frame. Prepending a world turn would reverse yaw without reversing pitch.
    local util=require('openmw.util')
    local dir=direction:normalize()
    local yaw=math.atan2(dir.x,dir.y)
    local pitch=math.asin(math.max(-1,math.min(1,dir.z)))
    return util.transform.rotateZ(yaw)*util.transform.rotateX(-pitch)
        *util.transform.rotateZ(math.rad(degrees))
end
return M
