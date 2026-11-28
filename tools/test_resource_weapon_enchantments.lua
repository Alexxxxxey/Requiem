-- Resource enchantments use the shared owned melee-contact and enchanting
-- owners. Exercise real PLAYER menus and GLOBAL transactions, not item grants.
local ui=dofile('tools/test_staff_enchanting_ui.lua')
local f=ui.f
f.actor.factions.telvanni=8
local catalog=require('scripts.Requiem.enchantment_catalog')
local display=require('scripts.Requiem.equipment_display_effects')
local bows=require('scripts.Requiem.bow_enchantments')
local cases={
    {key='damage_magicka',id='damagemagicka'},
    {key='damage_stamina',id='damagefatigue'},
    {key='absorb_magicka',id='absorbmagicka'},
    {key='absorb_stamina',id='absorbfatigue'},
}
local results={}
local nativeSend=f.actor.sendEvent
function f.actor:sendEvent(name,data)
    results[name]=data
    nativeSend(self,name,data)
end
local function source(id,effects)
    local enchantId=id..'_en'
    f.records[id]={id=id,name=id,kind='weapon',type=f.types.Weapon.TYPE.LongBladeOneHand,enchant=enchantId}
    f.enchants[enchantId]={type=f.core.magic.ENCHANTMENT_TYPE.CastOnStrike,charge=200,cost=20,effects=effects}
    return f.object(id)
end
local function learn(item,keys)
    f.global.eventHandlers.RequiemEnchantingDisenchant({actor=f.actor,item=item,hasFundamentals=true,
        recordId=item.recordId,enchantId=f.records[item.recordId].enchant,teaches=keys,token=641})
    ui.flush()
    return assert(results.RequiemEnchantingDisenchantResult)
end
local function create(base,soul,key,options)
    local request={actor=f.actor,item=base,soulGem=soul,effectKeys={key},hasFundamentals=true,
        maxSoulPower=600,token=642}
    for k,v in pairs(options or {})do request[k]=v end
    f.global.eventHandlers.RequiemEnchantingCreate(request)
    ui.flush()
    return assert(results.RequiemEnchantingCreateResult)
end
local function created(result)
    assert(result.ok,result.reason)
    for _,item in ipairs(f.objects)do
        if item.count>0 and item.recordId==result.resultRecordId then return item end
    end
    error('successful creation returned no inventory object')
end
local function assertSummary(held,payload)
    assert(held.type==f.core.magic.ENCHANTMENT_TYPE.CastOnUse and #held.effects==1
        and display.matchesContact(held.effects,payload.effects),'held resource summary differs from its private payload')
    local row=held.effects[1]
    assert(display.isDisplayEffect(row)and row.id~=payload.effects[1].id
        and row.magnitudeMin==0 and row.magnitudeMax==0 and row.duration==0 and row.area==0
        and #display.strip(held.effects)==0 and not bows.allowed(row),
        'a descriptive world row acquired a real contact effect/native payload')
end

local function checkTransferable(case)
    f.effects[case.id]={id=case.id,hasMagnitude=true,hasDuration=true}
    local def,key,status=catalog.resolveEffect({id=case.id})
    assert(def and key==case.key and status=='catalogue' and catalog.isLearnable(key))
    assert(f.rules.effectCompatible(key,'weapon'))
    for _,kind in ipairs({'armor','clothing','staff'})do
        assert(not f.rules.effectCompatible(key,kind),key..' allowed on '..kind)
    end

    ui.clearInventory();ui.clearState()
    local sourceId='resource-enchant-source-'..key
    local item=source(sourceId,{{id=case.id,range=f.core.magic.RANGE.Touch,
        duration=7,magnitudeMin=99,magnitudeMax=99}})
    local row=assert(f.rules.disenchantPlan(item))
    assert(row.allowed and #row.teaches==1 and row.teaches[1]==key)
    -- The GLOBAL owner must derive the actual learned effect, ignoring forged
    -- keys sent by a stale or modified PLAYER menu.
    local learned=learn(item,{'fire_damage','absorb_health','paralysis'})
    assert(learned.ok and item.count==0 and #learned.teaches==1 and learned.teaches[1]==key)

    -- Repeat through the actual ordinary-source menu, then create the weapon.
    ui.clearInventory();ui.clearState();ui.learn(sourceId,key)
    local client=ui.client()
    local state=f.copy(client.engineHandlers.onSave())
    assert(state.known[key] and not state.known.absorb_health and not state.known.paralysis)
    client.engineHandlers.onLoad(state)
    assert(client.interface.isKnown(key),'current PLAYER save lost '..key)
    local duplicate=f.object(sourceId)
    assert(client.interface.openDisenchant())
    local knownRow=ui.itemRow(duplicate)
    assert(not knownRow.available and knownRow.detail=='EnchantingStatusKnown')

    local base,soul=f.object('sword'),f.gem(100)
    local planned=assert(f.rules.creationPlan(base,soul,{key},{maxSoulPower=600}))
    local expected=assert(f.rules.weaponMagnitude(key,planned.normalPowerValue))
    assert(planned.magnitude==expected)
    assert(client.interface.openEnchant());ui.choose(base)
    ui.tab('soul');ui.choose(soul)
    ui.tab('effect');ui.chooseEffect(key)
    ui.click('EnchantingCreateButton');ui.flush()
    local weapon=created(assert(results.RequiemEnchantingCreateResult))
    assert(base.count==0 and soul.count==0)
    local visible=f.enchants[f.records[weapon.recordId].enchant]
    local _,enchant,descriptor=bows.meleeSource(weapon)
    assert(enchant and descriptor.payloadEnchantmentId)
    assert(enchant.type==f.core.magic.ENCHANTMENT_TYPE.CastOnUse and #enchant.effects==1)
    local effect=enchant.effects[1]
    assert(effect.id==case.id and effect.range==f.core.magic.RANGE.Touch)
    assert(effect.magnitudeMin==expected and effect.magnitudeMax==expected and effect.duration==1,
        'found resource source strength leaked into learned archetype power')
    assert(enchant.charge==planned.charge and enchant.cost==planned.cost)
    assertSummary(visible,enchant)

    weapon.data.enchantmentCharge=50
    local rechargeSoul=f.gem(10)
    f.global.eventHandlers.RequiemEnchantingRecharge({actor=f.actor,item=weapon,soulGem=rechargeSoul,
        hasFundamentals=true,token=643})
    ui.flush()
    assert(results.RequiemEnchantingRechargeResult.ok and weapon.data.enchantmentCharge==60
        and rechargeSoul.count==0)
    local playerSave,globalSave=f.copy(client.engineHandlers.onSave()),f.copy(f.global.engineHandlers.onSave())
    client.engineHandlers.onLoad(playerSave);f.global.engineHandlers.onLoad(globalSave)
    assert(client.interface.isKnown(key) and weapon.data.enchantmentCharge==60)
    assert(f.rules.rechargePlan(weapon,f.gem(10)),'current native result lost recharge eligibility')

    -- NPC service uses the same weapon-only catalogue; payment and ownership
    -- stay in the existing transaction rather than a special resource route.
    f.object('gold_001',10000)
    local serviceBase,serviceSoul=f.object('sword'),f.gem(100)
    local servicePlan=assert(f.rules.creationPlan(serviceBase,serviceSoul,{key},{maxSoulPower=600,serviceMode=true}))
    local commissioned=created(create(serviceBase,serviceSoul,key,{serviceActor=f.artisan('galar rothan'),serviceMode=true}))
    assert(serviceBase.count==0 and serviceSoul.count==0)
    local serviceVisible=f.enchants[f.records[commissioned.recordId].enchant]
    local _,serviceEnchant,serviceDescriptor=bows.meleeSource(commissioned)
    assert(serviceEnchant and serviceDescriptor.payloadEnchantmentId)
    assert(serviceEnchant.type==f.core.magic.ENCHANTMENT_TYPE.CastOnUse
        and #serviceEnchant.effects==1 and serviceEnchant.effects[1].id==case.id)
    assert(serviceEnchant.effects[1].magnitudeMin==f.rules.weaponMagnitude(key,servicePlan.normalPowerValue)
        and serviceEnchant.effects[1].magnitudeMax==serviceEnchant.effects[1].magnitudeMin
        and serviceEnchant.charge==servicePlan.charge and serviceEnchant.cost==servicePlan.cost)
    assertSummary(serviceVisible,serviceEnchant)

    for _,baseId in ipairs({'bracer','ring'})do
        for _,serviceMode in ipairs({false,true})do
            local apparel,gem=f.object(baseId),f.gem(100)
            local plan,reason=f.rules.creationPlan(apparel,gem,{key},{maxSoulPower=600})
            assert(not plan and reason=='incompatible-effect')
            local rejected=create(apparel,gem,key,{serviceActor=f.artisan('galar rothan'),serviceMode=serviceMode})
            assert(not rejected.ok and rejected.reason=='incompatible-effect'
                and apparel.count==1 and gem.count==1,'resource enchantment escaped weapon-only gate')
        end
    end
end
for _,case in ipairs(cases)do
    if case.key=='absorb_magicka' or case.key=='absorb_stamina' then
        assert(not catalog.isLearnable(case.key))
        local found=source('unreviewed-'..case.key,{{id=case.id}})
        assert(not learn(found,{case.key}).ok and found.count==1)
        for _,paid in ipairs({false,true})do
            local blank,soul=f.object('sword'),f.gem(100)
            assert(not create(blank,soul,case.key,{serviceActor=f.artisan('elbert nermarc'),serviceMode=paid}).ok)
            assert(blank.count==1 and soul.count==1)
        end
    else
        checkTransferable(case)
    end
end
print('PASS: four resource archetypes, authoritative source learning, actual PLAYER learn/create/recharge, owned real Touch payload, current-save knowledge/charge, NPC service and weapon-only creation gates')

-- Promoting resource absorption to ordinary knowledge does not grant permission
-- to destroy an artifact, including registered tempered versions of that item.
ui.clearInventory();ui.clearState()
for _,id in ipairs({'mace of molag bal_unique','sunder','keening','katana_goldbrand_unique'})do
    for _,derived in ipairs({false,true})do
        local recordId=derived and 'Generated:resource-artifact-'..id or id
        if derived then
            local section=f.storageSections.RequiemSmithingUpgradeCache
            section.variants=section.variants or {}
            section.variants[string.lower(recordId)]={originalRecordId=id}
        end
        local artifact=source(recordId,{{id='absorbmagicka'},{id='absorbfatigue'}})
        local row=assert(f.rules.disenchantPlan(artifact))
        assert(not row.allowed and row.reason=='unique-or-quest-id')
        local rejected=learn(artifact,{'absorb_magicka','absorb_stamina'})
        assert(not rejected.ok and artifact.count==1,'resource promotion removed artifact protection: '..id)
    end
end
-- These named sources have since received their reviewed unique profiles.
-- Neither their former native resource payload nor a registered temper origin
-- may bypass the current exact source protection.
for _,case in ipairs({
    {id="karpal's friend",effects={{id='damagefatigue'}},key='damage_stamina'},
    {id='dagoth dagger',effects={{id='absorbfatigue'},
        {id='drainfatigue',range=f.core.magic.RANGE.Self}},key='absorb_stamina'},
})do
    local policy=assert(require('scripts.Requiem.enchanting_item_overrides').get(case.id))
    assert(policy.disenchantable==false and policy.reason=='reviewed-unique-weapon')
    for _,derived in ipairs({false,true})do
        local recordId=derived and 'Generated:resource-pending-'..case.id or case.id
        if derived then
            local section=f.storageSections.RequiemSmithingUpgradeCache
            section.variants=section.variants or {}
            section.variants[string.lower(recordId)]={originalRecordId=case.id}
        end
        local item=source(recordId,case.effects)
        local row=assert(f.rules.disenchantPlan(item))
        assert(not row.allowed and row.reason==policy.reason)
        assert(not learn(item,{case.key}).ok and item.count==1,
            'resource promotion bypassed reviewed unique source protection: '..case.id)
    end
end
assert(not catalog.isLearnable('absorb_health') and catalog.get('absorb_health').policy=='unique')
assert(not catalog.isLearnable('poison_damage') and catalog.get('poison_damage').policy=='unique')
assert(not catalog.isLearnable('paralysis'))
local def,key,status=catalog.resolveEffect('paralyze')
assert(not def and not key and status=='removed')
for _,id in ipairs({'drainmagicka','drainfatigue'})do
    def,key,status=catalog.resolveEffect(id)
    assert(not def and not key,'native temporary Drain was promoted as permanent resource damage')
    local item=source('resource-drain-negative-'..id,{{id=id}})
    local row=assert(f.rules.disenchantPlan(item))
    assert(not row.allowed and #row.teaches==0)
    assert(not learn(item,{'damage_magicka','damage_stamina'}).ok and item.count==1)
end
print('PASS: Molag Bal/artifact/reviewed unique sources and registered temper protection, health absorption/poison remain unique, paralysis removed and native Drain aliases cannot teach resource damage')
