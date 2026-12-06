-- Player Sneak presentation and sheathed standing/Walk/ordinary Run turns.
local anim = require('openmw.animation')
local camera = require('openmw.camera')
local I = require('openmw.interfaces')
local self = require('openmw.self')
local types = require('openmw.types')
local Actor, NPC, Weapon = types.Actor, types.NPC, types.Weapon
local turnData = require('scripts.Requiem.source_turn_data')

local directions = {idlesneak='idle', sneakforward='forward', sneakback='back',
    sneakright='right', sneakleft='left'}
for _, suffix in ipairs({'1h','2c','2w','bow','hh'}) do
    for _, direction in ipairs({'forward','back','right','left'}) do
        directions['sneak'..direction..suffix] = direction
    end
end

local function loopOptions(source, idle, phase, speed)
    local opts = {}
    for k,v in pairs(source) do opts[k] = v end
    opts.skip = nil
    opts.startKey = idle and 'start' or 'loop start'
    opts.stopKey = idle and 'stop' or 'loop stop'
    opts.startPoint, opts.speed = phase, speed
    opts.loops, opts.forceLoop, opts.autoDisable = 2147483647, true, true
    return opts
end

local function phase(name, idle, stamp)
    if not name then return 0 end
    local a = anim.getTextKeyTime(self, name .. (idle and ': start' or ': loop start'))
    local b = anim.getTextKeyTime(self, name .. (idle and ': stop' or ': loop stop'))
    local t = stamp or anim.getCurrentTime(self, name)
    if a and b and t and a >= 0 and b > a and t >= a then return ((t-a)/(b-a)) % 1 end
    return 0
end

local M = {}
function M.new(cfg, threshold, sprintRequested, selectGait, crouchTransferActive)
    local controller = I.AnimationController
    local sources = {}
    local lastStrideTime, transferStride, nativeSneakDirection
    local active, base
    local awaitingStandingIdle = false
    local activeOffset = 0
    local startFromIdle = false
    local lastYaw, lastCell
    local pendingYaw = 0
    local rapid, rapidGroup
    local full, heading
    local pausedRecovery
    local lastTravel,observedTravelSpeed
    local function fullMode()
        local c=self.controls
        local moving=c.movement^2+c.sideMovement^2>threshold^2
        if c.sneak then
            if not moving then return 'kneeling' end
            if c.movement>threshold and math.abs(c.sideMovement)<=threshold then
                return c.run and 'sneakRunning' or 'sneakWalking'
            end
            return nil
        end
        if not moving then return 'standing' end
        if c.movement>threshold and math.abs(c.sideMovement)<=threshold then
            if not c.run then return 'walking' end
            if not sprintRequested or not sprintRequested() then return 'running' end
        end
    end
    controller.addPlayBlendedAnimationHandler(function(name, options)
        if (directions[name] or name=='idle' or name:match('^walkforward') or name:match('^runforward')) and not options.skip and camera.getMode() ~= camera.MODE.FirstPerson then
            sources[name] = options
            -- OpenMW can request idlesneak underneath an active stride in
            -- the very same update as sneakforward at the end of unequip.
            if directions[name] and name~='idlesneak' then nativeSneakDirection=directions[name] end
        end
        if full and not options.skip and camera.getMode()~=camera.MODE.FirstPerson
            and fullMode()==full.mode and anim.isPlaying(self,full.group)
            and (name=='turnleft' or name=='turnright' or name==full.native) then
            options.skip=true
            return false
        end
        if rapidGroup and (name=='turnleft' or name=='turnright') and not options.skip
            and camera.getMode()~=camera.MODE.FirstPerson and anim.isPlaying(self,rapidGroup)
            and rapid and self.controls.sneak==rapid.sneak
            and self.controls.movement^2+self.controls.sideMovement^2<=threshold^2 then
            options.skip=true
            return false
        end
    end)

    local function stop(resume)
        awaitingStandingIdle = false
        lastStrideTime,transferStride=nil,nil
        if not active then return end
        local old, oldBase = active, base
        active, base = nil, nil
        rapidGroup = nil
        local wasActive = anim.getActiveGroup(self, anim.BONE_GROUP.LowerBody) == old
        local progress = (phase(old, false) - activeOffset) % 1
        activeOffset = 0
        anim.cancel(self, old)
        if wasActive and resume and sources[resume] and anim.hasGroup(self, resume)
            and not anim.isPlaying(self, resume) then
            controller.playBlendedAnimation(resume, loopOptions(sources[resume], resume=='idlesneak' or resume=='idle',
                oldBase == resume and progress or 0, 1))
        end
    end

    local function resetTurn()
        lastYaw, lastCell, pendingYaw = nil, nil, 0
    end

    local function resetRapid()
        rapid=nil
        if rapidGroup then stop(self.controls.sneak and 'idlesneak' or 'idle') end
    end

    local function releaseFull(resume)
        if not full then return end
        local old=full
        full=nil
        local lane=anim.getActiveGroup(self,anim.BONE_GROUP.LowerBody)
        local elapsed=old.resumeElapsed or (anim.isPlaying(self,old.group) and anim.getCurrentTime(self,old.group)-anim.getTextKeyTime(self,old.group..': start') or old.data.duration)
        if active==old.group then active,base=nil,nil end
        if not resume or (lane and lane~=old.group and lane~='idle'
            and lane~='idlesneak' and lane~='requiemcrouchidle') then anim.cancel(self,old.group);return end
        local native=old.native
        if not anim.hasGroup(self,native) then anim.cancel(self,old.group);return end
        if old.data.loopPeriod and self.controls.sneak then
            -- Continue the gait clock already carried by the turn. Submit
            -- while its outgoing pose still exists so the bank can blend it.
            local running=self.controls.run
            local offset=running and cfg.runPhaseOffset.forward or 0
            local group=running and 'requiemcrouchrunforward' or 'requiemcrouchforward'
            if selectGait then group = selectGait(group) end
            local nativePhase=(old.data.entryPhase+elapsed/old.data.loopPeriod-old.data.phaseOffset)%1
            local velocity=(running and cfg.runVelocity or cfg.nativeVelocity).forward
            local options=loopOptions(sources[native] or {priority=anim.PRIORITY.Movement,blendMask=anim.BLEND_MASK.All},
                false,(nativePhase+offset)%1,math.max(0,Actor.getCurrentSpeed(self))/velocity)
            if anim.hasGroup(self,group) then
                controller.playBlendedAnimation(group,options)
                if anim.isPlaying(self,group) and not options.skip then
                    active,base,activeOffset=group,native,offset
                    anim.cancel(self,old.group)
                    return
                end
            end
        end
        anim.cancel(self,old.group)
        local progress=0
        local stationary=old.mode=='standing' or old.mode=='kneeling'
        if not stationary then
            local record=NPC.record(self)
            progress=old.data.exitPhase[record.isMale and 'male' or 'female']
        end
        local options=sources[native] or {priority=stationary and 0 or anim.PRIORITY.Movement,
            blendMask=anim.BLEND_MASK.All}
        controller.playBlendedAnimation(native,loopOptions(options,stationary,progress,1))
    end

    local function sourceValue(rows, progress)
        local cursor=math.max(0,math.min(1,progress))*(#rows-1)
        local index=math.min(#rows-1,math.floor(cursor)+1)
        local p=cursor-(index-1)
        return rows[index]+(rows[index+1]-rows[index])*p
    end

    local function sourceHeading(data, progress)
        return sourceValue(data.heading,progress)
    end

    local function sourcePlayback(data, progress)
        if not data.travelSpeed then return 1 end
        local limits=cfg.sourceTurn.travelSupport
        local travel=observedTravelSpeed or math.max(0,Actor.getCurrentSpeed(self))
        local speed=travel/sourceValue(data.travelSpeed,progress)
        return math.max(limits.minimumPlayback,math.min(limits.maximumPlayback,speed))
    end

    local function sourceTurn(dt,lower,free,paused)
        local settings=cfg.sourceTurn
        local mode=fullMode()
        local eligible=mode=='standing' and (lower=='idle' or lower=='requiemlowfatigue' or lower=='turnleft' or lower=='turnright')
            or mode=='kneeling' and (lower=='idlesneak' or lower=='requiemcrouchidle'
                or lower==cfg.turn.left or lower==cfg.turn.right)
            or mode=='walking' and lower and lower:match('^walkforward')
            or mode=='running' and lower and lower:match('^runforward')
            or (mode=='sneakWalking' or mode=='sneakRunning')
                and (directions[lower]=='forward' or active and lower==active and directions[base]=='forward')
            or full and lower==full.group
        if not settings or not settings.enabled or not free or not mode or self.controls.jump
            or not eligible or not dt or dt<=0 or dt>cfg.fastTurn.windowSeconds then
            if paused and full and full.data.loopPeriod then
                full.resumeElapsed=anim.isPlaying(self,full.group) and anim.getCurrentTime(self,full.group)-anim.getTextKeyTime(self,full.group..': start') or full.data.duration
                pausedRecovery={turn=full,cell=self.cell and self.cell.id}
            end
            -- Direction changes and natural finite-clip completion can both
            -- leave native locomotion in the same logical gait, without a
            -- fresh animation event after our lane disappears.
            -- Resume that captured gait; a newer native direction/action lane
            -- already has priority in releaseFull and must remain untouched.
            local c=self.controls
            local sameGait=full and c.movement^2+c.sideMovement^2>threshold^2
                and (full.mode=='walking' and not c.run and not c.sneak
                    or full.mode=='running' and c.run and not c.sneak
                    or full.mode=='sneakWalking' and not c.run and c.sneak
                    or full.mode=='sneakRunning' and c.run and c.sneak)
                and heading and heading.cell==(self.cell and self.cell.id)
            local recover=settings and settings.enabled and free and not c.jump and sameGait
            local keepHeading=recover and mode==full.mode
            releaseFull(recover)
            if not keepHeading then heading=nil end
            return false
        end
        local modeSettings=settings[mode] or {}
        if modeSettings.enabled==false then
            -- A disabled recipient gait still needs a live loop when entered
            -- from another Sneak turn, without waiting for native refresh.
            releaseFull(true)
            heading=nil
            return false
        end
        local yaw,cell=self.rotation:getYaw(),self.cell and self.cell.id
        if not heading or heading.cell~=cell or heading.mode~=mode then
            local sneakChange=full and heading and heading.cell==cell
                and (mode=='sneakWalking' or mode=='sneakRunning')
                and (full.mode=='sneakWalking' or full.mode=='sneakRunning')
            releaseFull(sneakChange)
            heading={yaw=yaw,cell=cell,mode=mode,time=0,angle=0,quiet=0,armed=true,samples={{time=0,angle=0}}}
            return false
        end
        local delta=(yaw-heading.yaw+math.pi)%(2*math.pi)-math.pi
        heading.yaw,heading.time,heading.angle=yaw,heading.time+dt,heading.angle+delta
        heading.quiet=math.abs(delta)/dt<=math.rad(cfg.fastTurn.steadyRateDegrees) and heading.quiet+dt or 0
        local samples=heading.samples
        while samples[1] and heading.time-samples[1].time>cfg.fastTurn.windowSeconds do table.remove(samples,1) end
        local first=samples[1]
        local angle=first and heading.angle-first.angle or 0
        samples[#samples+1]={time=heading.time,angle=heading.angle}
        if full then
            if full.mode~=mode or not anim.isPlaying(self,full.group) then
                releaseFull(true)
                return false
            end
            local turned=math.deg(heading.angle-full.origin)*full.sign
            if turned<0 or turned>turnData.maximum then releaseFull(true);return false end
            if full.data.travelSpeed then
                full.reverseAngle=delta*full.sign<0 and (full.reverseAngle or 0)+math.abs(delta) or 0
                if full.reverseAngle>=math.rad(settings.travelSupport.reversalDegrees) then
                    -- A planted forward pivot cannot follow a second opposite
                    -- turn without moving its anchor. Return to the live gait;
                    -- retain the existing quiet-input guard against replay.
                    releaseFull(true);return false
                end
            end
            if not full.confirmed and turned>=cfg.fastTurn.angleDegrees then full.confirmed=turned end
            if full.confirmed and turned-full.confirmed>=cfg.fastTurn.followThroughDegrees then
                releaseFull(true);return false
            end
            local start=anim.getTextKeyTime(self,full.group..': start')
            local progress=(anim.getCurrentTime(self,full.group)-start)/full.data.duration
            local playback=sourcePlayback(full.data,progress)
            if full.data.travelSpeed then anim.setSpeed(self,full.group,playback) end
            if progress>=1 or heading.quiet>=settings.finishSteadySeconds
                and sourceHeading(full.data,progress)>=math.min(180,turned)-settings.finishAngleToleranceDegrees then
                releaseFull(true);return false
            end
            -- Extend a slightly over-180 native turn without adding another
            -- full rotation. Input and camera remain wholly native-owned.
            local extra=math.max(0,turned-180)*progress*progress*(3-2*progress)
            local bin=math.max(0,math.min(turnData.maximum/turnData.step,
                math.floor((turned-extra)/turnData.step+.5)))
            local group=full.data.prefix..bin
            if group~=full.group then
                if not anim.hasGroup(self,group) then releaseFull(true);return false end
                controller.playBlendedAnimation(group,{priority=anim.PRIORITY.Movement,blendMask=anim.BLEND_MASK.All,
                    startKey='start',stopKey='stop',startPoint=progress,speed=playback,loops=0,autoDisable=true})
                if not anim.isPlaying(self,group) then releaseFull(true);return false end
                anim.cancel(self,full.group)
                full.group,active=group,group
            end
            return true
        end
        if not heading.armed then
            if heading.quiet>=cfg.fastTurn.rearmSeconds then
                heading.armed=true;heading.samples={{time=heading.time,angle=heading.angle}}
            end
            return false
        end
        if math.abs(math.deg(angle))<(modeSettings.intentAngleDegrees or settings.intentAngleDegrees)
            or math.abs(math.deg(delta))/dt<settings.minimumRateDegrees then return false end
        local side=angle>0 and 'right' or 'left'
        local sourceMode=(settings[mode]or{}).sourceMode or mode
        local data=turnData[sourceMode][side]
        if sourceMode~=mode and (mode=='sneakWalking' or mode=='sneakRunning') then
            -- Select the configured source, including a posture-derived turn.
            -- Keep its authored clock/bins; only its recipient gait differs.
            local borrowed={}
            for k,v in pairs(data)do borrowed[k]=v end
            local offset=self.controls.run and cfg.runPhaseOffset.forward or 0
            borrowed.loopPeriod=turnData[mode][side].loopPeriod
            borrowed.entryPhase=(phase(lower,false)+(directions[lower]=='forward' and offset or 0))%1
            borrowed.phaseOffset=offset
            borrowed.borrowedSource=sourceMode
            data=borrowed
        elseif data.variants then
            local progress=phase(lower,false)
            if directions[lower]=='forward' and self.controls.run then progress=(progress+cfg.runPhaseOffset.forward)%1 end
            local distance=math.huge
            for _,variant in ipairs(data.variants) do
                local gap=math.abs((progress-variant.entryPhase+.5)%1-.5)
                if gap<distance then data,distance=variant,gap end
            end
        end
        local group=data.prefix..math.floor(math.abs(math.deg(angle))/turnData.step+.5)
        if not anim.hasGroup(self,group) then return false end
        local native=mode=='standing' and 'idle' or mode=='kneeling' and 'idlesneak'
            or active and lower==active and base or lower
        local outgoing=data.loopPeriod and active and lower==active and active
        if not outgoing then stop(native) end
        resetTurn()
        controller.playBlendedAnimation(group,{priority=anim.PRIORITY.Movement,blendMask=anim.BLEND_MASK.All,
            startKey='start',stopKey='stop',startPoint=0,speed=sourcePlayback(data,0),loops=0,autoDisable=true})
        if not anim.isPlaying(self,group) then return false end
        if outgoing then anim.cancel(self,outgoing) end
        full={mode=mode,group=group,data=data,native=native,origin=heading.angle-angle,sign=angle>0 and 1 or -1}
        active,base=group,native
        activeOffset=0
        heading.armed=false
        return true
    end

    local function rapidTurn(dt, lower)
        local settings=cfg.fastTurn
        local sneak=self.controls.sneak
        local idle=sneak and 'idlesneak' or 'idle'
        local eligible=lower==idle or rapidGroup and lower==rapidGroup
            or sneak and active and lower==active and base=='idlesneak'
            or not sneak and (lower=='requiemlowfatigue' or lower=='turnleft' or lower=='turnright')
        if not settings or not settings.enabled or not eligible or not dt or dt<=0 or dt>settings.windowSeconds then
            resetRapid()
            return false
        end
        local yaw,cell=self.rotation:getYaw(),self.cell and self.cell.id
        if not rapid or rapid.cell~=cell or rapid.sneak~=sneak then
            resetRapid()
            rapid={yaw=yaw,cell=cell,sneak=sneak,time=0,angle=0,quiet=0,armed=true,
                samples={{time=0,angle=0}}}
            return false
        end
        local delta=(yaw-rapid.yaw+math.pi)%(2*math.pi)-math.pi
        rapid.yaw,rapid.time,rapid.angle=yaw,rapid.time+dt,rapid.angle+delta
        local samples=rapid.samples
        while samples[1] and rapid.time-samples[1].time>settings.windowSeconds do table.remove(samples,1) end
        local angle=samples[1] and rapid.angle-samples[1].angle or 0
        samples[#samples+1]={time=rapid.time,angle=rapid.angle}
        if rapidGroup then
            if lower==rapidGroup and anim.isPlaying(self,rapidGroup)
                and math.abs(rapid.angle-rapid.entryAngle)<math.rad(settings.followThroughDegrees) then return true end
            stop(idle)
        end
        if not rapid.armed then
            rapid.quiet=math.abs(delta)/dt<=math.rad(settings.steadyRateDegrees) and rapid.quiet+dt or 0
            if rapid.quiet>=settings.rearmSeconds then rapid.armed=true;rapid.samples={} end
            return false
        end
        if math.abs(angle)<math.rad(settings.angleDegrees) then return false end
        local direction=angle>0 and 'Right' or 'Left'
        local group=settings[(sneak and 'crouch' or 'standing')..direction]
        if not anim.hasGroup(self,group) then return false end
        stop(idle)
        controller.playBlendedAnimation(group,{priority=anim.PRIORITY.Movement,blendMask=anim.BLEND_MASK.All,
            startKey='start',stopKey='stop',startPoint=0,speed=1,loops=0,autoDisable=true})
        if not anim.isPlaying(self,group) then return false end
        active,base,rapidGroup=group,idle,group
        activeOffset=0
        rapid.armed,rapid.quiet,rapid.entryAngle=false,0,rapid.angle
        resetTurn()
        return true
    end

    local function idleGroup(dt, lower, suffix)
        local cfgTurn = cfg.turn
        local yaw, cell = self.rotation:getYaw(), self.cell and self.cell.id
        if not cfgTurn or not cfgTurn.enabled or not dt or dt<=0 or dt>cfgTurn.maximumSampleSeconds then
            resetTurn()
            return 'requiemcrouchidle', 1, false
        end
        if lastCell and lastCell~=cell then
            resetTurn()
            stop('idlesneak')
        end
        local delta = lastYaw and cell==lastCell and (yaw-lastYaw+math.pi)%(2*math.pi)-math.pi or 0
        lastYaw,lastCell = yaw,cell
        local turning = math.abs(delta)/dt >= math.rad(cfgTurn.minimumRateDegrees)
        pendingYaw = turning and pendingYaw+delta or 0
        local threshold = math.rad(cfgTurn.startAngleDegrees)
        local nextTurn = pendingYaw>threshold and cfgTurn.right or pendingYaw< -threshold and cfgTurn.left
        local currentTurn = active==cfgTurn.left..suffix or active==cfgTurn.right..suffix
        if currentTurn and lower==active and anim.isPlaying(self,active) then
            if nextTurn and nextTurn..suffix~=active then
                pendingYaw=0
                return nextTurn, 1, true
            end
            local a=anim.getTextKeyTime(self,active..': start')
            local b=anim.getTextKeyTime(self,active..': stop')
            local rate=math.abs(delta)/dt*(b-a)/math.rad(cfgTurn.stepDegrees)
            local direction = active==cfgTurn.left..suffix and cfgTurn.left or cfgTurn.right
            return direction, math.max(cfgTurn.minimumPlayback,math.min(cfgTurn.maximumPlayback,rate)), true
        end
        if nextTurn then
            pendingYaw=0
            return nextTurn,1,true
        end
        return 'requiemcrouchidle',1,false
    end

    local function update(paused,dt)
        local c = self.controls
        -- Native smooth movement can retain sideways/backwards momentum after
        -- yaw has already changed. Only actual forward displacement can pay
        -- for this clip's backwards support-foot travel.
        local position=self.position
        local cell=self.cell and self.cell.id
        observedTravelSpeed=nil
        if position and not paused and dt and dt>0 and dt<=cfg.fastTurn.windowSeconds then
            if lastTravel and lastTravel.cell==cell then
                local yaw=self.rotation:getYaw()
                observedTravelSpeed=math.max(0,((position.x-lastTravel.x)*math.sin(yaw)
                    +(position.y-lastTravel.y)*math.cos(yaw))/dt)
            end
            lastTravel={x=position.x,y=position.y,cell=cell}
        else lastTravel=nil end
        local side, forward = c.sideMovement, c.movement
        local moving = side*side + forward*forward > threshold*threshold
        if not moving or not c.sneak then nativeSneakDirection=nil end
        local lower = anim.getActiveGroup(self, anim.BONE_GROUP.LowerBody)
        -- Input can change one update before native idlesneak is replaced.
        -- Keep the visible kneel through that update so standing idle blends
        -- directly from it. Never wait on movement, a new action or a missing idle.
        if not c.sneak and not moving and not paused and not c.jump
            and active and lower == active and base == 'idlesneak'
            and camera.getMode() ~= camera.MODE.FirstPerson and Actor.canMove(self)
            and Actor.isOnGround(self) and not Actor.isSwimming(self)
            and not awaitingStandingIdle and anim.isPlaying(self, 'idlesneak') then
            awaitingStandingIdle = true
            return
        end
        awaitingStandingIdle = false
        local stance = Actor.getStance(self)
        local weaponStance = stance == Actor.STANCE.Weapon
        local item = weaponStance and Actor.getEquipment(self, Actor.EQUIPMENT_SLOT.CarriedRight)
        local fists = weaponStance and not item
        local free=not paused and camera.getMode()~=camera.MODE.FirstPerson and Actor.canMove(self)
            and Actor.isOnGround(self) and not Actor.isSwimming(self) and stance==Actor.STANCE.Nothing
        if pausedRecovery and not paused then
            local pending=pausedRecovery;pausedRecovery=nil
            if free and moving and c.sneak and not c.jump and pending.cell==(self.cell and self.cell.id) then
                full=pending.turn
                releaseFull(true)
                lower=anim.getActiveGroup(self,anim.BONE_GROUP.LowerBody)
            end
        end
        if cfg.sourceTurn.enabled then resetRapid() end
        if sourceTurn(dt,lower,free,paused) then return end
        if free and not moving and not c.jump then
            if not cfg.sourceTurn.enabled and rapidTurn(dt,lower) then return end
        else
            resetRapid()
        end
        if camera.getMode() == camera.MODE.FirstPerson or not c.sneak
            or not Actor.canMove(self) or not Actor.isOnGround(self) or Actor.isSwimming(self) then
            startFromIdle = false
            resetTurn()
            stop()
            return
        end
        local resume = moving and base or 'idlesneak'
        local armed = item and Weapon.objectIsInstance(item)
        if paused or (stance ~= Actor.STANCE.Nothing and not armed and not fists) or (weaponStance and c.jump) then
            startFromIdle = false
            resetTurn()
            stop(resume)
            return
        end
        lower = anim.getActiveGroup(self, anim.BONE_GROUP.LowerBody)
        local native = active and lower == active and base or lower
        local direction = directions[native]
        -- Equip can evict both the native stride and our outgoing loop.
        -- OpenMW can also leave idlesneak on the legs when equip finishes.
        local covered=lower=='weapononehand' or lower and (lower:match('^rqcrouchbelt')
            or lower:match('^rqcrouchdraw') or lower:match('^rqcrouchsheath'))
        local transfer=(covered or direction or not lower) and crouchTransferActive and crouchTransferActive()
        local finishing=transferStride and moving and lower~=active and (direction or covered)
        local following=transfer or finishing
        transferStride=moving and (transfer or finishing and (covered or lower=='idlesneak'))
        if following then
            if not moving then
                native,direction='idlesneak','idle'
            else
                local lateral=side>0 and 'right' or 'left'
                if math.abs(side)>threshold and (math.abs(forward)<=threshold or direction==lateral) then
                    direction=lateral
                else
                    direction=forward>0 and 'forward' or 'back'
                end
                -- Sheathing permits OpenMW to turn toward lateral travel. Its
                -- native forward/back request selects the counter-rotated strafe.
                local carrier=direction
                if not armed and math.abs(forward)<=threshold and math.abs(side)>threshold
                    and (nativeSneakDirection=='forward' or nativeSneakDirection=='back') then
                    carrier=nativeSneakDirection
                end
                native='sneak'..carrier
            end
            if active and anim.isPlaying(self,active) then lower=active end
        end
        if not direction then
            resetTurn()
            stop()
            return
        end
        -- A native Sneak gait can own the legs without its start having
        -- reached our handler. Adopt its live phase with normal movement priority.
        if direction ~= 'idle' and (lower == native or following) and not sources[native] then
            sources[native] = {priority=anim.PRIORITY.Movement, blendMask=anim.BLEND_MASK.All}
        end
        if moving and direction=='idle' then
            -- Wait for the native movement direction rather than guessing it.
            stop('idlesneak')
            return
        end
        if not moving and direction~='idle' then
            -- Settle straight from our live gait into the kneeling pose,
            -- without exposing native idlesneak for an intermediate frame.
            native,direction='idlesneak','idle'
        end
        local suffix = direction
        if not armed and not fists and (directions[native]=='forward' or directions[native]=='back') and math.abs(forward) <= threshold
            and math.abs(side) > threshold then
            direction = side > 0 and 'right' or 'left'
            suffix = direction .. directions[native]
        end
        local lateral = math.abs(forward) <= threshold and (direction == 'left' or direction == 'right')
        local rearRun = c.run and direction == 'back' and forward < -threshold and math.abs(side) <= threshold
        local playEntrance = cfg.playStarts and startFromIdle and moving and (lateral or rearRun)
        startFromIdle = direction == 'idle'
        local running = moving and c.run
        local group = (running and 'requiemcrouchrun' or 'requiemcrouch') .. suffix
        if selectGait then group = selectGait(group) end
        local velocity = (running and cfg.runVelocity or cfg.nativeVelocity)[direction]
        local offset = running and cfg.runPhaseOffset[direction] or 0
        local speed = velocity and math.max(0, Actor.getCurrentSpeed(self))/velocity or 1
        local equipment = fists and 'hh' or ''
        if armed and Weapon.record(item).type==Weapon.TYPE.MarksmanBow then
            equipment='bow'
        elseif armed then
            local offHand=Actor.getEquipment(self,Actor.EQUIPMENT_SLOT.CarriedLeft)
            local shield=offHand and types.Armor and types.Armor.objectIsInstance(offHand)
                and types.Armor.record(offHand).type==types.Armor.TYPE.Shield
            local kind=Weapon.record(item).type
            local sword=kind and (kind==Weapon.TYPE.LongBladeOneHand or kind==Weapon.TYPE.ShortBladeOneHand)
            equipment=shield and 'armedshield' or not offHand and sword and 'sword' or 'armed'
        end
        local turning=false
        if direction=='idle' then
            group,speed,turning=idleGroup(dt,lower,equipment)
        else
            resetTurn()
        end
        group = group..equipment
        if active == group and lower == active and anim.isPlaying(self,active) then
            if moving then lastStrideTime=anim.getCurrentTime(self,active) end
            if velocity or turning then anim.setSpeed(self, active, speed) end
            return
        end
        if not anim.hasGroup(self, group) then stop(resume); return end
        -- Keep the same supporting foot when Run is toggled mid-step.
        local phaseSource, phaseOffset, stamp = lower, lower==active and activeOffset or 0
        if active and (following or active==group and moving) then
            if anim.isPlaying(self,active) then
                phaseSource,phaseOffset=active,activeOffset
            elseif lastStrideTime then
                phaseSource,phaseOffset,stamp=active,activeOffset,lastStrideTime
            end
        end
        local progress = direction=='idle' and 0 or (phase(phaseSource,phaseSource=='idlesneak',stamp)-phaseOffset+offset)%1
        -- Keep the outgoing pose available while native blending gathers
        -- transforms. Cancel it only after the incoming clip is accepted.
        local outgoing=active
        if not outgoing or not anim.isPlaying(self,outgoing) then stop();outgoing=nil end
        local options = loopOptions(sources[native] or {}, false, progress, speed)
        if armed or fists then
            -- Crossbows can submit only the leg lane. Carry the free arm and
            -- grip on the same clock; weapon actions and blocking stay above it.
            options.priority, options.blendMask = anim.PRIORITY.Movement, anim.BLEND_MASK.All
        end
        if playEntrance then
            options.startKey, options.startPoint = 'start', 0
        end
        if direction == 'idle' then
            -- Leave the engine's idlesneak running underneath. Playing another
            -- group at its exact priorities makes OpenMW request it again each frame.
            -- SwimIdle is the next native idle priority, below Jump and Movement.
            options.priority = anim.PRIORITY.SwimIdle
        end
        if turning then
            options.startKey,options.stopKey,options.startPoint='start','stop',0
            options.loops,options.forceLoop=0,false
        end
        controller.playBlendedAnimation(group, options)
        if not options.skip and anim.isPlaying(self, group) then
            if outgoing and outgoing~=group then anim.cancel(self,outgoing) end
            active, base, activeOffset = group, native, offset
            lastStrideTime=moving and anim.getCurrentTime(self,active) or nil
        else
            -- Public handlers may veto the new clip. Recover the captured
            -- native gait rather than retaining a stale owned pose.
            stop(native)
        end
    end

    return {update=update,
        activeGait=function() return active end,
        ownsGroup=function(group) return group ~= nil and group == active end,
        turnSpeedScale=function()
            if not full or full.mode=='standing' or full.mode=='kneeling' then return 1 end
            local timing=cfg.sourceTurn[full.mode]
            local elapsed=anim.getCurrentTime(self,full.group)-anim.getTextKeyTime(self,full.group..': start')
            if timing.entrySeconds and elapsed<timing.entrySeconds then
                local p=math.max(0,elapsed/timing.entrySeconds)
                return 1+(timing.plantScale-1)*p*p*(3-2*p)
            end
            local p=math.max(0,math.min(1,(elapsed-timing.plantSeconds)/(timing.recoverSeconds-timing.plantSeconds)))
            return timing.plantScale+(1-timing.plantScale)*p*p*(3-2*p)
        end,
        stop=function() startFromIdle=false;pausedRecovery=nil;lastTravel=nil;observedTravelSpeed=nil;releaseFull(false);heading=nil;resetRapid();resetTurn();stop() end}
end
return M
