local world = require('openmw.world')
local core = require('openmw.core')
local types = require('openmw.types')
local fargoth = core.getFormId('Morrowind.esm', 0x01f7c4)

local function watch(data)
    local player = world.players[1]
    if not player or player ~= data.player then return end
    local stage = types.Player.quests(player)['ms_lookout'].stage
    if stage ~= 20 and stage ~= 21 then return end
    return world.mwscript.getGlobalScript('reqfgwatch', player)
end

return {eventHandlers={
    RequiemLookoutWait=function(data)
        local script = watch(data)
        if script then script.variables.waitmenu = data.waiting and 1 or 0 end
    end,
    RequiemLookoutWitness=function(data)
        local script = watch(data)
        if script and script.variables.atstump == 1 and script.variables.outing == 1
            and script.variables.deposited == 0 and data.actor == world.getObjectByFormId(fargoth) then
            script.variables.observed = 1
        end
    end,
}}
