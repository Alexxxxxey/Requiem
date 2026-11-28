-- Shared object/harvestable classification. No name/model heuristics.
local types=require('openmw.types')
local database=require('scripts.Requiem.ingredient_database')
local M={}
local function record(t,o) local ok,r=pcall(t.record,o);if ok then return r end end
function M.item(o)
    local tags={}
    if database.resourceCategory(o)=='ore' then tags.ore=true end
    if types.Ingredient.objectIsInstance(o) and database.isAlchemyIngredient(o) then tags.ingredient=true end
    if types.Miscellaneous.objectIsInstance(o) then local r=record(types.Miscellaneous,o);tags.key=r and r.isKey==true or nil end
    for _,t in ipairs({types.Weapon,types.Armor,types.Clothing,types.Book}) do
        if t.objectIsInstance(o) then local r=record(t,o);tags.enchantment=r and r.enchant~=nil and r.enchant~='' or nil;break end
    end
    return tags
end
function M.inventory(o,t)
    local ok,inv=pcall(t.inventory,o)
    if not ok or not inv then return {} end
    -- Read-only preview, as in the original Key/Enchantment detector.
    -- Never call resolve(): Simply Mining treats resolved veins as unmineable.
    local unresolved,ready=pcall(function()return inv:isResolved()end)
    local preview={}
    if t==types.Container and unresolved and not ready then
        local r=record(t,o)
        if r and r.isOrganic then
            preview=require('scripts.Requiem.harvestable_preview').categories(o.recordId)
        end
    end
    local success,items=pcall(function()return inv:getAll()end)
    local tags={}
    for k,v in pairs(preview)do tags[k]=v end
    if success then for _,item in ipairs(items)do
        if item.count>0 then for k,v in pairs(M.item(item))do if v then tags[k]=true end end end
    end end
    return tags
end
function M.classifyHarvestable(o,contents)
    local r=record(types.Container,o)
    local tags={}
    if r and r.isOrganic then
        contents=contents or M.inventory(o,types.Container)
        tags.ingredientSource=contents.ingredient or false
        tags.oreSource=contents.ore or false
    end
    return tags
end
function M.object(o,kind)
    if kind=='world' then return M.item(o) end
    local contents=M.inventory(o,kind=='actor' and types.Actor or types.Container)
    local tags={key=contents.key,enchantment=contents.enchantment}
    if kind=='container' then
        local source=M.classifyHarvestable(o,contents)
        tags.ingredient=source.ingredientSource;tags.ore=source.oreSource
        local r=record(types.Container,o)
        -- Organic sources never become ordinary containers after harvesting.
        tags.container=r~=nil and not r.isOrganic
    end
    return tags
end
return M
