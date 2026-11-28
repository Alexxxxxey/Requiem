-- Same pre-created duration record approach as Conjuration bound equipment.
local balance = require('scripts.Requiem.balance_config')
local catalog = require('scripts.Requiem.spell_catalog')
local ranked = require('scripts.Requiem.ranked_duration')
local M = {}
function M.rate(rank)
    return tonumber(((((balance.perks or {}).alteration or {}).durationPercentPerSkillByRank or {})[rank])) or 0
end
function M.duration(base, rank, skill)
    return ranked.duration(base, skill, M.rate(rank))
end
function M.empoweredDefinition(id)
    return ((((balance.magicCasting or {}).spells or {})[id] or {}).empowered or {})
end
function M.empoweredDuration(id, duration)
    local multiplier = tonumber(M.empoweredDefinition(id).durationMultiplier) or 1
    return math.max(1, math.floor(duration * multiplier + 0.5))
end
function M.markerId(id, skill, empowered, stability)
    return id .. '_duration_' .. ranked.skillStep(skill) .. (empowered and '_empowered' or '') .. (stability and '_stability' or '')
end
function M.isArmorSpell(id)
    -- Native fixed scroll payloads use the same replacement/VFX family, but
    -- remain outside the ordinary spell catalog and duration/perk preview.
    local normalized = tostring(id or ''):lower()
    for _, def in ipairs(require('scripts.Requiem.channel_scroll_rules').declaredDefinitions()) do
        if def and def.armorSpellId and normalized == tostring(def.armorSpellId):lower() then return true end
    end
    local base = tostring(id or ''):lower():gsub('_stability$', ''):gsub('_empowered$', ''):gsub('_duration_%d+$', '')
    return catalog.hasTag(base, 'mageArmor')
end
function M.preview(id, skill, hasPerk)
    local meta = catalog.get(id)
    if not meta or not catalog.hasTag(meta, 'mageArmor') then return nil end
    local cfg = (((balance.magic or {}).alteration or {}).spells or {})[meta.id] or {}
    local base = tonumber(cfg.duration) or 1
    local enabled = hasPerk('requiem.alteration.' .. meta.rank)
    local duration = enabled and M.duration(base, meta.rank, skill) or base
    local beforeStability = duration
    local stability = require('scripts.Requiem.alteration_perks').multiplier(meta.id, 'timed', hasPerk)
    duration = require('scripts.Requiem.alteration_perks').duration(meta.id, duration, hasPerk)
    local empowered = M.empoweredDefinition(meta.id)
    return {
        baseDuration = base,
        beforeStability = beforeStability, stabilityMultiplier = stability,
        normalDuration = duration,
        recordId = (enabled or stability ~= 1) and M.markerId(meta.id, enabled and skill or 0, false, stability ~= 1) or meta.id,
        empoweredAvailable = empowered.enabled == true and hasPerk(empowered.requiredPerk),
        empoweredDuration = require('scripts.Requiem.alteration_perks').duration(meta.id, M.empoweredDuration(meta.id, beforeStability), hasPerk),
        empoweredRecordId = M.markerId(meta.id, enabled and skill or 0, true, stability ~= 1),
    }
end
return M
