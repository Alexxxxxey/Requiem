-- Worn smith jewelry uses the native equipment slots.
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
local amuletId = 'RqSmithAmulet'
local pendants = {rq_amulet_copper_crescent='crescent'}
local amuletBone = 'Bip01 Spine2'
local garmentSlots = {slot.Robe, slot.Skirt, slot.Shirt}
local garmentFits = {
    req_ahem_robert_wrap=true, req_ahem_robert_linen=true, req_erab_work_shirt=true,
    req_ash_wise_robe=true, req_mab_seer_robe=true, req_zainab_linen_shirt=true,
    req_zainab_wrap_tunic=true, req_ursh_wrap_tunic=true, req_mab_wrap_tunic=true,
    req_graz_road_tunic=true, req_ash_road_coat=true, req_coast_road_tunic=true,
    req_tel_n3_gown=true,
}
local shownAmulet

local function sourceId(item)
    local id = item and item.recordId
    if id and id:sub(1,10) == 'generated:' then
        return require('scripts.Requiem.enchanting_item_overrides').sourceRecordId(item)
    end
    return id
end

local function clothingFit()
    if types.NPC.record(self).isMale then return 'bare_m' end
    for _, garmentSlot in ipairs(garmentSlots) do
        local id = sourceId(Actor.getEquipment(self, garmentSlot))
        if garmentFits[id] then return id end
    end
    return 'bare_f'
end

local function wornAmuletModel(view)
    if view == 'fp' then return end
    local pendant = pendants[sourceId(Actor.getEquipment(self, slot.Amulet))]
    if pendant and not Actor.getEquipment(self, slot.Cuirass) then
        return 'meshes/Requiem/smith_amulets/' .. pendant .. '/' .. clothingFit() .. '.nif'
    end
end

local remaining = 0
local lastCell

local function clear()
    anim.removeVfx(self, amuletId)
    shownAmulet = nil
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
    local model = wornAmuletModel(view)
    if shownAmulet and (model ~= shownAmulet or cell ~= lastCell) then
        anim.removeVfx(self, amuletId)
        shownAmulet = nil
    end
    if model and not shownAmulet and anim.hasBone(self, amuletBone) then
        anim.addVfx(self, model,
            {boneName=amuletBone, vfxId=amuletId, loop=true, useAmbientLight=false})
        shownAmulet = model
    end
    lastCell = cell
end

return {
    engineHandlers = {onInit=clear, onLoad=clear, onInactive=clear, onUpdate=update},
    eventHandlers = {UiModeChanged=function() remaining=0 end},
}
