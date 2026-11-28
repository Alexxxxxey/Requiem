-- Independent player tool slots select a grade, using its most worn carried
-- copy first. Native hand slots remain available for weapons and shields.
local types = require('openmw.types')
local M = {}

function M.kind(item)
    if not item then return nil end
    if types.Lockpick and types.Lockpick.objectIsInstance(item) then return 'lockpick' end
    if types.Probe and types.Probe.objectIsInstance(item) then return 'probe' end
end

function M.condition(item)
    local kind = M.kind(item)
    if not kind then return 0 end
    local T = kind == 'lockpick' and types.Lockpick or types.Probe
    local record = T.record(item)
    if not record then return 0 end
    local data = types.Item.itemData(item)
    local value = data and tonumber(data.condition)
    if value == nil or value < 0 then value = tonumber(record.maxCondition) or 0 end
    return math.max(0, value)
end

function M.carried(actor, item, kind)
    if not item then return false end
    local ok, carried = pcall(function()
        return item:isValid() and item.count > 0 and item.parentContainer == actor
            and M.kind(item) == kind and M.condition(item) > 0
    end)
    return ok and carried == true
end

function M.resolve(actor, kind, recordId)
    if not recordId or (kind ~= 'lockpick' and kind ~= 'probe') then return nil end
    local T = kind == 'lockpick' and types.Lockpick or types.Probe
    local inventory = types.Actor.inventory(actor)
    local best, uses
    for _, item in ipairs(inventory:getAll(T)) do
        if M.carried(actor, item, kind) and string.lower(item.recordId) == recordId then
            local condition = M.condition(item)
            if not best or condition < uses then best, uses = item, condition end
        end
    end
    return best
end

return M
