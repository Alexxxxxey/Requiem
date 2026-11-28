---@omw-context global
local world = require('openmw.world')
local types = require('openmw.types')
local util = require('openmw.util')
local bedRules = require('scripts.Requiem.night_rest_bed')
local cfg = require('scripts.Requiem.balance_config').nightRest
local chairCfg = require('scripts.Requiem.balance_config').chairs
local core = require('openmw.core')
local motion = require('scripts.Requiem.bed_motion')
local chairs = require('scripts.Requiem.chair_motion')
local ownerScript = 'scripts/Requiem/illusion_control_actor.lua'
local exteriorNight
local slots = {}
local pendingFurniture={}
-- A storage subscription runs during activation. A queued player event arrives
-- after the TES3 bed script has already shown its window for one render.
local storage = require('openmw.storage')
local admission = storage.globalSection('RequiemBedActivation')
admission:setLifeTime(storage.LIFE_TIME.Temporary)
require('openmw.interfaces').Activation.addHandlerForType(types.Activator,function(bed,actor)
    if actor==world.players[1] and motion.playerBed(bed) then admission:set('bed',bed.id) end
end)

local function prepareFromOutside()
    local player = world.players[1]
    local cell = player and player.cell
    if not cell or not cell.isExterior or cell.gridX ~= cfg.exteriorGrid[1] or cell.gridY ~= cfg.exteriorGrid[2] then
        exteriorNight = nil
        return
    end
    local tonight = bedRules.night()
    if exteriorNight == (tonight or false) then return end
    exteriorNight = tonight or false
    local actor = world.getObjectByFormId(core.getFormId('Morrowind.esm', cfg.residentIndex))
    -- First visit: register just the residents and activators of this one interior.
    if not actor:isValid() and tonight then world.getCellByName(cfg.cell):getAll(types.NPC) end
    if not actor:isValid() or not actor.enabled or actor.recordId ~= cfg.resident or not bedRules.atHome(actor) then return end
    if tonight and not bedRules.findBed(world, actor) then
        world.getCellByName(cfg.cell):getAll(types.Activator)
        if not bedRules.findBed(world, actor) then return end
    end
    if not actor:hasScript(ownerScript) then
        if not tonight then return end
        actor:addScript(ownerScript)
    end
    actor:sendEvent('RequiemNightRestPrepare', {night=tonight})
end

local function current(slot,saving)
    local actor=slot.actor
    local furniture=slot.chair or slot.bed
    if not furniture:isValid() or not furniture.enabled or not actor:isValid() or not actor.enabled
        or actor.cell~=furniture.cell or types.Actor.isDead(actor) then return false end
    if core.getSimulationTime()<slot.untilTime then return true end
    -- A placed owner keeps the seat through a physics correction or a rise.
    -- Its local controller releases the claim when actually displaced.
    if slot.chair then return (slot.exiting and (actor.position-slot.exit):length()<=cfg.placementTolerance)
        or slot.placed and (actor.position-slot.anchor):length()<=cfg.maxBedDisplacement end
    if saving then return motion.profile(furniture) and motion.inColumn(furniture,slot.north,actor,slot.fit) end
    local anchor=motion.anchor(furniture,slot.north,slot.fit)
    return (actor.position-anchor):length()<=cfg.placementTolerance
end

local function held(bed,actor,token)
    if not bed or not bed:isValid() then return end
    for berth=1,motion.capacity(bed) do
        local key=motion.slotKey(bed,berth)
        local slot=slots[key]
        if slot and slot.actor==actor and slot.token==token then return slot,key end
    end
end
local function occupied(bed,actor,anchor,berth)
    local key=motion.slotKey(bed,berth)
    local slot=slots[key]
    if slot and slot.actor~=actor then
        if current(slot) then return true end
        slots[key]=nil
    end
    for _,other in ipairs(world.activeActors) do
        if other~=actor and other.cell==bed.cell and (other.position-anchor):length()<=cfg.placementTolerance then return true end
    end
    return false
end

local function queuePlacement(slot,root,rotation,exiting)
    local furniture=slot.chair or slot.bed
    slot.untilTime=core.getSimulationTime()+cfg.supportTimeoutSeconds
    pendingFurniture[motion.slotKey(furniture,slot.fit and slot.fit.berth)]={slot=slot,root=root,rotation=rotation,exiting=exiting,requested=core.getSimulationTime()}
    slot.actor:sendEvent(slot.chair and 'RequiemChairWillPlace' or 'RequiemBedWillPlace',
        {chair=slot.chair,bed=slot.bed,token=slot.token,root=root,exiting=exiting})
end

local function take(bed,actor,north,fit,token)
    local slot={bed=bed,actor=actor,north=north,fit=fit,token=token,untilTime=core.getSimulationTime()+cfg.placementTimeoutSeconds}
    slots[motion.slotKey(bed,fit and fit.berth)]=slot
    return slot
end
local function aligned(bed,actor,fit,token)
    local slot=held(bed,actor,token)
    if slot and fit then slot.fit=fit end
end
local function adjust(bed,actor,fit,matchPose,token)
    local slot=held(bed,actor,token)
    if not slot or not motion.profile(bed) or actor.cell~=bed.cell then return end
    local d=actor.position-motion.surface(bed,slot.north,slot.fit)
    if d.x*d.x+d.y*d.y>cfg.maxBedDisplacement^2 then return end
    slot.fit=fit or slot.fit
    local root,rotation=motion.anchor(bed,slot.north,slot.fit),motion.rotation(bed,slot.north)
    if matchPose then queuePlacement(slot,root,rotation)
    else actor:teleport(actor.cell,root,{onGround=false,rotation=rotation}) end
end
local function release(bed,actor,token)
    local slot,key=held(bed,actor,token)
    if slot then pendingFurniture[key]=nil;slots[key]=nil;return slot end
end

local function place(data)
    local actor=data.actor
    if not actor or not actor:isValid() or not actor.enabled then return end
    local bed=data.bed
    if not data.assigned then
        if not bedRules.isResident(world,actor) or not bedRules.atHome(actor) then return end
        bed=bedRules.findBed(world,actor)
    elseif not types.NPC.objectIsInstance(actor) or types.Player.objectIsInstance(actor) then return end
    if not motion.profile(bed) or actor.cell~=bed.cell or types.Actor.isDead(actor) then return end
    local berth=data.fit and data.fit.berth or 1
    if not motion.accepts(bed,actor,berth) then return end
    if data.move=='aligned' then aligned(bed,actor,data.fit,data.token);return end
    if data.move=='adjust' then adjust(bed,actor,data.fit,data.matchPose,data.token);return end
    local north=motion.sides(bed,data.north==true,berth)[1]
    local aisle,anchor=motion.aisle(bed,north,data.fit),motion.anchor(bed,north,data.fit)
    if data.move=='exit' then
        local slot=held(bed,actor,data.token)
        if data.matchPose then
            if slot and slot.actor==actor and slot.token==data.token and motion.inColumn(bed,north,actor,slot.fit) then
                queuePlacement(slot,aisle,motion.facing(bed,north),true)
            else
                release(bed,actor,data.token)
                actor:sendEvent('RequiemBedRefused',{bed=bed,token=data.token})
            end
        elseif release(bed,actor,data.token) and (actor.position-anchor):length()<=cfg.maxBedDisplacement then
            actor:teleport(actor.cell,aisle,{onGround=true,rotation=motion.rotation(bed,north)})
        end
        return
    end
    if not data.assigned and (data.night==nil or data.night~=bedRules.night()) then return end
    if data.move~='settle' and (data.move~='enter' or (actor.position-aisle):length()>cfg.arrivalDistance) then return end
    if occupied(bed,actor,anchor,berth) then
        if data.matchPose then actor:sendEvent('RequiemBedRefused',{bed=bed,token=data.token,occupied=true}) end
        return
    end
    local slot=take(bed,actor,north,data.fit,data.token)
    local rotation=motion.rotation(bed,north)
    if data.vanilla then
        rotation=bed.rotation*util.transform.rotateZ(math.rad(cfg.yawDegrees))
        if data.move=='enter' then anchor=bedRules.point(bed,cfg.entry) end
    end
    if data.matchPose then queuePlacement(slot,anchor,rotation)
    else actor:teleport(actor.cell,anchor,{onGround=false,rotation=rotation}) end
end

local function playerMove(data)
    local p,bed=world.players[1],data.bed
    if not p or data.actor~=p then return end
    if data.move=='aligned' then aligned(bed,p,data.fit,data.token);return end
    if data.move=='adjust' then adjust(bed,p,data.fit,data.matchPose,data.token);return end
    if data.move=='exit' then
        local slot=held(bed,p,data.token)
        if data.matchPose then
            if slot and motion.profile(bed) and bed.cell==p.cell and not types.Actor.isDead(p)
                and motion.inColumn(bed,slot.north,p,slot.fit) then
                queuePlacement(slot,slot.fit and slot.fit.returnPosition or motion.aisle(bed,slot.north,slot.fit),motion.facing(bed,slot.north),true)
            else release(bed,p,data.token);p:sendEvent('RequiemBedRefused',{bed=bed,token=data.token})end
            return
        end
        slot=release(bed,p,data.token)
        if slot and motion.profile(bed) and bed.cell==p.cell and not types.Actor.isDead(p)
            and motion.inColumn(bed,slot.north,p,slot.fit) then
            local exit=slot.fit and slot.fit.returnPosition or motion.aisle(bed,slot.north,slot.fit)
            p:teleport(p.cell,exit,{onGround=true,rotation=motion.rotation(bed,slot.north)})
        end
    elseif data.move=='enter' or data.move=='stage' or data.move=='mount' then
        if not motion.profile(bed) or bed.cell~=p.cell or types.Actor.isDead(p)
            or not motion.accepts(bed,p,data.fit and data.fit.berth)
            or type(data.north)~='boolean' or (data.move=='enter' and not motion.atEntry(bed,data.north,p,data.fit)) then
            release(bed,p,data.token)
            p:sendEvent('RequiemBedRefused',{bed=bed,token=data.token});return
        end
        if occupied(bed,p,motion.anchor(bed,data.north,data.fit),data.fit and data.fit.berth) then
            release(bed,p,data.token)
            p:sendEvent('RequiemBedRefused',{bed=bed,token=data.token,occupied=true});return
        end
        local slot=take(bed,p,data.north,data.fit,data.token)
        local stage=data.move=='stage'
        local position=stage and motion.aisle(bed,data.north,data.fit) or motion.anchor(bed,data.north,data.fit)
        local rotation=motion.rotation(bed,data.north)
        if data.matchPose and not stage then queuePlacement(slot,position,rotation)
        else p:teleport(p.cell,position,{onGround=stage,rotation=rotation}) end
    end
end

-- Beds and chairs share one serialized table keyed by placed reference ID.
-- The chair claim precedes every walk/teleport; delayed messages must match
-- both the actor and its request number, including after a save/load.
local function chairMove(data)
    local actor,chair=data.actor,data.chair
    if not actor or not actor:isValid() or not chair or not chair:isValid() then return end
    local id=chair.id
    local slot=slots[id]
    if data.move=='release' then
        if slot and slot.chair==chair and slot.actor==actor and slot.token==data.token then
            pendingFurniture[id]=nil
            slots[id]=nil
            if slot.placed and not slot.exiting and actor.enabled and actor.cell==chair.cell and not types.Actor.isDead(actor)
                and chairs.inColumn(actor.position,slot.anchor) then
                actor:teleport(actor.cell,slot.exit,{onGround=true,rotation=util.transform.rotateZ(slot.yaw)})
            end
        end
        return
    end
    local function refuse(busy)
        actor:sendEvent('RequiemChairRefused',{chair=chair,token=data.token,occupied=busy})
    end
    if not chairs.profile(chair) or not actor.enabled or actor.cell~=chair.cell or types.Actor.isDead(actor)
        or not types.NPC.objectIsInstance(actor) then refuse(false);return end
    if data.move=='claim' then
        if slot and slot.actor==actor and slot.chair==chair and slot.token==data.token then
            actor:sendEvent('RequiemChairGranted',{chair=chair,token=data.token});return
        end
        if (actor.position-chair.position):length()>cfg.walkMaxLength then refuse(false);return end
        if occupied(chair,actor,data.fit.anchor) then refuse(true);return end
        for _,held in pairs(slots) do
            if held.actor==actor and current(held) then refuse(false);return end
        end
        slots[id]={chair=chair,actor=actor,token=data.token,anchor=data.fit.anchor,yaw=data.fit.yaw,
            exit=actor.position,untilTime=core.getSimulationTime()+cfg.walkTimeoutSeconds+cfg.placementTimeoutSeconds}
        actor:sendEvent('RequiemChairGranted',{chair=chair,token=data.token})
    elseif not slot or slot.chair~=chair or slot.actor~=actor or slot.token~=data.token then refuse(true)
    elseif data.move=='place' then
        if occupied(chair,actor,slot.anchor) then refuse(true);return end
        if not slot.placed then
            slot.exit=data.exitPosition or (data.atEntry and actor.position) or slot.exit
        end
        slot.untilTime=core.getSimulationTime()+cfg.supportTimeoutSeconds
        if data.matchPose then
            -- Deliver the pose cue one update ahead, so the new skeleton
            -- position and the physical move take effect in the same frame.
            local root=slot.anchor
            if data.supportZ and data.supportZ>=root.z
                and data.supportZ<=root.z+chairCfg.supportProbeRise then
                root=util.vector3(root.x,root.y,data.supportZ)
            end
            queuePlacement(slot,root,util.transform.rotateZ(slot.yaw))
        else
            slot.placed=true
            actor:teleport(actor.cell,slot.anchor,{onGround=false,rotation=util.transform.rotateZ(slot.yaw)})
        end
    elseif data.move=='exit' and slot.placed then
        if chairs.inColumn(actor.position,slot.anchor) then
            queuePlacement(slot,slot.exit,util.transform.rotateZ(slot.yaw),true)
        else refuse(false)end
    elseif data.move=='aligned' and slot.placed then
        slot.untilTime=0
    elseif data.move=='resume' then
        actor:sendEvent('RequiemChairGranted',{chair=chair,token=data.token})
    end
end

local function update()
    prepareFromOutside()
    for id,pending in pairs(pendingFurniture) do
        local slot=pending.slot
        if core.getSimulationTime()>pending.requested then
            pendingFurniture[id]=nil
            if slots[id]==slot and current(slot) then
                if pending.exiting then
                    if slot.chair then
                        if chairs.inColumn(slot.actor.position,slot.anchor)then
                            slot.exiting=true
                            slot.actor:teleport(slot.actor.cell,pending.root,{onGround=true,rotation=pending.rotation})
                        else slot.actor:sendEvent('RequiemChairRefused',{chair=slot.chair,token=slot.token})end
                    else
                    release(slot.bed,slot.actor,slot.token)
                    if motion.inColumn(slot.bed,slot.north,slot.actor,slot.fit) then
                        slot.actor:teleport(slot.actor.cell,pending.root,{onGround=true,rotation=pending.rotation})
                    else
                        slot.actor:sendEvent('RequiemBedRefused',{bed=slot.bed,token=slot.token})
                    end
                    end
                elseif occupied(slot.chair or slot.bed,slot.actor,slot.anchor or pending.root,slot.fit and slot.fit.berth) then
                    if slot.bed then release(slot.bed,slot.actor,slot.token) end
                    slot.actor:sendEvent(slot.chair and 'RequiemChairRefused' or 'RequiemBedRefused',
                        {chair=slot.chair,bed=slot.bed,token=slot.token,occupied=true})
                else
                    slot.placed=true
                    slot.actor:teleport(slot.actor.cell,pending.root,{onGround=false,rotation=pending.rotation})
                end
            end
        end
    end
end

local function save()
    for id,slot in pairs(slots) do
        if not current(slot,true) then slots[id]=nil end
    end
    return slots
end

return {
    interfaceName='RequiemBedReservations',
    interface={available=function(bed,actor,berth)
        if not motion.profile(bed) then return false end
        berth=berth or 1
        if not motion.accepts(bed,actor,berth) then return false end
        local slot=slots[motion.slotKey(bed,berth)]
        if slot and slot.actor==actor and current(slot) then return true end
        local fit={berth=berth}
        return not occupied(bed,actor,motion.anchor(bed,false,fit),berth) and not occupied(bed,actor,motion.anchor(bed,true,fit),berth)
    end},
    engineHandlers={onUpdate=update,onSave=save,
        onLoad=function(data) slots=data or {};pendingFurniture={};exteriorNight=nil end},
    eventHandlers={RequiemNightRestPlace=place,RequiemPlayerBedMove=playerMove,RequiemChairMove=chairMove},
}
