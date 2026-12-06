-- Exercise the runtime owner with native resource values, stances and bone lanes.
local path = 'scripts.Requiem.resource_gestures'
local magicka, injured = 'requiemlowmagicka', 'requiemlowhealth'
local braced, winded = 'requiemlowfatigue', 'requiemfatiguemoving'
local fatigue = {base=60, modifier=40, current=100}
local group = magicka
local hp = {base=50, modifier=50, current=100}
local player, npc = {}, {}
local self = {type=player, controls={movement=0, sideMovement=0}}
local stat = {base=60, modifier=40, current=10}
local stance, firstPerson, current, plays, cancels = 0, false, false, 0, 0
local claimed, gait, right = nil, 'idle', nil
local keys = {start=0, ['loop start']=2, ['loop stop']=3, stop=5}
local woundKeys = {start=0, ['loop start']=2, ['loop stop']=4.8, stop=6.8}
local allKeys = {[magicka]=keys, [injured]=woundKeys,
    [braced]={start=0, ['loop start']=1, ['loop stop']=3.4, stop=4.4},
    [winded]={start=5, ['loop start']=6, ['loop stop']=8.4, stop=9.4}}
local looping, loopChanges = true, 0
local time = 0

package.loaded['openmw.self'] = self
package.loaded['openmw.types'] = {Player=player, NPC=npc, Actor={
    STANCE={Nothing=0, Weapon=1, Spell=2},
    stats={dynamic={magicka=function() return stat end, health=function() return hp end, fatigue=function() return fatigue end}},
    getStance=function() return stance end,
    isDead=function() return false end, canMove=function() return true end,
    isOnGround=function() return true end, isSwimming=function() return false end,
}}
package.loaded['openmw.camera'] = {MODE={FirstPerson=1}, getMode=function() return firstPerson and 1 or 2 end}
package.loaded['openmw.animation'] = {
    BONE_GROUP={LowerBody=0,Torso=1,LeftArm=2,RightArm=3}, BLEND_MASK={All=15,Torso=2,LeftArm=4,RightArm=8}, PRIORITY={Default=0,Movement=2},
    hasAnimation=function() return true end, hasGroup=function(_,n) return n==injured or n==magicka or n==braced or n==winded end,
    getActiveGroup=function(_,lane)
        if lane==3 and right then return right end
        return current and claimed[lane] and group or gait
    end,
    getCurrentTime=function(_,n) assert(current and n==group); return time end,
    getTextKeyTime=function(_,k) return assert(allKeys[group][k:match('^'..group..': (.+)$')]) end,
    setLoopingEnabled=function(_,n,b) assert(n~=magicka and current); looping=b; loopChanges=loopChanges+1 end,
    isPlaying=function(_,n) assert(n==group); return current end,
    cancel=function(_,n) assert(n==group and current); cancels=cancels+1; current=false end,
}
package.loaded['openmw.interfaces'] = {AnimationController={playBlendedAnimation=function(n,opts)
    group=n; looping=true
    local keys=allKeys[n]
    local arm = n==injured and 2 or 3
    local masks = {[braced]=15, [winded]=2, [injured]=6, [magicka]=10}
    assert(opts.autoDisable and opts.blendMask==masks[n])
    if opts.startKey=='start' then
        assert(opts.stopKey==(n~=magicka and 'stop' or 'loop stop') and opts.loops==2147483647)
    else
        assert(opts.startKey=='loop stop' and opts.stopKey=='stop' and opts.loops==0)
    end
    time=keys[opts.startKey]+(keys[opts.stopKey]-keys[opts.startKey])*opts.startPoint
    if n==braced then
        assert(opts.priority[0]==1 and opts.priority[1]>2 and opts.priority[2]>2 and opts.priority[3]>2)
    elseif n==winded then
        assert(opts.priority[1]>2 and opts.priority[0]==nil and opts.priority[2]==nil and opts.priority[3]==nil)
    else
        assert(opts.priority[0]==nil and opts.priority[1]>2 and opts.priority[arm]>2 and opts.priority[5-arm]==nil)
    end
    claimed = opts.priority
    assert(not current); current=true; plays=plays+1
end}}
local gesture = require(path)
local function tick() gesture.update(.25) end
tick(); assert(plays==0)
stat.current=9.99; stance=1; tick(); stance=2; tick(); assert(plays==0)
stance=0; right='spellcast'; tick(); assert(plays==0)
right=nil; firstPerson=true; tick(); assert(plays==0)
firstPerson=false; gait='walkforward'; tick(); assert(plays==1 and current)
for _=1,60 do
    time=time+.25
    if time>=keys['loop stop'] then time=keys['loop start'] end
    tick()
end
assert(plays==1 and current and time>=2 and time<3)
stat.current=10; tick(); assert(plays==2 and time==3)
time=4; stat.current=9; tick(); assert(plays==3 and math.abs(time-1)<1e-8)
time=.5; stat.current=11; tick(); assert(plays==4 and time==4.5)
current=false; tick(); assert(plays==4)
stat.current=8; gait='requiemchairidle'; tick(); assert(plays==4)
gait='idle'; tick(); assert(plays==5)
right='spellcast'; tick(); assert(not current)
right=nil; tick(); assert(current and plays==6)
stance=1; tick(); assert(not current)
stance=0; tick(); assert(plays==7)
current=false; tick(); assert(plays==8 and current)
gesture.reset(); tick(); assert(current and plays==9)
stat.modifier=-60; stat.current=0; tick(); assert(plays==9 and not current)
-- NPC local scripts cannot load the camera API.
self.type=npc; package.loaded[path]=nil; package.loaded['openmw.camera']=nil
package.preload['openmw.camera']=function() error('NPC camera access') end
gesture=require(path); stat.modifier=0; stat.current=5.9; tick(); assert(plays==10)
-- A wound takes precedence, with one upper-body animation at a time.
hp.current=10; time=2.5; tick(); assert(group==magicka and plays==10)
hp.current=9.9; tick(); assert(group==magicka and time==3)
current=false; tick(); assert(group==injured and plays==12)
for _=1,48 do time=2.5; tick(); assert(group==injured and plays==12) end
hp.current=10; tick(); assert(group==injured and time==2.5 and not looping and plays==12)
tick(); assert(loopChanges==1)
hp.current=2; time=4.2; tick(); assert(looping and loopChanges==2 and time==4.2)
hp.current=10; tick(); time=5.8; hp.current=3; tick()
assert(group==injured and math.abs(time-1)<1e-8 and looping)
time=3.1; hp.current=10; tick(); assert(not looping and time==3.1)
current=false; tick(); assert(group==magicka and plays==14)
-- HP alone, save/load, combat interrupts, and zero maximum.
gesture.reset(); stat.current=60; hp.current=4; stance=1; tick(); assert(not current)
stance=0; tick(); assert(current and group==injured)
time=1; hp.current=10; tick(); assert(math.abs(time-5.8)<1e-8)
hp.current=1; tick(); assert(math.abs(time-1)<1e-8)
gesture.reset(); tick(); assert(current and group==injured)
time=2.5; hp.modifier=-50; tick(); assert(time==2.5 and not looping)
current=false; tick(); assert(not current)
-- Drop below the threshold during a standing turn. Its direction and heading
-- bins may change while the wounded upper body keeps the same playback clock.
local standing = require('scripts.Requiem.source_turn_data').standing
local fast = require('scripts.Requiem.balance_config').movement.crouchWalkAnimation.fastTurn
local api = package.loaded['openmw.animation']
hp.modifier=50; hp.current=3; gait=standing.left.prefix..'4'
tick()
assert(current and group==injured, 'a wound must start during the turn')
local starts, stops = plays, cancels
for _,turn in ipairs({standing.left.prefix..'15', standing.left.prefix..'36', 'turnleft',
        'idle', standing.right.prefix..'4', standing.right.prefix..'36',
        fast.standingRight, fast.standingLeft, 'turnright', 'idle'}) do
    gait=turn; time=time+.25; local stamp=time
    tick()
    assert(current and plays==starts and cancels==stops and time==stamp, turn)
    assert(api.getActiveGroup(self,0)==turn and api.getActiveGroup(self,3)==turn, turn)
    assert(api.getActiveGroup(self,1)==injured and api.getActiveGroup(self,2)==injured, turn)
end
gait=standing.right.prefix..'8'; time=3.1; hp.current=10; tick()
assert(current and not looping and time==3.1)
stance=1; tick(); assert(not current, 'combat must still interrupt a turning gesture')
print('Health and Magicka thresholds, pose priority, hold, release, reversals and interruptions passed')

-- Stand with both hands supported, free the legs on the first input frame,
-- and replant only once native locomotion has actually finished.
stance=0; gait='idle'; hp.current=50; stat.current=60; fatigue.current=10
tick(); assert(not current)
fatigue.current=9.9; tick(); assert(current and group==braced)
local entryCount=plays; time=1.9; tick(); assert(plays==entryCount and time==1.9)
self.controls.movement=1; tick(); assert(current and group==winded)
gait='walkforward'; self.controls.movement=0; tick(); assert(group==winded)
gait='idle'; tick(); assert(group==braced)
time=1.9; fatigue.current=10; tick(); assert(not looping and time==1.9)
fatigue.current=2; tick(); assert(looping and time==1.9)
hp.current=1; tick(); assert(group==injured)

gesture.reset(); hp.current=50; fatigue.current=2; tick(); assert(group==braced)
time=1.9; fatigue.current=10; tick(); assert(not looping)
self.controls.movement=1; tick(); assert(not current, 'leave support on the first step after recovery')
