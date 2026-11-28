---@omw-context player
-- Hold the view for one world-space lock scene. First person keeps its native
-- arm skeleton. Static mode is suitable only when the full body is already drawn.
local animation = require('openmw.animation')
local camera = require('openmw.camera')
local self = require('openmw.self')
local util = require('openmw.util')
local preview = require('scripts.Requiem.character_preview_camera')
local M = {}
local tag = 'RequiemLockpicking'
local poseGroup = 'requiemlockcamerahold'
local held

function M.ray()
    -- Both values must come from the same rendered frame. The FP eye can
    -- change during cull traversal, after OpenMW cached camera.getPosition().
    local view = camera.getViewTransform():inverse()
    local eye = view * util.vector3(0, 0, 0)
    return eye, (view * util.vector3(0, 0, -1) - eye):normalize()
end

function M.mode()
    return held and held.mode or camera.getMode()
end

function M.begin()
    if held then return end
    local mode = camera.getMode()
    if mode ~= camera.MODE.FirstPerson and mode ~= camera.MODE.ThirdPerson
        and mode ~= camera.MODE.Preview then return end
    local eye, forward = M.ray()
    held = { mode = mode, eye = eye, forward = forward }
    preview.lease(tag, true)
    if mode == camera.MODE.FirstPerson then
        held.offset = camera.getFirstPersonOffset()
        held.yaw, held.pitch = camera.getYaw(), camera.getPitch()
        if animation.hasGroup(self, poseGroup) then
            local bones = animation.BONE_GROUP
            animation.playBlended(self, poseGroup, {
                blendMask = animation.BLEND_MASK.LowerBody + animation.BLEND_MASK.Torso,
                priority = {[bones.LowerBody] = animation.PRIORITY.Block, [bones.Torso] = animation.PRIORITY.Block},
                speed = 0, autoDisable = false,
            })
            held.pose = true
        end
    else
        held.snapshot = preview.capture()
        camera.setMode(camera.MODE.Static, true)
        camera.setStaticPosition(eye)
    end
end

function M.sceneRay()
    if held then return held.eye, held.forward end
    return M.ray()
end

function M.waitingForDraw()
    if not held or held.mode ~= camera.MODE.FirstPerson or held.pose then return false end
    -- Additional animation sources may be disabled. Let the native opening
    -- draw settle before showing any world geometry affected by its head motion.
    local time = animation.getCurrentTime(self, 'pickprobe')
    if not time or not animation.isPlaying(self, 'pickprobe') then return false end
    local start = animation.getTextKeyTime(self, 'pickprobe: equip start')
    local stop = animation.getTextKeyTime(self, 'pickprobe: equip stop')
    return start and stop and time >= start and time < stop and animation.getSpeed(self, 'pickprobe') ~= 0
end

function M.update()
    if not held then return true end
    if held.snapshot then return camera.getMode() == camera.MODE.Static end
    if camera.getMode() ~= camera.MODE.FirstPerson then return false end
    -- Offset is relative to the tracked head in yaw-local coordinates.
    -- Use the raw head position so the previous frame's offset cannot feed back.
    camera.setYaw(held.yaw)
    camera.setPitch(held.pitch)
    local offset = util.transform.rotateZ(-held.yaw) * (held.eye - camera.getTrackedPosition())
    camera.setFirstPersonOffset(offset)
    return true
end

function M.savedCamera()
    return held and held.snapshot
end

function M.finish(savedCamera)
    if held and held.pose then animation.cancel(self, poseGroup) end
    local snapshot = savedCamera or (held and camera.getMode() == camera.MODE.Static and held.snapshot)
    if snapshot then
        preview.restore(snapshot)
    elseif held and held.offset and camera.getMode() == camera.MODE.FirstPerson then
        camera.setFirstPersonOffset(held.offset)
    end
    if held then preview.lease(tag, false) end
    held = nil
end

return M
