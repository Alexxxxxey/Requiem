-- Read-only local projection of the save-owned global coating ledger.
local storage = require('openmw.storage')
local section = storage.globalSection('RequiemWeaponPoisonCache')
local M = {}
function M.snapshot()
    return {items=section:getCopy('items') or {},coats=section:getCopy('coats') or {},
        records=section:getCopy('recordTokens') or {}}
end
function M.entry(item, snapshot)
    if not item then return nil end
    snapshot=snapshot or M.snapshot()
    local token=snapshot.records[string.lower(item.recordId)] or snapshot.items[tostring(item.id)]
    local entry=token and snapshot.coats[token]
    return entry and (tonumber(entry.charges) or 0) > 0 and entry or nil
end
-- Original runtime record remains available after the last charge is spent.
function M.sourceRecordId(value)
    if not value then return nil end
    local id=value
    if type(value)~='string' then
        local ok,result=pcall(function() return value.recordId end)
        if not ok or not result then
            ok,result=pcall(function() return value.id end)
        end
        if not ok then return nil end
        id=result
    end
    local origins=(section.get or section.getCopy)(section,'origins')
    return origins and origins[string.lower(tostring(id or ''))]
end
function M.effectNames(entry, L)
    local catalog = require('scripts.Requiem.alchemy_mvp_effects')
    local names = {}
    for _, key in ipairs(entry and entry.keys or {}) do
        local def = catalog.get(key)
        names[#names + 1] = L(def and def.nameKey or 'AlchemyPoisonParalysisName')
    end
    return table.concat(names, ', ')
end
return M
