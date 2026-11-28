-- Shared concentration arithmetic. No input, resource or flight-physics ownership.
local profiles = require('scripts.Requiem.spell_cast_profiles')
local M = {}
function M.definition(id)
    local profile = profiles.get(id)
    return profile and profile.type == 'channel' and profile.channel or nil
end
function M.speedMultiplier(movement, skill)
    local t = math.max(0, math.min(1, (skill - movement.minSkill) / (movement.maxSkill - movement.minSkill)))
    return movement.minMultiplier + (movement.maxMultiplier - movement.minMultiplier) * t
end
-- Split a frame crossing the grace boundary instead of charging its entire dt
-- at either rate. Combat entered before starting a channel gets no fresh grace.
function M.upkeepWindow(state, combat, dt, graceSeconds)
    local transition
    if combat ~= state.combat then
        state.combat = combat
        state.grace = combat and graceSeconds or 0
        transition = combat and (graceSeconds > 0 and 'COMBAT_ENTER' or 'COMBAT_DRAIN') or 'COMBAT_EXIT'
    end
    if not combat then return dt, 0, transition end
    local cheap = math.min(state.grace, dt)
    state.grace = math.max(0, state.grace - dt)
    if cheap > 0 and state.grace == 0 then transition = 'COMBAT_DRAIN' end
    return cheap, dt - cheap, transition
end
-- Depth of the actor origin (feet), in world units. This is intentionally
-- not an oxygen/head-submersion predicate: shallow casting is allowed.
function M.waterDepth(feetZ, waterLevel)
    return math.max(0, waterLevel - feetZ)
end

-- Inverse of OpenMW NPC native Levitate speed. The existing movement adapter
-- owns Speed; this only chooses its target, preserving native flight controls.
function M.flightAttribute(targetSpeed, minFly, maxFly, encumbranceFactor, levitateMagnitude)
    if maxFly <= minFly or encumbranceFactor <= 0 then return 0 end
    return math.max(0, (targetSpeed / encumbranceFactor - minFly) * 100 / (maxFly - minFly) - levitateMagnitude)
end
return M
