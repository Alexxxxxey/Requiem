-- Opt-in audit; uses the unchanged gameplay chair controller and both native rigs.
local self=require('openmw.self')
local core=require('openmw.core')
local util=require('openmw.util')
local I=require('openmw.interfaces')
local types=require('openmw.types')
local nearby=require('openmw.nearby')
local motion=require('scripts.Requiem.chair_motion')
local landing=require('scripts.Requiem.teleport_safety')
local saved={};local live=nil;local timer=0;local phase=nil
local function liveResult(status)
 core.sendGlobalEvent("SeatLiveResult",{serial=live.serial,probe=live.probe,status=status,detail=tostring(self.position)})
 live=nil;phase=nil
end
local job=nil;local seed=0;local settle=nil;local fits=0;local detail={}
local offsets={{180,0,75},{-180,0,75},{0,180,75},{0,-180,75}}
local function move()
 seed=seed+1
 if seed>4 then core.sendGlobalEvent('SeatAuditResult',{serial=job.serial,probe=job.probe,fits=fits,detail=table.concat(detail,';')});job=nil;return end
 core.sendGlobalEvent('SeatAuditMove',{serial=job.serial,probe=job.probe,pos=job.chair.position+job.chair.rotation*util.vector3(unpack(offsets[seed]))})
end
return {engineHandlers={onUpdate=function(dt)
 if live then
  timer=timer+dt
  if phase=='settle' and timer>.4 then
   I.AI.removePackages();self:enableAI(true)
   self:sendEvent('RequiemUseChair',{chair=live.chair});phase='enter';timer=0
  elseif phase=='enter' and I.RequiemChair.isSeated() then
   print('SEAT_LIVE_SEATED',live.serial,live.probe,tostring(self.position))
   phase='hold';timer=0
  elseif phase=='hold' and timer>4 then
   self:sendEvent('RequiemLeaveChair',{});phase='leave';timer=0
  elseif phase=='leave' and not I.RequiemChair.isUsingChair() then phase='standing';timer=0
  elseif phase=='standing' and timer>.25 then
   local row=motion.profile(live.chair)
   local floor=row and (live.chair.position+live.chair.rotation*util.vector3(0,0,row[3]*live.chair.scale)).z
   if floor and types.Actor.isOnGround(self) and math.abs(self.position.z-floor)<=4 then liveResult('PASS')
   elseif timer>3 then liveResult('FAIL standing support')end
  elseif timer>22 then self:sendEvent('RequiemLeaveChair',{});liveResult('FAIL '..phase)end
  return
 end
 if not job then return end
 self:enableAI(false);self.controls.movement=0;self.controls.sideMovement=0
 if not settle then return end
 settle=settle+1;if settle<6 then return end;settle=nil
 local row=motion.profile(job.chair)
 local fit=row and motion.fit(job.chair,self,row,nearby,nil,function(f)return motion.canEnter(self,f,landing)end)
 if fit then saved[job.serial]=saved[job.serial] or fit;fits=fits+1;detail[#detail+1]=seed..':'..tostring(fit.entry)..':'..fit.yaw..':'..(fit.side or 0)end
 move()
end},eventHandlers={SeatLive=function(d)
 live=d;phase='settle';timer=0;self:enableAI(false)
 local fit=saved[d.serial]
 if not fit then liveResult('BLOCKED');return end
 core.sendGlobalEvent('SeatAuditMove',{serial=d.serial,probe=d.probe,pos=fit.aisle or fit.entry,ground=true})
end,SeatAudit=function(d)job=d;seed=0;fits=0;detail={};move()end,SeatAuditMoved=function(d)if job and job.serial==d.serial then settle=0 end end}}
