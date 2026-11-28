---@omw-context player
-- The race and inventory viewers both frame the actual equipped actor.
local camera = require('openmw.camera')
local I = require('openmw.interfaces')
local self = require('openmw.self')
local ui = require('openmw.ui')
local util = require('openmw.util')

local M = {}
local features = {'ModeControl','Zoom','StandingPreview','HeadBobbing','ThirdPersonOffsetControl'}

function M.lease(tag, active)
    local owner = I.Camera
    if not owner then return end
    for _, feature in ipairs(features) do
        local fn = owner[(active and 'disable' or 'enable')..feature]
        if fn then fn(tag) end
    end
end

function M.capture()
    local pos = camera.getPosition()
    local projection = camera.getProjectionOffset()
    return {projection={x=projection.x,y=projection.y},mode=camera.getMode(),position={x=pos.x,y=pos.y,z=pos.z},
        yaw=camera.getYaw(),pitch=camera.getPitch(),roll=camera.getRoll(),
        extraYaw=camera.getExtraYaw(),extraPitch=camera.getExtraPitch(),extraRoll=camera.getExtraRoll(),
        queuedMode=camera.getQueuedMode and camera.getQueuedMode()}
end

function M.restore(s)
    camera.setMode(s.mode,true)
    if s.mode==camera.MODE.Static then camera.setStaticPosition(util.vector3(s.position.x,s.position.y,s.position.z)) end
    camera.setYaw(s.yaw); camera.setPitch(s.pitch); camera.setRoll(s.roll)
    camera.setProjectionOffset(util.vector2(s.projection.x,s.projection.y))
    camera.setExtraYaw(s.extraYaw); camera.setExtraPitch(s.extraPitch); camera.setExtraRoll(s.extraRoll)
    if s.queuedMode then camera.setMode(s.queuedMode,false) end
end

local function bodyGeometry(cfg, standingSize)
    if standingSize and standingSize.z>1 then
        return self.position+util.vector3(0,0,standingSize.z),standingSize
    end
    local ok,box=pcall(function()return self:getBoundingBox()end)
    local fallback=tonumber(cfg.fallbackHeight) or 180
    local valid=ok and box and box.center and box.halfSize and box.halfSize.z>1
    local center=valid and box.center or self.position+util.vector3(0,0,fallback/2)
    return center,valid and box.halfSize or util.vector3(fallback*.2,fallback*.2,fallback/2)
end

function M.frame(screen, body, cfg, clearance, standingSize)
    camera.setMode(camera.MODE.Static,true)
    camera.setExtraYaw(0); camera.setExtraPitch(0); camera.setExtraRoll(0); camera.setRoll(0)
    local center,half=bodyGeometry(cfg,standingSize)
    -- Keep the camera level at the requested height. A vertical projection
    -- offset centres the full standing body without tipping the horizon.
    local lift=half.z*((cfg.eyeHeightFraction or .5)*2-1)
    local pivot=center+util.vector3(0,0,lift)
    if cfg.cropLowerFraction and cfg.cropLowerFraction>0 then
        local cut=half.z*cfg.cropLowerFraction
        center=center+util.vector3(0,0,cut)
        half=util.vector3(half.x,half.y,half.z-cut)
        lift=pivot.z-center.z
    end
    local tangent=math.tan(camera.getFieldOfView()/2)
    local aspect=screen.x/screen.y
    local forward=self.rotation:apply(util.vector3(0,1,0))
    local len=math.sqrt(forward.x*forward.x+forward.y*forward.y)
    if len<.001 then forward=util.vector3(0,1,0);len=1 end
    local angle=math.rad(tonumber(cfg.frontYawDegrees) or 0)
    local function candidate(offset)
        local a=angle+math.rad(offset)
        local front=util.vector3((forward.x*math.cos(a)-forward.y*math.sin(a))/len,
            (forward.x*math.sin(a)+forward.y*math.cos(a))/len,0)
        local depth=math.abs(front.x)*half.x+math.abs(front.y)*half.y
        local width=math.abs(front.y)*half.x+math.abs(front.x)*half.y
        local distance=(math.max(math.max(half.z,1)/(tangent*body.h/screen.y),
            math.max(width,1)/(tangent*aspect*body.w/screen.x))+depth)*(tonumber(cfg.framingMargin) or 1.12)
        local actual=clearance and clearance(pivot,front,distance) or distance
        return front,actual,actual/distance,depth
    end
    local front,distance,fit,depth=candidate(0)
    local yaw=cfg.frontYawDegrees or 0
    if cfg.minimumFit then
        -- A manual orbit stays on its continuous arc. Keep the current eye
        -- when the next step is obstructed; reversing the turn is immediate.
        if fit<cfg.minimumFit-.0001 then return end
    elseif fit<1 then
        for _,degrees in ipairs(cfg.searchAngles or {30,-30,60,-60,90,-90}) do
            local direction,available,fraction,extent=candidate(degrees)
            if fraction>fit then
                front,distance,fit,depth=direction,available,fraction,extent
                yaw=(cfg.frontYawDegrees or 0)+degrees
            end
            if fit>=1 then break end
        end
    end
    local position=pivot+front*distance
    local heading=math.atan2(-front.x,-front.y)
    -- The camera uses physical pixels. The window and its body region use the UI layer's scale.
    local physical=ui.screenSize()
    -- In cramped rooms the eye can be closer than the standing box's near
    -- face. Keep the lens shift within the intended framing in that case.
    local frameDepth=math.max(distance-depth,half.z/(tangent*body.h/screen.y),1)
    local projection=util.vector2(
        (body.x+body.w/2-screen.x/2)*physical.x/screen.x,
        (screen.y/2-body.y-body.h/2)*physical.y/screen.y
            +lift*physical.y/(2*tangent*math.max(cfg.pose and distance or frameDepth,1)))
    local pose=cfg.pose
    if pose then
        local blend=cfg.blend or 1
        if pose.position then
            local delta=(heading-pose.heading+math.pi)%(2*math.pi)-math.pi
            heading=pose.heading+delta*blend
            local old=pose.position-pivot
            local radius=math.sqrt(old.x*old.x+old.y*old.y)
            radius=radius+(distance-radius)*blend
            -- Interpolate around the actor, never through its torso when a
            -- long mouse drag requests the opposite side in one frame.
            position=util.vector3(pivot.x-math.sin(heading)*radius,pivot.y-math.cos(heading)*radius,
                pose.position.z+(position.z-pose.position.z)*blend)
            projection=pose.projection+(projection-pose.projection)*blend
        end
        pose.position,pose.projection,pose.heading=position,projection,heading
    end
    camera.setStaticPosition(position)
    camera.setYaw(heading);camera.setPitch(0)
    camera.setProjectionOffset(projection)
    return yaw%360,fit
end

return M
