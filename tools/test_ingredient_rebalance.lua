-- Accepted slot changes, actual LOAD authority and actual brewing helpers.
local report=print
local function copy(value)
    if type(value)~='table' then return value end
    local out={};for k,v in pairs(value) do out[k]=copy(v) end;return out
end
local function read(path) local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function compiled(source,env)
    local chunk=assert(loadstring(source));setfenv(chunk,setmetatable(env,{__index=_G}));return chunk()
end
local balance=require('scripts.Requiem.balance_config')
local cfg=balance.alchemyMvp
local data=require('scripts.Requiem.alchemy_mvp_data')
local effects=require('scripts.Requiem.alchemy_mvp_effects')
local quality=require('scripts.Requiem.alchemy_quality')
local potions=require('scripts.Requiem.potion_catalog')
local pricing=require('scripts.Requiem.potion_balance_rules')
-- Independent before/after oracle; only these15 properties are authorized.
local changes={
    {'ingred_corkbulb_root_01',1,'restoreHealth',3,'restoreHealth',2},
    {'ingred_corkbulb_root_01',4,'lockpickingPrecision',3,'lockpickingPrecision',2},
    {'ingred_stoneflower_petals_01',1,'fortifyMagicka',3,'fortifyMagicka',2},
    {'ingred_hackle-lo_leaf_01',1,'restoreStamina',3,'restoreStamina',2},
    {'ingred_hackle-lo_leaf_01',2,'waterBreathing',3,'waterBreathing',2},
    {'ingred_hackle-lo_leaf_01',3,'staminaRegeneration',3,'staminaRegeneration',2},
    {'ingred_saltrice_01',1,'restoreStamina',2,'restoreStamina',1},
    {'ingred_wickwheat_01',1,'restoreHealth',2,'restoreHealth',1},
    {'ingred_wickwheat_01',2,'damageHealth',3,'damageHealth',1},
    {'ingred_daedras_heart_01',1,'restoreMagicka',2,'restoreMagicka',3},
    {'ingred_frost_salts_01',2,'restoreMagicka',2,'restoreMagicka',3},
    {'ingred_ghoul_heart_01',4,'paralysis',3,'restoreHealth',3},
    {'ingred_black_lichen_01',3,'paralysis',2,'restoreHealth',3},
    {'ingred_scamp_skin_01',1,'lingeringDamageHealth',2,'restoreStamina',3},
    {'ingred_ash_salts_01',1,'lingeringDamageHealth',2,'restoreStamina',3},
}
local baseline=copy(data.ingredients)
local changedIds={}
for _,change in ipairs(changes) do
    local id,slot,beforeKey,beforePower,key,power=unpack(change)
    local effect=assert(data.get(id).effects[slot])
    assert(effect.slot==slot and effect.key==key and effect.potency==power,id..' slot '..slot)
    baseline[id].effects[slot].key=beforeKey;baseline[id].effects[slot].potency=beforePower
    changedIds[id]=true
end
local ingredientCount,changedCount=0,0
for id,row in pairs(data.ingredients) do
    ingredientCount=ingredientCount+1
    local seen={};assert(#row.effects==4,id)
    for slot,effect in ipairs(row.effects) do
        assert(effect.slot==slot and not seen[effect.key] and effects.get(effect.key))
        assert(effect.potency>=1 and effect.potency<=3);seen[effect.key]=true
    end
end
for _ in pairs(changedIds) do changedCount=changedCount+1 end
assert(ingredientCount==91 and changedCount==11)
local heart=data.get('ingred_daedras_heart_01')
assert(heart.effects[2].key=='fortifyHealth' and heart.effects[2].potency==2)
assert(heart.effects[3].key=='impactResistance' and heart.effects[3].potency==3)
assert(heart.effects[4].key=='spellCostReduction' and heart.effects[4].potency==2)
assert(not data.findEffect('ingred_daedras_heart_01','restoreHealth')
    and not data.findEffect('ingred_daedras_heart_01','restoreStamina'))
assert(data.findEffect('ingred_cursed_daedras_heart_01','restoreMagicka').potency==2,
    'unique/cursed counterpart is outside the approved ordinary-heart edit')

local approvedValues={ingred_black_lichen_01=30,ingred_bloat_01=60,ingred_scamp_skin_01=25}
local n=0
for id,value in pairs(cfg.ingredientValueOverrides) do assert(approvedValues[id]==value);n=n+1 end
assert(n==3)
local backing,writes,priceWrites={},{},{}
local function resetIngredients()
    backing={};writes={};priceWrites={}
    for id in pairs(data.ingredients) do
        backing[id]={id=id,name='Native name:'..id,value=37,weight=0.125,
            model='native-model:'..id,icon='native-icon:'..id,script='script:'..id,
            effects={{id='restorehealth'}},nativeField={preserved=true}}
    end
    backing.ingred_black_lichen_01.value=2;backing.ingred_bloat_01.value=5;backing.ingred_scamp_skin_01.value=10
    backing.ingred_ghoul_heart_01.value=150;backing.ingred_daedras_heart_01.value=200;backing.ingred_frost_salts_01.value=75
end
local store=setmetatable({}, {
    __index=function(_,id) return backing[id] end,
    __newindex=function(_,id,draft)
        local record=copy(draft.template)
        for k,v in pairs(draft) do if k~='template' then record[k]=copy(v) end end
        record.id=id;backing[id]=record;writes[id]=(writes[id] or 0)+1
        if draft.value~=nil then priceWrites[id]=(priceWrites[id] or 0)+1 end
    end,
})
local magic={restorefatigue={id='restorefatigue'}}
local records={}
local function L(key,params) return params and (params.effects or params.effect or key) or key end
package.loaded['openmw.core']={l10n=function() return L end,magic={effects={records=magic}}}
package.loaded['scripts.Requiem.debug_log']={enabled=function() return false end,print=function() end}
package.loaded['openmw.content']={ingredients={records=store},magicEffects={records=magic},
    gameSettings={records={fWortChanceValue=15}},potions={records=records},RANGE={Self=0}}
local classify=require('scripts.Requiem.ingredient_classification_catalog')
local tooltip=balance.cooking.nativeWorldTooltip
local originalCatalog,originalTooltip=classify.enabled,tooltip.enabled
local loader=dofile('scripts/Requiem/ingredient_effect_suppression.lua').engineHandlers.onContentFilesLoaded
-- Price authority is independent of tooltip suppression. With effects disabled,
-- its only native writes are exactly the three configured prices.
resetIngredients();local original=copy(backing)
classify.enabled=false;tooltip.enabled=false;loader()
for id,record in pairs(backing) do
    assert(record.value==(approvedValues[id] or original[id].value),id..' price')
    for _,field in ipairs({'id','name','weight','model','icon','script'}) do assert(record[field]==original[id][field]) end
    assert(record.nativeField.preserved and record.effects[1].id=='restorehealth')
    assert((writes[id] or 0)==(approvedValues[id] and 1 or 0),'unexpected price-only write '..id)
end
local priceCount=0;for id,count in pairs(priceWrites) do assert(approvedValues[id] and count==1);priceCount=priceCount+1 end
assert(priceCount==3)
backing.ingred_black_lichen_01=nil;loader();assert(backing.ingred_black_lichen_01==nil,'missing native record is not synthesized')
-- Normal LOAD marker replacement must inherit the new price without changing
-- native names, visuals, script or weight of any of the91 recipe ingredients.
resetIngredients();original=copy(backing);classify.enabled=originalCatalog;tooltip.enabled=true;loader()
for id,record in pairs(backing) do
    assert(record.value==(approvedValues[id] or original[id].value),id..' inherited price')
    for _,field in ipairs({'id','name','weight','model','icon','script'}) do assert(record[field]==original[id][field]) end
    assert(record.nativeField.preserved and #record.effects==1 and record.effects[1].id=='requiem_alchemy_native_marker')
end
tooltip.enabled=originalTooltip

-- Actual canonical potion LOAD and brewing functions, not a parallel pair rule.
dofile('scripts/Requiem/potion_catalog_content.lua').engineHandlers.onContentFilesLoaded()
local globalSource=read('scripts/Requiem/alchemy_mvp_global.lua')
local grouping=assert(globalSource:match('(local function overallIngredientTier.-)\nlocal function potionForGroups'))
local brewing=assert(globalSource:match('(local function potionForGroups.-)\nlocal function copyCache'))
local generated=0
local env={cfg=cfg,data=data,quality=quality,effectCatalog=effects,potionCatalog=potions,potionRules=pricing,
    L=L,core=package.loaded['openmw.core'],tierNameKeys={},generatedPotionCache={},
    types={Potion={records=records,createRecordDraft=function(draft)
        local record=copy(draft.template);for k,v in pairs(draft) do if k~='template' then record[k]=copy(v) end end;return record
    end}},world={createRecord=function(draft)
        generated=generated+1;draft.id='Generated:rebalance:'..generated;records[draft.id]=draft;return draft
    end}}
local overall,make=compiled(grouping..'\n'..brewing..'\nreturn overallIngredientTier,potionForGroups',env)
local beforeData={get=function(id) return baseline[id] end,qualityForPotencies=data.qualityForPotencies}
local function recipe(ids,kind,old,skill)
    package.loaded['scripts.Requiem.alchemy_mvp_data'] = old and beforeData or data
    local found = pricing.ingredientGroups(ids, skill or 75)
    package.loaded['scripts.Requiem.alchemy_mvp_data'] = data
    if #found > 0 and kind then assert(effects.resultKind(found) == kind) end
    return found,#found>0 and overall(found) or nil
end
local transitions={
    {{'ingred_corkbulb_root_01','ingred_resin_01'},'potion','exclusive','standard'},
    {{'ingred_wickwheat_01','ingred_resin_01'},'potion','standard','cheap'},
    {{'ingred_saltrice_01','ingred_chokeweed_01'},'potion','cheap','bargain'},
    {{'ingred_daedras_heart_01','ingred_frost_salts_01'},'potion','standard','exclusive'},
    {{'ingred_wickwheat_01','ingred_bittergreen_petals_01'},'poison','standard','cheap'},
}
for _,case in ipairs(transitions) do
    local _,before=recipe(case[1],case[2],true);local _,after=recipe(case[1],case[2])
    assert(before==case[3] and after==case[4],table.concat(case[1],'+'))
end
local ordinary={}
for id,row in pairs(data.ingredients) do
    if (row.source=='Morrowind' or row.source=='Requiem') and not id:find('cursed',1,true)
        and not id:find('uniq',1,true) and id~='poison_goop00' then ordinary[#ordinary+1]=id end
end
table.sort(ordinary);assert(#ordinary==64)
local targets={restoreHealth={native=6,all=10,price=100},restoreMagicka={native=3,all=7,price=85},restoreStamina={native=5,all=14,price=85}}
local nativePairs={}
for key,target in pairs(targets) do
    local nativeCount,all=0,0;nativePairs[key]={}
    for i=1,#ordinary do for j=i+1,#ordinary do
        local ids={ordinary[i],ordinary[j]};local found,tier=recipe(ids)
        if #found==1 and found[1].key==key and tier=='exclusive' then
            all=all+1
            local id=assert(make(found,tier));assert(id==potions.recordId(key,'exclusive'))
            local record=assert(records[id]);assert(record.value==target.price and record.weight==0.5)
            assert(record.effects[1].magnitudeMin==12 and record.effects[1].duration==20)
            if data.get(ids[1]).source=='Morrowind' and data.get(ids[2]).source=='Morrowind' then
                nativeCount=nativeCount+1;nativePairs[key][table.concat(ids,'|')]=true
            end
        end
    end end
    assert(nativeCount==target.native and all==target.all,key..' exclusive reachability')
end
-- Independent natural-pair identity oracle, beyond aggregate counts.
for _,a in ipairs({'ingred_black_lichen_01','ingred_ghoul_heart_01'}) do
    for _,b in ipairs({'ingred_corkbulb_root_01','ingred_corprus_weepings_01','ingred_resin_01'}) do
        local ids={a,b};table.sort(ids);assert(nativePairs.restoreHealth[table.concat(ids,'|')])
    end
end
for _,ids in ipairs({{'ingred_daedras_heart_01','ingred_frost_salts_01'},
    {'ingred_daedras_heart_01','ingred_void_salts_01'},{'ingred_frost_salts_01','ingred_void_salts_01'}}) do
    assert(nativePairs.restoreMagicka[table.concat(ids,'|')])
end
for _,ids in ipairs({{'ingred_ash_salts_01','ingred_hackle-lo_leaf_01'},
    {'ingred_ash_salts_01','ingred_russula_01'},{'ingred_ash_salts_01','ingred_scamp_skin_01'},
    {'ingred_hackle-lo_leaf_01','ingred_scamp_skin_01'},{'ingred_russula_01','ingred_scamp_skin_01'}}) do
    assert(nativePairs.restoreStamina[table.concat(ids,'|')])
end
-- Shared cure and damage buffs retain their real weakest-effect caps.
local _,trap=recipe({'ingred_black_lichen_01','ingred_ghoul_heart_01'});assert(trap=='cheap')
local _,rubyTrap=recipe({'requiem_gem_powder_ruby','ingred_ghoul_heart_01'});assert(rubyTrap=='standard')
local ashScamp,ashTier=recipe({'ingred_ash_salts_01','ingred_scamp_skin_01'})
assert(#ashScamp==1 and ashTier=='exclusive' and ashScamp[1].key=='restoreStamina')
local locked=recipe({'ingred_ghoul_heart_01','ingred_resin_01'},'potion',false,50);assert(#locked==0)
report('PASS ingredient rebalance:15 accepted slots/11 ordinary records,91 distinct four-property matrices and unchanged ordinary-heart positive slots/cursed variant')
report('PASS ingredient rebalance:actual LOAD changes only3 values, preserves native fields and price inheritance through inert markers; missing records skipped')
report('PASS ingredient rebalance:actual brewing before/after, native Exclusive Health6/Magicka3/Stamina5 and powder totals10/7/14, canonical prices/lifetimes and weak-link/skill gates')
