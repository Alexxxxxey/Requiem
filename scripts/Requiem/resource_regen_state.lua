---@omw-context player
-- Morrowind Requiem v0.96z75b
-- Shared player resource-regeneration combat state.
--
-- RequiemThreat is authoritative for gameplay combat semantics:
-- SEARCHING / COMBAT = combat, WARNING / SUSPICIOUS / UNAWARE = out of combat.
-- A short sticky exit delay prevents momentary observer transitions from
-- flickering regeneration between x1 and x2 during an ongoing encounter.
-- This interface supplies a multiplier for percentage-based natural regen only;
-- flat resource restoration (points/s or instant points) must remain separate.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local I = require('openmw.interfaces')
local balance = require('scripts.Requiem.balance_config')

local cfg = balance.resourceRegeneration or {}
local OUT_OF_COMBAT_MULTIPLIER = math.max(1.0, tonumber(cfg.outOfCombatMultiplier) or 2.0)
local EXIT_DELAY = math.max(0.0, tonumber(cfg.combatExitDelaySeconds) or 1.50)
local TAG = '[Requiem:ResourceRegen]'

local combatHoldRemaining = 0.0
local activeCombat = false
local activeMultiplier = OUT_OF_COMBAT_MULTIPLIER
local lastLoggedCombat = nil
local lastThreatState = 'UNAWARE'
local lastThreatCombat = false
local lastEngineCombat = false

local function number(value, fallback)
    value = tonumber(value)
    if value == nil then return fallback or 0.0 end
    return value
end

local function threatSnapshot()
    local threat = I.RequiemThreat
    if not threat then
        return false, false, 'UNAVAILABLE'
    end

    local threatCombat = false
    local engineCombat = false
    local state = 'UNKNOWN'

    if type(threat.isInCombat) == 'function' then
        local ok, result = pcall(threat.isInCombat)
        threatCombat = ok and result == true
    end
    if type(threat.isEngineCombat) == 'function' then
        local ok, result = pcall(threat.isEngineCombat)
        engineCombat = ok and result == true
    end
    if type(threat.getState) == 'function' then
        local ok, result = pcall(threat.getState)
        if ok and type(result) == 'table' then
            state = tostring(result.state or state)
        end
    end

    return threatCombat, engineCombat, state
end

local function updateState(dt)
    local threatCombat, engineCombat, state = threatSnapshot()
    local immediateCombat = threatCombat or engineCombat

    if immediateCombat then
        combatHoldRemaining = EXIT_DELAY
    else
        combatHoldRemaining = math.max(0.0, combatHoldRemaining - math.max(0.0, number(dt, 0.0)))
    end

    activeCombat = immediateCombat or combatHoldRemaining > 0.0
    activeMultiplier = activeCombat and 1.0 or OUT_OF_COMBAT_MULTIPLIER
    lastThreatState = state
    lastThreatCombat = threatCombat
    lastEngineCombat = engineCombat

    if cfg.debugLogging == true and activeCombat ~= lastLoggedCombat then
        lastLoggedCombat = activeCombat
        if requiemDebugEnabled() then print(string.format(
            '%s MODE | threat=%s | threatCombat=%s | engineCombat=%s | sticky=%.2fs | multiplier=x%.2f',
            TAG, state, tostring(threatCombat), tostring(engineCombat), combatHoldRemaining, activeMultiplier
        )) end
    end
end

local function getMultiplier()
    return activeMultiplier
end

local function isInCombat()
    return activeCombat
end

local function getBreakdown()
    return {
        inCombat = activeCombat,
        threatCombat = lastThreatCombat,
        engineCombat = lastEngineCombat,
        threatState = lastThreatState,
        multiplier = activeMultiplier,
        outOfCombatMultiplier = OUT_OF_COMBAT_MULTIPLIER,
        combatExitDelaySeconds = EXIT_DELAY,
        combatHoldRemaining = combatHoldRemaining,
    }
end

local function reset()
    combatHoldRemaining = 0.0
    activeCombat = false
    activeMultiplier = OUT_OF_COMBAT_MULTIPLIER
    lastLoggedCombat = nil
    lastThreatState = 'UNAWARE'
    lastThreatCombat = false
    lastEngineCombat = false
end

return {
    interfaceName = 'RequiemResourceRegen',
    interface = {
        getMultiplier = getMultiplier,
        isInCombat = isInCombat,
        getBreakdown = getBreakdown,
    },
    engineHandlers = {
        onUpdate = updateState,
        onLoad = reset,
    },
}
