local camera=require('openmw.camera')
local util=require('openmw.util')
local ui=require('openmw.ui')
local view,label
local nativeTargets={fitnative_hand_front=util.vector3(-95,0,70),fitnative_hand_back=util.vector3(-95,0,70),fitnative_feet=util.vector3(-65,8,6),fitnative_soles=util.vector3(-65,8,4),fitnative_neck_back=util.vector3(-65,0,123),fitnative_hip_front=util.vector3(-65,6,76)}

local eyes={fitnative_hand_front={-95,65,72},fitnative_hand_back={-95,-65,72},fitnative_feet={-65,70,37},fitnative_soles={-65,70,-30},fitnative_neck_back={-65,-55,125},fitnative_hip_front={-65,75,77},front={0,260,81},back={0,-260,81},side={370,0,86},
 fitfront={-65,200,76},fitback={-65,-200,76},fitside={135,0,76},
 fitknee_front={-65,85,48},fitknee_side={15,0,48},fitcalf_back={-65,-105,30},
 fitshoulder_front={-65,75,117},fitshoulder_back={-65,-75,117},fitshoulder_side={10,0,117},
 neck={-65,125,123},wrists={-65,170,69},knees={-65,150,35}}
return {eventHandlers={BodyStudyView=function(d)
 view=d
 if label then label:destroy()end
 label=ui.create{layer='Windows',type=ui.TYPE.Text,props={position=util.vector2(25,20),size=util.vector2(1450,55),
 text=(d.view=='front'or d.view=='back')and('Robert Body | '..d.view..' | '..d.pose..' '..d.point..' | Kimodo native run trial')
 or('Robert Body | '..d.view..' | '..d.pose..' '..d.point..' | Kimodo native run trial'),
 textSize=18,textColor=util.color.rgb(1,1,1)}}
end},engineHandlers={onFrame=function()
 if not view then return end
 local original=eyes[view.view]or eyes.front;local eye={original[1]+130,original[2],original[3]}
 local target=nativeTargets[view.view]or util.vector3(view.view:find('fit')and 65 or (view.view=='neck'or view.view=='wrists'or view.view=='knees')and 65 or 0,0,eye[3]-5)
 local offset=view.actor and(view.actor.position-util.vector3(65,0,1))or util.vector3(0,0,0)
 local position=util.vector3(unpack(eye))+offset;target=target+offset
 local delta=target-position
 camera.setMode(camera.MODE.Static,true);camera.showCrosshair(false);camera.setStaticPosition(position)
 camera.setYaw(math.atan2(delta.x,delta.y));camera.setPitch(math.atan2(-delta.z,math.sqrt(delta.x^2+delta.y^2)))
 camera.setRoll(0);camera.setExtraYaw(0);camera.setExtraPitch(0)
end}}
