-- Native restacking loses individual identity. Allocate claims in the same
-- order for inventory marks and for the guard's actual confiscation.
local M = {}

function M.prioritize(items, victims)
    table.sort(items, function(a, b)
        local first = victims[a.owner.recordId or ''] ~= nil
        local second = victims[b.owner.recordId or ''] ~= nil
        if first ~= second then return first end
        return a.id < b.id
    end)
end

function M.carriedCounts(inventory, claims)
    local result = {}
    if not next(claims) then return result end
    local byRecord = {}
    for _, item in ipairs(inventory:getAll()) do
        local id = item.recordId
        if item.count > 0 and claims[id] then
            local stacks = byRecord[id] or {}
            stacks[#stacks+1] = item
            byRecord[id] = stacks
        end
    end
    for id, stacks in pairs(byRecord) do
        local victims = claims[id]
        local remaining = 0
        for _, count in pairs(victims) do remaining = remaining + count end
        M.prioritize(stacks, victims)
        for _, item in ipairs(stacks) do
            local count = math.min(remaining, item.count)
            if count <= 0 then break end
            result[item.id] = count
            remaining = remaining - count
        end
    end
    return result
end

return M
