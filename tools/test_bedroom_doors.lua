-- Authorisation runs in the actual global scheduler, with the real Pelagiad binding.
local town=require('scripts.Requiem.settlement_schedule').get('pelagiad')
local cfg=require('scripts.Requiem.balance_config').propertyWatch
local index=0x1db0
local row=town.residents[index]
assert(row.id=='uulernil' and row.bedroomDoors[1][1]==0xb994 and row.bedroomDoors[1][2]==10)
town.roster={index}
local vmeta={}
local function v(x,y,z)return setmetatable({x=x,y=y or 0,z=z or 0},vmeta)end
vmeta.__sub=function(a,b)return v(a.x-b.x,a.y-b.y,a.z-b.z)end
vmeta.__index={length=function(a)return math.sqrt(a.x*a.x+a.y*a.y+a.z*a.z)end}
local cell={name=row.home,id='room',isExterior=false}
local function obj(record)return {id=record,recordId=record,cell=cell,enabled=true,owner={},position=v(0),isValid=function()return true end}end
local actor,bed,door=obj(row.id),obj('bed'),obj('room-door')
local other=obj(row.id)
bed.owner.recordId=row.id;door.level=10;door.locked=true;door.closed=true
local opened=0
function door:activateBy(who)assert(who==actor);opened=opened+1 end
local objects={[index]=actor,[row.bed]=bed,[0xb994]=door}
local exterior={name='Pelagiad',isExterior=true,gridX=0,gridY=-7}
local entrance=town.places[row.day]
local front,back=obj('shop-front'),obj('shop-exit')
front.cell=exterior;front.dest=cell;back.dest=exterior
front.teleport=true;back.teleport=true;front.level=0
objects[entrance.outer]=front;objects[entrance.inner]=back
local blank={isValid=function()return false end}
local now,sim,sent=23,0
actor.hasScript=function()return true end
actor.sendEvent=function(_,_,task)sent=task end
local world={players={{cell=cell}},activeActors={actor},getObjectByFormId=function(i)return objects[i] or blank end,
 mwscript={getGlobalScript=function()end},getCellByName=function()return cell end,
 getExteriorCell=function()return {isExterior=true} end}
local core={getGameTime=function()return now*3600 end,getSimulationTime=function()return sim end,getFormId=function(_,i)return i end,
 weather={getCurrent=function()end}}
local types={NPC={objectIsInstance=function(a)return a==actor or a==other end},Actor={isDead=function(a)return a.dead end},
 Activator={objectIsInstance=function(a)return a==bed end},Static={},
 Door={objectIsInstance=function(a)return a==door or a==front or a==back end,isTeleport=function(a)return a.teleport end,
 destCell=function(a)return a.dest end,
 isClosed=function(a)return a.closed end,record=function(a)return {mwscript=a.script}end},
 Lockable={getLockLevel=function(a)return a.level end,isLocked=function(a)return a.locked end,
 getKeyRecord=function(a)return a.key end,getTrapSpell=function(a)return a.trap end,unlock=function(a)a.locked=false end,
 lock=function(a,level)a.locked=true;a.level=level end}}
package.loaded['openmw.core']=core;package.loaded['openmw.world']=world;package.loaded['openmw.types']=types
package.loaded['openmw.util']={vector3=v}
local global=dofile('scripts/Requiem/settlement_schedule_global.lua')
local function tick()sim=sim+10;global.engineHandlers.onUpdate(10)end
tick();assert(sent.kind=='bed' and sent.furniture==bed)
assert(front.locked and not back.locked,'shop closes while the owner is walking to his bedroom')
local request={actor=actor,door=door,bed=bed,key=sent.key}
local function reject(label)
 local before=opened;global.eventHandlers.RequiemSettlementRoomDoor(request)
 assert(opened==before and door.locked,label)
end
request.actor=other;reject('duplicate base record cannot claim placed access');request.actor=actor
request.key='stale';reject('stale night');request.key=sent.key
for _,field in ipairs({'key','trap','script'}) do door[field]='external';reject(field);door[field]=nil end
for _,field in ipairs({'teleport'}) do door[field]=true;reject(field);door[field]=nil end
door.level=20;reject('changed lock');door.level=10
door.owner.recordId='someone else';reject('foreign owner');door.owner.recordId=nil
door.owner.factionId='guild';reject('faction lock');door.owner.factionId=nil
door.globalVariable='quest';reject('quest lock');door.globalVariable=nil
actor.position=v(cfg.doorReachDistance+1);reject('remote door');actor.position=v(0)
local doors=row.bedroomDoors;row.bedroomDoors={};reject('unreviewed door');row.bedroomDoors=doors
bed.owner.recordId='someone else';reject('foreign bed');bed.owner.recordId=row.id
actor.dead=true;reject('dead');actor.dead=nil
now=30;reject('dawn invalidates night');now=23
local saved=global.engineHandlers.onSave();global.engineHandlers.onLoad(saved);tick()
request.key=sent.key
global.eventHandlers.RequiemSettlementRoomDoor(request)
assert(not door.locked and opened==1,'reviewed own bedroom must unlock and activate after current load')
door.locked=true;now=30;tick();assert(sent.kind=='post')
assert(not front.locked and not back.locked,'the street entrance reopens at dawn')
request.key=sent.key;request.bed=nil
global.eventHandlers.RequiemSettlementRoomDoor(request)
assert(not door.locked and opened==2,'awake owner must also be able to leave a locked bedroom')
print('PASS: Uulernil bedroom access, placed identity, current schedule/load, range and external lock protections')

-- From the bedroom the final work post is on the floor below. Native Travel
-- can refuse to move while the door is locked; probe the reviewed door itself.
vmeta.__add=function(a,b)return v(a.x+b.x,a.y+b.y,a.z+b.z)end
vmeta.__mul=function(a,b)return v(a.x*b,a.y*b,a.z*b)end
actor.object=actor;actor.isActive=function()return true end
actor.position=v(0);door.position=v(100,100);door.locked=true
local bounds={halfExtents=v(24,24,60)}
types.Actor.canMove=function()return true end
types.Actor.getPathfindingAgentBounds=function()return bounds end
local requests,travel={},{}
core.sendGlobalEvent=function(name,data)
 assert(name=='RequiemSettlementRoomDoor');requests[#requests+1]=data
end
package.loaded['openmw.self']=actor
package.loaded['openmw.nearby']={getObjectByFormId=world.getObjectByFormId,COLLISION_TYPE={World=1,Door=2,HeightMap=4},
 castRay=function(from,to)
  assert(to.x>from.x and to.y>from.y,'probe must face the reviewed room door, not the downstairs counter')
  return {hit=true,hitObject=door,hitPos=v(100,100,60)}
 end}
package.loaded['openmw.interfaces']={AI={isFleeing=function()return false end,
 forEachPackage=function(cb)for _,p in ipairs(travel)do cb(p)end end,
 filterPackages=function(keep)for i=#travel,1,-1 do if not keep(travel[i])then table.remove(travel,i)end end end,
 startPackage=function(p)travel[#travel+1]=p end}}
local controller=dofile('scripts/Requiem/settlement_schedule_actor.lua')
assert(sent.roomDoors==row.bedroomDoors)
sent.point=v(0,0,-256)
controller.eventHandlers.RequiemSettlementTask(sent)
assert(#requests==1 and requests[1].door==door and requests[1].key==sent.key)
assert(#travel==1 and travel[1].destPosition==sent.point,'door probe must preserve the actual work destination')
print('PASS: locked-bedroom exit probes the reviewed visible door when the final work post is downstairs')

-- A reviewed unlocked landing may lie behind a shared bed, while the final
-- teleport is downstairs. Walk to that door first, then keep the real task.
door.locked=false;door.closed=true;actor.position=v(0)
local landing={kind='door',index=index,key='shared-exit',source=row.home,point=v(0,0,-256),homeExitDoor=0xb994}
landing.town,landing.period,landing.day=sent.town,sent.period,sent.day
controller.eventHandlers.RequiemSettlementTask(landing)
assert(#travel==1 and travel[1].destPosition==door.position)
assert(opened==3,'the ordinary landing door opens through native activation')
door.closed=false;sim=sim+10
controller.engineHandlers.onUpdate(10)
assert(travel[1].destPosition==door.position,'opening the door must not skip the landing while the NPC is still behind the bed')
actor.position=door.position;sim=sim+10
controller.engineHandlers.onUpdate(10)
assert(#travel==1 and travel[1].destPosition==landing.point,'opening the landing must resume the final exit')
local snapshot=controller.engineHandlers.onSave()
assert(snapshot.task.homeExitDoor==0xb994 and snapshot.exitDoorPassed)
controller.engineHandlers.onLoad(snapshot)
door.closed=true;door.locked=true;actor.position=v(0);landing.key='externally-locked-shared-exit'
controller.eventHandlers.RequiemSettlementTask(landing)
assert(door.locked and opened==3 and travel[1].destPosition==landing.point,'the shared landing must not grant lock access')
print('PASS: reviewed shared-bedroom landing is approached and opened before the downstairs exit, with the original task retained')
