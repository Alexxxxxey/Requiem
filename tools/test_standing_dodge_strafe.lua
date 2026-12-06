-- Physical Dodge samples the running clock before it claims the body lanes.
local dodge = require('scripts.Requiem.standing_dodge')
local curves = require('scripts.Requiem.dodge_curves')
local mode, stance, outgoing, time, plays
local mask = {LowerBody=1,Torso=2,LeftArm=4,RightArm=8,All=15}
local anim = {
    BLEND_MASK=mask, BONE_GROUP={LowerBody=0,Torso=1}, PRIORITY={Hit=7},
    hasGroup=function() return true end,
    isPlaying=function(_,g) return plays[#plays][1]==g end,
    cancel=function(_,g) assert(plays[#plays][1]==g) end,
    getActiveGroup=function(_,lane) assert(lane==0) return outgoing end,
    getCurrentTime=function(_,g) assert(g==outgoing) return time end,
    getTextKeyTime=function(_,marker)
        local key=marker:match(': (.*)$')
        return ({start=8,['loop start']=10,['loop stop']=11})[key]
    end,
}
package.loaded['openmw.animation'] = anim
package.loaded['openmw.camera'] = {MODE={FirstPerson=1},getMode=function() return mode end}
package.loaded['openmw.types'] = {Actor={STANCE={Weapon=1},getStance=function() return stance end}}
package.loaded['openmw.interfaces'] = {AnimationController={playBlendedAnimation=function(group,options)
    plays[#plays+1] = {group,options}
end}}
local function start(name,group,clock)
    outgoing,time,plays=group,clock,{}
    local step={name=name,group='requiemdodge'..name,duration=29/30}
    dodge.show({},step,0)
    return step
end
mode,stance=3,1
for _,side in ipairs({'left','right'}) do
    for _,speed in ipairs({'walk','run'}) do
        local step=start(side,'requiemgroundshield'..speed..side,10.25)
        assert(step.strafeGroup=='requiemdodgestep'..'shield'..speed..side)
        assert(step.strafeKey=='phase16')
    end
    for _,gait in ipairs({'requiemgroundrun'..side,'requiemgroundrunstrafe'..side,'run'..side..'1h','run'..side..'2w',
        'requiemgroundwalk'..side,'requiemgroundwalkstrafe'..side,'walk'..side..'1h','walk'..side..'2w'}) do
        for _,clock in ipairs({8,9,10,10.25,10.999}) do
            local step=start(side,gait,clock)
            local stage=clock<10 and 'entry' or gait:find('walk',1,true) and 'walkphase' or 'phase'
            local index=clock<10 and (clock-8)*curves.strafeEntryIntervals/2
                or math.floor((clock-10)*curves.strafePhases+.5)%curves.strafePhases
            local key=stage..string.format('%02d',index)
            local family=gait:match('^requiem') and 'carry' or 'native'
            assert(#plays==2 and plays[1][1]=='requiemdodge'..side and plays[1][2].blendMask==12)
            assert(plays[2][1]=='requiemdodgestep'..family..side and plays[2][2].blendMask==3)
            assert(plays[2][2].startKey==key and plays[2][2].stopKey=='end'..key)
            dodge.show({},step,.2)
            assert(#plays==2,'sampled the outgoing clock again during the step')
            mode=1
            dodge.show({},step,step.duration/2)
            assert(#plays==3 and plays[3][2].startPoint==.5 and plays[3][2].blendMask==12)
            mode=3
            dodge.show({},step,step.duration*.75)
            assert(plays[5][2].startKey==key and plays[5][2].startPoint==.75)
        end
    end
    start(side,'requiemgroundidle',0)
    assert(#plays==2 and plays[2][2].startKey=='stance')
end
for _,direction in ipairs({'forward','backward'}) do
    for _,gait in ipairs({'walk','run'}) do
        start(direction,'requiemground'..gait..(direction=='forward' and 'forward' or 'back'),10)
        assert(#plays==1 and plays[1][1]=='requiemdodge'..direction and plays[1][2].blendMask==15)
        assert(plays[1][2].speed==1 and plays[1][2].startKey=='start' and plays[1][2].stopKey=='stop')
    end
end
-- Select the shield body and preserve the original first-person arms. The run
-- handoff, collision displacement and cooldown use the ordinary step clock.
local grip
package.loaded['scripts.Requiem.ground_carry_animation']={jumpCarry=function() return grip end}
package.loaded['scripts.Requiem.bed_motion']={actorScales=function() return 1,1 end}
package.loaded['openmw.util']={vector3=function(x,y,z) return {x=x,y=y,z=z} end}
local cfg=require('scripts.Requiem.balance_config').movement.dodge
local actor={rotation={getYaw=function() return 0 end},cell={id='test'},controls={}}
for _,dir in ipairs({'forward','backward','left','right'}) do
    actor.controls.movement=dir=='forward' and 1 or dir=='backward' and -1 or 0
    actor.controls.sideMovement=dir=='right' and 1 or dir=='left' and -1 or 0
    for _,state in ipairs({{1,'shield'},{1,'bow'},{1,'armed'},{1,'hh'},{1,false},{0,'shield'},{0,'bow'}}) do
        stance,grip=unpack(state)
        local step=dodge.start(actor,cfg)
        local fitted=stance==1 and (grip=='shield' or grip=='bow') and actor.controls.movement~=0
        local group=(fitted and 'requiemdodge'..grip or stance==1 and grip=='armed' and 'requiemdodgesword' or stance==1 and grip=='hh' and 'requiemdodgehh' or 'requiemdodge')..dir
        assert(step.group==group and step.distance==cfg.distance[dir])
        assert(step.runResumeTime==cfg.runResumeFrame[dir]/curves.fps)
        if fitted then
            mode,plays=3,{}
            dodge.show(actor,step,0)
            mode=1
            dodge.show(actor,step,step.duration*.5)
            assert(plays[1][1]==group and plays[1][2].blendMask==15)
            assert(plays[2][1]=='requiemdodge'..dir and plays[2][2].startPoint==.5 and plays[2][2].blendMask==12)
            mode=3
            dodge.show(actor,step,step.duration*.75)
            assert(plays[3][1]==group and math.abs(plays[3][2].startPoint-.75)<1e-8)
        end
    end
end
mode,stance=3,0
start('right','runright',10)
assert(#plays==1 and plays[1][2].blendMask==15)
print('PASS: Walk and Run share directional Dodges, side support, cycle seam and view changes')
