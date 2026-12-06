-- Shared physical equipment qualification for both Mage Armor specializations.
local clothingCategories = require('scripts.Requiem.clothing_categories')
local types = require('openmw.types')
local M = {}
local slots = types.Actor.EQUIPMENT_SLOT
M.slots = {
    {slot=slots.Cuirass,weight=.30}, {slot=slots.CarriedLeft,weight=.10},
    {slot=slots.Helmet,weight=.10}, {slot=slots.Greaves,weight=.10},
    {slot=slots.Boots,weight=.10}, {slot=slots.LeftPauldron,weight=.10},
    {slot=slots.RightPauldron,weight=.10}, {slot=slots.LeftGauntlet,weight=.05},
    {slot=slots.RightGauntlet,weight=.05},
}
function M.armored(actor, equipment)
    if not equipment then
        local ok, value = pcall(types.Actor.getEquipment, actor)
        if not ok then return true end -- cannot prove unarmored
        equipment = value
    end
    if type(equipment) ~= 'table' then return true end
    for _, entry in ipairs(M.slots) do
        local item = equipment[entry.slot]
        if item then
            local ok, armor = pcall(clothingCategories.isArmor, item)
            if ok and armor then return true end
        end
    end
    return false
end
function M.raw(actor, effectMagnitude)
    -- Ordinary armor alone qualifies for Improved Mage Armor / Spell Armor.
    -- Scroll protection is a separate fixed source, never a perk prerequisite.
    return math.max(effectMagnitude(actor, 'mageArmor1'), effectMagnitude(actor, 'mageArmor2'),
        effectMagnitude(actor, 'mageArmor3'))
end
function M.fixedRaw(actor, effectMagnitude, effectSourceMagnitudes)
    if type(effectSourceMagnitudes) == 'function' then
        -- Family replacement prevents overlap. Also avoid adding two restored
        -- fixed barriers during the engine's queued remove/add update.
        local maximum = 0
        for _, value in ipairs(effectSourceMagnitudes(actor, 'mageArmorScroll')) do
            maximum = math.max(maximum, tonumber(value) or 0)
        end
        return maximum
    end
    return effectMagnitude(actor, 'mageArmorScroll')
end
return M
