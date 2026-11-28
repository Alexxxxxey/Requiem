-- Actual GLOBAL learn/create/charge/current-save authority for active apparel.
-- Reuse engine stubs only; all catalogue, profile and transaction code is real.
local ui=dofile('tools/test_staff_enchanting_ui.lua')
local f=ui.f
local balance=require('scripts.Requiem.balance_config')
local active=require('scripts.Requiem.active_item_enchanting')
local items=require('scripts.Requiem.channel_item_profiles')
local catalog=require('scripts.Requiem.enchantment_catalog')
local rules=f.rules
local I,types,core=f.I,f.types,f.core
I.RequiemEnchanting=f.global.interface
f.records.active_ring={id='active_ring',kind='clothing',type=types.Clothing.TYPE.Ring,
    name='Ordinary ring',enchantCapacity=500,value=20}
f.records.active_amulet={id='active_amulet',kind='clothing',type=types.Clothing.TYPE.Amulet,
    name='Ordinary amulet',enchantCapacity=500,value=20}
f.records.active_armor={id='active_armor',kind='armor',type=types.Armor.TYPE.Cuirass,
    name='Ordinary cuirass',enchantCapacity=500,value=20}
f.records.active_helmet={id='active_helmet',kind='armor',type=types.Armor.TYPE.Helmet,
    name='Ordinary helmet',enchantCapacity=500,value=20}
f.records.active_boots={id='active_boots',kind='armor',type=types.Armor.TYPE.Boots,
    name='Ordinary boots',enchantCapacity=500,value=20}
f.records.active_shoes={id='active_shoes',kind='clothing',type=types.Clothing.TYPE.Shoes,
    name='Ordinary shoes',enchantCapacity=500,value=20}
local expectedSources={['amulet of water walking']='item_waterwalking',
    ['amulet of almsivi intervention']='item_almsivi',['amulet of divine intervention']='item_divine',
    ['amulet of mark']='item_mark',['amulet of recall']='item_recall',
    ['hawkshaw ring']='item_open_novice',mark_ring='item_mark'}
for _,p in ipairs(items.all())do if p.boundArmorBonus then expectedSources[p.recordId]='item_bound_armor'end end
local replies={}
local send=f.actor.sendEvent
function f.actor:sendEvent(name,data)replies[name]=data;send(self,name,data)end
local function result(name)return assert(replies[name])end
local excluded=dofile('tools/fixtures/enchantment_transfer_exclusions.lua').excluded
local sourceCount=0
for _,p in ipairs(items.all())do
    f.effects[p.markerEffectId]={id=p.markerEffectId,hasMagnitude=false,hasDuration=false}
    f.enchants[p.enchantmentId]={id=p.enchantmentId,type=core.magic.ENCHANTMENT_TYPE.CastOnUse,
        cost=p.chargeCost,charge=p.maxCharge,effects={{id=p.markerEffectId,range=p.markerRange=='target'and 2 or 0,
            area=0,duration=0,magnitudeMin=0,magnitudeMax=0}}}
    f.records[p.recordId]={id=p.recordId,kind=p.sourceKind or 'clothing',type=p.sourceType or p.sourceClothingType,
        enchant=p.enchantmentId,name=p.recordId}
    local source=f.object(p.recordId)
    local plan=assert(rules.disenchantPlan(source))
    if expectedSources[p.recordId]then
        sourceCount=sourceCount+1
        assert(not plan.allowed and plan.reason=='nontransferable-effect' and #plan.teaches==0,p.recordId)
        local enchant=f.enchants[p.enchantmentId]
        for _,mutation in ipairs({{'cost',p.chargeCost+1},{'charge',p.maxCharge+1},
            {'area',1},{'id','restorehealth'},{'magnitudeMin',1},{'duration',1}})do
            local owner=(mutation[1]=='cost'or mutation[1]=='charge')and enchant or enchant.effects[1]
            local before=owner[mutation[1]];owner[mutation[1]]=mutation[2]
            assert(not rules.disenchantPlan(source).allowed and source.count==1,'corrupt fixed source allowed')
            f.global.eventHandlers.RequiemEnchantingDisenchant({actor=f.actor,item=source,recordId=p.recordId,
                enchantId=p.enchantmentId,hasFundamentals=true})
            assert(not result('RequiemEnchantingDisenchantResult').ok and source.count==1)
            owner[mutation[1]]=before
        end
        f.records[p.recordId].mwscript='quest';assert(not rules.disenchantPlan(source).allowed)
        f.records[p.recordId].mwscript=''
        assert(not rules.disenchantPlan(source,{[expectedSources[p.recordId]]=true}).allowed)
        f.global.eventHandlers.RequiemEnchantingDisenchant({actor=f.actor,item=source,recordId=p.recordId,
            enchantId=p.enchantmentId,hasFundamentals=true,teaches={'forged'}})
        local learned=result('RequiemEnchantingDisenchantResult')
        assert(not learned.ok and source.count==1)
    else
        assert(not plan.allowed,p.recordId..' protected source opened')
        assert(source.count==1)
    end
    -- Matching selector on a foreign record cannot inherit the reviewed source.
    local foreign='foreign-'..p.recordId
    f.records[foreign]={id=foreign,kind=p.sourceKind or 'clothing',type=p.sourceType or p.sourceClothingType,enchant=p.enchantmentId}
    assert(not rules.disenchantPlan(f.object(foreign)).allowed)
end
assert(sourceCount==14 and #items.all()==24)
for key in pairs(active.entries)do
    local id=active.markerEffect(key)
    f.effects[id]={id=id,hasMagnitude=false,hasDuration=false}
end
local function create(key,kind,power,extra)
    I.RequiemEnchanting=f.global.interface
    local baseId=kind=='helmet'and'active_helmet'or kind=='armor'and'active_boots'or kind=='shoes'and'active_shoes'
        or kind=='amulet'and'active_amulet'or kind=='cuirass'and'active_armor'or'active_ring'
    local base=f.object(baseId)
    local gem=f.gem(power or 600)
    local request={actor=f.actor,item=base,soulGem=gem,effectKeys={key},hasFundamentals=true,
        maxSoulPower=600,allowDual=true,token=551}
    for k,v in pairs(extra or {})do request[k]=v end
    f.global.eventHandlers.RequiemEnchantingCreate(request)
    local outcome=result('RequiemEnchantingCreateResult')
    if not outcome.ok then return nil,outcome,base,gem end
    local object
    for _,o in ipairs(f.objects)do if o.recordId==outcome.resultRecordId and o.count>0 then object=o end end
    assert(object and base.count==0 and gem.count==0)
    return object,outcome
end
local formCount=0
for key,def in pairs(active.entries)do
    formCount=formCount+1
    assert(catalog.isLearnable(key)==(not excluded[key]) and def.activeItem and not def.ordinaryPassive and #def.aliases==0)
    local row=assert(rules.effectRecord(key));assert(row.id==active.markerEffect(key))
    for _,selector in ipairs({'clothing','amulet','helmet','armor','shoes','cuirass'})do
        local object,outcome,base,gem=create(key,selector)
        assert(not object and outcome.reason=='incompatible-effect' and base.count==1 and gem.count==1)
    end
    -- Both independent thresholds and the no-mixing constraint use the shared
    -- preview and authoritative commit; all failed selections retain inputs.
    local testId='active_ring'
    local base=f.object(testId);local gem=f.gem(def.minimumSoulPower-1)
    assert(not rules.creationPlan(base,gem,{key},{maxSoulPower=600}))
    f.records[testId].enchantCapacity=def.minimumCapacity-1
    assert(not rules.creationPlan(base,f.gem(600),{key},{maxSoulPower=600}))
    f.records[testId].enchantCapacity=500
    for _,keys in ipairs({{key,'shield'},{'shield',key},{key,'item_mark'}})do
        if keys[1]~=keys[2]then
            local failed,reply,b,g=create(key,'clothing',600,{effectKeys=keys})
            assert(not failed and not reply.ok and b.count==1 and g.count==1)
        end
    end
    assert(not rules.creationPlan(f.object('active_shoes'),f.gem(600),{key},{maxSoulPower=600}))
    assert(not rules.creationPlan(f.object('active_armor'),f.gem(600),{key},{maxSoulPower=600}))
    assert(not rules.creationPlan(f.object('sword'),f.gem(600),{key},{maxSoulPower=600}))
end
assert(formCount==14)
-- A registered active item can still cast after reload, but cannot teach its
-- form or establish a source for future player recipes.
local saved=f.copy(f.global.engineHandlers.onSave())
local id,enchant='Generated:saved-active-ring','Generated:saved-active-enchantment'
local entry={kind='active-item',recordId=id,enchantmentId=enchant,effectKey='item_mark',
    baseId='active_ring',sourceKind='clothing',sourceType=types.Clothing.TYPE.Ring,charge=600}
local profile=assert(active.profile(entry))
f.records[id]={id=id,name=id,kind='clothing',type=entry.sourceType,enchant=enchant}
f.enchants[enchant]={id=enchant,type=core.magic.ENCHANTMENT_TYPE.CastOnUse,charge=600,cost=profile.chargeCost,
    effects={{id=profile.markerEffectId,range=core.magic.RANGE.Self,area=0,duration=0,magnitudeMin=0,magnitudeMax=0}}}
saved.crafted[id]=entry
local made={f.object(id)}
f.global.engineHandlers.onNewGame();assert(not items.forItem(made[1]))
f.global.engineHandlers.onLoad(saved);assert(items.forItem(made[1]))
assert(not rules.disenchantPlan(made[1]).allowed)
f.global.eventHandlers.RequiemEnchantingStaffRequest({actor=f.actor})
local sync=result('RequiemEnchantingStaffProfiles')
local clientProfiles={}
for id,entry in pairs(sync.itemEntries)do clientProfiles[id]=assert(active.profile(entry))end
I.RequiemEnchanting={getCraftedItemProfile=function(id)return clientProfiles[id]end}
for _,object in ipairs(made)do assert(items.forItem(object))end
-- Charge reserve/finalize/cancel remains the exact shared GLOBAL ledger, even
-- for generated armor. A refunded packet never overwrites intervening debits.
I.RequiemEnchanting=f.global.interface
f.actor.cell={id='active-cell'}
function f.actor:isValid()return true end
local selected
types.Actor.getSelectedSpell=function()return nil end
types.Actor.getSelectedEnchantedItem=function()return selected end
types.Actor.STANCE={Spell=1,Weapon=2}
types.Actor.getStance=function()return 1 end
types.Actor.canMove=function()return true end
types.Actor.isDead=function()return false end
core.isWorldPaused=function()return false end
local payments=dofile('scripts/Requiem/staff_test_global.lua')
for serial,object in ipairs(made)do
    selected=object
    local p=items.forItem(object)
    local request={actor=f.actor,item=object,recordId=object.recordId,cellId='active-cell',
        token=tostring(serial),sourceKind='enchantedItem',spellId=p.spellId,sourceToken=tostring(serial)}
    payments.eventHandlers.RequiemStaffTestPay(request)
    assert(result('RequiemChannelItemPaid').ok and object.data.enchantmentCharge==600-p.chargeCost)
    payments.eventHandlers.RequiemStaffTestPay(request)
    assert(object.data.enchantmentCharge==600-p.chargeCost,'payment replay charged twice')
    object.data.enchantmentCharge=object.data.enchantmentCharge-1
    payments.eventHandlers.RequiemStaffTestCancel(request)
    assert(object.data.enchantmentCharge==599,'refund replaced another debit')
end
-- Source reuse on a commissioned two-effect constant item is authenticated by
-- the same crafted ledger, including after load. Tampering stays nonlearnable.
local keys={'shield','fortify_health'}
f.effects[balance.pureBonuses.effects.maxHealth.id]={id=balance.pureBonuses.effects.maxHealth.id,hasMagnitude=true,hasDuration=true}
local mixed,reply=create('shield','clothing',100,{effectKeys=keys})
assert(mixed,reply.reason)
local plan=rules.disenchantPlan(mixed)
assert(plan.allowed and #plan.teaches==2,'commissioned mixed item lost authoritative teaching')
saved=f.copy(f.global.engineHandlers.onSave());f.global.engineHandlers.onLoad(saved)
assert(rules.disenchantPlan(mixed).allowed)
local ench=f.enchants[f.records[mixed.recordId].enchant]
local entry=saved.crafted[mixed.recordId]
local speed=assert(balance.pureBonuses.effects.attackSpeed.id)
entry.effectKeys[2],entry.effects[2].id='attack_speed',speed
ench.effects[2].id=speed
f.global.engineHandlers.onLoad(saved)
local remaining=rules.disenchantPlan(mixed)
assert(remaining.allowed and #remaining.teaches==1 and remaining.teaches[1]=='shield')
assert(rules.disenchantPlan(mixed,{shield=true}).reason=='already-known')
ench.effects[2].magnitudeMin=99;assert(not rules.disenchantPlan(mixed).allowed)
-- An authored artifact can have a perfectly ordinary-looking ID. Creation and
-- registered generated sources must retain the database classification rather
-- than relying on names or falling back to a single recognized passive row.
local database=require('scripts.Requiem.equipment_database').items
local trophyId='curated plain trophy'
local prior=database[trophyId]
database[trophyId]={artifact=true}
f.records[trophyId]={id=trophyId,kind='clothing',type=types.Clothing.TYPE.Ring,
    name='Plain Trophy',enchantCapacity=500,value=20}
for _,keys in ipairs({{'shield'},{'shield','fortify_health'},{'item_detect_enchantment'}})do
    for _,service in ipairs({false,true})do
        local blank,soul=f.object(trophyId),f.gem(600)
        f.global.eventHandlers.RequiemEnchantingCreate({actor=f.actor,item=blank,soulGem=soul,effectKeys=keys,
            hasFundamentals=true,maxSoulPower=600,allowDual=true,serviceActor=f.artisan('elbert nermarc'),serviceMode=service})
        local denied=result('RequiemEnchantingCreateResult')
        assert(not denied.ok and denied.reason=='unique-or-quest-id'and blank.count==1 and soul.count==1)
    end
end
local protectedState=f.copy(f.global.engineHandlers.onSave())
local protectedObjects={}
for _,case in ipairs({{'passive',{'shield'}},{'mixed',{'shield','fortify_health'}},{'active',{'item_detect_enchantment'}}})do
    local recordId='Generated:protected-origin-'..case[1]
    local enchantId=recordId..'-en'
    local keys=case[2]
    local entry={kind=case[1]=='active'and'active-item'or'apparel',recordId=recordId,
        baseId=trophyId,enchantmentId=enchantId,sourceKind='clothing',sourceType=types.Clothing.TYPE.Ring}
    local enchant={type=case[1]=='active'and core.magic.ENCHANTMENT_TYPE.CastOnUse
        or core.magic.ENCHANTMENT_TYPE.ConstantEffect,charge=0,cost=0,effects={}}
    if case[1]=='active'then
        entry.effectKey,entry.charge='item_detect_enchantment',600
        local profile=assert(active.profile(entry))
        enchant.charge,enchant.cost=600,profile.chargeCost
        enchant.effects={{id=profile.markerEffectId,range=core.magic.RANGE.Self,
            area=0,duration=0,magnitudeMin=0,magnitudeMax=0}}
    else
        entry.effectKeys,entry.effects=keys,{}
        for _,key in ipairs(keys)do
            local _,id=rules.effectRecord(key)
            assert(id)
            entry.effects[#entry.effects+1]={id=id,magnitude=10,duration=0}
            enchant.effects[#enchant.effects+1]={id=id,range=core.magic.RANGE.Self,
                area=0,duration=0,magnitudeMin=10,magnitudeMax=10}
        end
    end
    protectedState.crafted[recordId]=entry
    f.records[recordId]={id=recordId,kind='clothing',type=types.Clothing.TYPE.Ring,enchant=enchantId}
    f.enchants[enchantId]=enchant
    protectedObjects[#protectedObjects+1]=f.object(recordId)
end
for pass=1,2 do
    f.global.engineHandlers.onLoad(protectedState)
    for _,object in ipairs(protectedObjects)do
        local denied=rules.disenchantPlan(object)
        assert(not denied.allowed and denied.reason=='unique-or-quest-id','generated origin washed artifact policy')
        f.global.eventHandlers.RequiemEnchantingDisenchant({actor=f.actor,item=object,recordId=object.recordId,
            enchantId=f.records[object.recordId].enchant,hasFundamentals=true})
        assert(not result('RequiemEnchantingDisenchantResult').ok and object.count==1)
    end
    protectedState=f.copy(f.global.engineHandlers.onSave())
end
database[trophyId]=prior
-- Fixed selectors still resolve and appear as unavailable in the learning menu.
for id,key in pairs(expectedSources)do
    ui.clearInventory();ui.clearState()
    local source=f.object(id)
    local client=ui.client()
    assert(client.interface.openDisenchant())
    assert(not ui.itemRow(source).available and not client.interface.isKnown(key))
    assert(items.forItem(source) and source.count==1)
end
print('PASS: 24 found activations preserved, all 14 creation forms require an obtainable source; active slot and payment checks, current-save registry and commissioned mixed-item provenance')
