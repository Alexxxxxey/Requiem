-- Real tactic + shared runner + shared attack executor. Sight is sampled;
-- collision and the native-shaped fully pinned attack windup are model bounds.
local cfg=require('scripts.Requiem.balance_config').creatures.cliffRacers
local profiles=require('scripts.Requiem.creature_attack_profiles')
local vector={};vector.__index=vector
local function v(x,y,z)return setmetatable({x=x,y=y,z=z or 0},vector)end
function vector.__add(a,b)return v(a.x+b.x,a.y+b.y,a.z+b.z)end
function vector.__sub(a,b)return v(a.x-b.x,a.y-b.y,a.z-b.z)end
function vector.__mul(a,b)if type(a)=='number'then return b*a end;return v(a.x*b,a.y*b,a.z*b)end
function vector:length()return math.sqrt(self.x*self.x+self.y*self.y+self.z*self.z)end
local function copy(p)return v(p.x,p.y,p.z)end
local function upvalue(fn,key)
    for index=1,100 do
        local name,value=debug.getupvalue(fn,index)
        if name==key then return value end
        if not name then break end
    end
    error('missing actual flight state '..key)
end
local function radius(point,center)return math.sqrt((point.x-center.x)^2+(point.y-center.y)^2)end
local function angle(point,center)return math.atan2(point.y-center.y,point.x-center.x)end
local function wrapped(value)return(value+math.pi)%(2*math.pi)-math.pi end
-- Installed Morrowind xcliffracer.kf text keys, audited read-only.
local startKey,hitKey=6.733333588,7.533333302
local function fixture(targetSpeed,flightSpeed,victimRadius,bodyOffset)
    local s={time=0,yaw=0,pitch=0,serial=0,nextSight=0,point=v(0,0,0),velocity=v(0,targetSpeed,0),
        speed=flightSpeed or 1135,playing={},keys={},ends={},plays={},
        packets={},logs={},phases={},visible=true,bodyStops=0,windupPins=0,starts=0,rayMisses=0,startTimes={},hitTimes={}}
    local cell={};function cell:isInSameSpace(actor)return actor.cell==self end
    local actor={id='pursuit-racer',recordId='cliff racer',position=v(0,-900,300),cell=cell,
        controls={},ATTACK_TYPE={NoAttack=0},rotation={}}
    actor.object=actor;s.actor=actor
    function actor:isValid()return true end
    function actor:enableAI(on)s.nativeAI=on end
    function actor.rotation:getYaw()return s.yaw end
    function actor.rotation:getPitch()return s.pitch end
    setmetatable(actor.rotation,{__mul=function(_,p)
        local forward=v(math.sin(s.yaw)*math.cos(s.pitch),math.cos(s.yaw)*math.cos(s.pitch),-math.sin(s.pitch))
        local right=v(math.cos(s.yaw),-math.sin(s.yaw),0)
        return right*p.x+forward*p.y+v(0,0,p.z)
    end})
    local target=setmetatable({id='pursuit-target',cell=cell,isValid=function()return true end},
        {__index=function(_,key)if key=='position' or key=='rotation'then error('hidden target read '..key)end end})
    s.target=target
    function target:sendEvent(event,data)
        assert(event=='Requiem_PredatorAttackContact')
        assert((data.hitPos-data.rayOrigin):length()<=cfg.attacks.reach)
        s.packets[#s.packets+1]=data
        s.hitTimes[#s.hitTimes+1]=s.time
    end
    local function bodyRay(from,to)
        local center=s.point+v(0,0,65)
        local d=to-from;local rel=from-center
        local aa=d:length()^2
        if aa==0 then return end
        local dot=rel.x*d.x+rel.y*d.y+rel.z*d.z
        local cc=rel:length()^2-(victimRadius or 35)^2
        if cc<=0 then return end -- Native ray starting inside reports no entry.
        local disc=dot*dot-aa*cc
        if disc<0 then return end
        local t=(-dot-math.sqrt(disc))/aa
        if t>=0 and t<=1 then return from+d*t end
    end
    local nearby={castRay=function(from,to,options)
        if s.wall then return{hit=true,hitObject={},hitPos=(from+to)*.5}end
        local hit
        if options.ignore~=target then hit=bodyRay(from,to) end
        return{hit=hit~=nil,hitObject=hit and target,hitPos=hit}
    end,findPath=function()error('flight requested a ground path')end}
    local fatigue={current=10000}
    local types={Actor={getPathfindingAgentBounds=function()return{halfExtents=v(25,25,35)}end,
        canMove=function()return not s.immobile end,isSwimming=function()return false end,
        isDead=function()return s.dead==true end,getEquipment=function()return nil end,
        EQUIPMENT_SLOT={CarriedRight=1},getCapacity=function()return 100 end,getEncumbrance=function()return 0 end,
        stats={dynamic={fatigue=function()return fatigue end}}}}
    local core={getSimulationTime=function()return s.time end,getGMST=function()return 5 end}
    local I={AI={getActivePackage=function()return{type='Combat',target=target}end,
        isFleeing=function()return false end},AnimationController={
        addTextKeyHandler=function(_,fn)s.keys[#s.keys+1]=fn end,
        addAnimationEndedHandler=function(fn)s.ends[#s.ends+1]=fn end,
        addPlayBlendedAnimationHandler=function(fn)s.plays[#s.plays+1]=fn end,
        playBlendedAnimation=function(group,options)
            for _,fn in ipairs(s.plays)do fn(group,options)end
            s.playing[group]={at=s.time,speed=options.speed};s.starts=s.starts+1
            s.startTimes[#s.startTimes+1]=s.time
        end}}
    local anim={PRIORITY={Weapon=7},BLEND_MASK={All=15},hasGroup=function()return true end,
        getTextKeyTime=function(_,key)return key:find(': hit',1,true) and hitKey or startKey end,
        getCurrentTime=function(_,group)local p=s.playing[group];return p and startKey+(s.time-p.at)*p.speed or nil end,
        getSpeed=function(_,group)local p=s.playing[group];return p and p.speed end,
        isPlaying=function(_,group)return s.playing[group]~=nil end,
        cancel=function(_,group)s.playing[group]=nil end}
    package.loaded['openmw.animation']=anim
    local function log(text)
        s.logs[#s.logs+1]=text
        if text:find('ATTACK_MISS',1,true)then s.rayMisses=s.rayMisses+1 end
    end
    s.runner=require('scripts.Requiem.property_watch_run').new(actor,nearby,types,{vector3=v},{},
        cfg.navigation,log,nil,function()return false end)
    s.attacks=assert(require('scripts.Requiem.predator_attacks').new(actor,nearby,types,{vector3=v},I,core,
        profiles.resolve('cliff racer'),s.runner,function()return false end,log))
    s.tactic=require('scripts.Requiem.cliff_racer_tactics').new(actor,{vector3=v},core,
        cfg.flightTactics,s.runner,s.attacks,log)
    function s.step(count)
        for _=1,count or 1 do
            local dt=.02;s.time=s.time+dt;s.point=s.point+s.velocity*dt
            local previous=copy(actor.position)
            if not s.pauseSight and s.time>=s.nextSight then
                local sightDelta=s.point-actor.position
                local distance=math.sqrt(sightDelta.x^2+sightDelta.y^2)
                local front=distance<.0001 or (math.sin(s.yaw)*sightDelta.x+math.cos(s.yaw)*sightDelta.y)/distance
                    >=math.cos(math.rad(cfg.vision.visualArcDegrees*.5))
                s.freshSight=s.visible and front
                s.serial=s.serial+1
                if s.freshSight then s.observed=copy(s.point)end
                s.nextSight=s.time+.1
            end
            local sample={target=target,point=s.observed or v(0,0,0),serial=s.serial}
            assert(s.tactic.update(sample,dt,true,s.freshSight))
            local c=actor.controls
            assert(c.sideMovement==0 and c.movement>=0 and c.movement<=1 and c.use==0)
            s.yaw=s.yaw+c.yawChange;s.pitch=s.pitch+c.pitchChange
            if s.playing.attack2 then s.windupPins=s.windupPins+1
            else
                local nextPoint=actor.position+actor.rotation*v(0,s.speed*dt*c.movement,0)
                local delta=nextPoint-s.point
                if nextPoint.z+(bodyOffset or 0)>=s.point.z-20 and nextPoint.z+(bodyOffset or 0)<=s.point.z+160
                    and delta.x^2+delta.y^2<((victimRadius or 35)+70)^2 then s.bodyStops=s.bodyStops+1
                else actor.position=nextPoint end
            end
            for group,play in pairs(s.playing)do
                if (s.time-play.at)*play.speed>=hitKey-startKey and not play.hit then
                    play.hit=true
                    for _,fn in ipairs(s.keys)do fn(group,'hit')end
                end
            end
            local phase=s.tactic.state().phase;s.phases[phase]=(s.phases[phase] or 0)+1
            if phase=='clearance'then
                local center=assert(upvalue(s.tactic.update,'clearanceCenter'))
                local goal=s.tactic.state().goal
                if not s.orbit then
                    assert((center-upvalue(s.tactic.update,'point')):length()<1e-6)
                    s.orbit={center=copy(center),at=s.time,initialRadius=radius(actor.position,center),
                        maximumRadius=radius(actor.position,center),path=0,angle=0}
                end
                assert((center-s.orbit.center):length()<1e-6,'orbit center followed fresh target motion')
                assert(math.abs(radius(goal,center)-cfg.flightTactics.clearanceRadius)<1e-6)
                assert(math.abs(goal.z-center.z-cfg.flightTactics.clearanceHeight)<1e-6)
                local lead=wrapped(angle(goal,center)-angle(previous,center))
                assert(math.abs(math.abs(lead)-math.rad(cfg.flightTactics.clearanceStepDegrees))<1e-6,
                    'advancing orbit waypoint became a frozen arrival/hover destination')
                s.orbit.path=s.orbit.path+(actor.position-previous):length()
                s.orbit.angle=s.orbit.angle+wrapped(angle(actor.position,center)-angle(previous,center))
                s.orbit.maximumRadius=math.max(s.orbit.maximumRadius,radius(actor.position,center))
            elseif s.orbit then
                s.orbit.seconds=s.time-s.orbit.at
                s.orbits=s.orbits or{};s.orbits[#s.orbits+1]=s.orbit;s.orbit=nil
            end
        end
    end
    function s.untilAttack()
        for _=1,2000 do
            s.step()
            local status=s.attacks.status()
            if status.active and not status.hit then return status end
        end
        error('pursuit never reached a pending attack')
    end
    function s.count(needle)
        local n=0;for _,line in ipairs(s.logs)do if line:find(needle,1,true)then n=n+1 end end;return n
    end
    return s
end

-- Deliberately separate native-like stationary flight and a slower moving
-- opponent. Centered1135/300 is an existing planning stress (the full observer
-- A/B reproduces it with the previous frozen leg), not a reason to alter Reach.
for _,case in ipairs({{0,1135,20,0},{0,1135,35,0},{120,450,20,0},{120,450,20,144}})do
    local speed,flight,radiusValue,offset=unpack(case)
    local s=fixture(speed,flight,radiusValue,offset)
    s.step(600)
    assert(s.phases.approach and s.starts>0 and s.windupPins>0)
    assert(#s.packets>=2,'wide arc lost repeated physical contacts | target='..speed..' flight='..flight
        ..' radius='..radiusValue..' offset='..offset..' hits='..#s.packets..' phase='..s.tactic.state().phase)
    assert(s.startTimes[1]<6,'first attack exceeded the active approach budget')
    local longest=0
    for i=2,#s.startTimes do longest=math.max(longest,s.startTimes[i]-s.startTimes[i-1])end
    assert(longest<(speed==0 and 6 or 9),'wide moving circuit became a10-20second passive interval')
    assert(not s.phases.circle and not s.phases.align,'admitted combat returned to pre-combat watch/staging')
    assert(s.orbits and #s.orbits>0)
    for _,orbit in ipairs(s.orbits)do
        assert(math.abs(orbit.seconds-cfg.flightTactics.clearanceSeconds)<=.041,'orbit reset its deadline')
        assert(orbit.path>400 and orbit.maximumRadius-orbit.initialRadius>250,
            'wide arc collapsed into an in-place turn or small sidestep')
        assert(math.abs(orbit.angle)>math.rad(15),'radial escape did not progress around the copied center')
    end
    print(string.format('Cliff Racer wide pursuit metrics: flight%d target%d radius%d offset%d hits%d first%.2f maxStartGap%.2f',
        flight,speed,radiusValue,offset,#s.packets,s.hitTimes[1],longest))
end
-- Retain the previous450-speed geometry/motion matrix as regression coverage.
-- The native-like1135/300 planning limit above is not a reason to drop these
-- previously supported180/250/300 cases. Keep their existing24s observation
-- window and approach budget, alongside the stronger copied-center arc checks.
for _,offset in ipairs({0,144})do
    for _,radiusValue in ipairs({20,35})do
        for _,speed in ipairs(radiusValue==35 and offset==0 and {0} or {0,120,180,250,300})do
            local s=fixture(speed,450,radiusValue,offset)
            s.step(1200)
            local details='target='..speed..' flight=450 radius='..radiusValue..' offset='..offset
                ..' starts='..s.starts..' hits='..#s.packets..' phase='..s.tactic.state().phase
                ..' first='..tostring(s.hitTimes[1])
            assert(s.phases.approach and s.starts>0 and s.windupPins>0,details)
            assert(#s.packets>=2,'previous moving-target coverage stopped repeating contacts | '..details)
            assert(s.startTimes[1]<10,'previous first-attack approach budget regressed | '..details)
            local closingSpeed=s.speed-speed
            assert(closingSpeed>0)
            -- This is the existing matrix budget, not a new flight-speed or
            -- Reach adjustment: allow the configured circuit plus recovery of
            -- the lead opened at the actual relative movement speed.
            local gapLimit=(radiusValue==20 and 4 or 5)+cfg.flightTactics.clearanceSeconds*s.speed/closingSpeed
            local longest=0
            for i=2,#s.startTimes do
                local gap=s.startTimes[i]-s.startTimes[i-1]
                longest=math.max(longest,gap)
                assert(gap<gapLimit,'previous moving-target approach cadence regressed | '..details..' gap='..gap)
            end
            assert(not s.phases.circle and not s.phases.align,'admitted combat returned to pre-combat watch/staging')
            assert(s.orbits and #s.orbits>0)
            for _,orbit in ipairs(s.orbits)do
                assert(math.abs(orbit.seconds-cfg.flightTactics.clearanceSeconds)<=.041,'orbit reset its deadline')
                assert(orbit.path>400 and orbit.maximumRadius-orbit.initialRadius>250,
                    'previous geometry collapsed a wide arc to a small sidestep | '..details)
                assert(math.abs(orbit.angle)>math.rad(15),'previous geometry lost angular progress | '..details)
            end
            print(string.format('Cliff Racer retained450 matrix: target%d radius%d offset%d hits%d first%.2f maxStartGap%.2f',
                speed,radiusValue,offset,#s.packets,s.hitTimes[1],longest))
        end
    end
end
local tooFast=fixture(600,450)
tooFast.step(1000)
assert(tooFast.phases.approach and tooFast.starts==0 and #tooFast.packets==0,
    'unreachable motion was clamped into an apparently valid strike')

for _,case in ipairs({'stop','turn'})do
    local s=fixture(250,nil,20);s.untilAttack()
    local frozen=copy(s.tactic.state().goal);local starts=s.starts
    s.velocity=case=='stop' and v(0,0,0) or v(-250,0,0)
    s.step(4)
    assert(s.tactic.state().phase=='attack' and s.starts==starts,
        'a visible '..case..' discarded the real windup to roll a new attack')
    assert((s.tactic.state().goal-frozen):length()<1e-6,'the committed strike homed toward a changed sight point')
    s.step(12)
    assert(s.starts==starts and not s.playing.attack2 and #s.packets<=1,
        'consumed contact replayed before its authorized moving circuit')
    assert(not s.phases.circle and not s.phases.align,'target speed change discarded the admitted combat episode')
end
for _,case in ipairs({'lost-sight','wall','load'})do
    local s=fixture(250,nil,20);s.untilAttack();local starts=s.starts
    if case=='lost-sight'then s.visible=false;s.step(30)
    elseif case=='wall'then s.wall=true;s.step(25)
    else
        local saved=s.tactic.save();s.tactic.recover(saved)
        assert(not s.tactic.state().committed and not s.playing.attack2)
        for _,fn in ipairs(s.keys)do fn('attack2','hit')end
    end
    assert(#s.packets==0 and not s.playing.attack2,case..' left an old physical contact alive')
    assert(s.starts==starts,case..' replayed the windup')
    if case=='wall'then
        assert(s.runner.isOwned() and not s.nativeAI and s.actor.controls.use==0,
            'flight obstruction handed native AI an attack opportunity')
    end
end
local stale=fixture(250,nil,20);stale.step(2);stale.pauseSight=true;stale.step(50)
assert(stale.starts==0 and stale.tactic.state().phase=='reacquire',
    'stale cached sight authorized a new attack or restored combat circles')
local jump=fixture(250,nil,20);jump.step(2)
local before=copy(jump.actor.position)
jump.point=jump.point+v(10000,0,0);jump.nextSight=jump.time;jump.step()
assert(jump.starts==0 and (jump.actor.position-before):length()<=jump.speed*.02,
    'a discontinuous fresh sample created a fake intercept or moved the actor by teleport')

-- A late fast sidestep still wins. The controller cannot read the new live
-- point before the next actual sight poll, and the single physical ray may miss.
local dodge=fixture(250,nil,20);dodge.untilAttack()
while (dodge.attacks.status().secondsToHit or 0)>cfg.attacks.swoop.movingWindupSeconds/2 do dodge.step()end
dodge.pauseSight=true;dodge.velocity=v(1500,0,0)
local attempts=dodge.starts;dodge.step(6)
assert(dodge.rayMisses>0 and #dodge.packets==0 and dodge.starts==attempts,
    'a committed strike homed/retried or dealt damage without its strict physical ray')
print('Cliff Racer wide pursuit: PASS (real240deg sampled sight, runner/executor, actual key clock/fullbody pin, strict120 hits, moving750-radius circuit around immutable copied center, radial/angular progress, fixed2.30s deadline, repeat contacts, stop/turn commitment, hidden/stale/jump/wall/load and late physical dodge)')
