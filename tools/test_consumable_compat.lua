-- Actual shared preservation adapter and actual potion LOAD owner.
local report=print
local generated={schemaVersion=1,items={},consumables={}}
package.loaded['scripts.Requiem.reqtificator_generated']=generated
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
package.loaded['openmw.core']={l10n=function()return function(key)return key end end}
local catalog=require('scripts.Requiem.potion_catalog')
local aliases=require('scripts.Requiem.potion_replacements')
local effects=require('scripts.Requiem.alchemy_mvp_effects')
local rules=require('scripts.Requiem.potion_balance_rules')
local compat=require('scripts.Requiem.consumable_compat')
local function copy(value)
    if type(value)~='table'then return value end
    local out={};for k,v in pairs(value)do out[k]=copy(v)end;return out
end
local canonical=catalog.recordId('restoreHealth','standard')
local deleted=catalog.recordId('restoreHealth','bargain')
local alias='p_almsivi_intervention_s'
local target=assert(aliases.targetId(alias))
local poison=catalog.recordId('paralysis','standard')
local records={
    [canonical]={id=canonical,name='Foreign health',model='foreign.nif',icon='foreign.dds',mwscript='QuestDrink',
        effects={{id='native-effect'}},value=9999,weight=99,unmanaged='retained'},
    [alias]={id=alias,name='Foreign alias',model='alias.nif',icon='alias.dds',mwscript='',effects={},unmanaged='alias-retained'},
    [poison]={id=poison,name='Poison',mwscript='QuestPoison',effects={}},
}
for _,id in ipairs{canonical,alias,poison}do
    generated.consumables[id]={kind='potion',preserve={model=true,icon=true,mwscript=true},keepSourceId=id==alias}
end
generated.consumables[deleted]={kind='potion',preserve={},skip=true}
assert(compat.keepSourceId(alias) and not compat.keepSourceId(canonical))
assert(compat.row(alias,'scroll')==nil and compat.skip(deleted,'potion'))
local store=setmetatable({},{__index=function(_,id)return records[id]end,__newindex=function(_,id,draft)
    local row=copy(draft.template or{})
    for k,v in pairs(draft)do if k~='template'then row[k]=copy(v)end end
    row.id=id;records[id]=row
end})
package.loaded['openmw.content']={RANGE={Self=0},magicEffects={records={}},potions={records=store}}
dofile('scripts/Requiem/potion_catalog_content.lua').engineHandlers.onContentFilesLoaded()
local own=records[canonical]
assert(own.name=='AlchemyMvpPotionName' and own.model=='foreign.nif' and own.icon=='foreign.dds' and own.mwscript=='QuestDrink')
assert(own.unmanaged=='retained' and own.value==rules.value('restoreHealth','standard') and own.weight~=99)
assert(#own.effects==1 and own.effects[1].id==effects.get('restoreHealth').magicEffectId)
assert(records[deleted]==nil,'deleted canonical bottle was resurrected')
local bottle=records[alias]
assert(bottle.name==records[target].name and bottle.name~='Foreign alias' and bottle.model=='alias.nif' and bottle.icon=='alias.dds' and bottle.unmanaged=='alias-retained')
assert(bottle.value==records[target].value and bottle.weight==records[target].weight
    and bottle.effects[1].id==records[target].effects[1].id,'preserving a bottle changed its Requiem mechanics')
local mixable=rules.bottle(alias,records)
assert(mixable and mixable.tier==aliases.get(alias).tierKey and mixable.keys[1]==aliases.get(alias).effectKey,
    'a retained customized alias must remain available to the existing bottle-mixing owner')
local payload=records[catalog.drinkPayloadRecordId('paralysis','standard')]
assert(records[poison].mwscript=='QuestPoison' and payload and payload.mwscript=='','technical payload duplicated a quest script')
local disabled={kind='potion',preserve={},skip=true,keepSourceId=true}
generated.consumables[alias]=disabled
assert(compat.skip(alias,'potion') and compat.keepSourceId(alias))
generated.schemaVersion=999;assert(compat.row(alias)==nil,'unsupported metadata version was accepted')
report('PASS: actual potion LOAD retains authored names/effects/economy with foreign art/scripts/unmanaged data, skips deletion and clears private-payload script; validated shared policy')
