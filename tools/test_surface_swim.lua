-- Model only the engine boundary. Keep the native stroke alive on its own clock.
local cfg = require('scripts.Requiem.balance_config').movement.surfaceSwimAnimation
local player = {scale=1, cell={hasWater=true, waterLevel=100}, position={z=-20},
    controls={pitchChange=0,use=0}, ATTACK_TYPE={NoAttack=0}}
local pitch, firstPerson, stance, swimming, mobile = 0, false, 0, true, true
local thrust, thrustOptions, vetoThrust
local native, upper, right = 'swimwalkforward', nil, nil
local arms, grip, vetoArm, item, companionIdle
local active, plays, available, veto, rate = nil, 0, true, false, .75
local height = {male=1, female=.95}
local record = {race='model', isMale=true}
local actor = {STANCE={Nothing=0,Weapon=1,Spell=2}, EQUIPMENT_SLOT={CarriedRight=16,CarriedLeft=17},
    getEquipment=function(_,slot) if slot==16 then return item end end, canMove=function() return mobile end,
    isSwimming=function() return swimming end, getStance=function() return stance end}
player.rotation = {getPitch=function() return math.rad(pitch) end}
package.loaded['openmw.self'] = player
package.loaded['openmw.core'] = {getGMST=function() return .9 end, isWorldPaused=function() return false end}
package.loaded['scripts.Requiem.weapon_specializations'] = {forWeaponType=function(kind) return kind=='melee' and {} or kind=='sword' and {skill='onehanded'} or nil end}
package.loaded['openmw.types'] = {Actor=actor, Weapon={objectIsInstance=function(it) return it.weapon end,
    record=function(it) return it end}, NPC={
    record=function() return record end, races={records={model={height=height}}}}}
local mode, extra, orbit = 2, 0, 0
package.loaded['openmw.camera'] = {MODE={FirstPerson=1,ThirdPerson=2,Preview=3},
    getMode=function() return firstPerson and 1 or mode end,
    getExtraPitch=function() return extra end, setExtraPitch=function(v) extra=v end,
    getPitch=function() return orbit end, setPitch=function(v) orbit=v end}
local anim = {BONE_GROUP={LowerBody=1,Torso=2,LeftArm=3,RightArm=4},
    BLEND_MASK={LowerBody=1,Torso=2,LeftArm=4,RightArm=8}, PRIORITY={Movement=5,Weapon=7}}
function anim.hasAnimation() return true end
function anim.hasGroup() return available end
function anim.hasBone() return false end
function anim.getActiveGroup(_, lane)
    if lane==4 then return right or grip or (arms and arms.mask==12 and arms.group) or native end
    if lane==3 then return (arms and arms.group) or native end
    if lane==2 and upper then return upper end
    return active and active.group or native
end
function anim.isPlaying(_, name)
    return name==thrust or name==native or (upper and name==upper) or (companionIdle and name=='idleswim') or grip==name
        or active and active.group==name or arms and arms.group==name
end
function anim.getCurrentTime() return 105 end
function anim.getTextKeyTime(_, key)
    if key:find('equip ') and not key:find('^weapontwowide:') then return nil end
    return key:match(' start$') and 104 or 106
end
function anim.getSpeed() return rate end
function anim.setSpeed(_, name, speed)
    local state = name==active.group and active or arms
    assert(name==state.group)
    state.speed=speed
end
function anim.cancel(_, name)
    if thrust and name==thrust then thrust=nil
    elseif grip and name==grip then grip=nil
    elseif active and name==active.group then active=nil
    elseif arms and name==arms.group then arms=nil
    else error('only the owned surface clips may be cancelled') end
end
package.loaded['openmw.animation'] = anim
local prefix = 'requiemsurface'
local function play(name, options)
    if name:match('^requiemswimthrust') then
        assert(options.blendMask==8 and options.priority[4]==7 and not options.priority[2])
        if not vetoThrust then thrust,thrustOptions=name,options end
        return
    end
    if name=='requiemswimcarry' or name=='requiemswimswordcarry' or name=='requiemswimfistcarry' then
        assert(options.blendMask==8 and options.priority[4]==5 and not options.priority[3] and options.forceLoop)
        grip=name; return
    end
    assert(options.startPoint==.5 and options.forceLoop)
    if options.blendMask==3 then
        assert(name==prefix..native and options.priority[1]==5 and options.priority[2]==5)
        assert(not options.priority[3] and not options.priority[4])
        if not veto then active={group=name,speed=options.speed}; plays=plays+1 end
    else
        assert(options.blendMask==(grip and 4 or 12) and name==prefix..'arms'..native)
        assert(options.priority[3]==5 and options.priority[4]==(not grip and 5 or nil) and not options.priority[1])
        if not vetoArm then arms={group=name,speed=options.speed,mask=options.blendMask} end
    end
end
package.loaded['openmw.interfaces'] = {AnimationController={playBlendedAnimation=play}}
local owner = require('scripts.Requiem.surface_swim_animation').new(cfg)
local function expect(on)
    owner.update()
    if on then assert(active and arms and active.group==prefix..native and arms.group==prefix..'arms'..native)
    else assert(not active and not arms) end
end

expect(true)
local count = plays
rate=0; expect(true); assert(active.speed==0 and arms.speed==0)
rate=1.4; expect(true); assert(active.speed==rate and plays==count)
for _, speed in ipairs({'walk','run'}) do
    for _, dir in ipairs({'forward','back','left','right'}) do
        native='swim'..speed..dir; expect(true)
    end
end
right='spellhand'; expect(true); right=nil
upper='knockdown'; expect(false); upper=nil
native='requiemdive_swimrunforward'; expect(false)
native='idleswim'; expect(false)
native='swimrunforward'; expect(true)
pitch=cfg.divePitchDegrees-.1; expect(true)
prefix='requiemdeep'; pitch=cfg.divePitchDegrees+.1; expect(true)
pitch=cfg.enterPitchDegrees+.1; expect(true)
prefix='requiemsurface'; pitch=cfg.enterPitchDegrees-.1; expect(true)
player.position.z=-24; expect(true)
prefix='requiemdeep'; player.position.z=-26; expect(true)
native='swimwalkleft'; expect(false)
native='swimwalkforward'; expect(true)
pitch=-65; expect(true)
player.position.z=-23; expect(true)
prefix='requiemsurface'; player.position.z=-20; expect(true)
firstPerson=true; expect(false); firstPerson=false; expect(true)
stance=1; expect(true); assert(grip=='requiemswimfistcarry' and arms.mask==4); stance=0; expect(true)
-- Drawing and sheathing in the middle of a stroke preserves its native phase.
item={weapon=true,type='melee'}; stance=1; expect(true); assert(grip and arms.mask==4)
item.type='sword'; expect(true); assert(grip=='requiemswimswordcarry')
item.type='melee'; expect(true); assert(grip=='requiemswimcarry')
companionIdle=true; native='swimwalkright'; expect(true); assert(grip and arms.mask==4)
companionIdle=false
right='weapontwohand'; expect(true); assert(anim.getActiveGroup(nil,4)==right); right=nil
native='idleswim'; expect(false); assert(grip and owner.isActive())
native='swimturnleft'; expect(false); assert(grip)
player.position.z=-65; native='swimwalkleft'; expect(false); assert(grip)
native='swimrunforward'; prefix='requiemdeep'; expect(true); assert(grip and arms.mask==4)
upper='hit3'; expect(false); assert(not grip); upper=nil; expect(true)
firstPerson=true; expect(false); assert(not grip); firstPerson=false; expect(true)
item.type='bow'; expect(false); assert(not grip)
item.type='melee'; stance=2; expect(false); assert(not grip)
stance=1; expect(true); owner.stop(); assert(not grip and not owner.isActive())
stance=0; player.position.z=-20; prefix='requiemsurface'; expect(true); assert(not grip and arms.mask==12)
mobile=false; expect(false); mobile=true; expect(true)
swimming=false; expect(false); swimming=true; expect(true)
player.cell.hasWater=false; expect(false); player.cell.hasWater=true
available=false; expect(false); available=true
veto=true; expect(false); veto=false
vetoArm=true; expect(false); vetoArm=false; expect(true)
owner.stop(); assert(not active)
-- Taller male and shorter female caps in a non-zero water level cell; an
-- instance scale applies once, independently of interior/exterior navigation.
height.male=1.08; player.scale=1.2
player.position.z=player.cell.waterLevel-133*.9*1.08*1.2-1; expect(true)
owner.stop(); record.isMale=false
prefix='requiemdeep'; expect(true); prefix='requiemsurface'
player.position.z=player.cell.waterLevel-133*.9*.95*1.2; expect(true)
owner.stop()
-- A coupled camera keeps its look angle across speed and stance changes. Native
-- orbit controls supply an absolute pitch target of their own each frame.
local function close(a,b) assert(math.abs(a-b)<1e-6, ('expected %.4f, got %.4f'):format(b,a)) end
local function look(delta, expectedBody, expectedOffset)
    extra=math.rad(1.5) -- an independent camera effect set after the native tick
    owner.cameraTick()
    player.controls.pitchChange=math.rad(delta)
    owner.updateLook()
    pitch=pitch+math.deg(player.controls.pitchChange)
    close(pitch,expectedBody)
    close(math.deg(extra),1.5+expectedOffset)
end
local limit = -cfg.maxUpwardPitchDegrees
pitch=0; native='swimwalkforward'; expect(true)
look(-80,limit,-80-limit)
close(math.deg(owner.savedLook()),-80)
native='swimrunforward'; stance=1; expect(true)
look(0,limit,-80-limit)
upper='weapontwowide'; expect(false); look(0,limit,-80-limit); upper=nil; expect(true)
look(-40,limit,-90-limit) -- looking past vertical must not accumulate invisible input
look(7,limit,-83-limit)
look(100,17,0); prefix='requiemdeep'; expect(true)
player.position.z=-160; look(-80,-63,0); expect(true)
player.position.z=player.cell.waterLevel-133*.9*.95*1.2
prefix='requiemsurface'; expect(true); look(0,limit,-63-limit)
player.controls.use=1; look(0,-63,0); player.controls.use=0; look(0,limit,-63-limit)
firstPerson=true; look(0,-63,0); expect(false); firstPerson=false; expect(true)
look(0,limit,-63-limit); orbit=math.rad(limit); mode=3
look(0,limit,0); close(math.deg(orbit),-63)
look(-63-limit,limit,0); close(math.deg(orbit),-63)
mode=2; look(-50-limit,limit,-50-limit)
native='idleswim'; expect(false); look(0,-50,0); assert(not owner.savedLook())
native='swimwalkleft'; expect(true); look(-12,-62,0)
owner.stop()
print('PASS forward surface look: both speeds, full camera range, dive and ascent, orbit, POV, attack and idle release')
print('PASS surface Swim: native phase, both speeds and four directions, depth/pitch hysteresis, race/scale, dive/idle/armed/camera/shore, veto and cleanup')

-- Visual keys never deliver damage. Match the time left on the native release
-- including the partial starting point. Preserve native animation on a veto.
local timings = {['thrust max attack']=3,['thrust hit']=3.4,['ready']=.25,['reach']=.5,
    ['thrust medium follow start']=4,['thrust medium follow stop']=4.5,['stop']=1}
local originalTime=anim.getTextKeyTime
function anim.getTextKeyTime(actor,key)
    if key:match('^weapononehand:') or key:match('^requiemswimthrust') then
        return timings[key:match(': (.*)')]
    end
    return originalTime(actor,key)
end
local function strike()
    return owner.showThrust('weapononehand', {startKey='thrust max attack',stopKey='thrust hit',speed=2,startPoint=.5})
end
stance=1; item.type='melee'; native='swimwalkforward'; expect(true)
assert(strike() and thrust:match('walkweapon') and thrustOptions.startKey=='ready' and thrustOptions.stopKey=='reach')
close(thrustOptions.speed,2.5)
local strikeGroup=thrust
assert(owner.showThrust('weapononehand',{startKey='thrust medium follow start',stopKey='thrust medium follow stop'}))
assert(thrust==strikeGroup and thrustOptions.startKey=='reach' and thrustOptions.stopKey=='stop')
owner.stop(); assert(not thrust)
native='swimwalkleft'; assert(not strike())
native='swimwalkforward'; firstPerson=true; assert(not strike()); firstPerson=false
swimming=false; assert(not strike()); swimming=true
vetoThrust=true; assert(not strike() and not thrust)

-- Hold the same camera angle, gait and stroke clock. Changing only vertical
-- displacement must change the selected arm trajectory, including at the cap.
vetoThrust=false; owner.stop()
local positions={}
local function position(y,z) return setmetatable({x=0,y=y,z=z},positions) end
positions.__sub=function(a,b) return position(a.y-b.y,a.z-b.z) end
positions.__index={length=function(v) return math.sqrt(v.y*v.y+v.z*v.z) end}
player.rotation.inverse=function()
    return setmetatable({}, {__mul=function(_,v) return v end})
end
player.position=position(0,-220); prefix='requiemdeep'; expect(true)
local function measuredPitch(y,z)
    player.position=position(y,z); expect(true); assert(strike())
    return tonumber(thrust:match('weapon(%d+)x'))
end
local up=measuredPitch(4,-218)
local flat=measuredPitch(8,-218)
local down=measuredPitch(12,-220)
assert(up>flat and flat>down)
owner.stop()
print('PASS forward swimming thrust: measured travel, native phase duration, visual-only right arm, return, veto, land, strafe and first person')
