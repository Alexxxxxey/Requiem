---@omw-context global
local world=require('openmw.world')
local types=require('openmw.types')
local rules=require('scripts.Requiem.property_rest_rules')
local catalog=require('scripts.Requiem.property_catalog')
local balance=require('scripts.Requiem.balance_config')
local cfg=balance.propertyRest

return {eventHandlers={RequiemPropertyRestCheck=function(data)
    local player=world.players[1]
    if not player or data.player~=player then return end
    if not player.cell or data.cellId~=player.cell.id then
        player:sendEvent('RequiemPropertyRestResult',{
            token=data.token,allowed=false,reason='PropertyRestUnavailable'})
        return
    end
    local allowed,reason=rules.allowed(player,data.target,catalog.lookup(player.cell.id),cfg,
        types.Player.quests(player),world.mwscript.getGlobalVariables(player),balance.propertyWatch.permittedCells)
    player:sendEvent('RequiemPropertyRestResult',{token=data.token,allowed=allowed,reason=reason})
end}}
