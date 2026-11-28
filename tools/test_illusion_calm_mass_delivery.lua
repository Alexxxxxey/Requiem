-- Actual executor/camera/client/projectile ownership, local shared area LOS and
-- GLOBAL validation. Reuse only established mock engine/controller services.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))end
local function replace(source,old,new)
    local first,last=source:find(old,1,true);assert(first,old)
    return source:sub(1,first-1)..new..source:sub(last+1)
end
local function transport()
    local source=assert(read('tools/test_illusion_calm_projectile_delivery.lua'):match('^(.-)\n%-%- Prepared uses'))
    source=replace(source,"local id='requiem_illusion_calm_target'","local id='requiem_illusion_calm_mass'")
    source=replace(source,"package.loaded['openmw.nearby']={castRay=", "package.loaded['openmw.nearby']={actors={},COLLISION_TYPE={World=1,Door=2,HeightMap=4},castRay=")
    source=replace(source,"caster.sendEvent=function(_,name,data)\n    assert(name=='RequiemTargetedSpellResult')\n    replies[#replies+1]=data;client.eventHandlers.RequiemTargetedSpellResult(data)\nend", [[local queries={}
caster.sendEvent=function(_,name,data)
    if name=='RequiemTargetedAreaQuery' then queries[#queries+1]=data;return end
    assert(name=='RequiemTargetedSpellResult')
    replies[#replies+1]=data;client.eventHandlers.RequiemTargetedSpellResult(data)
end]])
    package.loaded['scripts.Requiem.area_targets']=nil
    package.loaded['scripts.Requiem.projectile_delivery']=nil
    local expose=[[
return {flight=flight,answer=answer,step=step,dispatch=dispatchLast,
 actor=actor,vec=vec,caster=caster,client=client,server=server,I=I,aim=aim,profile=profile,execute=execute,
 bank=bank,commits=commits,refunds=refunds,replies=replies,rays=rays,launches=launches,events=globalEvents,
 queries=queries,core=core,nearby=package.loaded['openmw.nearby'],
 setPerk=function(value)ownedPerk=value end,setCamera=function(value)cameraMode=value end,
 setPaused=function(value)paused=value end,setBlocked=function(value)blockedAim=value end,
 setLaunchFailure=function(value)launchFailure=value end,
 snapshot=function()return {magicka=magicka,reserves=reserveCalls,direct=directPayments,xp=xp,noise=noise,native=nativePayloads,vfx=hitVfx}end}
]]
    local f=assert(loadstring(source..'\n'..expose))()
    f.impact=function(projectile,position,target,velocity)
        f.server.eventHandlers.MagExp_ProjectileCollision({projectileId=projectile,hitObject=target,
            hitPos=position,velocity=velocity})
        return f.queries[#f.queries]
    end
    f.query=function(data)
        local before=#f.events;f.client.eventHandlers.RequiemTargetedAreaQuery(data)
        local event=f.events[#f.events]
        return #f.events>before and event.name=='RequiemTargetedAreaTargets' and event.data or nil
    end
    f.replyArea=function(data)f.server.eventHandlers.RequiemTargetedAreaTargets(data)end
    f.finalCount=function()
        local n=0;for _,data in ipairs(f.replies)do if data.result~='PROJECTILE_LAUNCHED' then n=n+1 end end;return n
    end
    return f
end

-- Loading the shared bounds helper in a GLOBAL context must not import any
-- local-only APIs, even when no PLAYER sandbox has initialized them.
local cold=assert(loadfile('scripts/Requiem/area_targets.lua'))
setfenv(cold,setmetatable({require=function(name)
    assert(name=='openmw.types' or name=='openmw.util','GLOBAL imported local API '..name);return {}
end},{__index=_G}))
assert(type(cold().pointBelongsToActor)=='function')
-- Contract checks.
local f=transport()
local balance=require('scripts.Requiem.balance_config')
local id='requiem_illusion_calm_mass'
local radius=20*balance.detectLife.unitsPerFoot
local offset=balance.destructionAdept.surfaceOffset
local originalRay=f.nearby.castRay
for _,route in ipairs({'ready','quick'})do
    local before=f.snapshot();local bolt,data,token=f.flight(id,false,route)
    near(before.magicka-f.snapshot().magicka,75)
    assert(next(f.bank)==nil and #f.refunds==0 and #f.rays==0 and data.target==nil and f.snapshot().direct==0)
    assert(f.commits[#f.commits].source=='targeted-projectile-launched')
    if route=='ready' then assert(f.commits[#f.commits].token==token)end
    local launch=f.launches[#f.launches]
    assert(launch.spellId==id..'_projectile' and launch.area==0 and launch.isFree and launch.unreflectable
        and not launch.bounceEnabled and not launch.piercing and launch.muteCastVfx)
    near(launch.startPos.z,120);near(launch.direction.y,1)
    local commits,final=#f.commits,f.finalCount()
    f.answer(data,'PROJECTILE_LAUNCHED');assert(#f.commits==commits and f.finalCount()==final)
    f.nearby.actors={};local query=f.impact(bolt,f.vec(0,850,0),nil)
    near(query.radius,radius);near(query.center.y,850-offset)
    local response=assert(f.query(query));assert(#response.targets==0 and not response.failed)
    f.replyArea(response);assert(f.finalCount()==final+1 and #f.commits==commits and #f.refunds==0)
    f.replyArea(response);assert(f.finalCount()==final+1)
end
report('PASS: actual Quick/prepared Mass Calm reticle release, one75bank launch ACK, area0 inert carrier, terrain impact incident-side center and empty fanout one paid final result')

-- A surface burst includes ordinary NPCs/creatures/neutral allies. World,
-- doors and heightmap LOS use the same helper as Destruction nova/explosion.
local a=f.actor('neutral-npc','npc','living',900)
local ally=f.actor('ally','npc','living',950);ally.hostile=false
local creature=f.actor('living-creature','creature','living',1000)
local blocked=f.actor('behind-wall','npc','living',1100)
local far=f.actor('outside-radius','npc','living',1500)
local other=f.actor('foreign-space');other.sameSpace=false
local dead=f.actor('dead');dead.dead=true
local undead=f.actor('undead','creature','undead',900)
local invalid=f.actor('invalid');invalid.isValid=function()return false end
local selfAlias=f.actor('player','npc','living',900)
local wall={id='scenery',position=f.vec(0,850,0),isValid=function()return true end}
f.nearby.actors={a,a,ally,creature,blocked,far,other,dead,undead,invalid,selfAlias,f.caster,wall}
f.nearby.castRay=function(from,to,options)
    if options.collisionType==nil then return originalRay(from,to,options)end
    assert(options.collisionType==7)
    if to==blocked.position then return {hit=true,hitPos=from+(to-from)*.5}end
    return {hit=false}
end
f.setPerk(true);local before=f.snapshot();local bolt,data=f.flight(id,true,'quick')
near(before.magicka-f.snapshot().magicka,112.5)
f.setPerk(false);f.caster.illusionBase=0
local final=f.finalCount();local query=f.impact(bolt,f.vec(0,850,0),wall)
local response=assert(f.query(query));assert(not response.failed and #response.targets==3)
assert(response.targets[1].target==a and response.targets[2].target==ally and response.targets[3].target==creature)
f.replyArea(response)
for _,target in ipairs({a,ally,creature})do
    assert(#target.events==1 and target.events[1].name=='RequiemIllusionControlHit')
    local hit=target.events[1].data
    assert(hit.attacker==f.caster and hit.spellId==id and hit.token==nil)
    near(hit.power,120);near(hit.durationSeconds,30);near(hit.wardPower,112.5)
end
assert(a.events[1].data.sourceId~=ally.events[1].data.sourceId and ally.events[1].data.sourceId~=creature.events[1].data.sourceId)
assert(#blocked.events==0 and #far.events==0 and #other.events==0 and #dead.events==0 and #undead.events==0
    and #invalid.events==0 and #selfAlias.events==0 and f.finalCount()==final+1)
f.impact(bolt,f.vec(0,950,0),a);f.replyArea(response);assert(#a.events==1 and f.finalCount()==final+1)
f.caster.illusionBase=100;f.nearby.castRay=originalRay
report('PASS: actual impact-centered shared LOS/20ft, eligible NPC+Creature+neutral ally, dedup/caster/category/dead/foreign/wall exclusions, frozen Emotion120/112.5, pervictim unique sources/nil tokens and one cast result')

-- Standing actors, corpses, scenery and terrain are equally valid impact
-- surfaces; the collider does not become the selected recipient.
for _,surface in ipairs({'actor','corpse','static','terrain'})do
    local target=f.actor('surface-recipient-'..surface,'npc','living',900)
    f.nearby.actors={target};bolt,data=f.flight()
    local collider=surface=='actor' and target or surface=='corpse' and dead or surface=='static' and wall or nil
    query=f.impact(bolt,f.vec(0,850,0),collider)
    response=assert(f.query(query));f.replyArea(response)
    assert(#target.events==1 and target.events[1].data.token==nil,surface)
end
-- GLOBAL binds a returned endpoint to its actor and immutable impact radius.
-- It ignores forged actor/spell/query identities without consuming ownership.
f.nearby.actors={a};bolt,data=f.flight();query=f.impact(bolt,f.vec(0,850,0),wall)
final=f.finalCount();local hits=#a.events
for _,field in ipairs({'actor','spellId','queryId'})do
    local forged={queryId=query.queryId,actor=f.caster,spellId=id,targets={{target=a,point=a.position}}}
    forged[field]=field=='actor' and ally or 'foreign'
    f.replyArea(forged);assert(f.finalCount()==final and #a.events==hits,field)
end
response=assert(f.query(query))
response.targets={{target=a,point=f.vec(0,850,0)}, -- inside radius but not an actor sample
    {target=far,point=far.position},{target=f.caster,point=f.caster.position},{target=undead,point=undead.position},
    {target=a,point=a.position},{target=a,point=a.position},
    {target=other,point=other.position},{target=dead,point=dead.position}}
response.power=9999;response.radius=99999;response.center=f.vec(0,0,0)
f.replyArea(response);assert(#a.events==hits+1 and f.finalCount()==final+1)
near(a.events[#a.events].data.power,30)
assert(#far.events==0 and #undead.events==0 and #other.events==0 and #dead.events==0)
-- A legitimate relay endpoint may remain inside a moving actor's current
-- bounds. A body crossing the radius also uses its nearest visible sample.
local moving=f.actor('moving-bounds','npc','living',900)
moving.getBoundingBox=function(actor)return {center=actor.position,halfSize=f.vec(18,18,50)}end
f.nearby.actors={moving};bolt,data=f.flight();query=f.impact(bolt,f.vec(0,850,0),wall)
response=assert(f.query(query));assert(#response.targets==1)
moving.position=moving.position+f.vec(0,15,0);f.replyArea(response)
assert(#moving.events==1,'moving bounded actor lost its legitimately sampled endpoint during relay')
local body=f.actor('body-crosses-radius','npc','living',850-offset)
body.position=f.vec(0,850-offset,radius+5)
body.getBoundingBox=function(actor)return {center=actor.position,halfSize=f.vec(18,18,50)}end
local boundary=f.actor('exact-radius','npc','living',850-offset+radius)
local outside=f.actor('one-unit-outside','npc','living',851-offset+radius)
f.nearby.actors={body,boundary,outside};bolt,data=f.flight()
final=f.finalCount();local beforeQueries=#f.queries
f.replyArea({queryId=bolt,actor=f.caster,spellId=id,targets={{target=boundary,point=boundary.position}}})
assert(f.finalCount()==final and #f.queries==beforeQueries and #boundary.events==0,'unimpacted flight accepted area result')
query=f.impact(bolt,f.vec(0,850,0),wall);response=assert(f.query(query))
assert(#response.targets==2 and response.targets[1].target==body and response.targets[2].target==boundary)
f.replyArea(response);assert(#body.events==1 and #boundary.events==1 and #outside.events==0 and f.finalCount()==final+1)
report('PASS: actor/dead/scenery/terrain authoritative impacts, GLOBAL exact query/caster/profile ownership, immutable center/radius/power, real recipient endpoint/radius/categories and duplicate response consumption')

for _,failure in ipairs({'missing-sfp','nil-launch','throw-launch','nil-aim','wall-aim','actors','castRay','World','Door','HeightMap'})do
    local oldSfp,oldAim,oldActors,oldRay=f.I.MagExp,f.aim.resolveBolt,f.nearby.actors,f.nearby.castRay
    local collision=f.nearby.COLLISION_TYPE;local oldWorld,oldDoor,oldHeight=collision.World,collision.Door,collision.HeightMap
    local launches,refunds,events=#f.launches,#f.refunds,#f.events;before=f.snapshot()
    if failure=='missing-sfp' then f.I.MagExp=nil
    elseif failure=='nil-launch' then f.setLaunchFailure(true)
    elseif failure=='throw-launch' then f.setLaunchFailure('throw')
    elseif failure=='nil-aim' then f.aim.resolveBolt=function()return nil end
    elseif failure=='wall-aim' then f.setBlocked(true)
    elseif failure=='actors' then f.nearby.actors=nil
    elseif failure=='castRay' then f.nearby.castRay=nil
    else collision[failure]=nil end
    assert(f.execute(id,f.profile,'quick',false,f.profile.empowered,nil,nil))
    if #f.events>events then f.dispatch()end
    near(f.snapshot().magicka,before.magicka)
    assert(#f.launches==launches and #f.refunds==refunds+1 and next(f.bank)==nil,failure)
    f.I.MagExp=oldSfp;f.aim.resolveBolt=oldAim;f.nearby.actors=oldActors;f.nearby.castRay=oldRay
    collision.World,collision.Door,collision.HeightMap=oldWorld,oldDoor,oldHeight
    f.setLaunchFailure(false);f.setBlocked(false)
end
report('PASS: actual launch/aim/area visibility preflight failures refund before carrier launch once, no native fallback')

for _,ending in ipairs({'ray-failure','invalid-impact','timeout','pause','flight-load','query-load','teleport'})do
    f.nearby.actors={a};bolt,data=f.flight();local hits=#a.events;final=f.finalCount();local refunds=#f.refunds
    if ending=='flight-load' then
        local saved=f.server.engineHandlers.onSave();f.client.engineHandlers.onLoad();f.server.engineHandlers.onLoad(saved)
        f.impact(bolt,f.vec(0,850,0),a);assert(f.finalCount()==final and #a.events==hits)
    elseif ending=='invalid-impact' then
        f.impact(bolt,{x=0/0,y=850,z=0},a);assert(f.finalCount()==final+1 and #a.events==hits)
    else
        query=f.impact(bolt,f.vec(0,850,0),a)
        if ending=='ray-failure' then
            f.nearby.castRay=function()error('local ray unavailable after launch')end
            response=assert(f.query(query));assert(response.failed);f.nearby.castRay=originalRay
            f.replyArea(response)
        elseif ending=='query-load' then
            response=assert(f.query(query));local saved=f.server.engineHandlers.onSave()
            f.client.engineHandlers.onLoad();f.server.engineHandlers.onLoad(saved)
            f.replyArea(response);assert(f.finalCount()==final)
        elseif ending=='teleport' then
            response=assert(f.query(query));f.caster.sameSpace=false;f.replyArea(response);f.caster.sameSpace=true
        elseif ending=='pause' then
            f.server.eventHandlers.MagExp_ProjectileExpired({projectileId=bolt}) -- collision owns the pending query now
            f.setPaused(true);f.step(100);f.setPaused(false)
            response=assert(f.query(query));f.replyArea(response)
            assert(#a.events==hits+1 and f.finalCount()==final+1)
        else
            response=assert(f.query(query));f.server.engineHandlers.onUpdate(balance.magicCasting.projectiles.completionGrace+.1)
            assert(f.finalCount()==final+1);f.replyArea(response)
        end
        if ending~='pause' then assert(#a.events==hits,ending)end
    end
    assert(#f.refunds==refunds and next(f.bank)==nil and f.snapshot().xp==0,ending)
end
assert(f.snapshot().native==0 and f.snapshot().vfx==0)
report('PASS: actual paused area query, post-launch ray/NaN/teleport rejection, completion timeout, flight/query current load and late reply remain spent with no payload/XP/replay')
