-- Shared special-potion math. The existing potion-priority owner saves the
-- phase; native ActiveSpells owns the single refreshing euphoria marker.
local balance=require('scripts.Requiem.balance_config')
local cfg=balance.alchemyMvp.skooma
local M={}
M.bonusEffects={
    {key='movementSpeed',nameKey='PureMovementSpeedEffectName'},
    {key='attackSpeed',nameKey='PureAttackSpeedEffectName'},
    {key='handToHandDamage',nameKey='PureHandToHandEffectName'},
    {key='maxHealth',nameKey='PureMaxHealthEffectName'},
    {key='maxFatigue',nameKey='PureMaxFatigueEffectName'},
}
local function scale(value)return value and value>0 and value or 1 end
function M.start(game,sim,remaining)
    return {phase='euphoria',remaining=remaining or cfg.euphoriaSeconds,game=game,sim=sim}
end
function M.withdraw(game,sim)
    return {phase='lethargy',remaining=cfg.lethargySeconds,game=game,sim=sim}
end
function M.project(state,game,sim,timeScale)
    if not state then return end
    local ratio=scale(timeScale)
    local passedGame=math.max(0,game-state.game)
    local passedSim=math.max(0,sim-state.sim)
    local phase,remaining=state.phase,state.remaining
    -- Both phases use ordinary effect seconds. Pauses freeze simulation time;
    -- native Wait/Rest advances it by skipped game time / current time scale.
    local passed=passedSim+math.max(0,passedGame-passedSim*ratio)/ratio
    remaining=remaining-passed
    if phase=='euphoria' then
        if remaining<=0 then phase='lethargy';remaining=cfg.lethargySeconds+remaining end
    end
    if remaining<=0 then return end
    return {phase=phase,remaining=remaining,game=game,sim=sim}
end
function M.penalty(state,khajiit)
    if not state or state.phase~='lethargy' then return 0 end
    return khajiit and cfg.khajiitPenaltyPercent or cfg.lethargyPenaltyPercent
end
function M.transitions(state)
    if not state or state.phase=='none' then return {} end
    if state.phase=='euphoria' then
        return {{at=state.remaining,lethargy=true},
            {at=state.remaining+cfg.lethargySeconds,lethargy=false}}
    end
    return {{at=state.remaining,lethargy=false}}
end
function M.resourcePenalty(owner,context)
    if context and context.skoomaPenaltyPercent~=nil then return context.skoomaPenaltyPercent end
    local state=owner and owner.getSkoomaState and owner.getSkoomaState()
    return state and state.penaltyPercent or 0
end
function M.descriptionParams()
    local p={duration=cfg.euphoriaSeconds/60,lethargyMinutes=cfg.lethargySeconds/60}
    for key,value in pairs(cfg.bonuses)do p[key]=value end
    return p
end
return M
