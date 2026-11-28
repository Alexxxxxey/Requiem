local anim = require('openmw.animation')
local self = require('openmw.self')
local types = require('openmw.types')
local clothing = require('scripts.Requiem.clothing_categories')

local variants = {
    requiemsprintforward = 'requiemsprintforwarddress',
    requiemcrouchforward = 'requiemcrouchforwarddress',
}

return function(group)
    local variant = variants[group]
    if variant then
        local worn = types.Actor.getEquipment(self, types.Actor.EQUIPMENT_SLOT.Skirt)
        if worn and clothing[worn.recordId] == 'Dress' and not types.NPC.record(self).isMale
            and anim.hasGroup(self, variant) then
            return variant
        end
    end
    return group
end
