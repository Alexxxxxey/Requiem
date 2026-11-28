-- Morrowind Requiem v0.96z81hp2
-- Shared duration rules for Conjuration bindings.
-- Pure helper: no OpenMW actor/context dependencies, so LOAD and actor scripts
-- can use exactly the same rounding and coefficients.

local balance = require('scripts.Requiem.balance_config')
local rankedDuration = require('scripts.Requiem.ranked_duration')

local M = {}

local perkCfg = ((balance.perks or {}).conjuration or {})

local function number(value, fallback)
    value = tonumber(value)
    if value == nil then return fallback or 0.0 end
    return value
end

function M.skillStep(value)
    return rankedDuration.skillStep(value)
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
    return rankedDuration.multiplier(skill, M.stabilizedPercentPerSkill(rank))
end

function M.stabilizedDuration(baseDuration, rank, skill)
    return math.max(1, math.floor(math.max(0.1, number(baseDuration, 60.0)) * M.stabilizedMultiplier(rank, skill) + 0.5))
end

-- The actor owner supplies the live magnitude; LOAD never imports engine APIs.
function M.summonMultiplier(bonusPercent)
    return 1.0 + math.max(0.0, number(bonusPercent, 0.0)) / 100.0
end

-- Creature lifetime bonuses add together before they multiply the existing
-- perk/cast result. Keep the tag selection in this pure helper so LOAD and the
-- live owner cannot disagree about which typed item applies.
function M.summonBonusKeys(meta)
    local tags = type(meta) == 'table' and meta.tags or nil
    if type(tags) ~= 'table' or tags.summon ~= true then return {} end
    local keys = { 'summonDuration' }
    if tags.undead == true then
        keys[#keys + 1] = 'undeadSummonDuration'
    elseif tags.daedra == true then
        keys[#keys + 1] = 'daedraSummonDuration'
    end
    return keys
end

function M.summonBonusPercent(meta, magnitude)
    local bonus = 0.0
    for _, key in ipairs(M.summonBonusKeys(meta)) do
        bonus = bonus + math.max(0.0, number(magnitude(key), 0.0))
    end
    return bonus
end

-- Status records must exist before a future actor equips these passives. Each
-- slot contributes either no item or one of its authored profiles; alternatives
-- in the same physical slot must not be treated as simultaneous equipment.
-- Native Ring8 occupies either of two slots, including two copies of one ring.
function M.possibleSummonBonuses(meta)
    local eligible = {}
    for _, key in ipairs(M.summonBonusKeys(meta)) do eligible[key] = true end
    if next(eligible) == nil then return { 0.0 } end

    local bySlot = {}
    local itemCfg = balance.enchantingMvp or {}
    for _, family in ipairs({ 'glovePassives', 'beltPassives', 'robePassives', 'amuletPassives', 'ringPassives', 'helmetPassives' }) do
        for _, profile in ipairs((itemCfg[family] or {}).profiles or {}) do
            local bonus = 0.0
            for _, effect in ipairs(profile.effects or {}) do
                if eligible[effect.key] then
                    bonus = bonus + math.max(0.0, number(effect.magnitude, 0.0))
                end
            end
            -- ARMO Helmet0 is one physical slot; its two Bloodworm identities
            -- are alternatives. Keep ARMO and CLOT numeric type spaces apart.
            local armorType=tonumber(profile.sourceArmorType)
            local slot = armorType and ('armor:'..armorType) or tonumber(profile.sourceClothingType)
            if bonus > 0.0 and slot then
                bySlot[slot] = bySlot[slot] or { [0.0] = true }
                bySlot[slot][bonus] = true
            end
        end
    end

    local sums = { [0.0] = true }
    for clothingType, choices in pairs(bySlot) do
        local slotCount = clothingType == 8 and 2 or 1 -- Native CLOT Ring type, not a balance limit.
        for _ = 1, slotCount do
            local combined = {}
            for sum in pairs(sums) do
                for bonus in pairs(choices) do combined[sum + bonus] = true end
            end
            sums = combined
        end
    end
    local values = {}
    for bonus in pairs(sums) do values[#values + 1] = bonus end
    table.sort(values)
    return values
end

return M
