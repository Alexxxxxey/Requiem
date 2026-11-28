-- Disposable native sleep-only review, never registered in gameplay.
local world=require('openmw.world');local core=require('openmw.core');local types=require('openmw.types');local util=require('openmw.util')
local started=false;local delay=0;local cursor=0;local actors={};local jobs={};local bed
local cell='Balmora, Council Club';local function v(x,y,z)return util.vector3(x,y,z)end
local function nextJob()
 cursor=cursor+1;local j=jobs[cursor];if not j then print('FM_ALL_DONE',#jobs);world.players[1]:sendEvent('FMotionStop',{});return end
 for i,a in ipairs(actors)do a.enabled=i==j.sex end
 local a=actors[j.sex];a:teleport(cell,v(-50,200,-250),{onGround=true,rotation=util.transform.rotateZ(0)})
 a:sendEvent('FMotionJob',{id=cursor,kind='bed',ref=bed,variant=j.variant,north=j.north})
 world.players[1]:sendEvent('FMotionView',{id=cursor,actor=a,target=v(0,400,-180),eye=v(180,260,-80),kind='BED '..j.variant..(j.north and ' north' or ' south'),rig=j.sex})
 print('FM_CASE',cursor,j.sex,j.variant,j.north)
end
return {engineHandlers={onUpdate=function(dt)
 if not started then local p=world.players[1];if not p then return end;started=true
  world.setGameTimeScale(0);world.setSimulationTimeScale(1);local g=world.mwscript.getGlobalVariables(p);g.chargenstate=-1;g.gamehour=13
  p:teleport(cell,v(0,240,6),{onGround=true})
  for _,a in ipairs(world.getCellByName(cell):getAll(types.NPC))do if a~=p then a.enabled=false end end
  for i,name in ipairs({'brara morvayn','alvis teri'})do local a=world.createObject(name);a:addScript('tools/sleep_motion_review_actor.lua');actors[i]=a end
  bed=world.createObject('active_com_bed_03');bed:teleport(cell,v(0,400,-225),{rotation=util.transform.rotateZ(0)})
  for _,north in ipairs({false})do for variant=1,2 do for sex=1,2 do jobs[#jobs+1]={sex=sex,variant=variant,north=north}end end end
  delay=.8
 end
 if delay>0 then delay=delay-dt;if delay<=0 then nextJob()end end
end},eventHandlers={FMotionDone=function(d)delay=.6 end,FMotionPhase=function(d)world.players[1]:sendEvent('FMotionPhase',d)end}}
