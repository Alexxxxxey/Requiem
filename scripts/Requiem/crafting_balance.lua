-- Morrowind Requiem v0.65
-- Compatibility facade for the integrated Crafting Framework recipe catalogue.
-- All tunable numbers live in scripts/Requiem/balance_config.lua.

local cfg = require('scripts.Requiem.balance_config')
local c = assert(cfg.crafting, 'Requiem crafting config missing')
local sxp = (((cfg.perks or {}).smithing or {}).xp or {})

return {
    interaction = c.interaction,
    stations = c.stations,
    debug = c.debug,
    ammunition = c.ammunition,
    gemPowders = c.gemPowders,
    armorer = c.armorer,
    costs = c.costs,

    -- Legacy shape retained for old catalogue helpers only.
    xp = {
        base = sxp.base,
        complexity = {
            simple = sxp.complexity and sxp.complexity.simple or 1.0,
            normal = sxp.complexity and sxp.complexity.ordinary or 2.0,
            complex = sxp.complexity and sxp.complexity.complex or 4.0,
        },
        material = sxp.materialMultiplier or {},
    },
}
