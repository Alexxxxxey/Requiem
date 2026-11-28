local function read(p)local f=assert(io.open(p));local s=f:read('*a');f:close();return s end
local cfg=require('scripts.Requiem.balance_config').telekinesis
local V={};V.__index=V
function V:length()return math.sqrt(self.x^2+self.y^2+self.z^2)end
local function vec(x,y,z)return setmetatable({x=x,y=y,z=z},V)end
function V.__add(a,b)return vec(a.x+b.x,a.y+b.y,a.z+b.z)end
function V.__sub(a,b)return vec(a.x-b.x,a.y-b.y,a.z-b.z)end
function V.__mul(a,b)return vec(a.x*b,a.y*b,a.z*b)end
local cell={isInSameSpace=function(_,o)return o.cell==cell end}
cell.isInSameSpace=function(_,o)return o.cell==cell end
local player={position=vec(0,0,0),rotation={getYaw=function()return 0 end},cell=cell,isValid=function()return true end}
player.object=player
local item={position=vec(0,500,0),cell=cell,isValid=function()return true end,recordId='item',rotation={},owner='owner',count=3}
local requests,releases,messages=0,0,0
local event,hit
local env=setmetatable({active=true,engaged=true,physicsMissingShown=false,sequence=7,target=item,cfg=cfg,
 castingStatus={blocksMagic=function()return false end,magicAttempt=function()return true end,blocksSpell=function()return false end},
 self=player,util={vector3=vec},nearby={castRay=function()return hit end},
 core={sendGlobalEvent=function(name,data)assert(name=='RequiemTelekinesisPlaceItem');requests=requests+1;event=data end},
 ui={showMessage=function()messages=messages+1 end},L=function(k)return k end,
 release=function()releases=releases+1 end,requiemDebugEnabled=function()return false end},{__index=_G})
local chunk=assert(read('scripts/Requiem/telekinesis_player.lua'):match('(local function onPhysicsMissing%b().-)\nlocal function reset'))
local f=assert(loadstring(chunk..'\nreturn onPhysicsMissing'));setfenv(f,env);local fallback=f()
fallback({target=item,token=6});assert(requests==0)
fallback({target=item,token=7});assert(requests==1 and releases==1)
assert(event.destination.y==100 and event.destination.z==60)
fallback({target=item,token=7});assert(requests==1)
env.physicsMissingShown=false;hit={hit=true,hitPos=vec(0,40,60)}
fallback({target=item,token=7});assert(requests==1 and messages==1)
env.physicsMissingShown=false;hit={hit=true,hitPos=vec(0,80,60)}
fallback({target=item,token=7});assert(requests==2 and event.destination.y==60)
local t={Player={objectIsInstance=function(o)return o==player end}}
for _,name in ipairs({'Weapon','Armor','Clothing','Potion','Ingredient','Miscellaneous','Book','Apparatus','Lockpick','Probe','Repair','Light'})do
 t[name]={objectIsInstance=function(o)return o==item end}
end
package.loaded['openmw.types']=t
package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end}
local moves=0
item.teleport=function(o,dest,pos,rot)assert(o==item and dest==cell and rot==item.rotation);moves=moves+1 end
local global=dofile('scripts/Requiem/telekinesis_global.lua')
global.eventHandlers.RequiemTelekinesisPlaceItem(event)
assert(moves==1 and item.owner=='owner' and item.count==3)
item.recordId=require('scripts.Requiem.balance_config').magic.alteration.spells.requiem_alt_light.orb.recordId
global.eventHandlers.RequiemTelekinesisPlaceItem(event);assert(moves==1)
item.recordId='item'
item.cell=nil;global.eventHandlers.RequiemTelekinesisPlaceItem(event);assert(moves==1)
item.cell=cell;event.destination=vec(0,1000,0);global.eventHandlers.RequiemTelekinesisPlaceItem(event);assert(moves==1)
-- Item bridge reports once per hold, resets on release, and uses physics if present.
local I={}
local reports=0
player.sendEvent=function(_,name,data)assert(name=='RequiemTelekinesisPhysicsMissing' and data.token==9);reports=reports+1 end
package.loaded['openmw.interfaces']=I
package.loaded['openmw.self']=item
package.loaded['openmw.util']={vector3=vec}
local bridge=dofile('scripts/Requiem/telekinesis_item.lua')
local data={targetPosition=item.position,culprit=player,token=9}
bridge.eventHandlers.RequiemTelekinesisPull(data);bridge.eventHandlers.RequiemTelekinesisPull(data);assert(reports==1)
bridge.eventHandlers.RequiemTelekinesisRelease({});bridge.eventHandlers.RequiemTelekinesisPull(data);assert(reports==2)
I.LuaPhysics={physicsObject={applyImpulse=function()end}}
bridge.eventHandlers.RequiemTelekinesisRelease({});bridge.eventHandlers.RequiemTelekinesisPull(data);assert(reports==2)
io.write('PASS: missing-physics one relocation after hold; stale/duplicate ignored; wall clearance; range/world authority; original item ownership/stack; repeated casts; existing physics branch retained\n')
