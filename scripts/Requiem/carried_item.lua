-- Shared player inventory visibility, categories and names for browsing.
local types = require('openmw.types')
local self = require('openmw.self')
local I = require('openmw.interfaces')
local ingredient = require('scripts.Requiem.ingredient_database')
local consumable = require('scripts.Requiem.consumable_database')
local M = {}

function M.visible(item)
    if not item or not item:isValid() or item.parentContainer ~= self.object or item.count < 1
        or item.recordId=='werewolfrobe' or not types.Item.isCarriable(item) then return false end
    local normalizer = I.RequiemPotionNormalization
    return not (normalizer and normalizer.isPendingItem(item))
end

function M.category(item)
    if types.Weapon.objectIsInstance(item) then return 'weapons' end
    if types.Armor.objectIsInstance(item) or types.Clothing.objectIsInstance(item) then return 'apparel' end
    if consumable.isBeverage(item.recordId) then return 'food' end
    if types.Potion.objectIsInstance(item) then return 'potions' end
    if types.Ingredient.objectIsInstance(item) then
        if ingredient.isFood(item.recordId) then return 'food' end
        if not ingredient.isNonAlchemy(item.recordId) then return 'ingredients' end
    end
    if types.Book.objectIsInstance(item) then return 'books' end
    return 'other'
end

function M.name(item, record)
    local presentation = I.RequiemInventoryPresentation
    return presentation and presentation.getTemperedName and presentation.getTemperedName(item)
        or record.name or item.recordId
end

return M
