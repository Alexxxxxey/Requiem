-- Private texture comparison consumer of native FP animation groups only.
local self=require('openmw.self')
local types=require('openmw.types')
local anim=require('openmw.animation')
local I=require('openmw.interfaces')
local camera=require('openmw.camera')
local ui=require('openmw.ui')
local util=require('openmw.util')
local core=require('openmw.core')
local view,label,job,delay,reported
local previous
return {eventHandlers={BodyStudyView=function(d)
 view=d;delay=0;reported=false
 if label then label:destroy()end
 label=ui.create{layer='Windows',type=ui.TYPE.Text,props={position=util.vector2(15,12),size=util.vector2(1100,40),
 text='FP hand texture study | '..d.view..' | '..d.pose,textSize=16,textColor=util.color.rgb(1,1,1)}}
 if previous then anim.cancel(self,previous)end
 types.Actor.setEquipment(self,{})
 local spell=core.magic.spells.records['fire bite']
 types.Actor.spells(self):add(spell)
 types.Actor.setSelectedSpell(self,spell)
 types.Actor.setStance(self,types.Actor.STANCE.Spell)
 job=d
end},engineHandlers={onUpdate=function(dt)
 if not view then return end
 self.controls.movement=0;self.controls.sideMovement=0;self.controls.use=0
 delay=delay+dt
 if job and delay>.3 then
  local group=job.pose
  local point=job.point
  if not anim.hasGroup(self,group)then print('FP_HANDS_MISSING',group);job=nil;return end
  I.AnimationController.playBlendedAnimation(group,{priority=anim.PRIORITY.Scripted,
   blendMask=anim.BLEND_MASK.LeftArm+anim.BLEND_MASK.RightArm,speed=0,startKey='start',stopKey='stop',startPoint=point,autoDisable=false,loops=0})
  previous=group;job=nil
 end
 if not job and not reported and delay>1 then
  reported=true
  print('FP_HANDS_POSE',view.view,view.pose,view.point,anim.isPlaying(self,view.pose),
   tostring(types.NPC.record(self).race),tostring(types.NPC.record(self).isMale),camera.getMode())
 end
end,onFrame=function()
 if not view then return end
 camera.setMode(camera.MODE.FirstPerson,true);camera.showCrosshair(false)
 camera.setYaw(0);camera.setPitch(.08);camera.setRoll(0)
 camera.setExtraYaw(0);camera.setExtraPitch(0)
end}}
