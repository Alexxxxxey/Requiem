---@omw-context player
-- Morrowind Requiem v0.96z81bz
-- Persistent Alcohol Level and intoxication penalties. Specific drinks never
-- apply their old negative Attribute effects; all penalties come from the shared
-- intoxication stage.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local camera = require('openmw.camera')
local core = require('openmw.core')
local I = require('openmw.interfaces')
local self = require('openmw.self')
local types = require('openmw.types')
local ui = require('openmw.ui')
local balance = require('scripts.Requiem.balance_config')

local Actor = types.Actor
local Weapon = types.Weapon
local cfg = balance.alcohol or {}
local L = core.l10n('Requiem')
local TAG = '[Requiem:Alcohol] '

local level = 0.0
local stageKey = 'sober'
local stumbleTimer = 0.0
local stumbleRollTimer = 0.0
local fallCheckAccumulator = 0.0
local fallCooldownTimer = 0.0
local swayTime = 0.0
local ownYaw, ownPitch, ownRoll = 0.0, 0.0, 0.0

local LEGACY_STAGE_ABILITY_IDS = {
    light = 'rq_intox_state_light',
    drunk = 'rq_intox_state_drunk',
    strong = 'rq_intox_state_strong',
    severe = 'rq_intox_state_severe',
}

local activeIntoxicationSpellId = nil
local activeIntoxicationRecordId = nil
local activeEffectCheckTimer = 0.0
local stageMessageKey

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback or 0.0 end
    return v
end

local function clamp(v, lo, hi)
    return math.max(lo, math.min(hi, number(v, lo)))
end

local function maxLevel()
    return math.max(1.0, number(cfg.maxLevel, 100.0))
end

local function resolveStage(value)
    value = math.max(0.0, number(value, 0.0))
    local order = { 'severe', 'strong', 'drunk', 'light' }
    for _, key in ipairs(order) do
        local row = (cfg.stages or {})[key] or {}
        if value >= math.max(0.0, number(row.minLevel, math.huge)) then
            return key, row
        end
    end
    return 'sober', (cfg.stages or {}).sober or {}
end

local function timerStepSeconds()
    return math.max(1, math.floor(number(cfg.activeEffectTimerStepSeconds, 5.0) + 0.5))
end

local function decayPerSecond()
    return math.max(0.0001, number(cfg.decayPerSecond, 0.10))
end

local function remainingIntoxicationSeconds()
    if level <= 0.0 then return 0.0 end
    return level / decayPerSecond()
end

local function timerRecordId(key, seconds)
    return string.format('rq_itx_%s_%04d', tostring(key), math.max(1, math.floor(number(seconds, 1))))
end

local function roundedTimerSeconds()
    local remaining = remainingIntoxicationSeconds()
    if remaining <= 0.0 then return 0 end
    local step = timerStepSeconds()
    return math.max(step, math.ceil(remaining / step) * step)
end

local function cleanupLegacyStageAbilities()
    local spells = Actor.spells(self)
    if not spells then return end
    for _, spellId in pairs(LEGACY_STAGE_ABILITY_IDS) do
        pcall(function() spells:remove(spellId) end)
    end
end

local function removeActiveIntoxicationSpells()
    local activeSpells = Actor.activeSpells(self)
    if not activeSpells then
        activeIntoxicationSpellId = nil
        activeIntoxicationRecordId = nil
        return
    end

    if activeIntoxicationSpellId and activeIntoxicationSpellId ~= '' then
        pcall(activeSpells.remove, activeSpells, activeIntoxicationSpellId)
    end

    -- Also clean stale copies from previous frames/saves. Timer record IDs are
    -- dedicated to this system and never represent real castable gameplay spells.
    local stale = {}
    for _, spell in pairs(activeSpells) do
        local id = string.lower(tostring(spell and spell.id or ''))
        if id:sub(1, 7) == 'rq_itx_' then
            stale[#stale + 1] = tostring(spell and spell.activeSpellId or '')
        end
    end
    for _, activeId in ipairs(stale) do
        if activeId ~= '' then pcall(activeSpells.remove, activeSpells, activeId) end
    end

    activeIntoxicationSpellId = nil
    activeIntoxicationRecordId = nil
end

local function findActiveTimer(activeSpells, recordId)
    for _, spell in pairs(activeSpells or {}) do
        if string.lower(tostring(spell and spell.id or '')) == string.lower(tostring(recordId or '')) then
            return spell
        end
    end
    return nil
end

local function syncActiveIntoxication(force)
    cleanupLegacyStageAbilities()

    if stageKey == 'sober' or level <= 0.0 then
        if activeIntoxicationSpellId or activeIntoxicationRecordId then
            removeActiveIntoxicationSpells()
        end
        return
    end

    local activeSpells = Actor.activeSpells(self)
    if not activeSpells then return end

    local seconds = roundedTimerSeconds()
    if seconds <= 0 then
        removeActiveIntoxicationSpells()
        return
    end
    local targetId = timerRecordId(stageKey, seconds)

    if not force and activeIntoxicationRecordId == targetId then
        local found = findActiveTimer(activeSpells, targetId)
        if found then
            activeIntoxicationSpellId = tostring(found.activeSpellId or '')
            return
        end
    end

    removeActiveIntoxicationSpells()
    activeSpells = Actor.activeSpells(self)
    if not activeSpells then return end

    local displayName = L('AlcoholActiveGroupName')
    local ok, err = pcall(activeSpells.add, activeSpells, {
        id = targetId,
        effects = { 0 },
        stackable = false,
        name = displayName,
        ignoreResistances = true,
        ignoreSpellAbsorption = true,
        ignoreReflect = true,
    })
    if not ok then
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(string.format('%sACTIVE TIMER FAILED | stage=%s | record=%s | %s', TAG, tostring(stageKey), targetId, tostring(err))) end
        end
        return
    end

    local added = findActiveTimer(activeSpells, targetId)
    activeIntoxicationRecordId = targetId
    activeIntoxicationSpellId = tostring(added and added.activeSpellId or '')

    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sACTIVE TIMER | stage=%s | level=%.1f | remaining=%.1fs | recordDuration=%ds | record=%s | active=%s',
            TAG, tostring(stageKey), level, remainingIntoxicationSeconds(), seconds, targetId,
            tostring(activeIntoxicationSpellId ~= '' and activeIntoxicationSpellId or 'pending'))) end
    end
end

local function stageRow()
    local key, row = resolveStage(level)
    stageKey = key
    return row
end

stageMessageKey = {
    light = 'AlcoholStageLightMessage',
    drunk = 'AlcoholStageDrunkMessage',
    strong = 'AlcoholStageStrongMessage',
    severe = 'AlcoholStageSevereMessage',
    sober = 'AlcoholStageSoberMessage',
}

local function setStageFromLevel(showMessage)
    local old = stageKey
    local key = select(1, resolveStage(level))
    stageKey = key
    if old ~= key then
        syncActiveIntoxication(true)
        if showMessage then
            local msgKey = stageMessageKey[key]
            if msgKey then pcall(ui.showMessage, L(msgKey)) end
            if cfg.debugLogging ~= false then
                if requiemDebugEnabled() then print(string.format('%sSTAGE | %s -> %s | level=%.1f', TAG, tostring(old), tostring(key), level)) end
            end
        end
    end
end

local function drinkId(item)
    return string.lower(tostring(item and item.recordId or ''))
end

local function onConsume(item)
    if cfg.enabled ~= true then return end
    local id = drinkId(item)
    local drink = (cfg.drinks or {})[id]
    if not drink then return end

    local before = level
    if drink.forceMaxIntoxication == true then
        level = maxLevel()
    else
        level = clamp(level + math.max(0.0, number(drink.alcoholLevel, 0.0)), 0.0, maxLevel())
    end
    setStageFromLevel(true)
    -- Drinking again must refresh the visible remaining-time countdown even if
    -- the intoxication stage itself did not change.
    syncActiveIntoxication(true)

    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sDRINK | id=%s | key=%s | %.1f -> %.1f | stage=%s | forceMax=%s',
            TAG, id, tostring(drink.key or '?'), before, level, stageKey, tostring(drink.forceMaxIntoxication == true))) end
    end
end

local function movementState()
    local movement = I.RequiemMovement
    if movement and type(movement.isMoving) == 'function' then
        local okMove, moving = pcall(movement.isMoving)
        local okRun, running = pcall(movement.isRunning)
        local okSprint, sprinting = pcall(movement.isSprinting)
        if okMove then
            return moving == true, okRun and running == true, okSprint and sprinting == true
        end
    end
    local controls = self.controls
    if not controls then return false, false, false end
    local f = number(controls.movement, 0.0)
    local s = number(controls.sideMovement, 0.0)
    local moving = math.sqrt(f*f+s*s) > 0.05
    return moving, moving and controls.run == true, false
end

local function requestAlcoholFall(duration)
    local ok = pcall(function()
        self:sendEvent('RequiemAlcoholFall', { duration = duration, level = level, stage = stageKey })
    end)
    return ok
end

local function maybeStartAlcoholFall(dt)
    if fallCooldownTimer > 0.0 then return end
    local fallStageKey = tostring(cfg.fallStageKey or 'severe')
    if stageKey ~= fallStageKey then
        fallCheckAccumulator = 0.0
        return
    end
    local row = (cfg.stages or {})[stageKey] or {}
    local runChance = math.max(0.0, number(row.fallRunChancePerSecond, 0.0))
    local sprintChance = math.max(0.0, number(row.fallSprintChancePerSecond, 0.0))
    if runChance <= 0.0 and sprintChance <= 0.0 then
        fallCheckAccumulator = 0.0
        return
    end

    if Actor.isSwimming(self) or (Actor.isOnGround and not Actor.isOnGround(self)) or not Actor.canMove(self) then
        fallCheckAccumulator = 0.0
        return
    end

    local moving, running, sprinting = movementState()
    if not moving or (not running and not sprinting) then
        fallCheckAccumulator = 0.0
        return
    end

    fallCheckAccumulator = fallCheckAccumulator + math.max(0.0, number(dt, 0.0))
    local interval = math.max(0.05, number(cfg.fallCheckIntervalSeconds, 0.25))
    if fallCheckAccumulator < interval then return end
    local windows = math.floor(fallCheckAccumulator / interval)
    fallCheckAccumulator = fallCheckAccumulator - windows * interval

    local chancePerSecond = sprinting and sprintChance or runChance
    local chance = math.min(1.0, chancePerSecond * interval * windows)
    if chance <= 0.0 or math.random() >= chance then return end

    local duration = math.max(0.05, number(row.fallKnockdownDurationSeconds, 1.30))
    if requestAlcoholFall(duration) then
        fallCooldownTimer = math.max(duration, number(row.fallCooldownSeconds, 2.0))
        stumbleTimer = duration
        stumbleRollTimer = duration
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(string.format('%sFALL | stage=%s | sprint=%s | chance/s=%.2f | duration=%.2f | cooldown=%.2f | level=%.1f',
                TAG, tostring(stageKey), tostring(sprinting), chancePerSecond, duration, fallCooldownTimer, level)) end
        end
    end
end

local function isRangedReadied()
    if Actor.getStance(self) ~= Actor.STANCE.Weapon then return false end
    local ok, item = pcall(Actor.getEquipment, self, Actor.EQUIPMENT_SLOT.CarriedRight)
    if not ok or not item or not Weapon.objectIsInstance(item) then return false end
    local okRec, rec = pcall(Weapon.record, item)
    if not okRec or not rec then return false end
    return rec.type == Weapon.TYPE.MarksmanBow or rec.type == Weapon.TYPE.MarksmanCrossbow
end

local function clearCameraOffsets()
    local baseYaw = number(camera.getExtraYaw(), 0.0) - ownYaw
    local basePitch = number(camera.getExtraPitch(), 0.0) - ownPitch
    local baseRoll = number(camera.getExtraRoll(), 0.0) - ownRoll
    camera.setExtraYaw(baseYaw)
    camera.setExtraPitch(basePitch)
    camera.setExtraRoll(baseRoll)
    ownYaw, ownPitch, ownRoll = 0.0, 0.0, 0.0
end

local function onFrame(dt)
    if cfg.enabled ~= true then
        if math.abs(ownYaw)+math.abs(ownPitch)+math.abs(ownRoll) > 0.000001 then clearCameraOffsets() end
        return
    end

    local row = stageRow()
    local ampDeg = math.max(0.0, number(row.aimSwayDegrees, 0.0))
    local shouldSway = ampDeg > 0.0001 and isRangedReadied()
    local baseYaw = number(camera.getExtraYaw(), 0.0) - ownYaw
    local basePitch = number(camera.getExtraPitch(), 0.0) - ownPitch
    local baseRoll = number(camera.getExtraRoll(), 0.0) - ownRoll

    swayTime = swayTime + math.max(0.0, number(dt, 0.0))
    local yaw, pitch, roll = 0.0, 0.0, 0.0
    if shouldSway then
        local a = math.rad(ampDeg)
        yaw = a * math.sin(swayTime * 4.10)
        pitch = a * 0.70 * math.sin(swayTime * 5.17 + 1.10)
    end
    if stumbleRollTimer > 0.0 then
        local severe = (cfg.stages or {}).severe or {}
        local a = math.rad(math.max(0.0, number(severe.stumbleCameraRollDegrees, 0.0)))
        roll = a * math.sin(swayTime * 18.0)
    end

    camera.setExtraYaw(baseYaw + yaw)
    camera.setExtraPitch(basePitch + pitch)
    camera.setExtraRoll(baseRoll + roll)
    ownYaw, ownPitch, ownRoll = yaw, pitch, roll
end

local function onUpdate(dt)
    dt = math.max(0.0, number(dt, 0.0))
    if cfg.enabled ~= true then return end

    if level > 0.0 and dt > 0.0 then
        level = math.max(0.0, level - math.max(0.0, number(cfg.decayPerSecond, 0.10)) * dt)
        setStageFromLevel(true)
    end
    if stumbleTimer > 0.0 then stumbleTimer = math.max(0.0, stumbleTimer - dt) end
    if stumbleRollTimer > 0.0 then stumbleRollTimer = math.max(0.0, stumbleRollTimer - dt) end
    if fallCooldownTimer > 0.0 then fallCooldownTimer = math.max(0.0, fallCooldownTimer - dt) end

    activeEffectCheckTimer = activeEffectCheckTimer + dt
    if activeEffectCheckTimer >= 1.0 then
        activeEffectCheckTimer = activeEffectCheckTimer - math.floor(activeEffectCheckTimer)
        syncActiveIntoxication(false)
    end

    maybeStartAlcoholFall(dt)
end

local function getState()
    local row = stageRow()
    local movePenalty = clamp(number(row.movementPenaltyPercent, 0.0), 0.0, 100.0)
    local sprintPenalty = clamp(number(row.sprintSpeedPenaltyPercent, 0.0), 0.0, 100.0)
    local stumblePenalty = 0.0
    if stumbleTimer > 0.0 then
        stumblePenalty = clamp(number(((cfg.stages or {}).severe or {}).stumbleMovementPenaltyPercent, 0.0), 0.0, 100.0)
    end
    return {
        level = level,
        maxLevel = maxLevel(),
        stage = stageKey,
        remainingSeconds = remainingIntoxicationSeconds(),
        spellCostMultiplier = 1.0 + math.max(0.0, number(row.spellCostIncreasePercent, 0.0)) / 100.0,
        attackBlockStaminaCostMultiplier = 1.0 + math.max(0.0, number(row.attackBlockStaminaCostIncreasePercent, 0.0)) / 100.0,
        noiseMultiplier = 1.0 + math.max(0.0, number(row.noiseIncreasePercent, 0.0)) / 100.0,
        movementMultiplier = (1.0 - movePenalty / 100.0) * (1.0 - stumblePenalty / 100.0),
        sprintMultiplier = 1.0 - sprintPenalty / 100.0,
        aimSwayDegrees = math.max(0.0, number(row.aimSwayDegrees, 0.0)),
        stumbling = stumbleTimer > 0.0,
    }
end

local function onSave()
    return { level = level, stage = stageKey }
end

local function onLoad(data)
    clearCameraOffsets()
    data = type(data) == 'table' and data or {}
    level = clamp(number(data.level, 0.0), 0.0, maxLevel())
    stageKey = select(1, resolveStage(level))
    activeIntoxicationSpellId, activeIntoxicationRecordId = nil, nil
    activeEffectCheckTimer = 0.0
    cleanupLegacyStageAbilities()
    syncActiveIntoxication(true)
    stumbleTimer, stumbleRollTimer, fallCheckAccumulator, fallCooldownTimer, swayTime = 0.0, 0.0, 0.0, 0.0, 0.0
end

local function onInit()
    level, stageKey = 0.0, 'sober'
    activeIntoxicationSpellId, activeIntoxicationRecordId = nil, nil
    activeEffectCheckTimer = 0.0
    cleanupLegacyStageAbilities()
    syncActiveIntoxication(true)
    stumbleTimer, stumbleRollTimer, fallCheckAccumulator, fallCooldownTimer, swayTime = 0.0, 0.0, 0.0, 0.0, 0.0
    if requiemDebugEnabled() then print(string.format('%sv0.96z81bz PLAYER armed | decay=%.3f/s | active intoxication timer=true | timerStep=%ds | drunken falls=final-stage-only scripted-vanilla-knockdown', TAG, decayPerSecond(), timerStepSeconds())) end
end

return {
    interfaceName = 'RequiemAlcohol',
    interface = { version = 1, getState = getState },
    engineHandlers = {
        onInit = onInit,
        onLoad = onLoad,
        onSave = onSave,
        onConsume = onConsume,
        onUpdate = onUpdate,
        onFrame = onFrame,
        onInactive = clearCameraOffsets,
    },
}
