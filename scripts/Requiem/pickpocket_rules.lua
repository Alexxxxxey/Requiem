-- Morrowind Requiem v0.96z80c
-- Shared deterministic Pickpocket classification and difficulty rules.

local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')
local ingredientDb = require('scripts.Requiem.ingredient_database')

local Item = types.Item
local Misc = types.Miscellaneous
local Lockpick = types.Lockpick
local Probe = types.Probe
local Potion = types.Potion
local Ingredient = types.Ingredient
local Book = types.Book
local Clothing = types.Clothing
local Weapon = types.Weapon

local cfg = ((balance.perks or {}).pickpocket or {})
local M = {}

-- Shared entry/lifetime/transfer gate. This is body orientation and reach,
-- independent of Sneak stance, awareness, lighting, hearing and witnesses.
function M.accessReason(player, target, ignoreDistance, admittedReach)
    if cfg.enabled == false then return 'disabled' end
    if not player or not target or not player:isValid() or not target:isValid()
        or not types.NPC.objectIsInstance(target) or target.id == player.id then return 'target' end
    if target.enabled == false or types.Actor.isDead(target) or types.Actor.isDead(player) then return 'target' end
    if not player.cell or not target.cell or not player.cell:isInSameSpace(target) then return 'space' end
    local delta = player.position - target.position
    local access = cfg.access
    if not ignoreDistance and not require('scripts.Requiem.world_interaction_range').originsInRange(player,target,admittedReach) then return 'distance' end
    local horizontal = math.sqrt(delta.x * delta.x + delta.y * delta.y)
    if horizontal == 0 then return 'facing' end
    local yaw = target.rotation:getYaw()
    local forward = (delta.x * math.sin(yaw) + delta.y * math.cos(yaw)) / horizontal
    if forward >= -math.cos(math.rad(access.rearHalfAngleDegrees)) then return 'facing' end
    return nil
end

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback or 0 end
    return v
end

local function lower(v)
    return string.lower(tostring(v or ''))
end

local function objectIs(kind, item)
    return kind and type(kind.objectIsInstance) == 'function' and kind.objectIsInstance(item)
end

local function safeRecord(kind, item)
    local ok, rec = pcall(kind.record, item)
    return ok and rec or nil
end

local function genericMiscTier(record)
    if not record then return nil end
    local weight = math.max(0.0, number(record.weight, 0.0))
    if weight <= math.max(0.0, number(cfg.tier1MiscMaxWeight, 0.50)) then return 1, 'small_misc' end
    if weight <= math.max(0.0, number(cfg.tier2MiscMaxWeight, 2.00)) then return 2, 'misc' end
    return nil
end

function M.classify(item, equipped)
    if not item or not item.isValid or not item:isValid() then return nil end
    if Item and type(Item.isRestocking) == 'function' then
        local ok, restocking = pcall(Item.isRestocking, item)
        if ok and restocking == true then return nil, 'restocking' end
    end

    local id = lower(item.recordId)
    if id == 'gold_001' then
        return { tier = 1, category = 'gold', equipped = false, takeWholeStack = true }
    end

    if objectIs(Lockpick, item) then
        return { tier = 1, category = 'lockpick', equipped = equipped == true, takeWholeStack = false }
    end
    if objectIs(Probe, item) then
        return { tier = 1, category = 'probe', equipped = equipped == true, takeWholeStack = false }
    end

    if objectIs(Misc, item) then
        local rec = safeRecord(Misc, item)
        if rec and rec.isKey == true then
            return { tier = 1, category = 'key', equipped = false, takeWholeStack = false, record = rec }
        end
        local soul = ''
        if Item and type(Item.itemData) == 'function' then
            local ok, data = pcall(Item.itemData, item)
            if ok and data and data.soul then soul = lower(data.soul) end
        end
        if soul ~= '' or id:find('soulgem', 1, true) or id:find('soul_gem', 1, true) then
            return { tier = 2, category = 'soul_gem', equipped = false, takeWholeStack = false, record = rec }
        end
        local tier, category = genericMiscTier(rec)
        if tier then
            return { tier = tier, category = category, equipped = false, takeWholeStack = false, record = rec }
        end
        return nil, 'misc-too-large'
    end

    if objectIs(Potion, item) then
        return { tier = 2, category = 'potion', equipped = false, takeWholeStack = false, record = safeRecord(Potion, item) }
    end

    if objectIs(Ingredient, item) then
        local category = ingredientDb and ingredientDb.category and ingredientDb.category(id) or nil
        if category == 'food' then category = 'food'
        elseif category == 'gemstone' then category = 'gemstone'
        else category = 'ingredient' end
        return { tier = 2, category = category, equipped = false, takeWholeStack = false, record = safeRecord(Ingredient, item) }
    end

    if objectIs(Book, item) then
        local rec = safeRecord(Book, item)
        if rec and rec.isScroll == true then
            return { tier = 2, category = 'scroll', equipped = false, takeWholeStack = false, record = rec }
        end
        return nil, 'book'
    end

    if objectIs(Clothing, item) then
        local rec = safeRecord(Clothing, item)
        if rec and (rec.type == Clothing.TYPE.Ring or rec.type == Clothing.TYPE.Amulet) then
            return { tier = 3, category = rec.type == Clothing.TYPE.Ring and 'ring' or 'amulet', equipped = equipped == true, takeWholeStack = false, record = rec }
        end
        -- Ordinary equipped or unequipped clothing is outside the Pickpocket discipline.
        return nil, 'clothing'
    end

    if objectIs(Weapon, item) then
        local rec = safeRecord(Weapon, item)
        if rec and (rec.type == Weapon.TYPE.Arrow or rec.type == Weapon.TYPE.Bolt) then
            if equipped == true then return nil, 'equipped-ammo' end
            return { tier = 1, category = 'ammunition', equipped = false, takeWholeStack = false, record = rec }
        end
        -- Weapons are never pickpocketable, even at Master rank.
        return nil, equipped == true and 'equipped-weapon' or 'weapon'
    end

    -- Armor is deliberately never pickpocketable. Other bulky/tool categories are omitted.
    if types.Armor and types.Armor.objectIsInstance(item) then
        return nil, equipped == true and 'equipped-armor' or 'armor'
    end

    return nil, 'unsupported'
end

function M.targetPenalty(targetLevel)
    local step = math.max(1, math.floor(number(cfg.targetLevelsPerSkillPenalty, 3)))
    local cap = math.max(0, math.floor(number(cfg.maximumTargetSkillPenalty, 10)))
    local level = math.max(1, math.floor(number(targetLevel, 1)))
    return math.min(cap, math.floor((level - 1) / step))
end

function M.baseRequirement(tier)
    if tier == 1 then return math.max(0, math.floor(number((cfg.nimbleFingers or {}).minimumBaseSkill, 5))) end
    if tier == 2 then return math.max(0, math.floor(number((cfg.skilledPickpocket or {}).minimumBaseSkill, 45))) end
    if tier == 3 then return math.max(0, math.floor(number((cfg.masterPickpocket or {}).minimumBaseSkill, 90))) end
    return 101
end

function M.requiredSkill(tier, targetLevel, expertise)
    -- Pickpocket Expertise can only offset the target-level surcharge. It never
    -- bypasses item tier, perk gates or the base discipline requirement.
    local penalty = math.max(0, M.targetPenalty(targetLevel) - math.max(0, math.floor(number(expertise, 0))))
    return math.min(100, M.baseRequirement(tier) + penalty)
end

function M.requiredPerkId(tier)
    if tier == 1 then return 'requiem.pickpocket.nimble_fingers' end
    if tier == 2 then return 'requiem.pickpocket.skilled_pickpocket' end
    if tier == 3 then return 'requiem.pickpocket.master_pickpocket' end
    return ''
end

function M.perkTier(status)
    status = type(status) == 'table' and status or {}
    if status.masterPickpocket == true then return 3 end
    if status.skilledPickpocket == true then return 2 end
    if status.nimbleFingers == true then return 1 end
    return 0
end

function M.effectivePerkTier(rawTier, bonus)
    return math.min(3, math.max(0, math.floor(number(rawTier, 0)))
        + math.max(0, math.floor(number(bonus, 0))))
end

function M.successXp(tier, targetLevel)
    local values = cfg.successXpByTier or { 1.0, 3.5, 8.0 }
    local base = math.max(0.0, number(values[tier], 0.0))
    local perPenalty = math.max(0.0, number(cfg.successXpTargetPenaltyMultiplierPerPoint, 0.05))
    return base * (1.0 + M.targetPenalty(targetLevel) * perPenalty)
end

return M
