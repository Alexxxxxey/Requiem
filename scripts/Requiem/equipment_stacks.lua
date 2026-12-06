-- Evidence for an engine restack when an equipped instance is removed.
local Actor = require('openmw.types').Actor
local self = require('openmw.self')
local M = {}

function M.counts(recordId)
    local counts = {}
    for _, item in ipairs(Actor.inventory(self):findAll(recordId)) do
        counts[item.id] = item.count
    end
    return counts
end

function M.mergedInto(before, id, after)
    if after[id] or not before[id] then return nil end
    local target
    for other, count in pairs(before) do
        if other ~= id and after[other] ~= count then
            if target or after[other] ~= count + before[id] then return nil end
            target = other
        end
    end
    for other in pairs(after) do
        if not before[other] then return nil end
    end
    return target
end

return M
