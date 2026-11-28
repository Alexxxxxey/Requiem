-- Morrowind Requiem v0.96z81eq
-- Shared Ward/Reflect power calculation.  This module intentionally mirrors
-- Skyrim's WardPower damage rule as closely as Morrowind records allow:
-- sum the BASE magnitudes of incoming effects whose MagicEffect baseCost > 0.
-- Actor skill/perks/cost reductions do not change incoming Ward damage.

local core = require('openmw.core')

local M = {}

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback or 0 end
    return v
end

local function sourceRecord(sourceId)
    sourceId = string.lower(tostring(sourceId or ''))
    if sourceId == '' then return nil, nil end
    local spell = core.magic.spells.records[sourceId]
    if spell then return spell, 'spell' end
    local enchantment = core.magic.enchantments.records[sourceId]
    if enchantment then return enchantment, 'enchantment' end
    return nil, nil
end

local function forcedEffectSet(data)
    if type(data) ~= 'table' or type(data.forcedEffects) ~= 'table' then return nil end
    local out = {}
    for _, index in ipairs(data.forcedEffects) do
        index = tonumber(index)
        if index then out[math.floor(index)] = true end
    end
    return next(out) and out or nil
end

function M.sourcePower(sourceId, data, opts)
    opts = type(opts) == 'table' and opts or {}
    local gate = number(opts.effectBaseCostGate, 0.0)
    local scale = math.max(0.0, number(opts.incomingPowerScale, 1.0))
    -- Owned target streams have no native applied spell. Their one Requiem
    -- outcome includes all components, so use the same WardPower calculation
    -- with an explicit combined base magnitude instead of a dormant record.
    local ownedPower = type(data)=='table' and tonumber(data.requiemOwnedMagicPower
        or data.requiemOwnedElementalPower)
    if ownedPower and ownedPower >= 0 then
        return ownedPower*scale, {sourceType='requiem-owned',countedEffects=1,
            parts={'owned-magic='..string.format('%.1f',ownedPower)},
            rawPower=ownedPower,scale=scale,fallback=false}
    end
    local record, sourceType = sourceRecord(sourceId)
    local forced = forcedEffectSet(data)
    local total = 0.0
    local counted = 0
    local parts = {}

    if record and type(record.effects) == 'table' then
        for luaIndex, effectWithParams in ipairs(record.effects) do
            -- SFP forcedEffects indices are 0-based.
            local zeroIndex = luaIndex - 1
            if not forced or forced[zeroIndex] then
                local range = effectWithParams.range
                -- A projectile's Self components do not hit the ward target.
                if range ~= core.magic.RANGE.Self then
                    local effectId = string.lower(tostring(effectWithParams.id or ''))
                    local effect = core.magic.effects.records[effectId]
                    local baseCost = effect and number(effect.baseCost, 0.0) or 0.0
                    if baseCost > gate then
                        local minMag = number(effectWithParams.magnitudeMin, 0.0)
                        local maxMag = number(effectWithParams.magnitudeMax, minMag)
                        local magnitude = math.max(0.0, (minMag + maxMag) * 0.5)
                        if magnitude > 0.0 then
                            total = total + magnitude
                            counted = counted + 1
                            parts[#parts + 1] = string.format('%s=%.1f', effectId, magnitude)
                        end
                    end
                end
            end
        end
    end

    -- Compatibility fallback for SFP-generated/transient sources for which no
    -- spell/enchantment record is visible.  SFP reports the primary base
    -- magnitude as magMin/magMax.
    local fallback = false
    if total <= 0.0 and type(data) == 'table' then
        local minMag = number(data.magMin, 0.0)
        local maxMag = number(data.magMax, minMag)
        local magnitude = math.max(0.0, (minMag + maxMag) * 0.5)
        if magnitude > 0.0 then
            total = magnitude
            counted = 1
            fallback = true
            parts[#parts + 1] = string.format('sfp-primary=%.1f', magnitude)
        end
    end

    total = total * scale
    return total, {
        sourceType = sourceType or (fallback and 'sfp-fallback' or 'unknown'),
        countedEffects = counted,
        parts = parts,
        rawPower = scale > 0 and total / scale or 0,
        scale = scale,
        fallback = fallback,
    }
end

return M
