-- Exercise the actual visual owner across aborted inputs, contact and current-save reload.
local self, sword, shield = {}, {}, nil
local live, calls, firstPerson = {}, {}, false
local at,speed=0,1
local visual={start=0,join=.5,ready=1,reach=2,poised=2.5,relax=2.875,carry=3.5,entryguard=4,raised=4.5,stop=5.5}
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
    getCurrentTime=function()return at end,setSpeed=function(_,_,rate)speed=rate end,
    getTextKeyTime=function(_,marker)
        local group,key=marker:match('^([^:]+): (.+)$')
        if group=='weapononehand' then return keys[key] end
        return visual[key]+(group=='requiemgroundchopleft' and 6 or 0)
    end,
}
package.loaded['openmw.interfaces']={AnimationController={playBlendedAnimation=function(name,o)
    live[name]=true
    calls[#calls+1]={name=name,phase=o.startKey,mask=o.blendMask,rate=o.speed,point=o.startPoint,to=o.stopKey}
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
local function follow()return play('chop medium follow start','chop medium follow stop')end
local function near(actual,expected)assert(math.abs(actual-expected)<1e-6)end
assert(windup()==1 and calls[1].mask==14 and calls[1].phase=='carry')
owner.stop()
assert(owner.save()=='right')
for _,case in ipairs({{2.2,'start',.2},{2.7,'start',.5},{3.1875,'carry',.25},{3.5,'carry',0}}) do
    owner.load('right')
    assert(windup()==1)
    at=3.8
    assert(release()==1 and owner.save()=='left')
    near(calls[#calls].point,(3.8-3.5)/2)
    local count=#calls
    assert(release()==1 and #calls==count and owner.save()=='left')
    assert(follow()==1 and calls[#calls].phase=='reach' and calls[#calls].to=='carry')
    at=case[1]
    assert(windup()==1)
    local nextCut=calls[#calls]
    assert(nextCut.name=='requiemgroundchopleft' and nextCut.phase==case[2])
    near(nextCut.point,case[3])
    -- Normal and early release pick up the in-flight hand on its current key.
    at=6+visual[nextCut.to]-.1
    assert(release()==1 and owner.save()=='right')
    near(calls[#calls].point,(at-6-visual[nextCut.phase])/2)
end
owner.load('right')
windup();release();follow();at=2.57
owner.update(.56);assert(speed==0)
owner.update(.22);assert(speed==0)
owner.update(0);near(speed,calls[#calls].rate)
assert(windup()==1 and calls[#calls].phase=='start' and calls[#calls].point==.5)
owner.load('left')
assert(not next(live) and windup()==1 and calls[#calls].phase=='carry')
shield={};owner.update();assert(not next(live) and windup()==15 and owner.save()=='left')
shield=nil;firstPerson=true;assert(windup()==15)
firstPerson=false;windup();at=10.5;assert(release()==1 and owner.save()=='right')
assert(play('slash start','slash max attack')==15 and not next(live))
print('PASS: both chain directions, follow/hold/settle re-entry, partial windup release, interruption and saved side')
