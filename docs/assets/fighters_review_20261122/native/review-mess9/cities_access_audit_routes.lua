-- Review-only floor routes. Native pathgrids can cross newly placed furniture;
-- a missing navmesh link also does not prove that a person cannot walk there.
-- Sample supported standing positions and clear, short connections. The PLAYER
-- still walks every segment with normal collision; this never moves an actor.
local nearby=require('openmw.nearby')
local util=require('openmw.util')
local M={};local grids={};local step=16
local stepHeight=require('scripts.Requiem.balance_config').nightRest.walkStepHeight
local floorTolerance=stepHeight+2
local function distance(a,b)return (a-b):length()end
function M.reset()grids={}end
function M.find(source,goal,floor,jobs,bounds,safe,area)
 if math.abs(source.z-floor)>floorTolerance then return end
 local key=tostring(floor);local grid=grids[key]
 local radius=math.max(bounds.halfExtents.x,bounds.halfExtents.y)+4 -- same conservative jamb margin as standing probes
 local mask=nearby.COLLISION_TYPE.World+nearby.COLLISION_TYPE.Door
 local function clear(a,b)
  if distance(a,b)<1 then return true end
  for _,h in ipairs({radius+stepHeight,bounds.halfExtents.z*2-radius})do
   local lift=util.vector3(0,0,h)
   if nearby.castRay(a+lift,b+lift,{radius=radius,collisionType=mask}).hit then return false end
  end
  local samples=math.ceil(distance(a,b)/16)
  for i=1,samples do if not safe(a+(b-a)*(i/samples),floor)then return false end end
  return true
 end
 if not grid then
  local minX,maxX,minY,maxY=math.min(source.x,goal.x),math.max(source.x,goal.x),math.min(source.y,goal.y),math.max(source.y,goal.y)
  if area then minX,maxX,minY,maxY=area[1],area[2],area[3],area[4]end
  for _,j in ipairs(jobs)do if j.floor==floor then for _,p in ipairs(j.points)do
   minX=math.min(minX,p[1]);maxX=math.max(maxX,p[1]);minY=math.min(minY,p[2]);maxY=math.max(maxY,p[2])
  end end end
  minX=math.floor((minX-160)/step)*step;maxX=math.ceil((maxX+160)/step)*step
  minY=math.floor((minY-160)/step)*step;maxY=math.ceil((maxY+160)/step)*step
  grid={nodes={},at={},edges={},nativeAnchors={}}
  for x=minX,maxX,step do grid.at[x]={};for y=minY,maxY,step do
   local p=safe(util.vector3(x,y,floor+1),floor)
   if p then local n=#grid.nodes+1;grid.nodes[n]=p;grid.at[x][y]=n;grid.edges[n]={}end
  end end
  for x,row in pairs(grid.at)do for y,n in pairs(row)do
   for _,d in ipairs({{step,0},{0,step},{step,step},{step,-step}})do
    local other=grid.at[x+d[1]]and grid.at[x+d[1]][y+d[2]]
    if other and clear(grid.nodes[n],grid.nodes[other])then
     local cost=distance(grid.nodes[n],grid.nodes[other]);grid.edges[n][other]=cost;grid.edges[other][n]=cost
    end
   end
  end end
  grids[key]=grid;print('ACCESS_FLOOR_ROUTE',floor,#grid.nodes)
 end
 -- A 32-unit grid can miss a narrow stock doorway. Borrow the native
 -- navigator's interior corners, keeping only points and connections admitted
 -- by the same body, support and furnishing checks as every grid edge.
 local flags=nearby.NAVIGATOR_FLAGS
 local status,corners=nearby.findPath(source,goal,{agentBounds=bounds,includeFlags=flags.Walk+(flags.OpenDoor or 0)+(flags.UsePathgrid or 0),destinationTolerance=48})
 if status==nearby.FIND_PATH_STATUS.Success then for i=2,#corners-1 do
  local c=corners[i]
  if math.abs(c.z-floor)<floorTolerance then
   local anchorKey=math.floor(c.x/4)..':'..math.floor(c.y/4)
   local p=not grid.nativeAnchors[anchorKey]and safe(c,floor)
   if p then
    grid.nativeAnchors[anchorKey]=true;local n=#grid.nodes+1;grid.edges[n]={}
    for v,q in ipairs(grid.nodes)do local d=distance(p,q)
     if d<128 and clear(p,q)then grid.edges[n][v]=d;grid.edges[v][n]=d end
    end
    grid.nodes[n]=p;grid.source=nil
   end
  end
 end end
 if not grid.source or distance(source,grid.source)>.01 then
  grid.source=source;grid.cost={};grid.parent={};local open={}
  for n,p in ipairs(grid.nodes)do local d=distance(source,p)
   if d<96 and clear(source,p)then grid.cost[n]=d;grid.parent[n]=0;open[n]=true end
  end
  while next(open)do
   local n;for v in pairs(open)do if not n or grid.cost[v]<grid.cost[n]then n=v end end
   open[n]=nil
   for v,cost in pairs(grid.edges[n])do local d=grid.cost[n]+cost
    if not grid.cost[v]or d<grid.cost[v]then grid.cost[v]=d;grid.parent[v]=n;open[v]=true end
   end
  end
 end
 local endpoint,best
 for n,p in ipairs(grid.nodes)do local d=distance(p,goal)
  if grid.cost[n]and d<96 and(not best or grid.cost[n]+d<best)and clear(p,goal)then endpoint=n;best=grid.cost[n]+d end
 end
 if not endpoint then return end
 local reversed={};local n=endpoint
 while n~=0 do reversed[#reversed+1]=grid.nodes[n];n=grid.parent[n]end
 local points={};for i=#reversed,1,-1 do points[#points+1]=reversed[i]end
 points[#points+1]=goal
 -- Straighten only connections admitted by the same collision/support probes.
 local out={};local pos=source;local i=1
 while i<=#points do local last=i
  for j=i+1,#points do if distance(pos,points[j])<192 and clear(pos,points[j])then last=j end end
  out[#out+1]=points[last];pos=points[last];i=last+1
 end
 return {points=out,index=1,length=best,start=source,floorRoute=true}
end
return M
