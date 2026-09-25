---@omw-context global
-- Morrowind Requiem v0.85
-- Cross-object bridge for player melee offensive perk state.
-- OpenMW local interfaces are object-local, so victim-side Combat scripts must
-- receive the player's resolved values through events instead of I.RequiemPerks.

local world = require('openmw.world')

local cached = nil

local function sendTo(actor)
    if not cached or not actor then return end
    pcall(function() actor:sendEvent('RequiemPlayerMeleeOffenseSnapshot', cached) end)
end

local function broadcast()
    if not cached then return end
    for _, actor in ipairs(world.activeActors or {}) do sendTo(actor) end
end

return {
    eventHandlers = {
        RequiemPlayerMeleeOffenseUpdate = function(data)
            if type(data) ~= 'table' or tonumber(data.version) ~= 1 then return end
            cached = data
            broadcast()
        end,
        RequiemPlayerMeleeOffenseRequest = function(data)
            if type(data) ~= 'table' then return end
            sendTo(data.actor)
        end,
    },
}
