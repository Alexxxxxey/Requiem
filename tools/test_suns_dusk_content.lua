-- Execute the real LOAD patch against all reviewed native/template identities.
package.path='optional/requiem_suns_dusk/?.lua;'..package.path
local cfg=require('scripts.RequiemSunsDusk.balance_config')
local catalogue=require('scripts.RequiemSunsDusk.records')
local order={"Sun's Dusk.omwscripts",'Requiem.omwscripts','RequiemSunsDusk.omwscripts'}
local core={contentFiles={list={},indexOf=function(name)
    for index,entry in ipairs(order)do if entry:lower()==name:lower()then return index end end
end,has=function(name)
    for _,entry in ipairs(order)do if entry:lower()==name:lower()then return true end end
    return false
end}}
local content,originals={},{}
for _,kind in ipairs({'spells','potions'})do
    content[kind]={records={}};originals[kind]={}
    for _,id in ipairs(catalogue[kind])do
        local record={id=id,name='RU/EN '..id,type='Ability',model='original.nif',mwscript='original',effects={{id='restorehealth'},{id='curepoison'}}}
        content[kind].records[id]=record;originals[kind][id]=record
    end
    for _,id in ipairs({'vanilla_disease','requiem_food','native_potion','sd_unreviewed_mod'})do
        content[kind].records[id]={effects={{id='restorehealth'}}}
    end
end
assert(#catalogue.spells==159 and #catalogue.potions==199)
package.loaded['openmw.core']=core;package.loaded['openmw.content']=content
local apply=require('scripts.RequiemSunsDusk.content').engineHandlers.onContentFilesLoaded
-- Misordering/missing template must reject the entire plan before any edits.
order[1],order[3]=order[3],order[1]
assert(not pcall(apply));order[1],order[3]=order[3],order[1]
local missing=catalogue.potions[#catalogue.potions]
content.potions.records[missing]=nil
assert(not pcall(apply))
assert(content.spells.records.sd_hunger_5==originals.spells.sd_hunger_5)
content.potions.records[missing]=originals.potions[missing]
apply()
for _,kind in ipairs({'spells','potions'})do
    for _,id in ipairs(catalogue[kind])do
        local rec=content[kind].records[id]
        assert(rec.template==originals[kind][id] and #rec.effects==0,id)
        assert(#originals[kind][id].effects==2,'original record object mutated')
    end
    for _,id in ipairs({'vanilla_disease','requiem_food','native_potion','sd_unreviewed_mod'})do
        assert(#content[kind].records[id].effects==1,'unrelated source changed')
    end
end
-- SD generated liquids copy the empty template. Its stew bit lookup inserts
-- missing slots into a new table; no native instant/cure payload survives.
local generated={effects=content.potions.records.sd_waterbottle_template.effects}
assert(#generated.effects==0)
local stew={}
table.insert(stew,content.potions.records['sd-restorehealth1'].effects[1])
assert(#stew==0)
local before=content.spells.records.sd_clean_0
cfg.suppressPlayerEffects=false;apply();assert(content.spells.records.sd_clean_0==before)
print('PASS: 358 exact effect-free overrides, dependency/order checks, native/generated consumables, unrelated records retained')
