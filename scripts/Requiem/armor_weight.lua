-- Morrowind Requiem v0.63e
-- Shared effective equipped-armor weight model.
--
-- Physical item weight never changes. Since v0.63e, armor skill itself does not
-- reduce equipped weight. Only explicit Requiem perk/effect multipliers may do so.
-- The skill value is retained in breakdowns for diagnostics and perk requirements.

local clothingCategories = require('scripts.Requiem.clothing_categories')
local I = require('openmw.interfaces')
local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')
local skillModel = require('scripts.Requiem.skill_model')

local Actor = types.Actor
local Armor = types.Armor
local NPC = types.NPC
local cfg = balance.movement

local EPSILON = 0.0001

local function number(value, fallback)
    value = tonumber(value)
    if value == nil then
        return fallback or 0.0
    end
    return value
end

local function curve(points, x)
    if type(points) ~= 'table' or #points == 0 then
        return 1.0
    end
    if #points == 1 then
        return number(points[1][2], 1.0)
    end

    x = number(x, 0.0)
    local left = points[1]
    local right = points[2]

    if x >= number(points[#points][1], 0.0) then
        left = points[#points - 1]
        right = points[#points]
    elseif x > number(points[1][1], 0.0) then
        for i = 1, #points - 1 do
            if x <= number(points[i + 1][1], 0.0) then
                left = points[i]
                right = points[i + 1]
                break
            end
        end
    end

    local x1 = number(left[1], 0.0)
    local y1 = number(left[2], 1.0)
    local x2 = number(right[1], x1)
    local y2 = number(right[2], y1)
    if math.abs(x2 - x1) <= EPSILON then
        return y1
    end
    return y1 + (y2 - y1) * ((x - x1) / (x2 - x1))
end

local function getArmorSkillId(itemOrRecordId)
    if not itemOrRecordId then return nil end
    -- armorClass prefers the live Combat interface for real items, but also
    -- supports record-only previews on OpenMW 0.51/API 129.
    return require('scripts.Requiem.armor_class').getSkillId(itemOrRecordId)
end

local function getArmorSkillValue(actor, item)
    if not actor or not NPC.objectIsInstance(actor) then
        return 0.0, getArmorSkillId(item)
    end
    local skillId = getArmorSkillId(item)
    if not skillId then
        return 0.0, nil
    end
    local getter = NPC.stats and NPC.stats.skills and NPC.stats.skills[skillId]
    if not getter then
        return 0.0, skillId
    end
    local ok, stat = pcall(getter, actor)
    if not ok or not stat then
        return 0.0, skillId
    end
    return math.max(0.0, number(stat.modified, 0.0)), skillId
end

local function skillWeightMultiplier(_skill, _skillId)
    -- Compatibility API only. v0.63e raw armor skill never changes weight.
    return 1.0
end

local function explicitArmorWeightMultiplier(actor, skillId, item)
    if actor and actor.type == types.Player then
        local perks = I.RequiemPerks
        if perks and type(perks.armorWeightMultiplier) == 'function' then
            local ok, mult = pcall(perks.armorWeightMultiplier, skillModel.canonical(skillId) or skillId)
            if ok then
                mult = math.max(0.0, number(mult, 1.0))
                if item and clothingCategories.isArmor(item) then
                    local okRec, rec = pcall(Armor.record, item)
                    if okRec and rec and rec.type == Armor.TYPE.Shield and type(perks.shieldWeightMultiplier) == 'function' then
                        local okShield, shieldMult = pcall(perks.shieldWeightMultiplier)
                        if okShield then mult = mult * math.max(0.0, number(shieldMult, 1.0)) end
                    end
                end
                return mult
            end
        end
    end
    return 1.0
end

local function isEquipped(actor, item)
    if not actor or not item then
        return false
    end
    if actor.type and actor.type.hasEquipped then
        local ok, result = pcall(actor.type.hasEquipped, actor, item)
        if ok then
            return result == true
        end
    end

    local ok, equipment = pcall(Actor.getEquipment, actor)
    if not ok or type(equipment) ~= 'table' then
        return false
    end
    for _, equippedItem in pairs(equipment) do
        if equippedItem == item then
            return true
        end
    end
    return false
end

local function getRawWeight(itemOrRecordId)
    if not itemOrRecordId then return 0.0 end
    return math.max(0.0, number(require('scripts.Requiem.equipment_stats').getLogicalWeight(itemOrRecordId), 0.0))
end

local function getItemBreakdown(actor, item, requireEquipped)
    local raw = getRawWeight(item)
    if raw <= 0.0 then
        return {
            rawWeight = raw,
            effectiveWeight = raw,
            reduction = 0.0,
            skill = 0.0,
            skillId = nil,
            multiplier = 1.0,
            equipped = false,
        }
    end

    local equipped = isEquipped(actor, item)
    if requireEquipped ~= false and not equipped then
        return {
            rawWeight = raw,
            effectiveWeight = raw,
            reduction = 0.0,
            skill = 0.0,
            skillId = getArmorSkillId(item),
            multiplier = 1.0,
            equipped = false,
        }
    end

    local skill, skillId = getArmorSkillValue(actor, item)
    local multiplier = explicitArmorWeightMultiplier(actor, skillId, item)
    local effective = raw * multiplier
    return {
        rawWeight = raw,
        effectiveWeight = effective,
        reduction = math.max(0.0, raw - effective),
        skill = skill,
        skillId = skillId,
        multiplier = multiplier,
        equipped = equipped,
    }
end

local function getPreviewBreakdown(actor, itemOrRecordId)
    local raw = getRawWeight(itemOrRecordId)
    if raw <= 0.0 then
        return {
            rawWeight = raw,
            effectiveWeight = raw,
            reduction = 0.0,
            skill = 0.0,
            skillId = getArmorSkillId(itemOrRecordId),
            multiplier = 1.0,
            equipped = false,
            preview = true,
        }
    end

    local skill, skillId = getArmorSkillValue(actor, itemOrRecordId)
    local multiplier = explicitArmorWeightMultiplier(actor, skillId, itemOrRecordId)
    local effective = raw * multiplier
    return {
        rawWeight = raw,
        effectiveWeight = effective,
        reduction = math.max(0.0, raw - effective),
        skill = skill,
        skillId = skillId,
        multiplier = multiplier,
        equipped = false,
        preview = true,
    }
end

local function equippedWeights(actor,rawOnly)
    local ok, equipment = pcall(Actor.getEquipment, actor)
    if not ok or type(equipment) ~= 'table' then
        return 0.0,0.0
    end

    local raw = 0.0
    local effective = 0.0
    local seen = {}
    for _, item in pairs(equipment) do
        if item and not seen[item] and clothingCategories.isArmor(item) then
            seen[item] = true
            -- The slot traversal already establishes that this piece is worn.
            -- Raw skill is only reported in detailed breakdowns. Only player
            -- perks can currently reduce equipped weight.
            local weight = getRawWeight(item)
            local multiplier = 1.0
            if not rawOnly and weight > 0 and actor.type == types.Player then
                multiplier = explicitArmorWeightMultiplier(actor, getArmorSkillId(item), item)
            end
            raw = raw + weight
            effective = effective + weight * multiplier
        end
    end
    return raw,effective
end

local function getEquippedRawWeight(actor)
    local raw = equippedWeights(actor,true)
    return raw
end

local function getEquippedTotals(actor)
    local raw,effective = equippedWeights(actor,false)
    return {
        rawWeight = raw,
        effectiveWeight = effective,
        reduction = math.max(0.0, raw - effective),
    }
end

-- v0.96z81cq: total carried-armor correction. OpenMW 0.51 does not expose
-- ARMOR records through openmw.content, so compatibility-safe record overrides
-- (for example Dreugh Medium -> Light) live in Requiem metadata instead of an
-- .omwaddon. This helper converts native physical armor weight into the logical
-- Requiem weight for ALL carried armor, then adds any equipped-only perk weight
-- reduction. Attribute/carry code can represent the difference as Feather/Burden
-- without replacing the armor record, mesh, icon, or external visual replacer.
local function getInventoryTotals(actor)
    local physical = 0.0
    local logical = 0.0

    local okInv, inv = pcall(Actor.inventory, actor)
    if okInv and inv then
        local okItems, items = pcall(function() return inv:getAll(Armor) end)
        if okItems and items then
            for _, item in ipairs(items) do
                local count = math.max(0.0, number(item.count, 1.0))
                local okRec, rec = pcall(Armor.record, item)
                if okRec and rec then
                    physical = physical + math.max(0.0, number(rec.weight, 0.0)) * count
                    logical = logical + getRawWeight(item) * count
                end
            end
        end
    end

    local equipped = getEquippedTotals(actor)
    local recordCorrection = physical - logical
    local equippedReduction = number(equipped.reduction, 0.0)
    local totalCorrection = recordCorrection + equippedReduction

    return {
        physicalWeight = physical,
        logicalWeight = logical,
        recordCorrection = recordCorrection,
        equippedReduction = equippedReduction,
        totalCorrection = totalCorrection,
        effectiveWeight = math.max(0.0, physical - totalCorrection),
    }
end

-- v0.71: class-aware totals for classic Requiem armor-training penalties.
-- Counts unique equipped armor instances, which matters in Morrowind because
-- left/right pauldrons and bracers are separate items.
local function getEquippedClassTotals(actor)
    local result = {
        lightarmor = { count = 0, rawWeight = 0.0, effectiveWeight = 0.0 },
        mediumarmor = { count = 0, rawWeight = 0.0, effectiveWeight = 0.0 },
        heavyarmor = { count = 0, rawWeight = 0.0, effectiveWeight = 0.0 },
    }
    local ok, equipment = pcall(Actor.getEquipment, actor)
    if not ok or type(equipment) ~= 'table' then return result end

    local seen = {}
    for _, item in pairs(equipment) do
        if item and not seen[item] and clothingCategories.isArmor(item) then
            seen[item] = true
            local b = getItemBreakdown(actor, item, false)
            local class = b.skillId
            local bucket = result[class]
            if bucket then
                bucket.count = bucket.count + 1
                bucket.rawWeight = bucket.rawWeight + b.rawWeight
                bucket.effectiveWeight = bucket.effectiveWeight + b.effectiveWeight
            end
        end
    end
    return result
end

return {
    getArmorSkillId = getArmorSkillId,
    getArmorSkillValue = getArmorSkillValue,
    skillWeightMultiplier = skillWeightMultiplier,
    isEquipped = isEquipped,
    getRawWeight = getRawWeight,
    getItemBreakdown = getItemBreakdown,
    getPreviewBreakdown = getPreviewBreakdown,
    getEquippedTotals = getEquippedTotals,
    getEquippedRawWeight = getEquippedRawWeight,
    getInventoryTotals = getInventoryTotals,
    getEquippedClassTotals = getEquippedClassTotals,
}
