-- Actual positive catalog helper and cumulative starter; native inventory
-- moves are deferred to expose duplicate enqueue and save/load regressions.
local balance=require('scripts.Requiem.balance_config')
-- The independent gem kit has a combined-stock/deferred-grant model.
assert(balance.alchemyMvp.gemPowderTestBootstrap.enabled == true)
balance.alchemyMvp.gemPowderTestBootstrap.enabled = false
local catalog=require('scripts.Requiem.potion_catalog')
local effects=require('scripts.Requiem.alchemy_mvp_effects')
local cfg=balance.alchemyMvp.catalogTestBootstrap
-- This fixture isolates the ordinary positive catalog from the optional kit.
balance.alchemyMvp.consumableTestBootstrap.enabled=false
-- Craft supplies have their own complete-catalog/deferred-grant model.
if balance.alchemyMvp.craftingTestBootstrap then balance.alchemyMvp.craftingTestBootstrap.enabled=false end
assert(cfg.enabled==true and cfg.count==2)
assert(balance.magic.alteration.testBootstrap.debugCarryWeightBonus==50000)
assert(balance.magicCasting.npc.testBootstrap.enabled==false)
assert(balance.alchemyPoison.testFixture.enabled==true)
local expected,ids,families={}, {}, 0
for key in pairs(catalog.lines) do
    if effects.isSupported(key) and not effects.isPoison(key) then
        families=families+1
        for _,tier in ipairs(catalog.tiers(key)) do
            local id=catalog.recordId(key,tier)
            assert(not expected[id],'positive catalog IDs must be unique')
            expected[id]=true;ids[#ids+1]=id
        end
    end
end
assert(families==30 and #ids==138)
table.sort(ids)
local function receiptCount(state)
    local n=0
    for id,granted in pairs(state.provisioned) do
        assert(expected[id] and granted==true);n=n+1
    end
    return n
end
local inventory={counts={}}
function inventory:countOf(id)return self.counts[id] or 0 end
local player={valid=true,events={}}
function player:isValid()return self.valid end
function player:sendEvent(name,data)self.events[#self.events+1]={name=name,data=data}end
local queue,created,attempts={},0,0
local failureMode,failureAttempt
package.loaded['openmw.types']={
    Actor={inventory=function(p)assert(p==player);return inventory end},
    Player={},
}
package.loaded['openmw.world']={players={player},createObject=function(id,count)
    assert(expected[id],'positive starter must not grant poison, alias or unique records: '..tostring(id))
    assert(count>0 and count<=cfg.count)
    attempts=attempts+1
    if failureMode=='create' and attempts==failureAttempt then error('fixture create failure') end
    local object={id=id,count=count,attempt=attempts}
    function object:moveInto(destination)
        assert(destination==inventory)
        if failureMode=='move' and self.attempt==failureAttempt then error('fixture move failure') end
        queue[#queue+1]=self;created=created+1
    end
    return object
end}
local function empty()
    inventory.counts={};queue={};created=0;attempts=0;failureMode=nil;failureAttempt=nil
end
local function flush()
    for _,object in ipairs(queue)do
        inventory.counts[object.id]=inventory:countOf(object.id)+object.count
    end
    queue={}
end
local function completeInventory()
    local count,total=0,0
    for id,n in pairs(inventory.counts)do
        assert(expected[id] and n==2);count=count+1;total=total+n
    end
    assert(count==138 and total==276)
end
local function reload(state)
    local helper=dofile('scripts/Requiem/potion_catalog_test_setup.lua')
    package.loaded['scripts.Requiem.potion_catalog_test_setup']=helper
    if state then helper.load(state)end
    return helper
end

local helper=reload()
helper.setup(player);helper.setup(player)
assert(created==138 and #queue==138 and next(inventory.counts)==nil,
    'repeated setup before deferred moves must not duplicate grants')
local pendingSave=helper.save()
assert(receiptCount(pendingSave)==138)
helper=reload(pendingSave);helper.setup(player)
assert(created==138,'saved queued grants must not be enqueued again')
flush();completeInventory()
inventory.counts[ids[1]]=0
helper.setup(player)
helper=reload(helper.save());helper.setup(player)
assert(created==138 and inventory:countOf(ids[1])==0,'spent bottles must remain spent after reload')
local isolatedSave=helper.save();isolatedSave.provisioned[ids[1]]=nil
assert(helper.save().provisioned[ids[1]]==true,'save snapshots must not mutate grant ownership')

helper.newGame();empty()
inventory.counts[ids[1]]=1;inventory.counts[ids[2]]=3
helper.setup(player);flush()
assert(created==137 and inventory:countOf(ids[1])==2 and inventory:countOf(ids[2])==3,
    'starter must grant only deficits and retain existing excess')
assert(receiptCount(helper.save())==138)

-- A create/move failure leaves only the failed and later IDs unfinished.
-- Successful queued grants are retained, even if a prior bottle is spent.
for _,mode in ipairs({'create','move'})do
    helper.newGame();empty();failureMode=mode;failureAttempt=3
    assert(not pcall(helper.setup,player))
    local partial=helper.save()
    assert(receiptCount(partial)==2 and created==2)
    helper=reload(partial);failureMode=nil
    helper.setup(player);helper.setup(player)
    assert(created==138,'retry must enqueue only unfinished grants')
    flush();completeInventory()
    inventory.counts[ids[1]]=0
    helper=reload(helper.save());helper.setup(player)
    assert(created==138 and inventory:countOf(ids[1])==0)
end
helper.newGame();empty()
cfg.enabled=false;helper.setup(player);assert(created==0);cfg.enabled=true
balance.alchemyMvp.enabled=false;helper.setup(player);assert(created==0);balance.alchemyMvp.enabled=true
player.valid=false;helper.setup(player);assert(created==0);player.valid=true
helper.setup(nil);assert(created==0)
helper.setup(player);flush();completeInventory()

local registrations=assert(io.open('Requiem.omwscripts'))
local registered=registrations:read('*a');registrations:close()
assert(not registered:find(': scripts/Requiem/potion_catalog_test_setup.lua',1,true),
    'catalog helper must use existing cumulative starter, not a parallel GLOBAL')
local boot=balance.magic.alteration.testBootstrap
-- General artifact grants have their own starter coverage.
boot.additionalTestItems={}
boot.chargeTest.enabled=false
assert(balance.reflectChannel.enemyTest.enabled==false)
assert(balance.destructionStreams.ownedDelivery.testHarness.autoSpawn==false)
assert(balance.restorationPoisonCure.testFixture.autoSpawn==false)
local paused,chargen=true,false
package.loaded['openmw.core']={isWorldPaused=function()return paused end}
package.loaded['openmw.util']={}
package.loaded['openmw.types'].Player.isCharGenFinished=function(p)assert(p==player);return chargen end
local delegated={}
for _,name in ipairs({'weapon_poison_test_setup','channel_scroll_test_setup','npc_magic_test_starter_global'})do
    local calls={setup=0,newGame=0,load=0}
    delegated[name]=calls
    package.loaded['scripts.Requiem.'..name]={
        setup=function(p)assert(p==player);calls.setup=calls.setup+1 end,
        update=function()end,ready=function()end,
        save=function()return{retained=true}end,
        load=function(state)assert(state==nil or state.retained);calls.load=calls.load+1 end,
        newGame=function()calls.newGame=calls.newGame+1 end,
    }
end
helper=reload();empty();player.events={}
dofile('tools/fixtures/cumulative_test_isolation.lua')(balance)
local starter=dofile('scripts/Requiem/alteration_test_starter_global.lua')
starter.engineHandlers.onNewGame()
starter.eventHandlers.RequiemDeveloperTestGrant({actor=player});starter.engineHandlers.onUpdate(100)
assert(created==0)
paused=false;starter.engineHandlers.onUpdate(1);assert(created==0)
chargen=true;starter.engineHandlers.onUpdate(.19);assert(created==0)
starter.engineHandlers.onUpdate(.02)
assert(created==138 and #queue==138)
for _,calls in pairs(delegated)do assert(calls.setup==1 and calls.newGame==1)end
local cumulativeSave=starter.engineHandlers.onSave()
assert(receiptCount(cumulativeSave.potionCatalogTest)==138)
for _,field in ipairs({'weaponPoisonTest','channelScrollTest','npcMagicTest'})do assert(cumulativeSave[field].retained)end
starter.engineHandlers.onLoad(cumulativeSave)
starter.eventHandlers.RequiemDeveloperTestGrant({actor=player});starter.engineHandlers.onUpdate(1)
assert(created==138,'current cumulative reload before deferred moves must retain receipts')
flush();completeInventory()
inventory.counts[ids[1]]=0
starter.engineHandlers.onLoad(starter.engineHandlers.onSave())
starter.eventHandlers.RequiemDeveloperTestGrant({actor=player});starter.engineHandlers.onUpdate(1)
assert(created==138 and inventory:countOf(ids[1])==0)
local spellSetup,perkSetup=false,false
for _,event in ipairs(player.events)do
    if event.name=='RequiemAlterationMageArmorTestSetup' then spellSetup=true
    elseif event.name=='RequiemEnsurePerkPoints' then
        assert(event.data.target==boot.grantPerkPoints);perkSetup=true
    else error('unexpected startup event '..event.name)end
end
assert(spellSetup and perkSetup,'cumulative spell/perk setup must remain')
starter.engineHandlers.onNewGame();empty()
starter.eventHandlers.RequiemDeveloperTestGrant({actor=player});starter.engineHandlers.onUpdate(1)
flush();completeInventory()
print('PASS positive potion starter: 138 IDs/276 copies, catalog-only deficits, deferred moves, retry/save/no-refill/new-game; actual cumulative pause/chargen gate and preserved helpers/spells/carry')
