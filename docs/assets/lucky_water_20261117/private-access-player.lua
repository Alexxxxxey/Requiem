-- Opt-in PLAYER circulation audit; disposable profile only.
-- Each navmesh corner uses the existing precise final-step driver. No teleports between fixtures.
local self=require('openmw.self');local core=require('openmw.core');local types=require('openmw.types');local util=require('openmw.util');local nearby=require('openmw.nearby');local camera=require('openmw.camera')
local walk=require('scripts.Requiem.bed_approach');local bed=require('scripts.Requiem.bed_motion');local cfg=require('scripts.Requiem.balance_config').nightRest
local floorRoutes=require('tools.cities_access_audit_routes')
local bedAuditPending=false
local state;local path;local job;local leaving=false;local wait=0;local elapsed=0;local sample=0;local Z=util.vector3(0,0,1)
local reasons={}
local floorTolerance=cfg.walkStepHeight+2
local function reject(reason)reasons[reason]=(reasons[reason]or 0)+1 end
local function architecture(o)
 if not o then return false end
 local n=o.recordId:lower()
 return n:find('^in_hlaalu_')or n:find('^rqcity_mages_bay')or n:find('^rqcity_lucky_lockup_hall')or n:find('^furn_de_rug')
end
local function groundAt(goal,floor)
 local hit=nearby.castRay(goal+Z*(cfg.walkStepHeight+4),goal-Z*(cfg.walkStepHeight+4),{ignore=self.object,collisionType=nearby.COLLISION_TYPE.World+nearby.COLLISION_TYPE.Door})
 -- Stock hall decks, raised joists and thresholds differ within the existing
 -- ordinary step height. Accept only architectural/rug support, never furniture.
 if not hit.hit or math.abs(hit.hitPos.z-floor)>cfg.walkStepHeight or not architecture(hit.hitObject)then return end
 return hit.hitPos+Z
end
local function lowStairStep(floor)
 local hit=nearby.castRay(self.position+Z*20,self.position-Z*48,{ignore=self.object,collisionType=nearby.COLLISION_TYPE.World+nearby.COLLISION_TYPE.Door})
 -- A capsule crossing the foot of an open flight can step onto its first
 -- tread although the planned centre line is on the hall deck. This is an
 -- ordinary architectural step, not permission to climb a crate or table.
 return hit.hit and architecture(hit.hitObject)and hit.hitObject.recordId:lower():find('stair')
  and math.abs(hit.hitPos.z-floor)<=cfg.walkStepHeight and math.abs(hit.hitPos.z-self.position.z)<=cfg.walkStepHeight
end
local function safe(goal,floor)
 local b=types.Actor.getPathfindingAgentBounds(self);local radius=math.max(b.halfExtents.x,b.halfExtents.y);local height=b.halfExtents.z*2;local mask=nearby.COLLISION_TYPE.World+nearby.COLLISION_TYPE.Door
 -- Sparse shelves can admit the vertical/horizontal ray samples while their
 -- intervening boards block a standing person. Keep floor furnishings out of
 -- the walking footprint as well as testing their native collision geometry.
 for _,o in ipairs(state.obstacles or{})do if o.floor==floor then
  local r=o.bounds
  if goal.x>=r[1]-radius and goal.x<=r[3]+radius and goal.y>=r[2]-radius and goal.y<=r[4]+radius then
   local inside=false;local p=o.polygon;local a=p[#p]
   for _,v in ipairs(p)do
    local dx,dy=v[1]-a[1],v[2]-a[2];local length=dx*dx+dy*dy
    local t=length>0 and util.clamp(((goal.x-a[1])*dx+(goal.y-a[2])*dy)/length,0,1)or 0
    if(goal.x-a[1]-dx*t)^2+(goal.y-a[2]-dy*t)^2<radius^2 then reject('furniture_footprint');return end
    if(v[2]>goal.y)~=(a[2]>goal.y)and goal.x<(a[1]-v[1])*(goal.y-v[2])/(a[2]-v[2])+v[1]then inside=not inside end
    a=v
   end
   if inside then reject('furniture_footprint');return end
  end
 end end
 local feet=groundAt(goal,floor);if not feet then reject('floor');return end
 if nearby.castRay(feet+Z*(radius+cfg.walkStepHeight),feet+Z*(height-radius),{radius=radius,collisionType=mask}).hit then reject('capsule');return end
 for _,ring in ipairs({radius*.5,radius})do for a=0,15 do local t=a*math.pi/8;local q=feet+util.vector3(math.cos(t)*ring,math.sin(t)*ring,0);local hit=nearby.castRay(q+Z*4,q+Z*(height-4),{collisionType=mask})
  if hit.hit and not(architecture(hit.hitObject)and hit.hitPos.z<=feet.z+cfg.walkStepHeight)then reject('footprint');return end
 end end
 return feet
end
local function floorPath(a,b,z,safePoint)
 local bounds=types.Actor.getPathfindingAgentBounds(self)
 local route=floorRoutes.find(a,b,z,state.jobs,bounds,safePoint,state.area)
 if not route and math.abs(a.z-z)<floorTolerance and math.abs(b.z-z)<floorTolerance then
  route=walk.pathTo({position=a},b,bounds)
  if route then for _,p in ipairs(route.points)do if math.abs(p.z-z)>floorTolerance then route=nil;break end end end
  if route then
   local previous=a
   for _,p in ipairs(route.points)do
    local count=math.ceil((p-previous):length()/16)
    for k=1,count do if not safePoint(previous+(p-previous)*(k/count),z)then route=nil;break end end
    if not route then break end
    previous=p
   end
  end
  if route then route.start=a;route.floorRoute=true end
 end
 return route
end
local function stairPath(goal,floor,safePoint)
 local current;for _,z in ipairs(state.levels)do if math.abs(self.position.z-z)<floorTolerance then current=z;break end end
 if not current or current==floor then return end
 local reached={[current]=true};local previous={};local queue={current};local i=1
 while queue[i]and not reached[floor]do local z=queue[i];i=i+1
  for _,r in ipairs(state.stairs or{})do if r.floorFrom==z and not reached[r.floorTo]then
   reached[r.floorTo]=true;previous[r.floorTo]=r;queue[#queue+1]=r.floorTo
  end end
 end
 if not reached[floor]then return end
 local reversed={};local z=floor
 while z~=current do local r=previous[z];reversed[#reversed+1]=r;z=r.floorFrom end
 local points={};local origin=self.position;local length=0
 local function append(rows)for _,p in ipairs(rows)do length=length+(p-origin):length();points[#points+1]=p;origin=p end end
 for n=#reversed,1,-1 do local r=reversed[n];local start=util.vector3(unpack(r.points[1]));local flat=floorPath(origin,start,r.floorFrom,safePoint)
  if not flat then reject('stair_departure_'..r.floorFrom);return end
  append(flat.points)
  for k=2,#r.points do append({util.vector3(unpack(r.points[k]))})end
 end
 local last=floorPath(origin,goal,floor,safePoint);if not last then reject('stair_arrival_'..floor);return end;append(last.points)
 return {points=points,index=1,length=length,start=self.position}
end
local function find(goal,floor)
 local feet=safe(goal,floor);if not feet then return end
 local function quietSafe(p,z)local old=reasons;reasons={};local result=safe(p,z);reasons=old;return result end
 -- Private physical walk: explicit doorway/room trace, ordinary controls and collision.
 if state.key:find('guest_')then
  local middle=util.vector3(-213.50443804441466,169.86193879429345,257);local door=util.vector3(-143.89999999999998,137.40485629260775,257)
  local inner=util.vector3(-171.74177521776585,150.38768929328205,257);local outer=util.vector3(-116.0582247822341,124.42202329193344,257)
  local points=(job.bed or job.id=='washstand-and-table')and{outer,door,inner,middle,feet}or{middle,inner,door,outer,feet};local length=0;local previous=self.position
  for _,q in ipairs(points)do length=length+(q-previous):length();previous=q end
  return{points=points,index=1,length=length,start=self.position,floorRoute=true}
 end
 if state.key=='public_water'then
  local points={util.vector3(181,-110,1),feet};return{points=points,index=1,length=(self.position-points[1]):length()+(points[1]-feet):length(),start=self.position,floorRoute=true}
 end
 local direct=floorPath(self.position,feet,floor,quietSafe)
 if direct then return direct end
 local traced=stairPath(feet,floor,quietSafe);if traced then return traced end
 local origin=self.position;local prefix
 if math.abs(origin.z-floor)>12 then for z,anchor in pairs(state.ingress)do
  if math.abs(origin.z-z)<floorTolerance then
   prefix=floorPath(origin,anchor,z,quietSafe)
   if prefix then origin=anchor end
   break
  end
 end end
 local flags=nearby.NAVIGATOR_FLAGS;local status,points=nearby.findPath(origin,feet,{agentBounds=types.Actor.getPathfindingAgentBounds(self),includeFlags=flags.Walk+(flags.OpenDoor or 0)+(flags.UsePathgrid or 0),destinationTolerance=48})
 if status~=nearby.FIND_PATH_STATUS.Success or not points or #points==0 then reject('navigator_'..tostring(status));return end
 if (points[#points]-feet):length()>48 then reject('end_distance');return end
 local len=0;local prev=self.position
 for _,p in ipairs(points)do
  if math.abs(self.position.z-floor)<12 and math.abs(p.z-floor)>floorTolerance then reject('off_floor_'..math.floor(p.z-floor));return end
  if math.abs(prev.z-floor)<floorTolerance and math.abs(p.z-floor)<floorTolerance then
   local count=math.ceil((p-prev):length()/16)
   for k=1,count do if not quietSafe(prev+(p-prev)*(k/count),floor)then reject('native_route_obstacle');return end end
  end
  len=len+(p-prev):length();prev=p
 end
 local last=points[#points];local back=(last-feet):length()>16 and last or nil
 if back then points[#points+1]=feet else points[#points]=feet end
 if prefix then local joined=prefix.points;for _,p in ipairs(points)do joined[#joined+1]=p end;points=joined;len=len+prefix.length end
 return {points=points,index=1,length=len,back=back,start=self.position}
end
local function result(status)
 walk.stop(self);print('ACCESS_RESULT',state.key,job.ref or job.id or 'return',job.berth or 0,status,tostring(self.position));state[status=='PASS' and 'pass' or 'fail']=state[status=='PASS' and 'pass' or 'fail']+1;job.done=true
 if status=='PASS'and job.bed then bedAuditPending=true;self:sendEvent('ReviewBedPlayer',{bed=job.object,ref=job.ref});print('BED_WALK_PAUSED_FOR_CYCLE',job.ref)end
 local back=path and(path.back or(path.floorRoute and(path.points[#path.points-1]or path.start)))
 if status=='PASS' and back and (back-self.position):length()>16 then path={points={back},index=1};leaving=true;elapsed=0
 elseif(status=='BLOCKED'or status=='BAD_FLOOR')and path then
  path={points={path.points[math.max(1,path.index-1)]or path.start},index=1};leaving=true;elapsed=0
 else job=nil;path=nil;wait=.15 end
end
local function stepRoute(dt)
 local goal=path.points[path.index]
 if not goal then walk.stop(self);return 'arrived'end
 if path.index==#path.points and (util.vector2(goal.x-self.position.x,goal.y-self.position.y)):length()<cfg.walkFinalArrival and math.abs(goal.z-self.position.z)<6 then walk.stop(self);return 'arrived'end
 if not path.segment then path.segment={points={goal},index=1}end
 local r=walk.step(self,path.segment,dt)
 -- Track the certified straight segments: turn in place at a corner instead
 -- of accelerating through a curve that can cut onto a low chair or crate.
 local d=goal-self.position
 local turn=util.normalizeAngle(math.atan2(d.x,d.y)-self.rotation:getYaw())
 if math.abs(turn)>math.rad(8)then self.controls.movement=0;path.segment.movement=0 end
 if r=='arrived'then path.index=path.index+1;path.segment=nil;return path.points[path.index] and 'moving' or 'arrived'end
 return r
end
local function candidates(j)
 local out={}
 if j.bed then
  for _,side in ipairs({false,true})do for _,along in ipairs(cfg.walkAisleOffsets)do for _,outset in ipairs({0,16,28})do
   local f=bed.fit(j.object,side,self,nearby,along,outset,j.berth)
   if f and bed.clearEdge(j.object,side,self,f,nearby,false)then out[#out+1]=bed.aisle(j.object,side,f)end
  end end end
 else for _,v in ipairs(j.points)do out[#out+1]=util.vector3(unpack(v))end end
 return out
end
local function choose()
 local pool={};local floor
 for _,j in ipairs(state.jobs)do if not j.done then floor=j.floor;break end end
 if floor then for _,j in ipairs(state.jobs)do if not j.done and j.floor==floor then pool[#pool+1]=j end end
 else if not state.returned then state.returned=true;local j={floor=state.entryFloor,points={state.entry},name='return to entrance'};state.jobs[#state.jobs+1]=j;pool={j}else core.sendGlobalEvent('AccessCellDone',{key=state.key,pass=state.pass,fail=state.fail});state=nil;return end end
 table.sort(pool,function(a,b)local pa=a.object and a.object.position or util.vector3(unpack(a.points[1]));local pb=b.object and b.object.position or util.vector3(unpack(b.points[1]));return (pa-self.position):length()<(pb-self.position):length()end)
 job=pool[1];local best;reasons={}
 for _,p in ipairs(candidates(job))do local found=find(p,job.floor)
  if found and(not best or(found.floorRoute and not best.floorRoute)or(not not found.floorRoute==not not best.floorRoute and found.length<best.length))then best=found end
 end
 if best then path=best;elapsed=0;print('ACCESS_START',state.key,job.ref or 'return',job.berth or 0,job.name,best.length,tostring(best.points[#best.points]))else for reason,count in pairs(reasons)do print('ACCESS_REJECT',state.key,job.ref or 'return',reason,count)end;result('NO_PATH')end
end
return {eventHandlers={ReviewBedCycleFinished=function()bedAuditPending=false end,AccessCell=function(d)
state=d;state.pass=0;state.fail=0;state.ingress={};local jobs={}
print('ACCESS_AGENT_BOUNDS',types.Actor.getPathfindingAgentBounds(self).halfExtents)
 floorRoutes.reset()
 for _,j in ipairs(d.jobs)do if j.bed then for berth=1,bed.capacity(j.object)do local row={};for k,v in pairs(j)do row[k]=v end;row.berth=berth;jobs[#jobs+1]=row end else jobs[#jobs+1]=j end end
 state.jobs=jobs;wait=2;path=nil;job=nil;camera.setMode(camera.MODE.FirstPerson,true);camera.setPitch(0);camera.setExtraYaw(0);camera.setExtraPitch(0)
 types.Player.setControlSwitch(self,types.Player.CONTROL_SWITCH.Controls,true);require('openmw.interfaces').Controls.overrideMovementControls(true)
end},engineHandlers={onFrame=function(dt)
 if not state or bedAuditPending then return end
 for _,z in ipairs(state.levels)do if not state.ingress[z]and math.abs(self.position.z-z)<floorTolerance and types.Actor.isOnGround(self)then
  local old=reasons;reasons={};local feet=safe(self.position,z);reasons=old
  if feet then state.ingress[z]=feet;print('ACCESS_FLOOR_ENTRY',state.key,z,feet)end
 end end
 if wait>0 then wait=wait-dt;return end
 if not job then choose();return end
 elapsed=elapsed+dt;sample=sample+dt;if sample>.25 then sample=0;print('ACCESS_POSITION',state.key,tostring(self.position))end
 if path then
  if not leaving and path.floorRoute and(math.abs(self.position.z-job.floor)>floorTolerance or(types.Actor.isOnGround(self)and not groundAt(self.position,job.floor)))and not lowStairStep(job.floor)then result('BAD_FLOOR');return end
  if not leaving and not path.floorRoute and not job.floorAttempt and math.abs(self.position.z-job.floor)<floorTolerance then
   job.floorAttempt=true
   local function quietSafe(p,z)local old=reasons;reasons={};local result=safe(p,z);reasons=old;return result end
   local best
   for _,goal in ipairs(candidates(job))do local feet=quietSafe(goal,job.floor)
    local route=feet and floorPath(self.position,feet,job.floor,quietSafe)
    if route and(not best or route.length<best.length)then best=route end
   end
   if best then path=best end
  end
  local r=stepRoute(dt)
  if leaving then
   if r=='arrived'then leaving=false;job=nil;path=nil;wait=.15
   elseif r=='blocked' or elapsed>45 then print('ACCESS_EXIT_BLOCKED',state.key,job.ref or 'return',self.position);leaving=false;job=nil;path=nil;wait=.15 end
  elseif r=='arrived' then
   if not types.Actor.isOnGround(self)then job.settle=(job.settle or 0)+dt;if job.settle>.75 then result('BAD_FLOOR')end
   elseif math.abs(self.position.z-job.floor)>floorTolerance or not groundAt(self.position,job.floor)then result('BAD_FLOOR')else result('PASS')end
  elseif r=='blocked' or elapsed>90 then result('BLOCKED')end
 end
end}}
