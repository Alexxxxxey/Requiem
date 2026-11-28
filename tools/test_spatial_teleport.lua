-- Analytic geometry fixtures exercise actual placement/phase code, not the engine.
local V={};V.__index=V
local function vec(x,y,z)return setmetatable({x=x,y=y,z=z},V)end
function V.__add(a,b)return vec(a.x+b.x,a.y+b.y,a.z+b.z)end
function V.__sub(a,b)return vec(a.x-b.x,a.y-b.y,a.z-b.z)end
function V.__mul(a,b)if type(a)=='number'then a,b=b,a end;return vec(a.x*b,a.y*b,a.z*b)end
function V:length()return math.sqrt(self:dot(self))end
function V:dot(b)return self.x*b.x+self.y*b.y+self.z*b.z end
function V:normalize()return self*(1/self:length())end
local boxes,floorEnabled,navEnabled,pathEnabled={},true,true,true
local actor={position=vec(0,0,0),cell={id='room',isExterior=false},object={},id='p'}
local bounds={halfExtents=vec(16,16,64)}
local function ray(from,to,opts)
 local delta=to-from;local radius=opts and opts.radius or 0
 local best=2;local normal,object
 if floorEnabled and delta.z<0 then local t=(radius-from.z)/delta.z;if t>=0 and t<=1 then best=t;normal=vec(0,0,1)end end
 for _,box in ipairs(boxes)do
  local lo,hi=0,1;local nearNormal,farNormal;local inside=true;local valid=true
  for _,axis in ipairs({'x','y','z'})do
   local low,high=box.min[axis]-radius,box.max[axis]+radius
   if from[axis]<=low or from[axis]>=high then inside=false end
   if math.abs(delta[axis])<1e-8 then if from[axis]<low or from[axis]>high then valid=false end
   else
    local t1,t2=(low-from[axis])/delta[axis],(high-from[axis])/delta[axis]
    local n1,n2=vec(0,0,0),vec(0,0,0);n1[axis]=-1;n2[axis]=1
    if t1>t2 then t1,t2=t2,t1;n1,n2=n2,n1 end
    if t1>lo then lo=t1;nearNormal=n1 end
    if t2<hi then hi=t2;farNormal=n2 end
   end
  end
  local t,n=lo,nearNormal
  if inside then t,n=hi,farNormal;if radius>0 then t,n=0,vec(1,0,0)end end
  if valid and lo<=hi and t>=0 and t<=1 and n and t<best then best,normal,object=t,n,box end
 end
 return best<=1 and {hit=true,hitPos=from+delta*best,hitNormal=normal,hitObject=object} or {hit=false}
end
local function nav(p)
 if not navEnabled then return nil end
 for _,b in ipairs(boxes)do if p.x>=b.min.x and p.x<=b.max.x and p.y>=b.min.y and p.y<=b.max.y then return nil end end
 return vec(p.x,p.y,0)
end
local nearby={castRay=ray,NAVIGATOR_FLAGS={Walk=1,Swim=2},FIND_PATH_STATUS={Success=1},
 findNearestNavMeshPosition=nav,findPath=function(a,b)return pathEnabled and 1 or 0,{a,b}end}
local types={Actor={getPathfindingAgentBounds=function()return bounds end,objectIsInstance=function()return false end,isDead=function()return false end},
 Door={objectIsInstance=function(o)return o.door end,isTeleport=function(o)return o.loading end}}
package.loaded['openmw.nearby']=nearby
package.loaded['openmw.util']={vector3=vec,vector2=function(x,y)return{x=x,y=y}end}
package.loaded['openmw.types']=types
package.loaded['openmw.self']=actor
package.loaded['openmw.interfaces']={}
package.loaded['openmw.core']={l10n=function()return function(k)return k end end}
package.loaded['openmw.ui']={}
package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=print}
local safety=require('scripts.Requiem.teleport_safety')
local phase=require('scripts.Requiem.teleport_phase')
local function wall(x,width,door,loading)
 local b={min=vec(x,-500,0),max=vec(x+width,500,250),door=door,loading=loading};boxes[#boxes+1]=b;return b
end
assert(safety.safe(actor,vec(200,0,0)))
floorEnabled=false;assert(not safety.safe(actor,vec(200,0,0)));floorEnabled=true
boxes={{min=vec(180,-50,80),max=vec(230,50,100)}};assert(not safety.safe(actor,vec(200,0,0)))
boxes={};wall(180,100);assert(not safety.safe(actor,vec(200,0,0)))
boxes={};actor.cell.hasWater=true;actor.cell.waterLevel=10;assert(not safety.safe(actor,vec(200,0,0)));actor.cell.hasWater=false
actor.cell={id='ext',isExterior=true,gridX=0,gridY=0}
nearby.castRenderingRay=function()return{hit=false}end
assert(safety.safe(actor,vec(8200,200,0)));actor.cell={id='room',isExterior=false}
local dir=vec(1,0,0)
wall(40,30);local point,reason,_,details=phase.resolve(actor,dir)
assert(point and reason=='phase' and math.abs(details.thickness-30)<1e-6 and point.x>70)
assert(not safety.clearSegment(actor,vec(0,0,64),point+vec(0,0,64)))
boxes={};wall(90,30);assert(not phase.resolve(actor,dir))
boxes={};wall(40,300);assert(not phase.resolve(actor,dir))
boxes={};wall(40,30);wall(85,30);assert(not phase.resolve(actor,dir))
boxes={};wall(40,30);floorEnabled=false;assert(not phase.resolve(actor,dir));floorEnabled=true
boxes={};wall(40,10,true,false);assert(phase.resolve(actor,dir))
boxes={};wall(40,10,true,true);local p,r,blocked=phase.resolve(actor,dir);assert(not p and r=='loading-door' and blocked)
boxes={};wall(40,30);assert(not phase.resolve(actor,vec(0,0,1)))
boxes={};navEnabled=false;assert(not safety.safe(actor,vec(200,0,0)));navEnabled=true
print('PASS: actual physical safety floor/void/solid/ceiling/water/cell bounds; phase thin/far/thick/two walls/no floor/physical door/loading door/vertical aim')
-- Water may connect two dry shores, but never becomes a landing surface.
boxes={}
local ordinaryPath=nearby.findPath
nearby.findPath=function(a,b,options)
 assert(options.includeFlags==nearby.NAVIGATOR_FLAGS.Walk+nearby.NAVIGATOR_FLAGS.Swim)
 return nearby.FIND_PATH_STATUS.Success,{a,b}
end
assert(safety.navOptions(actor).includeFlags==nearby.NAVIGATOR_FLAGS.Walk)
assert(safety.directed(actor,vec(200,0,0)))
actor.cell.hasWater=true;actor.cell.waterLevel=10
local wet,wetReason=safety.directed(actor,vec(200,0,0))
assert(not wet and wetReason=='water')
actor.cell.hasWater=false
nearby.findPath=function()return 99,{actor.position}end
assert(not safety.directed(actor,vec(200,0,0)))
nearby.findPath=ordinaryPath
print('PASS: WALK+SWIM route to dry shore; landing remains WALK-only; underwater destination and incomplete path rejected')

-- Exterior shell policy: roof AND surrounding walls, not roof alone.
boxes={}
actor.cell={id='ext',isExterior=true,gridX=0,gridY=0}
local visualRoof,enclosed=true,true
nearby.castRenderingRay=function(from,to)
 if from.z~=to.z then return {hit=visualRoof and from.z>500 and to.z<500} end
 return {hit=enclosed}
end
local candidate=vec(200,200,0)
local p,why=safety.safe(actor,candidate)
assert(not p and why=='enclosed-exterior')
enclosed=false;assert(safety.safe(actor,candidate)) -- open porch/bridge/canopy
visualRoof=false;assert(safety.safe(actor,candidate))
-- Footprint-edge rise previously hit the sky ray even on open uneven ground.
nearby.castRenderingRay=function(from,to)return {hit=math.min(from.z,to.z)<20}end
assert(safety.exteriorLanding(actor,vec(200,200,3),25,128))
visualRoof=true;enclosed=true
nearby.castRenderingRay=function(from,to)
 if from.z~=to.z then return {hit=visualRoof and from.z>500 and to.z<500}end
 return {hit=enclosed}
end
assert(safety.exteriorLanding(actor,vec(200,200,520),25,128)) -- roof surface
actor.cell={id='room',isExterior=false};assert(safety.safe(actor,candidate))
nearby.castRenderingRay=nil
actor.cell={id='ext',isExterior=true,gridX=0,gridY=0};assert(not safety.safe(actor,candidate))
assert(safety.standing(actor,candidate)) -- an NPC can check a furniture aisle without a rendering ray
actor.cell={id='room',isExterior=false}
print('PASS: enclosed roofed shell rejected; roof-only/open canopy/uneven ground/open sky/rooftop/interior accepted; missing query fails closed')
-- Capture existing spell resolvers through their shared continuation adapter.
package.loaded['scripts.Requiem.teleport_local_cast']=function(_,_,_,resolve,capture)return{resolve=resolve,capture=capture}end
nearby.findRandomPointAroundCircle=function()return vec(1700,0,0)end
nearby.castNavigationRay=function()return vec(1700,0,0)end
local random=dofile('scripts/Requiem/random_teleport_player.lua')
pathEnabled=false;assert(not random.resolve(false));assert(random.resolve(true))
pathEnabled=true;assert(random.resolve(false))
-- Small interior has no navmesh in the original1500–3200 ring. The nearby
-- island is deliberately unreachable, so only empowered near-band search works.
local oldRandom=math.random
math.random=function()return 0.5 end
local originalNav=nearby.findNearestNavMeshPosition
local queries=0
nearby.findNearestNavMeshPosition=function(p,options)
 queries=queries+1
 if math.sqrt(p.x*p.x+p.y*p.y)>220 then return nil end
 return originalNav(p,options)
end
pathEnabled=false
local closePoint,closeMethod=random.resolve(true)
assert(closePoint and closeMethod=='safe-unrestricted-fallback' and closePoint:length()>0 and closePoint:length()<220)
assert(queries<200)
assert(not random.resolve(false))
nearby.findNearestNavMeshPosition=originalNav
math.random=oldRandom;pathEnabled=true
local originalHelper,originalRay=nearby.findRandomPointAroundCircle,nearby.castNavigationRay
nearby.findRandomPointAroundCircle=function()return vec(100,0,0)end
nearby.castNavigationRay=function()return vec(100,0,0)end
assert(random.resolve(false)) -- no 300-unit fallback floor indoors
actor.cell={id='ext',isExterior=true,gridX=0,gridY=0}
nearby.castRenderingRay=function()return{hit=false}end
assert(not random.resolve(false)) -- exterior fallback floor retained
nearby.findRandomPointAroundCircle=function()return vec(400,0,0)end
assert(random.resolve(false)) -- exterior short-distance fallback retained
actor.cell={id='room',isExterior=false}
nearby.findRandomPointAroundCircle,nearby.castNavigationRay=originalHelper,originalRay
nearby.castRenderingRay=nil
print('PASS: empowered near-band fallback reaches safe disconnected small-room island; normal still rejects unreachable destination; bounded attempts')

-- Mystic Dodge uses the same directed landing gate with movement direction.
local blink=require('scripts.Requiem.mystic_dodge_destination')
actor.rotation=setmetatable({}, {__mul=function(_,v)return v end})
boxes={};assert(blink(actor,0,1,200))
pathEnabled=false;assert(not blink(actor,0,1,200));pathEnabled=true
floorEnabled=false;assert(not blink(actor,0,1,200));floorEnabled=true
wall(40,30);assert(not blink(actor,0,1,200))
boxes={};wall(120,30);local beforeWall=blink(actor,0,1,200)
assert(beforeWall and beforeWall.x<120)
boxes={}
print('PASS: actual Mystic resolver open floor/reachable; unreachable/no floor/near wall rejected; far wall shortens landing before collision')
navEnabled=false;assert(not random.resolve(true));navEnabled=true
package.loaded['openmw.camera']={getPosition=function()return vec(0,0,64)end,viewportToWorldVector=function()return dir end}
nearby.castRenderingRay=function()return{hit=true,hitPos=vec(500,0,0)}end
local aimed=dofile('scripts/Requiem/aimed_teleport_player.lua')
boxes={};wall(40,30)
assert(not aimed.resolve(false,{from=vec(0,0,64),direction=dir}))
assert(aimed.resolve(true,{from=vec(0,0,64),direction=dir}))
-- Directed teleport needs safe placement/clear sight, not a walk/swim route.
boxes={};pathEnabled=false
local oldPath=nearby.findPath
nearby.findPath=function()error('Directed must not query a route')end
assert(aimed.resolve(false,{from=vec(0,0,64),direction=dir}))
assert(aimed.resolve(true,{from=vec(0,0,64),direction=dir}))
actor.cell={id='ext',isExterior=true,gridX=0,gridY=0}
-- Current rendering fixture represents a roof and enclosing walls as well as
-- the aimed surface: the shell must still be rejected without a path query.
local shell,shellReason=aimed.resolve(false,{from=vec(0,0,64),direction=dir})
assert(not shell and shellReason=='enclosed-exterior')
actor.cell={id='room',isExterior=false}
floorEnabled=false;assert(not aimed.resolve(false,{from=vec(0,0,64),direction=dir}));floorEnabled=true
boxes={{min=vec(400,-50,80),max=vec(460,50,100)}}
assert(not aimed.resolve(false,{from=vec(0,0,64),direction=dir}))
boxes={};nearby.findPath=oldPath
assert(not blink(actor,0,1,200)) -- Mystic still requires route
assert(not random.resolve(false)) -- ordinary Random still requires route
pathEnabled=true
print('PASS: Directed skips path search in both modes; enclosed shell/no floor/low ceiling still blocked; Mystic/Random retain reachability')

print('PASS: actual Random safe-but-unreachable normal reject/empowered accept; unsafe reject; Directed normal blocks wall, empowered phases')
-- Real shared continuation/global adapter: delayed execution, one request and
-- one success XP; restrictions, origin/cell race, duplicate requests, load reset.
local noise,xp,requests,replies,moves=0,0,{},{},0
local restricted=false
package.loaded['openmw.core']={l10n=function()return function(k)return k end end,isWorldPaused=function()return false end,
 sendGlobalEvent=function(_,d)requests[#requests+1]=d end}
package.loaded['openmw.interfaces']={RequiemSpellNoise={emitCast=function()noise=noise+1 end},
 SkillProgression={SKILL_USE_TYPES={Spellcast_Success=1},skillUsed=function()xp=xp+1 end}}
package.loaded['openmw.ui']={showMessage=function()end}
actor.object=actor
actor.isValid=function()return true end
actor.sendEvent=function(_,_,d)replies[#replies+1]=d end
package.loaded['scripts.Requiem.teleport_destination']={allowed=function()return not restricted end,
 move=function()moves=moves+1;return true end}
local gateScript=dofile('scripts/Requiem/spatial_teleport_player.lua')
package.loaded['openmw.interfaces'].RequiemSpatialTeleport=gateScript.interface
local config=require('scripts.Requiem.balance_config')
package.loaded['scripts.Requiem.teleport_local_cast']=nil
local factory=require('scripts.Requiem.teleport_local_cast')
local client=factory(config.randomTeleport,'RequiemRandomTeleport','RequiemRandomTeleportRequest',function(emp)
 return vec(200,0,3),emp and 'phase' or 'normal'
end)
package.loaded['openmw.world']={getExteriorCell=function(x,y,cell)return {id='target',isExterior=true,gridX=x,gridY=y,worldSpaceId=cell.worldSpaceId}end}
local server=dofile('scripts/Requiem/random_teleport_global.lua')
client.interface.release(config.randomTeleport.spellId,true)
assert(#requests==0 and noise==1)
client.engineHandlers.onFrame();client.engineHandlers.onFrame();assert(#requests==1)
local event=server.eventHandlers.RequiemRandomTeleportRequest
event(requests[1]);event(requests[1]);assert(moves==1 and #replies==1)
client.eventHandlers.RequiemRandomTeleportRequestResult(replies[1]);client.eventHandlers.RequiemRandomTeleportRequestResult(replies[1]);assert(xp==1)
assert(not client.interface.canRelease());gateScript.engineHandlers.onUpdate(3)
client.interface.release(config.randomTeleport.spellId,false);client.engineHandlers.onLoad();client.engineHandlers.onFrame();assert(#requests==1)
client.interface.release(config.randomTeleport.spellId,false);actor.cell.id='other';client.engineHandlers.onFrame();assert(#requests==1);actor.cell.id='room'
client.interface.release(config.randomTeleport.spellId,false);client.engineHandlers.onFrame();restricted=true;event(requests[2]);assert(moves==1 and not replies[2].success)
client.eventHandlers.RequiemRandomTeleportRequestResult(replies[2])
restricted=false
client.interface.release(config.randomTeleport.spellId,false);client.engineHandlers.onFrame();actor.position=vec(100,0,0);event(requests[3]);assert(moves==1)
print('PASS: shared continuation release-only, one teleport/noise/XP, duplicate suppression, load/cell/origin cancellation and global teleport restrictions')

-- Cross-grid exterior targets resolve in the source world; interior still uses
-- the source cell, and source-cell changes while a request is pending cancel.
actor.position=vec(0,0,0);actor.cell={id='outside',isExterior=true,gridX=0,gridY=0,worldSpaceId='world'}
local seenTarget
package.loaded['scripts.Requiem.teleport_destination'].move=function(_,target)seenTarget=target;return true end
event({player=actor,token=100,origin=actor.position,cellId='outside',destination=vec(9000,-100,3)})
assert(replies[#replies].success and seenTarget.gridX==1 and seenTarget.gridY==-1 and seenTarget.worldSpaceId=='world')
package.loaded['openmw.world'].getExteriorCell=function()return {isExterior=true,worldSpaceId='other'}end
event({player=actor,token=101,origin=actor.position,cellId='outside',destination=vec(9000,0,3)})
assert(not replies[#replies].success)
-- Vertical navmesh approximation must not reject a ray-confirmed floor.
actor.cell={id='room',isExterior=false};boxes={};pathEnabled=true
nearby.findNearestNavMeshPosition=function(p)return vec(p.x,p.y,p.z+40)end
assert(safety.safe(actor,vec(200,0,0)))
nearby.findNearestNavMeshPosition=function(p)return vec(p.x+40,p.y,p.z)end
assert(not safety.safe(actor,vec(200,0,0)))
-- A 45-degree hillside exceeds the old fixed +/-18 footprint band.
nearby.castRay=function(from,to,opts)
 if opts and opts.radius then return {hit=false}end
 local dz=(to.z-from.z)-(to.x-from.x)
 if math.abs(dz)<1e-8 then return {hit=false}end
 local t=(from.x-from.z)/dz
 if t<0 or t>1 then return {hit=false}end
 return {hit=true,hitPos=from+(to-from)*t,hitNormal=vec(-1,0,1):normalize()}
end
nearby.findNearestNavMeshPosition=function(p)return p+vec(0,0,40)end
local slope=safety.safe(actor,vec(200,0,200));assert(slope and slope.z>203)
print('PASS: exterior adjacent cells same world allowed, other world blocked; vertical navmesh offset accepted, lateral mismatch rejected, slope-relative footprint supported')
