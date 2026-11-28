-- Source-local guards installed through I.SunsDusk.getGlobals(), API6 only.
-- Never replace openmw.types, a shared engine object, or another mod's API.
local cfg = require('scripts.RequiemSunsDusk.balance_config')
local M = {}
local proxies = setmetatable({}, {__mode = 'k'})

local function blockMagicWrites(original)
    if proxies[original] then return original end
    local proxy = setmetatable({}, {
        __index = function(_, key)
            if key == 'add' or key == 'remove' or key == 'clear' then return function() end end
            local value = original[key]
            if type(value) == 'function' then
                return function(_, ...) return value(original, ...) end
            end
            return value
        end,
        __pairs = function() return pairs(original) end,
        __ipairs = function() return ipairs(original) end,
        __len = function() return #original end,
    })
    proxies[proxy] = true
    return proxy
end

local function blockResourceWrites(original)
    if proxies[original] then return original end
    local proxy = setmetatable({}, {
        __index = function(_, key) return original[key] end,
        __newindex = function(_, key, value)
            if key ~= 'current' then original[key] = value end
        end,
    })
    proxies[proxy] = true
    return proxy
end

function M.attach(g)
    if not cfg.suppressPlayerEffects then return end
    assert(g.typesActorSpellsSelf and g.typesActorActiveSpellsSelf and g.typesPlayerStatsSelf,
        'RequiemSunsDusk: reviewed API6 effect handles unavailable')
    for _, name in ipairs({'health', 'magicka', 'fatigue'}) do
        assert(g.typesPlayerStatsSelf[name], 'RequiemSunsDusk: missing resource ' .. name)
    end
    -- These are Sun's Dusk's own cached handles exposed by its modding API.
    -- Reads remain live. Deny both directions of magic mutation: e.g. the dirty
    -- water/duplicate-food logic must not remove an unrelated native potion.
    g.typesActorSpellsSelf = blockMagicWrites(g.typesActorSpellsSelf)
    g.typesActorActiveSpellsSelf = blockMagicWrites(g.typesActorActiveSpellsSelf)
    for _, name in ipairs({'health', 'magicka', 'fatigue'}) do
        g.typesPlayerStatsSelf[name] = blockResourceWrites(g.typesPlayerStatsSelf[name])
    end
    -- Preserve need values/timers and interactions. These switches also avoid
    -- damage feedback, water equipment damage and bogus hygiene disease rolls.
    for key, value in pairs(cfg.runtimeOverrides) do g[key] = value end
    g.G_preventAddingAnyBuffs = true
end

return M
