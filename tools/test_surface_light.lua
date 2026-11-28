-- Exercise the real launch, local swept flight, orbit and expiry with OpenMW services mocked.
local balance=require('scripts.Requiem.balance_config')
local id='requiem_alt_light_target'
local cfg=balance.magic.alteration.spells[id]
local orb=balance.magic.alteration.spells.requiem_alt_light.orb
local V={};V.__index=V
local function vec(x,y,z)return setmetatable({x=x,y=y,z=z},V)end
function V.__add(a,b)return vec(a.x+b.x,a.y+b.y,a.z+b.z)end
function V.__sub(a,b)return vec(a.x-b.x,a.y-b.y,a.z-b.z)end
function V.__unm(a)return a*(-1)end
function V.__mul(a,n)return vec(a.x*n,a.y*n,a.z*n)end
function V:dot(b)return self.x*b.x+self.y*b.y+self.z*b.z end
function V:length()return math.sqrt(self:dot(self))end
function V:normalize()return self*(1/self:length())end
local function close(a,b)assert((a-b):length()<.001)end
local function cell(id)return {id=id,isInSameSpace=function(c,o)return o.cell==c end}end
local cave,room=cell('cave'),cell('room')
local actor={cell=cave,position=vec(0,0,0),isValid=function()return true end}
local victim={cell=cave,position=vec(100,0,0),isActor=true,dead=false,isValid=actor.isValid,
    getBoundingBox=function(o)return {center=o.position+vec(0,0,20),halfSize=vec(10,10,20)}end}
local now,nextId,hit,expectedIgnore=0,0,nil,actor
local global,ward
package.loaded['openmw.util']={vector3=vec}
package.loaded['openmw.types']={Actor={objectIsInstance=function(o)return o.isActor end,isDead=function(o)return o.dead end}}
package.loaded['openmw.core']={getSimulationTime=function()return now end,
    sendGlobalEvent=function(name,data)
        if name=='RequiemTargetedProjectileWardCheck' then ward=data
        else assert(name=='RequiemSurfaceLightPosition');global.position(data) end
    end}
package.loaded['openmw.nearby']={COLLISION_TYPE={Default=15,Water=32},castRay=function(a,b,opts)
    assert(opts.ignore==expectedIgnore)
    if opts.collisionType then assert(opts.collisionType==47) end
    return hit or {hit=false}
end}
local playerMarks
victim.sendEvent=function(_,event,marks)assert(event=='RequiemActiveLightMarks');playerMarks=marks end
package.loaded['openmw.world']={players={victim},createObject=function(recordId)
    assert(recordId==orb.recordId)
    nextId=nextId+1
    local o={id=nextId}
    function o:addScript(path,init)self.path,self.init=path,init end
    function o:teleport(c,p)self.cell,self.position=c,p end
    function o:isValid()return not self.removed end
    function o:remove()assert(not self.removed);self.removed=true end
    function o:sendEvent(name,data)self.localScript.eventHandlers[name](data) end
    return o
end}
global=require('scripts.Requiem.surface_light_global')
local function localOwner(o)
    package.loaded['openmw.self']=setmetatable({object=o},{__index=o})
    o.localScript=dofile(o.path)
    return o.localScript.engineHandlers
end
local function launch(empowered,stability)
    assert(global.launch({actor=actor,spellId=id,origin=vec(0,0,30),direction=vec(1,0,0),
        empowered=empowered,stability=stability}))
    local o=global.save()[nextId].lamp
    local handlers=localOwner(o);handlers.onInit(o.init)
    return o,handlers
end
local function frame(handlers,dt)
    now=now+dt;handlers.onUpdate(dt);global.update(dt)
end
local lamp,flight=launch(false,false)
frame(flight,.05);close(lamp.position,vec(cfg.speed*.05,0,30))
local saved=flight.onSave()
flight=localOwner(lamp);flight.onLoad(saved)
global.load(global.save())
hit={hit=true,hitPos=vec(80,0,30),hitNormal=vec(-1,0,0)}
frame(flight,.15)
local atWall=vec(80-orb.surfaceGap,0,30)
close(lamp.position,atWall)
local wallExpiry=global.save()[lamp.id].expires
assert(wallExpiry==now+60 and not flight.onSave())
local marked,tracking=launch(true,true)
hit={hit=true,hitObject=victim,hitPos=vec(95,0,18),hitNormal=vec(-1,0,0)}
frame(tracking,.2)
local markExpiry=global.save()[marked.id].expires
assert(ward and ward.target==victim and not global.save()[marked.id].target and not tracking.onSave())
ward.decision='PASS';global.wardResult(ward);global.wardResult(ward)
assert(markExpiry==now+180 and global.save()[marked.id].target==victim)
expectedIgnore=victim;hit=nil
frame(tracking,.1)
assert(marked.position.z>victim.position.z+40)
assert(#playerMarks==1 and playerMarks[1].expires==markExpiry and playerMarks[1].duration==180)
saved=tracking.onSave()
tracking=localOwner(marked);tracking.onLoad(saved)
victim.position=vec(140,15,0);frame(tracking,.1)
assert(marked.position.z>40 and global.save()[marked.id].expires==markExpiry)
victim.cell=room;victim.position=vec(-10,100,0)
frame(tracking,.1);assert(marked.cell==room)
frame(tracking,.1);assert((marked.position-victim.position):length()<100)
victim.dead=true
frame(tracking,.1)
close(marked.position,victim.position+vec(0,0,orb.aboveHead))
assert(#playerMarks==0)
local death=marked.position
victim.position=vec(-100,500,0)
frame(tracking,.1);close(marked.position,death)
-- A corpse is a surface, and subsequent messages cannot restart a settled timer.
expectedIgnore=actor
local other,plain=launch(false,true)
hit={hit=true,hitObject=victim,hitPos=vec(60,0,30),hitNormal=vec(-1,0,0)}
frame(plain,.1)
local state=global.save()[other.id]
assert(not state.target and state.expires==now+90)
global.position({lamp=other,landed=true,position=vec(0,0,0),target=victim})
close(other.position,vec(60-orb.surfaceGap,0,30))
now=wallExpiry-.001;global.update(0);assert(lamp:isValid())
now=wallExpiry;global.update(.001);assert(not lamp:isValid() and marked:isValid() and other:isValid())
now=markExpiry;global.update(.01);assert(not marked:isValid() and not other:isValid())
local miss=launch(false,false)
now=now+balance.magicCasting.projectiles.maxLifetime;global.update(.1)
assert(not miss:isValid() and next(global.save())==nil)
-- Mirror launches one real outward wisp. A second Ward can stop its return.
victim.dead=false;victim.cell=cave;expectedIgnore=actor
local incoming,inFlight=launch(false,false)
frame(inFlight,.1)
ward.decision='REFLECT';ward.origin=vec(100,0,30);ward.direction=vec(-1,0,0)
global.wardResult(ward);global.wardResult(ward);global.update(.01)
local returned=global.save()[nextId].lamp
assert(not incoming:isValid() and returned.init.caster==victim and returned.init.speed==balance.reflectChannel.reflectedProjectileSpeed)
local returning=localOwner(returned);returning.onInit(returned.init)
expectedIgnore=victim;actor.isActor=true
hit={hit=true,hitObject=actor,hitPos=vec(1,0,30),hitNormal=vec(1,0,0)}
frame(returning,.1);assert(ward.reflected and ward.attacker==victim)
ward.decision='BLOCK';global.wardResult(ward);global.update(.01)
assert(not returned:isValid() and next(global.save())==nil)
print('PASS: native lamp identity, swept flight, contact, lifetime per cast, live target follow, corpse, doors, death, current saves and sky expiry')
