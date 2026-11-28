local self=require('openmw.self')
local types=require('openmw.types')
local camera=require('openmw.camera')
local util=require('openmw.util')
local anim=require('openmw.animation')
local core=require('openmw.core')
local emit=print
local owner=require('scripts.Requiem.movement')
local update=owner.engineHandlers.onUpdate
local frame=owner.engineHandlers.onFrame
local oldactive=owner.engineHandlers.onActive
local elapsed,started,poll,ready=0,false,0,false
local restored=false
local function axes()
 if not started then return end
 local moving=elapsed>=2 and elapsed<14
 self.controls.movement=moving and 1 or 0;self.controls.sideMovement=0
 self.controls.run=true;self.controls.sneak=false
 types.Actor.setStance(self,types.Actor.STANCE.Nothing)
end
owner.eventHandlers.SlowRunStart=function()
 started=true;elapsed=0
 types.Actor.setEquipment(self,{})
 for id in pairs(types.Actor.stats.attributes) do
  local stat=types.Actor.stats.attributes[id](self);stat.base=30;stat.damage=0;stat.modifier=0
 end
 for id in pairs(types.NPC.stats.skills) do
  local stat=types.NPC.stats.skills[id](self);stat.base=0;stat.damage=0;stat.modifier=0
 end
 local f=types.Actor.stats.dynamic.fatigue(self);f.base=1000;f.current=1000
 emit('FAST_RUN_PLAYER_READY')
end
owner.engineHandlers.onFrame=function(dt)
 if frame then frame(dt)end
 axes()
 if started then
  local p=self.position
  camera.setMode(camera.MODE.Static,true);camera.showCrosshair(false)
  camera.setStaticPosition(p+util.vector3(400,0,85));camera.setYaw(-math.pi/2);camera.setPitch(0)
 end
end
owner.engineHandlers.onUpdate=function(dt)
 if not started or core.isWorldPaused()then return end
 elapsed=elapsed+dt;axes()
 local f=types.Actor.stats.dynamic.fatigue(self)
 if elapsed>=10 and elapsed<12 then f.current=.1001
 elseif elapsed<6 or elapsed>=8 then f.current=0
 elseif not restored then f.current=1000;restored=true end
 update(dt)
 if elapsed<1 then return end
 if elapsed<15 then
  local b=owner.interface.getBreakdown()
  emit(string.format('EMPTY_SAMPLE %.6f %.6f %.6f %.6f %.6f %s %s %.6f %.6f %.6f %.6f',elapsed,
   types.Actor.getRunSpeed(self),types.Actor.getCurrentSpeed(self),
   anim.getCurrentTime(self,'requiemsprintforward') or -1,anim.getCurrentTime(self,'runforward') or -1,
   tostring(b.sprintActive),tostring(b.sprintAnimationActive),
   b.runAccelerationProgress or -1,b.sprintAccelerationProgress or -1,self.position.y,f.current))
 elseif not ready then ready=true;emit('FAST_RUN_COMPLETE',anim.isPlaying(self,'requiemsprintforward'),anim.isPlaying(self,'runforward'),anim.isPlaying(self,'idle'))end
end
return owner
