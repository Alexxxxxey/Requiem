-- Run the complete alcohol owner. Native physics and movement are facts supplied
-- by the engine; severe-stage sprint/jump falls are deterministic.
local report=print
local balance=require('scripts.Requiem.balance_config')
local function near(a,b)assert(math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b))end
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local manifest=read('Requiem.omwscripts')
assert(manifest:find('PLAYER: scripts/Requiem/alcohol_player.lua',1,true)
    >manifest:find('PLAYER, NPC: scripts/Requiem/jump_charge_player.lua',1,true))
assert(manifest:find('PLAYER, NPC: scripts/Requiem/jump_charge_player.lua',1,true)
    >manifest:find('PLAYER: scripts/Requiem/leveling.lua',1,true))

local function fixture(level,baseEndurance)
    local f={ground=true,swimming=false,mobile=true,moving=true,sprinting=false,
        endurance={base=baseEndurance or 30,modified=baseEndurance or 30},
        paused=false,roll=0,rolls=0,events={},skillCalls=0,
        game=86000,sim=100,scale=balance.gameTimeScale,timersAdded=0,motionUpdates=0}
    local timers=setmetatable({}, {__index={
        add=function(active,spell)
            f.timersAdded=f.timersAdded+1
            local id='instance'..f.timersAdded
            active[id]={id=spell.id,activeSpellId=id,
                effects={{durationLeft=assert(tonumber(spell.id:match('_(%d+)$')))}}}
        end,
        remove=function(active,id) active[id]=nil end,
    }})
    local handlers={function()f.skillCalls=f.skillCalls+1;return false end}
    local controls={movement=1,sideMovement=0,run=true,jump=false}
    local player={controls=controls,sendEvent=function(_,event,data)
        assert(event=='RequiemAlcoholFall');f.events[#f.events+1]=data
    end}
    local progression={SKILL_USE_TYPES={Acrobatics_Jump=0,Acrobatics_Fall=1},
        addSkillUsedHandler=function(fn)handlers[#handlers+1]=fn end}
    local I={SkillProgression=progression,RequiemMovement={
        isMoving=function()return f.moving end,isSprinting=function()return f.sprinting end,
        isRunning=function()error('Ordinary running must not be consulted for falls')end}}
    local camera={}
    for _,axis in ipairs({'Yaw','Pitch','Roll'})do
        camera['getExtra'..axis]=function()return 0 end
        camera['setExtra'..axis]=function()end
    end
    local modules={
        ['openmw.self']=player,['openmw.interfaces']=I,['openmw.camera']=camera,
        ['openmw.core']={isWorldPaused=function()return f.paused end,
            getGameTime=function()return f.game end,getSimulationTime=function()return f.sim end,
            getGameTimeScale=function()return f.scale end,
            l10n=function()return function(key)return key end end},
        ['openmw.ui']={showMessage=function()end},
        ['openmw.types']={Actor={
            stats={attributes={endurance=function()return f.endurance end}},
            isOnGround=function()return f.ground end,isSwimming=function()return f.swimming end,
            canMove=function()return f.mobile end,spells=function()end,activeSpells=function()return timers end},Weapon={}},
        ['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end},
        ['scripts.Requiem.intoxication_animation']={
            update=function() f.motionActive=true;f.motionUpdates=f.motionUpdates+1 end,
            reset=function() f.motionActive=false end,
        },
    }
    local mathProxy=setmetatable({random=function()f.rolls=f.rolls+1;return f.roll end},{__index=math})
    local chunk=assert(loadfile('scripts/Requiem/alcohol_player.lua'))
    setfenv(chunk,setmetatable({math=mathProxy,require=function(name)
        return modules[name]or require(name)
    end},{__index=_G}))
    local owner=chunk();assert(#handlers==2)
    owner.engineHandlers.onLoad({level=level or 100})
    f.owner,f.controls,f.interfaces=owner,controls,I
    f.timers=timers
    local function ageTimers(seconds)
        for id,spell in pairs(timers) do
            local effect=spell.effects[1]
            effect.durationLeft=effect.durationLeft-seconds
            if effect.durationLeft<=0 then timers[id]=nil end
        end
    end
    function f.tick(dt)
        if not f.paused then
            f.sim=f.sim+dt
            f.game=f.game+dt*f.scale
            ageTimers(dt)
        end
        owner.engineHandlers.onUpdate(dt)
    end
    function f.skipHour()
        f.game=f.game+3600
        ageTimers(3600/(f.scale>0 and f.scale or 1))
    end
    function f.save()return owner.engineHandlers.onSave()end
    function f.load(saved)owner.engineHandlers.onLoad(saved)end
    function f.jump(skill,useType)
        -- The alcohol observer runs before the existing XP veto and must never
        -- return false or rewrite the native event's parameters.
        local params={useType=useType or 0}
        local result=handlers[2](skill or 'acrobatics',params)
        assert(result==nil and params.useType==(useType or 0))
        handlers[1](skill or 'acrobatics',params)
    end
    return f
end

-- Idle/walk/run and held/blocked Jump input never produce a fall or RNG roll.
for _,moving in ipairs({false,true})do
    for _,run in ipairs({false,true})do
        local f=fixture();f.moving=moving;f.controls.run=run;f.controls.jump=true
        for _=1,40 do f.tick(.25)end
        assert(#f.events==0 and f.rolls==0)
    end
end
-- Any moving grounded Sprint causes a fall at the next check window.
local f=fixture();f.sprinting=true;f.moving=false;f.tick(1);assert(#f.events==0)
f.moving=true;f.tick(.25);assert(#f.events==1)
near(f.events[1].duration,3.5)
f.tick(3.6);assert(#f.events==1);f.sprinting=false;f.tick(.1)
f.sprinting=true;f.tick(.25);assert(#f.events==2)
f=fixture();f.sprinting=true;f.tick(.2);f.sprinting=false;f.tick(10)
f.sprinting=true;f.tick(.1);assert(#f.events==0,'No old run/idle accumulator enters a sprint')
-- Swimming, immobility, air and pause never start sprint falls.
for _,gate in ipairs({'swimming','immobile','airborne','pause'})do
    local g=fixture();g.sprinting=true
    if gate=='swimming'then g.swimming=true elseif gate=='immobile'then g.mobile=false
    elseif gate=='airborne'then g.ground=false else g.paused=true end
    g.tick(1);assert(#g.events==0 and g.rolls==0,gate)
end

-- A confirmed standing jump always causes a fall after the observed airborne phase.
f=fixture();f.moving=false;f.jump();f.tick(.1);assert(#f.events==0)
f.ground=false;f.tick(.25);assert(#f.events==0 and f.rolls==0)
f.ground=true;f.tick(.01);assert(#f.events==1 and f.rolls==0)
assert(not f.save().jumpPending and f.skillCalls==1)
-- Falling off a ledge, falling skill use and unrelated skill events aren't jumps.
for _,event in ipairs({{'acrobatics',1},{'athletics',0}})do
    local g=fixture();g.ground=false;g.jump(event[1],event[2]);g.tick(.5)
    g.ground=true;g.tick(.25);assert(#g.events==0 and g.rolls==0)
end
f=fixture();f.ground=false;f.tick(.5);f.ground=true;f.tick(.5)
assert(#f.events==0 and f.rolls==0)
-- Native Jump doesn't depend on the optional movement interface/fallback Run.
f=fixture();f.interfaces.RequiemMovement=nil;f.tick(1);assert(#f.events==0)
f.ground=false;f.jump();f.ground=true;f.tick(.1);assert(#f.events==1)

-- Only the existing final stage at 30 base Endurance can qualify; sobering before landing cancels.
for _,level in ipairs({0,24,49,60,74.9})do
    local g=fixture(level);g.sprinting=true;g.ground=false;g.jump()
    g.ground=true;g.tick(.25);assert(#g.events==0 and g.rolls==0)
end
f=fixture(75);f.ground=false;f.jump();f.ground=true;f.tick(.1)
assert(#f.events==0 and not f.save().jumpPending)
-- No pending jump survives swimming or a movement lock to trip a later walk.
for _,gate in ipairs({'swimming','immobile'})do
    local g=fixture();g.ground=false;g.jump()
    if gate=='swimming'then g.swimming=true else g.mobile=false end
    g.tick(.1);g.swimming=false;g.mobile=true;g.ground=true;g.tick(.1)
    assert(#g.events==0 and not g.save().jumpPending)
end
-- Paused pending landings wait; while fallen, attempts cannot queue another fall.
f=fixture();f.ground=false;f.jump();f.paused=true;f.ground=true;f.tick(0)
assert(#f.events==0 and f.save().jumpPending)
f.paused=false;f.tick(.1);assert(#f.events==1)
f.ground=false;f.jump();assert(not f.save().jumpPending)
-- Current save/load preserves the native jump witness, not a new roll per frame.
f=fixture();f.ground=false;f.jump();local saved=f.save()
local loaded=fixture();loaded.load(saved);loaded.ground=true;loaded.tick(.1)
assert(#loaded.events==1 and not loaded.save().jumpPending)
loaded.sprinting=false;loaded.tick(5.1);assert(#loaded.events==1)
f=fixture();f.jump();saved=f.save();loaded=fixture();loaded.load(saved);loaded.tick(.1)
assert(#loaded.events==0,'A saved grounded takeoff waits for its airborne phase')
loaded.ground=false;loaded.tick(.1);loaded.ground=true;loaded.tick(.1)
assert(#loaded.events==1)
-- Reloading during the recovery keeps the remaining lock and the held-sprint latch.
f=fixture();f.sprinting=true;f.tick(.25);f.tick(1)
loaded=fixture();loaded.load(f.save());loaded.sprinting=true
assert(loaded.owner.interface.getState().stumbling)
loaded.tick(2);assert(loaded.owner.interface.getState().stumbling and #loaded.events==0)
loaded.tick(1);assert(not loaded.owner.interface.getState().stumbling and #loaded.events==0)
loaded.sprinting=false;loaded.tick(.1);loaded.sprinting=true;loaded.tick(.25);assert(#loaded.events==1)
report('PASS actual alcohol owner: ordinary run/idle/held input/ledge falls safe; real sprint and confirmed native jump landing only;75+ stage, probabilities/cooldown, pause/movement/water gates, XP observer order and current-save jump witness')

-- The native timer and the Lua penalties must agree after each completed hour.
local function expectStage(g,key,level)
    local state=g.owner.interface.getState()
    assert(state.stage==key)
    near(state.level,level)
    local id,spell=next(g.timers)
    if key=='sober' then assert(id==nil);return end
    assert(spell.id:match('^rq_itx_'..key..'_') and next(g.timers,id)==nil)
    assert(math.abs(spell.effects[1].durationLeft-state.remainingSeconds)<=balance.alcohol.activeEffectTimerStepSeconds)
end
local function drink(g) g.owner.engineHandlers.onConsume({recordId='potion_local_liquor_01'}) end
f=fixture(0);drink(f);expectStage(f,'strong',60)
assert(f.timersAdded==1)
f.tick(6);expectStage(f,'strong',59.4)
f.paused=true;f.tick(0);f.paused=false;f.tick(0)
assert(f.timersAdded==1,'Ordinary play and a cancelled wait must keep the same timer')
f.skipHour()
saved=f.save();near(saved.level,23.4);assert(saved.stage=='light')
f.tick(0);expectStage(f,'light',23.4)
f.skipHour();f.tick(0);expectStage(f,'sober',0)
local afterWait=f.timersAdded
f.tick(2);assert(f.timersAdded==afterWait)
loaded=fixture(60);loaded.load(f.save());expectStage(loaded,'sober',0)
loaded.load(saved);expectStage(loaded,'light',23.4)
loaded.tick(1);expectStage(loaded,'light',23.3)

-- Redosing before the first resumed update uses the post-wait level.
f=fixture(60);f.skipHour();drink(f);expectStage(f,'severe',84)
-- When the stage stays the same, retain the correctly aged native instance.
f=fixture(49);f.scale=30;f.skipHour();f.tick(2);expectStage(f,'drunk',36.8)
assert(f.timersAdded==1)
f.skipHour();f.skipHour();f.skipHour();f.skipHour();f.tick(.1);expectStage(f,'sober',0)
report('PASS intoxication decay: normal play, cancelled/partial/multiple waits, stable native countdown, expiry, redosing and save/load')

-- The player script owns stage selection and releases the gait even with a
-- movement key held. Earlier stages never start a clip, even after a long idle.
local threshold=75 -- 30 base Endurance
f=fixture(0);f.interfaces.AnimationController={}
for _,level in ipairs({0,15,35,60,threshold-.01}) do
    f.load({level=level})
    f.controls.movement=0;f.tick(31)
    f.controls.movement=1;f.controls.sideMovement=1;f.tick(.1)
end
assert(f.motionUpdates==0)
f=fixture(threshold+1);f.interfaces.AnimationController={}
f.controls.sideMovement=1;f.tick(1/balance.alcohol.decayPerSecond)
near(f.owner.interface.getState().level,threshold);assert(f.motionActive)
f.tick(.01);assert(not f.motionActive and f.owner.interface.getState().stage=='strong')
drink(f);f.tick(.01);assert(f.motionActive)
f.skipHour();f.tick(0);assert(not f.motionActive and f.owner.interface.getState().stage=='strong')
report('PASS severe-only animation gate: lower-stage idle and movement, exact threshold, sobering while moving, redosing and waiting')

-- Both engine-facing penalties and the native marker follow the personal stage.
for _,base in ipairs({25,30,35,50,100}) do
    local threshold=45+base
    local g=fixture(0,base)
    for _,edge in ipairs({{1,'sober','light'},{threshold/3,'light','drunk'},
        {2*threshold/3,'drunk','strong'},{threshold,'strong','severe'}}) do
        g.load({level=edge[1]-.001});expectStage(g,edge[2],edge[1]-.001)
        g.load({level=edge[1]});expectStage(g,edge[3],edge[1])
    end
    near(g.owner.interface.getSevereThreshold(),threshold)
    near(g.owner.interface.getState().maxLevel,4*threshold/3)
end

local function flin(g)
    g.owner.engineHandlers.onConsume({recordId='potion_cyro_whiskey_01'})
end
f=fixture(0,30);drink(f);flin(f);expectStage(f,'severe',90)
loaded=fixture(0,50);drink(loaded);expectStage(loaded,'drunk',60)
flin(loaded);expectStage(loaded,'strong',90)

f.interfaces.AnimationController={}
f.tick(.1);assert(f.motionActive)
f.endurance.modified=100;f.tick(0);expectStage(f,'severe',89.99)
f.endurance.base=50
f.owner.interface.getState() -- a UI read before the update must not swallow the transition
f.tick(0);expectStage(f,'strong',89.99)
assert(not f.motionActive)
near(f.owner.interface.getState().spellCostMultiplier,1.07)
f.sprinting=true;f.tick(.25);assert(#f.events==0)

f=fixture(0,100);drink(f);drink(f);expectStage(f,'strong',120)
drink(f);expectStage(f,'severe',180)
drink(f);expectStage(f,'severe',580/3)
f=fixture(0,100)
f.owner.engineHandlers.onConsume({recordId='potion_ancient_brandy'})
expectStage(f,'severe',580/3)
f.skipHour();saved=f.save()
loaded=fixture(0,100);loaded.load(saved);expectStage(loaded,'severe',580/3-36)
loaded.skipHour();loaded.tick(0);expectStage(loaded,'strong',580/3-72)
for _=1,4 do loaded.skipHour() end
loaded.tick(0);expectStage(loaded,'sober',0)
-- A permanent decrease trims excess alcohol even when the stage stays severe.
f.tick(0);f.endurance.base=30
near(f.save().level,100);f.tick(0);expectStage(f,'severe',100)
report('PASS base Endurance: exact thresholds, fixed doses, temporary modifiers, live penalties/gait, personal cap, long countdown, waits and save/load above 100')
