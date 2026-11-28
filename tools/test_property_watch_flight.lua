-- Actual shared runner, with public controls/physics as model boundaries.
-- This verifies steering/lease/collision contracts, not native flying gameplay.
local runner=require('scripts.Requiem.property_watch_run')
local vector={};vector.__index=vector
local function v(x,y,z)return setmetatable({x=x,y=y,z=z or 0},vector)end
function vector.__add(a,b)return v(a.x+b.x,a.y+b.y,a.z+b.z)end
function vector.__sub(a,b)return v(a.x-b.x,a.y-b.y,a.z-b.z)end
function vector.__mul(a,b)if type(a)=='number'then return b*a end;return v(a.x*b,a.y*b,a.z*b)end
function vector:length()return math.sqrt(self.x*self.x+self.y*self.y+self.z*self.z)end
local function near(a,b)return math.abs(a-b)<1e-7 end
local function scenario()
    local s={owner=false,rayCalls={},logs={},yaw=0,pitch=0}
    s.a={position=v(0,0,100),controls={},ATTACK_TYPE={NoAttack=0},ai=true}
    s.a.object=s.a
    function s.a:enableAI(value)self.ai=value end
    s.a.rotation={getYaw=function()return s.yaw end,getPitch=function()return s.pitch end}
    s.cfg={runEnabled=true,flightEnabled=true,runProgressDistance=2,
        runStuckSeconds=.7,runRetrySeconds=.2,flight={
            turnDegreesPerSecond=90,pitchDegreesPerSecond=60,moveAngleDegrees=30,
            arrivalDistance=8,clearanceRadius=5,lookAheadDistance=60,
            lookAheadSeconds=.5,maxPitchDegrees=60}}
    s.nearby={findPath=function()error('flight asked a ground navigator')end,
        castRay=function(from,to,options)
            s.rayCalls[#s.rayCalls+1]={from=from,to=to,ignore=options.ignore}
            if s.ray then return s.ray(from,to,options)end
            return {hit=false}
        end}
    local types={Actor={getPathfindingAgentBounds=function()return{halfExtents=v(5,5,10)}end,
        canMove=function()return not s.immobile end,isSwimming=function()return false end}}
    s.run=runner.new(s.a,s.nearby,types,{vector3=v},{},s.cfg,
        function(message)s.logs[#s.logs+1]=message end,nil,function()return s.owner end)
    function s.step(goal,dt,scale)
        assert(s.run.update(goal,dt,nil,nil,nil,scale))
        local c=s.a.controls
        s.yaw=s.yaw+c.yawChange;s.pitch=s.pitch+c.pitchChange
        local direction=v(math.sin(s.yaw)*math.cos(s.pitch),math.cos(s.yaw)*math.cos(s.pitch),-math.sin(s.pitch))
        s.a.position=s.a.position+direction*(200*dt*c.movement)
    end
    return s
end

-- Controlled forward movement uses bounded signed pitch, not levitation,
-- strafing or a terrain navmesh. A rising and descending leg both converge.
for _,height in ipairs({300,-100})do
    local s=scenario()
    local goal=v(0,500,height)
    local arrived=false
    for _=1,200 do
        s.step(goal,.05,.7)
        assert(math.abs(s.a.controls.pitchChange)<=math.rad(60)*.05+1e-8)
        assert(math.abs(s.a.controls.yawChange)<=math.rad(90)*.05+1e-8)
        assert(s.a.controls.sideMovement==0 and s.a.controls.use==0 and not s.a.ai)
        if s.run.hasArrived()then arrived=true;break end
    end
    assert(arrived and (s.a.position-goal):length()<=8,'flight did not reach its 3D endpoint')
    assert(not s.run.isBlocked())
    s.run.release();assert(s.a.ai and s.a.controls.pitchChange==0 and s.a.controls.movement==0)
end

-- A goal behind the actor makes it turn on the spot, then fly forwards;
-- movement never goes sideways/backwards and route rays stay local.
local s=scenario()
local goal=v(400,-500,100)
s.step(goal,.1,.5)
assert(s.a.controls.movement==0 and s.a.controls.sideMovement==0)
assert(near(math.abs(s.a.controls.yawChange),math.rad(9)))
local reached=false
for _=1,400 do
    s.step(goal,.05,.5)
    assert(s.a.controls.movement>=0 and s.a.controls.movement<=.5)
    if s.run.hasArrived()then reached=true;break end
end
assert(reached,'turning flight failed to approach the endpoint')
for _,ray in ipairs(s.rayCalls)do
    assert((ray.to-ray.from):length()<=s.cfg.flight.lookAheadDistance+1e-7,
        'flight queried an unbounded distant corridor')
end
s.run.release()

-- Horizontal proximity is insufficient: a high point never counts as arrived.
s=scenario()
assert(s.run.update(v(0,0,300),.1))
assert(not s.run.hasArrived() and s.a.controls.pitchChange<0)
assert(math.abs(s.a.controls.pitchChange)<=math.rad(6)+1e-7)
s.run.hold(.1,v(0,0,-100))
assert(s.a.controls.movement==0 and s.a.controls.pitchChange>0)
s.run.release()

-- A wall/ceiling/floor or failed physical query keeps the NoAttack lease.
-- The throttle cannot silently restore native Combat while blocked.
for _,failure in ipairs({'wall','roof','ground','error','missing'})do
    s=scenario()
    local calls=0
    s.ray=function(from,to)
        calls=calls+1
        if failure=='error'then error('physics unavailable')end
        if failure=='missing'then return nil end
        local blocked=failure=='wall' and calls==1
            or failure=='roof' and to.z>from.z
            or failure=='ground' and to.z<from.z
        return {hit=blocked,hitObject=blocked and {id=failure}or nil,hitPos=to}
    end
    assert(s.run.update(v(0,500,100),.1))
    assert(s.run.isBlocked() and s.run.getFailureReason() and not s.a.ai)
    assert(s.a.controls.movement==0 and s.a.controls.use==0 and s.run.isOwned())
    local before=calls
    assert(s.run.update(v(0,500,100),.05) and calls==before,'blocked retry was not throttled')
    s.ray=nil
    assert(s.run.update(v(0,500,100),.2) and not s.run.isBlocked() and s.a.controls.movement>0)
    s.run.release()
end

-- Intended contact continuation is exact and still checks walls behind it.
local target=setmetatable({id='target'}, {__index=function(_,field)
    if field=='position'then error('runner read hidden opponent transform')end
end})
for _,behind in ipairs({false,true})do
    s=scenario()
    local continuations=0
    s.ray=function(from,to,options)
        if options.ignore==s.a then return {hit=true,hitObject=target,hitPos=from+(to-from)*.5}end
        assert(options.ignore==target,'flight ignored an arbitrary obstacle')
        continuations=continuations+1
        return {hit=behind,hitObject=behind and {id='wall'}or nil,hitPos=to}
    end
    assert(s.run.update(v(0,500,100),.1,nil,nil,target,.8))
    assert(continuations>0 and s.run.isBlocked()==behind)
    assert((s.a.controls.movement==0)==behind and not s.a.ai)
    s.run.release()
end
s=scenario()
s.ray=function(_,to)return{hit=true,hitObject=target,hitPos=to}end
assert(s.run.update(v(0,500,100),.1) and s.run.isBlocked(),
    'unrequested actor was silently crossed')
s.run.release()

-- Native movement failure is bounded, save recovery restores AI, and a new
-- observer owner keeps every cached control byte it wrote before the handoff.
s=scenario()
for _=1,20 do
    s.run.update(v(0,500,100),.1)
    if s.run.isBlocked()then break end
end
assert(s.run.isBlocked() and s.run.getFailureReason()=='no-progress' and not s.a.ai)
s.run.recover(true);assert(s.run.isOwned() and not s.run.hasArrived())
s.run.release();assert(not s.run.isOwned() and s.a.ai)
s=scenario()
assert(s.run.update(v(0,500,100),.1))
s.owner=true
s.a.controls.movement=.123;s.a.controls.pitchChange=.456
assert(not s.run.update(v(0,500,100),.1))
assert(s.a.controls.movement==.123 and s.a.controls.pitchChange==.456 and not s.a.ai,
    'flight release overwrote observer ownership')
print('PASS shared flight runner: signed pitch/forward turns, 3D arrival, local physical corridor and floor/roof clearance, exact contact continuation, safe blocked retries, no-progress, recovery and observer handoff')
