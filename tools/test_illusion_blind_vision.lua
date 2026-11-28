-- Real ordinary observer and fresh action-time witness consumers. Geometry and
-- AI side effects use the existing controlled fixture; shared vision is real.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local source=read('tools/test_illusion_crime_witness.lua')
local prefix=assert(source:match('^(.-)\nlocal pulse=env.sample%(false,false%)'))
local env,cast,crimeCounts=assert(loadstring(prefix..'\n'..[[
return env,cast,function()return #crimes end
]]))()
local balance=require('scripts.Requiem.balance_config')
local cfg,blind=balance.stealthPrototype,balance.illusion.blindPenalty
assert(blind.effectId=='requiem_illusion_blind_penalty' and blind.maxPower==100)
-- Keep the independent alarm-radius gate outside every vision test point;
-- the existing crime regression separately checks the stock radius.
env.core.getGMST=function(name)assert(name=='fAlarmRadius');return cfg.maxVisualDistance*2 end
local power,missing,failure=0,false,false
env.types.Actor.activeEffects=function(actor)
    assert(actor==env.actor,'vision reads observer Blind, never player Blind')
    if failure then error('unavailable effects')end
    if missing then return nil end
    return {getEffect=function(_,id)
        assert(id==blind.effectId,'shared vision reads only the public custom penalty')
        return {magnitude=power}
    end,modify=function()error('vision is read-only')end}
end
local function near(a,b)assert(math.abs(a-b)<1e-8,tostring(a)..' ~= '..tostring(b))end
local function evidence()return assert(env.observer.interface.getWitnessVisualEvidence(env.player))end
local function sample(p,d,sneak)
    power=p;env.fixture.distance=d;env.fixture.front=true;env.fixture.los=true
    env.fixture.light=.3;env.fixture.sameSpace=true;env.fixture.noisy=false;env.fixture.muffled=false
    env.fixture.fight=30;env.fixture.mastery=true
    return env.sample(sneak,false)
end

local unblinded=sample(0,1000,false)
local normal=sample(20,1000,false)
local empowered=sample(40,1000,false)
assert(unblinded.visualRate>normal.visualRate and normal.visualRate>empowered.visualRate)
near(normal.blindnessPower,20);near(normal.visualRangeMultiplier,.8)
near(empowered.blindnessPower,40);near(empowered.visualRangeMultiplier,.6)
near(evidence().blindnessPower,40);near(evidence().visualRangeMultiplier,.6)
near(env.observer.interface.getAwarenessSnapshot().blindnessPower,40)
local range=cfg.maxVisualDistance
sample(0,range*.9,false);assert(evidence().awarenessVisualContact);cast(true)
sample(20,range*.9,false);assert(not evidence().awarenessVisualContact);cast(false)
sample(20,range*.8-1,false);assert(evidence().awarenessVisualContact);cast(true)
sample(40,range*.8-1,false);assert(not evidence().awarenessVisualContact);cast(false)
-- Inclusive geometric range has zero ordinary rate, and no proximity floor
-- may bypass it. One unit within the same range has positive sight.
sample(20,range*.8,false);assert(not evidence().awarenessVisualContact);cast(false)
sample(40,range*.6-1,false);assert(evidence().awarenessVisualContact);cast(true)
env.rawPrint('PASS: real normal20/empowered40 range, shared ordinary/action-time boundary and native Crimes witness decisions')

-- Every short-range vision gate uses the same factor. Mastered Sneak avoids
-- exposed confirmation, letting the shared close floor be measured directly.
local floor=cfg.proximityVisualFloorDistance
local pulse=sample(0,floor*.9,true)
local baseFloor=pulse.visualRate
pulse=sample(20,floor*.9,true)
assert(pulse.visualRate<baseFloor)
sample(0,cfg.proximityAutoConfirmDistance*.9,true)
assert(evidence().visualAutoConfirmReason=='point-blank');cast(true)
sample(20,cfg.proximityAutoConfirmDistance*.9,true)
assert(evidence().visualAutoConfirmReason==nil);cast(false)
sample(20,cfg.proximityAutoConfirmDistance*.8,true)
assert(evidence().visualAutoConfirmReason=='point-blank');cast(true)
sample(40,cfg.proximityAutoConfirmDistance*.6,true)
assert(evidence().visualAutoConfirmReason=='point-blank');cast(true)
sample(20,cfg.exposedAutoConfirmDistance*.9,false)
assert(evidence().visualAutoConfirmReason==nil)
sample(20,cfg.exposedAutoConfirmDistance*.8,false)
assert(evidence().visualAutoConfirmReason=='exposed')
-- Open actions retain the existing rear-observer policy only inside the
-- reduced range. They share Blind, light, LoS and Invisibility gates.
sample(20,range*.9,false);env.fixture.front=false
assert(not evidence().openActionVisualContact);cast(false)
sample(20,range*.7,false);env.fixture.front=false
assert(not evidence().awarenessVisualContact and evidence().openActionVisualContact);cast(true)
env.fixture.los=false;cast(false);env.fixture.los=true
env.fixture.light=0;cast(false);env.fixture.light=.3
env.profile(false,true);cast(false);env.profile(false,false)
env.rawPrint('PASS: scaled close floor, inclusive point-blank/exposed auto-confirm and shared rear-action light/LoS/invisibility gates')

-- Complete blindness must have zero visual evidence even at coincident
-- position: no one-unit shadow range, floor or action-time confirmation.
for _,distance in ipairs({0,.01,1,100})do
    pulse=sample(100,distance,false)
    assert(pulse.visualRate==0 and not pulse.awarenessVisualContact and not pulse.awarenessDetected)
    near(pulse.visualRangeMultiplier,0)
    local current=evidence()
    assert(current.visualRate==0 and current.openActionVisualRate==0
        and not current.awarenessVisualContact and not current.openActionVisualContact
        and not current.visualAutoConfirmReason)
    cast(false)
end
sample(200,0,false);near(evidence().blindnessPower,100);cast(false)
-- A current penalty between polls defeats already cached recognition. Fresh
-- queries are read-only and do not add new pulse/profile/AI work.
sample(0,100,false);local old=env.observer.interface.getAwarenessSnapshot()
assert(old.awarenessVisualContact and old.awarenessScore>=cfg.warningThreshold)
local before=env.counts();power=100
for _=1,5 do local current=evidence();assert(not current.openActionVisualContact)end
local after=env.counts()
for key,value in pairs(before)do assert(after[key]==value,'query changed '..key)end
local current=env.observer.interface.getAwarenessSnapshot()
assert(current.awarenessScore==old.awarenessScore and current.awarenessVisualContact==old.awarenessVisualContact)
near(current.blindnessPower,100);cast(false)
power=0;cast(true)
env.rawPrint('PASS: complete/capped blindness cannot bypass range/floor/cached recognition, current read-only evidence restores when aggregate clears')

-- Blind never changes hearing, its cue snapshot, Muffle or existing Combat.
pulse=sample(0,500,false);env.fixture.noisy=true
local heard=env.sample(false,false)
power=100;local blindHeard=env.sample(false,false)
near(blindHeard.noiseRate,heard.noiseRate)
assert(blindHeard.heardX==heard.heardX and blindHeard.heardY==heard.heardY
    and blindHeard.awarenessScore==0 and not blindHeard.awarenessVisualContact)
env.fixture.muffled=true;assert(env.sample(false,false).noiseRate==0)
env.fixture.muffled=false
-- Preserve the actual observer's engine-Combat branch using its fixture seam.
local function upvalue(fn,name)
    for i=1,100 do local key,value=debug.getupvalue(fn,i);if key==name then return value end;if not key then break end end
    error('missing '..name)
end
local deps=upvalue(upvalue(env.observer.engineHandlers.onUpdate,'updateObserver'),'UPDATE')
local combat=deps.combatTargetsPlayer;deps.combatTargetsPlayer=function()return true end
env.fixture.fight=80;power=100;env.fixture.noisy=false
local fighting=env.sample(false,false)
assert(fighting.state=='COMBAT' and fighting.engineCombat and not fighting.visualContact)
deps.combatTargetsPlayer=combat;env.fixture.fight=30
env.rawPrint('PASS: hearing and emitted cue/Muffle remain unchanged; existing engine Combat is not erased by blindness')

-- Invalid/absent effect APIs behave as no penalty and never corrupt rates.
for _,value in ipairs({-1,0/0,math.huge,-math.huge})do
    sample(value,1000,false);near(evidence().visualRangeMultiplier,1);assert(evidence().awarenessVisualContact)
end
power=40;missing=true;env.sample(false,false);near(evidence().visualRangeMultiplier,1);missing=false
failure=true;env.sample(false,false);near(evidence().visualRangeMultiplier,1);failure=false
-- Both consumers read aggregate BaseEffect (including foreign additive
-- contributions); they do not require or modify a private spell owner.
sample(55,1000,false);near(evidence().blindnessPower,55);near(evidence().visualRangeMultiplier,.45)
power=15;near(evidence().visualRangeMultiplier,.85)
env.rawPrint('PASS: finite guards, absent API, foreign aggregate contribution and immediate recovery without state mutation')
