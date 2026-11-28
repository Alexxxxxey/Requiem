-- LuaJIT from repository root. Mocked APIs, not in-game confirmation.
local report=print
local mode,enabled,beast,hasFlightGroup=2,true,false,true
local played,cancelled,probe={}, {}, nil
local probeCount=0
local self={object={}}
local I={AnimationController={playBlendedAnimation=function(g,o)played[#played+1]={g,o}end}}
package.loaded['openmw.self']=self
package.loaded['openmw.interfaces']=I
package.loaded['openmw.core']={isWorldPaused=function()return false end,
 sendGlobalEvent=function(name,data)probe={name,data};probeCount=probeCount+1 end}
package.loaded['openmw.camera']={MODE={FirstPerson=1},getMode=function()return mode end}
package.loaded['openmw.storage']={playerSection=function(name)
 assert(name=='Settings_FlightAnimated');return {get=function(_,key)assert(key=='animations');return enabled end}
end}
local race={isBeast=false}
package.loaded['openmw.types']={NPC={record=function()return {race='test'}end,races={records={test=race}}},
 Player={objectIsInstance=function()return true end}}
package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end}
local anim={BLEND_MASK={UpperBody=14},BONE_GROUP={LowerBody=1,Torso=2,LeftArm=3,RightArm=4},PRIORITY={Default=0,Movement=5,Block=8},
 hasGroup=function(_,g)return g~='idleflight' or hasFlightGroup end,
 cancel=function(_,g)cancelled[#cancelled+1]=g end,getCompletion=function()return .5 end,setSpeed=function()end}
package.loaded['openmw.animation']=anim
local controller=dofile('scripts/Requiem/channel_animation_player.lua')
local api=controller.interface
controller.engineHandlers.onInit();assert(probe[1]=='RequiemFlightAnimatedProbe' and probe[2].actor==self.object)
controller.eventHandlers.RequiemFlightAnimatedPresence({present=false}) -- early attachment miss
-- Assets alone/stale settings never enable integration without an attached script.
assert(api.start('levitation'));assert(api.getPhase()=='windup' and #played==1 and probeCount==2)
controller.eventHandlers.RequiemFlightAnimatedPresence({present=true})
controller.engineHandlers.onFrame(.01);assert(api.isActive() and api.getPhase()=='external-flight')
local count=#played
for i=1,100 do controller.engineHandlers.onFrame(.01)end
assert(#played==count) -- no pose watchdog fights Flight Animated
mode=1;controller.engineHandlers.onFrame(.01);assert(api.getPhase()=='windup' and #played==count+1)
mode=2;controller.engineHandlers.onFrame(.01);assert(api.getPhase()=='external-flight')
enabled=false;controller.engineHandlers.onFrame(.01);assert(api.getPhase()=='windup')
enabled=true;controller.engineHandlers.onFrame(.01);assert(api.getPhase()=='external-flight')
race.isBeast=true;controller.engineHandlers.onFrame(.01);assert(api.getPhase()=='windup')
race.isBeast=false;controller.engineHandlers.onFrame(.01);assert(api.getPhase()=='external-flight')
count=#played;api.stop('release',true);assert(not api.isActive() and #played==count and api.getPhase()=='none')
local probesBefore=probeCount
assert(api.start('levitation'));assert(api.getPhase()=='external-flight' and probeCount==probesBefore+1)
api.stop('repeat',true)
assert(api.start('default'));assert(api.getPhase()=='windup') -- armor/Knock/other channels untouched
api.stop('test',false)
hasFlightGroup=false;assert(api.start('levitation'));assert(api.getPhase()=='windup')
api.stop('test',false);hasFlightGroup=true
controller.engineHandlers.onLoad();assert(not api.isActive())
assert(api.start('levitation'));assert(api.getPhase()=='windup') -- reprobe required after load
api.stop('test',false)
for _,group in ipairs(cancelled)do assert(group~='idleflight' and group~='flyrunforward' and group~='vfxflight')end
report('PASS: actual channel animation ownership; installed/absent/disabled/beast/asset checks; 1st/3rd camera transitions; no foreign group cancellation; release/load')

-- A moving actor may retain an old land group until Flight's next 0.1s poll.
-- Model its handler becoming ready, then verify a single re-dispatch through
-- that handler rather than a hardcoded Requiem flight animation.
local currentGroup
local flightReady=false
anim.getLoopCount=function()return 1000 end
self.controls={movement=1,sideMovement=0}
anim.getActiveGroup=function(_,boneGroup)
 assert(boneGroup==anim.BONE_GROUP.LowerBody, 'must query the documented LowerBody enum, not zero')
 return currentGroup
end
local originalPlay=I.AnimationController.playBlendedAnimation
I.AnimationController.playBlendedAnimation=function(group,options)
 originalPlay(group,options)
 if flightReady and (group:match('^walk') or group:match('^run')) then
  -- A mapped loop at Default priority stays hidden behind native movement.
  assert(options.priority==anim.PRIORITY.Movement and options.loops==1000)
  currentGroup=group:match('^walk') and 'flywalkforward' or 'flyrunforward'
  options.skip=true
 end
end
controller.eventHandlers.RequiemFlightAnimatedPresence({present=true})
for _,group in ipairs({'walkforward','runforward','walkleft','runback'})do
 currentGroup=group;flightReady=false
 assert(api.start('levitation'))
 local before=#played
 controller.engineHandlers.onFrame(.1);assert(#played==before)
 flightReady=true;controller.engineHandlers.onFrame(.06)
 assert(#played==before+1 and played[#played][1]==group and currentGroup:match('^fly'))
 for i=1,100 do controller.engineHandlers.onFrame(.01)end
 assert(#played==before+1)
 api.stop('release',true)
end
self.controls.movement=0;currentGroup='idleflight'
api.start('levitation');local before=#played;controller.engineHandlers.onFrame(.2);assert(#played==before)
api.stop('release',true)
report('PASS: moving cast re-dispatches existing land locomotion once after Flight poll; stationary cast untouched')

-- Preparation was already played by the casting controller: first person
-- and mod fallback go directly to hold, never a second windup.
mode=1;assert(api.start('levitation',nil,true));assert(api.getPhase()=='hold')
mode=2;controller.engineHandlers.onFrame(.01);assert(api.getPhase()=='external-flight')
mode=1;controller.engineHandlers.onFrame(.01);assert(api.getPhase()=='hold')
api.stop('release',false);mode=2
report('PASS: prepared channel enters hold without second windup, including camera fallback')

-- Optional integration check against the user's unmodified Flight 0.71 source.
local flightSourcePath=os.getenv('REQUIEM_FLIGHT_SOURCE')
if flightSourcePath then
 local f=assert(io.open(flightSourcePath));local source=f:read('*a');f:close()
 local maps=assert(source:match('(local switch1 =.-)local flyCancel'))
 local handler=assert(source:match('(local function switchAnimation%b().-)I.AnimationController.addPlayBlendedAnimationHandler'))
 local foreignAnim={playBlended=function(_,group,options)
  if (options.priority or 0)>=anim.PRIORITY.Movement then currentGroup=group end
 end}
 local foreignEnv=setmetatable({L={noAnim=false,doVfx=false},isFlying=true,camera=package.loaded['openmw.camera'],
  lift={mag=1},anim=foreignAnim,self={rotation={getPitch=function()return 0 end}},
  saved={options={}},flyCancel={flywalkforward=true,flyrunforward=true,flyrunback=true},fn={groups={}}}, {__index=_G})
 local loader=assert(loadstring(maps..handler..'return switchAnimation'));setfenv(loader,foreignEnv)
 local switch=loader()
 currentGroup='walkforward';local low={};switch('walkforward',low)
 assert(low.skip and currentGroup=='walkforward') -- old call succeeds but loses priority
 I.AnimationController.playBlendedAnimation=function(group,options)switch(group,options)end
 self.controls.movement=1
 api.start('levitation');controller.engineHandlers.onFrame(.2)
 assert(currentGroup=='flywalkforward')
 assert(cancelled[#cancelled]=='walkforward')
 api.stop('release',false)
 report('PASS: actual external Flight handler reproduces hidden Default-priority pose; corrected dispatch activates flight')
end

-- Water Breathing prepares and maintains the same animation profile.
api.start('default',2);local playsBefore=#played;local cancelsBefore=#cancelled
api.start('default',nil,true)
assert(#played==playsBefore and #cancelled==cancelsBefore)
api.stop('release',false)
report('PASS: prepared same-profile handoff neither cancels nor replays animation')

local attached=false
local response
local actor={isValid=function()return true end,hasScript=function(_,path)assert(path=='scripts/Flight/player.lua');return attached end,
 sendEvent=function(_,event,data)assert(event=='RequiemFlightAnimatedPresence');response=data.present end}
local global=dofile('scripts/Requiem/flight_animated_compat_global.lua')
global.eventHandlers.RequiemFlightAnimatedProbe({actor=actor});assert(response==false)
attached=true;global.eventHandlers.RequiemFlightAnimatedProbe({actor=actor});assert(response==true)
report('PASS: actual global detection checks attached script, not filesystem/settings')

-- Model Flight 0.71 switchVFX: removeAllVfx followed by its ring. Reassert only
-- our two hand IDs, without replaying cast static or deleting the ring.
local live,created={},{}
anim.addVfx=function(_,model,o)
 if not live[o.vfxId] then created[model]=(created[model] or 0)+1 end
 live[o.vfxId]=model
end
anim.removeVfx=function(_,id)live[id]=nil end
package.loaded['openmw.types'].Static={record=function(id)return {model=id..'.nif'}end}
package.loaded['openmw.core'].magic={spells={records={requiem_alt_levitation={effects={{id='selector'}}}}},
 effects={records={levitate={particle='levitate.dds',castStatic='levitate_cast'}}}}
package.loaded['scripts.Requiem.pure_bonuses']={effectMagnitude=function()return 0 end}
local vfx=dofile('scripts/Requiem/casting_vfx.lua')
assert(vfx.start('requiem_alt_levitation'))
assert(created['meshes/requiem/casting_palm_glow.nif']==1 and created['levitate_cast.nif']==1)
vfx.maintainHands('requiem_alt_levitation')
assert(created['meshes/requiem/casting_palm_glow.nif']==1 and created['levitate_cast.nif']==1)
live={levitate='flight-rings.nif'} -- external broad clear + own ring
vfx.maintainHands()
assert(live.levitate=='flight-rings.nif' and live.requiem_casting_vfx_left and not live.requiem_casting_vfx_right)
assert(created['meshes/requiem/casting_palm_glow.nif']==2 and created['levitate_cast.nif']==1)
for i=1,100 do vfx.maintainHands()end
assert(created['meshes/requiem/casting_palm_glow.nif']==2)
vfx.stop('release');vfx.maintainHands()
assert(not live.requiem_casting_vfx_left and live.levitate=='flight-rings.nif')
report('PASS: hand recovery after Flight removeAllVfx, deduplication, one-shot not replayed, foreign ring preserved, stop cleanup')
