local print=print
local self=require('openmw.self')
local core=require('openmw.core')
local types=require('openmw.types')
local I=require('openmw.interfaces')
local anim=require('openmw.animation')
local owner=require('scripts.Requiem.bed_player')
local job,last,elapsed,stable,lastFrame=nil,nil,0,0,0
local step=require('scripts.Requiem.furniture_step')
local show=step.show
local matchRoot
step.show=function(actor,bridge,rotation,root)
 local ok=show(actor,bridge,rotation,root)
 if job and tostring(root)~=matchRoot then matchRoot=tostring(root);local d=(bridge.feet or bridge.from)-(root or actor.position);local visible=actor.position+d;print('FM_MATCH',core.getSimulationTime(),visible.x,visible.y,visible.z,bridge.from.x,bridge.from.y,bridge.from.z)end
 return ok
end
owner.eventHandlers.FMPlayerJob=function(d)
 job=d;types.Actor.setEquipment(self,{})
 for _,key in ipairs({'Controls','Jumping','Fighting','Magic','ViewMode','Looking'})do types.Player.setControlSwitch(self,types.Player.CONTROL_SWITCH[key],true)end
 I.UI.addMode(I.UI.MODE.Rest,{target=d.ref})
end
local frame=owner.engineHandlers.onFrame
local started=false
owner.engineHandlers.onFrame=function(dt)
 if job and not started and I.UI.getMode()==I.UI.MODE.Rest then started=true;owner.eventHandlers.UiModeChanged({newMode=I.UI.MODE.Rest,arg=job.ref})end
 frame(dt);if not job then return end;elapsed=elapsed+dt
 local s=owner.engineHandlers.onSave();local phase=s and s.phase or 'idle'
 local group=anim.getActiveGroup(self,anim.BONE_GROUP.LowerBody)or '-';local t=group~='-'and anim.getCurrentTime(self,group)or -1;local p=self.position
 if core.getSimulationTime()-lastFrame>.3 or phase~=last then if core.getSimulationTime()-lastFrame>.3 or phase~=last then if core.getSimulationTime()-lastFrame>.3 or phase~=last then print('FM_FRAME',1,core.getSimulationTime(),dt,phase,group,t,p.x,p.y,p.z,self.rotation:getYaw());lastFrame=core.getSimulationTime()end;lastFrame=core.getSimulationTime()end;lastFrame=core.getSimulationTime()end
 if phase~=last then print('FM_PHASE',phase);last=phase end
 if phase=='resting'then stable=stable+dt;if stable>2.2 then owner.engineHandlers.onInputAction(require('openmw.input').ACTION.MoveForward)end end
 if phase=='idle'and stable>2 or elapsed>45 then core.sendGlobalEvent('FMotionDone',{status=phase=='idle'and'PASS'or'FAIL'});job=nil end
end
local teleported=owner.engineHandlers.onTeleported
owner.engineHandlers.onTeleported=function()print('FM_TELEPORTED',core.getSimulationTime(),tostring(self.position));teleported()end
return owner
