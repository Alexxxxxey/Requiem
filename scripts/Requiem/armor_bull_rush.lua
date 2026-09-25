---@omw-context player
-- Morrowind Requiem v0.70c
-- Relentless Onslaught / Bull Rush controller.
--
-- OpenMW 0.51 provides nearby actors, collision rays and a safe Hit pipeline,
-- but no public physics impulse for pushing an actor. Requiem therefore models
-- the gameplay consequence of a body collision rather than teleporting actors:
-- guaranteed stagger, mass-ratio knockdown, Fatigue impact, and possible
-- attacker backfire on a failed rush against a heavier target.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local self = require('openmw.self')
local nearby = require('openmw.nearby')
local types = require('openmw.types')
local util = require('openmw.util')
local I = require('openmw.interfaces')

local balance = require('scripts.Requiem.balance_config')
local armorWeightModel = require('scripts.Requiem.armor_weight')
local defenseTraining = require('scripts.Requiem.defense_training')

local Actor = types.Actor
local NPC = types.NPC
local Player = types.Player
local cfg = ((((balance.perks or {}).armor or {}).relentlessOnslaught or {}).bullRush or {})

local TAG = '[Requiem:BullRush]'
local momentum = 0.0
local readyLogged = false
local impactLockout = 0.0
local targetCooldowns = {}

local function number(value, fallback)
    value = tonumber(value)
    if value == nil then return fallback or 0.0 end
    return value
end

local function clamp(value, minValue, maxValue)
    return math.max(minValue, math.min(maxValue, value))
end

local function objectIsValid(object)
    if not object then return false end
    local ok, result = pcall(object.isValid, object)
    return ok and result == true
end

local function perkActive()
    local perks = I.RequiemPerks
    if not perks or type(perks.isActive) ~= 'function' then return false end
    local ok, value = pcall(perks.isActive, 'requiem.armor.relentless_onslaught')
    return ok and value == true
end

local function sprintActive()
    local movement = I.RequiemMovement
    if not movement or type(movement.isSprinting) ~= 'function' then return false end
    local ok, value = pcall(movement.isSprinting)
    return ok and value == true
end

local function noAttackInProgress()
    if not self.controls then return false end
    local value = self.controls.use
    if value == nil then return true end
    return value == self.ATTACK_TYPE.NoAttack
end

local function isForwardChargeInput()
    if not self.controls then return false end
    local forward = number(self.controls.movement, 0.0)
    local side = math.abs(number(self.controls.sideMovement, 0.0))
    return forward >= number(cfg.minimumForwardInput, 0.60)
        and side <= number(cfg.maximumSideInput, 0.85)
end

local function hasArmoredBody()
    local profile = defenseTraining.getProfile(self)
    return profile.hasMediumHeavyBodyArmor == true
end

local function canBuildMomentum()
    if cfg.enabled == false or core.isWorldPaused() then return false end
    if not Player.isCharGenFinished(self) then return false end
    if not perkActive() then return false end
    local guard = I.RequiemGuard
    if guard and type(guard.getState)=='function' and guard.getState() ~= 'IDLE' then return false end
    if not Actor.canMove(self) then return false end
    if Actor.isSwimming(self) or not Actor.isOnGround(self) then return false end
    if not hasArmoredBody() then return false end
    if not sprintActive() or not isForwardChargeInput() then return false end
    if not noAttackInProgress() then return false end
    return true
end

local function bodyVolume(actor)
    local ok, bounds = pcall(Actor.getPathfindingAgentBounds, actor)
    if not ok or type(bounds) ~= 'table' or not bounds.halfExtents then
        return number(cfg.referenceBodyBoundsVolume, 55454.0)
    end
    local h = bounds.halfExtents
    local volume = math.abs(number(h.x, 0.0) * number(h.y, 0.0) * number(h.z, 0.0))
    if volume <= 0.001 then return number(cfg.referenceBodyBoundsVolume, 55454.0) end
    return volume
end

local function actorMass(actor)
    local reference = math.max(1.0, number(cfg.referenceBodyBoundsVolume, 55454.0))
    local sizeFactor = clamp(
        bodyVolume(actor) / reference,
        number(cfg.minimumBodySizeFactor, 0.45),
        number(cfg.maximumBodySizeFactor, 6.0)
    )
    local body = math.max(1.0, number(cfg.baseHumanoidMass, 75.0)) * sizeFactor
    local rawArmor = 0.0
    local ok, totals = pcall(armorWeightModel.getEquippedTotals, actor)
    if ok and type(totals) == 'table' then
        rawArmor = math.max(0.0, number(totals.rawWeight, 0.0))
    end
    local armorMass = rawArmor * math.max(0.0, number(cfg.armorMassMultiplier, 1.0))
    return body + armorMass, body, rawArmor
end

local function inFrontArc(target)
    local ok, result = pcall(function()
        local relative = self.rotation:inverse() * (target.position - self.position)
        local planarSq = relative.x * relative.x + relative.y * relative.y
        if planarSq <= 0.000001 then return true end
        if relative.y <= 0.0 then return false end
        local halfArc = math.rad(clamp(number(cfg.frontArcDegrees, 70.0), 0.0, 180.0) * 0.5)
        local cosHalf = math.cos(halfArc)
        return relative.y * relative.y >= cosHalf * cosHalf * planarSq
    end)
    return ok and result == true
end

local function lineOfSightClear(target)
    local eyeOffset = util.vector3(0, 0, 45)
    local ok, result = pcall(nearby.castRay, self.position + eyeOffset, target.position + eyeOffset, { ignore = self })
    if not ok or type(result) ~= 'table' then return true end
    if result.hit ~= true then return true end
    return result.hitObject == target
end

local function cooldownKey(target)
    return tostring(target)
end

local function targetEligible(target)
    if not objectIsValid(target) or target == self.object then return false end
    if not Actor.objectIsInstance(target) or Actor.isDead(target) then return false end
    if not Actor.canMove(target) then return false end
    local key = cooldownKey(target)
    if number(targetCooldowns[key], 0.0) > 0.0 then return false end

    local delta = target.position - self.position
    local distanceSq = delta.x * delta.x + delta.y * delta.y + delta.z * delta.z
    local maxDistance = math.max(1.0, number(cfg.contactDistance, 96.0))
    if distanceSq > maxDistance * maxDistance then return false end
    if not inFrontArc(target) then return false end
    if not lineOfSightClear(target) then return false end
    return true
end

local function findImpactTarget()
    local best, bestSq = nil, math.huge
    for _, actor in ipairs(nearby.actors) do
        if targetEligible(actor) then
            local d = actor.position - self.position
            local sq = d.x * d.x + d.y * d.y + d.z * d.z
            if sq < bestSq then
                best, bestSq = actor, sq
            end
        end
    end
    return best, bestSq
end

local function rollImpact(target)
    local attackerMass, attackerBody, attackerArmor = actorMass(self)
    local targetMass, targetBody, targetArmor = actorMass(target)
    local exponent = math.max(0.1, number(cfg.knockdownMassExponent, 1.50))
    local ratio = attackerMass / math.max(1.0, targetMass)
    local knockdownChance = clamp(
        number(cfg.knockdownChanceEqualMassPercent, 45.0) * (ratio ^ exponent),
        0.0,
        number(cfg.knockdownChanceMaxPercent, 95.0)
    )
    local roll = math.random() * 100.0
    local knockdown = roll < knockdownChance

    local fatigueDamage = clamp(
        number(cfg.fatigueDamageBase, 8.0)
            + attackerMass * math.max(0.0, number(cfg.fatigueDamagePerAttackerMass, 0.10)),
        0.0,
        number(cfg.fatigueDamageMax, 40.0)
    )

    local backfireChance, backfireRoll, backfire = 0.0, 0.0, false
    if not knockdown then
        backfireChance = clamp(
            number(cfg.backfireChanceEqualMassPercent, 25.0)
                * ((targetMass / math.max(1.0, attackerMass)) ^ exponent),
            0.0,
            number(cfg.backfireChanceMaxPercent, 80.0)
        )
        backfireRoll = math.random() * 100.0
        backfire = backfireRoll < backfireChance
    end

    return {
        attackerMass = attackerMass,
        attackerBodyMass = attackerBody,
        attackerArmorMass = attackerArmor,
        targetMass = targetMass,
        targetBodyMass = targetBody,
        targetArmorMass = targetArmor,
        ratio = ratio,
        knockdownChance = knockdownChance,
        knockdownRoll = roll,
        knockdown = knockdown,
        backfireChance = backfireChance,
        backfireRoll = backfireRoll,
        backfire = backfire,
        fatigueDamage = fatigueDamage,
    }
end

local function applyImpact(target)
    local result = rollImpact(target)
    target:sendEvent('RequiemBullRushImpact', {
        attacker = self.object,
        outcome = result.knockdown and 'KNOCKDOWN' or 'STAGGER',
        fatigueDamage = result.fatigueDamage,
        attackerMass = result.attackerMass,
        targetMass = result.targetMass,
    })

    if result.backfire then
        self.object:sendEvent('RequiemBullRushBackfire', {
            target = target,
            attackerMass = result.attackerMass,
            targetMass = result.targetMass,
        })
    end

    targetCooldowns[cooldownKey(target)] = math.max(0.0, number(cfg.targetCooldownSeconds, 1.0))
    impactLockout = math.max(0.0, number(cfg.postImpactLockoutSeconds, 0.30))
    momentum = 0.0
    readyLogged = false

    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format(
            '%s IMPACT | target=%s | mass %.1f (body %.1f + armor %.1f) vs %.1f (body %.1f + armor %.1f) | ratio=%.2f | knockdown %.1f%% roll %.1f => %s | backfire %.1f%% roll %.1f => %s | fatigue=%.1f',
            TAG, tostring(target),
            result.attackerMass, result.attackerBodyMass, result.attackerArmorMass,
            result.targetMass, result.targetBodyMass, result.targetArmorMass,
            result.ratio,
            result.knockdownChance, result.knockdownRoll, result.knockdown and 'YES' or 'no',
            result.backfireChance, result.backfireRoll, result.backfire and 'YES' or 'no',
            result.fatigueDamage
        )) end
    end
end

local function updateCooldowns(dt)
    impactLockout = math.max(0.0, impactLockout - dt)
    for key, value in pairs(targetCooldowns) do
        value = number(value, 0.0) - dt
        if value <= 0.0 then targetCooldowns[key] = nil else targetCooldowns[key] = value end
    end
end

local function resetMomentum(reason)
    if momentum > 0.0 and cfg.debugLogging ~= false and reason == 'attack' then
        if requiemDebugEnabled() then print(TAG .. ' MOMENTUM RESET | attack input interrupts Bull Rush') end
    end
    momentum = 0.0
    readyLogged = false
end

local function onUpdate(dt)
    dt = math.max(0.0, number(dt, 0.0))
    updateCooldowns(dt)

    if not canBuildMomentum() then
        resetMomentum(not noAttackInProgress() and 'attack' or 'state')
        return
    end

    momentum = momentum + dt
    local required = math.max(0.05, number(cfg.minimumMomentumSeconds, 2.0))
    if momentum < required then return end

    if not readyLogged and cfg.debugLogging ~= false then
        readyLogged = true
        local mass, body, armor = actorMass(self)
        if requiemDebugEnabled() then print(string.format(
            '%s MOMENTUM READY | %.2fs >= %.2fs | raw physical mass %.1f (body %.1f + armor %.1f)',
            TAG, momentum, required, mass, body, armor
        )) end
    end

    if impactLockout > 0.0 then return end
    local target = findImpactTarget()
    if target then applyImpact(target) end
end

local function onInactive()
    momentum = 0.0
    readyLogged = false
    impactLockout = 0.0
    targetCooldowns = {}
end

local function setupTest(data)
    local leveling = I.RequiemLeveling
    local target = math.max(0, math.floor(number(type(data) == 'table' and data.armorSkill or nil, 100)))
    local okSet, result = false, nil
    if leveling and type(leveling.debugSetSkillBase) == 'function' then
        okSet, result = pcall(leveling.debugSetSkillBase, 'armor', target)
    end
    local fatigue = Actor.stats.dynamic.fatigue(self)
    if fatigue then
        local maximum = math.max(0.0, number(fatigue.base, 0.0) + number(fatigue.modifier, 0.0))
        fatigue.current = maximum
    end
    if requiemDebugEnabled() then print(string.format(
        '%s TEST READY | Armor target=%d actual=%s ok=%s | buy Conditioning + Relentless Onslaught, equip Medium/Heavy body armor, sprint forward for %.1fs',
        TAG, target, tostring(result), tostring(okSet), number(cfg.minimumMomentumSeconds, 2.0)
    )) end
end

if requiemDebugEnabled() then print(string.format(
    '%s v0.70c armed | Relentless Onslaught contact rush | momentum %.1fs | guaranteed stagger | mass-ratio knockdown | raw armor mass | no coordinate impulse',
    TAG, number(cfg.minimumMomentumSeconds, 2.0)
)) end

return {
    engineHandlers = {
        onUpdate = onUpdate,
        onInactive = onInactive,
    },
    eventHandlers = {
        RequiemBullRushTestSetup = setupTest,
    },
}
