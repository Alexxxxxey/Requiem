-- OpenMW f4bec414: getClosestMarker / getClosestMarkerFromExteriorPosition.
-- Engine cell-grid spiral ordering, NOT Euclidean distance. Pure and testable.
local M={}
local CELL_SIZE=8192 -- ESM3 engine cell size, not balance
function M.order(origin,point)
    local dx=math.floor(point.x/CELL_SIZE)-math.floor(origin.x/CELL_SIZE)
    local dy=math.floor(point.y/CELL_SIZE)-math.floor(origin.y/CELL_SIZE)
    local ring=math.max(math.abs(dx),math.abs(dy))
    local size=ring*2
    local col,row=ring+dx,ring+dy
    local edge
    if row==0 then edge=col elseif col==size then edge=size+row
    elseif row==size then edge=size*3-col else edge=size*4-row end
    return ring,edge
end
function M.nearest(origin,points,limit)
    local sorted={}
    for i,p in ipairs(points)do
        local ring,edge=M.order(origin,p)
        sorted[#sorted+1]={point=p,ring=ring,edge=edge,index=i}
    end
    table.sort(sorted,function(a,b)
        if a.ring~=b.ring then return a.ring<b.ring end
        if a.edge~=b.edge then return a.edge<b.edge end
        -- Preserve canonical source enumeration for markers in the same cell.
        return a.index<b.index
    end)
    local result={}
    for i=1,math.min(limit,#sorted)do result[i]=sorted[i].point end
    return result
end
-- A single traversal for normal and empowered. Native first candidate is
-- retained; continue the same search only to obtain additional choices.
function M.resolve(start,origin,network,limit,adapter)
    if start.exterior then return M.nearest(origin,adapter.exterior(network,start),limit) end
    local frontier={start.id};local seen={};local result={};local found={}
    while #frontier>0 do
        table.sort(frontier);local nextSet={}
        for _,id in ipairs(frontier)do
            if not seen[id] then
                seen[id]=true
                local cell=adapter.cell(id)
                if cell then
                    for _,p in ipairs(adapter.markers(cell,network))do
                        local key=p.key or p.cellId..':'..p.x..':'..p.y..':'..p.z
                        if not found[key] then result[#result+1]=p;found[key]=true end
                        if #result>=limit then return result end
                    end
                    for _,door in ipairs(adapter.doors(cell))do
                        if door.exterior then
                            for _,p in ipairs(M.nearest(door.position,adapter.exterior(network,door),limit))do
                                local key=p.key or p.cellId..':'..p.x..':'..p.y..':'..p.z
                                if not found[key] then result[#result+1]=p;found[key]=true end
                                if #result>=limit then break end
                            end
                            return result -- native stops interior search at first exterior exit
                        elseif not seen[door.id] then nextSet[door.id]=true end
                    end
                end
            end
        end
        frontier={};for id in pairs(nextSet)do frontier[#frontier+1]=id end
    end
    return result
end
return M
