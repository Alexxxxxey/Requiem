-- Morrowind Requiem v0.96z81gk
-- Shared helpers for UI-only active summon status records.
local balance = require('scripts.Requiem.balance_config')
local catalog = require('scripts.Requiem.spell_catalog')
local conjurationDuration = require('scripts.Requiem.conjuration_duration')
local scrollRules = require('scripts.Requiem.channel_scroll_rules')

local M = {}

local function number(value, fallback)
    value = tonumber(value)
    if value == nil then return fallback or 0.0 end
    return value
end

local function durationKey(value)
    -- LOAD and actor owners can associate the same multipliers differently.
    -- Stabilize half-second rounding against their sub-microsecond float drift.
    return math.max(1, math.floor(number(value, 1.0) + 0.5 + 1e-7))
end

local function safeId(value)
    return string.gsub(string.lower(tostring(value or '')), '[^%w_]+', '_')
end

function M.recordId(spellId, duration)
    return string.format('requiem_summon_status_%s_%ds', safeId(spellId), durationKey(duration))
end

-- Runtime-generated timers use exactly the authored LOAD rounding convention.
M.durationSeconds = durationKey

function M.possibleDurations(spellOrId)
    local meta = type(spellOrId) == 'table' and spellOrId or catalog.get(spellOrId)
    if not meta then return {} end

    local magicCfg = balance.magic or {}
    local conjCfg = magicCfg.conjuration or {}
    local perkCfg = ((balance.perks or {}).conjuration or {})
    local castCfg = (((balance.magicCasting or {}).spells or {})[meta.id] or {})
    local empowered = type(castCfg.empowered) == 'table' and castCfg.empowered or {}
    local base = math.max(0.1, number(((conjCfg.spells or {})[meta.id] or {}).duration, 60.0))

    local values, seen, rawValues, rawSeen = {}, {}, {}, {}
    local function add(value)
        if not rawSeen[value] then
            rawSeen[value] = true
            rawValues[#rawValues + 1] = value
        end
        local key = durationKey(value)
        if not seen[key] then
            seen[key] = true
            values[#values + 1] = key
        end
    end

    add(base)
    if catalog.hasTag(meta, 'daedra') then
        -- The actual bonus depends on current Conjuration and the spell-rank
        -- mastery perk. LOAD cannot know the actor's future skill, so register
        -- every integer-skill duration the runtime can legitimately request.
        local minimumSkill = math.max(0, math.floor(number((catalog.rankOrder or {})[meta.rank], 0)))
        for skill = minimumSkill, 100 do
            add(base * conjurationDuration.stabilizedMultiplier(meta.rank, skill))
        end
        -- A scroll can cast any approved rank using the shared virtual skill,
        -- including ranks whose ordinary mastery threshold exceeds that value.
        for _, def in ipairs(scrollRules.definitions()) do
            if def.spellId == meta.id and def.castType == 'release' then
                local skill = scrollRules.skillValue(meta.id,
                    {kind='scroll', recordId=def.recordId})
                add(base * conjurationDuration.stabilizedMultiplier(meta.rank, skill))
            end
        end
    end
    if catalog.hasTag(meta, 'undead') then
        add(base * math.max(0.0, number((perkCfg.necromancy or {}).undeadDurationMultiplier, 1.25)))
        add(base * math.max(0.0, number((perkCfg.ritualism or {}).undeadDurationMultiplier, 1.50)))
    end

    if empowered.enabled == true then
        local mult = math.max(0.0, number(empowered.durationMultiplier, 1.0))
        local originals = {}
        for i, value in ipairs(rawValues) do originals[i] = value end
        for _, value in ipairs(originals) do add(value * mult) end
    end

    -- Status lifetimes are registered at LOAD. Derive available worn bonuses
    -- from the same approved profiles that create the passive ENCH, retaining
    -- raw seconds until the final native integer-duration key is formed.
    local originals = {}
    for i, value in ipairs(rawValues) do originals[i] = value end
    for _, bonus in ipairs(conjurationDuration.possibleSummonBonuses(meta)) do
        local mult = conjurationDuration.summonMultiplier(bonus)
        for _, value in ipairs(originals) do add(value * mult) end
    end

    table.sort(values)
    return values
end

return M
