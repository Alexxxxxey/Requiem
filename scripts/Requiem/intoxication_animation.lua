-- Third-person presentation for severe intoxication. The alcohol owner
-- releases these clips when the stage ends. The native gait keeps its own lane.
local anim = require('openmw.animation')
local camera = require('openmw.camera')
local I = require('openmw.interfaces')
local self = require('openmw.self')
local Actor = require('openmw.types').Actor
local knockout = require('scripts.Requiem.native_knockout')
local balance = require('scripts.Requiem.balance_config')
local cfg = balance.alcohol.animation

local bones, mask, priority = anim.BONE_GROUP, anim.BLEND_MASK, anim.PRIORITY
-- An unequal priority vector keeps OpenMW from evicting the underlying
-- uniform-priority gait. It can then resume on the very frame we release it.
local body = {[bones.LowerBody]=priority.Hit, [bones.Torso]=priority.Movement,
    [bones.LeftArm]=priority.Hit, [bones.RightArm]=priority.Hit}
local legs = {[bones.LowerBody]=priority.Hit}
local gaits = {
    idle = {loop='requiemdrunkidle', turn='requiemdrunkturn'},
    walk = {loop='requiemdrunkwalk', velocity=67.98, turn='requiemdrunkwalkingturn', turnVelocity=65.64},
    back = {loop='requiemdrunkwalkbackwards', velocity=94.95, turn='requiembackwardwalkingturn', turnVelocity=76.55},
    run = {loop='requiemdrunkrunforward', velocity=203.57, turn='requiemdrunkrunningleftturn', turnVelocity=170.76},
    runBack = {loop='requiemdrunkrunbackward', velocity=188.47, turn='requiemrunbackwardarcright', turnVelocity=153.91},
}
-- With turn-to-movement off, a sheathed actor can genuinely strafe while
-- facing straight ahead. These cycles follow each skeleton's side footfalls.
local sheathedLanes = {}
for _, side in ipairs({'left', 'right'}) do
    sheathedLanes['walk'..side], sheathedLanes['run'..side] = true, true
    gaits['walk'..side] = {loop='requiemdrunkwalk'..side, velocity=100}
    gaits['run'..side] = {loop='requiemdrunkrun'..side, velocity=160}
end
for _, jog in pairs(balance.movement.directionalRunAnimation.profiles) do
    sheathedLanes[jog.group] = true
end
local step, hiccup, stumble = 'requiemfirststep', 'requiemdrunkidlevariation', 'requiemdrunkidlevariation2'
local current, lastMode, lastCell, lowerOnly, finite, speed
local lastYaw, lastVariation
local angle, reversal, idleTime = 0, 0, 0
local M = {}

local function stop()
    if current and anim.hasAnimation(self) and anim.isPlaying(self, current) then anim.cancel(self, current) end
    current, finite, speed = nil, false, nil
end

function M.reset()
    stop()
    lastMode, lastCell, lowerOnly, lastYaw, lastVariation = nil, nil, nil, nil, nil
    angle, reversal, idleTime = 0, 0, 0
end

local function nativeGait(name)
    return name and (name == 'idle' or name:match('^turnleft') or name:match('^turnright')
        or name == 'idle1h' or name == 'requiemgroundidle' or name == 'idle2w' or name == 'idle2c' or name == 'idlehh'
        or name == 'idlecrossbow' or name == 'idlespell' or name:match('^spellturn')
        or name:match('^walkforward') or name:match('^walkback') or name:match('^runforward')
        or name:match('^runback') or name == 'requiemjogback')
end

local function mode(controls, armed, lane)
    local forward, side = controls.movement, controls.sideMovement
    local threshold = cfg.inputThreshold
    if math.abs(side) > threshold then
        if armed then
            if math.abs(side) >= math.abs(forward) then return nil end
        else
            local strafe = (controls.run and 'run' or 'walk') .. (side < 0 and 'left' or 'right')
            -- The native gait runs beneath the intoxication layer. The
            -- engine chooses forward travel for rotated side steps and a
            -- lateral group for a fixed-facing strafe, even on the same key.
            if lane == strafe or anim.isPlaying(self, strafe) then return strafe end
        end
    elseif math.abs(forward) <= threshold then
        return 'idle'
    end
    if forward < -threshold then return controls.run and 'runBack' or 'back' end
    return controls.run and 'run' or 'walk'
end

local function playback(velocity)
    if not velocity then return 1 end
    return math.max(cfg.minimumPlayback, math.min(cfg.maximumPlayback, Actor.getCurrentSpeed(self) / velocity))
end

local function play(name, oneShot, velocity, phase)
    local rate = playback(velocity)
    if current == name and anim.isPlaying(self, name) then
        if math.abs(rate - speed) > .01 then anim.setSpeed(self, name, rate); speed = rate end
        return
    end
    stop()
    if not anim.hasGroup(self, name) then return end
    I.AnimationController.playBlendedAnimation(name, {
        priority=lowerOnly and legs or body, blendMask=lowerOnly and mask.LowerBody or mask.All,
        startKey=oneShot and 'start' or 'loop start', stopKey=oneShot and 'stop' or 'loop stop',
        loops=oneShot and 0 or 2147483647, startPoint=phase or 0, speed=rate, autoDisable=true,
    })
    if anim.isPlaying(self, name) then current, finite, speed = name, oneShot, rate end
end

local function unavailable(c, recoveringSprint)
    if not c or c.sneak or c.jump or camera.getMode() == camera.MODE.FirstPerson
        or not anim.hasAnimation(self) or Actor.isDead(self) or not Actor.canMove(self)
        or not Actor.isOnGround(self) or Actor.isSwimming(self) or knockout.isActive() then return true end
    local movement = I.RequiemMovement
    -- A held Sprint can leave stock Idle playing after the exclusive fall
    -- ends. Show the running gait until the Sprint owner supplies its pose.
    if movement and (movement.isDodging() or movement.isSprinting() and not recoveringSprint) then return true end
    if I.RequiemChair and I.RequiemChair.isUsingChair() or I.RequiemBed and I.RequiemBed.isUsingBed() then return true end
    local levitate = Actor.activeEffects(self):getEffect('levitate')
    return levitate and levitate.magnitude > 0
end

function M.update(dt, recoveringSprint)
    local controls = self.controls
    if unavailable(controls, recoveringSprint) then M.reset(); return end
    local armed = Actor.getStance(self) ~= Actor.STANCE.Nothing
    local lane = anim.getActiveGroup(self, bones.LowerBody)
    local gait = mode(controls, armed, lane)
    if not gait or not (nativeGait(lane) or not armed and sheathedLanes[lane] or current and lane == current) then
        M.reset()
        return
    end
    local cell = self.cell and self.cell.id
    if armed ~= lowerOnly or cell ~= lastCell then
        M.reset()
        lowerOnly, lastCell = armed, cell
    end
    local fromIdle = lastMode == 'idle' and gait == 'walk' and current == gaits.idle.loop
        and math.abs(controls.sideMovement) <= cfg.inputThreshold
    local yaw = self.rotation:getYaw()
    if gait ~= lastMode then
        stop()
        idleTime, angle, lastYaw, lastMode = 0, 0, yaw, gait
    end
    local delta = (yaw - lastYaw + math.pi) % (2*math.pi) - math.pi
    lastYaw = yaw
    local row = gaits[gait]
    if finite and anim.isPlaying(self, current) then
        if row.turn and (current == row.turn or current == row.turn..'mirror') then
            local direction = current == row.turn..'mirror' and 1 or -1
            reversal = math.max(0, reversal - direction * delta)
            if reversal < math.rad(cfg.turnReversalDegrees) then
                play(current, true, row.turnVelocity)
                return
            end
            stop()
        else return end
    end
    -- The step ends at frame five of the captured 90-frame forward walk.
    local phase = current == step and 5/90 or 0
    if finite then stop() end
    if math.abs(delta) <= math.rad(cfg.minimumTurnRateDegrees)*dt or dt > cfg.turnWindowSeconds then
        angle = 0
    else
        -- Exponentially forget old input. A long, slow camera pan cannot arm a pivot.
        angle = angle * math.exp(-dt/cfg.turnWindowSeconds) + delta
    end
    if row.turn and math.abs(angle) >= math.rad(cfg.turnIntentDegrees) then
        -- All five source clips rotate the hips left, including the rightward
        -- arc travelled while running backwards. OpenMW positive yaw is right.
        local group = row.turn .. (angle > 0 and 'mirror' or '')
        angle, reversal = 0, 0
        play(group, true, row.turnVelocity)
        if current then return end
    end
    if gait == 'idle' and not armed then
        idleTime = idleTime + dt
        if idleTime >= cfg.idleIntervalSeconds then
            local variant = lastVariation ~= stumble and stumble or hiccup
            idleTime, lastVariation = 0, variant
            play(variant, true)
            if current then return end
        end
    end
    if fromIdle and not armed then
        play(step, true)
        if current then return end
    end
    play(row.loop, false, row.velocity, phase)
end

return M
