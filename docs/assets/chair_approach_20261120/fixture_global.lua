-- Disposable actual Eight Plates chair review. Never register in gameplay.
local world=require('openmw.world')
local core=require('openmw.core')
local types=require('openmw.types')
local util=require('openmw.util')
local cell='Balmora, Eight Plates'
local function v(x,y,z)return util.vector3(x,y,z)end
local actors,jobs={},{}
local started,cursor,delay,frozen,inspect=false,0,0,false,false
local function nextJob(index)
 cursor=index or cursor+1
 local j=jobs[cursor]
 if not j then print('FM_ALL_DONE',#jobs);cursor=0;delay=999999;return end
 local a=actors[j.rig];actors[3-j.rig].enabled=false;a.enabled=true
 a:teleport(cell,j.start,{onGround=true,rotation=util.transform.rotateZ(0)})
 a:sendEvent('FMotionInspect',{enabled=inspect})
 a:sendEvent('FMotionJob',{id=cursor,kind='seat',ref=j.ref})
 world.players[1]:sendEvent('FMotionView',{id=cursor,actor=a,target=j.target,eye=j.eye,kind=j.name,rig=j.rig,measureTransfers=false})
 print('FM_CASE',cursor,j.name,j.rig)
end
return {engineHandlers={onUpdate=function(dt)
 if not started then
  local p=world.players[1];if not p then return end;started=true
  world.setGameTimeScale(0);world.setSimulationTimeScale(1)
  local g=world.mwscript.getGlobalVariables(p);g.chargenstate=-1;g.gamehour=13
  p:teleport(cell,v(180,660,-263),{onGround=true})
  for _,a in ipairs(world.getCellByName(cell):getAll(types.NPC))do if a~=p then a.enabled=false end end
  for i,name in ipairs({'alvis teri','brara morvayn'})do local a=world.createObject(name);a:addScript('tools/furniture_motion_review_actor.lua');actors[i]=a end
  local chair=world.getObjectByFormId(core.getFormId('Morrowind.esm',0xdcb5))
  print('FM_PLACED_CHAIR',tostring(chair.position))
  for _,side in ipairs({1,-1})do for rig=1,2 do
   jobs[#jobs+1]={ref=chair,rig=rig,name='EIGHT_DCB5_'..side,start=chair.position+chair.rotation*v(-side*75,30,-37),target=chair.position+v(-30,0,35),eye=chair.position+v(145,-170,115)}
  end end
  delay=1
 end
 if delay>0 then delay=delay-dt;if delay<=0 then nextJob()end end
end},eventHandlers={FMotionDone=function(d)if not inspect then delay=.8 end end,FMotionCheckpoint=function(d)frozen=true;world.setSimulationTimeScale(.000001)end,FMotionPhase=function(d)world.players[1]:sendEvent('FMotionPhase',d)end,FMotionAction=function(d)
 if d.key=='C' then frozen=false;world.setSimulationTimeScale(1)
 elseif d.key=='H' then inspect=not inspect;for _,a in ipairs(actors)do a:sendEvent('FMotionInspect',{enabled=inspect})end
 elseif d.key=='P' then frozen=not frozen;world.setSimulationTimeScale(frozen and .000001 or 1)
 elseif d.key=='R' then nextJob(math.max(1,cursor))
 elseif d.key=='J' then nextJob(math.max(1,math.min(#jobs,d.index)))end
end}}
