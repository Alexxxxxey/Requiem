-- Shared column metadata for the two personal browsers. Numeric cell values
-- retain full precision for sorting even when their display text is rounded.
local L = require('openmw.core').l10n('RequiemLoadout')
local widths = {
    -- Keep full RU/EN type names and the stack-weight heading readable at
    -- the shared 16px row font. Narrow panes page these columns as usual.
    type=176, weight=63, stackWeight=108, value=65, ratio=72,
    damage=66, armor=72, school=119, rank=97,
    cost=72, charge=94, status=98, magnitude=86, remaining=102, source=205,
}
local function columns(...)
    local result = {}
    for _,id in ipairs({...}) do
        result[#result+1] = {id=id,label=L('Column_'..id),width=widths[id]}
    end
    return result
end
local function numberText(value)
    if value~=nil then return (string.format('%.2f',value):gsub('%.?0+$','')) end
end
local function stackName(name, count)
    if count > 1 then return name .. ' x ' .. count end
    return name
end
local function categoryIcon(id)
    return 'textures/requiem/ui/categories/'..id:lower()..'.dds'
end
return {columns=columns, numberText=numberText, stackName=stackName, categoryIcon=categoryIcon}
