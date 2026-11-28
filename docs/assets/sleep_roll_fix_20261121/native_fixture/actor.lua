local self=require('openmw.self')
local core=require('openmw.core')
local util=require('openmw.util')
local types=require('openmw.types')
local nearby=require('openmw.nearby')
local anim=require('openmw.animation')
local I=require('openmw.interfaces')
local bed=require('scripts.Requiem.bed_motion')
local chair=require('scripts.Requiem.chair_motion')
local landing=require('scripts.Requiem.teleport_safety')
local cfg=require('scripts.Requiem.balance_config').nightRest
local job,stage,current,group,root,rotation,poses
local lastSample=-1
return {eventHandlers={FReviewJob=function(d)job=d;stage='fit'end,FReviewMoved=function()stage='play'end},engineHandlers={onUpdate=function()
 self:enableAI(false);self.controls.movement=0;self.controls.sideMovement=0
 if not job or not anim.hasAnimation(self)then return end
 if not poses then
  local race=types.NPC.record(self).race
  poses=require((race=='argonian' or race=='khajiit') and 'scripts.furniture_audit.xbase_animkna' or 'scripts.furniture_audit.xbase_anim')
 end
 if stage=='fit' then
  if job.stripEquipment and not job.equipmentReady then
   types.Actor.setEquipment(self,{});job.equipmentFrames=0;stage='equipment';return
  end
  if current then anim.cancel(self,current);current=nil end
  local fit,north
  if job.witness and job.pose==1 and job.rig==job.witness.rig then
   local w=job.witness;root=util.vector3(unpack(w.root));rotation=util.transform.rotateZ(w.yaw);group=w.group
  elseif job.kind=='bed' then
   local p=bed.profile(job.ref);if not p then print('FREVIEW_UNSUPPORTED',job.serial);stage=nil;return end
   if job.poseOnly then
    north=job.north or false;fit=bed.fit(job.ref,north,self,nearby,0,nil,job.berth or 1)
   else
   for _,side in ipairs({false,true})do
    for _,along in ipairs(cfg.walkAisleOffsets)do
     local f=bed.fit(job.ref,side,self,nearby,along,nil,job.berth or 1)
     if bed.clearEdge(job.ref,side,self,f,nearby,false)then fit,north=f,side;break end
    end
    if fit then break end
   end
   end
   north=north or false;fit=fit or bed.fit(job.ref,north,self,nearby,0,nil,1)
   -- Pose-only check: route/family selection is outside this fixture.
   fit.kind='bed'
   root,rotation=bed.anchor(job.ref,north,fit),bed.rotation(job.ref,north)
   group=bed.group(north,job.ref,self,fit,job.variant)
  else
   fit=chair.fit(job.ref,self,chair.profile(job.ref),nearby,nil,function(f)return chair.canEnter(self,f,landing)end)
   if not fit then print('FREVIEW_BLOCKED',job.serial);stage=nil;return end
   root,rotation=fit.anchor,util.transform.rotateZ(fit.yaw);group=chair.group(fit,root.z)
  end
  if job.reverse then
   local origin=job.kind=='bed' and bed.surface(job.ref,north,fit) or job.ref.position
   root=origin+util.transform.rotateZ(math.pi)*(root-origin)
   rotation=rotation*util.transform.rotateZ(math.pi)
  end
  local target=job.witness and job.pose==1 and job.rig==job.witness.rig and root+util.vector3(0,0,30)or job.kind=='bed' and bed.surface(job.ref,north,fit)or fit.anchor
  stage='moving';core.sendGlobalEvent('FReviewMove',{rig=job.rig,position=root,rotation=rotation,target=target})
 elseif stage=='equipment' then
  job.equipmentFrames=job.equipmentFrames+1
  if job.equipmentFrames>=3 then job.equipmentReady=true;stage='fit' end
 elseif stage=='play' then
  assert(group=='requiembedsouthlowpillow' or group=='requiembednorthlowpillow',group)
  local data=poses[group];if not data then print('FREVIEW_MISSING',group);stage=nil;return end
  local progress=0
  if job.witness and job.pose==1 and job.rig==job.witness.rig then progress=job.witness.progress end
  local resting=job.restLoop and job.pose==1
  I.AnimationController.playBlendedAnimation(group,{startKey=resting and 'loop start'or 'start',stopKey=resting and 'loop stop'or 'stop',
   startPoint=resting and 0 or progress,speed=1,loops=resting and 100000 or 0,forceLoop=resting,
   autoDisable=false,priority=anim.PRIORITY.Scripted})
  current=group;stage='ready';lastSample=-1
 elseif stage=='ready' then
  if anim.getActiveGroup(self,anim.BONE_GROUP.LowerBody)==group then
   print('FREVIEW_READY',job.serial,group,anim.getCompletion(self,group),(self.position-root):length(),util.normalizeAngle(self.rotation:getYaw()-rotation:getYaw()))
   stage='cycle'
  end
 elseif stage=='cycle' then
  local a=anim.getTextKeyTime(self,group..': start');local b=anim.getTextKeyTime(self,group..': stop')
  local t=anim.getCurrentTime(self,group)-a
  if t-lastSample>.05 then
   lastSample=t;print('ROLL_FRAME',job.serial,group,t,(self.position-root):length())
  end
  if t>=b-a-.03 then
   core.sendGlobalEvent('RollDone',{group=group,drift=(self.position-root):length(),yaw=util.normalizeAngle(self.rotation:getYaw()-rotation:getYaw())});stage=nil
  end
 end
end}}
