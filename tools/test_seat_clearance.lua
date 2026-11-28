-- The real seat solver and its probes with a tabletop of known position.
local vec={}
vec.__index={length=function(a)return math.sqrt(a:dot(a))end,
    dot=function(a,b)return a.x*b.x+a.y*b.y+a.z*b.z end}
local function v(x,y,z)return setmetatable({x=x,y=y,z=z},vec)end
vec.__add=function(a,b)return v(a.x+b.x,a.y+b.y,a.z+b.z)end
vec.__sub=function(a,b)return v(a.x-b.x,a.y-b.y,a.z-b.z)end
vec.__unm=function(a)return v(-a.x,-a.y,-a.z)end
vec.__mul=function(a,k)return v(a.x*k,a.y*k,a.z*k)end
local function rotation(yaw)
    return setmetatable({},{__mul=function(_,p)
        local c,s=math.cos(yaw),math.sin(yaw)
        return v(c*p.x+s*p.y,-s*p.x+c*p.y,p.z)
    end})
end
package.loaded['openmw.util']={vector3=v,transform={rotateZ=rotation}}
package.loaded['openmw.types']={Static={objectIsInstance=function()return true end,record=function(o)return o end}}
package.loaded['scripts.Requiem.bed_motion']={actorHeight=function()return 1 end}
local M=require('scripts.Requiem.chair_motion')
local seat={scale=1,enabled=true,isValid=function()return true end,rotation=rotation(0),position=v(0,0,0)}
local actor={position=v(40,72,0)}
local minX,maxX,minY,maxY,level
local closedSide=0
local surface,shinBlock
local divider=false
local near={COLLISION_TYPE={World=1,Door=2},castRay=function(a,b,o)
    assert((o.ignore==seat or o.ignore==nil) and (o.collisionType==3 or o.collisionType==1))
    local barrier=closedSide~=0 and math.abs(a.x)>30 and math.abs(a.x)<56
        and (closedSide==2 or a.x*closedSide>0) and a.z>25 and b.z<25
    local wall=divider and a.z==b.z and (a.x-25)*(b.x-25)<0
    local top=a.x>=minX and a.x<=maxX and a.y>=minY and a.y<=maxY and a.z>=level and b.z<=level
    local shin=shinBlock and a.y>=18 and a.y<=53 and a.z>=0 and b.z<=0
    return {hit=barrier or wall or top or shin,hitObject=top and surface or nil}
end}
seat.model='f/furn_com_chair_03.nif'
local row=M.profile(seat)
assert(row.titleKey=='FurnitureChair')
minX,maxX,minY,maxY,level=-60,60,-80,10,23
assert(not M.seat(seat,actor,row,near)) -- table covers torso
minY,maxY=-80,-15
local fit=assert(M.seat(seat,actor,row,near))
assert(fit.side==-1) -- table clears the lap but blocks walking straight through it
fit.entry=v(0,0,-36)
assert(M.clear(seat,fit,near) and M.group(fit,-4)=='requiemchairleft30')
fit.side=0;assert(not M.clear(seat,fit,near))
assert(M.seat(seat,{position=v(-40,72,0)},row,near).side==1)
closedSide=1;assert(M.seat(seat,actor,row,near).side==1) -- nearest flank blocked
closedSide=2;assert(not M.seat(seat,actor,row,near))
closedSide=0
divider=true;assert(M.seat(seat,actor,row,near).side==1);divider=false
level=7;assert(not M.seat(seat,actor,row,near)) -- a low apron catches the lap
maxY=-100;assert(M.seat(seat,actor,row,near).side==0) -- free approach keeps the front clip
-- A real tabletop in foot reach gives a fixed-facing chair the same dining
-- support mode as a bench. Prefer the open flank even before the front ray
-- starts intersecting the table; preserve permission to stand at that flank.
surface={recordId='furn_com_table_04',model='f/furn_com_table_04.nif',type=package.loaded['openmw.types'].Static}
minX,maxX,minY,maxY,level=-60,60,-59,-57,23
local chairDine=assert(M.seat(seat,actor,row,near))
assert(chairDine.dining and chairDine.side==-1)
closedSide=2;assert(not M.seat(seat,actor,row,near),'a dining chair cannot fall back to a front exit through the table')
closedSide=0
local permitted=assert(M.seat(seat,actor,row,near,nil,function(f)return f.side==1 end))
assert(permitted.dining and permitted.side==1,'try the other supported flank if the nearer one cannot be reached')
assert(not M.seat(seat,actor,row,near,nil,function()return false end),'no supported exit must refuse the chair')
surface.recordId='de_p_desk_01_galbedir';surface.model='f/furn_de_desk_01.nif'
local writing=assert(M.seat(seat,actor,row,near))
assert(writing.dining and writing.side~=0,'a writing desk requires the same safe flank/support as a table')
closedSide=2;assert(not M.seat(seat,actor,row,near),'a desk must not admit a frontal exit through its top');closedSide=0
surface.recordId='guild_writing_station'
assert(M.seat(seat,actor,row,near).dining,'a reused desk mesh remains a writing surface')
surface={recordId='cabinet',model='f/cabinet.nif',type=package.loaded['openmw.types'].Static}
local ordinary=assert(M.seat(seat,actor,row,near))
assert(not ordinary.dining and ordinary.side==0,'a cabinet is not a dining table')
surface=nil
seat.model='f/furn_com_rm_bench_02.nif';assert(not M.profile(seat)) -- record ID is not the model path
seat.model='f/furn_com_bench_02.nif';row=M.profile(seat);assert(row.titleKey=='FurnitureBench')
minX,maxX,minY,maxY,level=-80,25,-100,100,42
local fit=assert(M.seat(seat,actor,row,near,v(-39,0,19)));assert(fit.seat.x==39)
maxX=80;assert(not M.seat(seat,actor,row,near))
minY=90;local reverse=assert(M.seat(seat,{position=v(-39,-60,0)},row,near))
assert(math.abs(math.abs(reverse.yaw)-math.pi)<.00001)
local outside={position=v(0,-75,0)}
surface={recordId='furn_com_table_04',model='f/furn_com_table_04.nif',type=package.loaded['openmw.types'].Static}
minX,maxX,minY,maxY,level=-120,120,15,70,49
for _,person in ipairs({actor,outside}) do
    local dine=assert(M.seat(seat,person,row,near,v(0,0,19)))
    assert(dine.dining and dine.yaw==0 and dine.side~=0)
end
local alternate=assert(M.seat(seat,actor,row,near,v(0,0,19),function(f)return f.side==-1 end))
assert(alternate.dining and alternate.side==-1 and alternate.yaw==0)
shinBlock=true;assert(not M.seat(seat,outside,row,near));shinBlock=false
minX=21 -- only part of a long bench adjoins the table
local endSeat=assert(M.seat(seat,outside,row,near,v(-39,0,19)))
assert(endSeat.dining and endSeat.seat.x==27 and endSeat.yaw==0)
minX=-120;minY=-13 -- tabletop covers every seated body, including rear inset
assert(not M.seat(seat,outside,row,near))
minY=15;surface.recordId='portable_cabinet';surface.model='f/cabinet.nif'
local cupboard=assert(M.seat(seat,outside,row,near))
assert(not cupboard.dining and math.abs(cupboard.yaw)==math.pi)
surface.recordId='modded_dining_surface';surface.model='f/mod_table02.nif'
assert(M.seat(seat,outside,row,near).dining) -- modded furniture can reuse a table mesh
minY=60;assert(not M.seat(seat,outside,row,near).dining) -- distant table
print('PASS: chairs, bench segments, table-facing from either aisle, blocked legs and ordinary bench direction')
local step=require('scripts.Requiem.chair_step')
local group,point=step.sample(v(-160,-128,-256),-1)
assert(group=='requiemchairstep4' and point==0)
group,point=step.sample(v(160,128,96),1)
assert(group=='requiemchairstep7' and point==1)
assert(not step.sample(v(161,0,0),0))
local standing=M.standingKey({side=-1,height=1,seat=v(0,0,34),entry=v(0,0,0),yaw=0},v(0,14,59))
assert(standing.x==-52 and standing.y==-6 and standing.z==-1)
