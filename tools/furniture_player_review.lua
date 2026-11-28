-- Opt-in real PLAYER chair owner, with the same lifecycle as gameplay.
local print=print -- keep QA evidence independent of lazy Requiem debug-log gating
local self=require('openmw.self')
local core=require('openmw.core')
local types=require('openmw.types')
local chair=require('scripts.Requiem.chair_actor')
local observer=require('tools.furniture_motion_review_player')
local job,elapsed,stable,requested,leaving,previous
local events={}
for k,v in pairs(chair.eventHandlers)do events[k]=v end
for k,v in pairs(observer.eventHandlers)do events[k]=v end
events.FMotionInspect=function()end
events.FMotionJob=function(d)
 job=d;elapsed,stable,requested,leaving,previous=0,0,false,false,nil
 for _,key in pairs(types.Player.CONTROL_SWITCH)do types.Player.setControlSwitch(self,key,true)end
 types.Actor.setEquipment(self,{})
 types.Actor.setStance(self,types.Actor.STANCE.Nothing)
end
return {interfaceName=chair.interfaceName,interface=chair.interface,eventHandlers=events,engineHandlers={
 onFrame=function(dt)
  local before=chair.engineHandlers.onSave();local state=before and before.scene
  local stride=state and state.bridge and state.bridge.stride
  if stride and state.phase=='step'then
   local a=require('openmw.animation')
   print('FM_SPLICE',job and job.id,dt,a.getCurrentTime(self,stride.group),
    a.getTextKeyTime(self,stride.group..': e'..string.format('%03d',stride.ray)),
    a.getCompletion(self,stride.group),stride.point,stride.remaining,a.getSpeed(self,stride.group))
  end
  chair.engineHandlers.onFrame(dt)
  if job then
   elapsed=elapsed+dt
   if not requested and elapsed>.5 then requested=true;chair.eventHandlers.RequiemUseChair({chair=job.ref})end
   local saved=chair.engineHandlers.onSave();local s=saved and saved.scene
   local phase=s and s.phase or 'idle'
   if phase~=previous then
    print('FM_PHASE',job.id,elapsed,phase,tostring(self.position));previous=phase
    core.sendGlobalEvent('FMotionPhase',{id=job.id,phase=phase})
   end
   if phase=='seated'then
    stable=stable+dt
    if stable>.7 and not leaving then leaving=true;chair.eventHandlers.RequiemLeaveChair({})end
   elseif leaving and phase=='idle'then stable=stable+dt
   else stable=0 end
   if elapsed>30 or leaving and phase=='idle'and stable>1 then
    local status=leaving and phase=='idle'and types.Actor.isOnGround(self)and 'PASS'or 'FAIL'
    print('FM_DONE',job.id,status,elapsed,tostring(self.position))
    core.sendGlobalEvent('FMotionDone',{id=job.id,status=status});job=nil
   end
  end
  observer.engineHandlers.onFrame(dt)
 end,
 onInputAction=chair.engineHandlers.onInputAction,
 onTeleported=chair.engineHandlers.onTeleported,
 onKeyPress=function(e)chair.engineHandlers.onKeyPress(e);observer.engineHandlers.onKeyPress(e)end,
 onSave=chair.engineHandlers.onSave,onLoad=chair.engineHandlers.onLoad,onInactive=chair.engineHandlers.onInactive}}
