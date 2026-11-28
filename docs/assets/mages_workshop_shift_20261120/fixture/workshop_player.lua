local camera=require('openmw.camera')
local util=require('openmw.util')
local input=require('openmw.input')
local view=1
local views={{{0,-210,190},{240,-440,50},"workshop-overview"},{{150,-210,180},{350,-256,145},"optical-shelf"},{{120,-360,145},{307,-484,65},"writing-desk"},{{285,-140,150},{350,-256,125},"shelf-mount"}}
return {engineHandlers={onFrame=function()
 local v=views[view];local eye=util.vector3(unpack(v[1]));local target=util.vector3(unpack(v[2]));local delta=target-eye
 camera.setMode(camera.MODE.Static,true);camera.showCrosshair(false);camera.setStaticPosition(eye)
 camera.setYaw(math.atan2(delta.x,delta.y));camera.setPitch(math.atan2(-delta.z,math.sqrt(delta.x^2+delta.y^2)))
 camera.setRoll(0);camera.setExtraYaw(0);camera.setExtraPitch(0)
end,onKeyPress=function(e)if e.code==input.KEY.F6 then view=view%#views+1;print('WORKSHOP_VIEW',view,views[view][3])end end}}
