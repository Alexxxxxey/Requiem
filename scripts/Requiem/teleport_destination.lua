-- Shared GLOBAL location representation and teleport operation.
local core=require('openmw.core')
local world=require('openmw.world')
local types=require('openmw.types')
local util=require('openmw.util')
local M={}
function M.name(cell)
    if cell.displayName and cell.displayName~='' then return cell.displayName end
    if cell.name and cell.name~='' then return cell.name end
    local region=cell.region and core.regions.records[cell.region]
    return region and region.name or ''
end
function M.capture(actor)
    local p=actor.position;local c=actor.cell
    if not c then return nil end
    return {cellId=c.id,x=p.x,y=p.y,z=p.z,yaw=actor.rotation:getYaw(),name=M.name(c),exterior=c.isExterior}
end
function M.allowed(player)
    return player and player:isValid() and types.Player.objectIsInstance(player)
        and not types.Actor.isDead(player) and types.Player.isTeleportingEnabled(player)
end
function M.move(actor,cell,position,rotation)
    -- Same engine operation used by Random/Aimed teleport; no custom movement.
    local ok,result=pcall(actor.teleport,actor,cell,position,rotation)
    if ok then
        pcall(actor.sendEvent,actor,'RequiemTeleportArrival',{cellId=cell.id,position=position})
    end
    return ok,result
end
function M.toPoint(player,point)
    if not M.allowed(player) then return false end
    local ok,cell=pcall(world.getCellById,point.cellId)
    if not ok or not cell then return false end
    return M.move(player,cell,util.vector3(point.x,point.y,point.z),util.transform.rotateZ(point.yaw))
end
return M
