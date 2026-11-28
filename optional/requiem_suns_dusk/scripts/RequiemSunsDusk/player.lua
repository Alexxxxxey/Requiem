---@omw-context player
-- Optional Requiem / Sun's Dusk gameplay patch. Presentation stays in core.
--
-- This file has zero hard dependencies on Sun's Dusk. It only touches that mod
-- after the player-side I.SunsDusk interface is actually present and its API is
-- the reviewed version. Without Sun's Dusk installed, the script stays inert.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local I = require('openmw.interfaces')
local self = require('openmw.self')
local types = require('openmw.types')
local cfg = require('scripts.RequiemSunsDusk.balance_config')
local effects = require('scripts.RequiemSunsDusk.effects')
local cookingData = require('scripts.Requiem.cooking_data')
local ingredientDb = require('scripts.Requiem.ingredient_database')

local TAG = '[Requiem:SunsDuskCompat] '
local Static = types.Static
local Light = types.Light
local Activator = types.Activator

local active = false
local incompatible = false
local apiVersion = 0
local sdApi = nil
local sdGlobals = nil
local registeredCooked = 0
local detectionLogged = false
local retryTimer = 0.0
local INNKEEPER_COOKING_MARKER = 'startcooking_dummy'
local innkeeperMarkerWasPresent = false
local originalGetFoodValue = nil
local hungerGateInstalled = false
local filteredIngredientEntries = 0
local hookedGlobals

local function lower(v) return string.lower(tostring(v or '')) end

local function copyTable(value, seen)
    if type(value) ~= 'table' then return value end
    seen = seen or {}
    if seen[value] then return seen[value] end
    local out = {}
    seen[value] = out
    for k, v in pairs(value) do out[copyTable(k, seen)] = copyTable(v, seen) end
    return out
end

local function objectIs(kind, object)
    if not kind or type(kind.objectIsInstance) ~= 'function' then return false end
    local ok, yes = pcall(kind.objectIsInstance, object)
    return ok and yes == true
end

local function sunDuskObjectType(object)
    if objectIs(Static, object) then return 'Static' end
    if objectIs(Light, object) then return 'Light' end
    if objectIs(Activator, object) then return 'Activator' end
    return nil
end

local function fallbackCookingTarget(object)
    local id = lower(object and object.recordId)
    if id == '' then return false end
    for _, token in ipairs(cfg.cookingStationFallbackBlacklist or {}) do
        token = lower(token)
        if token ~= '' and id:find(token, 1, true) then return false end
    end
    if id:match('^sd_wood_%d_lit$') then return true end
    for _, token in ipairs(cfg.cookingStationFallbackPatterns or {}) do
        token = lower(token)
        if token ~= '' and id:find(token, 1, true) then return true end
    end
    return false
end

local function isCookingTarget(object)
    if cfg.useSunDuskCookingStations == false then return false end
    if not active or not object then return false end
    local objectType = sunDuskObjectType(object)
    if not objectType then return false end

    -- Prefer the live Sun's Dusk classifier. If a future internal refactor stops
    -- exporting it, mirror the public 1.9.8 station tokens so Requiem world
    -- interaction remains usable (e.g. in_nord_fireplace_01).
    local fn = sdGlobals and sdGlobals.G_isCookingActivator or nil
    if type(fn) == 'function' then
        local ok, yes = pcall(fn, object, objectType)
        if ok and yes == true then return true end
    end
    return fallbackCookingTarget(object)
end

local function getFoodData(recordId)
    if not active or not sdApi or type(sdApi.isConsumable) ~= 'function' then return nil end
    local ok, data = pcall(sdApi.isConsumable, lower(recordId))
    if not ok or type(data) ~= 'table' then return nil end
    return data
end

local function getHungerRestore(recordId)
    local data = getFoodData(recordId)
    local value = data and tonumber(data.foodValue) or nil
    if not value or value == 0 then return nil end
    return math.floor(value * 200 + 0.5)
end

local function sanitizeRegisteredCooked(source)
    local out = copyTable(source)
    -- Sun's Dusk is the need-meter authority only. Requiem owns food typing,
    -- nutrient effects, raw-meat safety and cooking semantics.
    out.consumeCategory = nil
    out.isToxic = false
    out.isGreenPact = false
    out.ingredientClass = nil
    out.primaryEffect = nil
    out.secondaryEffect = nil
    out.thirdEffect = nil
    out.shortBuff = nil
    out.longBuff = nil
    out.dynamicEffects = nil
    out.timestamp = nil
    out.isCookedMeal = true
    if cfg.tooltipHungerOnly ~= false then
        -- Requiem food keeps only Sun's Dusk Hunger contribution. Hydration,
        -- tiredness, warmth and its secondary long-lasting food values are not
        -- part of the Requiem food contract.
        out.drinkValue = 0
        out.drinkValue2 = nil
        out.wakeValue = 0
        out.wakeValue2 = nil
        out.warmthValue = 0
        out.warmthValue2 = nil
        out.foodValue2 = nil
    end
    return out
end

local function isIngredientRecord(recordId)
    local ok, record = pcall(function() return types.Ingredient.records[lower(recordId)] end)
    return ok and record ~= nil
end

local function enforceRequiemFoodDatabaseAuthority()
    if not sdGlobals or type(sdGlobals.dbConsumables) ~= 'table' then return 0 end
    local removed = 0
    local removeIds = {}
    for recordId, data in pairs(sdGlobals.dbConsumables) do
        local id = lower(recordId)
        if isIngredientRecord(id) then
            if not ingredientDb.isFood(id) then
                -- Sun's Dusk ships a broad consumable database (including some
                -- crafting/alchemy materials). Requiem classification is the
                -- sole authority for which INGR records are food. Removing the
                -- entry also prevents Sun's Dusk from drawing any food tooltip
                -- section for things such as ores or other non-food ingredients.
                removeIds[#removeIds + 1] = recordId
            elseif type(data) == 'table' then
                -- For actual Requiem food keep only Hunger from Sun's Dusk. Raw
                -- Meat, Toxic, Green Pact and cooking-class labels are Requiem-
                -- owned and therefore cleared from the Sun's Dusk data itself.
                data.consumeCategory = nil
                data.isToxic = false
                data.isGreenPact = false
                data.ingredientClass = nil
                if cfg.tooltipHungerOnly ~= false then
                    data.drinkValue = 0
                    data.drinkValue2 = nil
                    data.wakeValue = 0
                    data.wakeValue2 = nil
                    data.warmthValue = 0
                    data.warmthValue2 = nil
                    data.foodValue2 = nil
                end
            end
        end
    end
    for _, recordId in ipairs(removeIds) do
        sdGlobals.dbConsumables[recordId] = nil
        removed = removed + 1
    end
    filteredIngredientEntries = removed
    return removed
end

local function installRequiemHungerGate()
    if hungerGateInstalled or not sdGlobals then return hungerGateInstalled end
    local fn = sdGlobals.G_getFoodValue
    if type(fn) ~= 'function' then return false end
    originalGetFoodValue = fn
    sdGlobals.G_getFoodValue = function(item, ...)
        local id = item and lower(item.recordId) or ''
        -- Sun's Dusk normally grants a small fallback food value to arbitrary
        -- Ingredient records. Requiem explicitly forbids that: only records in
        -- our Food classification may restore Hunger.
        if id == '' or not ingredientDb.isFood(id) then return nil end
        return originalGetFoodValue(item, ...)
    end
    hungerGateInstalled = true
    return true
end

local function registerCookedFoods()
    if cfg.registerRequiemCookedFoods == false then return 0 end
    if not sdApi or type(sdApi.addConsumable) ~= 'function' or type(sdApi.isConsumable) ~= 'function' then return 0 end
    local count = 0
    for _, recipe in ipairs(cookingData.recipes or {}) do
        if recipe.createResult == true then
            local req = recipe.ingredients and recipe.ingredients[1] or nil
            local sourceId = req and lower(req.recordId) or ''
            local resultId = lower(recipe.resultId)
            if sourceId ~= '' and resultId ~= '' then
                local okSource, sourceData = pcall(sdApi.isConsumable, sourceId)
                if okSource and type(sourceData) == 'table' then
                    local data = sanitizeRegisteredCooked(sourceData)
                    local okAdd, err = pcall(sdApi.addConsumable, resultId, data)
                    if okAdd then
                        count = count + 1
                    elseif cfg.debugLogging ~= false then
                        if requiemDebugEnabled() then print(string.format('%sREGISTER FAILED | result=%s | %s', TAG, resultId, tostring(err))) end
                    end
                elseif cfg.debugLogging ~= false then
                    if requiemDebugEnabled() then print(string.format('%sREGISTER SKIPPED | result=%s | source=%s unavailable in Sun\'s Dusk DB', TAG, resultId, sourceId)) end
                end
            end
        end
    end
    return count
end

local function applyRuntimeOverrides()
    local g = sdGlobals
    if not g then return end

    effects.attach(g)

    enforceRequiemFoodDatabaseAuthority()
    installRequiemHungerGate()

    if cfg.disableSunDuskRawMeatDisease ~= false then
        g.RAW_MEAT_DISEASE_CHANCE = 0
    end
    if cfg.disableSunDuskToxicity ~= false then
        g.NEEDS_HUNGER_TOXICITY = false
    end
    if cfg.disableSunDuskFoodRaceModifiers ~= false then
        g.NEEDS_RACES_HUNGER = false
        g.NEEDS_HUNGER_VW = 'Disable'
    end
    if cfg.disableSunDuskNourishment ~= false then
        g.NEEDS_HUNGER_NOURISHMENT = false
    end
    if cfg.disableSunDuskFoodHealing ~= false then
        g.FOOD_HEALS = 'Disable'
    end

    if cfg.disableSunDuskCooking ~= false then
        -- Keep G_isCookingActivator alive: Requiem reuses Sun's Dusk's excellent
        -- station classifier, but removes both ways its own Cooking UI can open.
        if type(g.G_worldInteractions) == 'table' then
            g.G_worldInteractions.cooking = nil
        end
        if type(g.G_onFrameJobsSluggish) == 'table' then
            g.G_onFrameJobsSluggish.onFrameCookingJobs = nil
        end
    end
end

local function activateIfAvailable()
    if active or incompatible or cfg.enabled == false then return active end
    local api = I.SunsDusk
    if not api then
        if not detectionLogged and cfg.debugLogging ~= false then
            detectionLogged = true
            if requiemDebugEnabled() then print(TAG .. 'NOT DETECTED | adapter inactive; Requiem standalone behaviour unchanged') end
        end
        return false
    end

    local version = tonumber(api.version) or 0
    if version ~= cfg.apiVersion then
        incompatible = true
        print(string.format('%sDETECTED BUT DISABLED | api=%d | reviewed=%d', TAG, version, cfg.apiVersion))
        return false
    end

    local okGlobals, globals = pcall(api.getGlobals)
    if not okGlobals or type(globals) ~= 'table' then
        incompatible = true
        if requiemDebugEnabled() then print(TAG .. 'DETECTED BUT DISABLED | getGlobals unavailable') end
        return false
    end

    sdApi = api
    sdGlobals = globals
    apiVersion = version
    applyRuntimeOverrides()
    active = true
    if hookedGlobals ~= globals then
        -- Public modding registries: reapply after settings/imports and save load.
        for _, key in ipairs({'G_onLoadJobs', 'G_settingsChangedJobs'}) do
            if type(globals[key]) == 'table' then
                table.insert(globals[key], function()
                    applyRuntimeOverrides()
                    registeredCooked = registerCookedFoods()
                end)
            end
        end
        hookedGlobals = globals
    end
    registeredCooked = registerCookedFoods()
    if type(sdApi.refreshNeeds) == 'function' then pcall(sdApi.refreshNeeds) end

    if requiemDebugEnabled() then print(string.format('%sACTIVE | api=%d | cookedRegistered=%d | effectsSuppressed=%s | sunDuskCookingDisabled=%s | innkeeperRedirect=%s | rawDiseaseDisabled=%s | foodClassification=REQUIEM | filteredIngredients=%d | hungerGate=%s',
        TAG, apiVersion, registeredCooked,
        tostring(cfg.suppressPlayerEffects),
        tostring(cfg.disableSunDuskCooking ~= false),
        tostring(cfg.redirectInnkeeperCookingToRequiem ~= false),
        tostring(cfg.disableSunDuskRawMeatDisease ~= false), filteredIngredientEntries, tostring(hungerGateInstalled))) end
    return true
end

local function redirectInnkeeperCooking()
    if not active or cfg.disableSunDuskCooking == false or cfg.redirectInnkeeperCookingToRequiem == false then return end

    local okSpells, spells = pcall(types.Actor.spells, self)
    if not okSpells or not spells then return end

    -- ActorSpells is iterable; it is not a record-id keyed Lua table. Mirror the
    -- exact detection style used by Sun's Dusk itself.
    local present = false
    for _, spell in pairs(spells) do
        if lower(spell and spell.id) == INNKEEPER_COOKING_MARKER then
            present = true
            break
        end
    end
    if not present then
        innkeeperMarkerWasPresent = false
        return
    end
    if innkeeperMarkerWasPresent then return end
    innkeeperMarkerWasPresent = true

    -- Sun's Dusk uses this technical spell as the bridge from its publican
    -- dialogue topic to its cooking menu. Requiem disables the original menu
    -- opener, consumes the same marker and opens Requiem Cooking instead.
    pcall(function() spells:remove(INNKEEPER_COOKING_MARKER) end)
    local cooking = I.RequiemCooking
    if cooking and type(cooking.open) == 'function' then
        local ok, err = pcall(cooking.open, {
            source = 'suns-dusk-innkeeper',
            replaceMode = true,
        })
        if cfg.debugLogging ~= false then
            if ok then
                if requiemDebugEnabled() then print(TAG .. "INNKEEPER COOKING REDIRECT | Sun's Dusk dialogue topic -> Requiem Cooking") end
            else
                if requiemDebugEnabled() then print(TAG .. 'INNKEEPER COOKING REDIRECT FAILED | ' .. tostring(err)) end
            end
        end
    elseif cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(TAG .. 'INNKEEPER COOKING REDIRECT FAILED | I.RequiemCooking unavailable') end
    end
end

local function onActive()
    detectionLogged = false
    activateIfAvailable()
end

local function onUpdate(dt)
    if cfg.enabled == false or incompatible then return end
    if not active then
        retryTimer = retryTimer - (tonumber(dt) or 0)
        if retryTimer <= 0 then
            retryTimer = cfg.detectionRetrySeconds
            activateIfAvailable()
        end
    end
    redirectInnkeeperCooking()
end

return {
    interfaceName = 'RequiemSunsDuskGameplay',
    interface = {
        version = 1,
        isActive = function() return active end,
        getApiVersion = function() return apiVersion end,
        isCookingTarget = isCookingTarget,
        getFoodData = getFoodData,
        getHungerRestore = getHungerRestore,
    },
    engineHandlers = {
        onActive = onActive,
        onUpdate = onUpdate,
        onLoad = function()
            innkeeperMarkerWasPresent = false
            retryTimer = 0
            if active then applyRuntimeOverrides() end
        end,
    },
}
