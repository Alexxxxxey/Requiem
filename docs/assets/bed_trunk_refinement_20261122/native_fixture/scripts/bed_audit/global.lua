local world=require('openmw.world')
local core=require('openmw.core')
local util=require('openmw.util')
local types=require('openmw.types')
local motion=require('scripts.Requiem.bed_motion')
local actors,bed,index,delay,started={},nil,0,.8,false
local function nextJob()
 index=index+1
 if index>4 then print('FM_ALL_DONE',4);world.players[1]:sendEvent('FMotionStop',{});return end
 local actorIndex=(index-1)%2+1;local variant=index<=2 and 1 or 2;local a=actors[actorIndex];actors[3-actorIndex].enabled=false
 local r=motion.rotation(bed,false);local surface=motion.surface(bed,false)
 a:teleport(bed.cell,surface+r*util.vector3(55,115,-50),{onGround=true,rotation=r*util.transform.rotateZ(actorIndex==1 and 1.1 or -1.1)})
 a:sendEvent('FMotionJob',{id=index,kind='bed',ref=bed,variant=variant})
 world.players[1]:sendEvent('FMotionView',{id=index,actor=a,target=surface+r*util.vector3(0,30,0),eye=surface+r*util.vector3(0,155,80),kind='BED_APPROACH',rig=index,measureTransfers=false})
 print('FM_CASE',index,actorIndex==1 and 'female' or 'male',variant)
end
return{engineHandlers={onUpdate=function(dt)
 if not started then
  local p=world.players[1];if not p then return end;started=true
  world.setGameTimeScale(0);world.setSimulationTimeScale(1);local g=world.mwscript.getGlobalVariables(p);g.chargenstate=-1;g.gamehour=13
  local c=world.getCellByName("Caldera, Shenk's Shovel");c:getAll()
  local original=world.getObjectByFormId(core.getFormId('Morrowind.esm',0x028371))
  p:teleport(c,original.position+util.vector3(700,700,120),{onGround=false})
  bed=world.createObject(original.recordId);bed:teleport(c,original.position,{rotation=original.rotation});original.enabled=false
  for i,name in ipairs({'brara morvayn','tuls valen'})do
   actors[i]=world.createObject(name);actors[i]:addScript('scripts/bed_audit/actor.lua')
  end
 end
 if delay then delay=delay-dt;if delay<=0 then delay=nil;nextJob()end end
end},eventHandlers={FMotionDone=function(d)print('AUDIT_DONE',d.id,d.status);delay=.6 end,FMotionPhase=function(d)world.players[1]:sendEvent('FMotionPhase',d)end}}
