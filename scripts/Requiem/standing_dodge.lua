-- One physical step on the original FBX clock. The movement owner pays and
-- times it; OpenMW resolves the requested ground travel against collisions.
local curves = require('scripts.Requiem.dodge_curves')
local M = {}

-- Save/load clamps only the remaining cooldown. A saved step itself ends.
local longest = 0
for _,samples in pairs(curves) do
    if type(samples)=='table' then longest=math.max(longest,(#samples-1)/curves.fps) end
end
M.maxDuration = longest

function M.duration(name)
    return (#curves[name]-1)/curves.fps
end

local function progress(curve, time)
    local frame = math.max(0, math.min(#curve-1, time*curves.fps))
    local i = math.min(math.floor(frame)+1,#curve-1)
    return curve[i] + (frame-i+1)*(curve[i+1]-curve[i])
end

function M.start(actor, cfg)
    local forward, side = actor.controls.movement, actor.controls.sideMovement
    local length = math.sqrt(forward*forward+side*side)
    if length==0 or not actor.cell then return nil end
    local name
    if math.abs(forward) >= math.abs(side) then
        name = forward >= 0 and 'forward' or 'backward'
    else
        name = side >= 0 and 'right' or 'left'
    end
    local util = require('openmw.util')
    local yaw = actor.rotation:getYaw()
    local sin, cos = math.sin(yaw), math.cos(yaw)
    local direction = util.vector3((side*cos+forward*sin)/length, (forward*cos-side*sin)/length, 0)
    local _, width = require('scripts.Requiem.bed_motion').actorScales(actor)
    local peak = 0
    local curve = curves[name]
    for i=2,#curve do
        peak = math.max(peak, curve[i]-curve[i-1])
    end
    local distance = cfg.distance[name]*width
    local group = 'requiemdodge'..name
    local Actor = require('openmw.types').Actor
    if Actor.getStance(actor)==Actor.STANCE.Weapon then
        local carry=require('scripts.Requiem.ground_carry_animation').jumpCarry()
        if carry=='hh' then
            group='requiemdodgehh'..name
        elseif carry=='armed' then
            group='requiemdodgesword'..name
        elseif (carry=='shield' or carry=='bow') and (name=='forward' or name=='backward') then
            group='requiemdodge'..carry..name
        end
    end
    return {
        name=name, group=group, duration=M.duration(name),
        runResumeTime=cfg.runResumeFrame[name]/curves.fps,
        distance=distance, peakSpeed=peak*curves.fps*distance, curve=curve,
        direction=direction, origin=actor.position, cell=actor.cell.id, magnitude=0,
    }
end

-- Read the outgoing lower-body clock before the base Dodge takes its lanes.
local function strafeTake(actor, step, anim)
    if step.name~='left' and step.name~='right' then return end
    local Actor=require('openmw.types').Actor
    if Actor.getStance(actor)~=Actor.STANCE.Weapon then return end
    local lower=anim.getActiveGroup(actor,anim.BONE_GROUP.LowerBody)
    if not lower then return end
    local suffix=step.name
    if lower=='requiemgroundidle' or lower=='idlehh' and step.group=='requiemdodgehh'..suffix then
        return 'requiemdodgestepcarry'..suffix,'stance'
    end
    local kind
    local walking=lower:find('walk',1,true)~=nil
    local gait=walking and lower:gsub('walk','run',1) or lower
    if step.group=='requiemdodgehh'..suffix and gait:sub(-2)=='hh' then
        gait=gait:sub(1,-3)
        if gait=='run'..suffix then gait='requiemground'..gait end
    end
    local native='run'..suffix
    if gait=='requiemgroundshieldrun'..suffix then
        kind=walking and 'shieldwalk' or 'shieldrun'
    elseif gait=='requiemgroundrun'..suffix or gait=='requiemgroundrunstrafe'..suffix then
        kind='carry'
    elseif gait==native or gait==native..'1h' or gait==native..'2w'
        or gait==native..'2c' or gait==native..'hh' then
        kind='native'
    else return end
    local now=anim.getCurrentTime(actor,lower)
    local start=anim.getTextKeyTime(actor,lower..': start')
    local a=anim.getTextKeyTime(actor,lower..': loop start')
    local b=anim.getTextKeyTime(actor,lower..': loop stop')
    if not now or start<0 or now<start or a<start or b<=a then return end
    local key
    local cycleKey=walking and kind~='shieldwalk' and 'walkphase%02d' or 'phase%02d'
    if now<a and a>start then
        local i=math.max(0,math.floor((now-start)/(a-start)*curves.strafeEntryIntervals+.5))
        key=i<curves.strafeEntryIntervals and string.format('entry%02d',i) or string.format(cycleKey,0)
    else
        local i=math.floor((now-a)/(b-a)*curves.strafePhases+.5)%curves.strafePhases
        key=string.format(cycleKey,i)
    end
    return 'requiemdodgestep'..kind..suffix,key
end

function M.show(actor, step, elapsed)
    local anim = require('openmw.animation')
    local camera = require('openmw.camera')
    local first = camera.getMode()==camera.MODE.FirstPerson
    if step.firstPerson == first then return end
    -- The shield fit replaces the visible stance in third person. The view
    -- keeps its authored Dodge arms and the existing left-hand shield grip.
    local group = first and 'requiemdodge'..step.name or step.group
    if not anim.hasGroup(actor,group) then return end
    if step.playingGroup and step.playingGroup~=group and anim.isPlaying(actor,step.playingGroup) then
        anim.cancel(actor,step.playingGroup)
    end
    step.playingGroup = group
    if step.firstPerson==nil then step.strafeGroup,step.strafeKey=strafeTake(actor,step,anim) end
    step.firstPerson = first
    local layered=not first and step.strafeGroup and anim.hasGroup(actor,step.strafeGroup)
    local mask,bones=anim.BLEND_MASK,anim.BONE_GROUP
    local play=require('openmw.interfaces').AnimationController.playBlendedAnimation
    local point=math.min(1,elapsed/step.duration)
    play(group,{
        -- Above the gait, below the native weapon, guard and knockdown actions.
        priority=anim.PRIORITY.Hit,
        blendMask=(first or layered) and mask.LeftArm+mask.RightArm or mask.All,
        startKey='start',stopKey='stop',startPoint=point,
        speed=1,loops=0,autoDisable=true})
    if layered then
        play(step.strafeGroup,{priority={[bones.LowerBody]=anim.PRIORITY.Hit,[bones.Torso]=anim.PRIORITY.Hit},
            blendMask=mask.LowerBody+mask.Torso,
            startKey=step.strafeKey,stopKey='end'..step.strafeKey,startPoint=point,
            speed=1,loops=0,autoDisable=true})
    end
end

function M.drive(actor, step, elapsed, dt, runSpeed)
    if dt<=0 then return end
    local travel = (actor.position-step.origin):dot(step.direction)
    -- Input and the native Speed adapter reach physics on subsequent ticks.
    -- Lead the sampled velocity by a tick and gently correct position error.
    local lead = elapsed+dt
    local due = progress(step.curve,lead)*step.distance
    local speed = math.max(0,(progress(step.curve,lead+dt)*step.distance-due)/dt)
    local correction = (due-travel)*curves.fps/4
    local requested = math.max(0,math.min(2*speed,speed+correction))
    step.magnitude = math.min(1,requested/math.max(1,runSpeed))
end

function M.axes(actor, step)
    local yaw = actor.rotation:getYaw()
    local sin, cos = math.sin(yaw), math.cos(yaw)
    local d = step.direction
    return d.x*sin+d.y*cos, d.x*cos-d.y*sin
end

function M.apply(actor, step)
    local forward, side = M.axes(actor,step)
    actor.controls.sideMovement = side*step.magnitude
    actor.controls.movement = forward*step.magnitude
    actor.controls.run = true
    actor.controls.jump = false
end

function M.inputFrame(actor, step, threshold)
    -- OpenMW has just resolved this frame's axes, including always-run,
    -- auto-move and camera-relative steering. The Dodge overwrites them below.
    local controls = actor.controls
    local forward, side = controls.movement, controls.sideMovement
    if controls.run and not controls.sneak and forward*forward + side*side > threshold*threshold then
        step.runForward, step.runSide = forward, side
    else
        step.runForward, step.runSide = nil, nil
    end
    M.apply(actor, step)
end

function M.stop(actor, step)
    local anim = require('openmw.animation')
    if not anim.hasAnimation(actor) then return end
    if step.playingGroup and anim.isPlaying(actor,step.playingGroup) then anim.cancel(actor,step.playingGroup) end
    if step.strafeGroup and anim.isPlaying(actor,step.strafeGroup) then anim.cancel(actor,step.strafeGroup) end
end

return M
