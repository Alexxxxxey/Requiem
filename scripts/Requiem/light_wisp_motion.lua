-- Shared world-space orbit and inertial follow for caster and illuminated targets.
local util = require('openmw.util')
local nearby = require('openmw.nearby')
local core = require('openmw.core')
local orb = require('scripts.Requiem.balance_config').magic.alteration.spells.requiem_alt_light.orb
local M = {}

local function followHead(state, head, space, dt)
    local step = state.head and head - state.head
    local trail
    if not step or space ~= state.space or step:length() > orb.teleportDistance then
        trail = util.vector3(0, 0, 0)
    else
        -- Integrate a first-order follower along the head's movement over
        -- this frame. At a steady speed the trailing distance is speed * time.
        local decay = math.exp(-dt / orb.followSeconds)
        trail = state.trail * decay + step * (orb.followSeconds * (1 - decay) / dt)
        local horizontal = math.sqrt(trail.x * trail.x + trail.y * trail.y)
        local scale = orb.maxTrail / math.max(orb.maxTrail, horizontal)
        trail = util.vector3(trail.x * scale, trail.y * scale,
            math.max(-orb.maxVerticalTrail, math.min(orb.maxVerticalTrail, trail.z)))
    end
    state.head, state.space, state.trail = head, space, trail
    return head - trail
end

function M.position(state, head, actor, dt)
    local cell = actor.cell
    -- World-space phase lets the wisp keep circling smoothly through turns.
    local time = core.getSimulationTime()
    local phase = 2 * math.pi * time / orb.orbitPeriod
    local bob = orb.bobHeight * math.sin(2 * math.pi * time / orb.bobPeriod)
    local offset = util.vector3(orb.orbitRadius * math.cos(phase),
        orb.orbitRadius * math.sin(phase), orb.aboveHead + bob)
    local space = cell.isExterior and (cell.worldSpaceId or '') or cell.id
    local position = followHead(state, head, space, dt) + offset
    local hit = nearby.castRay(head, position, {ignore=actor})
    if hit.hit then
        position = head + (position - head):normalize() * math.max(0, (hit.hitPos - head):length() - orb.surfaceGap)
    end
    return position
end

return M
