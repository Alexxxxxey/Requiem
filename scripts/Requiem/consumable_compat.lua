-- Read-only output of the existing Reqtificator, shared by LOAD and inventory.
-- No balance values or record-name/path heuristics live in this adapter.
local generated=require('scripts.Requiem.reqtificator_generated')
local M={}
function M.row(id,kind)
    if type(generated)~='table' or generated.schemaVersion~=1 or type(generated.consumables)~='table'then return end
    local row=generated.consumables[string.lower(tostring(id or''))]
    if type(row)~='table' or (row.kind~='potion'and row.kind~='scroll')or kind and row.kind~=kind then return end
    if type(row.preserve)~='table'then return end
    return row
end
function M.skip(id,kind)
    local row=M.row(id,kind)
    return row and row.skip==true or false
end
function M.keepSourceId(id)
    local row=M.row(id,'potion')
    return row and row.keepSourceId==true or false
end
function M.apply(id,kind,current,fields)
    local row=M.row(id,kind)
    if row and current then
        fields.template=current
        for _,key in ipairs{'name','model','icon','mwscript','text'}do
            if row.preserve[key]==true then fields[key]=current[key]or''end
        end
    end
    return fields
end
function M.alias(id,source,target)
    if not M.row(id,'potion')then return {template=target}end
    return M.apply(id,'potion',source,{template=source,name=target.name,model=target.model,icon=target.icon,
        mwscript=source.mwscript or'',effects=target.effects,weight=target.weight,value=target.value,isAutocalc=target.isAutocalc})
end
return M
