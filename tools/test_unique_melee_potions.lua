-- Actual special-potion LOAD and compatibility policy, not an ordinary alias
-- conversion. Native gameplay/quest callbacks remain a separate acceptance test.
local report=print
local balance=require('scripts.Requiem.balance_config')
local overrides=balance.alchemyMvp.uniquePotionOverrides
local damage=balance.pureBonuses.effects.allMeleeDamage
assert(damage.unit=='percent')
local expected={p_sinyaramen_unique=20,p_quarrablood_unique=50}
local lifetimes={p_sinyaramen_unique=240,p_quarrablood_unique=300}
local ordinary=require('scripts.Requiem.potion_balance_rules').profile('meleeDamage')
assert(lifetimes.p_sinyaramen_unique==ordinary.durations[4] and expected.p_sinyaramen_unique==ordinary.magnitudes[4])
assert(lifetimes.p_quarrablood_unique==ordinary.durations[5])
local count=0;for id,row in pairs(overrides)do
    count=count+1
    assert(row.effectKey=='allMeleeDamage' and row.magnitude==expected[id] and row.durationSeconds==lifetimes[id])
end
assert(count==2)
local function copy(value)
    if type(value)~='table'then return value end
    local out={};for k,v in pairs(value)do out[k]=copy(v)end;return out
end
local original={foreign_potion={id='foreign_potion',effects={{id='fortifyattribute'}}}}
for id,magnitude in pairs(expected)do
    original[id]={id=id,name='Native '..id,model=id..'.nif',icon=id..'.dds',mwscript='QuestBottle',
        value=123,weight=.75,isAutocalc=true,foreignField='retained',
        effects={{id='fortifyattribute',affectedAttribute='strength',magnitudeMin=magnitude,
            magnitudeMax=magnitude,duration=20}}}
end
for _,id in ipairs({'verminous_fabricant_elixir','hulking_fabricant_elixir'})do
    original[id]={id=id,effects={{id='fortifyattribute',magnitudeMin=10,magnitudeMax=10,duration=10,
        affectedAttribute=id=='verminous_fabricant_elixir'and 'speed'or 'strength'}}}
end
local generated={schemaVersion=1,consumables={}}
package.loaded['scripts.Requiem.reqtificator_generated']=generated
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
for _,lang in ipairs({'ru','en'})do
    local strings={}
    for k,v in read('l10n/Requiem/'..lang..'.yaml'):gmatch('\n([%w_]+): "([^\n]*)"')do strings[k]=v end
    local function L(key,params)
        return(assert(strings[key],key):gsub('{([%w_]+)}',function(k)return tostring(assert(params[k],k))end))
    end
    assert(L('ItemAllMeleeDamageEffectName')~='' and L('ItemAllMeleeDamageEffectDescription')~='')
    package.loaded['openmw.core']={l10n=function()return L end}
    for _,enabled in ipairs({true,false})do
        balance.alchemyMvp.enabled=enabled
        local rows=copy(original)
        local store=setmetatable({},{__index=rows,__newindex=function(_,id,draft)
            local out=copy(draft.template or{})
            for k,v in pairs(draft)do if k~='template'then out[k]=copy(v)end end
            out.id=id;rows[id]=out
        end})
        package.loaded['openmw.content']={RANGE={Self=0},potions={records=store},magicEffects={records={}}}
        local loader=dofile('scripts/Requiem/potion_catalog_content.lua')
        loader.engineHandlers.onContentFilesLoaded()
        for id,magnitude in pairs(expected)do
            local result=rows[id]
            assert(#result.effects==1)
            local effect=result.effects[1]
            assert(effect.id==damage.id and effect.magnitudeMin==magnitude and effect.magnitudeMax==magnitude
                and effect.duration==lifetimes[id] and effect.range==0 and effect.affectedAttribute==nil)
            for _,field in ipairs({'name','model','icon','mwscript','value','weight','isAutocalc','foreignField'})do
                assert(result[field]==original[id][field],id..' lost '..field)
            end
            assert(original[id].effects[1].id=='fortifyattribute','LOAD mutated the source template')
            assert(require('scripts.Requiem.potion_replacements').targetId(id)==nil)
            assert(require('scripts.Requiem.potion_balance_rules').bottle(id,rows)==nil)
            assert(not require('scripts.Requiem.potion_balance_rules').tierForRecord(result,rows))
        end
        for _,id in ipairs({'verminous_fabricant_elixir','hulking_fabricant_elixir','foreign_potion'})do
            assert(rows[id].effects[1].id==original[id].effects[1].id
                and rows[id].effects[1].magnitudeMin==original[id].effects[1].magnitudeMin)
        end
        local plans=require('scripts.Requiem.reqtificator_consumable_policy').plans()
        for id in pairs(expected)do assert(plans[id].role=='special' and plans[id].targetId==id)end
        assert(not plans.verminous_fabricant_elixir and not plans.hulking_fabricant_elixir)
        -- Respect a deleted winner; do not invent an absent quest reward.
        rows.p_sinyaramen_unique=nil
        generated.consumables.p_quarrablood_unique={kind='potion',preserve={},skip=true}
        rows.p_quarrablood_unique=copy(original.p_quarrablood_unique)
        loader.engineHandlers.onContentFilesLoaded()
        assert(rows.p_sinyaramen_unique==nil and rows.p_quarrablood_unique.effects[1].id=='fortifyattribute')
        generated.consumables.p_quarrablood_unique=nil
    end
end
balance.alchemyMvp.enabled=true
report('PASS unique melee potions: Sinyaramen20%/240s and Quarra50%/300s matched to ordinary damage-potion lifetimes via shared all-melee effect; actual LOAD RU/EN, source/art/script/economy preservation, protected identity, no recipes/tiers, Reqtificator/deletion/missing winner and deferred Fabricants')
