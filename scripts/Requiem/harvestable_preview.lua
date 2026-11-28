-- Read-only potential categories before engine loot generation.
-- Actual random outcomes are unknowable until activation; never roll/resolve here.
local index=require('scripts.Requiem.detection_content_index')
local database=require('scripts.Requiem.ingredient_database')
local cache={}
local M={}
function M.categories(recordId)
    local id=string.lower(tostring(recordId or ''))
    if cache[id] then return cache[id] end
    local tags,seen={},{}
    local function visit(item)
        if seen[item] then return end
        seen[item]=true
        if database.resourceCategory(item)=='ore' then tags.ore=true end
        if database.isAlchemyIngredient(item) then tags.ingredient=true end
        for _,child in ipairs(index.lists[item] or {})do visit(child)end
    end
    for _,item in ipairs(index.containers[id] or {})do visit(item)end
    cache[id]=tags
    return tags
end
return M
