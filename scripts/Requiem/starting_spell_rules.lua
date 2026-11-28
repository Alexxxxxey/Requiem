-- Stateless class-starting-spell selection. The chargen owner keeps the draft
-- and learning receipts; this module only reads the canonical public catalog.
local card=require('scripts.Requiem.spell_buying_description')
local balance=require('scripts.Requiem.balance_config')
local catalog=require('scripts.Requiem.spell_catalog')
local publicRules=require('scripts.Requiem.spell_buying_rules')
local M={}

local schoolOrder={'alteration','conjuration','destruction','illusion','mysticism','restoration'}
local schoolSet={}
for _,id in ipairs(schoolOrder) do schoolSet[id]=true end

local function config()
    local cfg=(balance.chargen or {}).startingSpells
    -- The editor presents one choice per tab. An unsupported developer config
    -- must not silently turn an incomplete draft into a completed selection.
    if type(cfg)~='table' or cfg.choicesPerSchool~=1 or cfg.rank~='novice' then return nil end
    return cfg
end

local function collect(target,source)
    if type(source)~='table' then return end
    for key,value in pairs(source) do
        local id=type(key)=='number' and type(value)=='string' and value
            or type(key)=='string' and value==true and key
        if id then
            id=id:lower()
            if schoolSet[id] then target[id]=true end
        end
    end
end

function M.schools(major,minor)
    local selected,result={},{}
    collect(selected,major);collect(selected,minor)
    for _,id in ipairs(schoolOrder) do
        if selected[id] then result[#result+1]=id end
    end
    return result
end

function M.canChoose(school,id,records,spellType)
    local cfg=config()
    if not cfg or not schoolSet[school] or type(id)~='string' or spellType==nil then return nil end
    id=id:lower()
    local meta=publicRules.publicSpell(id)
    local record=records and records[id]
    if not meta or meta.school~=school or meta.rank~=cfg.rank
        or not record or record.type~=spellType then return nil end
    return meta,record
end

local function copy(value)
    if type(value)~='table' then return value end
    local result={}
    for key,item in pairs(value) do result[key]=copy(item) end
    return result
end

function M.available(school,records,spellType)
    local result,seen={},{}
    for _,listed in ipairs(catalog.implemented()) do
        local id=listed.id:lower()
        if not seen[id] then
            local meta,record=M.canChoose(school,id,records,spellType)
            if meta then
                seen[id]=true
                result[#result+1]={id=id,name=record.name or id,icon=card.effectIcon(record),
                    meta=copy(meta),descriptionKey=meta.descriptionKey}
            end
        end
    end
    table.sort(result,function(a,b)
        local left,right=tostring(a.name):lower(),tostring(b.name):lower()
        if left~=right then return left<right end
        return a.id<b.id
    end)
    return result
end

function M.validate(major,minor,choices,records,spellType)
    if not config() then return false,'configuration' end
    if choices==nil then choices={} end
    if type(choices)~='table' then return false,'choices' end
    local schools=M.schools(major,minor)
    local expected={}
    for _,school in ipairs(schools) do expected[school]=true end
    for school in pairs(choices) do
        if not expected[school] then return false,'extra-school',school end
    end
    for _,school in ipairs(schools) do
        local id=choices[school]
        if id==nil then return false,'missing',school end
        if not M.canChoose(school,id,records,spellType) then return false,'unavailable',school end
    end
    return true
end

return M
