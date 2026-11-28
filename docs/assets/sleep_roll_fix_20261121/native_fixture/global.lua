-- Opt-in visual companion to the placed audit; never a gameplay script.
local world=require('openmw.world')
local core=require('openmw.core')
local util=require('openmw.util')
local rows=require('scripts.furniture_audit.manifest')
local cursor,rig,pose,view,reverse,userRig=1,1,1,3,false,nil
local actors,started,pending={},false,true
local elapsed,finished=0,nil
local function object(index,master)return world.getObjectByFormId(core.getFormId(master or 'Morrowind.esm',index))end
return {engineHandlers={onUpdate=function(dt)
 elapsed=elapsed+dt
 if finished and elapsed-finished>.5 then
  finished=nil
  if cursor<#rows then cursor=cursor+1;pending=true else print('ROLL_REVIEW_DONE',#rows)end
 end
 local p=world.players[1];if not p then return end
 if not started then
  started=true;world.setSimulationTimeScale(rows.simulationScale or .001);world.setGameTimeScale(0)
  local g=world.mwscript.getGlobalVariables(p);g.chargenstate=-1;g.gamehour=13
  for i,name in ipairs(rows.actorRecords or {'brara morvayn','huleeya'}) do
   local actor=world.createObject(name);if not actor:hasScript('scripts/furniture_audit/actor.lua')then actor:addScript('scripts/furniture_audit/actor.lua')end;actors[i]=actor
  end
 end
 if not pending then return end;pending=false
 local row=rows[cursor];if not row then return end
 rig=row.rig;view=row.view
 if row.witness and pose==1 then rig=userRig or row.witness.rig end
 local cell
 if row.cell:sub(1,10)=='@exterior:' then
  local x,y=row.cell:match('@exterior:([%-0-9]+),([%-0-9]+)');cell=world.getExteriorCell(tonumber(x),tonumber(y))
 else cell=world.getCellByName(row.cell)end
 cell:getAll();local ref=object(row.index,row.master)
 p:teleport(ref.cell,ref.position+util.vector3(1100,1100,300),{onGround=false})
 for i,a in ipairs(actors)do
  if i==rig then a:teleport(ref.cell,ref.position+util.vector3(0,0,150),{onGround=false})
  else a.enabled=false end -- Teleport would re-enable an inactive probe next frame.
 end
 actors[rig]:sendEvent('FReviewJob',{serial=cursor,ref=ref,kind=row.kind,pose=pose,rig=rig,reverse=reverse,witness=row.witness,
  variant=row.variant,berth=row.berth,north=row.north,poseOnly=row.poseOnly,stripEquipment=row.stripEquipment,restLoop=row.restLoop})
 p:sendEvent('FReviewLabel',{text=string.format('%d/%d  0x%06x  %s\n%s | rig %d, pose %d, view %d, reverse %s',cursor,#rows,row.index,row.cell,row.record,rig,pose,view,tostring(reverse))})
 print('FREVIEW_CASE',cursor,row.index,rig,pose,view,reverse)
end},eventHandlers={RollDone=function(d)finished=elapsed;print('ROLL_CASE_DONE',cursor,d.group,d.drift,d.yaw)end,FReviewAction=function(d)
 if d.key=='N' then cursor=math.min(#rows,cursor+1);reverse=false;userRig=nil
 elseif d.key=='B' then cursor=math.max(1,cursor-1);reverse=false;userRig=nil
 elseif d.key=='J' then cursor=math.max(1,math.min(#rows,d.index));reverse=false;userRig=nil
 elseif d.key=='R' then rig=3-rig;userRig=rig
 elseif d.key=='P' then pose=pose%4+1
 elseif d.key=='V' then view=view%4+1
 elseif d.key=='T' then reverse=not reverse end
 pending=true
end,FReviewMove=function(d)
 local a=actors[d.rig];a:teleport(a.cell,d.position,{onGround=false,rotation=d.rotation})
 a:sendEvent('FReviewMoved',{})
 world.players[1]:sendEvent('FReviewView',{target=d.target,rotation=d.rotation,view=view})
end}}
