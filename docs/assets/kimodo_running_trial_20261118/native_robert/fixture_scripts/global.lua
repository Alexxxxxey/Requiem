-- Private opt-in fixture. Never register in Requiem gameplay manifests.
local world=require('openmw.world')
local util=require('openmw.util')
local vfs=require('openmw.vfs')
local actors,started,last,poll={},false,nil,0
return {engineHandlers={onUpdate=function(dt)
 local player=world.players[1];if not player then return end
 if not started then
  started=true;world.setGameTimeScale(0)
  local g=world.mwscript.getGlobalVariables(player);g.chargenstate=-1;g.gamehour=13
  local cell=world.getCellByName('Requiem Body Study')
  player:teleport(cell,util.vector3(600,600,5),{onGround=true})
  for i,key in ipairs({'source','fit'})do
   local a=world.createObject('req_body_'..key)
   a:addScript('scripts/body_study/actor.lua');a:teleport(cell,util.vector3(i==1 and 65 or -65,0,2),{onGround=true})
   actors[i]=a
  end
 end
 poll=poll+dt;if poll<.3 then return end;poll=0
 local f=vfs.open('body_review.txt');local command=f:read('*a');f:close()
 if command==last then return end;last=command
 local view,pose,point,speed=command:match('(%S+)%s+(%S+)%s+([%d.]+)%s*([%d.]*)');if not view then return end
 point=tonumber(point)
 for i,a in ipairs(actors)do
  local enabled=i==1
  a.enabled=enabled
  if enabled then a:teleport(a.cell,util.vector3(i==1 and 65 or -65,0,1),{onGround=true});a:sendEvent('BodyStudyPose',{group=pose,point=point,speed=tonumber(speed)or 0})end
 end
 player:sendEvent('BodyStudyView',{view=view,pose=pose,point=point,
  actor=actors[1]})
 print('BODY_STUDY_COMMAND',view,pose,point)
end},eventHandlers={BodyStudyRecenter=function(d)
 local a=d.actor;a:teleport(a.cell,util.vector3(a.recordId=='req_body_fit'and -65 or 65,0,1),{onGround=true})
end}}
