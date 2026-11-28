-- Explicit spell lifetime policy; no inference from arbitrary timers.
local balance = require('scripts.Requiem.balance_config')
local catalog = require('scripts.Requiem.spell_catalog')
local M = {}
function M.multiplier(id, kind, hasPerk)
    local meta = catalog.get(id)
    if not meta or meta.school ~= 'alteration' or meta.lifetime ~= kind
        or not hasPerk('requiem.alteration.stability') then return 1 end
    local cfg = balance.perks.alteration.stability
    return kind == 'timed' and cfg.durationMultiplier or cfg.channelUpkeepMultiplier
end
function M.duration(id, duration, hasPerk)
    -- Native spell records store whole seconds; round only the final result.
    return math.floor(duration * M.multiplier(id, 'timed', hasPerk) + 0.5)
end
return M
