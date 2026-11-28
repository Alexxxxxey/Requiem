-- Actual staff owner + prepared timeline + shared Flight adapter. Reuse the
-- maintained-staff input fixture; native rendering is not established here.
local file=assert(io.open('tools/test_staff_ward_animation.lua'));local fixture=file:read('*a');file:close()
fixture=assert(fixture:match('^(.-)\npress%(%)'))
fixture=fixture:gsub('local profile=cfg.hasedoki',"local profile=require('scripts.Requiem.staff_profiles').byKey('wizard')",1)
fixture=fixture:gsub('RequiemReflectChannel','RequiemDetectChannel')
fixture=fixture:gsub("provider=='hasedoki'",'provider==profile.spellId')
assert(loadstring(fixture..'\n'..[[
local firstPerson,enabled,assets,attached=false,true,true,true
local probes,refreshes,poseRestores=0,0,0
local locomotion='runforward2w'
local race={isBeast=false}
local camera={MODE={FirstPerson=1},getMode=function()return firstPerson and 1 or 2 end}
package.loaded['openmw.camera']=camera
package.loaded['openmw.types'].NPC={record=function()return {race='test'}end,races={records={test=race}}}
package.loaded['openmw.storage'].playerSection=function(section)
 assert(section=='Settings_FlightAnimated')
 return {get=function(_,key)assert(key=='animations');return enabled end}
end
animation.BONE_GROUP.LowerBody=4;animation.PRIORITY.Movement=5
animation.hasGroup=function(_,g)return g~='idleflight' or assets end
animation.getActiveGroup=function(_,bone)assert(bone==4);return locomotion end
animation.getLoopCount=function()return 1000 end
self.controls.movement=1;self.controls.sideMovement=0
local cancelled={}
local oldCancel=animation.cancel
animation.cancel=function(actor,g)
 assert(not g:match('^fly') and g~='idleflight' and g~='vfxflight','foreign animation canceled')
 cancelled[#cancelled+1]=g;oldCancel(actor,g)
end
local send=package.loaded['openmw.core'].sendGlobalEvent
package.loaded['openmw.core'].sendGlobalEvent=function(name,data)
 if name=='RequiemFlightAnimatedProbe' then
  probes=probes+1;script.eventHandlers.RequiemFlightAnimatedPresence({present=attached})
 else send(name,data) end
end
-- When available, execute Flight 0.71's unmodified handler/maps, including the
-- actual armed runforward2w mapping. The source is only read, never patched.
local switch
local path=os.getenv('REQUIEM_FLIGHT_SOURCE')
if path then
 local f=assert(io.open(path));local text=f:read('*a');f:close()
 local maps=assert(text:match('(local switch1 =.-)local flyCancel'))
 local handler=assert(text:match('(local function switchAnimation%b().-)I.AnimationController.addPlayBlendedAnimationHandler'))
 local env=setmetatable({L={noAnim=false,doVfx=false},isFlying=true,camera=camera,lift={mag=1},
  anim={playBlended=function(_,g,o)assert(o.priority==5);locomotion=g end},
  self={rotation={getPitch=function()return 0 end}},saved={options={}},
  flyCancel={flyrunforward=true,flywalkforward=true},fn={groups={}}},{__index=_G})
 local fn=assert(loadstring(maps..handler..'return switchAnimation'));setfenv(fn,env);switch=fn()
end
I.AnimationController.playBlendedAnimation=function(g,opts)
 if g=='eqcastr' then
  assert(not group and opts.stopKey=='stop')
  assert(opts.startKey=='start' or opts.startKey=='release')
  if opts.startKey=='release' then assert(opts.speed==0);poseRestores=poseRestores+1 end
  group=g;time=keys[opts.startKey];speed=opts.speed;plays=plays+1
 else
  assert(g:match('^run') or g:match('^walk'))
  assert(opts.priority==5 and opts.loops==1000 and source)
  refreshes=refreshes+1
  if switch then switch(g,opts) else locomotion='flyrunforward';opts.skip=true end
 end
end
press();advance(.3)
assert(group=='eqcastr' and not source and refreshes==0,'preparation must not delegate')
advance(.7)
assert(source and not group and locomotion=='flyrunforward' and refreshes==1 and probes==1)
local starts=started;local refreshed=refreshes
advance(8)
assert(source and started==starts and not group and refreshes==refreshed,'no recast or pose watchdog while delegated')
-- Return to the paid staff pose without another preparation/effect/payment.
firstPerson=true;advance(.1)
assert(source and group=='eqcastr' and time==keys.release and speed==0 and poseRestores==1)
advance(1);assert(source and started==starts)
firstPerson=false;locomotion='runforward2w';advance(.3)
assert(source and not group and locomotion=='flyrunforward' and refreshes==refreshed+1)
-- All ordinary Flight opt-outs restore the same right-hand staff pose.
for _,condition in ipairs({'settings','beast','assets','attachment'})do
 if condition=='settings' then enabled=false
 elseif condition=='beast' then race.isBeast=true
 elseif condition=='assets' then assets=false
 else script.eventHandlers.RequiemFlightAnimatedPresence({present=false}) end
 advance(.1);assert(source and group=='eqcastr' and speed==0,condition)
 enabled=true;race.isBeast=false;assets=true
 script.eventHandlers.RequiemFlightAnimatedPresence({present=true})
 locomotion='runforward2w';advance(.3)
 assert(source and not group and locomotion=='flyrunforward',condition)
end
local count=plays;held=false;frame()
assert(not source and not group and plays==count,'delegated release must not overlay a staff recovery')
advance(1);assert(not source and plays==count)
-- A normal first-person stop must finish the restored eqcastr and never delegate recovery.
firstPerson=true;press();advance(1);assert(source and group=='eqcastr')
held=false;frame();assert(not source and group=='eqcastr' and speed>0)
firstPerson=false;advance(2);assert(not source and not group)
-- Startup miss may be corrected by a late presence reply while still held.
attached=false;press();advance(1);assert(source and group=='eqcastr')
attached=true;script.eventHandlers.RequiemFlightAnimatedPresence({present=true})
locomotion='runforward2w';advance(.3);assert(source and not group)
held=false;frame();advance(1)
-- Menu, item loss, animation loss and reset use the same channel cleanup.
for _,reason in ipairs({'menu','unequip','load','provider-reset','animation'})do
 firstPerson=reason=='animation';press();advance(1);assert(source)
 if reason=='menu' then menu='Inventory';frame();menu=nil
 elseif reason=='unequip' then equipped=nil;frame();equipped=staff
 elseif reason=='load' then source=nil;h.onLoad(h.onSave())
 elseif reason=='provider-reset' then local previous=source;source=nil;script.interface.onChannelStopped(previous,'reset')
 else group=nil;advance(.01) end
 assert(not source and not group,reason)
 held=false;frame();advance(2)
end
print('PASS: Wizard actual input/timeline/Flight adapter: running 2w activation, 8s paid hold, camera/settings/race/assets/presence fallback, right-hand restore without recast, release/recovery/menu/unequip/load/lost-pose cleanup; external groups untouched'..(switch and '; actual external Flight handler' or ''))
]]))()
