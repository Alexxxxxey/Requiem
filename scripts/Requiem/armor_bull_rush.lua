---@omw-context player
-- Morrowind Requiem v0.70c
-- Relentless Onslaught / Bull Rush controller.
--
-- OpenMW 0.51 provides nearby actors, collision rays and a safe Hit pipeline,
-- but no public physics impulse for pushing an actor. Requiem therefore models
-- the gameplay consequence of a body collision rather than teleporting actors:
-- deterministic mass-based control and Fatigue impact. The victim resolves
-- the contact and possible backfire through its shared Impact state.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local self = require('openmw.self')
local nearby = require('openmw.nearby')
local types = require('openmw.types')
local util = require('openmw.util')
local I = require('openmw.interfaces')
local chargenProgress = require('scripts.Requiem.chargen_progress')

local balance = require('scripts.Requiem.balance_config')
local impactModel = require('scripts.Requiem.impact_model')
local defenseTraining = require('scripts.Requiem.defense_training')

local Actor = types.Actor
local NPC = types.NPC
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
    if not chargenProgress.isGameplayReady() then return false end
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

local function actorMass(actor)
    local mass=impactModel.chargeMass(actor)
    return mass.mass,mass.bodyMass,mass.rawArmorWeight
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

local function applyImpact(target)
    local attackerMass = actorMass(self)
    local fatigueDamage = clamp(
        number(cfg.fatigueDamageBase, 8.0)
            + attackerMass * math.max(0.0, number(cfg.fatigueDamagePerAttackerMass, 0.10)),
        0.0,
        number(cfg.fatigueDamageMax, 40.0)
    )

    target:sendEvent('RequiemBullRushImpact', {
        attacker = self.object,
        sourceType = 'armorRush',
        fatigueDamage = fatigueDamage,
    })

    targetCooldowns[cooldownKey(target)] = math.max(0.0, number(cfg.targetCooldownSeconds, 1.0))
    impactLockout = math.max(0.0, number(cfg.postImpactLockoutSeconds, 0.30))
    momentum = 0.0
    readyLogged = false

    if cfg.debugLogging ~= false and requiemDebugEnabled() then
        print(string.format('%s CONTACT | target=%s | attackerMass=%.1f | fatigue=%.1f',
            TAG, tostring(target), attackerMass, fatigueDamage))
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
    local required = math.max(0.05, cfg.minimumMomentumSeconds)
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
        TAG, target, tostring(result), tostring(okSet), cfg.minimumMomentumSeconds
    )) end
end

if requiemDebugEnabled() then print(string.format(
    '%s v0.70c armed | Relentless Onslaught contact rush | momentum %.1fs | victim-owned deterministic Impact | raw armor mass | no coordinate impulse',
    TAG, cfg.minimumMomentumSeconds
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
