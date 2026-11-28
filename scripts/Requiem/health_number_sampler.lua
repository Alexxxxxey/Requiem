-- Actual Health deltas for the temporary floating-number HUD. One sampler is
-- shared by player and non-player actors; neither hit requests nor heal requests
-- are assumed to equal the final change to current Health.
local M={}

function M.new(cfg,publish)
    local previousHealth,previousMaximum
    local pending={damage=0,heal=0}
    local age={damage=0,heal=0}

    local function reset(health,maximum)
        previousHealth,previousMaximum=tonumber(health),tonumber(maximum)
        pending.damage,pending.heal=0,0
        age.damage,age.heal=0,0
    end

    local function update(health,maximum,dt,force)
        health,maximum=tonumber(health),tonumber(maximum)
        if not health or not maximum then return end
        if previousHealth and previousMaximum
            and math.abs(maximum-previousMaximum)<0.001 then
            local change=health-previousHealth
            if change<0 then pending.damage=pending.damage-change
            elseif change>0 then pending.heal=pending.heal+change end
        end
        previousHealth,previousMaximum=health,maximum

        local elapsed=math.max(0,tonumber(dt) or 0)
        for _,kind in ipairs({'damage','heal'}) do
            if pending[kind]>0 then
                age[kind]=age[kind]+elapsed
                if age[kind]>=cfg.aggregateSeconds or force then
                    local minimum=kind=='heal' and cfg.minHealthGain or cfg.minHealthLoss
                    if pending[kind]>=(tonumber(minimum) or 0) then
                        publish(kind,pending[kind])
                        pending[kind],age[kind]=0,0
                    elseif force then
                        pending[kind],age[kind]=0,0
                    end
                end
            end
        end
    end

    return {reset=reset,update=update}
end

return M
