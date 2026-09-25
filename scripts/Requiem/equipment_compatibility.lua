-- Morrowind Requiem v0.90c
-- Shield/off-hand compatibility policy.
-- A shield is a companion to a one-handed melee weapon only. Two-handed
-- weapons, ranged weapons, thrown weapons and bare hands require the left hand
-- to be free. This state reconciler intentionally works after all equip paths
-- (inventory, quick keys, scripts), so no individual UI path can bypass it.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local types = require('openmw.types')
local ui = require('openmw.ui')
local core = require('openmw.core')
local balance = require('scripts.Requiem.balance_config')

local Actor = types.Actor
local Armor = types.Armor
local Weapon = types.Weapon
local self = require('openmw.self')

local cfg = (((balance.combat or {}).equipmentCompatibility) or {})
local TAG = '[Requiem:EquipmentCompatibility]'
local l10n = core.l10n('Requiem')

local ALLOWED_WITH_SHIELD = {
    [Weapon.TYPE.ShortBladeOneHand] = true,
    [Weapon.TYPE.LongBladeOneHand] = true,
    [Weapon.TYPE.AxeOneHand] = true,
    [Weapon.TYPE.BluntOneHand] = true,
}

local previousRightId = nil
local previousLeftId = nil
local initialized = false
local reconciliationInProgress = false

local function itemId(item)
    if not item then return nil end
    local ok, id = pcall(function() return item.id end)
    if ok and id then return tostring(id) end
    return nil
end

local function isShield(item)
    return item ~= nil and Armor.objectIsInstance(item)
end

local function isAllowedRightHand(item)
    if not item or not Weapon.objectIsInstance(item) then return false, 'unarmed' end
    local ok, record = pcall(Weapon.record, item)
    if not ok or not record then return false, 'unknown_weapon' end
    if ALLOWED_WITH_SHIELD[record.type] then return true, 'one_handed' end
    return false, tostring(record.type)
end

local function getEquipment()
    local ok, equipment = pcall(Actor.getEquipment, self)
    if ok and type(equipment) == 'table' then return equipment end
    return nil
end

local function unequipShield(equipment, left, right, reason, showAttemptMessage)
    equipment[Actor.EQUIPMENT_SLOT.CarriedLeft] = nil
    reconciliationInProgress = true
    local ok, err = pcall(Actor.setEquipment, self, equipment)
    reconciliationInProgress = false

    if not ok then
        if requiemDebugEnabled() then print(string.format('%s FAILED | shield=%s right=%s reason=%s error=%s',
            TAG, tostring(itemId(left)), tostring(itemId(right)), tostring(reason), tostring(err))) end
        return false
    end

    if showAttemptMessage and cfg.showRejectedEquipMessage ~= false then
        pcall(ui.showMessage, l10n('ShieldRequiresOneHandedWeapon'))
    end

    if requiemDebugEnabled() then print(string.format('%s SHIELD UNEQUIPPED | shield=%s right=%s reason=%s message=%s',
        TAG, tostring(itemId(left)), tostring(itemId(right)), tostring(reason), tostring(showAttemptMessage))) end
    return true
end

local function reconcile()
    if cfg.shieldRequiresOneHandedWeapon == false or reconciliationInProgress then return end

    local equipment = getEquipment()
    if not equipment then return end

    local right = equipment[Actor.EQUIPMENT_SLOT.CarriedRight]
    local left = equipment[Actor.EQUIPMENT_SLOT.CarriedLeft]
    local rightId = itemId(right)
    local leftId = itemId(left)

    if not initialized then
        initialized = true
        previousRightId = rightId
        previousLeftId = leftId
    end

    if isShield(left) then
        local allowed, reason = isAllowedRightHand(right)
        if not allowed then
            -- Only show a rejection message when the right hand did not change but
            -- a shield newly appeared in the left hand. Switching from 1H+shield
            -- to a 2H/ranged/unarmed state silently removes the old shield.
            local shieldEquipAttempt = previousRightId == rightId and previousLeftId ~= leftId
            local removed = unequipShield(equipment, left, right, reason, shieldEquipAttempt)
            if removed then leftId = nil end
        end
    end

    previousRightId = rightId
    previousLeftId = leftId
end

local function onUpdate()
    reconcile()
end

return {
    engineHandlers = {
        onUpdate = onUpdate,
    },
}
