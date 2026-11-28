local self=require('openmw.self')
local types=require('openmw.types')
local I=require('openmw.interfaces')
local anim=require('openmw.animation')
local core=require('openmw.core')
local job,elapsed,reported,previous,origin
return {eventHandlers={BodyStudyPose=function(d)
 job=d;elapsed=0;reported=false;origin=self.position
 if d.group=='spellcast_self' then
  d.group='spellcast';d.startKey='self start';d.stopKey='self stop'
 end
 self:enableAI(false);I.AI.removePackages();types.Actor.setEquipment(self,{})
 types.Actor.setStance(self,types.Actor.STANCE.Nothing)
 self.controls.movement=0;self.controls.sideMovement=0
 if previous then anim.cancel(self,previous)end
 if d.group:find('native_') then
  self.controls.movement=d.group=='native_stop'and 0 or 1;self.controls.run=d.group=='native_run';return
 end
 if not anim.hasGroup(self,d.group)then print('BODY_STUDY_MISSING',self.recordId,d.group);return end
 I.AnimationController.playBlendedAnimation(d.group,{priority=anim.PRIORITY.Scripted,blendMask=anim.BLEND_MASK.All,
  speed=d.speed,startPoint=d.point,startKey=d.startKey or 'start',stopKey=d.stopKey or 'stop',autoDisable=false,loops=d.speed>0 and 1000 or 0})
 previous=d.group
end},engineHandlers={onUpdate=function(dt)
 if not job then return end
 elapsed=elapsed+dt
 if job.group:find('native_')then
  local seconds=job.point>0 and job.point or 2
  self.controls.run=job.group=='native_run'
  self.controls.movement=elapsed<=seconds and job.group~='native_stop'and 1 or 0
  if elapsed>seconds and not reported then
   reported=true;print('KIMODO_NATIVE_DISTANCE',self.recordId,job.group,elapsed,(self.position-origin):length(),anim.isPlaying(self,'runforward'),anim.isPlaying(self,'walkforward'))
  end
  if elapsed>seconds+.6 and not job.stopped then
   job.stopped=true;print('KIMODO_NATIVE_STOP',self.recordId,anim.isPlaying(self,'runforward'),anim.isPlaying(self,'idle'),tostring(self.position))
  end
  return
 end
 if job.speed>0 and elapsed>2 then
  local point=anim.getCompletion(self,job.group)or 0
  -- Replaying an already active loop does not reliably replace its speed.
  -- Cancel the live root-motion track before installing the held pose.
  anim.cancel(self,job.group)
  I.AnimationController.playBlendedAnimation(job.group,{priority=anim.PRIORITY.Scripted,blendMask=anim.BLEND_MASK.All,
   speed=0,startPoint=point,startKey=job.startKey or 'start',stopKey=job.stopKey or 'stop',autoDisable=false,loops=0})
  print('BODY_STUDY_LIVE_END',self.recordId,job.group,point,tostring(self.position))
  job.speed=0;core.sendGlobalEvent('BodyStudyRecenter',{actor=self})
  job.checkFrozen=true
 end
 if job.checkFrozen and elapsed>2.6 then
  job.checkFrozen=false
  print('BODY_STUDY_FROZEN_POSITION',self.recordId,job.group,tostring(self.position))
 end
 if elapsed>.6 and not reported then
  reported=true
  print('BODY_STUDY_POSE',self.recordId,job.group,job.point,job.speed,anim.isPlaying(self,job.group),tostring(self.position))
 end
end}}
