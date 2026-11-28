-- Shared authentication for equipped items that power the existing Ward owner.
-- GLOBAL can validate the native source; local Ward owners additionally require
-- same-actor RequiemGuard.isWardReady() before requesting a Ward.
local balance = require('scripts.Requiem.balance_config')
local types = require('openmw.types')
local core = require('openmw.core')
local actorRules = require('scripts.Requiem.ward_actor_rules')
local M = {}

local function valid(object)
    if not object then return false end
    local ok, value = pcall(function() return object:isValid() end)
    return ok and value == true
end

local function actorObject(actor)
    -- LocalSelf exposes .object; a GLOBAL GameObject need not expose that key.
    local ok, object = pcall(function() return actor.object end)
    return ok and object or actor
end

local function gauntletSlot(profile)
    local armorTypes = types.Armor and types.Armor.TYPE
    local slots = types.Actor and types.Actor.EQUIPMENT_SLOT
    if not armorTypes or not slots or type(profile.sourceArmorType) ~= 'number' then return nil end
    -- Native armor types use LGauntlet/RGauntlet; equipment uses the full
    -- LeftGauntlet/RightGauntlet names. Bind each source to its actual hand.
    if armorTypes.LGauntlet ~= nil and profile.sourceArmorType == armorTypes.LGauntlet then
        return slots.LeftGauntlet
    elseif armorTypes.RGauntlet ~= nil and profile.sourceArmorType == armorTypes.RGauntlet then
        return slots.RightGauntlet
    end
    return nil
end

function M.profile(provider)
    local cfg = balance.blockingWards
    local profile = cfg and cfg.enabled == true and type(cfg.profiles) == 'table'
        and cfg.profiles[provider] or nil
    if type(provider) ~= 'string' or type(profile) ~= 'table'
        or type(profile.recordId) ~= 'string' or profile.recordId == ''
        or type(profile.enchantmentId) ~= 'string' or profile.enchantmentId == ''
        or (profile.sourceType ~= 'ring' and profile.sourceType ~= 'shield' and profile.sourceType ~= 'gauntlet')
        or (profile.sourceType == 'gauntlet' and gauntletSlot(profile) == nil)
    then return nil end
    return profile
end

local function actorEquipment(actor, equipment)
    if not valid(actor) then return nil end
    local ok, qualifies = pcall(function()
        return types.Actor.objectIsInstance(actor) and actorRules.isEligible(actor) and not types.Actor.isDead(actor)
            and types.Actor.getStance(actor) == types.Actor.STANCE.Weapon
    end)
    if not ok or not qualifies then return nil end
    if equipment == nil then
        ok, equipment = pcall(types.Actor.getEquipment, actor)
        if not ok then return nil end
    end
    return type(equipment) == 'table' and equipment or nil
end

local function sourceSlots(profile)
    local slots = types.Actor.EQUIPMENT_SLOT
    if profile.sourceType == 'ring' then return {slots.LeftRing, slots.RightRing} end
    if profile.sourceType == 'gauntlet' then return {gauntletSlot(profile)} end
    return {slots.CarriedLeft}
end

local function matchesRecordId(recordId, profile)
    if recordId == profile.recordId then return true end
    for _, alias in ipairs(profile.recordIds or {}) do
        if recordId == alias then return true end
    end
    return false
end

local function matchesItem(item, profile)
    if not valid(item) then return nil end
    local ok, qualifies = pcall(function()
        if (tonumber(item.count) or 0) < 1 then return false end
        local record
        if profile.sourceType == 'ring' then
            if not types.Clothing.objectIsInstance(item) then return false end
            record = types.Clothing.record(item)
            if not record or record.type ~= types.Clothing.TYPE.Ring then return false end
        else
            if not types.Armor.objectIsInstance(item) then return false end
            record = types.Armor.record(item)
            local expectedType = profile.sourceType == 'gauntlet'
                and profile.sourceArmorType or types.Armor.TYPE.Shield
            if not record or record.type ~= expectedType then return false end
        end
        if not matchesRecordId(item.recordId, profile) then
            -- Tempering gives armor a generated record while preserving its
            -- enchantment. Only our registered origin can identify that source;
            -- borrowing its private ENCH never authenticates foreign armor.
            if profile.sourceType == 'ring'
                or not matchesRecordId(require('scripts.Requiem.smithing_upgrade_cache').originalRecordId(item), profile)
            then return false end
        end
        if record.enchant ~= profile.enchantmentId then return false end
        local enchantment = core.magic.enchantments.records[record.enchant]
        return enchantment ~= nil and enchantment.type == core.magic.ENCHANTMENT_TYPE.ConstantEffect
    end)
    return ok and qualifies == true
end

local function providers()
    local cfg = balance.blockingWards
    local result = {}
    if cfg and cfg.enabled == true and type(cfg.profiles) == 'table' then
        for provider in pairs(cfg.profiles) do
            if type(provider) == 'string' then result[#result + 1] = provider end
        end
        table.sort(result)
    end
    return result
end

function M.forItem(item)
    for _, provider in ipairs(providers()) do
        local profile = M.profile(provider)
        if profile and matchesItem(item, profile) then return provider, profile end
    end
    return nil
end

local function sourceAt(actor, provider, profile, equipment, slot)
    if slot == nil then return nil end
    local item = equipment[slot]
    if not matchesItem(item, profile) then return nil end
    local ok, owns = pcall(function() return item.parentContainer == actorObject(actor) end)
    if not ok or not owns then return nil end
    return {provider=provider, object=item, slot=slot, recordId=profile.recordId,
        enchantmentId=profile.enchantmentId}
end

function M.find(actor, equipment, predicate)
    equipment = actorEquipment(actor, equipment)
    if not equipment then return nil end
    for _, provider in ipairs(providers()) do
        local profile = M.profile(provider)
        if profile then
            for _, slot in ipairs(sourceSlots(profile)) do
                local source = sourceAt(actor, provider, profile, equipment, slot)
                if source and (not predicate or predicate(source) == true) then return source end
            end
        end
    end
    return nil
end

function M.validate(actor, source, equipment)
    if type(source) ~= 'table' then return nil end
    local profile = M.profile(source.provider)
    if not profile or source.recordId ~= profile.recordId
        or source.enchantmentId ~= profile.enchantmentId then return nil end
    equipment = actorEquipment(actor, equipment)
    if not equipment then return nil end
    for _, slot in ipairs(sourceSlots(profile)) do
        if source.slot == slot then
            local fresh = sourceAt(actor, source.provider, profile, equipment, slot)
            if fresh and fresh.object == source.object then return fresh end
        end
    end
    return nil
end

return M
