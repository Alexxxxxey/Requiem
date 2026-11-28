local camera=require('openmw.camera')
local util=require('openmw.util')
local input=require('openmw.input')
local view=1
local views={{{-400,-310,-120},{-510,-172,-245},"entrance-rug"},{{0,-210,190},{240,-440,50},"workshop-overview"},{{160,-135,130},{305,-260,60},"writing-desk"},{{15,-420,135},{151,-620,55},"enchanting-niche"},{{15,-50,140},{290,-188,90},"cleared-starchart-corner"},{{-300,-120,150},{-470,115,160},"bedroom-without-painting"},{{145,-360,110},{238,-260,57},"writing-chair"}}
return {engineHandlers={onFrame=function()
 local v=views[view];local eye=util.vector3(unpack(v[1]));local target=util.vector3(unpack(v[2]));local delta=target-eye
 camera.setMode(camera.MODE.Static,true);camera.showCrosshair(false);camera.setStaticPosition(eye)
 camera.setYaw(math.atan2(delta.x,delta.y));camera.setPitch(math.atan2(-delta.z,math.sqrt(delta.x^2+delta.y^2)))
 camera.setRoll(0);camera.setExtraYaw(0);camera.setExtraPitch(0)
end,onKeyPress=function(e)if e.code==input.KEY.F6 then view=view%#views+1;print('WORKSHOP_VIEW',view,views[view][3])end end}}
