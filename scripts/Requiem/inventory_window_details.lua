-- Read the same item, skill and charge owners as the crafting/equipment views.
local clothingCategories = require('scripts.Requiem.clothing_categories')
local core = require('openmw.core')
local types = require('openmw.types')
local self = require('openmw.self')
local I = require('openmw.interfaces')
local picker = require('scripts.Requiem.item_picker_ui')
local effects = require('scripts.Requiem.inventory_enchantment_presentation')
local scrolls = require('scripts.Requiem.channel_scroll_rules')
local activeItems = require('scripts.Requiem.channel_item_profiles')
local staffProfiles = require('scripts.Requiem.staff_profiles')
local L = core.l10n('Requiem')
local T = core.l10n('RequiemInventory')

local function value(number)
    return (string.format('%.2f', number):gsub('%.?0+$', ''))
end

local function enchantmentLines(item, record, lines)
    local scroll = scrolls.byRecord(item.recordId)
    if scroll then
        lines[#lines + 1] = L(scroll.descriptionKey, scrolls.descriptionParams(scroll))
        local summons = I.RequiemConjuration
        if summons and summons.getDurationPreview then
            local preview = summons.getDurationPreview(scroll.spellId, {kind='scroll', recordId=scroll.recordId})
            if preview then lines[#lines + 1] = L('MagicWindowSummonDurationLabel') .. ': '
                .. L('MagicWindowSecondsShort', {seconds=math.floor(preview.normalDuration + 0.5)}) end
        end
        return
    end
    if not record.enchant or record.enchant == '' then return end
    local profile = activeItems.forItem(item)
    if profile then
        local params = activeItems.descriptionParams(profile, item)
        if params then
            lines[#lines + 1] = L(profile.descriptionKey, params)
        end
        return
    end
    local enchant = core.magic.enchantments.records[record.enchant]
    if not enchant then return end
    local staff = staffProfiles.forItem(item)
    if staff then
        local text = require('scripts.Requiem.staff_inventory_description').description(staff, L)
        lines[#lines + 1] = text or L(staff.descriptionKey, staffProfiles.descriptionParams(staff))
    end
    local context, showEffects = {}, staff == nil
    if types.Weapon.objectIsInstance(item) then
        local bows = require('scripts.Requiem.bow_enchantments')
        local _, strike, melee = bows.meleeProfile(item)
        if not strike then _, strike = bows.source(item) end
        for _, line in ipairs(I.RequiemWeaponDetails.inventoryWeaponLines(item,staff,strike,melee)) do
            lines[#lines+1] = line
        end
        if strike then
            enchant = strike
            context.onHit = true
            showEffects = not (melee and melee.descriptionKey)
            lines[#lines + 1] = L('WeaponStrikeTrigger')
        end
        if melee and melee.passive then
            local passive = melee.passive
            local text = effects.effectText({id=passive.effectId, range=core.magic.RANGE.Self,
                magnitudeMin=passive.magnitude, magnitudeMax=passive.magnitude, area=0, duration=0}, true)
            if text then lines[#lines+1] = text end
        end
    end
    for _, effect in ipairs(showEffects and enchant.effects or {}) do
        local text = effects.effectText(effect, enchant.type == core.magic.ENCHANTMENT_TYPE.ConstantEffect, context)
        if text then lines[#lines + 1] = text end
    end
    for _, extra in ipairs(require('scripts.Requiem.item_passive_summaries').extras(record.enchant)) do
        lines[#lines + 1] = L(extra.nameKey)
    end
end

local function describe(item, category)
    local record = item.type.record(item)
    local spec = picker.itemTooltipSpec(item, {weaponSummary=types.Weapon.objectIsInstance(item)})
    local lines = {}
    if spec.subtitle then lines[#lines + 1] = spec.subtitle end
    local carried = item.parentContainer == self.object
    local total = carried and I.RequiemTheft and I.RequiemTheft.getStolenCount(item.recordId) or 0
    if total > 0 then lines[#lines+1] = T('StolenCount', {count=total}) end
    local effectiveWeight
    if carried and clothingCategories.isArmor(item) and types.Actor.hasEquipped(self, item) then
        local armor = require('scripts.Requiem.armor_weight').getItemBreakdown(self, item, false)
        effectiveWeight = armor.effectiveWeight
    end
    local weightLabel = L('requiemWeight')
    for _, row in ipairs(spec.rows or {}) do
        local text = effectiveWeight and row.label == weightLabel and value(effectiveWeight) or row.value
        lines[#lines + 1] = row.label .. ': ' .. text
    end
    if types.Weapon.objectIsInstance(item) then
        local cache = require('scripts.Requiem.weapon_poison_cache')
        local coating = cache.entry(item)
        if coating then lines[#lines + 1] = L('AlchemyPoisonWeaponTooltip', {
            effects=cache.effectNames(coating,L), charges=coating.charges}) end
    end
    if category == 'food' and types.Ingredient.objectIsInstance(item) then
        local presentation = I.RequiemInventoryPresentation
        if presentation then
            for _, line in ipairs(presentation.getFoodLines(item.recordId)) do lines[#lines+1] = line end
        end
    elseif category == 'ingredients' then
        local alchemy = I.RequiemAlchemyMvp
        local slots = alchemy and alchemy.getIngredientEffectSlots(item.recordId)
        for _, slot in ipairs(slots or {}) do
            lines[#lines+1] = slot.known ~= false and (slot.name or slot.key) or L('AlchemyUiUnknownEffect')
        end
    elseif types.Potion.objectIsInstance(item) then
        for _, effect in ipairs(record.effects or {}) do
            local text = effects.effectText(effect, false)
            if text then lines[#lines+1] = text end
        end
    end
    enchantmentLines(item, record, lines)
    return table.concat(lines, '\n')
end

return {describe=describe,enchantmentLines=enchantmentLines}
