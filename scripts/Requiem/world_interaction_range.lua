-- One native activation limit for world cards and their owned actions.
-- Camera/ray geometry lives in world_focus; GLOBAL consumers use the same
-- limit plus the origin separation admitted by a fresh PLAYER surface ray.
local core=require('openmw.core')
local cfg=require('scripts.Requiem.balance_config').contextActions
local M={}
function M.limit()
    return math.max(1,tonumber(core.getGMST('iMaxActivateDist')) or cfg.activationDistanceFallback)
end
function M.originsInRange(actor,object,admittedReach)
    local admitted=type(admittedReach)=='number' and admittedReach<math.huge and admittedReach or 0
    return (actor.position-object.position):length()<=math.max(M.limit(),admitted)
end
return M
