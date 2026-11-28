---@omw-context global
-- Shared native-ammunition owner: poison and bow enchantment shot snapshots.
-- No NPC AI decisions; bow magic still lives in bow_enchantments_global.
local core = require('openmw.core')
local world = require('openmw.world')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local storage = require('openmw.storage')
local cfg = require('scripts.Requiem.balance_config').alchemyPoison
local rules = require('scripts.Requiem.weapon_poison_rules')
local poisonPayload = require('scripts.Requiem.poison_payload_rules')
local bowRules = require('scripts.Requiem.bow_enchantments')
local equipmentStats = require('scripts.Requiem.equipment_stats')
local boundEquipment = require('scripts.Requiem.bound_equipment')
local Actor, Weapon, Potion, Item = types.Actor, types.Weapon, types.Potion, types.Item
local W, SLOT = Weapon.TYPE, Actor.EQUIPMENT_SLOT
local ITEM_SCRIPT = 'scripts/Requiem/weapon_poison_item.lua'
local section = storage.globalSection('RequiemWeaponPoisonCache')
local coats, items, reservations, projectiles, procCache = {}, {}, {}, {}, {}
local serial = 0
local playerPoisonPractical = false
-- Dedicated records prevent native restacking from discarding coating identity.
local origins, recordTokens, pendingCoatings, abandonedCoatings = {}, {}, {}, {}
local function key(o) return tostring(o.id) end
local function valid(o) return o and o:isValid() end
local function flush()
    local view = {}
    for token, coat in pairs(coats) do
        if coat.charges > 0 then view[token] = {charges=coat.charges, keys=coat.keys, name=coat.name} end
    end
    section:set('items', items); section:set('coats', view)
    section:set('origins', origins); section:set('recordTokens', recordTokens)
end
local function coatFor(weapon)
    local token = valid(weapon) and weapon.count>0
        and (recordTokens[string.lower(weapon.recordId)] or items[key(weapon)])
    local coat = token and coats[token]
    return coat and coat.charges > 0 and coat or nil, token
end
local function notify(actor, message)
    if types.Player.objectIsInstance(actor) then actor:sendEvent('RequiemPoisonMessage', {key=message}) end
end
local function inventoryChanged(actor)
    if valid(actor) and types.Player.objectIsInstance(actor) then
        actor:sendEvent('RequiemPoisonInventoryChanged', {})
    end
end
local function applicationCharges(actor)
    local owned = types.Player.objectIsInstance(actor) and playerPoisonPractical
    local skill = owned and types.NPC.stats.skills.alchemy(actor).base or 0
    local extra = require('scripts.Requiem.pure_bonuses').effectMagnitude(actor, 'poisonCharges')
    return rules.applicationCharges(skill, owned, cfg) + math.max(0, math.floor(tonumber(extra) or 0))
end
local function proc(recordId, bottle)
    local cached = procCache[recordId]
    if cached then return cached end
    local record = world.createRecord(core.magic.spells.createRecordDraft({
        name=bottle.name, type=core.magic.SPELL_TYPE.Spell, cost=0,
        effects=poisonPayload.withParalysisWitness(bottle.effects), isAutocalc=false, alwaysSucceedFlag=true,
    }))
    procCache[recordId] = record.id
    return record.id
end
local function copyProperties(from, to)
    local a, b = Item.itemData(from), Item.itemData(to)
    for _, field in ipairs({'condition','enchantmentCharge','soul'}) do
        if a[field] ~= nil then b[field] = a[field] end
    end
    for _, field in ipairs({'recordId','factionId','factionRank'}) do
        if from.owner and to.owner and from.owner[field]~=nil then to.owner[field] = from.owner[field] end
    end
end

local function applicationProc(actor, recordId, bottle)
    local strength = math.max(0, tonumber(require('scripts.Requiem.pure_bonuses').effectMagnitude(actor, 'poisonStrength')) or 0)
    rules.empower(bottle, strength)
    return proc(recordId .. ':strength=' .. tostring(strength), bottle)
end
local function restoreAmmo(r)
    if not valid(r.actor) then return false end
    -- moveInto invalidates the source handle; resolve its distinct destination.
    local destination = Actor.inventory(r.actor):find(r.ammoId)
    if valid(destination) then r.carrier=destination; r.arrived=true end
    if not valid(r.carrier) or r.carrier.count<1 then
        return r.arrived==true or r.paid==true -- A depleted destination needs no removal.
    end
    if r.paid then
        local object = world.createObject(r.originalAmmoId, 1)
        if valid(r.carrier) then copyProperties(r.carrier, object) end
        object:moveInto(Actor.inventory(r.actor))
        r.paid = false
    end
    if valid(r.carrier) and r.carrier.count > 0 then r.carrier:remove() end
    return true
end
local function cancel(r)
    if not r.canceled then
        r.canceled = true
        r.actor:sendEvent('RequiemPoisonAmmoFinished', {ammoId=r.ammoId, originalAmmoId=r.originalAmmoId})
    end
    -- A queued move may not have produced its destination yet. Keep ownership
    -- until it arrives so cancellation cannot leave an extra arrow/bolt behind.
    if restoreAmmo(r) then reservations[key(r.actor)] = nil end
end
local function clearEmpty(token)
    local coat = coats[token]
    if coat and coat.charges == 0 then
        if valid(coat.weapon) and coat.weapon:hasScript(ITEM_SCRIPT) then coat.weapon:removeScript(ITEM_SCRIPT) end
        if coat.recordId then recordTokens[string.lower(coat.recordId)]=nil end
        coats[token]=nil
        for id,itemToken in pairs(items) do if itemToken==token then items[id]=nil end end
    end
end
local function launch(r)
    if r.canceled then return false end
    if r.committed then return true end
    local coat = coats[r.token]
    if not r.paid then return false end
    local poisoned=rules.spend(coat)
    r.committed = true
    local enchanting=I.RequiemEnchanting
    projectiles[r.ammoId] = {
        actor=r.actor, procId=poisoned and r.procId or nil, keys=poisoned and r.keys or nil,
        bow=enchanting and enchanting.releaseBowShot(r.actor,r.weapon,r.reduction),
        expires=world.getSimulationTime()+cfg.projectileLifetimeSeconds,
    }
    reservations[key(r.actor)] = nil
    clearEmpty(r.token); flush()
    r.actor:sendEvent('RequiemPoisonAmmoFinished', {ammoId=r.ammoId, originalAmmoId=r.originalAmmoId})
    return true
end
local function arm(actor, weapon, coat, token)
    if reservations[key(actor)] then return end
    local equipment = Actor.getEquipment(actor)
    local ammo = equipment[SLOT.Ammunition]
    if not valid(ammo) or not Weapon.objectIsInstance(ammo) or ammo.count < 1 then return end
    local wr, ar = Weapon.record(weapon), Weapon.record(ammo)
    if not rules.matchesAmmo(wr.type, ar.type, W) then return end
    -- Requiem copies only the immutable ammo record; no third-party data is modified.
    local record = world.createRecord(Weapon.createRecordDraft({template=ar}))
    -- Physical Combat/tooltips resolve material/damage by canonical record ID.
    -- A shot carrier (including a recovered one) must retain its ammo metadata.
    origins[string.lower(record.id)]=origins[string.lower(ar.id)] or ar.id
    section:set('origins',origins)
    local carrier = world.createObject(record.id, 1)
    copyProperties(ammo, carrier)
    carrier:moveInto(Actor.inventory(actor))
    local r = {actor=actor, weapon=weapon, token=token, sourceAmmo=ammo,
        originalAmmoId=ammo.recordId, ammoId=record.id,
        procId=coat and coat.procId, keys=coat and coat.keys, paid=false, committed=false,
        createdAt=world.getSimulationTime()}
    reservations[key(actor)] = r
    actor:sendEvent('RequiemPoisonArmAmmo', {weapon=weapon, sourceAmmo=ammo, ammoId=record.id})
end
local function preserveIdentity(weapon)
    local record=Weapon.record(weapon)
    if tostring(record.mwscript or '')~='' or boundEquipment.weaponState(weapon) then return true end
    local entry=equipmentStats.getEntry(weapon)
    return entry and (entry.artifact==true or entry.preserveRecordId==true) or false
end
local function initialize(weapon, bottle, procId, charges)
    serial = serial + 1
    local token = tostring(serial)
    if weapon:hasScript(ITEM_SCRIPT) then weapon:removeScript(ITEM_SCRIPT) end
    weapon:addScript(ITEM_SCRIPT, {token=token})
    coats[token] = {weapon=weapon, charges=math.max(1, math.floor(charges)), keys=bottle.keys, name=bottle.name, procId=procId}
    items[key(weapon)] = token
    if origins[string.lower(weapon.recordId)] then
        coats[token].recordId=weapon.recordId
        recordTokens[string.lower(weapon.recordId)]=token
    end
    flush()
    return coats[token], token
end
local function finishCoating(weapon, bottle, procId, charges, actor)
    -- Keep protected originals; only split the uncoated remainder.
    local remainder=weapon.count>1 and weapon:split(weapon.count-1) or nil
    local coat,token=initialize(weapon,bottle,procId,charges)
    if remainder then remainder:moveInto(Actor.inventory(actor)) end
    if rules.isLauncher(Weapon.record(weapon).type,W) then arm(actor,weapon,coat,token) end
    return coat
end
local function queueIsolatedWeapon(actor,recordId)
    local carrier=world.createObject(recordId,1)
    carrier:addScript(ITEM_SCRIPT,{pendingRecordId=recordId})
    carrier:moveInto(Actor.inventory(actor))
end
local function startCoating(weapon,bottle,procId,charges,actor,item,consumed,recordId)
    if origins[string.lower(weapon.recordId)] or preserveIdentity(weapon) then
        finishCoating(weapon,bottle,procId,charges,actor)
        if item then item:remove(1) end
        notify(actor,'AlchemyPoisonApplied')
        return true
    end
    if not valid(actor) or weapon.parentContainer~=actor
        or Actor.getEquipment(actor)[SLOT.CarriedRight]~=weapon then return false end
    local record=world.createRecord(Weapon.createRecordDraft({template=Weapon.record(weapon)}))
    queueIsolatedWeapon(actor,record.id)
    origins[string.lower(record.id)]=weapon.recordId
    pendingCoatings[key(actor)]={actor=actor,source=weapon,recordId=record.id,
        sourceRecordId=weapon.recordId,bottle=bottle,procId=procId,charges=charges,
        item=item,consumed=consumed,potionId=recordId,createdAt=world.getSimulationTime()}
    flush()
    return true
end
local function applyBottle(item, actor, alreadyConsumed, recordId)
    recordId = recordId or item.recordId
    local record = Potion.records[recordId]
    local bottle = rules.bottle(record)
    if not bottle then return nil end
    if not types.Player.objectIsInstance(actor) then return false end
    if not alreadyConsumed and (not valid(item) or item.count<1 or item.parentContainer~=actor) then return false end
    local equipment = Actor.getEquipment(actor)
    local weapon = equipment[SLOT.CarriedRight]
    local failure
    if not valid(weapon) or weapon.count<1 or not Weapon.objectIsInstance(weapon)
        or not rules.canCoatType(Weapon.record(weapon).type,W) then failure='AlchemyPoisonNoWeapon'
    elseif coatFor(weapon) or pendingCoatings[key(actor)] then failure='AlchemyPoisonAlreadyCoated' end
    if failure then
        if alreadyConsumed then world.createObject(recordId,1):moveInto(Actor.inventory(actor)) end
        notify(actor,failure); return false
    end
    if not startCoating(weapon,bottle,applicationProc(actor,recordId,bottle),applicationCharges(actor),
        actor,not alreadyConsumed and item or nil,alreadyConsumed,recordId) then
        if alreadyConsumed then world.createObject(recordId,1):moveInto(Actor.inventory(actor)) end
        notify(actor,'AlchemyPoisonNoWeapon')
    end
    return false -- never run native potion consumption after successful coating
end
local function discardAbandoned(item)
    if valid(item) and item.count>0 and Weapon.objectIsInstance(item)
        and abandonedCoatings[string.lower(item.recordId)] then
        local abandoned=abandonedCoatings[string.lower(item.recordId)]
        abandonedCoatings[string.lower(item.recordId)]=nil
        item:remove()
        inventoryChanged(abandoned.actor)
        return true
    end
    return false
end
local function updateCoatings()
    for actorId,r in pairs(pendingCoatings) do
        local actorValid=valid(r.actor)
        local carrier=valid(r.carrier) and r.carrier.count>0 and r.carrier
            or actorValid and Actor.inventory(r.actor):find(r.recordId)
        local canceled=r.canceled or not actorValid or not valid(r.source) or r.source.count<1
            or r.source.parentContainer~=r.actor or Actor.getEquipment(r.actor)[SLOT.CarriedRight]~=r.source
            or Actor.stats.dynamic.health(r.actor).current<=0
            or (r.item and (not valid(r.item) or r.item.count<1 or r.item.parentContainer~=r.actor))
            or (valid(carrier) and carrier.parentContainer~=r.actor)
        if not canceled and r.recoverMove then
            -- Current native saves do not retain queued moveInto actions.
            -- Existing destinations win; otherwise reissue the unpaid move once.
            r.recoverMove=nil
            if not valid(carrier) then queueIsolatedWeapon(r.actor,r.recordId);r.createdAt=world.getSimulationTime() end
        end
        if not canceled and not valid(carrier)
            and world.getSimulationTime()-r.createdAt>cfg.ammoArmTimeoutSeconds then canceled=true end
        if canceled then
            if r.consumed and not r.refunded and actorValid then
                world.createObject(r.potionId,1):moveInto(Actor.inventory(r.actor));r.refunded=true
            end
            -- Cleanup follows the unique record through late moves/transfers;
            -- releasing the actor lock lets a later bottle be used normally.
            abandonedCoatings[string.lower(r.recordId)]={recordId=r.recordId,actor=r.actor}
            if not discardAbandoned(carrier) then inventoryChanged(r.actor) end
            pendingCoatings[actorId]=nil
        elseif valid(carrier) and carrier.count==1 and carrier.parentContainer==r.actor then
            -- Read properties AFTER arrival; moveInto clears native ownership.
            copyProperties(r.source,carrier)
            local selected=Actor.getSelectedEnchantedItem(r.actor)==r.source
            local theft=I.RequiemTheft
            local before=theft and theft.beforeReplacement(r.actor,r.sourceRecordId)
            r.source:remove(1)
            if before then theft.transfer(r.actor,r.sourceRecordId,r.recordId,1,before) end
            local coat=initialize(carrier,r.bottle,r.procId,r.charges)
            coat.equip={actor=r.actor,source=r.source,sourceRecordId=r.sourceRecordId,selectedEnchanted=selected}
            if r.item then r.item:remove(1) end
            pendingCoatings[actorId]=nil
            r.actor:sendEvent('RequiemPoisonWeaponReplaced',{source=r.source,recordId=r.recordId,
                sourceRecordId=r.sourceRecordId,selectedEnchanted=selected})
            notify(r.actor,'AlchemyPoisonApplied')
        end
    end
    -- Native inventory moves may not make an item active. The pending item
    -- callback covers world/containers; actor inventories are also reconciled.
    for _,abandoned in pairs(abandonedCoatings) do
        if valid(abandoned.actor) then
            discardAbandoned(Actor.inventory(abandoned.actor):find(abandoned.recordId))
        end
    end
end
local function paySourceAmmo(r)
    if r.paid then return true end
    if not valid(r.sourceAmmo) or r.sourceAmmo.count<1 or r.sourceAmmo.parentContainer~=r.actor then
        cancel(r); return false
    end
    r.sourceAmmo:remove(1); r.paid=true
    r.actor:sendEvent('RequiemPoisonAmmoArmed', {ammoId=r.ammoId})
    return true
end
local function onHit(data)
    if not data or not valid(data.actor) or not valid(data.target) then return end
    if data.sourceType == 'ranged' then
        local r = reservations[key(data.actor)]
        if r and not r.canceled and data.ammo==r.ammoId and r.arrived
            and (not valid(r.carrier) or r.carrier.count==0) and paySourceAmmo(r) then launch(r) end
        local shot = projectiles[data.ammo]
        if not shot or shot.actor ~= data.actor or shot.expires < world.getSimulationTime() then return end
        projectiles[data.ammo] = nil -- one projectile can never proc twice or empower a recovered arrow
        if shot.bow and I.RequiemEnchanting then I.RequiemEnchanting.hitBowShot(data,shot.bow) end
        if shot.procId then data.target:sendEvent('RequiemWeaponPoisonPayload', {actor=data.actor, procId=shot.procId}) end
        return
    end
    if data.sourceType ~= 'melee' or not valid(data.weapon) then return end
    local coat, token = coatFor(data.weapon)
    if not coat or not rules.spend(coat) then return end
    data.target:sendEvent('RequiemWeaponPoisonPayload', {actor=data.actor, procId=coat.procId})
    clearEmpty(token); flush()
end
local function onAck(data)
    local r = data and valid(data.actor) and reservations[key(data.actor)]
    if not r or r.ammoId ~= data.ammoId then return end
    if r.canceled or data.ok ~= true then cancel(r); return end
    if r.paid then return end
    r.reduction=data.reduction or r.reduction
    local carrier=data.carrier or r.carrier
    local released = data.released==true and r.releaseAt and r.arrived
        and (not valid(r.carrier) or r.carrier.count==0)
    if not released then
        if not valid(carrier) or carrier.count<1 or carrier.recordId~=r.ammoId
            or carrier.parentContainer~=r.actor or Actor.getEquipment(r.actor)[SLOT.Ammunition]~=carrier then
            cancel(r); return
        end
        r.carrier=carrier; r.arrived=true
    end
    if not paySourceAmmo(r) then return end
    if released then launch(r) end
end
local function onRelease(data)
    local r = data and valid(data.actor) and reservations[key(data.actor)]
    if r and not r.canceled and r.ammoId == data.ammoId then
        r.releaseAt=world.getSimulationTime();r.reduction=data.reduction or r.reduction
    end
end
local function onUpdate()
    updateCoatings()
    if world.isWorldPaused() then return end
    local now=world.getSimulationTime()
    for actorId,r in pairs(reservations) do
        if valid(r.actor) and not r.arrived then
            local carrier=Actor.inventory(r.actor):find(r.ammoId)
            if valid(carrier) then r.carrier=carrier; r.arrived=true end
        end
        if r.canceled then
            if not valid(r.actor) or restoreAmmo(r) then reservations[actorId]=nil end
        elseif valid(r.actor) and Actor.stats.dynamic.health(r.actor).current<=0 then cancel(r)
        elseif valid(r.actor) then
            local eq=Actor.getEquipment(r.actor)
            if r.paid and r.releaseAt and (not valid(r.carrier) or r.carrier.count==0) then launch(r)
            elseif (not r.paid and now-r.createdAt>cfg.ammoArmTimeoutSeconds)
                or eq[SLOT.CarriedRight] ~= r.weapon or (r.paid and eq[SLOT.Ammunition] ~= r.carrier
                and valid(r.carrier) and r.carrier.count>0) then cancel(r)
            elseif r.releaseAt and now-r.releaseAt>cfg.releaseConfirmationSeconds then r.releaseAt=nil end
        else reservations[actorId]=nil end
    end
    for ammoId,shot in pairs(projectiles) do
        if now>shot.expires or (valid(shot.actor) and Actor.inventory(shot.actor):countOf(ammoId)>0) then
            projectiles[ammoId]=nil
        end
    end
    for _, actor in ipairs(world.activeActors) do
        local equipment=Actor.getEquipment(actor)
        local weapon=equipment[SLOT.CarriedRight]
        if valid(weapon) and Weapon.objectIsInstance(weapon) then
            local coat,token=coatFor(weapon)
            if (coat or bowRules.source(weapon)) and Actor.stats.dynamic.health(actor).current>0
                and rules.isLauncher(Weapon.record(weapon).type,W) then arm(actor,weapon,coat,token) end
        end
    end
end
if I.ItemUsage then
    I.ItemUsage.addHandlerForType(Potion,function(item,actor)
        local marker = storage.globalSection('RequiemPotionNormalization'):getCopy('markerId')
        if marker then
            local ok, soul = pcall(function() return Item.itemData(item).soul end)
            if ok and string.lower(tostring(soul or '')) == string.lower(marker) then return false end
        end
        if rules.bottle(Potion.record(item)) then return applyBottle(item,actor,false) end
    end)
end
return {
    interfaceName='RequiemWeaponPoison',
    interface={
        isCoatedWeapon=function(weapon) return coatFor(weapon)~=nil end,
        -- Future NPC preparation / authored fixtures can supply an existing bottle.
        -- This does not enable NPC auto-coating or grant perks/extra charges.
        coatExistingWeapon=function(weapon,potionId)
            if not valid(weapon) or weapon.count<1 or not Weapon.objectIsInstance(weapon) or coatFor(weapon) then return false end
            if not rules.canCoatType(Weapon.record(weapon).type,W) then return false end
            local bottle=rules.bottle(Potion.records[potionId]); if not bottle then return false end
            local actor=weapon.parentContainer
            if not valid(actor) or not Actor.objectIsInstance(actor) or pendingCoatings[key(actor)] then return false end
            return startCoating(weapon,bottle,applicationProc(actor,potionId,bottle),applicationCharges(actor),actor)
        end,
    },
    engineHandlers={
        onUpdate=onUpdate,
        onNewGame=function() coats={};items={};reservations={};projectiles={};procCache={};serial=0;playerPoisonPractical=false;origins={};recordTokens={};pendingCoatings={};abandonedCoatings={};flush() end,
        onPlayerAdded=function() flush() end,
        onItemActive=function(item)
            -- A native projectile is not a GameObject. Once a recoverable arrow
            -- becomes an inventory/world item, it is no longer that live shot.
            if discardAbandoned(item) then return end
            if valid(item) and Weapon.objectIsInstance(item) then projectiles[item.recordId]=nil end
        end,
        onSave=function() return {coats=coats,items=items,reservations=reservations,projectiles=projectiles,procCache=procCache,serial=serial,playerPoisonPractical=playerPoisonPractical,origins=origins,recordTokens=recordTokens,pendingCoatings=pendingCoatings,abandonedCoatings=abandonedCoatings} end,
        onLoad=function(s)
            s=s or {};coats=s.coats or {};items=s.items or {};reservations=s.reservations or {}
            projectiles=s.projectiles or {};procCache=s.procCache or {};serial=s.serial or 0
            playerPoisonPractical=s.playerPoisonPractical==true
            origins=s.origins or {};recordTokens=s.recordTokens or {};pendingCoatings=s.pendingCoatings or {};abandonedCoatings=s.abandonedCoatings or {};flush()
            for _,r in pairs(pendingCoatings) do r.recoverMove=true end
            for _,coat in pairs(coats) do
                local e=coat.equip
                if e and valid(e.actor) then e.actor:sendEvent('RequiemPoisonWeaponReplaced',
                    {source=e.source,sourceRecordId=e.sourceRecordId,recordId=coat.recordId,selectedEnchanted=e.selectedEnchanted}) end
            end
            for _,r in pairs(reservations) do
                if valid(r.actor) then
                    if r.canceled then
                        r.actor:sendEvent('RequiemPoisonAmmoFinished', {ammoId=r.ammoId,originalAmmoId=r.originalAmmoId})
                    else
                        r.actor:sendEvent('RequiemPoisonRestoreAmmoReservation', {weapon=r.weapon,
                            sourceAmmo=r.sourceAmmo,carrier=r.carrier,ammoId=r.ammoId,paid=r.paid})
                    end
                end
            end
        end,
    },
    eventHandlers={
        RequiemAlchemyPerkCapChanged=function(d)
            if d and valid(d.actor) and types.Player.objectIsInstance(d.actor) then
                playerPoisonPractical=d.poisonPractical==true
            end
        end,
        RequiemPoisonPendingWeaponRegistered=function(d)
            if not d or not valid(d.item) or d.item.count<1 or not Weapon.objectIsInstance(d.item) then return end
            if discardAbandoned(d.item) then return end
            for _,r in pairs(pendingCoatings) do
                if r.recordId==d.item.recordId then r.carrier=d.item;return end
            end
        end,
        RequiemPoisonWeaponReplacementDone=function(d)
            local token=d and recordTokens[string.lower(d.recordId)]
            local coat=token and coats[token]
            if coat and coat.equip and coat.equip.actor==d.actor then coat.equip=nil end
        end,
        RequiemPoisonHit=onHit,
        RequiemPoisonAmmoEnchanting=function(data)
            local r=data and valid(data.actor) and reservations[key(data.actor)]
            if r and r.ammoId==data.ammoId and not r.committed then r.reduction=data.reduction end
        end,
        RequiemPoisonAmmoAck=onAck,
        RequiemPoisonAmmoRelease=onRelease,
        RequiemPoisonConsumed=function(d) if d and valid(d.actor) and d.recordId then applyBottle(nil,d.actor,true,d.recordId) end end,
        RequiemPoisonItemRegistered=function(d)
            local coat=d and coats[d.token]
            if coat and valid(d.item) and d.item.count>0 and Weapon.objectIsInstance(d.item)
                and (not coat.recordId or coat.recordId==d.item.recordId) then
                items[key(d.item)]=d.token; coat.weapon=d.item
                if coat.charges==0 and d.item:hasScript(ITEM_SCRIPT) then d.item:removeScript(ITEM_SCRIPT) end
                flush()
            end
        end,
    },
}
