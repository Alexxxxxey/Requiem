local world=require('openmw.world')
local core=require('openmw.core')
local util=require('openmw.util')
local motion=require('scripts.Requiem.bed_motion')
local p,bed,delay,started=nil,nil,.8,false
return{engineHandlers={onUpdate=function(dt)
 if not started then
  p=world.players[1];if not p then return end;started=true
  world.setGameTimeScale(0);world.setSimulationTimeScale(1);local g=world.mwscript.getGlobalVariables(p);g.chargenstate=-1;g.gamehour=13
  local c=world.getCellByName("Caldera, Shenk's Shovel");c:getAll()
  local original=world.getObjectByFormId(core.getFormId('Morrowind.esm',0x028371))
  bed=world.createObject(original.recordId);bed:teleport(c,original.position,{rotation=original.rotation});original.enabled=false
  local r=motion.rotation(original,false);p:teleport(c,motion.surface(original,false)+r*util.vector3(55,115,-50),{onGround=true,rotation=r*util.transform.rotateZ(1.1)})
 end
 if delay then delay=delay-dt;if delay<=0 then delay=nil;p:sendEvent('FMPlayerJob',{ref=bed})end end
end},eventHandlers={FMotionDone=function(d)print('FM_ALL_DONE',d.status)end}}
