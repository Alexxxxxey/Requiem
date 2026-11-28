-- GLOBAL adapter: canonical marker references and engine door graph, no temple list.
local world=require('openmw.world')
local types=require('openmw.types')
local destination=require('scripts.Requiem.teleport_destination')
local rules=require('scripts.Requiem.intervention_rules')
local cfg=require('scripts.Requiem.balance_config').mysticismTeleport
local M={}
local core=require('openmw.core')
local referenceIndex=require('scripts.Requiem.intervention_reference_index')
local debug=require('scripts.Requiem.debug_log')

-- OpenMW hides internal markers from getAll's return value, but getAll still
-- loads their cells and registers their RefNums. Resolve those identities via
-- the public FormId API; take all destination data from the live references.
local function markerPool(recordId, markerType)
    local points,loaded,seen={},{},{}
    local indexed,invalid=0,0
    for _,ref in ipairs(referenceIndex) do
        if ref.record==recordId and core.contentFiles.has(ref.file) then
            indexed=indexed+1
            local cell=ref.cell.name and world.getCellByName(ref.cell.name)
                or world.getExteriorCell(ref.cell.x,ref.cell.y)
            if not loaded[cell.id] then cell:getAll(markerType);loaded[cell.id]=true end
            local obj=world.getObjectByFormId(core.getFormId(ref.file,ref.index))
            if obj:isValid() and obj.count>0 and obj.cell and obj.recordId:lower()==ref.record then
                if not seen[obj.id] then
                    local point=destination.capture(obj)
                    point.key=obj.id
                    if markerType==types.Door then point.marker=obj end
                    points[#points+1]=point;seen[obj.id]=true
                end
            else invalid=invalid+1 end
        end
    end
    if cfg.debugLogging and debug.enabled() then
        debug.print(string.format('[Requiem:Mysticism:Intervention] MARKERS | type=%s | indexed=%d | resolved=%d | invalid=%d',recordId,indexed,#points,invalid))
    end
    return points
end
local function resolve(player,recordId,markerType,limit)
    local pool=markerPool(recordId,markerType)
    local adapter={cell=world.getCellById}
    adapter.markers=function(cell)
        local points={}
        for _,p in ipairs(pool) do if p.cellId==cell.id then points[#points+1]=p end end
        return points
    end
    adapter.exterior=function()
        local points={}
        for _,p in ipairs(pool) do if p.exterior then points[#points+1]=p end end
        return points
    end
    adapter.doors=function(cell)
        local result={}
        for _,door in ipairs(cell:getAll(types.Door)) do
            if types.Door.isTeleport(door) then
                local dest=types.Door.destCell(door)
                if dest then result[#result+1]={id=dest.id,exterior=dest.isExterior,position=types.Door.destPosition(door)} end
            end
        end
        return result
    end
    return rules.resolve({id=player.cell.id,exterior=player.cell.isExterior},player.position,recordId,limit,adapter)
end
function M.resolve(player,network,limit)
    return resolve(player,cfg.markers[network],types.Static,limit)
end
function M.prison(player)
    local closest=resolve(player,'prisonmarker',types.Door,1)[1]
    if closest and types.Door.isTeleport(closest.marker) then
        return types.Door.destCell(closest.marker)
    end
end
return M
