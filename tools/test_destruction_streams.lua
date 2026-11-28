-- All target streams share the paid channel and owned delivery. No SFP launch.
local balance=require('scripts.Requiem.balance_config')
local cfg=balance.destructionStreams
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))end
local mt={}
local function vec(x,y,z)return setmetatable({x=x,y=y,z=z},mt)end
mt.__add=function(a,b)return vec(a.x+b.x,a.y+b.y,a.z+b.z)end
mt.__sub=function(a,b)return vec(a.x-b.x,a.y-b.y,a.z-b.z)end
mt.__mul=function(a,b)return vec(a.x*b,a.y*b,a.z*b)end
mt.__index={length=function(a)return math.sqrt(a.x*a.x+a.y*a.y+a.z*a.z)end,
    dot=function(a,b)return a.x*b.x+a.y*b.y+a.z*b.z end,
    normalize=function(a)local n=math.sqrt(a.x*a.x+a.y*a.y+a.z*a.z);return vec(a.x/n,a.y/n,a.z/n)end}
local clock=0
local fighting=true
local soundStarts,soundStops=0,0
local xp=0
local emissions={}
local stoppedHitscan=0
local updates,resets=0,0
local player={id='player',object=nil,position=vec(0,0,0),controls={},
    rotation=setmetatable({},{__mul=function(_,v)return v end}),
    getBoundingBox=function()return {halfSize={z=90}}end}
player.object=player
package.loaded['openmw.self']=player
package.loaded['openmw.animation']={}
package.loaded['openmw.core']={getSimulationTime=function()return clock end,
    sound={playSoundFile3d=function(_,_,options)
        assert(options.loop and options.volume==cfg.sustainVolume);soundStarts=soundStarts+1
    end,stopSoundFile3d=function()soundStops=soundStops+1 end}}
package.loaded['openmw.types']={Player={CONTROL_SWITCH={Fighting=1},
    getControlSwitch=function()return fighting end,
    setControlSwitch=function(_,_,value)fighting=value end}}
package.loaded['openmw.camera']={MODE={FirstPerson=1},getMode=function()return 0 end}
package.loaded['openmw.nearby']={castRay=function()return {hit=false}end}
package.loaded['openmw.util']={vector3=vec}
package.loaded['openmw.interfaces']={SkillProgression={SKILL_USE_TYPES={Spellcast_Success=1},
    skillUsed=function()xp=xp+1 end},MagExp={launchSpell=function()error('SFP must not launch streams')end}}
package.loaded['scripts.Requiem.elemental_stream_player']={
    emit=function(id,origin,direction,count,token,empowered)
        emissions[#emissions+1]={id=id,count=count,token=token,empowered=empowered,
            origin=origin,direction=direction}
    end,
    emitHitscan=function(id,origin,direction,count,token,empowered)
        emissions[#emissions+1]={id=id,count=count,token=token,empowered=empowered,
            hitscan=true,origin=origin,direction=direction}
    end,
    stopHitscan=function()stoppedHitscan=stoppedHitscan+1 end,
    update=function()updates=updates+1 end,
    reset=function()resets=resets+1 end,
}
local stream=dofile('scripts/Requiem/stream_channel.lua')
for _,id in ipairs({'requiem_firesparks','requiem_icewind','requiem_lightning_sparks'})do
    for _,fps in ipairs({30,60,144})do
        emissions={};fighting=true;local started=soundStarts
        stream.start(id,false)
        assert(not fighting and soundStarts==started+1)
        for n=1,fps do clock=clock+1/fps;stream.update(1/fps)end
        local total=0
        for _,emission in ipairs(emissions)do
            assert(emission.id==id and not emission.empowered)
            total=total+emission.count
        end
        assert(total==10,'every paid second must emit ten owned segments')
        assert(#emissions>0)
        local token=emissions[1].token
        stream.hit({token=token});stream.hit({token=token})
        local before=xp;stream.hit({token=token});assert(xp==before)
        stream.stop('release')
        assert(fighting and resets>0 and soundStops==started+1)
    end
end
stream.start('requiem_lightning_sparks',true)
clock=clock+cfg.tickInterval
stream.update(cfg.tickInterval)
assert(emissions[#emissions].empowered)
stream.stop('interrupt')
assert(fighting)
local wasEnabled=cfg.ownedDelivery.enabled
cfg.ownedDelivery.enabled=false
assert(stream.start('requiem_icewind',false)==false and fighting)
cfg.ownedDelivery.enabled=wasEnabled
assert(updates>0 and xp==9)
for _,id in ipairs({'requiem_fireshock','requiem_iceshock','requiem_lightning_ray'}) do
    for _,fps in ipairs({30,60,144}) do
        emissions={};fighting=true
        assert(stream.start(id,false))
        for n=1,fps do clock=clock+1/fps;stream.update(1/fps) end
        local total=0
        for _,emission in ipairs(emissions) do
            assert(emission.id==id and emission.hitscan)
            total=total+emission.count
        end
        assert(total==10,id..' tick cadence changed with FPS: '..fps..' -> '..total)
        stream.stop('release')
        assert(fighting)
    end
end
assert(stoppedHitscan==3)
for _,id in ipairs({'requiem_frost_storm','requiem_lightning_storm'})do
    for _,fps in ipairs({30,60,144})do
        emissions={};fighting=true
        assert(stream.start(id,false))
        for n=1,fps do clock=clock+1/fps;stream.update(1/fps)end
        local total=0
        for _,emission in ipairs(emissions)do
            assert(emission.id==id
                and (emission.hitscan==true)==(id=='requiem_lightning_storm'))
            total=total+emission.count
        end
        assert(total==10,id..' 0.10s cadence changed at '..fps..' FPS: '..total)
        stream.stop('release');assert(fighting)
    end
end
assert(stoppedHitscan==6)
print('PASS Novice, Expert and Master streams: 30/60/144 FPS emission, empowerment, XP once, cleanup, no SFP launch')
