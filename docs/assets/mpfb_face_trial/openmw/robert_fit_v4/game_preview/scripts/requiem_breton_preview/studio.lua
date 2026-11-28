local world = require('openmw.world')
local types = require('openmw.types')
local util = require('openmw.util')

local room = 'Breton V4 Portrait Studio'
local initialized = false
local retry = 0

return {engineHandlers = {onUpdate = function(dt)
    if initialized then return end
    retry = retry - dt
    if retry > 0 then return end
    retry = 0.25
    local player = world.players[1]
    if not player or not player.cell then return end
    local cell = world.getCellByName(room)
    local globals = world.mwscript.getGlobalVariables(player)
    globals.chargenstate = -1
    globals.gamehour = 13
    if player.cell.name ~= room or player.position.y < 180 then
        player:teleport(cell, util.vector3(0, 240, 4), {onGround = true})
        return
    end
    for _, actor in ipairs(cell:getAll(types.NPC)) do
        if actor.recordId == 'req_preview_breton_v4' then
            player:sendEvent('BretonV4Portrait', actor)
            initialized = true
            print('BRETON_V4_STUDIO_READY', actor.recordId)
            return
        end
    end
end}}
