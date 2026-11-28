-- Supported Lua consequences shared with the scoped ranged-crime supplement.
local types=require('openmw.types')
local M={}
function M.addBounty(player,amount)
    local bounty=types.Player.getCrimeLevel(player)
    types.Player.setCrimeLevel(player,math.max(0,bounty+amount))
    return bounty+amount
end
function M.pursue(player)
    local I=require('openmw.interfaces')
    if types.Player.getCrimeLevel(player)<=0 then return false end
    I.AI.startPackage{type='Pursue',target=player,cancelOther=false}
    return true
end
return M
