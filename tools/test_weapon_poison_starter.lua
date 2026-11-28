-- Run the real automatic poison kit/actor setup with deferred native operations.
local balance = require('scripts.Requiem.balance_config')
local cfg = balance.alchemyPoison.testFixture
local catalog = require('scripts.Requiem.potion_catalog')
assert(cfg.enabled == true and #cfg.scenarios == 5)
local shippedAutoSpawn=cfg.autoSpawn
assert(shippedAutoSpawn==false, 'the old poison arena must stay retired by default')
cfg.autoSpawn=true -- Explicitly exercise the retained optional arena.
local manifestFile = assert(io.open('Requiem.omwscripts', 'r'))
local manifest = manifestFile:read('*a'); manifestFile:close()
assert(manifest:find('CUSTOM: scripts/Requiem/weapon_poison_test_actor.lua', 1, true),
    'dynamically attached test actor must be declared CUSTOM')
assert(not manifest:match('\nGLOBAL: scripts/Requiem/weapon_poison_test'),
    'weapon poison setup must extend the existing starter')

local setup, actorContext, player
local serial, actors, queue, moves, equipmentWrites = 0, {}, {}, {}, {}
local hooks, messages, coats, coatCalls, combatStarts = {}, {}, {}, {}, {}
local deferCoating,pendingCoats=false,{}
local records = {npcs={}, weapons={}, items={}}
local function shallow(t)
    local out = {}; for k, v in pairs(t or {}) do out[k] = v end; return out
end
local function nextId(prefix) serial = serial + 1; return prefix .. ':' .. serial end
local vecMt = {}
local function vector(x,y,z) return setmetatable({x=x,y=y,z=z}, vecMt) end
vecMt.__add = function(a,b) return vector(a.x+b.x,a.y+b.y,a.z+b.z) end
local rotation = setmetatable({getYaw=function() return 0 end},
    {__mul=function(_,v) return v end})
local types = {Actor={EQUIPMENT_SLOT={CarriedRight=0,Ammunition=1}},
    Player={}, NPC={stats={skills={}}}, Weapon={}, Potion={}, Armor={}, Misc={}}
for _, key in ipairs({'Player','NPC','Weapon','Potion','Armor'}) do
    types[key].objectIsInstance = function(o) return o and o.type == types[key] end
end
local function object(o) return o.object or o end
types.Actor.inventory = function(o) return object(o).inventory end
types.Actor.getEquipment = function(o) return shallow(object(o).equipment) end
types.Actor.setEquipment = function(o, eq)
    o=object(o); assert(actorContext == o, 'equipment write outside local actor')
    equipmentWrites[#equipmentWrites+1] = {actor=o, equipment=shallow(eq)}
end
types.Actor.spells = function(o) return object(o).spellbook end
types.Actor.isDead = function(o) return object(o).resources.health.current <= 0 end
types.Actor.activeSpells = function(o) return object(o).active end
types.Actor.activeEffects = function(o) return object(o).effects end
types.Actor.stats = {dynamic={},ai={}}
for _, id in ipairs({'health','fatigue','magicka'}) do
    types.Actor.stats.dynamic[id] = function(o)
        o=object(o); assert(actorContext == o, 'resource write outside local actor')
        return o.resources[id]
    end
end
for _, id in ipairs({'fight','flee','alarm'}) do
    types.Actor.stats.ai[id] = function(o)
        o=object(o); assert(actorContext == o, 'AI write outside local actor')
        return o.ai[id]
    end
end
-- Native API IDs are lowercase; do not mask a shortBlade typo with an alias.
for _, id in ipairs({'shortblade','marksman'}) do
    types.NPC.stats.skills[id] = function(o)
        o=object(o); assert(actorContext == o, 'skill write outside local actor')
        return o.skills[id]
    end
end
types.NPC.record = function(id) return records.npcs[type(id)=='string' and id or id.recordId] end
types.NPC.createRecordDraft = function(draft)
    assert(draft.template == records.npcs[cfg.templateNpcId])
    assert(draft.mwscript == '' and draft.isEssential == false and draft.isRespawning == false)
    assert(draft.baseGold == 0 and next(draft.servicesOffered)==nil and next(draft.travelDestinations)==nil)
    local out=shallow(draft.template)
    for k,v in pairs(draft) do if k~='template' then out[k]=v end end
    return out
end
local function newInventory(owner)
    local inv={owner=owner,items={}}
    function inv:getAll()
        local all={}; for _,item in ipairs(self.items) do if item.count>0 then all[#all+1]=item end end
        return all
    end
    function inv:countOf(id)
        local count=0; for _,item in ipairs(self.items) do if item.recordId==id then count=count+item.count end end
        return count
    end
    function inv:find(id)
        for _,item in ipairs(self.items) do if item.recordId==id and item.count>0 then return item end end
    end
    return inv
end
local function item(recordId,count,kind)
    local o={id=nextId('item'),recordId=recordId,count=count,type=kind or types.Misc}
    function o:isValid() return self.removed~=true end
    function o:remove(n)
        self.count=math.max(0,self.count-(n or self.count)); self.removed=self.count==0
    end
    function o:moveInto(inv)
        -- Native movement is deferred and its source handle must not be equipped.
        local destination=item(self.recordId,self.count,self.type)
        self.count=0; self.removed=true
        moves[#moves+1]={destination=destination,inventory=inv}
    end
    return o
end
local function giveImmediate(actor,id,count,kind)
    local o=item(id,count,kind); o.parentContainer=actor
    actor.inventory.items[#actor.inventory.items+1]=o; return o
end
local function newActor(recordId,player)
    local a={id=nextId('actor'),recordId=recordId,type=player and types.Player or types.NPC,
        cell='fixture exterior',position=vector(0,0,0),rotation=rotation,equipment={},
        resources={health={base=80,current=80,modifier=0},fatigue={base=80,current=80,modifier=0},
            magicka={base=80,current=80,modifier=0}},
        skills={shortblade={base=5},marksman={base=5}},ai={fight={base=90},flee={base=20},alarm={base=90}},
        values={resistpoison=35,weaknesstopoison=10},removedPackages={}}
    a.object=a; a.inventory=newInventory(a)
    function a:isValid() return self.removed~=true end
    function a:remove() self.removed=true end
    function a:teleport(cell,position,options)
        assert(options.onGround == true and options.rotation)
        self.cell=cell; self.position=position; self.targetRotation=options.rotation
    end
    function a:sendEvent(name,data) queue[#queue+1]={destination=self,name=name,data=data} end
    function a:addScript(path)
        assert(path=='scripts/Requiem/weapon_poison_test_actor.lua')
        package.loaded['openmw.self']=self; actorContext=self
        self.api=dofile(path); actorContext=nil
    end
    a.spellbook={offensiveSpell=true}
    function a.spellbook:clear() self.offensiveSpell=nil end
    a.effects={}
    function a.effects:getEffect(id) return {magnitude=a.values[id] or 0} end
    function a.effects:modify(delta,id)
        assert(actorContext==a, 'effect write outside local actor')
        a.values[id]=(a.values[id] or 0)+delta
    end
    a.active=setmetatable({}, {__index={remove=function(_,id)
        for index,spell in ipairs(a.active) do
            if spell.activeSpellId==id then
                assert(spell.temporary==true, 'native active-spell removal only permits temporary spells')
                table.remove(a.active,index); return
            end
        end
    end}})
    actors[#actors+1]=a
    if not player then
        giveImmediate(a,'inherited weapon',1,types.Weapon)
        giveImmediate(a,'inherited armor',1,types.Armor)
        giveImmediate(a,'inherited potion',1,types.Potion)
    end
    return a
end
local core={l10n=function() return function(key) return key end end}
function core.sendGlobalEvent(name,data) queue[#queue+1]={name=name,data=data} end
local I={Activation={addHandlerForObject=function(o,handler)
    assert(hooks[o.id]==nil, 'duplicate activation hook')
    hooks[o.id]=handler
end},AI={},RequiemWeaponPoison={}}
function I.AI.removePackages(kind)
    assert(actorContext,'AI package write outside local actor')
    actorContext.removedPackages[kind]=(actorContext.removedPackages[kind] or 0)+1
    if kind=='Combat' then actorContext.combatTarget=nil end
end
function I.AI.startPackage(options)
    assert(actorContext and options.type=='Combat' and options.cancelOther==true)
    combatStarts[#combatStarts+1]={actor=actorContext,target=options.target}
    actorContext.combatTarget=options.target
end
function I.RequiemWeaponPoison.coatExistingWeapon(weapon,potionId)
    assert(weapon and weapon:isValid() and weapon.count==1)
    local a=weapon.parentContainer
    assert(a and a.equipment[types.Actor.EQUIPMENT_SLOT.CarriedRight]==weapon,
        'NPC coating precedes native equipment confirmation')
    coatCalls[#coatCalls+1]={weapon=weapon,potionId=potionId}
    if coats[weapon.id] then return false end
    local coat={charges=balance.alchemyPoison.chargesPerApplication,potionId=potionId}
    if deferCoating then pendingCoats[weapon.id]={source=weapon,coat=coat}
    else coats[weapon.id]=coat end
    return true
end
function I.RequiemWeaponPoison.isCoatedWeapon(weapon)
    return weapon and weapon:isValid() and coats[weapon.id]~=nil or false
end
local function finishDeferredCoatings()
    for _,pending in pairs(pendingCoats) do
        local source=pending.source;local a=source.parentContainer
        local carrier=giveImmediate(a,nextId('Generated:coated-weapon'),1,types.Weapon)
        source:remove(1);a.equipment[0]=carrier
        coats[carrier.id]=pending.coat
    end
    pendingCoats={}
end
local world={}
function world.createRecord(draft)
    draft.id=nextId('record'); records.npcs[draft.id]=draft; return draft
end
function world.createObject(id,count)
    if records.npcs[id] then assert(count==1); return newActor(id) end
    return item(id,count,records.weapons[id] and types.Weapon or types.Misc)
end
records.npcs[cfg.templateNpcId]={id=cfg.templateNpcId,name='Original merchant',mwscript='old merchant script',
    isEssential=true,isRespawning=true,baseGold=500,servicesOffered={Barter=true},travelDestinations={'old'}}
for _,def in ipairs(cfg.scenarios) do if def.weaponId then records.weapons[def.weaponId]={} end end
package.loaded['openmw.world']=world
package.loaded['openmw.core']=core
package.loaded['openmw.types']=types
package.loaded['openmw.interfaces']=I
package.loaded['openmw.util']={vector3=vector,transform={rotateZ=function(angle) return {angle=angle} end}}
local function localCall(a,handler,data)
    actorContext=a
    local oldInterface=I.RequiemWeaponPoisonTestActor
    I.RequiemWeaponPoisonTestActor=a.api and a.api.interface
    local ok,result=pcall(handler,data)
    I.RequiemWeaponPoisonTestActor=oldInterface
    actorContext=nil
    assert(ok,result); return result
end
-- Exercise the actual observer closure with each actor's actual fixture interface.
-- Only unrelated perception/animation helpers are stubbed; the combat gate,
-- retry state and native-package writes all run from production source.
local observerFile=assert(io.open('scripts/Requiem/stealth_observer.lua','r'))
local observerSource=observerFile:read('*a'); observerFile:close()
local combatClosure=assert(observerSource:match(
    'startRequiemCombat = (function%(player, reason%).-\nend)\n\nlocal function syncThreatStance'))
local controlClosure=assert(observerSource:match(
    '(local function isControlSuppressed%(%).-\nend)\n\nlocal function clamp'))
local observers={}
local function provoke(a)
    if not observers[a] then
        local env={I=I,AI=I.AI,self=a,cfg={debugLogging=false},STATE={COMBAT='combat'},
            questDuels=require('scripts.Requiem.quest_duel_rules'),
            RESPONSE_PROFILE={ATTACK_ON_CONFIRM='attack_on_confirm'},
            objectValid=function(o) return o and o:isValid() end,
            combatTargetsPlayer=function(p) return a.combatTarget==p end,
            requiemCombatStarted=true,
            resolveResponseProfile=function() return 'attack_on_confirm' end}
        for _,name in ipairs({'releaseDebugFixtureLock','releaseWarningManualControl',
            'releasePostWarningSheatheControl','resetSearchState'}) do
            env[name]=function() assert(actorContext==a) end
        end
        setmetatable(env,{__index=_G})
        env.isControlSuppressed=setfenv(assert(loadstring(controlClosure..'\nreturn isControlSuppressed')),env)()
        observers[a]=setfenv(assert(loadstring('return '..combatClosure)),env)()
    end
    return localCall(a,function() return observers[a](player,'player-attack') end)
end
local function passivePolls(a)
    local before=#combatStarts
    for _=1,25 do
        assert(provoke(a)==false, 'passive fixture must reject provoked combat')
        localCall(a,a.api.engineHandlers.onUpdate)
    end
    assert(#combatStarts==before and a.combatTarget==nil,
        'observer provocation and fixture cleanup must not churn Combat packages')
end
local function drain()
    while #queue>0 do
        local event=table.remove(queue,1)
        if event.destination then
            if event.destination.api and event.destination.api.eventHandlers[event.name] then
                if event.name=='RequiemWeaponPoisonTestConfigure' then
                    event.destination.configureCount=(event.destination.configureCount or 0)+1
                end
                localCall(event.destination,event.destination.api.eventHandlers[event.name],event.data)
            elseif event.name=='RequiemWeaponPoisonTestMessage' then
                messages[#messages+1]=event.data.key
            else error('unexpected actor event '..event.name) end
        else
            assert(event.name=='RequiemWeaponPoisonTestActorReady')
            setup.ready(event.data)
        end
    end
end
local function flushMoves()
    for _,entry in ipairs(moves) do
        entry.destination.parentContainer=entry.inventory.owner
        entry.inventory.items[#entry.inventory.items+1]=entry.destination
    end
    moves={}
end
local function flushEquipment()
    for _,entry in ipairs(equipmentWrites) do
        for _,o in pairs(entry.equipment) do
            assert(o:isValid() and o.count>0 and o.parentContainer==entry.actor,
                'stale moved source handle selected as equipment')
        end
        entry.actor.equipment=entry.equipment
    end
    equipmentWrites={}
end
local function updateActors()
    for _,a in ipairs(actors) do if a.api then localCall(a,a.api.engineHandlers.onUpdate) end end
end
player=newActor('player',true)
giveImmediate(player,cfg.items[1].id,cfg.items[1].count,types.Weapon)
setup=require('scripts.Requiem.weapon_poison_test_setup')
setup.newGame(); setup.setup(player); drain()
assert(#actors==6 and #setup.save().entries==5)
assert(#moves>0 and #coatCalls==0)
local notReady=setup.save().entries[1].actor
assert(hooks[notReady.id](notReady,player)==false); drain()
assert(messages[#messages]=='WeaponPoisonTestNotReady')
setup.update(cfg.configureDelaySeconds/2); drain()
for _,a in ipairs(actors) do if a.api then assert(a.resources.health.current==80) end end
flushMoves(); setup.update(cfg.configureDelaySeconds/2); drain()
updateActors(); drain()
local state=setup.save()
local readyCount=0
for _,entry in ipairs(state.entries) do if entry.ready then readyCount=readyCount+1 end end
assert(readyCount==3 and #coatCalls==0, 'NPC readiness must await deferred equipment')
assert(#equipmentWrites==2)
deferCoating=true
flushEquipment(); updateActors(); drain()
assert(#coatCalls==2)
local pendingFixtureSaves={}
local configuredCounts={}
for index=4,5 do
    local entry=state.entries[index];local a=entry.actor
    assert(not entry.ready and entry.coating and not I.RequiemWeaponPoison.isCoatedWeapon(entry.weapon),
        'accepted NPC coating request must await its actual native replacement')
    assert(hooks[a.id](a,player)==false);drain()
    assert(messages[#messages]=='WeaponPoisonTestNotReady' and #combatStarts==0,
        'an NPC whose coating is pending cannot start its trial')
    pendingFixtureSaves[a.id]=localCall(a,a.api.engineHandlers.onSave)
    configuredCounts[a.id]=a.configureCount
end
-- Current save restores the pending coating phase without reconfiguring the old
-- record; that would re-equip the depleted source once the clone arrives.
local pendingActorCount=#actors
hooks={};setup.load(state);setup.setup(player);drain()
for index=4,5 do
    local a=state.entries[index].actor
    package.loaded['openmw.self']=a;a.api=dofile('scripts/Requiem/weapon_poison_test_actor.lua')
    localCall(a,a.api.engineHandlers.onLoad,pendingFixtureSaves[a.id])
end
setup.update(cfg.configureDelaySeconds);updateActors();drain()
assert(#actors==pendingActorCount and #moves==0 and #coatCalls==2 and #equipmentWrites==0)
for index=4,5 do
    local entry=state.entries[index];local a=entry.actor
    assert(not entry.ready and entry.coating and a.configureCount==configuredCounts[a.id],
        'load must keep asynchronous preparation instead of forcing the original weapon')
end
finishDeferredCoatings();deferCoating=false
setup.update(0.01);updateActors();drain()
for index,entry in ipairs(state.entries) do
    local def=cfg.scenarios[index]; local a=entry.actor
    assert(entry.ready and entry.scenario==def.id)
    assert(a.position.x==def.side and a.position.y==def.forward)
    assert(records.npcs[a.recordId].name==def.nameKey and records.npcs[a.recordId].mwscript=='')
    assert(a.resources.health.current==cfg.health and a.resources.magicka.current==cfg.magicka)
    assert(a.skills.shortblade.base==cfg.combatSkill and a.skills.marksman.base==cfg.combatSkill)
    assert(a.values.resistpoison==def.resistance and a.values.weaknesstopoison==0)
    assert(a.ai.fight.base==cfg.fight and a.ai.flee.base==cfg.flee and a.ai.alarm.base==cfg.alarm)
    assert(not a.spellbook.offensiveSpell and a.inventory:countOf('inherited weapon')==0)
    assert(a.inventory:countOf('inherited armor')==0 and a.inventory:countOf('inherited potion')==0)
    if def.weaponId then
        assert(entry.weapon==a.equipment[0])
        assert(coats[entry.weapon.id].potionId==catalog.recordId(def.poisonKey,def.poisonTier))
        assert(coats[entry.weapon.id].charges==1)
    end
end
for _,key in ipairs({'damageHealth','lingeringDamageHealth','paralysis'}) do
    for _,tier in ipairs(catalog.tierOrder) do
        assert(player.inventory:countOf(catalog.recordId(key,tier))==cfg.poisonBottleCount)
    end
end
for _,stock in ipairs(cfg.items) do assert(player.inventory:countOf(stock.id)==stock.count) end

-- Later native/racial/END source changes must not corrupt exact fixture targets.
for _,entry in ipairs(state.entries) do
    local a=entry.actor; a.values.resistpoison=a.values.resistpoison+21
    a.values.weaknesstopoison=a.values.weaknesstopoison+7
    a.resources.health.current=a.resources.health.current-60
end
updateActors(); drain()
for index,entry in ipairs(state.entries) do
    assert(entry.actor.values.resistpoison==cfg.scenarios[index].resistance)
    assert(entry.actor.values.weaknesstopoison==0)
    assert(entry.actor.resources.health.current==cfg.health-60, 'fixture must not auto-heal target')
end
assert(#combatStarts==0, 'NPC must remain peaceful until activated')
for _,entry in ipairs(state.entries) do
    assert(entry.actor.api.interfaceName=='RequiemWeaponPoisonTestActor')
    assert(entry.actor.api.interface.isPassive())
    passivePolls(entry.actor)
end

-- Activate stationary target to cure/reset it; dead actors are never resurrected.
local target=state.entries[1].actor
target.active[1]={id='poison payload',activeSpellId=4,temporary=true}
assert(hooks[target.id](target,player)==false); drain()
assert(target.resources.health.current==cfg.health and #target.active==0)
target.active[1]={id='racial ability',activeSpellId=5,temporary=false}
assert(hooks[target.id](target,player)==false); drain()
assert(#target.active==1 and target.active[1].id=='racial ability', 'reset preserves permanent effects')
target.resources.health.current=0
assert(hooks[target.id](target,player)==false); drain()
assert(target.resources.health.current==0 and messages[#messages]=='WeaponPoisonTestDead')
target.resources.health.current=cfg.health-30

-- Explicit NPC activation starts/stops its combat; depletion only refreshes on a new trial.
local npcEntry=state.entries[4]; local npc=npcEntry.actor
assert(hooks[npc.id](npc,player)==false); drain()
assert(#combatStarts==1 and combatStarts[1].target==player and npcEntry.fighting)
coats[npcEntry.weapon.id]=nil
updateActors(); drain()
assert(coats[npcEntry.weapon.id]==nil, 'NPC must not auto-coat during combat')
assert(hooks[npc.id](npc,player)==false); drain()
assert(not npcEntry.fighting and #combatStarts==1)
assert(hooks[npc.id](npc,player)==false); drain()
assert(npcEntry.fighting and #combatStarts==2 and coats[npcEntry.weapon.id].charges==1)

-- Save/load retains target wounds, exact owned stat corrections, spent inventory and charges.
local usedBottle=player.inventory:find(catalog.recordId('damageHealth','bargain'))
usedBottle:remove(1)
player.inventory:find('iron arrow'):remove(3)
coats[npcEntry.weapon.id]=nil
local actorSaves={}
for _,entry in ipairs(state.entries) do
    local a=entry.actor; actorSaves[a.id]=localCall(a,a.api.engineHandlers.onSave)
end
local actorCount=#actors; local callCount=#coatCalls
hooks={}
package.loaded['scripts.Requiem.weapon_poison_test_setup']=nil
setup=require('scripts.Requiem.weapon_poison_test_setup'); setup.load(state)
for _,entry in ipairs(state.entries) do
    local a=entry.actor; package.loaded['openmw.self']=a
    a.api=dofile('scripts/Requiem/weapon_poison_test_actor.lua')
    localCall(a,a.api.engineHandlers.onLoad,actorSaves[a.id])
end
setup.setup(player); setup.update(cfg.readinessTimeoutSeconds); updateActors(); drain()
assert(#actors==actorCount and #moves==0 and #coatCalls==callCount)
assert(player.inventory:countOf(usedBottle.recordId)==cfg.poisonBottleCount-1)
assert(player.inventory:countOf('iron arrow')==7)
assert(target.resources.health.current==cfg.health-30)
assert(coats[npcEntry.weapon.id]==nil and npcEntry.fighting)
for index,entry in ipairs(state.entries) do
    assert(entry.actor.values.resistpoison==cfg.scenarios[index].resistance)
    assert(entry.actor.values.weaknesstopoison==0)
    assert(hooks[entry.actor.id])
end

-- Explicit trials permit combat/retries; stopping and loading the stopped state
-- must restore the passive gate even with the observer's old combat flag set.
for index=4,5 do
    local entry=state.entries[index]; local a=entry.actor
    if not entry.fighting then assert(hooks[a.id](a,player)==false); drain() end
    assert(not a.api.interface.isPassive())
    localCall(a,I.AI.removePackages,'Combat') -- a native package can disappear
    local before=#combatStarts
    assert(provoke(a)==true and #combatStarts==before+1)
    for _=1,25 do assert(provoke(a)==true) end
    assert(#combatStarts==before+1, 'active trial must keep its existing Combat package')
    localCall(a,a.api.engineHandlers.onUpdate)
    assert(a.combatTarget==player, 'fixture must not cancel an explicitly started trial')
    assert(hooks[a.id](a,player)==false); drain()
    assert(not entry.fighting and a.api.interface.isPassive())
    passivePolls(a)
end
for _,entry in ipairs(state.entries) do
    local a=entry.actor; local saved=localCall(a,a.api.engineHandlers.onSave)
    assert(saved.fighting~=true)
    package.loaded['openmw.self']=a; a.api=dofile('scripts/Requiem/weapon_poison_test_actor.lua')
    localCall(a,a.api.engineHandlers.onLoad,saved)
    assert(a.api.interface.isPassive())
    passivePolls(a)
end
callCount=#coatCalls -- the explicit crossbow trial above attempted its existing coat

-- Disabled fixtures grant/spawn nothing and remove only their own resistance correction.
cfg.enabled=false
updateActors(); drain()
for _,entry in ipairs(state.entries) do
    assert(entry.actor.values.resistpoison==56 and entry.actor.values.weaknesstopoison==17)
end
setup.newGame(); setup.setup(player); setup.update(100)
assert(#actors==actorCount and #moves==0 and #coatCalls==callCount)
for _,entry in ipairs(state.entries) do
    local a=entry.actor; local before=#combatStarts
    assert(not a.api.interface.isPassive())
    assert(provoke(a)==true and #combatStarts==before+1,
        'disabled fixture must retain default observer combat behavior')
end
cfg.enabled=true
local ordinary=newActor('ordinary NPC')
local before=#combatStarts
assert(ordinary.api==nil and provoke(ordinary)==true and #combatStarts==before+1,
    'ordinary actors without the fixture interface must retain default combat')
local unconfigured=newActor('unconfigured fixture NPC')
unconfigured:addScript('scripts/Requiem/weapon_poison_test_actor.lua')
before=#combatStarts
assert(not unconfigured.api.interface.isPassive() and provoke(unconfigured)==true
    and #combatStarts==before+1, 'unconfigured interface must not suppress combat')
print('PASS poison fixture combat: actual observer gate, repeated passive polls, active trials, stopped saves and ordinary/disabled actors')
print('PASS weapon poison starter: kit, exact 0/50/100, deferred move/equip/coating, pending-save replacement readiness, gated NPC trials, current-save persistence and no refill')

-- The canonical starter delegates to that same helper after pause/chargen gates.
local helperModule=package.loaded['scripts.Requiem.weapon_poison_test_setup']
local helperState={provisioned=true,entries={}}
local calls={setups=0,updates=0,elapsed=0,newGames=0,loads=0,ready=0}
local stub={
    enabled=function() return true end,
    setup=function(p) assert(p==player); calls.setups=calls.setups+1 end,
    update=function(dt) calls.updates=calls.updates+1; calls.elapsed=calls.elapsed+dt end,
    save=function() return helperState end,
    load=function(data) calls.loads=calls.loads+1; assert(data==helperState) end,
    ready=function(data) calls.ready=calls.ready+1; calls.readyPayload=data end,
    newGame=function() calls.newGames=calls.newGames+1 end,
}
package.loaded['scripts.Requiem.weapon_poison_test_setup']=stub
-- The cumulative starter also owns scroll provisioning; this poison model
-- isolates that unrelated helper while preserving its save/setup entry points.
local scrollHelper=package.loaded['scripts.Requiem.channel_scroll_test_setup']
local scrollState={provisioned=true}
local scrollSetups=0
package.loaded['scripts.Requiem.channel_scroll_test_setup']={
    setup=function(p) assert(p==player);scrollSetups=scrollSetups+1 end,
    save=function()return scrollState end,load=function()end,newGame=function()end,
}
local boot=balance.magic.alteration.testBootstrap
local oldCharge=boot.chargeTest.enabled
boot.chargeTest.enabled=false
assert(balance.reflectChannel.enemyTest.enabled==false)
assert(balance.restorationPoisonCure.testFixture.enabled==true, 'keep cure test spell content')
assert(balance.restorationPoisonCure.testFixture.autoSpawn==false)
assert(balance.destructionStreams.ownedDelivery.testHarness.autoSpawn==false)
local paused,chargenFinished=true,false
core.isWorldPaused=function() return paused end
types.Player.isCharGenFinished=function(p) assert(p==player); return chargenFinished end
local originalCreateObject=world.createObject
world.createObject=function() error('retired fixture/extra provisioning was unexpectedly spawned') end
local function retiredReference(id)
    local o={id=id,removed=false,removeCount=0}
    function o:isValid() return not self.removed end
    function o:remove() self.removed=true; self.removeCount=self.removeCount+1 end
    return o
end
local oldIcewind=retiredReference('old owned Icewind')
local oldCure=retiredReference('old owned Poison Cure')
local oldWard=retiredReference('old owned Ward')
local unrelatedArrille=retiredReference('ordinary world Arrille')
queue={}
-- The hostile caster has a separate model using its real helper.
package.loaded['scripts.Requiem.npc_magic_test_starter_global']={
    setup=function()end,update=function()end,ready=function()end,
    save=function()return{}end,load=function()end,newGame=function()end,
}
local potionCatalogHelper=package.loaded['scripts.Requiem.potion_catalog_test_setup']
package.loaded['scripts.Requiem.potion_catalog_test_setup']={
    setup=function()end,save=function()return{}end,load=function()end,newGame=function()end,
}
world.players={player}
dofile('tools/fixtures/cumulative_test_isolation.lua')(balance)
local canonical=dofile('scripts/Requiem/alteration_test_starter_global.lua')
canonical.engineHandlers.onNewGame(); assert(calls.newGames==1)
canonical.engineHandlers.onLoad({icewindActors={oldIcewind},icewindPending={},poisonTarget=oldCure,
    enemyActor=oldWard,weaponPoisonTest=helperState})
assert(calls.loads==1)
canonical.eventHandlers.RequiemDeveloperTestGrant({actor=player})
canonical.engineHandlers.onUpdate(100)
assert(calls.updates==0 and calls.setups==0 and #queue==0)
assert(not oldIcewind.removed and not oldCure.removed and not oldWard.removed)
paused=false
canonical.engineHandlers.onUpdate(1)
assert(calls.updates==1 and calls.setups==0, 'fixture cannot start before chargen finishes')
chargenFinished=true
canonical.engineHandlers.onUpdate(0.19)
assert(calls.setups==0)
canonical.engineHandlers.onUpdate(0.02)
assert(calls.setups==1 and calls.updates==3 and scrollSetups==1)
assert(math.abs(calls.elapsed-1.21)<0.000001, 'paused simulation must not advance fixture timers')
assert(oldIcewind.removeCount==1 and oldCure.removeCount==1 and oldWard.removeCount==1)
assert(not unrelatedArrille.removed,
    'test cleanup must affect only the owned retired slice references')
local spellSetup,perkSetup=false,false
for _,event in ipairs(queue) do
    assert(event.destination==player)
    if event.name=='RequiemAlterationMageArmorTestSetup' then spellSetup=true
    elseif event.name=='RequiemEnsurePerkPoints' then
        assert(event.data.target==boot.grantPerkPoints); perkSetup=true
    else error('unexpected canonical startup event '..event.name) end
end
assert(spellSetup and perkSetup, 'existing cumulative spell/perk grants must remain')
local readyData={actor=player,resistance=50}
canonical.eventHandlers.RequiemWeaponPoisonTestActorReady(readyData)
assert(calls.ready==1 and calls.readyPayload==readyData)
local canonicalSave=canonical.engineHandlers.onSave()
assert(canonicalSave.weaponPoisonTest==helperState and #canonicalSave.icewindActors==0)
assert(canonicalSave.poisonTarget==nil and canonicalSave.enemyActor==nil
    and #canonicalSave.wardCleanupActors==0)
canonical.engineHandlers.onLoad(canonicalSave)
assert(calls.loads==2)
canonical.engineHandlers.onUpdate(1)
assert(calls.setups==1 and oldIcewind.removeCount==1 and oldCure.removeCount==1 and oldWard.removeCount==1)
boot.chargeTest.enabled=oldCharge
world.createObject=originalCreateObject
package.loaded['scripts.Requiem.weapon_poison_test_setup']=helperModule
package.loaded['scripts.Requiem.channel_scroll_test_setup']=scrollHelper
package.loaded['scripts.Requiem.potion_catalog_test_setup']=potionCatalogHelper
print('PASS canonical starter poison delegation: pause/chargen delay, ready event, owned cleanup, retained spell grants and saved helper state')

-- Shipped actor-only retirement keeps the spent kit receipt and deletes only
-- the saved arena handles. A failed removal remains passive and saveable.
setup=helperModule;setup.load(state);cfg.autoSpawn=false
local natural=newActor(cfg.templateNpcId)
local ownedArena={}
for _,entry in ipairs(state.entries) do ownedArena[#ownedArena+1]=entry.actor end
assert(#ownedArena==5)
local retiredEntry=state.entries[4]
local retryActor=retiredEntry.actor
-- The earlier disabled-fixture case intentionally cleared local ownership.
-- Restore its actual saved fixture state for this current-save retirement case.
localCall(retryActor,retryActor.api.engineHandlers.onLoad,actorSaves[retryActor.id])
local oldActivation=hooks[retryActor.id]
local removalFailures,stopBeforeRemove=1,0
function retryActor:remove()
    local last=queue[#queue]
    assert(last and last.destination==self and last.name=='RequiemWeaponPoisonTestCombat'
        and last.data.start==false, 'stop Combat before attempting removal')
    stopBeforeRemove=stopBeforeRemove+1
    if removalFailures>0 then removalFailures=removalFailures-1;error('deferred fixture removal') end
    self.removed=true
end
local beforeKit={}
for _,o in ipairs(player.inventory:getAll()) do beforeKit[o.recordId]=player.inventory:countOf(o.recordId) end
local beforeRetirementCasts=#coatCalls
local beforeRetirementFights=#combatStarts
queue={}
setup.update(1)
assert(#setup.save().entries==1 and setup.save().entries[1]==retiredEntry)
assert(retiredEntry.retiring and not retiredEntry.ready and not retiredEntry.fighting)
assert(stopBeforeRemove==1 and retryActor:isValid() and not natural.removed)
for _,owned in ipairs(ownedArena) do assert(owned==retryActor or owned.removed) end
assert(oldActivation(retryActor,player)==false, 'retired activation cannot restart a trial')
setup.ready({actor=retryActor,resistance=0})
assert(#coatCalls==beforeRetirementCasts and #combatStarts==beforeRetirementFights)
drain()
assert(retryActor.api.interface.isPassive() and retryActor.combatTarget==nil)
local retiredSave=setup.save()
assert(retiredSave.provisioned==true, 'retiring actors must preserve the kit receipt')
setup.load(retiredSave);setup.setup(player)
assert(#setup.save().entries==0 and retryActor.removed and stopBeforeRemove==2)
for _,owned in ipairs(ownedArena) do assert(owned.removed) end
assert(not natural.removed and #moves==0 and #coatCalls==beforeRetirementCasts)
for id,count in pairs(beforeKit) do assert(player.inventory:countOf(id)==count, 'spent kit must not refill') end

-- A fresh player receives the established kit while spawning no arena NPCs.
local freshPlayer=newActor('fresh player',true)
local beforeFreshActors=#actors
setup.newGame();setup.setup(freshPlayer);flushMoves();drain();setup.update(100)
assert(#actors==beforeFreshActors and #setup.save().entries==0 and setup.save().provisioned)
assert(freshPlayer.inventory:countOf('iron arrow')==10)
assert(freshPlayer.inventory:countOf(catalog.recordId('damageHealth','bargain'))==cfg.poisonBottleCount)
cfg.autoSpawn=shippedAutoSpawn
print('PASS retired poison arena: exact handles, passive removal retry/save, late events blocked, spent kit preserved and fresh kit without NPCs')
