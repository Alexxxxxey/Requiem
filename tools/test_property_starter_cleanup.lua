-- Current starter retirement: exact owned handles, no fresh fixture, grants preserved.
local shipped = require('scripts.Requiem.balance_config')
assert(shipped.destructionStreams.ownedDelivery.enabled == true, 'keep the gameplay delivery route')
assert(shipped.destructionStreams.ownedDelivery.testHarness.autoSpawn == false)
assert(shipped.restorationPoisonCure.testFixture.enabled == true, 'keep poison test spell content')
assert(shipped.restorationPoisonCure.testFixture.autoSpawn == false)

local paused, created, logs = false, 0, {}
local fixtureConfig = {
    magic = {alteration = {testBootstrap = {enabled=true, grantPerkPoints=4}}},
    reflectChannel = {enemyTest = {enabled=false}},
    destructionStreams = {ownedDelivery = {enabled=true,
        testHarness = {enabled=true,autoSpawn=false,configureDelay=0,scenarios={'normal'}}}},
    restorationPoisonCure = {testFixture = {enabled=true,autoSpawn=false}},
    alchemyPoison = {testFixture = {enabled=false}}, -- isolate retirement from the current kit
}
dofile('tools/fixtures/cumulative_test_isolation.lua')(fixtureConfig)
package.loaded['scripts.Requiem.balance_config'] = fixtureConfig
package.loaded['openmw.world'] = {createObject=function()
    created=created+1
    error('retired startup fixture must not create actors')
end}
package.loaded['openmw.core'] = {isWorldPaused=function() return paused end,
    l10n=function() return function(key) return key end end}
package.loaded['openmw.interfaces'] = {}
package.loaded['openmw.util'] = {}
package.loaded['openmw.types'] = {Player={isCharGenFinished=function() return true end}}

local function actor(id, failures)
    local object = {id=id,removeCalls=0,events={},failures=failures or 0}
    function object:isValid() return not self.removed end
    function object:remove()
        self.removeCalls=self.removeCalls+1
        if self.failures>0 then self.failures=self.failures-1;error('temporary remove failure') end
        self.removed=true
    end
    function object:sendEvent(event,data) self.events[#self.events+1]={event=event,data=data} end
    return object
end
local function script()
    -- Isolate these older retired fixtures from the separate hostile caster model.
    package.loaded['scripts.Requiem.npc_magic_test_starter_global']={
        setup=function()end,update=function()end,ready=function()end,
        save=function()return{}end,load=function()end,newGame=function()end,
    }
    package.loaded['scripts.Requiem.channel_scroll_test_setup']={
        setup=function()end,save=function()return{}end,load=function()end,newGame=function()end,
    }
    package.loaded['scripts.Requiem.potion_catalog_test_setup']={
        setup=function()end,save=function()return{}end,load=function()end,newGame=function()end,
    }
    return dofile('scripts/Requiem/alteration_test_starter_global.lua')
end
local originalPrint=print
print=function(...) logs[#logs+1]=table.concat({...}, ' ') end

-- An explicit console request still runs the established setup without Dremora or Arrille copies.
local player=actor('player')
package.loaded['openmw.world'].players={player}
local fresh=script()
fresh.eventHandlers.RequiemDeveloperTestGrant({actor=player})
fresh.engineHandlers.onUpdate(1)
assert(created==0)
assert(#player.events==2)
assert(player.events[1].event=='RequiemAlterationMageArmorTestSetup')
assert(player.events[2].event=='RequiemEnsurePerkPoints' and player.events[2].data.target==4)

-- Saved instances and a pending-only instance are exact owned cleanup targets.
-- Same-record natural actors never appear in these owned collections.
local naturalArrille=actor('natural-arrille');naturalArrille.recordId='arrille'
local naturalDremora=actor('natural-dremora');naturalDremora.recordId='dremora'
local first=actor('fixture-dremora-1');first.recordId='dremora'
local retry=actor('fixture-dremora-retry',2);retry.recordId='dremora'
local pendingOnly=actor('fixture-dremora-pending')
local poison=actor('fixture-arrille');poison.recordId='arrille'
local ward=actor('fixture-ward-retry',2);ward.recordId='dremora'
local wardPendingOnly=actor('fixture-ward-pending-only')
local loaded=script()
loaded.engineHandlers.onLoad({icewindActors={first,retry},icewindPending={
    {actor=first,scenario='normal',elapsed=1},
    {actor=retry,scenario='normal',elapsed=1},
    {actor=pendingOnly,scenario='normal',elapsed=1}},poisonTarget=poison,
    enemyActor=ward,enemyPending={actor=wardPendingOnly,player=player,elapsed=1}})
paused=true
loaded.engineHandlers.onUpdate(10)
assert(first.removeCalls==0 and retry.removeCalls==0 and poison.removeCalls==0)
assert(ward.removeCalls==0 and wardPendingOnly.removeCalls==0, 'pause also preserves Ward cleanup')
assert(#loaded.engineHandlers.onSave().icewindPending==3, 'pause must preserve pending owned cleanup')
paused=false
loaded.engineHandlers.onUpdate(.1)
local saved=loaded.engineHandlers.onSave()
assert(first.removeCalls==1 and pendingOnly.removeCalls==1 and poison.removeCalls==1)
assert(retry.removeCalls==1, 'duplicate pending handle must be attempted only once per update')
assert(ward.removeCalls==1 and wardPendingOnly.removeCalls==1)
assert(#saved.icewindActors==1 and saved.icewindActors[1]==retry, 'preserve failed handle for retry/save')
assert(#saved.icewindPending==0 and saved.poisonTarget==nil)
assert(saved.enemyActor==nil and saved.enemyPending==nil
    and #saved.wardCleanupActors==1 and saved.wardCleanupActors[1]==ward,
    'failed Ward removal remains saveable without activation state')
assert(#first.events==0 and #retry.events==0 and #pendingOnly.events==0,
    'retired actors must not receive delayed configuration')
assert(#ward.events==0 and #wardPendingOnly.events==0, 'retired Ward caster must not activate')
loaded.engineHandlers.onUpdate(.1)
assert(retry.removeCalls==2 and loaded.engineHandlers.onSave().icewindActors[1]==retry)
assert(ward.removeCalls==2 and loaded.engineHandlers.onSave().wardCleanupActors[1]==ward)
local failureLogs=0
for _,message in ipairs(logs) do
    if message:find('FIXTURE_REMOVE_FAILED',1,true) then failureLogs=failureLogs+1 end
end
assert(failureLogs==2, 'one failure log per object across retries')
loaded.engineHandlers.onUpdate(.1)
assert(retry.removeCalls==3 and retry.removed and #loaded.engineHandlers.onSave().icewindActors==0)
assert(ward.removeCalls==3 and ward.removed and #loaded.engineHandlers.onSave().wardCleanupActors==0)
loaded.engineHandlers.onUpdate(1)
assert(retry.removeCalls==3 and created==0, 'completed retirement must not run again or respawn')
assert(ward.removeCalls==3 and #ward.events==0)
assert(naturalArrille.removeCalls==0 and naturalDremora.removeCalls==0,
    'ordinary Arrille and Dremora remain untouched')

-- Disabling regular startup provisioning still allows cleanup of saved owned copies.
fixtureConfig.magic.alteration.testBootstrap.enabled=false
local disabledPoison=actor('fixture-disabled-startup')
local disabled=script()
disabled.engineHandlers.onLoad({poisonTarget=disabledPoison})
disabled.eventHandlers.RequiemDeveloperTestGrant({actor=player})
disabled.engineHandlers.onUpdate(.1)
assert(disabledPoison.removed and #player.events==2)

-- Auto-enabled targets remain intact; retirement is scoped to the fixture gates.
fixtureConfig.destructionStreams.ownedDelivery.testHarness.autoSpawn=true
fixtureConfig.restorationPoisonCure.testFixture.autoSpawn=true
local enabledIcewind=actor('fixture-enabled-dremora')
local enabledPoison=actor('fixture-enabled-arrille')
local enabled=script()
enabled.engineHandlers.onLoad({icewindActors={enabledIcewind},poisonTarget=enabledPoison})
enabled.engineHandlers.onUpdate(.1)
assert(enabledIcewind.removeCalls==0 and enabledPoison.removeCalls==0)

-- Duplicate Ward state handles are attempted once; a saved failed queue resumes safely.
local duplicateWard=actor('fixture-ward-duplicate',1)
local duplicate=script()
duplicate.engineHandlers.onLoad({enemyActor=duplicateWard,enemyPending={actor=duplicateWard,player=player,elapsed=1}})
duplicate.engineHandlers.onUpdate(.1)
assert(duplicateWard.removeCalls==1 and #duplicateWard.events==0)
local cleanupSaved=duplicate.engineHandlers.onSave()
local resumed=script()
resumed.engineHandlers.onLoad(cleanupSaved)
resumed.engineHandlers.onUpdate(.1)
assert(duplicateWard.removeCalls==2 and duplicateWard.removed
    and #resumed.engineHandlers.onSave().wardCleanupActors==0 and #duplicateWard.events==0)

print=originalPrint
print('property starter cleanup: no fresh fixtures, preserved setup, exact Icewind/Poison/Ward saved handles, pause, deduplication, failed-removal save/retry, no pending activation, natural NPC safety and gate scope pass')
