---@omw-context player
-- Morrowind Requiem v0.96z74s named lock-tier notification helper.
-- Uses the proven z53 centre rendering-ray target detection, but renders no
-- floating HUD. The tier is sent immediately through OpenMW's native bottom
-- message box when the focused locked object changes.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local camera = require('openmw.camera')
local core = require('openmw.core')
local I = require('openmw.interfaces')
local nearby = require('openmw.nearby')
local self = require('openmw.self')
local types = require('openmw.types')
local ui = require('openmw.ui')
local util = require('openmw.util')
local balance = require('scripts.Requiem.balance_config')
local rules = require('scripts.Requiem.security_rules')

local LOCKABLE = types.Lockable
local cfg = (((balance or {}).security or {}).overhaul or {})
local msgCfg = cfg.lockTierMessage or {}
local L = core.l10n('Requiem')
local TAG = '[Requiem:SecurityTierMessage] '

local notifiedKey
local lastNoTargetLogged = false

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback or 0.0 end
    return v
end

local function localized(key, args, fallback)
    local ok, value = pcall(L, key, args or {})
    if ok and value ~= nil and tostring(value) ~= '' then return tostring(value) end
    return fallback or key
end

local function allowed()
    -- Do not gate this by I.UI.getMode()/isHudVisible. With several UI overhauls
    -- OpenMW may expose a non-empty UI mode during normal gameplay, which caused
    -- z60/z61 to suppress the notification even though the exact same center ray
    -- successfully found the lock in security_lockpicking_player.lua.
    return cfg.enabled == true and msgCfg.enabled ~= false and self:isActive()
end

local function aimedLocked()
    if not self:isActive() then return nil end

    local from = camera.getPosition()
    local direction = camera.viewportToWorldVector(util.vector2(0.5, 0.5)):normalize()
    local activateDist = number(core.getGMST('iMaxActivateDist'), 192.0)
    local cameraExtra = 0.0
    local okMode, mode = pcall(camera.getMode)
    if okMode and mode ~= camera.MODE.FirstPerson then
        local okDist, dist = pcall(camera.getThirdPersonDistance)
        if okDist then cameraExtra = math.max(0.0, number(dist, 0.0)) end
    end

    local to = from + direction * math.max(1.0, activateDist + cameraExtra)
    local okRay, result = pcall(nearby.castRenderingRay, from, to, { ignore = self.object })
    if not okRay or not result or not result.hitObject then return nil end

    local object = result.hitObject
    local okType, isLockable = pcall(LOCKABLE.objectIsInstance, object)
    if not okType or isLockable ~= true then return nil end

    local okLocked, locked = pcall(LOCKABLE.isLocked, object)
    if not okLocked or locked ~= true then return nil end

    local okLevel, level = pcall(LOCKABLE.getLockLevel, object)
    level = okLevel and number(level, 0.0) or 0.0
    if level <= 0 then return nil end

    return object, level
end

local function update()
    if not allowed() then
        notifiedKey = nil
        return
    end

    local object, level = aimedLocked()
    if not object then
        notifiedKey = nil
        if msgCfg.debugLogging == true and not lastNoTargetLogged then
            if requiemDebugEnabled() then print(TAG .. 'NO LOCKED TARGET | notification rearmed') end
            lastNoTargetLogged = true
        end
        return
    end
    lastNoTargetLogged = false

    local keyRecordId = ''
    local okKey, keyRecord = pcall(LOCKABLE.getKeyRecord, object)
    if okKey and keyRecord and keyRecord.id then keyRecordId = tostring(keyRecord.id) end
    local tierRow = rules.lockTier(level, object.recordId, keyRecordId)
    local tierName
    if rules.isKeyOnlyLock(level, object.recordId, keyRecordId) then
        tierName = localized('SecurityTierKeyOnly', {}, 'Key Only')
    else
        tierName = localized(rules.tierNameKey(tierRow), {}, tierRow and tostring(tierRow.tier) or 'Special')
    end
    local text = localized('SecurityLockTierHud', { tier = tierName }, 'Lock: ' .. tierName)
    local focusKey = tostring(object) .. '|' .. tostring(math.floor(level + 0.5)) .. '|' .. tostring(tierName)

    if notifiedKey == focusKey then return end

    -- Direct OpenMW message-box API; no custom HUD element or coordinates.
    local okShow, err = pcall(ui.showMessage, text)
    if okShow then
        notifiedKey = focusKey
        if msgCfg.debugLogging == true then
            if requiemDebugEnabled() then print(string.format('%sSHOW | object=%s | lockLevel=%.1f | tier=%s | text=%s',
                TAG, tostring(object), level, tostring(tierName), tostring(text))) end
        end
    else
        if requiemDebugEnabled() then print(string.format('%sSHOW FAILED | object=%s | lockLevel=%.1f | error=%s',
            TAG, tostring(object), level, tostring(err))) end
    end
end

return {
    engineHandlers = {
        onInit = function()
            if requiemDebugEnabled() then print(string.format('%sREADY | v0.96z74s | display=NATIVE_BOTTOM_MESSAGE_FRAME | floatingHud=REMOVED | targetDetector=LOCKPICKING_PARITY | handler=onFrame', TAG)) end
        end,
        onLoad = function()
            notifiedKey = nil
            lastNoTargetLogged = false
        end,
        onFrame = update,
    },
}
