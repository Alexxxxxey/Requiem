-- Whole cumulative starter + actual NPC helper; mock only native world handles
-- and the unrelated poison/scroll helpers. This does not prove native gameplay.
local function read(path)
    local f=assert(io.open(path));local s=f:read('*a');f:close();return s
end
local original=require('scripts.Requiem.balance_config')
local catalog=require('scripts.Requiem.spell_catalog')
local fixtureNames={}
for _,language in ipairs({'ru','en'})do
    fixtureNames[language]=assert(read('l10n/Requiem/'..language..'.yaml'):match(
        '\nTestNpcMagicCasterName:%s*"([^"\r\n]+)"'))
end
assert(fixtureNames.ru~=fixtureNames.en)
assert(original.magic.alteration.testBootstrap.grantAllImplementedSpells and #catalog.implemented()>0)
assert(original.magic.alteration.testBootstrap.debugCarryWeightBonus==50000)
local entries={}
for line in read('Requiem.omwscripts'):gmatch('[^\r\n]+')do
    if not line:match('^%s*#')then
        local context,path=line:match('^%s*([^:]+):%s*(%S+)%s*$')
        if path then entries[path]=(entries[path] or {});entries[path][#entries[path]+1]=context end
    end
end
local actorPath='scripts/Requiem/npc_magic_test_actor.lua'
assert(entries[actorPath] and #entries[actorPath]==1 and entries[actorPath][1]=='CUSTOM')
assert(not entries['scripts/Requiem/npc_magic_test_starter_global.lua'],
    'the NPC helper must not also be registered as a standalone GLOBAL')
assert(entries['scripts/Requiem/alteration_test_starter_global.lua'][1]=='GLOBAL')

local function copy(value)
    if type(value)~='table' or value.isValid then return value end -- native handles retain identity
    local out={};for k,v in pairs(value)do out[k]=copy(v)end;return out
end
local function near(a,b)assert(math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b))end
local vecMt={}
local function vector(x,y,z)return setmetatable({x=x,y=y,z=z},vecMt)end
vecMt.__add=function(a,b)return vector(a.x+b.x,a.y+b.y,a.z+b.z)end
local function rotation(yaw)
    return setmetatable({yaw=yaw,getYaw=function(self)return self.yaw end},
        {__mul=function(r,v)return vector(v.x*math.cos(r.yaw)-v.y*math.sin(r.yaw),
            v.x*math.sin(r.yaw)+v.y*math.cos(r.yaw),v.z)end})
end
local function fixture(options)
    options=options or {}
    local f={balance=copy(original),actors={},records={},events={},logs={},
        recordAttempts=0,recordCount=0,createAttempts=0,objectCount=0,
        actorSerial=0,paused=false,chargen=true,statWrites=0,castingRequests=0,
        failure=options.failure,failureLeft=options.failure and 1 or 0,
        nextRemoveFailures=options.removeFailures or 0}
    dofile('tools/fixtures/cumulative_test_isolation.lua')(f.balance)
    f.cfg=f.balance.magicCasting.npc.testBootstrap
    f.localizedName=assert(fixtureNames[options.language or 'ru'])
    f.cfg.enabled=options.enabled~=false
    assert(f.cfg.templateNpcId=='falanaamo' and f.cfg.spawnDelaySeconds>0 and f.cfg.configureDelaySeconds>0)
    assert(f.balance.reflectChannel.enemyTest.enabled==false)
    assert(f.balance.destructionStreams.ownedDelivery.testHarness.autoSpawn==false)
    assert(f.balance.restorationPoisonCure.testFixture.autoSpawn==false)
    f.balance.magic.alteration.testBootstrap.chargeTest.enabled=false
    local types={Player={},NPC={},Actor={},Weapon={},Armor={},Potion={}}
    for _,key in ipairs({'Weapon','Armor','Potion'})do
        types[key].objectIsInstance=function(o)return o.kind==key end
    end
    function f.fail(stage)
        if f.failure==stage and f.failureLeft>0 then f.failureLeft=f.failureLeft-1;error('fixture '..stage..' failure')end
    end
    local function newActor(recordId,foreign)
        f.actorSerial=f.actorSerial+1
        local a={id='actor:'..f.actorSerial,recordId=recordId,valid=true,dead=false,
            events={},removeCalls=0,clearCalls=0,scriptCalls=0,teleportCalls=0,
            resources={health=37,fatigue=83,magicka=57},removeFailures=foreign and 0 or f.nextRemoveFailures}
        a.object=a
        function a:isValid()return self.valid end
        function a:remove()
            self.removeCalls=self.removeCalls+1
            if self.removeFailures>0 then self.removeFailures=self.removeFailures-1;error('fixture remove failure')end
            self.valid=false;self.removed=true
        end
        function a:sendEvent(name,data)
            if name=='RequiemNpcMagicTestConfigure' then
                self.configureAttempts=(self.configureAttempts or 0)+1
                if self.configureFailures and self.configureFailures>0 then
                    self.configureFailures=self.configureFailures-1;error('fixture configure event failure')
                end
            end
            local entry={actor=self,name=name,data=data};self.events[#self.events+1]=entry;f.events[#f.events+1]=entry
        end
        function a:teleport(cell,position,settings)
            self.teleportCalls=self.teleportCalls+1;f.fail('teleport')
            assert(settings.onGround and settings.rotation)
            self.cell=cell;self.position=position;self.arrivalYaw=settings.rotation.yaw
        end
        function a:addScript(path)
            self.scriptCalls=self.scriptCalls+1;f.fail('script');assert(path==actorPath);self.attached=path
        end
        local items={}
        for _,kind in ipairs({'Weapon','Armor','Potion','Clothing','Book'})do
            local item={kind=kind,removed=false,removeCalls=0}
            function item:remove()f.fail('inventory');self.removed=true;self.removeCalls=self.removeCalls+1 end
            items[#items+1]=item
        end
        a.items=items
        a.inventory={getAll=function()return items end}
        a.spellbook=copy((f.records[recordId] or {}).knownSpells or {})
        -- Model a second caster observing the native book at object creation,
        -- before the starter has a chance to clear this instance.
        a.preCleanupCastableCache=copy(a.spellbook)
        function a.spellbook:clear()
            a.clearCalls=a.clearCalls+1;f.fail('spellbook')
            for id,value in pairs(self)do if type(value)~='function' then self[id]=nil end end
        end
        return a
    end
    local native={id='falanaamo',name='Authored Falanaamo',mwscript='authored merchant script',
        baseGold=500,servicesOffered={Barter=true},travelDestinations={'authored destination'},
        isEssential=true,isRespawning=true,isAutocalc=false,health=67,knownSpells={}}
    local arrille={id='arrille',knownSpells={["father's hand"]=true}}
    f.records.falanaamo=native;f.records.arrille=arrille;f.native=native;f.arrille=arrille
    f.player=newActor('player',true);f.player.isPlayer=true
    f.player.cell='fixture exterior';f.player.position=vector(10,20,30);f.player.rotation=rotation(math.pi/2)
    f.foreign=newActor('arrille',true)
    types.Player.isCharGenFinished=function(a)assert(a==f.player);return f.chargen end
    types.Actor.isDead=function(a)return a.dead end
    types.Actor.inventory=function(a)return a.inventory end
    types.Actor.spells=function(a)return a.spellbook end
    types.Actor.stats={dynamic=setmetatable({},{__index=function()
        return function()f.statWrites=f.statWrites+1;error('starter must not write local actor stats')end
    end})}
    types.NPC.record=function(id)assert(id==f.cfg.templateNpcId);return native end
    types.NPC.createRecordDraft=function(draft)
        f.fail('draft');assert(draft.template==native and not native.isAutocalc and native.health>0)
        assert(draft.mwscript=='' and draft.baseGold==0 and not draft.isEssential and not draft.isRespawning)
        assert(next(draft.servicesOffered)==nil and next(draft.travelDestinations)==nil)
        local result=copy(native);for k,v in pairs(draft)do if k~='template' then result[k]=copy(v)end end
        return result
    end
    local world={players={f.player}}
    world.createRecord=function(draft)
        f.recordAttempts=f.recordAttempts+1;f.fail('record');f.recordCount=f.recordCount+1
        draft.id='generated:npc:'..f.recordCount;f.records[draft.id]=draft;return draft
    end
    world.createObject=function(id,count)
        f.createAttempts=f.createAttempts+1;f.fail('create')
        assert(id~='arrille' and f.records[id] and count==1,'expected one generated NPC, not an authored record')
        local a=newActor(id);f.nextRemoveFailures=0
        f.actors[#f.actors+1]=a;f.objectCount=f.objectCount+1;return a
    end
    local core={isWorldPaused=function()return f.paused end,
        l10n=function(context)
            assert(context=='Requiem')
            return function(key)assert(key==f.cfg.nameKey);return f.localizedName end
        end}
    package.loaded['openmw.world']=world;package.loaded['openmw.core']=core
    package.loaded['openmw.types']=types
    package.loaded['openmw.interfaces']={RequiemNpcCasting={requestCast=function()
        f.castingRequests=f.castingRequests+1;error('starter must not request local actor casts')
    end}}
    package.loaded['openmw.util']={vector3=vector,transform={rotateZ=function(yaw)return {yaw=yaw}end}}
    package.loaded['scripts.Requiem.balance_config']=f.balance
    local poisonState,scrollState={provisioned=true},{provisioned=true}
    f.poisonCalls={setup=0,update=0,newGame=0,load=0,ready=0};f.scrollCalls={setup=0,newGame=0,load=0}
    package.loaded['scripts.Requiem.weapon_poison_test_setup']={
        setup=function(p)assert(p==f.player);f.poisonCalls.setup=f.poisonCalls.setup+1 end,
        update=function()f.poisonCalls.update=f.poisonCalls.update+1 end,
        save=function()return poisonState end,load=function(data)assert(data==nil or data.provisioned);f.poisonCalls.load=f.poisonCalls.load+1 end,
        newGame=function()f.poisonCalls.newGame=f.poisonCalls.newGame+1 end,
        ready=function(data)f.poisonCalls.ready=f.poisonCalls.ready+1;f.poisonReady=data end,
    }
    package.loaded['scripts.Requiem.channel_scroll_test_setup']={
        setup=function(p)assert(p==f.player);f.scrollCalls.setup=f.scrollCalls.setup+1 end,
        save=function()return scrollState end,load=function(data)assert(data==nil or data.provisioned);f.scrollCalls.load=f.scrollCalls.load+1 end,
        newGame=function()f.scrollCalls.newGame=f.scrollCalls.newGame+1 end,
    }
    local function load(path)
        package.loaded['scripts.Requiem.potion_catalog_test_setup']={
            setup=function()end,save=function()return{}end,load=function()end,newGame=function()end,
        }
        local chunk=assert(loadstring(read(path),'@'..path))
        setfenv(chunk,setmetatable({print=function(message)f.logs[#f.logs+1]=message end},{__index=_G}));return chunk()
    end
    function f.reloadHelper(saved)
        f.helper=load('scripts/Requiem/npc_magic_test_starter_global.lua')
        package.loaded['scripts.Requiem.npc_magic_test_starter_global']=f.helper
        if saved then f.helper.load(copy(saved))end
    end
    function f.reloadGlobal(saved)
        f.reloadHelper();f.global=load('scripts/Requiem/alteration_test_starter_global.lua')
        if saved then f.global.engineHandlers.onLoad(copy(saved))end
    end
    function f.count(name,actor)
        local n=0;for _,e in ipairs(f.events)do if e.name==name and (not actor or e.actor==actor)then n=n+1 end end;return n
    end
    function f.spawn()
        f.helper.setup(f.player);f.helper.update(f.cfg.spawnDelaySeconds)
        return assert(f.helper.save().actor)
    end
    function f.assertAuthoredUntouched()
        assert(native.id=='falanaamo' and native.name=='Authored Falanaamo' and native.mwscript=='authored merchant script')
        assert(native.baseGold==500 and native.servicesOffered.Barter and native.travelDestinations[1]=='authored destination')
        assert(native.isEssential and native.isRespawning and f.foreign.removeCalls==0 and f.foreign.valid)
        assert(next(native.knownSpells)==nil and arrille.knownSpells["father's hand"])
        assert(f.foreign.spellbook["father's hand"] and f.foreign.clearCalls==0)
    end
    f.reloadHelper();return f
end

local f=fixture();local cfg=f.cfg
f.helper.newGame();f.helper.setup(f.player);f.helper.update(cfg.spawnDelaySeconds/2)
assert(f.objectCount==0)
local before=f.helper.save().spawnElapsed;f.paused=true;f.helper.update(100);near(f.helper.save().spawnElapsed,before)
f.paused=false;f.helper.update(cfg.spawnDelaySeconds/2)
local actor=assert(f.helper.save().actor)
assert(f.objectCount==1 and f.helper.save().hasSpawned)
local generated=f.records[actor.recordId]
assert(generated~=f.native and generated.name==fixtureNames.ru and generated.id~='falanaamo' and generated.id~='arrille')
assert(actor.clearCalls==1 and not actor.spellbook["father's hand"] and actor.attached==actorPath)
assert(next(actor.preCleanupCastableCache)==nil,'native/external casting must see no learned spell even before instance cleanup')
assert(f.foreign.preCleanupCastableCache["father's hand"],'the old template exposes a summon before cleanup')
for _,item in ipairs(actor.items)do
    assert(item.removed==(item.kind=='Weapon' or item.kind=='Armor' or item.kind=='Potion'))
end
local expected=f.player.position+f.player.rotation*vector(cfg.spawnSide,cfg.spawnForward,0)
near(actor.position.x,expected.x);near(actor.position.y,expected.y);near(actor.position.z,expected.z)
near(actor.arrivalYaw,f.player.rotation:getYaw()+math.pi);assert(actor.cell==f.player.cell)
for _,bad in ipairs({false,5,'wrong payload',{}, {actor=f.foreign},{actor=f.player},{actor={id=actor.id}}})do
    assert(pcall(f.helper.ready,bad));assert(not f.helper.save().ready)
end
f.helper.ready({actor=actor});assert(not f.helper.save().ready,'an unsolicited reply cannot authorize setup')
f.helper.update(cfg.configureDelaySeconds/2)
local delayed=f.helper.save();f.reloadHelper(delayed)
assert(f.objectCount==1 and f.count('RequiemNpcMagicTestConfigure')==0)
f.helper.update(cfg.configureDelaySeconds/2)
assert(f.count('RequiemNpcMagicTestConfigure',actor)==1 and f.helper.save().sent and not f.helper.save().ready)
for _,e in ipairs(actor.events)do if e.name=='RequiemNpcMagicTestConfigure' then assert(e.data.target==f.player)end end
f.helper.ready({actor=f.foreign});assert(not f.helper.save().ready)
f.helper.ready({actor=actor});assert(f.helper.save().ready)
f.helper.ready({actor=actor});f.helper.setup(f.player);f.helper.update(100)
assert(f.objectCount==1 and actor.clearCalls==1 and f.count('RequiemNpcMagicTestConfigure')==1)
local ready=f.helper.save();f.reloadHelper(ready);f.helper.setup(f.player);f.helper.update(100)
assert(f.objectCount==1 and f.count('RequiemNpcMagicTestConfigure')==1 and f.helper.save().actor==actor)
assert(actor.resources.health==37 and actor.resources.fatigue==83 and actor.resources.magicka==57)
assert(f.statWrites==0 and f.castingRequests==0)
actor.dead=true;f.helper.update(100);f.reloadHelper(f.helper.save());f.helper.setup(f.player);f.helper.update(100)
assert(f.objectCount==1,'a valid dead test caster must not respawn')
actor.valid=false;f.reloadHelper(f.helper.save());f.helper.setup(f.player);f.helper.update(100)
assert(f.objectCount==1 and f.helper.save().hasSpawned,'a removed corpse keeps the spawn receipt')
f.assertAuthoredUntouched()
f.helper.newGame();f.helper.setup(f.player);f.helper.update(cfg.spawnDelaySeconds)
assert(f.objectCount==2,'only a new game resets the successful spawn receipt')
print('PASS: generated localized spell-less Falanaamo clone, empty pre-cleanup cast cache, private equipment/spellbook cleanup and CUSTOM attachment; pause/config delay, authenticated Ready, current-save dedup and dead/removed-corpse receipt')

for _,stage in ipairs({'draft','record','create','inventory','spellbook','teleport','script'})do
    f=fixture({failure=stage});cfg=f.cfg
    f.helper.setup(f.player);f.helper.update(cfg.spawnDelaySeconds)
    assert(not f.helper.save().actor and not f.helper.save().hasSpawned)
    for _,failed in ipairs(f.actors)do assert(failed.removed and failed.removeCalls==1)end
    local attempts=f.recordAttempts
    f.helper.update(cfg.retryDelaySeconds/2);assert(f.recordAttempts==attempts)
    f.helper.update(cfg.retryDelaySeconds/2)
    assert(f.helper.save().actor and f.helper.save().hasSpawned and f.helper.save().actor.valid)
    f.assertAuthoredUntouched()
end
f=fixture({failure='teleport',removeFailures=2});cfg=f.cfg
f.helper.setup(f.player);f.helper.update(cfg.spawnDelaySeconds)
local failed=assert(f.helper.save().retiring[1]);assert(f.objectCount==1 and failed.removeCalls==1)
f.reloadHelper(f.helper.save());f.paused=true;f.helper.update(100);assert(failed.removeCalls==1)
f.paused=false;f.helper.update(0);assert(failed.removeCalls==2 and f.objectCount==1)
f.helper.update(cfg.retryDelaySeconds)
assert(failed.removed and failed.removeCalls==3 and f.objectCount==2 and #f.helper.save().retiring==0)
f.assertAuthoredUntouched()
f=fixture();cfg=f.cfg;actor=f.spawn();actor.configureFailures=1
f.helper.update(cfg.configureDelaySeconds)
assert(not f.helper.save().sent and f.count('RequiemNpcMagicTestConfigure')==0)
f.reloadHelper(f.helper.save())
-- The shipped configure delay is shorter than retry delay: the finite negative
-- elapsed retry offset must survive current-save loading.
assert(cfg.retryDelaySeconds>cfg.configureDelaySeconds)
f.helper.update(cfg.configureDelaySeconds)
assert(actor.configureAttempts==1 and not f.helper.save().sent)
f.helper.update(cfg.retryDelaySeconds-cfg.configureDelaySeconds)
assert(actor.configureAttempts==2 and f.helper.save().sent and f.count('RequiemNpcMagicTestConfigure')==1)
print('PASS: draft/record/create/inventory/spellbook/teleport/script failures clean only their object; exact failed-removal retry survives save/pause; configure retry keeps its saved delay')

f=fixture({enabled=false});f.helper.setup(f.player);f.helper.update(100)
assert(f.objectCount==0 and f.recordAttempts==0)
f.cfg.enabled=true;actor=f.spawn();f.helper.update(f.cfg.configureDelaySeconds)
actor.removeFailures=2;f.cfg.enabled=false;f.helper.update(0)
assert(not f.helper.save().actor and #f.helper.save().retiring==1 and actor.removeCalls==1)
assert(f.count('RequiemNpcMagicTestStop',actor)==1)
f.helper.ready({actor=actor});assert(not f.helper.save().ready)
f.reloadHelper(f.helper.save());f.paused=true;f.helper.update(100);assert(actor.removeCalls==1)
f.paused=false;f.helper.update(0);assert(actor.removeCalls==2 and #f.helper.save().retiring==1)
f.helper.update(0);assert(actor.removed and actor.removeCalls==3 and #f.helper.save().retiring==0)
f.cfg.enabled=true;f.helper.setup(f.player);f.helper.update(100)
assert(f.objectCount==1 and f.helper.save().hasSpawned,'re-enabling must not resurrect a retired successful fixture')
f.assertAuthoredUntouched()
print('PASS: disabled startup grants no caster; exact own-handle Stop/removal, malformed or retired Ready rejection, retry ledger and no automatic respawn on re-enable')

f=fixture();cfg=f.cfg;f.reloadGlobal();local global=f.global
global.engineHandlers.onNewGame();assert(f.poisonCalls.newGame==1 and f.scrollCalls.newGame==1)
f.paused=true;f.chargen=false;global.eventHandlers.RequiemDeveloperTestGrant({actor=f.player});global.engineHandlers.onUpdate(100)
assert(f.poisonCalls.update==0 and f.poisonCalls.setup==0 and f.objectCount==0)
f.paused=false;global.engineHandlers.onUpdate(1)
assert(f.poisonCalls.update==1 and f.poisonCalls.setup==0 and f.objectCount==0)
f.chargen=true;global.engineHandlers.onUpdate(.19);assert(f.poisonCalls.setup==0)
global.engineHandlers.onUpdate(.02)
assert(f.poisonCalls.setup==1 and f.scrollCalls.setup==1 and f.objectCount==0)
global.engineHandlers.onUpdate(cfg.spawnDelaySeconds);actor=assert(f.helper.save().actor)
global.eventHandlers.RequiemNpcMagicTestActorReady({actor=actor});assert(not f.helper.save().ready)
global.engineHandlers.onUpdate(cfg.configureDelaySeconds)
global.eventHandlers.RequiemNpcMagicTestActorReady({actor=f.foreign});assert(not f.helper.save().ready)
global.eventHandlers.RequiemNpcMagicTestActorReady({actor=actor});assert(f.helper.save().ready)
local poisonReply={actor=f.foreign};global.eventHandlers.RequiemWeaponPoisonTestActorReady(poisonReply)
assert(f.poisonCalls.ready==1 and f.poisonReady==poisonReply)
assert(f.count('RequiemAlterationMageArmorTestSetup',f.player)==1)
if f.balance.magic.alteration.testBootstrap.grantPerkPoints>0 then
    assert(f.count('RequiemEnsurePerkPoints',f.player)==1)
end
local saved=global.engineHandlers.onSave()
assert(saved.weaponPoisonTest.provisioned and saved.channelScrollTest.provisioned)
assert(saved.npcMagicTest.actor==actor and saved.npcMagicTest.ready and saved.npcMagicTest.hasSpawned)
f.reloadGlobal(saved);global=f.global
assert(f.poisonCalls.load==1 and f.scrollCalls.load==1)
global.eventHandlers.RequiemDeveloperTestGrant({actor=f.player});global.engineHandlers.onUpdate(1);global.engineHandlers.onUpdate(100)
assert(f.objectCount==1 and actor.clearCalls==1 and f.count('RequiemNpcMagicTestConfigure',actor)==1)
assert(f.poisonCalls.setup==2 and f.scrollCalls.setup==2)
assert(actor.resources.health==37 and actor.resources.magicka==57 and f.statWrites==0 and f.castingRequests==0)
f.cfg.enabled=false;actor.removeFailures=1;global.engineHandlers.onUpdate(0)
local retiring=global.engineHandlers.onSave();assert(retiring.npcMagicTest.retiring[1]==actor)
f.reloadGlobal(retiring);global=f.global;global.engineHandlers.onUpdate(0)
assert(actor.removed and actor.removeCalls==2 and f.objectCount==1)
f.assertAuthoredUntouched()
assert(original.magic.alteration.testBootstrap.grantAllImplementedSpells and #catalog.implemented()>0)
assert(original.magic.alteration.testBootstrap.debugCarryWeightBonus==50000)
print('PASS: whole cumulative pause/chargen/setup/update/Ready/save/load/newGame integration with actual NPC helper, retained poison/scroll/spell/perk routes, no actor/config/stat/casting request replay;cumulative spell catalogue/+50000 test carry configuration retained')

-- OpenMW can discard a queued Configure or Ready event on loading a save.
-- The actual cumulative loader must recover only its unconfirmed handshake.
-- Already applied local stats/cost are opaque here and remain actor-owned.
for _,lostEvent in ipairs({'Configure','Ready'})do
    f=fixture();cfg=f.cfg;f.reloadGlobal();global=f.global
    global.eventHandlers.RequiemDeveloperTestGrant({actor=f.player});global.engineHandlers.onUpdate(1)
    global.engineHandlers.onUpdate(cfg.spawnDelaySeconds);actor=assert(f.helper.save().actor)
    global.engineHandlers.onUpdate(cfg.configureDelaySeconds)
    assert(f.helper.save().sent and not f.helper.save().ready)
    if lostEvent=='Ready' then
        -- A local actor may have already configured and paid for a cast before
        -- its acknowledgement was lost. Loading must preserve that exact actor.
        actor.resources={health=123,fatigue=234,magicka=345}
    end
    local previous=copy(actor.resources);local elapsed=f.helper.save().configureElapsed
    f.reloadGlobal(global.engineHandlers.onSave());global=f.global
    assert(f.helper.save().actor==actor and f.helper.save().hasSpawned)
    assert(not f.helper.save().sent and not f.helper.save().ready)
    near(f.helper.save().configureElapsed,elapsed)
    global.eventHandlers.RequiemNpcMagicTestActorReady({actor=actor})
    assert(not f.helper.save().ready,'Ready is authenticated only after the retry is sent')
    f.paused=true;global.engineHandlers.onUpdate(100)
    assert(f.count('RequiemNpcMagicTestConfigure',actor)==1)
    f.paused=false;global.engineHandlers.onUpdate(0)
    assert(f.count('RequiemNpcMagicTestConfigure',actor)==2 and f.helper.save().sent)
    assert(f.objectCount==1 and f.recordCount==1 and actor.scriptCalls==1 and actor.clearCalls==1)
    assert(actor.resources.health==previous.health and actor.resources.fatigue==previous.fatigue
        and actor.resources.magicka==previous.magicka and f.statWrites==0 and f.castingRequests==0)
    global.eventHandlers.RequiemNpcMagicTestActorReady({actor=actor});assert(f.helper.save().ready)
    f.reloadGlobal(global.engineHandlers.onSave());global=f.global;global.engineHandlers.onUpdate(100)
    assert(f.helper.save().ready and f.count('RequiemNpcMagicTestConfigure',actor)==2 and f.objectCount==1)
    f.assertAuthoredUntouched()
end
print('PASS: lost queued Configure/Ready across whole cumulative save/load retries the same unconfirmed actor once; confirmed receipt adopts without stat/casting request replay')

f=fixture({language='en'});actor=f.spawn()
assert(f.records[actor.recordId].name==fixtureNames.en and f.statWrites==0 and f.castingRequests==0)
f.assertAuthoredUntouched()
print('PASS: generated NPC name uses the shipped Russian and English translations; the global starter never requests local actor casts')
