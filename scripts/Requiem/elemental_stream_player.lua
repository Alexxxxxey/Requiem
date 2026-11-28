-- Shared Requiem-owned delivery for target streams. A ray supplies collision;
-- the victim-local resolver owns one protection roll and all resource damage.
local core = require('openmw.core')
local nearby = require('openmw.nearby')
local self = require('openmw.self')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local util = require('openmw.util')
local cameraAvailable, camera = pcall(require, 'openmw.camera')
if not cameraAvailable then camera = nil end
local cfg = require('scripts.Requiem.balance_config').destructionStreams
local bolts = require('scripts.Requiem.balance_config').destructionProjectiles
local adept = require('scripts.Requiem.balance_config').destructionAdept
local expert = require('scripts.Requiem.balance_config').destructionExpert
local master = require('scripts.Requiem.balance_config').masterDestruction
local sun = require('scripts.Requiem.balance_config').restorationSun
local restorationPerks=require('scripts.Requiem.restoration_perks')
local classification = require('scripts.Requiem.detection_actor')
local elementalHostility=require('scripts.Requiem.elemental_hostility')
local debug = require('scripts.Requiem.debug_log')
local casterProfile = require('scripts.Requiem.elemental_caster_profile')
local scrollRules = require('scripts.Requiem.channel_scroll_rules')
local areaTargets = require('scripts.Requiem.area_targets')
local probe = cfg.ownedDelivery
local projectiles = {}
local serial = 0
local loggedCollisions = {}
local lastUpdateAt
local M = {}
local unitsPerFoot = require('scripts.Requiem.balance_config').detectLife.unitsPerFoot
local collisionTypes=nearby.COLLISION_TYPE or {}
local solidCollision=collisionTypes.World and
    (collisionTypes.World+collisionTypes.Door+collisionTypes.HeightMap) or nil

local elementalPayload=casterProfile.payload
local straightPath=require('scripts.Requiem.stream_path')
local absorption=require('scripts.Requiem.spell_absorption')

local function eligibleFor(projectile,actor)
    if not projectile.definition or projectile.definition.damageType~='sun' then return true end
    local category=classification.classify(actor)
    return category=='undead' or category=='daedra'
end

local function resolvedPayload(projectile)
    if projectile.definition and projectile.definition.damageType=='sun' then
        return projectile.damage,0,nil
    end
    return elementalPayload(projectile.spellId,projectile.damage,projectile.resourceDamage,
        projectile.castSource,projectile.elementalProfile)
end

local function aliveActor(actor)
    return actor and actor:isValid() and types.Actor.objectIsInstance(actor)
        and not types.Actor.isDead(actor) and actor ~= self.object
        and tostring(actor.id)~=tostring(self.object.id)
        and (not self.cell or self.cell:isInSameSpace(actor))
end

local withinRadius=areaTargets.withinRadius
local function visiblePoint(from, actor)
    return areaTargets.visiblePoint(from,actor,{castRay=nearby.castRay,
        collisionType=solidCollision,endpointTolerance=adept.occlusionEndTolerance})
end

local function payloadHit(projectile,target,position,suffix)
    local damage,resource,profile=resolvedPayload(projectile)
    target:sendEvent('RequiemElementalStreamHit',{
        hitId=projectile.id..':'..suffix,attacker=self.object,
        damage=damage,resourceDamage=resource,elementalProfile=profile,
        physicalDamage=projectile.physicalDamage,hitPos=position,
        spellId=projectile.spellId,absorptionMagicka=projectile.absorptionMagicka,
        fromWeapon=projectile.fromWeapon,
    })
    if not projectile.xpAwarded then
        projectile.xpAwarded=true
        projectile.resultSent=true
        self.object:sendEvent('RequiemTargetedSpellResult',
            {token=projectile.token,result='APPLIED'})
    end
end

local function impactVisual(projectile,position)
    local collision=projectile.definition and projectile.definition.collisionVisual=='area'
    core.sendGlobalEvent(collision and 'RequiemElementalStreamVisualCollision'
        or 'RequiemElementalStreamVisualImpact',
        {position=position,spellId=projectile.spellId,
            scale=projectile.definition and projectile.definition.impactScale})
end

local function explode(projectile,position)
    impactVisual(projectile,position)
    local radius=projectile.definition.radiusFeet*unitsPerFoot
    local hit=0
    local seen={}
    for _,actor in ipairs(nearby.actors) do
        local key=actor and tostring(actor.id)
        if key and not seen[key] and aliveActor(actor) and eligibleFor(projectile,actor)
            and withinRadius(position,actor,radius) then
            local point,distance=visiblePoint(position,actor)
            if point and distance<=radius then
                seen[key]=true
                hit=hit+1
                payloadHit(projectile,actor,point,key)
            end
        end
    end
    if not projectile.fromWeapon then print(string.format('[Requiem:%s] EXPLODE | targets=%d | radius=%.1fft',
        projectile.definition.damageType=='sun' and 'Sunburst' or 'Fireball',
        hit,projectile.definition.radiusFeet)) end
end

-- A paid physical weapon hit supplies the explosion center, not another bolt.
-- Share Sun eligibility, radius/LoS, one victim outcome and collision VFX;
-- item power is fixed and never enters spell scaling or cast-result/XP logic.
function M.emitWeaponBurst(spellId,position,damage,radiusFeet,hitId,absorptionMagicka)
    local def=sun.spells[spellId]
    if not probe.enabled or not def or def.delivery~='explosion'
        or not areaTargets.finitePoint(position) or type(hitId)~='string'
        or type(damage)~='number' or damage<=0 or damage>=math.huge
        or type(radiusFeet)~='number' or radiusFeet<=0 or radiusFeet>=math.huge then return false end
    local instance={}
    for key,value in pairs(def) do instance[key]=value end
    instance.radiusFeet=radiusFeet
    instance.impactScale=def.impactScale*radiusFeet/def.radiusFeet
    explode({id=hitId,spellId=spellId..'_bolt',definition=instance,damage=damage,
        xpAwarded=true,resultSent=true,fromWeapon=true,absorptionMagicka=absorptionMagicka},position)
    return true
end

local function nextChainTarget(projectile,origin)
    local nearest,nearestPoint,nearestDistance,nearestKey
    local radius=projectile.definition.jumpRadiusFeet*unitsPerFoot
    for _,actor in ipairs(nearby.actors) do
        if aliveActor(actor) and withinRadius(origin,actor,radius) then
            local key=tostring(actor.id)
            if not projectile.visited[key] then
                local point,distance=visiblePoint(origin,actor)
                if point and distance<=radius and
                    (not nearest or distance<nearestDistance-0.0001
                        or (math.abs(distance-nearestDistance)<=0.0001 and key<nearestKey)) then
                    nearest,nearestPoint,nearestDistance,nearestKey=actor,point,distance,key
                end
            end
        end
    end
    return nearest,nearestPoint,nearestKey
end

local function chainStep(projectile,target,point,key)
    projectile.visited[key]=true
    projectile.targets=projectile.targets+1
    if projectile.definition.collisionVisual=='area' then impactVisual(projectile,point) end
    payloadHit(projectile,target,point,key)
    projectile.chainOrigin=point
    projectile.jumpWait=projectile.definition.jumpDelay
    print(string.format('[Requiem:ChainLightning] JUMP | target=%s | index=%d',
        tostring(target.recordId),projectile.targets))
end

local function flightViewport(position)
    if not (bolts.debugFlight and camera and camera.worldToViewportVector) then return nil end
    local ok, point = pcall(camera.worldToViewportVector, position)
    if not ok or not point then return 'unavailable' end
    return string.format('%.4f,%.4f,%.1f', point.x, point.y, point.z)
end

local function flightCameraMode()
    if not (camera and camera.getMode) then return 'unavailable' end
    local ok, mode = pcall(camera.getMode)
    return ok and tostring(mode) or 'unavailable'
end

local function stopVisual(projectile)
    if projectile.visualActive then
        core.sendGlobalEvent('RequiemElementalStreamVisualStop', projectile.visualId)
        projectile.visualActive = false
    end
end

local function moveVisual(projectile, dt, position, force)
    projectile.visualElapsed = projectile.visualElapsed + dt
    local interval=projectile.visualUpdateInterval or probe.visualUpdateInterval
    if not force and projectile.visualActive and projectile.visualElapsed < interval then return end
    projectile.visualElapsed = 0
    core.sendGlobalEvent('RequiemElementalStreamVisualMove',
        {id=projectile.visualId,position=position or projectile.position,spellId=projectile.spellId})
    projectile.visualActive = true
end

local function actorKey(actor)
    return actor and tostring(actor.id)
end

local function novaTargetAllowed(def,actor)
    if not def.hostileOnly then return true end
    return elementalHostility.isHostile(actor,self.object)
end

-- Instant self-centred release uses the same victim-local elemental resolver as
-- projectiles, but samples each visible actor except the caster exactly once.
function M.emitNova(spellId,token,empowered)
    local def=(spellId=='requiem_firenova' and expert.firenova)
        or (spellId=='requiem_fire_storm' and master.fireStorm)
    if not probe.enabled or not def then return false end
    serial=serial+1
    local box=self:getBoundingBox()
    local center=box and box.center or self.position
    local radius=def.radiusFeet*unitsPerFoot
    local scale=empowered and bolts.empoweredMagnitudeMultiplier or 1
    local spell=spellId..(empowered and '_empowered_nova' or '_nova')
    local novaDamage,_,novaProfile=elementalPayload(spell,def.healthElemental*scale,0)
    core.sendGlobalEvent('RequiemElementalNovaVisual',{position=center,spellId=spell})
    local seen={}
    local count=0
    for _,actor in ipairs(nearby.actors) do
        local key=actorKey(actor)
        if key and not seen[key] and aliveActor(actor)
            and withinRadius(center,actor,radius) and novaTargetAllowed(def,actor) then
            local point,distance=visiblePoint(center,actor)
            if point and distance<=radius then
                seen[key]=true
                count=count+1
                actor:sendEvent('RequiemElementalStreamHit',{
                    hitId='nova:'..tostring(self.object.id)..':'..tostring(token)..':'..serial..':'..key,
                    attacker=self.object,spellId=spell,
                    damage=novaDamage,resourceDamage=0,elementalProfile=novaProfile,hitPos=point,
                    absorptionMagicka=absorption.value(spellId,empowered),
                })
            end
        end
    end
    self.object:sendEvent('RequiemTargetedSpellResult',
        {token=token,result=count>0 and 'APPLIED' or 'MISS'})
    print(string.format('[Requiem:ElementalNova] RELEASE | spell=%s | targets=%d | radius=%.1fft | empowered=%s',
        spellId,count,def.radiusFeet,tostring(empowered==true)))
    return true
end

-- Hitscan channels resolve geometry before actors. Piercing ignores only actors
-- already visited during this tick; it never passes through solid geometry.
function M.emitHitscan(spellId,origin,direction,count,token,empowered,castSource,contact)
    local def=cfg.spells[spellId]
    if not probe.enabled or not def or not def.hitscan then return end
    local forward=direction:normalize()
    local destination=origin+forward*def.rangeFeet*unitsPerFoot
    local wall=nearby.castRay(origin,destination,{collisionType=solidCollision,ignore={self.object}})
    local endpoint=wall and wall.hit and wall.hitPos or destination
    local beamEndpoint=endpoint
    local scale=empowered and cfg.empoweredDamageMultiplier or 1
    local hitSpell=spellId..(empowered and '_empowered_segment' or '_segment')
    local hitDamage,hitResource,hitProfile=elementalPayload(hitSpell,
        def.dps*def.tickInterval*scale,(def.resourceDps or 0)*def.tickInterval*scale,castSource)
    -- A beam still follows the first target between paid intervals. These
    -- presentation-only traces must never dispatch an unpaid hit.
    for tick=1,math.max(count,def.beamStopsAtTarget and 1 or 0) do
        serial=serial+1
        local ignored={self.object}
        local seen={}
        local start=origin
        local initial=contact
        for _=1,probe.maxHitsPerStep do
            local near=initial~=nil
            local ray=initial or nearby.castRay(start,endpoint,{ignore=ignored})
            initial=nil
            if not ray or not ray.hit then break end
            local actor=ray.hitObject
            if not actor or not actor:isValid() or not types.Actor.objectIsInstance(actor) then break end
            if aliveActor(actor) then
                local key=actorKey(actor)
                if not seen[key] and tick<=count then
                    seen[key]=true
                    actor:sendEvent('RequiemElementalStreamHit',{
                        hitId='hitscan:'..tostring(token)..':'..serial..':'..key,
                        attacker=self.object,spellId=hitSpell,
                        damage=hitDamage,resourceDamage=hitResource,elementalProfile=hitProfile,
                        hitPos=ray.hitPos,streamToken=token,
                        absorptionMagicka=absorption.value(spellId,empowered,castSource)*def.tickInterval,
                    })
                    if not def.transferResource then self.object:sendEvent('RequiemStreamHit',{token=token}) end
                end
                if not def.piercing or (near and ray.stop) then
                    if def.beamStopsAtTarget then beamEndpoint=ray.hitPos end
                    break
                end
            end
            if near and ray.stop then break end
            ignored[#ignored+1]=actor
            if not near then start=ray.hitPos+forward*probe.rayAdvance end
            if (endpoint-start):length()<=0 then break end
        end
    end
    if def.beam then core.sendGlobalEvent('RequiemElementalBeamUpdate',{
        token=token,origin=origin,endpoint=beamEndpoint,
        spellId=hitSpell}) end
end

function M.stopHitscan(token)
    core.sendGlobalEvent('RequiemElementalBeamStop',{token=token})
end

local function castVolume(from, to, direction, ignore)
    local right = util.vector3(direction.y, -direction.x, 0)
    right = right:length() < 0.01 and util.vector3(1, 0, 0) or right:normalize()
    local up = direction:cross(right):normalize()
    local radius = probe.collisionRadius
    local offsets = {util.vector3(0, 0, 0), right*radius, right*-radius, up*radius, up*-radius}
    local function castOffset(offset)
        local start = from + offset
        local finish = to + offset
        local skipped = {}
        for _, object in ipairs(ignore) do skipped[#skipped+1] = object end
        for _ = 1, probe.maxHitsPerStep do
            local ray = nearby.castRay(start, finish, {ignore=skipped})
            if not ray.hit then return nil end
            local object = ray.hitObject
            if object and object:isValid() and types.Actor.objectIsInstance(object)
                and types.Actor.isDead(object) then
                skipped[#skipped+1] = object
            else
                return {hitObject=object,hitPos=ray.hitPos,offset=offset,
                    distance=(ray.hitPos-start):length()}
            end
        end
        return nil
    end
    -- Keep the real flight axis authoritative; side rays only provide volume
    -- when the centre is clear. A symmetric pair at equal depth does not
    -- arbitrarily choose a doorway edge.
    local center = castOffset(offsets[1])
    if center then return center end
    local nearest, second
    for index=2,#offsets do
        local hit=castOffset(offsets[index])
        if hit then
            if not nearest or hit.distance<nearest.distance then
                second,nearest=nearest,hit
            elseif not second or hit.distance<second.distance then
                second=hit
            end
        end
    end
    if second and math.abs(nearest.distance-second.distance)<0.0001 then return nil end
    return nearest
end

function M.emit(spellId, origin, direction, count, token, empowered, castSource, contact)
    if not probe.enabled then return end
    local def = cfg.spells[spellId]
    if not def then return end
    local range = (def.rangeFeet or cfg.rangeFeet) * unitsPerFoot
    local interval=def.tickInterval or cfg.tickInterval
    local profile=casterProfile.profile(spellId,castSource)
    for _ = 1, count do
        serial = serial + 1
        projectiles[#projectiles + 1] = {
            id = tostring(token) .. ':' .. serial, token = token,
            position = origin, direction = direction:normalize(), remaining = range,
            speed = def.speed,
            damage = (def.dps or cfg.dps) * interval * (empowered and cfg.empoweredDamageMultiplier or 1),
            resourceDamage = def.resourceEffect and (def.resourceDps or cfg.resourceDps) * interval
                * (empowered and cfg.empoweredDamageMultiplier or 1) or 0,
            spellId = spellId..(empowered and '_empowered_segment' or '_segment'),
            elementalProfile=profile,
            absorptionMagicka=absorption.value(spellId,empowered,castSource)*interval,
            hitActors = {}, visualId='requiem_stream_bolt_'..tostring(self.object.id)..'_'..serial,
            visualElapsed=probe.visualUpdateInterval,visualActive=false,
            visualOrigin=origin,visualAge=0,
            initialContact=contact,
            visualFlightSeconds=math.max(0,tonumber(def.visualFlightSeconds) or 0),
        }
    end
end

-- Same ray/volume/visual transport as a stream segment, with one actor contact
-- maximum. The victim resolves the whole payload after one magic defense roll.
function M.emitBolt(spellId, origin, direction, token, empowered, castSource, magnitudeMultiplier, staffProfile)
    if not probe.enabled then return false end
    local def=bolts.spells[spellId] or adept.spells[spellId] or sun.spells[spellId]
    if not def or not origin or not direction then return false end
    local forward=direction:normalize()
    local scrolls,scrollIdentity
    local elementalProfile
    if castSource ~= nil then
        local sourceDef=type(castSource)=='table' and scrollRules.byRecord(castSource.recordId)
        scrolls=I.RequiemChannelScrolls
        if not sourceDef or sourceDef.recordId~=castSource.recordId or sourceDef.spellId~=spellId
            or sourceDef.castType~='release' or sourceDef.school~='destruction'
            or sourceDef.destructionKind~='projectile' or castSource.kind~='scroll'
            or not scrolls or type(scrolls.isActiveSource)~='function'
            or type(scrolls.consumeRelease)~='function'
            or not scrolls.isActiveSource(castSource) then return false end
        empowered=false
        -- Validate the central virtual skill before committing. Its identity
        -- stays usable after the paid source ends; existing live perk flags
        -- keep their ordinary rules when a later collision resolves.
        local valid,profile=pcall(casterProfile.profile,spellId,castSource)
        if not valid or not profile then return false end
        elementalProfile=profile
        scrollIdentity={kind='scroll',recordId=sourceDef.recordId}
    else
        elementalProfile=casterProfile.profile(spellId)
    end
    local aimedPoint=origin+forward*500
    local viewport=flightViewport(aimedPoint)
    if viewport then
        print(string.format('[Requiem:ElementalBolt] AIM | spell=%s | mode=%s | origin=%.1f,%.1f,%.1f | direction=%.4f,%.4f,%.4f | viewport500=%s',
            spellId,flightCameraMode(),origin.x,origin.y,origin.z,
            forward.x,forward.y,forward.z,viewport))
    end
    local scale=empowered and def.damageType~='sun' and bolts.empoweredMagnitudeMultiplier or 1
    if def.damageType=='sun' and restorationPerks.sunSpell(spellId) then
        local perks=I.RequiemActorPerks or I.RequiemPerks
        scale=restorationPerks.sunMultiplier(self,function(id)
            return perks and perks.isActive and perks.isActive(id)==true
        end)*restorationPerks.empoweredMultiplier(empowered)
    end
    scale=scale*(magnitudeMultiplier or 1)
    local zone=def.delivery=='moving-zone'
    -- All aim/config/profile validation precedes the one-shot dispatch. The
    -- stored identity keeps school skill fixed after the paid source finishes,
    -- including moving-zone ticks, chain jumps and delayed collisions.
    if castSource and not scrolls.consumeRelease(castSource,spellId) then return false end
    serial=serial+1
    projectiles[#projectiles+1]={
        id='bolt:'..tostring(self.object.id)..':'..tostring(token)..':'..serial,token=token,
        position=origin,direction=forward,
        speed=def.speed,damage=(zone and def.healthDps*def.tickInterval
            or def.healthElemental or def.healthSun or 0)*scale,
        physicalDamage=(def.healthPhysical or 0)*scale,
        resourceDamage=(zone and def.fatigueDps*def.tickInterval
            or def.fatigueDamage or def.magickaDamage or 0)*scale,
        spellId=spellId..(empowered and '_empowered_bolt' or '_bolt'),
        castSource=scrollIdentity,
        elementalProfile=elementalProfile,
        absorptionMagicka=absorption.value(spellId,empowered,castSource,staffProfile)
            *(zone and def.tickInterval/(def.rangeFeet*unitsPerFoot/def.speed) or 1),
        nonPiercing=not zone,releaseProjectile=true,definition=def,
        remaining=zone and def.rangeFeet*unitsPerFoot or nil,
        zoneClock=0,zoneTicks=0,
        zoneVisualActors={},
        visited={},targets=0,jumpWait=0,
        hitActors={},visualId='requiem_stream_bolt_'..tostring(self.object.id)..'_'..serial,
        visualElapsed=probe.visualUpdateInterval,visualActive=false,
        visualUpdateInterval=bolts.visualUpdateInterval,
        visualOrigin=origin,visualAge=0,
        visualFlightSeconds=math.max(0,tonumber(def.visualFlightSeconds) or 0),
        diagnosticSamples=def.delivery and bolts.flightDiagnosticSamples or 0,
    }
    return true
end

local function advanceZone(projectile,dt)
    local travel=math.min(projectile.remaining,projectile.speed*dt)
    if travel<=0 then return false end
    local origin=projectile.position
    local destination,ray=straightPath.traceStep(nearby.castRay,origin,projectile.direction,travel,{collisionType=solidCollision})
    local actual=ray.hit and (ray.hitPos-origin):length() or travel
    local elapsed=actual/projectile.speed
    local interval=projectile.definition.tickInterval
    local nextTick=interval-projectile.zoneClock
    local ticks=0
    while nextTick<=elapsed+1e-9 do
        ticks=ticks+1
        local center=origin+projectile.direction*projectile.speed*nextTick
        projectile.zoneTicks=projectile.zoneTicks+1
        local radius=projectile.definition.radiusFeet*unitsPerFoot
        local tickSeen={}
        for _,actor in ipairs(nearby.actors) do
            local key=actor and tostring(actor.id)
            if key and not tickSeen[key] and aliveActor(actor)
                and withinRadius(center,actor,radius) then
                local point,distance=visiblePoint(center,actor)
                if point and distance<=radius then
                    tickSeen[key]=true
                    if projectile.definition.collisionVisual=='area'
                        and not projectile.zoneVisualActors[key] then
                        projectile.zoneVisualActors[key]=true
                        impactVisual(projectile,point)
                    end
                    payloadHit(projectile,actor,point,
                        tostring(projectile.zoneTicks)..':'..key)
                end
            end
        end
        nextTick=nextTick+interval
    end
    projectile.zoneClock=math.max(0,projectile.zoneClock+elapsed-ticks*interval)
    projectile.position=destination
    projectile.remaining=projectile.remaining-actual
    if ray.hit then impactVisual(projectile,projectile.position) end
    return not ray.hit and projectile.remaining>0
end

local function advanceChain(projectile,dt)
    if projectile.chainOrigin then
        if projectile.targets>=projectile.definition.maxTargets then return false end
        projectile.jumpWait=projectile.jumpWait-dt
        while projectile.jumpWait<=0 and projectile.targets<projectile.definition.maxTargets do
            local target,point,key=nextChainTarget(projectile,projectile.chainOrigin)
            if not target then return false end
            local carry=projectile.jumpWait
            chainStep(projectile,target,point,key)
            projectile.jumpWait=projectile.jumpWait+carry
        end
        return projectile.targets<projectile.definition.maxTargets
    end
    local destination=projectile.position+projectile.direction*projectile.speed*dt
    local result=castVolume(projectile.position,destination,projectile.direction,{self.object})
    if result then
        local target=result.hitObject
        local point=result.hitPos-result.offset
        projectile.position=point
        projectile.chainOrigin=point
        if aliveActor(target) then
            local key=tostring(target.id)
            chainStep(projectile,target,point,key)
        else
            impactVisual(projectile,point)
            projectile.chainOrigin=point-projectile.direction*adept.surfaceOffset
            projectile.jumpWait=0
            print('[Requiem:ChainLightning] GROUND_ORIGIN')
        end
        return true
    end
    projectile.position=destination
    return (projectile.position-self.position):length()<bolts.cleanupDistanceFromPlayer
end

local function advance(projectile, dt)
    if projectile.definition and (not self.object:isValid() or types.Actor.isDead(self)) then
        return false
    end
    if projectile.definition and projectile.definition.delivery=='moving-zone' then
        return advanceZone(projectile,dt)
    end
    if projectile.definition and projectile.definition.delivery=='chain' then
        return advanceChain(projectile,dt)
    end
    local travel = projectile.remaining and math.min(projectile.remaining, projectile.speed * dt)
        or projectile.speed * dt
    if travel <= 0 then return false end
    local destination = projectile.position + projectile.direction * travel
    local rayFrom = projectile.position
    local ignored = { self.object }
    for _, actor in pairs(projectile.hitActors) do
        if actor:isValid() then ignored[#ignored + 1] = actor end
    end
    for _ = 1, probe.maxHitsPerStep do
        local near=projectile.initialContact~=nil
        local result = projectile.initialContact or castVolume(rayFrom, destination, projectile.direction, ignored)
        projectile.initialContact=nil
        if not result then break end
        local target = result.hitObject
        if not target or not target:isValid() or not types.Actor.objectIsInstance(target) then
            projectile.position = result.hitPos and result.hitPos-result.offset or projectile.position
            if projectile.definition and projectile.definition.delivery=='explosion' then
                explode(projectile,projectile.position-projectile.direction*adept.surfaceOffset)
            elseif projectile.nonPiercing and result.hitPos then
                impactVisual(projectile,result.hitPos)
            end
            return false -- geometry stops this projectile
        end
        local key = actorKey(target)
        if key and not projectile.hitActors[key] and not types.Actor.isDead(target) then
            projectile.hitActors[key] = target
            if types.Player.objectIsInstance(target) or types.NPC.objectIsInstance(target)
                or types.Creature.objectIsInstance(target) then
                if projectile.definition and projectile.definition.delivery=='explosion' then
                    projectile.position=result.hitPos-result.offset
                    explode(projectile,projectile.position-projectile.direction*adept.surfaceOffset)
                    return false
                end
                if eligibleFor(projectile,target) then
                local damage,resource,profile=resolvedPayload(projectile)
                target:sendEvent('RequiemElementalStreamHit', {
                    hitId = projectile.id, attacker = self.object, damage = damage,
                    resourceDamage = resource, elementalProfile=profile,
                    physicalDamage = projectile.physicalDamage,
                    hitPos = result.hitPos,
                    spellId = projectile.spellId,absorptionMagicka=projectile.absorptionMagicka,
                })
                if projectile.definition and projectile.definition.collisionVisual=='area'
                    and result.hitPos then impactVisual(projectile,result.hitPos) end
                if projectile.nonPiercing and not projectile.releaseProjectile then
                    self.object:sendEvent('RequiemTargetedSpellResult',
                        {token=projectile.token,result='APPLIED'})
                else
                    self.object:sendEvent('RequiemStreamHit', { token = projectile.token })
                end
                local count = loggedCollisions[projectile.token] or 0
                if count < probe.diagnosticSamplesPerTarget then
                    print(string.format('%s COLLISION | spell=%s | projectile=%s | target=%s | damage=%.2f',
                        projectile.nonPiercing and '[Requiem:ElementalBolt]' or '[Requiem:ElementalStream]',
                        projectile.spellId, projectile.id, tostring(target.recordId), projectile.damage))
                    loggedCollisions[projectile.token] = count + 1
                end
                end
            else
                debug.print('[Requiem:ElementalStream] UNSUPPORTED_TARGET | '..tostring(target.recordId))
            end
            if projectile.nonPiercing then
                projectile.position=result.hitPos-result.offset
                return false
            end
        end
        if result.stop then return false end
        ignored[#ignored + 1] = target
        if not near then rayFrom = result.hitPos - result.offset + projectile.direction * probe.rayAdvance end
        if (destination - rayFrom):length() <= 0 then break end
    end
    projectile.position = destination
    if projectile.remaining then
        projectile.remaining = projectile.remaining - travel
        return projectile.remaining > 0
    end
    -- Native OpenMW also retires magic bolts very far from the player. This
    -- is only offscreen cleanup; bolts have no hit-distance or lifetime cap.
    return (projectile.position-self.position):length() < bolts.cleanupDistanceFromPlayer
end

function M.update(dt)
    if #projectiles==0 or not probe.enabled or dt <= 0 or core.isWorldPaused() then return end
    local now=core.getSimulationTime and core.getSimulationTime()
    if now and lastUpdateAt==now then return end -- stream + release owners may update in one frame
    lastUpdateAt=now
    local live = {}
    for _, projectile in ipairs(projectiles) do
        if projectile.physicalAlive ~= false then
            projectile.physicalAlive=advance(projectile,dt)
        end
        if projectile.physicalAlive==false and projectile.definition
            and not projectile.resultSent then
            projectile.resultSent=true
            self.object:sendEvent('RequiemTargetedSpellResult',
                {token=projectile.token,result='MISS'})
        end
        if projectile.nonPiercing and projectile.diagnosticSamples < (bolts.flightDiagnosticSamples or 0) then
            local viewport=flightViewport(projectile.position)
            if viewport then
                projectile.diagnosticSamples=projectile.diagnosticSamples+1
                print(string.format('[Requiem:ElementalBolt] FLIGHT | spell=%s | sample=%d | travelled=%.1f | viewport=%s | alive=%s',
                    projectile.spellId,projectile.diagnosticSamples,
                    (projectile.position-projectile.visualOrigin):length(),viewport,
                    tostring(projectile.physicalAlive)))
            end
        end
        if projectile.visualFlightSeconds > 0 then
            -- Shock may hit in one frame. Its presentation advances from the
            -- muzzle to the already resolved endpoint without another hit.
            projectile.visualAge=math.min(projectile.visualFlightSeconds,
                projectile.visualAge+dt)
            local fraction=projectile.visualAge/projectile.visualFlightSeconds
            local distance=(projectile.position-projectile.visualOrigin):length()
            local visualPos=projectile.visualOrigin+projectile.direction*distance*fraction
            moveVisual(projectile,dt,visualPos,not projectile.physicalAlive and fraction>=1)
            if projectile.physicalAlive or fraction < 1 then
                live[#live+1]=projectile
            else
                stopVisual(projectile)
            end
        else
            moveVisual(projectile,dt,nil,not projectile.physicalAlive)
            if projectile.physicalAlive then
                live[#live+1]=projectile
            else
                stopVisual(projectile)
            end
        end
    end
    projectiles = live
end

function M.reset()
    for _, projectile in ipairs(projectiles) do stopVisual(projectile) end
    projectiles = {}
    loggedCollisions = {}
    lastUpdateAt=nil
end

function M.resetStreams()
    local live={}
    for _,projectile in ipairs(projectiles) do
        if projectile.nonPiercing or projectile.releaseProjectile then live[#live+1]=projectile
        else stopVisual(projectile) end
    end
    projectiles=live
    loggedCollisions={}
end

return M
