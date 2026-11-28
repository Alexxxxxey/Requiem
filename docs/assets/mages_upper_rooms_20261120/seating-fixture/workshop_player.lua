local camera=require('openmw.camera')
local util=require('openmw.util')
local input=require('openmw.input')
local view=1
local views={{{70,-155,460},{140,-425,310},"ranis-overview"},{{185,-200,400},{-10,-475,300},"ranis-bed-screen"},{{205,-165,425},{270,32,325},"ranis-household"},{{80,-180,395},{195,-330,322},"ranis-desk"},{{-180,-180,440},{-425,-315,330},"library-overview"},{{-440,-140,405},{-260,35,320},"library-writing-table"},{{-335,-160,354},{-560,-155,347},"library-books-north"},{{-335,-410,354},{-560,-416,347},"library-books-south"},{{-270,-430,390},{-460,-562,310},"library-instrument-table"}}
return {engineHandlers={onFrame=function()
 local v=views[view];local eye=util.vector3(unpack(v[1]));local target=util.vector3(unpack(v[2]));local delta=target-eye
 camera.setMode(camera.MODE.Static,true);camera.showCrosshair(false);camera.setStaticPosition(eye)
 camera.setYaw(math.atan2(delta.x,delta.y));camera.setPitch(math.atan2(-delta.z,math.sqrt(delta.x^2+delta.y^2)))
 camera.setRoll(0);camera.setExtraYaw(0);camera.setExtraPitch(0)
end,onKeyPress=function(e)if e.code==input.KEY.F6 then view=view%#views+1;print('WORKSHOP_VIEW',view,views[view][3])end end}}
