-- Cross-module contract for the three TEST Master Destruction spells.
-- Runtime collision, animation appearance and engine control switches need OpenMW.
local balance=require('scripts.Requiem.balance_config')
local catalog=require('scripts.Requiem.spell_catalog')
local profiles=require('scripts.Requiem.spell_cast_profiles')
local master=balance.masterDestruction
local streams=balance.destructionStreams.spells
local casting=balance.magicCasting.spells

assert(master.ritual.preparationSeconds==2.0)
local fire=master.fireStorm
assert(fire.healthElemental==150 and fire.radiusFeet==30 and fire.cost==200
    and not fire.hostileOnly and fire.burnDps==balance.destructionStreams.burnDps)
local f=assert(profiles.get('requiem_fire_storm'))
assert(f.type=='release' and f.masterRitual and f.requireSpellStance
    and f.ownedNova and f.releaseExecutor=='targeted-direct'
    and not profiles.quickCastEnabled(f) and not profiles.empoweredDefinition(f))

for _,case in ipairs({
    {'requiem_frost_storm','frost',14,100,100,false,false},
    {'requiem_lightning_storm','shock',120,100,50,true,true},
}) do
    local id,element,range,health,resource,hitscan,locked=unpack(case)
    local def=assert(streams[id])
    local p=assert(profiles.get(id))
    assert(def.element==element and def.rangeFeet==range and def.dps==health
        and def.resourceDps==resource and def.tickInterval==.10
        and def.upkeep==50 and (def.hitscan==true)==hitscan)
    assert(p.type=='channel' and p.masterRitual and p.requireSpellStance
        and p.channel.stream and p.channel.upkeepPerSecond==50
        and p.channel.range==range and p.channel.dps==health
        and p.channel.lockMovement==locked
        and p.ritualLockMovementDuringPreparation==locked
        and p.waitForPreparedAnimation and p.prepareTime==(id=='requiem_lightning_storm' and 2.4 or 2.0)
        and not profiles.quickCastEnabled(p) and not profiles.empoweredDefinition(p))
    assert(p.animationProfile=='masterRitual'
        and p.preparationAnimationProfile=='masterRitual')
    if id=='requiem_lightning_storm' then assert(p.animationHand=='both' and p.requireFreeHands) end
    local meta=assert(catalog.get(id))
    assert(meta.school=='destruction' and meta.rank=='master'
        and meta.lifetime=='channelled' and meta.tags.masterRitual)
end
assert(not streams.requiem_frost_storm.hitscan
    and streams.requiem_frost_storm.piercing
    and streams.requiem_frost_storm.visualScale
        ==balance.destructionStreams.ownedDelivery.visualScale*1.5)
assert(streams.requiem_lightning_storm.hitscan
    and not streams.requiem_lightning_storm.piercing
    and streams.requiem_lightning_storm.beam
    and streams.requiem_lightning_storm.beamModel
        ==streams.requiem_lightning_ray.beamModel)
local fireMeta=assert(catalog.get('requiem_fire_storm'))
assert(fireMeta.rank=='master' and fireMeta.lifetime=='instant'
    and fireMeta.tags.masterRitual)
assert(casting.requiem_fire_storm.prepareTime==master.ritual.preparationSeconds)
assert(casting.requiem_fire_storm.ritualLockMovementDuringPreparation)
local windup=balance.magicCasting.preparedWindupAudio.soundBySpell
assert(windup.requiem_fire_storm and windup.requiem_frost_storm
    and windup.requiem_lightning_storm)
local release=balance.magicCasting.preparedReleaseAudio.soundBySpell
assert(windup.requiem_fire_storm==balance.magicCasting.preparedWindupAudio.soundBySchool.destruction
    and release.requiem_fire_storm==balance.magicCasting.preparedReleaseAudio.soundBySchool.destruction)
assert(balance.magicCasting.preparedWindupAudio.loopBySpell.requiem_fire_storm==false,
    'long ritual must play the Fireball preparation cue once, not repeat it')
local controller=assert(io.open('scripts/Requiem/casting_controller_player.lua'))
local controllerCode=controller:read('*a');controller:close()
local audioSource=assert(controllerCode:match('(local function startPreparedWindupSound%b().-)\nlocal function stopPreparedAudio'))
local audioCalls={}
local audioEnv=setmetatable({castVfx={release=function()end},
    cfg={preparedWindupAudio=balance.magicCasting.preparedWindupAudio,
        preparedReleaseAudio=balance.magicCasting.preparedReleaseAudio},
    core={sound={playSound3d=function(id,_,options)
        audioCalls[#audioCalls+1]={id=id,loop=options.loop}
    end}},self={},lower=string.lower,number=function(value,fallback)return tonumber(value) or fallback end,
    stopPreparedWindupSound=function()end,preparationSoundConfig=function()
        return balance.magicCasting.preparedWindupAudio
    end,spellSchool=function()return 'destruction' end,requiemDebugEnabled=function()return false end,
},{__index=_G})
local audioChunk=assert(loadstring(audioSource..'\nreturn startPreparedWindupSound'))
setfenv(audioChunk,audioEnv)
local startAudio=audioChunk()
assert(startAudio('requiem_fire_storm','ready',2.0))
assert(startAudio('requiem_firenova','ready',.60))
assert(startAudio('requiem_incinerate','ready',.90))
assert(startAudio('requiem_fireball','ready',.45))
assert(audioCalls[1].id==audioCalls[2].id and not audioCalls[1].loop
    and audioCalls[2].id==audioCalls[3].id and audioCalls[3].id==audioCalls[4].id
    and audioCalls[2].loop and audioCalls[3].loop and audioCalls[4].loop,
    'Fireball cast cue shared by all three, without repeated Master ritual preparation')
local releaseSource=assert(controllerCode:match('(local function playPreparedReleaseSound%b().-)\nlocal function actionValue'))
local releaseChunk=assert(loadstring(releaseSource..'\nreturn playPreparedReleaseSound'))
setfenv(releaseChunk,audioEnv)
local playRelease=releaseChunk()
for _,id in ipairs({'requiem_fire_storm','requiem_firenova','requiem_incinerate','requiem_fireball'}) do
    assert(playRelease(id))
end
for i=5,8 do assert(audioCalls[i].id==audioCalls[5].id and audioCalls[i].loop==false) end
local public=0
for _,spell in ipairs(catalog.implemented()) do public=public+1 end
assert(public+#balance.magic.alteration.testBootstrap.additionalSpellIds==133)
local code=controllerCode
local helper=assert(code:match('(local function setRitualMovementLocked%b().-)\nlocal function setChannel'))
local controls={Controls=true,Jumping=true,Looking=true,Fighting=true}
local player={controls={movement=1,sideMovement=1,jump=true,run=true}}
local Player={CONTROL_SWITCH={Controls='Controls',Jumping='Jumping'},
    getControlSwitch=function(_,key)return controls[key] end,
    setControlSwitch=function(_,key,value)controls[key]=value end}
local env=setmetatable({types={Player=Player},self=player,ritualControlState=nil},{__index=_G})
local chunk=assert(loadstring(helper..'\nreturn setRitualMovementLocked'))
setfenv(chunk,env)
local lock=chunk()
env.setRitualMovementLocked=lock
lock(true,'prepare')
assert(not controls.Controls and not controls.Jumping
    and controls.Looking and controls.Fighting
    and player.controls.movement==0 and player.controls.sideMovement==0
    and not player.controls.jump and not player.controls.run)
lock(true,'maintain');lock(false,'release')
assert(controls.Controls and controls.Jumping and controls.Looking and controls.Fighting)
controls.Jumping=false
lock(true,'prepare');lock(false,'cancel')
assert(controls.Controls and not controls.Jumping,'restore prior independent switch state')
controls.Jumping=true
lock(true,'save')
env.readyProfile={masterRitual=true}
env.readyCostReservation='test-token'
env.readyCostReservationAmount=25
local saveSource=assert(code:match('(local function onSave%b().-)\nlocal function onLoad'))
local saveChunk=assert(loadstring(saveSource..'\nreturn onSave'))
setfenv(saveChunk,env)
local saved=saveChunk()()
assert(saved.ritualRefund==25 and saved.ritualControls.controls
    and saved.ritualControls.jumping)
env.ritualControlState=nil;env.readyCostReservation=nil
local magicka={current=75,base=100,modifier=0}
env.Actor={stats={dynamic={magicka=function()return magicka end}}}
env.castVfx={clearMageArmor=function()end}
env.resetInput=function()end
env.bindReadyAction=function()end
env.number=function(value,fallback)return tonumber(value) or fallback or 0 end
local loadSource=assert(code:match('(local function onLoad%b().-)\nreturn {'))
local loadChunk=assert(loadstring(loadSource..'\nreturn onLoad'))
setfenv(loadChunk,env)
loadChunk()(saved)
assert(magicka.current==100 and controls.Controls and controls.Jumping,
    'load must refund the pending ritual and restore movement')
print('PASS Master Destruction catalog/profile/config/permissions/visual reuse/startup contract')
