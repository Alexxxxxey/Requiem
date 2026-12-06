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
local meleeHandling = require('scripts.Requiem.melee_handling_rules')
local weaponSpecializations = require('scripts.Requiem.weapon_specializations')
local cfg = (balance.combat or {}).attackTempo or {}
local modeCfg = (balance.combat or {}).attackModes or {}
local moveCfg = (balance.combat or {}).powerAttackMovement or {}
local movementCfg = balance.movement or {}

local Actor = types.Actor
local Weapon = types.Weapon
local swimMelee = require('scripts.Requiem.swim_melee').new()
local physicalAttack = require('scripts.Requiem.physical_attack_gate')
local animationKeyTime, clearAnimationKeys = require('scripts.Requiem.attack_animation_keys')(
    animation, require('openmw.camera'), types.NPC, self)
local groundChop, resetGroundChopOnLoad
local function groundChopOwner()
    if not groundChop then groundChop=require('scripts.Requiem.ground_chop_animation').new(input.getRangeActionValue, animationKeyTime) end
    if resetGroundChopOnLoad then
        groundChop.reset()
        resetGroundChopOnLoad=false
    end
    return groundChop
end
local physicalGroup, deniedGroup, blockedUseLatch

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
local swimmingWindup = false
local powerStaminaAdmitted = nil
local powerCommitmentKind = 'NONE'
local powerFixedMovement = 0.0
local powerFixedSideMovement = 0.0
local powerChargeActive = false
local powerFinalStopRemaining = 0.0
local powerMovingStepRemaining = 0.0
local attackStartedRunning = false
local powerMovementRecoveryRemaining = 0.0
local powerRecoveryInputLockLoggedSerial = -1
local powerChargeStrikeRemaining = 0.0
local powerChargeStrikeDuration = 0.0
local powerChargeStrikeSerial = -1
local powerChargeStrikeAttackType = nil
local meleeStrike = nil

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

-- Managed construction subtypes refine the existing family cadence. Keep
-- their keys separate from legacy families so an unmanaged external weapon
-- can never inherit a managed rating merely because the family name matches.
local handlingProfiles = {}
local HANDLING_PREFIX = 'handling:'
local function handlingProfileConfig(id)
    if not id then return nil end
    if handlingProfiles[id] then return handlingProfiles[id] end
    local profile = meleeHandling.tempoProfile(id)
    if not profile then return nil end
    handlingProfiles[id] = profile
    return profile
end

local function getProfile()
    local record, item = getWeaponRecord()
    if not record then
        return 'handToHand', nil
    end
    local stats = equipmentStats.getWeaponStats(item or record)
    if stats and handlingProfileConfig(stats.handlingProfile) then
        return HANDLING_PREFIX .. stats.handlingProfile, record
    end
    local explicitProfile = stats and stats.speedProfile or nil
    return explicitProfile or PROFILE_BY_TYPE[record.type], record
end

local function getProfileConfig(profileName)
    if type(profileName) == 'string' and profileName:sub(1, #HANDLING_PREFIX) == HANDLING_PREFIX then
        return handlingProfileConfig(profileName:sub(#HANDLING_PREFIX + 1))
    end
    local profiles = cfg.profiles or {}
    local profile = profiles[profileName]
    if type(profile) ~= 'table' then return nil end
    return profile
end

local function weaponPerkSpeedMultiplier(subtype, armed)
    local perkMultiplier = 1.0
    local perks = I.RequiemPerks
    if perks and type(perks.weaponAttackSpeedMultiplier) == 'function' then
        local ok, value = pcall(perks.weaponAttackSpeedMultiplier, subtype)
        if ok then perkMultiplier = math.max(0.05, number(value, 1.0)) end
    end

    -- Racial/general Attack Speed is weapon-only. Hand-to-Hand keeps its own
    -- cadence, while every equipped melee weapon receives the same multiplier.
    if armed == nil then armed = getWeaponRecord() ~= nil end
    local bonuses = pure.get(self, 'attackSpeedPercent', 'attackSlowMultiplier') or {}
    local racialMultiplier = 1.0
    if armed then
        local weaponSpeedPercent = math.max(0.0, number(bonuses.attackSpeedPercent, 0.0))
        -- The subtype is captured for released Strike/Recovery phases; a
        -- weapon swap must not reclassify that already-started attack.
        if subtype == 'shortblade_1h' then
            weaponSpeedPercent = weaponSpeedPercent
                + math.max(0.0, number(pure.effectMagnitude(self, 'shortBladeAttackSpeed'), 0.0))
        end
        racialMultiplier = math.max(0.05,
            1.0 + weaponSpeedPercent / 100.0)
    end
    return math.max(0.05, perkMultiplier * racialMultiplier * (bonuses.attackSlowMultiplier or 1))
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
local function windupTimes(profileName, record)
    local subtype = record and ((weaponSpecializations.forWeaponType(record.type) or {}).id) or nil
    local speed = weaponPerkSpeedMultiplier(subtype, record ~= nil)
    local power = baseThresholdSeconds(profileName) / speed
    local normal = math.min(baseNormalWindupSeconds(profileName) / speed, math.max(0.01, power - 0.01))
    return power, normal, subtype
end

local function thresholdSeconds()
    local power = windupTimes(getProfile())
    return power
end

local function normalWindupSeconds()
    local _, normal = windupTimes(getProfile())
    return normal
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
    if sprintInput and self.controls and self.controls.run and
        require('scripts.Requiem.movement_ramp').allowsForwardSprint(
            self.controls, movementCfg.movementInputThreshold, input.getRangeActionValue) then
        if type(sprintInput.isCustomPressed) == 'function' then
            local ok, value = pcall(sprintInput.isCustomPressed)
            if ok and value == true then return true end
        end
        if type(sprintInput.isRunPressed) == 'function' then
            local ok, value = pcall(sprintInput.isRunPressed)
            if ok and value == true then return true end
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

local function capturePowerCommitment(subtype)
    local controls = self.controls
    if not controls then return end
    local threshold = number(moveCfg.movementInputThreshold, 0.05)
    local forward = number(controls.movement, 0.0)
    local side = number(controls.sideMovement, 0.0)
    local standingStep = groundChop and groundChop.isSteppingFromRest()
    if standingStep then forward,side=0,0 end
    local magnitude = math.sqrt(forward * forward + side * side)
    local sprinting = not standingStep and sprintRequested()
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

local function classifyElapsed(elapsed, powerThreshold)
    if forcedReleaseModeSerial == attackSerial and forcedReleaseMode ~= nil then
        return forcedReleaseMode
    end
    if elapsed < (powerThreshold or thresholdSeconds()) or Actor.isSwimming(self) then return 'NORMAL' end
    if powerStaminaAdmitted == nil then
        local stamina = I.RequiemAttackStamina
        powerStaminaAdmitted = stamina and stamina.canAffordPowerAttack
            and stamina.canAffordPowerAttack() == true or false
    end
    return powerStaminaAdmitted and 'POWER' or 'NORMAL'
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

local function movementLockState(controlsOnly)
    -- Movement polls in both update loops. Only the full public report needs
    -- the current weapon timing and an unlocked-state breakdown.
    local locked = isPowerMovementLocked()
    if controlsOnly and not locked then return nil end
    local lungeSpeed
    if locked and powerMovementPhase=='MOVING_STRIKE_TO_RECOVERY' and groundChop then
        lungeSpeed=groundChop.forwardLungeSpeed()
    end
    return {
        serial = attackSerial,
        locked = locked,
        commitmentActive = isPowerCommitmentActive(),
        phase = powerMovementPhase,
        kind = powerCommitmentKind,
        chargeActive = powerChargeActive == true,
        standing = powerCommitmentKind == 'STANDING',
        moving = powerCommitmentKind == 'MOVING' or powerCommitmentKind == 'CHARGE',
        forwardLungeSpeed = lungeSpeed,
        runBurstActive = lungeSpeed == nil and powerCommitmentKind == 'MOVING'
            and powerMovingStepRemaining > 0.0
            and powerMovementPhase == 'MOVING_STRIKE_TO_RECOVERY'
            and Actor.canMove(self) and not Actor.isSwimming(self) and Actor.isOnGround(self),
        fixedMovement = powerFixedMovement,
        fixedSideMovement = powerFixedSideMovement,
        heldSeconds = attackElapsed,
        postReleaseRemainingSeconds = math.max(0.0, powerPostReleaseRemaining),
        finalStopRemainingSeconds = math.max(0.0, powerFinalStopRemaining),
        movingStepRemainingSeconds = math.max(0.0, powerMovingStepRemaining),
        movementRecoveryRemainingSeconds = math.max(0.0, powerMovementRecoveryRemaining),
        thresholdSeconds = not controlsOnly and thresholdSeconds() or nil,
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
    local powerThreshold, _, subtype = windupTimes(profileName, record)
    return {
        serial = attackSerial,
        profile = profileName,
        recordSpeed = record and number(record.speed, 0.0) or nil,
        subtype = subtype,
        mode = classifyElapsed(attackElapsed, powerThreshold),
        held = attackElapsed,
        provisional = true,
    }
end

local function captureMeleeStrike(groupName, startKey, context)
    local direction = tostring(startKey or ''):lower():match('(%a+) max attack$')
    local directions = { chop = 'Chop', slash = 'Slash', thrust = 'Thrust' }
    local attackType = directions[direction]
    local record, weapon = getWeaponRecord()
    if not attackType or not record or not weapon then return end
    -- The engine may request Strike before onUpdate observes button-up. Freeze
    -- the same release context now rather than replacing it on that later tick.
    if not releaseContext or releaseContext.serial ~= attackSerial then
        releaseContext = context
    end
    if meleeStrike and meleeStrike.serial == attackSerial then return end
    local power = context.mode == 'POWER'
    meleeStrike = {
        active = true, serial = attackSerial, weapon = weapon,
        weaponId = tostring(record.id or weapon.recordId or ''),
        attackType = attackType, mode = context.mode,
        rawCharge = clamp01(power and modeCfg.powerSyntheticStrength or modeCfg.normalSyntheticStrength),
        group = tostring(groupName or ''):lower(),
        chargeActive = power and powerChargeActive == true,
    }
end

local function getMeleeStrikeState()
    if not meleeStrike then return nil end
    -- Movement can change immediately before Hit. Recheck at contact as
    -- well as at input and when the native attack animation is requested.
    if meleeStrike.active and physicalAttack.blocked(Actor,self,I.RequiemMovement) then
        meleeStrike.active,meleeStrike.cancelled=false,true
    end
    return {
        active = meleeStrike.active, serial = meleeStrike.serial,
        weapon = meleeStrike.weapon, weaponId = meleeStrike.weaponId,
        attackType = meleeStrike.attackType, mode = meleeStrike.mode,
        rawCharge = meleeStrike.rawCharge, group = meleeStrike.group,
        chargeActive = meleeStrike.chargeActive,
        cancelled = meleeStrike.cancelled == true,
        chargeWindowActive = meleeStrike.active and meleeStrike.chargeActive
            and powerChargeStrikeSerial == meleeStrike.serial and powerChargeStrikeRemaining > 0,
    }
end

local function ownedVisualStrike(context)
    if self.type ~= types.Player or not ((balance.combat or {}).meleeContact or {}).enabled then return nil end
    if not meleeStrike or meleeStrike.cancelled or meleeStrike.serial ~= context.serial then return nil end
    local _, weapon = getWeaponRecord()
    if weapon ~= meleeStrike.weapon then return nil end
    if not require('scripts.Requiem.bow_enchantments').ownsPhysicalContact(weapon) then return nil end
    return meleeStrike
end

local function setAnimationOption(options, key, legacyKey, value)
    options[key] = value
    if options[legacyKey] ~= nil then options[legacyKey] = value end
end

local function releasedStrikeStartPoint(groupName, startKey, stopKey, strike)
    local maximum = animationKeyTime(groupName, startKey)
    local hit = animationKeyTime(groupName, stopKey)
    local minimum = animationKeyTime(groupName, tostring(startKey):gsub(' max attack$', ' min hit'))
    local ratio = 1.0
    if minimum and maximum and hit and maximum <= minimum and minimum < hit then
        ratio = (minimum - maximum) / (hit - maximum)
    end
    -- Native forced misses erase mAttackStrength. Recover the released visual
    -- segment without changing the central target duration or native audio.
    return (1.0 - strike.rawCharge) * ratio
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
    if options.requiemStaffCast == true then
        if meleeStrike then meleeStrike.active = false; meleeStrike.cancelled = true end
        return -- Cosmetic staff cast, not a melee swing.
    end

    -- v0.96z29: ranged SHOOT timing belongs exclusively to ranged_handling.lua.
    -- Do not let a stale melee releaseContext rewrite bow/crossbow follow/reload
    -- sections after the player swaps weapons.
    local currentRecord = select(1, getWeaponRecord())
    if currentRecord
        and (currentRecord.type == Weapon.TYPE.MarksmanBow
            or currentRecord.type == Weapon.TYPE.MarksmanCrossbow)
    then
        if meleeStrike then meleeStrike.active = false; meleeStrike.cancelled = true end
        return
    end

    local startKey = optionValue(options, 'startKey', 'startkey', 'start')
    local stopKey = optionValue(options, 'stopKey', 'stopkey', 'stop')
    local startPoint = optionValue(options, 'startPoint', 'startpoint', 0.0)
    local swimStrike
    local waterAttack = Actor.isSwimming(self) or (swimmingWindup and endsWith(stopKey, ' hit'))
    startKey, stopKey, swimStrike = swimMelee.apply(groupName, options, startKey, stopKey, waterAttack)

    -- VISUAL WIND-UP: the full "max attack" pose still lands exactly on the
    -- Power threshold. v0.83 additionally prevents an early button release from
    -- leaving this same animation before the profile's minimum Normal wind-up.
    -- Attack Speed scales both Normal/Power timing and the later phases.
    if endsWith(stopKey, ' max attack') then
        meleeStrike = nil
        local profileName, record = getProfile()
        if not profileName or not getProfileConfig(profileName) then return end

        local target = windupTimes(profileName, record)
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
        return swimStrike
    end

    local strike = endsWith(startKey, ' max attack') and endsWith(stopKey, ' hit')
    local recovery = contains(startKey, 'follow start') and contains(stopKey, 'follow stop')
    if not strike and not recovery then return end
    local context = currentReleaseContext()
    if not context or not context.profile or not getProfileConfig(context.profile) then return end

    -- STRIKE: OpenMW's melee release section is max attack -> hit. startPoint
    -- can skip part of that section for weaker/native short holds, so calculate
    -- the *remaining* native duration before converting it to our target time.
    if strike then
        if swimStrike then context.mode = 'NORMAL' end
        captureMeleeStrike(groupName, startKey, context)
        local owned = ownedVisualStrike(context)
        if owned then
            startPoint = releasedStrikeStartPoint(groupName, startKey, stopKey, owned)
            setAnimationOption(options, 'startPoint', 'startpoint', startPoint)
        end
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
        return swimStrike, context.mode
    end

    -- RECOVERY: native misses always choose small follow. Owned contacts use
    -- the released Normal/Power visual while keeping the established separate
    -- visual playback and mechanical recovery durations.
    if recovery then
        local owned = ownedVisualStrike(context)
        if owned then
            local follow = owned.mode == 'POWER' and 'large' or 'medium'
            local prefix = owned.attackType:lower() .. ' ' .. follow .. ' follow '
            local first, last = prefix .. 'start', prefix .. 'stop'
            local firstTime, lastTime = animationKeyTime(groupName, first), animationKeyTime(groupName, last)
            if firstTime and lastTime and lastTime > firstTime then
                startKey, stopKey = first, last
                setAnimationOption(options, 'startKey', 'startkey', startKey)
                setAnimationOption(options, 'stopKey', 'stopkey', stopKey)
                setAnimationOption(options, 'startPoint', 'startpoint', 0.0)
            end
        end
        if meleeStrike then meleeStrike.active = false end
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
        return swimStrike
    end
end

local function physicalInputBlocked()
    return Actor.getStance(self)==Actor.STANCE.Weapon and physicalAttack.blocked(Actor,self,I.RequiemMovement)
end

local function suppressPhysicalInput(held)
    if not physicalInputBlocked() then
        if not held or Actor.getStance(self)~=Actor.STANCE.Weapon then blockedUseLatch=false end
        if not blockedUseLatch then return false end
    else
        blockedUseLatch=held
        if physicalGroup then
            deniedGroup=physicalGroup
            if animation.isPlaying(self,physicalGroup) then animation.cancel(self,physicalGroup) end
            physicalGroup=nil
        end
        if groundChop then groundChop.stop() end
        if meleeStrike and meleeStrike.active then meleeStrike.active=false;meleeStrike.cancelled=true end
        if activeAttack then
            activeAttack,normalReleaseDelayed,swimmingWindup,powerWindupLocked=false,false,false,false
            attackElapsed,releaseContext,powerStaminaAdmitted=0,nil,nil
            if powerPostReleaseRemaining<=0 then resetPowerCommitment();powerMovementPhase='NONE' end
        end
    end
    self.controls.use=self.ATTACK_TYPE.NoAttack
    return true
end

local function isChopAwaitingWindup()
    return groundChop ~= nil and groundChop.awaitingWindup()
end

local function activeMeleeProfile()
    if core.isWorldPaused() or self.controls.use == self.ATTACK_TYPE.NoAttack or isChopAwaitingWindup() then return end
    local profileName, record = getProfile()
    if getProfileConfig(profileName) then return profileName, record end
end

local function onUpdate(dt)
    if cfg.enabled == false then return end

    local delta = math.max(0.0, number(dt, 0.0))

    powerMovingStepRemaining = math.max(0.0, powerMovingStepRemaining - delta)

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

    local profileName, record
    if not suppressPhysicalInput(physicalUseHeld()) then profileName, record = activeMeleeProfile() end

    if profileName then
        if not activeAttack then
            attackStartedRunning = self.controls.run == true and not sprintRequested()
                and number(self.controls.movement, 0.0) > number(moveCfg.movementInputThreshold, 0.05)
                and math.abs(number(self.controls.sideMovement, 0.0)) <= number(moveCfg.movementInputThreshold, 0.05)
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
            swimmingWindup = false
            powerStaminaAdmitted = nil
            if self.controls.use ~= self.ATTACK_TYPE.NoAttack then
                heldAttackType = self.controls.use
            end
        elseif self.controls.use ~= self.ATTACK_TYPE.NoAttack then
            heldAttackType = self.controls.use
        end
        attackElapsed = attackElapsed + delta

        -- A swing that entered water during preparation stays Normal through
        -- release, including a shoreline crossing before the minimum wind-up.
        swimmingWindup = swimmingWindup or Actor.isSwimming(self) and Actor.getStance(self) == Actor.STANCE.Weapon
        if swimmingWindup then
            forcedReleaseMode, forcedReleaseModeSerial = 'NORMAL', attackSerial
        end
        local powerThreshold, normalMinimum, subtype = windupTimes(profileName, record)
        if (swimmingWindup or moveCfg.sprintPowerRequiresCharge ~= false
            and sprintRequested() and not chargeUnlocked(subtype))
            and attackElapsed >= normalMinimum
            and powerAutoReleaseSerial ~= attackSerial then
            forcedReleaseMode = 'NORMAL'
            forcedReleaseModeSerial = attackSerial
            powerAutoReleaseSerial = attackSerial
            powerAutoReleaseLatched = true
            self.controls.use = self.ATTACK_TYPE.NoAttack
            if cfg.debugLogging ~= false then
                if requiemDebugEnabled() then print(string.format(
                    '[Requiem:NormalRelease] serial=%d reason=%s | elapsed=%.3fs normalMin=%.3fs',
                    attackSerial, swimmingWindup and 'swim' or 'sprint', attackElapsed, normalMinimum)) end
            end
            return
        end

        -- Resolve stamina admission before commitment/auto-release/payment.
        local admittedMode = classifyElapsed(attackElapsed, powerThreshold)
        if movementLockEnabled()
            and admittedMode == 'POWER'
            and attackElapsed >= powerThreshold
            and powerCommitmentKind == 'NONE' then
            capturePowerCommitment(subtype)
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
            and attackElapsed >= powerThreshold
            and powerAutoReleaseSerial ~= attackSerial then
            powerAutoReleaseSerial = attackSerial
            powerAutoReleaseLatched = true
            self.controls.use = self.ATTACK_TYPE.NoAttack
            if cfg.debugLogging ~= false then
                if requiemDebugEnabled() then print(string.format(
                    '[Requiem:PowerAttackAuto] FIRE | serial=%d | held=%.3fs threshold=%.3fs | physicalUse=%s | controls.use -> NoAttack',
                    attackSerial, attackElapsed, powerThreshold, tostring(physicalUseHeld()))) end
            end
        end
        return
    end

    if activeAttack then
        releaseContext = currentReleaseContext()
        activeAttack = false
        powerWindupLocked = false

        if releaseContext then
            releaseContext.provisional = false
            local profileName, mode = releaseContext.profile, releaseContext.mode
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
                        local burst = moveCfg.runningPowerBurst or {}
                        if burst.enabled ~= false and attackStartedRunning and not sprintRequested()
                            and powerFixedMovement > number(moveCfg.movementInputThreshold, 0.05)
                            and math.abs(powerFixedSideMovement) <= number(moveCfg.movementInputThreshold, 0.05)
                            and not Actor.isSwimming(self) and Actor.isOnGround(self)
                            and Actor.canMove(self) then
                            powerMovingStepRemaining = math.min(number(strike, 0.0),
                                math.max(0.0, number(burst.durationSeconds, 0.18)))
                        end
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

            if cfg.debugLogging ~= false and requiemDebugEnabled() then
                local power, normal = windupTimes(getProfile())
                print(string.format(
                    '[Requiem:AttackTempo:RELEASE] %s | profile=%s subtype=%s attackSpeed=x%.3f | held=%.3fs normalMin=%.3fs threshold=%.3fs | strike=%s recovery=%s postRelease=%s | fullWindupAt=%.3fs | walkLock=%s',
                    mode,
                    tostring(profileName), tostring(releaseContext.subtype or '-'), attackSpeed,
                    releaseContext.held,
                    normal,
                    power,
                    strike and string.format('%.3fs', strike) or '?',
                    recovery and string.format('%.3fs', recovery) or '?',
                    postRelease and string.format('%.3fs', postRelease) or '?',
                    power,
                    tostring(isPowerMovementLocked())
                ))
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

local function onFrame(dt)

    -- A save can restore a held visual before the player skeleton is available.
    if resetGroundChopOnLoad and I.AnimationController and I.AnimationController.playBlendedAnimation
        and animation.hasAnimation(self) then groundChopOwner() end
    local held = physicalUseHeld()
    local pressed = held and not lastPhysicalUseHeld
    lastPhysicalUseHeld = held
    if suppressPhysicalInput(held) then return end
    if groundChop then groundChop.update(core.isWorldPaused() and 0 or dt*core.getSimulationTimeScale()) end
    if cfg.enabled == false then return end

    if (autoReleaseEnabled() or swimmingWindup) and powerAutoReleaseLatched then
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

    -- A released tap still gets a real windup after the complete follow-through.
    -- An admitted reverse cut can end the previous Power recovery early.
    local comboUse = groundChop and groundChop.comboInput(pressed, activeAttack)
    if comboUse ~= nil then
        self.controls.use = comboUse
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

        local minimum = not held and normalWindupSeconds()
        if minimum and attackElapsed < minimum then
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
    if releaseContext and releaseContext.serial == attackSerial then
        return releaseContext.mode
    end
    if activeAttack then
        return classifyElapsed(attackElapsed)
    end
    if powerAutoReleaseLatched and powerAutoReleaseSerial == attackSerial then
        return classifyElapsed(attackElapsed)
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

local function onLoad(data)
    clearAnimationKeys()
    resetGroundChopOnLoad=true
    physicalGroup=nil
    deniedGroup=data and data.deniedGroup
    blockedUseLatch=data and data.airUseLatch==true
    swimMelee.reset()
    meleeStrike = nil
    activeAttack = false
    attackStartedRunning = false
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
    swimmingWindup = false
    powerStaminaAdmitted = nil
    powerFinalStopRemaining = 0.0
    powerMovingStepRemaining = 0.0
    powerMovementRecoveryRemaining = 0.0
    resetPowerCommitment()
end

if I.AnimationController and I.AnimationController.addPlayBlendedAnimationHandler then
    I.AnimationController.addPlayBlendedAnimationHandler(function(group, options)
        if options.skip then return end
        if options.requiemStaffCast then
            modifyAttackAnimation(group,options)
            if groundChop then groundChop.stop() end
            return
        end
        if groundChop and (group:match('^hit') or group:match('^knock') or group:match('^death') or group=='block') then
            groundChop.stop()
        end
        local first=options.startKey or options.startkey or ''
        local direction=first:match('^(%a+) ')
        if direction=='shoot' or direction=='throw' or direction=='chop' or direction=='slash' or direction=='thrust' then
            local windup=first==direction..' start'
            if physicalInputBlocked() or blockedUseLatch or (not windup and deniedGroup==group) then
                options.skip=true
                deniedGroup=group
                return
            end
            if windup then deniedGroup=nil; physicalGroup=group end
        elseif physicalGroup==group then
            -- Drawing or putting away the same weapon supersedes its last attack.
            physicalGroup=nil
        end
        local swim,mode=modifyAttackAnimation(group, options)
        if options.skip then return end
        if swim then
            local movement = I.RequiemMovement
            if movement and movement.showForwardSwimThrust and movement.showForwardSwimThrust(group, options) then
                options.blendMask, options.blendmask = 0, 0
            end
        elseif (group=='weapononehand' or group=='handtohand') and I.AnimationController.playBlendedAnimation then
            local threshold = moveCfg.movementInputThreshold
            local forwardPower = group=='weapononehand' and mode=='POWER' and powerCommitmentKind=='MOVING' and movementLockEnabled()
                and powerFixedMovement>threshold and math.abs(powerFixedSideMovement)<=threshold
            local chained = groundChopOwner().apply(group,options,powerPostReleaseRemaining,mode,forwardPower)
            if chained and powerPostReleaseRemaining > 0 then
                powerPostReleaseRemaining, powerFinalStopRemaining = 0, 0
                powerMovementPhase = 'NONE'
                resetPowerCommitment()
            end
        end
    end)
end
if I.AnimationController and I.AnimationController.addAnimationEndedHandler then
    I.AnimationController.addAnimationEndedHandler(function(groupName, info)
        if meleeStrike and tostring(groupName or ''):lower() == meleeStrike.group
            and type(info) == 'table'
            and endsWith(info.startKey or info.startkey, ' max attack')
            and endsWith(info.stopKey or info.stopkey, ' hit') then
            -- A completed Strike already emitted its Hit key; interruption must
            -- not leave a later unrelated Hit key able to reuse this release.
            meleeStrike.active = false
            meleeStrike.cancelled = number(info.completion, 0) < 1
        end
    end)
end

if requiemDebugEnabled() then print('[Requiem:AttackTempo] v0.87b armed | CHARGE SWEPT-CONTACT STATE + v0.84m SPRINT-ELIGIBILITY GATE | Charge exposes exact Strike window + attack direction for non-blocking contact fallback; full-Fatigue admission required for player Power; v0.84l visual Recovery movement release retained | v0.83 attack timings retained') end

return {
    interfaceName = 'RequiemAttackTempo',
    interface = {
        version = 13,
        onPhysicalDodgeStarted = function()
            powerChargeStrikeRemaining = 0
            suppressPhysicalInput(physicalUseHeld())
        end,
        isChopAwaitingWindup = isChopAwaitingWindup,
        isPowerMovementLocked = isPowerMovementLocked,
        getPowerMovementLockState = movementLockState,
        isPowerCommitmentActive = isPowerCommitmentActive,
        isChargePowerAttackActive = function() return isPowerCommitmentActive() and powerChargeActive == true end,
        getCurrentMeleeMode = currentMeleeMode,
        getCurrentPowerThresholdSeconds = currentPowerThresholdSeconds,
        getCurrentNormalWindupSeconds = currentNormalWindupSeconds,
        getChargeStrikeState = getChargeStrikeState,
        getMeleeStrikeState = getMeleeStrikeState,
    },
    engineHandlers = {
        onSave = function()
            return {deniedGroup=deniedGroup,airUseLatch=blockedUseLatch or nil}
        end,
        onFrame = onFrame,
        onUpdate = onUpdate,
        onLoad = onLoad,
        onInactive = clearAnimationKeys,
    },
}
