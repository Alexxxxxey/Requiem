local self=require('openmw.self')
local types=require('openmw.types')
local camera=require('openmw.camera')
local anim=require('openmw.animation')
local core=require('openmw.core')
local I=require('openmw.interfaces')
local emit=print
local diveTarget=require('scripts.Requiem.water_dive_target')
local predict=diveTarget.predict
local targetCalls=0
diveTarget.predict=function(...)
 local result,reason=predict(...)
 local actor,v,z=...
 targetCalls=targetCalls+1
 emit('DIVE_TARGET',result and 'YES' or reason,v.x,v.y,v.z,z,actor.position.z,anim.hasGroup(self,'requiemdive'))
 return result,reason
end
local owner=require('scripts.Requiem.movement')
local update,frame=owner.engineHandlers.onUpdate,owner.engineHandlers.onFrame
local started,elapsed,total,lastLog=false,0,0,0
local case,index,jumpAt,registered
local function axes()
 if not started then return end
 self.controls.movement=elapsed>.4 and 1 or 0;self.controls.sideMovement=0
 self.controls.run=true;self.controls.sneak=false
 if not jumpAt and elapsed>1.3 and self.position.y>80 and types.Actor.isOnGround(self)then jumpAt=elapsed end
 self.controls.jump=case~='fall'and jumpAt and elapsed-jumpAt<.07 or false
 types.Actor.setStance(self,types.Actor.STANCE.Nothing)
 I.RequiemSprintInput.setProbeSprint(false)
end
owner.eventHandlers.DiveCase=function(data)
 started=true;elapsed=0;lastLog=0;case,index=data.name,data.index;jumpAt=nil
 types.Actor.setEquipment(self,{})
 for id in pairs(types.Actor.stats.attributes)do local s=types.Actor.stats.attributes[id](self);s.base=30;s.damage=0;s.modifier=0 end
 for id in pairs(types.NPC.stats.skills)do local s=types.NPC.stats.skills[id](self);s.base=0;s.damage=0;s.modifier=0 end
 for _,id in ipairs({'fatigue','health','magicka'})do local s=types.Actor.stats.dynamic[id](self);s.base=1000;s.current=1000 end
 if not registered then
  registered=true
  I.SkillProgression.addSkillUsedHandler(function(skill,p)
   if skill=='acrobatics'then emit('DIVE_WITNESS',case,elapsed,p.useType,self.position.z)end
  end)
  I.AnimationController.addPlayBlendedAnimationHandler(function(g,o)
   if g=='requiemdive'or g:match('^jump')or g:match('^swim')then
    emit('DIVE_PLAY',case,elapsed,g,o.startKey,o.stopKey,o.priority,o.skip)
   end
  end)
 end
 targetCalls=0;emit('DIVE_READY',case,types.NPC.record(self).isMale,self.cell.hasWater,self.cell.waterLevel)
end
owner.engineHandlers.onFrame=function(dt)
 axes();if frame then frame(dt)end
 if not started then return end
 local first=case=='camera'and(not jumpAt or elapsed-jumpAt<.35)
 if first then camera.setMode(camera.MODE.FirstPerson,true)
 else
  camera.setMode(camera.MODE.Static,true)
  camera.setStaticPosition(self.position+require('openmw.util').vector3(250,-250,120))
  camera.setYaw(-.785);camera.setPitch(0)
 end
end
owner.engineHandlers.onUpdate=function(dt)
 if not started or core.isWorldPaused()then return end
 elapsed=elapsed+dt;total=total+dt;axes();update(dt)
 if elapsed-lastLog>.025 then
  lastLog=elapsed
  local b=owner.interface.getBreakdown();local p=self.position
  emit(string.format('DIVE_SAMPLE %s %.6f %.6f %.6f %s %s %s %s %.6f %s',case,elapsed,p.y,p.z,
   tostring(types.Actor.isOnGround(self)),tostring(types.Actor.isSwimming(self)),
   tostring(b.runningJumpAnimationGroup),tostring(b.runningJumpAnimationPhase),
   anim.getCurrentTime(self,'requiemdive')or-1,anim.getActiveGroup(self,anim.BONE_GROUP.LowerBody)or'nil'))
 end
 if index==5 and elapsed>5.8 then emit('DIVE_COMPLETE');core.quit()end
end
return owner
