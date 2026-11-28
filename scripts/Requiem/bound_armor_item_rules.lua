-- Shared, engine-free identity rules for item-sourced full Bound Armor sets.
-- An item's bonus is carried by its exact lifetime marker, not by client data.
local balance = require('scripts.Requiem.balance_config')
local duration = require('scripts.Requiem.conjuration_duration')

local M = {}

local function config()
    return (balance.channelItems or {}).boundArmor or {}
end

function M.markerId(profile, skill, maelstrom)
    local cfg = config()
    if type(profile) ~= 'table' or tostring(profile.spellId or '') ~= tostring(cfg.spellId or '') then return nil end
    local bonus = (cfg.bonuses or {})[profile.boundArmorBonus]
    local marker = type(bonus) == 'table' and tostring(bonus.markerSpellId or '') or ''
    if marker == '' then return nil end
    if maelstrom == true then return duration.boundArmorMarkerId(marker, skill) end
    return marker
end

function M.markerInfo(id)
    local raw = tostring(id or '')
    local cfg = config()
    for key, bonus in pairs(cfg.bonuses or {}) do
        local base = tostring(bonus.markerSpellId or '')
        if base ~= '' then
            if raw == base then
                return {spellId=cfg.spellId, bonusKey=key, markerSpellId=base}
            end
            local prefix = base .. '_mystic_maelstrom_'
            if raw:sub(1, #prefix) == prefix then
                local suffix = raw:sub(#prefix + 1)
                local skill = tonumber(suffix)
                -- Only the exact LOAD-registered integer variant is valid.
                if skill and suffix == tostring(duration.skillStep(skill)) then
                    return {spellId=cfg.spellId, bonusKey=key, markerSpellId=base, skill=skill}
                end
            end
        end
    end
    return nil
end

function M.bonus(key)
    return (config().bonuses or {})[key]
end

return M
