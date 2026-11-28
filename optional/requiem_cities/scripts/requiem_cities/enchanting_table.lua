---@omw-context global
local types = require('openmw.types')
local activation = require('openmw.interfaces').Activation

activation.addHandlerForType(types.Activator, function(station, actor)
    if station.recordId ~= 'rqcity_guild_enchanting_table' or actor.type ~= types.Player then return end
    actor:sendEvent('RequiemEnchantingOpenMenu', {source='guild-enchanting-table'})
    return false
end)
