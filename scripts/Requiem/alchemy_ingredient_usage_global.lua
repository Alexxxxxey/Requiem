---@omw-context global
-- Morrowind Requiem v0.96z80p: ingredient tasting / knowledge bridge.
-- Supported Requiem alchemy ingredients are consumed by this handler so their
-- legacy vanilla effect list cannot leak into the custom ingredient matrix.
-- Tasting reveals only slot 1; higher-slot discovery is handled separately.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local types = require('openmw.types')
local I = require('openmw.interfaces')
local data = require('scripts.Requiem.alchemy_mvp_data')
local balance = require('scripts.Requiem.balance_config')

local core = require('openmw.core')
local catalog = require('scripts.Requiem.potion_catalog')
local Ingredient = types.Ingredient
local Player = types.Player
local cfg = balance.alchemyMvp or {}
local TAG = '[Requiem:AlchemyKnowledge] '

local function lower(v)
    return string.lower(tostring(v or ''))
end

local function consumeOne(item)
    local ok, result = pcall(item.remove, item, 1)
    if not ok then return false, tostring(result) end
    return result ~= false, result == false and 'remove-returned-false' or nil
end

local function register()
    if cfg.enabled ~= true then return end
    if not I.ItemUsage or type(I.ItemUsage.addHandlerForType) ~= 'function' then
        if requiemDebugEnabled() then print(TAG .. 'WARNING | ItemUsage unavailable; ingredient tasting disabled') end
        return
    end

    I.ItemUsage.addHandlerForType(Ingredient, function(item, actor)
        if not actor or not Player.objectIsInstance(actor) then return end

        local recordId = lower(item and item.recordId)
        local row = data.get(recordId)
        if not row then
            -- Not one of Requiem's 79 alchemy ingredients: leave native use alone
            -- (food and resource routing depends on this behaviour).
            return
        end

        local first = row.effects and row.effects[1] or nil
        if not first or not core.magic.spells.records[catalog.tasteSpellId(first.key)] then return false end

        local consumed, err = consumeOne(item)
        if not consumed then
            if requiemDebugEnabled() then print(string.format('%sTASTE FAILED | ingredient=%s | reason=%s', TAG, recordId, tostring(err or 'unknown'))) end
            return false
        end

        actor:sendEvent('RequiemAlchemyIngredientTasted', {
            recordId = recordId,
            slot = 1,
            effectKey = first.key,
        })

        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(string.format('%sTASTE | ingredient=%s | revealSlot=1 | effect=%s', TAG, recordId, tostring(first.key))) end
        end

        -- Suppress native ingredient use. Requiem has its own effect matrix, so
        -- applying the legacy ESM first effect here would reveal/apply the wrong
        -- gameplay effect for many ingredients.
        return false
    end)

    if requiemDebugEnabled() then print(TAG .. 'ITEM USAGE READY | Requiem ingredients reveal slot 1 on tasting') end
end

register()
return {}
