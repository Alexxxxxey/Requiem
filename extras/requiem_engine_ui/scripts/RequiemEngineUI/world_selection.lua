-- Assisted third-person interaction. Choose a visible viewport ray; the engine
-- remains the sole activation/range/ownership authority. No synthetic Activate.
local core=require('openmw.core')
local ui=require('openmw.ui')
local camera=require('openmw.camera')
local nearby=require('openmw.nearby')
local types=require('openmw.types')
local self=require('openmw.self')
local I=require('openmw.interfaces')
local util=require('openmw.util')
local cfg=require('scripts.Requiem.balance_config').uiPresentation.worldSelection
local M={}
local point,selected,nextScan
local function api()
    local ok,value=pcall(function()
        local owner=ui._requiemWorldTooltips
        if owner.selectionVersion==1 then return owner end
    end)
    if ok then return value end
end
local function valid(o)
    return o and o~=self.object and o:isValid() and o.enabled~=false and (not o.count or o.count>0)
end
local function eligible(o)
    if not valid(o) then return false end
    if types.Item.objectIsInstance(o) and not types.Item.isCarriable(o) then return false end
    local record=o.type.record(o)
    return record and record.name and record.name~=''
end
function M.release()
    point,selected,nextScan=nil,nil,nil
    local owner=api()
    if owner then owner.setSelectionPoint(self,nil)end
end
local function active()
    return cfg and cfg.enabled and camera.getMode()==camera.MODE.ThirdPerson
        and I.UI.getMode()==nil and I.UI.isHudVisible() and not core.isWorldPaused()
        and types.Player.getControlSwitch(self,types.Player.CONTROL_SWITCH.Controls)
end
local function cast(screen,maxDistance)
    local from=camera.getPosition()
    local direction=camera.viewportToWorldVector(screen):normalize()
    return nearby.castRenderingRay(from,from+direction*maxDistance,{ignore=self})
end
local function near(ray,reach)
    return ray and ray.hitPos and (ray.hitPos-self.position):length()<=reach
end
local function scan()
    local reach=core.getGMST('iMaxActivateDist')
    local rayLength=reach+camera.getThirdPersonDistance()+cfg.rayMargin
    local center=util.vector2(.5,.5)
    local direct=cast(center,rayLength)
    if direct and eligible(direct.hitObject) and near(direct,reach)then
        selected=direct.hitObject;point=nil;return
    end
    local screen=ui.screenSize()
    local aspect=screen.x/screen.y
    local candidates,seen={},{}
    for _,name in ipairs({'items','containers','doors','activators','actors'})do
        for _,object in ipairs(nearby[name] or {})do
            if not seen[object] and eligible(object)
                and (object.position-self.position):length()<=reach+cfg.candidatePadding then
                seen[object]=true
                local box=object:getBoundingBox()
                for _,height in ipairs({0,cfg.sampleHeight,-cfg.sampleHeight})do
                    local position=box.center+util.vector3(0,0,box.halfSize.z*height)
                    local pixel=camera.worldToViewportVector(position)
                    local p={x=pixel.x/screen.x,y=pixel.y/screen.y,z=pixel.z}
                    local x,y=(p.x-.5)*aspect,p.y-.5
                    local radius=math.sqrt(x*x+y*y)
                    if p.z>0 and p.x>=0 and p.x<=1 and p.y>=0 and p.y<=1 and radius<=cfg.screenRadius then
                        local distance=(position-self.position):length()
                        local score=radius+cfg.distanceWeight*distance/reach
                            -(object==selected and cfg.stickyBonus or 0)
                        candidates[#candidates+1]={object=object,point=util.vector2(p.x,p.y),score=score}
                    end
                end
            end
        end
    end
    table.sort(candidates,function(a,b)
        if a.score==b.score then return tostring(a.object.id)<tostring(b.object.id)end
        return a.score<b.score
    end)
    for index=1,math.min(#candidates,cfg.maxCandidates)do
        local candidate=candidates[index]
        local ray=cast(candidate.point,rayLength)
        if ray and ray.hitObject==candidate.object and near(ray,reach)then
            selected=candidate.object;point=candidate.point;return
        end
    end
    point,selected=nil,nil
end
function M.update()
    local owner=api()
    if not owner then return end
    if not active()then M.release();return end
    local now=core.getRealTime()
    if selected and not valid(selected)then nextScan=nil end
    if not nextScan or now>=nextScan then scan();nextScan=now+cfg.scanSeconds end
    owner.setSelectionPoint(self,point)
end
return M
