-- Morrowind Requiem v0.96z80n
local balance = require('scripts.Requiem.balance_config')
local cfg = balance.alchemyMvp or {}

local M = {}
M.tiers = { 'bargain', 'cheap', 'standard', 'quality', 'exclusive' }

local INDEX = {}
for i, key in ipairs(M.tiers) do INDEX[key] = i end
local function lower(v) return string.lower(tostring(v or '')) end

function M.index(key) return INDEX[lower(key)] or 1 end
function M.key(index)
    index = math.max(1, math.min(#M.tiers, math.floor(tonumber(index) or 1)))
    return M.tiers[index]
end
function M.min(...)
    local best = #M.tiers
    for i = 1, select('#', ...) do best = math.min(best, M.index(select(i, ...))) end
    return M.key(best)
end
function M.apparatusCap(recordId, apparatusQuality)
    local id = lower(recordId)
    local explicit = (cfg.apparatusTierCaps or {})[id]
    if explicit then return lower(explicit) end
    apparatusQuality = tonumber(apparatusQuality)
    if apparatusQuality then
        for _, row in ipairs(cfg.apparatusQualityCaps or {}) do
            local maximum = tonumber(row.maxQuality)
            if maximum and apparatusQuality <= maximum then return lower(row.tier) end
        end
    end
    return lower(cfg.defaultApparatusCap or 'bargain')
end
function M.perkCap(status)
    if type(status) == 'table' and status.tierCapKey then return lower(status.tierCapKey) end
    return lower(cfg.defaultPerkCap or 'bargain')
end
function M.finalTier(...)
    -- Every supplied source is an independent ceiling.  This intentionally
    -- mirrors Requiem's lockpicking tool gate: the weakest component wins.
    return M.min(...)
end
return M
