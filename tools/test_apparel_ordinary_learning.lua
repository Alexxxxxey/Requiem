-- Authentic reviewed apparel sources through the shared PLAYER analysis and
-- authoritative GLOBAL destruction transaction. Engine records are modeled;
-- native inventory/destruction gameplay remains UNTESTED.
local ui=dofile('tools/test_staff_enchanting_ui.lua')
local f=ui.f
local balance=require('scripts.Requiem.balance_config')
local catalog=require('scripts.Requiem.enchantment_catalog')
local overrides=require('scripts.Requiem.enchanting_item_overrides')
local expected=dofile('tools/fixtures/apparel_learning_sources_20261025.lua')
local pure=balance.pureBonuses.effects
local function same(a,b)
    if type(a)~='table' or type(b)~='table' then return a==b end
    for k,v in pairs(a)do if not same(v,b[k])then return false end end
    for k in pairs(b)do if a[k]==nil then return false end end
    return true
end
local function equalKeys(actual,wanted)
    assert(#actual==#wanted,'wrong teaching count')
    local have={};for _,key in ipairs(actual)do assert(not have[key]);have[key]=true end
    for _,key in ipairs(wanted)do assert(have[key],'missing teaching '..key)end
end
local function source(profile,id)
    id=id or profile.recordId
    f.records[id]={id=id,name=id,kind='clothing',type=profile.sourceClothingType,
        enchant=profile.enchantmentId}
    local effects={}
    for _,effect in ipairs(profile.effects)do
        effects[#effects+1]={id=effect.id or assert(pure[effect.key]).id,
            range=f.core.magic.RANGE.Self,duration=0,area=0,
            magnitudeMin=effect.magnitude,magnitudeMax=effect.magnitude}
    end
    f.enchants[profile.enchantmentId]={id=profile.enchantmentId,
        type=f.core.magic.ENCHANTMENT_TYPE.ConstantEffect,effects=effects,charge=0,cost=0}
    return f.object(id)
end
local results={}
local nativeSend=f.actor.sendEvent
function f.actor:sendEvent(name,data)results[name]=data;nativeSend(self,name,data)end
local function commit(item,extra)
    results.RequiemEnchantingDisenchantResult=nil
    local data={actor=f.actor,item=item,token=625,hasFundamentals=true,
        recordId=item.recordId,enchantId=f.records[item.recordId].enchant,
        -- A caller cannot decide what an authenticated source teaches.
        teaches={'vampiric_aura','fortify_barter','light','fortify_health'}}
    for k,v in pairs(extra or {})do data[k]=v end
    f.global.eventHandlers.RequiemEnchantingDisenchant(data);ui.flush()
    return assert(results.RequiemEnchantingDisenchantResult)
end
ui.clearInventory();ui.clearState()
local permittedKeys=dofile('tools/fixtures/enchantment_transfer_exclusions.lua').permitted
local count,mixed,retained=0,0,0
local permitted,earned={},{}
for _,family in ipairs({'sanguineArtifacts','glovePassives','shoePassives',
    'beltPassives','robePassives','amuletPassives','ringPassives'})do
    for _,profile in ipairs(balance.enchantingMvp[family].profiles)do
        local wanted=expected[profile.recordId]
        local item=source(profile)
        local plan=assert(f.rules.disenchantPlan(item))
        if wanted then wanted=permittedKeys(wanted) end
        if wanted and #wanted==0 then
            assert(not plan.allowed and #plan.teaches==0 and plan.reason=='nontransferable-effect')
            assert(not commit(item).ok and item.count==1)
        elseif wanted then
            count=count+1
            assert(profile.disenchantable==true and profile.trigger=='constant',profile.recordId)
            assert(profile.teaches and profile.effects and profile.enchantmentId)
            assert(plan.allowed,profile.recordId..': '..plan.reason)
            equalKeys(plan.teaches,wanted)
            for _,key in ipairs(plan.teaches)do
                assert(catalog.isLearnable(key));permitted[key]=true
            end
            if #wanted>1 then mixed=mixed+1 end
            if profile.reason~='reviewed-ordinary-passive' then retained=retained+1 end
            local allKnown={};for _,key in ipairs(wanted)do allKnown[key]=true end
            assert(f.rules.disenchantPlan(item,allKnown).reason=='already-known')
            if #wanted>1 then
                allKnown[wanted[#wanted]]=nil
                assert(f.rules.disenchantPlan(item,allKnown).allowed)
            end
            -- Every newly allowed source is checked with an altered native
            -- magnitude and trigger before its successful destruction.
            local actual=f.enchants[profile.enchantmentId]
            actual.effects[1].magnitudeMax=actual.effects[1].magnitudeMax+1
            local altered=assert(f.rules.disenchantPlan(item))
            assert(not altered.allowed and altered.reason=='unsupported-effect',profile.recordId)
            actual.effects[1].magnitudeMax=actual.effects[1].magnitudeMax-1
            actual.effects[1].area=1
            assert(not f.rules.disenchantPlan(item).allowed,profile.recordId..' changed area')
            actual.effects[1].area=0
            actual.type=f.core.magic.ENCHANTMENT_TYPE.CastOnUse
            assert(not f.rules.disenchantPlan(item).allowed,profile.recordId..' changed trigger')
            actual.type=f.core.magic.ENCHANTMENT_TYPE.ConstantEffect
            -- Reset just PLAYER knowledge so repeated ordinary variants still
            -- exercise a genuine menu request with its pending token.
            ui.client().engineHandlers.onLoad(nil)
            assert(ui.client().interface.openDisenchant())
            ui.choose(item);ui.click('EnchantingLearnButton');ui.click('EnchantingConfirmDestroy');ui.flush()
            local result=assert(results.RequiemEnchantingDisenchantResult)
            assert(result.ok and item.count==0,profile.recordId..': '..tostring(result.reason))
            equalKeys(result.teaches,wanted)
            for _,key in ipairs(wanted)do assert(ui.client().interface.isKnown(key));earned[key]=true end
        else
            assert(profile.disenchantable==false,profile.recordId..' outside approved scope')
            assert(not plan.allowed,profile.recordId..' protected source was opened')
            assert(not commit(item).ok and item.count==1,profile.recordId..' protected source consumed')
        end
    end
end
assert(count==144 and retained==15 and mixed==33, 'reviewed transferable source inventory')
local fixtureCount=0;for id in pairs(expected)do fixtureCount=fixtureCount+1;assert(overrides.get(id))end
assert(fixtureCount==160)
local kindCount=0;for _ in pairs(permitted)do kindCount=kindCount+1 end
assert(kindCount==28)

for _,id in ipairs({'hortatorrobe','hortatorring','hortatorbelt','blood ring',
    'bm_ring_aesliip','belt of the armor of god'})do
    local p=assert(overrides.get(id));assert(p.disenchantable==false and p.reason=='special-unique')
    assert(not commit(source(p)).ok)
end
for _,key in ipairs({'fortify_speech','fortify_barter','smithing_improvement','light'})do
    assert(not ui.client().interface.isKnown(key),'excluded component was taught')
end
local jack=assert(overrides.get('belt of jack of trades'))
local jackPlan=assert(f.rules.disenchantPlan(source(jack)))
equalKeys(jackPlan.teaches,{'lockpicking_precision'})
assert(#jackPlan.nontransferable==2 and #jackPlan.unique==0)
for _,id in ipairs({'amulet of 6th house','ring of wildfire'})do
    local p=assert(overrides.get(id));local plan=assert(f.rules.disenchantPlan(source(p)))
    assert(#p.effects==2 and #plan.teaches==#permittedKeys(expected[id]) and plan.allowed==(#plan.teaches>0),'penalty copied into knowledge')
end

-- Complete identity, source provenance and transaction guards apply to the
-- new sources as well as the fifteen previously permitted templates.
local profile=assert(overrides.get('ring of the five fingers of pai'))
local saved=f.copy(profile)
for _,kind in ipairs({'poison','temper'})do
    local id='Generated:ordinary-apparel-'..kind
    if kind=='poison' then
        local cache=f.storageSections.RequiemWeaponPoisonCache
        cache.origins=cache.origins or {};cache.origins[string.lower(id)]=profile.recordId
    else
        local cache=f.storageSections.RequiemSmithingUpgradeCache
        cache.variants=cache.variants or {};cache.variants[string.lower(id)]={originalRecordId=profile.recordId}
    end
    local item=source(profile,id)
    assert(f.rules.disenchantPlan(item).allowed and commit(item).ok and item.count==0)
end
for _,id in ipairs({'foreign-private-apparel-copy','Generated:unregistered-apparel-copy'})do
    local item=source(profile,id)
    assert(not f.rules.disenchantPlan(item).allowed and not commit(item).ok and item.count==1)
end
for _,case in ipairs({'script','enchant','ownership','identity','perk','remove','denied','unique'})do
    local item=source(profile)
    local extra={}
    if case=='script' then f.records[item.recordId].mwscript='quest-sensitive'
    elseif case=='enchant' then
        f.enchants.foreign_apparel=f.copy(f.enchants[profile.enchantmentId])
        f.records[item.recordId].enchant='foreign_apparel'
    elseif case=='ownership' then item.parentContainer={}
    elseif case=='identity' then extra.recordId='changed'
    elseif case=='perk' then extra.hasFundamentals=false
    elseif case=='remove' then item.failRemove=true
    elseif case=='denied' then profile.disenchantable=false
    elseif case=='unique' then
        profile.effects[#profile.effects+1]={id='absorbhealth',magnitude=1};item=source(profile)
    end
    local knowledge=f.copy(ui.client().interface.getKnown())
    assert(not commit(item,extra).ok and item.count==1,'bypassed '..case)
    assert(same(knowledge,ui.client().interface.getKnown()),'failed transaction changed knowledge')
    profile.disenchantable=saved.disenchantable
    if case=='unique' then table.remove(profile.effects)end
end
for _,field in ipairs({'teaches','trigger','effects'})do
    local item=source(jack);local old=jack[field];jack[field]=nil
    assert(not f.rules.disenchantPlan(item).allowed and not commit(item).ok and item.count==1,
        'mixed source omitted authenticated '..field)
    jack[field]=old
end
-- Combine only effects actually received from successful menu transactions,
-- then exercise the unchanged current-implementation knowledge save/load.
ui.client().engineHandlers.onLoad({schema=2,known=earned})
local state=f.copy(ui.client().engineHandlers.onSave())
ui.client().engineHandlers.onLoad(state)
for key in pairs(permitted)do assert(ui.client().interface.isKnown(key),'knowledge save/load '..key)end
print('PASS: 160 reviewed passive sources, 144 teach 28 kinds including 33 multi-effect sources, individual learning, penalties/exclusions, all protected profiles, six unique denials, payload/provenance/transaction guards and knowledge save/load')
