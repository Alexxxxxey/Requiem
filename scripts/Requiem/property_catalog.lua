-- Static classification data; watch and rest consume their own reviewed policies.
local M={}
function M.lookup(cellId)
    -- Exterior/disabled NPC watch contexts never ask for property metadata.
    local data=require('scripts.Requiem.property_catalog_data')
    local row=data.cells[tostring(cellId or ''):lower()]
    if not row then
        return {kind='UNKNOWN',access='UNKNOWN',reviewStatus='UNLISTED',
        ownerNpcIds={},residentNpcIds={},factionId='',restPolicy='UNKNOWN',notes='Cell absent from exported content'}
    end
    return {kind=row.kind,access=row.reviewStatus=='REVIEWED' and row.access or 'UNKNOWN',
        proposedAccess=row.access,reviewStatus=row.reviewStatus,ownerNpcIds=row.ownerNpcIds,
        restPolicy=row.restPolicy or 'UNKNOWN',restReviewStatus=row.restReviewStatus,
        residentNpcIds=row.residentNpcIds or {},factionId=row.factionId,notes=row.notes}
end
return M
