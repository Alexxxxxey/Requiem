-- Explicit spell-specific scaling; no global raw-skill modifier.
local balance = require('scripts.Requiem.balance_config')
local cfg = balance.jumpCharge
local M = {}
function M.multiplier(skill, empowered)
    local t = math.max(0, math.min(1, (skill-cfg.minSkill)/(cfg.maxSkill-cfg.minSkill)))
    local normal = cfg.minMultiplier + (cfg.maxMultiplier-cfg.minMultiplier)*t
    return empowered and 1+(normal-1)*cfg.empoweredBonusMultiplier or normal
end
-- Invert OpenMW Npc::getJump. Native Jump adds 64*magnitude before
-- encumbrance/run/fatigue, then gravity is added and the sum divided by 3.
-- Height scales with impulse squared. These are engine units, not custom physics.
function M.magnitude(heightMultiplier, nativeBase, nativeFactor)
    if nativeFactor <= 0 then return 0 end
    return (math.sqrt(heightMultiplier)-1)*(nativeBase*nativeFactor+balance.fallDamage.gravityUnits)/(64*nativeFactor)
end
-- OpenMW projects a moving jump's impulse onto each axis with 0.707.
function M.sprintMagnitude(speed, nativeBase, nativeFactor)
    if nativeFactor <= 0 then return 0 end
    local sprint = balance.movement.sprintJump
    local ordinaryImpulse = (nativeBase * nativeFactor + balance.fallDamage.gravityUnits) / 3
    local extraImpulse = math.max(0, speed / 0.707 - ordinaryImpulse) * sprint.extraSpeedShare
    local magnitude = 3 * extraImpulse / (64 * nativeFactor)
    local heightLimit = M.magnitude(sprint.maxHeightMultiplier, nativeBase, nativeFactor)
    -- Native effect changes are whole points. Round the gain, but round the ceiling down.
    return math.min(math.floor(magnitude + 0.5), math.floor(heightLimit))
end
return M
