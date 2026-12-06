---@omw-context global
local types = require('openmw.types')
local activation = require('openmw.interfaces').Activation
local stations = {
    rqcity_guild_enchanting_table = true,
    rqcl_enchant_side_table = true,
    rqcl_enchant_redoran_table = true,
    rqcl_enchant_common_table = true,
    rqcl_seleth_enchant_mat = true,
    rqcl_seleth_enchant_table = true,
}

activation.addHandlerForType(types.Activator, function(station, actor)
    if actor.type ~= types.Player or not stations[station.recordId] then return end
    actor:sendEvent('RequiemEnchantingOpenMenu', {source='enchanting-table'})
    return false
end)
