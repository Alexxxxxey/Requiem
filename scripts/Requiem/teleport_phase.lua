-- One nearby obstacle, followed immediately by safe standing space.
local util=require('openmw.util')
local safety=require('scripts.Requiem.teleport_safety')
local config=require('scripts.Requiem.balance_config')
local cfg=config.aimedTeleport.phase
local common=config.spatialTeleport
local M={}
function M.resolve(actor,direction)
    local radius,height=safety.bounds(actor)
    if math.abs(direction.z)>cfg.maxVerticalAim then return nil,'not-wall-aim' end
    local from=actor.position+util.vector3(0,0,height*cfg.rayHeightRatio)
    local hit=safety.ray(actor,from,from+direction*cfg.maxWallApproachDistance)
    if not hit or not hit.hit then return nil,'wall-too-far' end
    if safety.loadingDoor(hit) then return nil,'loading-door',true end
    if not hit.hitNormal or math.abs(hit.hitNormal.z)>cfg.maxWallNormalZ then return nil,'not-wall' end
    local entry=hit.hitPos
    local distance=(entry-from):length()
    local epsilon=common.probeEpsilon
    local inside=entry+direction*epsilon
    local exitHit=safety.ray(actor,inside,entry+direction*(cfg.maxPhaseThickness+epsilon))
    if not exitHit then return nil,'query-failed' end
    local function landing(exit,thickness)
        local desired=exit+direction*(radius+cfg.landingOffset)
        -- Do not cross another surface between the accepted exit and landing.
        if not safety.clearSegment(actor,exit+direction*epsilon,desired) then return nil,'second-obstacle' end
        desired=util.vector3(desired.x,desired.y,actor.position.z)
        local point,reason=safety.safe(actor,desired)
        if not point then return nil,reason end
        local chest=point+util.vector3(0,0,height*cfg.rayHeightRatio)
        if not safety.clearSegment(actor,exit+direction*epsilon,chest) then return nil,'second-obstacle' end
        return point,'phase',false,{distance=distance,thickness=thickness}
    end
    -- A zero-thickness collision sheet can have no far face. Try the immediate
    -- far side only when no intervening surface lies before that landing.
    local immediate=entry+direction*(radius+cfg.landingOffset)
    if not exitHit.hit or (exitHit.hitPos-entry):length()>(immediate-entry):length() then
        local p,reason,blocked,details=landing(entry,0)
        if p then return p,reason,blocked,details end
    end
    if not exitHit.hit or not exitHit.hitPos then return nil,'wall-too-thick' end
    if safety.loadingDoor(exitHit) then return nil,'loading-door',true end
    local thickness=(exitHit.hitPos-entry):length()
    if thickness>cfg.maxPhaseThickness then return nil,'wall-too-thick' end
    -- Separate objects cannot be treated as the front/back of one wall.
    if hit.hitObject~=exitHit.hitObject then return nil,'second-obstacle' end
    local back=safety.ray(actor,exitHit.hitPos+direction*epsilon,inside)
    if not back or not back.hit or (back.hitPos-exitHit.hitPos):length()>epsilon*2 then return nil,'no-exit-surface' end
    return landing(exitHit.hitPos,thickness)
end
return M
