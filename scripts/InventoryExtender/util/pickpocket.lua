-- Morrowind Requiem v0.96z77a VFS override for Inventory Extender's pickpocket helper.
-- Inventory Extender remains the UI authority; Requiem owns visibility classes,
-- deterministic eligibility, transfer and crime semantics.

print = require('scripts.Requiem.debug_log').print

local types = require('openmw.types')
local rules = require('scripts.Requiem.pickpocket_rules')

local Pickpocket = {}
local TAG = '[Requiem:PickpocketIEBridge] '

local function valid(o)
    return o and o.isValid and o:isValid()
end

local function isEquipped(target, item)
    if not valid(target) or not valid(item) or not target.type or type(target.type.hasEquipped) ~= 'function' then return false end
    local ok, equipped = pcall(target.type.hasEquipped, target, item)
    return ok and equipped == true
end

function Pickpocket.isTarget(target)
    return target ~= nil and types.NPC.objectIsInstance(target) and not types.Actor.isDead(target)
end

function Pickpocket.createSession(player, target)
    local visibleItems = {}
    local classified = 0
    if Pickpocket.isTarget(target) then
        local inventory = target.type.inventory(target)
        if inventory then
            for _, item in ipairs(inventory:getAll()) do
                if valid(item) and types.Item.isCarriable(item) then
                    local class = rules.classify(item, isEquipped(target, item))
                    if class then
                        visibleItems[item.id] = true
                        classified = classified + 1
                    end
                end
            end
        end
    end

    print(string.format('%sSESSION|target=%s|visible=%d|randomVisibility=false|randomTake=false|randomClose=false',
        TAG, tostring(target and target.recordId or '?'), classified))

    return {
        active = true,
        resolved = false,
        requiem = true,
        targetId = target and target.id or nil,
        visibleItems = visibleItems,
    }
end

function Pickpocket.isVisible(session, item)
    return session == nil or not session.active or session.visibleItems[item.id] == true
end

-- Requiem's registered Inventory Extender row handlers intercept legitimate
-- pickpocket clicks before IE reaches these functions. Returning success here is
-- a safety net for alternate IE input paths and prevents vanilla RNG from
-- re-introducing failures after Requiem already accepted the deterministic gate.
function Pickpocket.rollTake(player, target, item, stackCount)
    return true, 100
end

function Pickpocket.rollClose(player, target)
    return true, 100
end

print(TAG .. 'VFS_OVERRIDE_LOADED|v0.96z77a|visibility=REQUIEM_CLASSES|take=DETERMINISTIC|close=SAFE')

return Pickpocket
