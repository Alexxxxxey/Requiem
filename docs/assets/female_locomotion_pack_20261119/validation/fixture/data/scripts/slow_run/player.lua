local self=require('openmw.self');local types=require('openmw.types');local camera=require('openmw.camera')
local anim=require('openmw.animation');local core=require('openmw.core');local emit=print
local owner=require('scripts.Requiem.movement');local update=owner.engineHandlers.onUpdate;local frame=owner.engineHandlers.onFrame
local elapsed,started,done=0,false,false
local function axes(dt)
 if not started then return end
 local t=elapsed;local forward= t>=2 and t<6 or t>=20 and t<27
 self.controls.movement=forward and 1 or 0
 self.controls.sideMovement=t>=6 and t<8 and -1 or t>=8 and t<10 and 1 or t>=10 and t<12 and -1 or t>=12 and t<14 and 1 or 0
 self.controls.run=t>=4 and t<6 or t>=10 and t<14 or t>=20 and t<27
 self.controls.sneak=false;self.controls.yawChange=t>=14 and t<16 and -.8*dt or t>=16 and t<18 and .8*dt or 0
 self.controls.jump=(t>=18.5 and t<18.57)or(t>=21 and t<21.07)or(t>=24 and t<24.07)
 types.Actor.setStance(self,types.Actor.STANCE.Nothing)
 local f=types.Actor.stats.dynamic.fatigue(self);f.current=1000
end
owner.eventHandlers.SlowRunStart=function()
 started=true;elapsed=0;types.Actor.setEquipment(self,{})
 for id in pairs(types.Actor.stats.attributes)do local s=types.Actor.stats.attributes[id](self);s.base=30;s.damage=0;s.modifier=0 end
 for id in pairs(types.NPC.stats.skills)do local s=types.NPC.stats.skills[id](self);s.base=0;s.damage=0;s.modifier=0 end
 local f=types.Actor.stats.dynamic.fatigue(self);f.base=1000;f.current=1000
 emit('FEMALE_PROBE_READY',types.NPC.record(self).isMale,anim.hasGroup(self,'requiemfemalejump'))
end
owner.engineHandlers.onFrame=function(dt)
 if frame then frame(dt)end;axes(dt)
 if started then camera.setMode(elapsed>=24.1 and elapsed<24.28 and camera.MODE.FirstPerson or camera.MODE.ThirdPerson,true);camera.showCrosshair(false)end
end
owner.engineHandlers.onUpdate=function(dt)
 if not started or core.isWorldPaused()then return end;elapsed=elapsed+dt;axes(dt);update(dt)
 if elapsed<29 then
  local g=anim.getActiveGroup(self,anim.BONE_GROUP.LowerBody)or'<none>'
  emit(string.format('FEMALE_SAMPLE %.6f %s %.6f %.6f %.6f %s %.6f %.6f %.6f %s',elapsed,g,anim.getCurrentTime(self,g)or-1,types.Actor.getCurrentSpeed(self),self.position.z,tostring(camera.getMode()),anim.getTextKeyTime(self,'runforward: loop stop')or-1,anim.getTextKeyTime(self,'idle: loop stop')or-1,anim.getCurrentTime(self,'requiemfemalejump')or-1,tostring(anim.hasGroup(self,'requiemfemalejump'))))
 elseif not done then done=true;emit('FEMALE_PROBE_COMPLETE')end
end
return owner
