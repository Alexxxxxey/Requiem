-- Cue/commit render frames must retain the visible feet, including physics settle.
local met={}
local function v(x,y,z)return setmetatable({x=x,y=y,z=z},met)end
met.__index={length=function(a)return math.sqrt(a.x*a.x+a.y*a.y+a.z*a.z)end}
met.__add=function(a,b)return v(a.x+b.x,a.y+b.y,a.z+b.z)end
met.__sub=function(a,b)return v(a.x-b.x,a.y-b.y,a.z-b.z)end
met.__mul=function(a,s)return v(a.x*s,a.y*s,a.z*s)end
local rot={inverse=function(s)return s end};setmetatable(rot,{__mul=function(_,p)return p end})
local time,poses,picked,playing=0,{},nil,false
package.loaded['openmw.util']={vector3=v,clamp=function(n,lo,hi)return math.max(lo,math.min(n,hi))end}
package.loaded['openmw.core']={getSimulationTime=function()return time end}
package.loaded['openmw.types']={}
package.loaded['scripts.Requiem.teleport_safety']={}
package.loaded['scripts.Requiem.chair_step']={sample=function(offset)
 poses[#poses+1]=offset;return 'requiemchairstep4',#poses
end}
package.loaded['openmw.animation']={PRIORITY={Scripted=13},hasAnimation=function()return true end,
 isPlaying=function()return playing end,cancel=function()playing=false end}
package.loaded['openmw.interfaces']={AnimationController={playBlendedAnimation=function(_,o)picked=poses[o.startPoint];playing=true end}}
local step=require('scripts.Requiem.furniture_step')
local function near(a,b)assert((a-b):length()<1e-7,'visible feet moved on cue/commit frame')end
for _,entry in ipairs({true,false})do for _,beforePhysics in ipairs({true,false})do
 time=100;local old=entry and v(5,92,0)or v(0,0,48);local target=entry and v(0,0,48)or v(0,75,0)
 local actor={position=old};local bridge={from=entry and old or v(0,75,0),height=1,width=1}
 -- Negative witness: the former future-root cue displays a displaced body.
 assert(step.show(actor,bridge,rot,target));assert((actor.position+picked-bridge.from):length()>40)
 assert(step.prepareBedTransfer(actor,bridge,rot,target));near(actor.position+picked,bridge.from)
 assert(step.showBedTransfer(actor,bridge,rot));near(actor.position+picked,bridge.from)
 time=time+1/60
 if beforePhysics then assert(step.showBedTransfer(actor,bridge,rot));actor.position=target
 else actor.position=target;assert(step.showBedTransfer(actor,bridge,rot))end
 near(actor.position+picked,bridge.from)
 time=time+1/60;actor.position=target+v(0,0,-.6)
 assert(step.showBedTransfer(actor,bridge,rot));near(actor.position+picked,bridge.from)
end end
-- PLAYER onFrame runs before delayed actions. A cue can remain pending for
-- several frames (or be refused); no future-root pose may leak into a render.
-- The engine invokes PLAYER onTeleported synchronously at the actual commit.
for _,entry in ipairs({true,false})do
 time=200;local old=entry and v(5,92,0)or v(0,0,48);local target=entry and v(0,0,48)or v(0,75,0)
 local actor={position=old};local bridge={from=entry and old or v(0,75,0),height=1,width=1}
 assert(step.prepareBedTransfer(actor,bridge,rot,target,true))
 for _=1,4 do time=time+1/60;assert(step.showBedTransfer(actor,bridge,rot));near(actor.position+picked,bridge.from)end
 actor.position=target -- synchronous onTeleported, before the same render
 assert(step.showBedTransfer(actor,bridge,rot));near(actor.position+picked,bridge.from)
 actor.position=target+v(0,0,-.6);time=time+1/60
 assert(step.showBedTransfer(actor,bridge,rot));near(actor.position+picked,bridge.from)
end
print('PASS bed entry/exit cue, before/after deferred physics commit and floor settle; old cue fails the same visible-origin assertion')

-- A rise which still owns the limbs continues on the mattress until the
-- capsule changes roots. The receiving grid must match on that very frame.
for _,immediate in ipairs({true,false})do
 local old,target=v(0,0,48),v(0,93,0)
 local actor={position=old}
 local bridge={from=v(0,75,0),height=1,width=1,keepGait=true,riseGroup='requiembedsouthsleep2lowpillow'}
 playing=true
 local emitted=#poses
 assert(step.prepareBedTransfer(actor,bridge,rot,target,immediate))
 assert(step.showBedTransfer(actor,bridge,rot) and #poses==emitted,'cue overwrote the rising limbs')
 time=time+1/60
 if immediate then
  assert(step.showBedTransfer(actor,bridge,rot) and #poses==emitted)
  actor.position=target
 end
 assert(step.showBedTransfer(actor,bridge,rot))
 near(target+picked,bridge.from)
end
print('PASS: keep the moving rise up to the PLAYER/NPC root commit and match the first aisle frame')

local origin,target=v(0,32,0),v(0,0,0)
local saved={height=1,width=1,from=origin,target=target,
 stride={playing=false,ray=0,point=.875,pace={origin=32}}}
local actor={position=v(0,0,42)}
assert(step.prepareBedTransfer(actor,saved,rot,v(0,0,48),true))
near(actor.position+picked,v(0,16,0))
assert(not saved.stride,'a new support must refit the remaining half step')
print('PASS a changed support after loading a seat fits the remaining distance from the saved feet')

local seat={from=v(0,50,0),height=1,width=1}
actor.position=seat.from
local requested=v(0,0,35)
assert(step.prepareBedTransfer(actor,seat,rot,requested,false))
assert(step.showBedTransfer(actor,seat,rot,true) and seat.transferRoot,
    'ground alone cannot acknowledge a pending move')
actor.position=v(0,0,65)
assert(step.showBedTransfer(actor,seat,rot,true) and not seat.transferRoot)
near(actor.position+picked,seat.from)
print('PASS a moved NPC already grounded on higher seat support keeps its feet across the transfer')
