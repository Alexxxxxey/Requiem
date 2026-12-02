-- Exercise the actual visual owner across aborted inputs, contact and current-save reload.
local use={NoAttack=0,Any=1,Chop=2,Slash=3,Thrust=4}
local self, sword, shield = {controls={sneak=false,use=0},ATTACK_TYPE=use}, {}, nil
local live, calls, firstPerson, gameplay = {}, {}, false, true
local swimming=false
local axis=0
local function position(x,y)
    return setmetatable({x=x,y=y},{__sub=function(a,b)return {x=a.x-b.x,y=a.y-b.y} end})
end
self.position=position(0,0)
package.loaded['scripts.Requiem.gameplay_input']={allowed=function()return gameplay end}
local at=0
local visual={start=0,join=.5,ready=1,['foot plant']=1,reach=2,poised=2.5,relax=2.5,carry=3.5,entryguard=4,raised=4.5,stop=5.5}
local keys={['chop start']=0,['chop max attack']=.3,['chop hit']=.5,
    ['chop medium follow start']=.6,['chop medium follow stop']=1,
    ['slash start']=1,['slash max attack']=1.4,['slash hit']=1.7,
    ['slash medium follow start']=1.8,['slash medium follow stop']=2.15,
    ['thrust start']=3,['thrust max attack']=3.25,['thrust hit']=3.45,
    ['thrust medium follow start']=3.5,['thrust medium follow stop']=3.8}
package.loaded['openmw.self']=self
package.loaded['openmw.camera']={MODE={FirstPerson=1},getMode=function()return firstPerson and 1 or 2 end}
package.loaded['openmw.types']={Armor={TYPE={Shield=1},objectIsInstance=function(v)return v.armor~=nil end,record=function(v)return {type=v.armor} end},Player={CONTROL_SWITCH={Controls=1},getControlSwitch=function()return true end},Actor={
    canMove=function()return true end,getWalkSpeed=function()return 160 end,
    EQUIPMENT_SLOT={CarriedLeft=1,CarriedRight=2},STANCE={Weapon=1},getStance=function()return 1 end,
    isOnGround=function()return true end,isSwimming=function()return swimming end,
    getEquipment=function(_,slot)if slot==1 then return shield else return sword end end,
}}
package.loaded['openmw.animation']={
    BONE_GROUP={LowerBody=1,Torso=2,LeftArm=3,RightArm=4},BLEND_MASK={LowerBody=1,Torso=2,LeftArm=4,RightArm=8,All=15},
    PRIORITY={SneakIdleLowerBody=2,Hit=6,Weapon=7},hasAnimation=function()return true end,hasGroup=function()return true end,
    isPlaying=function(_,name)return live[name] end,cancel=function(_,name)live[name]=nil end,
    getCurrentTime=function()return at end,
    getTextKeyTime=function(_,marker)
        local group,key=marker:match('^([^:]+): (.+)$')
        if group=='weapononehand' then return keys[key] end
        return visual[key] and visual[key]+(group:match('chopleft$') and 6 or 0) or -1
    end,
}
package.loaded['openmw.interfaces']={AnimationController={playBlendedAnimation=function(name,o)
    live[name]=true
    calls[#calls+1]={name=name,phase=o.startKey,mask=o.blendMask,priority=o.priority,rate=o.speed,point=o.startPoint,to=o.stopKey}
end}}
local factory=require('scripts.Requiem.ground_chop_animation')
local owner=factory.new(function(action)return action=='MoveLeft' and axis or 0 end)
local function play(first,last,lock)
    local o={startKey=first,stopKey=last,blendMask=15,speed=1}
    owner.apply('weapononehand',o,lock)
    return o.blendMask
end
local function windup()return play('chop start','chop max attack')end
local function release()return play('chop max attack','chop hit')end
local function follow(lock)return play('chop medium follow start','chop medium follow stop',lock)end
local function near(actual,expected)assert(math.abs(actual-expected)<1e-6)end
assert(windup()==1 and calls[1].mask==15 and calls[1].phase=='carry')
assert(calls[1].priority[1]==6 and calls[1].priority[2]==7 and calls[1].priority[4]==7)
owner.stop()
self.controls.sneak=true
assert(windup()==1 and calls[#calls].mask==14)
self.controls.sneak=false
owner.stop()
visual['foot plant']=-1
assert(windup()==1 and calls[#calls].mask==14)
visual['foot plant']=1
owner.stop()
local right,left='requiemgroundchopright','requiemgroundchopleft'
for _,case in ipairs({{2.2,'start',.2,left},{2.5,'start',.5,left},{2.7,'carry',.4,left},
                      {3.49,'carry',.005,left},{3.5,'carry',0,right}}) do
    owner.reset()
    assert(windup()==1 and calls[#calls].name==right)
    at=3.8
    assert(release()==1)
    near(calls[#calls].point,(3.8-3.5)/2)
    local count=#calls
    assert(release()==1 and #calls==count)
    assert(follow()==1 and calls[#calls].phase=='reach' and calls[#calls].to=='carry')
    at=case[1]
    assert(windup()==1)
    local cut=calls[#calls]
    assert(cut.name==case[4] and cut.phase==case[2])
    near(cut.point,case[3])
    local offset=cut.name==left and 6 or 0
    at=offset+visual[cut.to]-.1
    assert(release()==1)
    near(calls[#calls].point,(at-offset-visual[cut.phase])/2)
end
owner.reset()
windup();release();follow(.9)
local speed=calls[#calls].rate
near(speed,(visual.carry-visual.reach)/(.4+.9))
at=visual.reach+.9*speed
owner.update()
assert(at>visual.poised and at<visual.carry and windup()==1 and calls[#calls].name==left)
at=6+visual.raised
release();follow();at=6+2.25
assert(windup()==1 and calls[#calls].name==right and calls[#calls].phase=='start')

-- A disabled follow is already back in carry, even before the next update.
owner.reset();windup();release();follow()
live[right]=nil
assert(windup()==1 and calls[#calls].name==right and calls[#calls].point==0)
owner.reset()
assert(not next(live) and windup()==1 and calls[#calls].name==right)
shield={};owner.update();assert(not next(live) and windup()==15)
shield=nil;firstPerson=true;assert(windup()==1 and calls[#calls].mask==8)
firstPerson=false;windup();at=4.5;assert(release()==1)
swimming=true
assert(play('thrust start','thrust max attack')==15 and not next(live))
swimming=false

local function beginFollow()
    owner.reset()
    self.controls.use=use.Any
    windup()
    assert(owner.comboInput(true)==nil)
    release()
    assert(owner.comboInput(true)==use.NoAttack)
    follow()
    live.weapononehand=true
    at=visual.reach
end
beginFollow()
for _,t in ipairs({2.01,2.22,2.49}) do
    at=t
    assert(owner.comboInput(true)==use.NoAttack and live.weapononehand)
    self.controls.use=use.NoAttack
    assert(owner.comboInput(false)==use.NoAttack)
    self.controls.use=use.Any
end
self.controls.use=use.NoAttack
at=visual.poised
assert(owner.comboInput(false)==use.Chop and not live.weapononehand)
assert(owner.awaitingWindup())
at=at+.02
assert(owner.comboInput(false)==use.Chop and windup()==1 and calls[#calls].name==left)
near(calls[#calls].point,.49)
assert(not owner.awaitingWindup() and owner.comboInput(false,false)==use.Chop)
assert(owner.comboInput(false,true)==nil)
release();follow();at=6+visual.poised
assert(owner.comboInput(false)==use.NoAttack)
self.controls.use=use.Any
at=6+3.1
assert(owner.comboInput(true)==use.Chop and windup()==1 and calls[#calls].name==right)
near(calls[#calls].point,.2)

-- Held from the preceding swing, a menu click, an explicit Slash and a
-- queued tap followed by an interruption must not manufacture a reverse Chop.
beginFollow();at=visual.relax+.1
assert(owner.comboInput(false)==use.NoAttack and live.weapononehand)
self.controls.use=use.Slash
assert(owner.comboInput(true)==nil and live.weapononehand)
beginFollow();assert(owner.comboInput(true)==use.NoAttack)
gameplay=false;at=visual.poised
assert(owner.comboInput(true)==use.NoAttack)
gameplay=true;assert(owner.comboInput(false)==use.NoAttack and live.weapononehand)
for _,interrupt in ipairs({owner.stop,owner.reset,
    function()shield={};owner.update();shield=nil end,
    function()swimming=true;owner.update();swimming=false end}) do
    beginFollow();owner.comboInput(true);interrupt()
    at=visual.poised;assert(owner.comboInput(false)==nil)
    windup();assert(calls[#calls].name==right)
end
beginFollow();at=visual.poised
self.controls.use=owner.comboInput(true)
assert(owner.awaitingWindup())
play('unequip start','unequip stop')
assert(not owner.awaitingWindup() and self.controls.use==use.NoAttack)

-- The arms share the exact pose bank. The native Slash retains its own
-- phase keys, clock, input type and original lower-body mask in every phase.
local function slash(first,last,nativeMask)
    local o={startKey='slash '..first,stopKey='slash '..last,blendMask=nativeMask,speed=1}
    owner.apply('weapononehand',o)
    assert(o.startKey=='slash '..first and o.stopKey=='slash '..last and o.speed==1)
    assert(o.blendMask==nativeMask%2 and calls[#calls].mask==14)
    return calls[#calls]
end
self.controls.sideMovement=1
for _,when in ipairs({visual.reach+.1,visual.relax+.25}) do
    owner.reset()
    assert(slash('start','max attack',15).name==right)
    near(calls[#calls].rate,(visual.raised-visual.carry)/.4)
    at=visual.raised
    slash('max attack','hit',14)
    near(calls[#calls].rate,(visual.stop-visual.raised)/.3)
    slash('medium follow start','medium follow stop',15)
    at=when
    self.controls.use=use.Any
    local nextUse=owner.comboInput(true)
    if when<visual.poised then
        assert(nextUse==use.NoAttack)
        at=visual.poised
        self.controls.use=use.NoAttack
        nextUse=owner.comboInput(false)
    end
    assert(nextUse==use.Slash and owner.awaitingWindup())
    assert(slash('start','max attack',15).name==left and self.controls.use==use.Slash)
    assert(owner.comboInput(false,false)==use.Slash)
    assert(owner.comboInput(false,true)==nil)
    at=6+visual.ready
    slash('max attack','hit',15)
    slash('medium follow start','medium follow stop',15)
    at=6+visual.carry
    assert(slash('start','max attack',15).name==right)
end
owner.reset()
slash('start','max attack',15)
at=visual.raised
slash('max attack','hit',15)
slash('medium follow start','medium follow stop',15)
self.controls.use=use.Any
at=visual.relax+.1
assert(owner.comboInput(true)==use.Slash)
self.controls.sideMovement=0
-- Stopping after a moving opener cannot instantly plant the right foot forward.
assert(windup()==1 and calls[#calls].name==left and calls[#calls].mask==14)
assert(self.controls.use==use.Chop and owner.comboInput(false,false)==use.Chop)

-- The former thrust uses both cuts and both input windows in either view.
local function checkCombo(direction,family,expectedMask)
    local function segment(first,last)
        assert(play(direction..' '..first,direction..' '..last)==1)
        assert(calls[#calls].mask==expectedMask)
    end
    owner.reset()
    segment('start','max attack')
    near(calls[#calls].rate,1/(keys[direction..' max attack']-keys[direction..' start']))
    at=visual.raised
    segment('max attack','hit')
    segment('medium follow start','medium follow stop')
    at=visual.poised-.01
    self.controls.use=use.Any
    assert(owner.comboInput(true)==use.NoAttack)
    self.controls.use=use.NoAttack
    at=visual.poised
    assert(owner.comboInput(false)==family)
    segment('start','max attack');assert(calls[#calls].name==left)
    near(calls[#calls].point,.5)
    at=6+visual.ready
    segment('max attack','hit')
    segment('medium follow start','medium follow stop')
    at=6+visual.relax+.3
    self.controls.use=use.Any
    assert(owner.comboInput(true)==family)
    segment('start','max attack');assert(calls[#calls].name==right)
    near(calls[#calls].point,.35)
end
self.controls.sideMovement=0
self.controls.movement=1
checkCombo('chop',use.Chop,14)
checkCombo('thrust',use.Thrust,14)
self.controls.movement=0
checkCombo('slash',use.Slash,15)
checkCombo('thrust',use.Thrust,15)
firstPerson=true
checkCombo('chop',use.Chop,8)
checkCombo('slash',use.Slash,8)
checkCombo('thrust',use.Thrust,8)
-- The standing bank gives the feet a separate tail after the hand is home.
firstPerson=false
visual.entry,visual.raised,visual.stop=7,8,9
visual.home,visual['replant ready'],visual['replant reach']=4,5.5,6.5
beginFollow()
assert(calls[#calls].to=='home')
near(calls[#calls].rate,(visual.carry-visual.reach)/.8)
at=3.48
assert(owner.comboInput(true)==use.Chop and windup()==1)
assert(calls[#calls].name==left and calls[#calls].phase=='entry')
near(calls[#calls].point,.01)
beginFollow()
at=3.75
assert(owner.comboInput(true)==nil and windup()==1)
assert(calls[#calls].name==right and calls[#calls].phase=='home' and calls[#calls].to=='replant ready')
near(calls[#calls].point,1/6)
at=visual['replant ready']
release()
assert(calls[#calls].to=='replant reach')
beginFollow()
at=3.75
self.controls.movement=1
assert(windup()==1 and calls[#calls].phase=='entry' and calls[#calls].mask==14)
self.controls.movement=0
beginFollow()
at=4
assert(owner.comboInput(true)==nil and windup()==1)
assert(calls[#calls].name==right and calls[#calls].phase=='entry' and calls[#calls].point==0)
-- Native walking receives one forward input on the opener and none on the
-- reverse. Physics position, including collision, supplies the feedback.
owner.reset()
self.position=position(0,0)
self.controls.movement=0
windup()
assert(owner.isSteppingFromRest())
at=7.8
owner.update(.016)
assert(self.controls.movement>0 and self.controls.movement<=1 and self.controls.run==false)
self.controls.movement=0
self.position=position(0,16)
owner.update(.016)
assert(self.controls.movement==0)
axis=1
assert(not owner.isSteppingFromRest())
owner.update(.016)
assert(calls[#calls].mask==14 and calls[#calls].priority[1]==2)
axis=0
owner.reset()
self.controls.movement=0
beginFollow()
at=visual.poised
assert(windup()==1 and calls[#calls].name==left)
owner.update(.016)
assert(not owner.isSteppingFromRest() and self.controls.movement==0)
owner.reset()
firstPerson=true
visual.raised,visual.stop=4.5,5.5
assert(windup()==1 and calls[#calls].mask==8 and calls[#calls].phase=='carry')
at=4.3
owner.update(.016)
assert(self.controls.movement>0)
print('PASS: ground Chop, Slash and Thrust share alternating cuts and input windows in both views')

-- A shield uses the matching two-hand visual in both views. The native
-- swing still owns Hit and the existing standing step moves the actor.
firstPerson=false
owner.reset()
shield={armor=1}
self.controls.sneak=false
self.controls.movement,self.controls.sideMovement,axis=0,0,0
assert(windup()==1 and calls[#calls].name=='requiemshieldchopright' and calls[#calls].mask==15)
assert(owner.isSteppingFromRest())
at=visual.raised
assert(release()==1 and follow()==1)
at=visual.poised
self.controls.use=use.Any
assert(owner.comboInput(true)==use.Chop)
assert(windup()==1 and calls[#calls].name=='requiemshieldchopleft')
shield=nil
owner.update(.01)
assert(not next(live))
firstPerson=true
shield={armor=1}
self.controls.sideMovement=1
assert(windup()==1 and calls[#calls].mask==12 and not owner.isSteppingFromRest())
print('PASS shield cut, reverse, standing step, view arms and off-hand change')
