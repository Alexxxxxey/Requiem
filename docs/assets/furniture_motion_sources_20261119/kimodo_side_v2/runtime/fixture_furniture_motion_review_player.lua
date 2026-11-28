-- Opt-in isolated native review; never register in gameplay.
local print=print
local self=require('openmw.self')
local core=require('openmw.core')
local camera=require('openmw.camera')
local util=require('openmw.util')
local input=require('openmw.input')
local anim=require('openmw.animation')
local ui=require('openmw.ui')
local nearby=require('openmw.nearby')
local view,phase,label,last,elapsed,jump,recording
local measureTransfers=false
local continueOnScreenshot=true -- disable for paused F12/N contact-motion sequences
-- Observe the skinned model, not the KF clock or physical capsule. Project
-- upper silhouette rays onto the fixed camera target plane at the requested step.
-- Keep this opt-in: a complete sweep adds meaningful per-frame work.
local function renderedTop(actor,delta)
 local right=util.vector3(delta.y,-delta.x,0):normalize()
 local best
 for x=-80,80,4 do
  for z=view.target.z+150,view.target.z-120,-(view.scanStep or 6) do
   local target=util.vector3(view.target.x,view.target.y,z)+right*x
   local ray=target-view.eye
   local options=view.actor==self.object and {} or {ignore=self.object}
   local hit=nearby.castRenderingRay(view.eye,target+ray:normalize()*120,options)
   if hit.hitObject==actor then
    if not best or z>best then best=z end
    break
   end
  end
 end
 return best
end
local function title()
 if label then label:destroy()end
 label=ui.create{layer='Windows',type=ui.TYPE.Text,props={position=util.vector2(15,15),size=util.vector2(1000,50),text=string.format('%d %s | rig %d | %s',view.id,view.kind,view.rig,phase or 'starting'),textSize=18,textColor=util.color.rgb(1,1,1)}}
end
return {eventHandlers={FMotionStop=function()recording=false end,FMotionView=function(d)view=d;measureTransfers=d.measureTransfers==true;recording=true;phase='starting';title();last=nil;elapsed=0 end,FMotionPhase=function(d)if view and d.id==view.id then phase=d.phase;title()end end},engineHandlers={onFrame=function(dt)
 if not view then return end
 camera.setMode(camera.MODE.Static,true);camera.showCrosshair(false)
 local delta=view.target-view.eye;camera.setStaticPosition(view.eye);camera.setYaw(math.atan2(delta.x,delta.y));camera.setPitch(math.atan2(-delta.z,math.sqrt(delta.x^2+delta.y^2)));camera.setRoll(0);camera.setExtraYaw(0);camera.setExtraPitch(0)
 local a=view.actor;if not a:isValid() then return end
 local group=anim.getActiveGroup(a,anim.BONE_GROUP.LowerBody)or '-'
 local time=group~='-' and anim.getCurrentTime(a,group)or -1
 local p=a.position;local y=a.rotation:getYaw()
 if measureTransfers and recording and dt>.0001 and(phase=='turn'or phase=='placing'or phase=='step'or phase=='exit'or group:find('requiemchairstep',1,true))then
  local top=renderedTop(a,delta)
  if top then print('FM_VISIBLE',view.id,core.getSimulationTime(),dt,phase,group,time,p.x,p.y,p.z,top)end
 end
 if recording and dt>.0001 then print('FM_FRAME',view.id,core.getSimulationTime(),dt,phase,group,time,p.x,p.y,p.z,y)end
end,onKeyPress=function(e)
 print('FM_KEY',e.code,e.symbol)
 if e.code==input.KEY.F12 then if continueOnScreenshot then core.sendGlobalEvent('FMotionAction',{key='C'})end;return end
 if e.code==input.KEY.F6 then core.sendGlobalEvent('FMotionAction',{key='P'});return end
 if e.code==input.KEY.F7 then core.sendGlobalEvent('FMotionAction',{key='H'});return end
 if e.code==input.KEY.F8 then core.sendGlobalEvent('FMotionAction',{key='J',index=(view.id%8)+1});return end
 if e.code==input.KEY.J then jump='';return end
 if jump then
  for n=0,9 do if e.code==input.KEY['_'..n]then jump=jump..n;return end end
  if e.code==input.KEY.Enter then local n=tonumber(jump);jump=nil;if n then core.sendGlobalEvent('FMotionAction',{key='J',index=n})end end;return
 end
 for _,key in ipairs({'P','S','N','R','H'})do if e.code==input.KEY[key]then core.sendGlobalEvent('FMotionAction',{key=key})end end
end}}
