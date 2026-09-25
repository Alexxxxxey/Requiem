-- Morrowind Requiem v0.87b Charge swept-contact fallback + v0.84m sprint-eligibility gate + v0.84l recovery movement + v0.83 attack timing.
-- POWER visual Recovery still runs at native playback (v0.84k fix). Ordinary
-- moving Power attacks now stop at the STRIKE -> RECOVERY boundary only for the
-- duration of that native visual follow animation; movement is then restored
-- while the longer Requiem mechanical recovery continues to block new attacks.
--
-- Accepted input semantics:
--   * release before the effective minimum Normal wind-up is delayed until that
--     minimum, then becomes NORMAL
--   * release between minimum Normal and full Power wind-up = NORMAL immediately
--   * reach the effective full Power wind-up = POWER + automatic release
-- v0.83 Normal and Power wind-up bases come from the equipped melee profile;
-- explicit Attack Speed scales both together with Strike and Recovery.
--
-- v0.55d makes the animation itself communicate that threshold:
--   * weapon animation start -> "max attack" is normalized to exactly the
--     profile-specific Power threshold, then applies explicit Attack Speed.
--   * release/strike ("max attack" -> "hit") has its own target duration.
--   * recovery/follow ("follow start" -> "follow stop") has its own target
--     duration and is intentionally the slower/heavier part of the cycle.
--
-- OpenMW 0.51 already plays these attack sections separately, so the cleanest
-- implementation is to modify AnimationController playBlended options for each
-- section instead of repeatedly forcing one speed over the whole attack.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local animation = require('openmw.animation')
local core = require('openmw.core')
local I = require('openmw.interfaces')
local input = require('openmw.input')
local self = require('openmw.self')
local types = require('openmw.types')

local balance = require('scripts.Requiem.balance_config')
local pure = require('scripts.Requiem.pure_bonuses')
local equipmentStats = require('scripts.Requiem.equipment_stats')
local weaponSpecializations = require('scripts.Requiem.weapon_specializations')
local cfg = (balance.combat or {}).attackTempo or {}
local modeCfg = (balance.combat or {}).attackModes or {}
local moveCfg = (balance.combat or {}).powerAttackMovement or {}
local movementCfg = balance.movement or {}

local Actor = types.Actor
local Weapon = types.Weapon

local activeAttack = false
local attackElapsed = 0.0
local attackSerial = 0
local releaseContext = nil
local lastWindupLogSerial = -1
local powerWindupLocked = false
local powerPostReleaseRemaining = 0.0
local powerMovementPhase = 'NONE'
local lastMovementLockState = false
local powerAutoReleaseLatched = false
local powerAutoReleaseSerial = -1
local lastPhysicalUseHeld = false
local heldAttackType = self.ATTACK_TYPE.NoAttack
local normalReleaseDelayed = false
local normalReleaseDelaySerial = -1
local forcedReleaseMode = nil
local forcedReleaseModeSerial = -1
local sprintPowerGateSerial = -1
local powerCommitmentKind = 'NONE'
local powerFixedMovement = 0.0
local powerFixedSideMovement = 0.0
local powerChargeActive = false
local powerFinalStopRemaining = 0.0
local powerMovingStepRemaining = 0.0
local powerMovementRecoveryRemaining = 0.0
local powerRecoveryInputLockLoggedSerial = -1
local powerChargeStrikeRemaining = 0.0
local powerChargeStrikeDuration = 0.0
local powerChargeStrikeSerial = -1
local powerChargeStrikeAttackType = nil

local PROFILE_BY_TYPE = {
    [Weapon.TYPE.ShortBladeOneHand] = 'shortBlade1H',
    [Weapon.TYPE.LongBladeOneHand] = 'longBlade1H',
    [Weapon.TYPE.LongBladeTwoHand] = 'longBlade2H',
    [Weapon.TYPE.AxeOneHand] = 'axe1H',
    [Weapon.TYPE.AxeTwoHand] = 'axe2H',
    [Weapon.TYPE.BluntOneHand] = 'blunt1H',
    [Weapon.TYPE.BluntTwoClose] = 'warhammer2H',
    [Weapon.TYPE.BluntTwoWide] = 'staff2H',
    [Weapon.TYPE.SpearTwoWide] = 'spear2H',
}

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback or 0.0 end
    return v
end

local function clamp01(v)
    v = number(v, 0.0)
    if v < 0.0 then return 0.0 end
    if v > 1.0 then return 1.0 end
    return v
end

local function endsWith(value, suffix)
    value = tostring(value or '')
    suffix = tostring(suffix or '')
    if suffix == '' then return true end
    if #value < #suffix then return false end
    return value:sub(#value - #suffix + 1) == suffix
end

local function contains(value, needle)
    return tostring(value or ''):find(tostring(needle or ''), 1, true) ~= nil
end

local function optionValue(options, camelName, lowerName, fallback)
    if type(options) ~= 'table' then return fallback end
    local value = options[camelName]
    if value == nil and lowerName then value = options[lowerName] end
    if value == nil then return fallback end
    return value
end

local function getWeaponRecord()
    local ok, item = pcall(Actor.getEquipment, self, Actor.EQUIPMENT_SLOT.CarriedRight)
    if not ok or not item then return nil, nil end
    local okWeapon, isWeapon = pcall(Weapon.objectIsInstance, item)
    if not okWeapon or not isWeapon then return nil, nil end
    local okRecord, record = pcall(Weapon.record, item)
    if not okRecord then return nil, nil end
    return record, item
end

local function getProfile()
    local record, item = getWeaponRecord()
    if not record then
        return 'handToHand', nil
    end
    local stats = equipmentStats.getWeaponStats(item or record)
    local explicitProfile = stats and stats.speedProfile or nil
    return explicitProfile or PROFILE_BY_TYPE[record.type], record
end

local function getProfileConfig(profileName)
    local profiles = cfg.profiles or {}
    local profile = profiles[profileName]
    if type(profile) ~= 'table' then return nil end
    return profile
end

local function weaponPerkSpeedMultiplier(subtype)
    local perkMultiplier = 1.0
    local perks = I.RequiemPerks
    if perks and type(perks.weaponAttackSpeedMultiplier) == 'function' then
        local ok, value = pcall(perks.weaponAttackSpeedMultiplier, subtype)
        if ok then perkMultiplier = math.max(0.05, number(value, 1.0)) end
    end

    -- Racial/general Attack Speed is weapon-only. Hand-to-Hand keeps its own
    -- cadence, while every equipped melee weapon receives the same multiplier.
    local record = select(1, getWeaponRecord())
    local racialMultiplier = 1.0
    if record then
        racialMultiplier = math.max(0.05,
            1.0 + math.max(0.0, number((pure.get(self) or {}).attackSpeedPercent, 0.0)) / 100.0)
    end
    return perkMultiplier * racialMultiplier
end

local function baseThresholdSeconds(profileName)
    local profile = profileName and getProfileConfig(profileName) or nil
    local profileBase = profile and number(profile.powerWindupSeconds, nil) or nil
    if profileBase and profileBase > 0.0 then
        return math.max(0.05, profileBase)
    end
    return math.max(0.05, number(modeCfg.powerHoldSeconds, 0.35))
end

local function baseNormalWindupSeconds(profileName)
    local profile = profileName and getProfileConfig(profileName) or nil
    local profileBase = profile and number(profile.normalWindupSeconds, nil) or nil
    if profileBase and profileBase > 0.0 then
        return math.max(0.01, profileBase)
    end
    return 0.08
end

-- v0.82: each weapon profile owns its BASE Power wind-up. v0.81a's Attack
-- Speed rule remains universal: the Power threshold is the visual end of
-- WINDUP and the auto-release instant, and is divided by the same multiplier
-- as STRIKE and RECOVERY.
local function thresholdSeconds()
    local profileName, record = getProfile()
    local subtype = record and ((weaponSpecializations.forWeaponType(record.type) or {}).id) or nil
    return baseThresholdSeconds(profileName) / weaponPerkSpeedMultiplier(subtype)
end

local function normalWindupSeconds()
    local profileName, record = getProfile()
    local subtype = record and ((weaponSpecializations.forWeaponType(record.type) or {}).id) or nil
    local value = baseNormalWindupSeconds(profileName) / weaponPerkSpeedMultiplier(subtype)
    return math.min(value, math.max(0.01, thresholdSeconds() - 0.01))
end

local function autoReleaseEnabled()
    return modeCfg.autoReleaseAtPowerThreshold ~= false
end

local function physicalUseHeld()
    -- Read the resolved input action, not self.controls.use. Once v0.81 forces
    -- controls.use to NoAttack, the physical/action binding can remain held; the
    -- distinction is what lets us suppress accidental repeat attacks until the
    -- player genuinely releases the button/key/controller action.
    if type(input.getBooleanActionValue) == 'function' then
        local ok, held = pcall(input.getBooleanActionValue, 'Use')
        if ok then return held == true end
    end
    if type(input.isActionPressed) == 'function' and input.ACTION then
        local ok, held = pcall(input.isActionPressed, input.ACTION.Use)
        if ok then return held == true end
    end
    return false
end

local function movementMagnitude()
    local controls = self.controls
    if not controls then return 0.0 end
    local forward = number(controls.movement, 0.0)
    local side = number(controls.sideMovement, 0.0)
    return math.sqrt(forward * forward + side * side)
end

local function currentWeaponSubtype()
    local _, record = getProfile()
    if not record then return nil end
    local spec = weaponSpecializations.forWeaponType(record.type) or {}
    return spec.id
end

local function sprintFatigueAvailable()
    local fatigue = Actor.stats.dynamic.fatigue(self)
    if not fatigue then return false end
    return number(fatigue.current, 0.0) > number(movementCfg.sprintMinimumFatigue, 0.10)
end

local function sprintRequested()
    -- v0.84m: Charge must never treat a held Sprint key as proof that Sprint is
    -- actually available. RequiemMovement owns the authoritative Sprint gate
    -- (Fatigue, movement, sneak, canMove, pause, Dodge, etc.). If that interface
    -- answers successfully, even `false` is authoritative and we must not fall
    -- through to raw input. The explicit Fatigue check also closes a one-frame
    -- ordering edge when Sprint has just exhausted before this script captures
    -- Power commitment.
    if not sprintFatigueAvailable() then return false end

    local movement = I.RequiemMovement
    if movement and type(movement.isSprinting) == 'function' then
        local ok, value = pcall(movement.isSprinting)
        if ok then return value == true end
    end

    -- Compatibility fallback only when RequiemMovement is unavailable/failed.
    -- It still cannot bypass the Fatigue gate above.
    local sprintInput = I.RequiemSprintInput
    if sprintInput then
        if type(sprintInput.isCustomPressed) == 'function' then
            local ok, value = pcall(sprintInput.isCustomPressed)
            if ok and value == true then return movementMagnitude() > number(moveCfg.movementInputThreshold, 0.05) end
        end
        if type(sprintInput.isRunPressed) == 'function' then
            local ok, value = pcall(sprintInput.isRunPressed)
            if ok and value == true then return movementMagnitude() > number(moveCfg.movementInputThreshold, 0.05) end
        end
    end
    return false
end

local function chargeUnlocked(subtype)
    local perks = I.RequiemPerks
    if not perks or type(perks.canSprintPowerAttack) ~= 'function' then return false end
    local ok, value = pcall(perks.canSprintPowerAttack, subtype)
    return ok and value == true
end

local function resetPowerCommitment()
    powerCommitmentKind = 'NONE'
    powerFixedMovement = 0.0
    powerFixedSideMovement = 0.0
    powerChargeActive = false
    powerMovingStepRemaining = 0.0
    powerMovementRecoveryRemaining = 0.0
    powerChargeStrikeRemaining = 0.0
    powerChargeStrikeDuration = 0.0
    powerChargeStrikeSerial = -1
    powerChargeStrikeAttackType = nil
end

local function capturePowerCommitment()
    local controls = self.controls
    if not controls then return end
    local threshold = number(moveCfg.movementInputThreshold, 0.05)
    local forward = number(controls.movement, 0.0)
    local side = number(controls.sideMovement, 0.0)
    local magnitude = math.sqrt(forward * forward + side * side)
    local subtype = currentWeaponSubtype()
    local sprinting = sprintRequested()
    local charge = sprinting and chargeUnlocked(subtype)

    powerChargeActive = charge
    if charge then
        powerCommitmentKind = 'CHARGE'
        if moveCfg.chargeForcesForward ~= false then
            powerFixedMovement = 1.0
            powerFixedSideMovement = 0.0
        elseif magnitude > threshold then
            powerFixedMovement = forward
            powerFixedSideMovement = side
        else
            powerFixedMovement = 1.0
            powerFixedSideMovement = 0.0
        end
    elseif magnitude <= threshold then
        powerCommitmentKind = 'STANDING'
        powerFixedMovement = 0.0
        powerFixedSideMovement = 0.0
    else
        powerCommitmentKind = 'MOVING'
        powerFixedMovement = forward
        powerFixedSideMovement = side
    end

    if moveCfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:PowerCommitment] CAPTURE | kind=%s charge=%s sprint=%s subtype=%s | movement=%.3f side=%.3f magnitude=%.3f',
            powerCommitmentKind, tostring(charge), tostring(sprinting), tostring(subtype or '-'),
            powerFixedMovement, powerFixedSideMovement, magnitude)) end
    end
end

local function classifyElapsed(elapsed)
    if forcedReleaseModeSerial == attackSerial and forcedReleaseMode ~= nil then
        return forcedReleaseMode
    end
    return elapsed >= thresholdSeconds() and 'POWER' or 'NORMAL'
end

local function movementLockEnabled()
    return moveCfg.enabled ~= false
end

local function isPowerCommitmentActive()
    if not movementLockEnabled() then return false end
    return powerCommitmentKind ~= 'NONE'
        and (powerWindupLocked or powerPostReleaseRemaining > 0.0 or powerFinalStopRemaining > 0.0)
end

local function isPowerMovementLocked()
    if not isPowerCommitmentActive() then return false end
    if powerChargeActive == true then return false end
    -- v0.84l: moving Power keeps its mechanical attack recovery after the
    -- weapon has visually recovered, but locomotion/yaw are no longer locked.
    if powerCommitmentKind == 'MOVING' and powerMovementPhase == 'MOVEMENT_RELEASED' then
        return false
    end
    return true
end

local function movementLockState()
    return {
        serial = attackSerial,
        locked = isPowerMovementLocked(),
        commitmentActive = isPowerCommitmentActive(),
        phase = powerMovementPhase,
        kind = powerCommitmentKind,
        chargeActive = powerChargeActive == true,
        standing = powerCommitmentKind == 'STANDING',
        moving = powerCommitmentKind == 'MOVING' or powerCommitmentKind == 'CHARGE',
        fixedMovement = powerFixedMovement,
        fixedSideMovement = powerFixedSideMovement,
        heldSeconds = attackElapsed,
        postReleaseRemainingSeconds = math.max(0.0, powerPostReleaseRemaining),
        finalStopRemainingSeconds = math.max(0.0, powerFinalStopRemaining),
        movingStepRemainingSeconds = math.max(0.0, powerMovingStepRemaining),
        movementRecoveryRemainingSeconds = math.max(0.0, powerMovementRecoveryRemaining),
        thresholdSeconds = thresholdSeconds(),
    }
end

local function logMovementLockTransition(reason)
    if moveCfg.debugLogging == false then return end
    local locked = isPowerMovementLocked()
    if locked == lastMovementLockState and reason ~= 'POST_RELEASE_REFRESH' then return end
    lastMovementLockState = locked
    if locked then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:PowerAttackMove] LOCK | phase=%s | held=%.3fs | postRelease=%.3fs | threshold=%.3fs | %s',
            tostring(powerMovementPhase), attackElapsed, math.max(0.0, powerPostReleaseRemaining),
            thresholdSeconds(), tostring(reason or '-'))) end
    else
        if requiemDebugEnabled() then print('[Requiem:PowerAttackMove] RELEASE | run/sprint allowed again | ' .. tostring(reason or '-')) end
    end
end

local function speedRating(profileName)
    local profile = getProfileConfig(profileName)
    if not profile then return nil end
    local value = number(profile.speedRating, nil)
    if not value or value <= 0.0 then return nil end
    return value
end

local function phaseTarget(profileName, mode, phase)
    local profile = getProfileConfig(profileName)
    if not profile then return nil end

    local key
    if phase == 'STRIKE' then
        key = mode == 'POWER' and 'powerStrikeSeconds' or 'normalStrikeSeconds'
    elseif phase == 'RECOVERY' then
        key = mode == 'POWER' and 'powerRecoverySeconds' or 'normalRecoverySeconds'
    else
        return nil
    end

    local value = number(profile[key], nil)
    if not value or value <= 0.0 then return nil end
    return value
end

local function animationKeyTime(groupName, key)
    if not groupName or not key or key == '' then return nil end
    local fullKey = tostring(groupName) .. ': ' .. tostring(key)
    local ok, value = pcall(animation.getTextKeyTime, self, fullKey)
    value = ok and tonumber(value) or nil
    if not value or value < 0.0 then return nil end
    return value
end

local function nativeSegmentDuration(groupName, startKey, stopKey, startPoint)
    local startTime = animationKeyTime(groupName, startKey)
    local stopTime = animationKeyTime(groupName, stopKey)
    if not startTime or not stopTime or stopTime <= startTime then
        return nil, startTime, stopTime
    end

    local duration = stopTime - startTime
    if startPoint ~= nil then
        duration = duration * (1.0 - clamp01(startPoint))
    end
    return duration, startTime, stopTime
end

local function phaseSpeedForTarget(groupName, startKey, stopKey, startPoint, targetSeconds)
    if not targetSeconds or targetSeconds <= 0.0 then return nil, nil end
    local nativeDuration = nativeSegmentDuration(groupName, startKey, stopKey, startPoint)
    if not nativeDuration or nativeDuration <= 0.0 then return nil, nativeDuration end
    return nativeDuration / targetSeconds, nativeDuration
end

local function currentReleaseContext()
    if releaseContext and releaseContext.serial == attackSerial then
        return releaseContext
    end

    -- The engine may request the release section before the PLAYER onUpdate that
    -- observes the button-up edge. In that narrow ordering window, classify from
    -- the hold time accumulated so far. Recovery occurs later and will normally
    -- use the finalized releaseContext.
    local profileName, record = getProfile()
    if not profileName then return nil end
    return {
        serial = attackSerial,
        profile = profileName,
        recordSpeed = record and number(record.speed, 0.0) or nil,
        subtype = record and ((weaponSpecializations.forWeaponType(record.type) or {}).id) or nil,
        mode = classifyElapsed(attackElapsed),
        held = attackElapsed,
        provisional = true,
    }
end

local function debugPhase(phase, groupName, startKey, stopKey, target, nativeDuration, speed, context, startPoint)
    if cfg.debugLogging == false then return end

    local profileName = context and context.profile or select(1, getProfile())
    local mode = context and context.mode or '-'
    local held = context and context.held or nil
    local rating = profileName and speedRating(profileName) or nil

    if requiemDebugEnabled() then print(string.format(
        '[Requiem:AttackTempo:PHASE] %s | mode=%s profile=%s speedRating=%s held=%s | group=%s | %s -> %s | native=%s target=%s playback=%s startPoint=%s%s',
        tostring(phase),
        tostring(mode),
        tostring(profileName or '?'),
        rating and string.format('%.2f', rating) or '?',
        held and string.format('%.3fs', held) or '-',
        tostring(groupName),
        tostring(startKey),
        tostring(stopKey),
        nativeDuration and string.format('%.3fs', nativeDuration) or '?',
        target and string.format('%.3fs', target) or '?',
        speed and string.format('%.3f', speed) or '?',
        startPoint ~= nil and string.format('%.3f', clamp01(startPoint)) or '-',
        context and context.provisional and ' | provisional' or ''
    )) end
end

local function modifyAttackAnimation(groupName, options)
    if cfg.enabled == false or type(options) ~= 'table' then return end

    -- v0.96z29: ranged SHOOT timing belongs exclusively to ranged_handling.lua.
    -- Do not let a stale melee releaseContext rewrite bow/crossbow follow/reload
    -- sections after the player swaps weapons.
    local currentRecord = select(1, getWeaponRecord())
    if currentRecord
        and (currentRecord.type == Weapon.TYPE.MarksmanBow
            or currentRecord.type == Weapon.TYPE.MarksmanCrossbow)
    then
        return
    end

    local startKey = optionValue(options, 'startKey', 'startkey', 'start')
    local stopKey = optionValue(options, 'stopKey', 'stopkey', 'stop')
    local startPoint = optionValue(options, 'startPoint', 'startpoint', 0.0)

    -- VISUAL WIND-UP: the full "max attack" pose still lands exactly on the
    -- Power threshold. v0.83 additionally prevents an early button release from
    -- leaving this same animation before the profile's minimum Normal wind-up.
    -- Attack Speed scales both Normal/Power timing and the later phases.
    if endsWith(stopKey, ' max attack') then
        local profileName = select(1, getProfile())
        if not profileName or not getProfileConfig(profileName) then return end

        local target = thresholdSeconds()
        local speed, nativeDuration = phaseSpeedForTarget(
            groupName, startKey, stopKey, 0.0, target)
        if speed and speed > 0.0 then
            options.speed = speed
            -- Normally one wind-up section is started per attack. Avoid duplicate
            -- log spam if another animation handler causes an immediate replay.
            if lastWindupLogSerial ~= attackSerial then
                lastWindupLogSerial = attackSerial
                debugPhase('WINDUP', groupName, startKey, stopKey, target,
                    nativeDuration, speed, { profile = profileName }, 0.0)
            end
        elseif cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:AttackTempo:WARN] WINDUP text keys unavailable | profile=%s group=%s | %s -> %s',
                tostring(profileName), tostring(groupName), tostring(startKey), tostring(stopKey))) end
        end
        return
    end

    local context = currentReleaseContext()
    if not context or not context.profile or not getProfileConfig(context.profile) then return end

    -- STRIKE: OpenMW's melee release section is max attack -> hit. startPoint
    -- can skip part of that section for weaker/native short holds, so calculate
    -- the *remaining* native duration before converting it to our target time.
    if endsWith(startKey, ' max attack') and endsWith(stopKey, ' hit') then
        if context.mode == 'POWER' and powerChargeActive == true then
            local lower = tostring(startKey or ''):lower()
            if lower:find('thrust', 1, true) then
                powerChargeStrikeAttackType = 'Thrust'
            elseif lower:find('slash', 1, true) then
                powerChargeStrikeAttackType = 'Slash'
            elseif lower:find('chop', 1, true) then
                powerChargeStrikeAttackType = 'Chop'
            end
        end
        local target = phaseTarget(context.profile, context.mode, 'STRIKE')
        local attackSpeed = weaponPerkSpeedMultiplier(context.subtype)
        if target then target = target / attackSpeed end
        local speed, nativeDuration = phaseSpeedForTarget(
            groupName, startKey, stopKey, startPoint, target)
        if speed and speed > 0.0 then
            options.speed = speed
            debugPhase('STRIKE', groupName, startKey, stopKey, target,
                nativeDuration, speed, context, startPoint)
        elseif cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:AttackTempo:WARN] STRIKE text keys unavailable | %s profile=%s group=%s | %s -> %s',
                tostring(context.mode), tostring(context.profile), tostring(groupName),
                tostring(startKey), tostring(stopKey))) end
        end
        return
    end

    -- RECOVERY: OpenMW selects small/medium/large follow animations based on
    -- native attack strength. We keep that visual choice, but normalize the
    -- section's real duration separately from the strike.
    if contains(startKey, 'follow start') and contains(stopKey, 'follow stop') then
        -- v0.84l keeps the clean v0.84j STRIKE -> RECOVERY boundary stop.
        -- Unlike v0.84k, that stop is no longer tied to the full mechanical
        -- recovery; it lasts only through the native visual follow animation.
        -- Charge deliberately keeps sprint.
        if context.mode == 'POWER'
            and powerCommitmentKind == 'MOVING'
            and not powerChargeActive
            and movementLockEnabled()
            and moveCfg.stopMovingPowerAtRecoveryStart ~= false
            and powerMovementPhase ~= 'RECOVERY_STAND' then
            powerMovementPhase = 'RECOVERY_STAND'
            if moveCfg.debugLogging ~= false then
                if requiemDebugEnabled() then print('[Requiem:PowerCommitment] RECOVERY BOUNDARY STOP | movement -> 0 at Recovery start') end
            end
        end

        local target = phaseTarget(context.profile, context.mode, 'RECOVERY')
        local attackSpeed = weaponPerkSpeedMultiplier(context.subtype)
        if target then target = target / attackSpeed end

        -- v0.84k diagnostic architecture: the long Requiem POWER recovery is a
        -- gameplay lock, not a stretched weapon follow animation. The native
        -- follow section plays at normal speed so the weapon motion can finish as
        -- one continuous strike. Requiem keeps attack input locked for the full
        -- profile recovery, while v0.84l can release locomotion earlier.
        if context.mode == 'POWER' and cfg.powerRecoveryUsesNativeVisualPlayback == true then
            local nativeDuration = nativeSegmentDuration(groupName, startKey, stopKey, 0.0)
            local speed = math.max(0.05, number(cfg.powerRecoveryNativeVisualPlaybackSpeed, 1.0))
            options.speed = speed
            local visualDuration = nativeDuration and (nativeDuration / speed) or nil
            if powerCommitmentKind == 'MOVING'
                and not powerChargeActive
                and moveCfg.releaseMovingPowerAfterVisualRecovery ~= false then
                local fallback = math.max(0.05, number(moveCfg.movingPowerFallbackVisualRecoverySeconds, 0.40))
                powerMovementRecoveryRemaining = math.max(0.0, number(visualDuration, fallback))
                if moveCfg.debugLogging ~= false then
                    if requiemDebugEnabled() then print(string.format(
                        '[Requiem:PowerCommitment] MOVEMENT STOP WINDOW | visualRecovery=%.3fs movementLock=%.3fs mechanicalAttackLock=%s',
                        number(visualDuration, fallback), powerMovementRecoveryRemaining,
                        target and string.format('%.3fs', target) or '?')) end
                end
            end
            if cfg.debugLogging ~= false then
                if requiemDebugEnabled() then print(string.format(
                    '[Requiem:AttackTempo:PHASE] RECOVERY | mode=POWER profile=%s speedRating=%s held=%s | group=%s | %s -> %s | native=%s mechanicalTarget=%s visualPlayback=%.3f visualDuration=%s | DECOUPLED',
                    tostring(context.profile),
                    speedRating(context.profile) and string.format('%.2f', speedRating(context.profile)) or '?',
                    context.held and string.format('%.3fs', context.held) or '-',
                    tostring(groupName), tostring(startKey), tostring(stopKey),
                    nativeDuration and string.format('%.3fs', nativeDuration) or '?',
                    target and string.format('%.3fs', target) or '?',
                    speed,
                    visualDuration and string.format('%.3fs', visualDuration) or '?'
                )) end
            end
            return
        end

        local speed, nativeDuration = phaseSpeedForTarget(
            groupName, startKey, stopKey, 0.0, target)
        if speed and speed > 0.0 then
            options.speed = speed
            debugPhase('RECOVERY', groupName, startKey, stopKey, target,
                nativeDuration, speed, context, 0.0)
        elseif cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:AttackTempo:WARN] RECOVERY text keys unavailable | %s profile=%s group=%s | %s -> %s',
                tostring(context.mode), tostring(context.profile), tostring(groupName),
                tostring(startKey), tostring(stopKey))) end
        end
    end
end

local function isMeleeAttackActive()
    if core.isWorldPaused() then return false end
    if self.controls.use == self.ATTACK_TYPE.NoAttack then return false end
    local profileName = getProfile()
    return profileName ~= nil and getProfileConfig(profileName) ~= nil
end

local function onUpdate(dt)
    if cfg.enabled == false then return end

    local delta = math.max(0.0, number(dt, 0.0))

    if powerChargeStrikeRemaining > 0.0 then
        powerChargeStrikeRemaining = math.max(0.0, powerChargeStrikeRemaining - delta)
    end

    -- v0.84l: locomotion recovery is independent from the longer attack-input
    -- recovery. For an ordinary moving Power attack, release movement as soon
    -- as the native visual follow has completed.
    if powerMovementRecoveryRemaining > 0.0 then
        powerMovementRecoveryRemaining = math.max(0.0, powerMovementRecoveryRemaining - delta)
        if powerMovementRecoveryRemaining <= 0.0
            and powerCommitmentKind == 'MOVING'
            and not powerChargeActive
            and powerMovementPhase == 'RECOVERY_STAND' then
            powerMovementPhase = 'MOVEMENT_RELEASED'
            if moveCfg.debugLogging ~= false then
                if requiemDebugEnabled() then print(string.format(
                    '[Requiem:PowerCommitment] MOVEMENT RELEASE | visual Recovery complete | mechanicalAttackLockRemaining=%.3fs',
                    math.max(0.0, powerPostReleaseRemaining))) end
            end
            logMovementLockTransition('VISUAL_RECOVERY_COMPLETE')
        end
    end

    if powerFinalStopRemaining > 0.0 then
        powerFinalStopRemaining = math.max(0.0, powerFinalStopRemaining - delta)
        if powerFinalStopRemaining <= 0.0 then
            powerMovementPhase = 'NONE'
            logMovementLockTransition('FINAL_STOP_COMPLETE')
            resetPowerCommitment()
        end
    end

    if powerPostReleaseRemaining > 0.0 then
        powerPostReleaseRemaining = math.max(0.0, powerPostReleaseRemaining - delta)
        if powerPostReleaseRemaining <= 0.0 and not powerWindupLocked then
            if powerChargeActive then
                powerMovementPhase = 'NONE'
                if moveCfg.debugLogging ~= false then
                    if requiemDebugEnabled() then print('[Requiem:PowerCommitment] CHARGE COMPLETE | sprint control returned with no forced stop') end
                end
                resetPowerCommitment()
            elseif powerCommitmentKind == 'MOVING' then
                if powerMovementPhase == 'MOVEMENT_RELEASED' then
                    -- Movement was already restored at visual Recovery completion.
                    -- Mechanical Recovery now only ends the attack-input lock.
                    powerMovementPhase = 'NONE'
                    if moveCfg.debugLogging ~= false then
                        if requiemDebugEnabled() then print('[Requiem:PowerRecoveryLock] COMPLETE | attack input restored; movement was already free') end
                    end
                    resetPowerCommitment()
                else
                    -- Fallback only: if visual duration could not be resolved,
                    -- preserve the legacy end-of-recovery final stop behavior.
                    powerFinalStopRemaining = math.max(0.0, number(moveCfg.finalStopSeconds, 0.08))
                    if powerFinalStopRemaining > 0.0 then
                        powerMovementPhase = 'FINAL_STOP'
                        logMovementLockTransition('RECOVERY_COMPLETE_FINAL_STOP')
                    else
                        powerMovementPhase = 'NONE'
                        logMovementLockTransition('RECOVERY_COMPLETE')
                        resetPowerCommitment()
                    end
                end
            else
                powerMovementPhase = 'NONE'
                logMovementLockTransition('RECOVERY_COMPLETE')
                resetPowerCommitment()
            end
        end
    end

    local attacking = isMeleeAttackActive()

    if attacking then
        if not activeAttack then
            activeAttack = true
            attackElapsed = 0.0
            attackSerial = attackSerial + 1
            releaseContext = nil
            lastWindupLogSerial = -1
            powerRecoveryInputLockLoggedSerial = -1
            normalReleaseDelayed = false
            normalReleaseDelaySerial = -1
            forcedReleaseMode = nil
            forcedReleaseModeSerial = -1
            if self.controls.use ~= self.ATTACK_TYPE.NoAttack then
                heldAttackType = self.controls.use
            end
        elseif self.controls.use ~= self.ATTACK_TYPE.NoAttack then
            heldAttackType = self.controls.use
        end
        attackElapsed = attackElapsed + delta

        -- v0.84 Sprint gate. Without the matching Charge perk an attack held
        -- during Sprint is resolved as NORMAL at the minimum Normal wind-up; it
        -- never reaches the Power threshold. With Charge, it remains eligible
        -- for the Power auto-release below.
        if moveCfg.sprintPowerRequiresCharge ~= false
            and sprintRequested()
            and not chargeUnlocked(currentWeaponSubtype())
            and attackElapsed >= normalWindupSeconds()
            and sprintPowerGateSerial ~= attackSerial then
            sprintPowerGateSerial = attackSerial
            forcedReleaseMode = 'NORMAL'
            forcedReleaseModeSerial = attackSerial
            powerAutoReleaseSerial = attackSerial
            powerAutoReleaseLatched = true
            self.controls.use = self.ATTACK_TYPE.NoAttack
            if cfg.debugLogging ~= false then
                if requiemDebugEnabled() then print(string.format(
                    '[Requiem:SprintPowerGate] DENY | serial=%d subtype=%s | sprint=true charge=false | elapsed=%.3fs normalMin=%.3fs -> NORMAL release',
                    attackSerial, tostring(currentWeaponSubtype() or '-'), attackElapsed, normalWindupSeconds())) end
            end
            return
        end

        if movementLockEnabled()
            and attackElapsed >= thresholdSeconds()
            and powerCommitmentKind == 'NONE' then
            capturePowerCommitment()
            powerWindupLocked = true
            powerMovementPhase = powerChargeActive and 'CHARGE_RELEASE' or 'CHARGED_HOLD'
            logMovementLockTransition('POWER_THRESHOLD_REACHED')
        end

        -- v0.81 Skyrim-like Power Attack trigger: reaching the full visual
        -- wind-up is both the Power threshold and the maximum hold time. The
        -- engine starts the strike when controls.use becomes NoAttack. Latch
        -- the input until the physical Use action is released so a held mouse
        -- button cannot begin another attack on the next frame.
        if autoReleaseEnabled()
            and attackElapsed >= thresholdSeconds()
            and powerAutoReleaseSerial ~= attackSerial then
            powerAutoReleaseSerial = attackSerial
            powerAutoReleaseLatched = true
            self.controls.use = self.ATTACK_TYPE.NoAttack
            if cfg.debugLogging ~= false then
                if requiemDebugEnabled() then print(string.format(
                    '[Requiem:PowerAttackAuto] FIRE | serial=%d | held=%.3fs threshold=%.3fs | physicalUse=%s | controls.use -> NoAttack',
                    attackSerial, attackElapsed, thresholdSeconds(), tostring(physicalUseHeld()))) end
            end
        end
        return
    end

    if activeAttack then
        local held = attackElapsed
        local mode = classifyElapsed(held)
        local profileName, record = getProfile()
        activeAttack = false
        powerWindupLocked = false

        if profileName then
            releaseContext = {
                serial = attackSerial,
                profile = profileName,
                recordSpeed = record and number(record.speed, 0.0) or nil,
                subtype = record and ((weaponSpecializations.forWeaponType(record.type) or {}).id) or nil,
                mode = mode,
                held = held,
                provisional = false,
            }

            local profile = getProfileConfig(profileName) or {}
            local attackSpeed = weaponPerkSpeedMultiplier(releaseContext.subtype)
            local strike = phaseTarget(profileName, mode, 'STRIKE')
            local recovery = phaseTarget(profileName, mode, 'RECOVERY')
            if strike then strike = strike / attackSpeed end
            if recovery then recovery = recovery / attackSpeed end
            local postRelease = strike and recovery and (strike + recovery) or nil

            if mode == 'POWER'
                and movementLockEnabled()
                and moveCfg.forceWalkThroughRecovery ~= false then
                powerPostReleaseRemaining = math.max(0.0, number(postRelease, 0.0))
                if powerPostReleaseRemaining > 0.0 then
                    if powerChargeActive then
                        powerMovementPhase = 'CHARGE_STRIKE_RECOVERY'
                        powerMovingStepRemaining = 0.0
                        powerChargeStrikeDuration = math.max(0.0, number(strike, 0.0))
                        powerChargeStrikeRemaining = powerChargeStrikeDuration
                        powerChargeStrikeSerial = attackSerial
                    elseif powerCommitmentKind == 'MOVING' then
                        -- v0.84l: keep WALK through Strike. The Recovery handler
                        -- switches to RECOVERY_STAND at the exact animation boundary,
                        -- then releases movement when native visual Recovery completes.
                        powerMovementPhase = 'MOVING_STRIKE_TO_RECOVERY' 
                        powerMovingStepRemaining = 0.0
                        if moveCfg.debugLogging ~= false then
                            if requiemDebugEnabled() then print(string.format(
                                '[Requiem:PowerCommitment] BOUNDARY WINDOW | profile=%s | strike=%.3fs recovery=%.3fs total=%.3fs | locomotion=WALK until Recovery starts',
                                tostring(profileName), number(strike, 0.0),
                                number(recovery, 0.0), powerPostReleaseRemaining
                            )) end
                        end
                    else
                        powerMovementPhase = 'STRIKE_RECOVERY'
                        powerMovingStepRemaining = 0.0
                    end
                    logMovementLockTransition('POST_RELEASE_REFRESH')
                else
                    powerMovementPhase = 'NONE'
                    logMovementLockTransition('NO_POST_RELEASE_DURATION')
                    resetPowerCommitment()
                end
            elseif powerPostReleaseRemaining <= 0.0 then
                powerMovementPhase = 'NONE'
                logMovementLockTransition('NORMAL_RELEASE')
                if mode ~= 'POWER' then resetPowerCommitment() end
            end

            if cfg.debugLogging ~= false then
                if requiemDebugEnabled() then print(string.format(
                    '[Requiem:AttackTempo:RELEASE] %s | profile=%s subtype=%s attackSpeed=x%.3f | held=%.3fs normalMin=%.3fs threshold=%.3fs | strike=%s recovery=%s postRelease=%s | fullWindupAt=%.3fs | walkLock=%s',
                    mode,
                    tostring(profileName), tostring(releaseContext.subtype or '-'), attackSpeed,
                    held,
                    normalWindupSeconds(),
                    thresholdSeconds(),
                    strike and string.format('%.3fs', strike) or '?',
                    recovery and string.format('%.3fs', recovery) or '?',
                    postRelease and string.format('%.3fs', postRelease) or '?',
                    thresholdSeconds(),
                    tostring(isPowerMovementLocked())
                )) end
            end
        else
            powerWindupLocked = false
            powerPostReleaseRemaining = 0.0
            powerFinalStopRemaining = 0.0
            powerMovingStepRemaining = 0.0
            powerMovementRecoveryRemaining = 0.0
            powerMovementPhase = 'NONE'
            resetPowerCommitment()
            logMovementLockTransition('NO_PROFILE')
        end
    end
end

local function onFrame(_dt)
    if cfg.enabled == false then return end

    local held = physicalUseHeld()
    lastPhysicalUseHeld = held

    if autoReleaseEnabled() and powerAutoReleaseLatched then
        if held then
            self.controls.use = self.ATTACK_TYPE.NoAttack
        else
            powerAutoReleaseLatched = false
            if cfg.debugLogging ~= false then
                if requiemDebugEnabled() then print('[Requiem:PowerAttackAuto] LATCH RELEASE | physical Use released | auto-release latch cleared') end
            end
        end
        return
    end

    -- v0.84k: visual POWER recovery may finish before the Requiem gameplay
    -- recovery window. Keep new melee input suppressed for the original
    -- profile-specific mechanical recovery duration so this visual experiment
    -- does not buff attack rate.
    if moveCfg.lockPowerInputThroughMechanicalRecovery ~= false
        and powerPostReleaseRemaining > 0.0
        and releaseContext
        and releaseContext.serial == attackSerial
        and releaseContext.mode == 'POWER' then
        self.controls.use = self.ATTACK_TYPE.NoAttack
        if powerRecoveryInputLockLoggedSerial ~= attackSerial and cfg.debugLogging ~= false then
            powerRecoveryInputLockLoggedSerial = attackSerial
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:PowerRecoveryLock] INPUT LOCK | serial=%d | remaining=%.3fs | visual recovery decoupled',
                attackSerial, powerPostReleaseRemaining)) end
        end
        return
    end

    -- v0.83 minimum Normal wind-up.
    if activeAttack then
        if self.controls.use ~= self.ATTACK_TYPE.NoAttack then
            heldAttackType = self.controls.use
        end

        local minimum = normalWindupSeconds()
        if not held and attackElapsed < minimum then
            local attackType = heldAttackType
            if attackType == nil or attackType == self.ATTACK_TYPE.NoAttack then
                attackType = self.ATTACK_TYPE.Any
            end
            self.controls.use = attackType
            normalReleaseDelayed = true

            if normalReleaseDelaySerial ~= attackSerial and cfg.debugLogging ~= false then
                normalReleaseDelaySerial = attackSerial
                if requiemDebugEnabled() then print(string.format(
                    '[Requiem:NormalWindup] HOLD RELEASE | serial=%d | elapsed=%.3fs minimum=%.3fs | controls.use kept active',
                    attackSerial, attackElapsed, minimum)) end
            end
        elseif normalReleaseDelayed then
            if not held then
                self.controls.use = self.ATTACK_TYPE.NoAttack
                if cfg.debugLogging ~= false then
                    if requiemDebugEnabled() then print(string.format(
                        '[Requiem:NormalWindup] RELEASE | serial=%d | elapsed=%.3fs minimum=%.3fs | NORMAL strike enabled',
                        attackSerial, attackElapsed, minimum)) end
                end
            end
            normalReleaseDelayed = false
        end
    end
end

local function currentMeleeMode()
    -- Authoritative same-frame mode for downstream player-local systems such
    -- as combat_stamina. In v0.81 auto-release can set controls.use=NoAttack
    -- before those systems finish their own timers, so they must not reclassify
    -- the attack from a slightly lagging local elapsed value.
    if activeAttack then
        return classifyElapsed(attackElapsed)
    end
    if releaseContext and releaseContext.serial == attackSerial then
        return releaseContext.mode
    end
    if powerAutoReleaseLatched and powerAutoReleaseSerial == attackSerial then
        return 'POWER'
    end
    return nil
end

local function currentPowerThresholdSeconds()
    return thresholdSeconds()
end

local function currentNormalWindupSeconds()
    return normalWindupSeconds()
end

local function getChargeStrikeState()
    return {
        active = powerChargeActive == true
            and powerChargeStrikeSerial == attackSerial
            and powerChargeStrikeRemaining > 0.0,
        serial = attackSerial,
        strikeSerial = powerChargeStrikeSerial,
        remainingSeconds = math.max(0.0, powerChargeStrikeRemaining),
        durationSeconds = math.max(0.0, powerChargeStrikeDuration),
        commitmentActive = isPowerCommitmentActive(),
        chargeActive = powerChargeActive == true,
        phase = powerMovementPhase,
        subtype = releaseContext and releaseContext.serial == attackSerial and releaseContext.subtype or currentWeaponSubtype(),
        attackType = powerChargeStrikeAttackType,
    }
end

local function onLoad()
    activeAttack = false
    attackElapsed = 0.0
    attackSerial = 0
    releaseContext = nil
    lastWindupLogSerial = -1
    powerRecoveryInputLockLoggedSerial = -1
    powerWindupLocked = false
    powerPostReleaseRemaining = 0.0
    powerMovementPhase = 'NONE'
    lastMovementLockState = false
    powerAutoReleaseLatched = false
    powerAutoReleaseSerial = -1
    lastPhysicalUseHeld = false
    heldAttackType = self.ATTACK_TYPE.NoAttack
    normalReleaseDelayed = false
    normalReleaseDelaySerial = -1
    forcedReleaseMode = nil
    forcedReleaseModeSerial = -1
    sprintPowerGateSerial = -1
    powerFinalStopRemaining = 0.0
    powerMovingStepRemaining = 0.0
    powerMovementRecoveryRemaining = 0.0
    resetPowerCommitment()
end

if I.AnimationController and I.AnimationController.addPlayBlendedAnimationHandler then
    I.AnimationController.addPlayBlendedAnimationHandler(modifyAttackAnimation)
end

if requiemDebugEnabled() then print('[Requiem:AttackTempo] v0.87b armed | CHARGE SWEPT-CONTACT STATE + v0.84m SPRINT-ELIGIBILITY GATE | Charge exposes exact Strike window + attack direction for non-blocking contact fallback; zero-Fatigue moving Power stays WALK/non-Charge; v0.84l visual Recovery movement release retained | v0.83 attack timings retained') end

return {
    interfaceName = 'RequiemAttackTempo',
    interface = {
        version = 10,
        isPowerMovementLocked = isPowerMovementLocked,
        getPowerMovementLockState = movementLockState,
        isPowerCommitmentActive = isPowerCommitmentActive,
        isChargePowerAttackActive = function() return isPowerCommitmentActive() and powerChargeActive == true end,
        getCurrentMeleeMode = currentMeleeMode,
        getCurrentPowerThresholdSeconds = currentPowerThresholdSeconds,
        getCurrentNormalWindupSeconds = currentNormalWindupSeconds,
        getChargeStrikeState = getChargeStrikeState,
    },
    engineHandlers = {
        onFrame = onFrame,
        onUpdate = onUpdate,
        onLoad = onLoad,
    },
}
