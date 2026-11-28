-- Actual shared navigation runner. Native status values match OpenMW0.51;
-- pathfinding and physics are boundaries, not a native gameplay test.
local runner=require('scripts.Requiem.property_watch_run')
local vector={};vector.__index=vector
local function v(x,y,z)return setmetatable({x=x,y=y,z=z or 0},vector)end
function vector.__add(a,b)return v(a.x+b.x,a.y+b.y,a.z+b.z)end
function vector.__sub(a,b)return v(a.x-b.x,a.y-b.y,a.z-b.z)end
function vector.__mul(a,b)if type(a)=='number'then return b*a end;return v(a.x*b,a.y*b,a.z*b)end
function vector:length()return math.sqrt(self.x*self.x+self.y*self.y+self.z*self.z)end
local function scenario(allow,validator)
    local s={queries=0,logs={},status=1,endpoint=v(0,200),validationCalls=0}
    s.a={position=v(0,0),controls={},ATTACK_TYPE={NoAttack=0},ai=true}
    s.a.object=s.a
    s.a.rotation={inverse=function(a)return a end}
    setmetatable(s.a.rotation,{__mul=function(_,point)return point end})
    function s.a:enableAI(value)self.ai=value end
    local types={Actor={canMove=function()return true end,isSwimming=function()return false end,
        getPathfindingAgentBounds=function()return{halfExtents=v(5,5,10)}end}}
    local nearby={NAVIGATOR_FLAGS={Walk=1,UsePathgrid=8},
        FIND_PATH_STATUS={Success=0,PartialPath=1,NavMeshNotFound=2},
        findPath=function(from,destination)
            s.queries=s.queries+1;s.destination=destination
            return s.status,{s.firstNode or from,s.status==0 and destination or s.endpoint}
        end,castRay=function(from,to,options)
            if options.collisionType then
                s.floorQueries=(s.floorQueries or 0)+1
                s.floorRayEnd=to
                if s.floorZ and s.floorZ>=math.min(from.z,to.z) and s.floorZ<=math.max(from.z,to.z) then
                    return {hit=true,hitPos=v(from.x,from.y,s.floorZ)}
                end
            end
            return{hit=false}
        end,
        COLLISION_TYPE={World=1,HeightMap=2,Door=4}}
    s.nearby=nearby
    s.cfg={runEnabled=true,runAllowPartialPaths=allow,travelRetargetDistance=100,
        runPathRefreshSeconds=1,runPathPointDistance=10,runPathDestinationTolerance=20,
        runProgressDistance=5,runStuckSeconds=.7,runRetrySeconds=1,
        runTurnDegreesPerSecond=360,runMoveAngleDegrees=25,runHoldOnArrival=true}
    local checked=validator and function(endpoint,destination)
        s.validationCalls=s.validationCalls+1
        return validator(endpoint,destination)
    end
    s.run=runner.new(s.a,nearby,types,{vector3=v},{},s.cfg,function(message)
        s.logs[#s.logs+1]=message
    end,nil,function()return false end,checked)
    return s
end
local requested=v(0,1000)
local s=scenario(true,function(endpoint,destination)
    assert(endpoint.y==200 and destination.y==1000)
    return endpoint.y>=80
end)
assert(s.run.update(requested,.1) and not s.a.ai and s.a.controls.movement==1)
assert(s.a.controls.run and s.a.controls.use==0 and s.validationCalls==1)
for _,y in ipairs({20,40,60,80})do
    s.a.position=v(0,y);assert(s.run.update(requested,.1))
    assert(s.queries==1,'reachable endpoint replaced the original retarget fingerprint')
end
s.a.position=v(0,200);assert(s.run.update(requested,.1))
assert(s.run.hasArrived() and s.a.controls.movement==0 and not s.a.ai,
    'partial arrival still tries to reach the unreachable requested destination')
assert(s.run.release() and s.a.ai and not s.run.isOwned())

-- Both gates are mandatory. Unsafe/throwing validation remains a bounded
-- failure, and no other native status can be accepted as a partial route.
for _,case in ipairs({'disabled','missing','unsafe','throws','no-navmesh'})do
    local fn=function()return true end
    if case=='missing'then fn=nil
    elseif case=='unsafe'then fn=function()return false end
    elseif case=='throws'then fn=function()error('invalid endpoint')end end
    s=scenario(case~='disabled',fn)
    if case=='no-navmesh'then s.status=2 end
    assert(not s.run.update(requested,.1) and s.a.ai and not s.run.isOwned(),case)
    if case=='disabled'or case=='missing'or case=='no-navmesh'then assert(s.validationCalls==0)end
    local queries=s.queries
    s.run.update(requested,.1);assert(s.queries==queries,'failed partial bypasses retry cooldown')
end

-- Success keeps the original destination and never invokes partial policy.
s=scenario(true,function()error('successful full path must not call partial validator')end)
s.status=0;assert(s.run.update(requested,.1));assert(s.validationCalls==0)
s.a.position=v(0,200);assert(s.run.update(requested,.1) and not s.run.hasArrived())
s.a.position=v(0,1000);assert(s.run.update(requested,.1) and s.run.hasArrived())
s.run.release()

-- A changed original goal and the normal refresh interval still replan.
s=scenario(true,function()return true end)
assert(s.run.update(requested,.1));s.a.position=v(0,20)
assert(s.run.update(v(0,1200),.1) and s.queries==2)
s.a.position=v(0,40);assert(s.run.update(v(0,1200),1) and s.queries==3)
s.run.release()

-- Failure-only diagnostics capture the state that actually failed, rather
-- than the native controls cache sampled by another script a frame later.
s=scenario(true,function()return true end)
assert(s.run.update(requested,.1))
for _=1,10 do s.run.update(requested,.1)end
assert(not s.run.isOwned() and s.a.ai)
local failures=0
for _,message in ipairs(s.logs)do
    if message:find('RUN_FALLBACK | reason=no-progress',1,true)then
        failures=failures+1
        for _,field in ipairs({'position=(0.0,0.0,0.0)','progressPosition=(0.0,0.0,0.0)',
            'point=(0.0,200.0,0.0)','pathPoint=2','forward=1'})do
            assert(message:find(field,1,true),'missing failure diagnostic '..field)
        end
    end
end
assert(failures==1,'diagnostic repeated on every update')
print('PASS actual shared runner accepts only explicitly validated PartialPath, tracks reachable arrival versus original retarget, keeps native full/default/unsafe routes and retry cleanup, and emits exact no-progress state only on failure')

-- Tight close-combat XY arrival must not reuse its4-unit tolerance for the
-- ordinary navmesh/root height discrepancy. A real downward floor witness
-- permits the separate30-unit vertical tolerance, never another floor.
local function closeFloor(vertical,node)
    local f=scenario(false)
    f.status=0;f.firstNode=node or v(0,0,10);f.floorZ=0
    f.cfg.runGroundPointArrival=true
    f.cfg.runPathPointDistance=4;f.cfg.runPathDestinationTolerance=4
    f.cfg.runGroundPointVerticalTolerance=vertical
    return f
end
s=closeFloor(30)
assert(s.run.update(v(0,200),.1) and s.a.controls.movement==1 and not s.a.ai)
assert(s.floorQueries==1 and s.floorRayEnd.z==-20,
    'close node failed to probe down to the physical floor with its own vertical tolerance')
for _,message in ipairs(s.logs) do
    assert(not message:find('zero-horizontal-distance',1,true),'validated elevated first node was not consumed')
end
s.run.release()

s=closeFloor(nil)
assert(not s.run.update(v(0,200),.1) and s.a.ai)
assert(s.floorQueries==1 and s.floorRayEnd.z==6,'default consumer changed its former4-unit vertical rule')
assert(s.logs[#s.logs]:find('zero-horizontal-distance',1,true))

s=closeFloor(30,v(4,0,10))
assert(s.run.update(v(0,200),.1) and s.a.controls.movement==1 and s.floorQueries==1)
s.run.release()
s=closeFloor(30,v(4.01,0,10))
assert(s.run.update(v(0,200),.1) and s.a.controls.movement==0 and not s.floorQueries,
    'larger vertical tolerance widened the exact4-unit horizontal arrival radius')
s.run.release()

for _,z in ipairs({100,-100}) do
    s=closeFloor(30,v(0,0,z))
    assert(not s.run.update(v(0,200),.1) and s.a.ai and not s.run.isOwned(),
        'close route skipped an unrelated elevated/lower floor '..z)
    assert(s.logs[#s.logs]:find('zero-horizontal-distance',1,true))
end
print('PASS actual shared runner independently verifies4-unit XY and30-unit physical-ground tolerance; default4 and unrelated floors remain rejected')

-- Only an explicit contact opponent may lie across this caller's approach.
-- Other callers retain their original all-actors obstruction policy. The
-- continuation ray must still prove the remainder clear behind the opponent.
local contactTarget=setmetatable({recordId='player',id='contact-target'},
    {__index=function(_,key)
        if key=='position' or key=='getBoundingBox' then error('runner read hidden target '..key) end
    end})
local other={recordId='other actor',id='other-actor'}
local wall={recordId='stone wall',id='wall'}
local door={recordId='door',id='door'}
local function contactRoute(first,second)
    local f=scenario(false)
    f.status=0;f.rays={};f.continuations=0
    f.nearby.castRay=function(from,to,options)
        f.rays[#f.rays+1]={from=from,to=to,ignore=options.ignore}
        if options.ignore==f.a then
            local result=first or contactTarget
            return {hit=true,hitObject=result,hitPos=from+(to-from)*.8}
        end
        assert(options.ignore==contactTarget,'continuation ignored another actor')
        f.continuations=f.continuations+1
        local previous=f.rays[#f.rays-1]
        assert(from==(previous.from+(previous.to-previous.from)*.8) or
            (from-(previous.from+(previous.to-previous.from)*.8)):length()<1e-9,
            'continuation must begin at the actual first surface')
        assert(to==previous.to,'continuation changed the original segment end')
        if second=='error' then error('second native ray failed') end
        if second=='missing' then return nil end
        return second and {hit=true,hitObject=second,hitPos=from+(to-from)*.5} or {hit=false}
    end
    return f
end
s=contactRoute()
assert(not s.run.update(v(0,200),.1) and s.a.ai and s.continuations==0,
    'default runner unexpectedly passed through an actor')
s=contactRoute()
assert(s.run.update(v(0,200),.1,nil,nil,contactTarget) and not s.a.ai,table.concat(s.logs,';'))
assert(s.a.controls.movement==1 and s.continuations==3 and #s.rays==6)
for i=1,#s.rays,2 do
    assert(s.rays[i].ignore==s.a and s.rays[i+1].ignore==contactTarget)
end
-- The optional opponent is per call, never a retained route permission or a
-- saved actor exemption. A subsequent ordinary update blocks the same actor.
assert(not s.run.update(v(0,200),.1) and s.a.ai and not s.run.isOwned())

for _,blocker in ipairs({wall,door,other}) do
    s=contactRoute(blocker)
    assert(not s.run.update(v(0,200),.1,nil,nil,contactTarget) and s.a.ai)
    assert(s.continuations==0,'first obstacle before contact target was skipped')
    s=contactRoute(nil,blocker)
    assert(not s.run.update(v(0,200),.1,nil,nil,contactTarget) and s.a.ai)
    assert(s.continuations==1,'obstacle behind contact target was not checked')
end
for _,failure in ipairs({'error','missing'}) do
    s=contactRoute(nil,failure)
    assert(not s.run.update(v(0,200),.1,nil,nil,contactTarget) and s.a.ai and not s.run.isOwned(),failure)
    assert(s.continuations==1)
end
s=contactRoute()
s.nearby.castRay=function(_,_,options)
    assert(options.ignore==s.a,'missing first hit position authorized a second query')
    return {hit=true,hitObject=contactTarget}
end
assert(not s.run.update(v(0,200),.1,nil,nil,contactTarget) and s.a.ai)
print('PASS actual shared runner contact-target opt-in continues only past the exact first actor, rechecks walls/doors/other actors behind it, rejects missing/error witnesses, and retains default/per-call ownership policy')
