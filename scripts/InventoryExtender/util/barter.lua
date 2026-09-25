-- Inventory Extender util/barter.lua compatibility override for Morrowind Requiem v0.92s.
--
-- Inventory Extender 1.1.0 is MIT licensed. Requiem owns barter pricing and
-- negotiation through I.RequiemEconomyTrade. This compatibility module keeps
-- IE's expected exports but deliberately contains NO Mercantile, Personality,
-- Luck, fatigue, item-condition, or random-haggle fallback path.

print = require('scripts.Requiem.debug_log').print

local types = require('openmw.types')
local I = require('openmw.interfaces')
local equipmentStats = require('scripts.Requiem.equipment_stats')

local PREFIX = '[Requiem:EconomyHaggleBridge] '
local Weapon = types.Weapon
local Armor = types.Armor

print(PREFIX .. 'VFS_OVERRIDE_LOADED|v0.92s|target=scripts/InventoryExtender/util/barter.lua|fallback=STAT_FREE|haggle=RequiemBridge')

local function fallbackHaggle(_, playerOffer, merchantOffer)
    -- Emergency compatibility only. If Requiem's interface is unavailable,
    -- the player can accept the displayed price or choose a worse deal, but
    -- cannot invoke vanilla Mercantile RNG by changing the price in their favor.
    return playerOffer <= merchantOffer, 0
end

local function haggle(npc, playerOffer, merchantOffer)
    local bridge = I.RequiemEconomyTrade
    if bridge and type(bridge.resolveHaggle) == 'function' then
        local ok, handled, accepted, skillGain = pcall(bridge.resolveHaggle, npc, playerOffer, merchantOffer)
        if ok and handled == true then
            print(PREFIX .. 'DELEGATED|merchant=' .. tostring(npc and npc.recordId or '-')
                .. '|playerOffer=' .. tostring(playerOffer)
                .. '|merchantOffer=' .. tostring(merchantOffer)
                .. '|accepted=' .. tostring(accepted == true)
                .. '|skillGain=0|Mercantile=RETIRED')
            -- Always return zero native skill gain. Requiem awards Speechcraft
            -- use XP only after IE_BarterFinalized confirms the transaction.
            return accepted == true, 0
        end
        if not ok then
            print(PREFIX .. 'BRIDGE_ERROR|' .. tostring(handled))
        else
            print(PREFIX .. 'FALLBACK|reason=not-handled|merchant=' .. tostring(npc and npc.recordId or '-'))
        end
    else
        print(PREFIX .. 'FALLBACK|reason=interface-unavailable|merchant=' .. tostring(npc and npc.recordId or '-'))
    end
    return fallbackHaggle(npc, playerOffer, merchantOffer)
end

local function baseValue(item, count)
    if not item then return 0 end
    local ok, record = pcall(function() return item.type.record(item) end)
    if not ok or not record then return 0 end
    local unitValue = math.max(0, tonumber(record.value) or 0)
    if (Weapon and Weapon.objectIsInstance(item)) or (Armor and Armor.objectIsInstance(item)) then
        unitValue = math.max(0, tonumber(equipmentStats.getRequiemValue(item)) or unitValue)
    end
    return unitValue * math.max(0, math.floor(tonumber(count) or 0))
end

local function updateOffer(ctx)
    local state = ctx and ctx.barterState
    local merchant = ctx and ctx.windowArgs and ctx.windowArgs.Trade
    if not state or not merchant then return end

    -- Requiem's player script immediately replaces this emergency 1:1 value
    -- with its authoritative Speechcraft price. Keeping this function stat-free
    -- prevents any frame/order fallback from resurrecting retired Mercantile.
    local merchantOffer = 0
    for _, data in pairs(type(state.buying) == 'table' and state.buying or {}) do
        merchantOffer = merchantOffer - baseValue(data.item, data.count)
    end
    for _, data in pairs(type(state.selling) == 'table' and state.selling or {}) do
        merchantOffer = merchantOffer + baseValue(data.item, data.count)
    end

    local diff = merchantOffer - (state.currentMerchantOffer or 0)
    state.currentMerchantOffer = merchantOffer
    state.currentBalance = (state.currentBalance or 0) + diff
end

return {
    haggle = haggle,
    updateOffer = updateOffer,
}
