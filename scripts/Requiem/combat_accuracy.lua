-- Morrowind Requiem v0.63g
-- Physical contact authority.
--
-- OpenMW's native physical hit roll depends on weapon skill, Agility, Luck,
-- Fatigue, Fortify Attack/Blind and the victim's evasion/Sanctuary effects.
-- Requiem no longer uses that RNG layer for physical contact resolution:
-- if the engine collision/contact test reaches an actor, the native roll is
-- forced to succeed. Explicit Requiem Avoidance is resolved later in combat.lua.
--
-- Keeping this as a separate local adapter preserves OpenMW's full successful-hit
-- pipeline (on-strike enchantments, successful-hit skill use, disease contact,
-- weapon handling, etc.) instead of reconstructing normal hits after a failed roll.
-- PLAYER + NPC + CREATURE local script.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')
local I = require('openmw.interfaces')

local Actor = types.Actor
local Player = types.Player
local cfg = balance.combat.accuracy or {}
local EFFECT = core.magic.EFFECT_TYPE

local EPSILON = 0.0001
local UPDATE_INTERVAL = tonumber(cfg.updateIntervalSeconds) or 0.05
local FORCE_BONUS = math.max(1000.0, tonumber(cfg.physicalContactFortifyAttack) or 10000.0)
local DODGE_SANCTUARY = math.max(FORCE_BONUS + 1000.0, tonumber(cfg.dodgeNativeSanctuary) or 20000.0)

local accumulatedDt = 0.0
local applied = {
    fortifyAttack = 0.0,
    -- Retained for save migration from v0.43-v0.63e, where a hidden
    -- Sanctuary correction was used to cancel AGI/Luck defense.
    sanctuary = 0.0,
    dodgeSanctuary = 0.0,
}
local logged = false

local function number(value, fallback)
    value = tonumber(value)
    if value == nil then
        return fallback or 0.0
    end
    return value
end

local function actorRelevant()
    if self.type == Player then
        return true
    end
    return Actor.isInActorsProcessingRange(self)
end

local function modifyEffectTo(key, effectId, desired)
    desired = number(desired, 0.0)
    local old = number(applied[key], 0.0)
    local delta = desired - old
    if math.abs(delta) <= EPSILON then
        return
    end

    local effects = Actor.activeEffects(self)
    if not effects then
        return
    end

    local ok, err = pcall(function()
        effects:modify(delta, effectId)
    end)
    if not ok then
        if self.type == Player then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:ContactAuthority:ERROR] activeEffects.modify failed | %s | delta %.3f | %s',
                tostring(effectId), delta, tostring(err)
            )) end
        end
        return
    end

    applied[key] = desired
end

local function updateContactAuthority()
    if not actorRelevant() then
        return
    end

    -- Remove the old hidden Sanctuary correction so the real Sanctuary
    -- magnitude remains intact for the future explicit Avoidance bridge.
    modifyEffectTo('sanctuary', EFFECT.Sanctuary, 0.0)

    -- OpenMW compares roll0to99 against hit chance without clamping the returned
    -- hit chance. A very large hidden Fortify Attack therefore guarantees that a
    -- physical collision/contact reaches the normal successful-hit pipeline.
    modifyEffectTo('fortifyAttack', EFFECT.FortifyAttack, FORCE_BONUS)

    -- v0.63g active Dodge needs an EARLY i-frame, before native on-strike
    -- processing. During the brief invulnerability window we temporarily add an
    -- owned Sanctuary magnitude larger than Requiem's contact-authority attack
    -- bonus. This turns physical contacts into native misses before the normal
    -- successful-hit pipeline. physical_avoidance.lua remains a same-frame Lua
    -- fallback for timing edges.
    local dodging = false
    local movement = I and I.RequiemMovement
    if movement and type(movement.isDodgeInvulnerable) == 'function' then
        local ok, result = pcall(movement.isDodgeInvulnerable)
        dodging = ok and result == true
    end
    modifyEffectTo('dodgeSanctuary', EFFECT.Sanctuary, dodging and DODGE_SANCTUARY or 0.0)

    if self.type == Player and not logged then
        logged = true
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:ContactAuthority] v0.63g armed | physical contact => native success | hidden FortifyAttack +%.0f | Weapon Skill / AGI / Luck / Fatigue / Sanctuary no longer decide hit success | Dodge i-frames use early native Sanctuary override | explicit Avoidance resolved by Requiem',
            FORCE_BONUS
        )) end
    end
end

local function getBreakdown()
    return {
        physicalContactAuthority = true,
        forcedFortifyAttack = FORCE_BONUS,
        appliedFortifyAttack = applied.fortifyAttack,
        appliedSanctuary = applied.sanctuary,
        appliedDodgeSanctuary = applied.dodgeSanctuary,
        dodgeNativeSanctuary = DODGE_SANCTUARY,
    }
end

local function onUpdate(dt)
    -- Dodge windows are shorter than the old 50ms polling cadence. Poll every
    -- simulation update; modifyEffectTo itself performs no write unless the
    -- desired owned effect actually changes.
    accumulatedDt = accumulatedDt + math.max(0.0, number(dt, 0.0))
    updateContactAuthority()
    if accumulatedDt >= UPDATE_INTERVAL then
        accumulatedDt = 0.0
    end
end

local function onSave()
    return { applied = applied }
end

local function onLoad(data)
    if type(data) == 'table' and type(data.applied) == 'table' then
        applied.fortifyAttack = number(data.applied.fortifyAttack, 0.0)
        applied.sanctuary = number(data.applied.sanctuary, 0.0)
        applied.dodgeSanctuary = number(data.applied.dodgeSanctuary, 0.0)
    else
        applied.fortifyAttack = 0.0
        applied.sanctuary = 0.0
        applied.dodgeSanctuary = 0.0
    end
    accumulatedDt = 0.0
    logged = false
end

return {
    interfaceName = 'RequiemCombatAccuracy',
    interface = {
        version = 3,
        getBreakdown = getBreakdown,
    },
    engineHandlers = {
        onUpdate = onUpdate,
        onSave = onSave,
        onLoad = onLoad,
    },
}
