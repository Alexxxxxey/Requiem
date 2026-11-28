---@omw-context player
local async = require('openmw.async')
local core = require('openmw.core')
local input = require('openmw.input')
local nearby = require('openmw.nearby')
local ui = require('openmw.ui')
local v2 = require('openmw.util').vector2
local self = require('openmw.self')
local Actor = require('openmw.types').Actor
local camera = require('scripts.Requiem.character_preview_camera')
local TAG = 'RequiemInventoryPreview'
local EDGE_LAYER = 'RequiemInventoryOrbit'
local EDGE_WIDTH, ORBIT_SPEED = 8, 65
local solid = nearby.COLLISION_TYPE
local rayOptions = {radius=4, collisionType=solid.World+solid.Door+solid.HeightMap+solid.Camera}

local function clearance(center, front, distance)
    local ray = nearby.castRay(center, center+front*distance, rayOptions)
    return ray.hit and math.max(1, math.min(distance,(ray.hitPos-center):length()-rayOptions.radius)) or distance
end

local function frame(screen, panel, standingSize, yaw, minimumFit)
    local body = {x=0,y=0,w=panel.x,h=screen.y}
    local function fit(rect) return math.min(rect.h,rect.w*2) end
    local function consider(x,y,w,h)
        local other = {x=x,y=y,w=w,h=h}
        if fit(other)>fit(body) then body=other end
    end
    consider(panel.x+panel.w,0,screen.x-panel.x-panel.w,screen.y)
    consider(0,0,screen.x,panel.y)
    consider(0,panel.y+panel.h,screen.x,screen.y-panel.y-panel.h)
    if fit(body)>1 then
        return camera.frame(screen,body,{eyeHeightFraction=.72,frontYawDegrees=yaw,minimumFit=minimumFit},clearance,standingSize)
    end
end

local M = {}
local snapshot, failed, previous, standingSize, lastTime
local strips, panelOwner, hoverOwner, direction, yaw, fit = {}, {}, nil, 0, 0, nil

-- Absolute cursor positions in 0.51 come from MyGUI events. The strips sit
-- behind Windows, leaving the inventory's buttons and resize grip in front.
-- The panel itself forwards events from its unused margin at a screen edge.
local function pointerEvents(active, owner, side)
    local function enter(d)
        if not active() then return end
        if direction~=d then lastTime=core.getRealTime() end
        hoverOwner,direction=owner,d
    end
    return {
        focusGain=side and async:callback(function() enter(side);return false end) or nil,
        mouseMove=async:callback(function(event)
            if event and event.position and previous then
                local x,y=event.position.x,event.position.y
                local d=0
                if y>=0 and y<previous.sy then
                    if x>=0 and x<EDGE_WIDTH then d=-1
                    elseif x>=previous.sx-EDGE_WIDTH and x<previous.sx then d=1 end
                end
                enter(d)
            end
            return false
        end),
        focusLoss=async:callback(function()
            if active() and hoverOwner==owner then hoverOwner,direction=nil,0 end
            return false
        end),
    }
end

function M.panelEvents(active) return pointerEvents(active,panelOwner) end

local function openStrips()
    if not ui.layers.indexOf(EDGE_LAYER) then ui.layers.insertBefore('Windows',EDGE_LAYER,{interactive=true}) end
    local session=strips
    local function active() return strips==session and snapshot~=nil end
    for i,side in ipairs({-1,1}) do
        local x=i-1
        strips[i]=ui.create{name=side<0 and 'inventoryOrbitLeft' or 'inventoryOrbitRight',
            layer=EDGE_LAYER,type=ui.TYPE.Widget,
            props={position=v2(0,0),relativePosition=v2(x,0),anchor=v2(x,0),
                size=v2(EDGE_WIDTH,0),relativeSize=v2(0,1)},
            events=pointerEvents(active,{},side)}
    end
end

function M.savedCamera() return snapshot end

function M.close(savedCamera)
    for _,strip in ipairs(strips) do strip:destroy() end
    strips,panelOwner,hoverOwner,direction,yaw,fit={},{},nil,0,0,nil
    local original = savedCamera or snapshot
    if original then
        local ok,err = pcall(camera.restore,original)
        camera.lease(TAG,false)
        if not ok then print('[Requiem:InventoryPreview] '..tostring(err)) end
    end
    snapshot,failed,previous,standingSize,lastTime = nil,false,nil,nil,nil
end

local function update(view)
    local screen,panel = view.bounds()
    if not screen then return end
    -- OpenMW sends dt=0 to player scripts while Interface pauses the game.
    -- Track real frame intervals even while the cursor is away from an edge.
    local now=core.getRealTime()
    local elapsed=math.min(.1,math.max(0,now-(lastTime or now)))
    lastTime=now
    local position,cell = self.position,self.cell
    local unchanged=previous and previous.sx==screen.x and previous.sy==screen.y and previous.x==panel.x
        and previous.y==panel.y and previous.w==panel.w and previous.h==panel.h
        and previous.cell==cell and (previous.position-position):length()<.01
    local step=0
    if direction~=0 and not input.isMouseButtonPressed(1) then
        step=direction*ORBIT_SPEED*elapsed
    end
    if unchanged and step==0 then return end
    panel.sx,panel.sy,panel.position,panel.cell=screen.x,screen.y,position,cell
    previous=panel
    if not snapshot then
        snapshot=camera.capture()
        camera.lease(TAG,true)
        -- The first-person mesh can still be active on the opening frame.
        -- The standing physics bounds also stay fixed when a hand raises a bottle.
        standingSize=Actor.getPathfindingAgentBounds(self).halfExtents
        openStrips()
    end
    local nextYaw,nextFit=frame(screen,panel,standingSize,yaw+step,unchanged and fit or nil)
    if nextYaw then yaw,fit=nextYaw,nextFit end
end

function M.update(view)
    if failed then return end
    local ok,err = pcall(update,view)
    if not ok then
        M.close()
        failed=true
        print('[Requiem:InventoryPreview] '..tostring(err))
    end
end

return M
