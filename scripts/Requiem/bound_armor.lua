---@omw-context player
-- Morrowind Requiem v0.96z81hp4
-- Player-local lifecycle for the full Bound Armor set (shield is separate later).

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local Actor = types.Actor
local catalog = require('scripts.Requiem.spell_catalog')
local equipmentRules = require('scripts.Requiem.equipment_compatibility_rules')
local itemRules = require('scripts.Requiem.bound_armor_item_rules')

local TAG = '[Requiem:BoundArmor]'
local SLOT = Actor.EQUIPMENT_SLOT

local SLOT_BY_PIECE = {
    helm = SLOT.Helmet,
    cuirass = SLOT.Cuirass,
    greaves = SLOT.Greaves,
    boots = SLOT.Boots,
    leftPauldron = SLOT.LeftPauldron,
    rightPauldron = SLOT.RightPauldron,
    leftGauntlet = SLOT.LeftGauntlet,
    rightGauntlet = SLOT.RightGauntlet,
}

local seen = {}
local current = nil
local serial = 0
local initialized = false
local scanElapsed = 0.0
local equipmentCheckElapsed = 0.0
local SCAN_INTERVAL = 0.10
local EQUIPMENT_CHECK_INTERVAL = 0.10

local function metaFor(id)
    local raw = tostring(id or '')
    local itemInfo = itemRules.markerInfo(raw)
    local base = itemInfo and itemInfo.spellId or raw:gsub('_mystic_maelstrom_%d+$', '')
    local meta = catalog.get(base)
    if meta and meta.implemented ~= false and catalog.hasTag(meta, 'boundArmor') then return meta, itemInfo end
    return nil
end

local function perkActive(id)
    local api = I.RequiemPerks
    if not api or type(api.isActive) ~= 'function' then return false end
    local ok, value = pcall(api.isActive, id)
    return ok and value == true
end

local function activeById(activeSpellId)
    local wanted = tostring(activeSpellId or '')
    if wanted == '' then return nil end
    for _, active in pairs(Actor.activeSpells(self)) do
        if tostring(active.activeSpellId or '') == wanted then return active end
    end
    return nil
end

local function removeActiveMarker(activeSpellId)
    local wanted = tostring(activeSpellId or '')
    if wanted == '' then return end
    local active = Actor.activeSpells(self)
    for _, entry in pairs(active) do
        if tostring(entry.activeSpellId or '') == wanted then
            pcall(function() active:remove(entry.activeSpellId) end)
            return
        end
    end
end

local function validObject(obj)
    return obj ~= nil and obj.isValid and obj:isValid()
end

local function sameObject(a, b)
    if not a or not b then return false end
    if a == b then return true end

    -- OpenMW may hand local scripts a fresh GameObject wrapper for an equipped
    -- inventory item.  Comparing `id` first can therefore report a false
    -- mismatch even when both wrappers point at the same generated record.
    -- Every Bound Armor piece has its own generated record, so recordId is the
    -- stable identity we want here.
    local ar = tostring(a.recordId or '')
    local br = tostring(b.recordId or '')
    if ar ~= '' and br ~= '' then return ar == br end

    local aid = tostring(a.id or '')
    local bid = tostring(b.id or '')
    return aid ~= '' and aid == bid
end

local function isEquipped(item)
    if not item then return false end
    local ok, value = pcall(Actor.hasEquipped, self, item)
    return ok and value == true
end

local function restorePreviousEquipment()
    if not current or type(current.items) ~= 'table' then return end
    local equipment = Actor.getEquipment(self)
    local wearingRobe = equipmentRules.isRobe(equipment[SLOT.Robe])
    local changed = false
    for pieceKey, slot in pairs(SLOT_BY_PIECE) do
        local boundItem = current.items[pieceKey]
        -- Equipping a robe deliberately replaces these pieces. Native
        -- hasEquipped may still expose the previous frame during cleanup;
        -- never restore armor beneath the player's newly chosen robe.
        local replacedByRobe = wearingRobe and equipmentRules.isRobeArmorSlot(slot)
        if not replacedByRobe and boundItem and (isEquipped(boundItem) or sameObject(equipment[slot], boundItem)) then
            local previous = current.previous and current.previous[pieceKey] or nil
            equipment[slot] = validObject(previous) and previous or nil
            changed = true
        end
    end
    if changed then
        local ok, err = pcall(Actor.setEquipment, self, equipment)
        if not ok then if requiemDebugEnabled() then print(TAG .. ' RESTORE EQUIPMENT FAILED | ' .. tostring(err)) end end
    end
end

local function requestCleanup(reason, removeMarker)
    if not current then return end
    if removeMarker then removeActiveMarker(current.activeSpellId) end
    restorePreviousEquipment()
    core.sendGlobalEvent('RequiemBoundArmorCleanup', {
        actor=self, token=current.token, items=current.items or {},
    })
    if requiemDebugEnabled() then print(string.format('%s END | spell=%s reason=%s', TAG, tostring(current.spellId), tostring(reason))) end
    current = nil
end

local function requestCreate(meta, activeSpell, itemInfo)
    -- Cleanup writes equipment asynchronously. Capture the real pre-binding
    -- choices before replacing the old set, not its soon-to-be-removed items.
    local equipment = Actor.getEquipment(self)
    local previous = {}
    for pieceKey, slot in pairs(SLOT_BY_PIECE) do
        local oldPiece = current and current.items and current.items[pieceKey]
        if oldPiece and sameObject(equipment[slot], oldPiece) then
            previous[pieceKey] = current.previous and current.previous[pieceKey] or nil
        else
            previous[pieceKey] = equipment[slot]
        end
    end
    if current then requestCleanup('recast', true) end
    serial = serial + 1
    local token = string.format('rqba:%s:%d', tostring(self.id), serial)
    local maelstrom = perkActive('requiem.conjuration.mystic_maelstrom')
    local banishment = perkActive('requiem.conjuration.mystic_banishment')
    local disruption = perkActive('requiem.conjuration.mystic_disruption')
    current = {
        token=token,
        spellId=meta.id,
        activeSpellId=tostring(activeSpell.activeSpellId or ''),
        markerSpellId=tostring(activeSpell.id or ''),
        bonusKey=itemInfo and itemInfo.bonusKey or nil,
        pending=true,
        items=nil,
        previous=previous,
        mysticMaelstrom=maelstrom,
        mysticBanishment=banishment,
        mysticDisruption=disruption,
    }
    core.sendGlobalEvent('RequiemBoundArmorCreate', {
        actor=self, token=token, spellId=meta.id, activeSpellId=current.activeSpellId,
        markerSpellId=current.markerSpellId, mysticMaelstrom=maelstrom,
        mysticBanishment=banishment, mysticDisruption=disruption,
    })
    if requiemDebugEnabled() then print(string.format('%s CAST | spell=%s activeSpellId=%s maelstrom=%s banishment=%s disruption=%s', TAG, meta.id, current.activeSpellId, tostring(maelstrom), tostring(banishment), tostring(disruption))) end
end

local function onCreated(data)
    if type(data) ~= 'table' or not current or tostring(data.token or '') ~= current.token then
        if type(data) == 'table' and data.items then
            core.sendGlobalEvent('RequiemBoundArmorCleanup', { actor=self, token=data.token, items=data.items })
        end
        return
    end
    if data.ok ~= true then
        if requiemDebugEnabled() then print(string.format('%s CREATE FAILED | spell=%s reason=%s', TAG, tostring(current.spellId), tostring(data.reason))) end
        requestCleanup('create-failed', true)
        return
    end
    if not activeById(current.activeSpellId) then
        core.sendGlobalEvent('RequiemBoundArmorCleanup', { actor=self, token=current.token, items=data.items or {} })
        current = nil
        return
    end

    current.pending = false
    current.items = data.items or {}
    current.equippedAt = core.getSimulationTime()
    local equipment = Actor.getEquipment(self)
    -- A new full-set cast is the most recent equipment choice. Resolve the
    -- robe conflict in the same deferred write, before the generic reconciler
    -- can interpret the still-worn robe as a reason to remove the new set.
    if equipmentRules.robeReplacesArmor() and equipmentRules.isRobe(equipment[SLOT.Robe]) then
        equipment[SLOT.Robe] = nil
    end
    for pieceKey, slot in pairs(SLOT_BY_PIECE) do
        local item = current.items[pieceKey]
        if item then equipment[slot] = item end
    end
    local ok, err = pcall(Actor.setEquipment, self, equipment)
    if requiemDebugEnabled() then print(string.format('%s EQUIP | pieces=%d tier=%s ok=%s%s', TAG, 8, current.mysticMaelstrom and 'maelstrom' or 'base', tostring(ok), ok and '' or (' err='..tostring(err)))) end
    if not ok then requestCleanup('equip-failed', true) end
end

local function allPiecesStillEquipped()
    if not current or not current.items then return true end
    local equipment = Actor.getEquipment(self)
    for pieceKey, slot in pairs(SLOT_BY_PIECE) do
        local item = current.items[pieceKey]
        if item and not isEquipped(item) and not sameObject(equipment[slot], item) then
            local expectedRecord = tostring(item.recordId or item.id or '')
            local actual = equipment[slot]
            local actualRecord = actual and tostring(actual.recordId or actual.id or '') or '-'
            if requiemDebugEnabled() then print(string.format('%s EQUIP LOST | piece=%s expected=%s actual=%s',
                TAG, tostring(pieceKey), expectedRecord, actualRecord)) end
            return false
        end
    end
    return true
end

local function scan()
    if type(Actor.isDead) == 'function' and Actor.isDead(self) then
        requestCleanup('death', true)
        return
    end
    local foundCurrent = false
    for _, active in pairs(Actor.activeSpells(self)) do
        local aid = tostring(active.activeSpellId or '')
        local meta, itemInfo = metaFor(active.id)
        if meta and aid ~= '' then
            if current and aid == current.activeSpellId then foundCurrent = true end
            if not seen[aid] then
                seen[aid] = true
                requestCreate(meta, active, itemInfo)
                foundCurrent = true
            end
        end
    end
    if current and not foundCurrent then
        requestCleanup('duration-expired', false)
    end
end

local function onInit()
    seen = {}
    current = nil
    serial = 0
    initialized = false
    scanElapsed = 0.0
    equipmentCheckElapsed = 0.0
    core.sendGlobalEvent('RequiemBoundArmorPurge', { actor=self, reply=true })
end

local function onPurged()
    initialized = true
    scan()
end

local function onSave()
    return {
        seen=seen, current=current, serial=serial, initialized=initialized,
        scanElapsed=scanElapsed, equipmentCheckElapsed=equipmentCheckElapsed,
    }
end

local function onLoad(data)
    if type(data) ~= 'table' then return end
    seen = data.seen or {}
    current = data.current
    serial = data.serial or 0
    initialized = data.initialized == true
    scanElapsed = data.scanElapsed or 0.0
    equipmentCheckElapsed = data.equipmentCheckElapsed or 0.0
    -- Preserve owned items, previous slots and settling time. The native
    -- marker owns remaining duration; saved engine events finish any pending
    -- creation without another Create request or a fresh spell lifetime.
end

local function onUpdate(dt)
    if not initialized then return end
    local step = math.max(0.0, tonumber(dt) or 0.0)

    -- Actor.activeSpells used to be enumerated every rendered frame.  The spell
    -- lifecycle only needs a short polling cadence and 100 ms is imperceptible.
    scanElapsed = scanElapsed + step
    if scanElapsed >= SCAN_INTERVAL then
        scanElapsed = 0.0
        scan()
    end

    if current and current.items then
        equipmentCheckElapsed = equipmentCheckElapsed + step
        if equipmentCheckElapsed < EQUIPMENT_CHECK_INTERVAL then return end
        equipmentCheckElapsed = 0.0

        -- setEquipment is applied by the engine asynchronously enough that
        -- validating it in the very next update can observe the pre-equip
        -- table. Give it a short settling window, then use Actor.hasEquipped
        -- as the primary authority.
        local equippedAt = tonumber(current.equippedAt) or 0.0
        if core.getSimulationTime() - equippedAt >= 0.25 and not allPiecesStillEquipped() then
            requestCleanup('piece-removed-or-replaced', true)
        end
    else
        equipmentCheckElapsed = 0.0
    end
end

local function isBoundArmorItem(item)
    if not current or not current.items or not item then return false end
    for _, boundItem in pairs(current.items) do
        if sameObject(boundItem, item) then return true end
    end
    return false
end

return {
    interfaceName = 'RequiemBoundArmor',
    interface = { isBoundArmorItem=isBoundArmorItem },
    engineHandlers = { onInit=onInit, onUpdate=onUpdate, onSave=onSave, onLoad=onLoad },
    eventHandlers = {
        RequiemBoundArmorPurged=onPurged,
        RequiemBoundArmorCreated=onCreated,
    },
}
