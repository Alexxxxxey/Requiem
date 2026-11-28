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
{name='idle',endTime=1,stand=false,move=0,run=false,rate=0},
{name='slow',endTime=2.2,stand=false,move=1,run=false,rate=0},
{name='stopSlow',endTime=3,stand=false,move=0,run=false,rate=0},
{name='fast',endTime=4.2,stand=false,move=1,run=true,rate=0},
{name='stopFast',endTime=5,stand=false,move=0,run=true,rate=0},
{name='slowAgain',endTime=5.7,stand=false,move=1,run=false,rate=0},
{name='toggleFast',endTime=6.4,stand=false,move=1,run=true,rate=0},
{name='toggleSlow',endTime=7,stand=false,move=1,run=false,rate=0},
{name='idleRunHeld',endTime=7.7,stand=false,move=0,run=true,rate=0},
{name='fastPrep',endTime=8.5,stand=false,move=1,run=true,rate=0},
{name='quarterRight',endTime=8.6,stand=false,move=1,run=true,rate=15.708},
{name='quarterRightFinish',endTime=9.2,stand=false,move=1,run=true,rate=0},
{name='halfRight',endTime=9.4,stand=false,move=1,run=true,rate=15.708},
{name='halfRightFinish',endTime=10.6,stand=false,move=1,run=true,rate=0},
{name='quarterLeft',endTime=10.7,stand=false,move=1,run=true,rate=-15.708},
{name='quarterLeftFinish',endTime=11.3,stand=false,move=1,run=true,rate=0},
{name='halfLeft',endTime=11.5,stand=false,move=1,run=true,rate=-15.708},
{name='halfLeftFinish',endTime=12.7,stand=false,move=1,run=true,rate=0},
{name='fast_pause',endTime=13.1,stand=false,move=1,run=true,rate=0},
{name='fast_resume',endTime=13.8,stand=false,move=1,run=true,rate=0},
{name='fast_rest',endTime=14.4,stand=false,move=0,run=true,rate=0}}
local pauseFired,pauseTime,pauseReported=false,nil,false
local resetStage
local function stage()
 for _,s in ipairs(stages)do if elapsed<s.endTime then return s end end
 return stages[#stages]
end
local function axes(dt)
 if not started then return end
 local s=stage()
 self.controls.movement=s.move or 0;self.controls.sideMovement=s.side or 0
 self.controls.run=s.run==true;self.controls.sneak=not s.stand
 if dt then self.controls.yawChange=(s.rate or 0)*dt end;self.controls.pitchChange=0
 types.Actor.setStance(self,s.armed and types.Actor.STANCE.Weapon or types.Actor.STANCE.Nothing)
 I.RequiemSprintInput.setProbeSprint(s.sprint==true)
end
owner.eventHandlers.SlowRunStart=function()
 started=true
 I.AnimationController.addPlayBlendedAnimationHandler(function(group,options)
  if group=='requiemcrouchidle' then emit('CROUCH_IDLE_START',stage().name,elapsed) end
  if group:match('^walk') or group:match('^run') or group:match('^sneak') then emit('NATIVE_PLAY',stage().name,elapsed,group,options.speed,options.skip,self.controls.movement,self.controls.sideMovement)end
  if group:match('^requiem') then
   emit('CROUCH_PLAY',stage().name,elapsed,group,options.startKey,options.startPoint)
  end
 end)
 types.Actor.setEquipment(self,{[types.Actor.EQUIPMENT_SLOT.Shirt]='common_shirt_01',[types.Actor.EQUIPMENT_SLOT.Pants]='common_pants_01'})
 I.UI.setHudVisibility(false)
 for id in pairs(types.Actor.stats.attributes)do local s=types.Actor.stats.attributes[id](self);s.base=30;s.damage=0;s.modifier=0 end
 for id in pairs(types.NPC.stats.skills)do local s=types.NPC.stats.skills[id](self);s.base=0;s.damage=0;s.modifier=0 end
 local f=types.Actor.stats.dynamic.fatigue(self);f.base=1000;f.current=1000
 emit('WALK_READY',types.NPC.record(self).isMale)
end
owner.engineHandlers.onFrame=function(dt)
 axes();if frame then frame(dt)end
 if not started then return end
 local s=stage();local p=self.position
 local offset=util.vector3(-240,70,85)
 local delta=util.vector3(0,0,s.stand and 62 or 40)-offset
 if s.fp then camera.setMode(camera.MODE.FirstPerson,true)
 else camera.setMode(camera.MODE.Static,true);camera.setStaticPosition(p+offset)
 camera.setYaw(math.atan2(delta.x,delta.y));camera.setPitch(math.atan2(-delta.z,math.sqrt(delta.x^2+delta.y^2))) end
 if pauseTime then
  pauseTime=pauseTime+core.getRealFrameDuration()
  if pauseTime>.1 and not pauseReported then pauseReported=true;emit('TURN_MENU',core.isWorldPaused(),anim.getActiveGroup(self,anim.BONE_GROUP.LowerBody)) end
  if pauseTime>.35 then I.UI.removeMode(I.UI.MODE.Interface);pauseTime=nil end
 end

end
owner.engineHandlers.onUpdate=function(dt)
 if not started or core.isWorldPaused()then return end
 elapsed=elapsed+dt;axes(dt);update(dt)
 local s=stage()
 if s.name~=lastStage then lastStage=s.name;emit('WALK_STAGE',s.name,elapsed);local f=self.rotation*util.vector3(0,1,0);emit('NATIVE_YAW',s.name,self.rotation:getYaw(),f.x,f.y)end
 if s.name:match('_rest') and resetStage~=s.name then resetStage=s.name;core.sendGlobalEvent('SlowRunReset',{stage=s.name})end
 if s.sprint then emit('SPRINT_GATE',s.name,self.controls.run,owner.interface.isSprinting()) end
 if s.name:match('_pause$') and pauseFired~=s.name then pauseFired=s.name;pauseReported=false;pauseTime=0;I.UI.addMode(I.UI.MODE.Interface) end
 if elapsed-lastLog>=.02 then
  lastLog=elapsed
  local p=self.position
  local g=anim.getActiveGroup(self,anim.BONE_GROUP.LowerBody)
  emit(string.format('CROUCH %.3f %s %s %.4f %.2f %.2f %.2f %.2f %.3f %.3f %.4f',elapsed,s.name,tostring(g),
     g and anim.getCurrentTime(self,g) or -1,p.x,p.y,p.z,types.Actor.getCurrentSpeed(self),self.rotation:getYaw(),g and anim.getTextKeyTime(self,g..': start') or -1,g and anim.getSpeed(self,g) or -1))
 end
 if elapsed>=stages[#stages].endTime then emit('WALK_COMPLETE');core.quit()end
end
return owner
