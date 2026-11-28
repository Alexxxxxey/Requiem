---@omw-context player
-- Morrowind Requiem v0.96z81hp4
-- Player-local lifecycle for the separate Bound Shield.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local Actor = types.Actor
local Armor = types.Armor
local catalog = require('scripts.Requiem.spell_catalog')

local TAG = '[Requiem:BoundShield]'
local SLOT = Actor.EQUIPMENT_SLOT.CarriedLeft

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
    local base = raw:gsub('_mystic_maelstrom_%d+$', '')
    local meta = catalog.get(base)
    if meta and meta.implemented ~= false and catalog.hasTag(meta, 'boundShield') then return meta end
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

local function canCast()
    -- Shields also work with a free right hand. The shared equipment owner
    -- resolves a newly materialized shield against any two-handed weapon.
    return true
end

local function restorePreviousEquipment()
    if not current or not current.item then return end
    local equipment = Actor.getEquipment(self)
    local equipped = equipment and equipment[SLOT] or nil
    if isEquipped(current.item) or sameObject(equipped, current.item) then
        equipment[SLOT] = validObject(current.previous) and current.previous or nil
        local ok, err = pcall(Actor.setEquipment, self, equipment)
        if not ok then if requiemDebugEnabled() then print(TAG .. ' RESTORE EQUIPMENT FAILED | ' .. tostring(err)) end end
    end
end

local function requestCleanup(reason, removeMarker)
    if not current then return end
    if removeMarker then removeActiveMarker(current.activeSpellId) end
    restorePreviousEquipment()
    core.sendGlobalEvent('RequiemBoundShieldCleanup', { actor=self, token=current.token, item=current.item })
    if requiemDebugEnabled() then print(string.format('%s END | spell=%s reason=%s', TAG, tostring(current.spellId), tostring(reason))) end
    current = nil
end

local function requestCreate(meta, activeSpell)
    if current then requestCleanup('recast', true) end
    serial = serial + 1
    local token = string.format('rqbs:%s:%d', tostring(self.id), serial)
    local equipment = Actor.getEquipment(self)
    local maelstrom = perkActive('requiem.conjuration.mystic_maelstrom')
    local banishment = perkActive('requiem.conjuration.mystic_banishment')
    local disruption = perkActive('requiem.conjuration.mystic_disruption')
    current = {
        token=token,
        spellId=meta.id,
        activeSpellId=tostring(activeSpell.activeSpellId or ''),
        pending=true,
        item=nil,
        previous=equipment and equipment[SLOT] or nil,
        mysticMaelstrom=maelstrom,
        mysticBanishment=banishment,
        mysticDisruption=disruption,
    }
    core.sendGlobalEvent('RequiemBoundShieldCreate', {
        actor=self, token=token, spellId=meta.id,
        mysticMaelstrom=maelstrom, mysticBanishment=banishment, mysticDisruption=disruption,
    })
    if requiemDebugEnabled() then print(string.format('%s CAST | spell=%s activeSpellId=%s maelstrom=%s banishment=%s disruption=%s',
        TAG, meta.id, current.activeSpellId, tostring(maelstrom), tostring(banishment), tostring(disruption))) end
end

local function onCreated(data)
    if type(data) ~= 'table' or not current or tostring(data.token or '') ~= current.token then
        if type(data) == 'table' and data.item then
            core.sendGlobalEvent('RequiemBoundShieldCleanup', { actor=self, token=data.token, item=data.item })
        end
        return
    end
    if data.ok ~= true then
        if requiemDebugEnabled() then print(string.format('%s CREATE FAILED | spell=%s reason=%s', TAG, tostring(current.spellId), tostring(data.reason))) end
        removeActiveMarker(current.activeSpellId)
        current = nil
        return
    end
    if not activeById(current.activeSpellId) then
        core.sendGlobalEvent('RequiemBoundShieldCleanup', { actor=self, token=current.token, item=data.item })
        current = nil
        return
    end

    current.pending = false
    current.item = data.item
    current.equippedAt = core.getSimulationTime()
    local equipment = Actor.getEquipment(self)
    equipment[SLOT] = current.item
    local ok, err = pcall(Actor.setEquipment, self, equipment)
    if requiemDebugEnabled() then print(string.format('%s EQUIP | tier=%s ok=%s%s', TAG, current.mysticMaelstrom and 'maelstrom' or 'base', tostring(ok), ok and '' or (' err='..tostring(err)))) end
    if not ok then requestCleanup('equip-failed', true) end
end

local function stillEquipped()
    if not current or not current.item then return true end
    local equipment = Actor.getEquipment(self)
    local actual = equipment and equipment[SLOT] or nil
    if isEquipped(current.item) or sameObject(actual, current.item) then return true end
    if requiemDebugEnabled() then print(string.format('%s EQUIP LOST | expected=%s actual=%s', TAG,
        tostring(current.item.recordId or current.item.id or '-'),
        actual and tostring(actual.recordId or actual.id or '-') or '-')) end
    return false
end

local function scan()
    local foundCurrent = false
    for _, active in pairs(Actor.activeSpells(self)) do
        local aid = tostring(active.activeSpellId or '')
        local meta = metaFor(active.id)
        if meta and aid ~= '' then
            if current and aid == current.activeSpellId then foundCurrent = true end
            if not seen[aid] then
                seen[aid] = true
                requestCreate(meta, active)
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
    core.sendGlobalEvent('RequiemBoundShieldPurge', { actor=self, reply=true })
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
    -- The saved marker supplies remaining duration and the saved event queue
    -- completes pending creation. Restore refs/previous slot without purge,
    -- equipment writes, a duplicate Create request or a renewed lifetime.
end

local function onUpdate(dt)
    if not initialized then return end
    local step = math.max(0.0, tonumber(dt) or 0.0)

    scanElapsed = scanElapsed + step
    if scanElapsed >= SCAN_INTERVAL then
        scanElapsed = 0.0
        scan()
    end

    if current and current.item then
        equipmentCheckElapsed = equipmentCheckElapsed + step
        if equipmentCheckElapsed < EQUIPMENT_CHECK_INTERVAL then return end
        equipmentCheckElapsed = 0.0
        local equippedAt = tonumber(current.equippedAt) or 0.0
        if core.getSimulationTime() - equippedAt >= 0.25 and not stillEquipped() then
            requestCleanup('removed-or-replaced', true)
        end
    else
        equipmentCheckElapsed = 0.0
    end
end

local function isBoundShieldItem(item)
    return current and current.item and item and sameObject(current.item, item) or false
end

return {
    interfaceName='RequiemBoundShield',
    interface={ canCast=canCast, isBoundShieldItem=isBoundShieldItem },
    engineHandlers={ onInit=onInit, onUpdate=onUpdate, onSave=onSave, onLoad=onLoad },
    eventHandlers={
        RequiemBoundShieldPurged=onPurged,
        RequiemBoundShieldCreated=onCreated,
    },
}
