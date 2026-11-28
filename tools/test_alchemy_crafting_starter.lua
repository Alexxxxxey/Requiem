-- Actual cumulative helper with an independent base-ESM source oracle.
-- The fixture includes all95 ingredients and20 usable tools, excluding two
-- smoking pipes rejected by the current Requiem apparatus classifier.
local sourceIds=dofile('tools/fixtures/morrowind_alchemy_test_ids.lua')
assert(type(sourceIds.sourceSHA256)=='string' and #sourceIds.sourceSHA256==64)
local balance=require('scripts.Requiem.balance_config')
balance.alchemyMvp.consumableTestBootstrap.enabled=false -- unrelated consumable collection
-- The independent gem kit has a combined-stock/deferred-grant model.
assert(balance.alchemyMvp.gemPowderTestBootstrap.enabled == true)
balance.alchemyMvp.gemPowderTestBootstrap.enabled = false
local catalog=require('scripts.Requiem.potion_catalog')
local effects=require('scripts.Requiem.alchemy_mvp_effects')
local cfg=balance.alchemyMvp.craftingTestBootstrap
local positive=balance.alchemyMvp.catalogTestBootstrap
assert(cfg.enabled==true and cfg.apparatusCount==2 and cfg.ingredientCount==10)
assert(balance.magic.alteration.testBootstrap.debugCarryWeightBonus==50000)
assert(balance.magicCasting.npc.testBootstrap.enabled==false)
local expected,positiveIds={},{}
local function checkIds(kind,actual,count)
    local golden,n={},0
    for _,id in ipairs(sourceIds[kind])do assert(not golden[id]);golden[id]=true;n=n+1 end
    assert(n==count and #actual==count)
    local seen={}
    for _,id in ipairs(actual)do
        assert(golden[id] and not seen[id],'startup must include each actual base-ESM '..kind..' ID once: '..tostring(id))
        seen[id]=true;expected[id]=kind=='APPA' and 2 or 10
    end
    for id in pairs(golden)do assert(seen[id],'missing base-ESM '..kind..' ID: '..id)end
end
checkIds('APPA',cfg.apparatusIds,20);checkIds('INGR',cfg.ingredientIds,95)
for key in pairs(catalog.lines)do
    if effects.isSupported(key) and not effects.isPoison(key)then
        for _,tier in ipairs(catalog.tiers(key))do positiveIds[catalog.recordId(key,tier)]=true end
    end
end
local poisonCfg=balance.alchemyPoison.testFixture
local retainedCounts={}
for _,item in ipairs(poisonCfg.items)do
    assert(not expected[item.id],'craft supplies must have only the complete-catalog grant owner')
    retainedCounts[item.id]=item.count
end
for _,key in ipairs({'damageHealth','lingeringDamageHealth','paralysis'})do
    for _,tier in ipairs(catalog.tierOrder)do retainedCounts[catalog.recordId(key,tier)]=poisonCfg.poisonBottleCount end
end
local function ledgerSize(state,name)
    local n=0
    local identities=name=='provisioned' and positiveIds or expected
    for id,granted in pairs(state[name])do
        assert(granted==true and identities[id]);n=n+1
    end
    return n
end
local inventory={counts={}}
function inventory:countOf(id)return self.counts[id] or 0 end
local player={valid=true,events={}}
function player:isValid()return self.valid end
function player:sendEvent(name,data)self.events[#self.events+1]={name=name,data=data}end
local queue,created={},0
local failedId,failureMode
package.loaded['openmw.types']={Actor={inventory=function(p)assert(p==player);return inventory end},Player={}}
package.loaded['openmw.world']={players={player},createObject=function(id,count)
    assert(expected[id] or positiveIds[id] or retainedCounts[id],'unexpected startup record '..tostring(id))
    assert(count>0 and count<=math.max(expected[id] or 0,positiveIds[id] and positive.count or 0,retainedCounts[id] or 0))
    if failureMode=='create' and id==failedId then error('fixture create failure')end
    local object={id=id,count=count}
    function object:moveInto(destination)
        assert(destination==inventory)
        if failureMode=='move' and self.id==failedId then error('fixture move failure')end
        queue[#queue+1]=self;created=created+1
    end
    return object
end}
local function empty()
    inventory.counts={};queue={};created=0;failedId=nil;failureMode=nil
end
local function flush()
    for _,object in ipairs(queue)do inventory.counts[object.id]=inventory:countOf(object.id)+object.count end
    queue={}
end
local function fullCraftStock()
    local total,n=0,0
    for id,count in pairs(expected)do assert(inventory:countOf(id)==count);total=total+count;n=n+1 end
    assert(n==115 and total==990)
end
local function reload(state)
    local helper=dofile('scripts/Requiem/potion_catalog_test_setup.lua')
    package.loaded['scripts.Requiem.potion_catalog_test_setup']=helper
    if state then helper.load(state)end
    return helper
end
positive.enabled=false
local helper=reload()
helper.setup(player);helper.setup(player)
assert(created==115 and #queue==115 and next(inventory.counts)==nil)
local queued=helper.save()
assert(ledgerSize(queued,'craftingProvisioned')==115 and ledgerSize(queued,'provisioned')==0,
    'crafting supplies must work while the independent positive grant is disabled')
helper=reload(queued);helper.setup(player);assert(created==115)
flush();fullCraftStock()
local apparatus,ingredient=cfg.apparatusIds[1],cfg.ingredientIds[1]
inventory.counts[apparatus]=0;inventory.counts[ingredient]=0
helper=reload(helper.save());helper.setup(player)
assert(created==115 and inventory:countOf(apparatus)==0 and inventory:countOf(ingredient)==0,
    'spent/sold supplies must not refill on current load or repeat setup')
local snapshot=helper.save();snapshot.craftingProvisioned[apparatus]=nil
assert(helper.save().craftingProvisioned[apparatus]==true,'crafting save map must be a copy')

helper.newGame();empty();inventory.counts[apparatus]=1;inventory.counts[ingredient]=3
local extraAppa,extraIngred=cfg.apparatusIds[2],cfg.ingredientIds[2]
inventory.counts[extraAppa]=3;inventory.counts[extraIngred]=12
helper.setup(player);flush()
assert(created==113 and inventory:countOf(apparatus)==2 and inventory:countOf(ingredient)==10)
assert(inventory:countOf(extraAppa)==3 and inventory:countOf(extraIngred)==12,
    'initial grant must fill deficits without trimming existing excess')
assert(ledgerSize(helper.save(),'craftingProvisioned')==115)

for _,id in ipairs({cfg.apparatusIds[3],cfg.ingredientIds[48]})do
    for _,mode in ipairs({'create','move'})do
        helper.newGame();empty();failedId=id;failureMode=mode
        assert(not pcall(helper.setup,player))
        local partial=helper.save();local completed=ledgerSize(partial,'craftingProvisioned')
        assert(completed>0 and completed<115 and not partial.craftingProvisioned[id])
        assert(created==completed)
        helper=reload(partial);failedId=nil;failureMode=nil
        helper.setup(player);helper.setup(player)
        assert(created==115,'retry must retain successful queued receipts')
        flush();fullCraftStock()
        inventory.counts[apparatus]=0
        helper=reload(helper.save());helper.setup(player)
        assert(created==115 and inventory:countOf(apparatus)==0)
    end
end
helper.newGame();empty();cfg.enabled=false;helper.setup(player);assert(created==0)
balance.alchemyMvp.enabled=false;cfg.enabled=true;helper.setup(player);assert(created==0)
balance.alchemyMvp.enabled=true;player.valid=false;helper.setup(player);assert(created==0)
player.valid=true;helper.setup(nil);assert(created==0)

-- Preserve already recorded positive grants while independently adding craft
-- supplies, including current reload before either deferred move has finished.
helper.newGame();empty();cfg.enabled=false;positive.enabled=true
helper.setup(player)
local positivesOnly=helper.save()
assert(created==138 and ledgerSize(positivesOnly,'provisioned')==138
    and ledgerSize(positivesOnly,'craftingProvisioned')==0)
-- The positive-only helper snapshot has no craft map: existing bottle receipts
-- stay owned while the new supplies begin with an empty independent ledger.
positivesOnly.craftingProvisioned=nil
helper=reload(positivesOnly);cfg.enabled=true;helper.setup(player);helper.setup(player)
assert(created==253 and #queue==253)
local combined=helper.save()
assert(ledgerSize(combined,'provisioned')==138 and ledgerSize(combined,'craftingProvisioned')==115)
helper=reload(combined);helper.setup(player);assert(created==253)
flush();fullCraftStock()
local potion=next(positiveIds)
inventory.counts[potion]=0;inventory.counts[apparatus]=0;inventory.counts[ingredient]=0
helper=reload(helper.save());helper.setup(player)
assert(created==253 and inventory:countOf(potion)==0 and inventory:countOf(apparatus)==0
    and inventory:countOf(ingredient)==0)
combined.provisioned[potion]=nil;combined.craftingProvisioned[apparatus]=nil
assert(helper.save().provisioned[potion] and helper.save().craftingProvisioned[apparatus])

local boot=balance.magic.alteration.testBootstrap
boot.chargeTest.enabled=false
assert(balance.reflectChannel.enemyTest.enabled==false)
assert(balance.destructionStreams.ownedDelivery.testHarness.autoSpawn==false)
assert(balance.restorationPoisonCure.testFixture.autoSpawn==false)
local paused,chargen=true,false
package.loaded['openmw.core']={isWorldPaused=function()return paused end}
package.loaded['openmw.util']={}
package.loaded['openmw.types'].Player.isCharGenFinished=function(p)assert(p==player);return chargen end
for _,name in ipairs({'weapon_poison_test_setup','channel_scroll_test_setup','npc_magic_test_starter_global'})do
    package.loaded['scripts.Requiem.'..name]={setup=function()end,update=function()end,ready=function()end,
        save=function()return{retained=true}end,load=function()end,newGame=function()end}
end
helper=reload();empty()
dofile('tools/fixtures/cumulative_test_isolation.lua')(balance)
local starter=dofile('scripts/Requiem/alteration_test_starter_global.lua')
starter.engineHandlers.onNewGame()
assert(starter.engineHandlers.onPlayerAdded==nil,'The cumulative kit must not attach issuance to ordinary player addition')
paused,chargen=false,true
starter.engineHandlers.onUpdate(100)
assert(created==0 and #player.events==0,'A ready unpaused character must receive no automatic test kit, spells or points')
starter.eventHandlers.RequiemDeveloperTestGrant({actor={isValid=function()return true end}})
starter.engineHandlers.onUpdate(100)
assert(created==0 and #player.events==0,'An unrelated actor cannot request the current player kit')
paused,chargen=true,false
starter.eventHandlers.RequiemDeveloperTestGrant({actor=player});starter.engineHandlers.onUpdate(100);assert(created==0)
paused=false;starter.engineHandlers.onUpdate(1);assert(created==0)
chargen=true;starter.engineHandlers.onUpdate(.19);assert(created==0)
starter.engineHandlers.onUpdate(.02);assert(created==253)
local state=starter.engineHandlers.onSave()
assert(ledgerSize(state.potionCatalogTest,'craftingProvisioned')==115
    and ledgerSize(state.potionCatalogTest,'provisioned')==138)
starter.engineHandlers.onLoad(state)
starter.eventHandlers.RequiemDeveloperTestGrant({actor=player});starter.engineHandlers.onUpdate(1);assert(created==253)
flush();fullCraftStock()
inventory.counts[apparatus]=0;inventory.counts[ingredient]=0
starter.engineHandlers.onLoad(starter.engineHandlers.onSave())
starter.eventHandlers.RequiemDeveloperTestGrant({actor=player});starter.engineHandlers.onUpdate(1)
assert(created==253 and inventory:countOf(apparatus)==0 and inventory:countOf(ingredient)==0)
starter.engineHandlers.onNewGame();empty()
starter.eventHandlers.RequiemDeveloperTestGrant({actor=player});starter.engineHandlers.onUpdate(1)
flush();fullCraftStock();assert(created==253)
-- The real retained poison helper shares the parent update with the new kit.
-- Its former laboratory subset must not enqueue overlapping APPA/INGR moves.
package.loaded['openmw.core'].l10n=function()return function(key)return key end end
package.loaded['openmw.interfaces']={}
assert(poisonCfg.enabled==true and poisonCfg.autoSpawn==false)
local poisonHelper=dofile('scripts/Requiem/weapon_poison_test_setup.lua')
helper=reload();empty()
poisonHelper.setup(player);helper.setup(player)
local combinedCreated=created
poisonHelper.setup(player);helper.setup(player)
assert(created==combinedCreated and next(inventory.counts)==nil,
    'the real two-helper startup must not repeat queued grants')
local poisonSave,supplySave=poisonHelper.save(),helper.save()
poisonHelper=dofile('scripts/Requiem/weapon_poison_test_setup.lua');poisonHelper.load(poisonSave)
helper=reload(supplySave)
poisonHelper.setup(player);helper.setup(player);assert(created==combinedCreated)
flush();fullCraftStock()
assert(inventory:countOf('iron shortsword')==1 and inventory:countOf('chitin short bow')==1
    and inventory:countOf('steel crossbow')==1 and inventory:countOf('iron arrow')==10
    and inventory:countOf('iron bolt')==100)
for id,count in pairs(retainedCounts)do
    assert(inventory:countOf(id)==count+(positiveIds[id] and positive.count or 0),
        'retained poison/weapon kit changed: '..id)
end
assert(poisonHelper.save().provisioned==true and ledgerSize(helper.save(),'craftingProvisioned')==115)
inventory.counts[apparatus]=0;inventory.counts[ingredient]=0;inventory.counts['iron arrow']=0
poisonHelper.setup(player);helper.setup(player)
assert(created==combinedCreated and inventory:countOf(apparatus)==0
    and inventory:countOf(ingredient)==0 and inventory:countOf('iron arrow')==0)
print('PASS crafting starter: exact base-ESM20 usable APPA/95 INGR, 40/950 copies, independent receipts/gates, deficits/deferred/retry/no-refill, preserved138 positive IDs and actual cumulative lifecycle')
