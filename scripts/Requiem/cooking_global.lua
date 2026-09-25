---@omw-context global
-- Morrowind Requiem v0.96z81bg — authoritative cooking transaction handler.
-- Supports ordinary ingredients[] recipes now, so complex dishes can be added
-- later without changing UI or transaction architecture.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local world = require('openmw.world')
local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')
local data = require('scripts.Requiem.cooking_data')

local Actor = types.Actor
local Player = types.Player
local cfg = balance.cooking or {}
local TAG = '[Requiem:CookingGlobal] '

local function lower(v) return string.lower(tostring(v or '')) end

local function normalizedIngredients(recipe)
    local out = {}
    for _, req in ipairs(type(recipe and recipe.ingredients) == 'table' and recipe.ingredients or {}) do
        local id = lower(req and req.recordId)
        local count = math.max(0, math.floor(tonumber(req and req.count) or 0))
        if id ~= '' and count > 0 then out[#out+1] = { recordId=id, count=count } end
    end
    return out
end

local function countOf(inv, recordId)
    local ok, count = pcall(inv.countOf, inv, recordId)
    return ok and math.max(0, tonumber(count) or 0) or 0
end

local function removeCount(inv, recordId, count)
    local remaining = math.max(0, math.floor(tonumber(count) or 0))
    if remaining <= 0 then return true end
    local okList, list = pcall(inv.findAll, inv, recordId)
    if not okList or not list then return false end
    for _, object in ipairs(list) do
        if remaining <= 0 then break end
        local available = math.max(0, math.floor(tonumber(object.count) or 0))
        local take = math.min(available, remaining)
        if take > 0 then
            local ok, result = pcall(object.remove, object, take)
            if not ok or result == false then return false end
            remaining = remaining - take
        end
    end
    return remaining <= 0
end

local function refund(inv, ingredients)
    for _, req in ipairs(ingredients or {}) do
        local okObj, object = pcall(world.createObject, req.recordId, req.count)
        if okObj and object then pcall(object.moveInto, object, inv) end
    end
end

local function reply(actor, token, ok, payload)
    if not actor then return end
    payload = payload or {}
    payload.token = token
    payload.ok = ok == true
    actor:sendEvent('RequiemCookingCraftResult', payload)
end

local function onCraft(dataIn)
    local actor = dataIn and dataIn.actor
    local token = tonumber(dataIn and dataIn.token) or 0
    if not actor or not Player.objectIsInstance(actor) then return end
    if cfg.enabled == false then return reply(actor, token, false, {reason='disabled'}) end

    local recipe = data.byKey[lower(dataIn and dataIn.recipeKey)]
    if not recipe then return reply(actor, token, false, {reason='unknown_recipe'}) end

    local ingredients = normalizedIngredients(recipe)
    if #ingredients == 0 then return reply(actor, token, false, {reason='invalid_recipe'}) end
    local inv = Actor.inventory(actor)
    if not inv then return reply(actor, token, false, {reason='inventory_missing'}) end

    for _, req in ipairs(ingredients) do
        local have = countOf(inv, req.recordId)
        if have < req.count then
            return reply(actor, token, false, {
                reason='ingredient_missing', ingredientId=req.recordId, have=have, need=req.count,
            })
        end
    end

    local consumed = {}
    for _, req in ipairs(ingredients) do
        if not removeCount(inv, req.recordId, req.count) then
            refund(inv, consumed)
            return reply(actor, token, false, {reason='consume_failed', ingredientId=req.recordId})
        end
        consumed[#consumed+1] = req
    end

    local resultCount = math.max(1, math.floor(tonumber(recipe.resultCount) or 1))
    local okCreate, object = pcall(world.createObject, recipe.resultId, resultCount)
    if not okCreate or not object then
        refund(inv, consumed)
        return reply(actor, token, false, {reason='create_failed', resultId=recipe.resultId})
    end
    local okMove, moveResult = pcall(object.moveInto, object, inv)
    if not okMove or moveResult == false then
        pcall(object.remove, object)
        refund(inv, consumed)
        return reply(actor, token, false, {reason='move_failed', resultId=recipe.resultId})
    end

    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sCRAFT | recipe=%s | result=%s x%d | ingredients=%d',
            TAG, tostring(recipe.key), tostring(recipe.resultId), resultCount, #ingredients)) end
    end
    return reply(actor, token, true, {
        recipeKey=recipe.key,
        resultId=recipe.resultId,
        resultCount=resultCount,
    })
end

if requiemDebugEnabled() then print(TAG .. 'v0.96z81bg READY | ingredients[] recipes | no skill/perk/tool requirements | authoritative inventory transaction') end

return { eventHandlers = { RequiemCookingCraft = onCraft } }
