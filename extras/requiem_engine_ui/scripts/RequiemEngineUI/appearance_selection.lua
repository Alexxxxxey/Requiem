-- Pure selection rules; enum ordering is supplied by the engine adapter.
local M={}

function M.copy(value)
    return value and {race=value.race,isMale=value.isMale==true,head=value.head or '',hair=value.hair or ''}or nil
end

function M.equal(a,b)
    return a and b and a.race==b.race and a.isMale==b.isMale
        and (a.head or '')==(b.head or '') and (a.hair or '')==(b.hair or '') or false
end

function M.index(values,id)
    for index,value in ipairs(values or {})do
        if value.id==id then return index end
    end
end

function M.normalize(value,options)
    local result=M.copy(value)
    if not result or not options or not options.heads or not options.hairs then return nil end
    if not M.index(options.heads,result.head) then result.head=options.heads[1] and options.heads[1].id or '' end
    if not M.index(options.hairs,result.hair) then result.hair=options.hairs[1] and options.hairs[1].id or '' end
    return result
end

function M.cycle(values,id,direction)
    if not values or #values==0 then return '' end
    local index=M.index(values,id)or 1
    return values[(index-1+direction)%#values+1].id
end

return M
