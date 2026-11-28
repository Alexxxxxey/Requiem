-- Upper bound, not a second native witness roll. OpenMW checks raw 3-D
-- distances around the player (not LoS/processing range) and adds the victim.
-- Unknown data must never authorize a supplemental fine.
local core = require('openmw.core')
local types = require('openmw.types')
local M = {}

local function assess(actors, player, victim)
    local radius = core.getGMST('fAlarmRadius')
    if not (radius > 0) then return true, true end
    local function mayReport(actor)
        if types.Actor.isDead(actor) then return false end
        local alarm = types.Actor.stats.ai.alarm(actor).base
        return not (alarm < 100) -- native reporter threshold
    end
    local victimMayReport = mayReport(victim)
    for _, actor in ipairs(actors) do
        if actor ~= player and actor ~= victim and types.NPC.objectIsInstance(actor)
            and (actor.position - player.position):length() <= radius and mayReport(actor) then
            return true, true
        end
    end
    return victimMayReport, false -- the dead victim cannot report murder
end

function M.assess(actors, player, victim)
    local ok, assault, murder = pcall(assess, actors, player, victim)
    if not ok then return true, true end
    return assault, murder
end
return M
