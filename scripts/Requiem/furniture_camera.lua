local core=require('openmw.core')
local I=require('openmw.interfaces')
local camera=require('openmw.camera')
local input=require('openmw.input')
local nearby=require('openmw.nearby')
local util=require('openmw.util')
local cfg=require('scripts.Requiem.balance_config').nightRest
local scenery=nearby.COLLISION_TYPE.World+nearby.COLLISION_TYPE.Door

return function(scene,target,rotation,side,dt,allowOrbit,cameraOffset)
    if not cameraOffset then
        local widest=-1
        for _,eye in ipairs(cfg.cameraEyes) do
            local delta=rotation*util.vector3(eye[1],side*eye[2],eye[3])
            local hit=nearby.castRay(target,target+delta,{collisionType=scenery,radius=cfg.cameraClearance})
            local distance=hit.hit and (hit.hitPos-target):length()-cfg.cameraClearance or delta:length()
            if distance>widest then
                cameraOffset,widest=delta*(math.max(1,distance)/delta:length()),distance
                scene.orbitRadius=delta:length()
            end
            if not hit.hit and distance>=cfg.cameraMinDistance then break end
        end
    end
    local best=cameraOffset
    if allowOrbit and not I.UI.getMode() and not core.isWorldPaused() then
        if not scene.orbit then
            scene.orbit={yaw=math.atan2(best.x,best.y),pitch=math.atan2(best.z,math.sqrt(best.x*best.x+best.y*best.y)),
                distance=scene.orbitRadius}
        end
        local orbit=scene.orbit
        local function stick(axis)
            local v=input.getAxisValue(axis)
            return math.abs(v)>cfg.orbitDeadZone and v or 0
        end
        orbit.yaw=util.normalizeAngle(orbit.yaw+math.rad(input.getMouseMoveX()*cfg.orbitMouseDegrees
            +stick(input.CONTROLLER_AXIS.LookLeftRight)*cfg.orbitStickDegrees*dt))
        orbit.pitch=util.clamp(orbit.pitch+math.rad(input.getMouseMoveY()*cfg.orbitMouseDegrees
            +stick(input.CONTROLLER_AXIS.LookUpDown)*cfg.orbitStickDegrees*dt),
            math.rad(cfg.orbitMinPitch),math.rad(cfg.orbitMaxPitch))
    end
    if scene.orbit then
        local orbit=scene.orbit
        local horizontal=math.cos(orbit.pitch)
        local dir=util.vector3(horizontal*math.sin(orbit.yaw),horizontal*math.cos(orbit.yaw),math.sin(orbit.pitch))
        local hit=nearby.castRay(target,target+dir*orbit.distance,{collisionType=scenery,radius=cfg.cameraClearance})
        local length=hit.hit and math.max(1,(hit.hitPos-target):length()-cfg.cameraClearance) or orbit.distance
        best=dir*length
    end
    camera.setStaticPosition(target+best)
    camera.setYaw(math.atan2(-best.x,-best.y))
    camera.setPitch(math.atan2(best.z,math.sqrt(best.x*best.x+best.y*best.y)))
    camera.setRoll(0)
    camera.setExtraYaw(0); camera.setExtraPitch(0); camera.setExtraRoll(0)
    camera.setProjectionOffset(util.vector2(0,0))
    return cameraOffset
end
