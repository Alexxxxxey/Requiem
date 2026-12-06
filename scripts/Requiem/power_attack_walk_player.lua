---@omw-context player
-- Morrowind Requiem v0.84m sprint-eligibility Charge gate + visual-Recovery movement release.
-- Ordinary moving Power attacks keep WALK through Strike, stop at Recovery start,
-- then regain free locomotion when the native visual follow animation completes.
-- attack_tempo.lua owns commitment state; this onFrame script applies the final
-- latency-critical ActorControls after OpenMW has processed player input.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local I = require('openmw.interfaces')
local self = require('openmw.self')
local balance = require('scripts.Requiem.balance_config')

local cfg = ((balance.combat or {}).powerAttackMovement or {})
local lastSignature = nil

local function commitmentState()
    local tempo = I.RequiemAttackTempo
    if not tempo or type(tempo.getPowerMovementLockState) ~= 'function' then return nil end
    local ok, state = pcall(tempo.getPowerMovementLockState, true)
    if not ok or type(state) ~= 'table' then return nil end
    return state
end

local function enforceCommitment()
    local state = commitmentState()
    local controls = self.controls
    if not controls then return end

    local active = state and state.locked == true
    if active then
        local phase = tostring(state.phase or '?')
        local kind = tostring(state.kind or 'NONE')
        local charge = state.chargeActive == true

        if phase == 'FINAL_STOP' or phase == 'RECOVERY_STAND' then
            controls.movement = 0.0
            controls.sideMovement = 0.0
            controls.run = false
            controls.yawChange = 0.0
        elseif state.forwardLungeSpeed ~= nil then
            controls.movement = state.forwardLungeSpeed > 0 and 1 or 0
            controls.sideMovement = 0
            controls.run = false
            if cfg.lockYawDuringMovingCommitment ~= false then controls.yawChange = 0 end
        elseif state.runBurstActive == true then
            controls.movement = 1.0
            controls.sideMovement = 0.0
            controls.run = true
            if cfg.lockYawDuringMovingCommitment ~= false then controls.yawChange = 0.0 end
        elseif kind == 'STANDING' then
            controls.movement = 0.0
            controls.sideMovement = 0.0
            controls.run = false
        else
            -- v0.84m: no artificial one-step state machine. Keep captured WALK
            -- through charged hold and Strike. Recovery begins stationary, then
            -- state.locked becomes false when the visual follow finishes. Charge
            -- is the only case that intentionally preserves Run/Sprint.
            controls.movement = tonumber(state.fixedMovement) or 0.0
            controls.sideMovement = tonumber(state.fixedSideMovement) or 0.0
            controls.run = charge and cfg.chargeKeepsSprint ~= false or false
            if cfg.lockYawDuringMovingCommitment ~= false then
                controls.yawChange = 0.0
            end
        end

        local signature = string.format('%s/%s/%s/%.2f/%.2f', phase, kind, tostring(charge),
            tonumber(state.fixedMovement) or 0.0, tonumber(state.fixedSideMovement) or 0.0)
        if signature ~= lastSignature then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:PowerCommitment] APPLY | phase=%s kind=%s charge=%s | movement=%.3f side=%.3f run=%s yawLocked=%s',
                phase, kind, tostring(charge), tonumber(controls.movement) or 0.0,
                tonumber(controls.sideMovement) or 0.0, tostring(controls.run == true),
                tostring(kind ~= 'STANDING' and cfg.lockYawDuringMovingCommitment ~= false))) end
            lastSignature = signature
        end
    elseif lastSignature ~= nil then
        if requiemDebugEnabled() then print('[Requiem:PowerCommitment] RELEASE | free movement restored') end
        lastSignature = nil
    end
end

local function onLoad()
    lastSignature = nil
end

return {
    engineHandlers = {
        onFrame = function(_dt) enforceCommitment() end,
        onLoad = onLoad,
    },
}
