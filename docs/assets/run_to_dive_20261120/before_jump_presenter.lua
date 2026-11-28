-- Visual adapter of the existing PLAYER movement owner. Native jump input,
-- physics, payment and the tracked native Jump group remain authoritative.
local anim = require('openmw.animation')
local I = require('openmw.interfaces')
local self = require('openmw.self')
local camera = require('openmw.camera')
local M = {}

local function copy(t)
    local r = {}
    for k,v in pairs(t or {}) do r[k] = type(v)=='table' and copy(v) or v end
    return r
end

function M.new(cfg)
    local controller = I.AnimationController
    local group = cfg.group
    local context, flight, witness, native, deferred
    local landingDuration
    local dispatching, previousFirst = false, false

    local function firstPerson() return camera.getMode()==camera.MODE.FirstPerson end
    local function play(name, options)
        dispatching = true
        local ok = pcall(controller.playBlendedAnimation, name, options)
        dispatching = false
        local time=anim.getCurrentTime(self,name)
        return ok and not options.skip and time and time>=0
    end
    local function cancel()
        anim.cancel(self, group)
    end
    local function finish(restore)
        flight, witness = nil, nil
        cancel()
        local resume = deferred
        deferred = nil
        if restore and resume and not firstPerson() then
            local options = copy(resume.options)
            options.skip, options.speed = nil, 1
            options.startKey, options.stopKey = 'loop start', 'loop stop'
            options.startPoint, options.forceLoop = 0, true
            options.loops, options.autoDisable = 2147483647, true
            play(resume.group, options)
        end
    end
    local function present()
        if not flight or firstPerson() or not anim.hasGroup(self, group) then return false end
        local phase = flight.phase
        local startKey = phase=='rise' and 'start' or phase=='fall' and 'apex' or 'land'
        local stopKey = phase=='rise' and 'apex' or phase=='fall' and 'land' or 'stop'
        local a = anim.getTextKeyTime(self, group..': '..startKey)
        local b = anim.getTextKeyTime(self, group..': '..stopKey)
        if not a or not b or b<=a then return false end
        local land=anim.getTextKeyTime(self,group..': land')
        local stop=anim.getTextKeyTime(self,group..': stop')
        if land and stop and land>=0 and stop>land then landingDuration=stop-land end
        local progress = math.min(1, flight.elapsed/(b-a))
        local mask = native and native.mask or context.mask
        cancel()
        local ok = play(group, {priority=anim.PRIORITY.Movement, blendMask=mask,
            startKey=startKey, stopKey=stopKey, startPoint=progress,
            speed=progress>=1 and 0 or 1, loops=0, autoDisable=false})
        flight.presented = ok
        return ok
    end
    local function landing()
        if flight and flight.phase~='land' then
            flight.phase, flight.elapsed, flight.presented = 'land', 0, false
            present()
        end
    end

    -- Observe confirmed jumps. Never consume or modify the skill-use event;
    -- held input, ledge falls and Acrobatics_Fall cannot arm this presentation.
    I.SkillProgression.addSkillUsedHandler(function(skill, params)
        if skill=='acrobatics' and params
            and params.useType==I.SkillProgression.SKILL_USE_TYPES.Acrobatics_Jump
            and context and context.eligible and not context.blocked then
            witness = {time=context.time, cell=context.cell}
        end
    end)
    controller.addPlayBlendedAnimationHandler(function(name, options)
        if dispatching or options.skip or name==group then return end
        if name:match('^jump') then
            if not firstPerson() then
                native={mask=options.blendMask}
                if flight then flight.presented=false end
            end
            if options.startKey=='loop stop' then landing() end
            -- Keep the native Jump alive: CharacterController queries it.
        elseif name:match('^run') or name:match('^walk') then
            if flight then
                landing()
                if not firstPerson() then
                    deferred={group=name, options=copy(options)}
                    if not flight.presented then present() end
                    if flight.presented then
                        options.skip=true
                        return false
                    end
                end
            end
        elseif name:match('^idle') then
            -- Native refresh resets Idle alongside Jump even while moving.
            -- That companion event must not erase the captured landing Run.
            if context and not context.moving then deferred=nil end
        elseif name:match('^death') or name:match('^swim') or name:match('^hit')
            or name:match('^knock') then finish(false)
        end
    end)

    return {
        update = function(nextContext, dt)
            context=nextContext
            if context.paused then return end
            if not context.moving then deferred=nil end
            local first=firstPerson()
            if flight and context.cell~=flight.cell then
                finish(false)
            elseif context.blocked then
                finish(context.ground and context.moving)
            end
            if witness and context.time-witness.time>cfg.witnessWindowSeconds then witness=nil end
            if not flight and witness and not context.ground and not context.blocked then
                flight={phase='rise', elapsed=0, cell=witness.cell, z=context.z, presented=false}
                witness=nil
            end
            if flight then
                if context.ground then landing()
                elseif flight.phase=='land' then
                    local nextWitness=witness
                    finish(false)
                    witness=nextWitness
                end
            end
            if flight then
                if flight.phase=='rise' and context.z<flight.z-cfg.verticalEpsilon then
                    flight.phase, flight.elapsed, flight.presented='fall',0,false
                end
                flight.z=context.z
                if first then
                    cancel();flight.presented=false
                elseif not flight.presented or previousFirst then
                    present()
                end
                flight.elapsed=flight.elapsed+math.max(0,dt)
                if flight.phase=='land' then
                    -- First-person banks may not contain the body KF. Cache
                    -- its duration from the body; never wait forever for keys
                    -- absent in that view (or for a wholly unavailable asset).
                    if not landingDuration or flight.elapsed>=landingDuration then finish(true) end
                end
            end
            previousFirst=first
        end,
        reset = function()
            finish(false)
            context,native,previousFirst,landingDuration=nil,nil,false,nil
        end,
        isActive = function() return flight~=nil end,
        getPhase = function() return flight and flight.phase end,
    }
end
return M
