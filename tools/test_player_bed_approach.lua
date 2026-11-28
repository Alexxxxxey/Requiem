-- Drive the actual route chooser and motor without moving the player by teleport.
local cfg=require('scripts.Requiem.balance_config').nightRest
local vector={}
local function v(x,y,z)return setmetatable({x=x,y=y,z=z or 0},vector) end
vector.__index={length=function(a)return math.sqrt(a.x*a.x+a.y*a.y+a.z*a.z) end}
vector.__add=function(a,b)return v(a.x+b.x,a.y+b.y,a.z+b.z) end
vector.__sub=function(a,b)return v(a.x-b.x,a.y-b.y,a.z-b.z) end
vector.__mul=function(a,n)return v(a.x*n,a.y*n,a.z*n) end
package.loaded['openmw.util']={vector3=v,normalizeAngle=function(x)return (x+math.pi)%(2*math.pi)-math.pi end,
    clamp=function(x,lo,hi)return math.min(hi,math.max(lo,x)) end}
local actor={position=v(0,20),rotation={getYaw=function()return 0 end},controls={}}
local bounds={halfExtents=v(18,18,32)}
package.loaded['openmw.types']={Actor={getPathfindingAgentBounds=function()return bounds end}}
local closed,nav,gap,centralBlock,badEnd,swept=false,true,false,false,false,false
local near={COLLISION_TYPE={World=1,Door=2,HeightMap=4},NAVIGATOR_FLAGS={Walk=1},FIND_PATH_STATUS={Success=0}}
function near.findPath(start,goal,options)
    assert(start==actor.position and options.agentBounds==bounds)
    if not nav then return 1,{} end
    if badEnd then return 0,{start,v(250,250)} end
    -- A longer route to the geographically closer (north) side.
    return 0,{start,goal.y>0 and v(155,80) or v(25,0),goal}
end
function near.castRay(start,finish,options)
    if options.radius then return {hit=swept} end
    assert(start.x==finish.x and start.y==finish.y and start.z>finish.z)
    return {hit=not gap}
end
package.loaded['openmw.nearby']=near
local standing=true
package.loaded['scripts.Requiem.teleport_safety']={bounds=function()return 35,64,bounds end,safe=function(_,pos)
    if standing and pos.y<0 then return pos end
end}
package.loaded['scripts.Requiem.bed_motion']={
    anchor=function()return v(0,0)end,
    standingKey=function(_,north)return v(0,north and 90 or -90)end,
    aisle=function(_,north,fit)return v(fit.aisleAlong,north and 90 or -90) end,
    fit=function(_,north,_,_,along)return {floorZ=0,north=north,aisleAlong=along} end,
    clearEdge=function(_,north,_,fit)return not (closed and not north or centralBlock and fit.aisleAlong==0) end,
}
local walk=require('scripts.Requiem.bed_approach')
local path=assert(walk.choose(actor,{}))
assert(path.north==false and path.fit.north==false)
closed=true;assert(walk.choose(actor,{}).north==true);closed=false
-- Without navmesh an unobstructed, supported short walk is still possible.
nav=false;assert(walk.choose(actor,{}).north==true)
gap=true;assert(not walk.choose(actor,{}));gap=false
-- A partial navmesh endpoint does not invalidate a supported direct connection.
nav,badEnd=true,true;assert(walk.choose(actor,{}))
swept=true;assert(not walk.choose(actor,{}));swept,badEnd,nav=false,false,false
centralBlock=true
local shifted=assert(walk.choose(actor,{}))
assert(math.abs(shifted.fit.aisleAlong)==24)
-- Prefer the more distant, physically supported aisle for a teleport.
local jump=walk.shortcut(actor,{})
assert(jump.north==false and not jump.fit.returnPosition)
standing=false
jump=walk.shortcut(actor,{})
assert(jump.north and jump.fit.returnPosition==actor.position)
centralBlock=false
-- The engine can report a sweep hit against adjacent furniture while the
-- actor is already standing at the goal (feet one unit above the floor).
actor.position=v(0,90,1);swept=true;path=assert(walk.choose(actor,{}));swept=false
assert(walk.step(actor,path,.1)=='arrived' and actor.controls.movement==0)
actor.position=v(0,5);path=assert(walk.choose(actor,{}))
assert(walk.step(actor,path,.1)==nil and actor.controls.movement>0 and not actor.controls.run)
assert(walk.step(actor,path,cfg.walkStallSeconds+.1)=='blocked' and actor.controls.movement==0)
actor.position=v(0,90);assert(walk.step(actor,path,.1)=='arrived')
print('PASS: choose the shortest accessible aisle, reject a gap, steer on foot, stop at the goal or when obstructed')

-- Walk with actual forward/lateral controls, including a duplicate navmesh
-- endpoint. Check that the actor can already face across/away from the aisle
-- while still reaching it on both sides of the bed.
local angle=0
actor.rotation.getYaw=function()return angle end
local wrap=package.loaded['openmw.util'].normalizeAngle
for _,fps in ipairs({30,120}) do
    for _,finalYaw in ipairs({-math.pi,-math.pi/2,math.pi/2,math.pi-.001}) do
        local dt=1/fps
        local goal=v(0,60)
        actor.position=v(0,0)
        angle=0
        local route={index=1,points={goal,goal}}
        local result,turningWhileWalking
        for _=1,4*fps do
            result=walk.step(actor,route,dt,finalYaw)
            if result then break end
            local c=actor.controls
            if math.abs(angle)>.35 and math.abs(c.movement)+math.abs(c.sideMovement)>.1 then turningWhileWalking=true end
            local dx=c.movement*math.sin(angle)+c.sideMovement*math.cos(angle)
            local dy=c.movement*math.cos(angle)-c.sideMovement*math.sin(angle)
            actor.position=actor.position+v(dx,dy)*(96*dt)
            angle=wrap(angle+c.yawChange)
        end
        assert(result=='arrived' and turningWhileWalking,'overlap physical steps and final turn')
        local tolerance=require('scripts.Requiem.balance_config').furnitureStep.finalTurnTolerance
        assert(math.abs(wrap(angle-finalYaw))<=math.rad(tolerance),'bedside facing should finish while walking')
        assert((actor.position-goal):length()<=cfg.walkFinalArrival and actor.controls.sideMovement==0)
    end
end
-- A bed behind a partition is close in world space, but still far along its route.
angle=0;actor.position=v(0,0)
local detour={index=1,points={v(0,30),v(45,30),v(0,5)}}
walk.step(actor,detour,.1,math.pi/2)
assert(actor.controls.movement>0 and actor.controls.yawChange==0 and actor.controls.sideMovement==0)
print('PASS: bedside turns during physical travel on both sides, near-opposite headings and a partition detour')

-- A diagonal approach should shed its lateral control while the actor is
-- still stepping backwards. A blocked curve must follow the original route.
angle=0
local goal=v(0,0)
for _,x in ipairs({-1,1}) do
    actor.position=v(x,9)
    walk.step(actor,{index=1,points={goal}},.1,0)
    assert(actor.controls.movement<0 and math.abs(actor.controls.sideMovement)<1e-8)
    swept=true
    walk.step(actor,{index=1,points={goal}},.1,0)
    assert(actor.controls.movement<0 and actor.controls.sideMovement*x<0)
    swept=false
end
print('PASS: align the final backward step inside a supported aisle and retain the route if obstructed')

-- On this short diagonal the old first forward footfall was reversed during
-- its swing. The pivot should start at once and feed the backward footfall.
actor.position=v(34,-68);angle=0
local reversePath={index=1,points={goal}}
local wasBacking,arrived=false,false
for _=1,240 do
    if walk.step(actor,reversePath,1/60,math.pi/2)=='arrived' then arrived=true;break end
    local c=actor.controls
    assert(c.movement<.01,'spurious forward step before backing to bed')
    if not wasBacking and c.movement==0 then assert(c.yawChange>0,'stopped before pivot') end
    if c.movement<-.1 then wasBacking=true end
    local dx=c.movement*math.sin(angle)+c.sideMovement*math.cos(angle)
    local dy=c.movement*math.cos(angle)-c.sideMovement*math.sin(angle)
    actor.position=actor.position+v(dx,dy)*(96/60)
    angle=wrap(angle+c.yawChange)
end
assert(wasBacking and arrived)
-- The residual turn follows real lateral displacement. An axial step can
-- transfer immediately; an equal lateral step finishes unwinding on the floor.
actor.position=goal
for _,sideways in ipairs({false,true}) do
    local p={index=1,points={goal},lastPosition=sideways and v(4,0) or v(0,4)}
    assert(walk.step(actor,p,1/60,0)=='arrived')
    assert(walk.settleTurn(p,1/60)==(not sideways))
    assert(walk.settleTurn(p,1))
end
-- A supported extension stays inside the original aisle's admission radius.
actor.position=v(0,24)
package.loaded['scripts.Requiem.bed_motion'].standingKey=function()return v(0,-24)end
for _,blocked in ipairs({false,true}) do
    swept=blocked
    local p=walk.finishBedPath(actor,{},false,{}, {index=1,points={goal}},bounds)
    if blocked then assert(p.points[#p.points]==goal and not p.aisle)
    else assert(p.aisle==goal and p.points[#p.points].y==-cfg.bedsideWalkExtension) end
end
print('PASS: pivot into backward travel, unwind lateral leg yaw and extend only onto clear floor')

-- If a scripted in-place gait stops native displacement, continue from the
-- admitted feet. A stationary actor outside the aisle must still be blocked.
for _,inside in ipairs({true,false}) do
    local p={index=1,aisle=goal,points={v(0,-8)},lead={}}
    actor.position=v(0,inside and 6 or 22)
    p.lastPosition=actor.position
    assert(walk.step(actor,p,cfg.bedsideWalk.leadStopSeconds/2,0)==nil)
    local result=walk.step(actor,p,cfg.bedsideWalk.leadStopSeconds/2,0)
    if inside then assert(result=='arrived' and actor.controls.movement==0)
    else assert(not result);assert(walk.step(actor,p,cfg.walkStallSeconds,0)=='blocked') end
end
print('PASS: animation-driven feet hand off promptly and only inside the admitted aisle')

-- An intermediate navmesh point is not a reason to slow down on a straight
-- path. The speed taper belongs to the last leg and retains a real landing.
actor.position=v(0,0);angle=0;swept=false
local function forwardControl(points)
    walk.step(actor,{index=1,points=points,movement=1},.3,0)
    return actor.controls.movement
end
local brake=cfg.bedsideWalk.slowDistance
assert(forwardControl({v(0,15),v(0,100)})==1)
assert(forwardControl({v(0,brake)})==1)
assert(math.abs(forwardControl({v(0,brake/2)})-.5)<1e-6)
print('PASS: keep walking through intermediate waypoints and brake on the final approach')
