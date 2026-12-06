local world = require('openmw.world')
local Actor = require('openmw.types').Actor
local vector3 = require('openmw.util').vector3
local scenario = require('scripts.rqperf.scenario')

local function setup(action)
    local player = world.players[1]
    if action == 'equip' then
        world.createObject('iron longsword'):moveInto(Actor.inventory(player))
    elseif action == 'foes' then
        for index = 1, 3 do
            local foe = world.createObject(scenario.record)
            local offset = player.rotation * vector3((index - 2) * 80, 220, 10)
            foe:teleport(player.cell, player.position + offset)
            local weapon = scenario.weapons[index]
            if weapon then
                local inventory = Actor.inventory(foe)
                if not inventory:find(weapon) then
                    world.createObject(weapon):moveInto(inventory)
                end
                foe:addScript('scripts/rqperf/foe.lua', {guard=index, weapon=weapon})
            else
                foe:addScript('scripts/rqperf/foe.lua')
                foe:sendEvent('StartAIPackage', {type='Combat', target=player})
            end
        end
    end
end

return {eventHandlers={RqPerf=setup}}
