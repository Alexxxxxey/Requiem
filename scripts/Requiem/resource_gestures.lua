-- Local visual state. The movement owner supplies its existing actor update.
local self = require('openmw.self')
local types = require('openmw.types')
local anim = require('openmw.animation')
local controller = require('openmw.interfaces').AnimationController
local movement = require('scripts.Requiem.balance_config').movement
local cfg = movement.resourceGestures
local fastTurn = movement.crouchWalkAnimation.fastTurn
local Actor = types.Actor
local camera = self.type == types.Player and require('openmw.camera')
local bones, mask = anim.BONE_GROUP, anim.BLEND_MASK
local rank = anim.PRIORITY.Movement + 1
local function profile(group, blendMask, priorities)
    return {group=group, blendMask=blendMask, priorities=priorities}
end
local health = profile('requiemlowhealth', mask.Torso + mask.LeftArm, {[bones.Torso]=rank, [bones.LeftArm]=rank})
local magicka = profile('requiemlowmagicka', mask.Torso + mask.RightArm, {[bones.Torso]=rank, [bones.RightArm]=rank})
local braced = profile('requiemlowfatigue', mask.All, {
    [bones.LowerBody]=anim.PRIORITY.Default + 1, [bones.Torso]=rank, [bones.LeftArm]=rank, [bones.RightArm]=rank})
local winded = profile('requiemfatiguemoving', mask.Torso, {[bones.Torso]=rank})
local active
local LOOP_FOREVER = 2147483647
local elapsed, phase = 0, nil
local M = {}

local function stop()
    if phase and anim.hasAnimation(self) and anim.isPlaying(self, active.group) then
        anim.cancel(self, active.group)
    end
    phase, active = nil, nil
end

function M.reset()
    stop()
    elapsed = cfg.pollSeconds
end

local function ordinary(groupName, gesture)
    if not groupName then return false end
    return groupName == 'idle' or groupName:match('^idle%d+$')
        or groupName:match('^walk') or groupName:match('^run')
        or groupName:match('^turn') or groupName:match('^requiemjog')
        or (gesture == health or gesture == winded) and (groupName:match('^requiemstandturnleft%d+$')
            or groupName:match('^requiemstandturnright%d+$')
            or groupName == fastTurn.standingLeft or groupName == fastTurn.standingRight)
        or gesture == winded and groupName:match('^requiemwalkturn')
end

local function freeLanes(gesture)
    local group = gesture.group
    if not anim.hasAnimation(self) or not anim.hasGroup(self, group) then return false end
    local lower = anim.getActiveGroup(self, bones.LowerBody)
    if lower ~= group and not ordinary(lower, gesture) then return false end
    for lane in pairs(gesture.priorities) do
        if lane ~= bones.LowerBody then
            local owner = anim.getActiveGroup(self, lane)
            if owner ~= group and not ordinary(owner, gesture) then return false end
        end
    end
    return true
end

-- Entry and release are mirror images. Reverse from the current arm height
-- if regeneration or spell use crosses the threshold during a transition.
local function play(gesture, wanted)
    local group = gesture.group
    local raising = wanted == 'hold'
    local stopKey = raising and gesture == magicka and 'loop stop' or 'stop'
    local point = 0
    if phase then
        local time = anim.getCurrentTime(self, group)
        local first = anim.getTextKeyTime(self, group..': start')
        local contact = anim.getTextKeyTime(self, group..': loop start')
        local leave = anim.getTextKeyTime(self, group..': loop stop')
        local last = anim.getTextKeyTime(self, group..': stop')
        if raising then
            local height = math.max(0, math.min(1, (last-time)/(last-leave)))
            local endTime = stopKey == 'stop' and last or leave
            point = height*(contact-first)/(endTime-first)
        else
            point = 1-math.max(0, math.min(1, (time-first)/(contact-first)))
        end
        stop()
        if point >= 1 then return end
    end
    controller.playBlendedAnimation(group, {
        priority = gesture.priorities, blendMask = gesture.blendMask,
        startKey = raising and 'start' or 'loop stop',
        stopKey = stopKey,
        startPoint = point, loops = raising and LOOP_FOREVER or 0, autoDisable = true,
    })
    if anim.isPlaying(self, group) then active, phase = gesture, wanted end
end

local function belowThreshold(stat, fraction)
    local maximum = stat.base + stat.modifier
    return maximum > 0 and stat.current < fraction * maximum
end

local function atRest()
    local c = self.controls
    if c.movement*c.movement + c.sideMovement*c.sideMovement > movement.movementInputThreshold^2 then
        return false
    end
    local lower = anim.getActiveGroup(self, bones.LowerBody)
    return lower == braced.group or lower == 'idle' or lower and lower:match('^idle%d+$')
end

function M.update(dt)
    elapsed = elapsed + dt
    if not phase and elapsed < cfg.pollSeconds then return end
    elapsed = 0
    local wanted
    if belowThreshold(Actor.stats.dynamic.health(self), cfg.healthFraction) then
        wanted = health
    elseif belowThreshold(Actor.stats.dynamic.magicka(self), cfg.magickaFraction) then
        wanted = magicka
    elseif belowThreshold(Actor.stats.dynamic.fatigue(self), cfg.fatigueFraction) and anim.hasAnimation(self) then
        wanted = atRest() and braced or winded
    end
    if not wanted and not active then return end
    if Actor.getStance(self) ~= Actor.STANCE.Nothing
        or camera and camera.getMode() == camera.MODE.FirstPerson
        or Actor.isDead(self) or not Actor.canMove(self) or not Actor.isOnGround(self)
        or Actor.isSwimming(self) or self.controls.sneak or self.controls.jump then
        stop()
        return
    end
    if active and (not anim.hasAnimation(self) or not anim.isPlaying(self, active.group)) then
        phase, active = nil, nil
    end
    -- Free the arms and legs on the first step, even in the middle of an inhale.
    if (active == braced or active == winded) and wanted and wanted ~= active
        or active == braced and not wanted and not atRest() then stop() end
    if active and not freeLanes(active) then stop() end
    if active then
        if phase == 'finishingBreath' then
            if active == wanted then
                local leave = anim.getTextKeyTime(self, active.group..': loop stop')
                if anim.getCurrentTime(self, active.group) < leave then
                    anim.setLoopingEnabled(self, active.group, true)
                    phase = 'hold'
                else
                    play(active, 'hold')
                end
            end
        elseif active ~= wanted and phase == 'hold' then
            if active ~= magicka and anim.getCurrentTime(self, active.group)
                    >= anim.getTextKeyTime(self, active.group..': loop start') then
                -- Keep the current chest pose and let the authored exhale flow into release.
                anim.setLoopingEnabled(self, active.group, false)
                phase = 'finishingBreath'
            else
                play(active, 'release')
            end
        elseif active == wanted and phase == 'release' then
            play(active, 'hold')
        end
    elseif wanted and freeLanes(wanted) then
        play(wanted, 'hold')
    end
end

return M
