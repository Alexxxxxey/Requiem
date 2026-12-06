-- Actual visible-windup action, parent tactic and shared forward navigator.
-- Engine animation/physics are fixtures; this does not verify native appearance.
local balance=require('scripts.Requiem.balance_config')
local function copy(t) if type(t)~='table' then return t end;local r={};for k,v in pairs(t)do r[k]=copy(v)end;return r end
local vec={};vec.__index=vec
local function v(x,y,z)return setmetatable({x=x,y=y,z=z or 0},vec)end
function vec.__add(a,b)return v(a.x+b.x,a.y+b.y,a.z+b.z)end
function vec.__sub(a,b)return v(a.x-b.x,a.y-b.y,a.z-b.z)end
function vec.__mul(a,b)if type(a)=='number'then return b*a end;return v(a.x*b,a.y*b,a.z*b)end
function vec:length()return math.sqrt(self.x*self.x+self.y*self.y+self.z*self.z)end
local rot={};rot.__index=rot
local function rotation(y)return setmetatable({yaw=y},rot)end
function rot:inverse()return rotation(-self.yaw)end
function rot.__mul(a,b)return v(math.cos(a.yaw)*b.x-math.sin(a.yaw)*b.y,math.sin(a.yaw)*b.x+math.cos(a.yaw)*b.y,b.z)end
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))end
local evasion=require('scripts.Requiem.predator_evasion')
local function scenario(parent,rid)
    local s={now=0,logs={},paths={},events={},reads=0,rolls=0,roll=0,owner=false,played={},playing={},transitions={}}
    s.cfg=copy(balance.creatures.predatorTactics);s.cfg.evasion.chance=1
    s.a={id='hound-a',recordId=rid or 'nix-hound',position=v(0,180),rotation=rotation(math.pi),
        controls={},ai=true,ATTACK_TYPE={NoAttack=0},fatigue={current=200}}
    s.a.object=s.a
    function s.a:isValid()return not self.invalid end
    function s.a:enableAI(value)if self.ai~=value then s.transitions[#s.transitions+1]=value end;self.ai=value end
    s.target=setmetatable({id='player',isValid=function()return true end},
        {__index=function(_,key)if key=='position' or key=='rotation' or key=='controls'then error('hidden target '..key)end end})
    s.context={target=s.target,point=v(0,0),facing=0}
    local A={STANCE={Weapon=1,Spell=2},EQUIPMENT_SLOT={CarriedRight=1},
        isDead=function(a)return a.dead==true end,canMove=function(a)return not a.dead and not a.immobile end,
        isSwimming=function(a)return a.swimming==true end,getPathfindingAgentBounds=function()return {halfExtents=v(15,15,20)}end,
        stats={dynamic={fatigue=function(a)return a.fatigue end}},getStance=function(a)assert(a==s.target);return s.stance end,
        getEquipment=function(a,slot)assert(a==s.target and slot==1);return s.weapon end}
    local W={TYPE={LongBladeOneHand=1,MarksmanBow=2,MarksmanCrossbow=3,MarksmanThrown=4,Arrow=5,Bolt=6},
        objectIsInstance=function(item)return item.weapon end,record=function(item)return item.record end}
    s.types={Actor=A,Weapon=W,Creature={objectIsInstance=function(a)return a==s.a end}}
    s.a.type=s.types.Creature;s.stance=1;s.weapon={weapon=true,record={type=1,reach=1}}
    s.group='weapontwowide';s.poseTime=.2;s.poseDirection='thrust'
    s.anim={PRIORITY={Weapon=7},BLEND_MASK={All=15},BONE_GROUP={RightArm=4},
        isPlaying=function(_,group)return s.playing[group]==true end,hasGroup=function()return true end,
        cancel=function(_,group)s.playing[group]=nil end,
        getActiveGroup=function(a,bone)assert(a==s.target and bone==4);s.reads=s.reads+1;return s.group end,
        getCurrentTime=function(a,group)assert(a==s.target and group==s.group);return s.poseTime end,
        getTextKeyTime=function(a,key)
            if a==s.a then return .4 end
            assert(a==s.target)
            local prefix=s.group..': '..s.poseDirection
            if key==prefix..' start'then return .1 end
            if key==prefix..' max attack'then return .6 end
            return -1
        end}
    package.loaded['openmw.animation']=s.anim
    local handlers={}
    s.active={type='Combat',target=s.target}
    s.I={AI={getActivePackage=function()return s.active end,isFleeing=function()return s.fleeing end},
        AnimationController={addTextKeyHandler=function(_,f)handlers.key=f end,addAnimationEndedHandler=function(f)handlers.ended=f end,
            addPlayBlendedAnimationHandler=function(f)handlers.play=f end,
            playBlendedAnimation=function(group,options)
                handlers.play(group,options);s.playing[group]=true;s.played[#s.played+1]=group
            end}}
    function s.stop()
        local group=s.played[#s.played];s.playing[group]=nil;handlers.key(group,'stop');handlers.ended(group,{completion=1})
    end
    s.core={getSimulationTime=function()return s.now end,getGMST=function(key)assert(key=='fCombatDistance');return 128 end,
        sendGlobalEvent=function(event,data)s.events[#s.events+1]={event=event,data=data}end}
    s.nearby={NAVIGATOR_FLAGS={Walk=1,UsePathgrid=8,OpenDoor=4},FIND_PATH_STATUS={Success=1},
        findPath=function(from,to,options)
            assert(options.includeFlags==9);s.paths[#s.paths+1]=v(to.x,to.y,to.z)
            if s.pathFailure then return 2,{} end
            return 1,{from,to}
        end,castRay=function()return {hit=s.blocked==true}end}
    local function log(message)s.logs[#s.logs+1]=message end
    function s.count(fragment)local n=0;for _,m in ipairs(s.logs)do if m:find(fragment,1,true)then n=n+1 end end;return n end
    if parent then
        s.action=require('scripts.Requiem.predator_tactics').new(s.a,s.nearby,s.types,{vector3=v},s.I,s.core,s.cfg,function()return s.owner end,log)
    else
        s.runner=require('scripts.Requiem.property_watch_run').new(s.a,s.nearby,s.types,{vector3=v},s.I,s.cfg,log,nil,function()return s.owner end)
        s.action=evasion.new(s.a,s.types,{vector3=v},s.core,s.anim,s.cfg.evasion,s.runner,log,
            function()s.rolls=s.rolls+1;return s.roll end)
    end
    function s.tick(dt,visible,canStart)
        if s.move then
            s.a.rotation=rotation(s.a.rotation.yaw-(s.a.controls.yawChange or 0))
            s.a.position=s.a.position+s.a.rotation*v(0,(s.a.controls.movement or 0)*167.25*dt)
        end
        s.now=s.now+dt
        if visible~=false then
            s.context={target=s.target,point=s.context.point,facing=s.context.facing}
            s.action.observe(s.context)
        end
        local handled,finished
        if parent then s.action.update(dt);handled=s.action.isOwned()
        else handled,finished=s.action.update(s.context,dt,function()return canStart~=false end) end
        assert(s.a.controls.sideMovement==nil or s.a.controls.sideMovement==0,'hound never strafes')
        assert(s.a.controls.jump~=true,'no invented jump clip')
        return handled,finished
    end
    function s.launch()s.tick(.01);s.tick(.06);s.tick(.07);assert(s.count('EVADE_START')==1,table.concat(s.logs,'\n'))end
    return s
end

local defaults=balance.creatures.predatorTactics.evasion
near(defaults.chance,.55);near(defaults.reactionSeconds,.12);near(defaults.cooldownSeconds,3);near(defaults.fatigueCost,12)
-- The range gate keeps unrelated flank/bite scans out of this API count. Observe
-- every 12 frames, just as a 0.2s sight interval does at 60 updates per second.
do
    local idleChecks,decisionChecks,heldChecks=0,0,0
    for _=1,3 do
        local hound=scenario(true)
        hound.a.position=v(0,hound.cfg.maxFlankDistance+10)
        local checks=0
        local isPlaying=hound.anim.isPlaying
        hound.anim.isPlaying=function(...)
            checks=checks+1
            return isPlaying(...)
        end
        hound.group='requiemcarryidle'
        for frame=1,60 do hound.tick(1/60,frame%12==1) end
        idleChecks=idleChecks+checks
        checks=0
        hound.group='weapononehand'
        hound.tick(1/60)
        assert(hound.count('reason=range')==1)
        decisionChecks=decisionChecks+checks
        checks=0
        for frame=1,60 do hound.tick(1/60,frame%12==1) end
        heldChecks=heldChecks+checks
        assert(hound.count('reason=range')==1,'one decision for the same windup')
    end
    print(('Three hounds, animation.isPlaying calls: idle %d / new windup %d / held windup %d')
        :format(idleChecks,decisionChecks,heldChecks))
    assert(idleChecks==0 and decisionChecks==30 and heldChecks==0)
end
-- Delayed decision, one Fatigue charge, angular side goal, faster facing without side controls.
local s=scenario();assert(s.reads==0,'do not query animation during script initialization')
assert(s.tick(.01));near(s.a.fatigue.current,200);assert(#s.paths==0 and s.a.controls.movement==0)
s.tick(.06);assert(#s.paths==0);s.tick(.07)
near(s.a.fatigue.current,188);assert(#s.paths==1 and s.rolls==1)
local goal=s.paths[1];near(goal:length(),205);near(math.abs(math.atan2(goal.x,goal.y)),math.rad(50))
assert(math.abs(goal.x)>130 and goal.y<s.a.position.y,'intentional side entry, not straight retreat')
near(math.abs(s.a.controls.yawChange),math.rad(600)*.07)
assert(s.a.controls.movement==0,'sharp turn must finish before forward movement')
s.move=true
for _=1,35 do s.tick(.05)end
assert(s.count('EVADE_END')==1 and s.count('EVADE_START')==1 and s.rolls==1)
assert(math.abs(s.a.position.x)>35 and s.a.position.y<180,'actual forward displacement reaches the side')
near(s.a.fatigue.current,188)

-- No reactive cue for idle/strike/recovery, ranged weapons, unarmed or spell stance.
for _,setup in ipairs({function(x)x.poseTime=.7 end,function(x)x.poseTime=-1 end,
    function(x)x.weapon=nil end,function(x)x.stance=2 end,function(x)x.weapon.weapon=false end,
    function(x)x.group='idle';x.poseTime=0 end})do
    s=scenario();setup(s);assert(not s.tick(.05));assert(s.rolls==0 and s.a.ai)
end
for _,kind in ipairs({2,3,4,5,6})do s=scenario();s.weapon.record.type=kind;assert(not s.tick(.05) and s.rolls==0)end
for _,direction in ipairs({'chop','slash','thrust'})do s=scenario();s.poseDirection=direction;assert(s.tick(.01))end
-- Three observers watching the same player. Check the real evasion decision
-- and ensure a late native clock under the owned visual cannot fake a windup.
do
    local actors={scenario(),scenario(),scenario()}
    local playerType={}
    local visible={id='player',type=playerType}
    local appearance={race='dunmer',model='',isMale=false}
    local thirdPerson=true
    local function prepare(x)
        x.target=visible
        x.context.target=visible
        x.types.Player=playerType
        x.types.NPC={objectIsInstance=function(t)return t.type==playerType end,
            record=function()return appearance end,isWerewolf=function()return x.transformed or false end}
        x.anim.hasBone=function(_,bone)assert(bone=='RqShieldInTransit');return thirdPerson end
        x.nativeTime=.2
        x.anim.getCurrentTime=function(_,g)
            if g=='weapononehand' then return x.nativeTime end
            return .2
        end
        x.lookups=0
        x.anim.getTextKeyTime=function(_,key)
            x.lookups=x.lookups+1
            if key=='weapononehand: chop start' then return 0 end
            if key=='weapononehand: chop max attack' then return .6 end
            if key=='weapononehand: slash start' then return 1 end
            if key=='weapononehand: thrust start' then return 2 end
            if key=='foreign_attack: slash start' then return .1 end
            if key=='foreign_attack: slash max attack' then return .3 end
            return -1
        end
    end
    local totalReads=0
    for _,x in ipairs(actors) do
        prepare(x)
        x.group='requiemcarryidle'
        for i=1,5 do assert(not x.tick(.2)) end
        assert(x.lookups==0 and x.rolls==0)
        x.group='requiemgroundchopright'
        x.launch()
        near(x.a.fatigue.current,188)
        assert(x.lookups==2 and x.rolls==1)
        totalReads=totalReads+x.lookups
    end
    assert(totalReads==6)
    for _,x in ipairs(actors) do
        x.group='requiemshieldchopleft'
        for i=1,5 do x.action.observe(x.context) end
        assert(x.lookups==2)
        x.nativeTime=-1
        x.action.observe(x.context)
        assert(x.lookups==2)
    end
    local x=actors[1]
    x.nativeTime=.2
    for _,change in ipairs({
        function()appearance.model='replacer.nif' end,
        function()x.transformed=true end,
        function()x.target={id='other',type=playerType};x.context.target=x.target end,
        function()x.action.recover(x.action.save()) end,
        function()thirdPerson=false end,
        function()thirdPerson=true end,
    }) do
        local before=x.lookups
        change();x.action.observe(x.context)
        assert(x.lookups==before+2,'reused obsolete visible bank')
    end
    local foreign=scenario()
    prepare(foreign)
    foreign.group='foreign_attack'
    foreign.launch()
    assert(foreign.rolls==1 and foreign.count('EVADE_START')==1)
    local recovery=scenario()
    prepare(recovery)
    recovery.group='requiemshieldchopright';recovery.nativeTime=.9
    for i=1,5 do assert(not recovery.tick(.2)) end
    assert(recovery.rolls==0)
    print('PASS three observers: 0 marker reads for 15 carry samples, 6 cold reads and 0 repeat reads for three evasions')
end
-- Real observer cadence: sample the visible pose every0.20s, update locomotion every frame.
s=scenario();s.tick(.01)
for _=1,3 do s.tick(.05,false)end
assert(s.count('EVADE_START')==1 and s.reads==1,'reaction uses fresh copied sight between observer polls')
s=scenario();s.anim.getActiveGroup=function()error('unavailable model')end
for _=1,4 do assert(not s.tick(.05))end
assert(s.count('EVADE_CUE_ERROR')==1 and s.a.ai,'pose failure is bounded and yields native/parent behavior')
-- Rejection is consumed once per windup, never rerolled while holding or reacquiring sight.
s=scenario();s.roll=1
for _=1,20 do s.tick(.05)end
assert(s.rolls==1 and s.count('reason=chance')==1)
s.now=s.now+1;s.tick(.05,false);s.tick(.05);assert(s.rolls==1)
s.poseTime=.3;s.tick(.05);s.poseTime=.15;s.tick(.05);assert(s.rolls==2,'new animation cycle may make a new decision')
for _,case in ipairs({{'range',function(x)x.a.position=v(0,209)end},
    {'range',function(x)x.a.position=v(0,180,121)end},{'facing',function(x)x.context.facing=math.pi end},
    {'fatigue',function(x)x.a.fatigue.current=11 end},{'committed-or-busy',function(x)x.canStart=false end}})do
    s=scenario();case[2](s);assert(not s.tick(.05,true,s.canStart))
    assert(s.rolls==0 and s.count('reason='..case[1])==1)
end
s=scenario();s.weapon.record.reach=10;s.a.position=v(0,321);assert(not s.tick(.05),'distance cap applies to long weapons')
s=scenario();s.action.observe(s.context);s.now=.31;assert(not s.tick(.01,false),'stale sight cannot trigger reaction')

-- Pending reaction is interruptible and revalidates the threat before any cost.
for _,change in ipairs({function(x)x.poseTime=.7 end,function(x)x.context.facing=math.pi end,
    function(x)x.context.point=v(0,-600)end,function(x)x.context.turnMemory=true end})do
    s=scenario();s.tick(.01);change(s);s.tick(.13,s.context.turnMemory~=true)
    near(s.a.fatigue.current,200);assert(s.count('EVADE_START')==0 and s.count('EVADE_CANCEL')==1)
end
-- Hold failure must finish the pending action, allowing the parent to release/resume.
s=scenario();s.tick(.01);s.owner=true
local handled,finished=s.tick(.01);assert(not handled and finished and s.count('EVADE_CANCEL')==1)

-- After launch only the frozen leg/face survive a FOV-only loss; no hidden reads or retarget.
s=scenario();s.launch();local reads=s.reads;local frozen=s.paths[1]
s.context.turnMemory=true;s.context.point=v(900,900)
assert(s.action.keepTurnLeg());s.tick(.1,false)
s.tick(.55,false) -- Force a path refresh while the opponent remains unobserved.
assert(s.reads==reads and (s.paths[#s.paths]-frozen):length()==0)
-- An actual reaction/committed action cancels movement rather than dodging through it.
handled,finished=s.tick(.05,false,false);assert(not handled and finished)
for _,failure in ipairs({'blocked','pathFailure'})do
    s=scenario();s[failure]=true;s.tick(.01);s.tick(.13)
    assert(s.a.ai and not s.runner.isOwned() and s.count('reason=route')==1)
    near(s.a.position.x,0);near(s.a.position.y,180)
end

-- Current save: no in-flight replay, same held cue consumed, cooldown retained.
for _,phase in ipairs({'delay','arc','recover'})do
    s=scenario();s.tick(.01)
    if phase~='delay'then s.tick(.13)end
    if phase=='recover'then s.tick(1,false)end
    local cost=s.a.fatigue.current;local saved=s.action.save();local remaining=saved.remaining
    s.action.recover(saved);s.runner.release();assert(not s.action.keepTurnLeg())
    s.tick(.05);near(s.a.fatigue.current,cost);assert(s.count('EVADE_PENDING')==1)
    s.poseTime=.3;s.tick(.01);s.poseTime=.15;s.tick(.01)
    assert(s.count('reason=cooldown')==1 and s.rolls==1)
    s.now=s.now+remaining+1;s.poseTime=.4;s.tick(.01);s.poseTime=.15;s.tick(.01)
    assert(s.count('EVADE_PENDING')==2)
end

-- Actual parent: preempt only unsettled acquisition, then counterattack on one lease.
s=scenario(true);assert(s.tick(.01));s.playing.hit2=true;s.tick(.01,false)
assert(s.count('EVADE_CANCEL | reason=committed-or-reaction')==1,'a new hit reaction interrupts a pending dodge on its first frame')
s=scenario(true);s.poseTime=.7;s.tick(.01);assert(#s.played==0 and not s.a.ai)
s.poseTime=.2;s.tick(.01);assert(s.count('evasion-before-commit')==1)
s.tick(.13);s.move=true;s.poseTime=.7
for _=1,75 do s.tick(.05);if #s.played>0 then break end end
assert(s.count('EVADE_END')==1 and #s.played==1,'side entry returns to an actual bite')
assert(#s.transitions==1 and not s.a.ai,'no native AI gap between dodge and counterattack')
near(s.a.fatigue.current,183)
-- Committed bite and recovery win over a new enemy windup.
for _,recovery in ipairs({false,true})do
    s=scenario(true);s.poseTime=.7
    for _=1,4 do s.tick(.05)end
    assert(#s.played==1)
    if recovery then s.stop()end
    s.poseTime=.2;s.tick(.01)
    assert(s.count('EVADE_PENDING')==0 and s.count('reason=committed-or-busy')==1)
    near(s.a.fatigue.current,195)
end
-- FOV-only memory withdraws pack intent; genuine loss/control/lifecycle cancels and restores ownership.
s=scenario(true);s.launch();assert(s.action.keepTurnLeg());s.tick(.05,false)
assert(s.events[#s.events].data.active==false and not s.a.ai)
s.action.observe(nil);assert(s.a.ai and not s.action.isOwned())
s=scenario(true);s.launch();s.move=true;s.poseTime=.7
for _=1,8 do s.tick(.05)end
assert(#s.events>=2 and s.events[#s.events].data.active==true,'visible evasion refreshes existing pack heartbeat')
for _,change in ipairs({function(x)x.fleeing=true end,function(x)x.a.dead=true end,
    function(x)x.a.swimming=true end,function(x)x.a.immobile=true end,
    function(x)x.active={type='Combat',target={}}end})do
    s=scenario(true);s.launch();change(s);s.tick(.05)
    assert(s.a.ai and not s.action.isOwned(),'native actor state wins over evasion')
end
s=scenario(true);s.launch();s.owner=true;s.a.controls.movement=.77;s.tick(.05)
near(s.a.controls.movement,.77);assert(not s.a.ai and not s.action.isOwned(),'other control owner is never cleared')
s=scenario(true);s.launch();local saved=s.action.save();s.action.recover(saved)
assert(s.a.ai and not s.action.isOwned());s.tick(.05);assert(s.count('EVADE_PENDING')==1)
-- Same movement trial includes blighted hound; its bite/disease stays native.
s=scenario(true,'nix-hound blighted');s.launch();s.move=true;s.poseTime=.7
for _=1,50 do s.tick(.05)end
assert(s.count('EVADE_END')==1 and #s.played==0)
print('PASS: visible melee cue, delayed one-shot side evasion, forward navigation, frozen sight, Fatigue/cooldown/save, committed bite priority and parent counterattack/ownership')
