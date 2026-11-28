-- Shared rank-based duration arithmetic for LOAD and runtime contexts.
local M = {}
function M.skillStep(value)
    return math.max(0, math.min(100, math.floor((tonumber(value) or 0) + 0.00001)))
end
function M.multiplier(skill, percentPerSkill)
    return 1 + M.skillStep(skill) * math.max(0, tonumber(percentPerSkill) or 0) / 100
end
function M.duration(base, skill, percentPerSkill)
    return math.max(1, math.floor(math.max(0.1, tonumber(base) or 1) * M.multiplier(skill, percentPerSkill) + 0.5))
end
return M
