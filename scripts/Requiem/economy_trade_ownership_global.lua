---@omw-context global
-- Morrowind Requiem v0.96z75c merchant-purchase ownership authority.
--
-- OpenMW intentionally clears owner/faction data when an item is inserted into
-- an inventory. Requiem restores NPC ownership after a successful barter sale.
-- This makes player-sold merchandise genuinely belong to the merchant while it
-- remains in the merchant's inventory. If the player later buys the item back,
-- OpenMW's normal inventory transfer clears ownership again automatically.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local I = require('openmw.interfaces')
local world = require('openmw.world')
local types = require('openmw.types')

local Actor = types.Actor
local NPC = types.NPC
local Player = types.Player
local PREFIX = '[Requiem:MerchantOwnership] '

local function number(value, fallback)
    value = tonumber(value)
    if value == nil then return fallback or 0 end
    return value
end

local function normalizeCount(value)
    return math.max(0, math.floor(number(value, 0)))
end

local function assignPurchasedOwnership(data)
    if type(data) ~= 'table' then return end
    local merchant = data.merchant
    local sold = data.sold
    if not merchant or not merchant:isValid() or not NPC.objectIsInstance(merchant) then return end
    if type(sold) ~= 'table' or next(sold) == nil then return end

    local ownerId = string.lower(tostring(merchant.recordId or ''))
    if ownerId == '' then return end
    local inventory = Actor.inventory(merchant)
    if not inventory then
        if requiemDebugEnabled() then print(PREFIX .. 'ASSIGN_FAIL|merchant=' .. ownerId .. '|reason=no-inventory') end
        return
    end

    for recordId, expectedCount in pairs(sold) do
        recordId = string.lower(tostring(recordId or ''))
        expectedCount = normalizeCount(expectedCount)
        if recordId ~= '' and expectedCount > 0 then
            local touchedStacks, touchedCount, failures = 0, 0, 0
            local okFind, items = pcall(function() return inventory:findAll(recordId) end)
            if not okFind then
                failures = failures + 1
                if requiemDebugEnabled() then print(PREFIX .. 'ASSIGN_FIND_FAIL|merchant=' .. ownerId
                    .. '|record=' .. recordId .. '|error=' .. tostring(items)) end
            elseif items then
                for _, item in ipairs(items) do
                    if item and item:isValid() then
                        local okSet, err = pcall(function()
                            item.owner.recordId = ownerId
                        end)
                        if okSet then
                            touchedStacks = touchedStacks + 1
                            touchedCount = touchedCount + normalizeCount(item.count)
                        else
                            failures = failures + 1
                            if requiemDebugEnabled() then print(PREFIX .. 'ASSIGN_ITEM_FAIL|merchant=' .. ownerId
                                .. '|record=' .. recordId .. '|error=' .. tostring(err)) end
                        end
                    end
                end
            end

            if requiemDebugEnabled() then print(PREFIX .. 'OWNERSHIP_ASSIGNED|merchant=' .. ownerId
                .. '|record=' .. recordId
                .. '|sold=' .. tostring(expectedCount)
                .. '|ownedStacks=' .. tostring(touchedStacks)
                .. '|ownedCount=' .. tostring(touchedCount)
                .. '|failures=' .. tostring(failures)
                .. '|basket=' .. tostring(data.basket or '-')) end
        end
    end
end


local function accuseStolenProperty(data)
    if type(data) ~= 'table' then return end
    local player, merchant = data.player, data.merchant
    if not player or not player:isValid() or not merchant or not merchant:isValid()
        or not NPC.objectIsInstance(merchant) then return end
    if not I.Crimes or type(I.Crimes.commitCrime) ~= 'function' then
        if requiemDebugEnabled() then print(PREFIX .. 'OWN_PROPERTY_CRIME_FAIL|reason=crime-interface-unavailable') end
        return
    end
    local offense = Player.OFFENSE_TYPE and Player.OFFENSE_TYPE.Theft
    if offense == nil then
        if requiemDebugEnabled() then print(PREFIX .. 'OWN_PROPERTY_CRIME_FAIL|reason=theft-offense-unavailable') end
        return
    end
    local value = math.max(1, normalizeCount(data.value))
    local ok, result = pcall(I.Crimes.commitCrime, player, {
        type = offense,
        arg = value,
        victim = merchant,
        victimAware = true,
    })
    if requiemDebugEnabled() then print(PREFIX .. 'OWN_PROPERTY_CRIME|merchant=' .. tostring(merchant.recordId or '-')
        .. '|record=' .. tostring(data.recordId or '-')
        .. '|count=' .. tostring(normalizeCount(data.count))
        .. '|value=' .. tostring(value)
        .. '|ok=' .. tostring(ok)
        .. '|seen=' .. tostring(ok and result and result.wasCrimeSeen == true)) end
end

local function grantTestItem(data)
    if type(data) ~= 'table' then return end
    local player = data.player
    local recordId = string.lower(tostring(data.recordId or ''))
    local count = normalizeCount(data.count)
    if not player or not player:isValid() or recordId == '' or count <= 0 then return end

    local okCreate, item = pcall(function() return world.createObject(recordId, count) end)
    if not okCreate or not item then
        if requiemDebugEnabled() then print(PREFIX .. 'TEST_GRANT_FAIL|record=' .. recordId .. '|error=' .. tostring(item)) end
        return
    end
    local okMove, err = pcall(function() item:moveInto(Actor.inventory(player)) end)
    if not okMove then
        if requiemDebugEnabled() then print(PREFIX .. 'TEST_GRANT_FAIL|record=' .. recordId .. '|move=' .. tostring(err)) end
        return
    end
    if requiemDebugEnabled() then print(PREFIX .. 'TEST_GRANT|record=' .. recordId .. '|count=' .. tostring(count)) end
end

return {
    eventHandlers = {
        RequiemMerchantPurchase_AssignOwnership = assignPurchasedOwnership,
        RequiemMerchantRecognizesStolenProperty = accuseStolenProperty,
        RequiemMerchantOwnershipTestGrant = grantTestItem,
    },
}
