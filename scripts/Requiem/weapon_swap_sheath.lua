-- Morrowind Requiem v0.96z80zh
-- Native-state-driven sheathe -> equip -> draw presentation for ordinary weapons.
-- Adapted to Requiem from the user-provided "Weapons Sheath When Equip Change
-- OpenMW 1.1.0" reference. Lockpicks/probes are intentionally excluded here;
-- the Requiem lock minigame owns their swap presentation separately.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local types = require('openmw.types')
local self = require('openmw.self')
local anim = require('openmw.animation')
local I = require('openmw.interfaces')
local balance = require('scripts.Requiem.balance_config')

local Actor = types.Actor
local STANCE = Actor.STANCE
local SLOT = Actor.EQUIPMENT_SLOT
local cfg = (((balance.combat or {}).weaponSwapPresentation) or {})
local TAG = '[Requiem:WeaponSwap] '

local PHASE = {
    IDLE = 'idle',
    SHEATHING = 'sheathing',
    POST_UNREADY = 'postUnreadyPause',
    EQUIP_NEW = 'equipNew',
    POST_EQUIP = 'postEquipPause',
    DRAWING = 'drawing',
}

local state = {
    phase = PHASE.IDLE,
    timer = 0.0,
    drawRetryTimer = 0.0,
    oldItem = nil,
    newItem = nil,
}

local lastWeapon = nil
local lastStance = STANCE.Nothing

local function debugLog(fmt, ...)
    if cfg.debug == true then
        if requiemDebugEnabled() then print(string.format(TAG .. fmt, ...)) end
    end
end

local function numberSetting(key, fallback, minimum, maximum)
    local value = tonumber(cfg[key])
    if value == nil then value = fallback end
    if minimum ~= nil then value = math.max(minimum, value) end
    if maximum ~= nil then value = math.min(maximum, value) end
    return value
end

local function itemId(item)
    return (item and item.recordId) or '<none>'
end

local function getCarriedRight()
    local equipment = Actor.getEquipment(self)
    return equipment and equipment[SLOT.CarriedRight] or nil
end

local function isOrdinaryWeapon(obj)
    if obj == nil then return false end
    local ok, yes = pcall(types.Weapon.objectIsInstance, obj)
    return ok and yes == true
end

local function sameItem(a, b)
    if a == nil or b == nil then return a == b end
    if a == b then return true end
    return a.recordId and b.recordId and a.recordId == b.recordId
end

local function setEquipmentSlot(slot, item)
    local equipment = Actor.getEquipment(self)
    equipment[slot] = item
    Actor.setEquipment(self, equipment)
end

local function applyTransitionAnimationSpeed()
    local speed = numberSetting('animationSpeed', 1.0, 0.1, 2.0)
    if speed == 1.0 or not anim.hasAnimation(self) then return end

    local touched = {}
    local groups = {
        anim.BONE_GROUP.Torso,
        anim.BONE_GROUP.LeftArm,
        anim.BONE_GROUP.RightArm,
    }
    for _, boneGroup in ipairs(groups) do
        local ok, groupName = pcall(anim.getActiveGroup, self, boneGroup)
        if ok and groupName and not touched[groupName] then
            touched[groupName] = true
            local okSpeed, currentSpeed = pcall(anim.getSpeed, self, groupName)
            if okSpeed and currentSpeed ~= nil then
                pcall(anim.setSpeed, self, groupName, speed)
            end
        end
    end
end

local function requestDraw()
    Actor.setStance(self, STANCE.Weapon)
    state.drawRetryTimer = 0.0
end

local function equipNewWeapon(item)
    -- Match the reference mod: ask the native UseItem path to equip the target
    -- while the actor is already fully sheathed. This gives OpenMW and equipment
    -- compatibility mods the same event sequence as a normal player equip.
    core.sendGlobalEvent('UseItem', { object = item, actor = self })
end

local function resetState(reason)
    if reason then debugLog('RESET | reason=%s', tostring(reason)) end
    state.phase = PHASE.IDLE
    state.timer = 0.0
    state.drawRetryTimer = 0.0
    state.oldItem = nil
    state.newItem = nil
    lastWeapon = getCarriedRight()
    lastStance = Actor.getStance(self)
end

local function abortSwap(reason)
    debugLog('ABORT | reason=%s | phase=%s', tostring(reason or '?'), tostring(state.phase))
    resetState()
end

local function startSwap(oldItem, newItem)
    debugLog('START | from=%s | to=%s', itemId(oldItem), itemId(newItem))
    state.phase = PHASE.SHEATHING
    state.timer = 0.0
    state.drawRetryTimer = 0.0
    state.oldItem = oldItem
    state.newItem = newItem

    -- The player's equip action already replaced CarriedRight. Restore the old
    -- drawn weapon first so OpenMW can visibly play its normal sheathe animation.
    setEquipmentSlot(SLOT.CarriedRight, oldItem)
    Actor.setStance(self, STANCE.Nothing)
end

local function advance(dt)
    state.timer = state.timer + dt
    local maxPhase = numberSetting('maxPhaseSeconds', 4.0, 0.5, 10.0)
    if state.timer > maxPhase then
        abortSwap('phase-timeout')
        return
    end

    local stance = Actor.getStance(self)

    if state.phase == PHASE.SHEATHING then
        applyTransitionAnimationSpeed()
        if stance == STANCE.Nothing then
            debugLog('SHEATHED | item=%s', itemId(state.oldItem))
            state.phase = PHASE.POST_UNREADY
            state.timer = 0.0
        end
        return
    end

    if state.phase == PHASE.POST_UNREADY then
        -- One real update with Nothing stance lets the old weapon presentation
        -- settle before native equip of the replacement.
        state.phase = PHASE.EQUIP_NEW
        state.timer = 0.0
        return
    end

    if state.phase == PHASE.EQUIP_NEW then
        equipNewWeapon(state.newItem)
        debugLog('EQUIP REQUEST | item=%s', itemId(state.newItem))
        state.phase = PHASE.POST_EQUIP
        state.timer = 0.0
        return
    end

    if state.phase == PHASE.POST_EQUIP then
        if not sameItem(getCarriedRight(), state.newItem) then
            if state.timer >= numberSetting('equipFallbackSeconds', 0.5, 0.05, 2.0) then
                debugLog('EQUIP FALLBACK | item=%s', itemId(state.newItem))
                setEquipmentSlot(SLOT.CarriedRight, state.newItem)
                state.timer = 0.0
            end
            return
        end

        -- User expectation: once the old weapon is fully sheathed, the newly
        -- selected weapon should begin drawing immediately. Default delay is 0.
        local delay = numberSetting('transitionDelay', 0.0, 0.0, 2.0)
        if state.timer >= delay then
            requestDraw()
            debugLog('DRAW REQUEST | item=%s', itemId(state.newItem))
            state.phase = PHASE.DRAWING
            state.timer = 0.0
        end
        return
    end

    if state.phase == PHASE.DRAWING then
        applyTransitionAnimationSpeed()
        if stance == STANCE.Weapon then
            debugLog('DRAW COMPLETE | item=%s', itemId(state.newItem))
            resetState()
            return
        end

        state.drawRetryTimer = state.drawRetryTimer + dt
        local retry = numberSetting('drawRetryInterval', 0.15, 0.02, 1.0)
        if state.drawRetryTimer >= retry then
            debugLog('DRAW RETRY | item=%s | stance=%s', itemId(state.newItem), tostring(stance))
            requestDraw()
        end
    end
end

local function onUpdate(dt)
    if cfg.enabled == false then
        if state.phase ~= PHASE.IDLE then
            abortSwap('disabled')
        else
            lastWeapon = getCarriedRight()
            lastStance = Actor.getStance(self)
        end
        return
    end

    if state.phase ~= PHASE.IDLE then
        advance(dt)
        return
    end

    local stance = Actor.getStance(self)
    local weapon = getCarriedRight()

    -- Item-origin binding transforms this exact drawn source in place. The
    -- bound owner already equips the replacement; restoring/sheathing the old
    -- item here would interrupt its cast recovery and force a second draw.
    local bound = I.RequiemBoundWeapons
    if bound and bound.isEnchantmentReplacement
        and bound.isEnchantmentReplacement(weapon, lastWeapon)
    then
        lastWeapon = weapon
        lastStance = stance
        return
    end

    -- Only ordinary weapons are handled here. Requiem's lockpick minigame owns
    -- Lockpick/Probe swaps so the two state machines can never fight each other.
    if lastStance == STANCE.Weapon
        and lastWeapon ~= nil
        and weapon ~= nil
        and isOrdinaryWeapon(weapon)
        and isOrdinaryWeapon(lastWeapon)
        and not sameItem(weapon, lastWeapon)
    then
        startSwap(lastWeapon, weapon)
        return
    end

    lastWeapon = weapon
    lastStance = stance
end

local function onLoad()
    resetState()
    debugLog('READY | right=%s | stance=%s', itemId(lastWeapon), tostring(lastStance))
end

return {
    engineHandlers = {
        onUpdate = onUpdate,
        onInit = onLoad,
        onLoad = onLoad,
        onSave = function() return nil end,
    },
}
