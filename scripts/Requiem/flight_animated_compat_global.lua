---@omw-context global
-- Detect an actually attached Flight Animated script, not merely installed assets
-- or stale settings. No changes to the third-party script or its assets.
local types = require('openmw.types')
return {
    eventHandlers = {
        RequiemFlightAnimatedProbe = function(data)
            local actor = data and data.actor
            if not actor or not actor:isValid() or not types.Player.objectIsInstance(actor) then return end
            actor:sendEvent('RequiemFlightAnimatedPresence', {
                present = actor:hasScript('scripts/Flight/player.lua'),
            })
        end,
    },
}
