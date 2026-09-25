---@omw-context player
-- Morrowind Requiem v0.87b
-- Non-blocking Charge contact fallback.
--
-- Charge NEVER stops or slows the player. During the exact Power Charge STRIKE
-- window we only remember a target that entered the conservative native-reach
-- envelope in front of the player. OpenMW then gets a short grace window to
-- deliver its ordinary native Hit. If that native Hit never arrives, one local
-- event asks the contacted victim to reconstruct the same full-Power melee
-- contact through Requiem's normal Combat.onHit pipeline.
--
-- This is deliberately a fallback, not aim assist:
--   * no locomotion/yaw changes;
--   * no reach extension (candidate radius <= native weapon reach);
--   * one candidate per Charge;
--   * native Hit always wins;
--   * the fallback uses the actual Charge attack direction exposed by
--     RequiemAttackTempo.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local I = require('openmw.interfaces')
local nearby = require('openmw.nearby')
local self = require('openmw.self')
local types = require('openmw.types')
local util = require('openmw.util')

local balance = require('scripts.Requiem.balance_config')
local cfg = (((balance.combat or {}).powerAttackMovement or {}).chargeContactAssist or {})

local Actor = types.Actor
local Weapon = types.Weapon

local serial = nil
local candidate = nil
local candidateDistance = nil
local candidateReach = nil
local candidateWeaponId = nil
local candidateAttackType = nil
local nativeHitSeen = false
local graceRemaining = 0.0
local strikeSeen = false

local function number(value, fallback)
    value = tonumber(value)
    if value == nil then return fallback or 0.0 end
    return value
end

local function clamp(value, low, high)
    return math.max(low, math.min(high, value))
end

local function objectIsValid(object)
    if not object then return false end
    local ok, result = pcall(object.isValid, object)
    return ok and result == true
end

local function clearState(reason)
    if serial ~= nil and cfg.debugLogging ~= false and reason then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:ChargeContact] CLEAR | serial=%s candidate=%s native=%s | %s',
            tostring(serial), tostring(candidate or '-'), tostring(nativeHitSeen), tostring(reason)
        )) end
    end
    serial = nil
    candidate = nil
    candidateDistance = nil
    candidateReach = nil
    candidateWeaponId = nil
    candidateAttackType = nil
    nativeHitSeen = false
    graceRemaining = 0.0
    strikeSeen = false
end

local function chargeStrikeState()
    local tempo = I.RequiemAttackTempo
    if not tempo or type(tempo.getChargeStrikeState) ~= 'function' then return nil end
    local ok, state = pcall(tempo.getChargeStrikeState)
    if not ok or type(state) ~= 'table' then return nil end
    return state
end

local function getWeaponRecord()
    local ok, item = pcall(Actor.getEquipment, self, Actor.EQUIPMENT_SLOT.CarriedRight)
    if not ok or not item then return nil, nil end
    local okWeapon, isWeapon = pcall(Weapon.objectIsInstance, item)
    if not okWeapon or not isWeapon then return nil, nil end
    local okRecord, record = pcall(Weapon.record, item)
    if not okRecord or not record then return nil, nil end
    return item, record
end

local function halfExtentY(actor)
    local ok, bounds = pcall(Actor.getPathfindingAgentBounds, actor)
    if not ok or type(bounds) ~= 'table' or not bounds.halfExtents then return 0.0 end
    return math.max(0.0, math.abs(number(bounds.halfExtents.y, 0.0)))
end

local function distanceToBounds(target)
    local delta = target.position - self.position
    local center = math.sqrt(delta.x * delta.x + delta.y * delta.y + delta.z * delta.z)
    return center - halfExtentY(self) - halfExtentY(target), delta
end

local function nativeWeaponReach(record)
    if not record then return nil end
    local combatDistance = math.max(1.0, number(core.getGMST('fCombatDistance'), 1.0))
    local recordReach = math.max(0.1, number(record.reach, 1.0))
    return combatDistance * recordReach
end

local function inFrontArc(target)
    local ok, result = pcall(function()
        local relative = self.rotation:inverse() * (target.position - self.position)
        local planarSq = relative.x * relative.x + relative.y * relative.y
        if planarSq <= 0.000001 then return true end
        if relative.y <= 0.0 then return false end
        local arc = clamp(number(cfg.frontArcDegrees, 80.0), 1.0, 179.0)
        local halfArc = math.rad(arc * 0.5)
        local cosHalf = math.cos(halfArc)
        return relative.y * relative.y >= cosHalf * cosHalf * planarSq
    end)
    return ok and result == true
end

local function lineOfSightClear(target)
    local eye = util.vector3(0, 0, number(cfg.eyeHeight, 45.0))
    local ok, result = pcall(nearby.castRay, self.position + eye, target.position + eye, { ignore = self })
    if not ok or type(result) ~= 'table' then return true end
    if result.hit ~= true then return true end
    return result.hitObject == target
end

local function eligibleTarget(target, reach)
    if not objectIsValid(target) or target == self.object then return false end
    if not Actor.objectIsInstance(target) or Actor.isDead(target) then return false end

    local boundsDistance, delta = distanceToBounds(target)
    local safeReach = reach * clamp(number(cfg.reachSafetyMultiplier, 0.95), 0.50, 1.00)
    if math.abs(delta.z) >= safeReach then return false end
    if boundsDistance >= safeReach then return false end
    if not inFrontArc(target) then return false end
    if not lineOfSightClear(target) then return false end
    return true, boundsDistance
end

local function captureCandidate(state)
    if candidate then return end
    local _, record = getWeaponRecord()
    if not record then return end
    local reach = nativeWeaponReach(record)
    if not reach then return end

    local best, bestDistance = nil, math.huge
    for _, actor in ipairs(nearby.actors) do
        local ok, distance = eligibleTarget(actor, reach)
        if ok and distance < bestDistance then
            best = actor
            bestDistance = distance
        end
    end
    if not best then return end

    candidate = best
    candidateDistance = bestDistance
    candidateReach = reach
    candidateWeaponId = tostring(record.id or '')
    candidateAttackType = state.attackType and tostring(state.attackType) or nil

    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:ChargeContact] CANDIDATE | serial=%s target=%s weapon=%s attack=%s | boundsDistance=%.1f nativeReach=%.1f safety=%.2f | movement UNCHANGED',
            tostring(serial), tostring(candidate), tostring(candidateWeaponId),
            tostring(candidateAttackType), number(candidateDistance, 0.0), number(candidateReach, 0.0),
            clamp(number(cfg.reachSafetyMultiplier, 0.95), 0.50, 1.00)
        )) end
    end
end

local function sendFallback()
    if not candidate or not objectIsValid(candidate) then
        clearState('candidate-invalid')
        return
    end

    local _, record = getWeaponRecord()
    if not record or tostring(record.id or '') ~= tostring(candidateWeaponId or '') then
        clearState('weapon-changed')
        return
    end

    candidate:sendEvent('RequiemChargeContactFallback', {
        attacker = self.object,
        serial = tonumber(serial),
        weaponId = candidateWeaponId,
        attackType = candidateAttackType or 'Thrust',
        rawCharge = 1.0,
    })

    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:ChargeContact] FALLBACK | serial=%s target=%s weapon=%s attack=%s | native Hit absent after %.3fs grace | movement UNCHANGED',
            tostring(serial), tostring(candidate), tostring(candidateWeaponId),
            tostring(candidateAttackType or 'Thrust'),
            math.max(0.0, number(cfg.nativeHitGraceSeconds, 0.08))
        )) end
    end
    clearState(nil)
end

local function onNativeHitAck(data)
    if serial == nil then return end
    if type(data) ~= 'table' then return end
    if data.weaponId and candidateWeaponId
        and tostring(data.weaponId) ~= tostring(candidateWeaponId)
    then
        return
    end
    if candidate and data.target and data.target ~= candidate then return end

    nativeHitSeen = true
    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:ChargeContact] NATIVE ACK | serial=%s target=%s weapon=%s | fallback cancelled',
            tostring(serial), tostring(data.target or '-'), tostring(data.weaponId or candidateWeaponId or '-')
        )) end
    end
end

local function onFrame(dt)
    if cfg.enabled == false or core.isWorldPaused() then return end

    local state = chargeStrikeState()
    if not state then
        clearState('tempo-unavailable')
        return
    end

    if state.active == true then
        local stateSerial = tonumber(state.serial) or tonumber(state.strikeSerial)
        if serial ~= stateSerial then
            clearState(nil)
            serial = stateSerial
        end
        strikeSeen = true
        graceRemaining = math.max(0.0, number(cfg.nativeHitGraceSeconds, 0.08))
        if not nativeHitSeen then captureCandidate(state) end
        if candidate and state.attackType then candidateAttackType = tostring(state.attackType) end
        return
    end

    if serial == nil or not strikeSeen then return end

    if nativeHitSeen then
        clearState('native-hit')
        return
    end

    if not candidate then
        clearState('no-contact-candidate')
        return
    end

    graceRemaining = graceRemaining - math.max(0.0, number(dt, 0.0))
    if graceRemaining <= 0.0 then
        sendFallback()
    end
end

local function onLoad()
    clearState(nil)
end

if requiemDebugEnabled() then print('[Requiem:ChargeContact] v0.87b armed | NON-BLOCKING native-first Charge fallback | no stop, no slow, no reach extension, one contact max') end

return {
    engineHandlers = {
        onFrame = onFrame,
        onLoad = onLoad,
    },
    eventHandlers = {
        RequiemChargeNativeHitAck = onNativeHitAck,
    },
}
