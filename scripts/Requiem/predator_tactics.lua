-- Observer-owned tactical locomotion. Input contains copied, confirmed visual
-- evidence only; this module never reads a target's live position or rotation.
local M={}
local interruptGroups={'attack1','attack2','attack3','swimattack1',
    'hit1','hit2','hit3','knockdown','knockout','spellcast'}
function M.new(self,nearby,types,util,I,core,cfg,otherOwner,log)
    local animation=require('openmw.animation')
    local report=log or function() end
    local runner=require('scripts.Requiem.property_watch_run').new(
        self,nearby,types,util,I,cfg,report,nil,otherOwner)
    local attacks=require('scripts.Requiem.predator_attacks').new(
        self,nearby,types,util,I,core,cfg.attacks,runner,otherOwner,report)
    local evasion=require('scripts.Requiem.predator_evasion').new(
        self,types,util,core,animation,cfg.evasion,runner,report)
    local context,assignment,targetId
    local observedPoint,observedTime
    local age,heartbeat,phaseElapsed,nativeRemaining=0,0,0,cfg.initialAttackSeconds
    local phase,desiredAngle,goal,goalOrigin='native',nil,nil,nil
    local flankReadyAt,turnArrived=0,false
    local announced=false
    local function valid(actor) return actor and actor:isValid() end
    local function angleDelta(value) return (value+math.pi)%(2*math.pi)-math.pi end
    local function intent(active)
        core.sendGlobalEvent('Requiem_PredatorIntent',{
            source=self.object,target=context and context.target,active=active})
        announced=active;heartbeat=0
    end
    local function deferFlank()
        if phase=='flank' or phase=='approach' then flankReadyAt=core.getSimulationTime()+cfg.flankCooldownSeconds end
    end
    local function release(reason)
        if context and runner.isOwned() then report('TACTIC_RELEASE | reason='..tostring(reason or 'lifecycle')) end
        deferFlank()
        if attacks then attacks.cancel('tactic-release') end
        if evasion then evasion.cancel('tactic-release') end
        runner.release()
        if announced then intent(false) end
        context=nil;assignment=nil;targetId=nil;goal=nil;goalOrigin=nil;desiredAngle=nil
        observedPoint=nil;observedTime=nil
        phase='native';phaseElapsed=0;nativeRemaining=cfg.initialAttackSeconds
        turnArrived=false
    end
    local function native(reason)
        deferFlank()
        if attacks then attacks.cancel('native:'..tostring(reason)) end
        if evasion then evasion.cancel('native:'..tostring(reason)) end
        if phase=='flank' or phase=='approach' then report('NATIVE_ATTACK_WINDOW | reason='..tostring(reason)) end
        runner.release();phase='native';phaseElapsed=0;goal=nil;goalOrigin=nil;desiredAngle=nil
        nativeRemaining=cfg.nativeAttackSeconds
        turnArrived=false
    end
    local function busyAnimation()
        -- Never interrupt a native bite, hit reaction or knockdown to circle.
        for _,group in ipairs(interruptGroups) do
            if animation.isPlaying(self,group) then
                return group,group~='attack1' and group~='attack2' and group~='attack3' and group~='swimattack1'
            end
        end
        return false
    end
    local function canEvade()
        return not busyAnimation() and (not attacks or attacks.canEvade())
    end
    local function soloSide()
        local sum=0
        for i=1,#tostring(self.id) do sum=sum+string.byte(tostring(self.id),i) end
        return sum%2==0 and 1 or -1
    end
    local function update(dt)
        if dt<=0 then return end
        age=age+dt;heartbeat=heartbeat+dt
        if cfg.enabled~=true or not context then release('inactive-or-no-sight');return end
        if age>(context.turnMemory and cfg.turnMemorySeconds or cfg.intentTtl) then
            release(context.turnMemory and 'turn-memory-expired' or 'evidence-expired');return
        end
        if not valid(context.target) or types.Actor.isDead(context.target)
            or types.Actor.isDead(self) or not types.Actor.canMove(self)
            or types.Actor.isSwimming(self) or otherOwner()==true
            or not I.AI or I.AI.isFleeing() then release('actor-state-or-control');return end
        local active=I.AI.getActivePackage()
        if not active or active.type~='Combat' or active.target~=context.target then release('combat-target');return end
        if context.turnMemory and announced then intent(false) end
        if not context.turnMemory and (not announced or heartbeat>=cfg.intentInterval) then intent(true) end
        if evasion then
            local handled,finished=evasion.update(context,dt,canEvade)
            if handled then
                if attacks then attacks.cancel('evasion-before-commit') end
                phase=attacks and 'approach' or 'native';phaseElapsed=0
                goal=nil;goalOrigin=nil;turnArrived=false
                return
            end
            if finished then
                phase=attacks and 'approach' or 'native';phaseElapsed=0
                goal=nil;goalOrigin=nil;turnArrived=false
            end
        end
        if context.turnMemory then
            -- Turning into a forward-running arc can put the opponent outside
            -- our cone. Finish only the already selected leg at its frozen
            -- destination, then face the last sight to regain vision under the
            -- same lease. No live tracking, prediction, new leg or pack cue.
            if announced then intent(false) end
            phaseElapsed=phaseElapsed+dt
            local group,reaction=busyAnimation()
            if age>cfg.turnMemorySeconds or phaseElapsed>=cfg.flankSeconds
                or reaction or not goal then release('turn-memory-expired-or-interrupted');return end
            if group then
                if not runner.hold(dt,context.point) then release('turn-native-bite') end
                return
            end
            if runner.hasArrived() or (self.position-goal):length()<=cfg.arrivalDistance then turnArrived=true end
            if turnArrived then
                if not runner.hold(dt,context.point) then release('turn-facing') end
            elseif not runner.update(goal,dt) then release('turn-route') end
            return
        end
        if (self.position-context.point):length()>cfg.maxFlankDistance then native('range');return end
        local now=core.getSimulationTime()
        local slot=assignment and assignment.expiresAt>now and assignment or nil
        local frontal=slot and slot.count>1 and slot.slot==1
        local distance=(self.position-context.point):length()
        if attacks then
            -- A point-blank bite must not hand off to an ineligible flank and
            -- release/reacquire native AI every time its recovery ends.
            local pressure=frontal or distance<cfg.minFlankDistance or now<flankReadyAt
            local handled,flank=attacks.update(context,dt,phase=='flank' and 'running' or true,pressure)
            if handled then
                if phase=='flank' then
                    report('ATTACK_FROM_FLANK')
                end
                if phase~='approach' then
                    phase='approach';phaseElapsed=0
                end
                goal=nil;goalOrigin=nil;turnArrived=false
                return
            end
            if flank then
                local offset=slot and slot.count>1 and slot.angleDegrees or soloSide()*cfg.soloFlankDegrees
                phase='flank';phaseElapsed=0;goal=nil;goalOrigin=nil
                desiredAngle=context.facing+math.rad(offset)
            end
        end
        local point=context.point
        if distance<cfg.minFlankDistance or distance>cfg.maxFlankDistance then native('range');return end
        local lead=context.velocity*cfg.predictionLeadSeconds
        local leadDistance=lead:length()
        if leadDistance>cfg.predictionMaxLeadDistance then lead=lead*(cfg.predictionMaxLeadDistance/leadDistance) end
        local center=point+lead
        local delta=self.position-center
        if phase=='native' then
            runner.update(nil,dt) -- Let a failed-route retry elapse during native combat too.
            if runner.isOwned() then return end -- Restoration can retry without losing the saved owner.
            nativeRemaining=math.max(0,nativeRemaining-dt)
            if nativeRemaining>0 or now<flankReadyAt or busyAnimation() then return end
            local now=core.getSimulationTime()
            local slot=assignment and assignment.expiresAt>now and assignment or nil
            if frontal and attacks then
                phase='approach';phaseElapsed=0;goal=nil
            else
                if frontal then return end -- native frontal pressure for unsupported actors
                local offset=slot and slot.count>1 and slot.angleDegrees or soloSide()*cfg.soloFlankDegrees
                desiredAngle=context.facing+math.rad(offset)
                phase='flank';phaseElapsed=0;goal=nil
                report('FLANK | angle='..tostring(offset)..' | pack='..tostring(slot and slot.count or 1))
            end
        end
        phaseElapsed=phaseElapsed+dt
        if phaseElapsed>=cfg.flankSeconds then native('timeout');return end
        local group,reaction=busyAnimation()
        -- A bite queued just before native AI was paused may begin a frame
        -- after acquisition. Let its animation/hit finish without handing AI
        -- straight back and starting another bite cycle. Reactions still yield.
        if reaction or (group and not runner.isOwned()) then native('animation:'..group);return end
        if group then
            if not runner.hold(dt,context.point) then native('queued-bite-owner') end
            return
        end
        local currentAngle=math.atan2(-delta.x,delta.y) -- rotateZ: forward=(-sin(yaw),cos(yaw))
        local remaining=desiredAngle and angleDelta(desiredAngle-currentAngle) or 0
        if phase=='flank' and attacks and distance<=cfg.attackApproachDistance
            and math.abs(remaining)<=math.rad(cfg.attackApproachArcDegrees) then
            phase='approach';phaseElapsed=0;goal=nil;goalOrigin=nil
            report('ATTACK_APPROACH | from=flank | range='..string.format('%.1f',distance))
        end
        if phase=='approach' then
            goal=attacks.approachGoal(context)
            if not goal then native('approach-close');return end
            if not runner.update(goal,dt) then native('approach-route') end
            return
        end
        if not goal or (self.position-goal):length()<=cfg.arrivalDistance or runner.hasArrived() then
            local step=math.rad(cfg.circleStepDegrees)
            local nextAngle=currentAngle+math.max(-step,math.min(step,remaining))
            -- Close flanks keep their current radius instead of backing out to
            -- the distant-approach circle after every bite.
            local radius=math.max(math.min(cfg.circleRadius,delta:length()),
                delta:length()-cfg.approachClosingDistance)
            goal=center+util.vector3(-math.sin(nextAngle)*radius,
                math.cos(nextAngle)*radius,0)
            local arrival=goal-self.position
            if math.abs(remaining)<=step
                and arrival.x*arrival.x+arrival.y*arrival.y<=cfg.arrivalDistance^2 then
                native('arrived');return
            end
        else
            -- Translate a latched arc with newly observed motion. Its bearing
            -- does not chase the player's changing facing every frame.
            goal=goal+(center-goalOrigin)
        end
        goalOrigin=util.vector3(center.x,center.y,center.z)
        if not runner.update(goal,dt) then native('route') end
    end
    return {
        observe=function(sample)
            if not sample then release('lost-sight');return end
            if context and context.turnMemory and turnArrived then goal=nil end
            turnArrived=false
            context=sample;age=0
            if targetId~=sample.target.id then
                release('target-change');context=sample;targetId=sample.target.id
            end
            local now=core.getSimulationTime()
            local elapsed=observedTime and now-observedTime or 0
            sample.velocity=util.vector3(0,0,0)
            if observedPoint and elapsed>0 and elapsed<=cfg.intentTtl then
                local velocity=sample.point-observedPoint
                velocity=util.vector3(velocity.x/elapsed,velocity.y/elapsed,0)
                if velocity:length()<=cfg.predictionMaxSpeed then sample.velocity=velocity end
            end
            observedPoint=util.vector3(sample.point.x,sample.point.y,sample.point.z)
            observedTime=now
            if evasion then evasion.observe(sample) end
        end,
        update=update,
        keepTurnLeg=function()
            if context and evasion and evasion.keepTurnLeg() and age<=cfg.turnMemorySeconds then
                context.turnMemory=true
                return true
            end
            if context and (phase=='flank' or phase=='approach') and goal
                and runner.isOwned() and age<=cfg.turnMemorySeconds then
                context.turnMemory=true
                return true
            end
            return false
        end,
        release=release,
        slot=function(data)
            if type(data)=='table' and context and data.target==context.target
                and type(data.slot)=='number' and type(data.count)=='number'
                and data.slot>=1 and data.slot<=data.count and type(data.angleDegrees)=='number'
                and type(data.expiresAt)=='number' then assignment=data end
        end,
        isOwned=runner.isOwned,
        save=function() return {owned=runner.isOwned(),attacks=attacks and attacks.save(),
            evasion=evasion and evasion.save(),
            flankRemaining=math.max(0,flankReadyAt-core.getSimulationTime())} end,
        recover=function(data)
            release();runner.recover(type(data)=='table' and data.owned==true)
            if attacks then attacks.recover(type(data)=='table' and data.attacks) end
            if evasion then evasion.recover(type(data)=='table' and data.evasion) end
            flankReadyAt=core.getSimulationTime()+math.max(0,tonumber(type(data)=='table' and data.flankRemaining) or 0)
            runner.release()
        end,
    }
end
return M
