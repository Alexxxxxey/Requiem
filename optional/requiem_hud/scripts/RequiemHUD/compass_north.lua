---@omw-context global
local world=require('openmw.world')
local types=require('openmw.types')
local util=require('openmw.util')

-- Interior maps can define a rotated north. Cell contents are GLOBAL-only.
return {eventHandlers={RequiemHUDCompassNorth=function(data)
    local player=world.players[1]
    local cell=player and player.cell
    if not cell or cell.isExterior or cell.id~=data.cell then return end
    local north=0
    for _,object in ipairs(cell:getAll(types.Static)) do
        if object.recordId=='northmarker' then
            local direction=object.rotation:apply(util.vector3(0,1,0))
            north=math.atan2(direction.x,direction.y)
            break
        end
    end
    player:sendEvent('RequiemHUDCompassBearing',{cell=cell.id,north=north})
end}}
