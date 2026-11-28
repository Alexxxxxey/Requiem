-- Pure OpenMW 0.51 autocalc formula for original CastOnStrike charge units.
-- LOAD and runtime quotes share this calculation; it owns no record/state.
local M={}
function M.values(enchant,effectRecords,targetRange,getGMST)
    if not enchant.isAutocalc then return enchant.cost,enchant.charge end
    local cost=0
    for _,row in ipairs(enchant.effects)do
        local effect=assert(effectRecords[row.id],'Missing native effect: '..tostring(row.id))
        local magnitude=effect.hasMagnitude and (row.magnitudeMin+row.magnitudeMax)*0.5 or 1
        local duration=effect.hasDuration and row.duration or 1
        if not effect.isAppliedOnce then duration=math.max(1,duration)end
        local part=(magnitude*duration*0.1+row.area*0.05)*effect.baseCost*getGMST('fEffectCostMult')
        cost=cost+math.max(0,part)*(row.range==targetRange and 1.5 or 1)
    end
    return cost,math.floor(cost+0.5)*getGMST('iMagicItemChargeStrike')
end
return M
