-- Shared PLAYER analysis/UI and authoritative GLOBAL exclusion of ordinary
-- effects that the user deliberately keeps outside player enchanting.
local ui=dofile('tools/test_staff_enchanting_ui.lua')
local f=ui.f
f.actor.factions['mages guild']=8
local balance=require('scripts.Requiem.balance_config')
local catalog=require('scripts.Requiem.enchantment_catalog')
local overrides=require('scripts.Requiem.enchanting_item_overrides')
local pure=balance.pureBonuses.effects
local blocked={fortify_speech=pure.speechChecks.id,fortify_barter=pure.barter.id,
    smithing_improvement=pure.smithingImprovement.id,light='light'}
local exclusions=dofile('tools/fixtures/enchantment_transfer_exclusions.lua').excluded
for key in pairs(exclusions)do
    local def=assert(catalog.get(key))
    assert(not catalog.isLearnable(key))
    if def.ordinaryPassive then blocked[key]=assert(def.aliases[1]) end
end
assert(#catalog.learnableKeys()==53)
local learntBefore=table.concat(catalog.learnableKeys(),'|')
local results={}
local nativeSend=f.actor.sendEvent
function f.actor:sendEvent(name,data)
    results[name]=data
    nativeSend(self,name,data)
end
local function same(a,b)
    if type(a)~='table' or type(b)~='table' then return a==b end
    for k,v in pairs(a)do if not same(v,b[k])then return false end end
    for k in pairs(b)do if a[k]==nil then return false end end
    return true
end
local function commit(item,extra)
    local data={actor=f.actor,item=item,token=989,hasFundamentals=true,
        recordId=item.recordId,enchantId=f.records[item.recordId].enchant,
        teaches={'fortify_speech','fortify_barter','smithing_improvement','light','shield'}}
    for k,v in pairs(extra or {})do data[k]=v end
    f.global.eventHandlers.RequiemEnchantingDisenchant(data)
    ui.flush()
    return assert(results.RequiemEnchantingDisenchantResult)
end
local function source(profile,id)
    id=id or profile.recordId
    f.records[id]={id=id,name=id,kind='clothing',type=f.types.Clothing.TYPE.Amulet,
        enchant=profile.enchantmentId}
    local effects={}
    for _,effect in ipairs(profile.effects)do
        effects[#effects+1]={id=effect.id or pure[effect.key].id,
            range=f.core.magic.RANGE.Self,duration=0,area=0,
            magnitudeMin=effect.magnitude,magnitudeMax=effect.magnitude}
    end
    f.enchants[profile.enchantmentId]={id=profile.enchantmentId,
        type=f.core.magic.ENCHANTMENT_TYPE.ConstantEffect,effects=effects,charge=0,cost=0}
    return f.object(id)
end

ui.clearInventory();ui.clearState()
for key,id in pairs(blocked)do
    local def,resolved=catalog.resolveEffect(id)
    assert(resolved==key and def.policy=='nontransferable' and not catalog.isLearnable(key))
    for _,kind in ipairs({'weapon','armor','clothing','staff'})do
        assert(not f.rules.effectCompatible(key,kind))
    end
    local profile={recordId='ordinary-blocked-'..key,enchantmentId='fixture-blocked-'..key,
        effects={{id=id,magnitude=10}}}
    local item=source(profile)
    local plan=assert(f.rules.disenchantPlan(item))
    assert(not plan.allowed and plan.reason=='nontransferable-effect' and #plan.teaches==0
        and #plan.unique==0 and #plan.nontransferable==1)
    local knowledge=f.copy(ui.client().interface.getKnown())
    assert(not commit(item).ok and item.count==1 and same(knowledge,ui.client().interface.getKnown()),
        'forged learning consumed a blocked source or changed knowledge: '..key)
    assert(ui.client().interface.openDisenchant())
    local row=ui.itemRow(item)
    assert(not row.available and row.detail=='EnchantingStatusRemoved',
        'ordinary excluded bonus was hidden or mislabeled unique: '..key)
    local base,soul=f.object('ring'),f.gem(100)
    local created,reason=f.rules.creationPlan(base,soul,{key},{maxSoulPower=600,allowDual=true})
    assert(not created and reason=='incompatible-effect')
    local gold=f.inv:countOf('gold_001')
    f.global.eventHandlers.RequiemEnchantingCreate({actor=f.actor,item=base,soulGem=soul,
        serviceActor=f.artisan('folms mirel'),serviceMode=true,effectKeys={key},token=990,hasFundamentals=true,maxSoulPower=600})
    ui.flush()
    assert(not results.RequiemEnchantingCreateResult.ok and base.count==1 and soul.count==1
        and f.inv:countOf('gold_001')==gold,'forged service created a nontransferable bonus')
end

-- Exercise the current exact160 authenticated passive sources. Their reviewed
-- enrollment changes neither the four exclusions nor the source guards.
local retained=0
for _,family in ipairs({'sanguineArtifacts','glovePassives','shoePassives','beltPassives',
    'robePassives','amuletPassives','ringPassives'})do
    for _,profile in ipairs(balance.enchantingMvp[family].profiles)do
        if profile.disenchantable==true then
            retained=retained+1
            local plan=assert(f.rules.disenchantPlan(source(profile)))
            local teaches=type(profile.teaches)=='table' and profile.teaches or {profile.teaches}
            local available=false
            for _,key in ipairs(teaches)do if not exclusions[key] then available=true end end
            assert(plan.allowed==available,profile.recordId..': '..tostring(plan.reason))
        end
    end
end
assert(retained==160,'ordinary-source enrollment must retain the four exclusions')

-- A staff marker must not bypass the same Light exclusion. Existing found and
-- saved crafted Light staffs retain authenticated profiles and usable charge;
-- neither one may teach the form, and NPC commissioning cannot recreate it.
local lightProfile=assert(f.profiles.byKey('light'))
local lightKey='staff_requiem_alt_light'
assert(f.staffs.get(lightKey).policy=='nontransferable' and not catalog.isLearnable(lightKey))
local savedLightId='Generated:saved-light-staff'
local savedLightEnchant='Generated:saved-light-enchant'
f.records[savedLightId]={id=savedLightId,name='Saved Light Staff',kind='weapon',
    type=f.types.Weapon.TYPE.BluntTwoWide,enchant=savedLightEnchant,enchantCapacity=80}
f.enchants[savedLightEnchant]={id=savedLightEnchant,type=f.core.magic.ENCHANTMENT_TYPE.CastOnUse,
    charge=900,cost=lightProfile.chargeCost,effects={{id=lightProfile.markerEffectId}}}
local state=f.copy(f.global.engineHandlers.onSave())
state.crafted[savedLightId]={recordId=savedLightId,enchantmentId=savedLightEnchant,
    baseId='silver staff',effectKey=lightKey,charge=900}
f.global.engineHandlers.onLoad(state)
ui.client().engineHandlers.onLoad(ui.client().engineHandlers.onSave())
ui.client().engineHandlers.onUpdate();ui.flush()
local charge=require('scripts.Requiem.staff_charge')
for _,id in ipairs({lightProfile.recordId,savedLightId})do
    local item=f.object(id)
    assert(f.profiles.forItem(item).spellId=='requiem_alt_light')
    local receipt=assert(charge.reserve(item),'Light staff casting charge was disabled')
    assert(item.data.enchantmentCharge<f.enchants[f.records[id].enchant].charge)
    charge.rollback(receipt)
    local plan=assert(f.rules.disenchantPlan(item))
    assert(not plan.allowed and plan.reason=='nontransferable-effect' and #plan.teaches==0)
    local knowledge=f.copy(ui.client().interface.getKnown())
    assert(not commit(item).ok and item.count==1 and same(knowledge,ui.client().interface.getKnown()))
    assert(ui.client().interface.openDisenchant())
    local row=ui.itemRow(item)
    assert(not row.available and row.detail=='EnchantingStatusRemoved')
end
local base,soul=f.object('silver staff'),f.gem(600)
local gold=f.inv:countOf('gold_001')
local created,why=f.rules.creationPlan(base,soul,{lightKey},{maxSoulPower=600})
assert(not created and why=='incompatible-effect')
f.global.eventHandlers.RequiemEnchantingCreate({actor=f.actor,item=base,soulGem=soul,
    serviceActor=f.artisan('folms mirel'),serviceMode=true,effectKeys={lightKey},token=991,hasFundamentals=true,maxSoulPower=600})
ui.flush()
assert(not results.RequiemEnchantingCreateResult.ok and base.count==1 and soul.count==1
    and f.inv:countOf('gold_001')==gold,'staff form bypassed the Light creation exclusion')

-- Temporarily extend one real authenticated source inside this model. Production
-- source profiles remain untouched. Explicit teaches cannot transfer exclusions;
-- the entire reviewed payload and source identity still have to match.
local profile=assert(overrides.get('amulet of shield'))
local saved=f.copy(profile)
profile.effects={{id='shield',magnitude=10},{key='speechChecks',magnitude=5},
    {key='barter',magnitude=5},{key='smithingImprovement',magnitude=5},{id='light',magnitude=5}}
profile.teaches={'shield','fortify_speech','fortify_barter','smithing_improvement','light'}
local mixed=source(profile)
local plan=assert(f.rules.disenchantPlan(mixed))
assert(plan.allowed and #plan.teaches==1 and plan.teaches[1]=='shield'
    and #plan.nontransferable==4 and #plan.unique==0)
assert(f.rules.disenchantPlan(mixed,{shield=true}).reason=='already-known')
local success=commit(mixed)
assert(success.ok and mixed.count==0 and #success.teaches==1 and success.teaches[1]=='shield')
for key in pairs(blocked)do assert(not ui.client().interface.isKnown(key))end

for _,kind in ipairs({'poison','temper'})do
    local id='Generated:nontransferable-'..kind
    if kind=='poison'then
        local cache=f.storageSections.RequiemWeaponPoisonCache
        cache.origins=cache.origins or {};cache.origins[string.lower(id)]=profile.recordId
    else
        local cache=f.storageSections.RequiemSmithingUpgradeCache
        cache.variants=cache.variants or {};cache.variants[string.lower(id)]={originalRecordId=profile.recordId}
    end
    local derived=source(profile,id)
    assert(f.rules.disenchantPlan(derived).allowed)
    assert(commit(derived).ok and derived.count==0)
end
for _,id in ipairs({'foreign-mixed-copy','Generated:unregistered-mixed-copy'})do
    local item=source(profile,id)
    assert(not commit(item).ok and item.count==1,'unregistered source bypassed provenance')
end
for _,case in ipairs({'script','payload','trigger','enchant','ownership','identity','perk','remove','denied','unique'})do
    local item=source(profile)
    local extra={}
    if case=='script'then f.records[item.recordId].mwscript='quest-script'
    elseif case=='payload'then f.enchants[profile.enchantmentId].effects[2].magnitudeMax=99
    elseif case=='trigger'then f.enchants[profile.enchantmentId].type=f.core.magic.ENCHANTMENT_TYPE.CastOnUse
    elseif case=='enchant'then
        f.enchants.foreign_mixed=f.copy(f.enchants[profile.enchantmentId]);f.records[item.recordId].enchant='foreign_mixed'
    elseif case=='ownership'then item.parentContainer={}
    elseif case=='identity'then extra.recordId='changed'
    elseif case=='perk'then extra.hasFundamentals=false
    elseif case=='remove'then item.failRemove=true
    elseif case=='denied'then profile.disenchantable=false
    elseif case=='unique'then
        profile.effects[#profile.effects+1]={id='absorbhealth',magnitude=1}
        item=source(profile)
    end
    assert(not commit(item,extra).ok and item.count==1,'existing protection bypassed: '..case)
    profile.disenchantable=saved.disenchantable
    if case=='unique'then table.remove(profile.effects)end
end
-- A generic unreviewed mixture cannot silently fall back to its sole allowed
-- component, even though an authenticated reviewed mixture can teach that one.
local generic=f.copy(profile);generic.recordId='generic-unreviewed-mixed';generic.enchantmentId='generic-unreviewed-mixed-en'
local item=source(generic)
assert(f.rules.disenchantPlan(item).reason=='nontransferable-effect' and not commit(item).ok and item.count==1)
for _,field in ipairs({'teaches','trigger','effects'})do
    local original=profile[field]
    -- Keep the actual native payload while removing one required review fact.
    item=source(profile)
    profile[field]=nil
    assert(f.rules.disenchantPlan(item).reason=='nontransferable-effect' and not commit(item).ok and item.count==1,
        'unreviewed mixture omitted authenticated '..field)
    profile[field]=original
end
for k in pairs(profile)do profile[k]=nil end
for k,v in pairs(saved)do profile[k]=v end
assert(table.concat(catalog.learnableKeys(),'|')==learntBefore)
print('PASS: ordinary nontransferable effects plus Light staff form, found/saved staff usability, PLAYER status, forged GLOBAL learn/create isolation,160 passive sources, reviewed mixed-component teaching and payload/provenance/unique/transaction guards')
