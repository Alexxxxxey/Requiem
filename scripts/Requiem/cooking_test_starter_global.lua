---@omw-context global
-- Morrowind Requiem v0.96z81bh cooking + food-effects + raw-meat poisoning test starter.
-- Grants only the raw ingredients used by the first cooking recipe pass.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local world = require('openmw.world')
local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')
local data = require('scripts.Requiem.cooking_data')

local Actor = types.Actor
local cfg = ((balance.cooking or {}).testBootstrap or {})
local TAG = '[Requiem:CookingTest] '

local function ensure(inv, id, target)
    local have = tonumber(inv:countOf(id)) or 0
    if have >= target then return 0 end
    local add = target - have
    local ok, obj = pcall(world.createObject, id, add)
    if not ok or not obj then
        if requiemDebugEnabled() then print(string.format('%sSKIP | id=%s | error=%s', TAG, tostring(id), tostring(obj))) end
        return 0
    end
    local moved = pcall(obj.moveInto, obj, inv)
    if not moved then pcall(obj.remove, obj); return 0 end
    return add
end

local function onPlayerAdded(player)
    if cfg.enabled ~= true or not player then return end
    local inv = Actor.inventory(player)
    if not inv then return end
    local target = math.max(1, math.floor(tonumber(cfg.countPerIngredient) or 3))
    local added = 0
    local seen = {}
    for _, recipe in ipairs(data.recipes or {}) do
        for _, req in ipairs(recipe.ingredients or {}) do
            local id = string.lower(tostring(req.recordId or ''))
            if id ~= '' and not seen[id] then
                seen[id] = true
                added = added + ensure(inv, id, target)
            end
        end
    end
    -- Relevant food-effect fixtures only: one Flour and one Vegan source.
    added = added + ensure(inv, 'ingred_bread_01', target)
    added = added + ensure(inv, 'ingred_ash_yam_01', target)
    if requiemDebugEnabled() then print(string.format('%sREADY | v0.96z81bh | recipes=%d | rawTargetEach=%d | added=%d | foodCategories=meat,insect,flour,vegan', TAG, #(data.recipes or {}), target, added)) end
end

return { engineHandlers = { onPlayerAdded = onPlayerAdded } }
