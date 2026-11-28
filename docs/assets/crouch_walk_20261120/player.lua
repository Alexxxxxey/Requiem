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
 {name='stand',endTime=1,stand=true}, {name='idle',endTime=3},
 {name='forward',endTime=5,move=1}, {name='fast',endTime=7,move=1,run=true},
 {name='resumed',endTime=9,move=1}, {name='diagonal',endTime=11,move=1,side=1},
 {name='right',endTime=13,side=1}, {name='left',endTime=15,side=-1},
 {name='leftFast',endTime=17,side=-1,run=true}, {name='leftResumed',endTime=19,side=-1},
 {name='rightFast',endTime=21,side=1,run=true}, {name='fastDiagonal',endTime=23,move=1,side=1,run=true},
 {name='back',endTime=25,move=-1}, {name='backFast',endTime=27,move=-1,run=true},
 {name='backDiagonal',endTime=29,move=-1,side=-1,run=true},
 {name='idleRunHeld',endTime=31,run=true}, {name='first',endTime=33,move=1,fp=true,run=true},
 {name='third',endTime=35,move=1,run=true}, {name='drawWeapon',endTime=37,move=1,armed=true,run=true},
 {name='sheathe',endTime=39,move=1,run=true}, {name='finalIdle',endTime=41},
 {name='exit',endTime=43,stand=true}, {name='ordinaryWalk',endTime=50,stand=true,move=-1},
 {name='ordinaryRun',endTime=53,stand=true,move=1,run=true},
 {name='ordinaryBack',endTime=57,stand=true,move=-1,run=true}}

local function stage()
 for _,s in ipairs(stages)do if elapsed<s.endTime then return s end end
 return stages[#stages]
end
local function axes()
 if not started then return end
 local s=stage()
 self.controls.movement=s.move or 0;self.controls.sideMovement=s.side or 0
 self.controls.run=s.run==true;self.controls.sneak=not s.stand
 self.controls.yawChange=0;self.controls.pitchChange=0
 types.Actor.setStance(self,s.armed and types.Actor.STANCE.Weapon or types.Actor.STANCE.Nothing)
 I.RequiemSprintInput.setProbeSprint(false)
end
owner.eventHandlers.SlowRunStart=function()
 started=true
 I.AnimationController.addTextKeyHandler('soundgen',function(group,foot)
  local s=stage().name
  if s=='leftFast' or s=='rightFast' then
   local active=anim.getActiveGroup(self,anim.BONE_GROUP.LowerBody)
   if active then emit('SIDE_KEY',s,group,foot,anim.getCurrentTime(self,active)) end
  end
 end)
 I.AnimationController.addPlayBlendedAnimationHandler(function(group,options)
  if group=='requiemcrouchidle' then emit('CROUCH_IDLE_START',stage().name,elapsed) end
  if group:match('^requiemcrouch') then
   emit('CROUCH_PLAY',stage().name,elapsed,group,options.startPoint)
  end
 end)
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
  local g=anim.getActiveGroup(self,anim.BONE_GROUP.LowerBody)
  emit(string.format('CROUCH %.3f %s %s %.4f %.2f %.2f %.2f %.2f',elapsed,s.name,tostring(g),
     g and anim.getCurrentTime(self,g) or -1,p.x,p.y,p.z,types.Actor.getCurrentSpeed(self)))
 end
 if elapsed>=stages[#stages].endTime then emit('WALK_COMPLETE');core.quit()end
end
return owner
