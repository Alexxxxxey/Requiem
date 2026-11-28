---@omw-context global
-- Authoritative inventory throw transaction. SFP supplies inert flight only;
-- physical hits and their enchantments retain Requiem's existing owners.
local core=require('openmw.core')
local types=require('openmw.types')
local world=require('openmw.world')
local I=require('openmw.interfaces')
local balance=require('scripts.Requiem.balance_config')
local cfg=balance.offhandThrowTest
local debug=require('scripts.Requiem.debug_log')
local rules=require('scripts.Requiem.offhand_throw_rules')
local inventory=require('scripts.Requiem.offhand_throw_inventory_global')
local flight=require('scripts.Requiem.offhand_throw_flight')
local arrowStick=require('scripts.Requiem.offhand_throw_arrow_stick')
local enchantments=require('scripts.Requiem.bow_enchantments_global')
local serials,flights,contacts={}, {}, {}
local shotSerial=0
local SLOT=types.Actor.EQUIPMENT_SLOT
local function valid(object)
    local ok,result=pcall(function() return object and object:isValid() end)
    return ok and result==true
end
local function finitePoint(point)
    if type(point)~='table' and type(point)~='userdata' then return false end
    for _,name in ipairs({'x','y','z'}) do
        local n=point[name]
        if type(n)~='number' or n~=n or math.abs(n)==math.huge then return false end
    end
    return true
end
local function stopProjectile(object)
    if not valid(object) then return end
    local sfp=I.MagExp
    if sfp and type(sfp.cancelSpell)=='function' then
        local ok=pcall(sfp.cancelSpell,object.id)
        if ok then return end
    end
    if valid(object) then object:remove() end
end
local function launch(data)
    if not cfg.enabled or core.isWorldPaused() or type(data)~='table' then return end
    local actor,item=data.actor,data.item
    if not valid(actor) or not types.Player.objectIsInstance(actor) or not actor.cell
        or types.Actor.isDead(actor) or not rules.canThrow(actor)
        or types.Actor.getStance(actor)~=data.stance
        or inventory.selected(actor)~=item or not inventory.validate(actor,item) then return end
    if types.Actor.getEquipment(actor,SLOT.CarriedRight)~=data.rightWeapon then return end
    local record=types.Weapon.record(item)
    if not record or record.id~=data.recordId or not record.model or record.model=='' then return end
    local seq=data.sequence
    if type(seq)~='number' or seq~=seq or seq%1~=0 or seq<=0
        or seq<=(serials[actor.id] or 0) or not finitePoint(data.origin)
        or not finitePoint(data.direction) then return end
    local geometricOK,nearbyUnit=pcall(function()
        return (data.origin-actor.position):length()<=cfg.maxOriginDistance
            and math.abs(data.direction:length()-1)<=.001
    end)
    if not geometricOK or not nearbyUnit then return end
    serials[actor.id]=seq -- A release request, including failure, is terminal.
    local sfp=I.MagExp
    if not sfp or type(sfp.launchSpell)~='function' then
        debug.print('[Requiem:OffhandThrow] UNAVAILABLE | SFP');return
    end
    shotSerial=shotSerial+1
    local shotId='offhand:'..tostring(actor.id)..':'..shotSerial
    local ok,projectile=pcall(sfp.launchSpell,{
        attacker=actor,spellId=cfg.spellId,startPos=data.origin,direction=data.direction,
        initialRotation=flight.rotation(data.direction,record.model,cfg.flightModelYawDegrees),
        boltModel=record.model,particleTex='',castModel='',hitModel='',
        castSound='',boltSound='',hitSound='',muteAudio=true,muteLight=true,
        muteCastVfx=true,continuousVfx=false,isFree=true,area=0,impactImpulse=0,
        spawnOffset=0,speed=cfg.projectileSpeed,maxLifetime=cfg.projectileLifetime,
        spinSpeed=0,rotationFollowRate=0,bounceEnabled=false,piercing=false,unreflectable=true,
        -- The carrier is inert; its inherited spell VFX is not the weapon's
        -- enchantment. Real contact/surface presentation has its own source.
        userData={requiemOffhandThrown=shotId,suppressImpactVfx=true},
    })
    if not ok or not valid(projectile) then
        debug.print('[Requiem:OffhandThrow] LAUNCH_FAILED | '..tostring(projectile));return
    end
    -- Launch is synchronous, before any future SFP collision. Failed removal
    -- cancels that carrier; no item refund/copy or second payment path exists.
    if not pcall(item.remove,item,1) then stopProjectile(projectile);return end
    flights[projectile.id]={projectile=projectile,actor=actor,item=item,
        cellId=actor.cell.id,exterior=actor.cell.isExterior,worldSpaceId=actor.cell.worldSpaceId,
        origin=data.origin,direction=data.direction,
        shotId=shotId,recordId=record.id,enchantId=record.enchant,
        remaining=cfg.projectileLifetime+balance.magicCasting.projectiles.completionGrace}
    actor:sendEvent('RequiemOffhandThrownFired',{shotId=shotId,recordId=record.id})
    inventory.update(0)
    debug.print('[Requiem:OffhandThrow] LAUNCH | '..shotId..' | '..record.id)
end
local function deliverContact(shot)
    shot.target:sendEvent('RequiemOffhandThrownHit',{shotId=shot.shotId,attacker=shot.actor,
        recordId=shot.recordId,hitPos=shot.hitPos,strength=1})
end
local function sameLaunchSpace(shot)
    local cell=shot.actor.cell
    return cell and ((shot.exterior and cell.isExterior and cell.worldSpaceId==shot.worldSpaceId)
        or (not shot.exterior and cell.id==shot.cellId))
end
local function collision(data)
    if type(data)~='table' then return end
    local id=data.projectileId or (data.projectile and data.projectile.id)
    local shot=id and flights[id]
    if not shot or data.attacker~=shot.actor or data.spellId~=cfg.spellId then return end
    flights[id]=nil -- Consume before any target event, including misses.
    local target=data.hitObject
    if not valid(shot.actor) or not sameLaunchSpace(shot)
        or not finitePoint(data.hitPos) or (target~=nil and not valid(target)) then return end
    if not target or not types.Actor.objectIsInstance(target) then
        arrowStick.surface(shot,data)
        return
    end
    if target==shot.actor or types.Actor.isDead(target)
        or not shot.actor.cell:isInSameSpace(target) then return end
    shot.target=target;shot.hitPos=data.hitPos;shot.projectile=nil;shot.remaining=nil
    contacts[shot.shotId]=shot
    deliverContact(shot)
end
local function resolved(data)
    if type(data)~='table' then return end
    local shot=contacts[data.shotId]
    if not shot or data.attacker~=shot.actor or data.target~=shot.target then return end
    contacts[data.shotId]=nil -- Damage receipt can never replay magic/XP/recovery.
    if data.landed~=true or not valid(shot.actor) or not valid(shot.target) then return end
    local record=types.Weapon.record(shot.recordId)
    local enchant=record and record.enchant and core.magic.enchantments.records[record.enchant]
    local strike=enchant and record.enchant==shot.enchantId
        and enchant.type==core.magic.ENCHANTMENT_TYPE.CastOnStrike
    if strike then
        enchantments.hit({actor=shot.actor,target=shot.target,hitPos=shot.hitPos},
            {recordId=shot.recordId,enchantId=shot.enchantId,weapon=valid(shot.item) and shot.item or nil})
    elseif not types.Player.objectIsInstance(shot.target) then
        -- Same native recovery policy: a successfully hitting unenchanted
        -- projectile may be found on the victim; scenery/misses are spent.
        local chance=tonumber(core.getGMST('fProjectileThrownStoreChance')) or 0
        if math.random()*100<chance then
            world.createObject(shot.recordId,1):moveInto(types.Actor.inventory(shot.target))
        end
    end
    shot.actor:sendEvent('RequiemOffhandThrownHitConfirmed',{shotId=shot.shotId,
        recordId=shot.recordId,enchantmentApplied=strike==true})
    debug.print('[Requiem:OffhandThrow] HIT | '..shot.shotId..' | '..tostring(data.damage))
end
local function expired(data)
    if type(data)~='table' then return end
    local id=data.projectileId or (data.projectile and data.projectile.id)
    local shot=id and flights[id]
    if shot and data.attacker==shot.actor and data.spellId==cfg.spellId then flights[id]=nil end
end
local function update(dt)
    inventory.update(dt)
    if core.isWorldPaused() then return end
    for id,shot in pairs(flights) do
        shot.remaining=shot.remaining-dt
        if shot.remaining<=0 or not valid(shot.projectile) then
            stopProjectile(shot.projectile);flights[id]=nil
        end
    end
    for id,shot in pairs(contacts) do
        if not valid(shot.actor) or not valid(shot.target) then contacts[id]=nil end
    end
end
local function load(data)
    for _,shot in pairs(flights) do stopProjectile(shot.projectile) end
    for _,shot in pairs(data and data.flights or {}) do stopProjectile(shot.projectile) end
    -- SFP does not persist flight simulation. Committed in-flight items remain
    -- spent on load. Already submitted contacts retain their idempotent receipt.
    flights={};serials=data and data.serials or {};shotSerial=data and data.shotSerial or 0
    contacts=data and data.contacts or {}
    inventory.load(data and data.inventory)
    for _,shot in pairs(contacts) do
        if valid(shot.actor) and valid(shot.target) then deliverContact(shot) end
    end
end
return {eventHandlers={RequiemOffhandThrowLaunch=launch,
    RequiemOffhandThrowSelect=inventory.select,RequiemOffhandThrownResolved=resolved,
    RequiemOffhandThrowInventoryContext=inventory.context,
    MagExp_ProjectileCollision=collision,MagExp_ProjectileExpired=expired},engineHandlers={
    onLoad=load,onSave=function() return {inventory=inventory.save(),serials=serials,
        shotSerial=shotSerial,flights=flights,contacts=contacts} end,onUpdate=update,
}}
