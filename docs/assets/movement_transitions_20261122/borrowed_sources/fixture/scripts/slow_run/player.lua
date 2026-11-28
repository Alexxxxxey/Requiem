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
{name='slow_prep',endTime=0.9,stand=false,move=1,run=false},
{name='slow_right',endTime=1.1,stand=false,move=1,run=false,rate=15.708},
{name='slow_rightFinish',endTime=2.6,stand=false,move=1,run=false},
{name='slow_left',endTime=2.8,stand=false,move=1,run=false,rate=-15.708},
{name='slow_leftFinish',endTime=4.2,stand=false,move=1,run=false},
{name='slow_quarter',endTime=4.3,stand=false,move=1,run=false,rate=15.708},
{name='slow_quarterFinish',endTime=5.3,stand=false,move=1,run=false},
{name='slow_alternateStart',endTime=5.5,stand=false,move=1,run=false,rate=15.708},
{name='slow_alternate0',endTime=5.6,stand=false,move=1,run=false,rate=-15.708},
{name='slow_alternate1',endTime=5.7,stand=false,move=1,run=false,rate=15.708},
{name='slow_alternate2',endTime=5.8,stand=false,move=1,run=false,rate=-15.708},
{name='slow_alternate3',endTime=5.9,stand=false,move=1,run=false,rate=15.708},
{name='slow_alternate4',endTime=6.0,stand=false,move=1,run=false,rate=-15.708},
{name='slow_alternate5',endTime=6.1,stand=false,move=1,run=false,rate=15.708},
{name='slow_alternate6',endTime=6.2,stand=false,move=1,run=false,rate=-15.708},
{name='slow_alternate7',endTime=6.3,stand=false,move=1,run=false,rate=15.708},
{name='slow_alternate8',endTime=6.4,stand=false,move=1,run=false,rate=-15.708},
{name='slow_alternate9',endTime=6.5,stand=false,move=1,run=false,rate=15.708},
{name='slow_alternate10',endTime=6.6,stand=false,move=1,run=false,rate=-15.708},
{name='slow_alternate11',endTime=6.7,stand=false,move=1,run=false,rate=15.708},
{name='slow_alternate12',endTime=6.8,stand=false,move=1,run=false,rate=-15.708},
{name='slow_alternate13',endTime=6.9,stand=false,move=1,run=false,rate=15.708},
{name='slow_alternate14',endTime=7.0,stand=false,move=1,run=false,rate=-15.708},
{name='slow_alternate15',endTime=7.1,stand=false,move=1,run=false,rate=15.708},
{name='slow_recover',endTime=7.6,stand=false,move=1,run=false},
{name='slow_directionTurn',endTime=7.8,stand=false,move=1,run=false,rate=-15.708},
{name='slow_directionSide',endTime=8.3,stand=false,move=0,run=false,side=-1},
{name='slow_togglePrep',endTime=8.8,stand=false,move=1,run=false},
{name='slow_toggleTurn',endTime=9.0,stand=false,move=1,run=false,rate=15.708},
{name='slow_toggleGait',endTime=9.5,stand=false,move=1,run=true},
{name='slow_normalPrep',endTime=10.1,stand=false,move=1,run=false},
{name='slow_pauseTurn',endTime=10.3,stand=false,move=1,run=false,rate=-15.708},
{name='slow_pause',endTime=10.7,stand=false,move=1,run=false},
{name='slow_resume',endTime=11.4,stand=false,move=1,run=false},
{name='slow_rest',endTime=11.9,stand=false,move=0,run=false},
{name='fast_prep',endTime=12.8,stand=false,move=1,run=true},
{name='fast_right',endTime=13.0,stand=false,move=1,run=true,rate=15.708},
{name='fast_rightFinish',endTime=14.5,stand=false,move=1,run=true},
{name='fast_left',endTime=14.7,stand=false,move=1,run=true,rate=-15.708},
{name='fast_leftFinish',endTime=16.1,stand=false,move=1,run=true},
{name='fast_quarter',endTime=16.2,stand=false,move=1,run=true,rate=15.708},
{name='fast_quarterFinish',endTime=17.2,stand=false,move=1,run=true},
{name='fast_alternateStart',endTime=17.4,stand=false,move=1,run=true,rate=15.708},
{name='fast_alternate0',endTime=17.5,stand=false,move=1,run=true,rate=-15.708},
{name='fast_alternate1',endTime=17.6,stand=false,move=1,run=true,rate=15.708},
{name='fast_alternate2',endTime=17.7,stand=false,move=1,run=true,rate=-15.708},
{name='fast_alternate3',endTime=17.8,stand=false,move=1,run=true,rate=15.708},
{name='fast_alternate4',endTime=17.9,stand=false,move=1,run=true,rate=-15.708},
{name='fast_alternate5',endTime=18.0,stand=false,move=1,run=true,rate=15.708},
{name='fast_alternate6',endTime=18.1,stand=false,move=1,run=true,rate=-15.708},
{name='fast_alternate7',endTime=18.2,stand=false,move=1,run=true,rate=15.708},
{name='fast_alternate8',endTime=18.3,stand=false,move=1,run=true,rate=-15.708},
{name='fast_alternate9',endTime=18.4,stand=false,move=1,run=true,rate=15.708},
{name='fast_alternate10',endTime=18.5,stand=false,move=1,run=true,rate=-15.708},
{name='fast_alternate11',endTime=18.6,stand=false,move=1,run=true,rate=15.708},
{name='fast_alternate12',endTime=18.7,stand=false,move=1,run=true,rate=-15.708},
{name='fast_alternate13',endTime=18.8,stand=false,move=1,run=true,rate=15.708},
{name='fast_alternate14',endTime=18.9,stand=false,move=1,run=true,rate=-15.708},
{name='fast_alternate15',endTime=19.0,stand=false,move=1,run=true,rate=15.708},
{name='fast_recover',endTime=19.5,stand=false,move=1,run=true},
{name='fast_directionTurn',endTime=19.7,stand=false,move=1,run=true,rate=-15.708},
{name='fast_directionSide',endTime=20.2,stand=false,move=0,run=true,side=-1},
{name='fast_togglePrep',endTime=20.7,stand=false,move=1,run=true},
{name='fast_toggleTurn',endTime=20.9,stand=false,move=1,run=true,rate=15.708},
{name='fast_toggleGait',endTime=21.4,stand=false,move=1,run=false},
{name='fast_normalPrep',endTime=22.0,stand=false,move=1,run=true},
{name='fast_pauseTurn',endTime=22.2,stand=false,move=1,run=true,rate=-15.708},
{name='fast_pause',endTime=22.6,stand=false,move=1,run=true},
{name='fast_resume',endTime=23.3,stand=false,move=1,run=true},
{name='fast_rest',endTime=23.8,stand=false,move=0,run=true}}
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
 local offset=util.vector3(-220,110,85)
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
