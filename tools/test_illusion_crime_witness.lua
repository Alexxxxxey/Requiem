-- Actual neutral observer -> action-time crime bridge -> one native Crimes call.
-- Covers low exposed confidence and current sight between regular perception polls.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local source=read('tools/test_visual_confirmation.lua')
local prefix=assert(source:match('^(.-)\nlocal pulse=sample%(false,false%)'))
local env=assert(loadstring(prefix..'\n'..[[
return {rawPrint=rawPrint,sample=sample,fixture=fixture,observer=observer,types=types,actor=self,player=player,
    core=package.loaded['openmw.core'],interfaces=package.loaded['openmw.interfaces'],profile=profile,
    counts=function()return {messages=#messages,pulses=#pulses,requests=profileRequests,combat=combatRequests}end}
]]))()
local cfg=require('scripts.Requiem.balance_config').stealthPrototype
local actor,player,types,core,I=env.actor,env.player,env.types,env.core,env.interfaces
local vmeta={}
local function vec(x,y)return setmetatable({x=x,y=y,z=0},vmeta)end
vmeta.__sub=function(a,b)return vec(a.x-b.x,a.y-b.y)end
vmeta.__index={length=function(a)return math.sqrt(a.x*a.x+a.y*a.y)end}
actor.position=vec(0,100);player.position=vec(0,0)
actor.cell.isInSameSpace=function()return env.fixture.sameSpace end
local victim={id='victim',recordId='kunthar',type='NPC',cell=actor.cell,position=vec(0,80),
    enabled=true,isValid=function()return true end}
local follows,combats={},{}
I.AI={getTargets=function(kind)return kind=='Follow' and follows or kind=='Combat' and combats or {}end}
I.RequiemStealthObserver=env.observer.interface
local crimes,logs={},{}
I.Crimes={commitCrime=function(p,data)
    assert(p==player and data.victim==victim and data.type==3)
    crimes[#crimes+1]=data;return {wasCrimeSeen=true}
end}
types.Player.OFFENSE_TYPE={Assault=3}
types.Actor.canMove=function()return not env.fixture.incapacitated and not env.fixture.dead end
core.isWorldPaused=function()return false end
local observerGMST=core.getGMST
core.getGMST=function(name)
    if name=='fAlarmRadius' then return 2000 end
    return observerGMST(name)
end
package.loaded['openmw.world']={activeActors={player,victim,actor}}
package.loaded['scripts.Requiem.debug_log']={enabled=function()return true end,
    print=function(line)logs[#logs+1]=line end}
local crime=dofile('scripts/Requiem/illusion_crime_global.lua')
local bridge=dofile('scripts/Requiem/illusion_crime_actor.lua')
local reply
local originalGlobal=core.sendGlobalEvent
core.sendGlobalEvent=function(event,data)
    if event=='RequiemIllusionCrimeWitness' then reply=data;crime.witness(data)
    else originalGlobal(event,data) end
end
actor.sendEvent=function(_,event,data)
    assert(event=='RequiemIllusionCrimeWitnessCheck');bridge.witness(data)
end
victim.sendEvent=function(_,event,data)
    assert(event=='RequiemIllusionCrimeWitnessCheck')
    crime.witness({sourceId=data.sourceId,player=player,victim=victim,actor=victim,candidate=false,follow={}})
end
local sequence=0
local function cast(expected,expectedCandidate)
    if expectedCandidate==nil then expectedCandidate=expected end
    sequence=sequence+1;local id='requiem:illusion:'..sequence
    local before=#crimes;reply=nil
    crime.begin(id,player,victim,'requiem_illusion_fear_touch')
    crime.confirm({sourceId=id,player=player,victim=victim,spellId='requiem_illusion_fear_touch',eligible=true})
    crime.update(1)
    assert((reply and reply.candidate==true or false)==expectedCandidate,'neutral witness candidate mismatch: source='..sequence..' expected='..tostring(expectedCandidate)..' candidate='..tostring(reply and reply.candidate))
    assert(#crimes-before==(expected and 1 or 0),'real observer must reach exactly one native Assault')
end
local pulse=env.sample(false,false)
assert(pulse.awarenessDetected and pulse.awarenessVisualContact and pulse.awarenessScore>=cfg.warningThreshold)
assert(env.observer.interface.getAwarenessSnapshot().visualContact==false,
    'combat/sneak-attack contact semantics remain unchanged for civilians')
cast(true)
local recognized=false
for _,line in ipairs(logs)do
    if line:find('candidate=true',1,true) and line:find('visual=true',1,true)
        and line:find('combatContact=false',1,true) then recognized=true end
end
assert(recognized,'bounded diagnosis must distinguish civilian vision from combat contact')
assert(env.observer.interface.getAwarenessSnapshot().awarenessVisualContact==true)
-- The live failure: an exposed civilian within stock alarm radius sees the
-- caster at 1800 units, but its ordinary awareness has reached only 35.79/75.
env.fixture.distance=1800;actor.position=vec(0,1800)
env.sample(false,false)
local evidence=env.observer.interface.getWitnessVisualEvidence(player)
assert(evidence.awarenessVisualContact and not evidence.visualAutoConfirmReason)
local low=35.79
env.observer.engineHandlers.onUpdate((low-evidence.awarenessScore)/evidence.visualRate)
local cached=env.observer.interface.getAwarenessSnapshot()
assert(math.abs(cached.awarenessScore-low)<.0001 and cached.awarenessScore<cfg.warningThreshold)
cast(true)
-- Querying current geometry is read-only. It must not add confidence, reset a
-- timer, emit a pulse, request profiles or cause observer AI/control changes.
local function fingerprint(value)
    if type(value)~='table' then return type(value)..':'..tostring(value) end
    local keys={};for key in pairs(value)do keys[#keys+1]=key end
    table.sort(keys,function(a,b)return tostring(a)<tostring(b)end)
    local fields={};for _,key in ipairs(keys)do fields[#fields+1]=tostring(key)..'='..fingerprint(value[key])end
    return '{'..table.concat(fields,',')..'}'
end
local function observerState()
    return fingerprint({awareness=env.observer.interface.getAwarenessSnapshot(),
        controls=env.observer.interface.getControlOwnershipSnapshot(),
        saved=env.observer.engineHandlers.onSave(),counts=env.counts()})
end
env.observer.engineHandlers.onUpdate(cfg.pollSeconds/2)
local beforeQuery=observerState()
for _=1,5 do
    local current=env.observer.interface.getWitnessVisualEvidence(player)
    assert(current.fresh and current.sampleAgeSeconds==0 and current.awarenessVisualContact)
end
assert(observerState()==beforeQuery,'action-time sight must not mutate observer state or emit perception/AI work')
-- Open actions around a civilian are witnessed without waiting for a body turn.
-- Regular FOV evidence remains false; no confidence or AI work is added.
env.fixture.front=false;env.sample(false,false)
assert(not env.observer.interface.getAwarenessSnapshot().awarenessVisualContact)
beforeQuery=observerState()
evidence=env.observer.interface.getWitnessVisualEvidence(player)
assert(evidence.inFront==false and evidence.visualRate==0 and not evidence.awarenessVisualContact)
assert(evidence.openActionVisualContact and evidence.openActionVisualRate>0,
    'fresh exposed action remains observable outside the ordinary stealth cone')
assert(observerState()==beforeQuery,'open action evidence must not mutate ordinary observer state')
cast(true)
env.fixture.front=true;cast(true)
env.sample(false,false);env.fixture.front=false;cast(true);env.fixture.front=true
env.sample(false,false);env.fixture.los=false;cast(false);env.fixture.los=true
env.sample(false,false);env.fixture.light=0;cast(false);env.fixture.light=.30
env.sample(false,false);env.profile(false,true);cast(false);env.profile(false,false)
env.sample(false,false);env.fixture.sameSpace=false;cast(false);env.fixture.sameSpace=true
-- The fresh API does not promote weak trained Sneak confidence. Its existing
-- shared point-blank auto-confirmation is accepted even before the next poll.
env.sample(true,false);cast(false)
evidence=env.observer.interface.getWitnessVisualEvidence(player)
assert(evidence.openActionVisualRate==0 and not evidence.openActionVisualContact,
    'trained Sneak cannot use the exposed action override')
env.fixture.distance=cfg.proximityAutoConfirmDistance;actor.position=vec(0,env.fixture.distance)
cast(true)
-- Existing sufficiently acquired Sneak confidence remains valid in current
-- positive sight, while stale cached confidence cannot identify a hidden caster.
env.fixture.distance=1800;actor.position=vec(0,1800);env.sample(true,false)
evidence=env.observer.interface.getWitnessVisualEvidence(player)
env.observer.engineHandlers.onUpdate((cfg.warningThreshold-evidence.awarenessScore)/evidence.visualRate+.01)
cast(true)
env.fixture.front=false;cast(false);env.fixture.front=true
local function setPollAge(age)
    for i=1,100 do
        local name=debug.getupvalue(env.observer.interface.getAwarenessSnapshot,i)
        if name=='sampleAgeSeconds' then error('snapshot field is not observer state') end
        if name=='pollElapsed' then debug.setupvalue(env.observer.interface.getAwarenessSnapshot,i,age);return end
        if not name then break end
    end
    error('missing real observer pollElapsed')
end
setPollAge(cfg.pulseTtlSeconds+.01);cast(false)
env.profile(false,false);cast(true)
env.fixture.distance=500;actor.position=vec(0,100)
-- Hide each real perception input; recognition must fail without inventing a
-- second detection formula. Restore the same neutral NPC for each fresh sample.
for _,gate in ipairs({'los','light','invisible','sameSpace','incapacitated'}) do
    env.fixture.front=true;env.fixture.los=true;env.fixture.light=.30;env.fixture.sameSpace=true
    env.fixture.incapacitated=false
    if gate=='light' then env.fixture.light=0
    elseif gate~='invisible' then env.fixture[gate]=gate=='incapacitated' end
    if gate=='sameSpace' then
        env.fixture.sameSpace=true;env.sample(false,false);env.fixture.sameSpace=false
        env.observer.engineHandlers.onUpdate(cfg.pollSeconds)
    else env.sample(false,gate=='invisible') end
    cast(false)
end
-- Action visibility requires actual positive light even where the unchanged
-- regular close-range floor would otherwise provide some visual confidence.
env.fixture.front=true;env.fixture.los=true;env.fixture.light=0;env.fixture.sameSpace=true
env.fixture.incapacitated=false;env.fixture.distance=100;actor.position=vec(0,100)
env.sample(false,false)
evidence=env.observer.interface.getWitnessVisualEvidence(player)
assert(evidence.visualRate>0,'ordinary close-range visual floor remains unchanged')
assert(evidence.openActionVisualRate==0 and not evidence.openActionVisualContact)
cast(false)
env.fixture.distance=500
-- Weak observed Sneak confidence cannot testify; an independent civilian
-- becomes eligible only through the existing threshold.
env.fixture.front=true;env.fixture.los=true;env.fixture.light=.30;env.fixture.sameSpace=true
env.fixture.incapacitated=false;env.sample(true,false);cast(false)
env.sample(false,false);follows={player};cast(false,true);follows={}
env.sample(false,false);combats={victim};cast(false);combats={}
-- No restored/inactive/disabled/stale perception qualifies as fresh evidence.
env.sample(false,false);env.observer.engineHandlers.onInactive()
assert(not env.observer.interface.getAwarenessSnapshot().awarenessVisualContact);cast(false)
env.sample(false,false);env.observer.engineHandlers.onLoad()
assert(not env.observer.interface.getAwarenessSnapshot().awarenessVisualContact);cast(false)
env.sample(false,false);cfg.enabled=false;cast(false);cfg.enabled=true
-- Freeze already collected current sight through a save before confirmation;
-- future turning/late replies and a consumed save cannot replay the crime.
env.sample(false,false);sequence=sequence+1;local savedId='requiem:illusion:'..sequence
local previous=#crimes
crime.begin(savedId,player,victim,'requiem_illusion_fear_touch')
local saved=crime.save();env.fixture.front=false;crime.load(saved)
crime.confirm({sourceId=savedId,player=player,victim=victim,spellId='requiem_illusion_fear_touch',eligible=true})
assert(#crimes==previous+1,'current sight already gathered survives a pending save')
crime.witness(reply);crime.load(crime.save())
crime.confirm({sourceId=savedId,player=player,victim=victim,spellId='requiem_illusion_fear_touch',eligible=true})
crime.update(1);assert(#crimes==previous+1,'one native crime, including late reply/save replay')
env.rawPrint('PASS: real neutral/open action sight including rear geometry, positive light/LoS/invisibility, read-only state, strict Sneak/Follow/Combat/lifecycle gates and exact-once saved native Crimes integration')
