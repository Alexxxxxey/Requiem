-- Capture a native inventory / Requiem Favorites use before OpenMW changes the
-- hand. The player runs the animation. Commit the latest accepted choice once.
local types = require('openmw.types')
local I = require('openmw.interfaces')
local Actor, Weapon = types.Actor, types.Weapon
local cfg = require('scripts.Requiem.balance_config').combat.weaponSwapPresentation
local serial, pending = 0, nil

I.ItemUsage.addHandlerForType(Weapon, function(item, actor, options)
    if not cfg.enabled or not types.Player.objectIsInstance(actor)
        or item.parentContainer ~= actor or item.count <= 0 then return end
    local kind = Weapon.record(item).type
    if kind == Weapon.TYPE.Arrow or kind == Weapon.TYPE.Bolt then return end
    local old = Actor.getEquipment(actor, Actor.EQUIPMENT_SLOT.CarriedRight)
    if not old or not Weapon.objectIsInstance(old) then return end
    if not pending and (Actor.getStance(actor) ~= Actor.STANCE.Weapon or old == item) then return end
    serial = serial + 1
    pending = serial
    actor:sendEvent('RequiemWeaponSwapRequest', {source=old, item=item, ticket=serial, force=options.force})
    return false
end)

-- OpenMW dispatches global event handlers in reverse load order. Check our
-- deferred use in that very dispatch, before the stock ItemUsage handler.
local function beforeUse(data)
    if not data.requiemSwapSource then return end
    if data.requiemSwapTicket ~= pending then return false end
    pending = nil
    local item, actor = data.object, data.actor
    if not item:isValid() or item.count <= 0 or item.parentContainer ~= actor
        or Actor.getStance(actor) ~= Actor.STANCE.Nothing
        or Actor.getEquipment(actor, Actor.EQUIPMENT_SLOT.CarriedRight) ~= data.requiemSwapSource then
        return false
    end
end

return {
    eventHandlers = {
        UseItem=beforeUse,
        RequiemWeaponSwapCancel=function(data)
            if data.ticket == pending then pending = nil end
        end,
    },
    engineHandlers = {
        onSave=function() return {serial=serial, pending=pending} end,
        onLoad=function(data) serial, pending = data and data.serial or 0, data and data.pending end,
    },
}
