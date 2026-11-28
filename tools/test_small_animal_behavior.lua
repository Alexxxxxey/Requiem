-- Actual finite response helper + shared navigator. No target coordinates can
-- be read by production code; points are explicit perception/hit evidence.
local balance=require('scripts.Requiem.balance_config')
local helper=require('scripts.Requiem.small_animal_behavior')
local function clone(t)
    if type(t)~='table' then return t end
    local out={};for k,v in pairs(t) do out[k]=clone(v) end;return out
end
local vector={};vector.__index=vector
local function v(x,y,z) return setmetatable({x=x,y=y,z=z or 0},vector) end
function vector.__add(a,b) return v(a.x+b.x,a.y+b.y,a.z+b.z) end
function vector.__sub(a,b) return v(a.x-b.x,a.y-b.y,a.z-b.z) end
function vector.__mul(a,b) if type(a)=='number' then return b*a end;return v(a.x*b,a.y*b,a.z*b) end
function vector:length() return math.sqrt(self.x*self.x+self.y*self.y+self.z*self.z) end
local rotation={};rotation.__index=rotation
local function rot(yaw) return setmetatable({yaw=yaw},rotation) end
function rotation:inverse() return rot(-self.yaw) end
function rotation.__mul(a,b)
    return v(math.cos(a.yaw)*b.x-math.sin(a.yaw)*b.y,math.sin(a.yaw)*b.x+math.cos(a.yaw)*b.y,b.z)
end
local function near(a,b) assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b)) end
local function scenario(key)
    local s={now=0,owner=false,packages={{type='Wander',quest='original'}},paths={},logs={},starts={},filtered={}}
    s.cfg=clone(balance.creatures.smallAnimals);s.profile=s.cfg.profiles[key or 'healthyRat']
    s.cell={id='test',isExterior=false}
    function s.cell:isInSameSpace(actor) return actor.cell==self end
    s.a={recordId='rat',id='rat-instance',cell=s.cell,position=v(0,0),rotation=rot(0),controls={},
        ATTACK_TYPE={NoAttack=0},ai=true,enabled=true}
    s.a.object=s.a
    function s.a:isValid() return not self.invalid end
    function s.a:enableAI(value)
        if value and s.failRestore then error('restore fixture failure') end
        self.ai=value
    end
    local function target(id)
        return setmetatable({id=id,cell=s.cell,isValid=function(a) return not a.invalid end},
            {__index=function(_,field)
                if field=='position' or field=='rotation' or field=='controls' then error('hidden target '..field) end
            end})
    end
    s.target=target('player');s.npc=target('npc')
    local AI={}
    function AI.forEachPackage(callback) for _,package in ipairs(s.packages) do callback(package) end end
    function AI.filterPackages(callback)
        local keep={}
        for _,package in ipairs(s.packages) do
            if callback(package) then keep[#keep+1]=package else s.filtered[#s.filtered+1]=package end
        end
        s.packages=keep
    end
    function AI.getActivePackage() return s.packages[1] end
    function AI.startPackage(package)
        assert(package.type=='Combat' and package.cancelOther==false)
        local needsReturn=s.nativeInternalReturn and s.packages[1] and s.packages[1].type=='Wander'
        s.starts[#s.starts+1]=package;table.insert(s.packages,1,package)
        if needsReturn then
            s.returnPackage={type='Unknown'}
            table.insert(s.packages,2,s.returnPackage)
        end
    end
    s.infected=true;s.fight={base=90}
    local Actor={spells=function()return s.infected and {{type='blight'}} or {}end,
        stats={ai={fight=function()return s.fight end}},
        isDead=function(a) return a.dead==true end,canMove=function(a) return not a.immobile and not a.dead end,
        isSwimming=function(a) return a.swimming==true end,
        getPathfindingAgentBounds=function() return {halfExtents=v(5,5,10)} end}
    s.I={AI=AI,RequiemIllusionControl={isControlled=function() return s.controlled==true end,
        isCalmed=function() return s.calmed==true end,isFeared=function() return s.feared==true end}}
    s.nearby={NAVIGATOR_FLAGS={Walk=1,UsePathgrid=8},FIND_PATH_STATUS={Success=1,PartialPath=2},
        findPath=function(from,to)
            s.paths[#s.paths+1]={from=v(from.x,from.y,from.z),to=v(to.x,to.y,to.z),time=s.now}
            if s.pathFailure then return 3,{} end
            if s.partialEndpoint then return 2,{from,s.partialEndpoint} end
            return 1,{from,to}
        end,
        castRay=function() return {hit=s.blocked==true} end}
    local core={getSimulationTime=function() return s.now end,magic={SPELL_TYPE={Disease='disease',Blight='blight'}}}
    function s.install(saved)
        s.action=helper.new(s.a,s.nearby,{Actor=Actor,Player={objectIsInstance=function(a) return a==s.target end}},{vector3=v},s.I,core,s.cfg,s.profile,
            function() return s.owner end,function(message) s.logs[#s.logs+1]=message end)
        if saved then s.action.recover(saved) end
    end
    function s.sample(point,visual,confirmed,heard,who)
        return {target=who or s.target,point=point or v(0,100),visualContact=visual~=false,
            confirmed=confirmed~=false,heard=heard==true}
    end
    function s.tick(dt,sample)
        s.now=s.now+dt
        if sample~=nil then s.action.observe(sample,dt) end
        s.action.update(dt)
        return s.action.state()
    end
    function s.combat(who)
        for _,p in ipairs(s.packages) do if p.type=='Combat' and p.target==who then return true end end
        return false
    end
    function s.nativeCombat(who) table.insert(s.packages,1,{type='Combat',target=who}) end
    function s.count(fragment)
        local n=0;for _,message in ipairs(s.logs) do if message:find(fragment,1,true) then n=n+1 end end;return n
    end
    s.install();return s
end

-- Healthy animals need confirmed sight or qualified hearing. They never start
-- Combat, including after a real player/NPC hit or native retaliation.
-- Kwama workers distinguish provocation from ordinary close observation.
local s=scenario('kwamaWorker')
for _=1,30 do s.tick(.1,s.sample(v(0,80)))end
assert(s.action.state().mode=='aware' and not s.combat(s.target) and #s.starts==0)
assert(s.a.ai and not s.action.isOwned(),'peaceful worker must return to its authored routine')
assert(s.action.provoke(s.target,v(0,80)))
s.tick(.1,s.sample(v(0,80)));assert(s.combat(s.target))
s=scenario('infectedKwamaWorker');s.tick(.1,s.sample(v(0,700)))
assert(s.combat(s.target),'infected worker must not wait for a hit or close intrusion')
assert(s.fight.base==0,'native disease script bypassed owned first contact')
-- Native may publish its internal return only after startPackage's Lua frame.
-- It must remain recognized after the initial capture window and a later cure.
s.tick(.1,s.sample(v(0,80))) -- Combat can appear one frame before its return.
table.insert(s.packages,2,{type='Unknown'})
s.tick(.2,s.sample(v(0,80)))
s.infected=false;s.fight.base=50;s.tick(.6,s.sample(v(0,80)))
assert(not s.combat(s.target) and s.fight.base==0,'cured worker kept disease-only aggression')
s.infected=true;s.tick(.6,s.sample(v(0,80)));assert(s.combat(s.target),'reinfection did not restore aggression')
s.action.provoke(s.target,v(0,80));s.infected=false;s.tick(.6,s.sample(v(0,80)))
assert(s.combat(s.target),'curing disease incorrectly erased real hit provocation')

-- Warrior intrusion starts a persistent pursuit. Fresh sight anywhere in the
-- same space stays admitted; hidden coordinates remain inaccessible.
s=scenario('kwamaWarrior');s.tick(.1,s.sample(v(0,600)))
assert(not s.combat(s.target) and s.action.state().mode=='aware')
s.tick(.1,s.sample(v(0,300)));assert(s.combat(s.target))
s.a.position=v(0,4000);s.tick(.1,s.sample(v(0,7000)))
assert(s.combat(s.target) and s.action.state().mode=='combat','warrior acquired a short distance leash')
local pursuitSave=s.action.save();assert(pursuitSave.pursuitTarget==s.target)
s.install(pursuitSave);s.tick(.1)
assert(not s.combat(s.target) and not s.action.isOwned(),'load must await fresh evidence')
s.tick(.1,s.sample(v(0,7000)));assert(s.combat(s.target),'current load forgot an admitted distant pursuit')
s.tick(.2,s.sample(v(0,7000),false,false,false))
assert(not s.combat(s.target) and s.action.state().mode=='combat','hidden target must use copied evidence only')
s.tick(s.profile.lostSightSeconds+.1)
assert(s.action.state().mode=='idle','lost target must eventually clear without omniscient pursuit')
s=scenario('kwamaWarrior');assert(s.action.provoke(s.npc,v(100,0)))
s.tick(20);assert(s.combat(s.npc),'native NPC combat must not expire with the initial hit witness')
s.packages={{type='Wander'}};s.tick(.1)
assert(s.action.state().mode=='idle','native-ended NPC combat must not be restarted')

-- All queens remain fixed and never face a visitor or retaliate. A missing
-- locomotion group must not prevent the existing runner from holding still.
s=scenario('kwamaQueen');s.a.immobile=true
s.tick(.1,s.sample(v(100,100)))
assert(s.action.state().mode=='stationary' and s.action.isOwned() and not s.a.ai)
assert(s.a.controls.movement==0 and s.a.controls.yawChange==0 and #s.paths==0)
assert(not s.action.provoke(s.target,v(100,100)))
s.nativeCombat(s.target);s.tick(.1);assert(not s.combat(s.target))
local options={};assert(not s.action.admitNativeAttack('attack1',options) and options.skip)
local queenSave=s.action.save();s.install(queenSave)
assert(s.a.ai and not s.action.isOwned());s.tick(.1);assert(s.action.isOwned())
s.a.dead=true;s.tick(.1);assert(s.a.ai and not s.action.isOwned())
print('PASS Kwama: defensive/infected workers, persistent visible pursuit and finite copied-evidence search, current-load reacquisition, native NPC combat end, stationary queen veto/hold/death/load')

s=scenario()
s.tick(.1,s.sample(v(0,100),true,false,false))
assert(s.action.state().mode=='idle' and #s.paths==0 and #s.starts==0)
s.tick(.1,s.sample(v(0,100),false,false,true))
assert(s.action.state().mode=='flee' and s.action.isOwned() and not s.a.ai)
assert(s.a.controls.use==s.a.ATTACK_TYPE.NoAttack and s.a.controls.sideMovement==0)
assert(#s.starts==0 and #s.paths==1)
near((s.paths[1].to-s.a.position):length(),s.profile.escapeDistance)
assert(s.paths[1].to.y<0,'escape must go away from the perceived threat')
s.nativeCombat(s.target);s.tick(.1,s.sample())
assert(not s.combat(s.target) and #s.starts==0)
s.action.release('test');assert(s.a.ai and s.a.controls.use==0 and s.action.state().mode=='idle')
assert(s.action.provoke(s.npc,v(100,0)))
s.nativeCombat(s.npc)
s.tick(.1,s.sample(v(0,100))) -- player must not overwrite the NPC hit episode.
assert(s.action.state().target==s.npc and s.action.state().mode=='flee' and not s.combat(s.npc))
s.action.observe(nil)
assert(s.action.state().target==s.npc,'no-player sample erased an independently witnessed NPC hit')
s.tick(s.profile.lostSightSeconds+.1)
assert(s.action.state().mode=='idle' and s.a.ai and #s.starts==0)

-- A received hit remains legitimate evidence while paralyzed/blocked. Native
-- retaliation may arrive after the locomotion guard already released the flee.
s=scenario();s.a.immobile=true
assert(s.action.provoke(s.npc,v(50,0)))
s.tick(.05)
assert(s.action.state().mode=='idle')
s.nativeCombat(s.npc);s.tick(.05)
assert(not s.combat(s.npc) and #s.starts==0)
-- Preserve a foreign mental-control Combat even if its target matches a prior
-- hit. Only the bounded current provoke marker is consulted after that control.
s.controlled=true;s.nativeCombat(s.npc);s.tick(.05)
assert(s.combat(s.npc) and not s.action.provoke(s.npc,v(50,0)))
s.controlled=false;s.tick(.05);assert(not s.combat(s.npc))
s.action.provoke(s.npc,v(50,0));local pending=s.action.save()
s.install(pending);s.nativeCombat(s.npc);s.tick(.05)
assert(not s.combat(s.npc),'current-load lost the pending exact-target retaliation marker')

-- Player perception is not an NPC perception pipeline. A received NPC hit
-- authorizes bounded native retaliation, preserving actual bite/disease logic.
s=scenario('diseasedRat')
assert(s.action.provoke(s.npc,v(100,0)) and s.combat(s.npc) and #s.starts==1)
s.tick(.1,s.sample(v(0,100),false,false,false))
assert(s.action.state().target==s.npc and s.combat(s.npc) and #s.paths==0)
s.action.observe(nil);s.tick(.1)
assert(s.combat(s.npc),'absence/invisibility of the player cancelled native NPC retaliation')
s.tick(s.profile.lostSightSeconds+.1)
assert(not s.combat(s.npc) and s.action.state().mode=='idle')
-- The player still needs the common confirmed-sight policy after an attack.
s=scenario('diseasedRat')
assert(s.action.provoke(s.target,v(100,0)) and #s.starts==0)
s.tick(.1,s.sample(v(100,0),false,false,false))
assert(not s.combat(s.target) and #s.starts==0)

-- The copied evidence point is immutable, even if the caller reuses its table.
s=scenario();local evidence=v(100,0)
s.action.observe(s.sample(evidence));evidence.x=-1000
s.tick(.1)
assert(s.paths[1].to.x<0)
assert(#s.starts==0)

-- Hearing turns attackers toward the copied cue before vision. They stand
-- rather than walking/attacking blindly, and silence freezes that cue instead
-- of consulting hidden live target coordinates or following an unqualified poll.
for _,profileKey in ipairs({'diseasedRat','blightedRat','forager','blightedForager','shalkTerritorial'}) do
    s=scenario(profileKey)
    local audible=v(120,-180)
    s.action.observe(s.sample(audible,false,false,true))
    audible.x=-1000 -- The caller may reuse/mutate its evidence table.
    s.tick(.1)
    assert(s.action.state().mode=='aware' and s.action.isOwned() and not s.a.ai,profileKey)
    assert(s.a.controls.movement==0 and s.a.controls.sideMovement==0
        and s.a.controls.run==false and s.a.controls.use==s.a.ATTACK_TYPE.NoAttack,profileKey)
    near(s.a.controls.yawChange,math.rad(s.cfg.navigation.runTurnDegreesPerSecond)*.1)
    assert(#s.paths==0 and #s.starts==0,'audible attention must turn without travel or Combat')
    s.tick(.1,s.sample(v(-200,0),false,false,false))
    near(s.a.controls.yawChange,math.rad(s.cfg.navigation.runTurnDegreesPerSecond)*.1)
    assert(s.action.state().mode=='aware' and #s.starts==0)
    s.tick(s.profile.lostSightSeconds+.1)
    assert(s.action.state().mode=='idle' and not s.action.isOwned() and s.a.ai,
        'quiet sound attention did not expire: '..profileKey)
    assert(s.a.controls.movement==0 and s.a.controls.sideMovement==0 and s.a.controls.yawChange==0)
end

-- Hearing does not authorize an attack. Confirmed sight starts a Combat target;
-- unavailable animation APIs in this boundary fixture must retain NoAttack,
-- rather than silently giving native AI its old128-unit biting range.
s=scenario('forager')
s.tick(.1,s.sample(v(120,-180),false,false,true))
assert(s.action.isOwned() and not s.a.ai)
s.tick(.1,s.sample(v(0,250)))
assert(s.action.state().mode=='combat' and s.combat(s.target) and #s.starts==1)
assert(s.action.isOwned() and not s.a.ai and #s.paths==0,
    'missing owned-bite APIs restored native128-unit attacks')
assert(s.a.controls.movement==0 and s.a.controls.sideMovement==0 and s.a.controls.yawChange==0)

-- The ordinary aggressive profile keeps the same close-sight admission and
-- frozen lost-sight pursuit after the new hearing turn.
s=scenario('diseasedRat')
s.tick(.1,s.sample(v(0,100),false,false,true))
assert(s.action.state().mode=='aware' and #s.starts==0)
s.tick(.1,s.sample(v(0,s.profile.attackDistance+1),true,true,false))
assert(s.action.state().mode=='aware' and #s.starts==0)
s.tick(.1,s.sample(v(0,300)))
assert(s.action.state().mode=='combat' and s.combat(s.target) and #s.starts==1)
assert(s.packages[#s.packages].quest=='original')
s.tick(.1,s.sample(v(0,300)))
assert(#s.starts==1,'same target duplicated native Combat packages')
s.tick(.1,s.sample(nil,false,false,false))
assert(not s.combat(s.target) and s.action.isOwned(),'sight loss must replace native hidden tracking with a frozen route')
assert(#s.paths==1)
local memoryGoal=s.paths[1].to
near(memoryGoal.y,300-(s.cfg.pursuitStopDistance or 0))
for _=1,3 do s.tick(.05,s.sample(nil,false,false,false)) end
near(s.paths[#s.paths].to.y,memoryGoal.y)
s.tick(s.profile.lostSightSeconds+.1)
assert(s.action.state().mode=='idle' and not s.combat(s.target) and s.a.ai)

-- The engine/another supported owner can remove a package independently of
-- this helper's marker. A fresh eligible sight must reacquire exactly once.
s=scenario('diseasedRat');s.tick(.1,s.sample())
assert(#s.starts==1)
s.I.AI.filterPackages(function(package) return package.type~='Combat' end)
s.tick(.1,s.sample())
assert(#s.starts==2 and s.combat(s.target))
s.tick(.1,s.sample());assert(#s.starts==2)
local matches=0
for _,package in ipairs(s.packages) do
    if package.type=='Combat' and package.target==s.target then matches=matches+1 end
end
assert(matches==1,'reacquisition duplicated a matching native package')

-- Native-shaped OpenMW start: AiSequence inserts AiInternalTravel (public
-- type Unknown) behind Combat when starting from Wander. Only that new exact
-- package is ours; a preexisting Unknown remains a foreign-command guard.
s=scenario('diseasedRat');s.nativeInternalReturn=true
s.tick(.1,s.sample());assert(s.combat(s.target) and s.returnPackage)
local home=s.returnPackage
s.tick(.1,s.sample())
assert(s.action.state().mode=='combat' and s.combat(s.target) and #s.starts==1,
    'native internal return-home package cancelled our Combat on the next frame')
s.action.release('test-return')
assert(not s.combat(s.target) and s.packages[1]==home and s.packages[2].quest=='original',
    'release deleted the native return-home routine')
s.tick(.1,s.sample())
assert(s.combat(s.target) and #s.starts==2,'retained own internal return blocked a later legitimate episode')
local homeSaved=s.action.save();s.install(homeSaved)
assert(not s.combat(s.target) and s.packages[1]==home)
s.tick(.1,s.sample())
assert(not s.combat(s.target),'load guessed ownership of unserializable Unknown userdata')
s.I.AI.filterPackages(function(package) return package~=home end) -- native return naturally completes
s.tick(.1,s.sample());assert(s.combat(s.target))
s=scenario('diseasedRat');s.nativeInternalReturn=true
local foreignUnknown={type='Unknown'};table.insert(s.packages,1,foreignUnknown)
s.tick(.1,s.sample())
assert(#s.starts==0 and s.packages[1]==foreignUnknown,'preexisting Unknown was commandeered')

-- A native start can be queued by onHit and remain invisible until the end of
-- the frame. A second admission at the same simulation time must not duplicate it.
s=scenario('diseasedRat')
local queued
s.I.AI.startPackage=function(package)
    s.starts[#s.starts+1]=package;queued=package
end
assert(s.action.provoke(s.npc,v(100,0)))
s.action.update(.01)
assert(#s.starts==1,'hit/update queued duplicate native Combat in the same frame')
table.insert(s.packages,1,queued)
s.tick(.1);assert(#s.starts==1 and s.combat(s.npc))

-- Territorial approach thresholds and the fixed episode leash are separate.
for _,key in ipairs({'forager','shalkTerritorial'}) do
 s=scenario(key)
 assert(s.profile.noticeDistance==800 and s.profile.attackDistance==350
     and s.profile.disengageDistance==1000 and s.profile.lostSightSeconds==2)
 s.tick(.1,s.sample(v(0,801)))
 assert(s.action.state().mode=='idle' and #s.starts==0)
 s.tick(.1,s.sample(v(0,800)))
 assert(s.action.state().mode=='aware' and #s.starts==0)
 s.tick(.1,s.sample(v(0,351)))
 assert(s.action.state().mode=='aware' and #s.starts==0)
 s.tick(.1,s.sample(v(0,350)))
 assert(s.combat(s.target))
 s.a.position=v(1000,0)
 s.tick(.1,s.sample(v(1000,100)))
 assert(s.action.state().mode=='idle' and not s.combat(s.target))
end

-- No Follow/Escort/Travel or unrelated Combat package may be deleted or taken
-- over. Calm/Fear, death, swimming, immobility, owner handoffs and cell changes
-- release only the helper's own controls and target package.
for _,packageType in ipairs({'Follow','Escort','Travel','Combat'}) do
    s=scenario('diseasedRat')
    local foreign={type=packageType,target=s.npc,quest='foreign'}
    table.insert(s.packages,1,foreign)
    s.tick(.1,s.sample())
    assert(#s.starts==0 and not s.action.isOwned() and s.packages[1]==foreign)
end
for _,guard in ipairs({'calmed','feared','controlled','dead','immobile','swimming','owner','cell'}) do
    s=scenario('diseasedRat');s.tick(.1,s.sample())
    assert(s.combat(s.target),guard..': '..s.action.state().mode..' / '..s.action.state().reason)
    if guard=='owner' then s.owner=true
    elseif guard=='cell' then s.a.cell={id='other',isExterior=false}
    elseif guard=='dead' or guard=='immobile' or guard=='swimming' then s.a[guard]=true
    else s[guard]=true end
    s.tick(.1)
    assert(s.action.state().mode=='idle' and not s.combat(s.target),guard)
end

-- A sound-facing lease respects the same ownership boundaries before there is
-- any Combat to remove. Foreign work and incapacity must restore native AI.
for _,packageType in ipairs({'Follow','Escort','Travel','Combat','Unknown'}) do
    s=scenario('forager');s.tick(.1,s.sample(v(120,-180),false,false,true))
    assert(s.action.isOwned() and not s.a.ai)
    local foreign={type=packageType,target=packageType~='Unknown' and s.npc or nil,quest='foreign'}
    table.insert(s.packages,1,foreign)
    s.tick(.1)
    assert(s.action.state().mode=='idle' and not s.action.isOwned() and s.a.ai,packageType)
    assert(s.packages[1]==foreign and #s.starts==0,'sound turn disturbed foreign '..packageType)
end
for _,guard in ipairs({'calmed','feared','controlled','dead','immobile','swimming','owner','cell'}) do
    s=scenario('forager');s.tick(.1,s.sample(v(120,-180),false,false,true))
    assert(s.action.isOwned() and not s.a.ai)
    if guard=='owner' then s.owner=true
    elseif guard=='cell' then s.a.cell={id='other',isExterior=false}
    elseif guard=='dead' or guard=='immobile' or guard=='swimming' then s.a[guard]=true
    else s[guard]=true end
    s.tick(.1)
    assert(s.action.state().mode=='idle' and not s.action.isOwned(),guard)
    assert(s.a.ai==(guard~='owner'),'sound turn lost native-AI/observer handoff: '..guard)
    assert(#s.starts==0 and #s.paths==0,'sound turn escaped guard '..guard)
end

-- Failed/blocked routes try a bounded sequence of configured angles. A native
-- retry clock survives the NoAttack hold; identical observations do not cause
-- fresh path queries every frame, nor release AI into an attacking fallback.
s=scenario();s.pathFailure=true
while #s.paths<#s.cfg.escapeAnglesDegrees do
    s.tick(.1,s.sample())
    assert(s.a.controls.use==0 and s.action.isOwned() and not s.a.ai)
end
s.tick(.1,s.sample()) -- Retire the last failed angle and enter bounded wait.
assert(#s.paths==#s.cfg.escapeAnglesDegrees)
for i=2,#s.paths do
    assert(s.paths[i].time-s.paths[i-1].time>=s.cfg.navigation.runRetrySeconds)
end
local paths=#s.paths
local waitStarted=s.now
while s.now-waitStarted<s.cfg.escapeRetrySeconds-.1 do s.tick(.1,s.sample()) end
assert(#s.paths==paths and #s.starts==0)
for _=1,40 do
    s.tick(.1,s.sample())
    assert(s.a.controls.use==0 and s.action.isOwned() and not s.a.ai)
end
assert(#s.paths>paths,'bounded route cooldown never retried a healthy escape')
for i=2,#s.paths do assert(s.paths[i].time-s.paths[i-1].time>=s.cfg.navigation.runRetrySeconds) end
s.action.observe(nil);s.tick(.1)
assert(s.a.ai and not s.action.isOwned())

-- A reachable partial path is accepted only when its endpoint gains meaningful
-- distance from the copied threat. Paths closer to it, or hostile pursuits,
-- cannot opt into a partial-route fallback.
s=scenario();s.partialEndpoint=v(0,-200)
s.tick(.1,s.sample(v(0,100)))
assert(s.action.isOwned() and s.count('RUN_FALLBACK')==0 and #s.paths==1)
s=scenario();s.partialEndpoint=v(0,50)
s.tick(.1,s.sample(v(0,100)))
assert(s.action.isOwned() and s.count('partial-path-rejected')==1)
s=scenario('diseasedRat');s.partialEndpoint=v(0,-200)
s.tick(.1,s.sample(v(0,300)))
s.tick(.1,s.sample(nil,false,false,false))
assert(s.count('partial-path-rejected')==1,'partial flee acceptance escaped into a hostile pursuit')

-- Current saves retain cleanup markers, not omniscient pursuit/paths. Recover
-- releases only the saved target; unrelated package order remains intact.
s=scenario('diseasedRat');s.tick(.1,s.sample())
local foreign={type='Combat',target=s.npc};table.insert(s.packages,1,foreign)
local saved=s.action.save();assert(saved.ownedCombat and saved.target==s.target and saved.anchor)
s.install(saved)
assert(not s.combat(s.target) and s.combat(s.npc) and s.packages[1]==foreign)
assert(s.action.state().mode=='idle' and #s.paths==0)
s=scenario();s.tick(.1,s.sample());saved=s.action.save()
assert(saved.ownedControls and not s.a.ai)
s.install(saved);assert(s.a.ai and not s.action.isOwned())
s=scenario('forager');s.tick(.1,s.sample(v(120,-180),false,false,true));saved=s.action.save()
assert(saved.ownedControls and not saved.ownedCombat and not s.a.ai)
s.install(saved);s.tick(.1)
assert(s.action.state().mode=='idle' and not s.action.isOwned() and s.a.ai,
    'current-load resumed a stale sound-facing lease')
assert(#s.paths==0 and #s.starts==0 and s.a.controls.yawChange==0)

-- A failed AI restoration retains its marker and retries even in idle state.
s=scenario();s.tick(.1,s.sample());s.failRestore=true
assert(not s.action.release('inactive') and s.action.isOwned())
s.failRestore=false;s.tick(.1)
assert(not s.action.isOwned() and s.a.ai)

print('PASS: shared small-animal response and navigator, reaction, ownership and load')

-- Timid Guars tolerate distant presence, walk out of personal space, and
-- reserve running for a seen rush or an actual hit. Hidden transforms trap.
for _,name in ipairs({'timidGuar'}) do
 local s=scenario(name)
 s.tick(.2,s.sample(v(0,400)))
 assert(s.action.state().mode=='aware' and #s.paths==0 and #s.starts==0)
 for n=1,12 do s.tick(.2,s.sample(v(0,400))) end
 assert(not s.action.isOwned(),'watching permanently disabled routine AI')
 -- Approach slowly enough that it is an ordinary personal-space response.
 for d=390,s.profile.yieldDistance-10,-10 do s.tick(.2,s.sample(v(0,d))) end
 assert(s.action.state().mode=='yield' and s.a.controls.run==false)
 assert(not s.combat(s.target) and #s.starts==0)
 s.a.position=v(0,-400);s.tick(.1)
 assert(s.action.state().mode=='aware')
 s.a.position=v(0,0);s.action.release('test')
 s.tick(.2,s.sample(v(0,400)));s.tick(.2,s.sample(v(0,150)))
 assert(s.action.state().mode=='flee','rapid visible approach did not frighten Guar')
 for _=1,12 do s.tick(.05) end
 assert(s.a.controls.run==true and not s.combat(s.target))
 s.a.position=v(0,-1000);s.tick(.1)
 assert(s.action.state().mode=='settle' and s.a.controls.movement==0)
 s.tick(s.profile.settleSeconds+.01)
 assert(s.action.state().mode=='idle' and s.a.ai)
 s.a.position=v(0,0);s.action.provoke(s.target,v(0,100));s.nativeCombat(s.target)
 local nativeReturn={type='Unknown'};s.packages[#s.packages+1]=nativeReturn;s.tick(.05)
 assert(s.action.state().mode=='flee' and not s.combat(s.target),'hit provoked fighting')
 local saved=s.action.save();s.install(saved)
 assert(s.a.ai and not s.combat(s.target),'load kept paused escape or retaliation')
 s.packages={{type='Follow',target=s.target}};s.action.provoke(s.target,v(0,100));s.tick(.1)
 assert(s.action.state().mode=='idle' and s.packages[1].type=='Follow','quest follow was replaced')
end
print('PASS timid Guars: watch, walk-away, rush/hit escape, safe rest, current load and Follow preservation')

-- A pre-existing anonymous quest package is never adopted as hit cleanup.
s=scenario('timidGuar');s.packages={{type='Unknown'}}
s.action.provoke(s.target,v(0,100));s.nativeCombat(s.target);s.tick(.1)
assert(s.action.state().mode=='idle' and s.packages[1].type=='Unknown')
s=scenario('timidGuar');s.action.provoke(s.npc,v(0,100));s.tick(.1)
assert(s.action.state().mode=='flee' and #s.starts==0)
s.calmed=true;s.tick(.1);assert(s.a.ai and not s.action.isOwned())
s=scenario('timidGuar');s.pathFailure=true;s.action.provoke(s.target,v(0,100))
for _=1,120 do s.tick(.05,s.sample(v(0,100))) end
assert(#s.paths>1 and #s.starts==0 and not s.combat(s.target))
print('PASS timid Guars: native hit return ownership, NPC threat, Calm and blocked-route retry')

-- Watch-only approach is independent of the hit escape and quest ownership.
for _,name in ipairs({'peacefulGuar','domesticGuar'}) do
 local s=scenario(name)
 s.tick(.2,s.sample(v(0,400)))
 s.tick(.2,s.sample(v(100,50)))
 assert(s.action.state().mode=='aware' and #s.paths==0 and #s.starts==0)
 assert(s.a.controls.movement==0 and s.a.controls.run==false)
 assert(s.a.controls.yawChange~=0,'close visitor did not get a facing response')
 for n=1,30 do s.tick(.2,s.sample(v(0,30))) end
 assert(s.action.state().mode=='aware' and #s.paths==0 and s.a.ai)
 s.action.provoke(s.target,v(0,100));s.nativeCombat(s.target)
 s.packages[#s.packages+1]={type='Unknown'};s.tick(.1)
 assert(s.action.state().mode=='flee' and not s.combat(s.target))
 local saved=s.action.save();s.install(saved)
 assert(s.a.ai and not s.combat(s.target))
 s.packages={{type='Follow',target=s.target}};s.tick(.1,s.sample(v(0,30)))
 assert(s.action.state().mode=='idle' and s.packages[1].type=='Follow')
end
print('PASS ordinary/pack Guars: turn-only approach, routine release, hit escape and Follow/load preservation')
