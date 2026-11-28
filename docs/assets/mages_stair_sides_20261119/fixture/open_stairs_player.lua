local self=require('openmw.self')
local types=require('openmw.types')
local util=require('openmw.util')
local input=require('openmw.input')
local camera=require('openmw.camera')
local nearby=require('openmw.nearby')
local walk=require('scripts.Requiem.bed_approach')
local cfg=require('scripts.Requiem.balance_config').nightRest
local started=false;local delay=0;local job=1;local route;local elapsed=0;local tick=0;local finished=false;local view=1
local views={{{-360,-250,-115},{120,-256,-170},"wide-hall-opening"},{{-40,20,-370},{-270,0,-380},"basement-stair-side"},{{-200,-270,-100},{-270,0,-260},"basement-stair-upper"},{{-200,-240,-80},{-256,-512,-100},"middle-stair-lower"},{{-20,-512,140},{-256,-512,-15},"middle-stair-upper"},{{240,70,145},{0,0,110},"upper-stair-lower"},{{-220,0,390},{0,0,245},"upper-stair-library"},{{-256,-70,-190},{-256,0,-20},"rear-ceiling-joins"},{{-128,-512,-200},{-256,-512,-100},"middle-stair-underside"},{{-256,-512,210},{-256,-512,-30},"middle-opening-above"},{{0,-70,330},{0,0,490},"upper-ceiling-joins"},{{-320,-610,-90},{-224,-512,-110},"middle-side-reverse"},{{-260,-310,-112},{-256,-128,-225},"rail-from-hall"},{{-256,30,-120},{-256,-128,-220},"rail-from-stair"},{{205,-70,130},{0,0,130},"upper-stair-side"}}
local paths={{{-420,-512,-250},{-420,-512,-250},{-368,-512,-234},{-336,-512,-202},{-304,-512,-170},{-272,-512,-138},{-240,-512,-106},{-208,-512,-74},{-176,-512,-42},{-144,-512,-10},{-92,-512,6},{-92,-512,6}},{{-70,-450,6},{-32,-440,6},{-32,-256,6},{205,-256,6},{205,-64,6},{164,0,6},{112,0,22},{80,0,54},{48,0,86},{16,0,118},{-16,0,150},{-48,0,182},{-80,0,214},{-112,0,246},{-164,0,262},{-164,-48,262}},{{-164,0,262},{-112,0,246},{-80,0,214},{-48,0,182},{-16,0,150},{16,0,118},{48,0,86},{80,0,54},{112,0,22},{164,0,6},{205,-64,6},{205,-256,6},{-32,-256,6},{-32,-440,6},{-70,-450,6},{-92,-512,6}},{{-92,-512,6},{-144,-512,-10},{-176,-512,-42},{-208,-512,-74},{-240,-512,-106},{-272,-512,-138},{-304,-512,-170},{-336,-512,-202},{-368,-512,-234},{-420,-512,-250},{-450,-495,-250}},{{-500,-440,-250},{-500,-200,-250},{-500,-50,-250},{-420,-50,-250},{-420,0,-250},{-420,0,-250},{-368,0,-266},{-336,0,-298},{-304,0,-330},{-272,0,-362},{-240,0,-394},{-208,0,-426},{-176,0,-458},{-144,0,-490},{-92,0,-506},{-80,0,-506}},{{-92,0,-506},{-144,0,-490},{-176,0,-458},{-208,0,-426},{-240,0,-394},{-272,0,-362},{-304,0,-330},{-336,0,-298},{-368,0,-266},{-420,0,-250},{-420,-50,-250},{-500,-50,-250},{-500,-440,-250},{-450,-495,-250}}}
local labels={"entry-to-second","second-to-library","library-to-second","second-to-entry","entry-to-basement","basement-to-entry"}
local function probe()
 local count,fail=0,0
 local flights={{-256,0,-256,180},{-256,-512,0,0},{0,0,256,180}}
 for _,f in ipairs(flights)do
  for x=-96,96,48 do for y=-96,96,48 do
   local a=math.rad(f[4]);local p=util.vector3(f[1]+math.cos(a)*x+math.sin(a)*y,f[2]-math.sin(a)*x+math.cos(a)*y,f[3]+15)
   for _,render in ipairs({false,true})do
    local hit=render and nearby.castRenderingRay(p,p+util.vector3(0,0,245),{ignore=self.object})or nearby.castRay(p,p+util.vector3(0,0,245),{ignore=self.object,collisionType=nearby.COLLISION_TYPE.World})
    count=count+1
    if not hit.hit or hit.hitPos.z-p.z<160 then fail=fail+1;print('OPEN_STAIRS_ROOF_FAIL',render,p,hit.hitPos)end
   end
  end end
 end
 local b=types.Actor.getPathfindingAgentBounds(self)
 print('OPEN_STAIRS_NATIVE_ROOFS',count,fail,'actor half extents',b.halfExtents)
end
return {eventHandlers={OpenStairsStart=function()started=true end},engineHandlers={onKeyPress=function(e)if e.code==input.KEY.F6 then view=view%#views+1;print('OPEN_STAIRS_VIEW',view,views[view][3])end end,onFrame=function(dt)
 local v=views[view];local eye=util.vector3(unpack(v[1]));local target=util.vector3(unpack(v[2]));local delta=target-eye
 camera.setMode(camera.MODE.Static,true);camera.showCrosshair(false);camera.setStaticPosition(eye);camera.setYaw(math.atan2(delta.x,delta.y));camera.setPitch(math.atan2(-delta.z,math.sqrt(delta.x^2+delta.y^2)));camera.setRoll(0);camera.setExtraYaw(0);camera.setExtraPitch(0)
 if not started or finished then return end
 delay=delay+dt;if delay<1 then return end
 if not route then
  if job>#paths then finished=true;walk.stop(self);print('OPEN_STAIRS_WALK_DONE',#paths,'PASS no intermediate teleports');return end
  local points={};for _,p in ipairs(paths[job])do points[#points+1]=util.vector3(unpack(p))end
  route={points=points,index=1};elapsed=0
  if job==1 then probe()end
  print('OPEN_STAIRS_WALK_START',job,labels[job],self.position)
 end
 elapsed=elapsed+dt;tick=tick+dt
 local result=walk.step(self,route,dt)
 local p=route.points[route.index]
 if p then local turn=util.normalizeAngle(math.atan2(p.x-self.position.x,p.y-self.position.y)-self.rotation:getYaw());if math.abs(turn)>math.rad(8)then self.controls.movement=0;route.movement=0 end end
 if tick>.5 then tick=0;print('OPEN_STAIRS_WALK_TRACE',job,route.index,self.position,types.Actor.isOnGround(self))end
 if result=='blocked'or elapsed>120 then walk.stop(self);finished=true;print('OPEN_STAIRS_WALK_FAIL',job,labels[job],result or 'timeout',self.position);return end
 if result=='arrived'then
  local goal=route.points[#route.points]
  if not types.Actor.isOnGround(self)or math.abs(self.position.z-goal.z)>5 then walk.stop(self);finished=true;print('OPEN_STAIRS_WALK_FAIL',job,'arrival not grounded',self.position);return end
  print('OPEN_STAIRS_WALK_PASS',job,labels[job],self.position);job=job+1;route=nil
 end
end}}
