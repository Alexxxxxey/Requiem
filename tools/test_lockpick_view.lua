-- Exercise the two lock camera paths with a moving head and a nonzero yaw.
local vector = {}
local function v(x,y,z) return setmetatable({x=x,y=y,z=z},vector) end
vector.__index = vector
vector.__sub = function(a,b) return v(a.x-b.x,a.y-b.y,a.z-b.z) end
function vector:normalize()
    local length = math.sqrt(self.x^2 + self.y^2 + self.z^2)
    return v(self.x/length,self.y/length,self.z/length)
end
local function close(a,b)
    return math.abs(a.x-b.x)+math.abs(a.y-b.y)+math.abs(a.z-b.z)<1e-6
end
local function transform(apply) return setmetatable({},{__mul=function(_,p)return apply(p)end}) end
local function rotateZ(a)
    return transform(function(p)
        return v(p.x*math.cos(a)+p.y*math.sin(a),-p.x*math.sin(a)+p.y*math.cos(a),p.z)
    end)
end
local mode,offset,tracked,staticEye=1,v(2,0,3),v(39,13,107),nil
local yaw,pitch=math.rad(73),.25
local renderX=40
local camera={MODE={FirstPerson=1,ThirdPerson=2,Preview=4,Static=0},
    getViewTransform=function()return {inverse=function()return transform(function(p)
        return v(renderX+p.x,12-p.z,110+p.y)
    end) end} end,
    getMode=function()return mode end,setMode=function(m,force) assert(force);mode=m end,
    getTrackedPosition=function()return tracked end,getYaw=function()return yaw end,
    getPitch=function()return pitch end,setYaw=function(a)yaw=a end,setPitch=function(a)pitch=a end,
    getFirstPersonOffset=function()return offset end,setFirstPersonOffset=function(value)offset=value end,
    setStaticPosition=function(p)assert(mode==0);staticEye=p end}
local hasHold,heldPose,drawTime,drawSpeed=true,false,nil,1
local actor={}
local animation={BLEND_MASK={LowerBody=1,Torso=2,LeftArm=4,RightArm=8},
    BONE_GROUP={LowerBody=0,Torso=1},PRIORITY={Block=8},
    hasGroup=function(s,g) assert(s==actor and g=='requiemlockcamerahold');return hasHold end,
    playBlended=function(s,g,opts)
        assert(s==actor and g=='requiemlockcamerahold' and opts.blendMask==3 and
            opts.priority[0]==8 and opts.priority[1]==8 and opts.speed==0 and not opts.autoDisable)
        assert(not heldPose);heldPose=true
    end,
    cancel=function(s,g)assert(s==actor and g=='requiemlockcamerahold' and heldPose);heldPose=false end,
    getSpeed=function() return drawSpeed end,
    getCurrentTime=function() return drawTime end,isPlaying=function() return drawTime~=nil end,
    getTextKeyTime=function(_,key)return ({['pickprobe: equip start']=4,['pickprobe: equip stop']=5})[key] end}
package.loaded['openmw.self']=actor
package.loaded['openmw.animation']=animation
package.loaded['openmw.camera']=camera
package.loaded['openmw.util']={vector3=v,transform={rotateZ=rotateZ}}
local leased=false
package.loaded['scripts.Requiem.character_preview_camera']={
    capture=function()return {mode=mode} end,restore=function(s)mode=s.mode end,
    lease=function(tag,active)assert(tag=='RequiemLockpicking' and leased~=active);leased=active end}
local view=require('scripts.Requiem.security_lock_view')
local eye,forward=view.ray()
assert(close(eye,v(40,12,110)) and close(forward,v(0,1,0)))
local original=offset
view.begin()
renderX=45
assert(heldPose and not view.waitingForDraw() and close(view.sceneRay(),eye) and not close(view.ray(),eye),
    'the settled scene must still use the pre-draw view')
renderX=40
for _,position in ipairs({tracked,v(51,28,112),v(51,28,112),tracked}) do
    tracked=position
    yaw,pitch=.8,-.9
    assert(view.update() and mode==1 and leased and yaw==math.rad(73) and pitch==.25)
    assert(close(rotateZ(yaw)*offset,eye-tracked),'FP correction accumulated or rotated in the wrong direction')
end
view.finish()
assert(offset==original and not leased and not heldPose)
for _,entry in ipairs({2,4}) do
    mode=entry
    view.begin()
    local saved=view.savedCamera()
    assert(saved.mode==entry and mode==0 and view.mode()==entry and close(staticEye,eye) and view.update() and not heldPose)
    view.finish()
    assert(mode==entry and not leased)
    mode=1
    view.finish(saved)
    assert(mode==entry,'load must recover the view that opened the saved scene')
end
view.begin()
mode=1
assert(not view.update())
view.finish()
assert(mode==1 and not leased,'must yield to a new camera mode')
mode=0
view.begin();view.finish()
assert(mode==0 and not leased,'do not adopt an existing static camera')
mode=1;hasHold=false;view.begin()
drawTime=4.2;assert(not heldPose and view.waitingForDraw())
drawSpeed=0;assert(not view.waitingForDraw());drawSpeed=1
drawTime=5;assert(not view.waitingForDraw())
drawTime=nil;assert(not view.waitingForDraw())
view.finish()
print('PASS: opening ray and FP pose captured before draw, arms free, base animation fallback, head correction, third/preview, exit/load')
