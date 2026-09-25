---@omw-context player
-- Morrowind Requiem v0.96z37
-- Eagle Eye / Marksman's Focus aiming layer.
--
-- Eagle Eye: hold the same Requiem Guard/Block action used for blocking with a bow/crossbow readied.
-- Maintaining Eagle Eye drains Fatigue; reaching zero cancels zoom until Block is released.
-- Marksman's Focus: while Eagle Eye zoom is active, slow simulation time.
--
-- FOV and pre-focus simulation scale are restored on release, UI transitions,
-- deactivation, and save/load recovery so neither effect can remain stuck.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local camera = require('openmw.camera')
local core = require('openmw.core')
local input = require('openmw.input')
local I = require('openmw.interfaces')
local self = require('openmw.self')
local types = require('openmw.types')
local common = require('scripts.Requiem.guard_common')

local balance = require('scripts.Requiem.balance_config')

local Actor = types.Actor
local Weapon = types.Weapon
local cfg = ((balance.perks or {}).marksman or {})
local eagleCfg = cfg.eagleEye or {}
local focusCfg = cfg.marksmanFocus or {}

local aimActive = false
local focusActive = false
local restoreFov = nil
local restoreSimulationScale = nil
local appliedSimulationScale = nil
local lastRecordId = nil
local fatigueExhausted = false

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback or 0.0 end
    return v
end

local function marksmanStatus()
    local perks = I.RequiemPerks
    if not perks or type(perks.getMarksmanStatus) ~= 'function' then return nil end
    local ok, value = pcall(perks.getMarksmanStatus)
    if not ok or type(value) ~= 'table' then return nil end
    return value
end

local function getFatigue()
    local ok, fatigue = pcall(Actor.stats.dynamic.fatigue, self)
    if not ok then return nil end
    return fatigue
end

local function drainAimFatigue(dt)
    local perSecond = math.max(0.0, number(eagleCfg.fatiguePerSecond, 2.0))
    if perSecond <= 0.0001 then return true, 0.0, 0.0 end

    local fatigue = getFatigue()
    if not fatigue then return true, 0.0, 0.0 end

    local before = math.max(0.0, number(fatigue.current, 0.0))
    local cost = perSecond * math.max(0.0, number(dt, 0.0))
    local after = math.max(0.0, before - cost)
    fatigue.current = after
    return after > 0.0001, before, after
end

local function guardPressed()
    local bridge = I.RequiemSprintInput
    if bridge and type(bridge.isGuardPressed) == 'function' then
        local ok, value = pcall(bridge.isGuardPressed)
        if ok then return value == true end
    elseif type(input.getBooleanActionValue) == 'function' then
        local ok, value = pcall(input.getBooleanActionValue, common.guardActionKey)
        if ok then return value == true end
    end
    return false
end

local function equippedRanged()
    local okItem, item = pcall(Actor.getEquipment, self, Actor.EQUIPMENT_SLOT.CarriedRight)
    if not okItem or not item then return nil, nil end
    local okWeapon, isWeapon = pcall(Weapon.objectIsInstance, item)
    if not okWeapon or not isWeapon then return nil, nil end
    local okRecord, record = pcall(Weapon.record, item)
    if not okRecord or not record then return nil, nil end
    if record.type ~= Weapon.TYPE.MarksmanBow and record.type ~= Weapon.TYPE.MarksmanCrossbow then
        return nil, nil
    end
    return item, record
end

local function gameplayUiOpen()
    if I.UI and type(I.UI.getMode) == 'function' then
        local ok, mode = pcall(I.UI.getMode)
        if ok and mode ~= nil then return true end
    end
    return false
end

local function currentRecordId(record)
    if not record then return '-' end
    return tostring(record.id or record.name or '-')
end

local function restoreFocus(reason)
    if not focusActive then return end

    local current = number(core.getSimulationTimeScale(), 1.0)
    local canRestore = restoreSimulationScale ~= nil
    if canRestore and appliedSimulationScale ~= nil then
        -- Avoid overwriting another mod/effect that changed time scale after us.
        local epsilon = 0.002
        canRestore = math.abs(current - appliedSimulationScale) <= epsilon
            or math.abs(current - number(restoreSimulationScale, current)) <= epsilon
    end

    if canRestore then
        core.sendGlobalEvent('SetSimulationTimeScale', number(restoreSimulationScale, 1.0))
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:MarksmanAim] FOCUS OFF | reason=%s | simScale %.3f -> %.3f',
            tostring(reason or '-'), current, number(restoreSimulationScale, 1.0)
        )) end
    else
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:MarksmanAim] FOCUS OFF | reason=%s | external time-scale change detected (current=%.3f applied=%.3f); restore skipped',
            tostring(reason or '-'), current, number(appliedSimulationScale, current)
        )) end
    end

    focusActive = false
    restoreSimulationScale = nil
    appliedSimulationScale = nil
end

local function restoreAim(reason)
    restoreFocus(reason)
    if not aimActive then return end

    if restoreFov ~= nil then
        pcall(camera.setFieldOfView, restoreFov)
    end
    if requiemDebugEnabled() then print(string.format(
        '[Requiem:MarksmanAim] ZOOM OFF | reason=%s | id=%s',
        tostring(reason or '-'), tostring(lastRecordId or '-')
    )) end
    aimActive = false
    restoreFov = nil
    lastRecordId = nil
end

local function enableFocus()
    if focusActive then return end
    local baseScale = math.max(0.01, number(core.getSimulationTimeScale(), 1.0))
    local multiplier = math.max(0.05, number(focusCfg.simulationTimeScaleMultiplier, 0.50))
    local target = math.max(0.01, baseScale * multiplier)

    restoreSimulationScale = baseScale
    appliedSimulationScale = target
    focusActive = true
    core.sendGlobalEvent('SetSimulationTimeScale', target)
    if requiemDebugEnabled() then print(string.format(
        '[Requiem:MarksmanAim] FOCUS ON | simScale %.3f -> %.3f (x%.3f)',
        baseScale, target, multiplier
    )) end
end

local function enableAim(record, status)
    if aimActive then return end

    local currentFov = number(camera.getFieldOfView(), number(camera.getBaseFieldOfView(), 1.0472))
    local multiplier = math.max(0.05, math.min(1.0, number(eagleCfg.zoomFovMultiplier, 0.50)))
    restoreFov = currentFov
    aimActive = true
    lastRecordId = currentRecordId(record)
    camera.setFieldOfView(currentFov * multiplier)

    if requiemDebugEnabled() then print(string.format(
        '[Requiem:MarksmanAim] ZOOM ON | id=%s | FOV %.1f -> %.1f deg (x%.3f) | Fatigue drain %.2f/s',
        tostring(lastRecordId), math.deg(currentFov), math.deg(currentFov * multiplier), multiplier,
        math.max(0.0, number(eagleCfg.fatiguePerSecond, 2.0))
    )) end

    if status and status.marksmanFocus == true then
        enableFocus()
    end
end

local function shouldAim(pressed)
    if gameplayUiOpen() or core.isWorldPaused() then return false, nil, nil end

    local status = marksmanStatus()
    if not status or status.eagleEye ~= true then return false, nil, status end
    if Actor.getStance(self) ~= Actor.STANCE.Weapon then return false, nil, status end

    local _, record = equippedRanged()
    if not record then return false, nil, status end
    if not pressed or fatigueExhausted then return false, record, status end
    return true, record, status
end

local function onFrame(dt)
    local pressed = guardPressed()
    if not pressed and fatigueExhausted then
        fatigueExhausted = false
    end

    local wantsAim, record, status = shouldAim(pressed)
    if not wantsAim then
        if aimActive then restoreAim(fatigueExhausted and 'fatigue-exhausted' or 'released-or-invalid') end
        return
    end

    if not aimActive then
        enableAim(record, status)
    else
        -- Maintain exact zoom even if another camera pass resets the current FOV
        -- during normal ranged animation transitions.
        local multiplier = math.max(0.05, math.min(1.0, number(eagleCfg.zoomFovMultiplier, 0.50)))
        if restoreFov ~= nil then camera.setFieldOfView(restoreFov * multiplier) end

        if status and status.marksmanFocus == true then
            if not focusActive then enableFocus() end
        elseif focusActive then
            restoreFocus('focus-perk-inactive')
        end
    end

    if aimActive then
        local hasFatigue, before, after = drainAimFatigue(dt)
        if not hasFatigue then
            fatigueExhausted = true
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:MarksmanAim] ZOOM FATIGUE EXHAUSTED | %.2f -> %.2f | release Block to re-arm',
                before, after
            )) end
            restoreAim('fatigue-exhausted')
        end
    end
end

local function onSave()
    return {
        aimActive = aimActive,
        restoreFov = restoreFov,
        focusActive = focusActive,
        restoreSimulationScale = restoreSimulationScale,
        appliedSimulationScale = appliedSimulationScale,
    }
end

local function onLoad(data)
    data = type(data) == 'table' and data or {}

    -- Recover from a save made while zoom/focus was active.
    if data.aimActive == true and tonumber(data.restoreFov) then
        pcall(camera.setFieldOfView, tonumber(data.restoreFov))
    end
    if data.focusActive == true and tonumber(data.restoreSimulationScale) then
        core.sendGlobalEvent('SetSimulationTimeScale', tonumber(data.restoreSimulationScale))
    end

    aimActive = false
    focusActive = false
    restoreFov = nil
    restoreSimulationScale = nil
    appliedSimulationScale = nil
    lastRecordId = nil
    fatigueExhausted = false
end

return {
    engineHandlers = {
        onFrame = onFrame,
        onSave = onSave,
        onLoad = onLoad,
        onInactive = function() restoreAim('inactive') end,
    },
}
