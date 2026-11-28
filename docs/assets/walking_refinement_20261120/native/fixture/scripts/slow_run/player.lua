local emit=print
local self=require('openmw.self')
local types=require('openmw.types')
local camera=require('openmw.camera')
local util=require('openmw.util')
local anim=require('openmw.animation')
local core=require('openmw.core')
local I=require('openmw.interfaces')
local owner=require('scripts.Requiem.movement')
local update,frame=owner.engineHandlers.onUpdate,owner.engineHandlers.onFrame
local started,elapsed,lastLog,lastStage=false,0,0,nil
local stages={
 {name='idle',endTime=2}, {name='walk',endTime=5,move=1},
 {name='walkBack',endTime=8,move=-1}, {name='run',endTime=11,move=1,run=true},
 {name='walkAfterRun',endTime=14,move=1}, {name='backAfterForward',endTime=17,move=-1},
 {name='stop',endTime=19}, {name='fpBack',endTime=22,move=-1,fp=true},
 {name='tpBack',endTime=25,move=-1}, {name='finalIdle',endTime=27}}

local function stage()
 for _,s in ipairs(stages)do if elapsed<s.endTime then return s end end
 return stages[#stages]
end
local function axes()
 if not started then return end
 local s=stage()
 self.controls.movement=s.move or 0;self.controls.sideMovement=0
 self.controls.run=s.run==true;self.controls.sneak=false
 self.controls.yawChange=0;self.controls.pitchChange=0
 types.Actor.setStance(self,types.Actor.STANCE.Nothing)
 I.RequiemSprintInput.setProbeSprint(false)
end
owner.eventHandlers.SlowRunStart=function()
 started=true
 types.Actor.setEquipment(self,{})
 for id in pairs(types.Actor.stats.attributes)do local s=types.Actor.stats.attributes[id](self);s.base=30;s.damage=0;s.modifier=0 end
 for id in pairs(types.NPC.stats.skills)do local s=types.NPC.stats.skills[id](self);s.base=0;s.damage=0;s.modifier=0 end
 local f=types.Actor.stats.dynamic.fatigue(self);f.base=1000;f.current=1000
 emit('WALK_READY',types.NPC.record(self).isMale)
end
owner.engineHandlers.onFrame=function(dt)
 axes();if frame then frame(dt)end
 if not started then return end
 local s=stage();local p=self.position
 if s.fp then camera.setMode(camera.MODE.FirstPerson,true)
 else camera.setMode(camera.MODE.Static,true);camera.setStaticPosition(p+util.vector3(160,-240,85));camera.setYaw(math.atan2(-160,240));camera.setPitch(0)end
end
owner.engineHandlers.onUpdate=function(dt)
 if not started or core.isWorldPaused()then return end
 elapsed=elapsed+dt;axes();update(dt)
 local s=stage()
 if s.name~=lastStage then lastStage=s.name;emit('WALK_STAGE',s.name,elapsed)end
 if elapsed-lastLog>=.02 then
  lastLog=elapsed
  local p=self.position
  local group=s.move and s.move<0 and 'walkback' or 'walkforward'
  emit(string.format('WALK_SAMPLE %.6f %s %s %.6f %.6f %.6f %.6f %.6f %.6f %.6f %.6f',
   elapsed,s.name,tostring(anim.getActiveGroup(self,anim.BONE_GROUP.LowerBody)),
   types.Actor.getWalkSpeed(self),types.Actor.getCurrentSpeed(self),
   anim.getCurrentTime(self,group) or -1,anim.getTextKeyTime(self,group..': loop start') or -1,
   anim.getTextKeyTime(self,group..': loop stop') or -1,p.x,p.y,p.z))
 end
 if elapsed>=27 then emit('WALK_COMPLETE');core.quit()end
end
return owner
