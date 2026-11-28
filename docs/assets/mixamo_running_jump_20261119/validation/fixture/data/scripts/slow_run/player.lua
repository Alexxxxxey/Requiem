local self=require('openmw.self')
local types=require('openmw.types')
local camera=require('openmw.camera')
local anim=require('openmw.animation')
local core=require('openmw.core')
local I=require('openmw.interfaces')
local emit=print
local owner=require('scripts.Requiem.movement')
local update=owner.engineHandlers.onUpdate
local frame=owner.engineHandlers.onFrame
local elapsed,started,ready=0,false,false
local function axes()
 if not started then return end
 -- Run, Sprint, camera changes during Sprint jump, then negative controls.
 self.controls.movement=elapsed>=2 and elapsed<17 and 1 or elapsed>=21 and elapsed<23 and 1 or 0
 self.controls.sideMovement=elapsed>=24 and elapsed<26 and 1 or 0
 self.controls.run=not(elapsed>=21 and elapsed<23)
 self.controls.sneak=false
 local jump=false
 for _,t in ipairs({4,8,12,15,19,22,25})do if elapsed>=t and elapsed<t+.07 then jump=true end end
 self.controls.jump=jump
 types.Actor.setStance(self,types.Actor.STANCE.Nothing)
end
owner.eventHandlers.SlowRunStart=function()
 started=true;elapsed=0
 types.Actor.setEquipment(self,{})
 for id in pairs(types.Actor.stats.attributes)do local s=types.Actor.stats.attributes[id](self);s.base=30;s.damage=0;s.modifier=0 end
 for id in pairs(types.NPC.stats.skills)do local s=types.NPC.stats.skills[id](self);s.base=0;s.damage=0;s.modifier=0 end
 local f=types.Actor.stats.dynamic.fatigue(self);f.base=1000;f.current=1000
 I.SkillProgression.addSkillUsedHandler(function(skill,params)
  if skill=='acrobatics' then emit('JUMP_WITNESS',elapsed,params.useType,self.position.z) end
 end)
 I.AnimationController.addPlayBlendedAnimationHandler(function(g,o)
  if elapsed<17 then emit('JUMP_PLAY',elapsed,g,o.startKey,o.stopKey,o.priority,o.skip)end
 end)
 emit('JUMP_PLAYER_READY')
end
owner.engineHandlers.onFrame=function(dt)
 if frame then frame(dt)end
 axes()
 if started then
  local first=(elapsed>=12.10 and elapsed<12.22)or(elapsed>=15.10 and elapsed<15.65)
  camera.setMode(first and camera.MODE.FirstPerson or camera.MODE.ThirdPerson,true)
  camera.showCrosshair(false)
 end
end
owner.engineHandlers.onUpdate=function(dt)
 if not started or core.isWorldPaused()then return end
 elapsed=elapsed+dt;axes();update(dt)
 if elapsed<27 then
  local b=owner.interface.getBreakdown()
  emit(string.format('JUMP_SAMPLE %.6f %.6f %.6f %.6f %s %s %s %s %.6f %.6f %.6f %s',elapsed,
   self.position.z,types.Actor.getRunSpeed(self),types.Actor.getCurrentSpeed(self),tostring(types.Actor.isOnGround(self)),
   tostring(b.sprintActive),tostring(b.runningJumpAnimationPhase),tostring(camera.getMode()),
   anim.getCurrentTime(self,'requiemjumpforward')or-1,anim.getCurrentTime(self,'runforward')or-1,
   anim.getCurrentTime(self,'requiemsprintforward')or-1,anim.getActiveGroup(self,anim.BONE_GROUP.LowerBody)or'<none>'))
 elseif not ready then ready=true;emit('JUMP_COMPLETE')end
end
return owner
