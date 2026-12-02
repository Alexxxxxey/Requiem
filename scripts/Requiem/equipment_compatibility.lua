-- Morrowind Requiem v0.90c
-- Shared PLAYER/NPC equipment compatibility: robes/body armor and shields/
-- two-handed weapons replace each other. A shield needs no right-hand weapon.
-- Reconcile all equip paths (inventory, quick keys, scripts, NPC equipment).

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local types = require('openmw.types')
local core = require('openmw.core')
local balance = require('scripts.Requiem.balance_config')
local I = require('openmw.interfaces')
local daedraEquipment = require('scripts.Requiem.daedra_equipment_rules')
local hitDelivery = require('scripts.Requiem.elemental_hit_delivery')
local equipmentRules = require('scripts.Requiem.equipment_compatibility_rules')
local clothingCategories = require('scripts.Requiem.clothing_categories')
local tools = require('scripts.Requiem.security_tools')

local Actor = types.Actor
local Armor = types.Armor
local Weapon = types.Weapon
local self = require('openmw.self')
local isPlayer = types.Player.objectIsInstance(self)
local ui = isPlayer and require('openmw.ui') or nil

local cfg = (((balance.combat or {}).equipmentCompatibility) or {})
local daedraCfg = ((balance.creatures or {}).humanoidEquipment or {})
local curseCfg = daedraCfg.curse or {}
local TAG = '[Requiem:EquipmentCompatibility]'
local l10n = core.l10n('Requiem')

local TWO_HANDED = {}
for _, name in ipairs({'LongBladeTwoHand', 'BluntTwoClose', 'BluntTwoWide',
    'SpearTwoWide', 'AxeTwoHand', 'MarksmanBow', 'MarksmanCrossbow'}) do
    local kind = Weapon.TYPE[name]
    if kind ~= nil then TWO_HANDED[kind] = true end
end

local previousRightId = nil
local previousLeftId = nil
local initialized = false
local shieldWeaponWinner = nil
local reconciliationInProgress = false
local curseElapsed = 0.0
local rightCurse = {}
local leftCurse = {}
local previousRobeEquipment = nil
local robeWinner = nil
local previousSkirtEquipment, skirtWinner
local slots = Actor.EQUIPMENT_SLOT
-- A dress already occupies Skirt natively. These layers use distinct engine slots.
local skirtLayerSlots = {slots.Pants}
local dressLayerSlots = {slots.Shirt, slots.Pants, slots.Robe}
local pendingEquipment = nil
local pendingElapsed = 0.0
local observedEquipment = nil
local requestedUnequips = {}
local pendingUseUpdates = 0
local selectedTools = {}

local function getSelectedTool(kind)
    if not isPlayer or (kind ~= 'lockpick' and kind ~= 'probe') then return nil end
    local selected = tools.resolve(self.object, kind, selectedTools[kind])
    if not selected then selectedTools[kind] = nil end
    return selected
end

local function isSelectedTool(item)
    local kind = tools.kind(item)
    return kind ~= nil and tools.carried(self.object, item, kind)
        and getSelectedTool(kind) ~= nil and selectedTools[kind] == string.lower(item.recordId)
end

local function itemId(item)
    if not item then return nil end
    local ok, id = pcall(function() return item.id end)
    if ok and id then return tostring(id) end
    return nil
end

local function isShield(item)
    return item ~= nil and Armor.objectIsInstance(item)
end

local function isTwoHandedWeapon(item)
    if not item or not Weapon.objectIsInstance(item) then return false end
    local ok, record = pcall(Weapon.record, item)
    return ok and record ~= nil and TWO_HANDED[record.type] == true
end

local function getEquipment()
    local ok, equipment = pcall(Actor.getEquipment, self)
    if ok and type(equipment) == 'table' then return equipment end
    return nil
end

local function validItem(item)
    local ok, valid = pcall(function() return item:isValid() end)
    return ok and valid == true
end

-- Public self-local request for inventory presenters. Keep removals in the
-- existing equipment owner so simultaneous clicks and compatibility cleanup
-- compose into one fresh native map instead of restoring each other's slots.
local function requestUnequip(item, onSubmitted)
    if not validItem(item) then return false end
    if isPlayer and tools.kind(item) then
        if not isSelectedTool(item) then return false end
        selectedTools[tools.kind(item)] = nil
        return true
    end
    local id = itemId(item)
    local equipment = id and getEquipment()
    if not equipment then return false end
    for _, equipped in pairs(equipment) do
        if itemId(equipped) == id then
            requestedUnequips[id] = type(onSubmitted) == 'function' and onSubmitted or requestedUnequips[id] or true
            return true
        end
    end
    return false
end

local function requestEquip(item)
    if not validItem(item) then return false end
    local ok, carried = pcall(function() return item.parentContainer == self.object end)
    if not ok or not carried then return false end
    if isPlayer and tools.kind(item) then
        local kind = tools.kind(item)
        if not tools.carried(self.object, item, kind) then return false end
        selectedTools[kind] = string.lower(item.recordId)
        return true
    end
    -- Retain native equip restrictions and all public ItemUsage hooks.
    local sent = pcall(core.sendGlobalEvent, 'UseItem', {object=item, actor=self.object})
    if not sent then return false end
    -- UI callbacks can run after finalizeEventBatch. The following update
    -- receives UseItem; the next synchronized phase applies its native action.
    -- Until then, a full-map removal would overwrite that pending equip with
    -- the old snapshot. A later request restarts these two scheduling phases.
    pendingUseUpdates = 2
    return true
end

local function sameEquipment(a, b)
    if not a or not b then return false end
    for slot, item in pairs(a) do
        if itemId(item) ~= itemId(b[slot]) then return false end
    end
    for slot, item in pairs(b) do
        if itemId(item) ~= itemId(a[slot]) then return false end
    end
    return true
end

local function robeSnapshot(equipment)
    local snapshot = {}
    local robeSlot = Actor.EQUIPMENT_SLOT.Robe
    if equipmentRules.isRobe(equipment[robeSlot]) then snapshot[robeSlot] = itemId(equipment[robeSlot]) end
    for _, slot in ipairs(equipmentRules.robeArmorSlots()) do
        if equipment[slot] and Armor.objectIsInstance(equipment[slot]) then
            snapshot[slot] = itemId(equipment[slot])
        end
    end
    return snapshot
end

-- Resolve all overlapping slots in one deferred equipment write. A later
-- choice wins. On the first observation or a simultaneous equip, prefer the
-- outer garment. Retain the winner until the engine applies the change.
local function resolveLayers(equipment, snapshot, previous, outerSlot, layerSlots, winner, outerName, layerName)
    local outer = snapshot[outerSlot]
    if not outer then return nil, false end
    local hasLayers, newLayer = false, false
    for _, slot in ipairs(layerSlots) do
        if snapshot[slot] then
            hasLayers = true
            if previous and snapshot[slot] ~= previous[slot] then newLayer = true end
        end
    end
    if not hasLayers then return nil, false end
    local newOuter = previous and outer ~= previous[outerSlot]
    if newOuter then winner = outerName
    elseif newLayer then winner = layerName end
    winner = winner or outerName
    if winner == layerName then equipment[outerSlot] = nil
    else
        for _, slot in ipairs(layerSlots) do
            if snapshot[slot] then equipment[slot] = nil end
        end
    end
    return winner, newOuter or newLayer
end

local function reconcile(dt)
    if reconciliationInProgress then return end
    local actual = getEquipment()
    if not actual then return end
    local observedChanged = observedEquipment and not sameEquipment(observedEquipment, actual)
    -- Native setEquipment is queued and replaces the full map. Compose every
    -- removal in one fresh copy, preserving unrelated choices and item instances.
    local equipment = {}
    for slot, item in pairs(actual) do equipment[slot] = item end
    observedEquipment = {}
    for slot, item in pairs(actual) do observedEquipment[slot] = item end
    local changed, notice = false, nil
    local displacedWeapon = nil
    for id in pairs(requestedUnequips) do
        local found = false
        for slot, item in pairs(equipment) do
            if itemId(item) == id and validItem(item) then
                equipment[slot] = nil
                found, changed = true, true
            end
        end
        -- Absence confirms the queued native removal (or a newer choice).
        if not found then requestedUnequips[id] = nil end
    end
    local right = equipment[Actor.EQUIPMENT_SLOT.CarriedRight]
    local left = equipment[Actor.EQUIPMENT_SLOT.CarriedLeft]
    local rightId, leftId = itemId(right), itemId(left)
    if cfg.shieldReplacesTwoHandedWeapon ~= false then
        if isShield(left) and isTwoHandedWeapon(right) then
            -- Keep the chosen side while its full-map removal is pending.
            -- As with robes, an initial/simultaneous tie favors the worn item
            -- (shield); a later observed choice on either side wins instead.
            if initialized and leftId ~= previousLeftId then shieldWeaponWinner = 'shield'
            elseif initialized and rightId ~= previousRightId then shieldWeaponWinner = 'weapon'
            elseif not shieldWeaponWinner then shieldWeaponWinner = 'shield' end
            if shieldWeaponWinner == 'weapon' then equipment[Actor.EQUIPMENT_SLOT.CarriedLeft] = nil
            else
                displacedWeapon = right
                equipment[Actor.EQUIPMENT_SLOT.CarriedRight] = nil
            end
            changed = true
        else
            shieldWeaponWinner = nil
        end
        previousRightId, previousLeftId = rightId, leftId
        initialized = true
    else
        previousRightId, previousLeftId, shieldWeaponWinner = nil, nil, nil
        initialized = false
    end

    local skirt = equipment[slots.Skirt]
    if skirt then
        local layers = clothingCategories[skirt.recordId] == 'Dress' and dressLayerSlots or skirtLayerSlots
        local snapshot = {[slots.Skirt] = itemId(skirt)}
        for _, slot in ipairs(layers) do snapshot[slot] = itemId(equipment[slot]) end
        skirtWinner = resolveLayers(equipment, snapshot, previousSkirtEquipment, slots.Skirt,
            layers, skirtWinner, 'skirt', 'clothing')
        changed = changed or skirtWinner ~= nil
        previousSkirtEquipment = snapshot
    else
        previousSkirtEquipment, skirtWinner = nil, nil
    end

    if equipmentRules.robeReplacesArmor() then
        local snapshot = robeSnapshot(equipment)
        local notify
        robeWinner, notify = resolveLayers(equipment, snapshot, previousRobeEquipment, slots.Robe,
            equipmentRules.robeArmorSlots(), robeWinner, 'robe', 'armor')
        changed = changed or robeWinner ~= nil
        if notify then notice = 'RobeReplacesBodyArmor' end
        previousRobeEquipment = snapshot
    else
        previousRobeEquipment, robeWinner = nil, nil
    end

    -- A manual unequip may already resolve the conflict while an older full-map
    -- request is still queued. Supersede it so it cannot re-equip that item.
    local cancelPending = pendingEquipment and observedChanged and not sameEquipment(actual, pendingEquipment)
    if not changed and not cancelPending then pendingEquipment, pendingElapsed = nil, 0.0; return end
    local commitDisplacement = nil
    local boundWeapons = I.RequiemBoundWeapons
    if displacedWeapon and boundWeapons and type(boundWeapons.prepareEquipmentDisplacement) == 'function' then
        local prepared, commit = pcall(boundWeapons.prepareEquipmentDisplacement, displacedWeapon, equipment)
        if prepared and type(commit) == 'function' then commitDisplacement = commit end
    end
    pendingElapsed = pendingElapsed + math.max(0.0, tonumber(dt) or 0.0)
    local repeated = sameEquipment(pendingEquipment, equipment)
    if repeated and pendingElapsed < cfg.reconcileRetrySeconds then return end
    reconciliationInProgress = true
    local ok, err = pcall(Actor.setEquipment, self, equipment)
    reconciliationInProgress = false
    if ok then
        -- Stop Bound's short equip guard only after this replacement was
        -- accepted. Its ammunition is already composed into the same map.
        if commitDisplacement then pcall(commitDisplacement) end
        -- UI input queues requests before this owner update; native actions are
        -- applied in the synchronized phase before the next onUpdate. Submit
        -- each explicit removal once; a later bound/quest owner re-equip wins.
        -- An observer can sample the inventory immediately before the queued
        -- native removal takes effect, even if an earlier UseItem delayed it.
        for _, onSubmitted in pairs(requestedUnequips) do
            if type(onSubmitted) == 'function' then pcall(onSubmitted) end
        end
        requestedUnequips = {}
        pendingEquipment, pendingElapsed = equipment, 0.0
        if isPlayer and not repeated and notice and cfg.showRejectedEquipMessage ~= false then
            pcall(ui.showMessage, l10n(notice))
        end
    elseif requiemDebugEnabled() then
        print(string.format('%s FAILED | error=%s', TAG, tostring(err)))
    end
end

local function curseInSlot(item, cached)
    local ok, recordId = pcall(function() return item and item.recordId end)
    recordId = ok and recordId and tostring(recordId) or nil
    if not recordId or recordId == '' then
        cached.recordId, cached.cursed = nil, false
        return false
    end
    if cached.recordId ~= recordId then
        -- Generated record provenance is immutable after its owner publishes
        -- creation. Keep only the two current IDs, never an inventory-wide map.
        cached.recordId = recordId
        cached.cursed = daedraEquipment.isCursed(item)
    end
    return cached.cursed
end

local function updateCurse(dt)
    if daedraCfg.enabled == false then curseElapsed = 0.0; return end
    local equipment = getEquipment()
    local right = equipment and equipment[Actor.EQUIPMENT_SLOT.CarriedRight]
    local left = equipment and equipment[Actor.EQUIPMENT_SLOT.CarriedLeft]
    local cursedRight = curseInSlot(right and Weapon.objectIsInstance(right) and right or nil, rightCurse)
    local cursedLeft = curseInSlot(left and isShield(left) and left or nil, leftCurse)
    if not (cursedRight or cursedLeft) then
        curseElapsed = 0.0
        return
    end
    local health = Actor.stats.dynamic.health(self)
    if not health or health.current <= 0 then curseElapsed = 0.0; return end
    if core.isWorldPaused() then return end
    local rate = math.max(0.0, tonumber(curseCfg.healthPerSecond) or 0.0)
    local interval = tonumber(curseCfg.intervalSeconds) or 0.0
    if rate <= 0.0 or interval <= 0.0 then curseElapsed = 0.0; return end
    curseElapsed = curseElapsed + math.max(0.0, tonumber(dt) or 0.0)
    if curseElapsed < interval then return end
    if not I.Combat or type(I.Combat.onHit) ~= 'function' then return end
    local damage = rate * curseElapsed
    curseElapsed = 0.0
    -- Intrinsic equipped harm is already resolved. No attacker means no
    -- hostility, physical response or credit for the former Daedra owner.
    -- The common Magic hit tail owns Health/death; no defenses are consulted.
    hitDelivery.apply(I.Combat, nil, damage, 0.0, 0.0, self, damage >= health.current)
end

local function onUpdate(dt)
    if pendingUseUpdates > 0 then pendingUseUpdates = pendingUseUpdates - 1
    else reconcile(dt) end
    if isPlayer then
        -- A lost or spent last copy clears the slot; later pickups do not
        -- silently select a tool which was previously dropped or sold.
        for kind in pairs(selectedTools) do getSelectedTool(kind) end
        updateCurse(dt)
    end
end

return {
    interfaceName = 'RequiemEquipmentCompatibility',
    interface = {requestUnequip = requestUnequip, requestEquip = requestEquip,
        getSelectedTool = getSelectedTool, isSelectedTool = isSelectedTool},
    eventHandlers = {
        RequiemSecurityToolSelect = function(data)
            local item = data and data.item
            if not isPlayer or not tools.carried(self.object, item, tools.kind(item)) then return end
            if isSelectedTool(item) then requestUnequip(item) else requestEquip(item) end
        end,
    },
    engineHandlers = {
        onUpdate = onUpdate,
        onInactive = function() requestedUnequips = {}; pendingUseUpdates = 0 end,
        onSave = function()
            local slots = {}
            for kind, id in pairs(selectedTools) do if getSelectedTool(kind) then slots[kind] = id end end
            return {curseElapsed = curseElapsed, robeWinner = robeWinner, shieldWeaponWinner = shieldWeaponWinner,
                skirtWinner = skirtWinner, selectedTools = slots}
        end,
        onLoad = function(data)
            curseElapsed = math.max(0.0, tonumber(data and data.curseElapsed) or 0.0)
            previousRightId, previousLeftId = nil, nil
            initialized, reconciliationInProgress = false, false
            previousRobeEquipment, pendingEquipment, pendingElapsed = nil, nil, 0.0
            previousSkirtEquipment = nil
            skirtWinner = data and (data.skirtWinner == 'skirt' or data.skirtWinner == 'clothing') and data.skirtWinner or nil
            observedEquipment = nil
            requestedUnequips = {}
            pendingUseUpdates = 0
            selectedTools = {}
            for _, kind in ipairs({'lockpick', 'probe'}) do
                local id = data and data.selectedTools and data.selectedTools[kind]
                if isPlayer and type(id) == 'string' then selectedTools[kind] = string.lower(id) end
            end
            robeWinner = data and (data.robeWinner == 'robe' or data.robeWinner == 'armor') and data.robeWinner or nil
            shieldWeaponWinner = data and (data.shieldWeaponWinner == 'shield' or data.shieldWeaponWinner == 'weapon')
                and data.shieldWeaponWinner or nil
            rightCurse.recordId, rightCurse.cursed = nil, false
            leftCurse.recordId, leftCurse.cursed = nil, false
        end,
    },
}
