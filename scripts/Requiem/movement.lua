-- Morrowind Requiem v0.84m
-- Movement responsibility layer.
-- PLAYER + NPC local script.
--
-- Design:
--   * Speed attribute controls movement speed through the approved Requiem curve.
--   * Raw Athletics does not alter Requiem movement; explicit effects may change Fatigue costs.
--   * Backpack/inventory weight does not gradually reduce movement speed.
--   * Only equipped armor weight applies a gradual movement penalty.
--   * Player sprint uses a configurable OpenMW input Action.
--   * NPC AI movement axes and Run flag are never written by Requiem.
--   * NPC Speed adapter is activation-scoped and change-driven, never per-frame.
--
-- OpenMW 0.51 converts negative AttributeStat.modifier writes into attribute
-- damage. Requiem therefore never writes a negative Speed.modifier. PLAYER raw
-- controls remain safe to scale; NPC speed is adapted through owned non-negative
-- Speed.damage / positive modifier values applied once on activation and only
-- refreshed when source Speed / armor / swimming state genuinely changes.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')
local derived = require('scripts.Requiem.derived_attributes')
local pure = require('scripts.Requiem.pure_bonuses')
local armorWeightModel = require('scripts.Requiem.armor_weight')
local defenseTraining = require('scripts.Requiem.defense_training')
local common = require('scripts.Requiem.guard_common')
local I = require('openmw.interfaces')

local Actor = types.Actor
local Armor = types.Armor
local NPC = types.NPC
local Player = types.Player
local cfg = balance.movement
local dodgeCfg = cfg.dodge or {}
local speedCfg = balance.derivedAttributes.speed
local trainingCfg = cfg.training or {}
local powerMoveCfg = ((balance.combat or {}).powerAttackMovement or {})

-- openmw.input is available only to PLAYER/menu scripts. This file is also
-- attached to NPCs, so load it only for the player instance.
local input = nil
local sprintSettings = nil
if self.type == Player then
    input = require('openmw.input')
    local storage = require('openmw.storage')
    sprintSettings = storage.playerSection(common.movementSettingsGroupKey)
end

local EPSILON = 0.0001
local MOVEMENT_STATE_VERSION = 8
local legacyRunawayCleaned = false
local legacyMovementDamageCleaned = false
local virtualSpeedModifier = 0.0
local lastControlScale = 1.0
-- Player Speed adapter ownership. Requiem never writes a negative modifier;
-- slowdown is represented as owned positive Speed.damage, acceleration as an
-- owned positive modifier. The underlying source Speed is recovered by undoing
-- only these owned components, so external Fortify/Drain/Damage Speed remains
-- part of the derived-attribute input.
local ownPlayerSpeedDamage = 0.0
local ownPositiveSpeedModifier = 0.0
-- NPC-only non-negative stat adapter. NPC movement axes and Run flag are never
-- rewritten in v0.47j. The adapter is applied once when an NPC becomes active
-- and then only when a slow poll detects a real input change.
local ownNpcSpeedDamage = 0.0
local ownNpcPositiveSpeedModifier = 0.0
local npcAdapterInitialized = false
local npcAdapterPendingApply = false
local npcRefreshElapsed = 0.0

-- Performance: OpenMW stat/equipment getters allocate temporary Lua objects.
-- NPC movement is already adapter-based and change-driven, so the whole NPC
-- local update can safely use an accumulated coarse tick. The player keeps
-- full-frame updates while moving, but a motionless/unguarded player only
-- refreshes expensive movement state at 10 Hz.
local npcMovementTickElapsed = 0.0
local playerIdleMovementTickElapsed = 0.0
local NPC_MOVEMENT_TICK_SECONDS = 0.25
local PLAYER_IDLE_MOVEMENT_TICK_SECONDS = 0.10
local npcCachedSourceSpeed = nil
local npcCachedRawArmorWeight = nil
local npcCachedArmorWeight = nil
local npcCachedSwimming = nil
local npcCachedTargetWalk = nil
local npcAdapterRevision = 0
local npcLastApplyReason = 'NONE'
local npcNativeModeSpeed = 0.0
-- PLAYER raw-control ownership state. NPC ActorControls are read-only in
-- v0.47j because OpenMW post-processes their movement axes through mSpeedFactor.
local lastRawMovement = nil
local lastRawSideMovement = nil
local lastAppliedMovement = nil
local lastAppliedSideMovement = nil
local lastAppliedMagnitude = 1.0
local lastAppliedControlScale = 1.0
local sprintActive = false
local sprintInputSource = 'NONE'
local dodgeActive = false
local dodgeInputSource = 'NONE'
local dodgeTimer = 0.0
local dodgeInvulnerabilityTimer = 0.0
local dodgeCooldownTimer = 0.0
local dodgeSuppressSprintUntilRelease = false
local cachedSourceSpeed = nil
local cachedArmorWeight = 0.0
local cachedArmorPenaltyPercent = 0.0
local cachedAthletics = 0.0
local cachedFatigueMultiplier = 1.0
local lastLoggedState = nil
local debugElapsed = 0.0
local npcDebugElapsed = 0.0

-- Player-only movement training runtime. XP is derived from REAL travelled
-- distance, never from time spent holding a movement key. Land training uses
-- horizontal distance so repeated jumping does not create bonus Acrobatics-like
-- progression.
local trainingLastPosition = nil
local trainingPendingXp = { evasion = 0.0, armor = 0.0 }

local function number(value, fallback)
    value = tonumber(value)
    if value == nil then
        return fallback or 0.0
    end
    return value
end

local function clamp(value, minValue, maxValue)
    return math.max(minValue, math.min(maxValue, value))
end

local function curve(points, x)
    if type(points) ~= 'table' or #points == 0 then
        return 1.0
    end
    if #points == 1 then
        return number(points[1][2], 1.0)
    end

    x = number(x, 0.0)
    local left = points[1]
    local right = points[2]

    if x >= number(points[#points][1], 0.0) then
        left = points[#points - 1]
        right = points[#points]
    elseif x > number(points[1][1], 0.0) then
        for i = 1, #points - 1 do
            if x <= number(points[i + 1][1], 0.0) then
                left = points[i]
                right = points[i + 1]
                break
            end
        end
    end

    local x1 = number(left[1], 0.0)
    local y1 = number(left[2], 1.0)
    local x2 = number(right[1], x1)
    local y2 = number(right[2], y1)
    if math.abs(x2 - x1) <= EPSILON then
        return y1
    end

    return y1 + (y2 - y1) * ((x - x1) / (x2 - x1))
end

local function actorRelevant()
    if self.type == Player then
        return true
    end
    return Actor.isInActorsProcessingRange(self)
end

local function getSpeedStat()
    return Actor.stats.attributes.speed(self)
end

local function isNpcActor()
    return self.type ~= Player and NPC.objectIsInstance(self)
end

local function speedSafetyCfg(name, fallback)
    return number(cfg[name], fallback)
end

local function playerExternalSpeedComponents(stat)
    local externalDamage = math.max(0.0, number(stat and stat.damage, 0.0) - ownPlayerSpeedDamage)
    local externalModifier = number(stat and stat.modifier, 0.0) - ownPositiveSpeedModifier
    return externalDamage, externalModifier
end

local function clearPlayerSpeedAdapter()
    if self.type ~= Player then
        ownPlayerSpeedDamage = 0.0
        ownPositiveSpeedModifier = 0.0
        return
    end

    local stat = getSpeedStat()
    if not stat then
        ownPlayerSpeedDamage = 0.0
        ownPositiveSpeedModifier = 0.0
        return
    end

    local externalDamage, externalModifier = playerExternalSpeedComponents(stat)
    if externalModifier < 0.0 then
        externalDamage = externalDamage + math.abs(externalModifier)
        externalModifier = 0.0
    end
    if math.abs(number(stat.damage, 0.0) - externalDamage) > EPSILON then
        stat.damage = externalDamage
    end
    if math.abs(number(stat.modifier, 0.0) - externalModifier) > EPSILON then
        stat.modifier = externalModifier
    end
    ownPlayerSpeedDamage = 0.0
    ownPositiveSpeedModifier = 0.0
end

local function setPlayerSpeedAdapter(sourceSpeed, desiredModifiedSpeed)
    if self.type ~= Player then
        return 0.0, 0.0
    end

    local stat = getSpeedStat()
    if not stat then
        ownPlayerSpeedDamage = 0.0
        ownPositiveSpeedModifier = 0.0
        return 0.0, 0.0
    end

    desiredModifiedSpeed = math.max(0.0, number(desiredModifiedSpeed, sourceSpeed))
    local externalDamage, externalModifier = playerExternalSpeedComponents(stat)
    local delta = desiredModifiedSpeed - number(sourceSpeed, 0.0)
    local desiredOwnModifier = math.max(0.0, delta)
    local desiredOwnDamage = math.max(0.0, -delta)

    local totalModifier = externalModifier + desiredOwnModifier
    local totalDamage = externalDamage + desiredOwnDamage
    if totalModifier < 0.0 then
        totalDamage = totalDamage + math.abs(totalModifier)
        totalModifier = 0.0
    end

    totalDamage = math.max(0.0, totalDamage)
    if math.abs(number(stat.damage, 0.0) - totalDamage) > EPSILON then
        stat.damage = totalDamage
    end
    if math.abs(number(stat.modifier, 0.0) - totalModifier) > EPSILON then
        stat.modifier = totalModifier
    end
    ownPlayerSpeedDamage = desiredOwnDamage
    ownPositiveSpeedModifier = desiredOwnModifier
    return desiredOwnDamage, desiredOwnModifier
end

local function readSourceSpeed()
    local stat = getSpeedStat()
    if not stat then
        return nil
    end

    -- stat.modified includes our temporary positive Sprint bridge. Remove only
    -- our owned part so the Requiem curve continues to see the real underlying
    -- Speed from base/damage/external magic.
    local sourceSpeed = number(stat.modified, 0.0)
    if self.type == Player then
        sourceSpeed = sourceSpeed - ownPositiveSpeedModifier + ownPlayerSpeedDamage
    elseif isNpcActor() then
        -- Recover the underlying Speed that existed before Requiem's NPC
        -- adapter. Positive damage lowers modified Speed; positive modifier
        -- raises it, so undo only the amounts owned by this script.
        sourceSpeed = sourceSpeed - ownNpcPositiveSpeedModifier + ownNpcSpeedDamage
    end

    return {
        stat = stat,
        base = number(stat.base, 0.0),
        damage = number(stat.damage, 0.0),
        modifier = number(stat.modifier, 0.0),
        sourceSpeed = math.max(0.0, sourceSpeed),
    }
end

local function recoverSourceSpeed()
    local snapshot = readSourceSpeed()
    return snapshot and snapshot.sourceSpeed or 0.0
end

local function getSourceSpeed()
    -- Consumers later in the same frame get the underlying source stat captured
    -- before any temporary PLAYER-only positive Sprint bridge is applied.
    if cachedSourceSpeed ~= nil then
        return cachedSourceSpeed
    end
    return recoverSourceSpeed()
end

local function getEquippedArmorWeights()
    local totals = armorWeightModel.getEquippedTotals(self)
    return number(totals.rawWeight, 0.0),
        number(totals.effectiveWeight, 0.0),
        number(totals.reduction, 0.0)
end

local function armorSpeedPenaltyPercent(armorWeight, swimming)
    local perWeight = swimming
        and number(cfg.swimArmorSpeedPenaltyPercentPerWeight, 0.875)
        or number(cfg.armorSpeedPenaltyPercentPerWeight, 0.30)
    local maximum = swimming
        and number(cfg.swimArmorSpeedPenaltyMaxPercent, 70.0)
        or number(cfg.armorSpeedPenaltyMaxPercent, 20.0)

    return clamp(
        math.max(0.0, number(armorWeight, 0.0)) * perWeight,
        0.0,
        maximum
    )
end

local function armorSpeedMultiplier(armorWeight, swimming)
    return math.max(
        0.0,
        1.0 - armorSpeedPenaltyPercent(armorWeight, swimming) / 100.0
    )
end

local function getAthletics()
    -- Player extends NPC in the OpenMW type API, so NPC.stats.skills is valid
    -- for both player and ordinary NPC instances.
    if not NPC.objectIsInstance(self) then
        return 0.0
    end
    local getter = NPC.stats and NPC.stats.skills and NPC.stats.skills.athletics
    if not getter then
        return 0.0
    end
    local ok, stat = pcall(getter, self)
    if not ok or not stat then
        return 0.0
    end
    return math.max(0.0, number(stat.modified, 0.0))
end

local function athleticsFatigueMultiplier(_athletics)
    if self.type == Player then
        local perks = I.RequiemPerks
        if perks and type(perks.athleticsFatigueMultiplier) == 'function' then
            local ok, mult = pcall(perks.athleticsFatigueMultiplier)
            if ok then return math.max(0.0, number(mult, 1.0)) end
        end
    end
    return 1.0
end

local function armorFatigueMultiplier(armorWeight, swimming)
    local perWeight = swimming
        and number(cfg.swimArmorFatigueCostPercentPerEffectiveWeight, 1.50)
        or number(cfg.armorFatigueCostPercentPerEffectiveWeight, 1.00)
    local maximum = swimming
        and number(cfg.swimArmorFatigueCostMaxPercent, 350.0)
        or number(cfg.armorFatigueCostMaxPercent, 250.0)

    local bonus = clamp(
        math.max(0.0, number(armorWeight, 0.0)) * perWeight,
        0.0,
        maximum
    )
    return 1.0 + bonus / 100.0
end

local function movementMagnitude()
    local controls = self.controls
    if not controls then
        return 0.0
    end
    local forward = number(controls.movement, 0.0)
    local side = number(controls.sideMovement, 0.0)
    return math.sqrt(forward * forward + side * side)
end

local function isMoving()
    return movementMagnitude() > number(cfg.movementInputThreshold, 0.05)
end

local EVASION_BODY_SLOT_SET = {
    [Actor.EQUIPMENT_SLOT.Helmet] = true,
    [Actor.EQUIPMENT_SLOT.Cuirass] = true,
    [Actor.EQUIPMENT_SLOT.Greaves] = true,
    [Actor.EQUIPMENT_SLOT.Boots] = true,
    [Actor.EQUIPMENT_SLOT.LeftPauldron] = true,
    [Actor.EQUIPMENT_SLOT.RightPauldron] = true,
    [Actor.EQUIPMENT_SLOT.LeftGauntlet] = true,
    [Actor.EQUIPMENT_SLOT.RightGauntlet] = true,
}

local function isWearingRestrictedEvasionArmor()
    if self.type ~= Player or dodgeCfg.forbidMediumHeavyBodyArmor == false then
        return false
    end

    local ok, equipment = pcall(Actor.getEquipment, self)
    if not ok or type(equipment) ~= 'table' then return false end
    for slot, item in pairs(equipment) do
        if EVASION_BODY_SLOT_SET[slot] and item and Armor.objectIsInstance(item) then
            local armorClass = armorWeightModel.getArmorSkillId(item)
            if armorClass == 'mediumarmor' or armorClass == 'heavyarmor' then
                return true
            end
        end
    end
    return false
end

local function dodgeUnlocked()
    if dodgeCfg.enabled == false then
        return false
    end
    if dodgeCfg.developerUnlocked == true then
        return true
    end

    local perks = I.RequiemPerks
    if perks and type(perks.canDodge) == 'function' then
        local ok, result = pcall(perks.canDodge, self)
        if ok then
            return result == true
        end
    end
    return false
end

local function dodgeSprintFallbackEnabled()
    if not sprintSettings then
        return true
    end
    local configured = sprintSettings:get(common.dodgeSprintFallbackSettingKey)
    if configured == nil then
        return true
    end
    return configured == true
end

local function directionAllowsSprintFallback()
    local controls = self.controls
    if not controls then
        return false
    end

    local threshold = number(cfg.movementInputThreshold, 0.05)
    local forward = number(controls.movement, 0.0)
    local side = number(controls.sideMovement, 0.0)
    if dodgeCfg.allowSprintFallbackForward == true then
        return math.sqrt(forward * forward + side * side) > threshold
    end
    return forward < -threshold or math.abs(side) > threshold
end

local function currentDodgeInputSource()
    if self.type ~= Player then
        return nil
    end
    local sprintInput = I.RequiemSprintInput
    if not sprintInput then
        return nil
    end

    if sprintInput.isDodgeJustPressed and sprintInput.isDodgeJustPressed() then
        if dodgeCfg.allowDedicatedForward ~= false or directionAllowsSprintFallback() then
            return 'DEDICATED'
        end
    end

    if not dodgeSprintFallbackEnabled() or not directionAllowsSprintFallback() then
        return nil
    end

    if sprintInput.isCustomJustPressed and sprintInput.isCustomJustPressed() then
        return 'SPRINT'
    end
    if sprintInput.isRunJustPressed and sprintInput.isRunJustPressed() then
        return 'RUN'
    end
    return nil
end

local function canStartDodge()
    if self.type ~= Player or not dodgeUnlocked() then
        return false, 'LOCKED'
    end
    if not Player.isCharGenFinished(self) then
        return false, 'CHARGEN'
    end
    if core.isWorldPaused() or not Actor.canMove(self) then
        return false, 'CANNOT_MOVE'
    end
    if not isMoving() then
        return false, 'STILL'
    end
    if self.controls and self.controls.sneak then
        return false, 'SNEAK'
    end
    if Actor.isSwimming(self) then
        return false, 'SWIMMING'
    end
    if Actor.isOnGround and not Actor.isOnGround(self) then
        return false, 'AIRBORNE'
    end
    if dodgeCfg.requireCombatStance == true
        and Actor.getStance(self) == Actor.STANCE.Nothing
    then
        return false, 'NO_COMBAT_STANCE'
    end
    if dodgeCfg.forbidMediumHeavyBodyArmor ~= false and isWearingRestrictedEvasionArmor() then
        return false, 'MEDIUM_HEAVY_BODY_ARMOR'
    end

    local fatigue = Actor.stats.dynamic.fatigue(self)
    local cost = math.max(0.0, number(dodgeCfg.fatigueCost, 15.0))
    if not fatigue or number(fatigue.current, 0.0) < cost then
        return false, 'LOW_FATIGUE'
    end
    return true, 'OK'
end

local function updateDodgeState(dt)
    if self.type ~= Player then
        dodgeActive = false
        dodgeInputSource = 'NONE'
        dodgeTimer = 0.0
        dodgeInvulnerabilityTimer = 0.0
        dodgeCooldownTimer = 0.0
        dodgeSuppressSprintUntilRelease = false
        return
    end

    dt = math.max(0.0, number(dt, 0.0))
    dodgeTimer = math.max(0.0, dodgeTimer - dt)
    dodgeInvulnerabilityTimer = math.max(0.0, dodgeInvulnerabilityTimer - dt)
    dodgeCooldownTimer = math.max(0.0, dodgeCooldownTimer - dt)
    if dodgeActive and dodgeTimer <= 0.0 then
        dodgeActive = false
        dodgeInputSource = 'NONE'
    end

    local sprintInput = I.RequiemSprintInput
    if dodgeSuppressSprintUntilRelease and sprintInput then
        local customHeld = sprintInput.isCustomPressed and sprintInput.isCustomPressed()
        local runHeld = sprintInput.isRunPressed and sprintInput.isRunPressed()
        if not customHeld and not runHeld then
            dodgeSuppressSprintUntilRelease = false
        end
    end

    if dodgeActive or dodgeCooldownTimer > 0.0 then
        return
    end

    local source = currentDodgeInputSource()
    if not source then
        return
    end

    local allowed, reason = canStartDodge()
    if not allowed then
        if requiemDebugEnabled() then print(string.format('[Requiem:Dodge] BLOCKED | source %s | reason %s', tostring(source), tostring(reason))) end
        return
    end

    local fatigue = Actor.stats.dynamic.fatigue(self)
    local cost = math.max(0.0, number(dodgeCfg.fatigueCost, 15.0))
    fatigue.current = math.max(0.0, number(fatigue.current, 0.0) - cost)

    dodgeActive = true
    dodgeInputSource = source
    dodgeTimer = math.max(0.01, number(dodgeCfg.durationSeconds, 0.18))
    dodgeInvulnerabilityTimer = math.max(0.0, number(dodgeCfg.invulnerabilitySeconds, 0.16))
    dodgeCooldownTimer = math.max(dodgeTimer, number(dodgeCfg.cooldownSeconds, 0.35))
    if source ~= 'DEDICATED' then
        dodgeSuppressSprintUntilRelease = true
    end

    if self.controls then
        self.controls.run = true
    end

    if requiemDebugEnabled() then print(string.format(
        '[Requiem:Dodge] START | source %s | fatigue -%.1f | duration %.3fs | iframe %.3fs | cooldown %.3fs | speed x%.2f',
        tostring(source), cost, dodgeTimer, dodgeInvulnerabilityTimer, dodgeCooldownTimer,
        number(dodgeCfg.speedMultiplier, 1.85)
    )) end
end

local function isPlayerSprintRequested()
    if self.type ~= Player or not input then
        return false, 'NONE'
    end
    if dodgeActive or dodgeSuppressSprintUntilRelease then
        return false, 'DODGE'
    end
    if not Player.isCharGenFinished(self) then
        return false, 'NONE'
    end
    if core.isWorldPaused() or not isMoving() or not Actor.canMove(self) then
        return false, 'NONE'
    end
    if self.controls and self.controls.sneak then
        return false, 'NONE'
    end

    local fatigue = Actor.stats.dynamic.fatigue(self)
    if not fatigue or number(fatigue.current, 0.0) <= number(cfg.sprintMinimumFatigue, 0.10) then
        return false, 'NONE'
    end

    -- Prefer the Requiem-specific bindable action. OpenMW resolves Actions
    -- once per frame and explicitly recommends them over direct physical-key
    -- polling for mod controls.
    local sprintInput = I.RequiemSprintInput
    local customPressed = sprintInput and sprintInput.isCustomPressed and sprintInput.isCustomPressed()
    if customPressed then
        return true, 'CUSTOM'
    end

    -- Compatibility fallback: the built-in Run action is the reliable source
    -- for the user's ordinary run key (Left Shift in the usual setup). This
    -- also survives a user changing the vanilla Run binding. The fallback can
    -- be disabled in Requiem settings if Sprint should use only its own bind.
    local useRunFallback = true
    if sprintSettings then
        local configured = sprintSettings:get(common.sprintRunFallbackSettingKey)
        if configured ~= nil then
            useRunFallback = configured == true
        end
    end

    local runPressed = sprintInput and sprintInput.isRunPressed and sprintInput.isRunPressed()
    if useRunFallback and runPressed then
        return true, 'RUN'
    end
    return false, 'NONE'
end

local function intoxicationMovementMultipliers(sprinting)
    if self.type ~= Player then return 1.0, 1.0 end
    local alcohol = I.RequiemAlcohol
    if not alcohol or type(alcohol.getState) ~= 'function' then return 1.0, 1.0 end
    local ok, state = pcall(alcohol.getState)
    if not ok or type(state) ~= 'table' then return 1.0, 1.0 end
    local move = math.max(0.0, number(state.movementMultiplier, 1.0))
    local sprint = sprinting and math.max(0.0, number(state.sprintMultiplier, 1.0)) or 1.0
    return move, sprint
end

local function evasionMovementSpeedBonusPercent()
    if self.type ~= Player then return 0.0 end
    local perks = I.RequiemPerks
    if not perks or type(perks.evasionMovementSpeedBonusPercent) ~= 'function' then return 0.0 end
    local ok, value = pcall(perks.evasionMovementSpeedBonusPercent)
    if not ok then return 0.0 end
    return math.max(0.0, number(value, 0.0))
end

local function calculateMovementTarget(sourceSpeed, armorWeight, sprinting, swimming)
    local minWalk = number(core.getGMST('fMinWalkSpeed'), 100.0)
    local maxWalk = number(core.getGMST('fMaxWalkSpeed'), 200.0)
    local range = maxWalk - minWalk
    if math.abs(range) <= EPSILON then
        return 1.0, 0.0, 1.0, 1.0, minWalk, minWalk
    end

    local neutralSpeed = number(speedCfg.neutralSpeed, 30.0)
    local neutralWalk = minWalk + 0.01 * neutralSpeed * range
    local attributeSpeedBonus = derived.speedMovementBonusPercent(sourceSpeed)
    local pureBonuses = pure.get(self)
    local pureSpeedBonus = pureBonuses.movementSpeedPercent
    local swimSpeedBonus = swimming and math.max(0.0, number(pureBonuses.swimSpeedPercent, 0.0)) or 0.0
    local evasionSpeedBonus = evasionMovementSpeedBonusPercent()
    local speedMultiplier = 1.0 + (attributeSpeedBonus + pureSpeedBonus + swimSpeedBonus + evasionSpeedBonus) / 100.0
    local armorMultiplier = armorSpeedMultiplier(armorWeight, swimming)
    local sprintMultiplier = sprinting and number(cfg.sprintSpeedMultiplier, 1.35) or 1.0
    local alcoholMovementMultiplier, alcoholSprintMultiplier = intoxicationMovementMultipliers(sprinting)

    local targetWalk = neutralWalk * speedMultiplier * armorMultiplier * sprintMultiplier
        * alcoholMovementMultiplier * alcoholSprintMultiplier
    targetWalk = math.max(minWalk, targetWalk)

    -- PLAYER controls expose the raw input axis, so the vanilla Speed-derived
    -- walk baseline is a suitable denominator there.
    --
    -- NPC controls are different in OpenMW: the Lua bridge exposes
    -- movementPosition * the engine's current AI speed factor. Re-using the
    -- simple Speed-only baseline therefore double-counts native movement
    -- factors (encumbrance, AI smoothing/turning, etc.). For NPCs use the
    -- engine's own walk-speed query as the denominator whenever available.
    -- Requiem.omwaddon owns fEncumberedMoveEffect=0 and
    -- fAthleticsRunBonus=0, so the underlying native walk baseline is exactly
    -- the Speed-derived part below. Keep this independent of any temporary
    -- Requiem NPC stat adapter.
    local sourceWalk = math.max(minWalk, minWalk + 0.01 * sourceSpeed * range)

    local rawScale = sourceWalk > EPSILON and (targetWalk / sourceWalk) or 1.0
    local scale = clamp(
        rawScale,
        number(cfg.movementControlScaleMin, 0.05),
        number(cfg.movementControlScaleMax, 3.00)
    )

    local effectiveSpeed = (targetWalk - minWalk) * 100.0 / range
    local virtualModifier = effectiveSpeed - sourceSpeed
    return scale, virtualModifier, armorMultiplier, sprintMultiplier, targetWalk, sourceWalk
end

local function npcExternalSpeedComponents(stat)
    local externalDamage = math.max(0.0, number(stat and stat.damage, 0.0) - ownNpcSpeedDamage)
    local externalModifier = number(stat and stat.modifier, 0.0) - ownNpcPositiveSpeedModifier
    return externalDamage, externalModifier
end

local function clearNpcSpeedAdapter()
    if not isNpcActor() then
        ownNpcSpeedDamage = 0.0
        ownNpcPositiveSpeedModifier = 0.0
        return
    end

    local stat = getSpeedStat()
    if not stat then
        ownNpcSpeedDamage = 0.0
        ownNpcPositiveSpeedModifier = 0.0
        return
    end

    local externalDamage, externalModifier = npcExternalSpeedComponents(stat)
    local restoredDamage = externalDamage
    local restoredModifier = externalModifier
    if restoredModifier < 0.0 then
        -- OpenMW 0.51 converts Lua writes of negative AttributeStat.modifier
        -- into damage. Preserve the same net Speed without ever issuing that
        -- unsafe write.
        restoredDamage = restoredDamage + math.abs(restoredModifier)
        restoredModifier = 0.0
    end
    if math.abs(number(stat.damage, 0.0) - restoredDamage) > EPSILON then
        stat.damage = restoredDamage
    end
    if math.abs(number(stat.modifier, 0.0) - restoredModifier) > EPSILON then
        stat.modifier = restoredModifier
    end
    ownNpcSpeedDamage = 0.0
    ownNpcPositiveSpeedModifier = 0.0
end

local function setNpcSpeedAdapter(sourceSpeed, desiredModifiedSpeed)
    if not isNpcActor() then
        return 0.0, 0.0
    end

    local stat = getSpeedStat()
    if not stat then
        ownNpcSpeedDamage = 0.0
        ownNpcPositiveSpeedModifier = 0.0
        return 0.0, 0.0
    end

    desiredModifiedSpeed = math.max(
        number(cfg.npcSpeedAdapterMinModified, 0.0),
        number(desiredModifiedSpeed, sourceSpeed)
    )
    local maxModified = number(cfg.npcSpeedAdapterMaxModified, 500.0)
    if maxModified > 0.0 then
        desiredModifiedSpeed = math.min(desiredModifiedSpeed, maxModified)
    end

    local externalDamage, externalModifier = npcExternalSpeedComponents(stat)
    local delta = desiredModifiedSpeed - number(sourceSpeed, 0.0)
    local desiredOwnModifier = math.max(0.0, delta)
    local desiredOwnDamage = math.max(0.0, -delta)

    local totalModifier = externalModifier + desiredOwnModifier
    local totalDamage = externalDamage + desiredOwnDamage
    if totalModifier < 0.0 then
        -- Preserve the net value while avoiding OpenMW issue #7195.
        totalDamage = totalDamage + math.abs(totalModifier)
        totalModifier = 0.0
    end

    totalDamage = math.max(0.0, totalDamage)
    if math.abs(number(stat.damage, 0.0) - totalDamage) > EPSILON then
        stat.damage = totalDamage
    end
    if math.abs(number(stat.modifier, 0.0) - totalModifier) > EPSILON then
        stat.modifier = totalModifier
    end
    ownNpcSpeedDamage = desiredOwnDamage
    ownNpcPositiveSpeedModifier = desiredOwnModifier
    return desiredOwnDamage, desiredOwnModifier
end

local function desiredModifiedSpeedForWalk(desiredWalk)
    local minWalk = number(core.getGMST('fMinWalkSpeed'), 100.0)
    local maxWalk = number(core.getGMST('fMaxWalkSpeed'), 200.0)
    local range = maxWalk - minWalk
    if math.abs(range) <= EPSILON then
        return 0.0
    end
    return (number(desiredWalk, minWalk) - minWalk) * 100.0 / range
end

local function npcInputDeltaExceeded(sourceSpeed, rawArmorWeight, armorWeight, swimming)
    if not npcAdapterInitialized then
        return true
    end
    if math.abs(number(sourceSpeed, 0.0) - number(npcCachedSourceSpeed, 0.0))
        > number(cfg.npcSpeedSourceChangeEpsilon, 0.05)
    then
        return true
    end
    local armorEpsilon = number(cfg.npcArmorWeightChangeEpsilon, 0.05)
    if math.abs(number(rawArmorWeight, 0.0) - number(npcCachedRawArmorWeight, 0.0)) > armorEpsilon
        or math.abs(number(armorWeight, 0.0) - number(npcCachedArmorWeight, 0.0)) > armorEpsilon
    then
        return true
    end
    return swimming ~= npcCachedSwimming
end

local function applyNpcSpeedAdapterForInputs(snapshot, rawArmorWeight, armorWeight, swimming, reason)
    if not isNpcActor() or not snapshot then
        return nil, nil
    end

    local sourceSpeed = snapshot.sourceSpeed
    local _, virtualModifier, _, _, targetWalk, sourceWalk =
        calculateMovementTarget(sourceSpeed, armorWeight, false, swimming)
    local desiredModifiedSpeed = desiredModifiedSpeedForWalk(targetWalk)
    setNpcSpeedAdapter(sourceSpeed, desiredModifiedSpeed)

    npcCachedSourceSpeed = sourceSpeed
    npcCachedRawArmorWeight = rawArmorWeight
    npcCachedArmorWeight = armorWeight
    npcCachedSwimming = swimming
    npcCachedTargetWalk = targetWalk
    npcAdapterInitialized = true
    npcAdapterPendingApply = false
    npcRefreshElapsed = 0.0
    npcAdapterRevision = npcAdapterRevision + 1
    npcLastApplyReason = reason or 'CHANGE'
    virtualSpeedModifier = virtualModifier

    if requiemDebugEnabled() then print(string.format(
        '[Requiem:MovementNPC:APPLY] %s | rev %d reason %s | sourceSpeed %.1f armor %.1f->%.1f %s | targetWalk %.1f | adapter damage +%.2f modifier +%.2f',
        tostring(self),
        npcAdapterRevision,
        npcLastApplyReason,
        sourceSpeed,
        rawArmorWeight,
        armorWeight,
        swimming and 'SWIM' or 'LAND',
        targetWalk,
        ownNpcSpeedDamage,
        ownNpcPositiveSpeedModifier
    )) end
    return targetWalk, sourceWalk
end

local function refreshNpcSpeedAdapter(dt, snapshot, rawArmorWeight, armorWeight, swimming)
    if not isNpcActor() or not snapshot then
        return false
    end

    npcRefreshElapsed = npcRefreshElapsed + math.max(0.0, number(dt, 0.0))
    if npcAdapterPendingApply or not npcAdapterInitialized then
        applyNpcSpeedAdapterForInputs(snapshot, rawArmorWeight, armorWeight, swimming,
            npcAdapterInitialized and 'REACTIVATE' or 'ACTIVE')
        return true
    end

    local interval = math.max(0.05, number(cfg.npcSpeedRefreshIntervalSeconds, 0.75))
    if npcRefreshElapsed < interval then
        return false
    end
    npcRefreshElapsed = 0.0

    if npcInputDeltaExceeded(snapshot.sourceSpeed, rawArmorWeight, armorWeight, swimming) then
        applyNpcSpeedAdapterForInputs(snapshot, rawArmorWeight, armorWeight, swimming, 'INPUT_CHANGED')
        return true
    end

    return false
end

local function approximatelyEqual(a, b)
    return math.abs(number(a, 0.0) - number(b, 0.0))
        <= number(cfg.movementControlOwnershipEpsilon, 0.0005)
end

local function recoverPlayerMovementInput(controls)
    local forward = number(controls.movement, 0.0)
    local side = number(controls.sideMovement, 0.0)

    -- Player controls are raw axes. If they still contain exactly Requiem's
    -- previous output, undo only our own scale.
    if lastAppliedMovement ~= nil
        and lastAppliedSideMovement ~= nil
        and lastAppliedControlScale > EPSILON
        and approximatelyEqual(forward, lastAppliedMovement)
        and approximatelyEqual(side, lastAppliedSideMovement)
    then
        forward = forward / lastAppliedControlScale
        side = side / lastAppliedControlScale
    end

    return forward, side, 'PLAYER'
end

local function recoverNpcMovementInput(controls)
    local forward = number(controls.movement, 0.0)
    local side = number(controls.sideMovement, 0.0)
    local magnitude = math.sqrt(forward * forward + side * side)

    -- NPC ActorControls are not raw AI axes. OpenMW exposes movement after its
    -- internal speed/smoothing factor, so the magnitude is engine state rather
    -- than a stable AI throttle. Trying to reconstruct the hidden raw magnitude
    -- caused v0.47a-v0.47c feedback loops.
    --
    -- Use the bridge only for direction + moving/stopped state. Requiem owns
    -- the output magnitude directly from target/native speed each update.
    if magnitude <= number(cfg.movementInputThreshold, 0.05) then
        return 0.0, 0.0, 'STOPPED'
    end

    return forward / magnitude, side / magnitude, 'DIRECTION'
end

local function clearMovementControlOwnership()
    lastRawMovement = nil
    lastRawSideMovement = nil
    lastAppliedMovement = nil
    lastAppliedSideMovement = nil
    lastAppliedMagnitude = 1.0
    lastAppliedControlScale = 1.0
end

local function applyMovementSpeed(sourceSpeed, armorWeight, sprinting, dodging, swimming, dt)
    local controls = self.controls
    local observedForward = controls and number(controls.movement, 0.0) or 0.0
    local observedSide = controls and number(controls.sideMovement, 0.0) or 0.0
    local observedMagnitude = math.sqrt(observedForward * observedForward + observedSide * observedSide)

    local baseScale, baseVirtualModifier, armorMult, _, baseTargetWalk, sourceWalk =
        calculateMovementTarget(sourceSpeed, armorWeight, false, swimming)
    local sprintMult = sprinting and number(cfg.sprintSpeedMultiplier, 1.35) or 1.0
    local dodgeMult = dodging and number(dodgeCfg.speedMultiplier, 1.85) or 1.0
    local targetWalk = baseTargetWalk * sprintMult * dodgeMult
    local virtualModifier = baseVirtualModifier

    if isNpcActor() then
        -- v0.47j: NPC ActorControls are entirely vanilla-owned. No writes to
        -- movement, sideMovement, or run happen anywhere in Requiem. The Speed
        -- adapter itself is refreshed outside this function only when the slow
        -- fingerprint poll detects a real source change.
        targetWalk = npcCachedTargetWalk or baseTargetWalk
        npcNativeModeSpeed = 0.0
        local running = controls and controls.run == true and not swimming
        local getter = running and Actor.getRunSpeed or Actor.getWalkSpeed
        if getter then
            local ok, value = pcall(getter, self)
            npcNativeModeSpeed = ok and number(value, 0.0) or 0.0
        end

        virtualSpeedModifier = desiredModifiedSpeedForWalk(targetWalk) - sourceSpeed
        lastControlScale = 1.0
        clearMovementControlOwnership()
        return armorMult, 1.0, targetWalk, sourceWalk, 1.0,
            observedMagnitude, observedMagnitude, 'UNTOUCHED'
    end

    if not controls or not Actor.canMove(self) then
        virtualSpeedModifier = 0.0
        lastControlScale = 1.0
        clearPlayerSpeedAdapter()
        clearMovementControlOwnership()
        return 1.0, 1.0, nil, nil, 1.0, 0.0, 0.0, 'NONE'
    end

    -- PLAYER: adapt the effective Speed stat itself to the Requiem target.
    -- Scaling ActorControls magnitude is not a reliable speed limiter for the
    -- player in OpenMW (especially at extreme Speed values / animation root
    -- motion), and the old positive-only bridge could create a feedback loop.
    -- Keep direction controls at their recovered raw values and use an owned
    -- non-negative damage/modifier adapter instead.
    local rawForward, rawSide, recoveryMode = recoverPlayerMovementInput(controls)
    local rawMagnitude = math.sqrt(rawForward * rawForward + rawSide * rawSide)
    controls.movement = rawForward
    controls.sideMovement = rawSide

    local moving = rawMagnitude > number(cfg.movementInputThreshold, 0.05)
    if not moving then
        virtualSpeedModifier = 0.0
        lastControlScale = 1.0
        clearPlayerSpeedAdapter()
        clearMovementControlOwnership()
        return armorMult, sprintMult, targetWalk, sourceWalk, 1.0,
            observedMagnitude, rawMagnitude, recoveryMode
    end

    local engineRunMultiplier = math.max(
        1.0,
        number(core.getGMST('fBaseRunMultiplier'), number(cfg.engineBaseRunMultiplier, 1.60))
    )
    local desiredPlayerRun = math.max(1.0, number(cfg.playerRunSpeedMultiplier, 2.40))
    local playerRunning = not swimming and controls.run == true
    if sprinting or dodging then
        controls.run = true
        playerRunning = not swimming
    end

    local desiredEngineWalk = baseTargetWalk
    if playerRunning then
        desiredEngineWalk = desiredEngineWalk * desiredPlayerRun / engineRunMultiplier
    end
    if sprinting then
        desiredEngineWalk = desiredEngineWalk * sprintMult
    end
    if dodging then
        desiredEngineWalk = desiredEngineWalk * dodgeMult
    end

    local desiredEffectiveSpeed = desiredModifiedSpeedForWalk(desiredEngineWalk)
    local ownDamage, ownModifier = setPlayerSpeedAdapter(sourceSpeed, desiredEffectiveSpeed)
    virtualModifier = desiredEffectiveSpeed - sourceSpeed

    lastRawMovement = rawForward
    lastRawSideMovement = rawSide
    lastAppliedMovement = rawForward
    lastAppliedSideMovement = rawSide
    lastAppliedMagnitude = rawMagnitude
    lastAppliedControlScale = 1.0
    lastControlScale = 1.0
    virtualSpeedModifier = virtualModifier
    lastControlScale = 1.0
    return armorMult, sprintMult, targetWalk, sourceWalk, 1.0,
        observedMagnitude, rawMagnitude, recoveryMode
end

local function snapshotTrainingPosition()
    local p = self.position
    if not p then return nil end
    return {
        x = number(p.x, 0.0),
        y = number(p.y, 0.0),
        z = number(p.z, 0.0),
    }
end

local function movementTrainingModeMultiplier(swimming, sprinting)
    if swimming then
        return number(trainingCfg.swimMultiplier, 2.0), 'SWIM'
    end
    if sprinting then
        return number(trainingCfg.sprintMultiplier, 1.5), 'SPRINT'
    end
    if self.controls and self.controls.run == true then
        return number(trainingCfg.runMultiplier, 1.0), 'RUN'
    end
    return number(trainingCfg.walkMultiplier, 0.25), 'WALK'
end

local function grantPendingMovementTraining(skillId, mode, distance, equipmentMult)
    local batch = math.max(0.001, number(trainingCfg.grantBatchXp, 0.05))
    local pending = math.max(0.0, number(trainingPendingXp[skillId], 0.0))
    if pending + EPSILON < batch then return end

    local leveling = I.RequiemLeveling
    if not leveling or type(leveling.addSkillUseXp) ~= 'function' then
        return
    end

    local ok, success, awarded, category, learningMult = pcall(
        leveling.addSkillUseXp,
        skillId,
        pending,
        'movement-' .. string.lower(mode)
    )
    if not ok or success ~= true then return end

    trainingPendingXp[skillId] = 0.0
    if trainingCfg.debug == true then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:MovementSkillXP] %s | mode %s | distance %.1f | equipment x%.2f | raw batch %.3f | learning %s x%.2f | awarded %.3f',
            tostring(skillId), tostring(mode), number(distance, 0.0),
            number(equipmentMult, 1.0), number(pending, 0.0),
            tostring(category or 'Other'), number(learningMult, 1.0),
            number(awarded, pending)
        )) end
    end
end

local function updateMovementSkillTraining(swimming, sprinting)
    if self.type ~= Player or trainingCfg.enabled == false then
        return
    end

    local current = snapshotTrainingPosition()
    if not current then return end
    if not trainingLastPosition then
        trainingLastPosition = current
        return
    end

    local dx = current.x - trainingLastPosition.x
    local dy = current.y - trainingLastPosition.y
    local dz = current.z - trainingLastPosition.z
    trainingLastPosition = current

    local distance
    if swimming then
        distance = math.sqrt(dx * dx + dy * dy + dz * dz)
    else
        -- Vertical movement is intentionally excluded: jumping in place gives 0 XP.
        distance = math.sqrt(dx * dx + dy * dy)
    end

    if distance <= EPSILON then return end
    local maxDistance = math.max(1.0, number(trainingCfg.maxCreditedDistancePerUpdate, 256.0))
    if distance > maxDistance then
        if trainingCfg.debug == true then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:MovementSkillXP] RESET | implausible/teleport distance %.1f > %.1f',
                distance, maxDistance
            )) end
        end
        return
    end

    -- Only deliberate locomotion trains the skill. Being pushed/sliding while
    -- no movement input is held does not.
    if not isMoving() or not Actor.canMove(self) then return end

    local profile = defenseTraining.getProfile(self)
    local skillId = profile.skillId or 'evasion'
    local modeMult, mode = movementTrainingModeMultiplier(swimming, sprinting)
    local equipmentMult = 1.0
    if skillId == 'armor' then
        local bonus = math.min(
            math.max(0.0, number(profile.effectiveBodyArmorWeight, 0.0))
                * math.max(0.0, number(trainingCfg.armorXpBonusPercentPerEffectiveWeight, 0.50)),
            math.max(0.0, number(trainingCfg.armorXpBonusMaxPercent, 50.0))
        )
        equipmentMult = 1.0 + bonus / 100.0
    end

    local rawXp = distance
        * math.max(0.0, number(trainingCfg.xpPerWorldUnit, 0.00004))
        * math.max(0.0, modeMult)
        * equipmentMult
    if rawXp <= 0.0 then return end

    trainingPendingXp[skillId] = math.max(0.0, number(trainingPendingXp[skillId], 0.0)) + rawXp
    grantPendingMovementTraining(skillId, mode, distance, equipmentMult)
end

local function drainMovementFatigue(dt, athletics, armorWeight, sprinting, dodging)
    if dt <= 0.0 or not isMoving() or not Actor.canMove(self) then
        return 0.0
    end

    -- Dodge pays its explicit one-shot cost on activation; do not also charge
    -- sustained run Fatigue during the short burst.
    if dodging then
        return 0.0
    end

    local controls = self.controls
    if not controls or controls.sneak then
        return 0.0
    end

    local swimming = Actor.isSwimming(self)
    local running = controls.run == true

    local baseRate = 0.0
    if swimming then
        baseRate = running
            and number(cfg.swimRunFatiguePerSecond, 7.0)
            or number(cfg.swimFatiguePerSecond, 5.0)
    elseif running then
        baseRate = number(cfg.runFatiguePerSecond, 5.0)
    else
        -- Ordinary land walking is free.
        return 0.0
    end

    local athleticsMult = athleticsFatigueMultiplier(athletics)
    local armorMult = armorFatigueMultiplier(armorWeight, swimming)
    local sprintMult = sprinting and number(cfg.sprintFatigueMultiplier, 2.0) or 1.0
    local swimStaminaMult = 1.0
    if swimming then
        local reduction = math.max(0.0, math.min(100.0, number((pure.get(self) or {}).swimStaminaCostReductionPercent, 0.0)))
        swimStaminaMult = 1.0 - reduction / 100.0
    end
    local rate = baseRate * athleticsMult * armorMult * sprintMult * swimStaminaMult

    local fatigue = Actor.stats.dynamic.fatigue(self)
    if not fatigue then
        return 0.0
    end

    fatigue.current = math.max(0.0, number(fatigue.current, 0.0) - rate * dt)
    return rate
end

local function logNpcState(dt, snapshot, rawArmorWeight, armorWeight, athletics, fatigueRate, targetWalk, sourceWalk, controlScale, observedMagnitude, rawMagnitude, recoveryMode, swimming)
    if not isNpcActor() or not snapshot then
        return
    end

    npcDebugElapsed = npcDebugElapsed + math.max(0.0, number(dt, 0.0))
    local interval = speedSafetyCfg('npcMovementDebugInterval', 1.0)
    if npcDebugElapsed < interval then
        return
    end
    npcDebugElapsed = 0.0

    local currentSpeed = 0.0
    if Actor.getCurrentSpeed then
        local ok, value = pcall(Actor.getCurrentSpeed, self)
        if ok then
            currentSpeed = number(value, 0.0)
        end
    end

    local aiRun = self.controls and self.controls.run == true and not swimming
    if requiemDebugEnabled() then print(string.format(
        '[Requiem:MovementNPC] %s | source base %.1f damage %.1f modifier %.2f speed %.1f | adapter rev %d %s damage +%.2f modifier +%.2f | moving %s AIrun %s | input %.3f [UNTOUCHED] | nativeWalk %.1f -> target %.1f | nativeMode %.1f currentSpeed %.1f | armor %.1f->%.1f %s -%.1f%% | AthleticsDiag %.1f effect x%.2f | fatigue drain %.2f/s',
        tostring(self),
        snapshot.base,
        snapshot.damage,
        snapshot.modifier,
        snapshot.sourceSpeed,
        npcAdapterRevision,
        npcLastApplyReason,
        ownNpcSpeedDamage,
        ownNpcPositiveSpeedModifier,
        tostring(isMoving()),
        tostring(aiRun),
        number(observedMagnitude, 0.0),
        number(sourceWalk, targetWalk or 0.0),
        number(targetWalk, 0.0),
        npcNativeModeSpeed,
        currentSpeed,
        rawArmorWeight,
        armorWeight,
        swimming and 'swim' or 'land',
        armorSpeedPenaltyPercent(armorWeight, swimming),
        athletics,
        athleticsFatigueMultiplier(athletics),
        fatigueRate
    )) end
end

local function logPlayerState(sourceSpeed, rawArmorWeight, armorWeight, athletics, fatigueRate, targetWalk, swimming)
    if self.type ~= Player then
        return
    end

    debugElapsed = debugElapsed + 0.0 -- kept explicit for save compatibility/debug growth
    local pureSpeedBonus = pure.get(self).movementSpeedPercent
    local evasionSpeedBonus = evasionMovementSpeedBonusPercent()
    local signature = string.format(
        '%.1f/%.1f/%.1f/%.1f/%.1f/%.1f/%s/%.2f',
        sourceSpeed,
        pureSpeedBonus,
        evasionSpeedBonus,
        rawArmorWeight,
        armorWeight,
        athletics,
        tostring(sprintActive) .. '/' .. tostring(sprintInputSource),
        fatigueRate
    )
    if signature == lastLoggedState then
        return
    end
    lastLoggedState = signature

    local currentSpeed = 0.0
    if Actor.getCurrentSpeed then
        local ok, value = pcall(Actor.getCurrentSpeed, self)
        currentSpeed = ok and number(value, 0.0) or 0.0
    end

    if requiemDebugEnabled() then print(string.format(
        '[Requiem:Movement] SPD %.1f => attr %+0.1f%% + magic %+0.1f%% + Evasion %+0.1f%% = %+0.1f%% | armor raw %.1f -> effective %.1f => %s speed -%.1f%% fatigue x%.2f | AthleticsDiag %.1f => effect x%.2f | mode %s | sprint %s x%.2f | control x%.3f | fatigue drain %.2f/s%s | nativeModeSpeed %.1f | playerAdapter damage +%.2f modifier +%.2f',
        sourceSpeed,
        derived.speedMovementBonusPercent(sourceSpeed),
        pureSpeedBonus,
        evasionSpeedBonus,
        derived.speedMovementBonusPercent(sourceSpeed) + pureSpeedBonus + evasionSpeedBonus,
        rawArmorWeight,
        armorWeight,
        swimming and 'swim' or 'land',
        armorSpeedPenaltyPercent(armorWeight, swimming),
        armorFatigueMultiplier(armorWeight, swimming),
        athletics,
        athleticsFatigueMultiplier(athletics),
        (self.controls and self.controls.run == true and not swimming) and 'RUN' or 'WALK',
        sprintActive and ('ON[' .. sprintInputSource .. ']') or 'off',
        sprintActive and number(cfg.sprintSpeedMultiplier, 1.35) or 1.0,
        lastControlScale,
        fatigueRate,
        targetWalk and string.format(' | targetWalk %.1f', targetWalk) or '',
        currentSpeed,
        ownPlayerSpeedDamage,
        ownPositiveSpeedModifier
    )) end
end

local function powerAttackMovementLocked()
    if self.type ~= Player then return false end
    local tempo = I.RequiemAttackTempo
    if not tempo or type(tempo.isPowerMovementLocked) ~= 'function' then return false end
    local ok, locked = pcall(tempo.isPowerMovementLocked)
    return ok and locked == true
end

local function chargePowerAttackActive()
    if self.type ~= Player then return false end
    local tempo = I.RequiemAttackTempo
    if not tempo or type(tempo.isChargePowerAttackActive) ~= 'function' then return false end
    local ok, active = pcall(tempo.isChargePowerAttackActive)
    return ok and active == true
end

local function updateMovement(dt)
    if not actorRelevant() then
        return
    end

    if core.isWorldPaused() then
        -- Do not churn the NPC stat adapter when menus/dialogues pause the world.
        -- It remains stable until the actor actually becomes inactive.
        if self.type == Player then
            sprintActive = false
            sprintInputSource = 'NONE'
            dodgeActive = false
            dodgeInputSource = 'NONE'
            dodgeTimer = 0.0
            dodgeInvulnerabilityTimer = 0.0
            dodgeCooldownTimer = 0.0
            dodgeSuppressSprintUntilRelease = false
            lastControlScale = 1.0
            clearPlayerSpeedAdapter()
            trainingLastPosition = nil
        end
        return
    end

    local snapshot = readSourceSpeed()
    if not snapshot then
        return
    end
    local sourceSpeed = snapshot.sourceSpeed
    cachedSourceSpeed = sourceSpeed
    local rawArmorWeight, armorWeight = getEquippedArmorWeights()
    local athletics = getAthletics()
    local swimming = Actor.isSwimming(self)

    if isNpcActor() then
        refreshNpcSpeedAdapter(dt, snapshot, rawArmorWeight, armorWeight, swimming)
    end

    updateDodgeState(dt)
    local powerMoveLocked = powerAttackMovementLocked()
    local chargePower = chargePowerAttackActive()
    sprintActive, sprintInputSource = isPlayerSprintRequested()
    if chargePower and self.type == Player then
        -- Charge owns sprint momentum through Strike + Recovery.
        sprintActive = true
        sprintInputSource = 'POWER_CHARGE'
        if self.controls then self.controls.run = true end
    elseif powerMoveLocked and self.type == Player then
        -- v0.84m ordinary moving Power attacks use WALK through charged hold and
        -- Strike, stop at the exact Recovery boundary, then remain stopped only
        -- until the native visual follow completes. No Run-step is used.
        sprintActive = false
        sprintInputSource = 'POWER_ATTACK_LOCK'
        if self.controls then self.controls.run = false end
    elseif sprintActive and self.controls then
        self.controls.run = true
    end

    -- v0.88 Guard locomotion progression: default Guard is WALK, Defensive
    -- Stance unlocks RUN, Unstoppable Charge unlocks SPRINT with a shield.
    if self.type == Player then
        local guard = I.RequiemGuard
        if guard and type(guard.getState) == 'function' and guard.getState() ~= 'IDLE' then
            local canRun = type(guard.canRunWhileGuarding) == 'function' and guard.canRunWhileGuarding() == true
            local canSprint = type(guard.canSprintWhileGuarding) == 'function' and guard.canSprintWhileGuarding() == true
            if sprintActive and not canSprint then
                sprintActive = false
                sprintInputSource = 'GUARD_RUN_LIMIT'
                if self.controls then self.controls.run = canRun end
            elseif not canRun and self.controls then
                sprintActive = false
                sprintInputSource = 'GUARD_WALK'
                self.controls.run = false
            end
        end
    end

    local _, _, targetWalk, sourceWalk, controlScale, observedMagnitude, rawMagnitude, recoveryMode =
        applyMovementSpeed(sourceSpeed, armorWeight, sprintActive, dodgeActive, swimming, dt)
    if chargePower and self.controls then
        self.controls.run = true
    elseif powerMoveLocked and self.controls then
        self.controls.run = false
    end
    updateMovementSkillTraining(swimming, sprintActive)
    local fatigueRate = drainMovementFatigue(dt, athletics, armorWeight, sprintActive, dodgeActive)

    cachedArmorWeight = armorWeight
    cachedArmorPenaltyPercent = armorSpeedPenaltyPercent(armorWeight, swimming)
    cachedAthletics = athletics
    cachedFatigueMultiplier = athleticsFatigueMultiplier(athletics)

    logPlayerState(sourceSpeed, rawArmorWeight, armorWeight, athletics, fatigueRate, targetWalk, swimming)
    logNpcState(dt, snapshot, rawArmorWeight, armorWeight, athletics, fatigueRate, targetWalk, sourceWalk, controlScale, observedMagnitude, rawMagnitude, recoveryMode, swimming)
end

local function getRuntimeBreakdown()
    local sourceSpeed = getSourceSpeed()
    local rawArmorWeight, armorWeight, armorReduction = getEquippedArmorWeights()
    local athletics = getAthletics()
    local swimming = Actor.isSwimming(self)
    local armorPenalty = armorSpeedPenaltyPercent(armorWeight, swimming)
    local landArmorPenalty = armorSpeedPenaltyPercent(armorWeight, false)
    local swimArmorPenalty = armorSpeedPenaltyPercent(armorWeight, true)
    return {
        sourceSpeed = sourceSpeed,
        attributeSpeedBonusPercent = derived.speedMovementBonusPercent(sourceSpeed),
        pureSpeedBonusPercent = pure.get(self).movementSpeedPercent,
        evasionSpeedBonusPercent = evasionMovementSpeedBonusPercent(),
        speedBonusPercent = derived.speedMovementBonusPercent(sourceSpeed) + pure.get(self).movementSpeedPercent + evasionMovementSpeedBonusPercent(),
        equippedArmorRawWeight = rawArmorWeight,
        equippedArmorWeight = armorWeight,
        equippedArmorWeightReduction = armorReduction,
        armorSpeedPenaltyPercent = armorPenalty,
        landArmorSpeedPenaltyPercent = landArmorPenalty,
        swimArmorSpeedPenaltyPercent = swimArmorPenalty,
        armorSpeedMultiplier = 1.0 - armorPenalty / 100.0,
        swimming = swimming,
        athletics = athletics,
        athleticsFatigueMultiplier = athleticsFatigueMultiplier(athletics),
        armorFatigueMultiplier = armorFatigueMultiplier(armorWeight, swimming),
        landArmorFatigueMultiplier = armorFatigueMultiplier(armorWeight, false),
        swimArmorFatigueMultiplier = armorFatigueMultiplier(armorWeight, true),
        sprintActive = sprintActive,
        powerAttackMovementLocked = powerAttackMovementLocked(),
        chargePowerAttackActive = chargePowerAttackActive(),
        sprintInputSource = sprintInputSource,
        sprintSpeedMultiplier = number(cfg.sprintSpeedMultiplier, 1.35),
        sprintFatigueMultiplier = number(cfg.sprintFatigueMultiplier, 2.0),
        dodgeActive = dodgeActive,
        dodgeInputSource = dodgeInputSource,
        dodgeInvulnerable = dodgeInvulnerabilityTimer > 0.0,
        dodgeRemainingSeconds = dodgeTimer,
        dodgeInvulnerabilityRemainingSeconds = dodgeInvulnerabilityTimer,
        dodgeCooldownRemainingSeconds = dodgeCooldownTimer,
        dodgeSpeedMultiplier = number(dodgeCfg.speedMultiplier, 1.85),
        dodgeFatigueCost = number(dodgeCfg.fatigueCost, 15.0),
        dodgeHeavyArmorBlocked = isWearingRestrictedEvasionArmor(),
        dodgeUnlocked = dodgeUnlocked(),
        appliedSpeedModifier = virtualSpeedModifier,
        externalSpeedModifier = 0.0,
        lastWrittenTotalModifier = nil,
        ownershipResyncCount = 0,
        movementControlScale = lastControlScale,
        positiveSpeedBridge = self.type == Player and ownPositiveSpeedModifier or 0.0,
        playerSpeedDamageAdapter = self.type == Player and ownPlayerSpeedDamage or 0.0,
        npcSpeedDamageAdapter = isNpcActor() and ownNpcSpeedDamage or 0.0,
        npcPositiveSpeedAdapter = isNpcActor() and ownNpcPositiveSpeedModifier or 0.0,
        npcSpeedAdapterRevision = isNpcActor() and npcAdapterRevision or 0,
        npcSpeedAdapterReason = isNpcActor() and npcLastApplyReason or 'NONE',
        legacyRunawayCleaned = legacyRunawayCleaned,
        legacyMovementDamageCleaned = legacyMovementDamageCleaned,
    }
end


local function onUpdate(dt)
    dt = math.max(0.0, number(dt, 0.0))

    if isNpcActor() then
        npcMovementTickElapsed = npcMovementTickElapsed + dt
        if not npcAdapterPendingApply and npcMovementTickElapsed < NPC_MOVEMENT_TICK_SECONDS then
            return
        end
        dt = npcMovementTickElapsed
        npcMovementTickElapsed = 0.0
    elseif self.type == Player then
        local guard = I.RequiemGuard
        local guardActive = guard and type(guard.getState) == 'function' and guard.getState() ~= 'IDLE'
        local controls = self.controls
        local moving = controls and movementMagnitude() > number(cfg.movementInputThreshold, 0.05)
        local fastPath = moving == true or sprintActive == true or dodgeActive == true or guardActive == true
        if fastPath then
            playerIdleMovementTickElapsed = 0.0
        else
            playerIdleMovementTickElapsed = playerIdleMovementTickElapsed + dt
            if playerIdleMovementTickElapsed < PLAYER_IDLE_MOVEMENT_TICK_SECONDS then
                return
            end
            dt = playerIdleMovementTickElapsed
            playerIdleMovementTickElapsed = 0.0
        end
    end

    updateMovement(dt)
    local guard = I.RequiemGuard
    if guard and type(guard.getState)=='function' and guard.getState() ~= 'IDLE' and self.controls then
        local canRun = type(guard.canRunWhileGuarding)=='function' and guard.canRunWhileGuarding() == true
        local canSprint = type(guard.canSprintWhileGuarding)=='function' and guard.canSprintWhileGuarding() == true
        if not canRun then
            sprintActive=false; self.controls.run=false
        elseif sprintActive and not canSprint then
            sprintActive=false; self.controls.run=true
        end
    end
end

local function resetNpcAdapterCache()
    npcMovementTickElapsed = 0.0
    npcAdapterInitialized = false
    npcAdapterPendingApply = false
    npcRefreshElapsed = 0.0
    npcCachedSourceSpeed = nil
    npcCachedRawArmorWeight = nil
    npcCachedArmorWeight = nil
    npcCachedSwimming = nil
    npcCachedTargetWalk = nil
    npcNativeModeSpeed = 0.0
end

local function onActive()
    if self.type == Player then
        trainingLastPosition = nil
        playerIdleMovementTickElapsed = 0.0
    end
    if isNpcActor() then
        -- Apply on the first active simulation update. This avoids racing the
        -- engine's activation/AI initialization while still making activation
        -- the sole lifecycle trigger for the initial adapter write.
        npcAdapterPendingApply = true
        npcRefreshElapsed = 0.0
    end
end

local function onInactive()
    npcMovementTickElapsed = 0.0
    playerIdleMovementTickElapsed = 0.0
    sprintActive = false
    sprintInputSource = 'NONE'
    dodgeActive = false
    dodgeInputSource = 'NONE'
    dodgeTimer = 0.0
    dodgeInvulnerabilityTimer = 0.0
    dodgeCooldownTimer = 0.0
    dodgeSuppressSprintUntilRelease = false
    lastControlScale = 1.0
    if self.type == Player then
        trainingLastPosition = nil
        clearPlayerSpeedAdapter()
    elseif isNpcActor() then
        clearNpcSpeedAdapter()
        resetNpcAdapterCache()
    end
    clearMovementControlOwnership()
end

local function onSave()
    return {
        stateVersion = MOVEMENT_STATE_VERSION,
        legacyRunawayCleaned = legacyRunawayCleaned,
        legacyMovementDamageCleaned = legacyMovementDamageCleaned,
        playerSpeedDamage = self.type == Player and ownPlayerSpeedDamage or 0.0,
        playerPositiveSpeedModifier = self.type == Player and ownPositiveSpeedModifier or 0.0,
        npcSpeedDamage = isNpcActor() and ownNpcSpeedDamage or 0.0,
        npcPositiveSpeedModifier = isNpcActor() and ownNpcPositiveSpeedModifier or 0.0,
    }
end

local function migrateLegacyMovementState(data)
    local stat = getSpeedStat()
    if not stat then
        return
    end

    local base = number(stat.base, 0.0)
    local damage = math.max(0.0, number(stat.damage, 0.0))
    local modifier = number(stat.modifier, 0.0)
    local savedOwn = type(data) == 'table' and number(data.appliedSpeedModifier, 0.0) or 0.0
    local savedExternal = type(data) == 'table' and number(data.externalSpeedModifier, modifier) or modifier
    local runawayThreshold = speedSafetyCfg('legacyNpcRunawayModifierThreshold', 300.0)
    local baseThreshold = speedSafetyCfg('legacyNpcRunawayBaseMax', 200.0)
    local matchEpsilon = speedSafetyCfg('legacyMovementDamageMatchEpsilon', 0.25)

    -- v0.44-v0.47 could recursively reinterpret OpenMW's converted negative
    -- modifier as an external positive modifier. On a save carrying that
    -- unmistakable runaway signature, restore the unmodified attribute.
    local runaway = isNpcActor() and base <= baseThreshold
        and (modifier > runawayThreshold or savedExternal > runawayThreshold)
    if runaway then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:MovementNPC:MIGRATION_V3] %s | runaway Speed state base %.1f damage %.1f modifier %.2f savedExternal %.2f savedOwn %.2f -> damage 0 modifier 0',
            tostring(self), base, damage, modifier, savedExternal, savedOwn
        )) end
        stat.damage = 0.0
        stat.modifier = 0.0
        legacyRunawayCleaned = true
        legacyMovementDamageCleaned = damage > EPSILON
        return
    end

    -- OpenMW 0.51 turns a negative AttributeStat.modifier into `damage`. The
    -- old ownership adapter then often created a matching positive compensation.
    -- Clean only the strong Requiem signatures so legitimate Damage Speed is
    -- not silently removed.
    local negativeOwnConverted = savedOwn < -matchEpsilon
        and damage > matchEpsilon
        and math.abs(savedExternal - damage) <= matchEpsilon
    local pairedDamageCompensation = damage > matchEpsilon
        and math.abs(modifier - damage) <= matchEpsilon
        and math.abs(savedExternal - modifier) <= matchEpsilon

    if negativeOwnConverted or pairedDamageCompensation then
        local restoredModifier = savedExternal - damage
        if restoredModifier < 0.0 and math.abs(restoredModifier) <= matchEpsilon then
            restoredModifier = 0.0
        end

        -- Never write a negative modifier here: that is the OpenMW behaviour
        -- which created the corruption in the first place.
        if restoredModifier >= 0.0 then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:Movement%s:MIGRATION_V3] %s | converted movement Speed state base %.1f damage %.1f modifier %.2f savedExternal %.2f savedOwn %.2f -> damage 0 modifier %.2f',
                isNpcActor() and 'NPC' or '',
                tostring(self), base, damage, modifier, savedExternal, savedOwn, restoredModifier
            )) end
            stat.damage = 0.0
            stat.modifier = restoredModifier
            legacyMovementDamageCleaned = true
        end
    end
end

local function onLoad(data)
    -- Remove any serialized player movement adapter before rebuilding it from
    -- the real current Speed/armor/run state. v0.61b owns both damage and a
    -- positive modifier; external effects are preserved.
    if self.type == Player and type(data) == 'table' then
        local savedDamage = math.max(0.0, number(data.playerSpeedDamage, 0.0))
        local savedPositive = math.max(0.0, number(data.playerPositiveSpeedModifier, 0.0))
        if savedDamage > EPSILON or savedPositive > EPSILON then
            local stat = getSpeedStat()
            if stat then
                stat.damage = math.max(0.0, number(stat.damage, 0.0) - savedDamage)
                local restoredModifier = number(stat.modifier, 0.0) - savedPositive
                if restoredModifier >= 0.0 then
                    stat.modifier = restoredModifier
                else
                    stat.modifier = 0.0
                    stat.damage = math.max(0.0, number(stat.damage, 0.0) + math.abs(restoredModifier))
                end
            end
        end
    end
    ownPlayerSpeedDamage = 0.0
    ownPositiveSpeedModifier = 0.0

    -- Remove a serialized v0.47i/v0.47j NPC stat adapter before rebuilding it from
    -- current equipment/skills. This keeps the adapter save-safe.
    if isNpcActor() and type(data) == 'table' then
        local savedDamage = math.max(0.0, number(data.npcSpeedDamage, 0.0))
        local savedModifier = math.max(0.0, number(data.npcPositiveSpeedModifier, 0.0))
        if savedDamage > EPSILON or savedModifier > EPSILON then
            local stat = getSpeedStat()
            if stat then
                stat.damage = math.max(0.0, number(stat.damage, 0.0) - savedDamage)
                local restoredModifier = number(stat.modifier, 0.0) - savedModifier
                if restoredModifier >= 0.0 then
                    stat.modifier = restoredModifier
                else
                    stat.modifier = 0.0
                    stat.damage = math.max(0.0, number(stat.damage, 0.0) + math.abs(restoredModifier))
                end
            end
        end
    end
    ownNpcSpeedDamage = 0.0
    ownNpcPositiveSpeedModifier = 0.0

    if type(data) ~= 'table' or number(data.stateVersion, 0) < MOVEMENT_STATE_VERSION then
        migrateLegacyMovementState(data)
    else
        legacyRunawayCleaned = data.legacyRunawayCleaned == true
        legacyMovementDamageCleaned = data.legacyMovementDamageCleaned == true
    end

    virtualSpeedModifier = 0.0
    lastControlScale = 1.0
    clearMovementControlOwnership()
    sprintActive = false
    sprintInputSource = 'NONE'
    dodgeActive = false
    dodgeInputSource = 'NONE'
    dodgeTimer = 0.0
    dodgeInvulnerabilityTimer = 0.0
    dodgeCooldownTimer = 0.0
    dodgeSuppressSprintUntilRelease = false
    cachedSourceSpeed = nil
    trainingLastPosition = nil
    trainingPendingXp = { evasion = 0.0, armor = 0.0 }
    npcDebugElapsed = 0.0
    resetNpcAdapterCache()
    if isNpcActor() then
        npcAdapterPendingApply = true
    end
end

return {
    interfaceName = 'RequiemMovement',
    interface = {
        version = 13,
        getSourceSpeed = getSourceSpeed,
        getAppliedSpeedModifier = function() return virtualSpeedModifier end,
        getBreakdown = getRuntimeBreakdown,
        isMoving = isMoving,
        isRunning = function()
            if powerAttackMovementLocked() then return false end
            return isMoving() and self.controls and (self.controls.run == true or sprintActive) and not Actor.isSwimming(self)
        end,
        isSprinting = function() return sprintActive end,
        isDodging = function() return dodgeActive end,
        isDodgeInvulnerable = function() return dodgeInvulnerabilityTimer > 0.0 end,
        getDodgeInputSource = function() return dodgeInputSource end,
    },
    engineHandlers = {
        onActive = onActive,
        onUpdate = onUpdate,
        onInactive = onInactive,
        onSave = onSave,
        onLoad = onLoad,
    },
}
