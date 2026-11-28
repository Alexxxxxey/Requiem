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

local rules = require('scripts.Requiem.alcohol_rules')

local Actor = types.Actor
local Weapon = types.Weapon
local cfg = balance.alcohol or {}
local L = core.l10n('Requiem')
local TAG = '[Requiem:Alcohol] '

local level = 0.0
local stageKey = 'sober'
local severeThreshold
local lastGameTime, lastSimTime
local stumbleTimer = 0.0
local stumbleRollTimer = 0.0
local fallCheckAccumulator = 0.0
local fallCooldownTimer = 0.0
local sprintFallArmed = true
local jumpPending, jumpWasAirborne = false, false
local swayTime = 0.0
local ownYaw, ownPitch, ownRoll = 0.0, 0.0, 0.0

local LEGACY_STAGE_ABILITY_IDS = {
    light = 'rq_intox_state_light',
    drunk = 'rq_intox_state_drunk',
    strong = 'rq_intox_state_strong',
    severe = 'rq_intox_state_severe',
}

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

local function personalThreshold()
    return rules.severeThreshold(Actor.stats.attributes.endurance(self).base)
end

local function levelAt(gameTime, simTime)
    if level <= 0 or not lastSimTime then return level, false end
    local elapsed = math.max(0, simTime - lastSimTime)
    local scale = core.getGameTimeScale()
    local skipped = gameTime - lastGameTime - elapsed * scale
    -- GameHour is stored as a float. Ignore subsecond calendar rounding on
    -- ordinary frames. A completed hour of Wait/Rest advances it by 3600.
    local timeSkipped = skipped > 1
    if timeSkipped then elapsed = elapsed + skipped / (scale > 0 and scale or 1) end
    return math.max(0, level - elapsed * cfg.decayPerSecond), timeSkipped
end

local function advanceLevel()
    local gameTime, simTime = core.getGameTime(), core.getSimulationTime()
    local skipped
    level, skipped = levelAt(gameTime, simTime)
    lastGameTime, lastSimTime = gameTime, simTime
    return skipped
end

local function remainingIntoxicationSeconds()
    if level <= 0.0 then return 0.0 end
    return level / cfg.decayPerSecond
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
        activeIntoxicationRecordId = nil
        return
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
    if stageKey == 'sober' or level <= 0.0 then
        if force or activeIntoxicationRecordId then
            removeActiveIntoxicationSpells()
        end
        return
    end

    local activeSpells = Actor.activeSpells(self)
    if not activeSpells then return end

    local remaining = remainingIntoxicationSeconds()
    if not force and activeIntoxicationRecordId then
        local found = findActiveTimer(activeSpells, activeIntoxicationRecordId)
        if found then
            local effect = found.effects[1]
            if effect and effect.durationLeft
                and (math.abs(effect.durationLeft - remaining) <= cfg.activeEffectTimerStepSeconds + 1
                    or (remaining > rules.maxTimerSeconds and effect.durationLeft > 0)) then
                return
            end
        end
    end

    local seconds = math.min(rules.maxTimerSeconds, rules.roundTimer(remaining))
    local targetId = rules.timerId(stageKey, seconds)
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

    activeIntoxicationRecordId = targetId

    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sACTIVE TIMER | stage=%s | level=%.1f | remaining=%.1fs | recordDuration=%ds | record=%s',
            TAG, tostring(stageKey), level, remainingIntoxicationSeconds(), seconds, targetId)) end
    end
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
    local key = rules.stage(level, severeThreshold)
    stageKey = key
    if old ~= key then
        if showMessage then
            local msgKey = stageMessageKey[key]
            if msgKey then pcall(ui.showMessage, L(msgKey)) end
            if cfg.debugLogging ~= false then
                if requiemDebugEnabled() then print(string.format('%sSTAGE | %s -> %s | level=%.1f', TAG, tostring(old), tostring(key), level)) end
            end
        end
    end
    return old ~= key
end

local function drinkId(item)
    return string.lower(tostring(item and item.recordId or ''))
end

local function onConsume(item)
    if cfg.enabled ~= true then return end
    local id = drinkId(item)
    local drink = (cfg.drinks or {})[id]
    if not drink then return end

    advanceLevel()
    severeThreshold = personalThreshold()
    local maxLevel = rules.maxLevel(severeThreshold)
    local before = level
    if drink.forceMaxIntoxication == true then
        level = maxLevel
    else
        level = clamp(level + math.max(0.0, number(drink.alcoholLevel, 0.0)), 0.0, maxLevel)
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
        local okSprint, sprinting = pcall(movement.isSprinting)
        if okMove then
            return moving == true, okSprint and sprinting == true
        end
    end
    local controls = self.controls
    if not controls then return false, false end
    local f = number(controls.movement, 0.0)
    local s = number(controls.sideMovement, 0.0)
    local moving = math.sqrt(f*f+s*s) > 0.05
    return moving, false
end

local function requestAlcoholFall(duration)
    local ok = pcall(function()
        self:sendEvent('RequiemAlcoholFall', { duration = duration, level = level, stage = stageKey })
    end)
    return ok
end

local function startAlcoholFall(row, cause)
    local duration = math.max(0.05, number(row.fallKnockdownDurationSeconds, 1.30))
    if requestAlcoholFall(duration) then
        jumpPending, jumpWasAirborne = false, false
        fallCheckAccumulator = 0.0
        fallCooldownTimer = duration
        if cause == 'sprint' then sprintFallArmed = false end
        stumbleTimer = duration
        stumbleRollTimer = duration
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(string.format('%sFALL | stage=%s | cause=%s | duration=%.2f | level=%.1f',
                TAG, tostring(stageKey), cause, duration, level)) end
        end
    end
end

local function onSkillUsed(skill, params)
    if skill ~= 'acrobatics' or not params
        or params.useType ~= I.SkillProgression.SKILL_USE_TYPES.Acrobatics_Jump then return end
    if cfg.enabled ~= true or stageKey ~= tostring(cfg.fallStageKey or 'severe')
        or fallCooldownTimer > 0.0 or Actor.isSwimming(self) or not Actor.canMove(self) then return end
    -- Observe an executed native jump, not held input, ledge falls or levitation.
    -- Wait for landing so the existing ground knockdown never plays in midair.
    jumpPending = true
    jumpWasAirborne = not Actor.isOnGround(self)
end

-- Listed after leveling so this observer runs before retired Acrobatics XP is
-- suppressed (reverse handler order). Never consume or modify skill-use events.
I.SkillProgression.addSkillUsedHandler(onSkillUsed)

local function maybeStartAlcoholFall(dt)
    if dt <= 0.0 or core.isWorldPaused() then return end
    if stageKey ~= tostring(cfg.fallStageKey or 'severe')
        or Actor.isSwimming(self) or not Actor.canMove(self) then
        jumpPending, jumpWasAirborne = false, false
        fallCheckAccumulator = 0.0
        return
    end
    if not Actor.isOnGround(self) then
        if jumpPending then jumpWasAirborne = true end
        fallCheckAccumulator = 0.0
        return
    end
    if fallCooldownTimer > 0.0 then return end
    local row = (cfg.stages or {})[stageKey] or {}
    if jumpPending and jumpWasAirborne then
        jumpPending, jumpWasAirborne = false, false
        fallCheckAccumulator = 0.0
        startAlcoholFall(row, 'jump')
        return
    end
    local moving, sprinting = movementState()
    if not sprinting then sprintFallArmed = true end
    if not moving or not sprinting or not sprintFallArmed then
        fallCheckAccumulator = 0.0
        return
    end
    fallCheckAccumulator = fallCheckAccumulator + dt
    local interval = math.max(0.05, number(cfg.fallCheckIntervalSeconds, 0.25))
    if fallCheckAccumulator < interval then return end
    local windows = math.floor(fallCheckAccumulator / interval)
    fallCheckAccumulator = fallCheckAccumulator - windows * interval
    if windows > 0 then startAlcoholFall(row, 'sprint') end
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

    local row = cfg.stages[stageKey]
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

local motion
local function releaseMotion()
    if motion then motion.reset(); motion = nil end
end

local function updateMotion(dt)
    if not cfg.animation or not cfg.animation.enabled or stageKey ~= 'severe'
        or stumbleTimer > 0 or not I.AnimationController then releaseMotion(); return end
    if dt <= 0 or core.isWorldPaused() then return end
    motion = motion or require('scripts.Requiem.intoxication_animation')
    motion.update(dt, stageKey == cfg.fallStageKey and not sprintFallArmed)
end

local function onUpdate(dt)
    dt = math.max(0.0, number(dt, 0.0))
    if cfg.enabled ~= true then
        jumpPending, jumpWasAirborne = false, false
        releaseMotion()
        return
    end

    local skipped, stageChanged, capChanged = false, false, false
    severeThreshold = personalThreshold()
    if level > 0 then
        skipped = advanceLevel()
        local cap = rules.maxLevel(severeThreshold)
        if level > cap then
            level, capChanged = cap, true
        end
        stageChanged = setStageFromLevel(true)
    end
    if stumbleTimer > 0.0 then stumbleTimer = math.max(0.0, stumbleTimer - dt) end
    if stumbleRollTimer > 0.0 then stumbleRollTimer = math.max(0.0, stumbleRollTimer - dt) end
    if fallCooldownTimer > 0.0 then fallCooldownTimer = math.max(0.0, fallCooldownTimer - dt) end

    activeEffectCheckTimer = activeEffectCheckTimer + dt
    if stageChanged or capChanged or skipped or activeEffectCheckTimer >= 1.0 then
        activeEffectCheckTimer = 0.0
        syncActiveIntoxication(stageChanged or capChanged)
    end

    maybeStartAlcoholFall(dt)
    updateMotion(dt)
end

local function getState()
    local row = cfg.stages[stageKey]
    local movePenalty = clamp(number(row.movementPenaltyPercent, 0.0), 0.0, 100.0)
    local sprintPenalty = clamp(number(row.sprintSpeedPenaltyPercent, 0.0), 0.0, 100.0)
    local stumblePenalty = 0.0
    if stumbleTimer > 0.0 then
        stumblePenalty = clamp(number(((cfg.stages or {}).severe or {}).stumbleMovementPenaltyPercent, 0.0), 0.0, 100.0)
    end
    return {
        level = level,
        maxLevel = rules.maxLevel(severeThreshold or personalThreshold()),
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
    local threshold = personalThreshold()
    local savedLevel = levelAt(core.getGameTime(), core.getSimulationTime())
    savedLevel = math.min(savedLevel, rules.maxLevel(threshold))
    return { level = savedLevel, stage = rules.stage(savedLevel, threshold),
        fallRemaining = stumbleTimer, sprintFallArmed = sprintFallArmed,
        jumpPending = jumpPending, jumpWasAirborne = jumpWasAirborne }
end

local function onLoad(data)
    releaseMotion()
    clearCameraOffsets()
    data = type(data) == 'table' and data or {}
    severeThreshold = personalThreshold()
    level = clamp(number(data.level, 0.0), 0.0, rules.maxLevel(severeThreshold))
    lastGameTime, lastSimTime = core.getGameTime(), core.getSimulationTime()
    stageKey = rules.stage(level, severeThreshold)
    activeIntoxicationRecordId = nil
    activeEffectCheckTimer = 0.0
    cleanupLegacyStageAbilities()
    syncActiveIntoxication(true)
    stumbleTimer, stumbleRollTimer, fallCheckAccumulator, fallCooldownTimer, swayTime = 0.0, 0.0, 0.0, 0.0, 0.0
    stumbleTimer = math.max(0, number(data.fallRemaining, 0))
    stumbleRollTimer, fallCooldownTimer = stumbleTimer, stumbleTimer
    sprintFallArmed = data.sprintFallArmed ~= false
    jumpPending, jumpWasAirborne = data.jumpPending == true, data.jumpWasAirborne == true
end

local function onInit()
    releaseMotion()
    level, stageKey = 0.0, 'sober'
    severeThreshold = personalThreshold()
    lastGameTime, lastSimTime = nil, nil
    activeIntoxicationRecordId = nil
    activeEffectCheckTimer = 0.0
    cleanupLegacyStageAbilities()
    syncActiveIntoxication(true)
    stumbleTimer, stumbleRollTimer, fallCheckAccumulator, fallCooldownTimer, swayTime = 0.0, 0.0, 0.0, 0.0, 0.0
    sprintFallArmed = true
    jumpPending, jumpWasAirborne = false, false
    if requiemDebugEnabled() then print(string.format('%sv0.96z81bz PLAYER armed | decay=%.3f/s | active intoxication timer=true | timerStep=%ds | drunken falls=final-stage-only scripted-recovery', TAG, cfg.decayPerSecond, cfg.activeEffectTimerStepSeconds)) end
end

return {
    interfaceName = 'RequiemAlcohol',
    interface = { version = 1, getState = getState, getSevereThreshold = personalThreshold },
    engineHandlers = {
        onInit = onInit,
        onLoad = onLoad,
        onSave = onSave,
        onConsume = onConsume,
        onUpdate = onUpdate,
        onFrame = onFrame,
        onInactive = function() releaseMotion(); clearCameraOffsets() end,
        onTeleported = releaseMotion,
    },
}
