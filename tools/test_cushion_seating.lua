-- Production solver: empty/tilted/stacked pads, tiny nonphysical clutter,
-- actor exclusion, support, live recheck and the shared transfer endpoints.
local vec={}
vec.__index={length=function(a)return math.sqrt(a:dot(a))end,dot=function(a,b)return a.x*b.x+a.y*b.y+a.z*b.z end}
local function v(x,y,z)return setmetatable({x=x,y=y,z=z},vec)end
vec.__add=function(a,b)return v(a.x+b.x,a.y+b.y,a.z+b.z)end
vec.__sub=function(a,b)return v(a.x-b.x,a.y-b.y,a.z-b.z)end
vec.__unm=function(a)return v(-a.x,-a.y,-a.z)end
vec.__mul=function(a,k)return v(a.x*k,a.y*k,a.z*k)end
local function rotation(yaw,tilt)
    return setmetatable({getYaw=function()return yaw end},{__mul=function(_,p)
        local c,s=math.cos(yaw),math.sin(yaw)
        return v(c*p.x+s*p.y,-s*p.x+c*p.y,p.z*(tilt and math.cos(tilt)or 1))
    end})
end
package.loaded['openmw.util']={vector3=v,transform={rotateZ=rotation}}
local types={Static={objectIsInstance=function(o)return o.static end,record=function(o)return o end},
 Actor={getPathfindingAgentBounds=function()return{halfExtents=v(16,16,64)}end}}
package.loaded['openmw.types']=types
package.loaded['scripts.Requiem.bed_motion']={actorHeight=function()return 1 end,actorScales=function()return 1,1 end}
local M=require('scripts.Requiem.chair_motion')
local function object(id,p,half,static)
 return {id=id,position=p,scale=1,rotation=rotation(0),static=static,enabled=true,isValid=function()return true end,
 getBoundingBox=function()return {center=p,halfSize=half}end}
end
local pad=object('pad',v(0,0,0),v(52,40,7),true)
local actor=object('self',v(0,100,0),v(16,16,64))
local supported=true;local geometry=false
local near={items={},actors={actor},COLLISION_TYPE={World=1,Door=2,HeightMap=4,VisualOnly=8}}
near.castRay=function(a,b,opts)
 if opts.collisionType==7 then return {hit=supported,hitPos=v(a.x,a.y,0)}end
 -- Pad itself is deliberately the first surface; ignore=pad is used only
 -- for movement/support probes. Another static above it must win the top ray.
 if opts.collisionType==11 and not opts.ignore then return {hit=true,hitObject=geometry or pad}end
 return {hit=false}
end
for _,shape in ipairs({'square','round'})do for i=1,(shape=='square'and 9 or 7)do
 pad.model=string.format('f/furn_cushion_%s_%02d.nif',shape,i)
 local row=assert(M.profile(pad));assert(row.titleKey=='FurnitureCushion')
 local fit=assert(M.fit(pad,actor,row,near));assert(M.clear(pad,fit,near))
 assert(M.group(fit,fit.seat.z):find('^requiemcushion'))
 local key,group=M.standingKey(fit,fit.anchor)
 assert(math.abs(key.y-64)<.001 and group:find('^requiemstridechairfront'))
 local coin=object('coin',v(.7,.9,15),v(.3,.3,.3))
 near.items={coin};assert(not M.fit(pad,actor,row,near),'nonphysical tiny item on top')
 assert(not M.clear(pad,fit,near),'recheck must notice new clutter')
 near.items={object('bottle',v(0,0,250),v(2,2,8))};assert(M.fit(pad,actor,row,near),'high shelf is outside sitting volume')
 near.items={};near.actors={actor,object('someone',v(0,0,40),v(15,15,40))}
 assert(not M.fit(pad,actor,row,near),'another actor occupies the pad')
 near.actors={actor};geometry=object('stack',v(0,0,24),v(40,40,8),true)
 assert(not M.fit(pad,actor,row,near),'static stack')
 geometry=false;supported=false;assert(not M.fit(pad,actor,row,near),'unsupported base')
 supported=true;pad.rotation=rotation(0,math.rad(2));assert(not M.profile(pad));assert(not M.seat(pad,actor,row,near),'cached profile tilt')
 pad.rotation=rotation(.7,math.rad(.4));assert(M.fit(pad,actor,row,near),'level tolerance and yaw')
 pad.rotation=rotation(0);pad.scale=.4;assert(not M.fit(pad,actor,row,near),'scaled pad cannot contain folded legs');pad.scale=1
 pad.scale=2;assert(not M.fit(pad,actor,row,near),'oversized pad must not swallow the standing endpoint');pad.scale=1
end end
pad.model='m/misc_uni_pillow_01.nif';pad.static=false;assert(not M.profile(pad),'portable pillows retain pickup')
print('PASS all16 cushion models: tilt, support, tiny items, actors, stack, live clear, yaw/scale, native group and matched standing endpoint')
