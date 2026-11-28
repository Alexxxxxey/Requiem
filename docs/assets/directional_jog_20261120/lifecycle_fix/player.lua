local emit=print
local self=require('openmw.self')
local types=require('openmw.types')
local camera=require('openmw.camera')
local util=require('openmw.util')
local anim=require('openmw.animation')
local core=require('openmw.core')
local I=require('openmw.interfaces')
local owner=require('scripts.Requiem.movement')
local originalUpdate=owner.engineHandlers.onUpdate
local originalFrame=owner.engineHandlers.onFrame
local started,elapsed,manual,lastLabel,completed=false,0,nil,nil,false
local frameTime,lastFrameLog,playCount=0,0,0
I.AnimationController.addPlayBlendedAnimationHandler(function(name,options)
 if name:match('^requiemjog') or name=='requiemsprintforward' then
  playCount=playCount+1;emit('LIFE_PLAY',name,playCount,elapsed,options.speed)
 end
end)
local stages={
 {name='idle',f=0,s=0}, {name='run',f=1,s=0}, {name='back',f=-1,s=0,sprint=true},
 {name='forwardLeft',f=1,s=-1}, {name='forwardRight',f=1,s=1},
 {name='backLeft',f=-1,s=-1,sprint=true}, {name='backRight',f=-1,s=1,sprint=true},
 {name='fast',f=1,s=0,sprint=true}, {name='fastDiagonal',f=1,s=-1,sprint=true},
 {name='releaseDiagonal',f=1,s=-1}, {name='fpBack',f=-1,s=0,fp=true},
 {name='returnBack',f=-1,s=0,sprint=true}, {name='armedDiagonal',f=1,s=1,armed=true},
 {name='stop',f=0,s=0}}
local demos={stages[3],stages[4],stages[5],stages[6],stages[7],stages[8],stages[14]}
local function stage()return manual and demos[manual] or stages[math.min(#stages,1+math.floor(elapsed/2))] end
local function axes()
 if not started then return end
 local current=stage()
 self.controls.movement=current.f;self.controls.sideMovement=current.s
 self.controls.run=true;self.controls.sneak=false;self.controls.yawChange=0;self.controls.pitchChange=0
 types.Actor.setStance(self,current.armed and types.Actor.STANCE.Weapon or types.Actor.STANCE.Nothing)
 I.RequiemSprintInput.setProbeSprint(current.sprint==true)
end
owner.eventHandlers.SlowRunStart=function()
 started=true;elapsed=0
 types.Actor.setEquipment(self,{})
 for id in pairs(types.Actor.stats.attributes)do local s=types.Actor.stats.attributes[id](self);s.base=30;s.damage=0;s.modifier=0 end
 for id in pairs(types.NPC.stats.skills)do local s=types.NPC.stats.skills[id](self);s.base=0;s.damage=0;s.modifier=0 end
 local f=types.Actor.stats.dynamic.fatigue(self);f.base=1000;f.current=1000
 emit('DIRECTIONAL_READY',types.NPC.record(self).isMale)
end
owner.engineHandlers.onKeyPress=function(e)
 local n=tonumber(e.symbol)
 if n and n>=0 and n<=7 then manual=n>0 and n or nil;lastLabel=nil;emit('DIRECTIONAL_DEMO',n)end
end
owner.engineHandlers.onFrame=function(dt)
 axes()
 if originalFrame then originalFrame(dt)end
 if started then
  frameTime=frameTime+dt
  if frameTime-lastFrameLog>=.1 then
   lastFrameLog=frameTime
   local b=owner.interface.getBreakdown()
   emit('LIFE_FRAME',frameTime,stage().name,tostring(core.isWorldPaused()),tostring(b.directionalRunAnimationGroup),tostring(anim.getActiveGroup(self,anim.BONE_GROUP.LowerBody)),playCount)
  end
  local current=stage();local p=self.position
  if current.fp then camera.setMode(camera.MODE.FirstPerson,true)
  else camera.setMode(camera.MODE.Static,true);camera.setStaticPosition(p+util.vector3(160,-240,85));camera.setYaw(math.atan2(-160,240));camera.setPitch(0)end
 end
end
owner.engineHandlers.onUpdate=function(dt)
 if not started or core.isWorldPaused()then return end
 elapsed=elapsed+dt;axes();originalUpdate(dt)
 local current=stage();local b=owner.interface.getBreakdown();local p=self.position
 if lastLabel~=current.name then lastLabel=current.name;emit('DIRECTIONAL_STAGE',current.name,elapsed)end
 emit(string.format('DIR_SAMPLE %.6f %s %.6f %.6f %.6f %s %.6f %.6f %.6f %.6f',elapsed,current.name,
  types.Actor.getRunSpeed(self),types.Actor.getCurrentSpeed(self),dt,
  tostring(anim.getActiveGroup(self,anim.BONE_GROUP.LowerBody)),
  anim.getCurrentTime(self,b.directionalRunAnimationGroup or 'missing')or-1,p.x,p.y,p.z))
 emit('LIFE_STATE',elapsed,current.name,tostring(b.sprintActive),b.sprintInputSource,b.sprintAccelerationProgress,playCount)
 if elapsed>28 and not completed then completed=true;emit('DIRECTIONAL_COMPLETE')end
end
return owner
