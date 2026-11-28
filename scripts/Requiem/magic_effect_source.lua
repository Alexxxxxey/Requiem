-- Read-only source identity shared by active effects and character indicators.
-- Native handles/records remain with the caller; never turn an internal ID into
-- a visible name or infer that every ability is a perk.
local M={}
local function read(object,key)
    if object==nil then return nil end
    local ok,value=pcall(function()return object[key]end);if ok then return value end
end
local function record(types,kind,id)return read(read(read(types,kind),'records'),id)end
local function contains(list,id)
    for _,value in ipairs(list or{})do if value==id then return true end end
end
function M.describe(spell,ctx)
    local id,name=spell.id or'',spell.name
    if ctx.sign and contains(read(ctx.sign,'spells'),id)then return 'Birthsign',read(ctx.sign,'name')end
    if ctx.race and contains(read(ctx.race,'spells'),id)then return 'Race',read(ctx.race,'name')end
    local kind
    if spell.fromEquipment or spell.item then
        kind='EnchantedItem'
        local item=spell.item
        local getter=read(read(item,'type'),'record')
        if type(getter)=='function'then
            local ok,value=pcall(getter,item);if ok and value then name=read(value,'name')or name end
        end
    elseif id:match('^rq_itx_%a+_%d+$')or id:match('^rq_intox_state_')then kind='Alcohol'
    elseif id:match('^rq_food_')then
        kind='Food'
        local owner=ctx.interfaces and ctx.interfaces.RequiemFoodEffects
        if owner and owner.getSourceId then
            local ok,source=pcall(owner.getSourceId,id,spell.activeSpellId)
            if not ok then source=nil end
            local food=record(ctx.types,'Ingredient',source)or record(ctx.types,'Potion',source)
            if food then name=read(food,'name')end
        end
    elseif record(ctx.types,'Potion',id)then kind='Potion'
    elseif record(ctx.types,'Ingredient',id)then kind='Ingredient'
    elseif record(ctx.types,'Book',id)then kind='Scroll'
    else
        local magic=ctx.core and ctx.core.magic or{}
        local source=read(read(magic.spells,'records'),id)
        local st=magic.SPELL_TYPE or{}
        local tp=read(source,'type')
        if tp~=nil then
            if tp==st.Ability then kind='Ability'
            elseif tp==st.Power then kind='Power'
            elseif tp==st.Curse then kind='Curse'
            elseif tp==st.Disease or tp==st.Blight then kind='Disease'
            else kind='Spell'end
        end
    end
    return kind or'UnknownSource',name
end
return M
