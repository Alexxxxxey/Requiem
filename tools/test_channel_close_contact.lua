-- Real aim -> maintained stream -> owned transport, with solid box raycasts.
-- Ray starts inside a collider deliberately miss it, as with native convex rays.
local report=print
print=function()end -- keep the actual stream's per-segment diagnostics quiet
local balance=require('scripts.Requiem.balance_config')
local profiles=require('scripts.Requiem.spell_cast_profiles')
local cfg=balance.destructionStreams
local V={};V.__index=V
local function vec(x,y,z)return setmetatable({x=x,y=y,z=z},V)end
function V.__add(a,b)return vec(a.x+b.x,a.y+b.y,a.z+b.z)end
function V.__sub(a,b)return vec(a.x-b.x,a.y-b.y,a.z-b.z)end
function V.__mul(a,b)return vec(a.x*b,a.y*b,a.z*b)end
function V:dot(b)return self.x*b.x+self.y*b.y+self.z*b.z end
function V:length()return math.sqrt(self:dot(self))end
function V:normalize()return self*(1/self:length())end
function V:cross(b)return vec(self.y*b.z-self.z*b.y,self.z*b.x-self.x*b.z,self.x*b.y-self.y*b.x)end
local eye=vec(0,0,100)
local offset=vec(0,55,-10)
local mode,now,fighting=1,0,true
local scene,events={},{}
local player={id='caster',kind='actor',position=vec(0,0,0),controls={},
    rotation=setmetatable({},{__mul=function(_,v)return v end}),
    isValid=function()return true end,
    getBoundingBox=function()return {halfSize=vec(20,20,100/1.5)}end,
    cell={isInSameSpace=function()return true end}}
player.object=player
function player:sendEvent(name,data)events[#events+1]={name=name,data=data}end
local function box(id,x1,x2,y1,y2,wall)
    local a={id=id,recordId=id,kind=wall and 'wall' or 'actor',position=vec(0,(y1+y2)/2,0),hits={},
        lo=vec(x1,y1,0),hi=vec(x2,y2,200),isValid=function()return true end}
    function a:sendEvent(name,data)
        assert(name=='RequiemElementalStreamHit');self.hits[#self.hits+1]=data
    end
    function a:getBoundingBox()return {center=(self.lo+self.hi)*.5,halfSize=(self.hi-self.lo)*.5}end
    return a
end
local function ray(from,to,options)
    local nearest,object
    for _,a in ipairs(scene)do
        local skip=options.ignore==a
        if type(options.ignore)=='table' then
            for _,ignored in ipairs(options.ignore)do if a==ignored then skip=true end end
        end
        if not skip and (not options.collisionType or (options.collisionType==8 and a.kind=='actor')
            or (options.collisionType==7 and a.kind=='wall'))then
            local inside,enter,leave=true,0,1
            local delta=to-from
            for _,axis in ipairs({'x','y','z'})do
                inside=inside and from[axis]>a.lo[axis] and from[axis]<a.hi[axis]
                if math.abs(delta[axis])<1e-9 then
                    if from[axis]<a.lo[axis] or from[axis]>a.hi[axis] then enter=2 end
                else
                    local p,q=(a.lo[axis]-from[axis])/delta[axis],(a.hi[axis]-from[axis])/delta[axis]
                    if p>q then p,q=q,p end
                    enter=math.max(enter,p);leave=math.min(leave,q)
                end
            end
            if not inside and enter<=leave and enter<=1 and (not nearest or enter<nearest)then
                nearest,object=enter,a
            end
        end
    end
    return object and {hit=true,hitObject=object,hitPos=from+(to-from)*nearest}or {hit=false}
end
package.loaded['openmw.core']={getSimulationTime=function()return now end,
    isWorldPaused=function()return false end,sendGlobalEvent=function(name,data)
        events[#events+1]={name=name,data=data}
    end,sound={playSoundFile3d=function()end,stopSoundFile3d=function()end}}
package.loaded['openmw.self']=player
local function actor(a)return a.kind=='actor'end
package.loaded['openmw.types']={Actor={objectIsInstance=actor,isDead=function(a)return a.dead==true end},
    Player={objectIsInstance=function(a)return a==player end,CONTROL_SWITCH={Fighting=1},
        getControlSwitch=function()return fighting end,setControlSwitch=function(_,_,value)fighting=value end},
    NPC={objectIsInstance=function()return false end},Creature={objectIsInstance=actor}}
package.loaded['openmw.interfaces']={}
package.loaded['openmw.animation']={}
package.loaded['openmw.util']={vector3=vec}
package.loaded['openmw.nearby']={actors=scene,castRay=ray,COLLISION_TYPE={World=1,Door=2,HeightMap=4,Actor=8}}
package.loaded['openmw.camera']={MODE={FirstPerson=1},getMode=function()return mode end,
    getViewTransform=function()return {inverse=function()return setmetatable({},{__mul=function(_,v)
        return eye+vec(v.x,-v.z,v.y)
    end})end}end}
package.loaded['scripts.Requiem.casting_muzzle']={localPoint=function(fp)
    return offset,vec(0,0,100),1,1
end}
package.loaded['scripts.Requiem.casting_status_rules']={blocksMagic=function()return false end,blocksSpell=function()return false end}
package.loaded['scripts.Requiem.elemental_caster_profile']={profile=function()end,
    payload=function(_,damage,resource)return damage,resource end}
package.loaded['scripts.Requiem.debug_log']={print=function()end}
local aim=require('scripts.Requiem.elemental_projectile_aim')
local delivery=require('scripts.Requiem.elemental_stream_player')
local stream=require('scripts.Requiem.stream_channel')
local function setup(...)
    stream.stop('next-case');delivery.reset();now=now+1;events={};offset=vec(0,55,-10)
    for i=#scene,1,-1 do scene[i]=nil end
    for _,a in ipairs({...})do scene[#scene+1]=a;a.hits={}end
end
local function step(dt)
    now=now+dt;stream.update(dt)
    now=now+.001;delivery.update(.001) -- queued travelling segment's first frame
end
local ids={}
for id in pairs(cfg.spells)do if profiles.get(id)then ids[#ids+1]=id end end
table.sort(ids)
assert(#ids>=9)
for _,view in ipairs({1,0})do
    mode=view
    for _,id in ipairs(ids)do
        local profile=profiles.get(id)
        for _,empowered in ipairs(profiles.empoweredDefinition(profile)and {false,true}or {false})do
            local close=box('kagouti',-35,35,12,90)
            setup(close)
            assert(stream.start(id,empowered))
            step(0);assert(#close.hits==0,'no damage on a presentation-only frame')
            step(cfg.spells[id].tickInterval or cfg.tickInterval)
            assert(#close.hits==1,id..' must hit an actor overlapping the hands once per paid tick')
            local hit=close.hits[1];local def=cfg.spells[id];local scale=empowered and cfg.empoweredDamageMultiplier or 1
            assert(hit.attacker==player and hit.spellId==id..(empowered and '_empowered_segment'or '_segment'))
            assert(math.abs(hit.damage-(def.dps or cfg.dps)*(def.tickInterval or cfg.tickInterval)*scale)<1e-6)
            local resource=def.hitscan and (def.resourceDps or 0)
                or def.resourceEffect and (def.resourceDps or cfg.resourceDps)or 0
            assert(math.abs(hit.resourceDamage-resource*(def.tickInterval or cfg.tickInterval)*scale)<1e-6)
            step(def.tickInterval or cfg.tickInterval)
            assert(#close.hits==2,id..' must continue hitting on later paid ticks')
            stream.stop('release');step(.2);assert(#close.hits==2)
        end
    end
end

mode=1
-- Thin target under the reticle, behind the palm plane, but missing the
-- diagonal eye-to-left-hand clearance ray: both independent failure modes.
local thin=box('thin-target',-4,4,12,35)
setup(thin);offset=vec(-35,55,-10)
local origin,direction,contact=aim.resolveHitscan(120,profiles.get('requiem_lightning_storm'),false)
assert(origin and contact and contact.hitObject==thin and direction.y>0)
assert(origin.y==55,'retain the real hand origin, never shoot backwards')
assert(stream.start('requiem_lightning_storm',false));step(.1);assert(#thin.hits==1)
assert(not aim.resolveBolt(false,profiles.get('requiem_firebolt'),false),'release bolt rules stay unchanged')

local burst=box('batched-ticks',-35,35,12,90)
setup(burst);assert(stream.start('requiem_lightning_storm',false));step(.3)
assert(#burst.hits==3 and burst.hits[1].hitId~=burst.hits[2].hitId,
    'each already-paid interval needs its own deduplicated contact')

-- A Kagouti-sized collider can contain eye AND hands; all original rays then
-- miss. Opposed physics rays must confirm overlap, never just a nearby AABB.
for _,id in ipairs({'requiem_lightning_storm','requiem_icewind'})do
    local enclosing=box('enclosing-kagouti',-80,80,-40,180)
    setup(enclosing);assert(stream.start(id,false));step(.1)
    assert(#enclosing.hits==1,id..' must hit when eye and hands start inside the collider')
    setup(enclosing);enclosing.getBoundingBox=function()return {center=vec(0,50,100),halfSize=vec(500,500,500)}end
    enclosing.lo=vec(90,0,0);enclosing.hi=vec(110,180,200)
    assert(stream.start(id,false));step(.1)
    assert(#enclosing.hits==0,'large render bounds alone must never create a contact')
    local behind=box('behind-caster',-80,80,-180,10)
    setup(behind);assert(stream.start(id,false));step(.1)
    assert(#behind.hits==0,'overlap recovery must not acquire actors behind the casting direction')
end

-- Non-piercing Storm stops at the near actor; piercing Ray/stream visits it
-- once, then continues from the real palm without rewinding behind it.
for _,id in ipairs({'requiem_lightning_storm','requiem_lightning_ray','requiem_icewind'})do
    local near=box('near',-35,35,12,90);local far=box('far',-35,35,120,150)
    setup(near,far);assert(stream.start(id,false));step(.1)
    assert(#near.hits==1)
    if cfg.spells[id].hitscan then
        assert(#far.hits==(cfg.spells[id].piercing and 1 or 0))
    else
        now=now+.1;delivery.update(.1);assert(#far.hits==1 and #near.hits==1)
    end
end
for _,id in ipairs({'requiem_lightning_ray','requiem_icewind'})do
    local near=box('near',-35,35,12,35);local far=box('behind-wall',-35,35,80,110)
    local wall=box('wall',-100,100,40,45,true)
    setup(wall,near,far);assert(stream.start(id,true));step(.1)
    now=now+.1;delivery.update(.1)
    assert(#near.hits==1 and #far.hits==0,'contact before cover must never emit through cover')
    setup(wall,far);assert(stream.start(id,true));step(.1);assert(#far.hits==0,'wall before all actors rejects launch')
end
-- The NPC maintained adapter carries the same contact through the shared path.
local npcTarget=box('npc-target',-35,35,12,90)
package.loaded['scripts.Requiem.area_targets'].actorPoints=function()return {vec(0,40,90)}end
setup(npcTarget);assert(stream.start('requiem_lightning_storm',false,nil,npcTarget));step(.1)
assert(#npcTarget.hits==1)
print=report
report('PASS point-blank paid channels: '..#ids..' profiles, FP/TP, Normal/Empowered, reticle/hand overlap, one hit, piercing/first-target, walls, release and NPC adapter')
