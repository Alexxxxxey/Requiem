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
local questDuels = require('scripts.Requiem.quest_duel_rules')

local Actor = types.Actor
local NPC = types.NPC
local Creature = types.Creature
local Player = types.Player
local AI = I.AI
local cfg = balance.stealthPrototype or {}
local greeting = NPC.objectIsInstance(self)
    and require('scripts.Requiem.npc_greeting').new(self, Actor, core, cfg.nativeGreeting, AI)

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
local predator = nil -- Optional tactic inside this observer; shares its control ownership.
local nativeContact
local smallAnimal = nil -- Exact animal response; shares perception and the ground/flight runner.
local requiemSummonOwnerId = nil -- Requiem-owned summons never treat their summoner as a stealth/threat target.
local warningElapsed = 0.0
local warningEntryDistance = nil
local warningLastDistance = nil
local warningPoseActive = false
local warningManualControlActive = false
local postWarningSheatheControlActive = false
local postWarningSheatheRemaining = 0.0
local provokedByPlayer = false
local illusionResponseSuppressed = false
local calmProvocationPersistent = false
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
-- Civilian perception is independent from combat/sneak-attack contact.
local awarenessVisualContactLastPoll = false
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
local playerStealthProfileReady = false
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
    playerStealthProfileReady = true
    if predator and data.invisibilityActive==true then predator.release() end
    if smallAnimal and data.invisibilityActive==true then
        local response=smallAnimal.state()
        if response.target and response.target.type==Player then smallAnimal.release('invisibility') end
    end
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

local function isControlSuppressed()
    local control = I.RequiemIllusionControl
    if control and control.isBedSleeping and control.isBedSleeping() then return true end
    if control and type(control.isControlled) == 'function' then return control.isControlled() == true end
    return illusionResponseSuppressed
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

local function creatureProfile()
    if not Creature.objectIsInstance(self) then return nil end
    return ((balance.creatures or {}).byRecordId or {})[string.lower(tostring(self.recordId or ''))]
end

local function smallAnimalProfile()
    if not Creature.objectIsInstance(self) then return nil end
    local creatures=balance.creatures or {}
    for _,settings in ipairs({creatures.smallAnimals,creatures.cliffRacers}) do
        if settings and settings.enabled==true then
            local name=settings.profilesByRecordId[string.lower(tostring(self.recordId or ''))]
            if name and (not settings.profiles[name].nativeAI or settings.profiles[name].behavior) then
                return settings.profiles[name],settings
            end
        end
    end
end

local function cliffRacerVision()
    if not Creature.objectIsInstance(self) then return nil end
    local settings=(balance.creatures or {}).cliffRacers
    if settings and settings.enabled==true
        and (settings.profilesByRecordId or {})[string.lower(tostring(self.recordId or ''))] then
        return settings.vision
    end
end

local function isTerritorialPredator()
    local profile=creatureProfile()
    return profile and profile.territorialHostile==true and profile.tacticsProfile=='pack_predator'
end

local function resolveResponseProfile()
    local explicit = normalizeResponseProfile(responseProfileOverride)
    if explicit then return explicit end

    if NPC.objectIsInstance(self) then
        return normalizeResponseProfile(cfg.defaultHostileNpcResponseProfile)
            or RESPONSE_PROFILE.ATTACK_ON_CONFIRM
    end
    if Creature.objectIsInstance(self) then
        local small=smallAnimalProfile()
        if small then
            return small.behavior=='aggressive' and RESPONSE_PROFILE.ATTACK_ON_CONFIRM or small.behavior
        end
        local profile = creatureProfile()
        local configured = profile and normalizeResponseProfile(profile.responseProfile)
        if configured then return configured end
        return normalizeResponseProfile(cfg.defaultHostileCreatureResponseProfile)
            or RESPONSE_PROFILE.TERRITORIAL
    end
    return RESPONSE_PROFILE.ATTACK_ON_CONFIRM
end


local function forceLocalTestFight()
    if not debugForceHostile then return end
    if greeting then greeting.release(); greeting.clearDialogue() end
    local ok, err = pcall(function()
        local stat = Actor.stats.ai.fight(self)
        if debugOriginalFight == nil then
            debugOriginalFight = number(stat.modified, number(stat.base, 0.0))
        end
        stat.base = number(((cfg.testBootstrap or {}).testFight), 0.0)

        -- The disposable test actor must not fire a normal Morrowind greeting
        -- before Requiem has demonstrated WARNING/COMBAT.  Keep this confined
        -- to debugForceHostile; world NPC base Hello values are untouched.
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

local function observerVisualRangeFactor()
    local blind = (balance.illusion or {}).blindPenalty or {}
    if type(blind.effectId) ~= 'string' then return 1.0, 0.0 end
    local ok, magnitude = pcall(function()
        local effects = Actor.activeEffects(self)
        local effect = effects and effects:getEffect(blind.effectId)
        return effect and tonumber(effect.magnitude)
    end)
    if not ok or not magnitude or magnitude ~= magnitude
        or magnitude == math.huge or magnitude == -math.huge then return 1.0, 0.0 end
    local maximum = tonumber(blind.maxPower) or 0.0
    local reduction = tonumber(blind.visualDistanceReductionPerPower) or 0.0
    if maximum ~= maximum or maximum == math.huge or maximum == -math.huge
        or reduction ~= reduction or reduction == math.huge or reduction == -math.huge then return 1.0, 0.0 end
    local power = clamp(magnitude, 0.0, math.max(0.0, maximum))
    return clamp(1.0 - power * math.max(0.0, reduction), 0.0, 1.0), power
end

local function visualAutoConfirmReason(distance,visualContact,invisibilityActive,visibility)
    if not playerStealthProfileReady or visualContact~=true or invisibilityActive then return nil end
    local rangeFactor=observerVisualRangeFactor()
    if rangeFactor<=0 then return nil end
    local close=math.max(0,number(cfg.proximityAutoConfirmDistance,160.0))*rangeFactor
    if close>0 and distance<=close then return 'point-blank' end
    local exposed=math.max(0,number(cfg.exposedAutoConfirmDistance,0))*rangeFactor
    local vision=cliffRacerVision()
    if vision then
        exposed=math.max(exposed,number(vision.exposedAutoConfirmDistance,0)*rangeFactor)
        if number(visibility,0)<number(vision.exposedMinimumVisibility,0) then exposed=0 end
    end
    if isTerritorialPredator() then
        exposed=math.max(exposed,balance.creatures.predatorTactics.exposedAutoConfirmDistance*rangeFactor)
    end
    if exposed>0 and distance<=exposed then
        if playerStealthProfile.sneaking~=true then return 'exposed' end
        -- Explicit current mastery only: incomplete/initial profiles retain the
        -- ordinary acquisition path, never infer a missing perk from no data.
        if cfg.untrainedVisualAutoConfirmEnabled~=false and playerStealthProfile.sneakMastery==false then
            return 'untrained-sneak'
        end
    end
end

local function confirmVisualScore(score,reason,distance)
    if not reason then return score end
    local confirmed=number(cfg.warningThreshold,number(cfg.detectedThreshold,75.0))+1.0
    if score<confirmed and cfg.debugLogging==true and requiemDebugEnabled() then
        print(string.format('[Requiem:ThreatObserver] %s [%s] VISUAL CONFIRM | reason=%s | dist=%.0f | sneak=%s',
            actorName(),tostring(self.recordId or ''),reason,distance,tostring(playerStealthProfile.sneaking==true)))
    end
    return math.max(score,confirmed)
end

local function playerFovFactor(player)
    local vision=cliffRacerVision()
    local arcDegrees = number(vision and vision.visualArcDegrees,number(cfg.visualArcDegrees, 150.0))
    local edgeMultiplier = number(cfg.visualEdgeMultiplier, 0.60)
    local centerMultiplier = number(cfg.visualCenterMultiplier, 1.70)

    local ok, relative = pcall(function()
        if vision then
            -- A flyer can look down without pitching its whole body at the
            -- observer. Use its horizontal heading for the species' wide eye
            -- cone, including a target directly below or above the body.
            local delta=player.position-self.position
            local yaw=self.rotation:getYaw()
            return {x=delta.x*math.cos(yaw)-delta.y*math.sin(yaw),
                y=delta.x*math.sin(yaw)+delta.y*math.cos(yaw)}
        end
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
        if not vision and relative.y <= 0.0 then return false, 0.0 end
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
    if warningManualControlActive or (not debugForceHostile and not isTerritorialPredator()) then return end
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
        local point=isTerritorialPredator() and lastKnownPosition or player.position
        return self.rotation:inverse() * (point - self.position)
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
    if questDuels.managesPair(self,player) then return false end
    if isControlSuppressed() then return false end
    local poisonFixture = I.RequiemWeaponPoisonTestActor
    if poisonFixture and poisonFixture.isPassive() then return false end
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

local function setControlSuppressed(value)
    value = value == true
    if illusionResponseSuppressed == value then return end
    illusionResponseSuppressed = value
    if value then
        if predator then predator.release() end
        if smallAnimal then smallAnimal.release('illusion-control') end
        if nativeContact then nativeContact.inactive() end
        if provokedByPlayer then calmProvocationPersistent = true end
        -- Release only controls owned by this observer. resetSearchState also
        -- removes legacy debug Travel/Pursue packages and is not a Calm API.
        resetSuspiciousInvestigation()
        releaseSearchManualControl()
        searchingActive = false
        searchPhase = 'none'
        searchElapsed = 0.0
        searchPhaseElapsed = 0.0
        resetWarningState()
        releasePostWarningSheatheControl()
        releaseDebugFixtureLock('calmed')
        requiemCombatStarted = false
        hearingCombat.active = false
        hearingCombat.silentElapsed = 0.0
        currentState = math.min(currentState, STATE.WARNING)
    else
        -- Resume ordinary evidence/hostility policy on the next frame.
        pollElapsed = math.max(pollElapsed, number(cfg.pollSeconds, 0.20))
    end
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

    if debugForceHostile or isTerritorialPredator() then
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

    local attackDistance = isTerritorialPredator()
        and balance.creatures.predatorTactics.warningAttackDistance or number(cfg.warningAttackDistance, 450.0)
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
        blindnessPower = details.blindnessPower or 0.0,
        visualRangeMultiplier = details.visualRangeMultiplier or 1.0,
        noiseRate = details.noiseRate or 0.0,
        -- A sound cue never grants vision. Coordinates are sampled only by the
        -- existing audible-evidence channel, not by movement/AI consumers.
        heardX = details.heardX, heardY = details.heardY, heardZ = details.heardZ,
        propertyAttention = details.propertyAttention, -- HUD-only resident reaction/search metadata.
        topFactor = details.topFactor or 'none',
        ttl = number(cfg.pulseTtlSeconds, 0.90),
    })
end

local function logState(details)
    if cfg.debugLogging ~= true or lastLoggedState == currentState then return end
    lastLoggedState = currentState
    if requiemDebugEnabled() then print(string.format(
        '[Requiem:ThreatObserver] %s [%s] -> %s | score=%.1f dist=%.0f LoS=%s front=%s visualContact=%s invis=%s(%.1f/%s safe=%s) hearingCombat=%s fov=%.2f vis=%.2f move=%.2f speed=%.0f noiseMode=%s x%.2f spell=%.2f(%s/%s) weapon=%.2f(%s/%s) occ=%.2f armor=%.1f x%.2f muffle=%.2f sneak=%s skill=%.0f eff=%.0f detectx=%.2f visual=%.1f/s prox=%.1f/s noise=%.1f/s mem=%.1f/%.1fs floor=%.1f Fight=%.1f origFight=%.1f response=%s warn=%.1f/%.1fs search=%s %.1fs lkp=%s:%.0f engineCombat=%s debugHostile=%s blind=%.1f visualRangex=%.2f',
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
        tostring(details.engineCombat == true), tostring(debugForceHostile == true),
        number(details.blindnessPower, 0.0), number(details.visualRangeMultiplier, 1.0)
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
-- Shared read-only visual calculation. The ordinary observer and action-time
-- witnesses use the same geometry/rates; this does not advance confidence or AI.
local function visualPerception(deps, player, distance, visibility, move, sneakVisualMultiplier, invisibilityActive, openAction)
    local front, los, visualRate, proximityVisualRate, fovFactor = false, false, 0.0, 0.0, 0.0
    local rangeFactor, blindnessPower = deps.observerVisualRangeFactor()
    local vision=deps.cliffRacerVision()
    local maxVisualDistance = math.max(1.0,deps.number(vision and vision.maxVisualDistance,
        deps.number(deps.cfg.maxVisualDistance,2500.0)))*rangeFactor
    -- Do not clamp the reduced range back to one unit: complete blindness has
    -- no visual contact, including open actions and the point-blank floor.
    if maxVisualDistance > 0.0 and distance <= maxVisualDistance then
        front, fovFactor = deps.playerFovFactor(player)
        los = deps.hasLineOfSight(player)
        -- Open actions are witnessed around the actor, like an ordinary assault.
        -- Only the action-time API requests this override; the observer's cone,
        -- confidence and combat/sneak-attack evidence keep their existing rules.
        if openAction == true and not front then
            front = true
            fovFactor = deps.number(deps.cfg.visualEdgeMultiplier, 0.60)
        end
        if front and los and not invisibilityActive and (openAction ~= true or visibility > 0.0) then
            local distanceFactor = deps.clamp(1.0 - distance / maxVisualDistance, 0.0, 1.0)
            local stationaryVisual = deps.number(deps.cfg.stationaryVisualMultiplier, 0.78)
            local movementVisual = stationaryVisual + (1.0 - stationaryVisual) * move
            visualRate = deps.number(deps.cfg.visualGainPerSecond, 42.0)
                * distanceFactor * visibility * movementVisual * fovFactor * sneakVisualMultiplier
                * deps.number(vision and vision.visualGainMultiplier,1)

            -- Ordinary Sneak cannot erase close vision. This retains the existing
            -- floor, including facing, LoS, darkness and true Invisibility gates.
            if deps.cfg.proximityVisualFloorEnabled ~= false then
                local floorDistance = math.max(1.0, deps.number(deps.cfg.proximityVisualFloorDistance, 300.0))*rangeFactor
                if floorDistance > 0.0 and distance <= floorDistance then
                    local t = deps.clamp(1.0 - distance / floorDistance, 0.0, 1.0)
                    local exponent = math.max(0.1, deps.number(deps.cfg.proximityVisualFloorExponent, 1.5))
                    local floorVisibility = math.max(visibility, deps.number(deps.cfg.proximityVisualFloorVisibilityMinimum, 0.35))
                    proximityVisualRate = deps.number(deps.cfg.proximityVisualFloorRatePointBlank, 140.0)
                        * (t ^ exponent) * floorVisibility * fovFactor
                    visualRate = math.max(visualRate, proximityVisualRate)
                end
            end
        end
    end
    return front, los, visualRate, proximityVisualRate, fovFactor,
        front and los and visualRate > 0.0, maxVisualDistance, rangeFactor, blindnessPower
end

local UPDATE = {
    Actor = Actor,
    questDuels = questDuels,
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
    observerVisualRangeFactor = observerVisualRangeFactor,
    cliffRacerVision = cliffRacerVision,
    visualAutoConfirmReason = visualAutoConfirmReason,
    confirmVisualScore = confirmVisualScore,
    playerFovFactor = playerFovFactor,
    hasLineOfSight = hasLineOfSight,
    playerLightingVisibilityFactor = playerLightingVisibilityFactor,
    movementNoiseProfile = movementNoiseProfile,
    visualPerception = visualPerception,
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
    isControlSuppressed = isControlSuppressed,
    isTerritorialPredator = isTerritorialPredator,
}

local function updateObserver(dt)
    local player = UPDATE.findPlayer()
    local managedPair = UPDATE.questDuels.managesPair(self,player)
    if managedPair then
        -- Sanctioned punches are not an ordinary assault. Also discard a
        -- provocation that existed before enrollment rather than retry Combat
        -- every poll against the duel owner's saved ceasefire.
        provokedByPlayer = false
        calmProvocationPersistent = false
        pendingGroupAlert = nil
        UPDATE.hearingCombat.active = false
        UPDATE.hearingCombat.silentElapsed = 0.0
    end
    local calmed = UPDATE.isControlSuppressed()

    -- Dead actors can keep an engine Combat package/target for part of the
    -- death process. They must never keep Requiem Threat active. Clear this
    -- observer explicitly once health reaches zero, then ignore it.
    if UPDATE.Actor.isDead(self) then
        if predator then predator.observe(nil) end
        if smallAnimal then smallAnimal.release('dead') end
        if not deadClearSent then
            detectionScore = 0.0
            awarenessScore = 0.0
            awarenessVisualContactLastPoll = false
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
        if predator then predator.observe(nil) end
        if smallAnimal then smallAnimal.observe(nil,dt) end
        if UPDATE.isTerritorialPredator() then UPDATE.resetWarningState() end
        if UPDATE.hearingCombat.active and UPDATE.AI and UPDATE.AI.removePackages then pcall(UPDATE.AI.removePackages, 'Combat') end
        UPDATE.hearingCombat.active = false
        UPDATE.hearingCombat.silentElapsed = 0.0
        requiemCombatStarted = false
        if not calmed then UPDATE.resetSearchState(true) end
        UPDATE.clearSoundMemory()
        awarenessVisualContactLastPoll = false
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

    local engineCombat = not calmed and UPDATE.combatTargetsPlayer(player)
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
    local hostileCandidate = engineCombat or (not managedPair and (
        debugForceHostile
        or UPDATE.isTerritorialPredator()
        or (smallAnimal and smallAnimalProfile().attacksEnabled==true)
        or fight >= UPDATE.number(UPDATE.cfg.minimumHostileFight, 80.0)))

    if not managedPair and not calmed and not smallAnimal then UPDATE.applyPendingGroupAlert(hostileCandidate) end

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

    -- The same perception formula serves neutral awareness and hostile detection.
    local maxVisualDistance, visualRangeMultiplier, blindnessPower
    front, los, visualRate, proximityVisualRate, fovFactor, visualContact, maxVisualDistance, visualRangeMultiplier, blindnessPower =
        UPDATE.visualPerception(UPDATE, player, distance, visibility, move, sneakVisualMultiplier, invisibilityActive)

    -- Hearing stays live for hostile tracking and emits perception-only cues for
    -- neutral NPCs. Only the scoped property-watch consumer reacts to civilian cues.
    local maxNoiseDistance = math.max(1.0, UPDATE.number(UPDATE.cfg.maxNoiseDistance, 1800.0))
    if (hostileCandidate or smallAnimal or (playerStealthProfileReady and UPDATE.NPC.objectIsInstance(self))) and distance <= maxNoiseDistance
        and (noiseModeMultiplier > 0.0 or spellNoiseMultiplier > 0.0 or weaponNoiseMultiplier > 0.0) then
        local proximity = UPDATE.clamp(1.0 - distance / maxNoiseDistance, 0.0, 1.0)
        noiseOcclusion, noiseBlocked = UPDATE.soundOcclusionFactor(player)
        local hearingBase = UPDATE.number(UPDATE.cfg.hearingGainPerSecond, UPDATE.number(UPDATE.cfg.movementNoiseGainPerSecond, 24.0))
        local movementNoiseRate = stealthNoise.movementRate(hearingBase,proximity,noiseModeMultiplier,noiseBaseMultiplier,noiseOcclusion)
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

    if calmed then
        -- Perception remains live; Mental control suspends responses, not awareness.
        local gain = visualRate + noiseRate
        if gain > 0.0 then
            detectionScore = UPDATE.clamp(detectionScore + gain * dt, 0.0, 100.0)
            detectionScore = UPDATE.confirmVisualScore(detectionScore,
                UPDATE.visualAutoConfirmReason(distance, visualContact, invisibilityActive, visibility), distance)
        else
            detectionScore = UPDATE.clamp(detectionScore - UPDATE.number(UPDATE.cfg.decayPerSecond, 10.0) * dt, 0.0, 100.0)
        end
        currentState = UPDATE.stateFromEvidence(detectionScore, visualContact)
        visualContactLastPoll = visualContact
        lastVisualConfidence = visualContact and detectionScore or 0.0
        awarenessScore = detectionScore
        topFactor = 'illusion/control'
    elseif smallAnimal then
        -- Reuse the ordinary sight/hearing evidence. Species response changes
        -- neither stealth nor native physical contact/disease resolution.
        local gain=visualRate+noiseRate
        detectionScore=UPDATE.clamp(detectionScore+(gain>0 and gain
            or -UPDATE.number(UPDATE.cfg.decayPerSecond,10))*dt,0,100)
        detectionScore=UPDATE.confirmVisualScore(detectionScore,
            UPDATE.visualAutoConfirmReason(distance,visualContact,invisibilityActive,visibility),distance)
        local point,facing
        if visualContact or noiseRate>0 then
            local perceived=player.position
            point=util.vector3(perceived.x,perceived.y,perceived.z)
        end
        if visualContact then
            local forward=player.rotation*util.vector3(0,1,0)
            facing=atan2(-forward.x,forward.y)
        end
        local response=smallAnimal.observe({target=player,point=point,facing=facing,
            visualContact=playerStealthProfileReady and visualContact,
            confirmed=playerStealthProfileReady and detectionScore>=UPDATE.number(UPDATE.cfg.warningThreshold,75),
            heard=playerStealthProfileReady and noiseRate>0
                and detectionScore>=UPDATE.number(UPDATE.cfg.suspiciousThreshold,15),
            engineCombat=engineCombat,calmed=false},dt)
        engineCombat=UPDATE.combatTargetsPlayer(player)
        requiemCombatStarted=engineCombat
        hostileCandidate=smallAnimalProfile().attacksEnabled==true
        currentState=response.target==player and response.mode=='combat' and UPDATE.STATE.COMBAT
            or response.target==player and (response.mode=='flee' or response.mode=='aware'
                or response.mode=='yield' or response.mode=='settle') and UPDATE.STATE.WARNING
            or UPDATE.stateFromEvidence(detectionScore,visualContact)
        awarenessScore=detectionScore
        visualContactLastPoll=visualContact
        lastVisualConfidence=visualContact and detectionScore or 0
        topFactor='small-animal/'..response.mode..'/'..tostring(response.reason or '')
        UPDATE.hearingCombat.active=false
        UPDATE.hearingCombat.silentElapsed=0
    elseif engineCombat or hearingCombatAuthority then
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
                local rearm=UPDATE.isTerritorialPredator() and balance.creatures.predatorTactics.warningRearmDistance
                    or UPDATE.number(UPDATE.cfg.warningRearmDistance, 1250.0)
                if distance <= rearm then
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
        if not retreatReleased then
            detectionScore=UPDATE.confirmVisualScore(detectionScore,
                UPDATE.visualAutoConfirmReason(distance,visualContact,invisibilityActive,visibility),distance)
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
            -- The same visible-target confirmation applies to civilian witnesses;
            -- it changes awareness only and never makes them hostile.
            awarenessScore=UPDATE.confirmVisualScore(awarenessScore,
                UPDATE.visualAutoConfirmReason(distance,visualContact,invisibilityActive,visibility),distance)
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
    awarenessVisualContactLastPoll = visualContact
    if nativeContact and nativeContact.observe then
        if playerStealthProfileReady and visualContact and currentState==UPDATE.STATE.COMBAT and not calmed then
            local point=player.position
            nativeContact.observe({target=player,point=util.vector3(point.x,point.y,point.z)})
        elseif playerStealthProfileReady and not front and los and visibility>0
            and not invisibilityActive and visualRangeMultiplier>0
            and distance<=UPDATE.cfg.maxVisualDistance*visualRangeMultiplier
            and currentState==UPDATE.STATE.COMBAT and not calmed and nativeContact.keepTurnLeg() then
            -- Finish only the frozen short arc when our own turn loses FOV.
        else nativeContact.observe(nil) end
    end
    if predator then
        if playerStealthProfileReady and visualContact and currentState==UPDATE.STATE.COMBAT and not calmed then
            local point=player.position
            local facing=player.rotation*util.vector3(0,1,0)
            predator.observe({target=player,point=util.vector3(point.x,point.y,point.z),
                facing=atan2(-facing.x,facing.y)})
        elseif playerStealthProfileReady and not front and los and visibility>0
            and not invisibilityActive and visualRangeMultiplier>0
            and distance<=UPDATE.cfg.maxVisualDistance*visualRangeMultiplier
            and currentState==UPDATE.STATE.COMBAT and not calmed and predator.keepTurnLeg() then
            -- FOV-only loss during our own turn retains only the frozen leg.
            -- Perception/Threat still report no visual confirmation.
        else predator.observe(nil) end
    end
    local awarenessDetected = visualContact
        and awarenessScore >= UPDATE.number(UPDATE.cfg.warningThreshold, UPDATE.number(UPDATE.cfg.detectedThreshold, 75.0))

    if not calmed then
        UPDATE.syncThreatStance(engineCombat)
        if hostileCandidate and not engineCombat and not smallAnimal then UPDATE.maybeBroadcastGroupAlert() end
    end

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
        blindnessPower = blindnessPower,
        visualRangeMultiplier = visualRangeMultiplier,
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
    if noiseRate>0 then
        local heard=player.position
        details.heardX,details.heardY,details.heardZ=heard.x,heard.y,heard.z
    end
    -- Read only the watch adapter's current reaction. This field changes eye
    -- presentation, never detection, hostility, perception or AI controls.
    local watch = I.RequiemPropertyWatch
    if watch and type(watch.getAttentionSnapshot)=='function' then
        local ok,attention=pcall(watch.getAttentionSnapshot)
        if ok and type(attention)=='table' and attention.version==1 and attention.player==player
            and (attention.mode=='heard' or attention.mode=='searching') then
            details.propertyAttention=attention.mode
        end
    end
    UPDATE.sendPulse(player, details, changed)
    if changed then lastSentState = currentState end
    UPDATE.logState(details)
end

local function onConjurationBindOwner(data)
    if predator then predator.release() end
    if smallAnimal then smallAnimal.release('summon-owner') end
    data = type(data) == 'table' and data or {}
    local owner = data.owner
    if owner and owner.isValid and owner:isValid() then
        if greeting then greeting.release(); greeting.clearDialogue() end
        requiemSummonOwnerId = owner.id
        detectionScore = 0.0
        awarenessScore = 0.0
        awarenessVisualContactLastPoll = false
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

local theftCrimeRuntime
local function onUpdate(dt)
    if theftCrimeRuntime then theftCrimeRuntime.update() end
    if dt<=0 or (core.isWorldPaused and core.isWorldPaused()) then return end
    local sleeper=I.RequiemIllusionControl
    if sleeper and sleeper.isUsingBed and sleeper.isUsingBed() then
        if greeting then greeting.silence() end
        setControlSuppressed(true)
        pollElapsed=pollElapsed+dt
        if pollElapsed>=cfg.pollSeconds then
            pollElapsed=0
            if not playerStealthProfileReady then requestPlayerStealthProfile()
            elseif cfg.enabled and sleeper.hearsSleepingFootsteps() then
                local player=findPlayer()
                if player and sameSpace(player) then
                    local distance=distanceTo(player)
                    if distance<=balance.nightRest.wakeHearingDistance then
                        local proximity=clamp(1-distance/cfg.maxNoiseDistance,0,1)
                        local rate=stealthNoise.movementRate(cfg.hearingGainPerSecond,proximity,
                            movementNoiseProfile(player).modeMultiplier,playerNoiseProfile(player).baseMultiplier,
                            soundOcclusionFactor(player))
                        if rate>=math.max(cfg.noiseMinimumEffectiveRate,balance.nightRest.wakeNoiseRate) then
                            sleeper.onSleepingFootsteps()
                        end
                    end
                end
            end
        end
        return
    end
    -- Dedicated Requiem summons are followers, never observers/hostiles toward
    -- the player who owns them. Their separate summon AI guard still allows
    -- normal combat against enemies.
    if requiemSummonOwnerId ~= nil or cfg.enabled == false
        or not Actor.isInActorsProcessingRange(self) then
        if greeting then greeting.release(); greeting.clearDialogue() end
        if predator then
            predator.release()
            resetWarningState();resetSearchState(true);resetSuspiciousInvestigation()
        end
        if smallAnimal then smallAnimal.release('observer-inactive') end
        if nativeContact then nativeContact.inactive() end
        return
    end
    -- Every simulation frame, before the slower perception poll. Native Hello
    -- polls at 0.25s; waiting for a stance/profile pulse lets rear greetings start.
    if greeting then
        if debugForceHostile then greeting.release() else greeting.update(findPlayer()) end
    end
    local calmed = isControlSuppressed()
    setControlSuppressed(calmed)
    if not calmed then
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
    end

    pollElapsed = pollElapsed + number(dt, 0.0)
    local interval = math.max(0.05, number(cfg.pollSeconds, 0.20))
    if smallAnimal and cliffRacerVision() and smallAnimal.state().mode=='combat' then
        interval=math.max(0.05,number(balance.creatures.cliffRacers.combatPollSeconds,interval))
    end
    if pollElapsed >= interval then
        local elapsed = pollElapsed
        pollElapsed = 0.0
        -- Profiles are broadcast on changes. An actor returning to the active
        -- area must also request the unchanged current profile before auto-confirm.
        if not playerStealthProfileReady then requestPlayerStealthProfile() end
        updateObserver(elapsed)
    end
    if nativeContact and nativeContact.update then nativeContact.update(dt) end
    if predator then predator.update(dt) end
    if smallAnimal and not calmed then smallAnimal.update(dt) end
    if greeting then
        greeting.faceDialogue(dt, calmed or debugForceHostile or searchManualControlActive
            or suspiciousManualControlActive or warningManualControlActive or postWarningSheatheControlActive
            or debugFixtureLockActive)
    end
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
        if questDuels.managesPair(self,attacker) then return end
        if smallAnimal and attacker and objectValid(attacker)
            and (attacker.type==Player or attacker.type==NPC or attacker.type==Creature) then
            local point=attacker.position
            smallAnimal.provoke(attacker,util.vector3(point.x,point.y,point.z))
            return
        end
        if attacker and objectValid(attacker) and attacker.type == Player then
            provokedByPlayer = true
            if isControlSuppressed() then calmProvocationPersistent = true end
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
    local visualRangeMultiplier, blindnessPower = observerVisualRangeFactor()
    return {
        version = 1,
        stateLevel = currentState,
        state = STATE_NAME[currentState] or 'UNAWARE',
        detectionScore = detectionScore,
        awarenessScore = awarenessScore,
        awarenessVisualContact = awarenessVisualContactLastPoll == true,
        sampleAgeSeconds = pollElapsed,
        playerProfileReady = playerStealthProfileReady,
        blindnessPower = blindnessPower,
        visualRangeMultiplier = visualRangeMultiplier,
        visualContact = visualContactLastPoll == true,
        invisibilityActive = playerStealthProfile.invisibilityActive == true,
        hearingCombat = hearingCombat.active == true,
        lastVisualConfidence = lastVisualConfidence,
        lastKnownSource = lastKnownSource,
        searchPhase = searchPhase,
        searching = searchingActive == true,
        provokedByPlayer = provokedByPlayer == true,
        controlled = isControlSuppressed(),
        calmed = I.RequiemIllusionControl and I.RequiemIllusionControl.isCalmed() == true or false,
        playerProfile = playerStealthProfile,
    }
end

-- Action-time evidence must not wait for the next regular observer poll. Read
-- current geometry/profile without changing scores, timers, pulses or packages.
local function getWitnessVisualEvidence(player)
    local control = I.RequiemIllusionControl
    if control and control.isBedSleeping and control.isBedSleeping() then return nil,true end
    if UPDATE.cfg.enabled == false or not playerStealthProfileReady then return nil,false end
    if not player or not Player.objectIsInstance(player) or UPDATE.findPlayer() ~= player
        or not UPDATE.sameSpace(player) or UPDATE.Actor.isDead(self)
        or not UPDATE.Actor.isInActorsProcessingRange(self) or self.enabled == false
        or requiemSummonOwnerId ~= nil then return nil,true end
    local distance = UPDATE.distanceTo(player)
    local invisibilityActive = playerStealthProfile.invisibilityActive == true
        and UPDATE.cfg.invisibilityBlocksVisualDetection ~= false
    local visibility = UPDATE.playerLightingVisibilityFactor(player)
    local movement = UPDATE.movementNoiseProfile(player)
    local sneakVisualMultiplier = math.max(0.0, UPDATE.number(playerStealthProfile.visualDetectionMultiplier, 1.0))
    local front, los, visualRate, _, _, visualContact, _, visualRangeMultiplier, blindnessPower = UPDATE.visualPerception(UPDATE, player,
        distance, visibility, movement.visualMove, sneakVisualMultiplier, invisibilityActive)
    local openActionVisualRate, openActionVisualContact = 0.0, false
    if playerStealthProfile.sneaking == false then
        local _, _, rate, _, _, contact = UPDATE.visualPerception(UPDATE, player,
            distance, visibility, movement.visualMove, sneakVisualMultiplier, invisibilityActive, true)
        openActionVisualRate, openActionVisualContact = rate, contact
    end
    return {
        distance = distance,
        lineOfSight = los,
        inFront = front,
        visualRate = visualRate,
        blindnessPower = blindnessPower,
        visualRangeMultiplier = visualRangeMultiplier,
        openActionVisualRate = openActionVisualRate,
        openActionVisualContact = openActionVisualContact,
        awarenessVisualContact = visualContact,
        awarenessScore = awarenessScore,
        sampleAgeSeconds = 0,
        awarenessSampleAgeSeconds = pollElapsed,
        cachedAwarenessVisualContact = awarenessVisualContactLastPoll == true,
        visualContact = visualContactLastPoll == true,
        fresh = true,
        playerProfileReady = playerStealthProfileReady,
        sneaking = playerStealthProfile.sneaking == true,
        invisibilityActive = playerStealthProfile.invisibilityActive == true,
        visualAutoConfirmReason = UPDATE.visualAutoConfirmReason(distance, visualContact, invisibilityActive, visibility),
    }
end

-- Read-only ownership bridge; observation adapters must yield before writing
-- controls when a search/warning/debug/conversation owner has taken the actor.
local function getControlOwnershipSnapshot()
    return {
        version = 1,
        ownsControls = searchManualControlActive or suspiciousManualControlActive
            or warningManualControlActive or postWarningSheatheControlActive or debugFixtureLockActive
            or (nativeContact and nativeContact.isOwned and nativeContact.isOwned())
            or (predator and predator.isOwned()) or (smallAnimal and smallAnimal.isOwned())
            or (greeting and greeting.ownsDialogueControls()) or false,
    }
end

if isTerritorialPredator() then
    predator=require('scripts.Requiem.predator_tactics').new(self,nearby,types,util,I,core,
        balance.creatures.predatorTactics,function()
            return searchManualControlActive or suspiciousManualControlActive or warningManualControlActive
                or postWarningSheatheControlActive or debugFixtureLockActive
        end,function(message)
            if balance.creatures.predatorTactics.debugLogging and requiemDebugEnabled() then
                print('[Requiem:Predator] '..tostring(self.recordId)..' ['..tostring(self.id)..'] '..message)
            end
        end)
end

if smallAnimalProfile() then
    local animalProfile,animalSettings=smallAnimalProfile()
    smallAnimal=require('scripts.Requiem.small_animal_behavior').new(self,nearby,types,util,I,core,
        animalSettings,animalProfile,function()
            return searchManualControlActive or suspiciousManualControlActive or warningManualControlActive
                or postWarningSheatheControlActive or debugFixtureLockActive
        end,function(message)
            if animalSettings.debugLogging and requiemDebugEnabled() then
                print('[Requiem:SmallAnimal] '..tostring(self.recordId)..' ['..tostring(self.id)..'] '..message)
            end
        end)
elseif Creature.objectIsInstance(self) then
    local settings=(balance.creatures or {}).smallAnimals
    local name=settings and settings.enabled and settings.profilesByRecordId[self.recordId:lower()]
    if name and settings.profiles[name].nativeAI then
        local profile=require('scripts.Requiem.creature_attack_profiles').resolve(self.recordId)
        local runner
        local function controlsOccupied()
            return searchManualControlActive or suspiciousManualControlActive or warningManualControlActive
                or postWarningSheatheControlActive or debugFixtureLockActive
        end
        local function occupied()
            return controlsOccupied() or isControlSuppressed()
        end
        if profile and (profile.nativeApproachGap or profile.nativeFlightApproach) then
            local nav={}
            for key,value in pairs(settings.navigation) do nav[key]=value end
            for key,value in pairs(settings.bites.navigation) do nav[key]=value end
            for key,value in pairs(profile.navigation or {}) do nav[key]=value end
            runner=require('scripts.Requiem.property_watch_run').new(self,nearby,types,util,I,nav,function(message)
                if settings.debugLogging and requiemDebugEnabled() then print('[Requiem:ScribApproach] '..message) end
            end,nil,controlsOccupied)
        end
        nativeContact=require('scripts.Requiem.predator_attacks').new(self,nearby,types,util,I,core,profile,runner,occupied,function(message)
            if settings.debugLogging and requiemDebugEnabled() then
                print('[Requiem:CreatureContact] '..tostring(self.recordId)..' '..message)
            end
        end)
    end
end

return {
    interfaceName = 'RequiemStealthObserver',
    interface = {
        beginNativeRecovery=function(group,target,power,remaining)
            if nativeContact and nativeContact.beginRecovery then
                nativeContact.beginRecovery(group,target,power,remaining)
            end
        end,
        version = 1,
        STATE = STATE,
        getAwarenessSnapshot = getAwarenessSnapshot,
        getWitnessVisualEvidence = getWitnessVisualEvidence,
        getControlOwnershipSnapshot = getControlOwnershipSnapshot,
        getPlayerStealthProfile = function() return playerStealthProfile end,
        admitNativeAttack = function(group,options)
            if smallAnimal and smallAnimal.admitNativeAttack then return smallAnimal.admitNativeAttack(group,options) end
            return not nativeContact or not nativeContact.admitNativeAttack
                or nativeContact.admitNativeAttack(group,options)
        end,
        setControlSuppressed = setControlSuppressed,
    },
    engineHandlers = {
        onUpdate = onUpdate,
        onInit = function()
            requestPlayerStealthProfile()
        end,
        onSave = function()
            return {provokedByPlayer = calmProvocationPersistent and provokedByPlayer,
                calmProvocationPersistent = calmProvocationPersistent,
                greeting = greeting and greeting.save(),
                predator = predator and predator.save(),
                nativeContact = nativeContact and nativeContact.save(),
                theftCrime = theftCrimeRuntime and theftCrimeRuntime.save(),
                smallAnimal = smallAnimal and smallAnimal.save()}
        end,
        onLoad = function(data)
            if theftCrimeRuntime or type(data)=='table' and data.theftCrime then
                theftCrimeRuntime=require('scripts.Requiem.theft_crime_actor')
                theftCrimeRuntime.load(type(data)=='table' and data.theftCrime or nil)
            end
            if greeting then greeting.recover(type(data) == 'table' and data.greeting) end
            playerStealthProfileReady = false
            requestPlayerStealthProfile()
            detectionScore = 0.0
            awarenessScore = 0.0
            awarenessVisualContactLastPoll = false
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
            calmProvocationPersistent = type(data) == 'table' and data.calmProvocationPersistent == true
            provokedByPlayer = calmProvocationPersistent and data.provokedByPlayer == true
            illusionResponseSuppressed = false
            warningRetreatedLatch = false
            warningRetreatLatchLastDistance = nil
            releasePostWarningSheatheControl()
            resetWarningState()
            resetSearchState(true)
            if nativeContact then nativeContact.recover(type(data)=='table' and data.nativeContact) end
            if predator then predator.recover(type(data)=='table' and data.predator) end
            if smallAnimal then smallAnimal.recover(type(data)=='table' and data.smallAnimal) end
            visualContactLastPoll = false
            lastVisualConfidence = 0.0
            pendingGroupAlert = nil
            lastGroupAlertBroadcastTime = -1000000.0
        end,
        onInactive = function()
            if nativeContact then nativeContact.inactive() end
            if greeting then greeting.release(); greeting.clearDialogue() end
            playerStealthProfileReady = false
            detectionScore = 0.0
            awarenessScore = 0.0
            awarenessVisualContactLastPoll = false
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
            if not calmProvocationPersistent then provokedByPlayer = false end
            warningRetreatedLatch = false
            warningRetreatLatchLastDistance = nil
            releasePostWarningSheatheControl()
            resetWarningState()
            resetSearchState(true)
            if predator then predator.release() end
            if smallAnimal then smallAnimal.release('inactive') end
            visualContactLastPoll = false
            lastVisualConfidence = 0.0
            pendingGroupAlert = nil
            lastGroupAlertBroadcastTime = -1000000.0
        end,
    },
    eventHandlers = {
        RequiemTheftWitnessCheck=function(d)
            -- Same fresh profile as the requested action, before reading this
            -- observer's shared geometry/recognition. No awareness is advanced.
            if type(d)=='table' and d.profile then onPlayerStealthProfile(d.profile) end
            require('scripts.Requiem.theft_crime_actor').witness(d)
        end,
        RequiemTheftReact=function(d)
            theftCrimeRuntime=require('scripts.Requiem.theft_crime_actor')
            theftCrimeRuntime.react(d)
        end,
        RequiemRangedCrimeGuardCheck=function(d) require('scripts.Requiem.ranged_crime_guard').check(d) end,
        RequiemRangedCrimeGuardReact=function(d) require('scripts.Requiem.ranged_crime_guard').react(d) end,
        RequiemDialogueFacing = function(data)
            if greeting and type(data) == 'table' and data.player and Player.objectIsInstance(data.player) then
                greeting.dialogue(data)
            end
        end,
        [EVENT_DEBUG_HOSTILE] = onDebugHostile,
        Requiem_PredatorSlot = function(data) if predator then predator.slot(data) end end,
        RequiemPlayerStealthProfileSnapshot = onPlayerStealthProfile,
        [EVENT_GROUP_ALERT] = queueGroupAlert,
        RequiemConjurationBindOwner = onConjurationBindOwner,
    },
}
