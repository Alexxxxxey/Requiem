-- Two complementary movement masks preserve the underlying native Swim clock.
-- The body and arm clips sample one KF at the same phase and speed.
local animation = require('openmw.animation')
local camera = require('openmw.camera')
local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local Actor = types.Actor
local swimDepth = require('scripts.Requiem.swim_depth')
local controller = require('openmw.interfaces').AnimationController
local melee = require('scripts.Requiem.weapon_specializations')

local bones = animation.BONE_GROUP
local mask = animation.BLEND_MASK
local movement = animation.PRIORITY.Movement
local bodyPriority = {[bones.LowerBody]=movement, [bones.Torso]=movement}
local armPriority = {[bones.LeftArm]=movement, [bones.RightArm]=movement}
local leftPriority = {[bones.LeftArm]=movement}
local rightPriority = {[bones.RightArm]=movement}
local strikePriority = {[bones.RightArm]=animation.PRIORITY.Weapon}
local groups = {}
local restingGroups = {idleswim=true, swimturnleft=true, swimturnright=true}
for _, speed in ipairs({'walk', 'run'}) do
    for _, direction in ipairs({'forward', 'back', 'left', 'right'}) do
        local native = 'swim' .. speed .. direction
        groups[native] = true
    end
end

local M = {}
function M.new(cfg)
    local active, arms, source, playback, leftOnly, holding
    local enterPitch, divePitch = math.rad(cfg.enterPitchDegrees), math.rad(cfg.divePitchDegrees)
    local minPitch = -math.rad(cfg.maxUpwardPitchDegrees)
    local changingGrip, lookOffset, appliedOffset = false, 0, 0
    local thrust, thrustSource, previousPosition, travel

    local function stopThrust()
        if thrust and animation.hasAnimation(self) and animation.isPlaying(self, thrust) then
            animation.cancel(self, thrust)
        end
        thrust, thrustSource = nil, nil
    end
    local function forwardGait()
        local lower = animation.getActiveGroup(self, bones.LowerBody)
        local gait = lower == active and source or lower
        if gait == 'swimrunforward' and animation.isPlaying(self, gait) then return 'run' end
        if gait == 'swimwalkforward' and animation.isPlaying(self, gait) then return 'walk' end
    end
    local function aimedPose(gait, duration, gripType)
        local native = 'swim'..gait..'forward'
        local layer = active == 'requiemsurface'..native and 'surface' or 'deep'
        local cycle = layer == 'surface' and active or native
        local start = animation.getTextKeyTime(self, cycle..': loop start')
        local stop = animation.getTextKeyTime(self, cycle..': loop stop')
        local clock = animation.getCurrentTime(self, cycle)
        local x, y, z = 0, 1, 0
        if travel then
            local v = self.rotation:inverse() * travel
            x, y, z = v.x, v.y, v.z
        end
        if clock and clock >= 0 and start and stop and stop > start then
            local rig = animation.hasBone(self, 'Bip01 Tail') and 'xbase_animkna' or 'xbase_anim'
            local frames = require('scripts.Requiem.swim_thrust_frames')[rig][layer..gait]
            local atHit = clock + duration * animation.getSpeed(self, cycle)
            local phase = math.max(0, atHit - start) / (stop - start)
            local basis = frames[math.floor(phase*#frames+.5) % #frames + 1]
            -- Express travel in the shoulder frame used to author the arm clip.
            x, y, z = basis[1]*x + basis[2]*y + basis[3]*z,
                      basis[4]*x + basis[5]*y + basis[6]*z,
                      basis[7]*x + basis[8]*y + basis[9]*z
        end
        -- These bins address authored rig poses in build_swim_thrust.py.
        local yaw = math.deg(math.atan2(x, y))
        local pitch = math.deg(math.atan2(z, math.sqrt(x*x + y*y)))
        yaw = math.max(-45, math.min(45, 15*math.floor(yaw/15+.5)))
        pitch = 10*math.floor(pitch/10+.5)
        return 'requiemswimthrust'..gait..gripType..(pitch+90)..'x'..(yaw+45)
    end
    local function showThrust(group, options)
        if camera.getMode() == camera.MODE.FirstPerson or not Actor.isSwimming(self)
            or not Actor.canMove(self) or Actor.getStance(self) ~= Actor.STANCE.Weapon then return false end
        local gait = forwardGait()
        if not gait then return false end
        local first, last = options.startKey or options.startkey, options.stopKey or options.stopkey
        local a, b
        if last:match(' max attack$') then a, b = 'start', 'ready'
        elseif last == 'thrust hit' then a, b = 'ready', 'reach'
        elseif last:match(' follow stop$') then a, b = 'reach', 'stop'
        else return false end
        local start = animation.getTextKeyTime(self, group .. ': ' .. first)
        local stop = animation.getTextKeyTime(self, group .. ': ' .. last)
        if not start or not stop or start < 0 or stop <= start then return false end
        local offset = options.startPoint or options.startpoint or 0
        local speed = options.speed or 1
        if speed <= 0 or offset >= 1 then return false end
        local duration = (stop-start) * (1-offset) / speed
        local gripType = group == 'handtohand' and 'fist' or 'weapon'
        local wanted = a == 'reach' and thrustSource == group and thrust or aimedPose(gait, duration, gripType)
        if not animation.hasGroup(self, wanted) then return false end
        local t0 = animation.getTextKeyTime(self, wanted .. ': ' .. a)
        local t1 = animation.getTextKeyTime(self, wanted .. ': ' .. b)
        if not t0 or not t1 or t0 < 0 or t1 <= t0 then return false end
        stopThrust()
        controller.playBlendedAnimation(wanted, {priority=strikePriority, blendMask=mask.RightArm,
            startKey=a, stopKey=b, speed=(t1-t0)/duration, autoDisable=true})
        if not animation.isPlaying(self, wanted) then return false end
        thrust, thrustSource = wanted, group
        return true
    end

    local function applyLookOffset(offset)
        if offset ~= appliedOffset then
            camera.setExtraPitch(camera.getExtraPitch() + offset - appliedOffset)
            appliedOffset = offset
        end
    end
    local function updateLook()
        if core.isWorldPaused() then return end
        local forward = changingGrip or active == 'requiemsurfaceswimwalkforward' or active == 'requiemsurfaceswimrunforward'
        if not forward and lookOffset == 0 and appliedOffset == 0 then return end
        local mode = camera.getMode()
        local coupled = mode == camera.MODE.ThirdPerson
        local controls = self.controls
        if mode == camera.MODE.Preview and lookOffset ~= 0 then
            -- An orbit entered from coupled view starts at the displayed elevation.
            camera.setPitch(camera.getPitch() + lookOffset)
        end
        if not forward or mode == camera.MODE.FirstPerson or controls.use ~= self.ATTACK_TYPE.NoAttack then
            if lookOffset ~= 0 then
                controls.pitchChange = controls.pitchChange + lookOffset
            end
            lookOffset = 0
        else
            local pitch = self.rotation:getPitch()
            local wanted = pitch + controls.pitchChange + (coupled and lookOffset or 0)
            local body = math.max(minPitch, wanted)
            if wanted < minPitch or lookOffset ~= 0 then controls.pitchChange = body - pitch end
            -- Preview (including 360° movement) already has an independent camera.
            lookOffset = coupled and math.max(-math.pi / 2, wanted) - body or 0
        end
        applyLookOffset(lookOffset)
    end
    local function stopStroke()
        if active and animation.hasAnimation(self) then
            animation.cancel(self, active)
            animation.cancel(self, arms)
        end
        active, arms, source, playback, leftOnly = nil, nil, nil, nil, nil
    end
    local function stopLocomotion()
        changingGrip = false
        stopStroke()
        if holding and animation.hasAnimation(self) then animation.cancel(self, holding) end
        holding = nil
    end
    local function stop()
        previousPosition, travel = nil, nil
        stopThrust()
        stopLocomotion()
    end
    local function carryGrip()
        local weapon = Actor.getEquipment(self, Actor.EQUIPMENT_SLOT.CarriedRight)
        if not weapon and not Actor.getEquipment(self, Actor.EQUIPMENT_SLOT.CarriedLeft) then
            return 'requiemswimfistcarry'
        end
        local profile = weapon and types.Weapon.objectIsInstance(weapon)
            and melee.forWeaponType(types.Weapon.record(weapon).type)
        if profile then
            if profile.skill=='onehanded' and not Actor.getEquipment(self,Actor.EQUIPMENT_SLOT.CarriedLeft) then
                return 'requiemswimswordcarry'
            end
            return 'requiemswimcarry'
        end
    end
    local function underlyingStroke()
        if source and animation.isPlaying(self, source) then return source end
        -- A direction or speed change replaces the native Movement state even
        -- while the four visible lanes are still finishing our previous pose.
        for name in pairs(groups) do
            if animation.isPlaying(self, name) then return name end
        end
        for _, name in ipairs({'swimturnleft', 'swimturnright', 'idleswim'}) do
            if animation.isPlaying(self, name) then return name end
        end
    end
    local function update()
        if core.isWorldPaused() then return end
        local cell = self.cell
        if not cell or not cell.hasWater or not Actor.isSwimming(self) or not Actor.canMove(self)
            or camera.getMode() == camera.MODE.FirstPerson
            or not animation.hasAnimation(self) then
            stop()
            return
        end
        local stance = Actor.getStance(self)
        local position = self.position
        if previousPosition and position ~= previousPosition then
            local delta = position - previousPosition
            -- Ignore teleports. Use actual displacement to include OpenMW's
            -- upward swim correction and the surface height cap.
            travel = delta:length() < 256 and delta or nil
        end
        previousPosition = position
        if thrust and (not animation.isPlaying(self, thrustSource) or not forwardGait()
            or stance ~= Actor.STANCE.Weapon) then stopThrust() end
        local grip = stance == Actor.STANCE.Weapon and carryGrip()
        local armed = not not grip
        if stance ~= Actor.STANCE.Nothing and not armed then stopLocomotion(); return end
        local maxDepth = swimDepth(self)
        local wasAtSurface = changingGrip or source and active == 'requiemsurface' .. source
        changingGrip = false
        local margin = wasAtSurface and cfg.exitDepthMargin or cfg.enterDepthMargin
        local atSurface = cell.waterLevel - self.position.z <= maxDepth + margin
            and self.rotation:getPitch() < (wasAtSurface and divePitch or enterPitch)

        local lower = animation.getActiveGroup(self, bones.LowerBody)
        local torso = animation.getActiveGroup(self, bones.Torso)
        local native = lower
        if active and lower == active then
            native = underlyingStroke()
        end
        local resting = restingGroups[native]
        local forward = native == 'swimwalkforward' or native == 'swimrunforward'
        if (not groups[native] and not resting) or (torso ~= native and torso ~= active) or not animation.isPlaying(self, native) then
            stop()
            -- Drawing or stowing a weapon temporarily takes the torso lane.
            -- Keep the forward heading through those keys, even between strokes.
            if atSurface and forward and torso and animation.isPlaying(self, torso) then
                local key = torso .. (armed and ': equip ' or ': unequip ')
                local time = animation.getCurrentTime(self, torso)
                local first = animation.getTextKeyTime(self, key .. 'start')
                local last = animation.getTextKeyTime(self, key .. 'stop')
                changingGrip = time and first and last and time >= first and time <= last
            end
            return
        end
        if holding and holding~=grip then
            animation.cancel(self, holding)
            holding=nil
        end
        if armed then
            if not animation.isPlaying(self, grip) then
                if not animation.hasGroup(self, grip) then stop(); return end
                controller.playBlendedAnimation(grip, {priority=rightPriority, blendMask=mask.RightArm,
                    startKey='start', stopKey='stop', forceLoop=true, loops=2147483647, autoDisable=true})
            end
            holding = animation.isPlaying(self, grip) and grip
            if not holding then stop(); return end
        end
        if resting or (not atSurface and not forward) then stopStroke(); return end
        local prefix = atSurface and 'requiemsurface' or 'requiemdeep'
        local wanted = prefix .. native
        local speed = animation.getSpeed(self, native)
        if wanted == active and leftOnly == armed and animation.isPlaying(self, active) and animation.isPlaying(self, arms) then
            if speed ~= playback then
                animation.setSpeed(self, active, speed)
                animation.setSpeed(self, arms, speed)
                playback = speed
            end
            return
        end
        stopStroke()
        local wantedArms = prefix .. 'arms' .. native
        if not animation.hasGroup(self, wanted) or not animation.hasGroup(self, wantedArms) then return end
        local first = animation.getTextKeyTime(self, native .. ': start')
        local last = animation.getTextKeyTime(self, native .. ': stop')
        local time = animation.getCurrentTime(self, native)
        if not time or not first or not last or time < first or last <= first then return end
        local phase = math.max(0, math.min(1, (time-first)/(last-first)))
        local function play(group, priority, lanes)
            controller.playBlendedAnimation(group, {
                priority=priority, blendMask=lanes, startKey='start', stopKey='stop',
                startPoint=phase, speed=speed, autoDisable=true, forceLoop=true, loops=2147483647,
            })
            return animation.isPlaying(self, group)
        end
        if play(wanted, bodyPriority, mask.LowerBody + mask.Torso) then
            if play(wantedArms, armed and leftPriority or armPriority, armed and mask.LeftArm or mask.LeftArm + mask.RightArm) then
                active, arms, source, playback = wanted, wantedArms, native, speed
                leftOnly = armed
            else
                animation.cancel(self, wanted)
            end
        end
    end
    return {
        update=update, updateLook=updateLook, stop=stop, showThrust=showThrust,
        -- The built-in camera clears extra pitch before every positive simulation tick.
        cameraTick=function() appliedOffset = 0 end,
        savedLook=function() return lookOffset ~= 0 and self.rotation:getPitch() + lookOffset or nil end,
        resetLook=function() applyLookOffset(0); lookOffset = 0 end,
        isActive=function() return active ~= nil or holding ~= nil end,
    }
end
return M
