-- Card content for the spellbook, spell merchant and class starting spells.
local M={}

local icons=require('scripts.Requiem.magic_icons')
M.effectIcon=icons.spell

function M.iconPath(icon,school)
    if icon and icon~='' then return icon end
    return icons.school(school) or require('scripts.Requiem.loadout_columns').categoryIcon('spells')
end

-- All three windows present the same public Requiem tooltip.
-- Only collect its owned information block, not native charge/icon details.
function M.fields(entry,magicWindow,L)
    if not entry then return {{text=L('SpellBuyingSelect')}} end
    if magicWindow and type(magicWindow.getSpellFields)=='function' then
        local fields=magicWindow.getSpellFields(entry.id)
        if fields and #fields>0 then return fields end
    end
    local function find(node)
        if type(node)~='table' then return end
        if node.name=='requiemSpellInfo' then return node end
        for _,child in ipairs(node.content or {}) do
            local found=find(child);if found then return found end
        end
    end
    local function collect(node,fields)
        if node.props and type(node.props.text)=='string' then
            fields[#fields+1]={name=node.name,text=node.props.text}
        end
        for _,child in ipairs(node.content or {}) do collect(child,fields) end
    end
    local builder=magicWindow and magicWindow.TooltipBuilders and magicWindow.TooltipBuilders.SPELL
    if type(builder)=='function' then
        local ok,layout=pcall(builder,entry.id)
        local block=ok and find(layout)
        if block then
            local fields={};collect(block,fields)
            if #fields>0 then return fields end
        end
    end
    local meta=entry.meta
    if not meta then return {} end
    local rank=meta.rank
    return {
        {name='requiemSchool',text=L('ChargenEffectSchool')..': '..L('SpellSchool'..meta.school)},
        {name='requiemRank',text=L('MagicWindowRankLabel')..': '..(rank and L('MagicRank'..rank:sub(1,1):upper()..rank:sub(2)) or L('SpellRankUnassigned'))},
        {name='requiemDescription',text=L(entry.descriptionKey or meta.descriptionKey)},
    }
end

function M.text(entry,magicWindow,L)
    local lines={}
    for _,field in ipairs(M.fields(entry,magicWindow,L)) do lines[#lines+1]=field.text end
    return table.concat(lines,'\n')
end

return M
