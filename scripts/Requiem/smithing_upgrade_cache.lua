-- Morrowind Requiem v0.53
-- Read-only helper used by combat/armor scripts in any local actor context.
-- Per-instance protected gear takes precedence over generated record variants.

local storage = require('openmw.storage')
local poisonCache = require('scripts.Requiem.weapon_poison_cache')
local section = storage.globalSection('RequiemSmithingUpgradeCache')

local M = {}

local function projected(key)
    local ok, value = pcall(section.get or section.getCopy, section, key)
    if ok then return value end
end

local function findEntry(item)
    if not item then return nil end

    local objectId
    if type(item) ~= 'string' then
        local ok, id = pcall(function() return item.id end)
        if ok then objectId = id end
    end
    if objectId ~= nil then
        local entries = projected('entries')
        local e = entries and entries[tostring(objectId)] or nil
        if e then return e end
    end

    local variants = projected('variants')
    if variants then
        local id = M.sourceRecordId(item)
        local e = variants[id]
        if not e and id ~= '' then e = variants[string.lower(id)] end
        return e, id
    end
end

function M.entry(item)
    local row = findEntry(item)
    if not row then return nil end
    -- Both tempering writers publish flat rows. Public callers receive their
    -- own editable row; combat's scalar accessors only inspect the projection.
    local result = {}
    for key, value in pairs(row) do result[key] = value end
    return result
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
    local e = findEntry(item)
    local value = e and tonumber(e.multiplier) or 1.0
    if not value or value < 1.0 then return 1.0 end
    return value
end

function M.originalRecordId(item)
    local e, source = findEntry(item)
    local id = e and (e.originalRecordId or e.recordId) or source or M.sourceRecordId(item)
    return id and id ~= '' and id or nil
end

return M
