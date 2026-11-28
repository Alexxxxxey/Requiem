---@omw-context player npc creature
-- Reconstruct the unchanged native parent lanes, not a second animation owner.
local self=require('openmw.self')
local animation=require('openmw.animation')
local util=require('openmw.util')
local codec=require('scripts.Requiem.casting_curve_codec')
local M={}
local cache={}
local function qmul(a,b)
    local w,x,y,z=a[1],a[2],a[3],a[4];local v,i,j,k=b[1],b[2],b[3],b[4]
    return {w*v-x*i-y*j-z*k,w*i+x*v+y*k-z*j,w*j-x*k+y*v+z*i,w*k+x*j-y*i+z*v}
end
local function inverse(q)return {q[1],-q[2],-q[3],-q[4]}end
local function turn(q,v)
    local p=qmul(qmul(q,{0,v.x,v.y,v.z}),inverse(q))
    return util.vector3(p[2],p[3],p[4])
end
M.turn=turn;M.inverse=inverse;M.mul=qmul
local function sample(rows,time,rotation)
    local stride=rotation and 12 or 16
    local low,high=1,#rows/stride
    if time<=codec.time(rows,1,stride)then high=1
    elseif time>=codec.time(rows,high,stride)then low=high
    else
        while high-low>1 do local mid=math.floor((low+high)/2)
            if codec.time(rows,mid,stride)<=time then low=mid else high=mid end
        end
    end
    local ta,tb=codec.time(rows,low,stride),codec.time(rows,high,stride)
    local a,b={},{}
    for i=1,rotation and 4 or 3 do a[i+1]=codec.value(rows,low,i,rotation);b[i+1]=codec.value(rows,high,i,rotation)end
    local t=high==low and 0 or (time-ta)/(tb-ta)
    if not rotation then return util.vector3(a[2]+(b[2]-a[2])*t,a[3]+(b[3]-a[3])*t,a[4]+(b[4]-a[4])*t)end
    local dot=0;for i=2,5 do dot=dot+a[i]*b[i]end
    local sign=dot<0 and -1 or 1;dot=math.min(1,math.abs(dot))
    local left,right=1-t,t
    if dot<.9995 then local angle=math.acos(dot);local denominator=math.sin(angle)
        left=math.sin((1-t)*angle)/denominator;right=math.sin(t*angle)/denominator
    end
    local q={};local length=0
    for i=1,4 do q[i]=a[i+1]*left+b[i+1]*right*sign;length=length+q[i]*q[i]end
    length=math.sqrt(length);for i=1,4 do q[i]=q[i]/length end
    return q
end
local function lane(data,overlay,name)
    if animation.BONE_GROUP and type(animation.getActiveGroup)=='function' and type(animation.getCurrentTime)=='function' then
        local ok,group=pcall(animation.getActiveGroup,self,animation.BONE_GROUP[name])
        local source=ok and group and overlay and overlay.groups[group] and overlay or data
        if ok and group and source.groups[group] then
            local valid,time=pcall(animation.getCurrentTime,self,group)
            if valid and type(time)=='number' and time>=0 then return time,group,source end
        end
    end
    return data.referenceTime,nil,data
end
function M.resolve(rig,firstPerson,beast,female)
    local key=firstPerson and 'first' or beast and 'beast' or 'human'
    local data=cache[key]
    if not data then data=require('scripts.Requiem.casting_parents_'..key);cache[key]=data end
    local overlay
    local overlayKey=firstPerson and beast and 'firstbeast' or not firstPerson and not beast and female and 'female'
    if overlayKey then
        overlay=cache[overlayKey]
        if not overlay then overlay=require('scripts.Requiem.casting_parents_'..overlayKey);cache[overlayKey]=overlay end
    end
    local lower,group,lowerData=lane(data,overlay,'LowerBody');local upper,_,upperData=lane(data,overlay,'Torso')
    local p,q=util.vector3(0,0,0),{1,0,0,0}
    local function localPose(name,time,source)
        local bone=source.bones[name]
        return sample(bone.position,time,false),sample(bone.rotation,time,true)
    end
    for i,name in ipairs({'Bip01','Bip01 Pelvis','Bip01 Spine','Bip01 Spine1','Bip01 Spine2','Bip01 Neck'})do
        local pos,rot=localPose(name,i<=3 and lower or upper,i<=3 and lowerData or upperData)
        if i==1 and group and (group:match('^walk')or group:match('^run')or group:match('^swim')or group:match('^sneak'))then
            pos=util.vector3(0,0,pos.z) -- native movement accumulation owns horizontal root motion.
        end
        p=p+turn(q,pos);q=qmul(q,rot)
    end
    local eye
    if firstPerson then
        local head,rotation=localPose('Bip01 Head',upper,upperData)
        eye=head+turn(rotation,util.vector3(unpack(rig.cameraLocal)))
    end
    return p,q,eye
end
return M
