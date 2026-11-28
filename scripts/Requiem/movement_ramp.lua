-- Sprint direction and acceleration for the movement owner's PLAYER Speed adapter.
-- No controls, stat writes, resource payment, callbacks or persistent owner.
local M = {}
local function clamp(v) return math.max(0, math.min(1, v)) end
local function smooth(v) return v*v*(3-2*v) end

function M.allowsForwardSprint(controls, threshold, readRange)
    if not controls or (controls.movement or 0) <= threshold
        or math.abs(controls.sideMovement or 0) > threshold then return false end
    -- The 360° camera can rotate a held strafe into actor-local forward.
    -- Use the resolved actions as a veto so native auto-move still works.
    if readRange then
        return readRange('MoveBackward') <= threshold
            and math.abs(readRange('MoveRight') - readRange('MoveLeft')) <= threshold
    end
    return true
end

function M.step(state, input, dt, cfg)
    if not cfg.enabled or not input.eligible then return nil, input.targetRatio end
    state = state or {run=0, sprint=0}
    dt = math.max(0, dt)
    if input.grounded then
        local runTime = math.max(0, cfg.runSeconds)
        local remainingRun = (1-state.run)*runTime
        state.run = runTime == 0 and 1 or clamp(state.run+dt/runTime)
        if input.sprinting then
            local sprintDt = math.max(0, dt-remainingRun)
            state.sprint = cfg.sprintSeconds == 0 and 1 or
                clamp(state.sprint+sprintDt/cfg.sprintSeconds)
        elseif input.allowSprintTail then
            state.sprint = cfg.sprintBrakeSeconds == 0 and 0 or
                clamp(state.sprint-dt/cfg.sprintBrakeSeconds)
        else
            state.sprint = 0
        end
    elseif not input.sprinting and not input.allowSprintTail then
        state.sprint = 0
    end
    local runRatio = input.runRatio
    local sprintRatio = math.max(runRatio, input.sprintRatio)
    local ratio = 1+(runRatio-1)*smooth(state.run)
        +(sprintRatio-runRatio)*smooth(state.sprint)
    return state, math.min(ratio, (input.sprinting or input.allowSprintTail) and sprintRatio or runRatio)
end

return M
