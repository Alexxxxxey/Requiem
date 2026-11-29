-- Both visual masks follow the native ground clock. Footsteps, actions and
-- movement stay on their original engine groups.
local anim = require('openmw.animation')
local camera = require('openmw.camera')
local self = require('openmw.self')
local types = require('openmw.types')
local controller = require('openmw.interfaces').AnimationController
local melee = require('scripts.Requiem.weapon_specializations')
local Actor, slots = types.Actor, types.Actor.EQUIPMENT_SLOT
local bones, mask, movement = anim.BONE_GROUP, anim.BLEND_MASK, anim.PRIORITY.Movement
local bodyPriority = {[bones.LowerBody]=movement,[bones.Torso]=movement,[bones.LeftArm]=movement}
local handPriority = {[bones.RightArm]=movement}
local bodyMask = mask.LowerBody + mask.Torso + mask.LeftArm
-- Above the base idle, below engine turns, movement and actions.
local idlePriority = anim.PRIORITY.Default + 1
local idleBodyPriority = {[bones.LowerBody]=idlePriority,[bones.Torso]=idlePriority,[bones.LeftArm]=idlePriority}
local idleHandPriority = {[bones.RightArm]=idlePriority}

local gaits = {requiemjogback='jogback',idle1h='idle'}
for _, speed in ipairs({'walk','run'}) do
    for _, direction in ipairs({'forward','back','left','right'}) do
        gaits[speed..direction..'1h'] = speed..direction
    end
end

local M = {}
function M.new()
    local source, body, hand, rate

    local function stop()
        if body and anim.hasAnimation(self) then
            anim.cancel(self,body)
            anim.cancel(self,hand)
        end
        source, body, hand, rate = nil, nil, nil, nil
    end

    local function reset()
        stop()
        -- A current-version save can restore a loop before our transient state.
        if not anim.hasAnimation(self) then return end
        for _, name in ipairs({'requiemgroundidle','requiemcarryidle'}) do
            if anim.isPlaying(self,name) then anim.cancel(self,name) end
        end
        for _, lane in ipairs({bones.LowerBody,bones.RightArm}) do
            local name = anim.getActiveGroup(self,lane)
            if name and (name:match('^requiemground') or name:match('^requiemcarry')) and
                (name:match('walk') or name:match('run') or name:match('jog')) then
                anim.cancel(self,name)
            end
        end
    end

    local function update(threshold, turnToMovement)
        local controls = self.controls
        if not controls or controls.sneak or controls.jump or camera.getMode() == camera.MODE.FirstPerson
            or not Actor.isOnGround(self) or Actor.isSwimming(self) or not Actor.canMove(self)
            or not anim.hasAnimation(self) or Actor.getStance(self) ~= Actor.STANCE.Weapon
            or Actor.getEquipment(self,slots.CarriedLeft) then stop(); return end
        local weapon = Actor.getEquipment(self,slots.CarriedRight)
        local profile = weapon and types.Weapon.objectIsInstance(weapon)
            and melee.forWeaponType(types.Weapon.record(weapon).type)
        if not profile or profile.skill ~= 'onehanded' then stop(); return end

        local f, s = controls.movement or 0, controls.sideMovement or 0
        local moving = f*f+s*s > threshold*threshold
        local lower = anim.getActiveGroup(self,bones.LowerBody)
        local native = lower
        if body and lower == body then
            native = source
            if not anim.isPlaying(self,native) then
                native = nil
                for group in pairs(gaits) do
                    if moving == (group~='idle1h') and anim.isPlaying(self,group) then native=group; break end
                end
            end
        end
        local gait = gaits[native]
        if not gait or not anim.isPlaying(self,native) then stop(); return end
        local idle = gait == 'idle'
        if idle == moving then stop(); return end
        local torso = anim.getActiveGroup(self,bones.Torso)
        local left = anim.getActiveGroup(self,bones.LeftArm)
        local right = anim.getActiveGroup(self,bones.RightArm)
        if (torso ~= native and torso ~= body) or (right ~= native and right ~= hand)
            or (idle and left ~= native and left ~= body) then stop(); return end

        local lateral = gait:match('left$') or gait:match('right$')
        if lateral then
            if not turnToMovement then gait=gait:gsub('left$','strafeleft'):gsub('right$','straferight') end
        elseif moving and turnToMovement and math.abs(s) > threshold and math.abs(s) >= .40*math.abs(f) then
            gait = gait .. (s < 0 and 'left' or 'right')
        end
        local wanted = 'requiemground'..gait
        local speed = anim.getSpeed(self,native)
        if body == wanted and source == native and anim.isPlaying(self,body) and anim.isPlaying(self,hand) then
            if rate ~= speed then anim.setSpeed(self,body,speed); anim.setSpeed(self,hand,speed); rate=speed end
            return
        end
        local grip = 'requiemcarry'..gait
        stop()
        if not anim.hasGroup(self,wanted) or not anim.hasGroup(self,grip) then return end
        local startKey = (idle or lateral) and 'start' or 'loop start'
        local start = anim.getTextKeyTime(self,native..': '..startKey)
        local last = anim.getTextKeyTime(self,native..(idle and ': stop' or ': loop stop'))
        local time = anim.getCurrentTime(self,native)
        if not time or not start or not last or last <= start or time < start then return end
        local phase = (time-start)/(last-start) % 1
        local function play(name, priority, lanes)
            controller.playBlendedAnimation(name,{priority=priority,blendMask=lanes,startKey=startKey,
                stopKey='loop stop',startPoint=phase,loops=2147483647,forceLoop=true,autoDisable=true,speed=speed})
            return anim.isPlaying(self,name)
        end
        body, hand, source, rate = wanted, grip, native, speed
        if not play(body,idle and idleBodyPriority or bodyPriority,bodyMask)
            or not play(hand,idle and idleHandPriority or handPriority,mask.RightArm) then stop() end
    end

    return {update=update, stop=stop, reset=reset, isMoving=function() return source~=nil and source~='idle1h' end}
end
return M
