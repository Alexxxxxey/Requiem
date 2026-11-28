-- Mocked OpenMW transport tests; actual visual/combat behavior needs a game run.
local balance=require('scripts.Requiem.balance_config')
local catalog=require('scripts.Requiem.spell_catalog')
local profiles=require('scripts.Requiem.spell_cast_profiles')
local adept=balance.destructionAdept.spells
local casting=balance.magicCasting
assert(casting.preparedWindupAudio.soundBySpell.requiem_icesphere=='frost_cast')
assert(casting.preparedReleaseAudio.soundBySpell.requiem_icesphere=='frost_bolt')
assert(casting.preparedWindupAudio.soundBySpell.requiem_chain_lightning=='shock cast')
assert(casting.preparedReleaseAudio.soundBySpell.requiem_chain_lightning=='shock bolt')
assert(adept.requiem_fireball.visualScale==3.0)
assert(balance.destructionExpert.firenova.visualScale==9.0)
assert(balance.destructionProjectiles.areaCollisionVisualScaleMultiplier==3.0)
local expected={requiem_fireball={60,40,'explosion'},
    requiem_icesphere={70,40,'moving-zone'},
    requiem_chain_lightning={75,40,'chain'}}
for id,values in pairs(expected) do
    local def=assert(adept[id])
    assert(def.cost==values[1] and (def.healthElemental or def.healthDps)==values[2]
        and def.delivery==values[3])
    assert(catalog.get(id).rank=='adept')
    local profile=assert(profiles.get(id))
    assert(profile.type=='release' and profile.ownedProjectile
        and profile.quickCast.enabled and profile.empowered.enabled
        and profile.prepareTime>0 and profile.empowered.magickaMultiplier==1.5)
end

local mt={}
local function vec(x,y,z)return setmetatable({x=x,y=y,z=z},mt)end
mt.__add=function(a,b)return vec(a.x+b.x,a.y+b.y,a.z+b.z)end
mt.__sub=function(a,b)return vec(a.x-b.x,a.y-b.y,a.z-b.z)end
mt.__mul=function(a,n)return vec(a.x*n,a.y*n,a.z*n)end
mt.__index={length=function(a)return math.sqrt(a.x*a.x+a.y*a.y+a.z*a.z)end,
    normalize=function(a)local n=a:length();return a*(1/n)end,
    cross=function(a,b)return vec(a.y*b.z-a.z*b.y,a.z*b.x-a.x*b.z,a.x*b.y-a.y*b.x)end}
local scene={}
local now=0
local events={}
local hitOrder={}
local player={id='player',recordId='player',kind='actor',position=vec(0,0,0),
    isValid=function()return true end,
    cell={isInSameSpace=function()return true end},
    getBoundingBox=function(o)return {center=o.position,halfSize=vec(18,18,60)}end,
    sendEvent=function(_,name,data)events[#events+1]={name=name,data=data}end}
player.object=player
local function actor(id,x,y,z)
    local a={id=id,recordId=id,kind='actor',position=vec(x,y,z or 0),hits={}}
    a.isValid=function()return true end
    a.getBoundingBox=function(o)return {center=o.position,halfSize=vec(16,16,40)}end
    a.sendEvent=function(o,name,data)assert(name=='RequiemElementalStreamHit');
        o.hits[#o.hits+1]=data;hitOrder[#hitOrder+1]=o.id end
    return a
end
local function ray(from,to,options)
    options=options or {}
    local solid=options.collisionType~=nil
    local closest,object
    for _,entry in ipairs(scene) do
        if (entry.kind=='wall' or not solid) and entry~=player then
            local ignored=false
            for _,skip in ipairs(options.ignore or {}) do if skip==entry then ignored=true end end
            if not ignored then
                local delta=to-from
                local t=math.abs(delta.y)>1e-6 and (entry.position.y-from.y)/delta.y or -1
                if t>=0 and t<=1 then
                    local point=from+delta*t
                    local width=entry.kind=='wall' and 999 or 18
                    if math.abs(point.x-entry.position.x)<=width
                        and math.abs(point.z-entry.position.z)<=45
                        and (not closest or t<closest) then closest,object=t,entry end
                end
            end
        end
    end
    return closest and {hit=true,hitObject=object,hitPos=from+(to-from)*closest}
        or {hit=false}
end
package.loaded['openmw.core']={isWorldPaused=function()return false end,
    getSimulationTime=function()return now end,
    sendGlobalEvent=function(name,data)events[#events+1]={name=name,data=data}end}
package.loaded['openmw.nearby']={actors=scene,castRay=ray,
    COLLISION_TYPE={World=1,Door=2,HeightMap=4}}
package.loaded['openmw.self']=player
package.loaded['openmw.types']={Actor={objectIsInstance=function(o)return o.kind=='actor'end,
    activeEffects=function()return {getEffect=function()return {magnitude=0}end}end,
    isDead=function(o)return o.dead==true end},
    Player={objectIsInstance=function(o)return o==player end},
    NPC={objectIsInstance=function(o)return o.kind=='actor' and o~=player end},
    Creature={objectIsInstance=function()return false end}}
package.loaded['openmw.util']={vector3=vec}
package.loaded['openmw.camera']={}
package.loaded['openmw.interfaces']={RequiemThreat={getObserverState=function(o)
    return {state=o.hostile==false and 'IDLE' or 'COMBAT'}
end}}
package.loaded['scripts.Requiem.debug_log']={print=function()end}
package.loaded['scripts.Requiem.detection_actor']={classify=function(o)return o.category or 'living' end}
local transport=dofile('scripts/Requiem/elemental_stream_player.lua')
local function setup(...)
    transport.reset();now=now+1;events={};hitOrder={}
    for i=#scene,1,-1 do scene[i]=nil end
    for _,entry in ipairs({...}) do scene[#scene+1]=entry end
end
local function step(dt)now=now+dt;transport.update(dt)end

local novaNear=actor('nova-near',0,120)
local novaNeutral=actor('nova-neutral',50,100);novaNeutral.hostile=false
local novaBehind=actor('nova-behind',0,300)
local novaWall={id='nova-wall',kind='wall',position=vec(0,200,0),isValid=function()return true end}
setup(novaNear,novaNeutral,novaBehind,novaWall,player)
assert(transport.emitNova('requiem_firenova','nova-normal',false))
assert(#novaNear.hits==1 and novaNear.hits[1].damage==40)
assert(#novaNeutral.hits==1 and novaNeutral.hits[1].damage==40
    and #novaBehind.hits==0)
assert(novaNear.hits[1].spellId=='requiem_firenova_nova')
local novaResults=0
for _,event in ipairs(events) do
    if event.name=='RequiemTargetedSpellResult' then novaResults=novaResults+1 end
end
assert(novaResults==1,'Firenova must resolve one release result')
local function collisionCount()
    local count=0
    for _,event in ipairs(events) do
        if event.name=='RequiemElementalStreamVisualCollision' then count=count+1 end
    end
    return count
end
setup(novaNear,novaWall)
assert(transport.emitNova('requiem_firenova','nova-empowered',true))
assert(#novaNear.hits==2 and novaNear.hits[2].damage==80)

local rayA=actor('ray-a',0,100)
local rayB=actor('ray-b',0,180)
local rayBlocked=actor('ray-blocked',0,300)
local rayWall={id='ray-wall',kind='wall',position=vec(0,240,0),isValid=function()return true end}
setup(rayA,rayB,rayBlocked,rayWall)
transport.emitHitscan('requiem_fireshock',vec(0,0,0),vec(0,1,0),1,'fire-ray',false)
assert(#rayA.hits==1 and rayA.hits[1].damage==4)
assert(#rayB.hits==0 and #rayBlocked.hits==0)
setup(rayA,rayB,rayBlocked,rayWall)
transport.emitHitscan('requiem_iceshock',vec(0,0,0),vec(0,1,0),1,'ice-ray',true)
assert(#rayA.hits==2 and rayA.hits[2].damage==8 and rayA.hits[2].resourceDamage==8)
assert(#rayB.hits==0)
setup(rayA,rayB,rayBlocked,rayWall)
transport.emitHitscan('requiem_lightning_ray',vec(0,0,0),vec(0,1,0),1,'shock-ray',false)
assert(#rayA.hits==3 and rayA.hits[3].damage==4 and rayA.hits[3].resourceDamage==2)
assert(#rayB.hits==1 and rayB.hits[1].damage==4 and rayB.hits[1].resourceDamage==2)
assert(#rayBlocked.hits==0)
assert(rayA.hits[3].hitId~=rayB.hits[1].hitId)
transport.emitHitscan('requiem_lightning_ray',vec(0,0,0),vec(0,1,0),2,'shock-next',true)
assert(#rayA.hits==5 and #rayB.hits==3)
assert(rayA.hits[4].damage==8 and rayA.hits[4].resourceDamage==4
    and rayA.hits[4].hitId~=rayA.hits[5].hitId)
local beamUpdates=0
for _,event in ipairs(events) do
    if event.name=='RequiemElementalBeamUpdate' then
        beamUpdates=beamUpdates+1
        assert(event.data.endpoint.y<=rayWall.position.y)
    end
end
assert(beamUpdates==2)
transport.stopHitscan('shock-ray')
assert(events[#events].name=='RequiemElementalBeamStop')

local a=actor('a',0,140)
local b=actor('b',100,160)
local behind=actor('behind',0,340)
local wall={id='wall',kind='wall',position=vec(0,260,0),isValid=function()return true end}
setup(a,b,behind,wall,player)
assert(transport.emitBolt('requiem_fireball',vec(0,0,0),vec(0,1,0),'fire',false))
step(.05)
assert(#a.hits==1 and #b.hits==1 and #behind.hits==0)
assert(collisionCount()==1,'Fireball needs one original area collision burst')
assert(a.hits[1].damage==40 and a.hits[1].attacker==player)
local castResults=0
for _,event in ipairs(events) do
    if event.name=='RequiemTargetedSpellResult' then castResults=castResults+1 end
    assert(event.name~='RequiemElementalStreamHit','caster hit by own Fireball')
end
assert(castResults==1)

local near=actor('near',70,110)
local far=actor('far',0,220)
wall.position=vec(0,120,0)
setup(near,far,wall)
transport.emitBolt('requiem_fireball',vec(0,0,0),vec(0,1,0),'wall-fire',true)
step(.05)
assert(#near.hits==1 and near.hits[1].damage==80 and #far.hits==0)
assert(collisionCount()==1,'wall Fireball impact needs one collision burst')

setup(wall)
transport.emitBolt('requiem_fireball',vec(0,0,0),vec(0,1,0),'empty-blast',false)
step(.05)
local misses=0
for _,event in ipairs(events) do
    if event.name=='RequiemTargetedSpellResult' and event.data.result=='MISS' then
        misses=misses+1
    end
end
assert(misses==1,'empty AoE must retire its pending cast without XP')

local x=actor('x',0,90)
local y=actor('y',0,150)
wall.position=vec(0,200,0)
setup(x,y,wall)
transport.emitBolt('requiem_icesphere',vec(0,0,0),vec(0,1,0),'ice',false)
for _=1,10 do step(.05) end
assert(#x.hits>=2 and #y.hits>=1)
for _,hit in ipairs(x.hits) do assert(hit.damage==4 and hit.resourceDamage==4) end
for index=2,#x.hits do assert(x.hits[index].hitId~=x.hits[index-1].hitId) end
local before=#x.hits
step(.3)
assert(#x.hits==before,'world geometry must retire the sphere')
assert(collisionCount()==3,'Icesphere needs one collision burst per actor and at the wall')
local zoneXp=0
for _,event in ipairs(events) do
    if event.name=='RequiemTargetedSpellResult' then zoneXp=zoneXp+1 end
end
assert(zoneXp==1,'periodic hits must grant one cast XP event')

for _,fps in ipairs({30,60,144}) do
    local target=actor('fps-'..fps,0,180)
    setup(target)
    transport.emitBolt('requiem_icesphere',vec(0,0,0),vec(0,1,0),'fps-'..fps,false)
    for _=1,fps do step(1/fps) end
    assert(#target.hits==5,'sphere tick count depends on FPS: '..fps..' -> '..#target.hits)
end

local c1=actor('c1',0,140)
local c2=actor('c2',100,180)
local c3=actor('c3',200,220)
local c4=actor('c4',300,260)
setup(c4,c2,c1,c3)
transport.emitBolt('requiem_chain_lightning',vec(0,0,0),vec(0,1,0),'chain',false)
for _=1,20 do step(.02) end
for _,target in ipairs({c1,c2,c3,c4}) do
    assert(#target.hits==1 and target.hits[1].damage==40
        and target.hits[1].resourceDamage==20
        and target.hits[1].attacker==player)
end
assert(table.concat(hitOrder,',')=='c1,c2,c3,c4',
    'chain must preserve nearest-target order')
local chainXp=0
for _,event in ipairs(events) do
    if event.name=='RequiemTargetedSpellResult' then chainXp=chainXp+1 end
    assert(event.name~='RequiemElementalChainArc',
        'transition visual must not be emitted')
end
assert(chainXp==1,'multiple chain targets must grant one cast XP event')
assert(collisionCount()==4,'Chain Lightning needs one collision burst per target')

local groundA=actor('groundA',80,80)
local groundB=actor('groundB',170,210)
wall.position=vec(0,120,0)
setup(groundB,wall,groundA)
transport.emitBolt('requiem_chain_lightning',vec(0,0,0),vec(0,1,0),'ground',true)
for _=1,16 do step(.02) end
assert(#groundA.hits==1 and groundA.hits[1].damage==80
    and groundA.hits[1].resourceDamage==40)
assert(#groundB.hits==0,'wall must block a chain jump')

local initial=actor('initial',0,140)
local tieB=actor('tie-b',100,200)
local tieA=actor('tie-a',-100,200)
setup(tieB,initial,tieA)
transport.emitBolt('requiem_chain_lightning',vec(0,0,0),vec(0,1,0),'tie',false)
step(.02)
for _=1,4 do step(.02) end
assert(hitOrder[2]=='tie-a','equal-distance tie must use actor id')
for _,case in ipairs({
    {spell='requiem_incinerate',damage=65},
    {spell='requiem_icy_lance',damage=35},
    {spell='requiem_lightning_strike',damage=65},
}) do
    local victim=actor(case.spell,0,100)
    setup(victim)
    assert(transport.emitBolt(case.spell,vec(0,0,0),vec(0,1,0),case.spell,false))
    step(.05)
    assert(#victim.hits==1 and victim.hits[1].damage==case.damage)
    assert(collisionCount()==1,case.spell..' must emit original area collision at actor')
end
local stormNear=actor('storm-near',0,100)
local stormNeutral=actor('storm-neutral',40,110);stormNeutral.hostile=false
local stormBehind=actor('storm-behind',0,300)
local stormWall={id='storm-wall',kind='wall',position=vec(0,200,0),isValid=function()return true end}
setup(stormNear,stormNeutral,stormBehind,stormWall,player)
assert(transport.emitNova('requiem_fire_storm','master-fire',false))
assert(#stormNear.hits==1 and stormNear.hits[1].damage==150
    and stormNear.hits[1].spellId=='requiem_fire_storm_nova')
assert(#stormNeutral.hits==1 and stormNeutral.hits[1].damage==150
    and #stormBehind.hits==0,
    'Master Fire Storm must hit neutral actors and respect walls like Firenova')

local frostA=actor('frost-a',0,100)
local frostB=actor('frost-b',0,180)
local frostFar=actor('frost-far',0,400)
setup(frostA,frostB,frostFar,stormWall)
transport.emit('requiem_frost_storm',vec(0,0,0),vec(0,1,0),1,'master-frost',false)
step(.1);step(.1)
assert(#frostA.hits==1 and #frostB.hits==1 and #frostFar.hits==0)
assert(frostA.hits[1].damage==10 and frostA.hits[1].resourceDamage==10
    and frostB.hits[1].damage==10 and frostB.hits[1].resourceDamage==10)
transport.resetStreams()

local shockA=actor('shock-a',0,100)
local shockB=actor('shock-b',0,180)
setup(shockA,shockB,stormWall)
transport.emitHitscan('requiem_lightning_storm',vec(0,0,0),vec(0,1,0),1,'master-shock',false)
assert(#shockA.hits==1 and shockA.hits[1].damage==10
    and shockA.hits[1].resourceDamage==5 and #shockB.hits==0)
local living=actor('sun-living',0,100)
local undeadBehind=actor('sun-undead-behind',0,180);undeadBehind.category='undead'
setup(living,undeadBehind)
assert(transport.emitBolt('requiem_rest_sunfire',vec(0,0,0),vec(0,1,0),'sun-living',false))
step(.05)
assert(#living.hits==0 and #undeadBehind.hits==0,'Sunfire must stop at an ineligible actor')
local undead=actor('sun-undead',0,100);undead.category='undead'
setup(undead)
assert(transport.emitBolt('requiem_rest_sunfire',vec(0,0,0),vec(0,1,0),'sun-undead',false))
step(.05)
assert(#undead.hits==1 and undead.hits[1].damage==50
    and undead.hits[1].resourceDamage==0 and undead.hits[1].elementalProfile==nil)
local burstUndead=actor('burst-undead',0,120);burstUndead.category='undead'
local burstDaedra=actor('burst-daedra',60,130);burstDaedra.category='daedra';burstDaedra.hostile=false
local burstLiving=actor('burst-living',-60,130)
local burstBehind=actor('burst-behind',0,300);burstBehind.category='undead'
wall.position=vec(0,200,0)
setup(burstUndead,burstDaedra,burstLiving,burstBehind,wall,player)
assert(transport.emitBolt('requiem_rest_sunburst',vec(0,0,0),vec(0,1,0),'sun-burst',false))
step(.05)
assert(#burstUndead.hits==1 and burstUndead.hits[1].damage==100
    and #burstDaedra.hits==1 and burstDaedra.hits[1].damage==100
    and #burstLiving.hits==0 and #burstBehind.hits==0,
    'Sunburst must damage every eligible visible actor including neutral daedra, but not living actors or actors behind walls')
local sunXp=0
local sunBurstVisuals=0
for _,event in ipairs(events) do
    if event.name=='RequiemTargetedSpellResult' and event.data.result=='APPLIED' then sunXp=sunXp+1 end
    if event.name=='RequiemElementalStreamVisualCollision' then
        sunBurstVisuals=sunBurstVisuals+1
        assert(event.data.scale==adept.requiem_fireball.impactScale)
    end
end
assert(sunXp==1,'Sunburst must grant one cast XP result for multiple targets')
assert(sunBurstVisuals==1,'Sunburst needs one Fireball-sized collision visual')
print('PASS Expert/Adept transport and Master Fire friendly-fire AoE, Frost piercing 10+10 tick, Lightning first-target 10+5 tick')
