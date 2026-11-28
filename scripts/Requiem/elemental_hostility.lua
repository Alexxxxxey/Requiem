-- Player area spells use the canonical observer state; actor-owned auras use
-- that actor's Combat targets. Proximity never promotes a neutral to an enemy.
local I=require('openmw.interfaces')
local M={}
local function isPlayer(source)
    if source==nil then return true end
    local types=require('openmw.types')
    return types.Player.objectIsInstance(source)
end
function M.snapshot(source)
    if isPlayer(source) then return nil end
    local result={}
    if I.AI and type(I.AI.getTargets)=='function' then
        local ok,targets=pcall(I.AI.getTargets,'Combat')
        for _,actor in pairs(ok and targets or {}) do
            if actor and actor:isValid() then result[tostring(actor.id)]=true end
        end
    end
    return result
end
function M.isHostile(actor,source,targets)
    if not isPlayer(source) then
        return (targets or M.snapshot(source))[tostring(actor.id)]==true
    end
    local threat=I.RequiemThreat
    if not threat or type(threat.getObserverState)~='function' then return false end
    local observed=threat.getObserverState(actor)
    return observed and (observed.state=='SEARCHING' or observed.state=='COMBAT'
        or observed.engineCombat==true) or false
end
return M
