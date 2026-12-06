-- Shared visible-windup evasion and the actual physical flight runner. Engine
-- pose/physics are model boundaries; native avoidance success is not implied.
local evade=require('scripts.Requiem.predator_evasion')
local runner=require('scripts.Requiem.property_watch_run')
local balance=require('scripts.Requiem.balance_config')
local function copy(t)if type(t)~='table'then return t end;local r={};for k,v in pairs(t)do r[k]=copy(v)end;return r end
local vector={};vector.__index=vector
local function v(x,y,z)return setmetatable({x=x,y=y,z=z or 0},vector)end
function vector.__add(a,b)return v(a.x+b.x,a.y+b.y,a.z+b.z)end
function vector.__sub(a,b)return v(a.x-b.x,a.y-b.y,a.z-b.z)end
function vector.__mul(a,b)if type(a)=='number'then return b*a end;return v(a.x*b,a.y*b,a.z*b)end
function vector:length()return math.sqrt(self.x*self.x+self.y*self.y+self.z*self.z)end
local function near(a,b)assert(math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b))end
local function scenario()
    local s={time=0,yaw=math.pi,pitch=0,reads=0,logs={},goals={},owner=false}
    s.cfg=copy(balance.creatures.predatorTactics.evasion)
    s.cfg.flight=true;s.cfg.chance=1;s.cfg.upwardDistance=100;s.cfg.outwardDistance=140
    s.cfg.maxVerticalDistance=180;s.cfg.movementSpeed=1;s.cfg.reactionSeconds=.1
    s.cfg.moveSeconds=.65;s.cfg.turnDegreesPerSecond=420;s.cfg.recoverySeconds=.1
    s.a={id='flying-racer',position=v(0,180,70),controls={},ATTACK_TYPE={NoAttack=0},ai=true,fatigue={current=150}}
    local a=s.a;a.object=a
    function a:enableAI(value)self.ai=value end
    a.rotation={getYaw=function()return s.yaw end,getPitch=function()return s.pitch end}
    s.target=setmetatable({id='player'}, {__index=function(_,key)
        if key=='position' or key=='rotation' or key=='controls'then error('hidden target '..key)end
    end})
    s.context={target=s.target,point=v(0,0,0),facing=0}
    s.stance=1;s.kind=1;s.poseTime=.2
    local W={TYPE={LongBladeOneHand=1,MarksmanBow=2,MarksmanCrossbow=3,MarksmanThrown=4,Arrow=5,Bolt=6},
        objectIsInstance=function()return true end,record=function()return{type=s.kind,reach=1}end}
    local A={STANCE={Weapon=1,Spell=2},EQUIPMENT_SLOT={CarriedRight=1},
        getStance=function(t)assert(t==s.target);s.reads=s.reads+1;return s.stance end,
        getEquipment=function(t)assert(t==s.target);s.reads=s.reads+1;return{}end,
        stats={dynamic={fatigue=function(actor)return actor.fatigue end}},
        getPathfindingAgentBounds=function()return{halfExtents=v(25,25,35)}end,
        canMove=function()return not s.immobile end,isSwimming=function()return false end}
    local anim={BONE_GROUP={RightArm=4},getActiveGroup=function(t)assert(t==s.target);s.reads=s.reads+1;return'weapononehand'end,
        getCurrentTime=function()s.reads=s.reads+1;return s.poseTime end,
        getTextKeyTime=function(_,key)
            s.reads=s.reads+1
            if key=='weapononehand: chop start'then return .1 end
            if key=='weapononehand: chop max attack'then return .6 end
            return -1
        end}
    local types={Actor=A,Weapon=W}
    local core={getSimulationTime=function()return s.time end,getGMST=function()return 128 end}
    local nearby={findPath=function()error('flight queried ground navmesh')end,
        castRay=function()return{hit=s.wall==true,hitObject=s.wall and{id='wall'}}end}
    local log=function(message)s.logs[#s.logs+1]=message end
    s.run=runner.new(a,nearby,types,{vector3=v},{},balance.creatures.cliffRacers.navigation,
        log,nil,function()return s.owner end)
    local rawUpdate=s.run.update
    s.run.update=function(goal,...)
        s.goals[#s.goals+1]=v(goal.x,goal.y,goal.z)
        return rawUpdate(goal,...)
    end
    s.action=evade.new(a,types,{vector3=v},core,anim,s.cfg,s.run,log,function()return 0 end)
    function s.count(fragment)local n=0;for _,line in ipairs(s.logs)do if line:find(fragment,1,true)then n=n+1 end end;return n end
    function s.step(dt,visible,canStart)
        s.time=s.time+dt
        if visible~=false then s.action.observe(s.context)end
        local handled,finished=s.action.update(s.context,dt,function()return canStart~=false end)
        local c=a.controls
        assert((c.movement or 0)>=0 and (c.movement or 0)<=1 and (c.sideMovement or 0)==0,
            'flying dodge used backward/sideways controls')
        assert(c.use==nil or c.use==0,'flying dodge injected native attack')
        s.yaw=s.yaw+(c.yawChange or 0);s.pitch=s.pitch+(c.pitchChange or 0)
        local direction=v(math.sin(s.yaw)*math.cos(s.pitch),math.cos(s.yaw)*math.cos(s.pitch),-math.sin(s.pitch))
        a.position=a.position+direction*(300*dt*(c.movement or 0))
        return handled,finished
    end
    function s.launch()
        assert(s.step(.01));assert(#s.goals==0 and a.fatigue.current==150)
        assert(s.step(.06));assert(#s.goals==0 and a.fatigue.current==150)
        assert(s.step(.05));assert(s.count('EVADE_START')==1 and #s.goals==1)
    end
    return s
end

-- Read only a freshly visible melee windup. A copied sight pose, not the
-- mutable caller point, selects the one upward/outward forward-flight leg.
local s=scenario()
assert(s.step(.01));local reads=s.reads
s.context.point.x=900;s.context.point.y=900;s.context.facing=math.pi
assert(s.step(.11,false));assert(s.reads==reads,'delay read hidden pose')
local goal=s.goals[1]
assert(goal and goal:length()>180 and goal.z==170 and math.abs(goal.x)>200,
    'escape did not select a frozen upward/sideways destination')
assert(goal.y<300,'escape used caller-mutated hidden point')
near(s.a.fatigue.current,138)
for _=1,25 do s.step(.04,false)end
assert(s.count('EVADE_END')==1 and s.count('EVADE_START')==1 and s.reads==reads)
assert(math.abs(s.a.position.x)>40 and s.a.position.z>100,'actual forward flight failed to leave the attack line and climb')
for _,g in ipairs(s.goals)do assert((g-goal):length()==0,'flight retargeted a frozen evade destination')end
near(s.a.fatigue.current,138)

-- No dodge from a weapon merely being readied, ranged/spell pose, stale sight,
-- a windup not aimed at the actor, a distant attacker or committed own strike.
for _,change in ipairs({function(x)x.poseTime=.7 end,function(x)x.stance=2 end,
    function(x)x.kind=2 end,function(x)x.kind=3 end,function(x)x.kind=4 end,
    function(x)x.context.facing=math.pi end,function(x)x.a.position=v(0,900,70)end})do
    s=scenario();change(s);assert(not s.step(.04));assert(s.count('EVADE_START')==0)
end
s=scenario();assert(not s.step(.04,true,false));assert(s.count('reason=committed-or-busy')==1)
s=scenario();s.action.observe(s.context);s.time=1;assert(not s.step(.01,false))
s=scenario();assert(s.step(.01));s.context.turnMemory=true
assert(not s.step(.11,false) and s.count('reason=windup-ended-or-lost')==1);near(s.a.fatigue.current,150)

-- Physical blockers cancel this attempt without relinquishing the exclusive
-- NoAttack lease; parent lifecycle decides the next flight leg/release.
s=scenario();s.wall=true;s.step(.01)
local finished=false
for _=1,20 do
    local handled,done=s.step(.04)
    if done then finished=true;assert(not handled);break end
end
assert(finished and s.count('reason=route')==1 and s.run.isOwned() and s.run.isBlocked())
assert(s.a.position.x==0 and s.a.position.y==180,'blocked escape moved through an obstacle')
s.run.release();assert(s.a.ai)

-- One decision/cost per held windup; cancellation/load retains consumed cue
-- and cooldown but never replays an in-flight dodge.
s=scenario();s.launch();local saved=s.action.save()
s.action.recover(saved);s.run.release()
for _=1,20 do s.step(.04)end
assert(s.count('EVADE_START')==1 and s.count('EVADE_PENDING')==1)
near(s.a.fatigue.current,138)
s.poseTime=.4;s.step(.01);s.poseTime=.2;s.step(.01)
assert(s.count('reason=cooldown')==1)
print('PASS: shared flying evasion uses fresh delayed melee cues, frozen pose and forward/upward physical escape; blockers, commitment, one-cue/Fatigue/cooldown/save rules hold')
