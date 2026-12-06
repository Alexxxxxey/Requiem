local outfit = require('scripts.gala_fit.outfit')
local world = require('openmw.world')
local types = require('openmw.types')
local util = require('openmw.util')
local actor
local function start()
    if actor then return end
    local player = world.players[1]
    if not player or not player.cell then return end
    local room = world.getCellByName('Breton V4 Portrait Studio')
    if player.cell ~= room or player.position.y < 180 then
        player:teleport(room, util.vector3(340, 240, 4), {onGround=true})
        return
    end
    for _, npc in ipairs(room:getAll(types.NPC)) do
        if npc.recordId == 'req_preview_breton_v4' then
            actor = npc
            local inv = types.Actor.inventory(actor)
            for _, id in ipairs({outfit.shoes, 'req_hlaalu_town_skirt', 'req_erab_work_pants'}) do
                world.createObject(id):moveInto(inv)
            end
            world.mwscript.getGlobalVariables(player).chargenstate = -1
            actor:sendEvent('GalaPose', 1)
            player:sendEvent('GalaActor', actor)
            break
        end
    end
end
return {engineHandlers={onUpdate=start}, eventHandlers={GalaPose=function(view)
    if actor then actor:sendEvent('GalaPose', view) end
end}}
