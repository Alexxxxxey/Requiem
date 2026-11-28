-- Exercise the actual visual owner across aborted inputs, contact and current-save reload.
local self, sword, shield = {}, {}, nil
local live, calls, firstPerson = {}, {}, false
local keys={['chop start']=0,['chop max attack']=.3,['chop hit']=.5,
    ['chop medium follow start']=.6,['chop medium follow stop']=1}
package.loaded['openmw.self']=self
package.loaded['openmw.camera']={MODE={FirstPerson=1},getMode=function()return firstPerson and 1 or 2 end}
package.loaded['openmw.types']={Actor={
    EQUIPMENT_SLOT={CarriedLeft=1,CarriedRight=2},STANCE={Weapon=1},getStance=function()return 1 end,
    isOnGround=function()return true end,isSwimming=function()return false end,
    getEquipment=function(_,slot)if slot==1 then return shield else return sword end end,
}}
package.loaded['openmw.animation']={
    BONE_GROUP={LowerBody=1,Torso=2,LeftArm=3,RightArm=4},BLEND_MASK={LowerBody=1,Torso=2,LeftArm=4,RightArm=8,All=15},
    PRIORITY={Weapon=7},hasAnimation=function()return true end,hasGroup=function()return true end,
    isPlaying=function(_,name)return live[name] end,cancel=function(_,name)live[name]=nil end,
    getTextKeyTime=function(_,key)return keys[key:match(': (.+)$')] end,
}
package.loaded['openmw.interfaces']={AnimationController={playBlendedAnimation=function(name,o)
    live[name]=true
    calls[#calls+1]={name=name,phase=o.startKey,mask=o.blendMask,rate=o.speed}
end}}
local factory=require('scripts.Requiem.ground_chop_animation')
local owner=factory.new()
local function play(first,last)
    local o={startKey=first,stopKey=last,blendMask=15,speed=1}
    owner.apply('weapononehand',o)
    return o.blendMask
end
local function windup()return play('chop start','chop max attack')end
local function release()return play('chop max attack','chop hit')end
assert(windup()==1 and calls[1].mask==14)
owner.stop()
assert(owner.save()=='right')
windup();assert(release()==1 and owner.save()=='left')
assert(release()==1 and owner.save()=='left','duplicate release advanced the sequence')
assert(play('chop medium follow start','chop medium follow stop')==1 and calls[#calls].phase=='reach')
local side=owner.save();owner=factory.new();owner.load(side)
assert(not next(live) and windup()==1 and calls[#calls].name=='requiemgroundchopleft')
shield={};owner.update();assert(not next(live) and windup()==15 and owner.save()=='left')
shield=nil;firstPerson=true;assert(windup()==15)
firstPerson=false;windup();assert(release()==1 and owner.save()=='right')
assert(play('slash start','slash max attack')==15)
print('PASS: one-handed Chop sides, clocks, interruption, save/load, equipment and view')
