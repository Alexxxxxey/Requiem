-- Presentation adapter called only by the existing PLAYER movement owner.
-- No controls, Speed/Fatigue writes, input binding or persistent sprint state.
local anim = require('openmw.animation')
local I = require('openmw.interfaces')
local self = require('openmw.self')
local camera = require('openmw.camera')
local M = {}
local LOOP_FOREVER = 2147483647

local function copy(t)
    local result = {}
    for key, value in pairs(t or {}) do
        result[key] = type(value) == 'table' and copy(value) or value
    end
    return result
end

function M.new(cfg)
    local group = cfg.group
    local controller = I.AnimationController
    local active, dispatching, context, source = false, false, nil, nil

    local function phase(name)
        local a = anim.getTextKeyTime(self, name .. ': loop start')
        local b = anim.getTextKeyTime(self, name .. ': loop stop')
        local t = anim.getCurrentTime(self, name)
        if not a or not b or b <= a or not t or t < 0 then return 0 end
        return math.max(0, (t-a)/(b-a)) % 1
    end

    local function playback(name, options)
        dispatching = true
        local ok = pcall(controller.playBlendedAnimation, name, options)
        dispatching = false
        return ok and options.skip ~= true and anim.isPlaying(self, name)
    end

    local function stop(restore)
        if not active then return end
        local p = phase(group)
        active = false
        anim.cancel(self, group)
        if restore and source and anim.hasGroup(self, source.group) then
            local options = copy(source.options)
            options.skip = nil
            options.startKey, options.stopKey = 'loop start', 'loop stop'
            options.startPoint, options.forceLoop = (p-cfg.phaseOffset) % 1, true
            -- Captured transition options may be paused/finite. A rejected
            -- Sprint must resume a running loop, never restore that pause.
            options.speed, options.loops = 1, LOOP_FOREVER
            -- Native CharacterController resumes the restored movement group
            -- and owns its speed on the next engine update.
            playback(source.group, options)
        end
    end

    local function start(nativeGroup, nativeOptions)
        if not context or not context.sprint or camera.getMode() == camera.MODE.FirstPerson
            or not anim.hasGroup(self, group) then return false end
        local p = active and phase(group) or (phase(nativeGroup)+cfg.phaseOffset) % 1
        local options = copy(nativeOptions)
        options.skip = nil
        options.startKey, options.stopKey = 'loop start', 'loop stop'
        options.startPoint, options.forceLoop = p, true
        options.speed = context.speed / cfg.nativeVelocity
        options.autoDisable = true
        -- Keep the native Movement priority/mask. Equal-priority movement
        -- replaces the old loop; weapon, hit, guard and death lanes stay above.
        if active then anim.cancel(self, group); active = false end
        if not playback(group, options) then return false end
        active = true
        anim.cancel(self, nativeGroup)
        return true
    end

    controller.addPlayBlendedAnimationHandler(function(name, options)
        if dispatching or options.skip or name == group then return end
        if name:match('^runforward') then
            source = {group=name, options=copy(options)}
            if start(name, options) then options.skip = true; return false end
        elseif name:match('^run') or name:match('^walk') or name:match('^swim')
            or name:match('^idle') or name:match('^jump') or name:match('^death') then
            stop(false)
            source = nil
        end
    end)

    return {
        update = function(nextContext)
            context = nextContext
            if context.paused then return end
            if camera.getMode() == camera.MODE.FirstPerson then stop(false); return end
            local lower = anim.getActiveGroup(self, anim.BONE_GROUP.LowerBody)
            if not context.forward then
                stop(false)
                return
            end
            if not context.sprint then
                stop(true)
                return
            end
            if active and anim.isPlaying(self, group) then
                anim.setSpeed(self, group, context.speed / cfg.nativeVelocity)
                return
            end
            active = false
            if lower and lower:match('^runforward') then
                local options = source and source.group == lower and source.options
                    or {priority=anim.PRIORITY.Movement, blendMask=anim.BLEND_MASK.All,
                        loops=LOOP_FOREVER, autoDisable=true}
                source = {group=lower, options=copy(options)}
                start(lower, options)
            end
        end,
        reset = function()
            stop(false)
            -- Own custom animation can be present in a current-version save
            -- before this transient adapter has received its first update.
            if anim.isPlaying(self, group) then anim.cancel(self, group) end
            context, source = nil, nil
        end,
        isActive = function() return active end,
    }
end

return M
