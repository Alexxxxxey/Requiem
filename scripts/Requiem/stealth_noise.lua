-- Morrowind Requiem shared movement-noise model.
-- Single source of truth for hearing gameplay and Stats Window presentation.
-- v0.96z3 classifies hearing by resolved movement MODE (walk/run/sprint),
-- never by raw numeric movement speed. Speed remains diagnostic/visual only.
-- The resolved player stealth profile also carries Sneak/Muffle/perk emission modifiers.
-- v0.96z15 also exposes a stable display modifier that deliberately ignores
-- current walk/run mode and Sneak stance.

local types = require('openmw.types')
local armorWeightModel = require('scripts.Requiem.armor_weight')

local Actor = types.Actor

local M = {}

local function number(value, fallback)
    value = tonumber(value)
    if value == nil then return fallback or 0.0 end
    return value
end

local function clamp(value, low, high)
    if value < low then return low end
    if value > high then return high end
    return value
end

function M.movementProfile(actor, cfg, modeOverride)
    cfg = cfg or {}
    local okSpeed, speed = pcall(Actor.getCurrentSpeed, actor)
    local okWalk, walkSpeed = pcall(Actor.getWalkSpeed, actor)
    local okRun, runSpeed = pcall(Actor.getRunSpeed, actor)
    speed = okSpeed and math.max(0.0, number(speed, 0.0)) or 0.0
    walkSpeed = okWalk and math.max(0.0, number(walkSpeed, 0.0)) or 0.0
    runSpeed = okRun and math.max(0.0, number(runSpeed, 0.0)) or 0.0

    if runSpeed <= 0.0 then runSpeed = number(cfg.fallbackRunSpeed, 300.0) end
    if walkSpeed <= 0.0 then walkSpeed = runSpeed * 0.65 end
    if runSpeed <= walkSpeed then runSpeed = walkSpeed * 1.20 end

    -- Visual motion may still use actual speed. HEARING MUST NOT.
    local visualMove = clamp(speed / math.max(1.0, runSpeed), 0.0, 1.0)

    local mode = tostring(modeOverride or 'still')
    local modeMultiplier = 0.0
    if mode == 'walk' then
        modeMultiplier = number(cfg.noiseWalkMultiplier, 0.50)
    elseif mode == 'run' then
        modeMultiplier = number(cfg.noiseRunMultiplier, 1.00)
    elseif mode == 'sprint' then
        modeMultiplier = number(cfg.noiseSprintMultiplier, 1.35)
    else
        mode = 'still'
        modeMultiplier = 0.0
    end

    local swimming = false
    local okSwimming, isSwimming = pcall(Actor.isSwimming, actor)
    if okSwimming and isSwimming == true then
        swimming = true
        modeMultiplier = modeMultiplier * number(cfg.noiseSwimmingMultiplier, 0.55)
        if mode ~= 'still' then mode = 'swim-' .. mode end
    end

    return {
        visualMove = visualMove,
        speed = speed,
        walkSpeed = walkSpeed,
        runSpeed = runSpeed,
        mode = mode,
        modeMultiplier = math.max(0.0, modeMultiplier),
        swimming = swimming,
    }
end

function M.armorProfile(actor, cfg, wornWeight)
    cfg = cfg or {}
    if wornWeight == nil then
        local ok, raw = pcall(armorWeightModel.getEquippedRawWeight, actor)
        wornWeight = ok and raw or 0
    end
    local rawWeight = math.max(0.0, number(wornWeight, 0.0))
    local reference = math.max(1.0, number(cfg.noiseArmorWeightReference, 60.0))
    local maximum = math.max(1.0, number(cfg.noiseArmorMaxMultiplier, 1.75))
    local t = clamp(rawWeight / reference, 0.0, 1.0)
    return {
        rawWeight = rawWeight,
        multiplier = 1.0 + (maximum - 1.0) * t,
        reference = reference,
        maximum = maximum,
    }
end

function M.baseNoiseProfile(actor, cfg, stealthProfile, profileReady)
    cfg = cfg or {}
    -- Player-side RequiemStealth resolves perks/armor restrictions and sends the
    -- resulting emission multiplier to NPC observers.  Non-player callers keep
    -- the neutral 1.0 fallback.
    local stealthMultiplier = 1.0
    local displayNoiseModifier = 1.0
    local wornWeight
    if type(stealthProfile) == 'table' then
        if profileReady ~= false then wornWeight = stealthProfile.wornArmorWeight end
        stealthMultiplier = math.max(0.0, number(stealthProfile.emittedNoiseMultiplier, 1.0))
        displayNoiseModifier = math.max(0.0, number(stealthProfile.displayNoiseModifier, 1.0))
    end
    local armor = M.armorProfile(actor, cfg, wornWeight)
    local baseMultiplier = armor.multiplier * stealthMultiplier
    local displayBaseMultiplier = armor.multiplier * displayNoiseModifier
    return {
        armorWeight = armor.rawWeight,
        armorMultiplier = armor.multiplier,
        stealthMultiplier = stealthMultiplier,
        displayNoiseModifier = displayNoiseModifier,
        baseMultiplier = baseMultiplier,
        displayBaseMultiplier = displayBaseMultiplier,
        -- Stable Character Sheet value: armor + active Muffle/perk modifier only.
        -- It does not change when the player starts walking/running/crouching.
        percent = displayBaseMultiplier * 100.0,
        walkPercent = baseMultiplier * number(cfg.noiseWalkMultiplier, 0.50) * 100.0,
        runPercent = baseMultiplier * number(cfg.noiseRunMultiplier, 1.00) * 100.0,
        sprintPercent = baseMultiplier * number(cfg.noiseSprintMultiplier, 1.35) * 100.0,
        sneakMultiplier = number(cfg.sneakMovementNoiseMultiplier, 0.50),
        swimMultiplier = number(cfg.noiseSwimmingMultiplier, 0.55),
    }
end

function M.movementRate(hearing,proximity,mode,emission,occlusion)
    return hearing*proximity*mode*emission*occlusion
end

return M
