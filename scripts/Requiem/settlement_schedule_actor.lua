---@omw-context npc
local self=require('openmw.self')
local core=require('openmw.core')
local types=require('openmw.types')
local I=require('openmw.interfaces')
local plan=require('scripts.Requiem.settlement_schedule')
local balance=require('scripts.Requiem.balance_config')
local cfg=balance.settlementSchedule
local chairReach=balance.nightRest.walkMaxLength
local task,travel,done,issuedAt,retryAt,lastRest
local nextSeat=1
local exitDoorPassed=false
local poll,dormant,dialogue=0,false,false
local doors

local function owns(pkg)
    return travel~=nil and pkg.type=='Travel' and pkg.destPosition==travel
end
local function release()
    if not travel then return end
    I.AI.filterPackages(function(pkg)return not owns(pkg)end)
    travel=nil
end
local function blocked()
    if types.Actor.isDead(self) or not types.Actor.canMove(self)
        or I.AI.isFleeing() or (I.RequiemIllusionControl and I.RequiemIllusionControl.isControlled()) then return true end
    local observer=I.RequiemStealthObserver
    if observer and observer.getControlOwnershipSnapshot().ownsControls then return true end
    if I.NPCSchedule and I.NPCSchedule.isBusy and I.NPCSchedule.isBusy() then return true end
    local watch=I.RequiemPropertyWatch
    if watch and watch.getAttentionSnapshot().mode then return true end
    local busy,ownWalk=false,false
    I.AI.forEachPackage(function(p) if owns(p) then ownWalk=true end end)
    I.AI.forEachPackage(function(p)
        if p.type~='Wander' and not owns(p) and not (ownWalk and p.type=='AvoidDoor') then busy=true end
    end)
    return busy
end
local function furniture(key)
    local bed=I.RequiemIllusionControl
    if bed then
        local active,owner=bed.bedActivity()
        if active then
            if owner and owner~=key then bed.leaveScheduledBed() end
            return true
        end
    end
    local chair=I.RequiemChair
    if chair and chair.isUsingChair() then
        local owner=chair.scheduleOwner()
        if owner and owner~=key then chair.leaveScheduledChair()
        elseif owner and chair.isSeated() then done=key end
        return true
    end
    return false
end
local function standingPlace(chair)
    local nearby=require('openmw.nearby')
    local util=require('openmw.util')
    local diff=self.position-chair.position
    local dir=util.vector3(diff.x,diff.y,0)
    if dir:length()==0 then return end
    local nearChair=chair.position+dir:normalize()*cfg.chairStandingDistance
    return nearby.findNearestNavMeshPosition(nearChair,{
        agentBounds=types.Actor.getPathfindingAgentBounds(self),includeFlags=nearby.NAVIGATOR_FLAGS.Walk,
        searchAreaHalfExtents=util.vector3(cfg.postDistance,cfg.postDistance,cfg.postDistance)})
end
local function notify(unseen)
    core.sendGlobalEvent('RequiemSettlementArrival',{actor=self.object,index=task.index,key=task.key,
        door=task.door,unseen=unseen})
end
local function walk(point,range,now)
    if (self.position-point):length()<=range then release();return true end
    if not doors then
        doors=require('scripts.Requiem.property_watch_doors').new(self,require('openmw.nearby'),types,
            require('openmw.util'),balance.propertyWatch,nil,function(door)
                core.sendGlobalEvent('RequiemSettlementRoomDoor',{actor=self.object,key=task.key,door=door})
                return true
            end)
    end
    local probePoint,walkPoint=point,point
    -- Some bedrooms reach a downstairs exit through an upper landing behind
    -- the sleeper. Approach this reviewed ordinary door before the final exit;
    -- a direct Travel to the lower floor can otherwise push into the bed.
    if task.homeExitDoor and not exitDoorPassed then
        local door=require('openmw.nearby').getObjectByFormId(plan.formId(core,task.homeExitDoor))
        if door and door:isValid() and door.enabled and door.cell==self.cell
            and types.Door.objectIsInstance(door) and not types.Door.isTeleport(door)
            and not types.Lockable.isLocked(door)
            and not types.Lockable.getTrapSpell(door) then
            if not types.Door.isClosed(door) and (self.position-door.position):length()<=cfg.postDistance then
                exitDoorPassed=true
            else probePoint,walkPoint=door.position,door.position end
        end
    end
    -- Native Travel can refuse a locked room before taking its first step.
    -- Probe only this resident's reviewed nearby room latches, with the same
    -- first-hit ray and global access checks, even when the final post is below.
    for _,binding in ipairs(task.roomDoors or {}) do
        local door=require('openmw.nearby').getObjectByFormId(plan.formId(core,binding[1]))
        if door and door:isValid() and door.enabled and door.cell==self.cell
            and types.Door.objectIsInstance(door) and types.Door.isClosed(door) and types.Lockable.isLocked(door)
            and (door.position-self.position):length()<=balance.propertyWatch.doorReachDistance then
            probePoint=door.position
            break
        end
    end
    doors.probe(probePoint,cfg.pollSeconds)
    if task.homeExitDoor and travel and (travel-walkPoint):length()>cfg.postDistance then release();retryAt=nil end
    if travel then
        if now-issuedAt < cfg.routeTimeoutSeconds then return false end
        release();retryAt=now+cfg.routeRetrySeconds
    end
    if now>=(retryAt or 0) then
        I.AI.startPackage({type='Travel',destPosition=walkPoint,cancelOther=false})
        travel=walkPoint;issuedAt=now
    end
    return false
end

local function tavernSeat(now)
    if math.abs(self.position.z-task.landing.z)>balance.nightRest.walkArrival then
        walk(task.landing,cfg.counterDistance,now)
        return
    end
    release()
    local nearby=require('openmw.nearby')
    while nextSeat<=#task.seats do
        local id=task.seats[nextSeat]
        nextSeat=nextSeat+1
        local chair=nearby.getObjectByFormId(plan.formId(core,id))
        if chair and chair:isValid() and chair.enabled and chair.cell==self.cell
            and types.Static.objectIsInstance(chair) and (chair.owner.recordId or '')==''
            and (chair.owner.factionId or '')=='' and (self.position-chair.position):length()<=chairReach then
            -- The furniture owner grants this asynchronously. While pending or
            -- seated, furniture() retains control. A refusal resumes at nextSeat.
            if I.RequiemChair.useScheduledChair(chair,task.key) then return end
        end
    end
    nextSeat=1
    walk(task.landing,cfg.postDistance,now)
    retryAt=now+cfg.routeRetrySeconds
end

local function run()
    if not task then return end
    local hours=core.getGameTime()/3600
    local period,day=plan.period(hours)
    if task.source~=plan.placeIn(task.town or 'seyda_neen',self.cell) or period~=task.period or day~=task.day then
        release()
        return
    end
    local key=task.key
    local now=core.getSimulationTime()
    if task.home or task.kind=='bed' then
        local bed=I.RequiemIllusionControl
        local resting=false
        if bed then resting=bed.restingAtBed() end
        if resting~=nil and resting~=lastRest then
            local bedEnded=task.kind=='bed' and done==key and bed and not bed.bedActivity()
            core.sendGlobalEvent('RequiemSettlementArrival',{actor=self.object,index=task.index,key=key,
                resting=resting,bedEnded=bedEnded})
            lastRest=resting
        end
    end
    if dialogue then release();return end
    if task.home and self.recordId==balance.nightRest.resident and not self:isActive() then
        if task.kind=='pilot' and not I.RequiemIllusionControl.bedActivity() and not blocked() then
            self.object:sendEvent('RequiemNightRestPrepare',{night=day})
        elseif period~='night' and I.RequiemIllusionControl.bedActivity() then
            self.object:sendEvent('RequiemNightRestPrepare',{})
        end
    end
    if furniture(key) then return end
    if task.kind=='native' or task.kind=='quest' or task.kind=='pilot' or task.kind=='shelter' then release();return end
    if blocked() then release();return end
    if done==key and task.kind~='door' then
        local radius=task.kind=='shop' and cfg.counterDistance or cfg.dutyRadius
        if not task.duty or (self.position-task.point):length()<=radius then return end
        done=nil
    end

    if task.kind=='door' then
        if not self:isActive() or task.fast then
            if hours>=task.after then release();notify(true) end
        elseif walk(task.point,cfg.doorDistance,now) then notify(false) end
        return
    end
    if not self:isActive() then
        dormant=true
        if task.kind~='bed' or hours<task.after then return end
    end
    if task.kind=='post' or task.kind=='shop' then
        local shopping=task.kind=='shop'
        if walk(task.point,shopping and cfg.counterDistance or cfg.postDistance,now) then
            done=key
            if shopping and task.vendor and task.vendor:isValid() and task.vendor.cell==self.cell then
                local d=task.vendor.position-self.position
                self.controls.yawChange=require('openmw.util').normalizeAngle(math.atan2(d.x,d.y)-self.rotation:getYaw())
            end
        end
        return
    end
    if now<(retryAt or 0) then return end
    if task.kind=='tavernSeat' then tavernSeat(now);return end
    local obj=task.furniture
    if not obj or not obj:isValid() or not obj.enabled or obj.cell~=self.cell then return end
    local used
    if task.kind=='bed' then
        used=I.RequiemIllusionControl.useScheduledBed(obj,key,task.settled or (dormant and hours>=task.after),task.berth)
    elseif task.kind=='chair' then
        if (self.position-obj.position):length()>chairReach then
            walk(obj.position,cfg.postDistance,now)
            return
        end
        release()
        used=I.RequiemChair.useScheduledChair(obj,key)
        if not used then
            local standing=standingPlace(obj)
            if standing then walk(standing,cfg.postDistance,now) end
        end
    end
    if used and task.kind=='bed' then done=key;dormant=false
    else retryAt=now+cfg.routeRetrySeconds end
end

local function receive(nextTask)
    if not task or task.key~=nextTask.key or task.source~=nextTask.source or task.kind~=nextTask.kind or task.door~=nextTask.door then
        release()
        if not task or task.key~=nextTask.key then done=nil end
        retryAt=nil
        nextSeat=1
        exitDoorPassed=false
        dormant=not self:isActive()
    end
    lastRest=nil -- resend after a cell crossing, reload or a stale command
    task=nextTask
    run()
    task.fast=false
end
return {engineHandlers={
    onUpdate=function(dt)
        poll=poll-dt
        if poll<=0 then poll=cfg.pollSeconds;run() end
    end,
    onInactive=function() dormant=true;dialogue=false end,
    onSave=function()return {task=task,travel=travel,done=done,issuedAt=issuedAt,retryAt=retryAt,dormant=dormant,nextSeat=nextSeat,exitDoorPassed=exitDoorPassed}end,
    onLoad=function(s)
        s=s or {};task,travel,done=s.task,s.travel,s.done
        exitDoorPassed=s.exitDoorPassed==true
        issuedAt,retryAt,dormant=s.issuedAt,s.retryAt,s.dormant
        nextSeat=s.nextSeat or 1
        poll,dialogue,lastRest=0,false,nil
    end},
    eventHandlers={RequiemSettlementTask=receive,RequiemSettlementDialogue=function(active)
        dialogue=active
        if active then release() end
    end}}
