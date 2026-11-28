-- Production GLOBAL event handlers, two contenders, deferred placement and a current save.
local cell,otherCell={},{}
local clock=0
local v={}
v.__sub=function(a,b)return setmetatable({x=a.x-b.x},v)end
v.__index={length=function(a)return math.abs(a.x)end}
local function point(x,y,z)return setmetatable({x=x,y=y or 0,z=z or 0},v)end
local function object(id,x,kind)
    return {id=id,cell=cell,enabled=true,position=point(x),kind=kind,
        isValid=function()return true end,sendEvent=function(a,name,data)a.reply,a.response=name,data end,
        teleport=function(a,_,p)a.position=p end}
end
local world={activeActors={},players={}}
package.loaded['openmw.world']=world
package.loaded['openmw.types']={Activator={},NPC={objectIsInstance=function(a)return a.kind=='actor' end},
    Actor={isDead=function(a)return a.dead==true end}}
package.loaded['openmw.core']={getSimulationTime=function()return clock end}
package.loaded['openmw.util']={vector3=point,transform={rotateZ=function(r)return r end}}
package.loaded['openmw.storage']={globalSection=function()return {setLifeTime=function()end}end,LIFE_TIME={Temporary=2}}
package.loaded['openmw.interfaces']={Activation={addHandlerForType=function()end}}
package.loaded['scripts.Requiem.night_rest_bed']={}
package.loaded['scripts.Requiem.bed_motion']={slotKey=function(furniture)return furniture.id end}
package.loaded['scripts.Requiem.chair_motion']={profile=function(c)return c.kind=='chair' end,
    inColumn=function(p,q)return (p-q):length()<16 end}
local controller=dofile('scripts/Requiem/night_rest_global.lua')
local chair,other=object('chairA',80,'chair'),object('chairB',200,'chair')
local a,b=object('A',0,'actor'),object('B',10,'actor')
world.activeActors={a,b}
local function move(actor,ref,op,token,exit,matchPose,supportZ)
    controller.eventHandlers.RequiemChairMove({actor=actor,chair=ref,move=op,token=token,
        fit={anchor=ref.position,yaw=0},exitPosition=exit,matchPose=matchPose,supportZ=supportZ})
end
local function refused(actor,busy)
    assert(actor.reply=='RequiemChairRefused' and actor.response.occupied==busy)
end
move(a,chair,'claim',1);assert(a.reply=='RequiemChairGranted')
move(b,chair,'claim',1);refused(b,true)
move(a,other,'claim',2);refused(a,false)
move(b,other,'claim',2);assert(b.reply=='RequiemChairGranted') -- independent placed reference
local flank=point(151)
move(b,other,'place',2,flank);move(b,other,'aligned',2)
move(b,other,'place',2,other.position) -- re-alignment during load must preserve the floor exit
move(b,other,'release',2);assert(b.position==flank)
move(a,chair,'claim',1);assert(a.reply=='RequiemChairGranted') -- retry after save
move(b,chair,'release',1);move(a,chair,'place',1);assert(a.position==chair.position)
move(a,chair,'aligned',1)
local saved=controller.engineHandlers.onSave();assert(saved[chair.id].actor==a)
controller.engineHandlers.onLoad(saved);clock=1000
move(b,chair,'claim',2);refused(b,true)
move(a,chair,'release',1);assert(a.position.x==0)
move(b,chair,'claim',3);assert(b.reply=='RequiemChairGranted')
move(b,chair,'place',3);move(b,chair,'aligned',3)
move(a,chair,'release',1);move(b,chair,'release',2)
assert(controller.engineHandlers.onSave()[chair.id].token==3)
b.dead=true;world.activeActors={a};move(a,chair,'claim',4);assert(a.reply=='RequiemChairGranted')
move(a,chair,'release',4)
b.dead=false;b.cell=otherCell;move(b,chair,'claim',4);refused(b,false)
move(a,chair,'claim',5)
move(a,chair,'place',5,flank,true)
assert(a.reply=='RequiemChairWillPlace' and a.response.root==chair.position and a.position~=chair.position)
controller.engineHandlers.onUpdate()
assert(a.position~=chair.position) -- prepare the pose before the physical move
clock=clock+.02;controller.engineHandlers.onUpdate();assert(a.position==chair.position)
move(a,chair,'release',5);assert(a.position==flank)
move(a,chair,'claim',6);move(a,chair,'place',6,nil,true);move(a,chair,'release',6)
clock=clock+.02;controller.engineHandlers.onUpdate();assert(a.position==flank)
print('PASS: one placed chair, simultaneous claims, current save, late messages, release, death and cell change')
-- A normal rise cues a matched move to the floor and keeps its reservation
-- through that move and the short visual exit. A late release cannot move it again.
move(a,chair,'claim',7);move(a,chair,'place',7,flank);move(a,chair,'aligned',7)
move(a,chair,'exit',7)
assert(a.reply=='RequiemChairWillPlace' and a.response.exiting and a.response.root==flank)
assert(a.position==chair.position)
move(b,chair,'claim',8);b.cell=cell -- restore the second contender
controller.engineHandlers.onUpdate();assert(a.position==chair.position)
local held=controller.engineHandlers.onSave();controller.engineHandlers.onLoad(held)
move(a,chair,'exit',7) -- current load re-arms the still pending physical move
clock=clock+.02;controller.engineHandlers.onUpdate()
assert(a.position==flank and controller.engineHandlers.onSave()[chair.id].exiting)
move(b,chair,'claim',8);refused(b,true)
controller.engineHandlers.onLoad(controller.engineHandlers.onSave())
local floor=a.position
move(a,chair,'release',7)
assert(a.position==floor and not controller.engineHandlers.onSave()[chair.id])
print('PASS matched chair floor transfer, exit reservation, current load and single release')
move(a,chair,'claim',9);move(a,chair,'place',9,flank,true,40)
assert(a.response.root.z==40,'predicted tabletop support uses its full allowed rise, not walking-step height')
clock=clock+.02;controller.engineHandlers.onUpdate();assert(a.position.z==40)
move(a,chair,'release',9);assert(a.position==flank)
move(a,chair,'claim',10);move(a,chair,'place',10,nil,true,65)
assert(a.response.root==chair.position,'a support outside the centralized limit cannot change the destination')
move(a,chair,'release',10)
print('PASS predicted chair support: matched move, original floor return and bounded global admission')
