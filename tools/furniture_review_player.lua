local core=require('openmw.core')
local camera=require('openmw.camera')
local util=require('openmw.util')
local input=require('openmw.input')
local ui=require('openmw.ui')
local frame=require('scripts.Requiem.furniture_camera')
local view,label,scene,offset,jump
return {eventHandlers={FReviewView=function(d)view=d;scene={};offset=nil end,FReviewLabel=function(d)
 if label then label:destroy()end
 label=ui.create{layer='Windows',type=ui.TYPE.Text,props={position=util.vector2(15,15),size=util.vector2(1200,65),text=d.text,textSize=20,textColor=util.color.rgb(1,1,1)}}
end},engineHandlers={onFrame=function(dt)
 if not view then return end
 camera.setMode(camera.MODE.Static,true);camera.showCrosshair(false)
 if view.view==1 then offset=frame(scene,view.target+util.vector3(0,0,20),view.rotation,1,dt,false,offset)
 else
  local points={{0,0,0},{0,1,380},{180,160,220},{-180,-160,220}}
  local eye=points[view.view];local delta=view.rotation*util.vector3(unpack(eye))
  camera.setStaticPosition(view.target+delta)
  camera.setYaw(math.atan2(-delta.x,-delta.y));camera.setPitch(math.atan2(delta.z,math.sqrt(delta.x*delta.x+delta.y*delta.y)))
  camera.setRoll(0);camera.setExtraYaw(0);camera.setExtraPitch(0)
 end
end,onKeyPress=function(e)
 if e.code==input.KEY.J then jump='';return end
 if jump then
  for n=0,9 do if e.code==input.KEY['_'..n]then jump=jump..n;return end end
  if e.code==input.KEY.Enter or e.code==input.KEY.Return then
   local n=tonumber(jump);jump=nil;if n then core.sendGlobalEvent('FReviewAction',{key='J',index=n})end
  end
  return
 end
 for _,key in ipairs({'N','B','V','R','P','T'})do if e.code==input.KEY[key]then core.sendGlobalEvent('FReviewAction',{key=key})end end
end}}
