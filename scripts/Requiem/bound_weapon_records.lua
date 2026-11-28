-- Read-only projection of the existing Bound GLOBAL record/save owner.
-- Display names never authorize a free weapon-enchantment contact.
local section
local M={}
function M.get(recordId)
    local id=string.lower(tostring(recordId or ''))
    if id=='' then return nil end
    section=section or require('openmw.storage').globalSection('RequiemBoundWeaponRecords')
    local records
    if section.get then records=section:get('records') else records=section:getCopy('records')end
    return records and records[id] or nil
end
return M
