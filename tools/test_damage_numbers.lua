-- Real sampler/relay/HUD functions with mocked OpenMW host objects.
local cfg=require('scripts.Requiem.balance_config').damageNumbers
assert(cfg.enabled)
local mt={}
local function vec(x,y,z)return setmetatable({x=x,y=y,z=z},mt)end
mt.__add=function(a,b)return vec(a.x+b.x,a.y+b.y,a.z+b.z)end
mt.__sub=function(a,b)return vec(a.x-b.x,a.y-b.y,a.z-b.z)end
mt.__mul=function(a,n)return vec(a.x*n,a.y*n,a.z*n)end
mt.__index={normalize=function(a)
    local len=math.sqrt(a.x*a.x+a.y*a.y+a.z*a.z)
    return vec(a.x/len,a.y/len,a.z/len)
end}
local actor={position=vec(0,100,0),health={current=100,base=100,modifier=0},alive=true}
actor.object=actor
actor.isValid=function(self)return self.alive end
actor.getBoundingBox=function()return{center=vec(0,100,80),halfSize=vec(20,20,80)}end
local created={}
local ui={TYPE={Text='Text'},create=function(layout)
    local element={layout=layout,updates=0,destroyed=false}
    element.update=function(self)self.updates=self.updates+1 end
    element.destroy=function(self)self.destroyed=true end
    created[#created+1]=element
    return element
end}
package.loaded['openmw.ui']=ui
package.loaded['openmw.util']={vector2=function(x,y)return {x=x,y=y}end,
    vector3=vec,color={hex=function(hex)return hex end,rgb=function()return 'black' end}}
local projectionPixels=true
local camera={MODE={FirstPerson='first',ThirdPerson='third'}}
local cameraMode=camera.MODE.FirstPerson
camera.getMode=function()return cameraMode end
package.loaded['openmw.camera']=setmetatable(camera,{__index={
    getPosition=function()return vec(0,0,0)end,
    viewportToWorldVector=function()return vec(0,1,0)end,
    worldToViewportVector=function(pos)
        if pos.y==1024 then return projectionPixels and vec(960,540,1024) or vec(.5,.5,1024) end
        assert(pos.z==160+cfg.headClearanceWorld)
        return projectionPixels and vec(960,540,100) or vec(.5,.5,100)
    end}})
-- Some UI overhauls expose a mode even during gameplay. The HUD layer itself
-- controls visibility, so this must not discard damage events.
package.loaded['openmw.interfaces']={UI={isHudVisible=function()return false end,getMode=function()return 'Interface' end}}
local global,playerScript
local player={position=vec(0,0,0),health={current=100,base=100,modifier=0},alive=true,events={}}
player.object=player
player.getBoundingBox=function()return{center=vec(0,0,80),halfSize=vec(20,20,80)}end
player.isValid=function(self)return self.alive end
player.sendEvent=function(self,name,data)
    self.events[#self.events+1]={name=name,data=data}
    playerScript.eventHandlers[name](data)
end
package.loaded['openmw.world']={players={player}}
package.loaded['openmw.core']={isWorldPaused=function()return false end,
    sendGlobalEvent=function(name,data)global.eventHandlers[name](data)end}
package.loaded['openmw.types']={Actor={stats={dynamic={health=function(self)return self.health end}},
    isInActorsProcessingRange=function()return true end,isDead=function()return false end}}
global=dofile('scripts/Requiem/damage_numbers_global.lua')
package.loaded['openmw.self']=player
playerScript=dofile('scripts/Requiem/damage_numbers_player.lua')
playerScript.engineHandlers.onInit()
package.loaded['openmw.self']=actor
local actorScript=dofile('scripts/Requiem/damage_numbers_actor.lua')
local samplerFactory=require('scripts.Requiem.health_number_sampler')
assert(cfg.aggregateSeconds==1.0)
local samples={}
local sampler=samplerFactory.new(cfg,function(kind,amount)
    samples[#samples+1]={kind=kind,amount=amount}
end)
sampler.reset(50,100)
for frame=1,3 do sampler.update(50+frame*.05,100,.25,false) end
assert(#samples==0,'fractional healing must wait for the full aggregation window')
sampler.update(50.2,100,.25,false)
assert(#samples==1 and samples[1].kind=='heal' and math.abs(samples[1].amount-.2)<.00001,
    'fractional Aura healing must accumulate above the display threshold')
sampler.reset(50,100)
sampler.update(49.8,100,.05,false)
sampler.update(49.9,100,.05,false)
sampler.update(49.9,100,.9,false)
sampler.update(49.9,100,.05,false)
assert(#samples==3 and samples[2].kind=='damage' and samples[3].kind=='heal')
assert(math.abs(samples[2].amount-.2)<.00001 and math.abs(samples[3].amount-.1)<.00001,
    'near-simultaneous damage and healing must remain separate numbers')
actorScript.engineHandlers.onInit()
actor.health.current=99.8
actorScript.engineHandlers.onUpdate(.1)
assert(#created==0,'must aggregate before showing a number')
actorScript.engineHandlers.onUpdate(.9)
assert(#created==1 and created[1].layout.props.text=='-0.2')
assert(player.events[1].data.amount>0.19 and player.events[1].data.amount<0.21)
playerScript.engineHandlers.onUpdate(.1)
assert(created[1].layout.props.visible and created[1].layout.props.relativePosition.x==.5)
assert(created[1].updates==1 and created[1].layout.props.textColor==cfg.color)
actor.health.current=100 -- actual restoration uses the green path
actorScript.engineHandlers.onUpdate(1.0)
assert(#created==2 and created[2].layout.props.text=='+0.2')
assert(created[2].layout.props.textColor==cfg.healingColor)
actor.health.base=50;actor.health.current=50 -- reduced maximum is not a hit
actorScript.engineHandlers.onUpdate(.2)
assert(#created==2)
playerScript.engineHandlers.onLoad()
assert(created[1].destroyed and created[2].destroyed)
projectionPixels=false
playerScript.eventHandlers.RequiemDamageNumberDisplay({target=actor,amount=1})
playerScript.engineHandlers.onUpdate(.1)
assert(created[3].layout.props.visible and created[3].layout.props.relativePosition.x==.5,
    'normalized camera projection must remain visible')
playerScript.engineHandlers.onLoad()
actor.position=vec(0,cfg.maxDistance+1,0)
actor.health.current=48
actorScript.engineHandlers.onUpdate(1.0)
assert(#created==3,'distant actor must not create a HUD element')
actorScript.engineHandlers.onLoad()
assert(#player.events==2,'load must clear pending samples')

player.health.current=96
for _=1,3 do playerScript.engineHandlers.onUpdate(.25) end
assert(#created==3,'player damage must wait for the one-second window')
playerScript.engineHandlers.onUpdate(.25)
assert(created[4].layout.props.text=='-4' and
    created[4].layout.props.relativePosition.x==cfg.playerDamageFirstPersonX and
    created[4].layout.props.relativePosition.y==cfg.playerFirstPersonY)
player.health.current=99
for _=1,4 do playerScript.engineHandlers.onUpdate(.25) end
assert(created[5].layout.props.text=='+3' and
    created[5].layout.props.textColor==cfg.healingColor and
    created[5].layout.props.relativePosition.x==cfg.playerHealFirstPersonX)
player.health.base=110;player.health.current=109
playerScript.engineHandlers.onUpdate(.2)
assert(#created==5,'a larger Health maximum is not healing')
playerScript.engineHandlers.onLoad()
assert(created[4].destroyed and created[5].destroyed)
cameraMode=camera.MODE.ThirdPerson
player.health.current=100
playerScript.engineHandlers.onLoad()
player.health.current=98
for _=1,4 do playerScript.engineHandlers.onUpdate(.25) end
assert(created[6].layout.props.visible and
    created[6].layout.props.relativePosition.x==.5,
    'third-person player number must follow projected actor head')
print('PASS actual player/NPC Health loss and gain, projection, aggregation, cap changes, HUD cleanup and distance filter')

playerScript.engineHandlers.onLoad()
local calibrations,points=0,0
local fraction=.5
camera.worldToViewportVector=function(pos)
    if pos.y==1024 then
        calibrations=calibrations+1
        if fraction==nil then error('camera unavailable') end
        return projectionPixels and vec(960,540,1024) or vec(.5,.5,1024)
    end
    points=points+1
    return projectionPixels and vec(1920*fraction,540,100) or vec(fraction,.5,100)
end
local before=#created
for _=1,4 do playerScript.eventHandlers.RequiemDamageNumberDisplay({target=actor,amount=1}) end
local function tick()
    playerScript.engineHandlers.onUpdate(.05)
end
local function expectLabels(visible,updates)
    for i=before+1,#created do
        assert(created[i].layout.props.visible==visible and created[i].updates==updates)
        if visible then assert(created[i].layout.props.relativePosition.x==fraction) end
    end
end
tick();expectLabels(true,1)
assert(calibrations==1 and points==4)
fraction=-.25
tick();expectLabels(false,2)
tick();expectLabels(false,2)
fraction=nil
tick();expectLabels(false,2)
assert(calibrations==4 and points==12,'failed calibration is retried next update')
projectionPixels=true;fraction=.75
tick();expectLabels(true,3)
playerScript.engineHandlers.onLoad()
cameraMode=camera.MODE.FirstPerson
playerScript.eventHandlers.RequiemDamageNumberDisplay({target=player,amount=1,selfTarget=true})
tick()
assert(calibrations==5 and points==16,'first-person self labels need no world projection')
print('PASS one calibration per world-label update, hide once, camera failure recovery and current projection')
