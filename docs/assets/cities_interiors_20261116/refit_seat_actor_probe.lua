-- Opt-in audit; uses the unchanged gameplay chair controller and both native rigs.
local self=require('openmw.self')
local core=require('openmw.core')
local util=require('openmw.util')
local I=require('openmw.interfaces')
local types=require('openmw.types')
local nearby=require('openmw.nearby')
local bedMotion=require('scripts.Requiem.bed_motion')
local cfg=require('scripts.Requiem.balance_config').nightRest
local bedJob
local motion=require('scripts.Requiem.chair_motion')
local landing=require('scripts.Requiem.teleport_safety')
local saved={};local starts={};local live=nil;local timer=0;local phase=nil
local function liveResult(status)
 core.sendGlobalEvent("SeatLiveResult",{serial=live.serial,probe=live.probe,status=status,detail=tostring(self.position)})
 live=nil;phase=nil
end
local job=nil;local seed=0;local settle=nil;local fits=0;local detail={}
local offsets={{180,0,75},{-180,0,75},{0,180,75},{0,-180,75}}
local function move()
 seed=seed+1
 if seed>4 and job.live then
  live=job;job=nil;phase='settle';timer=0
  local fit=saved[live.serial]
  if not fit then liveResult('BLOCKED');return end
  core.sendGlobalEvent('SeatAuditMove',{serial=live.serial,probe=live.probe,pos=live.start or (live.natural and starts[live.serial]) or fit.aisle or fit.entry,ground=true});return
 end
 if seed>4 then core.sendGlobalEvent('SeatAuditResult' ,{serial=job.serial,probe=job.probe,fits=fits,detail=table.concat(detail,';')});job=nil;return end
 core.sendGlobalEvent('SeatAuditMove',{serial=job.serial,probe=job.probe,pos=job.chair.position+job.chair.rotation*util.vector3(unpack(offsets[seed]))})
end
return {engineHandlers={onUpdate=function(dt)
 if bedJob then
  local d=bedJob;bedJob=nil;local detail={};local valid=true
  for berth=1,bedMotion.capacity(d.bed)do
   local count=0
   for _,north in ipairs({false,true})do for _,along in ipairs(cfg.walkAisleOffsets)do
    local fit=bedMotion.fit(d.bed,north,self,nearby,along,nil,berth)
    if fit and bedMotion.clearEdge(d.bed,north,self,fit,nearby,false)then count=count+1 end
   end end
   detail[#detail+1]=berth..':'..count;if count==0 then valid=false end
  end
  core.sendGlobalEvent('BedFitResult',{serial=d.serial,probe=d.probe,status=valid and 'PASS' or 'BLOCKED',detail=table.concat(detail,';')});return
 end
 if live then
  timer=timer+dt
  if phase=='settle' and timer>.8 and types.Actor.isOnGround(self) then
   I.AI.removePackages();self:enableAI(true);phase='request';timer=0
  elseif phase=='request' and timer>.25 then
   local check=motion.fit(live.chair,self,motion.profile(live.chair),nearby,nil,function(f)local ok=motion.canEnter(self,f,landing);print('LIVE_FIT_CAND',live.serial,live.probe,f.dining,f.side,tostring(f.entry),ok);return ok end)
   print('LIVE_REQUEST',live.serial,live.probe,types.Actor.isOnGround(self),types.Actor.canMove(self),tostring(self.position),check and check.dining,check and check.side)
   self:sendEvent('RequiemUseChair',{chair=live.chair});phase='enter';timer=0
  elseif phase=='enter' and timer>.3 and not live.noted then live.noted=true;print('LIVE_ACCEPTED',live.serial,live.probe,I.RequiemChair.isUsingChair())
  elseif phase=='enter' and I.RequiemChair.isSeated() then
   print('SEAT_LIVE_SEATED',live.serial,live.probe,tostring(self.position))
   self:sendEvent('RequiemLeaveChair',{});phase='leave';timer=0
  elseif phase=='leave' and not I.RequiemChair.isUsingChair() then phase='standing';timer=0
  elseif phase=='standing' and timer>.25 then
   local row=motion.profile(live.chair)
   local floor=row and (live.chair.position+live.chair.rotation*util.vector3(0,0,row[3]*live.chair.scale)).z
   if floor and types.Actor.isOnGround(self) and math.abs(self.position.z-floor)<=4 then liveResult('PASS')
   elseif timer>3 then liveResult('FAIL standing support')end
  elseif timer>22 then self:sendEvent('RequiemLeaveChair',{});liveResult('FAIL '..phase..' using='..tostring(I.RequiemChair.isUsingChair())..' ground='..tostring(types.Actor.isOnGround(self)))end
  return
 end
 if not job then return end
 self:enableAI(false);self.controls.movement=0;self.controls.sideMovement=0
 if not settle then return end
 settle=settle+1;if settle<6 then return end;settle=nil
 local row=motion.profile(job.chair)
 local fit=row and motion.fit(job.chair,self,row,nearby,nil,function(f)if job.requireDining and not f.dining then return false end;return motion.canEnter(self,f,landing)end)
 if fit then
  local start=landing.standing(self,self.position)
  local expected=job.chair.position.z+row[3]*job.chair.scale
  if start and math.abs(start.z-expected)<4 then starts[job.serial]=starts[job.serial] or start end
  saved[job.serial]=saved[job.serial] or fit;fits=fits+1;detail[#detail+1]=seed..':'..tostring(fit.entry)..':'..fit.yaw..':'..(fit.side or 0)end
 move()
end},eventHandlers={RequiemChairGranted=function(d)if live then print('LIVE_GRANTED',live.serial,live.probe,d.token)end end,RequiemChairRefused=function(d)if live then print('LIVE_REFUSED',live.serial,live.probe,d.occupied)end end,BedFit=function(d)bedJob=d end,SeatLive=function(d)
 live=d;phase='settle';timer=0;self:enableAI(false)
 local fit=saved[d.serial]
 if not fit then liveResult('BLOCKED');return end
 core.sendGlobalEvent('SeatAuditMove',{serial=d.serial,probe=d.probe,pos=fit.aisle or fit.entry,ground=true})
end,SeatAudit=function(d)job=d;saved[d.serial]=nil;starts[d.serial]=nil;seed=0;fits=0;detail={};move()end,SeatAuditMoved=function(d)if job and job.serial==d.serial then settle=0 end end}}
