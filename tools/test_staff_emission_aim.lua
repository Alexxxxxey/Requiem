-- Calibrated staff emission uses the shared aim geometry, not a second delivery
-- path or a claimed bone transform. These checks do not establish visual fit.
local balance=require('scripts.Requiem.balance_config')
local mt={}
local function vec(x,y,z)return setmetatable({x=x,y=y,z=z},mt)end
mt.__add=function(a,b)return vec(a.x+b.x,a.y+b.y,a.z+b.z)end
mt.__sub=function(a,b)return vec(a.x-b.x,a.y-b.y,a.z-b.z)end
mt.__unm=function(a)return vec(-a.x,-a.y,-a.z)end
mt.__mul=function(a,b)
    if type(a)=='number' then a,b=b,a end
    return vec(a.x*b,a.y*b,a.z*b)
end
mt.__index={
    length=function(a)return math.sqrt(a.x*a.x+a.y*a.y+a.z*a.z)end,
    normalize=function(a)local n=a:length();return vec(a.x/n,a.y/n,a.z/n)end,
    dot=function(a,b)return a.x*b.x+a.y*b.y+a.z*b.z end,
}
local function close(a,b,tolerance)
    assert(math.abs(a-b)<(tolerance or 1e-6),tostring(a)..' ~= '..tostring(b))
end
local function same(a,b)close(a.x,b.x);close(a.y,b.y);close(a.z,b.z)end
local eye=vec(12,-9,150)
local right,forward,up=vec(1,0,0),vec(0,1,0),vec(0,0,1)
local actorRight,actorForward,actorUp=right,forward,up
local mode,forbidCamera=1,false
local reportedEye=vec(-500,850,30) -- Intentionally disagrees with rendered view.
local player={position=vec(5,10,20),getBoundingBox=function()return {halfSize={z=90}}end}
player.object=player
player.rotation=setmetatable({},{__mul=function(_,v)
    return actorRight*v.x+actorForward*v.y+actorUp*v.z
end})
local function viewTransform()
    assert(not forbidCamera,'third-person staff origin must not use the orbit camera')
    return {inverse=function()return setmetatable({},{__mul=function(_,v)
        return eye+right*v.x+up*v.y-forward*v.z
    end})end}
end
local camera={MODE={FirstPerson=1},getMode=function()return mode end,
    getViewTransform=viewTransform,
    getPosition=function()error('staff aim must use the rendered view, not camera.getPosition()')end,
    viewportToWorldVector=function()error('staff aim must not use the drifting viewport helper')end}
local rays,blocked,hitPosition={},false,nil
package.loaded['openmw.self']=player
package.loaded['openmw.types']={}
package.loaded['openmw.animation']={}
package.loaded['openmw.interfaces']={}
package.loaded['openmw.camera']=camera
package.loaded['openmw.util']={vector2=function(x,y)return {x=x,y=y}end,vector3=vec}
package.loaded['openmw.nearby']={castRay=function(a,b,options)
    assert(options.ignore==player,'self must be excluded from launch obstruction checks')
    rays[#rays+1]={from=a,to=b}
    if blocked and #rays==1 then return {hit=true,hitPos=a} end
    if hitPosition and #rays==2 then return {hit=true,hitPos=hitPosition} end
    return {hit=false}
end}
local aim=dofile('scripts/Requiem/elemental_projectile_aim.lua')
local offsets=balance.staffTest.stream.emissionOrigin
local fp=offsets.firstPerson
local rangeFeet=balance.destructionStreams.rangeFeet
local range=rangeFeet*balance.detectLife.unitsPerFoot
local function resetRay()rays={};blocked=false;hitPosition=nil end

-- A staff-specific location replaces the ordinary spell's hand origin. On an
-- empty reticle ray it converges to the normal stream's configured range.
local origin,direction=aim.resolveStaff(rangeFeet)
same(origin,eye+forward*fp.forward+right*fp.right-up*fp.down)
assert((reportedEye-eye):length()>100)
assert(#rays==2)
same(rays[1].from,eye);same(rays[1].to,origin)
same(rays[2].from,eye);same(rays[2].to,eye+forward*range)
same(direction,(rays[2].to-origin):normalize())
local hand=aim.resolveBolt(false,{animationProfile='boundWeapon'})
assert((origin-hand):length()>10,'staff must not reuse the ordinary spell hand origin')

-- Check the intended screen placement for the reviewed screenshot, not an
-- exact mesh attachment. FOV/aspect projection is independent of world origin.
local aspect=3456/2168
local tangent=math.tan(math.rad(60)/2)
local screenX=.5+fp.right/(2*fp.forward*tangent*aspect)
local screenY=.5+fp.down/(2*fp.forward*tangent)
close(screenX,.426,.001);close(screenY,.437,.001)

-- A real reticle hit supplies convergence while the muzzle remains at staff.
resetRay();hitPosition=eye+forward*(range*.65)
origin,direction=aim.resolveStaff(rangeFeet)
same(direction,(hitPosition-origin):normalize())
same(origin,eye+forward*fp.forward+right*fp.right-up*fp.down)

-- Both the safety segment and the targeting segment follow the same rendered
-- basis after yaw/pitch, even with an intentionally wrong reported camera eye.
local pitch=math.rad(35)
right=vec(0,-1,0);forward=vec(math.cos(pitch),0,math.sin(pitch))
up=vec(-math.sin(pitch),0,math.cos(pitch))
resetRay();hitPosition=eye+forward*(range*.8)
origin,direction=aim.resolveStaff(rangeFeet)
same(origin,eye+forward*fp.forward+right*fp.right-up*fp.down)
same(rays[2].to,eye+forward*range)
same(direction,(hitPosition-origin):normalize())

-- Obstruction fails closed before any reticle ray. Targets at or behind the
-- muzzle plane also fail closed, rather than sending fire back at the caster.
resetRay();blocked=true
assert(aim.resolveStaff(rangeFeet)==nil and #rays==1)
resetRay();hitPosition=eye+forward*(fp.forward-1)
assert(aim.resolveStaff(rangeFeet)==nil,'a near wall behind the muzzle must not receive a backward shot')
right=vec(1,0,0);forward=vec(0,1,0);up=vec(0,0,1)
resetRay();hitPosition=eye+forward*fp.forward
assert(aim.resolveStaff(rangeFeet)==nil,'the muzzle plane is not a valid forward target')

-- Orbit cameras cannot steer third-person projectiles. Position is based on
-- actor shoulder height and actor-rotated staff offsets; only safety is traced.
mode=0;forbidCamera=true
actorRight=vec(0,1,0);actorForward=vec(-1,0,0);actorUp=vec(0,0,1)
local tp=offsets.thirdPerson
local shoulder=player.position+vec(0,0,180*balance.destructionStreams.originHeightRatio)
resetRay()
origin,direction=aim.resolveStaff(rangeFeet)
same(origin,shoulder+actorRight*tp.right+actorForward*tp.forward-actorUp*tp.down)
same(direction,actorForward)
assert(#rays==1)
same(rays[1].from,shoulder);same(rays[1].to,origin)
resetRay();blocked=true
assert(aim.resolveStaff(rangeFeet)==nil and #rays==1)

print('PASS staff emission: calibrated rendered-view origin, range/reticle convergence, rotated basis, obstruction/near-target gates and actor-facing third person')
