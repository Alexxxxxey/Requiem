-- Furniture space always points +X toward the pillow. Keep the actor's
-- animated stride in actor units while scaling the furniture itself.
local util = require('openmw.util')
local types = require('openmw.types')
local core = require('openmw.core')
local balance = require('scripts.Requiem.balance_config')
local cfg = balance.nightRest
local surfaces = require('scripts.Requiem.bed_surfaces')
local M = {}
local profiles = {}
local sharedReferences,directions,objectByFormId={},{},nil

function M.profile(bed)
    if not bed or not bed:isValid() or not bed.enabled then return nil end
    if not types.Activator.objectIsInstance(bed) then return nil end
    local cached=profiles[bed.recordId]
    if cached~=nil then return cached or nil end
    local model=types.Activator.record(bed).model:lower():gsub('\\','/'):gsub('^meshes/','')
    local row=surfaces[model]
    if not row then profiles[bed.recordId]=false;return nil end
    local profile={x=row[1],y=row[2],z=row[3],yaw=row[4],halfWidth=row[5],floor=row[6],
        kind=row[7],contact=row[8],outerWidth=row[9],pillow=row.pillow,upperZ=row.upperZ,fixedHead=row.fixedHead}
    profiles[bed.recordId]=profile
    return profile
end
M.playerBed = M.profile

-- Household admission and placed pillow direction do not change cached model geometry.
local function placedSetting(bed,settings,cache)
    if not bed or not bed.cell or not bed.cell.name then return end
    local cell=bed.cell.name:lower()
    local cached=cache[bed.id]
    if cached~=nil then return cached and cell==cached.cell and cached or nil end
    for index,row in pairs(settings) do
        if cell==row.cell then
            if not objectByFormId then
                local global,api=pcall(require,'openmw.world')
                if not global then api=require('openmw.nearby') end
                objectByFormId=api.getObjectByFormId
            end
            -- A FormId is an opaque lookup key, not the GameObject.id string.
            local placed=objectByFormId(core.getFormId('Morrowind.esm',index))
            if placed and placed:isValid() and placed.id==bed.id then
                cache[bed.id]=row
                return row
            end
        end
    end
    cache[bed.id]=false
end
function M.sharing(bed)
    return placedSetting(bed,cfg.sharedBeds,sharedReferences)
end
local function direction(bed)
    -- Integrated pillows and their model-space anchor already encode the
    -- placed head end. Old per-reference rotations still serve loose bedding.
    if M.profile(bed).fixedHead then return 0 end
    local setting=placedSetting(bed,cfg.bedDirections,directions)
    return setting and setting.yaw or 0
end
function M.capacity(bed)
    local p=M.profile(bed)
    return p and ((p.upperZ or M.sharing(bed)) and 2 or 1) or 0
end
function M.accepts(bed,actor,berth)
    berth=berth or 1
    if berth~=1 and (berth~=2 or M.capacity(bed)<2) then return false end
    local shared=M.sharing(bed)
    return not shared or actor.recordId==shared.occupants[berth]
end
function M.sides(bed,preferred,berth)
    if M.sharing(bed) then return {berth==2} end
    return {preferred,not preferred}
end
function M.slotKey(bed,berth)
    return berth==2 and bed.id..(M.sharing(bed) and '/partner' or '/upper') or bed.id
end
local function surfaceHeight(p,fit)
    return p.upperZ and fit and fit.berth==2 and p.upperZ or p.z
end
local function laneOffset(bed,north,fit)
    local shared=M.sharing(bed)
    if shared then north=fit and fit.berth==2 or false end
    local half=shared and cfg.sharedHalfWidth or cfg.singleHalfWidth
    return math.max(0,M.profile(bed).halfWidth*(bed.scale or 1)-half)*(north and 1 or -1)
end

function M.frame(bed)
    local yaw = M.profile(bed).yaw+direction(bed)
    return yaw == 0 and bed.rotation or bed.rotation * util.transform.rotateZ(math.rad(yaw))
end
-- OpenMW scales third-person skeletons vertically by race height and
-- horizontally by race weight. Collision coordinates stay in world units.
function M.actorScales(actor)
    local scale=actor and actor.scale or 1
    if actor and types.NPC and types.NPC.races then
        local record=types.NPC.record(actor)
        local race=types.NPC.races.records[record.race]
        if race then
            local sex=record.isMale and 'male' or 'female'
            return scale*race.height[sex],scale*race.weight[sex]
        end
    end
    return scale,scale
end
function M.actorHeight(actor)
    local height=M.actorScales(actor)
    return height
end
local function contactHeight(bed,p,fit)
    if fit and fit.contact~=nil then return fit.contact end
    if p and p.upperZ and fit and fit.berth==2 then return 0 end
    return p and p.contact*(bed.scale or 1) or 0
end
local function clipOffset(bed,p,height,fit,observedContact)
    local contact=observedContact or contactHeight(bed,p,fit)
    local step=p and p.pillow and contact<0 and cfg.pillowContactStepUnits or 5
    return math.max(-80,math.min(80,step*math.floor(-contact/height/step+.5)))
end
function M.pickSleepVariant(bed,fit)
    local p=bed and M.profile(bed)
    if not cfg.sleepVariantKinds[fit and fit.kind or p and p.kind or 'bed'] then return 1 end
    return cfg.sleepVariantChoices[math.random(#cfg.sleepVariantChoices)]
end
function M.group(north,bed,actor,fit,variant)
    local p=bed and M.profile(bed)
    local name='requiem'..(fit and fit.kind or p and p.kind or 'bed')..(north and 'north' or 'south')..cfg.sleepVariants[variant or 1]
    if p and p.pillow and cfg.sleepVariantKinds[fit and fit.kind or p.kind] then name=name..p.pillow end
    local offset=clipOffset(bed,p,M.actorHeight(actor),fit)
    if offset==0 then return name end
    return name..(offset>0 and 'up' or 'down')..math.abs(offset)
end
function M.surface(bed,north,fit)
    local p,scale=M.profile(bed),bed.scale or 1
    local lane=laneOffset(bed,north,fit)
    local offset=util.vector3(p.x*scale,p.y*scale,surfaceHeight(p,fit)*scale)
    local yaw=direction(bed)
    if yaw~=0 then offset=util.transform.rotateZ(math.rad(yaw))*offset end
    return bed.position + bed.rotation*offset
        + M.frame(bed)*util.vector3(0,lane,0)
end
function M.anchor(bed,north,fit)
    local p=M.profile(bed)
    return M.surface(bed,north,fit)+util.vector3(fit and fit.shiftX or 0,fit and fit.shiftY or 0,
        contactHeight(bed,p,fit))
end
function M.aisle(bed,north,fit)
    local p=M.profile(bed)
    local scale=bed.scale or 1
    local lane=math.abs(laneOffset(bed,north,fit))
    local distance=p.kind=='ground' and cfg.groundAisle or cfg.bedAisle
    distance=math.max(distance,p.outerWidth*scale-lane+cfg.aisleBodyClearance)
    distance=distance+(fit and fit.aisleOutset or 0)
    local along=fit and fit.aisleAlong or 0
    local shared=fit and fit.exiting and M.sharing(bed)
    if shared and shared.exitAlong then along=along+shared.exitAlong end
    local point=M.surface(bed,north,fit)+M.frame(bed)*util.vector3(along,north and distance or -distance,(p.floor-surfaceHeight(p,fit))*scale)
    return fit and fit.floorZ and util.vector3(point.x,point.y,fit.floorZ) or point
end
-- A hanging sling has no feet to mark the deck. A canopy's solid collision
-- can also leave the actor standing on the room floor below the visible bunk.
function M.fit(bed,north,actor,near,aisleAlong,aisleOutset,berth)
    local p=M.profile(bed)
    local selected={berth=berth,aisleAlong=aisleAlong,aisleOutset=aisleOutset}
    local surface,aisle=M.surface(bed,north,selected),M.aisle(bed,north,selected)
    local options={ignore=bed,collisionType=near.COLLISION_TYPE.World+near.COLLISION_TYPE.HeightMap+near.COLLISION_TYPE.Door}
    local function floorAt(point)
        local hit=near.castRay(point+util.vector3(0,0,cfg.floorProbeLift),
            point-util.vector3(0,0,cfg.floorProbeDepth),options)
        return hit.hit and hit.hitPos.z or nil
    end
    local floor=floorAt(aisle) or aisle.z
    local contact=p.upperZ and berth==2 and 0 or p.contact*(bed.scale or 1)
    if contact < -cfg.floorSupportGap or (p.kind=='ground' and contact < -cfg.floorBedHeight) then
        local below=floorAt(surface)
        if below and below<=surface.z+cfg.placementTolerance then contact=below+1-surface.z end
    end
    local height=surface.z-floor
    local kind=p.kind
    if height>cfg.climbHeight then kind=p.kind=='hammock' and 'climb' or 'climbbed'
    elseif height>cfg.highBedHeight then kind=p.kind=='hammock' and 'high' or 'highbed'
    elseif kind=='bed' and height<cfg.floorBedHeight then kind='ground' end
    return {berth=berth,floorZ=floor,contact=contact,kind=kind,aisleAlong=aisleAlong,aisleOutset=aisleOutset}
end
-- The actor's standing collision shape can rest on the rim of a sloped mesh
-- while its hips are visually over the trough. Measure the final support once.
-- An in-bounds grounded sample also reports its tentative contact height so
-- the entry stride can start while the independent settling check continues.
function M.refine(bed,north,actor,fit,dt,matched)
    if not fit then return false end
    if not types.Actor.isOnGround(actor) then fit.samplePos=nil;return false end
    local surface=M.surface(bed,north,fit)
    local pos=actor.position
    local d=pos-surface
    local p,scale=M.profile(bed),bed.scale or 1
    local frame=M.frame(bed)
    local long=frame*util.vector3(1,0,0)
    local side=frame*util.vector3(0,1,0)
    local along=d.x*long.x+d.y*long.y
    local lane=laneOffset(bed,north,fit)
    local across=lane+d.x*side.x+d.y*side.y
    local maxAlong=p.kind=='ground' and cfg.placementTolerance or cfg.berthLongTolerance
    if (M.sharing(bed) and math.abs(across-lane)>cfg.sharedHalfWidth-cfg.restingHalfWidth)
        or math.abs(along)>maxAlong or math.abs(across)>p.halfWidth*scale-cfg.restingHalfWidth
        or math.abs(d.z-fit.contact)>cfg.maxBedDisplacement then
        fit.samplePos=nil
        return false
    end
    if not fit.samplePos or (pos-fit.samplePos):length()>cfg.supportEpsilon then
        fit.samplePos,fit.steady,fit.samples=pos,0,0
        return false,d.z
    end
    fit.steady=fit.steady+dt
    fit.samples=fit.samples+1
    if fit.steady<cfg.supportSettleSeconds or (matched and fit.samples<balance.furnitureStep.settleFrames) then return false,d.z end
    fit.samplePos,fit.steady,fit.samples=nil,nil,nil
    fit.shiftX,fit.shiftY,fit.contact=d.x,d.y,d.z
    return true
end
-- A bedpost or an adjacent piece of furniture sometimes rejects the central
-- position of a wide actor. Try another point on the same strip of mattress.
function M.alternate(bed,fit,actor,north)
    if not fit or actor.cell~=bed.cell then return false end
    local d=actor.position-M.surface(bed,north,fit)
    if d.x*d.x+d.y*d.y>cfg.maxBedDisplacement^2 then return false end
    local n=(fit.attempt or 0)+1
    local x=cfg.alternativePositions[n]
    if not x then return false end
    local shift=M.frame(bed)*util.vector3(x,0,0)
    fit.attempt,fit.shiftX,fit.shiftY=n,shift.x,shift.y
    fit.samplePos,fit.steady,fit.samples=nil,nil,nil
    return true
end
function M.clearEdge(bed,north,actor,fit,near,checkApproach)
    local aisle=M.aisle(bed,north,fit)
    local lift=util.vector3(0,0,types.Actor.getPathfindingAgentBounds(actor).halfExtents.z)
    local options={collisionType=near.COLLISION_TYPE.World+near.COLLISION_TYPE.Door,ignore=bed}
    if checkApproach and near.castRay(actor.position+lift,aisle+lift,options).hit then return false end
    return not near.castRay(aisle+lift,M.surface(bed,north,fit)+lift,options).hit
end
function M.rotation(bed,north)
    local frame=M.frame(bed)
    return north and frame or frame * util.transform.rotateZ(math.pi)
end
-- The actor skeleton uses heading for its world-space animation offsets,
-- even when the placed hammock and the actor's physics transform are tilted.
function M.facing(bed,north)
    return util.transform.rotateZ(M.rotation(bed,north):getYaw())
end
-- Foot origin of the first authored pose (build_bed_animation.py).
-- The physical aisle can be farther out or shifted along the mattress.
local drop={bed=48,hammock=48,ground=11,high=88,highbed=88,climb=142,climbbed=142}
local strideFamily={bed='bed',hammock='bed',ground='ground',high='high',highbed='high',climb='climb',climbbed='climb'}
function M.standingKey(bed,north,actor,fit,observedContact,root)
    local p=M.profile(bed)
    local kind=fit and fit.kind or p.kind
    local height,width=M.actorScales(actor)
    local offset=clipOffset(bed,p,height,fit,observedContact)
    local point=util.vector3(0,(kind=='ground' and 54 or 75)*width,(offset-drop[kind])*height)
    local stride='requiemstride'..strideFamily[kind]
    if p.pillow and offset>0 and offset%5~=0 then stride=stride..'pillow'..offset
    else stride=stride..math.floor(16+offset/5) end
    return (root or actor.position)+M.facing(bed,north)*point,stride
end
-- If the engine drops or lifts an actor off the nominal collision surface,
-- release them back to the entry aisle without recalling a displaced actor.
function M.inColumn(bed,north,actor,fit)
    local d=actor.position-M.anchor(bed,north,fit)
    return d.x*d.x+d.y*d.y<=cfg.placementTolerance^2 and math.abs(d.z)<=cfg.maxBedDisplacement
end
function M.atEntry(bed,north,actor,fit)
    local d=actor.position-M.aisle(bed,north,fit)
    return d.x*d.x+d.y*d.y<=cfg.walkArrival^2 and math.abs(d.z)<=cfg.walkStepHeight
end
return M
