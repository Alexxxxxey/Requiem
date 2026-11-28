-- Morrowind Requiem v0.53
-- Read-only helper used by combat/armor scripts in any local actor context.
-- Supports both legacy per-instance ledger entries and stack-safe generated
-- record variants. Use getCopy() because storage table values are readonly
-- wrappers when read through get().

local storage = require('openmw.storage')
local poisonCache = require('scripts.Requiem.weapon_poison_cache')
local section = storage.globalSection('RequiemSmithingUpgradeCache')

local M = {}

local function tableCopy(key)
    local ok, value = pcall(function() return section:getCopy(key) end)
    if ok and type(value) == 'table' then return value end
    return nil
end

function M.entry(item)
    if not item then return nil end

    local objectId
    if type(item) ~= 'string' then
        local ok, id = pcall(function() return item.id end)
        if ok then objectId = id end
    end
    if objectId ~= nil then
        local entries = tableCopy('entries')
        local e = entries and entries[tostring(objectId)] or nil
        if e then return e end
    end

    local variants = tableCopy('variants')
    if variants then
        local id = M.sourceRecordId(item)
        local e = variants[id]
        if not e and id ~= '' then e = variants[string.lower(id)] end
        if e then return e end
    end

    return nil
end

-- A poison-isolated weapon retains the native record of its source, including
-- an existing tempered variant. Read both objects and native record views:
-- combat, pricing and equipment metadata also pass records or record IDs.
function M.sourceRecordId(value)
    if value == nil then return '' end
    local source = poisonCache.sourceRecordId(value)
    if source then return tostring(source) end
    if type(value) == 'string' then return value end
    local ok, id = pcall(function() return value.recordId end)
    if ok and id then return tostring(id) end
    ok, id = pcall(function() return value.id end)
    return ok and id and tostring(id) or ''
end

function M.multiplier(item)
    local e = M.entry(item)
    local value = e and tonumber(e.multiplier) or 1.0
    if not value or value < 1.0 then return 1.0 end
    return value
end

function M.originalRecordId(item)
    local e = M.entry(item)
    local id = e and (e.originalRecordId or e.recordId) or M.sourceRecordId(item)
    return id and id ~= '' and id or nil
end

return M
