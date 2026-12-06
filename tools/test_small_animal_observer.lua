-- Real observer + real small-animal helper integration. Geometry/noise, native
-- AI packages and navigation are controlled engine APIs; no response stub.
local report=print
local shipped=require('scripts.Requiem.balance_config')
local function clone(value)
    if type(value)~='table' then return value end
    local out={};for key,item in pairs(value) do out[key]=clone(item) end;return out
end
local vector={};vector.__index=vector
local function vec(x,y,z)return setmetatable({x=x,y=y,z=z or 0},vector)end
function vector.__add(a,b)return vec(a.x+b.x,a.y+b.y,a.z+b.z)end
function vector.__sub(a,b)return vec(a.x-b.x,a.y-b.y,a.z-b.z)end
function vector.__mul(a,b)if type(a)=='number' then return b*a end;return vec(a.x*b,a.y*b,a.z*b)end
function vector.__div(a,b)return vec(a.x/b,a.y/b,a.z/b)end
function vector:length()return math.sqrt(self.x*self.x+self.y*self.y+self.z*self.z)end
function vector:normalize()return self/self:length()end
local rotation={};rotation.__index=rotation
local function rot(yaw)return setmetatable({yaw=yaw},rotation)end
function rotation:inverse()return rot(-self.yaw)end
function rotation:getYaw()return self.yaw end
function rotation.__mul(a,b)return vec(math.cos(a.yaw)*b.x-math.sin(a.yaw)*b.y,
    math.sin(a.yaw)*b.x+math.cos(a.yaw)*b.y,b.z)end
local function upvalue(fn,wanted)
    for index=1,100 do
        local name,value=debug.getupvalue(fn,index)
        if not name then break end
        if name==wanted then return value end
    end
    error('missing observer upvalue '..wanted)
end
local function fixture(recordId,distance,actorKind)
    local f={now=0,paused=false,inRange=true,sameSpace=true,front=true,los=true,
        light=.3,controlled=false,noisy=false,pulses={},events={},paths={},logs={},
        packages={},starts={},helperCalls={},observerCombatCalls=0,groupChecks=0,duels={}}
    f.balance=clone(shipped)
    -- This fixture exercises perception/Combat ownership, not native Hello.
    f.balance.stealthPrototype.nativeGreeting.enabled=false
    local cell={id='small-animal-test',isExterior=true}
    function cell:isInSameSpace(a)return f.sameSpace and a.cell==self end
    local types={Actor={},NPC={},Creature={},Player={}}
    local function actor(id,rid,kind,position)
        local a={id=id,recordId=rid,kind=kind,type=types[kind],cell=cell,position=position or vec(0,0),
            enabled=true,rotation=rot(0),controls={},aiEnabled=true,ATTACK_TYPE={NoAttack=0}}
        a.object=a
        function a:isValid()return not self.invalid end
        function a:enableAI(value)self.aiEnabled=value end
        function a:sendEvent(event,data)f.events[#f.events+1]={event=event,data=data,actor=self}end
        return a
    end
    local self=actor('observer',recordId,actorKind or 'Creature')
    local player=actor('player','player','Player',vec(0,distance or 500))
    function player:sendEvent(event,data)
        if event=='Requiem_PredatorAttackContact' then
            f.contacts=f.contacts or {};f.contacts[#f.contacts+1]=data;return
        end
        assert(event=='Requiem_ThreatPulse');f.pulses[#f.pulses+1]=data
    end
    f.actor,f.player=self,player
    f.npc=actor('npc-attacker','test_npc','NPC',vec(100,0))
    for _,kind in ipairs({'Creature','NPC','Player'}) do
        types[kind].objectIsInstance=function(a)return a and a.kind==kind end
        types[kind].record=function(a)return {name=a.recordId}end
    end
    types.Actor.isDead=function(a)return a.dead==true end
    types.Actor.canMove=function(a)return not a.dead and not a.immobile end
    types.Actor.isSwimming=function(a)return a.swimming==true end
    types.Actor.isInActorsProcessingRange=function()return f.inRange end
    types.Actor.getPathfindingAgentBounds=function()return {halfExtents=vec(8,8,12)}end
    types.Actor.activeEffects=function()return {getEffect=function()return nil end}end
    f.infected=true;f.fight={base=0,modified=0}
    types.Actor.spells=function()return f.infected and {{type='blight'}} or {}end
    types.Actor.stats={ai={fight=function()return f.fight end,
        hello=function()return {base=0,modifier=0,modified=0}end},
        dynamic={health=function()return {base=25,current=25,modified=25}end,
            fatigue=function()return {base=100,current=100,modified=100}end}}
    local function targets(kind)
        local out={};for _,package in ipairs(f.packages) do
            if package.type==kind then out[#out+1]=package.target end
        end;return out
    end
    local AI={getActivePackage=function()return f.packages[1]end,
        forEachPackage=function(callback)for _,package in ipairs(f.packages) do callback(package) end end,
        getTargets=targets,isFleeing=function()return false end,
        startPackage=function(package)
            f.starts[#f.starts+1]=package;table.insert(f.packages,1,package)
            if f.addNativeReturn then table.insert(f.packages,2,{type='Unknown'}) end
        end,
        filterPackages=function(keep)
            local out={};for _,package in ipairs(f.packages) do
                if keep(package) then out[#out+1]=package end
            end;f.packages=out
        end}
    AI.removePackages=function(kind)AI.filterPackages(function(p)return p.type~=kind end)end
    local hit
    local I={AI=AI,Combat={addOnHitHandler=function(callback)hit=callback end},
        RequiemIllusionControl={isControlled=function()return f.controlled end,
            isCalmed=function()return f.controlled end}}
    if recordId:find('kwama ',1,true)==1 or recordId=='shalk' or recordId=='alit' or recordId=='kagouti' or recordId=='guar' or recordId=='guar_feral' or recordId=='guar_pack' then
        f.keys,f.plays,f.playing={},{},{}
        I.AnimationController={
            addTextKeyHandler=function(_,fn)f.keys[#f.keys+1]=fn end,
            addAnimationEndedHandler=function()end,
            addPlayBlendedAnimationHandler=function(fn)f.plays[#f.plays+1]=fn end}
        types.Actor.getEquipment=function()return nil end
        types.Actor.EQUIPMENT_SLOT={CarriedRight=1}
        function self:getBoundingBox()return {center=vec(0,0,20),halfSize=vec(20,20,20)}end
    end
    f.interfaces=I
    local nearby={players={player},actors={self,player,f.npc},
        NAVIGATOR_FLAGS={Walk=1,Swim=2,OpenDoor=4,UsePathgrid=8},FIND_PATH_STATUS={Success=1},
        COLLISION_TYPE={World=1,HeightMap=2,Door=4},
        findPath=function(from,to)
            f.paths[#f.paths+1]={from=from,to=to};return 1,{from,to}
        end,
        castRay=function(from,to,options)
            if options and options.collisionType then return {hit=true,hitPos=vec(from.x,from.y,0)} end
            if f.contact and options and options.ignore==self then
                return {hit=true,hitObject=player,hitPos=vec(0,player.position.y-20,from.z)}
            elseif f.contact and options and options.ignore==player then
                return {hit=true,hitObject=self,hitPos=vec(0,self.position.y+20,from.z)}
            end
            return {hit=false}
        end}
    package.loaded['openmw.core']={magic={SPELL_TYPE={Disease='disease',Blight='blight'}},getSimulationTime=function()return f.now end,
        getGMST=function(id)assert(id=='iGreetDistanceMultiplier');return 10 end,
        isWorldPaused=function()return f.paused end,
        sendGlobalEvent=function(event,data)f.events[#f.events+1]={event=event,data=data}end}
    package.loaded['openmw.self']=self
    package.loaded['openmw.types']=types
    package.loaded['openmw.nearby']=nearby
    package.loaded['openmw.util']={vector3=vec}
    package.loaded['openmw.interfaces']=I
    package.loaded['openmw.storage']={globalSection=function(name)
        assert(name=='RequiemQuestDuels')
        return {getCopy=function(_,key)return clone(f.duels[key])end}
    end}
    package.loaded['openmw.animation']={isPlaying=function(_,group)return f.playing and f.playing[group] or false end}
    package.loaded['scripts.Requiem.balance_config']=f.balance
    package.loaded['scripts.Requiem.quest_duel_rules']=nil
    package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,
        print=function(message)f.logs[#f.logs+1]=message end}
    package.loaded['scripts.Requiem.stealth_noise']={movementRate=function(h,p,m,e,o)return h*p*m*e*o end}
    local helper=dofile('scripts/Requiem/small_animal_behavior.lua')
    package.loaded['scripts.Requiem.small_animal_behavior']={new=function(...)
        f.constructed=(f.constructed or 0)+1
        f.helperProfile=select(8,...)
        local controller=helper.new(...)
        assert(controller,'approved small-animal helper must instantiate')
        f.helper=controller
        -- Spy on the actual helper, retaining its real responses/AI/navigation.
        for _,method in ipairs({'observe','provoke','release','recover','save','update'}) do
            local original=assert(controller[method],method)
            controller[method]=function(...)
                f.helperCalls[#f.helperCalls+1]={method=method,args={...}}
                return original(...)
            end
        end
        return controller
    end}
    local observer=dofile('scripts/Requiem/stealth_observer.lua')
    f.observer=observer
    local update=upvalue(observer.engineHandlers.onUpdate,'updateObserver')
    local deps=upvalue(update,'UPDATE')
    f.observerDeps=deps
    f.genericCombat=deps.startRequiemCombat
    deps.findPlayer=function()return player end
    deps.sameSpace=function()return f.sameSpace end
    deps.distanceTo=function()return (player.position-self.position):length()end
    deps.playerFovFactor=function()return f.front,f.front and 1.7 or 0 end
    deps.hasLineOfSight=function()return f.los end
    deps.playerLightingVisibilityFactor=function()return f.light end
    deps.movementNoiseProfile=function()return {visualMove=0,mode=f.noisy and 'walk' or 'still',
        modeMultiplier=f.noisy and 1 or 0,speed=f.noisy and 200 or 0}end
    deps.playerNoiseProfile=function()return {baseMultiplier=1}end
    deps.soundOcclusionFactor=function()return 1,false end
    deps.combatTargetsPlayer=function()
        for _,target in ipairs(targets('Combat')) do if target==player then return true end end
        return false
    end
    deps.startRequiemCombat=function()f.observerCombatCalls=f.observerCombatCalls+1;return true end
    deps.applyPendingGroupAlert=function()f.groupChecks=f.groupChecks+1 end
    for _,name in ipairs({'syncThreatStance','maybeBroadcastGroupAlert','syncDebugFixtureLock',
        'snapshotPlayerPosition','logState'}) do deps[name]=function()end end
    function f.profile(invisible,sneaking)
        observer.eventHandlers.RequiemPlayerStealthProfileSnapshot({version=1,
            invisibilityActive=invisible==true,sneaking=sneaking==true,sneakMastery=true,
            visualDetectionMultiplier=1})
    end
    function f.step(count,dt)
        for _=1,count or 1 do
            local elapsed=dt or f.balance.stealthPrototype.pollSeconds
            f.now=f.now+elapsed;observer.engineHandlers.onUpdate(elapsed)
        end
    end
    function f.combatTarget()
        local all=targets('Combat');return all[1]
    end
    function f.hit(attacker,successful)
        assert(hit,'actual onHit observer hook missing')
        hit({attacker=attacker,successful=successful})
    end
    observer.engineHandlers.onInit()
    return f
end

-- Real perception -> native contact -> recovery bridge. A manoeuvre can finish
-- through its own FOV loss, but never through walls, invisibility or Calm.
for _,id in ipairs({'alit','kagouti'}) do
 for _,loss in ipairs({'los','invisible','calm','package','load'}) do
    local f=fixture(id,80)
    f.profile()
    f.packages={{type='Combat',target=f.player}}
    f.step(3)
    f.playing.attack1=true
    f.observer.interface.beginNativeRecovery('attack1',f.player,true,2)
    f.step(1,.01)
    assert(not f.actor.aiEnabled,id..' observer did not admit recovery')
    if loss=='los' then f.los=false
    elseif loss=='invisible' then f.profile(true)
    elseif loss=='calm' then f.controlled=true
    elseif loss=='package' then f.packages={{type='Follow',target=f.player}}
    elseif loss=='load' then f.observer.engineHandlers.onLoad(f.observer.engineHandlers.onSave()) end
    f.step(2)
    assert(f.actor.aiEnabled,id..' '..loss..' retained AI pause')
 end
end

-- The real territorial response hands admitted combat back to the same native
-- contact owner. Awareness must not leave AI disabled or create two executors.
local shalk=fixture('shalk',500)
shalk.profile();shalk.step(20)
assert(shalk.helper.state().mode=='aware' and not shalk.combatTarget() and #shalk.starts==0)
assert(shalk.helper.isOwned() and not shalk.actor.aiEnabled)
assert(#shalk.keys==1 and #shalk.plays==1,'ordinary Shalk created duplicate contact owners')
shalk.player.position=vec(0,300);shalk.step(2)
assert(shalk.combatTarget()==shalk.player and shalk.actor.aiEnabled and not shalk.helper.isOwned(),
    'close confirmed target must restore native movement/attack selection')
shalk.contact=true
local opts={};shalk.observer.interface.admitNativeAttack('attack1',opts)
assert(opts.skip,'territorial response lost native bite admission')
shalk.player.position=vec(0,64)
opts={};assert(shalk.observer.interface.admitNativeAttack('attack1',opts) and not opts.skip)
shalk.plays[1]('attack1',opts);shalk.playing.attack1=true
shalk.keys[1]('attack1','hit');shalk.keys[1]('attack1','hit')
assert(#shalk.contacts==1 and shalk.contacts[1].surfaceGap==24)
opts={};shalk.observer.interface.admitNativeAttack('attack1',opts);shalk.plays[1]('attack1',opts)
shalk.player.position=vec(0,73);shalk.keys[1]('attack1','hit')
assert(#shalk.contacts==1,'retreat beyond32 still hit')
shalk.playing={};shalk.contact=false
shalk.player.position=vec(0,1001);shalk.step(2)
assert(not shalk.combatTarget() and shalk.actor.aiEnabled and not shalk.helper.isOwned())
shalk.player.position=vec(0,300);shalk.step(2);assert(shalk.combatTarget())
shalk.los=false;shalk.step(25,.1)
assert(not shalk.combatTarget() and not shalk.helper.isOwned(),'lost evidence retained native hidden pursuit')
shalk.los=true;shalk.step(2);assert(shalk.combatTarget())
local shalkSaved=shalk.observer.engineHandlers.onSave()
assert(shalkSaved.smallAnimal and not shalkSaved.nativeContact,'contact state must have one save owner')
shalk.observer.engineHandlers.onLoad(shalkSaved)
assert(not shalk.combatTarget() and shalk.actor.aiEnabled)
shalk.profile();shalk.step(2);assert(shalk.combatTarget())
shalk.controlled=true;shalk.step()
assert(not shalk.combatTarget() and shalk.actor.aiEnabled)
shalk=fixture('shalk',500);shalk.profile();shalk.step(2)
shalk.addNativeReturn=true;shalk.hit(shalk.player)
assert(shalk.combatTarget()==shalk.player,'native retaliation must register its return before native onHit')
shalk.player.position=vec(0,300);shalk.step(2)
assert(shalk.combatTarget()==shalk.player and shalk.actor.aiEnabled,
    'own native return package cancelled the retaliating bite owner')
shalk.player.position=vec(0,1200);shalk.step(2)
assert(not shalk.combatTarget(),'retaliation bypassed the finite leash')

local healthy=fixture('rat',300)
assert(healthy.constructed==1)
healthy.step(2)
assert(not healthy.helper.isOwned() and #healthy.starts==0,'response awaits current stealth profile')
healthy.profile();healthy.step(2)
assert(healthy.helper.isOwned() and not healthy.actor.aiEnabled and #healthy.paths>0,
    'actual exposed-target perception starts the real healthy-rat escape')
assert(not healthy.combatTarget() and healthy.observerCombatCalls==0)
assert(healthy.groupChecks==0,'small animals must not inherit humanoid group escalation')
assert(#healthy.pulses>0 and healthy.pulses[#healthy.pulses].hostileCandidate==false,
    'healthy rats remain nonhostile even while fleeing')
local nativeWander={type='Wander',duration=60}
healthy.packages={nativeWander,{type='Combat',target=healthy.npc}}
healthy.hit(healthy.npc);healthy.step()
assert(not healthy.combatTarget() and healthy.observerCombatCalls==0,'provoked healthy rats never retaliate')
assert(#healthy.packages==1 and healthy.packages[1]==nativeWander,
    'healthy response retires native retaliation while preserving authored noncombat work')
local lastProvoke
for _,call in ipairs(healthy.helperCalls) do if call.method=='provoke' then lastProvoke=call end end
assert(lastProvoke and lastProvoke.args[1]==healthy.npc and lastProvoke.args[2]~=healthy.npc.position,
    'NPC hit provocation supplies a copied contact position to the actual helper')
assert(healthy.helper.state().target==healthy.npc,'fresh NPC hit retains its own threat episode')
local callsBefore=#healthy.helperCalls
healthy.profile(true)
for index=callsBefore+1,#healthy.helperCalls do
    local call=healthy.helperCalls[index]
    assert(not (call.method=='release' and call.args[1]=='invisibility'),
        'player invisibility cannot cancel an NPC-provoked episode')
end
assert(healthy.helper.state().target==healthy.npc,'NPC threat survives unrelated player invisibility')
healthy.profile(false)
callsBefore=#healthy.helperCalls
local trap=setmetatable({id='trap',kind='Static',isValid=function()return true end},
    {__index=function(_,key)if key=='position' then error('static trap must not become an actor threat')end end})
healthy.hit(trap)
assert(#healthy.helperCalls==callsBefore,'static trap hits are outside actor provocation')

local immobile=fixture('rat',300)
immobile.actor.immobile=true
immobile.packages={{type='Combat',target=immobile.npc}}
immobile.hit(immobile.npc);immobile.step()
assert(not immobile.combatTarget() and not immobile.helper.isOwned() and immobile.actor.aiEnabled,
    'unable-to-move healthy rat still withdraws native retaliation without freezing AI')

local forager=fixture('kwama forager',600)
forager.profile();forager.step(2)
assert(not forager.combatTarget() and #forager.starts==0,'confirmed distant target does not trigger forager attack')
forager.player.position=vec(0,250);forager.step(2)
assert(forager.combatTarget()==forager.player,'forager starts native combat inside its near zone')
assert(forager.observerCombatCalls==0,'small-animal response does not call generic warning combat')
forager.player.position=vec(0,1200);forager.step(2)
assert(not forager.combatTarget(),'short pursuit ends at the configured disengage distance')

-- Screenshot071: ordinary footsteps behind both Foragers were heard, but the
-- former aware branch never turned. Exercise the real noise formula/threshold
-- and the real runner's stationary turn, then an actual visual reacquisition.
for _,entry in ipairs({{'kwama forager',231},{'kwama forager blighted',364}}) do
    local rear=fixture(entry[1],entry[2])
    rear.player.position=vec(0,-entry[2]);rear.front=false;rear.noisy=true
    rear.profile(false,false);rear.step(10,.1)
    assert(rear.helper.state().mode=='aware' and rear.helper.isOwned(),entry[1])
    assert(not rear.actor.aiEnabled and rear.actor.controls.yawChange>0,
        'qualified rear footsteps must turn the actual Forager toward the copied sound')
    assert(rear.actor.controls.yawChange<=math.rad(rear.balance.creatures.smallAnimals.navigation.runTurnDegreesPerSecond)*.1,
        'hearing turn must retain the configured angular speed limit')
    assert(rear.actor.controls.movement==0 and rear.actor.controls.sideMovement==0
        and rear.actor.controls.use==rear.actor.ATTACK_TYPE.NoAttack,
        'hearing attention turns without movement or synthetic attacks')
    assert(#rear.paths==0 and #rear.starts==0 and not rear.combatTarget(),
        'hearing alone must not grant visual confirmation or start native Combat')
    local pulse=rear.pulses[#rear.pulses]
    assert(pulse.noiseRate>0 and pulse.heardY==-entry[2] and not pulse.visualContact,
        'real observer must publish the sound sample without inventing rear sight')
    rear.noisy=false;rear.player.position=vec(-200,0);rear.step(1,.1)
    assert(rear.actor.controls.yawChange>0,
        'quiet hidden movement must not replace the copied sound with live target coordinates')
    rear.front=true;rear.player.position=vec(0,entry[2]);rear.step(2,.1)
    assert(rear.combatTarget()==rear.player and rear.helper.isOwned() and not rear.actor.aiEnabled,
        'fresh nearby sight must admit Combat while retaining the controlled bite lease')
end
local quietRear=fixture('kwama forager',231)
quietRear.front=false;quietRear.player.position=vec(0,-231);quietRear.profile()
quietRear.step(15,.1)
assert(not quietRear.helper.isOwned() and quietRear.actor.aiEnabled and #quietRear.starts==0,
    'a quiet hidden rear player must not trigger hearing attention')

local diseased=fixture('rat_diseased',500)
diseased.profile();diseased.step(2)
assert(diseased.combatTarget()==diseased.player,'infected rat retains its aggressive response')
assert(diseased.pulses[#diseased.pulses].hostileCandidate==true)
diseased.profile(true);diseased.step(2)
assert(not diseased.combatTarget() and not diseased.helper.isOwned(),'invisibility withdraws stale tracking/combat')

healthy=fixture('rat',300);healthy.profile();healthy.step(2)
assert(healthy.helper.isOwned())
healthy.controlled=true;healthy.step()
assert(not healthy.helper.isOwned() and healthy.actor.aiEnabled and healthy.actor.controls.movement==0,
    'Calm/mental control immediately releases real escape controls')
healthy.controlled=false;healthy.profile();healthy.step(2)
assert(healthy.helper.isOwned())
local saved=healthy.observer.engineHandlers.onSave()
assert(saved.smallAnimal,'existing observer owns the helper current-save snapshot')
healthy.observer.engineHandlers.onLoad(saved)
assert(not healthy.helper.isOwned() and healthy.actor.aiEnabled,'load recovers disabled AI without resuming stale navigation')
healthy.step(2)
assert(not healthy.helper.isOwned(),'load awaits a fresh stealth profile')
healthy.profile();healthy.step(2);assert(healthy.helper.isOwned())
healthy.observer.engineHandlers.onInactive()
assert(not healthy.helper.isOwned() and healthy.actor.aiEnabled,'inactive releases owned controls')
healthy.step(2);assert(not healthy.helper.isOwned(),'reactivation cannot reuse expired visual confirmation')
healthy.profile();healthy.step(2);assert(healthy.helper.isOwned())
healthy.inRange=false;healthy.step()
assert(not healthy.helper.isOwned() and healthy.actor.aiEnabled,'processing-range exit releases owned controls')

for _,id in ipairs({'kwama worker','kwama worker entrance'})do
    local f=fixture(id,100);f.profile();f.step(20,.2)
    assert(not f.combatTarget() and #f.starts==0,id..': unprovoked healthy worker attacked')
    assert(f.actor.aiEnabled and not f.helper.isOwned(),id..': worker did not resume routine')
    f.hit(f.player);f.step(2);assert(f.combatTarget()==f.player,id..': worker failed to retaliate')
end
for _,id in ipairs({'kwama worker diseased','kwama worker blighted'})do
    local f=fixture(id,700);f.profile();f.step(2)
    assert(f.combatTarget()==f.player,id..': infected worker waited for provocation')
    f.infected=false;f.fight.base=50;f.step(10,.1)
    assert(not f.combatTarget() and f.fight.base==0,id..': queen cure did not pacify the existing worker')
end
for _,id in ipairs({'kwama warrior','kwama warrior blighted','kwama warrior shurdan'})do
    local f=fixture(id,600);f.profile();f.step(2)
    assert(not f.combatTarget(),id..': warning distance immediately attacked')
    f.player.position=vec(0,300);f.step(2);assert(f.combatTarget()==f.player)
    f.actor.position=vec(0,3000);f.player.position=vec(0,3800);f.step(2)
    assert(f.combatTarget()==f.player,id..': pursued target escaped an anchor leash')
end
local queen=fixture('kwama queen_gnisis',100);queen.profile();queen.step(2)
assert(queen.helper.isOwned() and not queen.actor.aiEnabled and queen.actor.controls.yawChange==0)
queen.hit(queen.player);queen.step(2)
assert(not queen.combatTarget() and #queen.starts==0 and #queen.paths==0)

local unrelated=fixture('dreugh',300)
assert(not unrelated.constructed,'unreviewed species must not instantiate the new helper')
unrelated.profile();unrelated.step(2)
assert(#unrelated.starts==0 and unrelated.actor.aiEnabled and unrelated.groupChecks>0,
    'unrelated neutral creature retains the original observer branch')

-- Exact source/actor-kind admission and initialization/loading. In particular,
-- quest rats with their own high native speed and ownership must stay outside.
local exact={guar='peacefulGuar',guar_feral='timidGuar',guar_pack='domesticGuar',rat='healthyRat',rat_cave_fgrh='healthyRat',rat_cave_fgt='healthyRat',
    rat_cave_hhte1='healthyRat',rat_diseased='diseasedRat',rat_plague='diseasedRat',
    rat_plague_hall1='diseasedRat',rat_plague_hall1a='diseasedRat',
    rat_blighted='blightedRat',rat_cave_hhte2='blightedRat',
    ['kwama forager']='forager',['kwama forager_tb']='forager',
    ['kwama forager blighted']='blightedForager',shalk='shalkTerritorial',
    ['kwama worker']='kwamaWorker',['kwama worker entrance']='kwamaWorker',
    ['kwama worker diseased']='infectedKwamaWorker',['kwama worker blighted']='infectedKwamaWorker',
    ['kwama warrior']='kwamaWarrior',['kwama warrior blighted']='kwamaWarrior',['kwama warrior shurdan']='kwamaWarrior'}
for id,source in pairs(shipped.creatures.animalBalance.sourceProfiles)do
    if source.family=='kwamaQueen' then exact[id]='kwamaQueen' end
end
local count=0
for rid,profileName in pairs(exact) do
    local f=fixture(rid,400)
    assert(f.constructed==1 and f.helperProfile==f.balance.creatures.smallAnimals.profiles[profileName],rid)
    f.observer.engineHandlers.onLoad()
    f.step(2)
    assert((profileName=='kwamaQueen' and f.helper.isOwned() and not f.actor.aiEnabled
        or profileName~='kwamaQueen' and not f.helper.isOwned() and f.actor.aiEnabled)
        and #f.starts==0 and #f.paths==0,
        rid..': init/load needs fresh observation rather than granting hostility or movement')
    assert(not f.observer.interface.getAwarenessSnapshot().playerProfileReady)
    count=count+1
end
assert(count==44)
for _,rid in ipairs({'guar_white_unique','guar_rollie_unique','guar_pack_tarvyn_unique','guar_llovyn_unique','rat_pack_rerlas','rat_rerlas','rat_telvanni_unique','rat_telvanni_unique_2',
    'scrib','scrib diseased','scrib blighted','mudcrab','mudcrab-diseased','mudcrab_hrmudcrabnest',
    'scrib_rerlas','scrib_vaba-amus','mudcrab_unique','dead_mudcrab','kwama worker_modded','kwama queen_modded','dead rat','rat_plague_hall2',
    'shalk_diseased','shalk_blighted','shalk_diseased_hram','rat_extra','ab_rat','t_mw_fau_rat_01'}) do
    local f=fixture(rid,400)
    assert(not f.constructed,rid..': no substring/tag fallback into small-animal behavior')
    f.observer.engineHandlers.onLoad()
    assert(f.actor.aiEnabled and #f.starts==0 and #f.paths==0,rid)
end
assert(not fixture('rat',400,'NPC').constructed,'NPC identity alone does not grant a creature response')
assert(fixture('RAT',400).constructed==1,'native record identity lookup remains case-normalized')

-- Real generic NPC retaliation must yield to the shared duel pair authority.
-- Reproduce the live 0.2s start/remove loop with the actual observer callback,
-- native Combat start and the published active/ceasefire data, not a gate stub.
for _,phase in ipairs({'preparing','active','ending','ceasefire'}) do
    local f=fixture('garding',300,'NPC')
    f.observerDeps.startRequiemCombat=f.genericCombat
    f.profile();f.step()
    -- A provocation recorded before enrollment must not outlive the bout.
    f.hit(f.player)
    local pair={profileId='garding',token='garding:observer-test',status=phase,
        playerId=f.player.id,opponentId=f.actor.id}
    f.duels[phase=='ceasefire' and 'ceasefire' or 'active']=pair
    local wander={type='Wander',distance=64};f.packages={wander}
    f.step(2)
    assert(#f.starts==0,'managed '..phase..' cannot start ordinary retaliation from a stale hit')
    assert(f.genericCombat(f.player,'player-attack')==false,
        'direct Combat entry must defer to the exact duel pair in '..phase)
    f.hit(f.player,false);f.hit(f.player,true)
    if phase=='active' then
        f.packages={wander,{type='Combat',target=f.player}}
        f.step();assert(#f.starts==0,'native duel Combat is observed without a duplicate package')
    end
    f.duels.active=nil;f.duels.ceasefire=pair;f.packages={wander}
    f.step(30)
    assert(#f.starts==0 and #f.packages==1 and f.packages[1]==wander,
        'settled ceasefire must not repeatedly restart Combat or displace native Wander')
    local saved=f.observer.engineHandlers.onSave()
    f.observer.engineHandlers.onLoad(saved);f.profile();f.step(3)
    assert(#f.starts==0,'current load retains the published ceasefire authority')
    -- Authority expires with the shared pair; a fresh ordinary assault works.
    f.duels.ceasefire=nil;f.hit(f.player);f.step()
    assert(#f.starts==1 and f.combatTarget()==f.player,
        'ordinary retaliation must resume after pair authority is released')
end
do
    local f=fixture('garding',300,'NPC')
    f.observerDeps.startRequiemCombat=f.genericCombat
    f.profile()
    f.duels.ceasefire={profileId='garding',token='other-instance',playerId=f.player.id,
        opponentId='different-garding-reference'}
    f.hit(f.player);f.step()
    assert(#f.starts==1,'matching recordId cannot extend a different reference pair ceasefire')
end

print=report
report('PASS: real observer/helper perception gates, rear Forager hearing and visual Combat, healthy escape, Kwama variants/pursuit/queen, NPC provocation, invisibility, Calm, current save/inactive/range cleanup and exact 44-source scope')

for _,id in ipairs({'guar','guar_feral','guar_pack'}) do
 local f=fixture(id,400)
 f.step(8)
 assert(#f.plays==1,'Guar has no unique native attack veto')
 for _,group in ipairs({'attack1','attack2','attack3','swimattack1','swimattack2','swimattack3'}) do
  local options={startKey='start',stopKey='stop'}
  assert(f.plays[1](group,options)==false and options.skip==true,'Guar admitted native attack')
 end
 local options={};f.plays[1]('idle',options);assert(options.skip==nil)
 assert(not f.combatTarget())
end
report('PASS: all three peaceful Guar sources veto native land/swim attacks and preserve idle')

for id,source in pairs(shipped.creatures.animalBalance.sourceProfiles)do
 if source.family=='kwamaQueen' then
  local f=fixture(id,100);f.profile();f.step(2)
  assert(#f.plays==1 and f.helper.isOwned() and f.actor.controls.yawChange==0,id)
  for _,group in ipairs({'attack1','attack2','attack3','swimattack1','swimattack2','swimattack3'})do
   local options={startKey='start',stopKey='stop'}
   assert(f.plays[1](group,options)==false and options.skip,id..': queen admitted native retaliation')
  end
  local idle={};f.plays[1]('idle',idle);assert(not idle.skip,id..': queen lost its idle')
 end
end
report('PASS: all20 mine-queen sources hold without facing, veto native attacks and preserve idle')

-- Ordinary and pack Guars watch a fast close approach without locomotion.
for _,id in ipairs({'guar','guar_pack'}) do
 local f=fixture(id,400);f.profile();f.step(3)
 f.player.position=vec(100,50);f.step(2)
 assert(f.helper.state().mode=='aware' and #f.paths==0 and #f.starts==0,
  id..' fled an unprovoked close approach')
 assert(f.actor.controls.movement==0 and f.actor.controls.run==false)
 f.hit(f.player);f.step(2)
 assert(f.helper.state().mode=='flee' and not f.combatTarget(),id..' lost hit escape')
end
report('PASS: ordinary/pack Guars watch close approach, flee hits, never fight')
