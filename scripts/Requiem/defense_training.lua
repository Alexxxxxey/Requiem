-- Morrowind Requiem v0.68f
-- Shared classifier for merged physical defense/mobility progression.
--
-- Rule:
--   * any equipped MEDIUM/HEAVY body armor -> Armor
--   * otherwise (no armor or Light body armor only) -> Evasion
--
-- Shields are deliberately excluded from the movement/defense discipline
-- switch. Block owns shield technique; carrying a heavy shield in robes should
-- not make ordinary locomotion an Armor build.

local clothingCategories = require('scripts.Requiem.clothing_categories')
local types = require('openmw.types')
local armorWeightModel = require('scripts.Requiem.armor_weight')

local Actor = types.Actor
local NPC = types.NPC

local M = {}

local function number(value, fallback)
    value = tonumber(value)
    if value == nil then return fallback or 0.0 end
    return value
end

function M.getProfile(actor)
    local result = {
        skillId = 'evasion',
        hasLightBodyArmor = false,
        hasMediumHeavyBodyArmor = false,
        rawBodyArmorWeight = 0.0,
        effectiveBodyArmorWeight = 0.0,
    }

    if not actor or not NPC.objectIsInstance(actor) then
        return result
    end

    local ok, equipment = pcall(Actor.getEquipment, actor)
    if not ok or type(equipment) ~= 'table' then
        -- Fail toward the non-armored discipline; this is progression only and
        -- grants no defensive gameplay effect by itself.
        return result
    end

    local seen = {}
    for slot, item in pairs(equipment) do
        if slot ~= Actor.EQUIPMENT_SLOT.CarriedLeft
            and item
            and not seen[item]
            and clothingCategories.isArmor(item)
        then
            seen[item] = true
            local skillId = armorWeightModel.getArmorSkillId(item)
            local breakdown = armorWeightModel.getItemBreakdown(actor, item, false)
            result.rawBodyArmorWeight = result.rawBodyArmorWeight
                + math.max(0.0, number(breakdown and breakdown.rawWeight, 0.0))
            result.effectiveBodyArmorWeight = result.effectiveBodyArmorWeight
                + math.max(0.0, number(breakdown and breakdown.effectiveWeight, 0.0))

            if skillId == 'mediumarmor' or skillId == 'heavyarmor' then
                result.hasMediumHeavyBodyArmor = true
            elseif skillId == 'lightarmor' then
                result.hasLightBodyArmor = true
            end
        end
    end

    if result.hasMediumHeavyBodyArmor then
        result.skillId = 'armor'
    end
    return result
end

return M
