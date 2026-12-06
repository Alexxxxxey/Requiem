local outfit = require('scripts.gala_fit.outfit')
local self = require('openmw.self')
local Actor = require('openmw.types').Actor
local anim = require('openmw.animation')
local slots = Actor.EQUIPMENT_SLOT
local last
local function pose(view)
    self:enableAI(false)
    local equipment = {[slots.Boots]=outfit.shoes}
    if view == 4 or view == 7 then equipment[slots.Skirt] = 'req_hlaalu_town_skirt' end
    if view == 5 then equipment[slots.Pants] = 'req_erab_work_pants' end
    Actor.setEquipment(self, equipment)
    if last then anim.cancel(self, last) end
    last = ({[5]='walkforward', [7]='requiemchair35'})[view] or 'idle'
    if not anim.hasGroup(self, last) then last = 'idle' end
    anim.playBlended(self, last, {priority=100, loops=10000, speed=view == 5 and .5 or 0, startPoint=view == 7 and .55 or .28})
end
return {eventHandlers={GalaPose=pose}}
