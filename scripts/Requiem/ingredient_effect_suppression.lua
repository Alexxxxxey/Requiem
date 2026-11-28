---@omw-context load
-- Morrowind Requiem v0.96z81bu NATIVE WORLD EFFECT TOOLTIP AUTHORITY
--
-- OpenMW 0.51 builds native world tooltips for INGR records in C++ and marks
-- every ingredient effect as known/unknown from Alchemy skill +
-- fWortChanceValue. There is no Lua hook for ToolTipInfo. This implementation uses
-- the only native path available without drawing a second Lua tooltip:
--
--   * Requiem Food stays INGR under its original ID.
--   * The native effect array contains ONE inert custom display MagicEffect
--     whose localized name is the full Requiem food effect summary.
--   * fWortChanceValue is forced to 0 while native tooltip authority is enabled so that
--     the one display effect never becomes "?".
--   * Requiem-owned alchemy ingredients are replaced with one inert BLANK marker
--     in their native INGR array so the lower wort threshold cannot leak the old
--     vanilla effect matrix or show a misleading replacement sentence. Requiem's actual alchemy data/knowledge system is
--     unchanged and remains authoritative.
--   * The same GMST also feeds Potion::getToolTipInfo via
--     MWMechanics::Alchemy::knownEffect, so POTION/Alcohol native world
--     tooltips reveal their real Requiem effect lists instead of question marks.
--
-- IMPORTANT: fWortChanceValue is a global engine GMST. v0.96z81bu therefore
-- treats every effect-bearing INGR as Requiem-managed while this feature is
-- enabled. Canonical Food/resources/alchemy use their explicit databases; an
-- unknown third-party INGR is replaced by an inert blank marker so its native
-- effect list cannot leak or expose a placeholder message. Such ingredient mods need a compatibility
-- classification to participate in Requiem Alchemy.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local content = require('openmw.content')
local balance = require('scripts.Requiem.balance_config')
local catalog = require('scripts.Requiem.ingredient_classification_catalog')
local foodData = require('scripts.Requiem.food_effects_data')
local alchemyData = require('scripts.Requiem.alchemy_mvp_data')

local L = core.l10n('Requiem')
local foodCfg = balance.cooking or {}
local tooltipCfg = foodCfg.nativeWorldTooltip or {}
local TAG = '[Requiem:NativeWorldEffectTooltip] '

local FOOD_MARKER_EFFECT = 'requiem_food_marker'
local ALCHEMY_MARKER_EFFECT = 'requiem_alchemy_native_marker'
local UNSUPPORTED_INGREDIENT_MARKER_EFFECT = 'requiem_unsupported_ingredient_marker'
local BLANK_EFFECT_ICON = 'icons/Requiem/blank_effect.dds'

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback or 0 end
    return v
end

local function lower(v)
    return string.lower(tostring(v or ''))
end

local function durationSeconds(row)
    local key = lower(row and row.duration or 'raw')
    if key == 'cooked' then return math.max(1, math.floor(number(foodCfg.cookedDurationSeconds, 600))) end
    if key == 'complex' then return math.max(1, math.floor(number(foodCfg.complexDishDurationSeconds, 1200))) end
    return math.max(1, math.floor(number(foodCfg.rawDurationSeconds, 300)))
end

local function formatNumber(v)
    v = number(v, 0)
    if math.abs(v - math.floor(v + 0.5)) < 0.0001 then return tostring(math.floor(v + 0.5)) end
    return string.format('%.2f', v):gsub('0+$', ''):gsub('%.$', '')
end

local function foodCategoryText(category, duration)
    category = lower(category)
    if category == 'meat' then
        return L('FoodTooltipMeat', {
            magnitude = tostring(math.floor(number(foodCfg.meatCarryWeightBonus, 15) + 0.5)),
            duration = tostring(duration),
        })
    elseif category == 'insect' then
        local text = L('FoodTooltipInsect', {
            magnitude = formatNumber(foodCfg.insectMagickaRegenPerSecond or 1),
            duration = tostring(duration),
        })
        if foodCfg.stuntedMagickaBlocksFoodMagicka ~= false then
            text = text .. ' ' .. L('FoodWorldTooltipAtronachNote')
        end
        return text
    elseif category == 'flour' then
        return L('FoodTooltipFlour', {
            magnitude = formatNumber(foodCfg.flourStaminaRegenPerSecond or 1),
            duration = tostring(duration),
        })
    elseif category == 'vegan' then
        return L('FoodTooltipVegan', {
            magnitude = tostring(math.floor(number(foodCfg.veganDiseaseResistancePercent, 40) + 0.5)),
            duration = tostring(duration),
        })
    elseif category == 'sweets' then
        local text = L('FoodTooltipSweets', {
            magicka = tostring(math.floor(number(foodCfg.sweetsMagickaRestore, 50) + 0.5)),
            stamina = tostring(math.floor(number(foodCfg.sweetsStaminaRestore, 50) + 0.5)),
        })
        if foodCfg.stuntedMagickaBlocksFoodMagicka ~= false then
            text = text .. ' ' .. L('FoodWorldTooltipAtronachNote')
        end
        return text
    end
    return tostring(category)
end

local function displayProfile(row)
    if not row or type(row.categories) ~= 'table' or #row.categories == 0 then
        return 'generic', L('FoodTooltipNoNutrient'), 'restorefatigue'
    end

    local duration = durationSeconds(row)
    local cats = {}
    local texts = {}
    for _, category in ipairs(row.categories) do
        local cat = lower(category)
        if cat ~= '' then
            cats[#cats + 1] = cat
            texts[#texts + 1] = foodCategoryText(cat, duration)
        end
    end
    if #cats == 0 then
        return 'generic', L('FoodTooltipNoNutrient'), 'restorefatigue'
    end

    local profile = table.concat(cats, '_') .. '_' .. lower(row.duration or 'raw')
    local template = 'restorefatigue'
    if cats[1] == 'meat' then template = 'feather'
    elseif cats[1] == 'insect' or cats[1] == 'sweets' then template = 'restoremagicka'
    elseif cats[1] == 'vegan' then template = 'resistcommondisease'
    end

    -- Keep a single native INGR effect. This lets us use just slot 1, avoiding
    -- four separate Alchemy-knowledge thresholds in the engine tooltip.
    return profile, table.concat(texts, '; '), template
end

local registeredDisplayEffects = {}

local function ensureInertEffect(effectId, name, templateId, iconOverride)
    if content.magicEffects.records[effectId] then return true end
    local template = content.magicEffects.records[templateId]
        or content.magicEffects.records.restorefatigue
        or content.magicEffects.records.fortifyfatigue
        or content.magicEffects.records.fortifymagicka
    if not template then return false end
    local record = {
        template = template,
        name = tostring(name or ''),
        description = '',
        baseCost = 0.0,
        school = 'restoration',
        harmful = false,
        hasAttribute = false,
        hasSkill = false,
        hasDuration = false,
        hasMagnitude = false,
        isAppliedOnce = true,
        nonRecastable = true,
        casterLinked = false,
        unreflectable = true,
        onSelf = true,
        onTouch = false,
        onTarget = false,
        allowsSpellmaking = false,
        allowsEnchanting = false,
    }
    -- For visible Food summaries, inherit the real template icon (Restore
    -- Fatigue, Feather, Restore Magicka, etc.) instead of forcing an empty icon
    -- path, which OpenMW renders as a magenta missing-texture square. Blank
    -- technical markers use a valid transparent texture.
    if iconOverride ~= nil then record.icon = iconOverride end
    content.magicEffects.records[effectId] = record
    return true
end

local function ensureFoodMarkerEffect()
    return ensureInertEffect(FOOD_MARKER_EFFECT, 'Requiem Food', 'restorefatigue', nil)
end

local function ensureAlchemyMarkerEffect()
    return ensureInertEffect(ALCHEMY_MARKER_EFFECT, '', 'restorefatigue', BLANK_EFFECT_ICON)
end

local function ensureUnsupportedIngredientMarkerEffect()
    return ensureInertEffect(UNSUPPORTED_INGREDIENT_MARKER_EFFECT, '', 'restorefatigue', BLANK_EFFECT_ICON)
end

local function ensureFoodDisplayEffect(row)
    local profile, text, template = displayProfile(row)
    local effectId = 'rq_fd_' .. profile
    -- ESM3 IDs should stay compact. The current profiles are short, but guard
    -- future category additions anyway.
    if #effectId > 31 then
        effectId = 'rq_fd_' .. tostring(#registeredDisplayEffects + 1)
    end
    if not registeredDisplayEffects[profile] then
        if not ensureInertEffect(effectId, text, template) then return nil end
        registeredDisplayEffects[profile] = effectId
    end
    return registeredDisplayEffects[profile]
end

local function replaceEffects(id, effects)
    local source = content.ingredients.records[id]
    if source == nil then return false, 'missing_ingredient' end
    local ok, err = pcall(function()
        content.ingredients.records[id] = {
            template = source,
            effects = effects or {},
        }
    end)
    if not ok then return false, 'override_failed:' .. tostring(err) end
    return true
end

local function setFoodDisplay(id)
    local row = foodData.get(id)
    local effectId = ensureFoodDisplayEffect(row)
    if not effectId then return false, 'missing_food_display_effect' end
    return replaceEffects(id, { { id = effectId } })
end

local function setAlchemyMarker(id)
    if not content.magicEffects.records[ALCHEMY_MARKER_EFFECT] then
        return false, 'missing_alchemy_marker_effect'
    end
    return replaceEffects(id, { { id = ALCHEMY_MARKER_EFFECT } })
end

local function setUnsupportedIngredientMarker(id)
    if not content.magicEffects.records[UNSUPPORTED_INGREDIENT_MARKER_EFFECT] then
        return false, 'missing_unsupported_ingredient_marker_effect'
    end
    return replaceEffects(id, { { id = UNSUPPORTED_INGREDIENT_MARKER_EFFECT } })
end

local function clearEffects(id)
    return replaceEffects(id, {})
end

local function applyIngredientValues()
    local overrides = (balance.alchemyMvp or {}).ingredientValueOverrides or {}
    for id, configured in pairs(overrides) do
        local source = content.ingredients.records[id]
        local value = tonumber(configured)
        if source and value then
            -- Keep the winning native name/model/script/weight and effect array.
            -- Later marker overrides inherit this authored price through template.
            content.ingredients.records[id] = {
                template = source,
                value = math.max(0, math.floor(value)),
            }
        end
    end
end

local function onContentFilesLoaded()
    applyIngredientValues()
    if not ensureFoodMarkerEffect() then
        error('[Requiem:IngredientClassification] failed to create requiem_food_marker')
    end

    local nativePrototype = tooltipCfg.enabled == true
    local oldWort = tonumber(content.gameSettings.records.fWortChanceValue)
    if nativePrototype then
        if not ensureAlchemyMarkerEffect() then
            error(TAG .. 'failed to create Requiem alchemy marker')
        end
        if tooltipCfg.strictIngredientAuthority ~= false and not ensureUnsupportedIngredientMarkerEffect() then
            error(TAG .. 'failed to create unsupported ingredient marker')
        end
        content.gameSettings.records.fWortChanceValue = number(tooltipCfg.wortChanceValue, 0.0)
        if requiemDebugEnabled() then print(string.format(
            '%sAUTHORITY ENABLED | fWortChanceValue %.3f -> %.3f | native ToolTipInfo has no Lua interceptor',
            TAG, oldWort or -1, number(tooltipCfg.wortChanceValue, 0.0)
        )) end
    end

    if catalog.enabled == false then
        if requiemDebugEnabled() then print('[Requiem:IngredientClassification] effect suppression disabled by catalog') end
        return
    end

    local cleared = 0
    local missing = 0
    local failed = 0
    local food = 0
    local foodDisplay = 0
    local gemstone = 0
    local smithingResource = 0
    local craftingResource = 0
    local alchemyMarked = 0
    local unsupportedMarked = 0
    local unsupportedEffectless = 0
    local unsupportedLogged = 0
    local processed = {}

    local function suppress(id, category)
        id = tostring(id or '')
        if id == '' or processed[lower(id)] then return end
        processed[lower(id)] = true

        if category == 'food' then
            local ok, reason
            if nativePrototype then
                ok, reason = setFoodDisplay(id)
            else
                ok, reason = replaceEffects(id, { { id = FOOD_MARKER_EFFECT } })
            end
            if ok then
                food = food + 1
                if nativePrototype then foodDisplay = foodDisplay + 1 end
            else
                reason = tostring(reason or 'unknown')
                if reason == 'missing_ingredient' then missing = missing + 1 else failed = failed + 1 end
                if requiemDebugEnabled() then print(string.format(
                    '[Requiem:IngredientClassification] SKIPPED | id=%s | category=food | reason=%s',
                    id, reason
                )) end
            end
            return
        end

        local ok, reason = clearEffects(id)
        if ok then
            cleared = cleared + 1
            if category == 'gemstone' then gemstone = gemstone + 1 end
            if category == 'smithingResource' then smithingResource = smithingResource + 1 end
            if category == 'craftingResource' then craftingResource = craftingResource + 1 end
        else
            reason = tostring(reason or 'unknown')
            if reason == 'missing_ingredient' then missing = missing + 1 else failed = failed + 1 end
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:IngredientClassification] SKIPPED | id=%s | category=%s | reason=%s',
                id, tostring(category or 'unknown'), reason
            )) end
        end
    end

    for _, id in ipairs(catalog.order or {}) do
        local meta = (catalog.items or {})[id] or {}
        suppress(id, meta.category)
    end

    -- Cooking-created variants may not exist in the static classification
    -- catalog. They are still authoritative Requiem Food, so patch them too.
    for id, _ in pairs(foodData.items or {}) do
        if not processed[lower(id)] and content.ingredients.records[id] then
            processed[lower(id)] = true
            local ok, reason
            if nativePrototype then
                ok, reason = setFoodDisplay(id)
            else
                ok, reason = replaceEffects(id, { { id = FOOD_MARKER_EFFECT } })
            end
            if ok then
                food = food + 1
                if nativePrototype then foodDisplay = foodDisplay + 1 end
            else
                failed = failed + 1
                if requiemDebugEnabled() then print(string.format('%sFOOD EXTRA FAILED | id=%s | reason=%s', TAG, tostring(id), tostring(reason))) end
            end
        end
    end

    -- Once fWortChanceValue is 0 the engine would otherwise expose the legacy
    -- native Morrowind effect arrays of our 79 custom-alchemy ingredients.
    -- Replace those arrays with one inert marker. The actual Requiem matrix is
    -- scripts/Requiem/alchemy_mvp_data.lua and is unaffected.
    if nativePrototype and tooltipCfg.neutralizeRequiemAlchemy ~= false then
        for id, _ in pairs(alchemyData.ingredients or {}) do
            if not processed[lower(id)] and content.ingredients.records[id] then
                processed[lower(id)] = true
                local ok, reason = setAlchemyMarker(id)
                if ok then
                    alchemyMarked = alchemyMarked + 1
                else
                    failed = failed + 1
                    if requiemDebugEnabled() then print(string.format('%sALCHEMY MARKER FAILED | id=%s | reason=%s', TAG, tostring(id), tostring(reason))) end
                end
            end
        end
    end

    -- fWortChanceValue=0 makes every native INGR effect visible. To make that
    -- safe, never leave an effect-bearing ingredient outside Requiem authority.
    -- Unknown records are deliberately not guessed into Food/Alchemy; instead
    -- they receive an inert unsupported marker and are logged for a future patch.
    if nativePrototype and tooltipCfg.strictIngredientAuthority ~= false then
        for _, record in pairs(content.ingredients.records) do
            local id = tostring(record and record.id or '')
            local key = lower(id)
            if id ~= '' and not processed[key] then
                processed[key] = true
                local effectCount = 0
                pcall(function() effectCount = #(record.effects or {}) end)
                if effectCount > 0 then
                    local ok, reason = setUnsupportedIngredientMarker(id)
                    if ok then
                        unsupportedMarked = unsupportedMarked + 1
                        if unsupportedLogged < 24 then
                            unsupportedLogged = unsupportedLogged + 1
                            if requiemDebugEnabled() then print(string.format('%sUNSUPPORTED INGR NEUTRALIZED | id=%s', TAG, id)) end
                        end
                    else
                        failed = failed + 1
                        if requiemDebugEnabled() then print(string.format('%sUNSUPPORTED MARKER FAILED | id=%s | reason=%s', TAG, id, tostring(reason))) end
                    end
                else
                    unsupportedEffectless = unsupportedEffectless + 1
                end
            end
        end
    end

    if requiemDebugEnabled() then print(string.format(
        '[Requiem:IngredientClassification] v0.96z81bu READY | catalog=%d | effectOverridesApplied=%d | food=%d | nativeFoodDisplay=%d | displayProfiles=%d | alchemyNativeMarkers=%d | unsupportedMarkers=%d | unsupportedEffectless=%d | gemstone=%d | smithingResource=%d | craftingResource=%d | missing=%d | failed=%d | nativeTooltipAuthority=%s | recordType=INGR',
        tonumber((catalog.counts or {}).total) or 0,
        cleared, food, foodDisplay,
        (function() local n=0 for _ in pairs(registeredDisplayEffects) do n=n+1 end return n end)(),
        alchemyMarked, unsupportedMarked, unsupportedEffectless,
        gemstone, smithingResource, craftingResource, missing, failed,
        tostring(nativePrototype)
    )) end
end

return {
    engineHandlers = {
        onContentFilesLoaded = onContentFilesLoaded,
    },
}
