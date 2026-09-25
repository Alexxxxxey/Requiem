-- Morrowind Requiem v0.96z24
-- Custom stealth / threat + perception observer prototype.
-- NPC + CREATURE local script.
--
-- v0.96x keeps perception channels separate. Effective Sneak / Stealth ranks
-- scale VISUAL confidence only. Hearing is governed only by emitted Movement
-- Noise (movement mode, worn armor and explicit Muffle effects). Sound also has
-- short suspicion memory so stop-start movement cannot instantly erase a cue.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local nearby = require('openmw.nearby')
local util = require('openmw.util')
local I = require('openmw.interfaces')
local balance = require('scripts.Requiem.balance_config')
local stealthNoise = require('scripts.Requiem.stealth_noise')

local Actor = types.Actor
local NPC = types.NPC
local Creature = types.Creature
local Player = types.Player
local AI = I.AI
local cfg = balance.stealthPrototype or {}

local EVENT_PULSE = 'Requiem_ThreatPulse'
local EVENT_DEBUG_HOSTILE = 'Requiem_ThreatDebugHostile'
local EVENT_TEST_MESSAGE = 'Requiem_ThreatTestMessage'
local EVENT_GROUP_ALERT = 'Requiem_StealthGroupAlert'
local EVENT_GROUP_BROADCAST = 'Requiem_StealthGroupBroadcast'

local STATE = {
    UNAWARE = 0,
    SUSPICIOUS = 1,
    SEARCHING = 2,
    WARNING = 3,
    DETECTED = 3, -- compatibility alias for first prototype consumers
    COMBAT = 4,
}

local STATE_NAME = {
    [STATE.UNAWARE] = 'UNAWARE',
    [STATE.SUSPICIOUS] = 'SUSPICIOUS',
    [STATE.SEARCHING] = 'SEARCHING',
    [STATE.WARNING] = 'WARNING',
    [STATE.COMBAT] = 'COMBAT',
}

-- v0.96z5+: perception state and hostility response are separate concepts.
-- WARNING is now only one possible response to confirmed detection; ordinary
-- hostile humanoids can attack immediately while territorial creatures may
-- still use the stand-off behavior.
local RESPONSE_PROFILE = {
    ATTACK_ON_CONFIRM = 'attack_on_confirm',
    WARNING = 'warning',
    TERRITORIAL = 'territorial',
}

local detectionScore = 0.0
-- Awareness is perception-only and is also tracked for neutral NPC witnesses.
-- It never makes a neutral observer hostile; the player-side Sneak Eye consumes it.
local awarenessScore = 0.0
local currentState = STATE.UNAWARE
local pollElapsed = 0.0
local pulseElapsed = 0.0
local debugForceHostile = false
local lastLoggedState = nil
local lastSentState = nil
local deadClearSent = false
local requiemCombatStarted = false
-- v0.96z6 hearing-owned Combat tracking. Kept as one mutable table so the
-- large observer update closure does not consume additional LuaJIT upvalues.
local hearingCombat = { active = false, silentElapsed = 0.0 }
local lastThreatStanceState = nil
local debugOriginalFight = nil
local responseProfileOverride = nil
local requiemSummonOwnerId = nil -- Requiem-owned summons never treat their summoner as a stealth/threat target.
local warningElapsed = 0.0
local warningEntryDistance = nil
local warningLastDistance = nil
local warningPoseActive = false
local warningManualControlActive = false
local postWarningSheatheControlActive = false
local postWarningSheatheRemaining = 0.0
local provokedByPlayer = false
local warningRetreatedLatch = false
local warningRetreatLatchLastDistance = nil
local warningFirstLineSent = false
local warningFinalLineSent = false

-- v0.96z24 SEARCHING state. Requiem temporarily owns local movement/facing while
-- investigating a last-known point, then re-enables the actor AI so its previous
-- vanilla package stack resumes. No Travel/Pursue package is injected for world NPCs.
local lastKnownPosition = nil
local lastKnownSource = 'none' -- none | visual | sound
local lastNoiseTravelRefreshTime = -1000000.0
local searchingActive = false
local searchPhase = 'none' -- none | travel | inspect
local searchElapsed = 0.0
local searchPhaseElapsed = 0.0
local searchManualControlActive = false
local debugFixtureLockActive = false
local searchLookElapsed = 0.0
local searchLookLastOffset = 0.0
local visualContactLastPoll = false
local lastVisualConfidence = 0.0

-- v0.96z24 sound/group reaction: SUSPICIOUS is a short visible investigation
-- phase. The observer first turns toward the latest clue position. If
-- that turn reveals the player, vision confirms WARNING immediately; otherwise
-- the actor commits to SEARCHING and checks the sound source.
local suspiciousInvestigateActive = false
local suspiciousInvestigateElapsed = 0.0
local suspiciousManualControlActive = false

-- v0.96z24 nearby hostile NPCs can receive a one-hop shared clue. The relay
-- never grants Combat and never contains the player's live position after send.
local pendingGroupAlert = nil
local lastGroupAlertBroadcastTime = -1000000.0

-- v0.96x auditory suspicion memory. A recent heard cue can temporarily keep a
-- hostile observer suspicious even after the player stops. Very close, clearly
-- audible footsteps can commit directly to SEARCHING without any visual contact.
local soundMemoryAge = math.huge
local soundMemoryHoldSeconds = 0.0
local soundMemoryFloor = 0.0
local soundMemoryLastDistance = math.huge
local playerStealthProfile = {
    version = 1,
    sneaking = false,
    baseSkill = 0.0,
    effectiveSkill = 0.0,
    visualDetectionMultiplier = 1.0,
    invisibilityActive = false,
    invisibilityMagnitude = 0.0,
    invisibilitySource = 'none',
    invisibilityCombatCompatible = false,
    nativeMagicalHidden = false,
    hearingDetectionMultiplier = 1.0,
    emittedNoiseMultiplier = 1.0,
    heavyArmorWorn = false,
}

local function requestPlayerStealthProfile()
    pcall(core.sendGlobalEvent, 'RequiemPlayerStealthProfileRequest', { actor = self })
end

local function onPlayerStealthProfile(data)
    if type(data) ~= 'table' or tonumber(data.version) ~= 1 then return end
    playerStealthProfile = data
end


-- Forward declarations used by search/warning helpers defined before the
-- warning/combat control functions below.
local releasePostWarningSheatheControl
local startRequiemCombat

local function number(value, fallback)
    value = tonumber(value)
    if value == nil then return fallback or 0.0 end
    return value
end

local function clamp(value, low, high)
    return math.max(low, math.min(high, value))
end

local function clearSoundMemory()
    soundMemoryAge = math.huge
    soundMemoryHoldSeconds = 0.0
    soundMemoryFloor = 0.0
    soundMemoryLastDistance = math.huge
end

local function refreshSoundMemory(distance, noiseRate)
    if noiseRate <= 0.0 then return end
    local maxNoiseDistance = math.max(1.0, number(cfg.maxNoiseDistance, 1800.0))
    local proximity = clamp(1.0 - distance / maxNoiseDistance, 0.0, 1.0)
    local minHold = math.max(0.0, number(cfg.noiseSuspicionMemoryMinSeconds, 1.5))
    local maxHold = math.max(minHold, number(cfg.noiseSuspicionMemoryMaxSeconds, 5.0))
    soundMemoryAge = 0.0
    soundMemoryHoldSeconds = minHold + (maxHold - minHold) * proximity
    soundMemoryLastDistance = distance
end

local function atan2(y, x)
    if math.atan2 then return math.atan2(y, x) end
    if x > 0 then return math.atan(y / x) end
    if x < 0 and y >= 0 then return math.atan(y / x) + math.pi end
    if x < 0 and y < 0 then return math.atan(y / x) - math.pi end
    if x == 0 and y > 0 then return math.pi * 0.5 end
    if x == 0 and y < 0 then return -math.pi * 0.5 end
    return 0.0
end

local function objectValid(object)
    if not object then return false end
    local ok, valid = pcall(object.isValid, object)
    return ok and valid == true
end

local function actorName()
    local ok, record
    if NPC.objectIsInstance(self) then
        ok, record = pcall(NPC.record, self)
    elseif Creature.objectIsInstance(self) then
        ok, record = pcall(Creature.record, self)
    end
    if ok and record and record.name and record.name ~= '' then
        return tostring(record.name)
    end
    return tostring(self.recordId or 'actor')
end

local function normalizeResponseProfile(value)
    if value == nil then return nil end
    local normalized = string.lower(tostring(value))
    normalized = string.gsub(normalized, '%s+', '_')
    normalized = string.gsub(normalized, '%-', '_')

    if normalized == RESPONSE_PROFILE.ATTACK_ON_CONFIRM
        or normalized == 'attack'
        or normalized == 'attack_on_sight'
        or normalized == 'hostile'
    then
        return RESPONSE_PROFILE.ATTACK_ON_CONFIRM
    end
    -- Legacy behavior='aggressive' meant the timed warning profile. Preserve
    -- that mapping so old test events/configs do not silently change meaning.
    if normalized == RESPONSE_PROFILE.WARNING or normalized == 'aggressive' then
        return RESPONSE_PROFILE.WARNING
    end
    if normalized == RESPONSE_PROFILE.TERRITORIAL then
        return RESPONSE_PROFILE.TERRITORIAL
    end
    return nil
end

local function resolveResponseProfile()
    local explicit = normalizeResponseProfile(responseProfileOverride)
    if explicit then return explicit end

    if NPC.objectIsInstance(self) then
        return normalizeResponseProfile(cfg.defaultHostileNpcResponseProfile)
            or RESPONSE_PROFILE.ATTACK_ON_CONFIRM
    end
    if Creature.objectIsInstance(self) then
        return normalizeResponseProfile(cfg.defaultHostileCreatureResponseProfile)
            or RESPONSE_PROFILE.TERRITORIAL
    end
    return RESPONSE_PROFILE.ATTACK_ON_CONFIRM
end


local function forceLocalTestFight()
    if not debugForceHostile then return end
    local ok, err = pcall(function()
        local stat = Actor.stats.ai.fight(self)
        if debugOriginalFight == nil then
            debugOriginalFight = number(stat.modified, number(stat.base, 0.0))
        end
        stat.base = number(((cfg.testBootstrap or {}).testFight), 0.0)

        -- The disposable test actor must not fire a normal Morrowind greeting
        -- before Requiem has demonstrated WARNING/COMBAT.  Keep this confined
        -- to debugForceHostile; world NPC Hello values are untouched.
        local hello = Actor.stats.ai.hello(self)
        hello.base = 0
    end)
    if cfg.debugLogging == true then
        if ok then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:ThreatObserver] local test Fight forced to %.1f + Hello=0 for %s [%s]',
                number(((cfg.testBootstrap or {}).testFight), 0.0), actorName(), tostring(self.recordId or '')
            )) end
        else
            if requiemDebugEnabled() then print('[Requiem:ThreatObserver] WARNING: local test Fight override failed: ' .. tostring(err)) end
        end
    end
end

local function sendClearPulse(player, reason)
    if not player or not objectValid(player) then return end
    player:sendEvent(EVENT_PULSE, {
        sourceId = tostring(self.id),
        sourceRecordId = tostring(self.recordId or ''),
        sourceName = actorName(),
        state = STATE_NAME[STATE.UNAWARE],
        stateLevel = STATE.UNAWARE,
        score = 0.0,
        awarenessScore = 0.0,
        awarenessVisualContact = false,
        awarenessDetected = false,
        engineCombat = false,
        hostileCandidate = false,
        topFactor = reason or 'cleared',
        ttl = 0.0,
    })
end

local function findPlayer()
    for _, actor in pairs(nearby.actors) do
        if actor and actor.type == Player and objectValid(actor) then
            return actor
        end
    end
    return nil
end

local function sameSpace(player)
    if not self.cell or not player or not player.cell then return false end
    local ok, result = pcall(self.cell.isInSameSpace, self.cell, player)
    return ok and result == true
end

local function distanceTo(player)
    if not sameSpace(player) then return math.huge end
    return (player.position - self.position):length()
end

local function playerFovFactor(player)
    local arcDegrees = number(cfg.visualArcDegrees, 150.0)
    local edgeMultiplier = number(cfg.visualEdgeMultiplier, 0.60)
    local centerMultiplier = number(cfg.visualCenterMultiplier, 1.70)

    local ok, relative = pcall(function()
        return self.rotation:inverse() * (player.position - self.position)
    end)
    if not ok or not relative then
        return true, centerMultiplier
    end

    local horizontalSq = relative.x * relative.x + relative.y * relative.y
    if horizontalSq <= 0.0001 then
        return true, centerMultiplier
    end

    local horizontal = math.sqrt(horizontalSq)
    local forwardCos = relative.y / horizontal
    if arcDegrees < 360.0 then
        if relative.y <= 0.0 then return false, 0.0 end
        local half = math.rad(clamp(arcDegrees, 1.0, 360.0) * 0.5)
        local cosHalf = math.cos(half)
        if forwardCos < cosHalf then return false, 0.0 end

        -- 0 at cone edge, 1 straight ahead. Interpolate the configured
        -- multipliers rather than using a binary full-strength cone.
        local centeredness = clamp((forwardCos - cosHalf) / math.max(0.0001, 1.0 - cosHalf), 0.0, 1.0)
        return true, edgeMultiplier + (centerMultiplier - edgeMultiplier) * centeredness
    end

    -- 360 degree debug cones still keep directionality: rear vision is weak.
    local centeredness = clamp((forwardCos + 1.0) * 0.5, 0.0, 1.0)
    return true, edgeMultiplier + (centerMultiplier - edgeMultiplier) * centeredness
end

local function observerEyeHeight()
    if NPC.objectIsInstance(self) then
        return number(cfg.npcObserverEyeHeight, number(cfg.observerEyeHeight, 120.0))
    end
    return number(cfg.creatureObserverEyeHeight, number(cfg.observerEyeHeight, 70.0))
end

local function clearWorldRay(from, to)
    -- Actors are intentionally excluded here. For awareness we care whether
    -- world geometry blocks the view; a passer-by should not make the player
    -- mathematically invisible for a full polling interval.
    local collisionType = nearby.COLLISION_TYPE.World
        + nearby.COLLISION_TYPE.Door
        + nearby.COLLISION_TYPE.HeightMap
    local ok, result = pcall(nearby.castRay, from, to, {
        ignore = self,
        collisionType = collisionType,
    })
    return ok and result and result.hit == false
end

local function hasLineOfSight(player)
    local observerEye = self.position + util.vector3(0, 0, observerEyeHeight())
    local primaryAim = player.position + util.vector3(0, 0, number(cfg.playerAimHeight, 105.0))
    if clearWorldRay(observerEye, primaryAim) then
        return true
    end

    -- Uneven Morrowind terrain can graze a single torso/head ray even when the
    -- actor is visually exposed. One lower upper-torso ray avoids that false
    -- negative without seeing through actual world geometry.
    local secondaryAim = player.position + util.vector3(0, 0, number(cfg.playerAimSecondaryHeight, 75.0))
    return clearWorldRay(observerEye, secondaryAim)
end

local function exteriorVisibilityFactor()
    local gameSeconds = core.getGameTime()
    local hour = (gameSeconds / 3600.0) % 24.0
    local night = number(cfg.nightVisibilityMultiplier, 0.45)

    -- Full daylight 07:00-19:00, full night 21:00-05:00, with simple
    -- dawn/dusk interpolation. This is deliberately a v0.96a heuristic; true
    -- scene illumination / local light sources are a later stealth pass.
    if hour >= 7.0 and hour < 19.0 then
        return 1.0
    elseif hour >= 21.0 or hour < 5.0 then
        return night
    elseif hour >= 5.0 and hour < 7.0 then
        return night + (1.0 - night) * ((hour - 5.0) / 2.0)
    else
        return 1.0 - (1.0 - night) * ((hour - 19.0) / 2.0)
    end
end

local function darknessVisibilityFactor(player)
    local cell = player and player.cell or self.cell
    if not cell then return 1.0 end
    if cell.isExterior or cell.isQuasiExterior then
        return exteriorVisibilityFactor()
    end
    return number(cfg.interiorVisibilityMultiplier, 0.70)
end

local function playerLightingVisibilityFactor(player)
    if cfg.lightingEnabled ~= false then
        local shared = tonumber(playerStealthProfile.lightingVisibilityMultiplier)
        if shared ~= nil then
            return clamp(shared, 0.0, math.max(1.0, number(cfg.lightingMaximumVisibility, 1.10)))
        end
    end
    -- Compatibility fallback for old snapshots / disabled lighting prototype.
    return darknessVisibilityFactor(player)
end

local function movementNoiseProfile(player)
    return stealthNoise.movementProfile(player, cfg, playerStealthProfile.movementNoiseMode)
end

local function playerNoiseProfile(player)
    return stealthNoise.baseNoiseProfile(player, cfg, playerStealthProfile)
end

local function soundOcclusionFactor(player)
    local from = self.position + util.vector3(0, 0, observerEyeHeight() * 0.85)
    local to = player.position + util.vector3(0, 0, number(cfg.noisePlayerSourceHeight, 55.0))
    if clearWorldRay(from, to) then return 1.0, false end
    return clamp(number(cfg.noiseBlockedMultiplier, 0.55), 0.0, 1.0), true
end

local function fightValue()
    local ok, stat = pcall(Actor.stats.ai.fight, self)
    if not ok or not stat then return 0.0 end
    return number(stat.modified, number(stat.base, 0.0))
end

local function combatTargetsPlayer(player)
    if not AI or not player then return false end

    if AI.getTargets then
        local ok, targets = pcall(AI.getTargets, 'Combat')
        if ok and type(targets) == 'table' then
            for _, target in pairs(targets) do
                if objectValid(target) and target.id == player.id then
                    return true
                end
            end
        end
    end

    if AI.getActiveTarget then
        local ok, target = pcall(AI.getActiveTarget, 'Combat')
        if ok and objectValid(target) and target.id == player.id then
            return true
        end
    end

    if AI.getActivePackage then
        local ok, package = pcall(AI.getActivePackage)
        if ok and package
            and string.lower(tostring(package.type or '')) == 'combat'
            and objectValid(package.target)
            and package.target.id == player.id
        then
            return true
        end
    end

    return false
end



local function distanceBetween(a, b)
    if not a or not b then return math.huge end
    return (a - b):length()
end

local function acquireDebugFixtureLock()
    if debugFixtureLockActive or not debugForceHostile then return end
    if ((cfg.testBootstrap or {}).freezeUntilReaction) == false then return end

    local ok, err = pcall(function()
        self:enableAI(false)
        if self.controls then
            self.controls.movement = 0.0
            self.controls.sideMovement = 0.0
            self.controls.yawChange = 0.0
            self.controls.run = false
            self.controls.jump = false
        end
    end)
    debugFixtureLockActive = ok
    if cfg.debugLogging == true then
        if ok then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:ThreatObserver] %s [%s] TEST FIXTURE LOCK ON | fixed position/facing until SEARCHING/WARNING/COMBAT',
                actorName(), tostring(self.recordId or '')
            )) end
        else
            if requiemDebugEnabled() then print('[Requiem:ThreatObserver] WARNING: failed to lock debug test fixture: ' .. tostring(err)) end
        end
    end
end

local function releaseDebugFixtureLock(reason)
    if not debugFixtureLockActive then return end
    if self.controls then
        self.controls.movement = 0.0
        self.controls.sideMovement = 0.0
        self.controls.yawChange = 0.0
        self.controls.run = false
        self.controls.jump = false
    end
    if not searchManualControlActive and not suspiciousManualControlActive and not warningManualControlActive then
        pcall(self.enableAI, self, true)
    end
    debugFixtureLockActive = false
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:ThreatObserver] %s [%s] TEST FIXTURE LOCK OFF | reason=%s',
            actorName(), tostring(self.recordId or ''), tostring(reason or 'reaction')
        )) end
    end
end

local function syncDebugFixtureLock(stateLevel)
    if not debugForceHostile or ((cfg.testBootstrap or {}).freezeUntilReaction) == false then
        releaseDebugFixtureLock('disabled')
        return
    end
    if number(stateLevel, STATE.UNAWARE) >= STATE.SEARCHING then
        releaseDebugFixtureLock(STATE_NAME[stateLevel] or 'reaction')
    else
        acquireDebugFixtureLock()
    end
end

local function releaseSuspiciousManualControl()
    if not suspiciousManualControlActive then return end
    if self.controls then
        self.controls.movement = 0.0
        self.controls.sideMovement = 0.0
        self.controls.yawChange = 0.0
        self.controls.run = false
        self.controls.jump = false
    end
    -- The dedicated debug fixture may still own AI while UNAWARE/SUSPICIOUS.
    if not debugFixtureLockActive then pcall(self.enableAI, self, true) end
    suspiciousManualControlActive = false
end

local function acquireSuspiciousManualControl()
    if suspiciousManualControlActive then return true end
    if debugFixtureLockActive then
        suspiciousManualControlActive = true
        return true
    end
    local ok = pcall(function()
        self:enableAI(false)
        self.controls.movement = 0.0
        self.controls.sideMovement = 0.0
        self.controls.yawChange = 0.0
        self.controls.run = false
        self.controls.jump = false
    end)
    suspiciousManualControlActive = ok
    return ok
end

local function resetSuspiciousInvestigation()
    suspiciousInvestigateActive = false
    suspiciousInvestigateElapsed = 0.0
    releaseSuspiciousManualControl()
end

local function beginSuspiciousInvestigation()
    if suspiciousInvestigateActive or not lastKnownPosition
        or (lastKnownSource ~= 'sound' and lastKnownSource ~= 'group') then return false end
    suspiciousInvestigateActive = true
    suspiciousInvestigateElapsed = 0.0
    if debugForceHostile then acquireDebugFixtureLock() end
    acquireSuspiciousManualControl()
    pcall(Actor.setStance, self, Actor.STANCE.Nothing)
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:ThreatObserver] %s [%s] SUSPICIOUS INVESTIGATE -> TURN TO %s | lastKnown=(%.0f, %.0f, %.0f)',
            actorName(), tostring(self.recordId or ''), tostring(lastKnownSource),
            lastKnownPosition.x, lastKnownPosition.y, lastKnownPosition.z
        )) end
    end
    return true
end

local function suspiciousTurnAngle()
    if not lastKnownPosition then return nil end
    local ok, relative = pcall(function()
        return self.rotation:inverse() * (lastKnownPosition - self.position)
    end)
    if not ok or not relative then return nil end
    if relative.x * relative.x + relative.y * relative.y < 1.0 then return 0.0 end
    return atan2(relative.x, relative.y)
end

local function updateSuspiciousTurn(dt)
    if not suspiciousInvestigateActive or not suspiciousManualControlActive then return end
    if not self.controls or not lastKnownPosition then return end

    self.controls.movement = 0.0
    self.controls.sideMovement = 0.0
    self.controls.run = false
    self.controls.jump = false

    suspiciousInvestigateElapsed = suspiciousInvestigateElapsed + math.max(0.0, number(dt, 0.0))
    local angle = suspiciousTurnAngle()
    if angle == nil then
        self.controls.yawChange = 0.0
        return
    end
    local turnRate = math.rad(math.max(1.0, number(cfg.suspiciousTurnDegreesPerSecond, 240.0)))
    local maxStep = turnRate * math.max(0.0, number(dt, 0.0))
    self.controls.yawChange = clamp(angle, -maxStep, maxStep)
end

local function suspiciousInvestigationReady()
    if not suspiciousInvestigateActive then return false end
    local elapsed = suspiciousInvestigateElapsed
    local minSeconds = math.max(0.0, number(cfg.suspiciousTurnMinSeconds, 0.35))
    local maxSeconds = math.max(minSeconds, number(cfg.suspiciousTurnMaxSeconds, 1.20))
    if elapsed >= maxSeconds then return true end
    if elapsed < minSeconds then return false end
    local angle = suspiciousTurnAngle()
    if angle == nil then return false end
    local tolerance = math.rad(math.max(0.5, number(cfg.suspiciousTurnAlignmentDegrees, 8.0)))
    return math.abs(angle) <= tolerance
end

local function suspiciousInvestigationIsActive()
    return suspiciousInvestigateActive == true
end

local function releaseSearchManualControl()
    if not searchManualControlActive then return end
    if self.controls then
        self.controls.movement = 0.0
        self.controls.sideMovement = 0.0
        self.controls.yawChange = 0.0
        self.controls.run = false
        self.controls.jump = false
    end
    pcall(self.enableAI, self, true)
    searchManualControlActive = false
    searchLookElapsed = 0.0
    searchLookLastOffset = 0.0
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format('[Requiem:ThreatObserver] %s [%s] SEARCH CONTROL OFF',
            actorName(), tostring(self.recordId or ''))) end
    end
end

local function removeSearchTravel()
    if not debugForceHostile or not AI or not AI.removePackages then return end
    pcall(AI.removePackages, 'Travel')
end

local function removeLegacySearchPursue()
    -- v0.96o could leave a Pursue package behind on a save made during the
    -- prototype chase. v0.96p never starts Pursue, but cleans it up defensively.
    if not debugForceHostile or not AI or not AI.removePackages then return end
    pcall(AI.removePackages, 'Pursue')
end

local function removeSearchPackages()
    removeLegacySearchPursue()
    removeSearchTravel()
end

local function resetSearchState(clearLastKnown)
    resetSuspiciousInvestigation()
    releaseSearchManualControl()
    removeSearchPackages()
    searchingActive = false
    searchPhase = 'none'
    searchElapsed = 0.0
    searchPhaseElapsed = 0.0
    searchLookElapsed = 0.0
    searchLookLastOffset = 0.0
    if clearLastKnown ~= false then
        lastKnownPosition = nil
        lastKnownSource = 'none'
    end
end

local function acquireSearchManualControl()
    if searchManualControlActive then return end
    local ok, err = pcall(function()
        self:enableAI(false)
        self.controls.movement = 0.0
        self.controls.sideMovement = 0.0
        self.controls.yawChange = 0.0
        self.controls.run = false
        self.controls.jump = false
    end)
    searchManualControlActive = ok
    if cfg.debugLogging == true then
        if ok then
            if requiemDebugEnabled() then print(string.format('[Requiem:ThreatObserver] %s [%s] SEARCH CONTROL ON',
                actorName(), tostring(self.recordId or ''))) end
        else
            if requiemDebugEnabled() then print('[Requiem:ThreatObserver] WARNING: failed to take SEARCH look controls: ' .. tostring(err)) end
        end
    end
end

local function beginSearchInspect(reason)
    removeSearchPackages()
    searchPhase = 'inspect'
    searchPhaseElapsed = 0.0
    searchLookElapsed = 0.0
    searchLookLastOffset = 0.0
    acquireSearchManualControl()
    pcall(Actor.setStance, self, Actor.STANCE.Weapon)
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format('[Requiem:ThreatObserver] %s [%s] SEARCH -> INSPECT | reason=%s',
            actorName(), tostring(self.recordId or ''), tostring(reason or 'arrived'))) end
    end
end

local function startSearchTravel()
    removeLegacySearchPursue()
    if not lastKnownPosition then
        beginSearchInspect('travel-unavailable')
        return false
    end

    -- v0.96z11: native Travel AI owns its own stance and can sheathe the weapon
    -- immediately after Combat is dropped. SEARCHING is an alert state, so the
    -- debug search prototype owns locomotion locally while travelling to the
    -- last heard point. This keeps the weapon readied without repeatedly
    -- fighting the engine with Actor.setStance every observer tick.
    removeSearchTravel()
    acquireSearchManualControl()
    if not searchManualControlActive then
        beginSearchInspect('manual-travel-unavailable')
        return false
    end

    searchPhase = 'travel'
    searchPhaseElapsed = 0.0
    pcall(Actor.setStance, self, Actor.STANCE.Weapon)
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format('[Requiem:ThreatObserver] %s [%s] SEARCH MANUAL TRAVEL -> lastKnown=(%.0f, %.0f, %.0f) | stance=WEAPON owner=Requiem',
            actorName(), tostring(self.recordId or ''), lastKnownPosition.x, lastKnownPosition.y, lastKnownPosition.z)) end
    end
    return true
end

local function beginSearching()
    if searchingActive or not lastKnownPosition then return end
    resetSuspiciousInvestigation()
    searchingActive = true
    searchElapsed = 0.0
    searchPhaseElapsed = 0.0
    startSearchTravel()
end

local function snapshotPlayerPosition(player, source)
    if not player then return nil end
    lastKnownPosition = util.vector3(player.position.x, player.position.y, player.position.z)
    lastKnownSource = tostring(source or 'unknown')
    return lastKnownPosition
end

local function refreshSearchTravelFromSound(previousPosition)
    if not searchingActive or not lastKnownPosition then return end
    local moved = distanceBetween(previousPosition, lastKnownPosition)
    if moved < number(cfg.noiseSearchCueRefreshDistance, 180.0) then return end
    local now = core.getSimulationTime()
    if now - lastNoiseTravelRefreshTime < number(cfg.noiseSearchCueRefreshSeconds, 0.60) then return end
    lastNoiseTravelRefreshTime = now
    searchElapsed = 0.0 -- fresh sound evidence extends the investigation
    startSearchTravel()
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:ThreatObserver] %s [%s] HEARING CUE REFRESH -> Travel | moved=%.0f source=sound',
            actorName(), tostring(self.recordId or ''), moved
        )) end
    end
end

local function latchSearchOnLostVisual()
    if searchingActive or not lastKnownPosition then return false end
    local threshold = number(cfg.searchingThreshold, 40.0)
    if visualContactLastPoll ~= true or lastVisualConfidence < threshold then return false end

    -- Preserve enough confidence for SEARCHING before any no-contact decay is
    -- applied. This is an edge-trigger, not a permanent score floor.
    detectionScore = math.max(detectionScore, threshold + number(cfg.searchLatchScoreMargin, 2.0))
    beginSearching()
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:ThreatObserver] %s [%s] SEARCH LATCH | lost strong visual | lastConfidence=%.1f score=%.1f',
            actorName(), tostring(self.recordId or ''), lastVisualConfidence, detectionScore
        )) end
    end
    return searchingActive
end

local function finishSearching(reason)
    resetSearchState(true)
    detectionScore = math.min(detectionScore, number(cfg.searchingThreshold, 40.0) - 1.0)
    detectionScore = math.max(detectionScore, number(cfg.suspiciousThreshold, 15.0) + 1.0)
    currentState = STATE.SUSPICIOUS
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format('[Requiem:ThreatObserver] %s [%s] SEARCH END -> SUSPICIOUS | reason=%s',
            actorName(), tostring(self.recordId or ''), tostring(reason or 'gave-up'))) end
    end
end

local function updateSearchTravel(dt)
    if not searchManualControlActive or searchPhase ~= 'travel' or not self.controls or not lastKnownPosition then return end

    self.controls.sideMovement = 0.0
    self.controls.run = false
    self.controls.jump = false

    local ok, relative = pcall(function()
        return self.rotation:inverse() * (lastKnownPosition - self.position)
    end)
    if not ok or not relative then
        self.controls.movement = 0.0
        self.controls.yawChange = 0.0
        return
    end

    local horizontal2 = relative.x * relative.x + relative.y * relative.y
    if horizontal2 < 1.0 then
        self.controls.movement = 0.0
        self.controls.yawChange = 0.0
        return
    end

    local angle = atan2(relative.x, relative.y)
    local turnRate = math.rad(math.max(1.0, number(cfg.searchTravelTurnDegreesPerSecond, 240.0)))
    local maxStep = turnRate * math.max(0.0, number(dt, 0.0))
    self.controls.yawChange = clamp(angle, -maxStep, maxStep)
    self.controls.movement = math.max(0.0, math.cos(angle))
end

local function updateSearching(dt, player, visualContact, distance)
    if not searchingActive then beginSearching() end
    if not searchingActive then return 'search-no-last-known', math.huge end

    searchElapsed = searchElapsed + dt
    searchPhaseElapsed = searchPhaseElapsed + dt
    local lkpDistance = distanceBetween(self.position, lastKnownPosition)

    if searchElapsed >= number(cfg.searchGiveUpSeconds, 14.0) then
        finishSearching('timeout')
        return 'search-gave-up', lkpDistance
    end

    if searchPhase == 'travel' then
        updateSearchTravel(dt)
        if lkpDistance <= number(cfg.searchArrivalDistance, 140.0) then
            beginSearchInspect('arrived')
        elseif searchPhaseElapsed >= number(cfg.searchTravelTimeoutSeconds, 8.0) then
            beginSearchInspect('travel-timeout')
        end
    elseif searchPhase == 'inspect' then
        if searchPhaseElapsed >= number(cfg.searchInspectSeconds, 4.5) then
            finishSearching('inspection-complete')
            return 'search-gave-up', lkpDistance
        end
    end

    return searchPhase == 'inspect' and 'search-inspect' or 'search-travel', lkpDistance
end

local function updateSearchLook(dt)
    if not searchManualControlActive or searchPhase ~= 'inspect' or not self.controls then return end
    self.controls.movement = 0.0
    self.controls.sideMovement = 0.0
    self.controls.run = false
    self.controls.jump = false

    searchLookElapsed = searchLookElapsed + math.max(0.0, number(dt, 0.0))
    local amplitude = math.rad(number(cfg.searchLookSweepDegrees, 70.0))
    local period = math.max(0.5, number(cfg.searchLookSweepPeriodSeconds, 4.0))
    local offset = amplitude * math.sin((searchLookElapsed / period) * math.pi * 2.0)
    local delta = offset - searchLookLastOffset
    searchLookLastOffset = offset
    local maxStep = math.rad(number(cfg.searchLookTurnDegreesPerSecond, 240.0)) * math.max(0.0, number(dt, 0.0))
    self.controls.yawChange = clamp(delta, -maxStep, maxStep)
end

local function releaseWarningManualControl()
    if not warningManualControlActive then return end

    if self.controls then
        self.controls.movement = 0.0
        self.controls.sideMovement = 0.0
        self.controls.yawChange = 0.0
        self.controls.run = false
        self.controls.jump = false
    end

    pcall(self.enableAI, self, true)
    warningManualControlActive = false

    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:ThreatObserver] %s [%s] WARNING LOCAL CONTROL OFF',
            actorName(), tostring(self.recordId or '')
        )) end
    end
end

releasePostWarningSheatheControl = function()
    postWarningSheatheRemaining = 0.0
    if not postWarningSheatheControlActive then return end

    if self.controls then
        self.controls.movement = 0.0
        self.controls.sideMovement = 0.0
        self.controls.yawChange = 0.0
        self.controls.run = false
        self.controls.jump = false
    end

    pcall(Actor.setStance, self, Actor.STANCE.Nothing)
    pcall(self.enableAI, self, true)
    postWarningSheatheControlActive = false

    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:ThreatObserver] %s [%s] POST-WARNING SHEATHE HOLD OFF',
            actorName(), tostring(self.recordId or '')
        )) end
    end
end

local function beginPostWarningSheatheControl()
    if not debugForceHostile then
        pcall(Actor.setStance, self, Actor.STANCE.Nothing)
        return
    end

    releasePostWarningSheatheControl()
    local duration = math.max(0.0, number(cfg.warningPostRetreatSheatheSeconds, 0.90))
    if duration <= 0.0 then
        pcall(Actor.setStance, self, Actor.STANCE.Nothing)
        return
    end

    local ok, err = pcall(function()
        self:enableAI(false)
        if self.controls then
            self.controls.movement = 0.0
            self.controls.sideMovement = 0.0
            self.controls.yawChange = 0.0
            self.controls.run = false
            self.controls.jump = false
        end
        Actor.setStance(self, Actor.STANCE.Nothing)
    end)

    if ok then
        postWarningSheatheControlActive = true
        postWarningSheatheRemaining = duration
        if cfg.debugLogging == true then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:ThreatObserver] %s [%s] POST-WARNING SHEATHE HOLD ON | %.2fs',
                actorName(), tostring(self.recordId or ''), duration
            )) end
        end
    elseif cfg.debugLogging == true then
        if requiemDebugEnabled() then print('[Requiem:ThreatObserver] WARNING: failed to start post-warning sheathe hold: ' .. tostring(err)) end
    end
end

local function updatePostWarningSheatheControl(dt)
    if not postWarningSheatheControlActive then return end

    -- A renewed threat owns the actor immediately.
    if currentState >= STATE.SEARCHING then
        releasePostWarningSheatheControl()
        return
    end

    if self.controls then
        self.controls.movement = 0.0
        self.controls.sideMovement = 0.0
        self.controls.yawChange = 0.0
        self.controls.run = false
        self.controls.jump = false
    end
    pcall(Actor.setStance, self, Actor.STANCE.Nothing)

    postWarningSheatheRemaining = math.max(0.0, postWarningSheatheRemaining - number(dt, 0.0))
    if postWarningSheatheRemaining <= 0.0 then
        releasePostWarningSheatheControl()
    end
end

local function acquireWarningManualControl()
    if warningManualControlActive or not debugForceHostile then return end
    releasePostWarningSheatheControl()
    releaseSearchManualControl()
    removeSearchTravel()

    local ok, err = pcall(function()
        self:enableAI(false)
        self.controls.movement = 0.0
        self.controls.sideMovement = 0.0
        self.controls.yawChange = 0.0
        self.controls.run = false
        self.controls.jump = false
    end)

    warningManualControlActive = ok
    if cfg.debugLogging == true then
        if ok then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:ThreatObserver] %s [%s] WARNING LOCAL CONTROL ON',
                actorName(), tostring(self.recordId or '')
            )) end
        else
            if requiemDebugEnabled() then print('[Requiem:ThreatObserver] WARNING: failed to take local WARNING controls: ' .. tostring(err)) end
        end
    end
end

local function updateWarningFacing(player, dt)
    if not warningManualControlActive or not warningPoseActive then return end
    if not player or not objectValid(player) or not sameSpace(player) then return end
    if not self.controls then return end

    self.controls.movement = 0.0
    self.controls.sideMovement = 0.0
    self.controls.run = false
    self.controls.jump = false

    local ok, relative = pcall(function()
        return self.rotation:inverse() * (player.position - self.position)
    end)
    if not ok or not relative then
        self.controls.yawChange = 0.0
        return
    end

    if relative.x * relative.x + relative.y * relative.y < 1.0 then
        self.controls.yawChange = 0.0
        return
    end

    local angle = atan2(relative.x, relative.y)
    local turnRate = math.rad(math.max(1.0, number(cfg.warningTurnDegreesPerSecond, 240.0)))
    local maxStep = turnRate * math.max(0.0, number(dt, 0.0))
    self.controls.yawChange = clamp(angle, -maxStep, maxStep)
end


local function sendWarningLine(player, text, stage)
    if not player or not objectValid(player) then return end
    if not text or tostring(text) == '' then return end
    player:sendEvent(EVENT_TEST_MESSAGE, {
        text = string.format('%s: %s', actorName(), tostring(text)),
    })
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:ThreatObserver] %s [%s] WARNING LINE | stage=%s | text=%s',
            actorName(), tostring(self.recordId or ''), tostring(stage or 'warning'), tostring(text)
        )) end
    end
end


startRequiemCombat = function(player, reason)
    if not player or not objectValid(player) then return false end
    if requiemCombatStarted then
        if combatTargetsPlayer(player) then return true end
        -- A previous scripted package can disappear without our flag being
        -- cleared (notably native magical-hidden rejection). Allow a clean retry.
        requiemCombatStarted = false
    end
    if not AI or not AI.startPackage then return false end

    -- v0.96z2: an attack can provoke the fixed debug target before a normal
    -- awareness transition has had a chance to release the idle fixture lock.
    releaseDebugFixtureLock('combat')
    releaseWarningManualControl()
    releasePostWarningSheatheControl()
    -- Hearing-confirmed Invisibility combat needs the last heard point to
    -- survive package transition; ordinary visual/provoked combat clears it.
    local hearingReason = string.find(tostring(reason or ''), 'invisibility-hearing', 1, true) == 1
    resetSearchState(not hearingReason)

    local ok, err = pcall(AI.startPackage, {
        type = 'Combat',
        target = player,
        cancelOther = true,
    })
    if ok then
        requiemCombatStarted = true
        detectionScore = 100.0
        currentState = STATE.COMBAT
        if cfg.debugLogging == true then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:ThreatObserver] %s [%s] -> START COMBAT AI against player | reason=%s response=%s',
                actorName(), tostring(self.recordId or ''), tostring(reason or 'unspecified'), resolveResponseProfile()
            )) end
        end
        return true
    end

    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print('[Requiem:ThreatObserver] WARNING: failed to start Combat AI: ' .. tostring(err)) end
    end
    -- Warning/territorial profiles keep their stand-off if Combat package
    -- creation fails. attack_on_confirm stays free so the next poll can retry.
    if resolveResponseProfile() ~= RESPONSE_PROFILE.ATTACK_ON_CONFIRM then
        acquireWarningManualControl()
    end
    return false
end

local function syncThreatStance(engineCombat)
    if not debugForceHostile then return end

    -- v0.96z8: never fight the native Combat package over stance. Repeated
    -- Actor.setStance(Weapon) calls while Combat AI is active can restart the
    -- draw animation every observer poll, producing the visible draw/sheath
    -- loop and effectively stalling the actor. Native Combat owns stance here.
    if engineCombat == true or currentState == STATE.COMBAT then
        lastThreatStanceState = STATE.COMBAT
        return
    end

    local shouldReadyWeapon = currentState == STATE.SEARCHING
        or currentState == STATE.WARNING
    local desired = shouldReadyWeapon and Actor.STANCE.Weapon or Actor.STANCE.Nothing

    -- Search/Warning stance is only a one-shot request on state transition.
    -- Travel/idle AI may later choose another stance; do not spam setStance
    -- every poll because that can also restart animations.
    if lastThreatStanceState == currentState then return end
    lastThreatStanceState = currentState

    local okCurrent, current = pcall(Actor.getStance, self)
    if okCurrent and current == desired then return end

    local ok, err = pcall(Actor.setStance, self, desired)
    if cfg.debugLogging == true then
        if ok then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:ThreatObserver] %s [%s] THREAT STANCE ONCE -> %s | state=%s',
                actorName(), tostring(self.recordId or ''),
                shouldReadyWeapon and 'WEAPON' or 'NOTHING',
                tostring(STATE_NAME[currentState] or currentState)
            )) end
        else
            if requiemDebugEnabled() then print('[Requiem:ThreatObserver] WARNING: failed to synchronize threat stance: ' .. tostring(err)) end
        end
    end
end

local function resetWarningState()
    warningElapsed = 0.0
    warningEntryDistance = nil
    warningLastDistance = nil
    warningFirstLineSent = false
    warningFinalLineSent = false
    if warningPoseActive then
        warningPoseActive = false
    end
    releaseWarningManualControl()
end

local function warningGraceSeconds()
    local base = number(cfg.warningGraceSeconds, 6.0)
    local fight = number(debugOriginalFight, fightValue())
    local slope = number(cfg.warningGraceFightSlope, 0.05)
    local reduction = math.max(0.0, fight - number(cfg.minimumHostileFight, 80.0)) * slope
    return math.max(number(cfg.warningMinimumGraceSeconds, 2.5), base - reduction)
end

local function enterWarningPose(player)
    if warningPoseActive then return end
    warningPoseActive = true

    if debugForceHostile then
        acquireWarningManualControl()
        pcall(Actor.setStance, self, Actor.STANCE.Weapon)
    end

    if resolveResponseProfile() == RESPONSE_PROFILE.WARNING and not warningFirstLineSent then
        warningFirstLineSent = true
        sendWarningLine(player, cfg.warningAggressiveFirstLine or 'Я тебя предупреждаю. Уходи.', 'initial')
    end

    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:ThreatObserver] %s [%s] -> WARNING POSE | hold-position=true face-player=local-controls',
            actorName(), tostring(self.recordId or '')
        )) end
    end
end

local function updateWarning(player, distance, los, dt)
    local response = resolveResponseProfile()
    if response == RESPONSE_PROFILE.ATTACK_ON_CONFIRM then
        if startRequiemCombat(player, 'confirmed-detection') then
            return 'response-attack-on-confirm', 0.0, false
        end
        return 'response-attack-failed', 0.0, false
    end

    enterWarningPose(player)
    if warningEntryDistance == nil then warningEntryDistance = distance end

    local radialSpeed = 0.0
    if warningLastDistance ~= nil and dt > 0.0001 then
        radialSpeed = (distance - warningLastDistance) / dt
    end
    warningLastDistance = distance

    if not los then
        detectionScore = math.min(detectionScore, math.max(
            number(cfg.searchingThreshold, 40.0), number(cfg.warningThreshold, 75.0) - 1.0
        ))
        currentState = STATE.SEARCHING
        resetWarningState()
        return 'warning-lost-sight', radialSpeed, false
    end

    local attackDistance = number(cfg.warningAttackDistance, 450.0)
    if distance <= attackDistance then
        startRequiemCombat(player, 'too-close')
        return 'warning-too-close', radialSpeed, false
    end

    local retreatSpeed = number(cfg.warningRetreatMinUnitsPerSecond, 60.0)
    local retreating = radialSpeed >= retreatSpeed
    local releaseMargin = number(cfg.warningRetreatReleaseDistance, 350.0)
    local releaseDistance = number(warningEntryDistance, distance) + releaseMargin

    if distance >= releaseDistance then
        -- Skyrim-style warning success: if the player visibly obeys the warning
        -- and leaves the warning zone, the actor does not chase. SEARCHING is
        -- only for losing track of a target before this retreat is completed.
        warningRetreatedLatch = true
        warningRetreatLatchLastDistance = distance
        detectionScore = 0.0
        currentState = STATE.UNAWARE
        resetSearchState(true)
        resetWarningState()
        beginPostWarningSheatheControl()
        if cfg.debugLogging == true then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:ThreatObserver] %s [%s] WARNING RETREAT ACCEPTED -> UNAWARE | profile=%s dist=%.0f release=%.0f',
                actorName(), tostring(self.recordId or ''), tostring(response), distance, releaseDistance
            )) end
        end
        return 'warning-retreat-accepted', radialSpeed, true
    end

    if retreating then
        warningElapsed = math.max(0.0, warningElapsed - dt * number(cfg.warningRetreatTimerRecoveryMultiplier, 2.0))
        return 'warning-retreating', radialSpeed, true
    end

    warningElapsed = warningElapsed + dt
    if response == RESPONSE_PROFILE.WARNING then
        local grace = warningGraceSeconds()
        if not warningFinalLineSent and warningElapsed >= grace * number(cfg.warningFinalLineFraction, 0.55) then
            warningFinalLineSent = true
            sendWarningLine(player, cfg.warningAggressiveFinalLine or 'Последнее предупреждение!', 'final')
        end
        if warningElapsed >= grace then
            startRequiemCombat(player, 'ignored-warning')
            return 'warning-ignored', radialSpeed, false
        end
    end

    if response == RESPONSE_PROFILE.TERRITORIAL then
        return 'warning-territorial', radialSpeed, false
    end
    return 'warning', radialSpeed, false
end

local function stateFromEvidence(score, visualContact)
    -- v0.96j: score measures confidence; it does not directly name the AI state.
    -- If the observer has a clean visual confirmation, confidence progresses
    -- directly from SUSPICIOUS to WARNING. SEARCHING is specifically the state
    -- for meaningful confidence without current visual confirmation.
    if visualContact == true then
        if score >= number(cfg.warningThreshold, number(cfg.detectedThreshold, 75.0)) then
            return STATE.WARNING
        elseif score >= number(cfg.suspiciousThreshold, 15.0) then
            return STATE.SUSPICIOUS
        end
        return STATE.UNAWARE
    end

    if score >= number(cfg.searchingThreshold, 40.0) then
        return STATE.SEARCHING
    elseif score >= number(cfg.suspiciousThreshold, 15.0) then
        return STATE.SUSPICIOUS
    end
    return STATE.UNAWARE
end

local function sendPulse(player, details, force)
    if not player or not objectValid(player) then return end

    pulseElapsed = pulseElapsed + number(details.dt, 0.0)
    local refresh = number(cfg.pulseRefreshSeconds, 0.35)
    if not force and pulseElapsed < refresh then return end
    pulseElapsed = 0.0

    player:sendEvent(EVENT_PULSE, {
        sourceId = tostring(self.id),
        sourceRecordId = tostring(self.recordId or ''),
        sourceName = actorName(),
        state = STATE_NAME[currentState],
        stateLevel = currentState,
        score = detectionScore,
        engineCombat = details.engineCombat == true,
        hostileCandidate = details.hostileCandidate == true,
        debugObserver = debugForceHostile == true,
        fight = details.fight or 0.0,
        originalFight = details.originalFight or details.fight or 0.0,
        behavior = details.behavior or 'default', -- compatibility alias
        responseProfile = details.responseProfile or details.behavior or 'default',
        warningElapsed = details.warningElapsed or 0.0,
        warningGrace = details.warningGrace or 0.0,
        retreating = details.retreating == true,
        radialSpeed = details.radialSpeed or 0.0,
        searchPhase = details.searchPhase or 'none',
        searchElapsed = details.searchElapsed or 0.0,
        lastKnownDistance = details.lastKnownDistance or math.huge,
        lastKnownSource = details.lastKnownSource or 'none',
        distance = details.distance or math.huge,
        lineOfSight = details.lineOfSight == true,
        inFront = details.inFront == true,
        visualContact = details.visualContact == true,
        invisibilityActive = details.invisibilityActive == true,
        invisibilityMagnitude = details.invisibilityMagnitude or 0.0,
        invisibilitySource = details.invisibilitySource or 'none',
        invisibilityCombatCompatible = details.invisibilityCombatCompatible == true,
        hearingCombat = details.hearingCombat == true,
        awarenessScore = details.awarenessScore or detectionScore,
        awarenessVisualContact = details.awarenessVisualContact == true,
        awarenessDetected = details.awarenessDetected == true,
        fovFactor = details.fovFactor or 0.0,
        visibilityFactor = details.visibilityFactor or 1.0,
        lightingSource = details.lightingSource or 'fallback',
        lightingAmbient = details.lightingAmbient or 0.0,
        lightingLocalContribution = details.lightingLocalContribution or 0.0,
        lightingLocalCount = details.lightingLocalCount or 0.0,
        lightingCarried = details.lightingCarried == true,
        lightingSunPercentage = details.lightingSunPercentage or 0.0,
        lightingSunVisibility = details.lightingSunVisibility or 0.0,
        movementFactor = details.movementFactor or 0.0,
        movementSpeed = details.movementSpeed or 0.0,
        noiseMode = details.noiseMode or 'still',
        noiseModeMultiplier = details.noiseModeMultiplier or 0.0,
        noiseOcclusionFactor = details.noiseOcclusionFactor or 1.0,
        noiseBlocked = details.noiseBlocked == true,
        noiseArmorWeight = details.noiseArmorWeight or 0.0,
        noiseArmorMultiplier = details.noiseArmorMultiplier or 1.0,
        noiseStealthMultiplier = details.noiseStealthMultiplier or 1.0,
        spellNoiseMultiplier = details.spellNoiseMultiplier or 0.0,
        spellNoiseSpellId = details.spellNoiseSpellId or '',
        spellNoiseSchool = details.spellNoiseSchool or '',
        weaponNoiseMultiplier = details.weaponNoiseMultiplier or 0.0,
        weaponNoiseClass = details.weaponNoiseClass or '',
        weaponNoiseRecordId = details.weaponNoiseRecordId or '',
        soundMemoryAge = details.soundMemoryAge or math.huge,
        soundMemoryHoldSeconds = details.soundMemoryHoldSeconds or 0.0,
        soundMemoryFloor = details.soundMemoryFloor or 0.0,
        soundMemoryLastDistance = details.soundMemoryLastDistance or math.huge,
        sneaking = details.sneaking == true,
        sneakBaseSkill = details.sneakBaseSkill or 0.0,
        sneakEffectiveSkill = details.sneakEffectiveSkill or 0.0,
        sneakDetectionMultiplier = details.sneakDetectionMultiplier or 1.0,
        visualRate = details.visualRate or 0.0,
        noiseRate = details.noiseRate or 0.0,
        topFactor = details.topFactor or 'none',
        ttl = number(cfg.pulseTtlSeconds, 0.90),
    })
end

local function logState(details)
    if cfg.debugLogging ~= true or lastLoggedState == currentState then return end
    lastLoggedState = currentState
    if requiemDebugEnabled() then print(string.format(
        '[Requiem:ThreatObserver] %s [%s] -> %s | score=%.1f dist=%.0f LoS=%s front=%s visualContact=%s invis=%s(%.1f/%s safe=%s) hearingCombat=%s fov=%.2f vis=%.2f move=%.2f speed=%.0f noiseMode=%s x%.2f spell=%.2f(%s/%s) weapon=%.2f(%s/%s) occ=%.2f armor=%.1f x%.2f muffle=%.2f sneak=%s skill=%.0f eff=%.0f detectx=%.2f visual=%.1f/s prox=%.1f/s noise=%.1f/s mem=%.1f/%.1fs floor=%.1f Fight=%.1f origFight=%.1f response=%s warn=%.1f/%.1fs search=%s %.1fs lkp=%s:%.0f engineCombat=%s debugHostile=%s',
        actorName(), tostring(self.recordId or ''), STATE_NAME[currentState], detectionScore,
        number(details.distance, -1.0), tostring(details.lineOfSight == true), tostring(details.inFront == true),
        tostring(details.visualContact == true), tostring(details.invisibilityActive == true), number(details.invisibilityMagnitude, 0.0), tostring(details.invisibilitySource or 'none'), tostring(details.invisibilityCombatCompatible == true),
        tostring(details.hearingCombat == true), number(details.fovFactor, 0.0), number(details.visibilityFactor, 1.0), number(details.movementFactor, 0.0),
        number(details.movementSpeed, 0.0), tostring(details.noiseMode or 'still'), number(details.noiseModeMultiplier, 0.0),
        number(details.spellNoiseMultiplier, 0.0), tostring(details.spellNoiseSpellId or '-'), tostring(details.spellNoiseSchool or '-'),
        number(details.weaponNoiseMultiplier, 0.0), tostring(details.weaponNoiseClass or '-'), tostring(details.weaponNoiseRecordId or '-'),
        number(details.noiseOcclusionFactor, 1.0), number(details.noiseArmorWeight, 0.0), number(details.noiseArmorMultiplier, 1.0),
        number(details.noiseStealthMultiplier, 1.0), tostring(details.sneaking == true),
        number(details.sneakBaseSkill, 0.0), number(details.sneakEffectiveSkill, 0.0), number(details.sneakDetectionMultiplier, 1.0),
        number(details.visualRate, 0.0), number(details.proximityVisualRate, 0.0), number(details.noiseRate, 0.0),
        number(details.soundMemoryAge, math.huge), number(details.soundMemoryHoldSeconds, 0.0), number(details.soundMemoryFloor, 0.0),
        number(details.fight, 0.0),
        number(details.originalFight, details.fight or 0.0), tostring(details.responseProfile or details.behavior or 'default'),
        number(details.warningElapsed, 0.0), number(details.warningGrace, 0.0),
        tostring(details.searchPhase or 'none'), number(details.searchElapsed, 0.0), tostring(details.lastKnownSource or 'none'), number(details.lastKnownDistance, -1.0),
        tostring(details.engineCombat == true), tostring(debugForceHostile == true)
    )) end
end

local function queueGroupAlert(data)
    if cfg.groupAlertEnabled == false or not NPC.objectIsInstance(self) then return end
    if type(data) ~= 'table' then return end
    local x, y, z = tonumber(data.x), tonumber(data.y), tonumber(data.z)
    if not x or not y or not z then return end
    pendingGroupAlert = {
        position = util.vector3(x, y, z),
        score = number(data.score, number(cfg.suspiciousThreshold, 15.0) + 1.0),
        stateLevel = number(data.stateLevel, STATE.SUSPICIOUS),
        sourceName = tostring(data.sourceName or 'ally'),
        expiresAt = core.getSimulationTime() + math.max(0.2, number(cfg.groupAlertTtlSeconds, 2.5)),
    }
end

local function applyPendingGroupAlert(hostileCandidate)
    if not pendingGroupAlert then return false end
    if core.getSimulationTime() > number(pendingGroupAlert.expiresAt, 0.0) then
        pendingGroupAlert = nil
        return false
    end
    if not hostileCandidate or currentState >= STATE.COMBAT then return false end

    local clue = pendingGroupAlert
    pendingGroupAlert = nil
    lastKnownPosition = clue.position
    lastKnownSource = 'group'

    local suspicious = number(cfg.suspiciousThreshold, 15.0) + number(cfg.groupAlertSuspiciousMargin, 1.0)
    local searching = number(cfg.searchingThreshold, 40.0) + number(cfg.groupAlertSearchingMargin, 2.0)
    local shared = math.max(suspicious, clue.score * number(cfg.groupAlertConfidenceMultiplier, 0.85))
    if clue.stateLevel >= STATE.SEARCHING then shared = math.max(shared, searching) end
    detectionScore = math.max(detectionScore, math.min(shared, searching))

    if clue.stateLevel >= STATE.SEARCHING or detectionScore >= number(cfg.searchingThreshold, 40.0) then
        beginSearching()
        currentState = STATE.SEARCHING
    else
        currentState = STATE.SUSPICIOUS
        beginSuspiciousInvestigation()
    end

    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:ThreatGroup] %s [%s] ADOPT | from=%s state=%s score=%.1f -> %.1f lkp=(%.0f, %.0f, %.0f)',
            actorName(), tostring(self.recordId or ''), tostring(clue.sourceName),
            tostring(STATE_NAME[math.min(STATE.SEARCHING, clue.stateLevel)] or clue.stateLevel), clue.score, detectionScore,
            lastKnownPosition.x, lastKnownPosition.y, lastKnownPosition.z
        )) end
    end
    return true
end

local function maybeBroadcastGroupAlert()
    if cfg.groupAlertEnabled == false or not NPC.objectIsInstance(self) then return end
    if not lastKnownPosition or lastKnownSource == 'group' or lastKnownSource == 'none' then return end
    if currentState < STATE.SUSPICIOUS then return end
    local now = core.getSimulationTime()
    if now - lastGroupAlertBroadcastTime < math.max(0.1, number(cfg.groupAlertCooldownSeconds, 1.25)) then return end
    lastGroupAlertBroadcastTime = now
    core.sendGlobalEvent(EVENT_GROUP_BROADCAST, {
        source = self,
        sourceName = actorName(),
        sourceRecordId = tostring(self.recordId or ''),
        x = lastKnownPosition.x, y = lastKnownPosition.y, z = lastKnownPosition.z,
        stateLevel = math.min(currentState, STATE.SEARCHING),
        score = math.min(detectionScore, number(cfg.searchingThreshold, 40.0) + number(cfg.groupAlertSearchingMargin, 2.0)),
    })
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format('[Requiem:ThreatGroup] %s [%s] BROADCAST | clue=%s state=%s score=%.1f',
            actorName(), tostring(self.recordId or ''), tostring(lastKnownSource),
            tostring(STATE_NAME[math.min(currentState, STATE.SEARCHING)]), detectionScore)) end
    end
end

-- v0.96z1: LuaJIT 5.1 limits a single closure to 60 upvalues.  The
-- observer update naturally touches many static helpers/modules after the
-- hearing + lighting + Sneak Attack Authority passes, so keep those immutable
-- dependencies behind one table. Mutable observer state remains as locals.
local UPDATE = {
    Actor = Actor,
    NPC = NPC,
    AI = AI,
    STATE = STATE,
    RESPONSE_PROFILE = RESPONSE_PROFILE,
    cfg = cfg,
    hearingCombat = hearingCombat,
    number = number,
    clamp = clamp,
    clearSoundMemory = clearSoundMemory,
    refreshSoundMemory = refreshSoundMemory,
    actorName = actorName,
    resolveResponseProfile = resolveResponseProfile,
    sendClearPulse = sendClearPulse,
    findPlayer = findPlayer,
    sameSpace = sameSpace,
    distanceTo = distanceTo,
    playerFovFactor = playerFovFactor,
    hasLineOfSight = hasLineOfSight,
    playerLightingVisibilityFactor = playerLightingVisibilityFactor,
    movementNoiseProfile = movementNoiseProfile,
    playerNoiseProfile = playerNoiseProfile,
    soundOcclusionFactor = soundOcclusionFactor,
    fightValue = fightValue,
    combatTargetsPlayer = combatTargetsPlayer,
    distanceBetween = distanceBetween,
    syncDebugFixtureLock = syncDebugFixtureLock,
    resetSuspiciousInvestigation = resetSuspiciousInvestigation,
    beginSuspiciousInvestigation = beginSuspiciousInvestigation,
    suspiciousInvestigationReady = suspiciousInvestigationReady,
    suspiciousInvestigationIsActive = suspiciousInvestigationIsActive,
    resetSearchState = resetSearchState,
    snapshotPlayerPosition = snapshotPlayerPosition,
    refreshSearchTravelFromSound = refreshSearchTravelFromSound,
    beginSearching = beginSearching,
    latchSearchOnLostVisual = latchSearchOnLostVisual,
    updateSearching = updateSearching,
    syncThreatStance = syncThreatStance,
    resetWarningState = resetWarningState,
    warningGraceSeconds = warningGraceSeconds,
    updateWarning = updateWarning,
    stateFromEvidence = stateFromEvidence,
    sendPulse = sendPulse,
    logState = logState,
    releasePostWarningSheatheControl = releasePostWarningSheatheControl,
    startRequiemCombat = startRequiemCombat,
    applyPendingGroupAlert = applyPendingGroupAlert,
    maybeBroadcastGroupAlert = maybeBroadcastGroupAlert,
}

local function updateObserver(dt)
    local player = UPDATE.findPlayer()

    -- Dead actors can keep an engine Combat package/target for part of the
    -- death process. They must never keep Requiem Threat active. Clear this
    -- observer explicitly once health reaches zero, then ignore it.
    if UPDATE.Actor.isDead(self) then
        if not deadClearSent then
            detectionScore = 0.0
            awarenessScore = 0.0
            UPDATE.clearSoundMemory()
            currentState = UPDATE.STATE.UNAWARE
            requiemCombatStarted = false
            UPDATE.hearingCombat.active = false
            UPDATE.hearingCombat.silentElapsed = 0.0
            provokedByPlayer = false
            warningRetreatedLatch = false
            warningRetreatLatchLastDistance = nil
            UPDATE.releasePostWarningSheatheControl()
            UPDATE.resetWarningState()
            UPDATE.resetSearchState(true)
            visualContactLastPoll = false
            lastVisualConfidence = 0.0
            if player then UPDATE.sendClearPulse(player, 'dead') end
            deadClearSent = true
            lastSentState = UPDATE.STATE.UNAWARE
            if UPDATE.cfg.debugLogging == true then
                if requiemDebugEnabled() then print(string.format(
                    '[Requiem:ThreatObserver] %s [%s] DEAD -> CLEAR',
                    UPDATE.actorName(), tostring(self.recordId or '')
                )) end
            end
        end
        return
    end

    deadClearSent = false
    if not player or not UPDATE.sameSpace(player) then
        if UPDATE.hearingCombat.active and UPDATE.AI and UPDATE.AI.removePackages then pcall(UPDATE.AI.removePackages, 'Combat') end
        UPDATE.hearingCombat.active = false
        UPDATE.hearingCombat.silentElapsed = 0.0
        requiemCombatStarted = false
        UPDATE.resetSearchState(true)
        UPDATE.clearSoundMemory()
        visualContactLastPoll = false
        lastVisualConfidence = 0.0
        detectionScore = math.max(0.0, detectionScore - UPDATE.number(UPDATE.cfg.decayPerSecond, 10.0) * dt)
        awarenessScore = math.max(0.0, awarenessScore - UPDATE.number(UPDATE.cfg.decayPerSecond, 10.0) * dt)
        currentState = UPDATE.stateFromEvidence(detectionScore, false)
        return
    end

    local invisibilityActive = playerStealthProfile.invisibilityActive == true
        and UPDATE.cfg.invisibilityBlocksVisualDetection ~= false
    local invisibilityMagnitude = math.max(0.0, UPDATE.number(playerStealthProfile.invisibilityMagnitude, 0.0))
    local invisibilitySource = tostring(playerStealthProfile.invisibilitySource or 'none')
    local invisibilityCombatCompatible = playerStealthProfile.invisibilityCombatCompatible == true

    local engineCombat = UPDATE.combatTargetsPlayer(player)
    -- v0.96z9: never let a failed/expired hearing package poison later visible
    -- detection. When invisibility ends, clear hearing authority immediately;
    -- if no real Combat package exists, also release the optimistic package flag.
    if not invisibilityActive and UPDATE.hearingCombat.active then
        UPDATE.hearingCombat.active = false
        UPDATE.hearingCombat.silentElapsed = 0.0
        if not engineCombat then requiemCombatStarted = false end
    elseif requiemCombatStarted and not engineCombat and not UPDATE.hearingCombat.active then
        requiemCombatStarted = false
    end
    local fight = UPDATE.fightValue()
    local hostileCandidate = engineCombat
        or debugForceHostile
        or fight >= UPDATE.number(UPDATE.cfg.minimumHostileFight, 80.0)

    UPDATE.applyPendingGroupAlert(hostileCandidate)

    local distance = UPDATE.distanceTo(player)
    local los = false
    local front = false
    local visibility = UPDATE.playerLightingVisibilityFactor(player)
    local movement = UPDATE.movementNoiseProfile(player)
    local move = movement.visualMove
    local visualRate = 0.0
    local proximityVisualRate = 0.0
    local fovFactor = 0.0
    local noiseRate = 0.0
    local noiseMode = movement.mode
    local noiseModeMultiplier = movement.modeMultiplier
    local noiseOcclusion = 1.0
    local noiseBlocked = false
    local noiseProfile = UPDATE.playerNoiseProfile(player)
    local noiseArmorWeight = UPDATE.number(noiseProfile.armorWeight, 0.0)
    local noiseArmorMultiplier = UPDATE.number(noiseProfile.armorMultiplier, 1.0)
    local noiseStealthMultiplier = UPDATE.number(noiseProfile.stealthMultiplier, 1.0)
    local noiseBaseMultiplier = UPDATE.number(noiseProfile.baseMultiplier, noiseArmorMultiplier * noiseStealthMultiplier)
    local spellNoiseMultiplier = math.max(0.0, UPDATE.number(playerStealthProfile.spellNoiseMultiplier, 0.0))
    local spellNoiseSpellId = tostring(playerStealthProfile.spellNoiseSpellId or '')
    local spellNoiseSchool = tostring(playerStealthProfile.spellNoiseSchool or '')
    local weaponNoiseMultiplier = math.max(0.0, UPDATE.number(playerStealthProfile.weaponNoiseMultiplier, 0.0))
    local weaponNoiseClass = tostring(playerStealthProfile.weaponNoiseClass or '')
    local weaponNoiseRecordId = tostring(playerStealthProfile.weaponNoiseRecordId or '')
    local sneakVisualMultiplier = math.max(0.0, UPDATE.number(playerStealthProfile.visualDetectionMultiplier, 1.0))
    local visualContact = false
    local topFactor = 'none'
    local radialSpeed = 0.0
    local retreating = false
    local searchTop = nil
    local lastKnownDistance = math.huge

    -- v0.96v Awareness is evaluated for every nearby UPDATE.NPC/creature using the
    -- same visual formula as hostile detection. This lets the Sneak Eye answer
    -- "does somebody see me?" without making neutral witnesses hostile.
    local maxVisualDistance = math.max(1.0, UPDATE.number(UPDATE.cfg.maxVisualDistance, 2500.0))
    if distance <= maxVisualDistance then
        front, fovFactor = UPDATE.playerFovFactor(player)
        los = UPDATE.hasLineOfSight(player)
        if front and los and not invisibilityActive then
            local distanceFactor = UPDATE.clamp(1.0 - distance / maxVisualDistance, 0.0, 1.0)
            local stationaryVisual = UPDATE.number(UPDATE.cfg.stationaryVisualMultiplier, 0.78)
            local movementVisual = stationaryVisual + (1.0 - stationaryVisual) * move
            visualRate = UPDATE.number(UPDATE.cfg.visualGainPerSecond, 42.0)
                * distanceFactor * visibility * movementVisual * fovFactor * sneakVisualMultiplier

            -- v0.96z13: at close range ordinary Sneak cannot erase vision just
            -- by standing still. This floor intentionally ignores Sneak skill,
            -- but still respects facing, LoS and darkness. True Requiem
            -- Invisibility never enters this branch.
            if UPDATE.cfg.proximityVisualFloorEnabled ~= false then
                local floorDistance = math.max(1.0, UPDATE.number(UPDATE.cfg.proximityVisualFloorDistance, 300.0))
                if distance <= floorDistance then
                    local t = UPDATE.clamp(1.0 - distance / floorDistance, 0.0, 1.0)
                    local exponent = math.max(0.1, UPDATE.number(UPDATE.cfg.proximityVisualFloorExponent, 1.5))
                    local floorVisibility = math.max(visibility, UPDATE.number(UPDATE.cfg.proximityVisualFloorVisibilityMinimum, 0.35))
                    proximityVisualRate = UPDATE.number(UPDATE.cfg.proximityVisualFloorRatePointBlank, 140.0)
                        * (t ^ exponent) * floorVisibility * fovFactor
                    visualRate = math.max(visualRate, proximityVisualRate)
                end
            end
        end
    end
    visualContact = front and los and visualRate > 0.0

    -- Hearing must remain live even during Combat so an invisible target is
    -- tracked only while it keeps producing audible cues.
    local maxNoiseDistance = math.max(1.0, UPDATE.number(UPDATE.cfg.maxNoiseDistance, 1800.0))
    if hostileCandidate and distance <= maxNoiseDistance and (noiseModeMultiplier > 0.0 or spellNoiseMultiplier > 0.0 or weaponNoiseMultiplier > 0.0) then
        local proximity = UPDATE.clamp(1.0 - distance / maxNoiseDistance, 0.0, 1.0)
        noiseOcclusion, noiseBlocked = UPDATE.soundOcclusionFactor(player)
        local hearingBase = UPDATE.number(UPDATE.cfg.hearingGainPerSecond, UPDATE.number(UPDATE.cfg.movementNoiseGainPerSecond, 24.0))
        local movementNoiseRate = hearingBase * proximity * noiseModeMultiplier * noiseBaseMultiplier * noiseOcclusion
        -- Spell pronunciation is deliberately independent of movement Muffle,
        -- Sneak stance, worn armor and movement mode. It shares only distance
        -- attenuation and world occlusion with footsteps.
        local spellNoiseRate = hearingBase * proximity * spellNoiseMultiplier * noiseOcclusion
        -- Weapon action noise is another independent pulse. It is unaffected by
        -- movement Muffle/Sneak/armor because it represents the weapon action itself.
        local weaponNoiseRate = hearingBase * proximity * weaponNoiseMultiplier * noiseOcclusion
        noiseRate = movementNoiseRate + spellNoiseRate + weaponNoiseRate
        if noiseRate < UPDATE.number(UPDATE.cfg.noiseMinimumEffectiveRate, 0.75) then
            noiseRate = 0.0
        end
    end

    -- v0.96z8: a hearing-confirmed invisible target is Requiem combat even if
    -- OpenMW has not yet exposed (or temporarily stops exposing) the scripted
    -- Combat package through AI.getTargets/getActiveTarget. In v0.96z6 the
    -- next poll fell through to the ordinary hostile evidence resolver and
    -- immediately demoted COMBAT back to SUSPICIOUS/SEARCHING. Keep the
    -- hearing authority latched until its own silence timeout releases it.
    local hearingCombatAuthority = invisibilityActive
        and invisibilityCombatCompatible
        and UPDATE.cfg.invisibilityHearingCombatEnabled ~= false
        and UPDATE.hearingCombat.active == true
        and requiemCombatStarted == true

    if engineCombat or hearingCombatAuthority then
        if engineCombat then requiemCombatStarted = true end
        detectionScore = 100.0
        currentState = UPDATE.STATE.COMBAT
        UPDATE.resetWarningState()

        if invisibilityActive and invisibilityCombatCompatible
            and UPDATE.cfg.invisibilityHearingCombatEnabled ~= false then
            -- Entering Invisibility during an existing fight converts target
            -- tracking to sound authority. The disappearance point is valid last
            -- known information until a new audible cue replaces it.
            if not UPDATE.hearingCombat.active then
                UPDATE.hearingCombat.active = true
                UPDATE.hearingCombat.silentElapsed = 0.0
                if not lastKnownPosition then UPDATE.snapshotPlayerPosition(player, 'visual') end
                if UPDATE.cfg.debugLogging == true then
                    if requiemDebugEnabled() then print(string.format(
                        '[Requiem:ThreatObserver] %s [%s] INVISIBILITY -> HEARING COMBAT AUTHORITY | lkp=%s',
                        UPDATE.actorName(), tostring(self.recordId or ''), tostring(lastKnownSource or 'none')
                    )) end
                end
            end

            if noiseRate > 0.0 then
                local previousPosition = lastKnownPosition
                UPDATE.snapshotPlayerPosition(player, 'sound')
                UPDATE.refreshSearchTravelFromSound(previousPosition)
                UPDATE.refreshSoundMemory(distance, noiseRate)
                UPDATE.hearingCombat.silentElapsed = 0.0
                topFactor = 'invisibility/combat-hearing-cue'
            else
                UPDATE.hearingCombat.silentElapsed = UPDATE.hearingCombat.silentElapsed + dt
                topFactor = 'invisibility/combat-hearing-memory'
            end

            local lockSeconds = math.max(0.0, UPDATE.number(UPDATE.cfg.invisibilityHearingCombatTargetLockSeconds, 0.80))
            if noiseRate <= 0.0 and UPDATE.hearingCombat.silentElapsed >= lockSeconds then
                if UPDATE.AI and UPDATE.AI.removePackages then pcall(UPDATE.AI.removePackages, 'Combat') end
                requiemCombatStarted = false
                UPDATE.hearingCombat.active = false
                UPDATE.hearingCombat.silentElapsed = 0.0
                engineCombat = false
                detectionScore = UPDATE.number(UPDATE.cfg.searchingThreshold, 40.0)
                    + UPDATE.number(UPDATE.cfg.invisibilityHearingSearchScoreMargin, 2.0)
                currentState = UPDATE.STATE.SEARCHING
                if lastKnownPosition then UPDATE.beginSearching() end
                topFactor = 'invisibility/hearing-lost-search'
                if UPDATE.cfg.debugLogging == true then
                    if requiemDebugEnabled() then print(string.format(
                        '[Requiem:ThreatObserver] %s [%s] INVISIBLE TARGET SILENT -> DROP COMBAT / SEARCH LKP | source=%s silent=%.2fs',
                        UPDATE.actorName(), tostring(self.recordId or ''), tostring(lastKnownSource or 'none'), lockSeconds
                    )) end
                end
            end
        else
            UPDATE.hearingCombat.active = false
            UPDATE.hearingCombat.silentElapsed = 0.0
            UPDATE.resetSearchState(true)
            visualContactLastPoll = false
            lastVisualConfidence = 0.0
        end
    elseif provokedByPlayer then
        warningRetreatedLatch = false
        warningRetreatLatchLastDistance = nil
        detectionScore = 100.0
        currentState = UPDATE.STATE.WARNING
        UPDATE.startRequiemCombat(player, 'player-attack')
        topFactor = 'provoked'
    elseif hostileCandidate then
        -- v0.96x: sound memory belongs to the hearing channel only. Effective
        -- Sneak skill never enters this calculation. v0.96z3 WALK/RUN/SPRINT
        -- comes from player controls, not measured speed. Close footsteps can
        -- raise SEARCHING-level confidence, but v0.96z4 still routes the debug
        -- observer through the explicit SUSPICIOUS turn-to-sound beat first.
        if noiseRate > 0.0 then
            UPDATE.refreshSoundMemory(distance, noiseRate)
            local closeDistance = math.max(0.0, UPDATE.number(UPDATE.cfg.noiseCloseSearchDistance, 300.0))
            local closeMinRate = math.max(0.0, UPDATE.number(UPDATE.cfg.noiseCloseSearchMinRate, 4.0))
            if distance <= closeDistance and noiseRate >= closeMinRate then
                soundMemoryFloor = math.max(
                    soundMemoryFloor,
                    UPDATE.number(UPDATE.cfg.searchingThreshold, 40.0) + UPDATE.number(UPDATE.cfg.noiseCloseSearchScoreMargin, 2.0)
                )
                detectionScore = math.max(detectionScore, soundMemoryFloor)
            end
        else
            soundMemoryAge = soundMemoryAge + dt
        end

        -- v0.96q: after a warning is obeyed, aggressive actors suppress
        -- immediate re-detection only while the player is still leaving or
        -- remains outside. The moment the player turns back and measurably
        -- approaches, release the latch and let normal visual detection resume.
        -- Territorial profiles deliberately retain the old fixed rearm radius.
        local retreatReleased = false
        if warningRetreatedLatch then
            local releaseLatch = false
            local latchReason = nil
            local latchRadialSpeed = 0.0

            if UPDATE.resolveResponseProfile() == UPDATE.RESPONSE_PROFILE.TERRITORIAL then
                if distance <= UPDATE.number(UPDATE.cfg.warningRearmDistance, 1250.0) then
                    releaseLatch = true
                    latchReason = 'territorial-radius'
                end
            else
                if warningRetreatLatchLastDistance ~= nil and dt > 0.0001 then
                    latchRadialSpeed = (distance - warningRetreatLatchLastDistance) / dt
                end
                local approachSpeed = UPDATE.number(UPDATE.cfg.warningAggressiveReapproachMinUnitsPerSecond, 20.0)
                if warningRetreatLatchLastDistance ~= nil and latchRadialSpeed <= -approachSpeed then
                    releaseLatch = true
                    latchReason = 'aggressive-reapproach'
                end
            end

            warningRetreatLatchLastDistance = distance

            if releaseLatch then
                warningRetreatedLatch = false
                warningRetreatLatchLastDistance = nil
                if UPDATE.cfg.debugLogging == true then
                    if requiemDebugEnabled() then print(string.format(
                        '[Requiem:ThreatObserver] %s [%s] WARNING REARM | reason=%s dist=%.0f radial=%.1f/s',
                        UPDATE.actorName(), tostring(self.recordId or ''), tostring(latchReason or 'unknown'),
                        distance, latchRadialSpeed
                    )) end
                end
            else
                retreatReleased = true
                if searchingActive then UPDATE.resetSearchState(true) end
                lastKnownPosition = nil
                lastKnownSource = 'none'
                UPDATE.clearSoundMemory()
                lastVisualConfidence = 0.0
                visualContactLastPoll = false
            end
        end

        -- v0.96r hearing: a sufficiently loud movement cue is evidence even
        -- outside FOV. It records the *heard* source position, but never grants
        -- WARNING by itself; UPDATE.stateFromEvidence keeps non-visual confidence in
        -- SUSPICIOUS/SEARCHING. Opaque world geometry attenuates rather than
        -- completely blocking sound.
        if not retreatReleased and not visualContact and noiseRate > 0.0 then
            local previousPosition = lastKnownPosition
            UPDATE.snapshotPlayerPosition(player, 'sound')
            UPDATE.refreshSearchTravelFromSound(previousPosition)
        end

        -- Latch SEARCHING on the edge from strong confirmed vision to no
        -- visual confirmation before normal decay can erase the evidence.
        if not retreatReleased and not visualContact then
            UPDATE.latchSearchOnLostVisual()
        end

        if retreatReleased then
            detectionScore = UPDATE.clamp(
                detectionScore - UPDATE.number(UPDATE.cfg.warningRetreatDeescalationPerSecond, 12.0) * dt,
                0.0, 100.0
            )
        else
            local gainRate = visualRate + noiseRate
            if gainRate > 0.0 then
                detectionScore = UPDATE.clamp(detectionScore + gainRate * dt, 0.0, 100.0)
                -- Once a genuine sound cue has crossed SUSPICIOUS, remember at
                -- least that much confidence for a short distance-scaled hold.
                if noiseRate > 0.0 and detectionScore >= UPDATE.number(UPDATE.cfg.suspiciousThreshold, 15.0) then
                    soundMemoryFloor = math.max(
                        soundMemoryFloor,
                        UPDATE.number(UPDATE.cfg.suspiciousThreshold, 15.0) + UPDATE.number(UPDATE.cfg.noiseSuspicionMemoryFloorMargin, 1.0)
                    )
                end
            else
                local decayRate
                if searchingActive then
                    decayRate = UPDATE.number(UPDATE.cfg.searchDecayPerSecond, 2.5)
                elseif soundMemoryAge <= soundMemoryHoldSeconds and soundMemoryFloor > 0.0 then
                    decayRate = UPDATE.number(UPDATE.cfg.noiseSuspicionMemoryDecayPerSecond, 1.5)
                else
                    decayRate = UPDATE.number(UPDATE.cfg.decayPerSecond, 10.0)
                end
                detectionScore = UPDATE.clamp(detectionScore - decayRate * dt, 0.0, 100.0)
                if not searchingActive and soundMemoryAge <= soundMemoryHoldSeconds and soundMemoryFloor > 0.0 then
                    detectionScore = math.max(detectionScore, soundMemoryFloor)
                elseif soundMemoryAge > soundMemoryHoldSeconds then
                    soundMemoryFloor = 0.0
                end
            end
        end

        -- v0.96z13: ordinary visible Sneak cannot survive literally under
        -- a hostile observer's nose. A clean front-facing LoS inside this range
        -- is an immediate visual confirmation. Requiem Invisibility never has
        -- visualContact and therefore remains exempt.
        local pointBlankConfirmDistance = math.max(0.0, UPDATE.number(UPDATE.cfg.proximityAutoConfirmDistance, 160.0))
        if not retreatReleased and visualContact and not invisibilityActive
            and pointBlankConfirmDistance > 0.0 and distance <= pointBlankConfirmDistance
        then
            local confirmScore = UPDATE.number(UPDATE.cfg.warningThreshold, UPDATE.number(UPDATE.cfg.detectedThreshold, 75.0)) + 1.0
            if detectionScore < confirmScore then
                detectionScore = confirmScore
                if UPDATE.cfg.debugLogging == true then
                    if requiemDebugEnabled() then print(string.format(
                        '[Requiem:ThreatObserver] %s [%s] POINT-BLANK VISUAL CONFIRM | dist=%.0f <= %.0f | sneak=%s move=%.2f',
                        UPDATE.actorName(), tostring(self.recordId or ''), distance, pointBlankConfirmDistance,
                        tostring(playerStealthProfile.sneaking == true), move
                    )) end
                end
            end
        end

        local searchReacquiredVisual = false
        if visualContact and not retreatReleased then
            UPDATE.clearSoundMemory()
            -- Copy the vector explicitly so last-known remains a snapshot even
            -- after the player moves.
            UPDATE.snapshotPlayerPosition(player, 'visual')
            lastVisualConfidence = detectionScore
            if searchingActive then
                -- A found target is no longer being searched for. Return to confirmed detection. The response profile decides whether
                -- this becomes a warning stand-off or immediate combat.
                searchReacquiredVisual = true
                UPDATE.resetSearchState(false)
                detectionScore = math.max(
                    detectionScore,
                    UPDATE.number(UPDATE.cfg.warningThreshold, UPDATE.number(UPDATE.cfg.detectedThreshold, 75.0))
                        + UPDATE.number(UPDATE.cfg.searchReacquireScoreMargin, 1.0)
                )
                lastVisualConfidence = detectionScore
            end
        end
        if lastKnownPosition then
            lastKnownDistance = UPDATE.distanceBetween(self.position, lastKnownPosition)
        end
        if searchReacquiredVisual then
            currentState = UPDATE.STATE.WARNING
        elseif searchingActive then
            -- Once a real lost-target search has started, behavior owns
            -- SEARCHING until it finishes, enters Combat, or reacquires vision.
            currentState = UPDATE.STATE.SEARCHING
        else
            currentState = UPDATE.stateFromEvidence(detectionScore, visualContact)
        end

        -- v0.96z24: a meaningful sound/shared clue has an explicit reaction sequence.
        -- SUSPICIOUS means "something is wrong": the observer turns toward the
        -- remembered clue before hearing/group evidence can promote to
        -- SEARCHING. This deliberately overrides the old hearing score=40 fast
        -- path (including close loud footsteps), so even a loud cue gets a brief
        -- orientation beat first. If that turn reveals the player, vision
        -- confirms the player and the response profile decides WARNING vs Combat.
        local suspiciousActive = UPDATE.suspiciousInvestigationIsActive()
        if suspiciousActive and visualContact then
            UPDATE.resetSuspiciousInvestigation()
            detectionScore = math.max(
                detectionScore,
                UPDATE.number(UPDATE.cfg.warningThreshold, UPDATE.number(UPDATE.cfg.detectedThreshold, 75.0)) + 1.0
            )
            currentState = UPDATE.STATE.WARNING
            lastVisualConfidence = detectionScore
            UPDATE.snapshotPlayerPosition(player, 'visual')
            topFactor = 'suspicious/heard-then-saw'
            if UPDATE.cfg.debugLogging == true then
                if requiemDebugEnabled() then print(string.format(
                    '[Requiem:ThreatObserver] %s [%s] SUSPICIOUS -> CONFIRMED | turned to sound and saw player | response=%s',
                    UPDATE.actorName(), tostring(self.recordId or ''), UPDATE.resolveResponseProfile()
                )) end
            end
        elseif not searchingActive and not visualContact
            and (lastKnownSource == 'sound' or lastKnownSource == 'group') and lastKnownPosition
            and detectionScore >= UPDATE.number(UPDATE.cfg.suspiciousThreshold, 15.0)
        then
            UPDATE.beginSuspiciousInvestigation()
            if UPDATE.suspiciousInvestigationReady() then
                detectionScore = math.max(
                    detectionScore,
                    UPDATE.number(UPDATE.cfg.searchingThreshold, 40.0) + UPDATE.number(UPDATE.cfg.searchLatchScoreMargin, 2.0)
                )
                currentState = UPDATE.STATE.SEARCHING
                topFactor = 'suspicious/heard-no-visual'
                if UPDATE.cfg.debugLogging == true then
                    if requiemDebugEnabled() then print(string.format(
                        '[Requiem:ThreatObserver] %s [%s] SUSPICIOUS -> SEARCHING | turned to sound, no visual contact',
                        UPDATE.actorName(), tostring(self.recordId or '')
                    )) end
                end
            else
                currentState = UPDATE.STATE.SUSPICIOUS
                topFactor = 'suspicious/turn-to-sound'
            end
        elseif currentState ~= UPDATE.STATE.SUSPICIOUS then
            UPDATE.resetSuspiciousInvestigation()
        end

        -- v0.96z9: Requiem Invisibility cannot be visually confirmed, so hostile
        -- attack-on-confirm actors may instead confirm the target through strong
        -- hearing evidence. The Combat package is then leashed to continuing
        -- sound; silence drops it back to SEARCHING at the last heard point.
        local response = UPDATE.resolveResponseProfile()
        local hearingCombatThreshold = math.max(
            UPDATE.number(UPDATE.cfg.suspiciousThreshold, 15.0),
            UPDATE.number(UPDATE.cfg.invisibilityHearingCombatThreshold, UPDATE.number(UPDATE.cfg.searchingThreshold, 40.0))
        )
        if invisibilityActive
            and invisibilityCombatCompatible
            and UPDATE.cfg.invisibilityHearingCombatEnabled ~= false
            and response == UPDATE.RESPONSE_PROFILE.ATTACK_ON_CONFIRM
            and lastKnownSource == 'sound' and lastKnownPosition
            -- v0.96z11: stale sound memory may sustain SEARCHING, but it must
            -- never re-open Combat by itself. Reacquisition requires a fresh,
            -- currently audible player cue on this poll.
            and noiseRate > 0.0
            and detectionScore >= hearingCombatThreshold
            and soundMemoryAge <= soundMemoryHoldSeconds
        then
            UPDATE.resetWarningState()
            if UPDATE.startRequiemCombat(player, 'invisibility-hearing-confirmed') then
                UPDATE.hearingCombat.active = true
                UPDATE.hearingCombat.silentElapsed = 0.0
                currentState = UPDATE.STATE.COMBAT
                topFactor = 'invisibility/hearing-confirmed-combat'
                if UPDATE.cfg.debugLogging == true then
                    if requiemDebugEnabled() then print(string.format(
                        '[Requiem:ThreatObserver] %s [%s] HEARING CONFIRMED INVISIBLE TARGET -> COMBAT | score=%.1f threshold=%.1f source=%s',
                        UPDATE.actorName(), tostring(self.recordId or ''), detectionScore, hearingCombatThreshold, tostring(lastKnownSource)
                    )) end
                end
            end
        end

        -- The disposable debug target remains fixed before reaction; ordinary world
        -- actors use the same SUSPICIOUS/SEARCHING behavior without the fixture lock.
        UPDATE.syncDebugFixtureLock(currentState)

        -- v0.96z24: SEARCHING is real behavior for ordinary hostile actors. Requiem
        -- temporarily walks to the last-known point and inspects it, then restores
        -- normal AI. Shared group clues use the same path but never confirm Combat.
        if currentState == UPDATE.STATE.SEARCHING and lastKnownPosition then
            searchTop, lastKnownDistance = UPDATE.updateSearching(dt, player, visualContact, distance)
            if currentState == UPDATE.STATE.SEARCHING then topFactor = searchTop or topFactor end
        elseif currentState ~= UPDATE.STATE.SEARCHING and searchingActive then
            UPDATE.resetSearchState(false)
        end

        -- Direct visual contact progresses to confirmed detection with no fake
        -- SEARCHING phase. The response profile then decides immediate Combat
        -- versus WARNING/TERRITORIAL stand-off behavior.
        local warningTop = nil
        if currentState == UPDATE.STATE.WARNING then
            if response == UPDATE.RESPONSE_PROFILE.ATTACK_ON_CONFIRM then
                UPDATE.resetWarningState()
                if UPDATE.startRequiemCombat(player, 'confirmed-detection') then
                    currentState = UPDATE.STATE.COMBAT
                    warningTop = 'response/attack-on-confirm'
                else
                    warningTop = 'response/attack-failed'
                end
                topFactor = warningTop
            elseif UPDATE.cfg.warningEnabled ~= false then
                warningTop, radialSpeed, retreating = UPDATE.updateWarning(player, distance, los, dt)
                topFactor = warningTop or topFactor
            end
        elseif currentState < UPDATE.STATE.WARNING then
            UPDATE.resetWarningState()
        end

        if retreatReleased then
            topFactor = 'warning-retreat/de-escalation'
        elseif searchReacquiredVisual then
            topFactor = 'search/reacquired'
        elseif not warningTop and not searchTop and currentState ~= UPDATE.STATE.COMBAT then
            if visualRate >= noiseRate and visualRate > 0.0 then
                topFactor = 'visual'
            elseif noiseRate > 0.0 then
                topFactor = 'movement/noise'
            elseif not los and distance <= maxVisualDistance then
                topFactor = 'blocked LoS'
            elseif not front and distance <= maxVisualDistance then
                topFactor = 'outside FOV'
            else
                topFactor = 'decay'
            end
        end

        visualContactLastPoll = visualContact and not retreatReleased
        if retreatReleased then
            lastVisualConfidence = 0.0
        end
    else
        UPDATE.hearingCombat.active = false
        UPDATE.hearingCombat.silentElapsed = 0.0
        UPDATE.clearSoundMemory()
        visualContactLastPoll = false
        lastVisualConfidence = 0.0
        detectionScore = UPDATE.clamp(detectionScore - UPDATE.number(UPDATE.cfg.decayPerSecond, 10.0) * dt, 0.0, 100.0)
        currentState = UPDATE.stateFromEvidence(detectionScore, false)

        -- Neutral NPCs still build perception confidence for the Sneak Eye.
        -- Creatures that are not hostile are ignored as civilian witnesses.
        if UPDATE.NPC.objectIsInstance(self) and visualRate > 0.0 then
            awarenessScore = UPDATE.clamp(awarenessScore + visualRate * dt, 0.0, 100.0)
            topFactor = 'neutral/visual-awareness'
        else
            awarenessScore = UPDATE.clamp(awarenessScore - UPDATE.number(UPDATE.cfg.decayPerSecond, 10.0) * dt, 0.0, 100.0)
            topFactor = 'non-hostile'
        end
    end

    -- Hostile awareness is exactly the same confidence used by Threat State.
    -- This keeps the eye and the actual detection state from drifting apart.
    if hostileCandidate or provokedByPlayer then
        awarenessScore = detectionScore
    end
    local awarenessDetected = visualContact
        and awarenessScore >= UPDATE.number(UPDATE.cfg.warningThreshold, UPDATE.number(UPDATE.cfg.detectedThreshold, 75.0))

    UPDATE.syncThreatStance(engineCombat)
    if hostileCandidate and not engineCombat then UPDATE.maybeBroadcastGroupAlert() end

    local details = {
        dt = dt,
        engineCombat = engineCombat,
        hostileCandidate = hostileCandidate,
        fight = fight,
        originalFight = debugOriginalFight or fight,
        responseProfile = UPDATE.resolveResponseProfile(),
        behavior = UPDATE.resolveResponseProfile(), -- compatibility alias for older player-side HUDs
        warningElapsed = warningElapsed,
        warningGrace = UPDATE.warningGraceSeconds(),
        retreating = retreating,
        radialSpeed = radialSpeed,
        searchPhase = searchPhase,
        searchElapsed = searchElapsed,
        lastKnownDistance = lastKnownDistance,
        lastKnownSource = lastKnownSource,
        distance = distance,
        lineOfSight = los,
        inFront = front,
        visualContact = visualContact,
        invisibilityActive = invisibilityActive,
        invisibilityMagnitude = invisibilityMagnitude,
        invisibilitySource = invisibilitySource,
        invisibilityCombatCompatible = invisibilityCombatCompatible,
        hearingCombat = UPDATE.hearingCombat.active == true,
        awarenessScore = awarenessScore,
        awarenessVisualContact = visualContact,
        awarenessDetected = awarenessDetected,
        visibilityFactor = visibility,
        lightingSource = type(playerStealthProfile.lighting) == 'table' and playerStealthProfile.lighting.source or 'fallback',
        lightingAmbient = type(playerStealthProfile.lighting) == 'table' and UPDATE.number(playerStealthProfile.lighting.ambient, 0.0) or visibility,
        lightingLocalContribution = type(playerStealthProfile.lighting) == 'table' and UPDATE.number(playerStealthProfile.lighting.localLightContribution, 0.0) or 0.0,
        lightingLocalCount = type(playerStealthProfile.lighting) == 'table' and UPDATE.number(playerStealthProfile.lighting.localLightCount, 0.0) or 0.0,
        lightingCarried = type(playerStealthProfile.lighting) == 'table' and playerStealthProfile.lighting.carriedLight == true or false,
        lightingSunPercentage = type(playerStealthProfile.lighting) == 'table' and UPDATE.number(playerStealthProfile.lighting.sunPercentage, 0.0) or 0.0,
        lightingSunVisibility = type(playerStealthProfile.lighting) == 'table' and UPDATE.number(playerStealthProfile.lighting.sunVisibility, 0.0) or 0.0,
        movementFactor = move,
        movementSpeed = movement.speed,
        noiseMode = noiseMode,
        noiseModeMultiplier = noiseModeMultiplier,
        noiseOcclusionFactor = noiseOcclusion,
        noiseBlocked = noiseBlocked,
        noiseArmorWeight = noiseArmorWeight,
        noiseArmorMultiplier = noiseArmorMultiplier,
        noiseStealthMultiplier = noiseStealthMultiplier,
        spellNoiseMultiplier = spellNoiseMultiplier,
        spellNoiseSpellId = spellNoiseSpellId,
        spellNoiseSchool = spellNoiseSchool,
        weaponNoiseMultiplier = weaponNoiseMultiplier,
        weaponNoiseClass = weaponNoiseClass,
        weaponNoiseRecordId = weaponNoiseRecordId,
        soundMemoryAge = soundMemoryAge,
        soundMemoryHoldSeconds = soundMemoryHoldSeconds,
        soundMemoryFloor = soundMemoryFloor,
        soundMemoryLastDistance = soundMemoryLastDistance,
        sneaking = playerStealthProfile.sneaking == true,
        sneakBaseSkill = UPDATE.number(playerStealthProfile.baseSkill, 0.0),
        sneakEffectiveSkill = UPDATE.number(playerStealthProfile.effectiveSkill, 0.0),
        sneakDetectionMultiplier = sneakVisualMultiplier,
        fovFactor = fovFactor,
        visualRate = visualRate,
        proximityVisualRate = proximityVisualRate,
        noiseRate = noiseRate,
        topFactor = topFactor,
    }

    local changed = currentState ~= lastSentState
    UPDATE.sendPulse(player, details, changed)
    if changed then lastSentState = currentState end
    UPDATE.logState(details)
end

local function onConjurationBindOwner(data)
    data = type(data) == 'table' and data or {}
    local owner = data.owner
    if owner and owner.isValid and owner:isValid() then
        requiemSummonOwnerId = owner.id
        detectionScore = 0.0
        awarenessScore = 0.0
        currentState = STATE.UNAWARE
        requiemCombatStarted = false
        hearingCombat.active = false
        hearingCombat.silentElapsed = 0.0
        provokedByPlayer = false
        resetWarningState()
        resetSearchState(true)
        if AI and AI.removePackages then
            pcall(AI.removePackages, 'Combat')
            pcall(AI.removePackages, 'Pursue')
        end
        if cfg.debugLogging == true then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:ThreatObserver] SUMMON OWNER EXCLUDED | actor=%s | owner=%s | instance=%s',
                tostring(self.id), tostring(owner.id), tostring(data.instanceId or '?')
            )) end
        end
    end
end

local function onUpdate(dt)
    -- Dedicated Requiem summons are followers, never observers/hostiles toward
    -- the player who owns them. Their separate summon AI guard still allows
    -- normal combat against enemies.
    if requiemSummonOwnerId ~= nil then return end
    if cfg.enabled == false then return end
    if not Actor.isInActorsProcessingRange(self) then return end

    updatePostWarningSheatheControl(dt)
    if warningManualControlActive and warningPoseActive then
        updateWarningFacing(findPlayer(), dt)
    end
    if searchManualControlActive and searchPhase == 'inspect' then
        updateSearchLook(dt)
    end
    if suspiciousInvestigateActive then
        updateSuspiciousTurn(dt)
    end

    pollElapsed = pollElapsed + number(dt, 0.0)
    local interval = math.max(0.05, number(cfg.pollSeconds, 0.20))
    if pollElapsed < interval then return end

    local elapsed = pollElapsed
    pollElapsed = 0.0
    updateObserver(elapsed)
end

local function onDebugHostile(value)
    debugForceHostile = value == true or (type(value) == 'table' and value.enabled == true)
    responseProfileOverride = nil
    if debugForceHostile then
        if type(value) == 'table' then
            responseProfileOverride = normalizeResponseProfile(value.responseProfile)
                or normalizeResponseProfile(value.behavior)
        end
        responseProfileOverride = responseProfileOverride
            or normalizeResponseProfile(((cfg.testBootstrap or {}).responseProfile))
            or RESPONSE_PROFILE.TERRITORIAL
    end
    if debugForceHostile then
        -- AI stats are writable only from the actor's own local script.
        -- Do the test-only passivity override here, not in the global bootstrap.
        forceLocalTestFight()
        if type(value) == 'table' and tonumber(value.testHealth) then
            local health = Actor.stats.dynamic.health(self)
            if health then
                local requested = math.max(1.0, tonumber(value.testHealth) or 1.0)
                health.current = math.min(tonumber(health.current) or requested, requested)
            end
        end
        acquireDebugFixtureLock()
    else
        releaseDebugFixtureLock('debug-hostile-off')
    end
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:ThreatObserver] debug hostile override %s for %s [%s] | response=%s | originalFight=%.1f | fixture=%s',
            tostring(debugForceHostile), actorName(), tostring(self.recordId or ''), tostring(resolveResponseProfile()), number(debugOriginalFight, 0.0),
            tostring(type(value) == 'table' and value.fixtureLabel or '-')
        )) end
    end
end

if I.Combat and I.Combat.addOnHitHandler then
    I.Combat.addOnHitHandler(function(attack)
        local attacker = attack and attack.attacker or nil
        if attacker and objectValid(attacker) and attacker.type == Player then
            provokedByPlayer = true
            if cfg.debugLogging == true then
                if requiemDebugEnabled() then print(string.format(
                    '[Requiem:ThreatObserver] %s [%s] PROVOKED BY PLAYER HIT',
                    actorName(), tostring(self.recordId or '')
                )) end
            end
        end
    end)
end

-- v0.96z1 victim-local awareness API. Combat reads this snapshot at the instant
-- the hit reaches the victim, so sneak attacks are resolved against the actual
-- target rather than against the player's aggregate eye state.
local function getAwarenessSnapshot()
    return {
        version = 1,
        stateLevel = currentState,
        state = STATE_NAME[currentState] or 'UNAWARE',
        detectionScore = detectionScore,
        awarenessScore = awarenessScore,
        visualContact = visualContactLastPoll == true,
        invisibilityActive = playerStealthProfile.invisibilityActive == true,
        hearingCombat = hearingCombat.active == true,
        lastVisualConfidence = lastVisualConfidence,
        lastKnownSource = lastKnownSource,
        searchPhase = searchPhase,
        searching = searchingActive == true,
        provokedByPlayer = provokedByPlayer == true,
        playerProfile = playerStealthProfile,
    }
end

return {
    interfaceName = 'RequiemStealthObserver',
    interface = {
        version = 1,
        STATE = STATE,
        getAwarenessSnapshot = getAwarenessSnapshot,
        getPlayerStealthProfile = function() return playerStealthProfile end,
    },
    engineHandlers = {
        onUpdate = onUpdate,
        onInit = function()
            requestPlayerStealthProfile()
        end,
        onLoad = function()
            requestPlayerStealthProfile()
            detectionScore = 0.0
            clearSoundMemory()
            currentState = STATE.UNAWARE
            pollElapsed = 0.0
            pulseElapsed = 0.0
            lastLoggedState = nil
            lastSentState = nil
            deadClearSent = false
            requiemCombatStarted = false
            hearingCombat.active = false
            hearingCombat.silentElapsed = 0.0
            provokedByPlayer = false
            warningRetreatedLatch = false
            warningRetreatLatchLastDistance = nil
            releasePostWarningSheatheControl()
            resetWarningState()
            resetSearchState(true)
            visualContactLastPoll = false
            lastVisualConfidence = 0.0
            pendingGroupAlert = nil
            lastGroupAlertBroadcastTime = -1000000.0
        end,
        onInactive = function()
            detectionScore = 0.0
            clearSoundMemory()
            currentState = STATE.UNAWARE
            pollElapsed = 0.0
            pulseElapsed = 0.0
            lastLoggedState = nil
            lastSentState = nil
            deadClearSent = false
            requiemCombatStarted = false
            hearingCombat.active = false
            hearingCombat.silentElapsed = 0.0
            provokedByPlayer = false
            warningRetreatedLatch = false
            warningRetreatLatchLastDistance = nil
            releasePostWarningSheatheControl()
            resetWarningState()
            resetSearchState(true)
            visualContactLastPoll = false
            lastVisualConfidence = 0.0
            pendingGroupAlert = nil
            lastGroupAlertBroadcastTime = -1000000.0
        end,
    },
    eventHandlers = {
        [EVENT_DEBUG_HOSTILE] = onDebugHostile,
        RequiemPlayerStealthProfileSnapshot = onPlayerStealthProfile,
        [EVENT_GROUP_ALERT] = queueGroupAlert,
        RequiemConjurationBindOwner = onConjurationBindOwner,
    },
}
