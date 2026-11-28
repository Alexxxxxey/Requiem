---@omw-context npc
-- Scheduled resident or explicitly assigned NPC. Its save data lives beside the
-- victim's spell owners, so a Nightmare can retain its exact night across a load.
local core = require('openmw.core')
local self = require('openmw.self')
local nearby = require('openmw.nearby')
local anim = require('openmw.animation')
local Actor = require('openmw.types').Actor
local I = require('openmw.interfaces')
local cfg = require('scripts.Requiem.balance_config').nightRest
local bedRules = require('scripts.Requiem.night_rest_bed')
local log = require('scripts.Requiem.debug_log')
local M = {}
local phase, night, elapsed, poll = nil, nil, 0, 0
local travel, hold, pose, resumePose, sleepQueue
local motion = require('scripts.Requiem.bed_motion')
local step = require('scripts.Requiem.furniture_step')
local bridge,armed,reloadEntry
local alignmentPath
local sleepVariant,sleepEpisode
local group = motion.group(false)
local assignment, fastRise, episode = nil, false, 0
local releaseOnActive=false
local doors
local function approachDoors(dt)
    if not doors then
        doors=require('scripts.Requiem.property_watch_doors').new(self,nearby,require('openmw.types'),
            require('openmw.util'),require('scripts.Requiem.balance_config').propertyWatch,nil,function(door)
                if not assignment or not assignment.schedule then return false end
                core.sendGlobalEvent('RequiemSettlementRoomDoor',
                    {actor=self.object,bed=assignment.bed,key=assignment.schedule,door=door})
                return true
            end,function(door)
                if not assignment then return end
                local passage=assignment.doorPassage
                if passage and passage.door==door then return end
                local normal=door.rotation*require('openmw.util').vector3(0,1,0)
                local side=(assignment.bed.position-door.position):dot(normal)
                if side==0 or (self.position-door.position):dot(normal)*side>=0 then return end
                assignment.doorPassage={door=door,origin=door.position,normal=normal,side=side>0 and 1 or -1}
            end)
    end
    doors.probe(travel,dt)
end
local function closePassedDoor()
    local passage=assignment and assignment.doorPassage
    if not passage or passage.finished then return end
    local door=passage.door
    local types=require('openmw.types')
    if not door:isValid() or not door.enabled or door.cell~=self.cell then passage.finished=true;return end
    if not types.Door.isOpen(door) then return end
    if not passage.opened then passage.opened=true;elapsed=0 end
    local offset=self.position-passage.origin
    local half=Actor.getPathfindingAgentBounds(self).halfExtents
    local clearance=cfg.arrivalDistance+math.max(half.x,half.y)
    if offset:dot(passage.normal)*passage.side<=clearance
        or offset:length()>require('scripts.Requiem.balance_config').propertyWatch.doorReachDistance
        or types.Lockable.isLocked(door) or types.Lockable.getTrapSpell(door) then return end
    -- The capsule has crossed the original doorway plane. Closing behind it
    -- frees the aisle from the open leaf; native AvoidDoor handles the swing.
    door:activateBy(self.object)
    passage.finished=true
    elapsed=0
end
local function north() return assignment and assignment.north or false end
local function fit() return assignment and assignment.fit end
local function bedHere()
    if assignment then
        local bed=assignment.bed
        if motion.profile(bed) and bed.cell==self.cell then return bed end
        return nil
    end
    return bedRules.findBed(nearby,self)
end
local function currentNight()
    if assignment and assignment.schedule and assignment.scheduleNight~=bedRules.night() then return nil end
    return assignment and assignment.episode or bedRules.night()
end
local function selectPose(bed,unloaded)
    local episode=currentNight()
    if episode~=sleepEpisode or not sleepVariant then
        sleepVariant,sleepEpisode=motion.pickSleepVariant(bed,fit()),episode
    end
    group=motion.group(north(),bed,self,fit(),sleepVariant)
    if not unloaded and not assignment and not anim.hasGroup(self,group) then group='knockout' end
end
local function transition(nextPhase)
    if log.enabled() then log.print('[Requiem:NightRest] '..tostring(phase)..' -> '..tostring(nextPhase)) end
    phase, elapsed = nextPhase, 0
end
local function place(move,matchExit)
    if move=='exit' and fit() then fit().exiting=true end
    core.sendGlobalEvent('RequiemNightRestPlace', {actor=self.object, move=move, night=night, bed=assignment and assignment.bed, assigned=assignment~=nil, north=north(), fit=fit(), vanilla=group=='knockout', token=night,
        matchPose=matchExit or (bridge~=nil and (move=='enter' or move=='adjust'))})
end
local function sameTravel(p)
    return travel and p.type == 'Travel' and p.destPosition == travel
end
local function sameHold(p)
    return p.type == 'Wander' and p.distance == 0 and p.duration == cfg.holdHours and not p.isRepeat
end
local function clearPackage()
    if doors then doors.reset() end
    if hold then self:enableAI(true) end
    if not (travel or hold) then return end
    I.AI.filterPackages(function(p)
        if sameTravel(p) then travel = nil; return false end
        if hold and sameHold(p) then hold = false; return false end
        return true
    end)
    travel, hold = nil, false
end
local function idleRoutine()
    local ownWalk=false
    if phase=='walk' then I.AI.forEachPackage(function(p) if sameTravel(p) then ownWalk=true end end) end
    local idle = true
    I.AI.forEachPackage(function(p)
        if not sameTravel(p) and not (hold and sameHold(p)) and
            (p.type ~= 'Wander' or sameHold(p)) and not (ownWalk and p.type=='AvoidDoor') then idle = false end
    end)
    return idle
end
local function available(controlled)
    return not controlled and not (I.RequiemChair and I.RequiemChair.isUsingChair()) and not Actor.isDead(self) and Actor.canMove(self)
        and Actor.stats.dynamic.fatigue(self).current > 0 and idleRoutine()
end
local function holdAtBed()
    clearPackage()
    I.AI.startPackage({type='Wander', distance=0, duration=cfg.holdHours * 3600, cancelOther=false})
    hold = true
    self:enableAI(false)
end
local function play(key, loops, speed, startPoint)
    local options = {autoDisable=false, speed=speed or 1, startKey=key, stopKey='stop', loops=loops, priority=anim.PRIORITY.Scripted,startPoint=startPoint}
    I.AnimationController.playBlendedAnimation(group, options)
    pose = options.skip ~= true and anim.isPlaying(self, group)
    return pose
end
local function cancelPose()
    if sleepQueue then anim.clearAnimationQueue(self,true) end
    sleepQueue=false
    if pose then anim.cancel(self, group) end
    pose, resumePose = false, false
end
-- SkipAnim blocks native head tracking and body turns. OpenMW advances a
-- scripted queued clip through SkipAnim, so the sleeper can still breathe.
local function holdSleep()
    if pose then anim.cancel(self,group) end
    anim.clearAnimationQueue(self,false) -- discard native Wander idles before reserving the sleep loop
    anim.playQueued(self,group,{startKey='loop start',stopKey='stop',loops=cfg.poseLoops})
    sleepQueue,pose=true,true
end
local function finish()
    require('scripts.Requiem.bed_approach').stop(self)
    step.endBedLead(self,alignmentPath,true)
    step.endBedLead(self,bridge,true)
    alignmentPath=nil
    step.cancel(self,bridge)
    bridge,armed,reloadEntry=nil,false,false
    clearPackage()
    cancelPose()
    assignment,fastRise=nil,false
    transition(nil)
end
function M.wake(reason, riseGroup)
    if not phase then return false end
    if log.enabled() then
        log.print('[Requiem:NightRest] wake '..reason)
        if reason=='placement-failed' and bedHere() then
            log.print('[Requiem:NightRest] placement',self.position,motion.anchor(bedHere(),north(),fit()),Actor.isOnGround(self))
        end
    end
    if phase=='exit' and bridge and reason=='hostile-hit' then fastRise=true;return true end
    if phase == 'exit' or phase == 'cancel-entry' then return false end
    if phase == 'walk' or phase=='align-walk' or phase=='turn' or not bedHere() or Actor.isDead(self) then
        finish()
    elseif (reason=='morning' or reason=='footsteps' or reason=='hostile-hit' or reason=='requested')
        and (phase=='asleep' or phase=='rise') then
        if phase=='rise' then
            if reason=='hostile-hit' and not fastRise then
                fastRise=true
                anim.setSpeed(self,group,cfg.attackedRiseSpeed)
            end
            return true
        end
        fastRise=reason=='hostile-hit'
        cancelPose()
        transition('rise')
        if not play('loop stop',0,fastRise and cfg.attackedRiseSpeed or 1) then
            transition('exit');place('exit')
        end
    elseif reason=='stood-up' and group~='knockout' and anim.hasGroup(self,'requiemstridefloor0') then
        local bed=bedHere()
        local height,width=motion.actorScales(self)
        bridge={from=motion.standingKey(bed,north(),self,fit()),height=height,width=width,
            riseGroup=riseGroup,keepGait=riseGroup~=nil}
        armed=false
        transition('exit')
        place('exit',true)
    else
        step.endBedLead(self,bridge,true)
        step.cancel(self,bridge)
        bridge,armed=nil,false
        if reason ~= 'stood-up' then cancelPose() end
        clearPackage()
        -- A previously accepted global enter can still be in the engine teleport queue.
        transition((phase == 'placing' or phase == 'settling') and 'cancel-entry' or 'exit')
        place('exit')
    end
    return true
end
function M.source()
    local bed=phase=='asleep' and bedHere()
    if bed and night==currentNight() and (self.position-motion.anchor(bed,north(),fit())):length()<=cfg.placementTolerance then
        return 'night-rest:'..self.id..':'..night
    end
end
-- In an unloaded home the global furniture owner can already have placed
-- the resident on their claimed bed. The animated sleep source stays separate.
function M.restingAtBed()
    if phase~='settling' or night~=currentNight() then return M.source()~=nil end
    local bed=bedHere()
    if not self:isActive() and bed and (self.position-motion.anchor(bed,north(),fit())):length()<=cfg.placementTolerance then
        return true
    end
    -- A pending placement or restoration of the same sleeping pose is not a wake.
    return nil
end
function M.usingBed()
    return (phase=='exit' and bridge~=nil) or phase=='align-walk' or phase=='turn' or phase=='step' or phase=='placing' or phase=='settling' or phase=='lying' or phase=='asleep' or phase=='rise'
end
function M.hearsFootsteps()
    if phase~='asleep' then return false end
    if assignment then return assignment.wakeOnFootsteps end
    return cfg.wakeOnFootsteps
end

local function approachFinished()
    holdAtBed()
    if group~='knockout' and anim.hasGroup(self,'requiemchairstep4') then
        local goal=motion.aisle(bedHere(),north(),fit())
        local delta=self.position-goal
        if math.sqrt(delta.x*delta.x+delta.y*delta.y)<=cfg.walkFinalArrival
            and math.abs(delta.z)<=cfg.walkStepHeight then transition('turn');return end
        local approach=require('scripts.Requiem.bed_approach')
        local bounds=Actor.getPathfindingAgentBounds(self)
        alignmentPath=approach.finishBedPath(self,bedHere(),north(),fit(),approach.pathTo(self,goal,bounds),bounds)
        if alignmentPath then transition('align-walk')else finish()end
    else transition('placing');place('enter') end
end

function M.willPlace(data)
    if not bridge or data.token~=night or data.bed~=bedHere() then return end
    if data.exiting then
        if phase~='exit' or bridge.target then return end
        armed=step.prepareBedTransfer(self,bridge,motion.facing(data.bed,north()),data.root)
        if armed then pose,resumePose=false,false
        else
            bridge=nil
            cancelPose()
        end
    elseif phase=='placing' then
        armed=true
        if not step.prepareBedTransfer(self,bridge,motion.facing(data.bed,north()),data.root) then M.wake('placement-failed') end
    end
end
function M.refused(data)
    if (phase=='placing' or (phase=='exit' and bridge)) and data.token==night and data.bed==bedHere() then finish() end
end

-- Explicit furniture use, independent of any calendar or property policy.
local function fitSide(bed,side,berth,settled)
    -- Use the same small aisle offsets as the shared player approach. A
    -- bedside lamp can block the centre while leaving a nearby entry clear.
    for _,along in ipairs(cfg.walkAisleOffsets) do
        local placement=motion.fit(bed,side,self,nearby,along,nil,berth)
        local aisle=motion.aisle(bed,side,placement)
        local close=(self.position-aisle):length()<=cfg.arrivalDistance
        if motion.clearEdge(bed,side,self,placement,nearby,close and not settled) then
            if close or settled then return placement end
            local status=nearby.findPath(self.position,aisle,{agentBounds=Actor.getPathfindingAgentBounds(self)})
            if status==nearby.FIND_PATH_STATUS.Success then return placement end
        end
    end
end

function M.request(data,controlled)
    local bed=data and data.bed
    if phase or not motion.profile(bed) or bed.cell~=self.cell or not available(controlled) then return false end
    local berth=data.berth or 1
    if not motion.accepts(bed,self,berth) then return false end
    local side=data.north
    if type(side)~='boolean' then
        side=(self.position-motion.aisle(bed,true)):length() < (self.position-motion.aisle(bed,false)):length()
    end
    local offscreen=data.schedule and data.settled and not self:isActive()
    local chosen,chosenFit
    if offscreen then
        chosen=motion.sides(bed,side,berth)[1]
        chosenFit={berth=berth}
    else
        for _,candidate in ipairs(motion.sides(bed,side,berth)) do
            local placement=fitSide(bed,candidate,berth,data.schedule and data.settled)
            if placement then chosen,chosenFit=candidate,placement;break end
        end
        if chosen==nil or not anim.hasGroup(self,motion.group(chosen,bed,self,chosenFit)) then return false end
    end
    episode=episode+1
    local reacts=data.wakeOnFootsteps
    if reacts==nil then reacts=cfg.wakeOnFootsteps end
    assignment={bed=bed,north=chosen,fit=chosenFit,episode='use-'..episode,wakeOnFootsteps=reacts==true,
        schedule=data.schedule,scheduleNight=data.schedule and bedRules.night(),offscreen=offscreen or nil}
    selectPose(bed,offscreen)
    night,travel=assignment.episode,motion.aisle(bed,chosen,chosenFit)
    if data.schedule and data.settled then
        if not offscreen then holdAtBed() end
        transition('settling')
        place('settle')
    elseif (self.position-travel):length()<=cfg.arrivalDistance then
        approachFinished()
    else
        I.AI.startPackage({type='Travel',destPosition=travel,cancelOther=false})
        transition('walk')
    end
    return true
end
function M.activity()
    return phase ~= nil, assignment and assignment.schedule
end
local function leaveInactive()
    -- There is no skeleton to update. Retire its last owned clip on activation.
    clearPackage()
    releaseOnActive=(bridge and bridge.group) or ((pose or sleepQueue) and group)
    bridge,armed,reloadEntry=nil,false,false
    pose,resumePose=false,false
    place('exit')
    assignment,fastRise=nil,false
    transition(nil)
end
function M.leaveScheduled()
    if not assignment or not assignment.schedule then return end
    if self:isActive() then return M.wake('requested') end
    leaveInactive()
    return true
end
-- Only the local owner can tell a routine Wander from combat, quests, spell
-- control or an already interrupted night. No skeleton exists in an inactive cell.
function M.prepare(tonight, controlled)
    if assignment or self:isActive() or tonight ~= bedRules.night() or not bedRules.atHome(self) then return end
    if not tonight then
        if phase == 'asleep' or phase == 'settling' then
            leaveInactive()
        end
    elseif (tonight ~= night or phase == 'settling') and available(controlled) then
        clearPackage()
        night, pose, resumePose = tonight, false, false
        selectPose(bedHere(),true)
        transition('settling')
        place('settle')
    end
end
function M.active(controlled)
    if phase=='settling' and bridge then step.cancel(self,bridge);bridge=nil;armed=false end
    if releaseOnActive then
        if sleepQueue then anim.clearAnimationQueue(self,true) end
        anim.cancel(self,releaseOnActive)
        sleepQueue,pose,resumePose,releaseOnActive=false,false,false,false
    end
    if not assignment and not bedRules.isResident(nearby,self) then return end
    if hold then self:enableAI(false) end
    local tonight = currentNight()
    if not tonight or not bedHere() or not available(controlled) then return end
    if night == tonight and phase ~= 'asleep' and phase ~= 'settling' then return end
    local preparedGroup = group
    local bed=bedHere()
    local refitted=assignment and assignment.offscreen
    if assignment and assignment.offscreen then
        assignment.offscreen=nil
        for _,side in ipairs(motion.sides(bed,north(),assignment.fit and assignment.fit.berth)) do
            local placement=fitSide(bed,side,assignment.fit and assignment.fit.berth,true)
            if placement then
                assignment.north,assignment.fit=side,placement
                break
            end
        end
        if not assignment.fit then M.wake('placement-failed');return end
    end
    selectPose(bed)
    if not bed or not anim.hasGroup(self, group) then M.wake('animation-unavailable');return end
    -- Refitting can change the side, contact height and clip. The old world
    -- rotation/root belongs to the unloaded fit, even if the NPC was asleep.
    if night == tonight and phase == 'asleep' and not refitted then
        if resumePose then
            cancelPose()
            if not play('loop start', cfg.poseLoops) then M.wake('animation-unavailable') end
        end
        return
    end
    local onBed = not refitted and preparedGroup == group and night == tonight and phase == 'settling'
        and (self.position - motion.anchor(bed,north(),fit())):length() <= cfg.placementTolerance
    if not hold then holdAtBed() end
    night, resumePose = tonight, false
    transition('settling')
    -- Establish the stationary pose before the first visible frame.
    if pose and anim.isPlaying(self, group) then cancelPose() end
    if play('loop start', cfg.poseLoops) and onBed then transition('asleep') end
    if not onBed then place('settle') end
end
function M.update(dt, controlled)
    if not phase then
        if not bedRules.isResident(nearby,self) then return end
        poll = poll - dt
        if poll > 0 then return end
        poll = cfg.idlePollSeconds
        local tonight = bedRules.night()
        if not tonight or tonight == night or not bedRules.atHome(self) or not available(controlled) then return end
        local bed=bedHere()
        if not bed then return end
        selectPose(bed)
        if not bed or not anim.hasGroup(self, group) then return end
        travel = motion.aisle(bed,north(),fit())
        night = tonight
        I.AI.startPackage({type='Travel', destPosition=travel, cancelOther=false})
        transition('walk')
        return
    end

    if reloadEntry then
        if not self:isActive() or not anim.hasAnimation(self) then return end
        reloadEntry=false
        if phase=='placing' and bridge then
            local bed=bedHere()
            if bed and not motion.inColumn(bed,north(),self,fit()) then armed=false;place('enter')
            elseif not armed then place('adjust') end
        elseif phase=='exit' and bridge then
            local bed=bedHere()
            if bed and not bridge.target then
                armed=motion.atEntry(bed,north(),self,fit())
                if not armed then
                    step.show(self,bridge,motion.facing(bed,north()))
                    place('exit',true)
                end
            end
        end
    end
    elapsed = elapsed + dt
    local bed=bedHere()
    if not bed or Actor.isDead(self) then finish(); return end
    local mattress = motion.anchor(bed,north(),fit())
    local distance = (self.position - mattress):length()
    if M.usingBed() then
        self.controls.movement=0
        self.controls.sideMovement=0
        self.controls.yawChange=0
    end
    if phase == 'cancel-entry' then
        if elapsed < cfg.placementTimeoutSeconds then return end
        transition('exit')
        place('exit')
    end
    if phase == 'exit' then
        if bridge then
            if armed and not bridge.stride and not step.showBedTransfer(self,bridge,motion.facing(bed,north())) then finish();return end
            if controlled or elapsed>=cfg.supportTimeoutSeconds then
                place('exit')
                finish()
            elseif armed and (bridge.target or motion.atEntry(bed,north(),self,fit())) then
                -- The capsule is now in the aisle. Walk out the remaining visible
                -- offset before returning the skeleton and movement to native AI.
                bridge.target=bridge.target or self.position
                local done=step.bedStride(self,bridge,motion.facing(bed,north()),'requiemstridefloor0',
                    fastRise and cfg.attackedRiseSpeed or 1,dt,cfg.bedsideStep)
                if done~=false then finish() end
            end
            return
        end
        if (self.position - motion.aisle(bed,north(),fit())):length() <= cfg.placementTolerance then
            finish()
        elseif elapsed >= cfg.placementTimeoutSeconds then
            -- The deferred release owns one exit. A blocked aisle must not
            -- keep the NPC locked in the furniture state indefinitely.
            finish()
        end
        return
    end
    if phase=='rise' then
        if controlled or distance>cfg.maxBedDisplacement then M.wake('interrupted');return end
        if resumePose then
            resumePose=false
            play('loop stop',0,fastRise and cfg.attackedRiseSpeed or 1)
        elseif dt>0 and step.leavingRise(self,group) then
            M.wake('stood-up',group)
        elseif not anim.isPlaying(self,group) or elapsed>=cfg.riseTimeoutSeconds then
            local interrupted=group~='knockout' and anim.hasGroup(self,'requiemstridefloor0')
                and anim.getCompletion(self,group)~=1
            M.wake(interrupted and 'interrupted' or 'stood-up')
        end
        return
    end
    if not available(controlled) then M.wake('interrupted'); return end
    if night ~= currentNight() then M.wake('morning'); return end
    if phase=='asleep' and distance>cfg.placementTolerance then M.wake('displaced');return end
    if phase=='asleep' and not resumePose then
        if not sleepQueue then
            holdSleep()
            elapsed=0
            return
        end
        anim.skipAnimationThisFrame(self)
        if not anim.isPlaying(self,group) and elapsed<cfg.placementTimeoutSeconds then return end
    end


    if phase == 'walk' then
        closePassedDoor()
        approachDoors(dt)
        if (self.position - travel):length() <= cfg.arrivalDistance then
            approachFinished()
        elseif elapsed >= cfg.routeTimeoutSeconds then finish() end
    elseif phase=='align-walk' then
        local result=require('scripts.Requiem.bed_approach').step(self,alignmentPath,dt,motion.facing(bed,north()):getYaw())
        if result=='arrived' then step.endBedLead(self,alignmentPath,false);transition('turn')
        elseif result=='blocked' or elapsed>=cfg.walkTimeoutSeconds then finish()
        else step.leadBedWalk(self,alignmentPath,bed,north(),fit(),dt) end
    elseif phase=='turn' then
        local settled=require('scripts.Requiem.bed_approach').settleTurn(alignmentPath,dt)
        if (step.turn(self,motion.facing(bed,north()),dt,cfg.bedsideWalk) and settled) or elapsed>=require('scripts.Requiem.balance_config').furnitureStep.finalTurnTimeout then
            self.controls.yawChange=0
            bridge=step.begin(self,motion.facing(bed,north()),mattress,motion.aisle(bed,north(),fit()),motion.actorScales(self))
            if not bridge then finish();return end
            step.takeBedLead(self,alignmentPath,bridge)
            alignmentPath=nil
            bridge.keepGait=true
            armed=false
            transition('placing')
            place('enter')
        end
    elseif phase=='step' then
        if distance>cfg.placementTolerance then M.wake('displaced');return end
        local done,startPoint=step.stepIntoBed(self,bridge,motion.facing(bed,north()),group,dt)
        if done==nil then M.wake('placement-failed')
        elseif done then
            if play('start',cfg.poseLoops,nil,startPoint) then bridge=nil;transition('lying') else M.wake('animation-unavailable') end
        end
    elseif phase == 'placing' then
        if bridge then
            if not armed then
                if elapsed>=cfg.supportTimeoutSeconds then M.wake('placement-failed') end
                return
            end
            if not assignment and not step.showBedTransfer(self,bridge,motion.facing(bed,north())) then
                M.wake('placement-failed');return
            end
        end
        local arrived=(self.position-(group=='knockout' and bedRules.point(bed,cfg.entry) or mattress)):length()<=cfg.placementTolerance
        if assignment then
            if bridge then
                arrived=step.alignBedEntry(self,bed,north(),fit(),bridge,dt)
                if arrived==nil then M.wake('placement-failed');return end
            else
                if not pose and motion.inColumn(bed,north(),self,fit()) then play('start',cfg.poseLoops,0) end
                arrived=motion.refine(bed,north(),self,fit(),dt,false)
            end
            if arrived then
                cancelPose()
                selectPose(bed)
                place('aligned')
            end
        end
        if arrived and bridge then
            if not assignment then bridge.target,bridge.strideGroup=motion.standingKey(bed,north(),self,fit()) end
            transition('step')
        elseif arrived then
            if play('start',cfg.poseLoops) then transition('lying') else M.wake('animation-unavailable') end
        elseif elapsed>=cfg.supportTimeoutSeconds then
            if motion.alternate(bed,fit(),self,north()) then
                elapsed=0
                armed=false
                place('adjust')
            else M.wake('placement-failed') end
        end
    elseif phase == 'settling' then
        if not pose or resumePose then
            resumePose = false
            play('loop start', cfg.poseLoops)
        end
        if pose and anim.isPlaying(self, group)
            and (self.position - motion.anchor(bed,north(),fit())):length() <= cfg.placementTolerance then
            transition('asleep')
        elseif elapsed >= cfg.placementTimeoutSeconds then M.wake('placement-failed') end
    elseif distance > cfg.maxBedDisplacement then
        finish()
    else
        if resumePose then
            resumePose = false
            if not play(phase == 'asleep' and 'loop start' or 'start', cfg.poseLoops) then
                M.wake('animation-unavailable'); return
            end
        end
        if not anim.isPlaying(self, group) then M.wake('interrupted'); return end
        if phase == 'lying' then
            local loopStart = anim.getTextKeyTime(self, group..': loop start')
            local start = anim.getTextKeyTime(self, group..': start') or 0
            if loopStart and loopStart>=0 and anim.getCurrentTime(self,group)>=loopStart
                and distance<=cfg.placementTolerance then
                transition('asleep')
            elseif elapsed >= cfg.placementTimeoutSeconds + math.max(0, (loopStart or 0) - start) then
                M.wake('missing-sleep-pose')
            end
        end
    end
end
function M.inactive()
    if reloadEntry then return end
    step.endBedLead(self,alignmentPath,true)
    step.endBedLead(self,bridge,true)
    if phase=='exit' and bridge then leaveInactive();return end
    resumePose = pose
    if phase=='walk' or phase=='align-walk' or phase=='turn' or phase=='placing' or phase=='step' or phase=='lying' then transition('settling') end
end
function M.save()
    return {phase=phase,bridge=bridge,alignmentPath=alignmentPath,armed=armed,night=night, travel=travel, hold=hold, pose=pose, group=group, elapsed=elapsed,assignment=assignment,episode=episode,fastRise=fastRise,sleepQueue=sleepQueue,releaseOnActive=releaseOnActive,sleepVariant=sleepVariant,sleepEpisode=sleepEpisode}
end
function M.load(saved)
    if doors then doors.reset() end
    saved = saved or {}
    sleepVariant,sleepEpisode=saved.sleepVariant,saved.sleepEpisode
    bridge,armed=saved.bridge,saved.armed
    if bridge then bridge.keepGait,bridge.lead,bridge.leadDrop=nil,nil,nil end
    alignmentPath=saved.alignmentPath
    if bridge and bridge.stride then bridge.stride.playing=false end
    reloadEntry=saved.phase=='turn' or bridge~=nil
    assignment,episode,fastRise=saved.assignment,saved.episode or 0,saved.fastRise
    sleepQueue,releaseOnActive=saved.sleepQueue,saved.releaseOnActive
    group = saved.group or motion.group(false)
    phase, night, elapsed, poll = saved.phase, saved.night, saved.elapsed or 0, 0
    travel, hold, pose, resumePose = saved.travel, saved.hold, saved.pose, saved.pose
end
return M
