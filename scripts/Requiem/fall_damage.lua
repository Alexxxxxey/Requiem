-- Morrowind Requiem v0.74
-- Acrobatics-independent fall damage authority.
-- PLAYER + NPC + CREATURE local script.
--
-- Requiem.omwaddon disables OpenMW's native fall-damage GMST contribution.
-- This script measures the actual vertical drop from the highest airborne point
-- to the landing point and applies damage without reading Acrobatics.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')
local pure = require('scripts.Requiem.pure_bonuses')
local I = require('openmw.interfaces')

local Actor = types.Actor
local Player = types.Player
local cfg = balance.fallDamage or {}

local airborne = false
local peakZ = nil
local lastZ = nil

local function number(value, fallback)
    value = tonumber(value)
    if value == nil then return fallback or 0.0 end
    return value
end

local function resetTracking(z)
    airborne = false
    peakZ = nil
    lastZ = z
end

local function effectMagnitude(effectId)
    if not effectId then return 0.0 end
    local okEffects, effects = pcall(Actor.activeEffects, self)
    if not okEffects or not effects then return 0.0 end
    local okEffect, effect = pcall(function()
        return effects:getEffect(effectId)
    end)
    if not okEffect or not effect then return 0.0 end
    return math.max(0.0, number(effect.magnitude, 0.0))
end

local function isLevitationActive()
    local magic = core.magic
    local effectType = magic and magic.EFFECT_TYPE
    return effectMagnitude(effectType and effectType.Levitate) > 0.0
end

local function jumpSafeDistance()
    local magic = core.magic
    local effectType = magic and magic.EFFECT_TYPE
    local magnitude = effectMagnitude(effectType and effectType.Jump)
    return magnitude * math.max(0.0, number(cfg.jumpEffectSafeDistancePerMagnitude, 1.0))
end

local function applyLandingDamage(fallDistance)
    if cfg.enabled == false then return end

    local safeDistance = math.max(0.0, number(cfg.safeDistance, 400.0)) + jumpSafeDistance()
    local effectiveDistance = math.max(0.0, number(fallDistance, 0.0) - safeDistance)
    if effectiveDistance <= 0.0 then return end

    local damage = effectiveDistance * math.max(0.0, number(cfg.damagePerUnit, 0.07))
    local perkMultiplier = 1.0
    if self.type == Player then
        local perks = I.RequiemPerks
        if perks and type(perks.fallDamageMultiplier) == 'function' then
            local ok, mult = pcall(perks.fallDamageMultiplier)
            if ok then perkMultiplier = math.max(0.0, number(mult, 1.0)) end
        end
    end
    local racialReduction = math.max(0.0, math.min(100.0, tonumber((pure.get(self) or {}).fallDamageReductionPercent) or 0.0))
    local racialMultiplier = 1.0 - racialReduction / 100.0
    damage = damage * perkMultiplier * racialMultiplier
    if damage <= 0.0 then return end

    local health = Actor.stats.dynamic.health(self)
    if not health then return end

    local before = math.max(0.0, number(health.current, 0.0))
    health.current = math.max(0.0, before - damage)

    if cfg.debug == true and self.type == Player then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:Fall] distance %.1f | safe %.1f | effective %.1f | perk x%.2f | racial x%.2f | damage %.2f | Health %.2f -> %.2f | Acrobatics IGNORED',
            number(fallDistance, 0.0), safeDistance, effectiveDistance, perkMultiplier, racialMultiplier, damage, before, number(health.current, 0.0)
        )) end
    end
end

local function actorRelevant()
    if self.type == Player then return true end
    local ok, relevant = pcall(Actor.isInActorsProcessingRange, self)
    return not ok or relevant == true
end

local function onUpdate(_dt)
    local z = number(self.position and self.position.z, 0.0)

    if not actorRelevant() or Actor.isDead(self) then
        resetTracking(z)
        return
    end

    if core.isWorldPaused() then
        lastZ = z
        return
    end

    local teleportGuard = math.max(0.0, number(cfg.teleportZGuardDistance, 2048.0))
    if lastZ ~= nil and teleportGuard > 0.0 and math.abs(z - lastZ) > teleportGuard then
        resetTracking(z)
        return
    end
    lastZ = z

    -- Water and Levitate are safe reset states. A character who descends while
    -- levitating must not accumulate a fake physical fall that triggers on landing.
    if Actor.isSwimming(self) or isLevitationActive() then
        resetTracking(z)
        return
    end

    local grounded = Actor.isOnGround(self)
    if not grounded then
        if not airborne then
            airborne = true
            peakZ = z
        elseif peakZ == nil or z > peakZ then
            peakZ = z
        end
        return
    end

    if airborne and peakZ ~= nil then
        local fallDistance = math.max(0.0, peakZ - z)
        resetTracking(z)
        applyLandingDamage(fallDistance)
    else
        resetTracking(z)
    end
end

local function onInactive()
    resetTracking(nil)
end

local function onLoad()
    resetTracking(number(self.position and self.position.z, 0.0))
end

return {
    engineHandlers = {
        onUpdate = onUpdate,
        onInactive = onInactive,
        onLoad = onLoad,
    },
}
