-- Shared casting-hand emission, rendered reticle convergence and legacy staff adapter.
local balance=require('scripts.Requiem.balance_config')
local catalog=require('scripts.Requiem.spell_catalog')
local stream=balance.destructionStreams
local mt={}
local function vec(x,y,z)return setmetatable({x=x,y=y,z=z},mt)end
mt.__add=function(a,b)return vec(a.x+b.x,a.y+b.y,a.z+b.z)end
mt.__sub=function(a,b)return vec(a.x-b.x,a.y-b.y,a.z-b.z)end
mt.__mul=function(a,b)return vec(a.x*b,a.y*b,a.z*b)end
mt.__index={dot=function(a,b)return a.x*b.x+a.y*b.y+a.z*b.z end,length=function(a)return math.sqrt(a.x*a.x+a.y*a.y+a.z*a.z)end,
    normalize=function(a)local n=a:length();return vec(a.x/n,a.y/n,a.z/n)end}
local function close(a,b,tolerance)assert(math.abs(a-b)<(tolerance or 1e-4),tostring(a)..' ~= '..tostring(b))end
local function same(a,b,tolerance)close(a.x,b.x,tolerance);close(a.y,b.y,tolerance);close(a.z,b.z,tolerance)end
local player={position=vec(0,0,0),getBoundingBox=function()return {halfSize={z=90}}end,
    rotation=setmetatable({},{__mul=function(_,v)return v end})}
player.object=player
local mode=1
local centre=vec(0,1,0)
local viewEye=vec(0,0,150)
local reportedEye=vec(0,0,150)
local camera={MODE={FirstPerson=1},getMode=function()return mode end,
    getPosition=function()return reportedEye end,
    getViewTransform=function()
        return {inverse=function()
            return setmetatable({}, {__mul=function(_,localPoint)
                return viewEye + centre:normalize() * -localPoint.z
                    + vec(localPoint.x,0,localPoint.y)
            end})
        end}
    end,
    viewportToWorldVector=function(v)
        if v.x==.5 and v.y==.5 then return viewEye+centre-reportedEye end
        if v.x==1 then return vec(1,1,0) end
        if v.x==0 then return vec(-1,1,0) end
        if v.y==1 then return vec(0,1,-1) end
        return vec(0,1,1)
    end}
local hitPosition,blocked
local rays={}
package.loaded['openmw.camera']=camera
package.loaded['openmw.self']=player
package.loaded['openmw.util']={vector2=function(x,y)return {x=x,y=y}end,vector3=vec}
package.loaded['openmw.types']={}
package.loaded['openmw.interfaces']={}
package.loaded['openmw.animation']={}
package.loaded['openmw.nearby']={COLLISION_TYPE={Default=15,Water=32},castRay=function(a,b,options)
    assert(options.ignore==player)
    rays[#rays+1]={from=a,to=b}
    if blocked and #rays==1 then return {hit=true,hitPos=a} end
    if hitPosition and #rays==2 then return {hit=true,hitPos=hitPosition} end
    return {hit=false}
end}
local aim=dofile('scripts/Requiem/elemental_projectile_aim.lua')
local frames=require('scripts.Requiem.casting_emitters')
local frame=frames['xbase_anim.1st'].groups.requiemcastaimedleft.releaseLeft
local function vector(t)return vec(t[1],t[2],t[3])end
local palm=vector(frame[1])+vector(frame[2])*balance.magicCasting.projectiles.muzzle.palmForward
local hand=palm-vector(frames['xbase_anim.1st'].anchor)
local function expectedHand()return viewEye+hand end -- actor pose is fixed; camera-only drift cannot rotate its hand.
local originStream,dirStream=aim.resolve(stream.rangeFeet)
assert(#rays==2);same(originStream,expectedHand(),.01)
assert(originStream.x<viewEye.x,'free left hand must emit left of the eye')
local centered,centerDirection=aim.resolveCentered()
same(centered,vec(0,0,180*balance.magicCasting.projectiles.originHeightRatio))
same(centerDirection,vec(0,1,0))
rays={}
local originBolt,dirBolt=aim.resolveBolt()
same(originBolt,expectedHand(),.01);assert(#rays==2)
same(dirBolt,(viewEye+centre*balance.magicCasting.projectiles.muzzle.aimDistance-originBolt):normalize())

-- Prepared rendering eye and nominal camera position may differ. Every axis
-- must still belong to the same actual rendered transform.
viewEye=vec(12,0,150);reportedEye=vec(0,0,150);centre=vec(0,1,.3)
rays={};originBolt,dirBolt=aim.resolveBolt();same(originBolt,expectedHand(),.01);same(rays[1].from,viewEye)
assert((camera.viewportToWorldVector({x=.5,y=.5}):normalize()-centre:normalize()):length()>.01)
rays={};local expertOrigin,expertDirection=aim.resolveHitscan(100)
same(expertOrigin,originBolt);same(rays[2].to,viewEye+centre:normalize()*100*balance.detectLife.unitsPerFoot)
viewEye=reportedEye;centre=vec(0,1,0)

-- The muzzle converges onto the real reticle surface, rather than producing a
-- parallel offset shot that misses near targets.
rays={};hitPosition=vec(0,150,150)
originStream,dirStream=aim.resolve(stream.rangeFeet)
same(dirStream,(hitPosition-originStream):normalize())
rays={};originBolt,dirBolt=aim.resolveBolt()
same(dirBolt,(hitPosition-originBolt):normalize())
rays={};hitPosition=vec(0,1,150);assert(aim.resolveBolt()==nil,'never fire backward through the caster')
rays={};hitPosition=nil;blocked=true
assert(aim.resolve(stream.rangeFeet)==nil and #rays==1)
rays={};assert(aim.resolveBolt()==nil and #rays==1)
rays={};local wallOrigin=aim.resolveBolt(true);same(wallOrigin,viewEye)

-- Third-person origins use actor/rig geometry. Orbiting the camera cannot
-- reverse the shot or move the muzzle out of the actor.
rays={};blocked=false;mode=0
originStream,dirStream=aim.resolve(stream.rangeFeet)
rays={};originBolt,dirBolt=aim.resolveBolt()
same(originBolt,originStream);assert(originBolt.x<centered.x and #rays==2)
viewEye=vec(400,500,600);reportedEye=vec(-100,0,20);centre=vec(0,-1,0)
rays={};local orbitOrigin,orbitDirection=aim.resolveBolt();same(orbitOrigin,originBolt);same(orbitDirection,dirBolt)
viewEye=vec(0,0,150);reportedEye=viewEye;centre=vec(0,1,0)

-- Exercise the actual release adapter: it must hand the shared palm solution to
-- the owned bolt transport, without dispatching a second native spell.
local launched
package.loaded['openmw.core']={l10n=function()return function(key)return key end end,
    sendGlobalEvent=function()error('owned bolt must not dispatch a native spell')end}
package.loaded['openmw.async']={}
package.loaded['openmw.types']={} -- shared area geometry imports Actor types; this test emits no area query.
package.loaded['openmw.ui']={showMessage=function()end}
package.loaded['openmw.interfaces']={}
package.loaded['scripts.Requiem.spell_cast_profiles']={
    get=function()return {ownedProjectile=true,animationProfile='boundWeapon'}end,
    releaseExecutor=function()return 'targeted-direct'end,
    empoweredDefinition=function()return nil end}
-- The staff adapter enriches the entire canonical roster, including non-bolt
-- spells. Preserve actual names/schools rather than an incomplete bolt stub.
package.loaded['scripts.Requiem.spell_catalog']=catalog
package.loaded['scripts.Requiem.elemental_projectile_aim']=aim
package.loaded['scripts.Requiem.elemental_stream_player']={
    emitBolt=function(id,origin,direction,token,empowered)
        launched={id=id,origin=origin,direction=direction,token=token,empowered=empowered}
        return true
    end,
    update=function()end,reset=function()end}
local executor=dofile('scripts/Requiem/targeted_spells_player.lua')
local release=executor.interface.release
mode=1;rays={};hitPosition=nil
release('requiem_firebolt',false)
assert(launched and launched.id=='requiem_firebolt' and not launched.empowered)
originBolt,dirBolt=aim.resolveBolt()
same(launched.origin,originBolt)
same(launched.direction,dirBolt)
assert(#rays==4,'owned release and comparison each check hand safety and aim')
mode=0;rays={}
release('requiem_firebolt',false)
originBolt,dirBolt=aim.resolveBolt()
same(launched.origin,originBolt)
same(launched.direction,dirBolt)
assert(#rays==4,'third-person hand aim checks actor-space obstruction and convergence')
print('PASS hand-launched bolt/stream, rendered-view convergence, third-person orbit isolation, near-wall and release adapter')

-- Actual item adapter shares Fireball/sequence, skips school XP and fails closed
-- on equipment loss or an obstructed muzzle. Ordinary spells still award XP.
local staff={recordId='test-staff',isValid=function()return true end}
local heldStaff=staff
local types=package.loaded['openmw.types']
types.Actor={EQUIPMENT_SLOT={CarriedRight=1},STANCE={Weapon=1},
    getEquipment=function()return heldStaff end,getStance=function()return 1 end}
types.Weapon={objectIsInstance=function(item)return item==staff end,
    record=function(item)assert(item==staff);return {enchant=balance.staffTest.enchantmentId}end}
local xp=0
package.loaded['openmw.interfaces'].SkillProgression={SKILL_USE_TYPES={Spellcast_Success=1},
    skillUsed=function()xp=xp+1 end}
local ordinaryToken=launched.token
-- Payment belongs to staff_test_global; the PLAYER executor must never write ItemData.
package.loaded['scripts.Requiem.staff_charge']={reserve=function()error('PLAYER cannot write inventory charge')end}
assert(executor.interface.releaseStaffTest(staff,'test-staff'))
assert(launched.id=='requiem_fireball' and launched.token~=ordinaryToken and not launched.empowered)
local staffToken=launched.token
executor.eventHandlers.RequiemTargetedSpellResult({token=staffToken,result='APPLIED'})
executor.eventHandlers.RequiemTargetedSpellResult({token=staffToken,result='APPLIED'})
assert(xp==0)
executor.eventHandlers.RequiemTargetedSpellResult({token=ordinaryToken,result='APPLIED'})
assert(xp==1)
heldStaff=nil;assert(not executor.interface.releaseStaffTest(staff,'test-staff'))
heldStaff=staff;assert(not executor.interface.releaseStaffTest(staff,'wrong-id'))
mode=1;rays={};blocked=true
assert(not executor.interface.releaseStaffTest(staff,'test-staff'))
print('PASS staff item adapter shares Fireball owner, unique receipt, equipment/aim gates and no XP')

-- The caller receives boolean dispatch failure and asks GLOBAL to refund its
-- receipt. This adapter has no additional failure-reason return value.
blocked=false;rays={}
package.loaded['scripts.Requiem.elemental_stream_player'].emitBolt=function()return false end
local success,reason=executor.interface.releaseStaffTest(staff,'test-staff')
assert(success==false and reason==nil)
package.loaded['scripts.Requiem.elemental_stream_player'].emitBolt=function()error('pre-enqueue failure')end
success,reason=executor.interface.releaseStaffTest(staff,'test-staff')
assert(success==false and reason==nil)
print('PASS staff paid dispatch has no PLAYER ItemData writes; rejection/throw signal caller refund')
