-- Morrowind Requiem v0.96z81hp2
-- Actor-local Bound Weapon lifecycle: detect spell marker, create/equip temporary
-- weapon, provide temporary ammunition, remove everything when spell ends or a
-- different Bound Weapon is cast.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local Actor = types.Actor
local Item = types.Item
local catalog = require('scripts.Requiem.spell_catalog')
local equipCfg = require('scripts.Requiem.balance_config').magic.conjuration.boundWeaponEquip

local controller = I.AnimationController
local animation = controller and controller.addPlayBlendedAnimationHandler and require('openmw.animation')
local dismissSuffix = {weapononehand='one', weapononehand1='one', weapontwohand='two',
    weapontwowide='wide', bowandarrow='bow'}
local recovery

local TAG = '[Requiem:BoundWeapons]'
local SLOT = Actor.EQUIPMENT_SLOT

local seen = {}
local current = nil
local serial = 0
local initialized = false
local weaponStanceGuard = 0.0
local scanElapsed = 0.0
local lifecycleElapsed = 0.0

-- ActiveSpells/equipment access crosses the Lua<->engine boundary and used to
-- run every frame for every NPC.  That generated enough temporary objects to
-- cause periodic Lua GC hitches.  Bound lifecycle does not need frame-rate
-- polling: 100 ms for the player and 250 ms for NPCs is effectively instant.
local PLAYER_SCAN_INTERVAL = 0.10
local NPC_SCAN_INTERVAL = 0.25
local LIFECYCLE_CHECK_INTERVAL = 0.10


local function keepBoundEnchantmentCharged(item)
    if not item or not item.isValid or not item:isValid() then return end
    pcall(function()
        local data = Item.itemData(item)
        if data then
            -- OpenMW treats nil as an unbounded/full charge state. A numeric 1
            -- is only one point of charge and is consumed almost immediately.
            -- v0.96z81hm: charge is intentionally huge; no per-frame reset needed.
            -- Keep existing value untouched.
        end
    end)
end

local function metaFor(id)
    local raw = tostring(id or '')
    local itemProfile = require('scripts.Requiem.staff_profiles').byBoundMarker(raw)
    if itemProfile then return catalog.get(itemProfile.spellId), itemProfile end
    local base = raw:gsub('_mystic_binding_%d+$', '')
    base = base:gsub('_mystic_binding$', '') -- old debug-save compatibility
    local m = catalog.get(base)
    if m and m.implemented ~= false and catalog.hasTag(m, 'boundWeapon') then return m end
    return nil
end

local function perkActive(id)
    local api = I.RequiemPerks
    if not api or type(api.isActive) ~= 'function' then return false end
    local ok, v = pcall(api.isActive, id)
    return ok and v == true
end

local function activeById(activeSpellId)
    local wanted = tostring(activeSpellId or '')
    if wanted == '' then return nil end
    for _, a in pairs(Actor.activeSpells(self)) do
        if tostring(a.activeSpellId or '') == wanted then return a end
    end
    return nil
end

local function removeActiveMarker(activeSpellId)
    local wanted = tostring(activeSpellId or '')
    if wanted == '' then return end
    local active = Actor.activeSpells(self)
    for _, a in pairs(active) do
        if tostring(a.activeSpellId or '') == wanted then
            pcall(function() active:remove(a.activeSpellId) end)
            return
        end
    end
end

local function stopRecovery()
    if recovery and animation.hasAnimation(self) then animation.cancel(self, recovery) end
    recovery = nil
end

local function requestCleanup(reason, removeMarker)
    if not current then return end
    if reason ~= 'sheathed' then stopRecovery() end
    if removeMarker then removeActiveMarker(current.activeSpellId) end
    if current.restoreEquipment and not current.equipmentDisplaced
        and reason ~= 'switched' and reason ~= 'equipment-displaced' then
        local eq = Actor.getEquipment(self)
        local owned = {[SLOT.CarriedRight]=current.item, [SLOT.Ammunition]=current.ammo}
        local changed = false
        for slot, previous in pairs(current.restoreEquipment) do
            local temporary = owned[slot]
            -- Restore only slots still owned by this summon, never a later
            -- manual equipment choice or an original item no longer carried.
            if temporary and (eq[slot] == temporary
                or (not temporary:isValid() and eq[slot] == nil)) then
                if previous == false then
                    eq[slot] = nil; changed = true
                elseif previous:isValid()
                    and (previous.parentContainer == self
                        or (self.object and previous.parentContainer == self.object)) then
                    eq[slot] = previous; changed = true
                end
            end
        end
        if changed then Actor.setEquipment(self, eq) end
    end
    core.sendGlobalEvent('RequiemBoundWeaponCleanup', {
        actor=self, token=current.token, item=current.item, ammo=current.ammo,
    })
    if requiemDebugEnabled() then print(string.format('%s END | spell=%s reason=%s', TAG, tostring(current.spellId), tostring(reason))) end
    current = nil
    weaponStanceGuard = 0
end

-- The native group still sends its real equipment keys. Match its detach to the
-- side sweep so the engine hides the held mesh on exactly the opening hand.
local function onTransfer(group, options)
    if options.skip then return end
    if (dismissSuffix[group] or group == 'crossbow' or group == 'throwweapon' or group == 'spellcast'
        or group == 'handtohand') and options.startKey == 'equip start' then
        stopRecovery()
        if current then current.dismissNative, current.dismissWait = nil, nil end
        return
    end
    local suffix = dismissSuffix[group]
    if not suffix or options.startKey ~= 'unequip start' or options.stopKey ~= 'unequip stop'
        or not current or current.equipRemaining or weaponStanceGuard > 0
        or current.equipmentDisplaced or not current.item
        or Actor.getEquipment(self, SLOT.CarriedRight) ~= current.item then return end
    local clip = 'rqbounddismiss'..suffix
    if not animation.hasGroup(self, clip) then return end
    local first = animation.getTextKeyTime(self, group..': unequip start')
    local detach = animation.getTextKeyTime(self, group..': unequip detach')
    local start = animation.getTextKeyTime(self, clip..': start')
    local release = animation.getTextKeyTime(self, clip..': release')
    if not first or first < 0 or not detach or detach <= first or not start or start < 0
        or not release or release <= start then return end
    stopRecovery()
    local speed = options.speed or 1
    local mask = animation.BLEND_MASK.RightArm
    if suffix ~= 'one' then mask = mask + animation.BLEND_MASK.LeftArm end
    options.speed = speed * (detach-first)/(release-start)
    options.blendMask = mask
    controller.playBlendedAnimation(clip, {priority=animation.PRIORITY.Block, blendMask=mask,
        speed=speed, loops=0, autoDisable=true})
    recovery = clip
    current.dismissNative, current.dismissWait = group, 0
end

local function onTransferKey(group, key)
    if not current or not current.dismissNative then return end
    local nativeDetach = current.dismissNative == group and key == 'unequip detach'
    local handRelease = recovery == group and key == 'release'
    if not nativeDetach and not handRelease then return end
    local swap = I.RequiemWeaponSwap
    if swap and swap.isSwitchingFrom(current.item) then
        -- The swap transaction still needs the old instance in the slot to
        -- validate the queued selection. Its commit releases our item and ammo.
        current.switchingWeapon = true
        if swap.boundWeaponReleased then swap.boundWeaponReleased(current.item, current.dismissNative) end
        return
    end
    requestCleanup('sheathed', true)
end

if animation then
    controller.addPlayBlendedAnimationHandler(onTransfer)
    controller.addTextKeyHandler('', onTransferKey)
end

local function requestCreate(meta, activeSpell, itemProfile)
    if current then requestCleanup('switched', true) end
    stopRecovery()
    serial = serial + 1
    local token = string.format('rqbw:%s:%d', tostring(self.id), serial)
    local traits = {
        mysticMaelstrom=perkActive('requiem.conjuration.mystic_maelstrom'),
        mysticBanishment=perkActive('requiem.conjuration.mystic_banishment'),
        mysticDisruption=perkActive('requiem.conjuration.mystic_disruption'),
    }
    current = {
        token=token, spellId=meta.id, activeSpellId=tostring(activeSpell.activeSpellId or ''),
        pending=true, item=nil, ammo=nil,
        traits=traits,
    }
    if itemProfile then
        local eq = Actor.getEquipment(self)
        local original = eq[SLOT.CarriedRight]
        if require('scripts.Requiem.staff_profiles').forItem(original) == itemProfile then
            current.restoreEquipment = {
                [SLOT.CarriedRight]=original, [SLOT.Ammunition]=eq[SLOT.Ammunition] or false,
            }
        end
    end
    local itemId=itemProfile and itemProfile.boundItemId or meta.boundItemId
    core.sendGlobalEvent('RequiemBoundWeaponCreate', {
        actor=self, token=token, spellId=meta.id, activeSpellId=current.activeSpellId,
        itemId=itemId, ammoId=meta.boundAmmoId, ammoCount=meta.boundAmmoCount,
        mysticMaelstrom=traits.mysticMaelstrom,
        mysticBanishment=traits.mysticBanishment,
        mysticDisruption=traits.mysticDisruption,
    })
    if requiemDebugEnabled() then print(string.format('%s CAST | spell=%s rank=%s item=%s activeSpellId=%s', TAG, meta.id, tostring(meta.rank), tostring(itemId), current.activeSpellId)) end
end

local function onCreated(data)
    if type(data) ~= 'table' or not current or tostring(data.token or '') ~= current.token then
        -- Late result from a spell already replaced: do not leak the generated item.
        if type(data) == 'table' and (data.item or data.ammo) then
            core.sendGlobalEvent('RequiemBoundWeaponCleanup', { actor=self, token=data.token, item=data.item, ammo=data.ammo })
        end
        return
    end
    if data.ok ~= true then
        if requiemDebugEnabled() then print(string.format('%s CREATE FAILED | spell=%s reason=%s retry=%s', TAG, tostring(current.spellId), tostring(data.reason), tostring(data.retry == true))) end
        local retry = data.retry == true
        local activeSpellId = current.activeSpellId
        current = nil
        if retry and activeSpellId ~= '' then seen[activeSpellId] = nil end
        return
    end
    if not activeById(current.activeSpellId) then
        core.sendGlobalEvent('RequiemBoundWeaponCleanup', { actor=self, token=current.token, item=data.item, ammo=data.ammo })
        current = nil
        return
    end

    current.pending = false
    current.item, current.ammo = data.item, data.ammo
    keepBoundEnchantmentCharged(current.item)
    local eq = Actor.getEquipment(self)
    eq[SLOT.CarriedRight] = data.item
    if data.ammo then eq[SLOT.Ammunition] = data.ammo end
    local ok, err = pcall(Actor.setEquipment, self, eq)
    -- setEquipment is applied through the engine; do not draw the old slot
    -- in the same callback. Confirm the concrete instance on a later update.
    current.equipRemaining = equipCfg.confirmationTimeoutSeconds
    current.equipRetry = equipCfg.retrySeconds
    weaponStanceGuard = 0
    if requiemDebugEnabled() then print(string.format('%s EQUIP REQUEST | spell=%s item=%s ok=%s error=%s',
        TAG,current.spellId,tostring(data.item and data.item.id),tostring(ok),tostring(err))) end

end

local function scan()
    local active = Actor.activeSpells(self)
    local foundCurrent = false
    for _, a in pairs(active) do
        local aid = tostring(a.activeSpellId or '')
        local meta, itemProfile = metaFor(a.id)
        if meta and aid ~= '' then
            if current and aid == current.activeSpellId then foundCurrent = true end
            if not seen[aid] then
                seen[aid] = true
                requestCreate(meta, a, itemProfile)
                foundCurrent = true
            end
        end
    end
    -- We already enumerated Actor.activeSpells above; do not cross the engine
    -- boundary a second time just to prove the same marker is gone.
    if current and not foundCurrent then
        requestCleanup('duration-expired', false)
    end
end

local function onInit()
    seen = {}
    current = nil
    serial = 0
    initialized = false
    weaponStanceGuard = 0.0
    scanElapsed = 0.0
    lifecycleElapsed = 0.0
    core.sendGlobalEvent('RequiemBoundWeaponPurge', { actor=self, reply=true })
end

local function onPurged()
    initialized = true
    scan()
end

local function onSave()
    return {
        seen=seen, current=current, serial=serial, initialized=initialized,
        weaponStanceGuard=weaponStanceGuard, scanElapsed=scanElapsed,
        lifecycleElapsed=lifecycleElapsed,
    }
end

local function onLoad(data)
    if type(data) ~= 'table' then return end
    seen = data.seen or {}
    current = data.current
    serial = data.serial or 0
    initialized = data.initialized == true
    weaponStanceGuard = data.weaponStanceGuard or 0.0
    scanElapsed = data.scanElapsed or 0.0
    lifecycleElapsed = data.lifecycleElapsed or 0.0
    -- ActiveSpells retains the original remaining duration. OpenMW also saves
    -- queued Create/Created/Purged events, so keep a pending token intact and
    -- let its existing reply finish; replaying Create would duplicate items.
end

local function onUpdate(dt)
    if not initialized then return end
    local step = math.max(0.0, tonumber(dt) or 0.0)

    if recovery and not animation.isPlaying(self, recovery) then recovery = nil end

    if current and current.equipmentDisplaced then
        local equipment = Actor.getEquipment(self)
        local equipped = equipment[SLOT.CarriedRight]
        if not equipped or equipped.id ~= current.item.id then
            requestCleanup('equipment-displaced', true)
            return
        end
        local left = equipment[SLOT.CarriedLeft]
        local read, shield = pcall(function() return left and types.Armor.objectIsInstance(left) end)
        -- Keep the ammunition projection until native removal confirms,
        -- without a guard re-equip, including after current load.
        if read and shield then return end
        -- Removing the shield before native application cancels the pending
        -- displacement. Resume the existing marker/stance lifecycle instead
        -- of keeping a bound weapon permanently outside its normal cleanup.
        current.equipmentDisplaced = nil
    end

    scanElapsed = scanElapsed + step
    local scanInterval = self.type == types.Player and PLAYER_SCAN_INTERVAL or NPC_SCAN_INTERVAL
    if scanElapsed >= scanInterval then
        scanElapsed = 0.0
        scan()
    end

    -- The generated enchantment uses a huge charge pool.  v0.96z81hm already
    -- made per-frame itemData writes unnecessary, so do not even read itemData
    -- here; that old no-op was still allocating/crossing the engine boundary.

    -- A manual switch holsters the bound model before replacing it. Keep
    -- the normal spell expiry, and release its ammunition after the handoff.
    local swap = I.RequiemWeaponSwap
    if current and current.item and swap and swap.isSwitchingFrom(current.item) then
        current.switchingWeapon = true
        if not activeById(current.activeSpellId) then requestCleanup('duration-expired',false) end
        return
    elseif current and current.switchingWeapon then
        current.switchingWeapon = nil
        if Actor.getEquipment(self, SLOT.CarriedRight) ~= current.item then
            requestCleanup('sheathed',true)
            return
        end
    end

    if current and current.item and (current.equipRemaining or weaponStanceGuard > 0) then
        if not activeById(current.activeSpellId) then requestCleanup('duration-expired',false);return end
        if not current.item:isValid() then requestCleanup('item-invalid',true);return end
        local equipped = Actor.getEquipment(self, SLOT.CarriedRight)
        local confirmed = equipped and equipped.id == current.item.id
        if current.equipRemaining then
            current.equipRemaining = current.equipRemaining - step
            if confirmed then
                current.equipRemaining = nil
                weaponStanceGuard = equipCfg.stanceGuardSeconds
                pcall(Actor.setStance,self,Actor.STANCE.Weapon)
                if requiemDebugEnabled() then print(TAG..' EQUIP CONFIRMED | spell='..current.spellId..' | item='..tostring(current.item.id)) end
            elseif current.equipRemaining <= 0 then
                requestCleanup('equip-timeout',true);return
            end
        else
            weaponStanceGuard = math.max(0,weaponStanceGuard-step)
            if confirmed and Actor.getStance(self) ~= Actor.STANCE.Weapon then
                pcall(Actor.setStance,self,Actor.STANCE.Weapon)
            end
        end
        current.equipRetry = (current.equipRetry or 0)-step
        if not confirmed and current.equipRetry <= 0 then
            local eq = Actor.getEquipment(self)
            eq[SLOT.CarriedRight] = current.item
            if current.ammo and current.ammo:isValid() then eq[SLOT.Ammunition] = current.ammo end
            pcall(Actor.setEquipment,self,eq)
            current.equipRetry = equipCfg.retrySeconds
            if requiemDebugEnabled() then print(TAG..' EQUIP RETRY | spell='..current.spellId..' | previous='..tostring(equipped and equipped.id)) end
        end
        return
    end

    lifecycleElapsed = lifecycleElapsed + step
    if lifecycleElapsed < LIFECYCLE_CHECK_INTERVAL then return end
    local elapsed = lifecycleElapsed
    lifecycleElapsed = 0.0

    if current and current.item then
        local okStance, stance = pcall(Actor.getStance, self)
        if okStance and stance ~= Actor.STANCE.Weapon then
            -- Stance may change before the native controller begins the clip.
            -- After interruption/load a missing detach must never strand a summon.
            local wait = animation and animation.hasAnimation(self)
                and current.spellId ~= 'requiem_conj_bound_heavy_crossbow'
                and Actor.getEquipment(self, SLOT.CarriedRight) == current.item
                and animation.hasGroup(self, 'rqbounddismissone')
            current.dismissWait = (current.dismissWait or 0) + elapsed
            if not wait or current.dismissWait >= equipCfg.dismissTimeoutSeconds then
                requestCleanup('sheathed', true)
            end
        elseif okStance then
            current.dismissWait = nil
        end
    end
end


local function isCurrentBoundWeapon(item)
    if not current or not current.item or not item then return false end
    local a = tostring(current.item.id or current.item.recordId or '')
    local b = tostring(item.id or item.recordId or '')
    return a ~= '' and a == b
end

local function prepareEquipmentDisplacement(item, equipment)
    if not isCurrentBoundWeapon(item) or type(equipment) ~= 'table'
        or isCurrentBoundWeapon(equipment[SLOT.CarriedRight]) then return nil end
    local displaced = current
    -- Compose owned ammunition cleanup/restoration into the compatibility
    -- owner's pending map. A second full-map write would still read the old
    -- native weapon and could restore it over the newly selected shield.
    if displaced.ammo and equipment[SLOT.Ammunition] == displaced.ammo then
        local previous = displaced.restoreEquipment and displaced.restoreEquipment[SLOT.Ammunition]
        local restore = false
        if previous and previous ~= false then
            local ok, carried = pcall(function()
                return previous:isValid() and (previous.parentContainer == self
                    or (self.object and previous.parentContainer == self.object))
            end)
            restore = ok and carried == true
        end
        equipment[SLOT.Ammunition] = restore and previous or nil
    end
    -- Preparation changes no lifecycle state. A rejected equipment request
    -- must retain its marker, guard and normal deferred-equip retry behavior.
    return function()
        if current == displaced then
            current.equipmentDisplaced = true
            weaponStanceGuard = 0
        end
    end
end

local function getTraitsForItem(item)
    if not isCurrentBoundWeapon(item) then return nil end
    local t = current.traits or {}
    return {
        mysticMaelstrom=t.mysticMaelstrom == true,
        mysticBanishment=t.mysticBanishment == true,
        mysticDisruption=t.mysticDisruption == true,
    }
end

return {
    interfaceName = 'RequiemBoundWeapons',
    interface = {
        isBoundWeapon = isCurrentBoundWeapon,
        isDismissing = function() return recovery ~= nil end,
        prepareEquipmentDisplacement = prepareEquipmentDisplacement,
        isEnchantmentReplacement = function(item, source)
            return isCurrentBoundWeapon(item) and current.restoreEquipment ~= nil
                and current.restoreEquipment[SLOT.CarriedRight] == source
        end,
        getTraitsForItem = getTraitsForItem,
    },
    engineHandlers = { onInit=onInit, onUpdate=onUpdate, onSave=onSave, onLoad=onLoad },
    eventHandlers = {
        RequiemBoundWeaponPurged = onPurged,
        RequiemBoundWeaponCreated = onCreated,
    },
}
