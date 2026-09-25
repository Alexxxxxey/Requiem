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

local function requestCleanup(reason, removeMarker)
    if not current then return end
    if removeMarker then removeActiveMarker(current.activeSpellId) end
    core.sendGlobalEvent('RequiemBoundWeaponCleanup', {
        actor=self, token=current.token, item=current.item, ammo=current.ammo,
    })
    if requiemDebugEnabled() then print(string.format('%s END | spell=%s reason=%s', TAG, tostring(current.spellId), tostring(reason))) end
    current = nil
end

local function requestCreate(meta, activeSpell)
    if current then requestCleanup('switched', true) end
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
    core.sendGlobalEvent('RequiemBoundWeaponCreate', {
        actor=self, token=token, spellId=meta.id, activeSpellId=current.activeSpellId,
        itemId=meta.boundItemId, ammoId=meta.boundAmmoId, ammoCount=meta.boundAmmoCount,
        mysticMaelstrom=traits.mysticMaelstrom,
        mysticBanishment=traits.mysticBanishment,
        mysticDisruption=traits.mysticDisruption,
    })
    if requiemDebugEnabled() then print(string.format('%s CAST | spell=%s rank=%s item=%s activeSpellId=%s', TAG, meta.id, tostring(meta.rank), tostring(meta.boundItemId), current.activeSpellId)) end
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
    local stanceOk, stanceErr = false, nil
    if ok then
        stanceOk, stanceErr = pcall(Actor.setStance, self, Actor.STANCE.Weapon)
        weaponStanceGuard = 0.35
    end
    if requiemDebugEnabled() then print(string.format('%s EQUIP | spell=%s item=%s ammo=%s ok=%s%s | weaponStance=%s%s', TAG, tostring(current.spellId), tostring(data.item and data.item.recordId), tostring(data.ammo and data.ammo.recordId or '-'), tostring(ok), ok and '' or (' err='..tostring(err)), tostring(stanceOk), stanceOk and '' or (' err='..tostring(stanceErr)))) end
end

local function scan()
    local active = Actor.activeSpells(self)
    local foundCurrent = false
    for _, a in pairs(active) do
        local aid = tostring(a.activeSpellId or '')
        local meta = metaFor(a.id)
        if meta and aid ~= '' then
            if current and aid == current.activeSpellId then foundCurrent = true end
            if not seen[aid] then
                seen[aid] = true
                requestCreate(meta, a)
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

local function onUpdate(dt)
    if not initialized then return end
    local step = math.max(0.0, tonumber(dt) or 0.0)

    scanElapsed = scanElapsed + step
    local scanInterval = self.type == types.Player and PLAYER_SCAN_INTERVAL or NPC_SCAN_INTERVAL
    if scanElapsed >= scanInterval then
        scanElapsed = 0.0
        scan()
    end

    -- The generated enchantment uses a huge charge pool.  v0.96z81hm already
    -- made per-frame itemData writes unnecessary, so do not even read itemData
    -- here; that old no-op was still allocating/crossing the engine boundary.

    if weaponStanceGuard > 0.0 then
        weaponStanceGuard = math.max(0.0, weaponStanceGuard - step)
        if current and current.item then
            local okEq, equipped = pcall(Actor.getEquipment, self, SLOT.CarriedRight)
            if okEq and equipped and tostring(equipped.id or equipped.recordId or '') == tostring(current.item.id or current.item.recordId or '') then
                local okStance, stance = pcall(Actor.getStance, self)
                if (not okStance) or stance ~= Actor.STANCE.Weapon then
                    local okSet, errSet = pcall(Actor.setStance, self, Actor.STANCE.Weapon)
                    if requiemDebugEnabled() then print(string.format('%s STANCE REASSERT | spell=%s ok=%s%s', TAG, tostring(current.spellId), tostring(okSet), okSet and '' or (' err='..tostring(errSet)))) end
                end
            end
        end
        return
    end

    lifecycleElapsed = lifecycleElapsed + step
    if lifecycleElapsed < LIFECYCLE_CHECK_INTERVAL then return end
    lifecycleElapsed = 0.0

    if current and current.item then
        local okStance, stance = pcall(Actor.getStance, self)
        if okStance and stance ~= Actor.STANCE.Weapon then
            requestCleanup('sheathed', true)
        end
    end
end


local function isCurrentBoundWeapon(item)
    if not current or not current.item or not item then return false end
    local a = tostring(current.item.id or current.item.recordId or '')
    local b = tostring(item.id or item.recordId or '')
    return a ~= '' and a == b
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
        getTraitsForItem = getTraitsForItem,
    },
    engineHandlers = { onInit=onInit, onUpdate=onUpdate },
    eventHandlers = {
        RequiemBoundWeaponPurged = onPurged,
        RequiemBoundWeaponCreated = onCreated,
    },
}
