-- Species response inside the existing perception observer.
-- Only supplied sight/hearing/hit points are used: never target.position.
local M={}
function M.new(self,nearby,types,util,I,core,cfg,profile,otherOwner,log)
    local Actor=types.Actor
    local report=log or function() end
    local mode,target,reason='idle',nil,'init'
    local point,anchor,episodeCell,source,lastEvidence=nil,nil,nil,nil,nil
    local visible,confirmed,facing=false,false,nil
    local watchElapsed,episodeExterior=0,false
    local observationSerial=0
    local previousSight,previousSightAt,settleUntil
    local timid=profile.behavior=='timid'
    local stationary=profile.behavior=='stationary'
    local resumeCombatTarget
    local infectedProfile=profile.healthyProfile and profile or nil
    local nextInfectionCheck=0
    local ownedCombat=false
    local combatRequestedAt=nil
    -- OpenMW creates AiInternalTravel behind a newly started Combat package.
    -- Its public type is Unknown. Track the return created by our own Combat
    -- start. Preserve unrelated packages supplied by other owners.
    local ownedInternalReturns={}
    local hitReturnSnapshot,hitReturnTarget,hitReturnUntil
    local nativeProvoked=false
    local retaliationTarget,retaliationExpires=nil,nil
    local goal,goalThreat,angleIndex,routeFailed,exhausted=nil,nil,1,false,false
    local escapeRetryAt=nil
    local lastDecision=nil
    local attacks,flight
    local function diagnostic(key,detail)
        if cfg.debugLogging~=true or key==lastDecision then return end
        lastDecision=key
        report('DECISION | '..key..' | mode='..mode
            ..' | target='..tostring(target and target.id or '-')
            ..(detail and ' | '..tostring(detail):gsub('[\r\n]',' ') or ''))
    end
    local function copy(p) return p and util.vector3(p.x,p.y,p.z) or nil end
    local function now() return core.getSimulationTime() end
    local function valid(actor)
        local ref=actor and (actor.object or actor)
        if not ref or type(ref.isValid)~='function' then return false end
        local ok,result=pcall(ref.isValid,ref);return ok and result==true
    end
    local function cellId(cell) return cell and (cell.id or cell) end
    local function sameSpace(actor)
        if not self.cell or not actor.cell then return false end
        if type(self.cell.isInSameSpace)=='function' then
            local ok,result=pcall(self.cell.isInSameSpace,self.cell,actor.object or actor)
            return ok and result==true
        end
        return cellId(self.cell)==cellId(actor.cell)
    end
    local function anotherOwner()
        if not otherOwner then return nil end
        local ok,result=pcall(otherOwner)
        if ok then return result end
        return nil,result
    end
    local navigation=cfg.navigation
    if stationary or profile.attacksEnabled and cfg.bites and cfg.bites.enabled then
        navigation={}
        for key,value in pairs(cfg.navigation) do navigation[key]=value end
        if stationary then navigation.holdImmobile=true
        else for key,value in pairs(cfg.bites.navigation) do navigation[key]=value end end
    end
    local runner=require('scripts.Requiem.property_watch_run').new(
        self,nearby,types,util,I,navigation,function(message)
            if message:find('RUN_FALLBACK',1,true) then routeFailed=true end
            report(message)
        end,nil,anotherOwner,function(endpoint)
            -- Partial navmesh progress is useful only while escaping, and only
            -- if it increases separation from our copied threat evidence.
            return mode=='flee' and point~=nil
                and (endpoint-point):length()>=(self.position-point):length()+cfg.minimumPartialEscapeGain
        end)
    local biteProfile=require('scripts.Requiem.creature_attack_profiles').resolve(self.recordId)
    if not stationary and biteProfile and (biteProfile.contactGeometry=='surfaceGap' or biteProfile.contactGeometry=='flightRay') then
        local ok,result=pcall(function()
            return require('scripts.Requiem.predator_attacks').new(
                self,nearby,types,util,I,core,biteProfile,runner,anotherOwner,report)
        end)
        if ok then attacks=result else diagnostic('bite-api-error',result) end
    end
    -- Encounter response can limit native combat without replacing its swing
    -- selection, cadence or Hit receipt. Both modes share this one runner.
    local nativeBites=biteProfile and biteProfile.nativeAI
    if (timid or stationary) and I.AnimationController and I.AnimationController.addPlayBlendedAnimationHandler then
        I.AnimationController.addPlayBlendedAnimationHandler(function(group,options)
            group=group:lower()
            if options and (options.startKey or 'start')=='start' and (options.stopKey or 'stop')=='stop'
                and (group:match('^attack[123]$') or group:match('^swimattack[123]$')) then
                options.skip=true;return false
            end
        end)
    end
    local function cancelAttacks(reason)
        if not attacks then return end
        if nativeBites then attacks.inactive() else attacks.cancel(reason) end
    end
    local function updateAttacks(dt)
        if nativeBites then attacks.update(dt)
        else attacks.update({target=target,point=copy(point)},dt,true,true) end
    end
    if profile.tacticsProfile=='flying_predator' then
        flight=require('scripts.Requiem.cliff_racer_tactics').new(
            self,util,core,cfg.flightTactics,runner,attacks,report,types)
    end
    local function captureCombatReturn(who)
        -- Native onHit/queued start adds Combat and an anonymous return later.
        -- Recognize only new returns paired with the admitted exact opponent;
        -- pre-existing quest packages remain foreign.
        if hitReturnSnapshot and now()<=hitReturnUntil and who==hitReturnTarget and I.AI.forEachPackage then
            local matching=false
            local fresh={}
            I.AI.forEachPackage(function(package)
                if package.type=='Combat' and package.target==who then matching=true end
                if package.type=='Unknown' and package.target==nil and not hitReturnSnapshot[package] then
                    fresh[#fresh+1]=package
                end
            end)
            if matching and #fresh>0 then
                for _,package in ipairs(fresh) do ownedInternalReturns[#ownedInternalReturns+1]=package end
                hitReturnSnapshot=nil;hitReturnTarget=nil;hitReturnUntil=nil
            end
        end
    end
    local function filterCombat(who)
        if not who then return true end
        if not I.AI or not I.AI.filterPackages then return false end
        captureCombatReturn(who)
        return pcall(I.AI.filterPackages,function(package)
            return not (package.type=='Combat' and package.target==who)
        end)
    end
    local function combatExists(who)
        local found=false
        if I.AI and I.AI.forEachPackage then
            I.AI.forEachPackage(function(package)
                if package.type=='Combat' and package.target==who then found=true end
            end)
        end
        return found
    end
    local function containsPackage(packages,package)
        for _,known in ipairs(packages) do if known==package then return true end end
        return false
    end
    local function packagesSnapshot()
        local result={}
        if I.AI and I.AI.forEachPackage then
            I.AI.forEachPackage(function(package) result[#result+1]=package end)
        end
        return result
    end
    local function startCombat()
        -- A hit callback and onUpdate can admit one action before a native AI
        -- write becomes visible. Never queue the same start twice in one frame.
        if ownedCombat and combatRequestedAt==now() then return end
        local exists=combatExists(target)
        if ownedCombat and exists then return end
        ownedCombat=false
        if exists then
            ownedCombat=true
            diagnostic('combat-present')
        elseif I.AI and I.AI.startPackage then
            local before=packagesSnapshot()
            local ok,err=pcall(I.AI.startPackage,{type='Combat',target=target,cancelOther=false})
            ownedCombat=ok
            if ownedCombat then
                -- The native write may be deferred until after this Lua frame.
                -- Capture its paired return on update, while Combat is visible,
                -- rather than first trying after a much later cure/disengage.
                hitReturnSnapshot={}
                for _,package in ipairs(before) do hitReturnSnapshot[package]=true end
                hitReturnTarget=target;hitReturnUntil=now()+cfg.maxEvidenceAge
                for _,package in ipairs(packagesSnapshot()) do
                    if package.type=='Unknown' and package.target==nil
                        and not containsPackage(before,package)
                        and not containsPackage(ownedInternalReturns,package) then
                        ownedInternalReturns[#ownedInternalReturns+1]=package
                    end
                end
                combatRequestedAt=now()
                diagnostic('combat-requested')
            else diagnostic('combat-request-failed',err) end
        else diagnostic('combat-api-unavailable') end
    end
    local function isPlayer(actor)
        local player=types.Player
        if not player or not player.objectIsInstance then return false end
        local ok,result=pcall(player.objectIsInstance,actor)
        return ok and result==true
    end
    local function busy()
        if not I.AI or not I.AI.forEachPackage or not I.AI.filterPackages then return true,'ai-package-api-unavailable' end
        local blocked,blockReason=false,nil
        local remainingInternal={}
        I.AI.forEachPackage(function(package)
            if package.type=='Combat' then
                if package.target~=target then
                    blocked=true;blockReason='foreign-combat:'..tostring(package.target and package.target.id or '-')
                end
            elseif package.type=='Unknown' and package.target==nil
                and containsPackage(ownedInternalReturns,package) then
                remainingInternal[#remainingInternal+1]=package
            elseif package.type~='Wander' and package.type~='AvoidDoor' then
                blocked=true -- Follow/Escort/Travel and other foreign quest work win.
                blockReason='foreign-package:'..tostring(package.type)
            end
        end)
        ownedInternalReturns=remainingInternal
        return blocked,blockReason
    end
    local function controlled()
        local control=I.RequiemIllusionControl
        if not control then return false end
        for _,key in ipairs({'isControlled','isCalmed','isFeared'}) do
            if type(control[key])=='function' then
                local ok,result=pcall(control[key])
                if not ok then return true,'illusion-api-error:'..key..':'..tostring(result) end
                if result==true then return true,'illusion-control:'..key end
            end
        end
        return false
    end
    local function state()
        return {mode=mode,target=target,ownedCombat=ownedCombat,reason=reason}
    end
    local function release(why)
        if mode~='idle' or ownedCombat or runner.isOwned() then diagnostic('release:'..tostring(why or 'release')) end
        cancelAttacks(why or 'release')
        if flight then flight.cancel(why or 'release') end
        local combatReleased=true
        if ownedCombat or (mode=='flee' and target) then combatReleased=filterCombat(target) end
        if combatReleased then ownedCombat=false;combatRequestedAt=nil end
        local controlsReleased=runner.release()
        reason=why or 'release'
        mode='idle';visible=false;confirmed=false;facing=nil;watchElapsed=0;episodeExterior=false
        nativeProvoked=false
        resumeCombatTarget=nil
        previousSight=nil;previousSightAt=nil;settleUntil=nil
        point=nil;anchor=nil;episodeCell=nil;source=nil;lastEvidence=nil
        goal=nil;goalThreat=nil;angleIndex=1;routeFailed=false;exhausted=false
        escapeRetryAt=nil
        if combatReleased then target=nil end
        return combatReleased and controlsReleased
    end
    local function capabilityReason()
        if cfg.enabled~=true or not profile then return 'disabled-profile' end
        if self.enabled==false then return 'actor-disabled' end
        if Actor.isDead(self) then return 'actor-dead' end
        if not Actor.canMove(self) then return 'actor-cannot-move' end
        if Actor.isSwimming(self) then return 'actor-swimming' end
        local suppressed,controlReason=controlled()
        if suppressed then return controlReason end
        local owner,ownerError=anotherOwner()
        if owner~=false then return 'other-control-owner:'..tostring(owner)..(ownerError and ':'..tostring(ownerError) or '') end
    end
    local function begin(who,p,origin)
        if target and target~=who then release('target-change') end
        target=who;point=copy(p);anchor=anchor or copy(self.position)
        episodeCell=episodeCell or cellId(self.cell);source=origin
        episodeExterior=self.cell and self.cell.isExterior==true or false
        watchElapsed=0;facing=nil
        lastEvidence=now();goal=nil;goalThreat=nil;angleIndex=1;exhausted=false
        escapeRetryAt=nil
    end
    local function refreshInfection()
        if not infectedProfile or now()<nextInfectionCheck then return end
        nextInfectionCheck=now()+cfg.infectionCheckSeconds
        local ok,infected=pcall(function()
            local kinds=core.magic.SPELL_TYPE
            for _,spell in pairs(Actor.spells(self)) do
                if spell.type==kinds.Disease or spell.type==kinds.Blight then return true end
            end
            return false
        end)
        if not ok then diagnostic('infection-read-failed',infected);return end
        local selected=infected and infectedProfile or cfg.profiles[infectedProfile.healthyProfile]
        if profile~=selected then
            -- Mine-queen cure scripts remove the disease from these existing
            -- references. Keep real hit retaliation, but end disease-only anger.
            if source~='provoked' then release('infection-changed') end
            profile=selected
        end
        if not controlled() then
            -- The original worker script also writes Fight50/90. Let it own
            -- disease/quest progression while our observer owns first contact.
            local stat=Actor.stats.ai.fight(self)
            if stat.base~=profile.nativeFight then stat.base=profile.nativeFight end
        end
    end
    local flee
    local function observe(sample)
        observationSerial=observationSerial+1
        if stationary then return state() end -- No combat-facing turns, even after a hit.
        refreshInfection()
        if sample and sample.calmed then release('calmed');return state() end
        if not sample then
            visible=false;confirmed=false
            if source~='provoked' then release('no-observer-target') end
            return state()
        end
        -- A real NPC hit keeps its own finite episode. Player polling must not
        -- replace its attacker or refresh the old hit's evidence lifetime.
        if source=='provoked' and target and sample.target~=target then return state() end
        if target and sample.target~=target then release('observer-target-change') end
        visible=sample.visualContact==true
        confirmed=visible and sample.confirmed==true
        facing=confirmed and sample.facing or nil
        local perceived=confirmed or sample.heard==true
        if not valid(sample.target) or not sameSpace(sample.target) then
            release('target-unavailable');return state()
        end
        if not perceived or not sample.point then return state() end
        local distance=(self.position-sample.point):length()
        local closing=0
        if timid and confirmed then
            local elapsed=previousSightAt and now()-previousSightAt or 0
            if previousSight and elapsed>0 and elapsed<=cfg.maxEvidenceAge then
                -- Use both observed target points against the same current
                -- origin, so the Guar's own step cannot manufacture a rush.
                closing=((self.position-previousSight):length()-distance)/elapsed
            end
            previousSight=copy(sample.point);previousSightAt=now()
        end
        local resume=resumeCombatTarget==sample.target and confirmed
        if not target and distance>profile.noticeDistance and not resume then return state() end
        if not target then
            begin(sample.target,sample.point,'perception')
            mode=resume and 'combat' or profile.behavior=='flee' and 'flee' or 'aware'
            reason=resume and 'pursuit-reacquired' or 'perceived'
            if resume then resumeCombatTarget=nil end
        else
            -- Repeated identical polls cannot reset path failures/retry state.
            if not exhausted and goalThreat
                and (sample.point-goalThreat):length()>=cfg.navigation.travelRetargetDistance then
                goal=nil;goalThreat=nil;angleIndex=1;exhausted=false
            end
            point=copy(sample.point);lastEvidence=now()
        end
        local attackDistance=distance
        if flight and profile.behavior=='territorial' and anchor then
            -- A watch orbit must not provoke its own attack by flying closer.
            -- The visitor enters the original territorial zone, or strikes it.
            attackDistance=(anchor-sample.point):length()
        end
        if timid then
            filterCombat(target)
            if profile.approachEscape~=false and mode~='flee' and confirmed then
                if (distance<=profile.panicDistance and closing>=profile.panicClosingSpeed)
                    or (mode=='settle' and distance<=profile.alertDistance) then
                    flee('rushed')
                elseif mode~='yield' and mode~='settle' and distance<=profile.yieldDistance then
                    mode='yield';reason='personal-space';goal=nil;angleIndex=1;watchElapsed=0
                end
            end
        elseif profile.behavior=='flee' or profile.behavior=='defensive' and source~='provoked' then filterCombat(target)
        elseif profile.behavior~='defensive' and confirmed and attackDistance<=profile.attackDistance then
            mode='combat';reason='confirmed-close'
        end
        return state()
    end
    flee=function(why)
        if mode~='flee' then
            cancelAttacks(why)
            if timid then goal=nil;goalThreat=nil;angleIndex=1;exhausted=false;settleUntil=nil end
        end
        mode='flee';reason=why
        -- The engine can queue a matching retaliation after this callback.
        retaliationTarget=target;retaliationExpires=now()+cfg.maxEvidenceAge
        if filterCombat(target) then ownedCombat=false;combatRequestedAt=nil end
    end
    local function provoke(attacker,hitPoint)
        refreshInfection()
        if stationary or cfg.enabled~=true or not hitPoint or not valid(attacker) or not sameSpace(attacker)
            or self.enabled==false or Actor.isDead(self) or controlled() or anotherOwner()~=false then return false end
        if timid then
            hitReturnSnapshot={}
            for _,package in ipairs(packagesSnapshot()) do hitReturnSnapshot[package]=true end
            hitReturnTarget=attacker;hitReturnUntil=now()+cfg.maxEvidenceAge
        end
        begin(attacker,hitPoint,'provoked')
        visible=false;confirmed=false
        if profile.behavior=='flee' or timid then
            flee('provoked-flee')
        else
            mode='combat';reason='provoked'
            -- The shared observer supplies PLAYER perception only. An actual
            -- NPC/creature hit instead authorizes finite native retaliation;
            -- native AI owns its own detection, and Lua never reads its target.
            nativeProvoked=not isPlayer(attacker)
            -- Start a native-bite retaliation inside this callback, before
            -- native onHit inserts Combat and its anonymous return package.
            -- This preserves exact ownership of that return and lets the next
            -- update apply the usual sight/leash rules to the same episode.
            if (nativeProvoked or nativeBites) and not busy() and Actor.canMove(self) then startCombat() end
        end
        return true
    end
    local function escapeGoal()
        local angle=(cfg.escapeAnglesDegrees or {})[angleIndex]
        if not angle then
            exhausted=true;escapeRetryAt=now()+cfg.escapeRetrySeconds
            diagnostic('escape-route-cooldown')
            return nil
        end
        local away=self.position-point
        away=util.vector3(away.x,away.y,0)
        local length=away:length()
        if length==0 then away=self.rotation*util.vector3(0,-1,0);length=away:length() end
        if length==0 then exhausted=true;escapeRetryAt=now()+cfg.escapeRetrySeconds;return nil end
        local r=math.rad(angle);local x,y=away.x/length,away.y/length
        local travel=mode=='yield' and profile.yieldStepDistance or profile.escapeDistance
        local destination=self.position+util.vector3(x*math.cos(r)-y*math.sin(r),x*math.sin(r)+y*math.cos(r),0)*travel
        local offset=destination-anchor;local limit=profile.disengageDistance
        if offset:length()>limit then destination=anchor+offset*(limit/offset:length()) end
        goalThreat=copy(point)
        return destination
    end
    local function memoryRoute(dt)
        -- Native Combat can follow an unseen target internally. Remove only the
        -- episode's target and navigate to the copied last-known point ourselves.
        if ownedCombat or combatExists(target) then
            ownedCombat=true
            if not filterCombat(target) then release('combat-cleanup-failed');return end
            ownedCombat=false
        end
        local delta=point-self.position
        local planar=util.vector3(delta.x,delta.y,0)
        local distance=planar:length()
        local stop=cfg.pursuitStopDistance or 0
        if distance<=stop+cfg.navigation.runPathDestinationTolerance then
            runner.hold(dt,point)
        else
            local destination=point-planar*(math.min(stop,distance)/distance)
            if not runner.update(destination,dt) then runner.hold(dt,point) end
        end
    end
    local function update(dt)
        dt=math.max(0,tonumber(dt) or 0)
        if hitReturnTarget then captureCombatReturn(hitReturnTarget) end
        refreshInfection()
        if stationary then
            if cfg.enabled~=true or self.enabled==false or Actor.isDead(self)
                or controlled() or anotherOwner()~=false then release('stationary-inactive');return end
            -- Keep authored Wander/quest packages and idle animation. Suppress
            -- native retaliation without ever choosing a target or facing it.
            if I.AI and I.AI.filterPackages then
                I.AI.filterPackages(function(package) return package.type~='Combat' end)
            end
            mode='stationary';reason='noncombatant'
            runner.hold(dt)
            return
        end
        if hitReturnUntil and now()>hitReturnUntil then
            hitReturnSnapshot=nil;hitReturnTarget=nil;hitReturnUntil=nil
        end
        if retaliationTarget then
            if now()>retaliationExpires then retaliationTarget=nil;retaliationExpires=nil
            elseif (mode~='combat' or target~=retaliationTarget) and not controlled()
                and anotherOwner()==false and not Actor.isDead(self) then
                filterCombat(retaliationTarget)
            end
        end
        if mode=='idle' then
            if ownedCombat then release(reason) end
            if runner.isOwned() then runner.release() end
            return
        end
        local guard=capabilityReason()
        if guard then release(guard);return end
        if not valid(target) then release('target-invalid');return end
        if Actor.isDead(target) then release('target-dead');return end
        if not sameSpace(target) then release('target-other-space');return end
        if cellId(self.cell)~=episodeCell and not (flight and episodeExterior and self.cell.isExterior==true) then
            release('actor-cell-changed');return
        end
        local blocked,blockReason=busy()
        if blocked then release(blockReason);return end
        local age=now()-(lastEvidence or -math.huge)
        local persistent=profile.persistentPursuit and mode=='combat'
        if persistent and nativeProvoked then
            -- Non-player retaliation uses native perception. Keep the admitted
            -- combat until native AI ends it, not merely until the old hit ages.
            if now()>(combatRequestedAt or -math.huge) and not combatExists(target) then
                release('native-combat-ended');return
            end
        elseif age>=profile.lostSightSeconds then release('lost-evidence');return end
        if not point or not persistent and ((self.position-point):length()>=profile.disengageDistance
            or (anchor and (self.position-anchor):length()>=profile.disengageDistance)) then
            release('disengaged');return
        end
        if mode=='aware' then
            if timid or profile.behavior=='defensive' then
                watchElapsed=watchElapsed+dt
                if watchElapsed>=profile.watchSeconds then runner.release();return end
            elseif flight and visible and confirmed and age<=cfg.maxEvidenceAge then
                watchElapsed=watchElapsed+dt
                if profile.watchSeconds and profile.watchSeconds>0 and watchElapsed>=profile.watchSeconds then
                    mode='combat';reason='confirmed-watch-expired'
                    diagnostic('watch-expired')
                end
            else watchElapsed=0 end
        end
        if mode=='aware' then
            -- Heard evidence must produce an actual reaction before vision.
            -- Turn in place toward the copied cue; this neither approaches a
            -- hidden actor nor authorizes Combat without confirmed close sight.
            if flight and visible and confirmed and age<=cfg.maxEvidenceAge then
                flight.update({target=target,point=copy(point),facing=facing,serial=observationSerial},dt,false,true)
            elseif flight then
                -- Finish only an already chosen airborne leg on old evidence.
                flight.update({target=target,point=copy(point),serial=observationSerial},dt,false,false)
            else
                runner.hold(dt,point)
            end
            return
        end
        if timid and mode=='settle' then
            if now()>=settleUntil then release('calm-again')
            else runner.hold(dt,point) end
            return
        end
        if mode=='flee' or timid and mode=='yield' then
            filterCombat(target) -- Also clear native retaliation inserted after the hit callback.
            if timid then
                local distance=(self.position-point):length()
                if mode=='flee' and distance>=profile.safeDistance then
                    mode='settle';reason='safe-distance';settleUntil=now()+profile.settleSeconds
                    goal=nil;runner.hold(dt,point);return
                elseif mode=='yield' and distance>=profile.yieldStopDistance then
                    mode='aware';reason='space-restored';watchElapsed=0;goal=nil
                    runner.hold(dt,point);return
                end
            end
            if routeFailed then
                routeFailed=false;angleIndex=angleIndex+1;goal=nil
            end
            if exhausted then
                if now()<escapeRetryAt then runner.hold(dt);return end
                exhausted=false;escapeRetryAt=nil;angleIndex=1
                goal=nil;goalThreat=nil;routeFailed=false
            end
            if not goal then goal=escapeGoal() end
            if not goal then runner.hold(dt);return end
            if not runner.update(goal,dt,nil,nil,nil,nil,mode~='yield') then runner.hold(dt)
            elseif runner.hasArrived() then
                if timid then
                    if mode=='yield' then
                        mode='aware';reason='stepped-away';watchElapsed=0
                    elseif (self.position-point):length()>=profile.safeDistance or age>cfg.maxEvidenceAge then
                        mode='settle';reason='escape-leg-complete';settleUntil=now()+profile.settleSeconds
                    end
                    -- A short partial path near a fresh threat needs another
                    -- escape leg, not a premature return to idle.
                    goal=nil;runner.hold(dt,point);return
                end
                -- Do not generate another escape leg without a nearby, fresh threat.
                if age>cfg.maxEvidenceAge or (self.position-point):length()>profile.noticeDistance then
                    release('escaped')
                else goal=nil end
            end
            return
        end
        if nativeProvoked then
            startCombat()
            if flight then
                -- NPC/creature opponents have native perception, rather than
                -- the observer's Player evidence. Preserve that AI's own
                -- movement/attack choice; shared Hit-key observation still
                -- resolves its contact through Requiem without native damage.
                flight.cancel('native-nonplayer-response');runner.release()
            elseif attacks then updateAttacks(dt)
            else runner.hold(dt,point);diagnostic('bite-api-unavailable') end
            return
        end
        local sight=visible and confirmed and age<=cfg.maxEvidenceAge
        if flight then
            -- Intrusion/watch duration admitted this Combat episode already.
            -- Fresh reacquisition resumes it throughout its finite leash,
            -- rather than stranding a distant racer in another watch orbit.
            if sight then startCombat() end
            if not sight and ownedCombat then
                if not filterCombat(target) then release('combat-cleanup-failed');return end
                ownedCombat=false
            end
            -- Keep the already admitted finite episode separate from current
            -- visual contact. A brief blind sector during our own maneuver may
            -- permit a bounded copied-evidence reacquisition leg, never a new
            -- attack or native tracking of a hidden target.
            flight.update({target=target,point=copy(point),facing=facing,serial=observationSerial},dt,mode=='combat',sight)
            return
        end
        if not sight or not persistent and (self.position-point):length()>profile.attackDistance then
            cancelAttacks('lost-close-sight')
            memoryRoute(dt);return
        end
        startCombat()
        if attacks then updateAttacks(dt)
        else runner.hold(dt,point);diagnostic('bite-api-unavailable') end
    end
    return {
        observe=observe,update=update,provoke=provoke,release=release,state=state,
        admitNativeAttack=function(group,options)
            if stationary then if options then options.skip=true end;return false end
            return not attacks or not attacks.admitNativeAttack or attacks.admitNativeAttack(group,options)
        end,
        isOwned=runner.isOwned,
        save=function()
            return {ownedControls=runner.isOwned(),ownedCombat=ownedCombat,
                fleeing=mode=='flee',attacks=attacks and attacks.save(),flight=flight and flight.save(),
                target=target,anchor=copy(anchor),cellId=episodeCell,retaliationTarget=retaliationTarget,
                pursuitTarget=profile.persistentPursuit and (mode=='combat' and target or resumeCombatTarget) or nil,
                retaliationRemaining=retaliationExpires and math.max(0,retaliationExpires-now()) or nil}
        end,
        recover=function(data)
            if type(data)~='table' then return end
            -- Native package userdata is not serializable. Preserve the engine
            -- return-home package on load, but let it finish naturally before
            -- admitting new work instead of guessing which Unknown is ours.
            ownedInternalReturns={}
            hitReturnSnapshot=nil;hitReturnTarget=nil;hitReturnUntil=nil
            runner.recover(data.ownedControls==true)
            if attacks then attacks.recover(data.attacks) end
            if flight then flight.recover(data.flight) end
            target=data.target;ownedCombat=data.ownedCombat==true
            anchor=copy(data.anchor);episodeCell=data.cellId
            if data.fleeing then mode='flee' end
            release('load-recovery')
            -- Restore hostility, never stale coordinates or disabled controls.
            -- Fresh confirmed sight must precede resuming a saved pursuit.
            resumeCombatTarget=profile.persistentPursuit and data.pursuitTarget or nil
            retaliationTarget=data.retaliationTarget
            retaliationExpires=retaliationTarget and now()+math.max(0,math.min(cfg.maxEvidenceAge,
                tonumber(data.retaliationRemaining) or 0)) or nil

        end,
    }
end
return M
