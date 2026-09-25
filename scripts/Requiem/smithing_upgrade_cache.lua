-- Morrowind Requiem v0.53
-- Read-only helper used by combat/armor scripts in any local actor context.
-- Supports both legacy per-instance ledger entries and stack-safe generated
-- record variants. Use getCopy() because storage table values are readonly
-- wrappers when read through get().

local storage = require('openmw.storage')
local section = storage.globalSection('RequiemSmithingUpgradeCache')

local M = {}

local function tableCopy(key)
    local ok, value = pcall(function() return section:getCopy(key) end)
    if ok and type(value) == 'table' then return value end
    return nil
end

function M.entry(item)
    if not item then return nil end

    if item.id ~= nil then
        local entries = tableCopy('entries')
        local e = entries and entries[tostring(item.id)] or nil
        if e then return e end
    end

    local variants = tableCopy('variants')
    if variants then
        local id = tostring(item.recordId or '')
        local e = variants[id]
        if not e and id ~= '' then e = variants[string.lower(id)] end
        if e then return e end
    end

    return nil
end

function M.multiplier(item)
    local e = M.entry(item)
    local value = e and tonumber(e.multiplier) or 1.0
    if not value or value < 1.0 then return 1.0 end
    return value
end

function M.originalRecordId(item)
    local e = M.entry(item)
    return e and (e.originalRecordId or e.recordId) or (item and item.recordId) or nil
end

return M
