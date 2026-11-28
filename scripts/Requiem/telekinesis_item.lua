---@omw-context local
-- Morrowind Requiem v0.96z81fn
-- Item-local bridge to MaxYari Lua Physics.
--
-- This script intentionally does NOT implement its own physics. It reads the
-- external I.LuaPhysics.physicsObject state and feeds it damped impulses.
-- That preserves Lua Physics collisions, weight handling and property-crime
-- attribution through the culprit parameter.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local I = require('openmw.interfaces')
local self = require('openmw.self')
local util = require('openmw.util')

local TAG = '[Requiem:TelekinesisItem]'
local missingReported = false
local pullDebugSeen = false

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback or 0.0 end
    return v
end

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function physicsObject()
    local api = I.LuaPhysics
    if not api then return nil end
    return api.physicsObject
end

local function reportMissing(culprit, token)
    if missingReported then return end
    missingReported = true
    if requiemDebugEnabled() then print(TAG .. ' LuaPhysics interface unavailable | record=' .. tostring(self.recordId or '?')) end
    if culprit then
        pcall(culprit.sendEvent, culprit, 'RequiemTelekinesisPhysicsMissing', {
            target = self, token = token,
        })
    end
end

local function onPull(data)
    if type(data) ~= 'table' or not data.targetPosition then return end
    local phys = physicsObject()
    if not phys or type(phys.applyImpulse) ~= 'function' then
        reportMissing(data.culprit, data.token)
        return
    end
    missingReported = false

    local delta = data.targetPosition - self.position
    local distance = delta:length()
    if distance <= 0.001 then return end

    local velocity = phys.velocity or util.vector3(0, 0, 0)
    local followGain = math.max(0.1, number(data.followGain, 5.0))
    local maxPullSpeed = math.max(50.0, number(data.maxPullSpeed, 1500.0))
    local wantedSpeed = math.min(maxPullSpeed, distance * followGain)
    local desiredVelocity = delta:normalize() * wantedSpeed

    -- Damped spring controller:
    -- desired velocity pulls toward the camera; current velocity is explicitly
    -- cancelled so the item settles instead of endlessly orbiting the hold point.
    local damping = clamp(number(data.damping, 0.90), 0.0, 2.0)
    local response = clamp(number(data.response, 0.42), 0.01, 1.0)
    local correction = (desiredVelocity - velocity * damping) * response

    -- LuaPhysics' actual runtime property is `mass` (PhysicsObject.lua).
    -- applyImpulse divides by mass internally, so we only partially compensate:
    -- heavy objects still remain visibly more sluggish than light clutter.
    local mass = math.max(0.05, number(phys.mass, 1.0))
    local exponent = math.max(0.0, number(data.massCompensationExponent, 0.35))
    local massComp = mass ^ exponent
    massComp = clamp(
        massComp,
        math.max(0.01, number(data.minMassCompensation, 0.65)),
        math.max(0.01, number(data.maxMassCompensation, 3.0))
    )

    local impulse = correction * massComp
    local maxImpulse = math.max(10.0, number(data.maxImpulse, 1600.0))
    local magnitude = impulse:length()
    if magnitude > maxImpulse and magnitude > 0.001 then
        impulse = impulse:normalize() * maxImpulse
    end

    if not pullDebugSeen then
        pullDebugSeen = true
        if requiemDebugEnabled() then print(string.format(
            '%s PHYSICS READY | record=%s | mass=%.3f | distance=%.1f | impulse=%.1f',
            TAG, tostring(self.recordId or '?'), mass, distance, impulse:length()
        )) end
    end

    phys:applyImpulse(impulse, data.culprit)
end

local function onRelease(data)
    missingReported = false
    -- No state needs to be reset: once impulses stop, LuaPhysics immediately
    -- resumes ordinary gravity/collision simulation with the existing velocity.
    pullDebugSeen = false
end

return {
    eventHandlers = {
        RequiemTelekinesisPull = onPull,
        RequiemTelekinesisRelease = onRelease,
    },
}
