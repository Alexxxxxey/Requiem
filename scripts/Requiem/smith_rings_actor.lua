-- Worn geometry for the plain smith's rings. Both slots remain ordinary CLOT rings.
local self = require('openmw.self')
local types = require('openmw.types')
local anim = require('openmw.animation')
local camera = types.Player.objectIsInstance(self) and require('openmw.camera')
local Actor = types.Actor
local slot = Actor.EQUIPMENT_SLOT
local metals = {copper=true, iron=true, silver=true, steel=true, gold=true, ebony=true}
local hands = {
    {ring=slot.LeftRing, glove=slot.LeftGauntlet, bone='Bip01 L Finger1', side='l', id='RqSmithRingLeft'},
    {ring=slot.RightRing, glove=slot.RightGauntlet, bone='Bip01 R Finger1', side='r', id='RqSmithRingRight'},
}
local remaining = 0
local lastCell

local function clear()
    for _, hand in ipairs(hands) do
        anim.removeVfx(self, hand.id)
        hand.shown = nil
    end
    remaining = 0
    lastCell = nil
end

local function update(dt)
    remaining = remaining - dt
    if remaining > 0 then return end
    remaining = .20
    local cell = self.cell
    local view = camera and camera.getMode() == camera.MODE.FirstPerson and 'fp' or 'tp'
    for _, hand in ipairs(hands) do
        local ring = Actor.getEquipment(self, hand.ring)
        local metal = ring and ring.recordId:match('^rq_ring_plain_([a-z]+)$')
        local model
        if metals[metal] and not Actor.getEquipment(self, hand.glove) then
            model = 'meshes/Requiem/smith_rings/' .. metal .. '_' .. view .. '_' .. hand.side .. '.nif'
        end
        if hand.shown and (model ~= hand.shown or cell ~= lastCell) then
            anim.removeVfx(self, hand.id)
            hand.shown = nil
        end
        if model and not hand.shown and anim.hasBone(self, hand.bone) then
            anim.addVfx(self, model, {boneName=hand.bone, vfxId=hand.id, loop=true, useAmbientLight=false})
            hand.shown = model
        end
    end
    lastCell = cell
end

return {
    engineHandlers = {onInit=clear, onLoad=clear, onInactive=clear, onUpdate=update},
    eventHandlers = {UiModeChanged=function() remaining=0 end},
}
