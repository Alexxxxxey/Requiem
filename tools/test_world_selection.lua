-- Actual optional selector and the shared native-ray bridge.
local clock,mode,hud,paused,controls=0,nil,true,false,true
local function v(x,y,z)
 return setmetatable({x=x,y=y,z=z},{__add=function(a,b)return v(a.x+b.x,a.y+b.y,a.z+b.z)end,
 __sub=function(a,b)return v(a.x-b.x,a.y-b.y,a.z-b.z)end,
 __mul=function(a,n)return v(a.x*n,a.y*n,a.z*n)end,
 __index={length=function(a)return math.sqrt(a.x*a.x+a.y*a.y+a.z*a.z)end,
 normalize=function(a)local l=math.sqrt(a.x*a.x+a.y*a.y+a.z*a.z);return v(a.x/l,a.y/l,a.z/l)end}})
end
local self={position=v(0,0,0)}
local cameraMode=2
local camera={MODE={ThirdPerson=2,FirstPerson=1},getMode=function()return cameraMode end,
 getPosition=function()return v(0,-100,0)end,getThirdPersonDistance=function()return 100 end,
 viewportToWorldVector=function(p)return v((p.x-.5)*100,100,(.5-p.y)*100)end,
 worldToViewportVector=function(p)return v(500+p.x,500-p.z,100+p.y)end}
local ui={TYPE={Image='Image'},screenSize=function()return v(1000,1000)end,texture=function(p)return p end,
 create=function()error('selection must not draw a target marker')end}
local I={UI={getMode=function()return mode end,isHudVisible=function()return hud end}}
local core={getRealTime=function()return clock end,getGMST=function()return 192 end,isWorldPaused=function()return paused end}
local types={Item={objectIsInstance=function(o)return o.item end,isCarriable=function(o)return o.carriable~=false end},
 Player={CONTROL_SWITCH={Controls=1},getControlSwitch=function()return controls end}}
local function object(id,x,y,z)
 local o={id=id,enabled=true,count=1,position=v(x,y,z),item=true}
 o.type={record=function()return {name=id}end}
 function o:isValid()return not self.invalid end
 function o:getBoundingBox()return {center=self.position,halfSize=v(10,10,10)}end
 return o
end
local a,b,wall=object('a',70,0,0),object('b',100,0,0),object('wall',0,0,0)
wall.type.record=function()return {name=''}end
local blocked,direct=false,nil
local calls=0
local nearby={items={a,b},actors={},doors={},containers={},activators={},castRenderingRay=function(from,to,options)
 assert(options.ignore==self);calls=calls+1
 local x=(to.x-from.x)/(to.y-from.y)*1000
 local hit
 if math.abs(x)<1 then hit=direct else hit=x<85 and a or b end
 if blocked then hit=wall end
 return {hitObject=hit,hitPos=hit and hit.position or v(0,500,0)}
end}
package.loaded['openmw.core']=core;package.loaded['openmw.ui']=ui;package.loaded['openmw.interfaces']=I
package.loaded['openmw.self']=self;package.loaded['openmw.camera']=camera;package.loaded['openmw.nearby']=nearby
package.loaded['openmw.types']=types;package.loaded['openmw.util']={vector2=function(x,y)return {x=x,y=y}end,vector3=v,color={rgb=function()return {}end}}
local selection=require('extras.requiem_engine_ui.scripts.RequiemEngineUI.world_selection')
selection.update();assert(calls==0,'old engine unexpectedly queried selection')
local leased,last,native=nil,nil,nil
ui._requiemWorldTooltips={selectionVersion=1,setSelectionPoint=function(player,p)assert(player==self);leased=p;last=p end,
 getSelectionPoint=function()return leased end,getTarget=function()return native end}
selection.update();assert(last and math.abs(last.x-.57)<.001,'closest visible candidate not selected')
native=a;selection.update() -- Acknowledged target must not cause any UI creation.
-- A near-center candidate behind a wall must never be selected.
blocked=true;clock=.1;selection.update();assert(last==nil)
blocked=false;clock=.2;selection.update();assert(last)
a.invalid=true;selection.update();assert(last and math.abs(last.x-.6)<.001,'invalid target retained between scans')
a.invalid=false;direct=b;clock=.3;selection.update();assert(last==nil,'exact center target lost priority')
direct=nil;a.position=v(70,0,0);b.position=v(500,0,0);clock=.4;selection.update();assert(last)
a.position=v(70,0,300);clock=.5;selection.update();assert(last==nil,'out-of-reach object selected')
a.position=v(500,0,0);clock=.6;selection.update();assert(last==nil,'off-screen/radius object selected')
a.position=v(70,0,0)
for _,flag in ipairs({'menu','first','pause','hud','controls'})do
 mode=flag=='menu' and 'Inventory' or nil;cameraMode=flag=='first' and 1 or 2
 paused=flag=='pause';hud=flag~='hud';controls=flag~='controls'
 clock=clock+.1;selection.update();assert(last==nil,'selection leaked into '..flag)
end
mode=nil;cameraMode=2;paused=false;hud=true;controls=true
clock=1.5;selection.update();assert(last)
-- SharedRay uses its supported setter and the same acknowledged viewport point.
local focus=require('scripts.Requiem.world_focus')
assert(focus.cameraDistance()==100,'actual third-person orbit distance was ignored')
assert(focus.interactionDistance(v(0,180,0))==180,'shared interaction metric measured from the camera')
local rayFrom,rayTo=focus.rayEndpoints(320)
assert(math.abs((rayTo-rayFrom):length()-420)<.001,'station/context trace lost actual camera compensation')
assert(focus.viewportPoint()==leased)
local fn,installs
I.SharedRay={version=1,setRayType=function(f)fn=f;installs=(installs or 0)+1 end}
focus.installSharedRay();focus.installSharedRay();assert(installs==1 and fn)
local from,to=v(0,-100,0),v(0,200,0)
fn(from,to,{ignore=self});assert(last,'bridge should not mutate selection')
cameraMode=1;assert(not focus.viewportPoint() and focus.cameraDistance()==0)
selection.release();assert(not leased)
setmetatable(ui._requiemWorldTooltips,{__index=function()error('strict missing API')end})
ui._requiemWorldTooltips.selectionVersion=nil
selection.update();assert(not focus.viewportPoint())
print('PASS: actual third-person ranking without marker, direct-target priority, visibility/range, invalidation, GUI/FP/pause/control guards and supported SharedRay bridge')
