-- Pure rules for the three Destruction elemental branches. Caster-owned
-- profile is passed with an owned hit, so victim resolution never guesses
-- whether its attacker is the player.
local cfg = require('scripts.Requiem.balance_config').destructionPerks
local M = {}

local branch = {
    fire = {base='pyromancy', advanced='cremation', mastery='fire_mastery'},
    frost = {base='cryomancy', advanced='deep_freeze', mastery='frost_mastery'},
    shock = {base='electromancy', advanced='electrostatic_discharge', mastery='lightning_mastery'},
}
local low = {novice=true, apprentice=true}
local high = {adept=true, expert=true, master=true}

function M.profile(element, baseSkill, hasPerk)
    local b = branch[element]
    if not b then return nil end
    local function owned(key)
        return type(hasPerk)=='function' and hasPerk('requiem.destruction.'..key)==true
    end
    local skill = math.max(0, math.min(100, tonumber(baseSkill) or 0))
    return {element=element, base=owned(b.base), advanced=owned(b.advanced),
        mastery=owned(b.mastery), baseSkill=skill}
end

function M.powerMultiplier(profile)
    if type(profile)~='table' or not profile.base then return 1 end
    local percent=profile.baseSkill*cfg.elementalPowerPerBaseSkillPercent
    if profile.mastery then percent=percent+cfg.mastery.extraPowerPercent end
    return 1+percent/100
end

-- Equipment augments Fire spell Health damage, not the spell's secondary
-- resources, physical fragments, durations or control eligibility. The caster
-- snapshots this value on the same profile already transported with the hit.
function M.healthPowerMultiplier(profile)
    local multiplier=M.powerMultiplier(profile)
    if type(profile)=='table' and profile.element=='fire' then
        multiplier=multiplier*(1+math.max(0,tonumber(profile.fireSpellDamagePercent) or 0)/100)
    end
    return multiplier
end

function M.costMultiplier(profile)
    return type(profile)=='table' and profile.mastery
        and (1-cfg.mastery.costReductionPercent/100) or 1
end

function M.controlUnlocked(profile, rank)
    return type(profile)=='table' and
        ((low[rank] and profile.base) or (high[rank] and profile.advanced))==true
end

function M.threshold(element, rank)
    local control=cfg[element=='frost' and 'freeze' or element]
    return control and control.resistanceThreshold[rank]
end

function M.controlEligible(profile, rank, rawOrdinaryResistance)
    if not M.controlUnlocked(profile,rank) then return false end
    local threshold=M.threshold(profile.element,rank)
    return threshold ~= nil and (tonumber(rawOrdinaryResistance) or 0)<threshold
end

return M
