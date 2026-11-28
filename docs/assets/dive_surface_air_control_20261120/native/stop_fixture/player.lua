local self=require('openmw.self')
local types=require('openmw.types')
local camera=require('openmw.camera')
local anim=require('openmw.animation')
local core=require('openmw.core')
local util=require('openmw.util')
local I=require('openmw.interfaces')
local emit=print
local owner=require('scripts.Requiem.movement')
local update,frame=owner.engineHandlers.onUpdate,owner.engineHandlers.onFrame
local started,elapsed,lastLog=false,0,0
local case,index,jumpAt,registered,waterAt
local function axes(dt)
 if not started then return end
 local standing=case=='standing'
 local forward=not standing and elapsed>.4 and 1 or 0
 local side=0
 if not jumpAt and ((standing and elapsed>1)or elapsed>1.3 and self.position.y>185)
  and types.Actor.isOnGround(self)then jumpAt=elapsed end
 if jumpAt and elapsed-jumpAt>.12 then
  if case=='reverse'then forward,side=-1,1
  elseif standing then forward,side=1,1 end
 end
 if types.Actor.isSwimming(self)then waterAt=waterAt or elapsed end
 if case=='idle'and jumpAt and elapsed-jumpAt>.2 then forward=0 end
 if case=='stop'and waterAt and elapsed-waterAt>.16 then forward=0 end
 if case=='turn'and waterAt and elapsed-waterAt>.16 then forward,side=0,1 end
 self.controls.movement,self.controls.sideMovement=forward,side
 self.controls.run=true;self.controls.sneak=false
 self.controls.jump=jumpAt and elapsed-jumpAt<.07 or false
 if dt then self.controls.yawChange=case=='reverse'and jumpAt and elapsed-jumpAt>.12 and dt*3 or 0 end
 types.Actor.setStance(self,types.Actor.STANCE.Nothing)
 I.RequiemSprintInput.setProbeSprint(false)
end
owner.eventHandlers.DiveCase=function(data)
 started=true;elapsed=0;lastLog=0;case,index=data.name,data.index;jumpAt,waterAt=nil,nil
 types.Actor.setEquipment(self,{})
 for id in pairs(types.Actor.stats.attributes)do local s=types.Actor.stats.attributes[id](self);s.base=30;s.damage=0;s.modifier=0 end
 for id in pairs(types.NPC.stats.skills)do local s=types.NPC.stats.skills[id](self);s.base=0;s.damage=0;s.modifier=0 end
 for _,id in ipairs({'fatigue','health','magicka'})do local s=types.Actor.stats.dynamic[id](self);s.base=1000;s.current=1000 end
 emit('STUDY_JUMP_SWITCH',case,types.Player.getControlSwitch(self,types.Player.CONTROL_SWITCH.Jumping))
 if not registered then
  registered=true
  I.SkillProgression.addSkillUsedHandler(function(skill,p)
   if skill=='acrobatics'then emit('STUDY_WITNESS',case,elapsed,p.useType,self.position.z)end
  end)
  I.AnimationController.addPlayBlendedAnimationHandler(function(g,o)
   if g:match('^requiemdive')or g:match('^swim')or g=='idleswim'then
    emit('STUDY_PLAY',case,elapsed,g,o.startKey,o.stopKey,o.startPoint,o.skip)
   end
  end)
 end
 emit('STUDY_READY',case,types.NPC.record(self).isMale,core.getGMST('fJumpMoveBase'),core.getGMST('fJumpMoveMult'))
end
owner.engineHandlers.onFrame=function(dt)
 axes();if frame then frame(dt)end
 if not started then return end
 if case=='camera'and(not jumpAt or elapsed-jumpAt<.35)then camera.setMode(camera.MODE.FirstPerson,true)
 else
  camera.setMode(camera.MODE.Static,true)
  camera.setStaticPosition(self.position+util.vector3(250,-250,120))
  camera.setYaw(-.785);camera.setPitch(0)
 end
end
owner.engineHandlers.onUpdate=function(dt)
 if not started or core.isWorldPaused()then return end
 elapsed=elapsed+dt;axes(dt);update(dt)
 if case=='standing'and elapsed>.9 and elapsed<1.2 then emit('STUDY_STANDING',elapsed,self.controls.jump,types.Actor.canMove(self),types.Actor.isOnGround(self))end
 if elapsed-lastLog>.015 then
  lastLog=elapsed
  local b=owner.interface.getBreakdown();local p=self.position
  local g=b.runningJumpAnimationGroup
  emit(string.format('STUDY_SAMPLE %s %.6f %.6f %.6f %.6f %s %s %s %s %.6f %s %.6f',case,elapsed,p.x,p.y,p.z,
   tostring(types.Actor.isOnGround(self)),tostring(types.Actor.isSwimming(self)),
   tostring(g),tostring(b.runningJumpAnimationPhase),g and anim.getCurrentTime(self,g)or-1,
   anim.getActiveGroup(self,anim.BONE_GROUP.LowerBody)or'nil',self.rotation:getYaw()))
 end
 if index==1 and elapsed>5.8 then emit('STUDY_COMPLETE');core.quit()end
end
return owner
