-- Actual LOAD entry, with the ordinary catalogue disabled to isolate the
-- explicit perfume override. Templates behave like native record stores.
local report=print
local balance=require('scripts.Requiem.balance_config')
local cfg=balance.alchemyMvp.telvanniBugMusk
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function copy(value)
    if type(value)~='table'then return value end
    local r={};for k,v in pairs(value)do r[k]=copy(v)end;return r
end
local function store(initial)
    local rows=copy(initial)
    return setmetatable({},{__index=rows,__newindex=function(_,id,record)
        local out=record.template and copy(record.template)or{}
        for k,v in pairs(record)do if k~='template'then out[k]=copy(v)end end
        out.id=id;rows[id]=out
    end}),rows
end
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
local source={id=cfg.recordId,name='Original native name',model='n/Potion_T_bug_musk_01.NIF',
    icon='n/Tx_T_bug_musk_01.tga',weight=1.5,value=100,isAutocalc=false,
    effects={{id='fortifyattribute',affectedAttribute='personality',duration=60,magnitudeMin=40,magnitudeMax=40}}}
local original=copy(source)
for _,language in ipairs({'ru','en'})do
    local strings={}
    for k,v in read('l10n/Requiem/'..language..'.yaml'):gmatch('\n([%w_]+): "([^\n]*)"')do strings[k]=v end
    local function L(key,params)
        return(assert(strings[key],key):gsub('{([%w_]+)}',function(k)return tostring(assert(params[k]))end))
    end
    local potions,records=store({[cfg.recordId]=source,foreign_special={id='foreign_special',value=321}})
    local magic,effects=store({charm={id='charm',icon='icons/s/tx_s_charm.dds',harmful=false}})
    package.loaded['openmw.core']={l10n=function()return L end}
    package.loaded['openmw.content']={RANGE={Self=0},potions={records=potions},magicEffects={records=magic}}
    balance.alchemyMvp.enabled=false
    dofile('scripts/Requiem/potion_catalog_content.lua').engineHandlers.onContentFilesLoaded()
    local record=records[cfg.recordId]
    assert(record.name==source.name and record.model==source.model and record.icon==source.icon)
    assert(record.weight==1.5 and record.value==100 and record.isAutocalc==false)
    assert(#record.effects==1 and record.effects[1].id==cfg.effectId)
    local e=record.effects[1]
    assert(e.range==0 and e.duration==600 and e.magnitudeMin==30 and e.magnitudeMax==30)
    assert(e.duration==balance.cooking.cookedDurationSeconds,'Same duration as bread')
    assert(require('scripts.Requiem.food_effects_data').get('ingred_bread_01').duration=='cooked')
    assert(e.affectedAttribute==nil)
    local def=assert(effects[cfg.effectId])
    assert(def.id~=def.template and def.hasMagnitude and def.hasDuration and not def.harmful)
    assert(not def.hasAttribute and not def.hasSkill and not def.allowsSpellmaking and not def.allowsEnchanting)
    assert(def.description:find('30',1,true)and not def.description:find('{',1,true))
    assert(def.name==L('BugMuskEffectName') and records.foreign_special.value==321)
    assert(source.effects[1].id==original.effects[1].id and source.effects[1].affectedAttribute=='personality')
    local icons=require('scripts.Requiem.magic_icons')
    assert(icons.activeEffect(def)==icons.activeEffect(effects.charm),'Use the existing neutral Charm art')
    records[cfg.recordId]=nil;effects[cfg.effectId]=nil
    dofile('scripts/Requiem/potion_catalog_content.lua').engineHandlers.onContentFilesLoaded()
    assert(not records[cfg.recordId] and not effects[cfg.effectId],'Do not invent a missing native bottle')
end
report('PASS Bug Musk LOAD RU/EN: exact special record only,40 Personality removed,30 disposition/600s bread-duration marker, preserved name/art/value/weight/foreign/source and neutral icon; independent of ordinary catalogue toggle')
