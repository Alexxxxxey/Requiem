---@omw-context local
-- Morrowind Requiem v0.96z80c Guard core + PLAYER input bridge hotfix + deterministic NPC Guard AI.
--
-- N'Garde is used only as an external animation/resource dependency. Its
-- ngarde.omwscripts gameplay logic must stay disabled. Requiem owns the full
-- Guard calculation and exposes a same-actor interface consumed by combat.lua.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local anim = require('openmw.animation')
local nearby = require('openmw.nearby')
local balance = require('scripts.Requiem.balance_config')
local derived = require('scripts.Requiem.derived_attributes')
local pure = require('scripts.Requiem.pure_bonuses')
local common = require('scripts.Requiem.guard_common')

local AI = I.AI

local Actor = types.Actor
local Armor = types.Armor
local Creature = types.Creature
local NPC = types.NPC
local Player = types.Player
local Weapon = types.Weapon

local cfg = balance.combat.guard
local npcAiCfg = cfg.npcAi or {}
local DEBUG = cfg.debugLogging ~= false
local NPC_AI_DEBUG = DEBUG and npcAiCfg.debugLogging ~= false

local input = nil
if self.type == Player then
    input = require('openmw.input')
end

local STATE_IDLE = 'IDLE'
local STATE_RAISING = 'RAISING'
local STATE_READY = 'READY'

local state = STATE_IDLE
local activeTool = nil
local perfectWindowRemaining = 0.0
local recoveryRemaining = 0.0
local raisedPriority = nil
local raisedBlendMask = nil
local missingAnimationLogged = {}
local ngardeConflictLogged = false
local lastToolSignature = nil
local holdDebugRemaining = 0.0

-- v0.47 NPC Guard AI runtime. The AI only decides when to request the same
-- Guard used by the player; none of these fields alter Guard effectiveness.
local npcThreat = nil
local npcThreatMemoryRemaining = 0.0
local npcReactionRemaining = nil
local npcGuardHoldRemaining = 0.0
local npcVoluntaryCooldownRemaining = 0.0

-- Every active actor script can announce its own physical wind-up to nearby
-- actors. Receivers accept the signal only when their own Combat AI targets
-- the attacker, so this is deterministic threat routing rather than aggro.
local outgoingThreatCooldown = 0.0
local outgoingRangedCharging = false

local function clamp(value, low, high)
    value = tonumber(value) or 0.0
    return math.max(low, math.min(high, value))
end

local function dynamicMaximum(stat)
    if not stat then
        return 0.0
    end
    return math.max(
        0.0,
        (tonumber(stat.base) or 0.0) + (tonumber(stat.modifier) or 0.0)
    )
end

local function getFatigueStat()
    return Actor.stats.dynamic.fatigue(self)
end

local function getFatigueRatio()
    local fatigue = getFatigueStat()
    if not fatigue then
        return 1.0
    end
    local maximum = dynamicMaximum(fatigue)
    if maximum <= 0.0 then
        return 0.0
    end
    return clamp((tonumber(fatigue.current) or 0.0) / maximum, 0.0, 1.0)
end

local function getEndurance()
    local getter = Actor.stats and Actor.stats.attributes and Actor.stats.attributes.endurance
    if not getter then
        return 0.0
    end
    local ok, stat = pcall(getter, self)
    if not ok or not stat then
        return 0.0
    end
    return math.max(0.0, tonumber(stat.modified) or tonumber(stat.base) or 0.0)
end

local function naturalFatigueRegenRate(fatigue)
    if cfg.holdFatigueNetOfNaturalRegen == false or not fatigue then
        return 0.0
    end

    local health = Actor.stats.dynamic.health(self)
    if health and (tonumber(health.current) or 0.0) <= 0.0 then
        return 0.0
    end

    -- Match attribute_effects.lua exactly: Fatigue regenerates as a percentage
    -- of the CURRENT maximum, while its base percent is derived from the
    -- frozen starting Fatigue for the player (Requiem-style StaminaRate).
    local regenCap = math.max(0.0, (tonumber(fatigue.base) or 0.0) + (tonumber(fatigue.modifier) or 0.0))
    local current = tonumber(fatigue.current) or 0.0
    if regenCap <= 0.0 or current >= regenCap - 0.0001 then
        return 0.0
    end

    local regenCfg = balance.fatigueRegen or {}
    local basePercent = tonumber(regenCfg.npcFallbackPercentMaxFatiguePerSecond) or 0.80
    if self.type == Player and I.RequiemLeveling and I.RequiemLeveling.getResourceBreakdown then
        local ok, resources = pcall(I.RequiemLeveling.getResourceBreakdown)
        local startingFatigue = ok and resources and resources.fatigue and tonumber(resources.fatigue.startingBase) or nil
        if startingFatigue ~= nil then
            basePercent = (tonumber(regenCfg.basePercentConstant) or 0.70)
                + startingFatigue * (tonumber(regenCfg.percentPerStartingFatigue) or 0.001)
        end
    end

    local bonusPercent = 0.0
    if derived and derived.enduranceFatigueRegenBonusPercent then
        bonusPercent = tonumber(derived.enduranceFatigueRegenBonusPercent(getEndurance())) or 0.0
    end
    local pureBonuses = pure and pure.get and pure.get(self) or nil
    bonusPercent = bonusPercent + math.max(0.0, tonumber(pureBonuses and pureBonuses.fatigueRegenerationPercent) or 0.0)

    local finalPercent = math.max(0.0, basePercent) * (1.0 + bonusPercent / 100.0)
    return math.max(0.0, regenCap * finalPercent / 100.0)
end

local function getBlockSkill()
    if not NPC.objectIsInstance(self) then
        return 0.0
    end
    local getter = NPC.stats and NPC.stats.skills and NPC.stats.skills.block
    if not getter then
        return 0.0
    end
    local ok, stat = pcall(getter, self)
    if not ok or not stat then
        return 0.0
    end
    return math.max(0.0, tonumber(stat.modified) or 0.0)
end

local function getEquipment(slot)
    local ok, item = pcall(Actor.getEquipment, self, slot)
    if ok then
        return item
    end
    return nil
end

local TWO_HANDED = {
    [Weapon.TYPE.LongBladeTwoHand] = true,
    [Weapon.TYPE.BluntTwoClose] = true,
    [Weapon.TYPE.BluntTwoWide] = true,
    [Weapon.TYPE.SpearTwoWide] = true,
    [Weapon.TYPE.AxeTwoHand] = true,
    [Weapon.TYPE.MarksmanBow] = true,
    [Weapon.TYPE.MarksmanCrossbow] = true,
}

local MELEE_ANIMATION = {
    [Weapon.TYPE.ShortBladeOneHand] = {
        group = '1hSupportedHighGuard',
        speed = 2.4074,
        torso = true,
        vfxBone = 'Bip01 Parry Sparks 0',
    },
    [Weapon.TYPE.LongBladeOneHand] = {
        group = '1hSwHighGuard',
        speed = 2.4074,
        torso = false,
        vfxBone = 'Bip01 Parry Sparks 1',
    },
    [Weapon.TYPE.LongBladeTwoHand] = {
        group = '2hSwHighGuard',
        speed = 2.333335,
        torso = true,
        vfxBone = 'Bip01 Parry Sparks 1',
    },
    [Weapon.TYPE.BluntOneHand] = {
        group = '1hSupportedHighGuard',
        speed = 2.4074,
        torso = true,
        vfxBone = 'Bip01 Parry Sparks 1',
    },
    [Weapon.TYPE.BluntTwoClose] = {
        group = '2hAxeBluntGuard',
        speed = 2.333335,
        torso = true,
        vfxBone = 'Bip01 Parry Sparks 1',
    },
    [Weapon.TYPE.BluntTwoWide] = {
        group = '2hStaffSpearGuard',
        speed = 2.333335,
        torso = true,
        vfxBone = 'Bip01 Parry Sparks 1',
    },
    [Weapon.TYPE.SpearTwoWide] = {
        group = '2hStaffSpearGuard',
        speed = 2.333335,
        torso = true,
        vfxBone = 'Bip01 Parry Sparks 0',
    },
    [Weapon.TYPE.AxeOneHand] = {
        group = '1hSupportedHighGuard',
        speed = 2.4074,
        torso = true,
        vfxBone = 'Bip01 Parry Sparks 1',
    },
    [Weapon.TYPE.AxeTwoHand] = {
        group = '2hAxeBluntGuard',
        speed = 2.333335,
        torso = true,
        vfxBone = 'Bip01 Parry Sparks 1',
    },
}

local function animationMask(includeTorso, shieldOnly)
    if shieldOnly then
        return anim.BLEND_MASK.LeftArm
    end

    local mask = anim.BLEND_MASK.LeftArm + anim.BLEND_MASK.RightArm
    if includeTorso then
        mask = mask + anim.BLEND_MASK.Torso
    end
    return mask
end

local function animationPriority(includeTorso, shieldOnly)
    local priority = {}
    priority[anim.BONE_GROUP.LeftArm] = anim.PRIORITY.Block
    if not shieldOnly then
        priority[anim.BONE_GROUP.RightArm] = anim.PRIORITY.Block
    end
    if includeTorso then
        priority[anim.BONE_GROUP.Torso] = anim.PRIORITY.Block
    end
    return priority
end

local function itemConditionData(item, record)
    -- v0.64: classic equipment durability is fully disabled.  Guard never
    -- treats an item as broken and never scales absorption by condition.
    if not record then return 1.0, 1.0, 1.0 end
    local maximum = math.max(1.0, tonumber(record.health) or 1.0)
    return 1.0, maximum, maximum
end

local function toolSignature(tool)
    if not tool then
        return 'none'
    end
    local itemId = tool.item and tostring(tool.item.id) or 'none'
    return string.format('%s:%s:%s', tool.kind, itemId, tostring(tool.weaponType or 'none'))
end

local function selectGuardTool()
    if Creature.objectIsInstance(self) then
        return nil
    end

    local right = getEquipment(Actor.EQUIPMENT_SLOT.CarriedRight)
    local rightRecord = nil
    local weaponType = nil
    if right and Weapon.objectIsInstance(right) then
        local ok, record = pcall(Weapon.record, right)
        if ok and record then
            rightRecord = record
            weaponType = record.type
        end
    end

    local twoHanded = weaponType and TWO_HANDED[weaponType] == true
    local left = getEquipment(Actor.EQUIPMENT_SLOT.CarriedLeft)

    -- A real shield is preferred over a one-handed weapon.
    if not twoHanded and left and Armor.objectIsInstance(left) then
        local ok, record = pcall(Armor.record, left)
        if ok and record then
            local conditionRatio, condition, maxCondition = itemConditionData(left, record)
            if condition > 0.0 then
                return {
                    kind = 'shield',
                    item = left,
                    record = record,
                    weight = math.max(0.0, tonumber(record.weight) or 0.0),
                    conditionRatio = conditionRatio,
                    condition = condition,
                    maxCondition = maxCondition,
                    animation = 'shieldraise',
                    animationSpeed = 1.66665,
                    vfxBone = 'Shield Bone',
                    blendMask = animationMask(false, true),
                    priority = animationPriority(false, true),
                    arcDegrees = tonumber(cfg.frontArcDegrees.shield) or 160.0,
                }
            end
        end
    end

    if rightRecord and MELEE_ANIMATION[weaponType] then
        local animationCfg = MELEE_ANIMATION[weaponType]
        local conditionRatio, condition, maxCondition = itemConditionData(right, rightRecord)
        if condition > 0.0 then
            return {
                kind = 'weapon',
                item = right,
                record = rightRecord,
                weaponType = weaponType,
                weight = math.max(0.0, tonumber(rightRecord.weight) or 0.0),
                conditionRatio = conditionRatio,
                condition = condition,
                maxCondition = maxCondition,
                animation = animationCfg.group,
                animationSpeed = animationCfg.speed,
                vfxBone = animationCfg.vfxBone or 'Weapon Bone',
                blendMask = animationMask(animationCfg.torso, false),
                priority = animationPriority(animationCfg.torso, false),
                arcDegrees = tonumber(cfg.frontArcDegrees.weapon) or 140.0,
            }
        end
    end

    -- Bare-hand Guard exists, but initially only protects against another
    -- humanoid Hand-to-Hand attack. It never stops weapon hits.
    if not rightRecord then
        return {
            kind = 'handtohand',
            item = nil,
            record = nil,
            weight = 0.0,
            conditionRatio = 1.0,
            condition = 1.0,
            maxCondition = 1.0,
            animation = 'h2hblock',
            animationSpeed = 2.4074,
            vfxBone = 'Bip01 L Hand',
            blendMask = animationMask(true, false),
            priority = animationPriority(true, false),
            arcDegrees = tonumber(cfg.frontArcDegrees.handtohand) or 120.0,
        }
    end

    return nil
end

local RANGED_WEAPON = {
    [Weapon.TYPE.MarksmanBow] = true,
    [Weapon.TYPE.MarksmanCrossbow] = true,
    [Weapon.TYPE.MarksmanThrown] = true,
}

local function objectIsValid(object)
    if not object then
        return false
    end
    local ok, valid = pcall(object.isValid, object)
    return ok and valid == true
end

local function distanceSquared(a, b)
    if not a or not b then
        return math.huge
    end
    local ok, value = pcall(function()
        local delta = a.position - b.position
        return delta.x * delta.x + delta.y * delta.y + delta.z * delta.z
    end)
    if not ok then
        return math.huge
    end
    return value
end

local function objectInSelfFrontArc(object, arcDegrees)
    if not object then
        return false
    end
    local ok, result = pcall(function()
        local relative = self.rotation:inverse() * (object.position - self.position)
        local planarSq = relative.x * relative.x + relative.y * relative.y
        if planarSq <= 0.000001 then
            return true
        end
        if relative.y <= 0.0 then
            return false
        end
        local halfArc = math.rad(clamp(arcDegrees, 0.0, 360.0) * 0.5)
        local cosHalf = math.cos(halfArc)
        return relative.y * relative.y >= cosHalf * cosHalf * planarSq
    end)
    return ok and result == true
end

local function outgoingAttackProfile()
    local right = getEquipment(Actor.EQUIPMENT_SLOT.CarriedRight)
    if right and Weapon.objectIsInstance(right) then
        local ok, record = pcall(Weapon.record, right)
        if ok and record then
            if RANGED_WEAPON[record.type] then
                return I.Combat.ATTACK_SOURCE_TYPES.Ranged, math.max(0.1, tonumber(record.reach) or 1.0), false
            end
            return I.Combat.ATTACK_SOURCE_TYPES.Melee, math.max(0.1, tonumber(record.reach) or 1.0), false
        end
    end
    -- Bare-hand humanoids are the only attacks eligible for bare-hand Guard.
    return I.Combat.ATTACK_SOURCE_TYPES.Melee, 1.0, not Creature.objectIsInstance(self)
end

local function addUniqueTarget(list, seen, target)
    if not objectIsValid(target) or target.id == self.id or seen[target.id] then
        return
    end
    seen[target.id] = true
    list[#list + 1] = target
end

local function outgoingThreatTargets()
    local targets = {}
    local seen = {}

    -- Do not depend on OMWMusicCombatTargetsChanged here. In heavily modded
    -- setups that event can legitimately report an empty player-side list even
    -- while an NPC has an active Combat package. Nearby broadcast is robust for
    -- player->NPC and NPC->NPC; the receiver validates combat ownership.
    for _, target in ipairs(nearby.actors) do
        if target.type == NPC then
            addUniqueTarget(targets, seen, target)
        end
    end
    return targets
end

local function sendOutgoingThreat(sourceType, reach, humanoidHandToHand, phase)
    local targets = outgoingThreatTargets()
    if #targets == 0 then
        return
    end

    local maxDistance = nil
    if sourceType == I.Combat.ATTACK_SOURCE_TYPES.Melee then
        local combatDistance = tonumber(core.getGMST('fCombatDistance')) or 128.0
        maxDistance = math.max(
            0.0,
            reach * combatDistance * (tonumber(npcAiCfg.meleeThreatReachMultiplier) or 1.35)
        )
    end

    local outgoingArc = tonumber(npcAiCfg.outgoingThreatArcDegrees) or 120.0
    for _, target in ipairs(targets) do
        if objectInSelfFrontArc(target, outgoingArc) then
            target:sendEvent(common.threatEvent, {
                attacker = self,
                sourceType = sourceType,
                maxDistance = maxDistance,
                humanoidHandToHand = humanoidHandToHand == true,
                phase = phase,
            })
        end
    end
end

local function updateOutgoingThreats(dt)
    if npcAiCfg.enabled == false or core.isWorldPaused() then
        outgoingThreatCooldown = 0.0
        outgoingRangedCharging = false
        return
    end
    if Actor.getStance(self) ~= Actor.STANCE.Weapon or not self.controls then
        outgoingThreatCooldown = 0.0
        outgoingRangedCharging = false
        return
    end

    outgoingThreatCooldown = math.max(0.0, outgoingThreatCooldown - dt)
    local sourceType, reach, humanoidHandToHand = outgoingAttackProfile()
    local attacking = self.controls.use ~= self.ATTACK_TYPE.NoAttack

    if sourceType == I.Combat.ATTACK_SOURCE_TYPES.Ranged then
        if attacking then
            outgoingRangedCharging = true
            -- Shields can read the obvious ranged draw/aim and establish a
            -- sustained Guard. Weapon defenders ignore this phase because
            -- their ranged defence is Perfect-only.
            if outgoingThreatCooldown <= 0.0 then
                sendOutgoingThreat(sourceType, reach, humanoidHandToHand, 'aim')
                outgoingThreatCooldown = tonumber(npcAiCfg.threatRefreshSeconds) or 0.15
            end
        elseif outgoingRangedCharging then
            -- Weapon defenders get their timing cue only on projectile release.
            sendOutgoingThreat(sourceType, reach, humanoidHandToHand, 'release')
            outgoingRangedCharging = false
            outgoingThreatCooldown = 0.0
        end
        return
    end

    outgoingRangedCharging = false
    if attacking and outgoingThreatCooldown <= 0.0 then
        sendOutgoingThreat(sourceType, reach, humanoidHandToHand, 'windup')
        outgoingThreatCooldown = tonumber(npcAiCfg.threatRefreshSeconds) or 0.15
    end
end

local function weightFactor(tool, exponent, minFactor, maxFactor)
    if not tool or tool.kind == 'handtohand' then
        return 1.0
    end

    local reference = tonumber(cfg.referenceWeight[tool.kind]) or 10.0
    if reference <= 0.0 or tool.weight <= 0.0 then
        return 1.0
    end

    return clamp((tool.weight / reference) ^ exponent, minFactor, maxFactor)
end

local function guardWeightFactor(tool)
    return weightFactor(
        tool,
        tonumber(cfg.absorptionWeightExponent) or 0.15,
        tonumber(cfg.absorptionWeightFactorMin) or 0.85,
        tonumber(cfg.absorptionWeightFactorMax) or 1.15
    )
end


local function baseAbsorption(tool, _blockSkill)
    local entry = cfg.absorption[tool.kind]
    if not entry then
        return 0.0
    end

    local value = tonumber(entry.base) or 0.0
    if self.type == Player then
        local perks = I.RequiemPerks
        if perks and type(perks.guardAbsorptionMultiplier) == 'function' then
            local ok, mult = pcall(perks.guardAbsorptionMultiplier, tool.kind)
            if ok then value = value * math.max(0.0, tonumber(mult) or 1.0) end
        end
    end
    return clamp(value, 0.0, tonumber(entry.cap) or 1.0)
end

local function plannedAbsorption(tool, blockSkill, fatigueRatio)
    local fatigueFactor = (tonumber(cfg.fatigueAbsorptionFloor) or 0.60)
        + (1.0 - (tonumber(cfg.fatigueAbsorptionFloor) or 0.60)) * fatigueRatio
    local entry = cfg.absorption[tool.kind]
    local cap = entry and tonumber(entry.cap) or 1.0
    -- Alchemical Fortify Block is an explicit Guard-effect hook, not raw Block
    -- skill. Magnitude is additive percentage points to ordinary Guard
    -- absorption. Perfect Parry remains timing/perk-owned.
    local magicBonus = 0.0
    if pure and type(pure.effectMagnitude) == 'function' then
        magicBonus = math.max(0.0, tonumber(pure.effectMagnitude(self, 'block')) or 0.0) / 100.0
    end
    return clamp(
        baseAbsorption(tool, blockSkill)
            * fatigueFactor
            * guardWeightFactor(tool)
            + magicBonus,
        0.0,
        cap
    )
end

local function perfectWindowSeconds(tool, _blockSkill, fatigueRatio)
    local baseWindow = tonumber(cfg.perfectWindowBaseSeconds) or 0.10
    if self.type == Player then
        local perks = I.RequiemPerks
        if perks and type(perks.guardPerfectWindowMultiplier) == 'function' then
            local ok, mult = pcall(perks.guardPerfectWindowMultiplier, tool.kind)
            if ok then baseWindow = baseWindow * math.max(0.0, tonumber(mult) or 1.0) end
        end
    end
    local fatigueFactor = (tonumber(cfg.perfectWindowFatigueFloor) or 0.65)
        + (1.0 - (tonumber(cfg.perfectWindowFatigueFloor) or 0.65)) * fatigueRatio
    local toolFactor = tonumber(cfg.perfectWindowToolFactor[tool.kind]) or 1.0
    return clamp(
        baseWindow * fatigueFactor * toolFactor,
        0.0,
        tonumber(cfg.perfectWindowCapSeconds) or 0.25
    )
end

local function perkGuardFatigueMultiplier()
    if self.type ~= Player then return 1.0 end
    local perks = I.RequiemPerks
    if not perks or type(perks.guardFatigueMultiplier) ~= 'function' then
        return 1.0
    end
    local ok, mult = pcall(perks.guardFatigueMultiplier)
    if not ok then return 1.0 end
    return math.max(0.0, tonumber(mult) or 1.0)
end

local function racialGuardFatigueMultiplier()
    local reduction = math.max(0.0, math.min(100.0, tonumber((pure.get(self) or {}).staminaCostReductionPercent) or 0.0))
    return 1.0 - reduction / 100.0
end

local function intoxicationGuardFatigueMultiplier()
    local alcohol = I.RequiemAlcohol
    if not alcohol or type(alcohol.getState) ~= 'function' then return 1.0 end
    local ok, state = pcall(alcohol.getState)
    if not ok or type(state) ~= 'table' then return 1.0 end
    return math.max(1.0, tonumber(state.attackBlockStaminaCostMultiplier) or 1.0)
end

local function contactFatigueCost(tool, absorbedLoad, _blockSkill)
    local baseCost = tonumber(cfg.baseContactFatigueCost[tool.kind]) or 0.0
    return math.max(
        0.0,
        (baseCost
            + math.max(0.0, absorbedLoad)
                * (tonumber(cfg.contactFatiguePerAbsorbedRaw) or 0.30))
            * perkGuardFatigueMultiplier()
            * racialGuardFatigueMultiplier()
            * intoxicationGuardFatigueMultiplier()
    )
end

local function holdFatiguePerSecond(tool, _blockSkill)
    return math.max(
        0.0,
        (tonumber(cfg.holdFatiguePerSecond[tool.kind]) or 0.0)
            * perkGuardFatigueMultiplier()
            * racialGuardFatigueMultiplier()
            * intoxicationGuardFatigueMultiplier()
    )
end


local function perkValue(name, fallback)
    local perks = I.RequiemPerks
    if perks and type(perks[name]) == 'function' then
        local ok, value = pcall(perks[name])
        if ok and tonumber(value) ~= nil then return tonumber(value) end
    end
    return fallback
end
local function refundFatigue(amount)
    amount = math.max(0.0, tonumber(amount) or 0.0)
    if amount <= 0.0 then return 0.0 end
    local fatigue = getFatigueStat()
    if not fatigue then return 0.0 end
    local before = tonumber(fatigue.current) or 0.0
    fatigue.current = math.min(dynamicMaximum(fatigue), before + amount)
    return math.max(0.0, (tonumber(fatigue.current) or before) - before)
end
local function lowerGuard(reason, applyRecovery)
    if state == STATE_IDLE then
        return
    end

    if raisedPriority and raisedBlendMask and anim.hasAnimation(self) then
        pcall(I.AnimationController.playBlendedAnimation, 'idle1', {
            startKey = 'loop start',
            stopKey = 'loop stop',
            priority = raisedPriority,
            autoDisable = true,
            blendMask = raisedBlendMask,
        })
    end

    if DEBUG and self.type == Player then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:GuardState] %s -> IDLE | %s',
            state,
            tostring(reason or 'lower')
        )) end
    elseif NPC_AI_DEBUG and self.type == NPC then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:GuardAI] LOWER | Actor %s | State %s | Reason %s',
            tostring(self),
            state,
            tostring(reason or 'lower')
        )) end
    end

    state = STATE_IDLE
    activeTool = nil
    lastToolSignature = nil
    perfectWindowRemaining = 0.0
    holdDebugRemaining = 0.0
    raisedPriority = nil
    raisedBlendMask = nil

    if self.type == NPC then
        npcThreat = nil
        npcThreatMemoryRemaining = 0.0
        npcReactionRemaining = nil
        npcGuardHoldRemaining = 0.0
        if not applyRecovery then
            npcVoluntaryCooldownRemaining = math.max(
                npcVoluntaryCooldownRemaining,
                tonumber(npcAiCfg.voluntaryLowerCooldownSeconds) or 0.15
            )
        end
    end

    if applyRecovery then
        recoveryRemaining = math.max(
            recoveryRemaining,
            tonumber(cfg.guardBreakRecoverySeconds) or 0.75
        )
    end
end

local function guardRaiseAnimationSpeed(tool)
    local speed = tonumber(tool and tool.animationSpeed) or 1.0
    if self.type ~= NPC then
        return speed
    end

    -- v0.63e: NPC Block skill no longer grants hidden reaction/animation speed.
    -- Future NPC combat profiles/perk effects may provide an explicit multiplier.
    local multiplier = tonumber(npcAiCfg.raiseAnimationSpeedMultiplierAtBlock0) or 1.0
    return speed * math.max(0.01, multiplier)
end

local function raiseGuard()
    if state ~= STATE_IDLE or recoveryRemaining > 0.0 then
        return false
    end

    local tool = selectGuardTool()
    if not tool then
        return false
    end

    local group = string.lower(tool.animation)
    if not anim.hasGroup(self, group) then
        if DEBUG and not missingAnimationLogged[group] then
            missingAnimationLogged[group] = true
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:Guard] Missing animation group "%s". Install N\'Garde animation assets and enable Use Additional Animation Sources.',
                tool.animation
            )) end
        end
        return false
    end

    local raiseAnimationSpeed = guardRaiseAnimationSpeed(tool)
    local ok, err = pcall(I.AnimationController.playBlendedAnimation, tool.animation, {
        startKey = 'start',
        stopKey = 'stop',
        priority = tool.priority,
        autoDisable = false,
        blendMask = tool.blendMask,
        speed = raiseAnimationSpeed,
    })
    if not ok then
        if DEBUG and self.type == Player then
            if requiemDebugEnabled() then print('[Requiem:Guard] Could not start guard animation: ' .. tostring(err)) end
        end
        return false
    end

    state = STATE_RAISING
    activeTool = tool
    lastToolSignature = toolSignature(tool)
    raisedPriority = tool.priority
    raisedBlendMask = tool.blendMask
    perfectWindowRemaining = 0.0
    holdDebugRemaining = 0.0

    if DEBUG and self.type == Player then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:GuardState] IDLE -> RAISING | %s | animation %s',
            tool.kind,
            tool.animation
        )) end
    elseif NPC_AI_DEBUG and self.type == NPC then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:GuardAI] RAISE | Actor %s | Tool %s | BlockDiag %.1f | Fatigue %.0f%% | animation %s speed x%.2f',
            tostring(self),
            tool.kind,
            getBlockSkill(),
            getFatigueRatio() * 100.0,
            tool.animation,
            raiseAnimationSpeed
        )) end
    end
    return true
end

local guardInputWasPressed = false

local function rawGuardActionPressed()
    -- v0.90a: Boolean Actions are refreshed immediately before PLAYER onFrame.
    -- Prefer the player input bridge (same proven path as Sprint/Dodge) so this
    -- actor-local onUpdate never depends on action-refresh ordering.
    local bridge = I.RequiemSprintInput
    if bridge and type(bridge.isGuardPressed) == 'function' then
        local ok, value = pcall(bridge.isGuardPressed)
        if ok then return value == true, 'PLAYER_BRIDGE' end
    end

    -- Compatibility fallback for unusual script orders / older bridge builds.
    if input then
        local ok, value = pcall(input.getBooleanActionValue, common.guardActionKey)
        if ok then return value == true, 'DIRECT_FALLBACK' end
    end
    return false, 'NONE'
end

local function guardActionRequested()
    if self.type ~= Player then
        return false
    end

    local pressed, source = rawGuardActionPressed()
    if pressed ~= guardInputWasPressed then
        guardInputWasPressed = pressed
        if DEBUG then
            local encumbrance, capacity = 0.0, 0.0
            pcall(function() encumbrance = number(Actor.getEncumbrance(self), 0.0) end)
            pcall(function() capacity = number(Actor.getCapacity(self), 0.0) end)
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:GuardInput] %s | source=%s | stance=%s | canMove=%s | paused=%s | encumbrance=%.1f capacity=%.1f overloaded=%s',
                pressed and 'PRESSED' or 'RELEASED',
                tostring(source),
                tostring(Actor.getStance(self)),
                tostring(Actor.canMove(self)),
                tostring(core.isWorldPaused()),
                encumbrance, capacity, tostring(capacity > 0.0 and encumbrance > capacity)
            )) end
        end
    end

    if not pressed then return false end
    if not Player.isCharGenFinished(self) or core.isWorldPaused() then
        return false
    end
    if not Actor.canMove(self) then
        return false
    end
    if Actor.getStance(self) ~= Actor.STANCE.Weapon then
        return false
    end
    return true
end

local function attackerInFront(attacker, arcDegrees)
    if not attacker then
        return false
    end

    local ok, result = pcall(function()
        local relative = self.rotation:inverse() * (attacker.position - self.position)
        local distanceSq = relative.x * relative.x + relative.y * relative.y
        if distanceSq <= 0.000001 then
            return true
        end

        local forward = relative.y
        if forward <= 0.0 then
            return false
        end

        local halfRadians = math.rad(clamp(arcDegrees, 0.0, 180.0) * 0.5)
        local cosHalf = math.cos(halfRadians)
        return forward * forward >= cosHalf * cosHalf * distanceSq
    end)

    return ok and result == true
end

local function pointInFront(point, arcDegrees)
    if not point then return false end
    local ok, result = pcall(function()
        local relative = self.rotation:inverse() * (point - self.position)
        local distanceSq = relative.x * relative.x + relative.y * relative.y
        if distanceSq <= 0.000001 then return true end
        local forward = relative.y
        if forward <= 0.0 then return false end
        local halfRadians = math.rad(clamp(arcDegrees, 0.0, 180.0) * 0.5)
        local cosHalf = math.cos(halfRadians)
        return forward * forward >= cosHalf * cosHalf * distanceSq
    end)
    return ok and result == true
end

local function threatSourceName(sourceType)
    if sourceType == I.Combat.ATTACK_SOURCE_TYPES.Ranged then
        return 'RANGED'
    end
    return 'MELEE'
end

local function npcHardCanGuard()
    if self.type ~= NPC or npcAiCfg.enabled == false or core.isWorldPaused() then
        return false
    end
    local okDead, dead = pcall(Actor.isDead, self)
    if okDead and dead then
        return false
    end
    if AI and AI.isFleeing then
        local okFlee, fleeing = pcall(AI.isFleeing)
        if okFlee and fleeing then
            return false
        end
    end
    if not Actor.canMove(self) or Actor.getStance(self) ~= Actor.STANCE.Weapon then
        return false
    end
    return selectGuardTool() ~= nil
end

local function npcCanStartGuard()
    if not npcHardCanGuard() then
        return false
    end
    return getFatigueRatio() >= (tonumber(npcAiCfg.minimumFatigueRatioToRaise) or 0.08)
end

local function npcReactionSeconds()
    -- v0.63e: Block skill is not an implicit AI reaction bonus.
    local reaction = tonumber(npcAiCfg.reactionSecondsAtBlock0) or 0.42
    reaction = reaction
        + (1.0 - getFatigueRatio())
            * (tonumber(npcAiCfg.reactionFatiguePenaltyAtZero) or 0.10)
    return math.max(0.0, reaction)
end

local function npcIsFightingAttacker(attacker)
    if not AI or not objectIsValid(attacker) then
        return false
    end

    -- Prefer the complete Combat target list because another AI mod may
    -- briefly rotate/restart the active package. Any current Combat package
    -- targeting this attacker is enough to establish that the threat belongs
    -- to this NPC; nearby civilians therefore ignore the broadcast.
    if AI.getTargets then
        local ok, targets = pcall(AI.getTargets, 'Combat')
        if ok and type(targets) == 'table' then
            for _, target in pairs(targets) do
                if objectIsValid(target) and target.id == attacker.id then
                    return true
                end
            end
        end
    end

    if AI.getActiveTarget then
        local ok, target = pcall(AI.getActiveTarget, 'Combat')
        if ok and objectIsValid(target) and target.id == attacker.id then
            return true
        end
    end

    if AI.getActivePackage then
        local ok, package = pcall(AI.getActivePackage)
        if ok and package and string.lower(tostring(package.type or '')) == 'combat'
            and objectIsValid(package.target) and package.target.id == attacker.id
        then
            return true
        end
    end
    return false
end

local function npcThreatEligible(threat, tool)
    if not threat or not tool or not objectIsValid(threat.attacker) then
        return false
    end
    if threat.sourceType ~= I.Combat.ATTACK_SOURCE_TYPES.Melee
        and threat.sourceType ~= I.Combat.ATTACK_SOURCE_TYPES.Ranged
    then
        return false
    end
    if tool.kind == 'handtohand' then
        if threat.sourceType == I.Combat.ATTACK_SOURCE_TYPES.Ranged
            or threat.humanoidHandToHand ~= true
        then
            return false
        end
    end
    if threat.sourceType == I.Combat.ATTACK_SOURCE_TYPES.Ranged
        and tool.kind == 'weapon'
        and threat.phase ~= 'release'
    then
        return false
    end
    if not attackerInFront(threat.attacker, tool.arcDegrees) then
        return false
    end
    local maxDistance = tonumber(threat.maxDistance)
    if maxDistance and maxDistance > 0.0 then
        if distanceSquared(self, threat.attacker) > maxDistance * maxDistance then
            return false
        end
    end
    return true
end

local function onGuardThreat(data)
    if self.type ~= NPC or npcAiCfg.enabled == false or type(data) ~= 'table' then
        return
    end
    local attacker = data.attacker
    if not objectIsValid(attacker) then
        return
    end
    if not npcIsFightingAttacker(attacker) then
        return
    end

    local tool = selectGuardTool()
    local threat = {
        attacker = attacker,
        sourceType = data.sourceType,
        maxDistance = tonumber(data.maxDistance),
        humanoidHandToHand = data.humanoidHandToHand == true,
        phase = tostring(data.phase or ''),
    }
    if not npcThreatEligible(threat, tool) then
        return
    end
    if not npcHardCanGuard() then
        return
    end

    local newThreat = not npcThreat
        or not objectIsValid(npcThreat.attacker)
        or npcThreat.attacker.id ~= attacker.id
        or npcThreat.sourceType ~= threat.sourceType

    npcThreat = threat
    npcThreatMemoryRemaining = tonumber(npcAiCfg.threatMemorySeconds) or 0.70

    if state == STATE_READY then
        if threat.sourceType == I.Combat.ATTACK_SOURCE_TYPES.Ranged
            and activeTool and activeTool.kind == 'weapon'
        then
            npcGuardHoldRemaining = math.max(
                npcGuardHoldRemaining,
                perfectWindowRemaining
                    + (tonumber(npcAiCfg.rangedWeaponPerfectGraceSeconds) or 0.05)
            )
        else
            npcGuardHoldRemaining = math.max(
                npcGuardHoldRemaining,
                tonumber(npcAiCfg.holdAfterThreatSeconds) or 0.65
            )
        end
    elseif state == STATE_IDLE and (newThreat or npcReactionRemaining == nil) then
        npcReactionRemaining = npcReactionSeconds()
    end

    if NPC_AI_DEBUG and newThreat then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:GuardAI] THREAT | Actor %s | From %s | Source %s%s | Tool %s | BlockDiag %.1f | Fatigue %.0f%% | Reaction %.3fs',
            tostring(self),
            tostring(attacker),
            threatSourceName(threat.sourceType),
            threat.phase ~= '' and ('/' .. string.upper(threat.phase)) or '',
            tool and tool.kind or 'none',
            getBlockSkill(),
            getFatigueRatio() * 100.0,
            tonumber(npcReactionRemaining) or 0.0
        )) end
    end
end

local function updateNpcGuardAi(dt)
    if self.type ~= NPC or npcAiCfg.enabled == false then
        return
    end

    npcVoluntaryCooldownRemaining = math.max(0.0, npcVoluntaryCooldownRemaining - dt)
    if npcThreatMemoryRemaining > 0.0 then
        npcThreatMemoryRemaining = math.max(0.0, npcThreatMemoryRemaining - dt)
    end

    if state ~= STATE_IDLE then
        if not npcHardCanGuard() then
            lowerGuard('AI can no longer guard', false)
            return
        end
        if state == STATE_READY then
            npcGuardHoldRemaining = math.max(0.0, npcGuardHoldRemaining - dt)
            if npcGuardHoldRemaining <= 0.0 then
                lowerGuard('AI threat timeout', false)
            end
        end
        return
    end

    if not npcThreat or npcThreatMemoryRemaining <= 0.0 then
        npcThreat = nil
        npcReactionRemaining = nil
        return
    end

    local tool = selectGuardTool()
    if not npcThreatEligible(npcThreat, tool) then
        npcThreat = nil
        npcThreatMemoryRemaining = 0.0
        npcReactionRemaining = nil
        return
    end
    if not npcCanStartGuard() then
        return
    end

    if npcReactionRemaining == nil then
        npcReactionRemaining = npcReactionSeconds()
    else
        npcReactionRemaining = math.max(0.0, npcReactionRemaining - dt)
    end
    if npcReactionRemaining > 0.0 or npcVoluntaryCooldownRemaining > 0.0 then
        return
    end

    -- Do not cancel an NPC's own committed attack just to begin Guard. The
    -- reaction stays pending while the threat remains fresh and can start as
    -- soon as vanilla AI releases its attack control.
    if self.controls and self.controls.use ~= self.ATTACK_TYPE.NoAttack then
        return
    end

    if raiseGuard() then
        if npcThreat.sourceType == I.Combat.ATTACK_SOURCE_TYPES.Ranged
            and activeTool and activeTool.kind == 'weapon'
        then
            -- READY/text-key establishes the precise Perfect-window hold.
            npcGuardHoldRemaining = 0.0
        else
            npcGuardHoldRemaining = tonumber(npcAiCfg.holdAfterThreatSeconds) or 0.65
        end
        npcReactionRemaining = nil
    else
        -- Missing animation/equipment should not cause a raise attempt every
        -- frame. A later fresh threat can try again.
        npcVoluntaryCooldownRemaining = math.max(
            npcVoluntaryCooldownRemaining,
            tonumber(npcAiCfg.voluntaryLowerCooldownSeconds) or 0.15
        )
    end
end

local function isHumanoidH2HAttack(attack)
    if not attack
        or attack.sourceType ~= I.Combat.ATTACK_SOURCE_TYPES.Melee
        or attack.weapon ~= nil
        or not attack.attacker
    then
        return false
    end
    return not Creature.objectIsInstance(attack.attacker)
end

local function damageComponents(attack)
    if not attack or type(attack.damage) ~= 'table' then
        return 0.0, 0.0
    end
    return math.max(0.0, tonumber(attack.damage.health) or 0.0),
        math.max(0.0, tonumber(attack.damage.fatigue) or 0.0)
end

local function spendFatigue(amount)
    amount = math.max(0.0, tonumber(amount) or 0.0)
    local fatigue = getFatigueStat()
    if not fatigue then
        return 0.0, 0.0
    end
    local before = math.max(0.0, tonumber(fatigue.current) or 0.0)
    local paid = math.min(before, amount)
    fatigue.current = before - paid
    return paid, before
end

local function sendAttackerFatigue(attacker, amount)
    amount = math.max(0.0, tonumber(amount) or 0.0)
    if amount <= 0.0 or not attacker then
        return
    end
    attacker:sendEvent(common.attackerFatigueEvent, { amount = amount })
end

local function applyDurabilityLoss(_tool, _amount)
    -- v0.64: no-op by design. Requiem has no classic equipment wear/repair loop.
end

local function awardBlockXp(absorbedHealth, absorbedFatigue, perfect)
    if self.type ~= Player
        or not I.SkillProgression
        or not I.SkillProgression.skillUsed
        or not I.SkillProgression.SKILL_USE_TYPES
        or not I.SkillProgression.SKILL_USE_TYPES.Block_Success
    then
        return 0.0
    end

    local health = Actor.stats.dynamic.health(self)
    local fatigue = getFatigueStat()
    local maxHealth = dynamicMaximum(health)
    local maxFatigue = dynamicMaximum(fatigue)

    local threat = 0.0
    if maxHealth > 0.0 then
        threat = threat + math.max(0.0, absorbedHealth) / maxHealth
    end
    if maxFatigue > 0.0 then
        threat = threat
            + (tonumber(cfg.blockXpFatigueThreatWeight) or 0.50)
                * math.max(0.0, absorbedFatigue) / maxFatigue
    end

    local scale = clamp(
        (tonumber(cfg.blockXpBaseScale) or 0.25)
            + threat * (tonumber(cfg.blockXpThreatMultiplier) or 4.0),
        tonumber(cfg.blockXpScaleMin) or 0.25,
        tonumber(cfg.blockXpScaleMax) or 2.0
    )
    if perfect then
        scale = scale * (tonumber(cfg.perfectBlockXpMultiplier) or 1.25)
    end

    local ok = pcall(I.SkillProgression.skillUsed, 'block', {
        useType = I.SkillProgression.SKILL_USE_TYPES.Block_Success,
        scale = scale,
        requiemGuard = true,
        requiemGuardPerfect = perfect == true,
        requiemGuardThreat = threat,
    })
    if not ok then
        return 0.0
    end
    return scale
end

local function feedbackOutcomeKey(outcome)
    outcome = string.upper(tostring(outcome or 'BLOCK'))
    if outcome == 'PERFECT' then
        return 'perfect'
    elseif outcome == 'GUARD_BREAK' then
        return 'guardBreak'
    end
    return 'block'
end

local function playGuardVisualFeedback(tool, outcome)
    local visual = cfg.visualFeedback or {}
    if visual.enabled == false or not tool then
        return false, false
    end

    local outcomeKey = feedbackOutcomeKey(outcome)
    local sparkPlayed = false
    local sparkModel = visual.sparkModel or 'meshes/e/spark.nif'
    local preferredBone = tool.vfxBone
    local fallbackBone = tool.kind == 'shield' and 'Shield Bone'
        or (tool.kind == 'handtohand' and 'Bip01 L Hand' or 'Weapon Bone')
    local boneName = preferredBone
    if boneName and not anim.hasBone(self, boneName) then
        boneName = fallbackBone
    end

    if boneName and anim.hasBone(self, boneName) then
        local ok = pcall(anim.addVfx, self, sparkModel, {
            boneName = boneName,
            loop = false,
        })
        sparkPlayed = ok == true
    end

    local shieldReactionPlayed = false
    if tool.kind == 'shield' and anim.hasGroup(self, visual.shieldHitAnimation or 'shield') then
        local speeds = visual.shieldHitAnimationSpeed
        local speed = type(speeds) == 'table' and tonumber(speeds[outcomeKey]) or tonumber(speeds)
        speed = speed or 2.0
        local ok = pcall(I.AnimationController.playBlendedAnimation, visual.shieldHitAnimation or 'shield', {
            startKey = 'block start',
            stopKey = 'block stop',
            priority = {
                [anim.BONE_GROUP.LeftArm] = anim.PRIORITY.Block,
                [anim.BONE_GROUP.Torso] = anim.PRIORITY.Block,
            },
            autoDisable = true,
            blendMask = anim.BLEND_MASK.LeftArm + anim.BLEND_MASK.Torso,
            speed = speed,
        })
        shieldReactionPlayed = ok == true
    end

    if DEBUG and self.type == Player then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:GuardVFX] %s | Tool %s | Spark %s%s | ShieldReaction %s',
            string.upper(tostring(outcome or 'BLOCK')),
            tool.kind,
            sparkPlayed and 'YES' or 'NO',
            boneName and (' @ ' .. boneName) or '',
            shieldReactionPlayed and 'YES' or 'NO'
        )) end
    end
    return sparkPlayed, shieldReactionPlayed
end

local function playGuardSoundFeedback(tool, outcome)
    local audio = cfg.audioFeedback or {}
    if audio.enabled == false or not tool or not core.sound or not core.sound.playSoundFile3d then
        return false
    end

    local outcomeKey = feedbackOutcomeKey(outcome)
    local outcomeMap = audio[outcomeKey]
    if outcomeMap == false then
        if DEBUG and self.type == Player then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:GuardSFX] %s | Tool %s | SILENT',
                string.upper(tostring(outcome or 'BLOCK')),
                tool.kind
            )) end
        end
        return false
    end
    outcomeMap = outcomeMap or audio.block or {}
    local profile = 'light'
    if tool.kind == 'handtohand' then
        profile = 'handtohand'
    elseif (tonumber(tool.weight) or 0.0) >= (tonumber(audio.heavyToolWeight) or 15.0) then
        profile = 'heavy'
    end

    local data = outcomeMap[profile] or outcomeMap.light
    if type(data) ~= 'table' or not data.file then
        return false
    end

    local ok = pcall(core.sound.playSoundFile3d, data.file, self, {
        volume = math.max(0.0, tonumber(data.volume) or 1.0),
        pitch = math.max(0.01, tonumber(data.pitch) or 1.0),
        loop = false,
    })

    if DEBUG and self.type == Player then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:GuardSFX] %s | Tool %s | Profile %s | Sound %s | %s',
            string.upper(tostring(outcome or 'BLOCK')),
            tool.kind,
            profile,
            tostring(data.file),
            ok and 'YES' or 'NO'
        )) end
    end
    return ok == true
end

local function playGuardFeedback(tool, outcome)
    playGuardVisualFeedback(tool, outcome)
    playGuardSoundFeedback(tool, outcome)
end

local function logGuardResult(label, attack, tool, data)
    if not DEBUG then
        return
    end

    if requiemDebugEnabled() then print(string.format(
        '[Requiem:Guard] %s | Source %s | Defender %s | Tool %s | BlockDiag %.1f | Fatigue %.0f%% | Incoming H %.2f F %.2f | Absorb %.1f%% => H %.2f F %.2f | Defender FP cost %.2f | Attacker FP %.2f | Durability %.2f | XP x%.2f%s',
        label,
        attack.sourceType == I.Combat.ATTACK_SOURCE_TYPES.Ranged and 'RANGED' or 'MELEE',
        tostring(self),
        tool.kind,
        data.blockSkill,
        data.fatigueRatio * 100.0,
        data.incomingHealth,
        data.incomingFatigue,
        data.absorption * 100.0,
        data.remainingHealth,
        data.remainingFatigue,
        data.defenderFatigueCost,
        data.attackerFatigueCost,
        data.durabilityLoss,
        data.xpScale,
        data.guardBreak and ' | GUARD BREAK' or ''
    )) end
end

local function logRangedGuardResult(label, tool, data)
    if not DEBUG or self.type ~= Player or not data then
        return
    end
    if requiemDebugEnabled() then print(string.format(
        '[Requiem:GuardRanged] %s | Tool %s | Incoming H %.2f F %.2f | Absorb %.1f%% | Defender FP %.2f | Attacker recoil %.2f',
        label,
        tool and tool.kind or 'none',
        tonumber(data.incomingHealth) or 0.0,
        tonumber(data.incomingFatigue) or 0.0,
        (tonumber(data.absorption) or 0.0) * 100.0,
        tonumber(data.defenderFatigueCost) or 0.0,
        tonumber(data.attackerFatigueCost) or 0.0
    )) end
end

local function applyToAttack(attack)
    if attack and attack.requiemGuardProcessed then
        return attack.requiemGuardResult
    end
    if attack then
        attack.requiemGuardProcessed = true
    end

    if state ~= STATE_READY or not activeTool or not attack or not attack.successful then
        return nil
    end
    if attack.sourceType ~= I.Combat.ATTACK_SOURCE_TYPES.Melee
        and attack.sourceType ~= I.Combat.ATTACK_SOURCE_TYPES.Ranged
    then
        return nil
    end

    local freshTool = selectGuardTool()
    if not freshTool or toolSignature(freshTool) ~= lastToolSignature then
        lowerGuard('equipment changed', false)
        return nil
    end
    activeTool = freshTool

    if not attackerInFront(attack.attacker, activeTool.arcDegrees) then
        return nil
    end

    local incomingHealth, incomingFatigue = damageComponents(attack)
    local incomingLoad = incomingHealth + incomingFatigue
    if incomingLoad <= 0.0 then
        return nil
    end

    local humanoidH2H = isHumanoidH2HAttack(attack)
    if activeTool.kind == 'handtohand' and not humanoidH2H then
        return nil
    end

    local perfectCandidate = perfectWindowRemaining > 0.0

    -- A weapon can only stop projectiles with a Perfect Parry. Shields may
    -- normally block ranged attacks. Bare hands never block ranged attacks.
    if attack.sourceType == I.Combat.ATTACK_SOURCE_TYPES.Ranged then
        if activeTool.kind == 'handtohand' then
            return nil
        end
        if activeTool.kind == 'weapon' and not perfectCandidate then
            return nil
        end
    end

    local blockSkill = getBlockSkill()
    local fatigueRatio = getFatigueRatio()
    local fatigue = getFatigueStat()
    local currentFatigue = fatigue and math.max(0.0, tonumber(fatigue.current) or 0.0) or 0.0

    -- Perfect Parry: pure timing, but still requires enough Fatigue to absorb
    -- the complete incoming RAW load. If resources are insufficient, it falls
    -- through into an ordinary Guard calculation.
    if perfectCandidate then
        local perfectAbsorption = clamp(perkValue('guardPerfectAbsorption', tonumber(cfg.perfectBaseAbsorption) or 0.75), 0.0, 1.0)
        local absorbedLoad = incomingLoad * perfectAbsorption
        local fullCost = contactFatigueCost(activeTool, absorbedLoad, blockSkill)
            * math.max(0.0, perkValue('guardPerfectFatigueCostMultiplier', tonumber(cfg.perfectBaseFatigueCostMultiplier) or 0.75))
        if currentFatigue + 0.0001 >= fullCost then
            perfectWindowRemaining = 0.0
            local paid = select(1, spendFatigue(fullCost))
            local remainingHealth = incomingHealth * (1.0 - perfectAbsorption)
            local remainingFatigue = incomingFatigue * (1.0 - perfectAbsorption)

            if attack.damage then
                if type(attack.damage.health) == 'number' then attack.damage.health = remainingHealth end
                if type(attack.damage.fatigue) == 'number' then attack.damage.fatigue = remainingFatigue end
            end

            local durabilityLoss = 0.0
            applyDurabilityLoss(activeTool, durabilityLoss)

            local attackerFatigue = 0.0
            if attack.sourceType == I.Combat.ATTACK_SOURCE_TYPES.Melee then
                attackerFatigue = incomingLoad * math.max(0.0, perkValue('guardPerfectAttackerFatiguePerIncomingRaw', tonumber(cfg.perfectBaseAttackerFatiguePerIncomingRaw) or 0.15))
                sendAttackerFatigue(attack.attacker, attackerFatigue)
            end

            local xpScale = awardBlockXp(incomingHealth, incomingFatigue, true)
            local result = {
                outcome = 'PERFECT',
                absorption = perfectAbsorption,
                incomingHealth = incomingHealth,
                incomingFatigue = incomingFatigue,
                remainingHealth = remainingHealth,
                remainingFatigue = remainingFatigue,
                defenderFatigueCost = paid,
                attackerFatigueCost = attackerFatigue,
                durabilityLoss = durabilityLoss,
                blockSkill = blockSkill,
                fatigueRatio = fatigueRatio,
                xpScale = xpScale,
                guardBreak = false,
            }
            attack.requiemGuardResult = result
            playGuardFeedback(activeTool, 'PERFECT')
            logGuardResult('PERFECT', attack, activeTool, result)
            if attack.sourceType == I.Combat.ATTACK_SOURCE_TYPES.Ranged then
                logRangedGuardResult('PERFECT', activeTool, result)
            end

            if fatigue and (tonumber(fatigue.current) or 0.0) <= 0.0 then
                lowerGuard('fatigue depleted', true)
            end
            return result
        end
    end

    -- Weapon Guard does not passively stop arrows/bolts/thrown weapons.
    if attack.sourceType == I.Combat.ATTACK_SOURCE_TYPES.Ranged
        and activeTool.kind ~= 'shield'
    then
        return nil
    end

    local absorption = plannedAbsorption(activeTool, blockSkill, fatigueRatio)
    if absorption <= 0.0 then
        return nil
    end

    local plannedAbsorbedHealth = incomingHealth * absorption
    local plannedAbsorbedFatigue = incomingFatigue * absorption
    local plannedAbsorbedLoad = plannedAbsorbedHealth + plannedAbsorbedFatigue
    local requiredFatigue = contactFatigueCost(activeTool, plannedAbsorbedLoad, blockSkill)

    local guardBreak = false
    local actualAbsorption = absorption
    local paid = 0.0

    if requiredFatigue > currentFatigue + 0.0001 then
        guardBreak = true
        local paymentRatio = 0.0
        if requiredFatigue > 0.0 then
            paymentRatio = clamp(currentFatigue / requiredFatigue, 0.0, 1.0)
        end
        local overloadFactor = (tonumber(cfg.overloadAbsorptionFloor) or 0.35)
            + (1.0 - (tonumber(cfg.overloadAbsorptionFloor) or 0.35)) * paymentRatio
        actualAbsorption = absorption * overloadFactor
        paid = select(1, spendFatigue(currentFatigue))
    else
        paid = select(1, spendFatigue(requiredFatigue))
    end

    local absorbedHealth = incomingHealth * actualAbsorption
    local absorbedFatigue = incomingFatigue * actualAbsorption
    local absorbedLoad = absorbedHealth + absorbedFatigue
    local remainingHealth = incomingHealth - absorbedHealth
    local remainingFatigue = incomingFatigue - absorbedFatigue

    if attack.damage then
        if type(attack.damage.health) == 'number' then
            attack.damage.health = remainingHealth
        end
        if type(attack.damage.fatigue) == 'number' then
            attack.damage.fatigue = remainingFatigue
        end
    end

    local refundFraction = math.max(0.0, perkValue('guardContactFatigueRefundFraction', 0.0))
    local refundedFatigue = (not guardBreak) and refundFatigue(paid * refundFraction) or 0.0

    local durabilityLoss = 0.0
    applyDurabilityLoss(activeTool, durabilityLoss)

    local attackerFatigue = 0.0
    if attack.sourceType == I.Combat.ATTACK_SOURCE_TYPES.Melee then
        attackerFatigue = absorbedLoad
            * (tonumber(cfg.normalAttackerFatiguePerAbsorbedRaw) or 0.10)
        sendAttackerFatigue(attack.attacker, attackerFatigue)
    end

    local xpScale = awardBlockXp(absorbedHealth, absorbedFatigue, false)
    local result = {
        outcome = 'BLOCK',
        absorption = actualAbsorption,
        incomingHealth = incomingHealth,
        incomingFatigue = incomingFatigue,
        remainingHealth = remainingHealth,
        remainingFatigue = remainingFatigue,
        defenderFatigueCost = math.max(0.0, paid - refundedFatigue),
        fatigueRefund = refundedFatigue,
        attackerFatigueCost = attackerFatigue,
        durabilityLoss = durabilityLoss,
        blockSkill = blockSkill,
        fatigueRatio = fatigueRatio,
        xpScale = xpScale,
        guardBreak = guardBreak,
    }
    attack.requiemGuardResult = result
    playGuardFeedback(activeTool, guardBreak and 'GUARD_BREAK' or 'BLOCK')
    logGuardResult('BLOCK', attack, activeTool, result)
    if attack.sourceType == I.Combat.ATTACK_SOURCE_TYPES.Ranged then
        logRangedGuardResult(guardBreak and 'GUARD_BREAK' or 'BLOCK', activeTool, result)
    end

    if guardBreak and DEBUG then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:GuardBreak] Defender %s | Tool %s | Required FP %.2f | Available FP %.2f | Actual absorption %.1f%% | Recovery %.2fs',
            tostring(self),
            activeTool.kind,
            requiredFatigue,
            currentFatigue,
            actualAbsorption * 100.0,
            tonumber(cfg.guardBreakRecoverySeconds) or 0.75
        )) end
    end

    if guardBreak or (fatigue and (tonumber(fatigue.current) or 0.0) <= 0.0) then
        lowerGuard(guardBreak and 'guard break' or 'fatigue depleted', true)
    end

    return result
end

local function onTextKey(groupName, key)
    if state ~= STATE_RAISING or not activeTool then
        return
    end

    if string.lower(tostring(groupName or '')) ~= string.lower(activeTool.animation) then
        return
    end

    if string.lower(tostring(key or '')) ~= 'stop' then
        return
    end

    state = STATE_READY
    perfectWindowRemaining = perfectWindowSeconds(
        activeTool,
        getBlockSkill(),
        getFatigueRatio()
    )

    if self.type == NPC then
        if npcThreat
            and npcThreat.sourceType == I.Combat.ATTACK_SOURCE_TYPES.Ranged
            and activeTool.kind == 'weapon'
        then
            npcGuardHoldRemaining = math.max(
                npcGuardHoldRemaining,
                perfectWindowRemaining
                    + (tonumber(npcAiCfg.rangedWeaponPerfectGraceSeconds) or 0.05)
            )
        else
            npcGuardHoldRemaining = math.max(
                npcGuardHoldRemaining,
                tonumber(npcAiCfg.holdAfterThreatSeconds) or 0.65
            )
        end
    end

    if DEBUG and self.type == Player then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:GuardState] RAISING -> READY | %s | Perfect window %.3fs',
            activeTool.kind,
            perfectWindowRemaining
        )) end
    elseif NPC_AI_DEBUG and self.type == NPC then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:GuardAI] READY | Actor %s | Tool %s | Perfect window %.3fs | Hold %.3fs',
            tostring(self),
            activeTool.kind,
            perfectWindowRemaining,
            npcGuardHoldRemaining
        )) end
    end
end

local function onAttackerFatigue(data)
    if type(data) ~= 'table' then
        return
    end
    local amount = math.max(0.0, tonumber(data.amount) or 0.0)
    if amount <= 0.0 then
        return
    end

    local fatigue = getFatigueStat()
    if fatigue then
        fatigue.current = (tonumber(fatigue.current) or 0.0) - amount
    end
end

local function onUpdate(dt)
    dt = math.max(0.0, tonumber(dt) or 0.0)

    if recoveryRemaining > 0.0 then
        recoveryRemaining = math.max(0.0, recoveryRemaining - dt)
    end
    if perfectWindowRemaining > 0.0 then
        perfectWindowRemaining = math.max(0.0, perfectWindowRemaining - dt)
    end

    if self.type == Player and I.NGardePlayer and not ngardeConflictLogged then
        ngardeConflictLogged = true
        if requiemDebugEnabled() then print('[Requiem:Guard] WARNING: N\'Garde gameplay scripts are active. Disable ngarde.omwscripts; Requiem uses only N\'Garde animation assets.') end
    end

    if state ~= STATE_IDLE then
        local freshTool = selectGuardTool()
        if not freshTool or toolSignature(freshTool) ~= lastToolSignature then
            lowerGuard('equipment changed/broken', false)
        else
            activeTool = freshTool
        end
    end

    -- Player input remains the only direct manual Guard request.
    if self.type == Player then
        local requested = guardActionRequested()
        if requested then
            if state == STATE_IDLE then
                local controls = self.controls
                if controls and controls.use == self.ATTACK_TYPE.NoAttack then
                    raiseGuard()
                end
            end
        elseif state ~= STATE_IDLE then
            lowerGuard('key released', false)
        end
    end

    -- Announce physical wind-ups only while this actor is free to attack. This
    -- makes player, NPC and creature attacks visible to the deterministic NPC
    -- decision layer without changing attack damage/accuracy itself.
    if state == STATE_IDLE then
        updateOutgoingThreats(dt)
    else
        outgoingThreatCooldown = 0.0
        outgoingRangedCharging = false
    end

    -- NPCs consume the same Guard request path after a deterministic reaction
    -- delay. No separate NPC absorption or Perfect formula exists.
    updateNpcGuardAi(dt)

    -- While Guard is up, prevent the standard controller from starting an
    -- overlapping attack. We stop overriding as soon as Guard lowers; vanilla
    -- AI then resumes control on the next update.
    if state ~= STATE_IDLE and self.controls
        and (self.type == Player or self.type == NPC)
    then
        self.controls.use = self.ATTACK_TYPE.NoAttack
        local perks = I.RequiemPerks
        local canRun = false
        if self.type == Player and perks and type(perks.canRunWhileGuarding) == 'function' then
            local ok, value = pcall(perks.canRunWhileGuarding); canRun = ok and value == true
        end
        if not canRun then self.controls.run = false end
    end

    if state == STATE_READY and activeTool then
        local fatigue = getFatigueStat()
        if fatigue then
            local current = tonumber(fatigue.current) or 0.0
            if current <= 0.0 then
                lowerGuard('fatigue depleted', true)
                return
            end

            local holdRate = holdFatiguePerSecond(activeTool, getBlockSkill())
            local regenCompensationRate = naturalFatigueRegenRate(fatigue)
            local totalDrain = (holdRate + regenCompensationRate) * dt
            fatigue.current = math.max(0.0, current - totalDrain)

            if DEBUG and self.type == Player then
                holdDebugRemaining = holdDebugRemaining - dt
                if holdDebugRemaining <= 0.0 then
                    holdDebugRemaining = tonumber(cfg.holdDebugIntervalSeconds) or 1.0
                    if requiemDebugEnabled() then print(string.format(
                        '[Requiem:GuardHold] Tool %s | BlockDiag %.1f | Hold net %.2f FP/s | Regen compensated %.2f FP/s | Applied drain %.2f FP/s | Fatigue %.2f/%.2f',
                        activeTool.kind,
                        getBlockSkill(),
                        holdRate,
                        regenCompensationRate,
                        holdRate + regenCompensationRate,
                        tonumber(fatigue.current) or 0.0,
                        dynamicMaximum(fatigue)
                    )) end
                end
            end

            if fatigue.current <= 0.0 then
                playGuardFeedback(activeTool, 'GUARD_BREAK')
                if DEBUG then
                    if requiemDebugEnabled() then print(string.format(
                        '[Requiem:GuardBreak] Defender %s | Tool %s | HOLD depletion | Recovery %.2fs',
                        tostring(self),
                        activeTool.kind,
                        tonumber(cfg.guardBreakRecoverySeconds) or 0.75
                    )) end
                end
                lowerGuard('hold fatigue depleted', true)
            end
        end
    end
end

if I.AnimationController and I.AnimationController.addTextKeyHandler then
    I.AnimationController.addTextKeyHandler('', onTextKey)
end

return {
    interfaceName = 'RequiemGuard',
    interface = {
        applyToAttack = applyToAttack,
        raiseGuard = raiseGuard,
        lowerGuard = function(reason)
            lowerGuard(reason or 'external', false)
        end,
        getState = function()
            return state
        end,
        isReady = function()
            return state == STATE_READY
        end,
        getPerfectWindowRemaining = function()
            return perfectWindowRemaining
        end,
        getToolKind = function() return activeTool and activeTool.kind or nil end,
        canRunWhileGuarding = function()
            if self.type ~= Player then return false end
            local perks=I.RequiemPerks; if not perks or type(perks.canRunWhileGuarding)~='function' then return false end
            local ok,v=pcall(perks.canRunWhileGuarding); return ok and v==true
        end,
        canSprintWhileGuarding = function()
            if self.type ~= Player or not activeTool or activeTool.kind~='shield' then return false end
            local perks=I.RequiemPerks; if not perks or type(perks.canSprintWhileGuarding)~='function' then return false end
            local ok,v=pcall(perks.canSprintWhileGuarding); return ok and v==true
        end,
        -- v0.88a: temporary OpenMW 0.51 Elemental Protection behavior.
        -- While a shield Guard is fully raised, expose the perk's existing
        -- multiplicative Fire/Frost/Shock damage-taken multiplier. Direction and
        -- projectile/AoE distinction are intentionally not checked in 0.51.
        elementalProtectionDamageTakenMultiplier = function()
            if state ~= STATE_READY or not activeTool or activeTool.kind ~= 'shield' then return 1.0 end
            local perks=I.RequiemPerks
            if not perks or type(perks.elementalProtectionDamageTakenMultiplier)~='function' then return 1.0 end
            local ok,v=pcall(perks.elementalProtectionDamageTakenMultiplier)
            if not ok then return 1.0 end
            return clamp(tonumber(v) or 1.0,0.0,1.0)
        end,
        -- Kept as a future directional hook for a projectile-aware magic API.
        elementalDamageTakenMultiplierForHitPos = function(hitPos)
            if state ~= STATE_READY or not activeTool or activeTool.kind ~= 'shield' or not hitPos then return 1.0 end
            local perks=I.RequiemPerks
            if not perks or type(perks.elementalProtectionDamageTakenMultiplier)~='function' then return 1.0 end
            if not pointInFront(hitPos, activeTool.arcDegrees) then return 1.0 end
            local ok,v=pcall(perks.elementalProtectionDamageTakenMultiplier)
            if not ok then return 1.0 end
            return clamp(tonumber(v) or 1.0,0.0,1.0)
        end,
    },
    engineHandlers = {
        onUpdate = onUpdate,
        onLoad = function()
            state = STATE_IDLE
            activeTool = nil
            perfectWindowRemaining = 0.0
            recoveryRemaining = 0.0
            raisedPriority = nil
            raisedBlendMask = nil
            lastToolSignature = nil
            holdDebugRemaining = 0.0
            npcThreat = nil
            npcThreatMemoryRemaining = 0.0
            npcReactionRemaining = nil
            npcGuardHoldRemaining = 0.0
            npcVoluntaryCooldownRemaining = 0.0
            outgoingThreatCooldown = 0.0
            outgoingRangedCharging = false
            guardInputWasPressed = false
        end,
        onInactive = function()
            -- An inactive actor receives no updates; never resume later in a
            -- stale READY/RAISING state from an old combat cell.
            state = STATE_IDLE
            activeTool = nil
            perfectWindowRemaining = 0.0
            raisedPriority = nil
            raisedBlendMask = nil
            lastToolSignature = nil
            npcThreat = nil
            npcThreatMemoryRemaining = 0.0
            npcReactionRemaining = nil
            npcGuardHoldRemaining = 0.0
            outgoingThreatCooldown = 0.0
            outgoingRangedCharging = false
            guardInputWasPressed = false
        end,
    },
    eventHandlers = {
        [common.attackerFatigueEvent] = onAttackerFatigue,
        [common.threatEvent] = onGuardThreat,
    },
}
