local function pos(x)return setmetatable({x=x},{__sub=function(a,b)return {length=function()return math.abs(a.x-b.x)end}end})end
local events,played={},0
local actor={cell={id='a'},position=pos(0)}
actor.teleport=function()end
actor.sendEvent=function(_,event,data)events[#events+1]={event=event,data=data}end
local effect={hitStatic='VFX_MysticismHit',particle='vfx_particle064.tga'}
package.loaded['openmw.core']={isWorldPaused=function()return false end,magic={effects={records={recall=effect}}}}
package.loaded['openmw.world']={}
package.loaded['openmw.util']={}
package.loaded['openmw.types']={Static={record=function(id)assert(id==effect.hitStatic);return {model='mysticism-hit.nif'}end}}
package.loaded['openmw.self']=actor
package.loaded['openmw.animation']={addVfx=function(_,model,opts)
 assert(model=='mysticism-hit.nif' and opts.particleTextureOverride==effect.particle and opts.loop==false)
 played=played+1
end}
package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end}
local destination=require('scripts.Requiem.teleport_destination')
local arrival=dofile('scripts/Requiem/teleport_arrival_player.lua')
assert(destination.move(actor,{id='b'},pos(100),{}));assert(#events==1)
arrival.eventHandlers.RequiemTeleportArrival(events[1].data)
arrival.engineHandlers.onUpdate(.1);assert(played==0)
actor.cell.id='b';arrival.engineHandlers.onUpdate(.1);assert(played==0)
actor.position=pos(100);arrival.engineHandlers.onUpdate(.1);assert(played==1)
arrival.engineHandlers.onUpdate(.1);assert(played==1)
actor.teleport=function()error('restricted')end
assert(not destination.move(actor,{id='b'},pos(100),{}));assert(#events==1)
arrival.eventHandlers.RequiemTeleportArrival({cellId='c',position=pos(500)})
arrival.engineHandlers.onUpdate(3);actor.cell.id='c';actor.position=pos(500)
arrival.engineHandlers.onUpdate(.1);assert(played==1)
arrival.eventHandlers.RequiemTeleportArrival({cellId='c',position=pos(500)})
arrival.engineHandlers.onLoad();arrival.engineHandlers.onUpdate(.1);assert(played==1)
print('PASS: shared teleport emits arrival only on accepted engine operation; VFX waits for cell/position, one-shot, timeout/load cleanup')
