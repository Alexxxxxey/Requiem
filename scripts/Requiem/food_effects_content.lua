---@omw-context load
-- Morrowind Requiem v0.96z81bh — canonical food-category effects + Food Poisoning disease.
-- Food INGR records keep native effect arrays only for ordinary Use/tooltip
-- routing; food_usage_global.lua suppresses those legacy effects. On actual
-- consumption the player script applies exactly one managed spell per nutrient
-- category, allowing deterministic same-category replacement.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local content = require('openmw.content')
local balance = require('scripts.Requiem.balance_config')

local cfg = balance.cooking or {}
local pure = ((balance.pureBonuses or {}).effects or {})
local L = core.l10n('Requiem')
local TAG = '[Requiem:FoodEffectsContent] '

local durations = {
    raw = math.max(1, math.floor(tonumber(cfg.rawDurationSeconds) or 300)),
    cooked = math.max(1, math.floor(tonumber(cfg.cookedDurationSeconds) or 600)),
    complex = math.max(1, math.floor(tonumber(cfg.complexDishDurationSeconds) or 1200)),
}

local categories = {
    meat = {
        nameKey = 'FoodCategoryMeatEffectName',
        effectId = pure.carryWeight and pure.carryWeight.id or 'requiem_carry_weight',
        magnitude = math.max(0, tonumber(cfg.meatCarryWeightBonus) or 15),
    },
    insect = {
        nameKey = 'FoodCategoryInsectEffectName',
        effectId = 'restoremagicka',
        magnitude = math.max(0, tonumber(cfg.insectMagickaRegenPerSecond) or 1),
    },
    flour = {
        nameKey = 'FoodCategoryFlourEffectName',
        effectId = 'restorefatigue',
        magnitude = math.max(0, tonumber(cfg.flourStaminaRegenPerSecond) or 1),
    },
    vegan = {
        nameKey = 'FoodCategoryVeganEffectName',
        effectId = 'resistcommondisease',
        magnitude = math.max(0, tonumber(cfg.veganDiseaseResistancePercent) or 40),
    },
}

local function spellId(category, durationKey)
    return string.format('rq_food_%s_%s', tostring(category), tostring(durationKey))
end

local function register(category, row, durationKey, seconds)
    local id = spellId(category, durationKey)
    content.spells.records[id] = {
        name = L(row.nameKey),
        type = content.spells.TYPE.Spell,
        cost = 0,
        starterSpellFlag = false,
        isAutocalc = false,
        alwaysSucceedFlag = true,
        effects = {
            {
                id = row.effectId,
                range = content.RANGE.Self,
                duration = seconds,
                magnitudeMin = row.magnitude,
                magnitudeMax = row.magnitude,
            },
        },
    }
    return id
end


local function registerFoodPoisoningDisease()
    local pcfg = cfg.foodPoisoning or {}
    if pcfg.rawMeatEnabled == false then return false end
    local drainMagicka = math.max(0, tonumber(pcfg.drainMagicka) or 50)
    local drainStamina = math.max(0, tonumber(pcfg.drainStamina) or 50)
    content.spells.records['rq_food_poisoning'] = {
        name = L('FoodPoisoningEffectName'),
        type = content.spells.TYPE.Disease,
        cost = 0,
        starterSpellFlag = false,
        isAutocalc = false,
        alwaysSucceedFlag = true,
        effects = {
            {
                id = 'drainmagicka', range = content.RANGE.Self, duration = 0,
                magnitudeMin = drainMagicka, magnitudeMax = drainMagicka,
            },
            {
                id = 'drainfatigue', range = content.RANGE.Self, duration = 0,
                magnitudeMin = drainStamina, magnitudeMax = drainStamina,
            },
        },
    }
    return true
end

local function onContentFilesLoaded()
    if cfg.enabled == false then return end
    local count = 0
    for category, row in pairs(categories) do
        for durationKey, seconds in pairs(durations) do
            register(category, row, durationKey, seconds)
            count = count + 1
        end
    end
    local poisoning = registerFoodPoisoningDisease()
    if requiemDebugEnabled() then print(string.format('%sv0.96z81bh READY | categorySpells=%d | foodPoisoningDisease=%s | sameCategoryReplacement=runtime-managed | sweets=instant', TAG, count, tostring(poisoning))) end
end

return { engineHandlers = { onContentFilesLoaded = onContentFilesLoaded } }
