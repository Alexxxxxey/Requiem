-- Actual flying tactic and shared runner. Public controls, physical rays and
-- animation/contact timing are model boundaries, not native gameplay proof.
local runnerFactory=require('scripts.Requiem.property_watch_run')
local tacticFactory=require('scripts.Requiem.cliff_racer_tactics')
local balance=require('scripts.Requiem.balance_config').creatures.cliffRacers
local vector={};vector.__index=vector
local function v(x,y,z)return setmetatable({x=x,y=y,z=z or 0},vector)end
function vector.__add(a,b)return v(a.x+b.x,a.y+b.y,a.z+b.z)end
function vector.__sub(a,b)return v(a.x-b.x,a.y-b.y,a.z-b.z)end
function vector.__mul(a,b)if type(a)=='number'then return b*a end;return v(a.x*b,a.y*b,a.z*b)end
function vector:length()return math.sqrt(self.x*self.x+self.y*self.y+self.z*self.z)end
local function close(a,b)return(a-b):length()<1e-7 end
local function copy(p)return v(p.x,p.y,p.z)end
local function sideFor(id)
    local hash=0;for i=1,#id do hash=hash+string.byte(id,i)end
    return hash%2==0 and 1 or -1
end
local function radius(point,center)
    local d=point-center;return math.sqrt(d.x*d.x+d.y*d.y)
end
local function angle(point,center)return math.atan2(point.y-center.y,point.x-center.x)end
local function angleStep(before,after)
    local d=after-before
    while d>math.pi do d=d-2*math.pi end
    while d< -math.pi do d=d+2*math.pi end
    return d
end
local function orbitGoal(position,center,id)
    local theta=angle(position,center)+math.rad(balance.flightTactics.clearanceStepDegrees)*sideFor(id)
    return center+v(math.cos(theta)*balance.flightTactics.clearanceRadius,
        math.sin(theta)*balance.flightTactics.clearanceRadius,balance.flightTactics.clearanceHeight)
end
package.loaded['openmw.animation']={isPlaying=function(actor,group)return actor.reaction==group end}
local function scenario(speed,id,options)
    options=options or{}
    local s={speed=speed or 300,yaw=math.pi,pitch=0,time=0,events={},strikes=0,hits=0,cancels={}}
    s.actor={id=id or 'racer',position=v(0,700,300),controls={},ATTACK_TYPE={NoAttack=0},ai=true}
    local a=s.actor;a.object=a
    function a:enableAI(value)self.ai=value end
    a.rotation={getYaw=function()return s.yaw end,getPitch=function()return s.pitch end}
    setmetatable(a.rotation,{__mul=function(_,p)
        local forward=v(math.sin(s.yaw)*math.cos(s.pitch),math.cos(s.yaw)*math.cos(s.pitch),-math.sin(s.pitch))
        local right=v(math.cos(s.yaw),-math.sin(s.yaw),0)
        return right*p.x+forward*p.y+v(0,0,p.z)
    end})
    s.target=setmetatable({id='target'}, {__index=function(_,key)
        if key=='position' or key=='rotation'then error('tactic read hidden target '..key)end
    end})
    s.point=v(0,0,0);s.fresh=true;s.combat=true
    local function bodyRay(from,to)
        -- Rays see the opponent's own body, while movement below includes the
        -- combined two-body radius. Starting inside has Bullet's no-entry rule.
        local d=to-from
        local aa=d.x*d.x+d.y*d.y
        local cc=from.x*from.x+from.y*from.y-60^2
        if aa<=0 or cc<=0 then return nil end
        local bb=2*(from.x*d.x+from.y*d.y)
        local discriminant=bb*bb-4*aa*cc
        if discriminant<0 then return nil end
        local t=(-bb-math.sqrt(discriminant))/(2*aa)
        if t<0 or t>1 then return nil end
        local p=from+d*t
        return p.z>=-20 and p.z<=160 and p or nil
    end
    local nearby={castRay=function(from,to,rayOptions)
        if s.obstacle then return{hit=true,hitObject={id='wall'},hitPos=to}end
        if options.bodyCollision and rayOptions.ignore~=s.target then
            local hit=bodyRay(from,to)
            if hit then return{hit=true,hitObject=s.target,hitPos=hit}end
        end
        return{hit=false}
    end,findPath=function()error('flying tactic requested ground navmesh')end}
    local types={Actor={getPathfindingAgentBounds=function()return{halfExtents=v(25,25,35)}end,
        canMove=function()return true end,isSwimming=function()return false end}}
    local log=function(message)s.events[#s.events+1]={text=message,time=s.time,position=copy(a.position)}end
    s.runner=runnerFactory.new(a,nearby,types,{vector3=v},{},balance.navigation,log,nil,function()return false end)
    local attack
    s.attacks={
        flightPlan=function()return{secondsToHit=.25,speed=1}end,
        canFlightContact=function()
            return options.bodyCollision and bodyRay(a.position,
                a.position+a.rotation*v(0,balance.attacks.reach,0))~=nil
        end,
        cancel=function(reason)
            s.cancels[#s.cancels+1]=reason
            if reason=='flight-contact-consumed'then s.passClipCancels=(s.passClipCancels or 0)+1 end
            if attack then attack.active=false;attack.cancelled=true end
        end,
        updateFlight=function(context,dt)
            if not attack or not attack.active then return false end
            if not context.fresh then attack.active=false;attack.cancelled=true;return false end
            attack.elapsed=attack.elapsed+dt
            if attack.elapsed>=.25 and not attack.hit then
                attack.hit=true
                attack.connected=not options.bodyCollision or bodyRay(a.position,
                    a.position+a.rotation*v(0,balance.attacks.reach,0))~=nil
                if attack.connected then s.hits=s.hits+1 end
            end
            if attack.elapsed>=(options.pinFollowThrough and 5 or .5)then attack.active=false end
            return attack.active
        end,
        strike=function(context)
            assert(s.runner.isOwned() and context.fresh and context.target==s.target)
            assert(not attack or not attack.active,'overlapping flying strike')
            s.strikes=s.strikes+1
            s.strikePoint=copy(context.point)
            s.strikeDistance=(a.position-s.tactic.state().goal):length()
            attack={active=true,elapsed=0,hit=false,connected=false}
            return true
        end,
        status=function()return attack or{active=false,hit=false,connected=false}end,
    }
    s.tactic=tacticFactory.new(a,{vector3=v},{getSimulationTime=function()return s.time end},
        balance.flightTactics,s.runner,s.attacks,log)
    function s.step(dt)
        dt=dt or .04;s.time=s.time+dt
        assert(s.tactic.update({target=s.target,point=copy(s.point)},dt,s.combat,s.fresh))
        local c=a.controls
        assert(c.sideMovement==0 and c.movement>=0 and c.movement<=1 and c.use==0,
            'flying tactic emitted sideways/backwards/native attack controls')
        s.yaw=s.yaw+c.yawChange;s.pitch=s.pitch+c.pitchChange
        local direction=v(math.sin(s.yaw)*math.cos(s.pitch),math.cos(s.yaw)*math.cos(s.pitch),-math.sin(s.pitch))
        local nextPosition=a.position+direction*(s.speed*dt*c.movement)
        if options.pinFollowThrough and attack and attack.active then
            local field=attack.hit and 'followThroughPinnedFrames' or 'windupPinnedFrames'
            s[field]=(s[field] or 0)+1
        elseif options.bodyCollision and nextPosition.z>=-20 and nextPosition.z<=160
            and nextPosition.x^2+nextPosition.y^2<120^2 then
            -- Native collision cannot move through the combined body footprint.
            s.bodyStops=(s.bodyStops or 0)+1
        else a.position=nextPosition end
        return s.tactic.state()
    end
    function s.untilState(wanted,limit)
        for _=1,limit or 1800 do
            local state=s.step()
            if state.phase==wanted then return state end
        end
        error('flight failed to reach '..wanted..' at model speed '..s.speed
            ..'; phase='..s.tactic.state().phase..'; strikes='..s.strikes)
    end
    return s
end

-- Sound alone neither invents a flight route nor admits a first attack.
local heard=scenario(300);heard.fresh=false;heard.combat=false
for _=1,100 do heard.step()end
assert(heard.tactic.state().goal==nil and heard.actor.controls.movement==0 and heard.strikes==0)
heard.fresh=true;local watched=heard.step()
assert(watched.phase=='circle' and watched.goal)
local watchDelta=watched.goal-heard.point
assert(math.abs(math.sqrt(watchDelta.x^2+watchDelta.y^2)-balance.flightTactics.watchRadius)<1e-7
    and balance.flightTactics.watchRadius>balance.profiles.normal.attackDistance)
for _=1,100 do heard.step()end
assert(heard.strikes==0,'a watch orbit admitted its own attack')
heard.tactic.cancel('end');heard.runner.release()

for _,speed in ipairs({200,300,1135})do
    local s=scenario(speed)
    s.untilState('attack')
    assert(s.strikes==1 and s.tactic.state().committed,'close approach did not select its one real animation')
    local frozen=copy(s.tactic.state().goal)
    for _=1,3 do
        assert(s.step().phase=='attack' and close(s.tactic.state().goal,frozen),'committed strike goal retargeted')
    end
    s.untilState('clearance');assert(s.hits==1 and s.passClipCancels==1)
    local clearanceStart=copy(s.actor.position);local center=copy(s.point)
    local started=s.time;local angular=0;local maximumRadius=radius(clearanceStart,center)
    while s.tactic.state().phase=='clearance' do
        local expected=orbitGoal(s.actor.position,center,s.actor.id)
        assert((expected-s.actor.position):length()>balance.navigation.flight.arrivalDistance,
            'advancing combat goal entered the runner arrival hold')
        local before=angle(s.actor.position,center)
        local phase=s.step()
        angular=angular+angleStep(before,angle(s.actor.position,center))*sideFor(s.actor.id)
        maximumRadius=math.max(maximumRadius,radius(s.actor.position,center))
        if phase.phase=='clearance'then
            assert(close(phase.goal,expected),'combat orbit stopped advancing around its copied center')
        end
    end
    assert(s.time-started>=balance.flightTactics.clearanceSeconds-1e-7
        and s.time-started<=balance.flightTactics.clearanceSeconds+.08,'combat orbit exceeded its finite deadline')
    assert((s.actor.position-clearanceStart):length()>balance.flightTactics.clearanceRadius*.3,
        'combat orbit only turned near the contact instead of flying a broad arc')
    assert(maximumRadius>balance.flightTactics.clearanceRadius*.4 and angular>math.rad(25),
        'combat orbit lacked actual outward/angular progress')
    assert(s.tactic.state().phase=='approach','contact returned to a distant combat orbit/alignment')
    s.untilState('attack');assert(s.strikes==2,'short clearance failed to resume attack pressure')
    s.tactic.cancel('lifecycle');s.runner.release()
    assert(s.tactic.state().phase=='circle' and not s.tactic.state().committed and s.actor.ai)
end

-- Arriving at a former waypoint advances the arc rather than hovering or
-- ending it early. The total stage clock must not restart when the goal advances.
local arrived=scenario(300);arrived.untilState('clearance')
local previousGoal=copy(arrived.tactic.state().goal);local center=copy(arrived.point);local started=arrived.time
arrived.actor.position=copy(previousGoal)
local advanced=arrived.step()
assert(advanced.phase=='clearance' and (advanced.goal-previousGoal):length()>balance.navigation.flight.arrivalDistance,
    'reached combat waypoint remained a stationary hold')
local from=copy(arrived.actor.position)
for _=1,20 do
    local expected=orbitGoal(arrived.actor.position,center,arrived.actor.id)
    local state=arrived.step()
    assert(state.phase=='clearance' and close(state.goal,expected),'arc lost its copied-center geometry')
    assert(arrived.strikes==1 and arrived.hits==1,'combat orbit launched another attack')
end
assert((arrived.actor.position-from):length()>5,'arrived waypoint produced turning without forward flight')
arrived.untilState('approach')
assert(arrived.time-started<=balance.flightTactics.clearanceSeconds+.04+1e-7,
    'advancing combat waypoints restarted the total orbit deadline')
arrived.tactic.cancel('end');arrived.runner.release()

-- Self-FOV sight loss can finish only this finite copied-center circuit, then
-- reacquires the copied target; it never follows a new hidden center or attacks.
local hiddenOrbit=scenario(300);hiddenOrbit.untilState('clearance')
center=copy(hiddenOrbit.point);started=hiddenOrbit.time
from=copy(hiddenOrbit.actor.position);hiddenOrbit.fresh=false;hiddenOrbit.point=v(10000,10000,10000)
while hiddenOrbit.tactic.state().phase=='clearance' do
    local expected=orbitGoal(hiddenOrbit.actor.position,center,hiddenOrbit.actor.id)
    local state=hiddenOrbit.step()
    if state.phase=='clearance'then assert(close(state.goal,expected),'hidden evidence moved the combat orbit center')end
    assert(hiddenOrbit.strikes==1 and hiddenOrbit.hits==1,'hidden circuit started another contact')
end
assert(hiddenOrbit.tactic.state().phase=='reacquire'
    and hiddenOrbit.time-started<=balance.flightTactics.clearanceSeconds+.04+1e-7)
assert((hiddenOrbit.actor.position-from):length()>balance.flightTactics.clearanceRadius*.3,
    'brief sight loss froze the committed orbit into a stationary spin')
hiddenOrbit.tactic.cancel('end');hiddenOrbit.runner.release()
local interrupted=scenario(300);interrupted.untilState('clearance')
interrupted.tactic.recover(interrupted.tactic.save());interrupted.runner.release()
assert(interrupted.tactic.state().phase=='circle' and interrupted.tactic.state().goal==nil,
    'current load retained a transient combat orbit')

-- Full-body follow-through must be cancelled after the single consumed Hit;
-- otherwise its root motion pins the whole short clearance instead of flying.
local pinned=scenario(300,'pinned-racer',{bodyCollision=true,pinFollowThrough=true})
pinned.untilState('attack');pinned.untilState('clearance')
local from=copy(pinned.actor.position)
assert(pinned.passClipCancels==1 and pinned.windupPinnedFrames>0 and not pinned.followThroughPinnedFrames,
    'owned follow-through kept the physical flyer pinned')
pinned.untilState('approach')
assert((pinned.actor.position-from):length()>5,'physical short clearance had no displacement')
assert(pinned.hits==1 and pinned.strikes==1,'one consumed contact replayed while clearing the body')
pinned.tactic.cancel('end');pinned.runner.release()

-- Fresh observed motion can change approach, never the selected windup or its
-- circuit center after it begins. The common executor decides whether the Hit lands.
local moving=scenario(300);moving.untilState('attack')
local goal=copy(moving.tactic.state().goal);moving.point=v(1000,1000,400)
for _=1,3 do assert(close(moving.step().goal,goal),'new sight homed a committed attack')end
moving.untilState('clearance');center=copy(moving.point)
moving.point=v(-2000,0,100)
for _=1,3 do
    local expected=orbitGoal(moving.actor.position,center,moving.actor.id)
    local state=moving.step()
    if state.phase=='clearance'then assert(close(state.goal,expected),'new sight homed the committed combat circuit')end
end
moving.tactic.cancel('end');moving.runner.release()

local hidden=scenario(300);hidden.untilState('attack');hidden.fresh=false
for _=1,100 do hidden.step()end
assert(hidden.hits==0 and hidden.strikes==1 and hidden.tactic.state().phase=='reacquire',
    'sight loss retained a contact or returned admitted combat to an idle orbit')
assert(hidden.actor.controls.movement==0,'last-known reacquisition kept following a hidden trajectory')
hidden.tactic.cancel('end');hidden.runner.release()

local blocked=scenario(300);blocked.step();blocked.obstacle=true
local state=blocked.step()
assert(state.phase=='blocked' and blocked.runner.isOwned() and not blocked.actor.ai
    and blocked.actor.controls.movement==0 and blocked.actor.controls.use==0)
blocked.obstacle=false;blocked.tactic.cancel('end');blocked.runner.release()
local reaction=scenario(300);reaction.untilState('attack');reaction.actor.reaction='hit1'
state=reaction.step()
assert(state.phase=='recover' and not state.committed and reaction.hits==0
    and reaction.cancels[#reaction.cancels]=='flight-hit-reaction')
reaction.actor.reaction=nil;reaction.tactic.cancel('lifecycle');reaction.runner.release()
assert(reaction.tactic.state().goal==nil and reaction.actor.ai)
print('PASS actual Cliff Racer tactic/runner: watch-only circle, close Hit, frozen windup, broad angular/radial combat flight, advancing waypoints without hover, bounded repeat, hidden reacquisition and reaction/lifecycle cleanup')
