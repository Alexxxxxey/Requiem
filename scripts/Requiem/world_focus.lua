-- Read the optional engine's acknowledged interaction ray. Core remains usable
-- without the engine companion, Sun's Dusk or its SharedRay service.
local ui=require('openmw.ui')
local camera=require('openmw.camera')
local self=require('openmw.self')
local I=require('openmw.interfaces')
local nearby=require('openmw.nearby')
local util=require('openmw.util')
local range=require('scripts.Requiem.world_interaction_range')
local M={}
local installed
-- Match native activation's camera-to-hit distance minus the actual orbit
-- distance. Head height and preferred distance are not the orbit distance.
function M.cameraDistance()
    if camera.getMode()==camera.MODE.FirstPerson then return 0 end
    return math.max(0,camera.getThirdPersonDistance())
end
function M.viewportPoint()
    local ok,point=pcall(function()
        local owner=ui._requiemWorldTooltips
        if owner.selectionVersion==1 and camera.getMode()==camera.MODE.ThirdPerson
            and I.UI.getMode()==nil and I.UI.isHudVisible() then
            return owner.getSelectionPoint(self)
        end
    end)
    return ok and point or nil
end
function M.interactionDistance(point)
    return math.max(0,(point-camera.getPosition()):length()-M.cameraDistance())
end
function M.withinReach(point)
    return M.interactionDistance(point)<=range.limit()
end
function M.rayEndpoints(reach)
    reach=reach or range.limit()
    local from=camera.getPosition()
    local direction=camera.viewportToWorldVector(M.viewportPoint() or util.vector2(.5,.5)):normalize()
    return from,from+direction*(reach+M.cameraDistance())
end
function M.castRenderingRay(from,to,options)
    local point=M.viewportPoint()
    if point then to=from+camera.viewportToWorldVector(point):normalize()*(to-from):length()end
    return nearby.castRenderingRay(from,to,options)
end
function M.installSharedRay()
    local ok,capability=pcall(function()return ui._requiemWorldTooltips.selectionVersion end)
    local shared=I.SharedRay
    if ok and capability==1 and shared and shared.version==1 and shared.setRayType and installed~=shared then
        shared.setRayType(M.castRenderingRay)
        installed=shared
    end
end
return M
