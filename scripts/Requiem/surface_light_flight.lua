-- Attached only to a launched wisp. Its own cell supplies collision geometry.
local self=require('openmw.self')
local core=require('openmw.core')
local nearby=require('openmw.nearby')
local Actor=require('openmw.types').Actor
local util=require('openmw.util')
local motion=require('scripts.Requiem.light_wisp_motion')
local balance=require('scripts.Requiem.balance_config')
local path=require('scripts.Requiem.stream_path')
local light=balance.magic.alteration.spells.requiem_alt_light
local shot=balance.magic.alteration.spells.requiem_alt_light_target
local collision=nearby.COLLISION_TYPE.Default+nearby.COLLISION_TYPE.Water
local flight

local function update(dt)
    if not flight or dt<=0 then return end
    local target=flight.target
    if target then
        if not target:isValid() or not target.cell or Actor.isDead(target) then
            flight=nil
            return
        end
        -- GLOBAL transfers the lamp if the target travels through a door.
        if not self.cell:isInSameSpace(target) then return end
        local feet=target.position
        local box=target:getBoundingBox()
        local top=box.center.z+box.halfSize.z
        if not (top>feet.z and top<math.huge) then
            top=feet.z+Actor.getPathfindingAgentBounds(target).halfExtents.z*2
        end
        local head=util.vector3(feet.x,feet.y,top)
        local position=motion.position(flight.follow,head,target,dt)
        core.sendGlobalEvent('RequiemSurfaceLightPosition',{lamp=self.object,position=position,
            target=target,cellId=target.cell.id,offset=position-target.position})
        return
    end
    local caster=flight.caster
    local point,hit=path.traceStep(nearby.castRay,flight.position,flight.direction,(flight.speed or shot.speed)*dt,
        {collisionType=collision,ignore=caster and caster:isValid() and caster or nil})
    if hit.hit then
        -- The core stays just outside the face so the emitting side remains visible.
        local normal=hit.hitNormal or -flight.direction
        if normal:dot(flight.direction)>0 then normal=-normal end
        point=point+normal*light.orb.surfaceGap
        local object=hit.hitObject
        if object and object:isValid() and Actor.objectIsInstance(object) and not Actor.isDead(object) then
            target=object
        end
        flight=nil -- actor contact waits for the shared Ward/Mirror decision
    else
        flight.position=point
    end
    core.sendGlobalEvent('RequiemSurfaceLightPosition',{lamp=self.object,position=point,landed=hit.hit,
        target=target,cellId=self.cell.id,offset=target and point-target.position})
end

return {eventHandlers={RequiemSurfaceLightFollow=function(target) flight={target=target,follow={}} end},engineHandlers={
    onInit=function(data) flight=data end, onUpdate=update,
    onSave=function() return flight end, onLoad=function(saved) flight=saved end,
}}
