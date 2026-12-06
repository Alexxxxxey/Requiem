---@omw-context player
local core=require('openmw.core')
local camera=require('openmw.camera')
local nearby=require('openmw.nearby')
local ui=require('openmw.ui')
local util=require('openmw.util')
local self=require('openmw.self')
local types=require('openmw.types')
local I=require('openmw.interfaces')
local view=require('scripts.RequiemHUD.hud_view')
-- Discovery keeps pending requests. Only confirmed attackers need a frame update.
local candidates,attackers={},{}
local M={}
local obstacles=util.bitOr(nearby.COLLISION_TYPE.World,nearby.COLLISION_TYPE.Door,nearby.COLLISION_TYPE.HeightMap)

local nextScan,requestId=0,0

function M.changed(data)
    local actor=data.actor
    if not actor or not actor:isValid() then return end
    local id=actor.id
    local entry=candidates[id]
    if not entry or entry.requestId~=data.requestId then return end
    if data.attacking then
        entry.expires=core.getRealTime()+1
        attackers[id]=entry
    elseif attackers[id] then
        attackers[id]=nil
        view.enemy(id,nil)
    end
end

function M.reset()
    for id in pairs(attackers) do view.enemy(id,nil) end
    candidates,attackers={},{}
    nextScan=0
end

local function available(actor)
    return actor:isValid() and actor.enabled and actor.cell and self.cell:isInSameSpace(actor)
        and not types.Actor.isDead(actor)
end

local function scan(eye,forward,now)
    nextScan=now+.3
    requestId=requestId+1
    local current={}
    for _,actor in ipairs(nearby.actors) do
        if actor~=self.object and available(actor) and (actor.position-eye):dot(forward)>0 then
            local id=actor.id
            local entry=candidates[id] or {actor=actor,checkAt=0}
            entry.requestId=requestId
            current[id]=entry
            actor:sendEvent('RequiemActorInspectRequest',{
                requester=self.object,requestId=requestId,combatTargetOnly=true})
        end
    end
    for id in pairs(attackers) do
        if not current[id] then
            attackers[id]=nil
            view.enemy(id,nil)
        end
    end
    candidates=current
end

local function headPosition(entry)
    local actor=entry.actor
    local feet=actor.position
    if not entry.height or entry.scale~=actor.scale then
        local box=actor:getBoundingBox()
        local top=box.center.z+box.halfSize.z-feet.z
        -- A raised weapon changes the visual bounds. Measure the body's collider
        -- once. Outside, pathfinding bounds use one common height for all actors.
        local above=feet+util.vector3(0,0,math.max(1,top,box.halfSize.z*2)+32)
        local hit=nearby.castRay(above,feet,{collisionType=nearby.COLLISION_TYPE.Actor})
        entry.height=top
        if hit.hitObject==actor and hit.hitPos.z>feet.z then
            entry.height=hit.hitPos.z-feet.z
        end
        entry.scale=actor.scale
    end
    return feet+util.vector3(0,0,entry.height)
end

local function show(entry,size,screen,eye,forward,now)
    local actor=entry.actor
    local head=headPosition(entry)
    if (head-eye):dot(forward)<=0 then return false end
    local p=camera.worldToViewportVector(head)
    if p.x<0 or p.x>screen.x or p.y<0 or p.y>screen.y then return false end
    if now>=entry.checkAt then
        entry.checkAt=now+.10
        entry.clear=not nearby.castRay(eye,head,{collisionType=obstacles}).hit
        if entry.clear then
            local distance=(actor.position-self.position):length()
            -- Subpixel movement around a rounding boundary can alternate bar widths.
            if not entry.distance or math.abs(distance-entry.distance)>=8 then
                entry.distance=distance
            end
            local health=types.Actor.stats.dynamic.health(actor)
            entry.current=health.current
            entry.maximum=health.base+health.modifier
            entry.name=I.RequiemActorIdentity.name(actor)
        end
    end
    if not entry.clear then return false end
    view.enemy(actor.id,util.vector2(math.floor(p.x/screen.x*size.x+.5),
        math.floor(p.y/screen.y*size.y+.5)),entry.name,entry.current,entry.maximum,
        entry.distance,size)
    return true
end

function M.frame(size)
    local now=core.getRealTime()
    if now<nextScan and not next(attackers) then return end
    local screen=ui.screenSize()
    if screen.x<=0 or screen.y<=0 then return end
    local eye=camera.getPosition()
    local forward=camera.viewportToWorldVector(util.vector2(.5,.5))
    if now>=nextScan then scan(eye,forward,now) end
    for id,entry in pairs(attackers) do
        local actor=entry.actor
        if not available(actor) then
            candidates[id]=nil
            attackers[id]=nil
            view.enemy(id,nil)
        elseif now>=entry.expires then
            attackers[id]=nil
            view.enemy(id,nil)
        elseif not show(entry,size,screen,eye,forward,now) then
            view.enemy(id,nil)
        end
    end
end
return M
