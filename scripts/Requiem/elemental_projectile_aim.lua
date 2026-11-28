---@omw-context player npc creature
-- Shared casting-hand emission and reticle/actor aim; staff-tip aim stays separate.
local hasCamera, camera = pcall(require,'openmw.camera')
local nearby = require('openmw.nearby')
local self = require('openmw.self')
local types = require('openmw.types')
local util = require('openmw.util')
local balance = require('scripts.Requiem.balance_config')
local muzzle = require('scripts.Requiem.casting_muzzle')
local cfg = balance.destructionStreams
local M = {}

function M.resolveCentered()
    local native = balance.magicCasting.projectiles
    local height = native.originFallbackHeight
    local ok, bounds = pcall(function() return self:getBoundingBox() end)
    if ok and bounds then height = bounds.halfSize.z * 2 * native.originHeightRatio end
    return self.position + util.vector3(0, 0, height),
        (self.rotation * util.vector3(0, 1, 0)):normalize()
end

local function firstPerson()
    return hasCamera and camera.getMode() == camera.MODE.FirstPerson
end
local function view()
    -- Use one rendered view matrix for every axis; prepared camera offsets can
    -- make getPosition()/viewportToWorldVector disagree with the visible reticle.
    local transform=camera.getViewTransform():inverse()
    local eye=transform*util.vector3(0,0,0)
    return eye,(transform*util.vector3(0,0,-1)-eye):normalize(),
        (transform*util.vector3(1,0,0)-eye):normalize(),
        (transform*util.vector3(0,1,0)-eye):normalize()
end

local function launchPoint(fp,profile,empowered)
    local offset,anchor,horizontal,vertical=muzzle.localPoint(fp,profile,empowered)
    local facing=self.rotation*util.vector3(0,1,0)
    local flat=util.vector3(facing.x,facing.y,0)
    if flat:length()<.000001 then
        local axis=self.rotation*util.vector3(1,0,0)
        flat=util.vector3(-axis.y,axis.x,0)
    end
    flat=flat:normalize()
    local right=util.vector3(flat.y,-flat.x,0)
    local function actorSpace(v)return right*v.x+flat*v.y+util.vector3(0,0,v.z)end
    if fp then
        local eye,forward=view()
        -- Only non-humanoid/custom creature rigs use the existing centre.
        if not offset then return M.resolveCentered() end
        local tracked=type(camera.getTrackedPosition)=='function' and camera.getTrackedPosition() or eye
        return tracked+actorSpace(offset),forward,eye
    end
    local centered,forward=M.resolveCentered()
    if not offset then return centered,forward,centered end
    local shoulder=self.position+actorSpace(util.vector3(anchor.x*horizontal,anchor.y*horizontal,anchor.z*vertical))
    return shoulder+actorSpace(offset),forward,shoulder
end

local function options(surfaceLight)
    local result={ignore=self.object}
    if surfaceLight then result.collisionType=nearby.COLLISION_TYPE.Default+nearby.COLLISION_TYPE.Water end
    return result
end
local function channelContact(ray)
    local actor=ray.hitObject
    if ray.hit and actor and actor:isValid() and types.Actor.objectIsInstance(actor)
        and actor~=self.object then
        return {hit=true,hitObject=actor,hitPos=ray.hitPos,offset=util.vector3(0,0,0)}
    end
end
local function launchContact(safety,origin,ray)
    local contact=channelContact(ray)
    if contact then
        -- An actor touching the hands is a collision, not a failed launch.
        -- If a wall follows it before the palm, stop after that contact so a
        -- piercing stream cannot continue from a hand pushed through cover.
        local c=nearby.COLLISION_TYPE
        local solid=c.World+c.Door+c.HeightMap
        contact.stop=nearby.castRay(safety,origin,{ignore=self.object,collisionType=solid}).hit
    end
    return contact
end
local function overlapContact(safety,origin,forward)
    -- Convex raycasts can miss an actor when BOTH launch/reticle rays start
    -- inside it (large creatures at melee distance). Bounds only shortlist:
    -- two opposed native rays must confirm containment in the real collider.
    local function contains(box,p)
        local d=p-box.center;local h=box.halfSize
        return math.abs(d.x)<=h.x and math.abs(d.y)<=h.y and math.abs(d.z)<=h.z
    end
    for _,actor in ipairs(nearby.actors or {})do
        if actor~=self.object and actor:isValid() and types.Actor.objectIsInstance(actor)
            and not types.Actor.isDead(actor) and self.cell and self.cell:isInSameSpace(actor) then
            local ok,box=pcall(actor.getBoundingBox,actor)
            if ok and box and (box.center-safety):dot(forward)>=0 then
                local point=contains(box,origin) and origin or contains(box,safety) and safety
                if point then
                    local ignored={self.object}
                    for _,other in ipairs(nearby.actors)do if other~=actor then ignored[#ignored+1]=other end end
                    local opts={ignore=ignored,collisionType=nearby.COLLISION_TYPE.Actor}
                    local outside=point+forward*(box.halfSize:length()*2+cfg.ownedDelivery.rayAdvance)
                    local entry=nearby.castRay(outside,point,opts)
                    if entry.hitObject==actor and not nearby.castRay(point,outside,opts).hit then
                        return {hit=true,hitObject=actor,hitPos=point,offset=util.vector3(0,0,0)}
                    end
                end
            end
        end
    end
end
local function resolveAim(maxDistance,fallbackDistance,profile,empowered,surfaceLight,channel)
    local fp=firstPerson()
    local origin,forward,safety=launchPoint(fp,profile,empowered)
    local opts=options(surfaceLight)
    local blocked=nearby.castRay(safety,origin,opts)
    local contact=channel and launchContact(safety,origin,blocked)
    if blocked.hit then
        -- Preserve Surface Light's existing near-wall application, while all
        -- other obstructed muzzles remain pre-launch failures/refundable.
        if surfaceLight and fp then return safety,forward end
        if not contact then return nil end
    end
    contact=contact or (channel and overlapContact(safety,origin,forward))
    local eye=fp and safety or M.resolveCentered()
    local target=eye+forward*maxDistance
    local hit=nearby.castRay(eye,target,opts)
    if hit.hit then target=hit.hitPos
    else target=eye+forward*(fallbackDistance or maxDistance) end
    local toward=target-origin
    if toward:length()<.001 or toward:dot(forward)<=0 then
        -- The reticle may hit an actor before the forward palm plane even
        -- when the eye-to-hand segment misses its collider. Keep forward aim
        -- and let the same paid transport consume this initial contact.
        contact=contact or (channel and channelContact(hit))
        if not contact then return nil end
        return origin,forward,contact
    end
    return origin,toward:normalize(),contact
end

function M.atTarget(target,profile,empowered)
    if not target or not target:isValid() or not self.cell or not self.cell:isInSameSpace(target) then return end
    local origin,forward,safety,contact
    if profile then
        origin,forward,safety=launchPoint(false,profile,empowered)
        local blocked=nearby.castRay(safety,origin,{ignore=self.object})
        contact=profile.type=='channel' and launchContact(safety,origin,blocked) or nil
        if blocked.hit and not contact then return end
        contact=contact or (profile.type=='channel' and overlapContact(safety,origin,forward))
    else origin=M.resolveCentered() end -- Touch geometry retains its centre.
    local point=require('scripts.Requiem.area_targets').actorPoints(target)[1]
    local delta=point-origin
    if delta:length()>.001 then
        return origin,contact and delta:dot(forward)<=0 and forward or delta:normalize(),point,contact
    elseif contact then return origin,forward,point,contact end
end

function M.resolveBolt(surfaceLight,profile,empowered)
    return resolveAim(balance.magicCasting.projectiles.muzzle.aimDistance,nil,profile,empowered,surfaceLight)
end
function M.resolve(maxAimFeet,fallbackAimFeet,profile,empowered)
    return resolveAim(maxAimFeet*balance.detectLife.unitsPerFoot,
        (fallbackAimFeet or maxAimFeet)*balance.detectLife.unitsPerFoot,profile,empowered,nil,true)
end
function M.resolveHitscan(maxAimFeet,profile,empowered)
    return M.resolve(maxAimFeet,nil,profile,empowered)
end

-- The prototype's staff is held in one frozen MIN-hit pose. Calibrate its
-- visible tip separately from spell hands. OpenMW has no public bone-position
-- getter, so these are explicit offsets, not a tracked weapon attachment.
function M.resolveStaff(maxAimFeet,profile)
    local offsets=(profile or balance.staffTest.stream).emissionOrigin
    if camera.getMode()~=camera.MODE.FirstPerson then
        local bounds=self:getBoundingBox()
        local shoulder=self.position+util.vector3(0,0,bounds.halfSize.z*2*cfg.originHeightRatio)
        local offset=offsets.thirdPerson
        local origin=shoulder+self.rotation*util.vector3(offset.right,offset.forward,-offset.down)
        if nearby.castRay(shoulder,origin,{ignore=self.object}).hit then return nil end
        return origin,(self.rotation*util.vector3(0,1,0)):normalize()
    end
    local transform=camera.getViewTransform():inverse()
    local eye=transform*util.vector3(0,0,0)
    local forward=(transform*util.vector3(0,0,-1)-eye):normalize()
    local right=(transform*util.vector3(1,0,0)-eye):normalize()
    local down=(eye-transform*util.vector3(0,1,0)):normalize()
    local offset=offsets.firstPerson
    local origin=eye+forward*offset.forward+right*offset.right+down*offset.down
    if nearby.castRay(eye,origin,{ignore=self.object}).hit then return nil end
    local target=eye+forward*(maxAimFeet*balance.detectLife.unitsPerFoot)
    local ray=nearby.castRay(eye,target,{ignore=self.object})
    if ray.hit then target=ray.hitPos end
    local toward=target-origin
    -- A reticle hit between the camera and the staff cannot aim the stream
    -- backwards through the player. Keep the paid channel, but emit no segment.
    if toward:length()<0.001 or toward:dot(forward)<=0 then return nil end
    return origin,toward:normalize()
end

return M
