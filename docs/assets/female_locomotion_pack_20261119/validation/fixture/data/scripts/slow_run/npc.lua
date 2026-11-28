local self=require('openmw.self');local types=require('openmw.types');local anim=require('openmw.animation');local core=require('openmw.core')
if not self.recordId:find('rq_.*_loco_probe')then return {}end
local elapsed,started=0,false
return {eventHandlers={FemaleProbeStart=function()started=true;types.Actor.setEquipment(self,{});print('NPC_SEX_PROBE',self.recordId,types.NPC.record(self).isMale,anim.hasGroup(self,'requiemfemalejump'))end},engineHandlers={onUpdate=function(dt)
 if not started or core.isWorldPaused()then return end;elapsed=elapsed+dt
 self.controls.movement=elapsed>=3 and elapsed<8 and .4 or elapsed>=9 and elapsed<14 and 1 or 0
 self.controls.sideMovement=0;self.controls.run=elapsed>=9 and elapsed<14
 types.Actor.setStance(self,types.Actor.STANCE.Nothing)
 if elapsed<16 then local g=anim.getActiveGroup(self,anim.BONE_GROUP.LowerBody)or'<none>';print('NPC_LOCO_SAMPLE',self.recordId,elapsed,g,anim.getCurrentTime(self,g),anim.hasGroup(self,'requiemfemalejump'),anim.getTextKeyTime(self,'runforward: loop stop'),anim.getTextKeyTime(self,'idle: loop stop'))end
end}}
