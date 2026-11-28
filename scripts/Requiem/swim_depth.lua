-- Feet-to-waterline distance at OpenMW's swimming threshold for a player rig.
-- Navigation bounds differ from the rendered rig height used by isSwimming.
local core = require('openmw.core')
local NPC = require('openmw.types').NPC
local rigHeight = require('scripts.Requiem.balance_config').movement.swimRigHeight
local swimHeightScale = core.getGMST('fSwimHeightScale')

return function(actor)
    local record = NPC.record(actor)
    local race = NPC.races.records[record.race]
    return rigHeight * actor.scale * race.height[record.isMale and 'male' or 'female'] * swimHeightScale
end
