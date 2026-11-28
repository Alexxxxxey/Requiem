-- Opt-in isolated native review; never register in gameplay.
local self=require('openmw.self')
local core=require('openmw.core')
local types=require('openmw.types')
local I=require('openmw.interfaces')
local anim=require('openmw.animation')
local reviewStrideSpeed=nil -- opt-in actor-local QA override; never enable in gameplay
if reviewStrideSpeed then require('scripts.Requiem.balance_config').furnitureStep.finalStepSpeed=reviewStrideSpeed end
local chair=require('scripts.Requiem.chair_actor')
local bed=require('scripts.Requiem.night_rest_actor')
local job,elapsed,stable,requested,lastPhase,started,leaving
local inspect=false;local checkpoint=0;local checkpoints={}

local function snapshot()
 if job.kind=='bed' then return bed.save() end
 local d=chair.engineHandlers.onSave();return d and d.scene or {}
end
local handlers={}
for k,v in pairs(chair.eventHandlers)do handlers[k]=v end
handlers.RequiemBedWillPlace=bed.willPlace
handlers.RequiemBedRefused=bed.refused
handlers.FMotionInspect=function(d)inspect=d.enabled end
handlers.FMotionJob=function(d)
 types.Actor.setEquipment(self,{})
 job=d;require('scripts.Requiem.bed_motion').pickSleepVariant=function()return job.variant end;elapsed=0;stable=0;requested=false;lastPhase=nil;started=false;leaving=false
 self:enableAI(false);self.controls.movement=0;self.controls.sideMovement=0;I.AI.removePackages();types.Actor.setStance(self,types.Actor.STANCE.Nothing)
end
return {interfaceName=chair.interfaceName,interface=chair.interface,eventHandlers=handlers,engineHandlers={onUpdate=function(dt)
 -- The opt-in global fixture freezes at a near-zero world scale. Do not
 -- keep advancing the stride's float-clock catch-up while capturing a plant.
 if dt<.00001 then
  local s=job and snapshot()
  if s and s.bridge then require('scripts.Requiem.furniture_step').pauseBedStride(self,s.bridge)end
  return
 end
 chair.engineHandlers.onUpdate(dt)
 if not job then return end
 elapsed=elapsed+dt
 if not requested and elapsed>.4 then
  I.AI.removePackages();self:enableAI(true);requested=true
  if job.expected==false then
   local motion=require('scripts.Requiem.chair_motion');local row=motion.profile(job.ref)
   local fit=row and motion.seat(job.ref,self,row,require('openmw.nearby'))
   local status=not fit and 'PASS' or 'FAIL'
   print('FM_ADMISSION',job.id,status)
   core.sendGlobalEvent('FMotionDone',{id=job.id,status=status});job=nil;return
  end
  if job.kind=='bed' then print('FM_REQUEST',job.id,bed.request({bed=job.ref,north=job.north},false))
  else local motion=require('scripts.Requiem.chair_motion');local near=require('openmw.nearby');local landing=require('scripts.Requiem.teleport_safety');local probe={standing=function(a,g)local v,r=landing.standing(a,g);print('FM_LANDING',job.id,tostring(g),r);return v end,clearSegment=landing.clearSegment};local row=motion.profile(job.ref);local fit=row and motion.fit(job.ref,self,row,near,nil,function(f)return motion.canEnter(self,f,probe)end);local bare=row and motion.seat(job.ref,self,row,near);print('FM_BARE',job.id,bare and bare.side,bare and bare.dining);print('FM_FIT',job.id,fit and fit.side,fit and fit.dining,types.Actor.isOnGround(self),types.Actor.canMove(self));chair.eventHandlers.RequiemUseChair({chair=job.ref});print('FM_REQUEST',job.id,I.RequiemChair.isUsingChair())end
 end
 if job.kind=='bed' and requested then bed.update(dt,false)end
 if not requested then return end
 local s=snapshot();local phase=s.phase or 'idle'
 if phase~='idle' then started=true end
 if phase~=lastPhase then
  local cushion=s.fit and s.fit.kind=='cushion'
  print('FM_PHASE',job.id,elapsed,phase,tostring(self.position),s.group,s.sleepVariant);lastPhase=phase;checkpoint=0;checkpoints=(phase=='lying' or phase=='enter')and(job.kind=='bed'and{.4,1.1,1.8,2.5,3.1}or cushion and{1.15,1.95,2.55,3.65}or{.3,.8,1.4,1.75})or phase=='rise'and(cushion and{.45,1.5,2.45,3.,3.65,4.3}or{.3,.8,1.4})or{}
  if inspect and cushion and phase=='seated' then core.sendGlobalEvent('FMotionCheckpoint',{id=job.id,phase=phase});print('FM_HOLD',job.id,phase,0)end
  core.sendGlobalEvent('FMotionPhase',{id=job.id,phase=phase})
  if phase=='step' and s.bridge then print('FM_ALIGN',job.id,tostring(s.bridge.from),tostring(s.bridge.target),s.bridge.height,s.bridge.width)end
 end
 if inspect and checkpoints[checkpoint+1] and (s.elapsed or 0)>=checkpoints[checkpoint+1]then checkpoint=checkpoint+1;core.sendGlobalEvent('FMotionCheckpoint',{id=job.id,phase=phase,progress=checkpoint});print('FM_HOLD',job.id,phase,checkpoint)end
 if phase=='seated' or phase=='asleep' then
  stable=stable+dt
  if stable>7.2 and not leaving then
   leaving=true
   if job.kind=='bed' then bed.wake('requested')else chair.eventHandlers.RequiemLeaveChair({})end
  end
 end
 if started and phase=='idle' then stable=stable+dt else if phase~='seated' and phase~='asleep' then stable=0 end end
 if elapsed>(reviewStrideSpeed and 120 or 28) or (started and phase=='idle' and stable>1) then
  local status=(started and leaving and phase=='idle' and types.Actor.isOnGround(self))and 'PASS' or 'FAIL'
  print('FM_DONE',job.id,status,elapsed,tostring(self.position))
  core.sendGlobalEvent('FMotionDone',{id=job.id,status=status});job=nil
 end
end,onSave=function()return {chair=chair.engineHandlers.onSave(),bed=bed.save()}end,onLoad=function(d)
 chair.engineHandlers.onLoad(d and d.chair);bed.load(d and d.bed)
end}}
