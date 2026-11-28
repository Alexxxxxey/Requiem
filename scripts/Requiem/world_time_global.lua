---@omw-context global
local world = require('openmw.world')
local balance = require('scripts.Requiem.balance_config')

return {
    engineHandlers = {
        onPlayerAdded = function()
            world.setGameTimeScale(balance.gameTimeScale)
        end,
    },
}
