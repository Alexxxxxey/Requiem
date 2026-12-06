-- Actual cumulative helper/parent; deferred moves expose overlapping grants.
-- Exact gem identities are independent of the shared gameplay catalog.
local report = print
local balance = require('scripts.Requiem.balance_config')
balance.alchemyMvp.consumableTestBootstrap.enabled=false -- unrelated consumable collection
local cfg = balance.alchemyMvp
local kit, craft, positive = cfg.gemPowderTestBootstrap, cfg.craftingTestBootstrap, cfg.catalogTestBootstrap
local catalog = require('scripts.Requiem.gem_powder_catalog')
local source = dofile('tools/fixtures/morrowind_alchemy_test_ids.lua')
local potionCatalog = require('scripts.Requiem.potion_catalog')
local effects = require('scripts.Requiem.alchemy_mvp_effects')
assert(kit.enabled and kit.gemCount==10 and kit.powderCount==10)
assert(craft.enabled and craft.ingredientCount==10 and craft.apparatusCount==2)
local pairsOracle = {
    {'ingred_diamond_01','requiem_gem_powder_diamond'},
    {'ingred_ruby_01','requiem_gem_powder_ruby'},
    {'ingred_emerald_01','requiem_gem_powder_emerald'},
    {'ingred_pearl_01','requiem_gem_powder_pearl'},
    {'ab_ingmine_amethyst_01','requiem_gem_powder_amethyst'},
    {'ab_ingmine_blackpearl_01','requiem_gem_powder_blackpearl'},
    {'t_ingmine_onyx_01','requiem_gem_powder_onyx'},
    {'t_ingmine_moonstone_01','requiem_gem_powder_moonstone'},
    {'t_ingmine_jade_01','requiem_gem_powder_jade'},
    {'ab_ingmine_garnet_01','requiem_gem_powder_garnet'},
    {'ab_ingmine_sapphire_01','requiem_gem_powder_sapphire'},
    {'ab_ingmine_topaz_01','requiem_gem_powder_topaz'},
}
local pairByInput, gemIds, baseStock, fullStock, positiveStock = {}, {}, {}, {}, {}
for _,pair in ipairs(pairsOracle) do
    assert(not gemIds[pair[1]] and not gemIds[pair[2]])
    pairByInput[pair[1]]=pair[2]; gemIds[pair[1]]=10; gemIds[pair[2]]=10
end
assert(#catalog.powders==12)
local seen={}
for _,row in ipairs(catalog.powders) do
    assert(pairByInput[row.inputId]==row.resultId and not seen[row.inputId])
    assert(row.flawlessId=="requiem_gem_"..row.key.."_flawless")
    gemIds[row.flawlessId]=1
    seen[row.inputId]=true
end
for id in pairs(pairByInput) do assert(seen[id]) end
for _,id in ipairs(source.APPA) do assert(not baseStock[id]); baseStock[id]=2 end
for _,id in ipairs(source.INGR) do assert(not baseStock[id]); baseStock[id]=10 end
for id,n in pairs(baseStock) do fullStock[id]=n end
local overlaps=0
for id,n in pairs(gemIds) do if baseStock[id] then overlaps=overlaps+1 end; fullStock[id]=n end
assert(overlaps==4,'only the four ordinary base gems overlap the base inventory')
for key in pairs(potionCatalog.lines) do
    if effects.isSupported(key) and not effects.isPoison(key) then
        for _,tier in ipairs(potionCatalog.tiers(key)) do positiveStock[potionCatalog.recordId(key,tier)]=positive.count end
    end
end
local function size(map) local n=0; for _ in pairs(map) do n=n+1 end; return n end
local function total(map) local n=0; for _,count in pairs(map) do n=n+count end; return n end
assert(size(gemIds)==36 and total(gemIds)==252)
assert(size(baseStock)==115 and size(fullStock)==147 and total(fullStock)==1202 and size(positiveStock)==138)

local inventory={counts={}}
function inventory:countOf(id) return self.counts[id] or 0 end
local player={valid=true,events={}}
function player:isValid() return self.valid end
function player:sendEvent(name,data) self.events[#self.events+1]={name=name,data=data} end
local native, queue, creations, recordErrors = {}, {}, {}, {}
local failedId, failureMode
local function available()
    native={}; recordErrors={}
    for id in pairs(fullStock) do native[id]={id=id} end
    for id in pairs(positiveStock) do native[id]={id=id} end
end
local function reset()
    inventory.counts={}; queue={}; creations={}; failedId=nil; failureMode=nil; available()
end
local types={Actor={inventory=function(p) assert(p==player); return inventory end},Player={},Ingredient={}}
types.Ingredient.record=function(id)
    if recordErrors[id] then error('fixture record unavailable') end
    return native[id]
end
package.loaded['openmw.types']=types
package.loaded['openmw.world']={players={player},createObject=function(id,count)
    assert(native[id] and (fullStock[id] or positiveStock[id]),'unexpected/missing startup record '..tostring(id))
    assert(count>0 and count<=(fullStock[id] or positiveStock[id]))
    if id==failedId and failureMode=='create' then error('fixture create failed') end
    local object={recordId=id,count=count}
    function object:moveInto(destination)
        assert(destination==inventory)
        if self.recordId==failedId and failureMode=='move' then error('fixture move failed') end
        queue[#queue+1]=self; creations[id]=(creations[id] or 0)+1
    end
    return object
end}
local function flush()
    for _,object in ipairs(queue) do
        inventory.counts[object.recordId]=inventory:countOf(object.recordId)+object.count
    end
    queue={}
end
local function created() return total(creations) end
local function checkStock(stock)
    for id,count in pairs(stock) do assert(inventory:countOf(id)==count,'wrong stock '..id) end
end
local function checkLedger(state,expected)
    assert(size(state)==2 and type(state.provisioned)=='table' and type(state.craftingProvisioned)=='table',
        'save keeps exactly the existing two receipt fields')
    assert(size(state.craftingProvisioned)==size(expected))
    for id,granted in pairs(state.craftingProvisioned) do assert(granted==true and expected[id]) end
end
local function reload(state)
    local helper=dofile('scripts/Requiem/potion_catalog_test_setup.lua')
    package.loaded['scripts.Requiem.potion_catalog_test_setup']=helper
    if state then helper.load(state) end
    return helper
end
local function flags(gems,base,bottles)
    cfg.enabled=true; kit.enabled=gems; craft.enabled=base; positive.enabled=bottles
end
flags(true,false,false); reset()
local helper=reload()
helper.setup(player); helper.setup(player)
assert(created()==36 and #queue==36 and next(inventory.counts)==nil)
checkLedger(helper.save(),gemIds)
helper=reload(helper.save()); helper.setup(player); assert(created()==36)
flush(); checkStock(gemIds)
for id in pairs(gemIds) do inventory.counts[id]=0 end
helper=reload(helper.save()); helper.setup(player)
assert(created()==36 and next(queue)==nil)
for id in pairs(gemIds) do assert(inventory:countOf(id)==0) end
local snapshot=helper.save(); snapshot.craftingProvisioned[pairsOracle[1][1]]=nil
assert(helper.save().craftingProvisioned[pairsOracle[1][1]],'saved receipts are independent copies')

-- The combined kit has only one owner for each base gem, even before moves run.
flags(true,true,false); reset(); helper=reload()
helper.setup(player); helper.setup(player)
assert(created()==147 and #queue==147)
for _,pair in ipairs(pairsOracle) do assert(creations[pair[1]]==1 and creations[pair[2]]==1) end
checkLedger(helper.save(),fullStock)
helper=reload(helper.save()); helper.setup(player); assert(created()==147)
flush(); checkStock(fullStock)
for id in pairs(fullStock) do inventory.counts[id]=0 end
helper=reload(helper.save()); helper.setup(player); assert(created()==147)
for id in pairs(fullStock) do assert(inventory:countOf(id)==0) end

-- Existing current craft receipts own spent base gems; only the 32 new IDs grant.
flags(false,true,false); reset(); helper=reload(); helper.setup(player); flush()
local previous=helper.save(); checkLedger(previous,baseStock)
for _,pair in ipairs(pairsOracle) do if baseStock[pair[1]] then inventory.counts[pair[1]]=0 end end
local before=created(); helper=reload(previous); kit.enabled=true
helper.setup(player); helper.setup(player); assert(created()==before+32 and #queue==32)
checkLedger(helper.save(),fullStock); flush()
for id,n in pairs(fullStock) do
    local spent=baseStock[id] and pairByInput[id]
    assert(inventory:countOf(id)==(spent and 0 or n),'existing spent base gem refilled '..id)
end
helper=reload(helper.save()); helper.setup(player); assert(created()==before+32)

-- Existing excess is retained; a first grant fills only the current deficit.
flags(true,false,false); reset(); helper=reload()
inventory.counts[pairsOracle[5][1]]=13; inventory.counts[pairsOracle[5][2]]=7
helper.setup(player); flush()
assert(created()==35 and inventory:countOf(pairsOracle[5][1])==13 and inventory:countOf(pairsOracle[5][2])==10)
checkLedger(helper.save(),gemIds)

-- Missing external gems removes 24 IDs, leaving the base kit plus eight powder/quality IDs.
flags(true,true,false); reset(); helper=reload()
local baseOnly={}; for id,n in pairs(baseStock) do baseOnly[id]=n end
for index,pair in ipairs(pairsOracle) do
    if index>4 then native[pair[1]]=nil; native[pair[2]]=nil
    else baseOnly[pair[2]]=10; baseOnly[catalog.powders[index].flawlessId]=1 end
end
helper.setup(player); helper.setup(player)
assert(created()==123 and total(baseOnly)==1034)
checkLedger(helper.save(),baseOnly); flush(); checkStock(baseOnly)
local absentState=helper.save(); available(); helper=reload(absentState)
helper.setup(player); helper.setup(player); assert(created()==147)
flush(); checkStock(fullStock); checkLedger(helper.save(),fullStock)

-- Each half of an unavailable pair can return nil or throw; neither half is
-- receipted until both records exist. Other pairs still grant and later retry.
for _,missingId in ipairs(pairsOracle[5]) do
    for _,mode in ipairs({'nil','error'}) do
        flags(true,false,false); reset(); helper=reload()
        if mode=='nil' then native[missingId]=nil else recordErrors[missingId]=true end
        assert(pcall(helper.setup,player)); assert(created()==33)
        local state=helper.save()
        assert(not state.craftingProvisioned[pairsOracle[5][1]] and not state.craftingProvisioned[pairsOracle[5][2]])
        helper=reload(state); available(); helper.setup(player); helper.setup(player)
        assert(created()==36 and creations[pairsOracle[5][1]]==1 and creations[pairsOracle[5][2]]==1)
        flush(); checkStock(gemIds); checkLedger(helper.save(),gemIds)
    end
end

-- A transient create/move failure preserves every completed queued receipt;
-- retry after reload also preserves an input already queued before output fails.
for _,id in ipairs(pairsOracle[5]) do
    for _,mode in ipairs({'create','move'}) do
        flags(true,false,false); reset(); helper=reload(); failedId=id; failureMode=mode
        assert(not pcall(helper.setup,player))
        local partial=helper.save()
        assert(not partial.craftingProvisioned[id] and size(partial.craftingProvisioned)>0
            and size(partial.craftingProvisioned)==created())
        helper=reload(partial); failedId=nil; failureMode=nil
        helper.setup(player); helper.setup(player)
        assert(created()==36)
        for gemId in pairs(gemIds) do assert(creations[gemId]==1) end
        flush(); checkStock(gemIds); checkLedger(helper.save(),gemIds)
    end
end

flags(false,false,false); reset(); helper=reload(); helper.setup(player); assert(created()==0)
flags(false,true,false); helper.setup(player); assert(created()==115)
flags(true,false,false); reset(); helper=reload(); cfg.enabled=false; helper.setup(player); assert(created()==0)
cfg.enabled=true; player.valid=false; helper.setup(player); assert(created()==0)
player.valid=true; helper.setup(nil); assert(created()==0)
helper.setup(player); assert(created()==36)
helper.newGame(); reset(); helper.setup(player); assert(created()==36)

-- Actual parent keeps char-gen/paused/delay gating and serializes the same helper.
flags(true,true,true); reset(); helper=reload()
assert(balance.magic.alteration.testBootstrap.enabled and balance.magic.alteration.testBootstrap.debugCarryWeightBonus==50000)
assert(balance.magicCasting.npc.testBootstrap.enabled==false and balance.reflectChannel.enemyTest.enabled==false)
assert(balance.destructionStreams.ownedDelivery.testHarness.autoSpawn==false)
assert(balance.restorationPoisonCure.testFixture.autoSpawn==false)
-- The independent charge fixture is outside this inventory model, as are the
-- mocked scroll/weapon helpers. Disable it in memory without altering config.
balance.magic.alteration.testBootstrap.chargeTest.enabled=false
local paused,chargen=true,false
package.loaded['openmw.core']={isWorldPaused=function() return paused end}
package.loaded['openmw.util']={}
types.Player.isCharGenFinished=function(p) assert(p==player); return chargen end
for _,name in ipairs({'weapon_poison_test_setup','channel_scroll_test_setup','npc_magic_test_starter_global'}) do
    package.loaded['scripts.Requiem.'..name]={setup=function() end,update=function() end,ready=function() end,
        save=function() return {retained=true} end,load=function() end,newGame=function() end}
end
dofile('tools/fixtures/cumulative_test_isolation.lua')(balance)
local starter=dofile('scripts/Requiem/alteration_test_starter_global.lua')
starter.engineHandlers.onNewGame(); starter.eventHandlers.RequiemDeveloperTestGrant({actor=player})
starter.engineHandlers.onUpdate(100); assert(created()==0)
paused=false; starter.engineHandlers.onUpdate(1); assert(created()==0)
chargen=true; starter.engineHandlers.onUpdate(.19); assert(created()==0)
starter.engineHandlers.onUpdate(.02); assert(created()==285 and #queue==285)
local parentSave=starter.engineHandlers.onSave()
checkLedger(parentSave.potionCatalogTest,fullStock)
assert(size(parentSave.potionCatalogTest.provisioned)==138)
starter.engineHandlers.onLoad(parentSave); starter.eventHandlers.RequiemDeveloperTestGrant({actor=player}); starter.engineHandlers.onUpdate(1)
assert(created()==285); flush(); checkStock(fullStock); checkStock(positiveStock)
for id in pairs(gemIds) do inventory.counts[id]=0 end
starter.engineHandlers.onLoad(starter.engineHandlers.onSave())
starter.eventHandlers.RequiemDeveloperTestGrant({actor=player}); starter.engineHandlers.onUpdate(1); assert(created()==285)
for id in pairs(gemIds) do assert(inventory:countOf(id)==0) end
starter.engineHandlers.onNewGame(); reset()
starter.eventHandlers.RequiemDeveloperTestGrant({actor=player}); starter.engineHandlers.onUpdate(1)
assert(created()==285); flush(); checkStock(fullStock); checkStock(positiveStock)
report('PASS gem starter: 12 ordinary and 12 powders ×10, 12 flawless ×1, shared 147 craft receipts/1202 objects, four base overlaps deduplicated before deferred moves')
report('PASS gem starter: current save/load, existing spent base receipts, no refill, deficits/excess, partial queued retry and optional OAAB/pair availability')
report('PASS gem starter: independent enable flags, current two-field ledger, new game and actual cumulative char-gen/pause/delay lifecycle with138 positive bottles')
