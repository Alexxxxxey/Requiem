-- Actual seat chooser against side faces: a wall has no top in a vertical ray.
local vector={};vector.__index=vector
local function v(x,y,z)return setmetatable({x=x,y=y,z=z or 0},vector)end
function vector:length()return math.sqrt(self.x*self.x+self.y*self.y+self.z*self.z)end
function vector:dot(b)return self.x*b.x+self.y*b.y+self.z*b.z end
function vector:normalize()return self*(1/self:length())end
vector.__add=function(a,b)return v(a.x+b.x,a.y+b.y,a.z+b.z)end
vector.__sub=function(a,b)return v(a.x-b.x,a.y-b.y,a.z-b.z)end
vector.__mul=function(a,b)return v(a.x*b,a.y*b,a.z*b)end
vector.__unm=function(a)return a*-1 end
local function rotation(yaw)return setmetatable({yaw=yaw},{__mul=function(a,b)
 return v(math.cos(a.yaw)*b.x-math.sin(a.yaw)*b.y,math.sin(a.yaw)*b.x+math.cos(a.yaw)*b.y,b.z)
end})end
package.loaded['openmw.util']={vector3=v,transform={rotateZ=rotation}}
package.loaded['openmw.core']={}
package.loaded['openmw.types']={Static={objectIsInstance=function()return true end,
 record=function(o)return {model=o.model}end},NPC={}}
local chair=require('scripts.Requiem.chair_motion')
local bench={scale=1,enabled=true,position=v(0,0),rotation=rotation(0),model='f/furn_com_bench_01.nif',isValid=function()return true end}
local actor={scale=1,position=v(0,100)}
local walls={25}
local near={COLLISION_TYPE={World=1,Door=2}}
function near.castRay(a,b)
 for _,y in ipairs(walls) do
  if (a.y-y)*(b.y-y)<0 then return {hit=true,hitObject={recordId='wall'}} end
 end
 return {hit=false}
end
local row=chair.profile(bench)
local fit=assert(chair.seat(bench,actor,row,near))
assert(math.cos(fit.yaw)<0,'a sideways approach must not admit a pose with its feet inside the wall')
walls={25,-25}
assert(not chair.seat(bench,actor,row,near),'both blocked leg spaces must refuse this placement')
walls={}
assert(chair.seat(bench,actor,row,near),'clear freestanding benches stay usable')
print('PASS placed bench faces its free leg space, rejects two walls and retains a clear seat')

local onGround=false
package.loaded['openmw.types'].Actor={isOnGround=function()return onGround end,
 getPathfindingAgentBounds=function()return {halfExtents=v(16,16,64)}end}
local sideFit={side=1,height=1,yaw=0,entry=v(0,0,0)}
local landing={standing=function()return nil end,clearSegment=function()return true end}
actor.position=v(100,100,0)
assert(not chair.canEnter(actor,sideFit,landing),'diagnostic fits must reject the same missing standing support as live dining entry')
landing.standing=function(_,goal)return goal+v(0,0,100)end
assert(not chair.canEnter(actor,sideFit,landing),'another floor cannot become a dining exit')
landing.standing=function(_,goal)return goal end
assert(chair.canEnter(actor,sideFit,landing)and sideFit.aisle,'a supported matching-height exit stays admitted')
onGround=true;actor.position=sideFit.entry;sideFit.aisle=nil
landing.standing=function()error('already proven grounded flank must not query another exit')end
assert(chair.canEnter(actor,sideFit,landing)and sideFit.aisle==actor.position)
assert(chair.canEnter(actor,{side=0},landing),'ordinary front entry keeps its existing permission')
print('PASS shared live/audit dining admission: support, wrong floor, reachable exit and already grounded flank')

local function tipped(angle)
 local c,s=math.cos(math.rad(angle)),math.sin(math.rad(angle))
 return setmetatable({},{__mul=function(_,p)return v(p.x,c*p.y-s*p.z,s*p.y+c*p.z)end})
end
for _,model in ipairs({'f/furn_de_chair_01.nif','f/furn_de_stool_01.nif','f/furn_com_bench_01.nif'})do
 bench.model=model;bench.rotation=rotation(2.1)
 local cached=assert(chair.profile(bench),'yaw never makes an upright seat unusable')
 bench.rotation=tipped(12);assert(chair.profile(bench),'retain slight authored slopes')
 for _,angle in ipairs({16,88,90,180})do
  bench.rotation=tipped(angle)
  assert(not chair.profile(bench),'sideways/upside-down furniture must not advertise seating')
  assert(not chair.seat(bench,actor,cached,near),'cached profiles cannot bypass the tilt guard')
  assert(not chair.fit(bench,actor,cached,near),'the live/audit fit must reject overturned furniture')
 end
end
bench.rotation=rotation(0);assert(chair.profile(bench),'restoring the physical chair restores admission')
print('PASS upright/slope/yaw admission and overturned chair/stool/bench refusal, including cached fits')

-- Lucky Lockup's tabletop does not cover the anchor centre but overlaps the
-- standing collision capsule. Its extra support height must be known before
-- the move, not discovered by a later physics lift and one late pose frame.
local supportFit={anchor=v(0,0,32)}
local supportNear={COLLISION_TYPE={World=1,Door=2}}
local slope=1
supportNear.castRay=function(a,b,options)
 assert(options.ignore==bench and options.collisionType==3)
 local tabletop=a.x>14 and a.z>=58.7 and b.z<=58.7
 return{hit=tabletop,hitPos=v(a.x,a.y,58.7),hitNormal=v(0,0,slope)}
end
assert(chair.supportZ(bench,actor,supportFit,supportNear)==58.7,'sample the capsule edge, not just the clear centre')
slope=.2;assert(not chair.supportZ(bench,actor,supportFit,supportNear),'a near-vertical edge is not floor support')
print('PASS dining support prediction: off-centre tabletop/capsule overlap and floor normal before physical placement')

local pad={kind='cushion',seat=v(0,0,30),entry=v(0,0,0),height=1}
assert(chair.group(pad,30)=='requiemcushion30')
pad.cushionGroup=chair.dressCushionGroup(pad)
assert(chair.group(pad,30)=='requiemcushionsidefold30')
assert(chair.group(pad,20)=='requiemcushionsidefold30up10')
assert(chair.group(pad,45)=='requiemcushionsidefold30down15')
print('PASS dress and ordinary cushion groups retain measured support correction')
