---@omw-context player
-- Morrowind Requiem v0.96z81hg CHANNEL / RIGHT-HAND BOUND WEAPON PROFILE
-- Own prepared gestures share cast_animation.lua with NPCs: one selected arm,
-- or both for empowerment; one start, READY freeze, same-state resume.
-- Channels retain Jim's Channeled Magic-style held-pose logic:
-- Channel spells preserve the old held-pose behavior. Profiled release spells
-- may additionally provide a target preparation duration: the early hand/fist
-- motion is time-stretched, the final hand-raise stays at normal speed, and the
-- release pose is reached exactly when gameplay marks the spell READY.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local animation = require('openmw.animation')
local core = require('openmw.core')
local I = require('openmw.interfaces')
local self = require('openmw.self')
local balance = require('scripts.Requiem.balance_config')

local cfg = ((balance.magicCasting or {}).channelAnimation or {})
local TAG = '[Requiem:ChannelAnimation]'

local state = {
    active = false,
    profileKey = nil,
    group = nil,
    keys = nil,
    phase = 'none', -- none | windup | hold | release
    elapsed = 0.0,
    watchdog = 0.0,
    reassertions = 0,
    targetWindupSeconds = nil,
    timedWindup = false,
    splitPoint = 0.0,
    splitDone = false,
    firstPhaseTargetSeconds = 0.0,
    firstPhaseSpeed = 1.0,
    finalPhaseSpeed = 1.0,
    naturalWindupSeconds = 0.0,
    uniformTimedSpeed = nil,
    textStartTime = nil,
    textReleaseTime = nil,
    splitAbsoluteTime = nil,
    speedForceFrames = 0,
}

-- OSSC may already have started its ordinary school/range animation earlier in
-- the same input frame (its player script is loaded before Requiem).  Channel
-- spells own the pose, so remove any transient OSSC quick-cast group before
-- starting the maintained animation.  This is especially important for
-- qcsnap, whose snap sound is tied to that ordinary quick-cast animation.
local OSSC_TRANSIENT_GROUPS = {
    'quickcast', 'quickbuff', 'qcconj', 'qctouch', 'qcalt', 'qcalts',
    'qcill', 'qcsnap', 'qcdrain', 'qcskrow',
}

local function cancelOsscTransientAnimations()
    local cancelled = {}
    for _, group in ipairs(OSSC_TRANSIENT_GROUPS) do
        local okHas, has = pcall(animation.hasGroup, self, group)
        if okHas and has then
            local ok = pcall(animation.cancel, self, group)
            if ok then cancelled[#cancelled + 1] = group end
        end
    end
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(TAG .. ' OSSC TRANSIENT CANCEL | groups=' .. table.concat(cancelled, ',')) end
    end
end

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback or 0 end
    return v
end

local function clamp(v, lo, hi)
    v = number(v, lo)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function preparationTimingConfig()
    local value = cfg.preparationTiming
    if type(value) ~= 'table' then return {} end
    return value
end

local function textKeyTime(group, key)
    if type(animation.getTextKeyTime) ~= 'function' then return nil end
    local candidates = {
        tostring(group) .. ': ' .. tostring(key),
        tostring(group) .. ':' .. tostring(key),
    }
    for _, text in ipairs(candidates) do
        local ok, value = pcall(animation.getTextKeyTime, self, text)
        value = ok and tonumber(value) or nil
        if value and value >= 0 then return value end
    end
    return nil
end

local function resolveNaturalWindupSeconds(group, keys)
    local timing = preparationTimingConfig()
    local startTime = textKeyTime(group, keys.start)
    local releaseTime = textKeyTime(group, keys.release)
    if startTime and releaseTime and releaseTime > startTime then
        return releaseTime - startTime, 'textkeys', startTime, releaseTime
    end
    local natural = math.max(0.05, number(timing.naturalWindupSeconds, number(cfg.windupSeconds, 0.34)))
    return natural, 'fallback', nil, nil
end

local function log(msg)
    if cfg.debugLogging == true then if requiemDebugEnabled() then print(TAG .. ' ' .. msg) end end
end

local flight=require('scripts.Requiem.flight_animated_compat').new(log)
local castAnimation=require('scripts.Requiem.cast_animation')
local preparedTimeline=castAnimation.new(function(msg) log('[Requiem:CastingAnimation] '..msg) end)

local function upperBodyPriorities()
    return {
        [animation.BONE_GROUP.RightArm] = animation.PRIORITY.Block,
        [animation.BONE_GROUP.LeftArm] = animation.PRIORITY.Block,
        [animation.BONE_GROUP.Torso] = animation.PRIORITY.Block,
    }
end

local function blendedOptions(startKey, stopKey, speed, startPoint, autoDisable)
    return {
        startKey = startKey,
        stopKey = stopKey,
        startkey = startKey,
        stopkey = stopKey,
        speed = speed,
        startPoint = startPoint or 0,
        autoDisable = autoDisable == true,
        loops = 0,
        forceLoop = false,
        blendMask = state.route and state.route.leftArmOnly and animation.BLEND_MASK.LeftArm
            or state.route and state.route.rightArmOnly and animation.BLEND_MASK.RightArm or animation.BLEND_MASK.UpperBody,
        priority = state.route and state.route.leftArmOnly and {[animation.BONE_GROUP.LeftArm]=animation.PRIORITY.Block}
            or state.route and state.route.rightArmOnly and {[animation.BONE_GROUP.RightArm]=animation.PRIORITY.Block} or upperBodyPriorities(),
    }
end

local function hasGroup(group)
    local ok, value = pcall(animation.hasGroup, self, group)
    return ok and value == true
end

local function resolveProfile(profileKey)
    local route=castAnimation.resolve({animationProfile=profileKey,type='channel'},'channel')
    state.route=route
    if hasGroup(route.group) then
        return route.group,{start=route.startKey,release=route.readyKey,stop=route.stopKey},false
    end
    return nil,nil,false
end

local function releaseSupportingArm()
    if state.supportingArm then state.supportingArm.cancel();state.supportingArm=nil end
end
local function releaseFingerHold()
    if state.fingers then state.fingers.cancel();state.fingers=nil end
end

local function cancelCurrent(keepSupportingArm)
    releaseFingerHold()
    if state.group then pcall(animation.cancel, self, state.group) end
    if not keepSupportingArm then releaseSupportingArm() end
    state.phase = 'none'
    state.elapsed = 0
    state.watchdog = 0
    state.targetWindupSeconds = nil
    state.timedWindup = false
    state.splitPoint = 0.0
    state.splitDone = false
    state.firstPhaseTargetSeconds = 0.0
    state.firstPhaseSpeed = 1.0
    state.finalPhaseSpeed = 1.0
    state.naturalWindupSeconds = 0.0
    state.uniformTimedSpeed = nil
    state.textStartTime = nil
    state.textReleaseTime = nil
    state.splitAbsoluteTime = nil
    state.speedForceFrames = 0
end

local function playWindup(targetSeconds)
    if not state.group or not state.keys then return false end
    local controller = I.AnimationController
    if not controller or type(controller.playBlendedAnimation) ~= 'function' then
        log('AnimationController unavailable; channel gameplay continues without held animation')
        return false
    end

    local timing = preparationTimingConfig()
    local timed = timing.enabled ~= false and number(targetSeconds, 0.0) > 0.0
    local speed = math.max(0.05, number(cfg.windupSpeed, 1.0))

    state.targetWindupSeconds = timed and math.max(0.05, number(targetSeconds, 0.05)) or nil
    state.timedWindup = timed
    state.splitDone = not timed
    state.splitPoint = 0.0
    state.firstPhaseTargetSeconds = 0.0
    state.firstPhaseSpeed = speed
    state.finalPhaseSpeed = math.max(0.05, number(timing.finalPhaseSpeed, 1.0))
    state.naturalWindupSeconds = 0.0
    state.uniformTimedSpeed = nil
    state.textStartTime = nil
    state.textReleaseTime = nil
    state.splitAbsoluteTime = nil
    state.speedForceFrames = 0

    if timed then
        local natural, source, startTime, releaseTime = resolveNaturalWindupSeconds(state.group, state.keys)
        local split = clamp(timing.fistClosedCompletion, 0.10, 0.90)
        local finalNatural = natural * (1.0 - split)
        local finalSeconds = finalNatural / state.finalPhaseSpeed
        local firstNatural = natural * split
        state.naturalWindupSeconds = natural
        state.textStartTime = startTime
        state.textReleaseTime = releaseTime
        state.splitAbsoluteTime = startTime and (startTime + natural * split) or nil

        -- A cast shorter than the normal-speed final hand raise cannot preserve
        -- that final phase at x1.0. Keep short casts stable by uniformly fitting
        -- the whole windup; the two-phase slow-fist model is for long casts.
        -- Channel clips must reach their complete working pose at activation.
        -- The old slow-fist split could hit its speed cap and freeze a short
        -- Ward partway through opening the palm.
        if (state.route and state.route.mode=='channel') or state.targetWindupSeconds <= finalSeconds + 0.05 then
            local uniform = state.route and state.route.mode=='channel' and natural/state.targetWindupSeconds
                or clamp(natural / state.targetWindupSeconds, 0.05, math.max(0.05, number(timing.maxInitialSpeed, 3.0)))
            state.splitDone = true
            state.firstPhaseTargetSeconds = 0.0
            state.firstPhaseSpeed = uniform
            state.uniformTimedSpeed = uniform
            speed = uniform
            log(string.format(
                'TIMED WINDUP PLAN SHORT | group=%s | target=%.3fs | natural=%.3fs(%s) | uniform=x%.3f',
                tostring(state.group), state.targetWindupSeconds, natural, tostring(source), uniform
            ))
        else
            local firstSeconds = math.max(0.01, state.targetWindupSeconds - finalSeconds)
            local initial = firstNatural / firstSeconds
            initial = clamp(initial, math.max(0.01, number(timing.minInitialSpeed, 0.04)), math.max(0.05, number(timing.maxInitialSpeed, 3.0)))

            state.splitPoint = split
            state.firstPhaseTargetSeconds = firstSeconds
            state.firstPhaseSpeed = initial
            state.uniformTimedSpeed = nil
            speed = initial

            log(string.format(
                'TIMED WINDUP PLAN | group=%s | target=%.3fs | natural=%.3fs(%s) | fist=%.3f | phase1=%.3fs x%.3f | phase2=%.3fs x%.3f',
                tostring(state.group), state.targetWindupSeconds, natural, tostring(source), split,
                firstSeconds, initial, finalSeconds, state.finalPhaseSpeed
            ))
        end
    end

    pcall(animation.cancel, self, state.group)
    local ok, err = pcall(function()
        controller.playBlendedAnimation(state.group, blendedOptions(
            state.keys.start,
            state.keys.release,
            speed,
            0,
            false
        ))
    end)
    if not ok then
        log('WINDUP FAILED | group=' .. tostring(state.group) .. ' | error=' .. tostring(err))
        return false
    end
    local speedOk = pcall(animation.setSpeed, self, state.group, speed)
    if timed then
        log(string.format('TIMED WINDUP SPEED FORCE | group=%s | speed=x%.3f | ok=%s', tostring(state.group), speed, tostring(speedOk)))
    end
    state.phase = 'windup'
    state.elapsed = 0
    state.watchdog = 0
    log('WINDUP | group=' .. tostring(state.group) .. ' | speed=x' .. string.format('%.3f', speed))
    return true
end

local function holdPose(isReassertion)
    releaseFingerHold()
    if not state.group or not state.keys then return false end
    local controller = I.AnimationController
    if not controller or type(controller.playBlendedAnimation) ~= 'function' then return false end

    pcall(animation.cancel, self, state.group)
    local holdPoint = 0
    local ok, err = pcall(function()
        controller.playBlendedAnimation(state.group, blendedOptions(
            state.keys.release,
            state.keys.stop,
            0.0,
            holdPoint,
            false
        ))
    end)
    if not ok then
        log('HOLD FAILED | group=' .. tostring(state.group) .. ' | error=' .. tostring(err))
        return false
    end

    pcall(animation.setSpeed, self, state.group, 0.0)
    state.phase = 'hold'
    state.watchdog = 0
    state.fingers=castAnimation.holdFingers(state.route)
    if isReassertion then
        state.reassertions = state.reassertions + 1
        log('HOLD REASSERT | group=' .. tostring(state.group) .. ' | count=' .. tostring(state.reassertions))
    else
        log(string.format('HOLD | group=%s | point=%.3f', tostring(state.group), holdPoint))
    end
    return true
end

local function forceTimedWindupSpeed(speed, label)
    if not state.group then return false end
    speed = math.max(0.0, number(speed, 0.0))
    local ok = pcall(animation.setSpeed, self, state.group, speed)
    state.speedForceFrames = state.speedForceFrames + 1
    if cfg.debugLogging == true and (state.speedForceFrames == 1 or state.speedForceFrames % 30 == 0) then
        local okCurrent, currentTime = pcall(animation.getCurrentTime, self, state.group)
        local okCompletion, completion = pcall(animation.getCompletion, self, state.group)
        log(string.format(
            'TIMED WINDUP SPEED REASSERT | group=%s | phase=%s | elapsed=%.3fs | speed=x%.3f | current=%s | completion=%s | ok=%s',
            tostring(state.group), tostring(label or '?'), state.elapsed, speed,
            tostring(okCurrent and currentTime or nil), tostring(okCompletion and completion or nil), tostring(ok)
        ))
    end
    return ok
end

local function switchTimedWindupToFinalPhase(completion)
    if not state.timedWindup or state.splitDone or not state.group then return end
    state.splitDone = true
    local ok = forceTimedWindupSpeed(state.finalPhaseSpeed, 'phase2')
    local okCurrent, currentTime = pcall(animation.getCurrentTime, self, state.group)
    log(string.format(
        'TIMED WINDUP PHASE2 | group=%s | elapsed=%.3fs | completion=%.3f | current=%s | splitTime=%s | speed=x%.3f | ok=%s',
        tostring(state.group), state.elapsed, number(completion, state.splitPoint),
        tostring(okCurrent and currentTime or nil), tostring(state.splitAbsoluteTime), state.finalPhaseSpeed, tostring(ok)
    ))
end

local function freezeTimedWindupAtReady()
    if not state.group then return false end
    local okCompletion, completion = pcall(animation.getCompletion, self, state.group)
    completion = okCompletion and tonumber(completion) or nil
    local okCurrent, currentTime = pcall(animation.getCurrentTime, self, state.group)
    currentTime = okCurrent and tonumber(currentTime) or nil

    -- Freeze the exact pose reached at the gameplay deadline. We deliberately
    -- do not jump to an arbitrary startPoint: with frame-by-frame speed
    -- reassertion the release pose should already be reached here, and keeping
    -- the current pose prevents the visible snap seen in z81fy.
    local ok = pcall(animation.setSpeed, self, state.group, 0.0)
    if ok then
        state.phase = 'hold'
        state.watchdog = 0
        releaseFingerHold()
        state.fingers=castAnimation.holdFingers(state.route)
        log(string.format(
            'TIMED WINDUP READY HOLD | group=%s | elapsed=%.3fs | completion=%s | current=%s | releaseTime=%s',
            tostring(state.group), state.elapsed, tostring(completion), tostring(currentTime), tostring(state.textReleaseTime)
        ))
        return true
    end

    log(string.format('TIMED WINDUP READY HOLD FALLBACK | group=%s | elapsed=%.3fs | completion=%s | exactReady=true', tostring(state.group), state.elapsed, tostring(completion)))
    return holdPose(false)
end

local function maintainHold(dt)
    if state.phase ~= 'hold' or not state.group then return end
    state.watchdog = state.watchdog + math.max(0, number(dt, 0))
    if state.watchdog < math.max(0.03, number(cfg.watchdogSeconds, 0.12)) then return end
    state.watchdog = 0

    local ok, completion, speed = pcall(function()
        return animation.getCompletion(self, state.group), animation.getSpeed(self, state.group)
    end)
    if not ok or completion == nil or speed == nil then
        holdPose(true)
        return
    end
    if math.abs(number(speed, 0)) > 0.001 then
        pcall(animation.setSpeed, self, state.group, 0.0)
    end
end

local function playRelease()
    releaseFingerHold()
    if not state.group or not state.keys then
        state.phase = 'none'
        return false
    end
    pcall(animation.cancel, self, state.group)
    local controller = I.AnimationController
    if not controller or type(controller.playBlendedAnimation) ~= 'function' then
        state.phase = 'none'
        return false
    end

    local ok, err = pcall(function()
        controller.playBlendedAnimation(state.group, blendedOptions(
            state.keys.release,
            state.keys.stop,
            math.max(0.05, number(cfg.releaseSpeed, 1.0)),
            0,
            true
        ))
    end)
    state.phase = 'release'
    state.elapsed = 0
    state.watchdog = 0
    if not ok then
        log('RELEASE FAILED | group=' .. tostring(state.group) .. ' | error=' .. tostring(err))
        return false
    end
    log('RELEASE | group=' .. tostring(state.group))
    return true
end

local function start(profileKey, targetWindupSeconds, prepared, castMode, spellId, castProfile)
    if castMode=='channelPrepared' then
        return prepared==true and preparedTimeline.adoptChannelHold()
    end
    if castMode=='channelEmpowered' then
        -- Adopt the already prepared own two-hand hold; no second animation.
        return prepared==true and preparedTimeline.phase()=='hold'
    end
    if castMode then
        if state.group or state.supportingArm then cancelCurrent();state.active=false;state.group=nil;state.keys=nil end
        cancelOsscTransientAnimations()
        local route=castAnimation.resolve(castProfile or {animationProfile=profileKey},castMode)
        if castAnimation.needsSupportingArm(route) then
            state.supportingArm=castAnimation.holdSupportingArm(route)
            if not state.supportingArm then return false end
        end
        local played=preparedTimeline.start(route,targetWindupSeconds,spellId)
        if not played then releaseSupportingArm() end
        return played
    end
    preparedTimeline.cancel()
    if cfg.enabled == false then return false end
    profileKey = tostring(profileKey or 'default')
    if state.active and state.profileKey == profileKey then
        if prepared then state.preparedChannel = true end
        return true -- Adopt the existing timed windup/hold; never restart it.
    end
    -- Initialization can precede third-party script attachment. Refresh on each
    -- compatible cast, preserving a positive cache while the reply is in flight.
    if ((cfg.profiles or {})[profileKey] or {}).flightAnimatedCompatibility then
        flight.probe()
    end
    if state.group or state.supportingArm then
        cancelCurrent()
        state.active = false
    end

    cancelOsscTransientAnimations()

    local group, keys, fallback = resolveProfile(profileKey)
    if castAnimation.needsSupportingArm(state.route) then
        state.supportingArm=castAnimation.holdSupportingArm(state.route)
        if not state.supportingArm then
            log('START REJECTED | supporting arm unavailable')
            state.group=nil;state.keys=nil
            return false
        end
    end
    state.active = true
    state.profileKey = profileKey
    state.preparedChannel = prepared == true
    state.group = group
    state.keys = keys
    state.reassertions = 0
    state.elapsed = 0
    state.watchdog = 0

    if flight.available(state.profileKey) then
        state.phase = 'external-flight'
        flight.begin()
        log('POSE DELEGATED | Flight Animated')
        return true
    end
    if not group then
        log('START WITHOUT ANIMATION | profile=' .. profileKey .. ' | no usable animation group')
        cancelCurrent();state.active=false;state.profileKey=nil
        return false
    end
    log('START | profile=' .. profileKey .. ' | group=' .. group .. ' | fallback=' .. tostring(fallback))
    local played
    if state.preparedChannel then played=holdPose(false) else played=playWindup(targetWindupSeconds) end
    if not played then cancelCurrent();state.active=false;state.profileKey=nil;state.group=nil;state.keys=nil end
    return played
end

local function stop(reason, finishAnimation)
    if preparedTimeline.phase() ~= 'none' then
        if finishAnimation then return preparedTimeline.resume() end
        preparedTimeline.cancel(reason);releaseSupportingArm();return true
    end
    flight.stop()
    if not state.active and state.phase == 'none' then return true end
    log('STOP | profile=' .. tostring(state.profileKey) .. ' | reason=' .. tostring(reason or 'release'))
    local external = state.phase == 'external-flight'
    state.active = false
    state.profileKey = nil
    if external or finishAnimation == false then
        cancelCurrent()
        state.group = nil
        state.keys = nil
        return true
    end
    local played = playRelease()
    if not played then
        cancelCurrent()
        state.group = nil
        state.keys = nil
    end
    return true
end

local function hardReset(reason)
    flight.stop()
    preparedTimeline.cancel(reason)
    releaseFingerHold()
    releaseSupportingArm()
    if state.group then pcall(animation.cancel, self, state.group) end
    log('RESET | reason=' .. tostring(reason or 'reset'))
    state.active = false
    state.profileKey = nil
    state.group = nil
    state.keys = nil
    state.phase = 'none'
    state.elapsed = 0
    state.watchdog = 0
    state.reassertions = 0
    state.targetWindupSeconds = nil
    state.timedWindup = false
    state.splitPoint = 0.0
    state.splitDone = false
    state.firstPhaseTargetSeconds = 0.0
    state.firstPhaseSpeed = 1.0
    state.finalPhaseSpeed = 1.0
    state.naturalWindupSeconds = 0.0
    state.uniformTimedSpeed = nil
    state.textStartTime = nil
    state.textReleaseTime = nil
    state.splitAbsoluteTime = nil
    state.speedForceFrames = 0
end

local function onFrame(dt)
    dt = math.max(0, number(dt, 0))
    if core.isWorldPaused() then return end
    if preparedTimeline.phase() ~= 'none' then
        preparedTimeline.update(dt)
        if preparedTimeline.phase()=='none' then releaseSupportingArm() end
        return
    end

    if state.active then
        if flight.available(state.profileKey) then
            if state.phase ~= 'external-flight' then
                cancelCurrent(true)
                state.phase = 'external-flight'
                flight.begin()
                log('POSE DELEGATED | Flight Animated')
            end
            flight.update(dt)
            return -- Do not run the hold watchdog against external flight poses.
        elseif state.phase == 'external-flight' then
            flight.stop()
            log('POSE RESUMED | first person / Flight animations unavailable')
            if state.preparedChannel then holdPose(false) else playWindup(nil) end
        end
        state.elapsed = state.elapsed + dt
        if state.phase == 'windup' then
            if state.timedWindup then
                local okCompletion, completion = pcall(animation.getCompletion, self, state.group)
                completion = okCompletion and tonumber(completion) or nil

                -- OpenMW 0.51 resets animation.setSpeed when an internal
                -- animation sequence ends. Reassert the intended speed every
                -- frame so a multi-sequence KF cannot silently drift back to x1.
                if state.uniformTimedSpeed then
                    forceTimedWindupSpeed(state.uniformTimedSpeed, 'uniform')
                elseif not state.splitDone then
                    if state.elapsed >= state.firstPhaseTargetSeconds then
                        switchTimedWindupToFinalPhase(completion)
                    else
                        forceTimedWindupSpeed(state.firstPhaseSpeed, 'phase1')
                    end
                else
                    forceTimedWindupSpeed(state.finalPhaseSpeed, 'phase2')
                end

                if state.elapsed >= state.targetWindupSeconds then
                    freezeTimedWindupAtReady()
                end
            elseif state.elapsed >= math.max(0.05, number(cfg.windupSeconds, 0.34)) then
                holdPose(false)
            end
        elseif state.phase == 'hold' then
            maintainHold(dt)
        end
    elseif state.phase == 'release' then
        local ok, completion = pcall(animation.getCompletion, self, state.group)
        if not ok or completion == nil or number(completion, 1) >= 0.999 then
            state.phase = 'none'
            releaseSupportingArm()
            state.group = nil
            state.keys = nil
        end
    end
end

return {
    interfaceName = 'RequiemChannelAnimation',
    interface = {
        version = 4,
        start = start,
        stop = stop,
        isActive = function() return state.active or preparedTimeline.phase() ~= 'none' end,
        getPhase = function() return preparedTimeline.phase() ~= 'none' and preparedTimeline.phase() or state.phase end,
        getGroup = function() return preparedTimeline.group() or state.group end,
        isPrepared = function() return preparedTimeline.phase() == 'hold' or (state.active == true and state.phase == 'hold') end,
    },
    eventHandlers = {
        RequiemFlightAnimatedPresence = flight.presence,
    },
    engineHandlers = {
        onInit = function() hardReset('init'); flight.reset(); flight.probe() end,
        onLoad = function() hardReset('load'); flight.reset(); flight.probe() end,
        onInactive = function() hardReset('inactive') end,
        onFrame = onFrame,
    },
}
