local world=require('openmw.world')
local util=require('openmw.util')
local vfs=require('openmw.vfs')
local started,last,elapsed=false,nil,0
return {engineHandlers={onUpdate=function(dt)
 local p=world.players[1];if not p then return end
 if not started then
  started=true;world.setGameTimeScale(0)
  local g=world.mwscript.getGlobalVariables(p);g.chargenstate=-1;g.gamehour=13
  p:teleport(world.getCellByName('Requiem Body Study'),util.vector3(0,0,2),{onGround=true})
 end
 if p.position.y>700 or p.position.z < -30 then p:teleport(p.cell,util.vector3(0,0,2),{onGround=true})end
 elapsed=elapsed+dt;if elapsed<.1 then return end;elapsed=0
 local f=vfs.open('probe.txt');local cmd=f:read('*a');f:close()
 if cmd==last then return end;last=cmd
 local mode=cmd:match('(%S+)')
 p:teleport(p.cell,util.vector3(0,0,2),{onGround=true})
 p:sendEvent('RunProbe',{mode=mode})
end}}
