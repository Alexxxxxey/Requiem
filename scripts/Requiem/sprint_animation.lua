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

function M.new(cfg, directional, selectGait)
    local group = cfg.group
    local activeProfile, wanted = cfg, nil
    local wantedGroup
    local controller = I.AnimationController
    local active, dispatching, context, source = false, false, nil, nil
    local viewSources = {}
    local previousFirstPerson, refreshThirdPerson, lastNativePhase = nil, false, nil
    local pendingDirection, directionTime = nil, 0
    local directionWitness, suspended, restoredGroup = false, false, nil
    local brakeCell, sprintTravelSpeed = nil, 0
    local brakeGrace = 0
    local pivotGroup, pivotCell, lastYaw, turnPosition
    local entryYaw, rearmYaw, steadyTime
    local yawSamples, yawTime, turnAngle, turnDistance = {}, 0, 0, 0
    local idleSources, fistIdleSources = {}, {}
    local previousPosition, previousCell, observedForward, observedSide

    -- Bow gaits include the grip and the upper-body basis used by moving shots.
    local bowGait = {runbackbow=true, runforwardbow=true}
    local bowJog = 'requiemjogbackbow'
    local function gaitFor(profile, native)
        if native=='runbackbow' and directional and profile==directional.profiles.back then return bowJog end
        local gait = selectGait and selectGait(profile.group) or profile.group
        if context and context.fists and (profile==cfg or directional and profile==directional.profiles.back) then
            return gait..'hh'
        end
        return gait
    end
    local function nativeMatches(name, profile)
        if name=='runbackbow' then return profile and directional and profile==directional.profiles.back end
        return name and not bowGait[name] and name:match('^'..(profile and profile.nativePrefix or 'runforward')) ~= nil
    end

    local function moving()
        local controls = self.controls
        if controls then
            local f,s=controls.movement or 0,controls.sideMovement or 0
            local threshold=context and context.inputThreshold or 0
            return f*f+s*s>threshold*threshold
        end
        return context and context.moving~=false and (context.forward or context.directionEligible)
    end

    local function clearDirection()
        pendingDirection, directionTime, directionWitness = nil, 0, false
    end

    local function target(dt)
        if context.sprint then
            clearDirection()
            return cfg
        end
        if not directional or not directional.enabled or not context.directionEligible then
            clearDirection()
            return nil
        end
        local forward, side = context.forwardAxis or 0, context.sideAxis or 0
        -- With smooth movement the armed backward carrier survives until the
        -- engine commits to the strafe. Let the native side event take this loop.
        if active and activeProfile == directional.profiles.back and not context.unarmed
            and math.abs(forward) <= directional.inputThreshold and math.abs(side) > directional.inputThreshold
            and anim.isPlaying(self,group) then return activeProfile end
        local key
        -- With dedicated diagonal clips off, sheathed rear diagonals share
        -- the straight Jog clock, including the analog arc between them.
        local backMaxSideRatio = directional.straightMaxSideRatio
        if context.unarmed and not directional.diagonalsEnabled then
            backMaxSideRatio = directional.diagonalMaxSideRatio
        end
        if forward < -directional.inputThreshold and math.abs(side) <= -forward * backMaxSideRatio then
            key = 'back'
        elseif directional.diagonalsEnabled and context.unarmed and directional.nativeTurnToMovement
            and math.abs(forward) > directional.inputThreshold then
            local ratio = math.abs(side/forward)
            if ratio >= directional.diagonalMinSideRatio and ratio <= directional.diagonalMaxSideRatio then
                key = (forward > 0 and 'forward' or 'back')..(side < 0 and 'Left' or 'Right')
            end
        end
        if not key then clearDirection(); return nil end
        local profile=directional.profiles[key]
        -- Observed motion confirms a new native turn, not every rendered
        -- frame of a settled direction. Physics can repeat a position or
        -- make small corrections while the same input remains held.
        if active and group==profile.group then return profile end
        if pendingDirection ~= key then
            pendingDirection, directionTime, directionWitness = key, 0, false
        end
        if key ~= 'back' and not directionWitness then
            local ratio = observedForward and math.abs(observedSide/observedForward)
            if not ratio or observedForward*forward<=0 or observedSide*side<=0
                or ratio<directional.diagonalMinSideRatio or ratio>directional.diagonalMaxSideRatio then
                return nil
            end
            directionWitness=true
        end
        directionTime = directionTime + math.max(0, dt or 0)
        if directionTime < directional.settleSeconds then return nil end
        return profile
    end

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

    local function resumeNative(p)
        if source and anim.hasGroup(self, source.group) then
            local options = copy(source.options)
            options.skip = nil
            options.startKey, options.stopKey = 'loop start', 'loop stop'
            options.startPoint, options.forceLoop = p % 1, true
            -- Captured transition options may be paused/finite. A rejected
            -- Sprint must resume a running loop, never restore that pause.
            options.speed, options.loops = 1, LOOP_FOREVER
            -- Native CharacterController resumes the restored movement group
            -- and owns its speed on the next engine update.
            local ok=playback(source.group, options)
            if ok then restoredGroup=source.group end
            return ok
        end
        return false
    end

    local function resetTurn()
        if lastYaw then
            yawSamples, lastYaw, turnPosition = {}, nil, nil
            yawTime, turnAngle, turnDistance = 0, 0, 0
        end
    end

    local function stopPivot()
        if pivotGroup then anim.cancel(self, pivotGroup); pivotGroup = nil end
        entryYaw = nil
        resetTurn()
    end

    local function yawDelta(a,b)
        return (a-b+math.pi) % (2*math.pi)-math.pi
    end

    local function pivotSpeedScale()
        if not pivotGroup or camera.getMode()==camera.MODE.FirstPerson
            or anim.getActiveGroup(self,anim.BONE_GROUP.LowerBody)~=pivotGroup then return 1 end
        local pivot=cfg.pivot
        local elapsed=anim.getCurrentTime(self,pivotGroup)-anim.getTextKeyTime(self,pivotGroup..': start')
        local p=math.max(0,math.min(1,(elapsed-pivot.plantSeconds)/(pivot.recoverSeconds-pivot.plantSeconds)))
        return pivot.plantScale+(1-pivot.plantScale)*p*p*(3-2*p)
    end

    -- Unwrap actor yaw so crossing north and left/right half-turns are distinct.
    -- Each observation expires; slow arcs cannot add up to a quick reversal.
    local function turned(dt, pivot)
        local yaw, position = self.rotation:getYaw(), self.position
        yawTime = yawTime + dt
        if lastYaw then
            turnAngle = turnAngle + (yaw-lastYaw+math.pi) % (2*math.pi) - math.pi
            local dx, dy = position.x-turnPosition.x, position.y-turnPosition.y
            turnDistance = turnDistance + math.sqrt(dx*dx+dy*dy)
        end
        lastYaw, turnPosition = yaw, position
        while yawSamples[1] and yawTime-yawSamples[1].time > pivot.windowSeconds do
            table.remove(yawSamples, 1)
        end
        local first = yawSamples[1]
        local delta = first and turnAngle-first.angle or 0
        local newest = yawSamples[#yawSamples]
        if not newest or yawTime-newest.time >= pivot.windowSeconds/16 then
            yawSamples[#yawSamples+1] = {time=yawTime, angle=turnAngle, distance=turnDistance}
        end
        if math.abs(delta) >= math.rad(pivot.angleDegrees)
            and turnDistance-first.distance >= (yawTime-first.time)*pivot.minimumSpeed then
            return delta > 0 and pivot.right or pivot.left
        end
    end

    local function stop(restore)
        if not active then return end
        local p = anim.isPlaying(self,group) and (phase(group)-activeProfile.phaseOffset)%1
            or lastNativePhase or 0
        active = false
        anim.cancel(self, group)
        lastNativePhase = p
        if restore then resumeNative(lastNativePhase) end
    end

    local function cancelBrake()
        if brakeCell then anim.cancel(self, cfg.stop.group); brakeCell = nil end
    end

    local function releaseIfStopped(paused, requested, simulation)
        local canBrake = cfg.stop and not paused and not requested and context
            and context.stopEligible and context.unarmed and camera.getMode() ~= camera.MODE.FirstPerson
        if brakeCell then
            if canBrake and self.cell and self.cell.id == brakeCell and anim.isPlaying(self, cfg.stop.group)
                and anim.getActiveGroup(self, anim.BONE_GROUP.LowerBody) == cfg.stop.group then return end
            cancelBrake()
        end
        if not paused and requested then return end
        local beginBrake = canBrake and brakeGrace > 0
            and self.cell and self.cell.id == previousCell and anim.hasGroup(self, cfg.stop.group)
        -- The simulation tick checks the current ground, jump and stance before
        -- starting the stop. The frame hook still cleans up instantly on pause.
        if beginBrake and not simulation then return end
        sprintTravelSpeed, brakeGrace = 0, 0
        steadyTime, rearmYaw = nil, nil
        local time=anim.getCurrentTime(self,group)
        local hadOwn=active or pivotGroup or time and time>=0
        stopPivot()
        stop(false)
        if hadOwn then anim.cancel(self,group) end
        if restoredGroup then
            if anim.isPlaying(self,restoredGroup) then
                anim.cancel(self,restoredGroup);hadOwn=true
            end
            restoredGroup=nil
        end
        wanted,source=nil,nil
        clearDirection()
        previousPosition,previousCell=nil,nil
        suspended=paused==true
        if not hadOwn and not beginBrake then return end
        refreshThirdPerson=true
        if camera.getMode()==camera.MODE.FirstPerson then return end
        local fists = context and context.fists
        local idle = (fists and fistIdleSources or idleSources)[false]
        local name = fists and 'idlehh' or 'idle'
        if fists and anim.isPlaying(self,name) then return end
        if not anim.hasGroup(self,name) then return end
        -- Native idle is the low-priority background. Higher weapon, hit,
        -- jump, death and casting lanes remain authoritative.
        local options=copy(idle and idle.options or {priority=anim.PRIORITY.Default,
            blendMask=anim.BLEND_MASK.All})
        options.skip=nil
        options.startKey,options.stopKey='start','stop'
        options.startPoint,options.speed,options.loops=0,1,LOOP_FOREVER
        options.forceLoop,options.autoDisable=true,true
        playback(name,options)
        if beginBrake then
            local lane = anim.getActiveGroup(self, anim.BONE_GROUP.LowerBody)
            if not lane or lane == 'idle' or lane == 'turnleft' or lane == 'turnright' or nativeMatches(lane) then
                if playback(cfg.stop.group, {priority=anim.PRIORITY.Movement, blendMask=anim.BLEND_MASK.All,
                    startKey='start', stopKey='stop', loops=0, autoDisable=true, speed=1}) then brakeCell = self.cell.id end
            end
        end
    end

    local function start(nativeGroup, nativeOptions)
        if pivotGroup or not context or suspended or not moving() or not wanted or camera.getMode() == camera.MODE.FirstPerson
            or not nativeMatches(nativeGroup,wanted) then return false end
        wantedGroup = gaitFor(wanted,nativeGroup)
        if not anim.hasGroup(self,wantedGroup) then return false end
        local previousActive = active
        local basePhase = active and anim.isPlaying(self,group)
            and (phase(group)-activeProfile.phaseOffset) or phase(nativeGroup)
        local p = (basePhase+wanted.phaseOffset) % 1
        local options = copy(nativeOptions)
        options.skip = nil
        options.startKey, options.stopKey = 'loop start', 'loop stop'
        options.startPoint, options.forceLoop = p, true
        options.loops = LOOP_FOREVER
        options.speed = context.speed / wanted.nativeVelocity
        options.autoDisable = true
        -- Keep the native Movement priority/mask. Equal-priority movement
        -- replaces the old loop; weapon, hit, guard and death lanes stay above.
        if active then anim.cancel(self, group); active = false end
        group, activeProfile = wantedGroup, wanted
        if not playback(group, options) then
            if previousActive then resumeNative(basePhase) end
            return false
        end
        active = true
        refreshThirdPerson = false
        restoredGroup=nil
        lastNativePhase = (p-activeProfile.phaseOffset) % 1
        anim.cancel(self, nativeGroup)
        return true
    end

    controller.addPlayBlendedAnimationHandler(function(name, options)
        if dispatching or options.skip or name == group then return end
        if name:match('^runforward') or directional and directional.enabled and name:match('^runback') then
            if bowGait[name] then stop(false) end
            source = {group=name, options=copy(options)}
            viewSources[camera.getMode() == camera.MODE.FirstPerson] = source
            if pivotGroup and nativeMatches(name) and anim.isPlaying(self, pivotGroup) and moving()
                and camera.getMode() ~= camera.MODE.FirstPerson then
                options.skip = true
                return false
            end
            if start(name, options) then options.skip = true; return false end
        elseif name:match('^idle') then
            -- Swim/sneak/weather idles are not a standing recovery pose.
            if name=='idle' or name=='idlehh' then
                local cache = name=='idlehh' and fistIdleSources or idleSources
                cache[camera.getMode()==camera.MODE.FirstPerson]={group=name,options=copy(options)}
            end
            -- Native refresh can submit companion Idle while still running.
            -- It must not discard the only live custom movement loop.
            if not moving() then stop(false);source=nil;restoredGroup=nil end
        elseif name:match('^run') or name:match('^walk') or name:match('^swim')
            or name:match('^jump') or name:match('^death') then
            stop(false)
            source,restoredGroup = nil,nil
        end
    end)

    local function updatePivot(dt, lower)
        local pivot = cfg.pivot
        if not pivot then return false end
        local cell = self.cell and self.cell.id
        local eligible = context.sprint and context.inputThreshold and context.forward and context.unarmed and context.directionEligible
            and math.abs(context.sideAxis or 0) <= context.inputThreshold
            and camera.getMode() ~= camera.MODE.FirstPerson
        if cell ~= pivotCell or not eligible or not dt or dt > pivot.windowSeconds then
            local resumeForward = pivotGroup and cell == pivotCell and lower == pivotGroup
                and context.directionEligible and context.forward and context.unarmed
            stopPivot()
            steadyTime, rearmYaw = nil, nil
            if resumeForward then
                local lane = anim.getActiveGroup(self, anim.BONE_GROUP.LowerBody)
                if not lane or lane == 'idle' then resumeNative(lastNativePhase or 0) end
            end
            pivotCell = cell
            return false
        end
        local yaw=self.rotation:getYaw()
        if rearmYaw then
            if math.abs(yawDelta(yaw,rearmYaw))<=math.rad(pivot.steadyDegreesPerSecond)*dt then
                steadyTime=steadyTime+dt
            else
                steadyTime=0
            end
            rearmYaw=yaw
            if steadyTime>=pivot.rearmSeconds then rearmYaw=nil end
        end
        if pivotGroup then
            if lower == pivotGroup and anim.isPlaying(self, pivotGroup)
                and math.abs(yawDelta(yaw,entryYaw)) < math.rad(pivot.followThroughDegrees) then return true end
            stopPivot()
            local lane=anim.getActiveGroup(self,anim.BONE_GROUP.LowerBody)
            if not lane or lane == 'idle' then resumeNative(lastNativePhase or 0) end
            return false
        end
        if rearmYaw then return false end
        if not (nativeMatches(lower) or (active and activeProfile == cfg and lower == group)) then
            resetTurn()
            return false
        end
        local nextGroup = turned(dt, pivot)
        if not nextGroup or not anim.hasGroup(self, nextGroup) then return false end
        if not active then
            source = source and source.group == lower and source or {group=lower,
                options={priority=anim.PRIORITY.Movement,blendMask=anim.BLEND_MASK.All}}
            lastNativePhase = phase(lower)
        end
        local options = copy(source.options)
        options.skip, options.startKey, options.stopKey = nil, 'start', 'stop'
        options.startPoint, options.loops, options.forceLoop, options.autoDisable, options.speed = 0, 0, false, true, 1
        stop(false)
        resetTurn()
        if playback(nextGroup, options) then
            sprintTravelSpeed, brakeGrace = 0, 0
            pivotGroup = nextGroup
            entryYaw,rearmYaw,steadyTime=yaw,yaw,0
            restoredGroup = nil
            return true
        end
        resumeNative(lastNativePhase or 0)
        return false
    end

    return {
        update = function(nextContext, dt)
            context = nextContext
            if context.dodging and active then
                -- The Dodge plays above Movement. Give the engine its original
                -- Run loop back underneath, even if it keeps the same gait
                -- through landing and never sends another playback request.
                stop(true)
                restoredGroup=nil
            end
            if context.paused or not moving() then
                releaseIfStopped(context.paused,false,true)
                return
            end
            cancelBrake()
            suspended=false
            observedForward, observedSide = nil, nil
            if self.position and self.rotation and (cfg.stop or directional and directional.enabled) then
                local position, cell = self.position, self.cell and self.cell.id
                local validStop = cfg.stop and context.stopEligible and context.unarmed
                    and (context.forward or (context.forwardAxis or 0)>(context.inputThreshold or 0))
                    and not pivotGroup and camera.getMode() ~= camera.MODE.FirstPerson and previousCell==cell
                local measuring = validStop and context.sprint
                if not validStop then brakeGrace=0
                elseif not measuring then brakeGrace=math.max(0,brakeGrace-(dt or 0)) end
                if not measuring then sprintTravelSpeed=0 end
                if previousPosition and cell==previousCell and dt and dt>0 then
                    local delta = position-previousPosition
                    if measuring then
                        local speed = math.sqrt(delta.x*delta.x+delta.y*delta.y)/dt
                        sprintTravelSpeed = sprintTravelSpeed + (speed-sprintTravelSpeed)
                            * (1-math.exp(-dt/cfg.stop.speedWindowSeconds))
                        brakeGrace=sprintTravelSpeed>=cfg.stop.minimumSpeed and cfg.stop.releaseWindow or 0
                    end
                    if directional and directional.enabled then
                        delta = self.rotation:inverse()*delta
                        local minimum = directional.minimumObservedSpeed*dt
                        if delta.x*delta.x+delta.y*delta.y>minimum*minimum then
                            observedForward, observedSide = delta.y, delta.x
                        end
                    end
                end
                previousPosition, previousCell = position, cell
            end
            wanted = target(dt)
            wantedGroup = wanted and gaitFor(wanted,source and source.group)
            local eligible = context.forward or directional and directional.enabled and context.directionEligible
            local firstPerson = camera.getMode() == camera.MODE.FirstPerson
            if previousFirstPerson == true and not firstPerson then refreshThirdPerson = true end
            previousFirstPerson = firstPerson
            if firstPerson then stopPivot(); stop(false); return end
            local lower = anim.getActiveGroup(self, anim.BONE_GROUP.LowerBody)
            if refreshThirdPerson then
                -- Forward/back recovery must not replace a freshly submitted
                -- native gait, or invent a forward carrier for pure side input.
                local longitudinal = context.forward or wanted or context.nativePrefix == 'runback'
                local nativeGait = lower and (lower:match('^run') or lower:match('^walk'))
                if not eligible or not longitudinal or nativeGait then refreshThirdPerson = false end
            end
            if refreshThirdPerson and anim.hasGroup(self, cfg.group) then
                -- A view switch rebuilds the animation object without always
                -- refreshing native logical movement. Re-submit movement once
                -- the third-person KF is available; never reuse the arm-only
                -- first-person mask on the body or wait for another Run event.
                refreshThirdPerson, active = false, false
                anim.cancel(self, group)
                source = viewSources[false]
                local prefix = context.nativePrefix or 'runforward'
                if source and not source.group:match('^'..prefix) then source=nil end
                if not source then
                    local fp = viewSources[true]
                    local name = fp and fp.group:match('^'..prefix) and anim.hasGroup(self, fp.group) and fp.group or prefix
                    source = {group=name, options={priority=anim.PRIORITY.Movement,
                        blendMask=anim.BLEND_MASK.All, loops=LOOP_FOREVER, autoDisable=true}}
                end
                resumeNative(lastNativePhase or 0)
                lower = anim.getActiveGroup(self, anim.BONE_GROUP.LowerBody)
            end
            local wasPivoting = pivotGroup ~= nil
            if updatePivot(dt, lower) then return end
            if wasPivoting then lower = anim.getActiveGroup(self, anim.BONE_GROUP.LowerBody) end
            if not eligible then
                stop(false)
                return
            end
            if not wanted then
                stop(true)
                return
            end
            if active and wantedGroup == group and anim.isPlaying(self, group) then
                anim.setSpeed(self, group, context.speed / activeProfile.nativeVelocity)
                lastNativePhase = (phase(group)-activeProfile.phaseOffset) % 1
                return
            end
            if active and anim.isPlaying(self, group) and source and nativeMatches(source.group,wanted) then
                if start(source.group,source.options) then return end
                stop(true)
            end
            active = false
            -- Another movement presenter can release its finite turn without
            -- a new native Run event: the logical gait did not change. Adopt
            -- the requested Sprint directly from the idle/empty movement lane.
            -- Higher action lanes and first-person ownership remain untouched.
            if context.sprint and (not lower or lower=='' or lower=='idle'
                or lower=='turnleft' or lower=='turnright') then
                lower=source and bowGait[source.group] and source.group or context.nativePrefix or 'runforward'
            end
            -- The sword carry can already own the legs during the native Run
            -- entrance. Its underlying footstep clock still drives the handoff.
            if source and (source.group=='runback1h' or source.group=='runforward1h'
                or source.group=='runbackhh' or source.group=='runforwardhh')
                and lower and (lower:match('^requiemground'..source.group:sub(1,-3))
                    or lower=='requiemgroundshield'..source.group:sub(1,-3))
                and anim.isPlaying(self,source.group) then
                lower=source.group
            end
            if nativeMatches(lower,wanted) then
                local options = source and source.group == lower and source.options
                    or {priority=anim.PRIORITY.Movement, blendMask=anim.BLEND_MASK.All,
                        loops=LOOP_FOREVER, autoDisable=true}
                source = {group=lower, options=copy(options)}
                start(lower, options)
            end
        end,
        releaseIfStopped=releaseIfStopped,
        pivotSpeedScale=pivotSpeedScale,
        reset = function()
            cancelBrake()
            sprintTravelSpeed,brakeGrace = 0,0
            steadyTime,rearmYaw=nil,nil
            if cfg.stop and anim.isPlaying(self, cfg.stop.group) then anim.cancel(self, cfg.stop.group) end
            stopPivot()
            pivotCell = nil
            if cfg.pivot then
                for _, name in ipairs({cfg.pivot.left,cfg.pivot.right}) do
                    if anim.isPlaying(self,name) then anim.cancel(self,name) end
                end
            end
            stop(false)
            -- Own custom animation can be present in a current-version save
            -- before this transient adapter has received its first update.
            if anim.isPlaying(self, group) then anim.cancel(self, group) end
            if directional then
                for _,profile in pairs(directional.profiles) do
                    if anim.isPlaying(self,profile.group) then anim.cancel(self,profile.group) end
                end
            end
            if anim.isPlaying(self,cfg.group) then anim.cancel(self,cfg.group) end
            for _,fistGroup in ipairs({'requiemjogbackhh','requiemsprintforwardhh','requiemsprintforwarddresshh'}) do
                if anim.isPlaying(self,fistGroup) then anim.cancel(self,fistGroup) end
            end
            if anim.isPlaying(self,bowJog) then anim.cancel(self,bowJog) end
            if selectGait then
                local outfitGroup = selectGait(cfg.group)
                if anim.isPlaying(self, outfitGroup) then anim.cancel(self, outfitGroup) end
            end
            context, source = nil, nil
            viewSources,idleSources,fistIdleSources = {},{},{}
            previousFirstPerson, refreshThirdPerson, lastNativePhase = nil, false, nil
            group, activeProfile, wanted = cfg.group, cfg, nil
            clearDirection()
            suspended,restoredGroup=false,nil
            previousPosition, previousCell, observedForward, observedSide = nil, nil, nil, nil
        end,
        isActive = function() return active or pivotGroup ~= nil or brakeCell ~= nil or sprintTravelSpeed > 0 end,
        isSprinting = function() return active and activeProfile==cfg end,
        getGroup = function() return brakeCell and cfg.stop.group or pivotGroup or (active and group or nil) end,
    }
end

return M
