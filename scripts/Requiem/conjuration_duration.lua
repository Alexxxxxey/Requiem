-- Morrowind Requiem v0.96z81hp2
-- Shared duration rules for Conjuration bindings.
-- Pure helper: no OpenMW actor/context dependencies, so LOAD and actor scripts
-- can use exactly the same rounding and coefficients.

local balance = require('scripts.Requiem.balance_config')

local M = {}

local perkCfg = ((balance.perks or {}).conjuration or {})

local function number(value, fallback)
    value = tonumber(value)
    if value == nil then return fallback or 0.0 end
    return value
end

function M.skillStep(value)
    return math.max(0, math.min(100, math.floor(number(value, 0.0) + 0.00001)))
end

function M.boundPercentPerSkill()
    return math.max(0.0, number((perkCfg.mysticBinding or {}).durationPercentPerSkill, 2.0))
end

function M.boundMultiplier(skill)
    return 1.0 + M.skillStep(skill) * M.boundPercentPerSkill() / 100.0
end

function M.boundDuration(baseDuration, skill)
    return math.max(1, math.floor(math.max(0.1, number(baseDuration, 120.0)) * M.boundMultiplier(skill) + 0.5))
end

function M.boundMarkerId(spellId, skill)
    return tostring(spellId or '') .. '_mystic_binding_' .. tostring(M.skillStep(skill))
end

function M.boundArmorPercentPerSkill()
    local cfg = perkCfg.boundArmor or {}
    return math.max(0.0, number(cfg.durationPercentPerSkill, 2.0))
end

function M.boundArmorMultiplier(skill)
    return 1.0 + M.skillStep(skill) * M.boundArmorPercentPerSkill() / 100.0
end

function M.boundArmorDuration(baseDuration, skill)
    return math.max(1, math.floor(math.max(0.1, number(baseDuration, 120.0)) * M.boundArmorMultiplier(skill) + 0.5))
end

function M.boundArmorMarkerId(spellId, skill)
    return tostring(spellId or '') .. '_mystic_maelstrom_' .. tostring(M.skillStep(skill))
end

function M.boundShieldPercentPerSkill()
    local cfg = perkCfg.boundShield or {}
    return math.max(0.0, number(cfg.durationPercentPerSkill, 2.0))
end

function M.boundShieldMultiplier(skill)
    return 1.0 + M.skillStep(skill) * M.boundShieldPercentPerSkill() / 100.0
end

function M.boundShieldDuration(baseDuration, skill)
    return math.max(1, math.floor(math.max(0.1, number(baseDuration, 120.0)) * M.boundShieldMultiplier(skill) + 0.5))
end

function M.boundShieldMarkerId(spellId, skill)
    return tostring(spellId or '') .. '_mystic_maelstrom_' .. tostring(M.skillStep(skill))
end

local masteryIds = {
    novice = 'requiem.conjuration.novice',
    apprentice = 'requiem.conjuration.apprentice',
    adept = 'requiem.conjuration.adept',
    expert = 'requiem.conjuration.expert',
    master = 'requiem.conjuration.master',
}

function M.masteryPerkId(rank)
    return masteryIds[tostring(rank or '')]
end

function M.stabilizedPercentPerSkill(rank)
    local rates = (perkCfg.stabilizedBinding or {}).durationPercentPerSkillByRank or {}
    local defaults = { novice=1.0, apprentice=2.0, adept=3.0, expert=4.0, master=5.0 }
    local key = tostring(rank or '')
    return math.max(0.0, number(rates[key], defaults[key] or 0.0))
end

function M.stabilizedMultiplier(rank, skill)
    return 1.0 + M.skillStep(skill) * M.stabilizedPercentPerSkill(rank) / 100.0
end

function M.stabilizedDuration(baseDuration, rank, skill)
    return math.max(1, math.floor(math.max(0.1, number(baseDuration, 60.0)) * M.stabilizedMultiplier(rank, skill) + 0.5))
end

return M
