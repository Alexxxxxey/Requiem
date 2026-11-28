-- PLAYER, onFrame only. Input/payment/cooldown remain owned by movement.lua.
local util=require('openmw.util')
local nearby=require('openmw.nearby')
local safety=require('scripts.Requiem.teleport_safety')
local balance=require('scripts.Requiem.balance_config')
local cfg=balance.movement.dodge
local common=balance.spatialTeleport
return function(actor,forward,side,distance)
    local direction=actor.rotation*util.vector3(side,forward,0)
    direction=util.vector3(direction.x,direction.y,0):normalize()
    local radius,height=safety.bounds(actor)
    local z=util.vector3(0,0,height/2)
    local ray=safety.ray(actor,actor.position+z,actor.position+z+direction*distance)
    if not ray then return nil,'no-ray' end
    if ray.hit then distance=math.min(distance,(ray.hitPos-actor.position-z):length()-radius) end
    if distance<cfg.mysticDodgeMinDistance then return nil,'too-close' end
    local desired=actor.position+direction*distance
    local options=safety.navOptions(actor)
    options.searchAreaHalfExtents=util.vector3(common.randomSearchHorizontal,common.randomSearchHorizontal,common.randomSearchVertical)
    local point=nearby.findNearestNavMeshPosition(desired,options)
    if not point then return nil,'no-walk-navmesh' end
    local delta=point-actor.position
    if delta:dot(direction)>distance+common.probeEpsilon
        or delta:length()>distance+common.localFitVerticalTolerance
        or delta:dot(direction)<cfg.mysticDodgeMinDistance then return nil,'navmesh-out-of-range' end
    return safety.directed(actor,point)
end
