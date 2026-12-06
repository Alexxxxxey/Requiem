-- Shared native clothing/slot classification; no item lists or equipment writes.
local types = require('openmw.types')
local cfg = require('scripts.Requiem.balance_config').combat.equipmentCompatibility
local M = {}
local slots, slotSet = {}, {}
for _, name in ipairs(cfg.robeArmorSlots) do
    local slot = assert(types.Actor.EQUIPMENT_SLOT[name], 'Unknown robe armor slot: '..name)
    assert(not slotSet[slot], 'Duplicate robe armor slot: '..name)
    slots[#slots + 1], slotSet[slot] = slot, true
end
local equipmentSlots = types.Actor.EQUIPMENT_SLOT
local robeConflicts = {equipmentSlots.Shirt, equipmentSlots.Pants, equipmentSlots.Skirt}
for _, slot in ipairs(slots) do robeConflicts[#robeConflicts + 1] = slot end

function M.robeConflictingSlots()
    return robeConflicts
end
function M.robeReplacesArmor()
    return cfg.robeReplacesArmor == true
end
function M.robeArmorSlots()
    return slots
end
function M.isRobeArmorSlot(slot)
    return M.robeReplacesArmor() and slotSet[slot] == true
end
function M.isRobe(item)
    if not item then return false end
    local ok, clothing = pcall(types.Clothing.objectIsInstance, item)
    if not ok or not clothing then return false end
    local read, record = pcall(types.Clothing.record, item)
    return read and record ~= nil and record.type == types.Clothing.TYPE.Robe
end
return M
