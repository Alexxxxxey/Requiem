-- Action executor inside Predator Tactics. Shares its navigation/control lease;
-- only copied sight selects a target/goal. Physical rays decide contact at Hit.
local M={}
function M.new(self,nearby,types,util,I,core,cfg,runner,otherOwner,log)
    local flightRay=cfg and cfg.contactGeometry=='flightRay'
    if not cfg or cfg.enabled~=true or self.recordId:lower()~=cfg.recordId
        or not I.AnimationController or not I.AnimationController.addTextKeyHandler
        or not I.AnimationController.addAnimationEndedHandler
        or not I.AnimationController.addPlayBlendedAnimationHandler
        or (not cfg.nativeAI and (not runner or not runner.isOwned or (not flightRay and not runner.hold))) then return nil end
    local anim=require('openmw.animation')
    if not cfg.nativeAI and (not I.AnimationController.playBlendedAnimation or not anim.hasGroup
        or not anim.getTextKeyTime or not anim.cancel) then return nil end
    local surfaceBite=cfg.contactGeometry=='surfaceGap'
    local flightApproach=cfg.nativeAI and cfg.nativeFlightApproach
    local nativeApproach=cfg.nativeApproachGap or flightApproach
    local rayContact
    local geometry=surfaceBite and require('scripts.Requiem.melee_contact_geometry')
    local variantNames=(surfaceBite or flightRay) and cfg.normalVariants or {'normal','power','running'}
    if type(variantNames)~='table' or #variantNames==0 then return nil end
    local report=log or function() end
    local state,sample,lastPosition,nativeObserved,lastFlightResult
    local powerRemaining,runningRemaining,normalCount,serial=0,0,0,0
    local runSeconds,runDistance=0,0
    local runVelocity=util.vector3(0,0,0)
    local ownPlay=false
    local cooldownClock=core.getSimulationTime()
    local function advanceCooldowns()
        local now=core.getSimulationTime()
        local elapsed=math.max(0,now-cooldownClock);cooldownClock=now
        powerRemaining=math.max(0,powerRemaining-elapsed)
        runningRemaining=math.max(0,runningRemaining-elapsed)
    end
    local groupsReady=false
    local function ready()
        if groupsReady then return true end
        -- Actor animations are initialized after local scripts load. Query
        -- groups only when combat actually requests the first action.
        for _,name in ipairs(variantNames) do
            local group=cfg[name] and cfg[name].group
            if not group then return false end
            if not anim.hasGroup(self,group) or anim.getTextKeyTime(self,group..': hit')<0 then return false end
        end
        groupsReady=true;return true
    end
    local function copy(p) return util.vector3(p.x,p.y,p.z) end
    local function planar(p) return util.vector3(p.x,p.y,0) end
    local function contactDirection(degrees)
        local angle=math.rad(degrees)
        local direction=self.rotation*util.vector3(-math.sin(angle),math.cos(angle),0)
        if cfg.horizontalContact then
            direction=planar(direction)
            local length=direction:length()
            if length>0 then direction=direction*(1/length) end
        end
        return direction
    end
    local function contactOrigin()
        local scale=cfg.scaleContactHeight and self.scale or 1
        return self.position+util.vector3(0,0,cfg.contactHeight*scale)
            +contactDirection(0)*((cfg.contactForward or 0)*scale)
    end
    local function busy()
        for _,group in ipairs({'attack1','attack2','attack3','swimattack1','swimattack2','swimattack3',
            'hit1','hit2','hit3','knockdown','knockout','spellcast'}) do
            if anim.isPlaying(self,group) then return group end
        end
    end
    local function clear(reason,cancelPlayback)
        advanceCooldowns()
        local old=state;state=nil
        if flightRay and old then
            lastFlightResult={active=false,finished=true,phase='cancelled',cancelled=reason,
                hit=old.hit==true,connected=old.connected==true,serial=serial}
        end
        runSeconds=0;runDistance=0;lastPosition=nil
        runVelocity=util.vector3(0,0,0)
        if old and old.played and cancelPlayback~=false then pcall(anim.cancel,self,old.def.group) end
        if old then report('ATTACK_CANCEL | reason='..tostring(reason)) end
    end
    local function allowed()
        if not sample or sample.turnMemory or not sample.target or not sample.target:isValid()
            or flightRay and sample.fresh~=true
            or types.Actor.isDead(sample.target) or types.Actor.isDead(self)
            or not types.Actor.canMove(self) or types.Actor.isSwimming(self) or otherOwner()~=false
            or not I.AI or I.AI.isFleeing() then return false end
        local active=I.AI.getActivePackage()
        return active and active.type=='Combat' and active.target==sample.target
    end
    local function biteWitness(victim,point)
        if not self.cell or not victim.cell or not self.cell:isInSameSpace(victim) then return nil,'different-space' end
        local relative=self.rotation:inverse()*(point-self.position)
        if math.abs(relative.z)>cfg.maxVerticalDistance then return nil,'height' end
        if math.abs(math.atan2(relative.x,relative.y))>math.rad(cfg.contactArcDegrees) then return nil,'contact-arc' end
        return geometry.creatureContact(nearby,self,victim,point,util,cfg)
    end
    local function smallContact(victim,variant,native)
        local witness,reason=biteWitness(victim,copy(victim.position))
        if witness and witness.gap<=cfg.reach then
            victim:sendEvent('Requiem_PredatorAttackContact',{
                attacker=self.object,serial=serial,variant=variant,
                time=core.getSimulationTime(),hitPos=witness.hitPos,nativeObserved=native==true,
                surfaceGap=witness.gap,sourceSurface=witness.sourceSurface,
                targetSurface=witness.targetSurface})
            report('ATTACK_HIT | variant='..variant..' | serial='..serial
                ..string.format(' | surfaceGap=%.1f | reach=%.1f',witness.gap,cfg.reach))
        else
            report('ATTACK_MISS | variant='..variant..' | serial='..serial
                ..' | reason='..tostring(reason or 'surface-range')
                ..' | surfaceGap='..tostring(witness and witness.gap)..' | reach='..tostring(cfg.reach))
        end
    end
    local function nativeTarget()
        if types.Actor.isDead(self) or not types.Actor.canMove(self)
            or not I.AI or not types.Actor.getEquipment or not types.Actor.EQUIPMENT_SLOT then return end
        if types.Actor.getEquipment(self,types.Actor.EQUIPMENT_SLOT.CarriedRight) then return end
        local active=I.AI.getActivePackage()
        local target=active and active.type=='Combat' and active.target
        if not target or not target:isValid() or types.Actor.isDead(target) then return end
        return target
    end
    local step,standOff
    local tactic=cfg.nativeAI and cfg.recoveryTactic
    local recovery,sight,sightAt
    local side=1
    local function stopRecovery(reason)
        if not recovery then return end
        report('RECOVERY_END | reason='..tostring(reason))
        recovery=nil
        if runner and runner.isOwned() then runner.release() end
    end
    local function observeRecovery(context)
        if not tactic then return end
        if not context then sight=nil;sightAt=nil;stopRecovery('lost-sight');return end
        if recovery and context.target~=recovery.target then stopRecovery('target-change') end
        sight={target=context.target,point=copy(context.point)}
        sightAt=core.getSimulationTime()
        if recovery then recovery.turnMemory=false end
    end
    local function recoveryReaction(group)
        for _,name in ipairs({'attack1','attack2','attack3','swimattack1','swimattack2','swimattack3',
            'hit1','hit2','hit3','knockdown','knockout','spellcast'}) do
            if name~=group and anim.isPlaying(self,name) then return true end
        end
        return false
    end
    local function beginRecovery(group,target,power,remaining)
        if not tactic or not runner or recovery or tactic.powerOnly and not power
            or not sight or sight.target~=target or nativeTarget()~=target
            or core.getSimulationTime()-sightAt>tactic.evidenceSeconds
            or otherOwner() or types.Actor.isSwimming(self) or I.AI.isFleeing()
            or not anim.isPlaying(self,group) or recoveryReaction(group) or remaining<=0 then return end
        local now=core.getSimulationTime()
        local delta=planar(self.position-sight.point)
        if tactic.mode=='circle' and (delta:length()>tactic.maxDistance or delta:length()==0) then return end
        step=nil
        recovery={group=group,target=target,point=copy(sight.point),started=now,
            untilTime=now+math.min(remaining,tactic.durationSeconds)}
        if tactic.mode=='circle' then
            -- A single short, forward-running chord. Its endpoint stays fixed,
            -- so turning targets cannot pull the animal into endless circling.
            local angle=math.rad(tactic.angleDegrees)*side
            side=-side
            recovery.goal=sight.point+util.vector3(delta.x*math.cos(angle)-delta.y*math.sin(angle),
                delta.x*math.sin(angle)+delta.y*math.cos(angle),delta.z)
            recovery.goal=util.vector3(recovery.goal.x,recovery.goal.y,self.position.z)
        end
        report('RECOVERY_BEGIN | mode='..tactic.mode..' | power='..tostring(power))
    end
    local function updateRecovery(dt)
        if not recovery then return false end
        local now=core.getSimulationTime()
        if now>=recovery.untilTime or nativeTarget()~=recovery.target or otherOwner()
            or types.Actor.isSwimming(self) or I.AI.isFleeing() or recoveryReaction(recovery.group)
            or not sight or sight.target~=recovery.target
            or not recovery.turnMemory and now-sightAt>tactic.evidenceSeconds then
            stopRecovery('finished-or-interrupted');return false
        end
        if tactic.mode=='circle' then
            if planar(sight.point-recovery.point):length()>tactic.maxTargetTravel
                or planar(self.position-sight.point):length()>tactic.maxDistance then
                stopRecovery('target-retreated');return false
            end
            if now-recovery.started>=tactic.settleSeconds then
                if runner.hasArrived and runner.hasArrived() then stopRecovery('arrived');return false end
                if not runner.update(recovery.goal,dt,nil,tactic.turnDegreesPerSecond,recovery.target) then
                    stopRecovery('blocked-route');return false
                end
                return true
            end
        end
        if not runner.hold(dt,recovery.point,tactic.turnDegreesPerSecond) then
            stopRecovery('control-unavailable');return false
        end
        return true
    end
    local function stopStep()
        step=nil
        if not standOff and runner and runner.isOwned() then runner.release() end
    end
    local function stopStandOff()
        if not standOff then return end
        standOff=nil
        if runner and runner.isOwned() then runner.release() end
    end
    local function updateStandOff(dt)
        if not cfg.nativeStandOff then return false end
        local target=nativeTarget()
        if not target or otherOwner()~=false or types.Actor.isSwimming(self) or I.AI.isFleeing() then
            stopStandOff();return false
        end
        if standOff and target~=standOff.target then stopStandOff();return false end
        local group=busy()
        if group then
            -- Keep the committed swing stationary, using only its copied aim.
            -- The native Hit handler independently checks the current target.
            if standOff and nativeObserved and group==nativeObserved.group then
                if runner.hold(dt,standOff.point) then return true end
            end
            stopStandOff();return false
        end
        local point=copy(target.position)
        local witness=biteWitness(target,point)
        if not witness or witness.gap>cfg.nativeStartGap then stopStandOff();return false end
        if not runner.hold(dt,point) then stopStandOff();return false end
        step=nil
        standOff=standOff or {target=target}
        standOff.point=point
        local combat=I.Combat
        if not combat or not combat.isRequiemCreatureAttackReady
            or combat.isRequiemCreatureAttackReady()~=true then
            -- runner.hold already wrote NoAttack. Keep this movement lease
            -- through the remaining cooldown without poking native animation.
            standOff.pulse=false
            return true
        end
        -- Native Combat's fixed approach distance is shorter than this species'
        -- arms. Lease only movement at physical contact range and pulse the
        -- public attack control; the engine still chooses the native clip and
        -- pays its cost, and animal_combat retains cadence/phase ownership.
        standOff.pulse=not standOff.pulse
        self.controls.use=standOff.pulse and self.ATTACK_TYPE.Any or self.ATTACK_TYPE.NoAttack
        return true
    end
    local function canStep()
        return runner and not otherOwner() and not types.Actor.isSwimming(self) and not I.AI.isFleeing() and not busy()
    end
    local function admitNativeFlight(target,options)
        if not target then return true end
        local point=copy(target.position)
        local delta=point-self.position
        local ok,reachable=pcall(rayContact,target,variantNames[1],true,true,flightApproach.startDistance)
        if math.abs(delta.z)<=flightApproach.maxRootHeight and ok and reachable then
            stopStep();return true
        end
        options.skip=true;nativeObserved=nil
        if not step and canStep() and self.cell and target.cell and self.cell:isInSameSpace(target) then
            -- Native Combat requested this swing. Copy its current visible
            -- contact point once; the bounded correction never homes on hidden
            -- target transforms or changes the native package sequence.
            local origin=contactOrigin()
            local clear,hit=pcall(nearby.castRay,origin,point+util.vector3(0,0,flightApproach.targetHeight),{ignore=self.object})
            if clear and hit and hit.hitObject==target then
                local direction=planar(delta)
                local length=direction:length()
                local goal=point+util.vector3(0,0,flightApproach.rootHeight)
                if length>0 then goal=goal-direction*(math.min(length,flightApproach.stopDistance)/length) end
                step={target=target,point=point,goal=goal,
                    untilTime=core.getSimulationTime()+flightApproach.seconds}
                report('FLIGHT_CLOSE | point='..tostring(goal))
            end
        end
        return false
    end
    local function admitNativeBite(target,options)
        if flightApproach then return admitNativeFlight(target,options) end
        if not cfg.nativeApproachGap or not target then return true end
        local point=copy(target.position)
        local witness=biteWitness(target,point)
        if witness and witness.gap<=(cfg.nativeStartGap or cfg.reach) then
            stopStep()
            report(string.format('BITE_START | gap=%.1f',witness.gap))
            return true
        end
        options.skip=true
        nativeObserved=nil
        if witness and not step and canStep() then
            local direction=planar(point-self.position)
            local length=direction:length()
            if length>0 then
                local goal=self.position+direction*((witness.gap-cfg.nativeApproachGap)/length)
                step={target=target,point=point,goal=goal,untilTime=core.getSimulationTime()+cfg.closeStepSeconds}
                report(string.format('BITE_DEFER | gap=%.1f',witness.gap))
            end
        end
        return false
    end
    local function admitNativeAttack(group,options)
        if not options or options.skip then return false end
        if (options.startKey or 'start')~='start' or (options.stopKey or 'stop')~='stop' then return true end
        if recovery then options.skip=true;return false end
        if options.requiemCreatureRangeChecked then return true end
        for _,variant in ipairs(variantNames) do
            if group==cfg[variant].group or group=='swim'..cfg[variant].group then
                if not admitNativeBite(nativeTarget(),options) then return false end
                options.requiemCreatureRangeChecked=true
                return true
            end
        end
        return true
    end
    rayContact=function(victim,variant,native,probe,maximumReach)
        if flightRay and (not self.cell or not victim.cell or not self.cell:isInSameSpace(victim)) then return end
        if flightApproach and math.abs(victim.position.z-self.position.z)>flightApproach.maxRootHeight then return false end
        local origin=contactOrigin()
        local reach=math.min(maximumReach or cfg.reach,cfg.reach)
        if (cfg.contactForward or 0)>0 then
            -- A forward tentacle socket cannot skip a wall between the actor
            -- and the ray origin. The source's own collider is ignored only.
            local base=self.position+util.vector3(0,0,cfg.contactHeight
                *(cfg.scaleContactHeight and self.scale or 1))
            local obstruction=nearby.castRay(base,origin,{ignore=self.object})
            if obstruction and obstruction.hit and obstruction.hitObject~=victim then return false end
        end
        local blocker='none'
        for _,degrees in ipairs(cfg.rayAnglesDegrees) do
            local direction=contactDirection(degrees)
            local hit=nearby.castRay(origin,origin+direction*reach,{ignore=self.object})
            if blocker=='none' and hit and hit.hit then
                blocker=hit.hitObject and tostring(hit.hitObject.recordId or hit.hitObject.id) or 'world'
            end
            if hit and hit.hit and hit.hitObject==victim and hit.hitPos then
                if probe then return true end
                victim:sendEvent('Requiem_PredatorAttackContact',{
                    attacker=self.object,serial=serial,variant=variant,
                    time=core.getSimulationTime(),hitPos=hit.hitPos,nativeObserved=native==true,
                    rayOrigin=flightRay and copy(origin) or nil})
                local witness=flightRay and string.format(' | rayDistance=%.1f | reach=%.1f',
                    (hit.hitPos-origin):length(),cfg.reach) or ''
                report('ATTACK_HIT | variant='..variant..' | serial='..serial..witness)
                return true
            end
        end
        local observed=not flightRay and sample
            and string.format(' | observedRange=%.1f',planar(sample.point-self.position):length()) or ''
        if not probe then
            report('ATTACK_MISS | variant='..variant..' | serial='..serial..observed
                ..string.format(' | reach=%.1f | firstCollider=%s',cfg.reach,blocker))
        end
    end
    local function flightContact(victim,variant,native)
        local ok,result=pcall(rayContact,victim,variant,native)
        if not ok then report('ATTACK_MISS | variant='..variant..' | reason=physics-error:'..tostring(result)) end
        return ok and result==true
    end
    local function contact()
        if not state or state.hit or not allowed() or not runner.isOwned() then return end
        state.hit=true -- A miss also consumes this attack's only contact opportunity.
        if flightRay then state.connected=flightContact(sample.target,state.variant)
        elseif surfaceBite then smallContact(sample.target,state.variant)
        else rayContact(sample.target,state.variant) end
    end
    I.AnimationController.addTextKeyHandler('',function(group,key)
        group=group:lower()
        key=tostring(key):lower():gsub('^.-:%s*','')
        if (surfaceBite or flightRay) and (not state or state.phase~='attack')
            and nativeObserved and group==nativeObserved.group then
            if key=='hit' and not nativeObserved.hit then
                nativeObserved.hit=true
                local target=nativeTarget()
                if target and (not nativeApproach or target==nativeObserved.target) and anim.isPlaying(self,group) then
                    serial=serial+1
                    if surfaceBite then smallContact(target,nativeObserved.variant,true)
                    else flightContact(target,nativeObserved.variant,true) end
                end
            elseif key=='stop' then nativeObserved=nil end
            return
        end
        if not state or state.phase~='attack' or group~=state.def.group then return end
        if key=='hit' then contact()
        elseif key=='stop' then state.phase='recovery';state.elapsed=0 end
    end)
    I.AnimationController.addAnimationEndedHandler(function(group,info)
        if nativeObserved and group:lower()==nativeObserved.group then nativeObserved=nil end
        if state and state.phase=='attack' and group:lower()==state.def.group then
            if info.completion and info.completion>=1 then state.phase='recovery';state.elapsed=0
            else clear('animation-interrupted');if not flightRay then runner.release() end end
        end
    end)
    I.AnimationController.addPlayBlendedAnimationHandler(function(group,options)
        if ownPlay or (options and options.skip) then return end
        group=group:lower()
        if surfaceBite or flightRay then
            if (options.startKey or 'start')~='start' or (options.stopKey or 'stop')~='stop' then return end
            -- Native attacks under foreign AI (for example Frenzy) retain that
            -- AI's animation/control. Observe only its actual Hit, applying the
            -- same authored contact instead of the suppressed native128 bite.
            -- Locomotion/idle can play on another bone group during this
            -- attack. Only a new configured attack replaces its receipt;
            -- matching stop/end/load clear it. Real interruption also fails
            -- the original group's isPlaying guard at the actual Hit.
            for _,variant in ipairs(variantNames) do
                if group==cfg[variant].group or group=='swim'..cfg[variant].group then
                    local target=nativeApproach and nativeTarget() or nil
                    if not admitNativeAttack(group,options) then return false end
                    nativeObserved={group=group,variant=variant,target=target,hit=false};break
                end
            end
            if flightRay and not cfg.nativeAI and group:match('^attack[123]$') then
                nativeObserved={group=group,variant=variantNames[1],hit=false}
            end
        end
        if not state or state.phase~='attack' then return end
        if group:match('^attack[123]$') or group:match('^hit[123]$')
            or group=='knockdown' or group=='knockout' or group=='spellcast' then
            -- A foreign/native action wins. Never overlap its contact with ours.
            clear('foreign-animation:'..group,not flightRay)
            if not flightRay then runner.release() end
        end
    end)
    if cfg.nativeAI then
        if nativeApproach then
            return {
                admitNativeAttack=admitNativeAttack,
                beginRecovery=beginRecovery,
                observe=tactic and observeRecovery or nil,
                keepTurnLeg=function()
                    if recovery and recovery.goal and runner.isOwned()
                        and core.getSimulationTime()<recovery.untilTime then
                        recovery.turnMemory=true
                        return true
                    end
                    return false
                end,
                update=function(dt)
                    if dt<=0 then return end
                    if updateRecovery(dt) then return end
                    if updateStandOff(dt) then return end
                    if not step then
                        -- Also let a failed route's retry timer expire while
                        -- native AI is in charge, so the next bite can retry.
                        if runner and tactic then runner.update(nil,dt)
                        elseif runner and runner.isOwned() then runner.release() end
                        return
                    end
                    if core.getSimulationTime()>=step.untilTime or nativeTarget()~=step.target or not canStep() then
                        stopStep();return
                    end
                    if flightApproach then
                        if (step.goal-self.position):length()<=cfg.navigation.flight.arrivalDistance then stopStep();return end
                    else
                        local witness=biteWitness(step.target,step.point)
                        if not witness or witness.gap<=cfg.nativeApproachGap+cfg.navigation.runPathDestinationTolerance then stopStep();return end
                    end
                    -- Only close the gap for the rejected native swing. Use the
                    -- copied point and let OpenMW choose when to attack again.
                    if not runner.update(step.goal,dt,nil,nil,step.target) then stopStep() end
                end,
                isOwned=function() return runner and runner.isOwned() end,
                save=function() return {serial=serial,owned=runner and runner.isOwned(),recoverySide=side} end,
                recover=function(saved)
                    serial=type(saved)=='table' and saved.serial or 0
                    side=type(saved)=='table' and saved.recoverySide==-1 and -1 or 1
                    if runner then runner.recover(type(saved)=='table' and saved.owned==true) end
                    nativeObserved=nil;sight=nil;sightAt=nil;stopRecovery('load');stopStandOff();stopStep()
                end,
                inactive=function() nativeObserved=nil;sight=nil;sightAt=nil;stopRecovery('inactive');stopStandOff();stopStep() end,
            }
        end
        return {
            save=function() return serial end,
            recover=function(saved) serial=tonumber(saved) or 0;nativeObserved=nil end,
            inactive=function() nativeObserved=nil end,
        }
    end
    local function measure(dt)
        local position=copy(self.position)
        local delta=lastPosition and planar(position-lastPosition) or util.vector3(0,0,0)
        lastPosition=position
        local distance=delta:length()
        runVelocity=delta*(1/dt)
        local towards=sample and planar(sample.point-position)
        local forward=planar(self.rotation*util.vector3(0,1,0))
        local function aligned(a,b)
            local length=a:length()*b:length()
            return length>0 and (a.x*b.x+a.y*b.y)/length>=math.cos(math.rad(cfg.runningApproachDegrees))
        end
        if distance/dt>=cfg.runningMinSpeed and towards and aligned(delta,towards) and aligned(delta,forward) then
            runSeconds=runSeconds+dt;runDistance=runDistance+distance
        else runSeconds=0;runDistance=0 end
    end
    local function runningAim(context)
        local lead=(context.velocity or util.vector3(0,0,0))*cfg.runningContactLeadSeconds
        local distance=lead:length()
        if distance>cfg.runningMaxLeadDistance then lead=lead*(cfg.runningMaxLeadDistance/distance) end
        return context.point+lead
    end
    local function approachGoal(context)
        local aim=runningAim(context)
        local delta=planar(aim-self.position)
        local distance=delta:length()
        if distance<=cfg.runningStopDistance then return nil end
        -- A radial stand-off keeps a small aim offset from becoming a sharp
        -- sideways detour when the stop distance is subtracted.
        return aim-delta*(cfg.runningStopDistance/distance)
    end
    local function runningReady(requireMomentum)
        local distance=planar(sample.point-self.position):length()
        -- Clamping an escape velocity's lead would make a futile chase look
        -- reachable. Only the navigation/aim point is clamped, not this test.
        local futureTarget=sample.point+(sample.velocity or util.vector3(0,0,0))*cfg.runningContactLeadSeconds
        local atContact=planar(futureTarget-self.position-runVelocity*cfg.runningContactLeadSeconds)
        return runningRemaining<=0 and distance>=cfg.runningMinStartDistance
            and distance<=cfg.runningStartDistance and atContact:length()<=cfg.reach
            and (requireMomentum==false or (runSeconds>=cfg.runningMinSeconds and runDistance>=cfg.runningMinDistance))
    end
    local function runningApproach(dt)
        local goal=approachGoal(sample)
        if not goal then return runner.hold(dt,runningAim(sample)) end
        local owned=runner.update(goal,dt)
        if not owned and runner.hasArrived() then return runner.hold(dt,runningAim(sample)) end
        return owned
    end
    local function smallHold(dt,point)
        -- This existing lease writes NoAttack and disables native AI. Even an
        -- unavailable route/clip must not fall back to the engine's128 reach.
        return runner.hold(dt,point)
    end
    local function smallApproach(witness,dt)
        -- A copied sight point may lag behind a moving body's collider. That
        -- invalidates contact, not the route to the last observed point. The
        -- runner still validates the physical path and never passes obstacles.
        local goal=copy(sample.point)
        if witness then
            local delta=planar(sample.point-self.position)
            local distance=delta:length()
            if distance<=0 then return smallHold(dt,sample.point) end
            goal=self.position+delta*((witness.gap-cfg.startGap)/distance)
        end
        if runner.update(goal,dt,nil,nil,sample.target) then return true end
        return smallHold(dt,sample.point)
    end
    local function smallFatigueCost(def)
        if not cfg.nativeFatigue then return def.fatigueCost end
        local capacity=types.Actor.getCapacity(self)
        local normalized=capacity>0 and math.min(types.Actor.getEncumbrance(self)/capacity,1) or 1
        return core.getGMST('fFatigueAttackBase')+normalized*core.getGMST('fFatigueAttackMult')
    end
    local function smallUpdate(dt,allowStart)
        if state and state.phase~='settle' then
            state.elapsed=state.elapsed+dt
            if state.phase=='attack' then
                if anim.isPlaying(self,state.def.group) then state.missingSince=nil
                elseif not state.missingSince then state.missingSince=core.getSimulationTime() end
                if state.elapsed>cfg.animationTimeoutSeconds or (state.missingSince
                    and core.getSimulationTime()-state.missingSince>cfg.playbackStartGraceSeconds) then
                    clear('lost-playback')
                end
            elseif state.elapsed>=state.def.recoverySeconds then state=nil end
            if state then return smallHold(dt,state.aim) end
        end
        if not allowStart then
            if state then clear('target-left-height-or-permission') end
            return smallHold(dt,sample.point)
        end
        -- Height bounds admit a bite, not an entire chase. A distant target
        -- uphill can still have a valid navmesh route to its copied sight point.
        if math.abs(sample.point.z-self.position.z)>cfg.maxVerticalDistance then
            if state then clear('target-left-height') end
            return smallApproach(nil,dt)
        end
        local witness,reason=geometry.creatureContact(nearby,self,sample.target,sample.point,util,cfg)
        if not witness then
            if state then clear('contact-unavailable:'..tostring(reason)) end
            return smallApproach(nil,dt)
        end
        -- The navigator may stop within its arrival tolerance of the preferred
        -- stand-off. Admit that same physical band so an arrived route cannot
        -- leave a stationary victim just outside acquisition forever. Actual
        -- contact still has its independent strict cfg.reach check at Hit.
        local arrivalTolerance=cfg.navigation and cfg.navigation.runPathDestinationTolerance or 0
        local acquireGap=math.min(cfg.reach,cfg.startGap+arrivalTolerance)
        if witness.gap>acquireGap then
            if state then clear('target-left-start-range') end
            return smallApproach(witness,dt)
        end
        if not state then
            if busy() or not ready() then return smallHold(dt,sample.point) end
            local variant=variantNames[normalCount%#variantNames+1]
            state={phase='settle',elapsed=0,settle=cfg.acquireSettleSeconds,
                variant=variant,def=cfg[variant]}
            return smallHold(dt,sample.point)
        end
        state.elapsed=state.elapsed+dt
        if state.elapsed>cfg.acquireTimeoutSeconds then
            clear('acquire-timeout');return smallHold(dt,sample.point)
        end
        if busy() then state.settle=cfg.acquireSettleSeconds;return smallHold(dt,sample.point) end
        state.settle=math.max(0,state.settle-dt)
        local relative=self.rotation:inverse()*(sample.point-self.position)
        if state.settle>0 or math.abs(math.atan2(relative.x,relative.y))>math.rad(cfg.startArcDegrees) then
            return smallHold(dt,sample.point)
        end
        if not smallHold(dt,sample.point) then clear('movement-owner');return false end
        local fatigue=types.Actor.stats.dynamic.fatigue(self)
        local fatigueCost=smallFatigueCost(state.def)
        if not cfg.nativeFatigue and fatigue.current<fatigueCost then
            clear('fatigue');return smallHold(dt,sample.point)
        end
        fatigue.current=fatigue.current-fatigueCost
        state.phase='attack';state.elapsed=0;state.aim=copy(sample.point);state.played=true
        serial=serial+1;normalCount=normalCount+1
        ownPlay=true
        local ok,err=pcall(I.AnimationController.playBlendedAnimation,state.def.group,{
            priority=anim.PRIORITY.Weapon,blendMask=anim.BLEND_MASK.All,
            startKey='start',stopKey='stop',loops=0,autoDisable=true,speed=state.def.speed})
        ownPlay=false
        if not ok then clear('play-error:'..tostring(err));return smallHold(dt,sample.point) end
        report('ATTACK_START | variant='..state.variant..' | group='..state.def.group..' | serial='..serial
            ..string.format(' | surfaceGap=%.1f | reach=%.1f',witness.gap,cfg.reach))
        return true
    end
    local function flightPlan(context)
        if not flightRay then return nil end
        local ok,available=pcall(ready)
        if not ok or not available then return nil end
        local def=cfg[variantNames[normalCount%#variantNames+1]]
        local start=anim.getTextKeyTime(self,def.group..': start')
        local hit=anim.getTextKeyTime(self,def.group..': hit')
        if type(start)~='number' or type(hit)~='number' or start<0 or hit<=start or def.speed<=0 then return nil end
        local speed=def.speed
        if context and context.moving==true and type(def.movingWindupSeconds)=='number' and def.movingWindupSeconds>0 then
            speed=math.max(speed,(hit-start)/def.movingWindupSeconds)
        end
        return {secondsToHit=(hit-start)/speed,speed=speed}
    end
    -- The flying tactic owns every movement update. This executor only owns
    -- the existing animation/contact transaction; it never holds/releases the
    -- parent's flight lease or homes toward a live target transform.
    local function flightUpdate(context,dt)
        if not flightRay then return false end
        sample=context
        advanceCooldowns()
        if not allowed() or not runner.isOwned() then clear('flight-evidence-or-control');return false end
        if not state then return false end
        if dt<=0 then return true end
        state.elapsed=state.elapsed+dt
        if state.phase=='attack' then
            if anim.isPlaying(self,state.def.group) then state.missingSince=nil
            elseif not state.missingSince then state.missingSince=core.getSimulationTime() end
            if state.elapsed>cfg.animationTimeoutSeconds or (state.missingSince
                and core.getSimulationTime()-state.missingSince>cfg.playbackStartGraceSeconds) then
                clear('lost-flight-playback');return false
            end
        elseif state.elapsed>=state.def.recoverySeconds then
            lastFlightResult={active=false,finished=true,phase='finished',
                hit=state.hit==true,connected=state.connected==true,serial=serial}
            state=nil;return false
        end
        return true
    end
    local function flightStrike(context)
        if not flightRay or cfg.attacksEnabled==false or state then return false end
        sample=context
        if not allowed() or not runner.isOwned() or busy() or not ready() then return false end
        local variant=variantNames[normalCount%#variantNames+1]
        local def=cfg[variant]
        local plan=flightPlan(context)
        if not plan then return false end
        local fatigue=types.Actor.stats.dynamic.fatigue(self)
        local cost=smallFatigueCost(def)
        if not cfg.nativeFatigue and fatigue.current<cost then return false end
        fatigue.current=fatigue.current-cost
        serial=serial+1;normalCount=normalCount+1
        lastFlightResult=nil
        nativeObserved=nil
        state={phase='attack',variant=variant,def=def,elapsed=0,played=true,playbackSpeed=plan.speed}
        ownPlay=true
        local ok,err=pcall(I.AnimationController.playBlendedAnimation,def.group,{
            priority=anim.PRIORITY.Weapon,blendMask=anim.BLEND_MASK.All,
            startKey='start',stopKey='stop',loops=0,autoDisable=true,speed=state.playbackSpeed})
        ownPlay=false
        if not ok then clear('flight-play-error:'..tostring(err));return false end
        report('ATTACK_START | variant='..variant..' | group='..def.group..' | serial='..serial)
        return true
    end
    local function update(context,dt,allowStart,frontal)
        if flightRay then return flightUpdate(context,dt) end
        if dt<=0 then return state~=nil end
        sample=context
        advanceCooldowns()
        if not surfaceBite then measure(dt) end
        if not allowed() then clear('evidence-or-control');runner.release();return false end
        if surfaceBite then return smallUpdate(dt,allowStart) end
        if state then
            state.elapsed=state.elapsed+dt
            if state.phase=='settle' then
                if state.elapsed>cfg.acquireTimeoutSeconds then clear('acquire-timeout');runner.release();return false end
                if math.abs(sample.point.z-self.position.z)>cfg.maxVerticalDistance then
                    clear('target-left-height');runner.release();return false
                end
                if busy() then
                    if state.variant=='running' then clear('queued-native-attack');runner.release();return false end
                    state.settle=cfg.acquireSettleSeconds;return runner.hold(dt)
                end
                if state.variant=='running' and (not runningReady(false) or state.elapsed>cfg.runningAcquireTimeoutSeconds) then
                    clear('running-approach-lost');return false
                end
                if state.variant~='running' and planar(sample.point-self.position):length()>cfg.startDistance then
                    -- Valid sight/Combat still owns the chase. Let the parent
                    -- resume its route without an AI release/reacquire cycle.
                    clear('target-left-start-range');return false
                end
                state.settle=math.max(0,state.settle-dt)
                local aim=state.variant=='running' and runningAim(sample) or sample.point
                local relative=self.rotation:inverse()*(aim-self.position)
                local aligned=math.abs(math.atan2(relative.x,relative.y))<=math.rad(cfg.startArcDegrees)
                if state.settle>0 or not aligned then
                    if state.variant=='running' then return runningApproach(dt) end
                    return runner.hold(dt,sample.point)
                end
                local fatigue=types.Actor.stats.dynamic.fatigue(self)
                if fatigue.current<state.def.fatigueCost then clear('fatigue');runner.release();return false end
                fatigue.current=fatigue.current-state.def.fatigueCost
                state.phase='attack';state.elapsed=0;state.aim=copy(aim);state.played=true
                if state.variant=='running' then
                    state.runGoal=approachGoal(sample)
                end
                serial=serial+1
                if state.variant=='power' then powerRemaining=cfg.powerCooldownSeconds;normalCount=0
                elseif state.variant=='running' then runningRemaining=cfg.runningCooldownSeconds
                else normalCount=normalCount+1 end
                ownPlay=true
                local ok,err=pcall(I.AnimationController.playBlendedAnimation,state.def.group,{
                    priority=anim.PRIORITY.Weapon,blendMask=anim.BLEND_MASK.All,
                    startKey='start',stopKey='stop',loops=0,autoDisable=true,speed=state.def.speed})
                ownPlay=false
                if not ok then clear('play-error:'..tostring(err));runner.release();return false end
                report('ATTACK_START | variant='..state.variant..' | group='..state.def.group..' | serial='..serial
                    ..string.format(' | observedRange=%.1f | earnedRunSeconds=%.2f | earnedRunDistance=%.1f',
                        planar(sample.point-self.position):length(),state.earnedRunSeconds,state.earnedRunDistance))
            elseif state.phase=='attack' then
                -- Native text/end events can arrive on the next Lua update.
                -- Keep the contact alive across that delivery boundary.
                if anim.isPlaying(self,state.def.group) then state.missingSince=nil
                elseif not state.missingSince then state.missingSince=core.getSimulationTime() end
                if state.elapsed>cfg.animationTimeoutSeconds or (state.missingSince
                    and core.getSimulationTime()-state.missingSince>cfg.playbackStartGraceSeconds) then
                    clear('lost-playback');runner.release();return false
                end
            elseif state.elapsed>=state.def.recoverySeconds then
                state=nil
                if not frontal then return false,true end -- Same lease passes back to the flank.
            end
            if state then
                local ok
                if state.phase=='attack' and state.variant=='running' and state.runGoal and not state.hit then
                    -- Stop short of the target: navigation footprint rays must
                    -- never ask for a route through the victim's own collider.
                    ok=runner.update(state.runGoal,dt) -- No target homing after commitment.
                else ok=runner.hold(dt,state.aim) end
                if not ok then clear('movement-owner');runner.release() end
                return ok
            end
        end
        if not allowStart or busy() or not ready() then return false end
        local delta=sample.point-self.position
        if math.abs(delta.z)>cfg.maxVerticalDistance then return false end
        local distance=planar(delta):length()
        local variant
        if runningReady() then
            variant='running'
        elseif distance<=cfg.startDistance then
            variant=powerRemaining<=0 and normalCount>=cfg.normalsBeforePower and 'power' or 'normal'
        else return false end
        local fatigue=types.Actor.stats.dynamic.fatigue(self)
        if fatigue.current<cfg[variant].fatigueCost then variant='normal' end
        if allowStart=='running' and variant~='running' then return false end
        if distance>cfg.startDistance and variant~='running' then return false end
        if fatigue.current<cfg[variant].fatigueCost then return false end
        if variant=='running' then
            if not runningApproach(dt) then return false end
        elseif not runner.hold(dt,sample.point) then return false end
        state={phase='settle',elapsed=0,settle=cfg.acquireSettleSeconds,variant=variant,def=cfg[variant],
            earnedRunSeconds=runSeconds,earnedRunDistance=runDistance}
        return true
    end
    return {
        strike=function(context)
            local ok,result=pcall(flightStrike,context)
            if not ok then clear('flight-strike-error:'..tostring(result));return false end
            return result
        end,
        updateFlight=function(context,dt)
            local ok,result=pcall(flightUpdate,context,dt)
            if not ok then clear('flight-executor-error:'..tostring(result));return false end
            return result
        end,
        update=function(...)
            local ok,handled,flank=pcall(update,...)
            if ok then return handled,flank end
            clear('executor-error:'..tostring(handled))
            if flightRay then return false end
            if surfaceBite then
                local held,result=pcall(smallHold,select(2,...),sample and sample.point)
                if held and result then return true end
            end
            runner.release();return false
        end,
        cancel=clear,
        isActive=function() return state~=nil end,
        status=function()
            if flightRay and not state and lastFlightResult then
                local result={};for key,value in pairs(lastFlightResult) do result[key]=value end
                return result
            end
            local remaining
            if flightRay and state and state.phase=='attack' and not state.hit then
                local hit=anim.getTextKeyTime(self,state.def.group..': hit')
                local at=anim.getCurrentTime and anim.getCurrentTime(self,state.def.group)
                local speed=anim.getSpeed and anim.getSpeed(self,state.def.group) or state.playbackSpeed
                if type(speed)~='number' then speed=state.playbackSpeed end
                if speed>0 and type(hit)=='number' and type(at)=='number' and at>=0 then
                    remaining=math.max(0,(hit-at)/speed)
                elseif speed>0 then
                    local start=anim.getTextKeyTime(self,state.def.group..': start')
                    if type(hit)=='number' and type(start)=='number' then
                        remaining=math.max(0,(hit-start)/state.playbackSpeed-state.elapsed)
                    end
                end
            end
            return {active=state~=nil,phase=state and state.phase,hit=state and state.hit==true or false,
                connected=state and state.connected==true or false,serial=serial,secondsToHit=remaining}
        end,
        flightPlan=flightPlan,
        canFlightContact=function(context)
            if not flightRay or not context or context.fresh~=true or not context.target
                or not context.target:isValid()then return false end
            local ok,hit=pcall(rayContact,context.target,nil,false,true)
            return ok and hit==true
        end,
        canEvade=function() return not state or state.phase=='settle' end,
        approachGoal=approachGoal,
        save=function()
            advanceCooldowns()
            return {powerRemaining=powerRemaining,runningRemaining=runningRemaining,
                normalCount=normalCount,serial=serial,group=state and state.played and state.def.group or nil}
        end,
        recover=function(data)
            clear('load')
            nativeObserved=nil
            data=type(data)=='table' and data or {}
            for _,name in ipairs(variantNames) do
                if data.group==cfg[name].group then pcall(anim.cancel,self,data.group) end
            end
            powerRemaining=math.max(0,tonumber(data.powerRemaining) or 0)
            runningRemaining=math.max(0,tonumber(data.runningRemaining) or 0)
            normalCount=math.max(0,tonumber(data.normalCount) or 0)
            serial=math.max(0,tonumber(data.serial) or 0)
            cooldownClock=core.getSimulationTime()
        end,
    }
end
return M
