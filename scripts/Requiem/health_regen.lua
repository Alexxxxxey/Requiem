-- Morrowind Requiem v0.96z79a
-- Skyrim Requiem-style hidden natural Health regeneration for Player and NPCs.
--
-- Requiem concept:
--   Base HealRate = 0.2% of maximum Health per second.
--   Normal HealRateMult = 0%, so there is no passive Health regeneration.
--   Fortify Health Regeneration adds to HealRateMult.
--
-- We model exactly that relationship with our custom effect:
--   restored/s = MaxHealth * 0.2% * (effectMagnitude / 100)
--
-- Flat Restore Health effects remain completely separate.  Unlike Magicka and
-- Fatigue percentage regeneration, modern Requiem does not speed Health regen
-- up out of combat, so RequiemResourceRegen is deliberately not consulted here.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local self = require('openmw.self')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local balance = require('scripts.Requiem.balance_config')

local Actor = types.Actor
local cfg = balance.healthRegen or {}

local UPDATE_INTERVAL = math.max(0.05, tonumber(cfg.updateIntervalSeconds) or 0.25)
local BASE_REGEN_PERCENT = math.max(0.0, tonumber(cfg.basePercentMaxHealthPerSecond) or 0.20)
local EXTERNAL_EFFECT_ID = tostring(cfg.externalEffectId or 'requiem_fortify_health_regeneration')
local DEBUG = cfg.debugLogging == true
local TAG = '[Requiem:HealthRegen]'

local accumulatedDt = 0.0
local lastExternalBonus = nil
local DEBUG_EPSILON = 0.001

local function maximumHealth()
    local health = Actor.stats.dynamic.health(self)
    return math.max(
        0.0,
        (tonumber(health.base) or 0.0) + (tonumber(health.modifier) or 0.0)
    )
end

local function externalRegenBonusPercent()
    local activeEffects = Actor.activeEffects(self)
    if not activeEffects then return 0.0 end

    local effect = activeEffects:getEffect(EXTERNAL_EFFECT_ID)
    if not effect then return 0.0 end

    return math.max(0.0, tonumber(effect.magnitude) or 0.0)
end

local function mutationRegenPercentMaxPerSecond()
    if self.type ~= types.Player then return 0.0 end
    local perks = I.RequiemPerks
    if not perks or type(perks.getAlchemyMutationBonuses) ~= 'function' then return 0.0 end
    local ok, mutation = pcall(perks.getAlchemyMutationBonuses)
    if not ok or type(mutation) ~= 'table' then return 0.0 end
    return math.max(0.0, tonumber(mutation.healthPercentMaxPerSecond) or 0.0)
end

local function getBreakdown()
    local bonus = externalRegenBonusPercent()
    local mutationRate = mutationRegenPercentMaxPerSecond()
    local finalRate = BASE_REGEN_PERCENT * (bonus / 100.0) + mutationRate
    local maximum = maximumHealth()
    return {
        basePercentPerSecond = BASE_REGEN_PERCENT,
        externalBonusPercent = bonus,
        mutationPercentPerSecond = mutationRate,
        finalPercentPerSecond = finalRate,
        maximumHealth = maximum,
        finalPointsPerSecond = maximum * (finalRate / 100.0),
        externalEffectId = EXTERNAL_EFFECT_ID,
    }
end

local function debugBonusChange()
    if not DEBUG or self.type ~= types.Player then return end

    local breakdown = getBreakdown()
    local current = breakdown.externalBonusPercent
    if lastExternalBonus == nil then
        lastExternalBonus = current
        return
    end
    if math.abs(current - lastExternalBonus) < DEBUG_EPSILON then return end

    if requiemDebugEnabled() then print(string.format(
        '%s External bonus changed: %.1f%% -> %.1f%% | base=%.3f%% Max Health/s | mutation=+%.3f%% Max Health/s | final=%.3f%% Max Health/s | combatMultiplier=NONE',
        TAG,
        lastExternalBonus,
        current,
        breakdown.basePercentPerSecond,
        breakdown.mutationPercentPerSecond,
        breakdown.finalPercentPerSecond
    )) end
    lastExternalBonus = current
end

local function regenerate(dt)
    if dt <= 0.0 then return end

    if self.type ~= types.Player and not Actor.isInActorsProcessingRange(self) then
        return
    end

    local health = Actor.stats.dynamic.health(self)
    local current = tonumber(health.current) or 0.0
    if current <= 0.0 then return end

    local maximum = maximumHealth()
    if maximum <= 0.0 or current >= maximum then return end

    local breakdown = getBreakdown()
    if breakdown.finalPercentPerSecond <= 0.0 then return end

    local restored = maximum * (breakdown.finalPercentPerSecond / 100.0) * dt
    if restored > 0.0 then
        health.current = math.min(maximum, current + restored)
    end
end

local function onUpdate(dt)
    accumulatedDt = accumulatedDt + math.max(0.0, tonumber(dt) or 0.0)
    if accumulatedDt < UPDATE_INTERVAL then return end

    local elapsed = accumulatedDt
    accumulatedDt = 0.0
    debugBonusChange()
    regenerate(elapsed)
end

return {
    interfaceName = 'RequiemHealthRegen',
    interface = {
        getBreakdown = getBreakdown,
        getExternalBonusPercent = externalRegenBonusPercent,
        externalEffectId = EXTERNAL_EFFECT_ID,
    },
    engineHandlers = {
        onUpdate = onUpdate,
    },
}
