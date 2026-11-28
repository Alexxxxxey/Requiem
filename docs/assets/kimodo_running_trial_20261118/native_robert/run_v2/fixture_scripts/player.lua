local self=require('openmw.self')
local types=require('openmw.types')
local I=require('openmw.interfaces')
local camera=require('openmw.camera')
local input=require('openmw.input')
local async=require('openmw.async')
local common=require('scripts.Requiem.guard_common')
local mode,elapsed,poll,lastPosition='idle',0,0,nil
local bound=false
return {eventHandlers={RunProbe=function(d)
 mode=d.mode;elapsed=0;poll=0;lastPosition=nil
 print('RUN_PROBE_BEGIN',mode,self.recordId,types.Player.isCharGenFinished(self))
end},engineHandlers={onFrame=function(dt)
 elapsed=elapsed+dt
 if not bound then bound=pcall(input.bindAction,common.sprintActionKey,async:callback(function()return mode=='sprint'and elapsed<1.5 end),{})end
 local moving=(mode=='run'and elapsed<2)or(mode=='sprint'and elapsed<2)
 self.controls.movement=moving and 1 or 0;self.controls.sideMovement=0
 self.controls.run=true;self.controls.sneak=false
 types.Actor.setStance(self,types.Actor.STANCE.Nothing)
 camera.setMode(camera.MODE.ThirdPerson,true)
end,onUpdate=function(dt)
 poll=poll+dt
 if poll<.05 then return end
 local p=self.position
 local speed=lastPosition and (p-lastPosition):length()/poll or 0
 if speed>1000 then speed=-1 end
 lastPosition=p;poll=0
 if elapsed>9 then return end
 local m=I.RequiemMovement
 local b=m and m.getBreakdown and m.getBreakdown()
 if b then print(string.format('RUN_PROBE_SAMPLE %s %.4f %.4f %.4f %s %.3f %.3f',mode,elapsed,b.runAccelerationProgress or -1,b.sprintAccelerationProgress or -1,tostring(b.sprintActive),types.Actor.getRunSpeed(self),speed))end
end}}
