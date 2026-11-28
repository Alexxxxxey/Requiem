-- Validate the exact identities produced by the external Reqtificator.
-- No display names, resource paths or ID suffixes establish provenance here.
local M={}
local maxType={weapon=13,armor=10,clothing=9}
function M.row(data,recordId,kind,nativeType)
    if type(data)~='table' or data.schemaVersion~=1 or type(data.items)~='table' then return nil end
    local id=string.lower(tostring(recordId or ''))
    if id=='' then return nil end
    local row=data.items[id]
    if type(row)~='table' or not maxType[row.kind] then return nil end
    if kind and row.kind~=kind then return nil end
    local subtype=row.nativeType
    if type(subtype)~='number' or subtype%1~=0 or subtype<0 or subtype>maxType[row.kind] then return nil end
    if nativeType~=nil and subtype~=nativeType then return nil end
    return row
end
return M
