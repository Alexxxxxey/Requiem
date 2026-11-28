-- Morrowind Requiem v0.96z77a
-- Player-side aggregate Threat State.
--
-- Player-facing combat semantics:
--   SUSPICIOUS = danger cue only; not combat.
--   WARNING    = visible warning/stand-off; not combat.
--   SEARCHING  = hostile actor is actively hunting/investigating the player; combat.
--   COMBAT     = actual attack/engine combat; combat.
-- Engine COMBAT remains exposed separately for mechanics that need actual AI combat.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local self = require('openmw.self')
local ui = require('openmw.ui')
local util = require('openmw.util')
local balance = require('scripts.Requiem.balance_config')

local cfg = balance.stealthPrototype or {}
local l10n = core.l10n('Requiem')

local EVENT_PULSE = 'Requiem_ThreatPulse'
local EVENT_TEST_MESSAGE = 'Requiem_ThreatTestMessage'
local EVENT_SNEAK_ATTACK_MESSAGE = 'RequiemSneakAttackMessage'

local STATE = {
    UNAWARE = 0,
    SUSPICIOUS = 1,
    SEARCHING = 2,
    WARNING = 3,
    DETECTED = 3, -- compatibility alias
    COMBAT = 4,
}

local STATE_NAME = {
    [STATE.UNAWARE] = 'UNAWARE',
    [STATE.SUSPICIOUS] = 'SUSPICIOUS',
    [STATE.SEARCHING] = 'SEARCHING',
    [STATE.WARNING] = 'WARNING',
    [STATE.COMBAT] = 'COMBAT',
}

local pulses = {}
local aggregate = {
    stateLevel = STATE.UNAWARE,
    state = 'UNAWARE',
    score = 0.0,
    sourceId = nil,
    sourceRecordId = nil,
    sourceName = nil,
    engineCombat = false,
}
local awarenessAggregate = {
    openness = 0.0,
    reason = 'hidden',
    sourceId = nil,
    sourceRecordId = nil,
    sourceName = nil,
    visualContact = false,
    score = 0.0,
}
local debugElement = nil
local debugElapsed = 0.0
local lastLoggedState = nil
local lastLoggedEyeReason,lastLoggedEyeSource=nil,nil

local function number(value, fallback)
    value = tonumber(value)
    if value == nil then return fallback or 0.0 end
    return value
end

local function clamp(value, low, high)
    return math.max(low, math.min(high, value))
end

local function threatThreshold()
    return STATE.SUSPICIOUS
end

local function isThreatened()
    return aggregate.stateLevel >= threatThreshold()
end

local function isInCombat()
    -- WARNING is intentionally not combat: the actor is confronting the player
    -- but has not started hunting or attacking. SEARCHING counts as combat-danger
    -- because a hostile actor is actively trying to find the player.
    --
    -- Important: the display aggregate intentionally prioritizes some visible
    -- WARNING states over SEARCHING. Gameplay combat semantics must therefore
    -- inspect every live observer pulse, otherwise one warning actor could mask
    -- another actor that is already actively searching/attacking.
    local now = core.getSimulationTime()
    for _, pulse in pairs(pulses) do
        if not pulse.expiresAt or pulse.expiresAt > now then
            local level = number(pulse.stateLevel, STATE.UNAWARE)
            if level == STATE.SEARCHING or level == STATE.COMBAT then
                return true
            end
        end
    end
    return false
end

local function isDetected()
    return aggregate.stateLevel >= STATE.WARNING
end

local function isEngineCombat()
    local now = core.getSimulationTime()
    for _, pulse in pairs(pulses) do
        if (not pulse.expiresAt or pulse.expiresAt > now) and pulse.engineCombat == true then
            return true
        end
    end
    return false
end

local function destroyDebug()
    if debugElement then
        debugElement:destroy()
        debugElement = nil
    end
end

local function ensureDebug()
    if cfg.debugHud ~= true then
        destroyDebug()
        return
    end
    if debugElement then return end

    debugElement = ui.create({
        layer = 'HUD',
        type = ui.TYPE.Text,
        props = {
            relativePosition = util.vector2(0.02, 0.10),
            anchor = util.vector2(0.0, 0.0),
            text = 'Requiem Threat v0.96z11',
            textSize = 16,
            textShadow = true,
        },
    })
end

local function formatBool(value)
    return value and 'YES' or 'no'
end

local function updateDebug()
    ensureDebug()
    if not debugElement then return end

    local source = aggregate.sourceName or '<none>'
    local record = aggregate.sourceRecordId or '-'
    local distance = aggregate.distance and string.format('%.0f', aggregate.distance) or '-'
    local los = aggregate.lineOfSight == true
    local front = aggregate.inFront == true
    local visualContact = aggregate.visualContact == true

    local text = table.concat({
        'Requiem Threat v0.96z11',
        string.format('State: %s   inCombat: %s   engineCombat: %s',
            aggregate.state or 'UNAWARE', formatBool(isInCombat()), formatBool(isEngineCombat())),
        string.format('Score: %.1f / 100', number(aggregate.score, 0.0)),
        string.format('EYE: %.2f   %s   observer: %s [%s]',
            number(awarenessAggregate.openness, 0.0), tostring(awarenessAggregate.reason or 'hidden'),
            tostring(awarenessAggregate.sourceName or '<none>'), tostring(awarenessAggregate.sourceRecordId or '-')),
        string.format('Observer: %s [%s]   dist: %s', source, record, distance),
        string.format('Response: %s   Fight %.1f (native now %.1f)',
            tostring(aggregate.responseProfile or aggregate.behavior or 'default'), number(aggregate.originalFight, aggregate.fight or 0.0), number(aggregate.fight, 0.0)),
        string.format('WARNING: %.1f / %.1fs   retreating: %s   radial %+0.0f/s',
            number(aggregate.warningElapsed, 0.0), number(aggregate.warningGrace, 0.0),
            formatBool(aggregate.retreating == true), number(aggregate.radialSpeed, 0.0)),
        string.format('SEARCH: %s   %.1fs   last-known: %s / %s',
            tostring(aggregate.searchPhase or 'none'), number(aggregate.searchElapsed, 0.0),
            tostring(aggregate.lastKnownSource or 'none'),
            (aggregate.lastKnownDistance and aggregate.lastKnownDistance < 1e20) and string.format('%.0f', aggregate.lastKnownDistance) or '-'),
        string.format('LoS: %s   front: %s   visualContact: %s   INVIS: %s (%s safe:%s)   hearingCombat: %s',
            formatBool(los), formatBool(front), formatBool(visualContact),
            formatBool(aggregate.invisibilityActive == true), tostring(aggregate.invisibilitySource or 'none'),
            formatBool(aggregate.invisibilityCombatCompatible == true), formatBool(aggregate.hearingCombat == true)),
        string.format('visibility x%.2f   move %.2f',
            number(aggregate.visibilityFactor, 1.0), number(aggregate.movementFactor, 0.0)),
        string.format('LIGHT: %s final x%.2f  ambient %.2f + local %.2f (%d)  carried:%s  sun %.2f/%.2f',
            tostring(aggregate.lightingSource or 'fallback'), number(aggregate.visibilityFactor, 1.0),
            number(aggregate.lightingAmbient, 0.0), number(aggregate.lightingLocalContribution, 0.0),
            math.floor(number(aggregate.lightingLocalCount, 0.0) + 0.5), formatBool(aggregate.lightingCarried == true),
            number(aggregate.lightingSunPercentage, 0.0), number(aggregate.lightingSunVisibility, 0.0)),
        string.format('HEARING: %s speed(diag) %.0f  mode x%.2f  wall x%.2f  armor %.1f x%.2f',
            tostring(aggregate.noiseMode or 'still'), number(aggregate.movementSpeed, 0.0),
            number(aggregate.noiseModeMultiplier, 0.0), number(aggregate.noiseOcclusionFactor, 1.0),
            number(aggregate.noiseArmorWeight, 0.0), number(aggregate.noiseArmorMultiplier, 1.0)),
        string.format('HEARING MEMORY: %.1f / %.1fs   floor %.1f   last %.0f',
            number(aggregate.soundMemoryAge, math.huge), number(aggregate.soundMemoryHoldSeconds, 0.0),
            number(aggregate.soundMemoryFloor, 0.0), number(aggregate.soundMemoryLastDistance, math.huge)),
        string.format('SNEAK: %s base %.0f  effective %.0f  detect x%.2f  muffle x%.2f',
            aggregate.sneaking == true and 'ON' or 'OFF', number(aggregate.sneakBaseSkill, 0.0),
            number(aggregate.sneakEffectiveSkill, 0.0), number(aggregate.sneakDetectionMultiplier, 1.0),
            number(aggregate.noiseStealthMultiplier, 1.0)),
        string.format('visual +%.1f/s   noise +%.1f/s   top: %s',
            number(aggregate.visualRate, 0.0), number(aggregate.noiseRate, 0.0), tostring(aggregate.topFactor or 'none')),
    }, '\n')

    debugElement.layout.props.text = text
    debugElement:update()
end

local function clearAggregate()
    aggregate = {
        stateLevel = STATE.UNAWARE,
        state = 'UNAWARE',
        score = 0.0,
        sourceId = nil,
        sourceRecordId = nil,
        sourceName = nil,
        engineCombat = false,
    }
end

local function clearAwarenessAggregate()
    awarenessAggregate = {
        openness = 0.0,
        reason = 'hidden',
        sourceId = nil,
        sourceRecordId = nil,
        sourceName = nil,
        visualContact = false,
        score = 0.0,
    }
end

local function hasAudibleEvidence(pulse)
    local rate=number(pulse.noiseRate,0.0)
    return rate>0.0 and rate>=number(cfg.noiseMinimumEffectiveRate)
end

local function eyeOpennessForPulse(pulse)
    local stateLevel = number(pulse.stateLevel, STATE.UNAWARE)
    local score = clamp(number(pulse.awarenessScore, pulse.score or 0.0), 0.0, 100.0)
    local visual = pulse.awarenessVisualContact == true
    local warning = number(cfg.warningThreshold, number(cfg.detectedThreshold, 75.0))
    local suspicious = number(cfg.suspiciousThreshold, 15.0)

    -- Direct confirmed sight is the fully open eye, regardless of hostility.
    if visual and (pulse.awarenessDetected == true or stateLevel >= STATE.WARNING or score >= warning) then
        return 1.0, 'visible'
    end

    -- SEARCHING is combat-danger without current visual contact. The eye closes
    -- continuously as the search approaches its give-up timeout.
    if stateLevel == STATE.SEARCHING then
        local giveUp = math.max(0.1, number(cfg.searchGiveUpSeconds, 14.0))
        local remaining = clamp(1.0 - number(pulse.searchElapsed, 0.0) / giveUp, 0.0, 1.0)
        return 0.12 + 0.70 * remaining, 'searching'
    end

    -- Until Combat -> SEARCHING handoff is implemented, an engine-combat actor
    -- that momentarily lacks visual contact gets a strongly half-open eye.
    if stateLevel == STATE.COMBAT then
        return visual and 1.0 or 0.78, visual and 'combat-visible' or 'combat-lost-visual'
    end

    -- Audible evidence and the PRIVATE resident's current investigation are
    -- display-only. Never promote either to visual confidence or Threat State.
    local attentionReason
    if pulse.propertyAttention=='searching' then attentionReason='property-searching'
    elseif pulse.propertyAttention=='heard' or hasAudibleEvidence(pulse) then
        attentionReason='heard'
    end
    local attentionOpen=0.0
    if attentionReason then
        attentionOpen=number(cfg.sneakEyeAttentionOpenness)
        -- Keep configuration within the existing partial-eye band.
        if attentionOpen<=cfg.sneakEyeClosedThreshold or attentionOpen>=cfg.sneakEyeOpenThreshold then
            attentionOpen=(cfg.sneakEyeClosedThreshold+cfg.sneakEyeOpenThreshold)/2
        end
    end

    -- Neutral or pre-warning suspicion is represented by a small gradual opening.
    if score >= suspicious then
        local denom = math.max(1.0, warning - suspicious)
        local progress = clamp((score - suspicious) / denom, 0.0, 1.0)
        local confidenceOpen=0.14 + 0.58 * progress
        if attentionOpen>confidenceOpen then return attentionOpen,attentionReason end
        return confidenceOpen, visual and 'noticing' or 'suspicious'
    end

    return attentionOpen, attentionReason or 'hidden'
end

local function recomputeAggregate()
    local now = core.getSimulationTime()
    local bestThreat = nil
    local bestDebug = nil
    local bestEyePulse = nil
    local bestEyeOpenness = 0.0
    local bestEyeReason = 'hidden'

    for key, pulse in pairs(pulses) do
        if not pulse.expiresAt or pulse.expiresAt <= now then
            pulses[key] = nil
        else
            local level = number(pulse.stateLevel, 0.0)
            if level > STATE.UNAWARE then
                if not bestThreat
                    or level > number(bestThreat.stateLevel, 0.0)
                    or (level == number(bestThreat.stateLevel, 0.0)
                        and number(pulse.score, 0.0) > number(bestThreat.score, 0.0))
                then
                    bestThreat = pulse
                end
            elseif pulse.debugObserver == true then
                bestDebug = pulse
            end

            local eyeOpen, eyeReason = eyeOpennessForPulse(pulse)
            if eyeOpen > bestEyeOpenness then
                bestEyeOpenness = eyeOpen
                bestEyePulse = pulse
                bestEyeReason = eyeReason
            end
        end
    end

    local best = bestThreat or bestDebug
    if best then
        aggregate = best
        aggregate.state = STATE_NAME[number(best.stateLevel, 0)] or tostring(best.state or 'UNAWARE')
    else
        clearAggregate()
    end

    if bestEyePulse then
        awarenessAggregate = {
            openness = bestEyeOpenness,
            reason = bestEyeReason,
            sourceId = bestEyePulse.sourceId,
            sourceRecordId = bestEyePulse.sourceRecordId,
            sourceName = bestEyePulse.sourceName,
            visualContact = bestEyePulse.awarenessVisualContact == true,
            score = number(bestEyePulse.awarenessScore, bestEyePulse.score or 0.0),
        }
    else
        clearAwarenessAggregate()
    end

    if cfg.debugLogging==true and (awarenessAggregate.reason~=lastLoggedEyeReason
        or awarenessAggregate.sourceId~=lastLoggedEyeSource) then
        lastLoggedEyeReason=awarenessAggregate.reason;lastLoggedEyeSource=awarenessAggregate.sourceId
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:SneakEye] AWARENESS | reason=%s | openness=%.2f | source=%s',
            awarenessAggregate.reason,awarenessAggregate.openness,tostring(awarenessAggregate.sourceId or '-'))) end
    end

    if cfg.debugLogging == true and aggregate.stateLevel ~= lastLoggedState then
        lastLoggedState = aggregate.stateLevel
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:Threat] PLAYER -> %s | inCombat=%s engineCombat=%s score=%.1f source=%s [%s]',
            aggregate.state, tostring(isInCombat()), tostring(isEngineCombat()),
            number(aggregate.score, 0.0), tostring(aggregate.sourceName or '<none>'),
            tostring(aggregate.sourceRecordId or '-')
        )) end
    end
end

local function onThreatPulse(data)
    if type(data) ~= 'table' then return end
    local sourceId = tostring(data.sourceId or '')
    if sourceId == '' then return end
    if number(data.ttl,cfg.pulseTtlSeconds)<=0 then pulses[sourceId]=nil;return end

    local stateLevel = math.floor(number(data.stateLevel, STATE.UNAWARE))
    -- v0.96v: neutral observers may remain Threat-UNAWARE while still carrying
    -- perception confidence for the Sneak Eye. Keep those pulses until their
    -- Awareness also decays to zero. Audible/active resident-search cues are kept
    -- for eye presentation only. The debug observer is retained as before.
    local hasAwareness = number(data.awarenessScore, 0.0) > 0.01
        or data.awarenessVisualContact == true
        or hasAudibleEvidence(data)
        or data.propertyAttention=='heard' or data.propertyAttention=='searching'
    if stateLevel <= STATE.UNAWARE
        and not hasAwareness
        and not (cfg.debugHud == true and data.debugObserver == true)
    then
        pulses[sourceId] = nil
        return
    end

    local ttl = math.max(0.10, number(data.ttl, number(cfg.pulseTtlSeconds, 0.90)))
    local pulse = {}
    for key, value in pairs(data) do pulse[key] = value end
    pulse.stateLevel = stateLevel
    pulse.expiresAt = core.getSimulationTime() + ttl
    pulses[sourceId] = pulse
end

local function onTestMessage(data)
    if cfg.debugHud ~= true then return end
    local text = type(data) == 'table' and data.text or data
    if text and tostring(text) ~= '' then
        ui.showMessage(tostring(text))
    end
end

local function onSneakAttackMessage(data)
    local scfg = cfg.sneakAttackAuthority or {}
    if scfg.showMessage == false or type(data) ~= 'table' then return end
    local mult = math.max(1.0, number(data.multiplier, 1.0))
    local ap = math.max(0.0, number(data.armorPenetrationPercent, 0.0))
    local multText = string.format('%.2f', mult)
    if ap > 0.0 then
        ui.showMessage(l10n('SneakAttackMessageAP', {
            multiplier = multText,
            penetration = math.floor(ap + 0.5),
        }))
    else
        ui.showMessage(l10n('SneakAttackMessage', { multiplier = multText }))
    end
end

local function getAwareness()
    return {
        openness = awarenessAggregate.openness,
        reason = awarenessAggregate.reason,
        sourceId = awarenessAggregate.sourceId,
        sourceRecordId = awarenessAggregate.sourceRecordId,
        sourceName = awarenessAggregate.sourceName,
        visualContact = awarenessAggregate.visualContact == true,
        score = awarenessAggregate.score,
    }
end


local function observerKey(source)
    if source == nil then return '' end
    if type(source) == 'table' or type(source) == 'userdata' then
        local ok, id = pcall(function() return source.id end)
        if ok and id ~= nil then return tostring(id) end
    end
    return tostring(source)
end

local function getObserverState(source)
    local key = observerKey(source)
    if key == '' then return nil end
    local pulse = pulses[key]
    if not pulse then return nil end
    local now = core.getSimulationTime()
    if pulse.expiresAt and pulse.expiresAt <= now then
        pulses[key] = nil
        return nil
    end
    return {
        sourceId = key,
        sourceRecordId = pulse.sourceRecordId,
        sourceName = pulse.sourceName,
        state = pulse.state,
        stateLevel = number(pulse.stateLevel, STATE.UNAWARE),
        engineCombat = pulse.engineCombat == true,
        awarenessScore = number(pulse.awarenessScore, pulse.score or 0.0),
        visualContact = pulse.awarenessVisualContact == true or pulse.visualContact == true,
        detected = pulse.awarenessDetected == true,
        distance = pulse.distance,
        lineOfSight = pulse.lineOfSight == true,
        inFront = pulse.inFront == true,
    }
end

local function isDetectedBy(source)
    local state = getObserverState(source)
    return state ~= nil and state.detected == true
end

local function getState()
    return {
        state = aggregate.state,
        stateLevel = aggregate.stateLevel,
        score = aggregate.score,
        sourceId = aggregate.sourceId,
        sourceRecordId = aggregate.sourceRecordId,
        sourceName = aggregate.sourceName,
        engineCombat = aggregate.engineCombat == true,
        isDetected = isDetected(),
        behavior = aggregate.behavior,
        responseProfile = aggregate.responseProfile or aggregate.behavior,
        warningElapsed = aggregate.warningElapsed,
        warningGrace = aggregate.warningGrace,
        isThreatened = isThreatened(),
        isInCombat = isInCombat(),
    }
end

local function onUpdate(dt)
    if cfg.enabled == false then
        destroyDebug()
        return
    end

    recomputeAggregate()

    debugElapsed = debugElapsed + number(dt, 0.0)
    if debugElapsed >= number(cfg.debugHudRefreshSeconds, 0.10) then
        debugElapsed = 0.0
        updateDebug()
    end
end

local function reset()
    pulses = {}
    clearAggregate()
    clearAwarenessAggregate()
    debugElapsed = 0.0
    lastLoggedState = nil
    lastLoggedEyeReason=nil;lastLoggedEyeSource=nil
end

return {
    interfaceName = 'RequiemThreat',
    interface = {
        STATE = STATE,
        getState = getState,
        getAwareness = getAwareness,
        isThreatened = isThreatened,
        isInCombat = isInCombat,
        isDetected = isDetected,
        isEngineCombat = isEngineCombat,
        getObserverState = getObserverState,
        isDetectedBy = isDetectedBy,
    },
    engineHandlers = {
        onUpdate = onUpdate,
        onLoad = reset,
    },
    eventHandlers = {
        [EVENT_PULSE] = onThreatPulse,
        [EVENT_TEST_MESSAGE] = onTestMessage,
        [EVENT_SNEAK_ATTACK_MESSAGE] = onSneakAttackMessage,
    },
}
