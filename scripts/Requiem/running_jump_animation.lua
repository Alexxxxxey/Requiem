-- Visual adapter of the existing PLAYER movement owner. Native jump input,
-- physics, payment and the tracked native Jump group remain authoritative.
local anim = require('openmw.animation')
local I = require('openmw.interfaces')
local self = require('openmw.self')
local camera = require('openmw.camera')
local M = {}
local swimGroups={'idleswim','swimwalkforward','swimwalkback','swimwalkleft','swimwalkright',
    'swimrunforward','swimrunback','swimrunleft','swimrunright','swimturnleft','swimturnright'}

local function copy(t)
    local r = {}
    for k,v in pairs(t or {}) do r[k] = type(v)=='table' and copy(v) or v end
    return r
end

-- Diagonals retain the forward/back release rule. Sideways launches track
-- their lateral control, including analog input outside the movement dead zone.
local function launchControl(forward, side, threshold)
    if forward > threshold then return 'MoveForward' end
    if forward < -threshold then return 'MoveBackward' end
    if side > threshold then return 'MoveRight' end
    if side < -threshold then return 'MoveLeft' end
end

function M.new(cfg, inputThreshold, readRange)
    local controller = I.AnimationController
    local group = cfg.group
    local diveCfg = cfg.dive
    local context, flight, witness, native, deferred
    local previousSample, velocity
    local surfaceGroup, armedGroup
    local groundSample, descent, impact
    local bowContact
    local groundDirection, jumpDirection
    local dispatching, previousFirst = false, false

    local function firstPerson() return camera.getMode()==camera.MODE.FirstPerson end
    local function isRunJump(name) return name==group or name==cfg.backwardGroup end
    local function play(name, options)
        dispatching = true
        local ok = pcall(controller.playBlendedAnimation, name, options)
        dispatching = false
        local time=anim.getCurrentTime(self,name)
        return ok and not options.skip and time and time>=0
    end
    local function cancel()
        if armedGroup then anim.cancel(self,armedGroup);armedGroup=nil end
        anim.cancel(self, group)
        anim.cancel(self, cfg.backwardGroup)
        if cfg.standingGroup then anim.cancel(self,cfg.standingGroup) end
        if cfg.walkingGroup then anim.cancel(self,cfg.walkingGroup) end
        if diveCfg then anim.cancel(self,diveCfg.group) end
        if surfaceGroup then anim.cancel(self,surfaceGroup);surfaceGroup=nil end
    end
    -- OpenMW can request the lateral gait just before or just after ground
    -- contact. Enter its loop on the foot that landed in the jump clip.
    local function alignBowStep(name, options)
        if not bowContact then return end
        local foot=bowContact.foot
        local gait=bowContact.gait
        if name~='walk'..gait..'bow' and name~='run'..gait..'bow' then return end
        bowContact=nil
        local a=anim.getTextKeyTime(self,name..': loop start')
        local b=anim.getTextKeyTime(self,name..': loop stop')
        local plant=anim.getTextKeyTime(self,name..': '..foot..' plant')
        if a and b and plant and a>=0 and b>a and plant>=a and plant<=b then
            options.startKey,options.startPoint='loop start',(plant-a)/(b-a)
        end
    end
    local function resumeMovement(resume)
        if resume and not firstPerson() then
            local options = copy(resume.options)
            options.skip, options.speed = nil, 1
            options.startKey, options.stopKey = 'loop start', 'loop stop'
            options.startPoint, options.forceLoop = 0, true
            options.loops, options.autoDisable = 2147483647, true
            alignBowStep(resume.group,options)
            play(resume.group, options)
        end
    end
    local function finish(restore)
        flight, witness = nil, nil
        cancel()
        local resume=deferred
        deferred=nil
        if restore then resumeMovement(resume) end
    end

    local function clearImpact(restore)
        if not impact then return end
        local resume=impact.resume
        -- Native Jump stays alive through flight. Its longer grounded tail
        -- can become visible once the fitted bow recovery has finished.
        local bowLanding=restore and impact.fromJump and impact.group:match('bow$')
            and context.bowEquipped and context.ground and not firstPerson()
        anim.cancel(self,impact.group)
        impact=nil
        local lane=anim.getActiveGroup(self,anim.BONE_GROUP.LowerBody)
        if bowLanding and lane=='jumpbow' then
            anim.cancel(self,'jumpbow')
            lane=anim.getActiveGroup(self,anim.BONE_GROUP.LowerBody)
        end
        if restore and resume and context.moving and not firstPerson() and (not lane or lane=='idle' or lane=='jump' or bowLanding and lane=='idlebow') then
            resumeMovement(resume)
        end
    end

    local function suspendImpact()
        if impact and not impact.hidden then
            impact.hidden=true
            anim.cancel(self,impact.group)
        end
    end

    local function showImpact()
        local name=impact.group
        if not anim.hasGroup(self,name) then return end
        local startKey=impact.fromJump and 'land' or 'start'
        local a=anim.getTextKeyTime(self,name..': '..startKey)
        local b=anim.getTextKeyTime(self,name..': stop')
        if not a or a<0 or not b or b<=a then return end
        play(name,{priority=anim.PRIORITY.Movement,blendMask=anim.BLEND_MASK.All,
            startKey=startKey,stopKey='stop',startPoint=impact.elapsed/impact.duration,
            speed=(b-a)/impact.duration,loops=0,autoDisable=true})
    end

    local function floorBelow(x,y,z)
        local nearby=require('openmw.nearby')
        local vector3=require('openmw.util').vector3
        local ok,hit=pcall(nearby.castRay,vector3(x,y,z),vector3(x,y,z-cfg.descentProbeUnits),
            {ignore=self.object,collisionType=nearby.COLLISION_TYPE.Default})
        return ok and hit and hit.hit and hit.hitPos and hit.hitPos.z or nil
    end

    local function diveAtSwimmableFloor()
        if not flight or flight.kind~='dive' or not context.swimAllowed or context.cell~=flight.cell
            or not (context.diveAllowed or context.swimming) then return false end
        local cell,p=self.cell,self.position
        if not cell or not cell.hasWater or p.z>=cell.waterLevel then return false end
        local floor=floorBelow(p.x,p.y,p.z)
        return floor and floor<require('scripts.Requiem.water_dive_target').highestSwimmableFloor(self,diveCfg)
    end

    local function beginImpact(name,duration,settleZ,fromJump)
        if flight then finish(false) end
        local settling=settleZ and context.z>settleZ
        impact={group=name,cell=context.cell,z=context.z,elapsed=0,duration=duration,
            fromJump=fromJump,hidden=firstPerson() or settling,
            settling=settling and cfg.impact.contactSettleSeconds,settleZ=settleZ}
        if not impact.hidden then showImpact() end
    end

    local function updateImpact(dt,runJump)
        local rules=cfg.impact
        if impact then
            -- isOnGround can lead the rendered feet by one physics tick. The
            -- input lock starts immediately; plant the feet on the actual floor.
            if impact.settling then
                impact.settling=impact.settling-dt
                if impact.settling>0 and context.ground and context.cell==impact.cell and not context.blocked
                    and context.z>impact.settleZ then return end
                impact.settling=nil
                impact.z=context.z
                dt=0
            end
            impact.elapsed=impact.elapsed+dt
            if context.blocked or not context.ground or context.cell~=impact.cell
                or math.abs(impact.z-context.z)>rules.maxContactGap then
                clearImpact(false)
            elseif impact.elapsed>=impact.duration then
                clearImpact(true)
            elseif firstPerson() then
                suspendImpact()
            elseif impact.hidden then
                impact.hidden=false
                showImpact()
            end
        end
        if not rules or not context.landAllowed then
            descent,groundSample=nil,nil
            return
        end
        if not context.ground then
            if groundSample and groundSample.cell==context.cell then
                descent=groundSample
            end
            groundSample=nil
            if descent and descent.cell~=context.cell then descent=nil end
            return
        end
        groundSample={z=context.z,time=context.time,cell=context.cell}
        local fall=descent
        descent=nil
        -- A saved running jump still knows its departure support, even when
        -- the ordinary ground sampler hasn't seen a frame before this contact.
        if not fall and runJump and runJump.runZ then fall={cell=runJump.cell,time=runJump.time,z=runJump.runZ} end
        if not fall or fall.cell~=context.cell then return end
        local plant=fall.standing or runJump and runJump.releasedMovement
        if not plant and context.time-fall.time<rules.minimumAirSeconds then return end
        local p=context.position
        local floor=p and floorBelow(p.x,p.y,p.z)
        -- The cylinder can touch a narrow ledge with its centre over empty space.
        if floor and context.z-floor>rules.maxContactGap then floor=nil end
        -- Compare two actor heights. A grounded OpenMW actor stands one unit
        -- above the surface returned by a collision ray.
        local landingZ=floor and floor+rules.standingFloorOffset or context.z
        local drop=fall.z-landingZ
        local groupName,duration
        if drop>=rules.hardDrop then
            groupName,duration=rules.hard,rules.hardSeconds
        elseif drop>=rules.minimumDrop then
            groupName,duration=rules.soft,rules.softSeconds
        elseif plant or fall.walking and not context.moving then
            groupName,duration=rules.light,rules.lightSeconds
        else
            return
        end
        if not firstPerson() then
            local lane=anim.getActiveGroup(self,anim.BONE_GROUP.LowerBody)
            if lane and lane~='idle' and not isRunJump(lane) and lane~=cfg.standingGroup and lane~=cfg.walkingGroup and not lane:match('^jump')
                and not lane:match('^run') and not lane:match('^walk')
                and lane~='requiemsprintforward' and lane~='requiemsprintforwarddress'
                and lane~='requiemsprintforwardhh' and lane~='requiemsprintforwarddresshh' then return end
        end
        -- A running takeoff carries horizontal inertia until the interpolated
        -- actor actually reaches its support. Start the plant at that height.
        local settleZ=floor and (runJump and runJump.releasedMovement and landingZ or floor+rules.floorTolerance)
        beginImpact(groupName,duration,settleZ)
    end
    local function finishSwim()
        local resume=flight and flight.resume
        -- The bridge ends on this exact native cycle phase. Resume the real
        -- movement group before removing our pose, keeping native blending live.
        flight,witness,deferred=nil,nil,nil
        if resume and not firstPerson() then
            local a=anim.getTextKeyTime(self,resume.group..': loop start')
            local b=anim.getTextKeyTime(self,resume.group..': loop stop')
            local startKey,stopKey='loop start','loop stop'
            if not a or a<0 then
                startKey='start'
                a=anim.getTextKeyTime(self,resume.group..': start')
            end
            if not b or b<0 then
                stopKey='stop'
                b=anim.getTextKeyTime(self,resume.group..': stop')
            end
            if a and b and b>a then
                local options=copy(resume.options)
                options.skip,options.speed=nil,1
                options.startKey,options.stopKey=startKey,stopKey
                options.startPoint=(resume.authoredSeconds%(b-a))/(b-a)
                options.loops,options.forceLoop,options.autoDisable=2147483647,true,true
                play(resume.group,options)
            end
        end
        cancel()
    end
    local function present()
        if not flight or flight.kind=='native' or firstPerson() then return false end
        local name=flight.kind=='swim' and flight.bridge or flight.kind=='dive' and diveCfg.group or flight.clip or flight.bodyGroup
        if not anim.hasGroup(self,name) then return false end
        local phase = flight.phase
        local startKey = phase=='dive' and 'start' or phase=='rise' and 'start' or phase=='fall' and 'apex' or 'land'
        local stopKey = phase=='dive' and 'land' or phase=='rise' and 'apex' or phase=='fall' and 'land' or 'stop'
        if phase=='surface' then startKey,stopKey='start','stop' end
        local a = anim.getTextKeyTime(self, name..': '..startKey)
        local b = anim.getTextKeyTime(self, name..': '..stopKey)
        if not a or not b or b<=a then return false end
        local land=anim.getTextKeyTime(self,name..': land')
        local stop=anim.getTextKeyTime(self,name..': stop')
        if flight.kind=='body' and land and stop and land>=0 and stop>land then flight.landingDuration=stop-land end
        if flight.kind=='dive' and flight.entrySeconds then
            -- Skip only the wind-up when the bank is low. Keep the entry at
            -- water contact without squeezing the full clip into a few frames.
            flight.duration=math.min(b-a,math.max(diveCfg.minimumPlaybackSeconds,flight.entrySeconds))
            flight.elapsed=flight.elapsed+math.max(0,flight.duration-flight.entrySeconds)
            flight.entrySeconds=nil
        end
        local duration=flight.duration or b-a
        local progress = math.min(1, flight.elapsed/duration)
        local mask = (flight.kind=='dive' or flight.kind=='swim' or flight.clip) and anim.BLEND_MASK.All or native and native.mask or context.mask
        cancel()
        if flight.kind=='swim' then surfaceGroup=name end
        if flight.kind=='body' and flight.clip then armedGroup=name end
        local ok = play(name, {priority=anim.PRIORITY.Movement, blendMask=mask,
            startKey=startKey, stopKey=stopKey, startPoint=progress,
            speed=progress>=1 and 0 or (b-a)/duration, loops=0, autoDisable=false})
        flight.presented = ok
        return ok
    end
    local function landing()
        if flight and flight.kind=='swim' then return end
        if flight and flight.side and not context.ground then return end
        if jumpDirection and jumpDirection.releasedMovement and flight and flight.kind=='body' and not context.ground then return end
        if flight and (flight.kind=='native' or flight.kind=='dive') then finish(false);return end
        if flight and flight.phase~='land' then
            flight.phase, flight.elapsed, flight.presented, flight.duration = 'land', 0, false, nil
            present()
        end
    end

    local function enterSwim(name,options)
        if not flight or not diveCfg then return false end
        if flight.kind=='swim' then
            if name==flight.resume.group then options.skip=true;return true end
            -- A new swim direction/stance owns the body immediately.
            finish(false);return false
        end
        if flight.kind~='dive' or firstPerson()
            or anim.getCurrentTime(self,diveCfg.group)<0 then return false end
        local bridge=diveCfg.swimTransitionPrefix..name
        if not anim.hasGroup(self,bridge) then return false end
        local a=anim.getTextKeyTime(self,bridge..': start')
        local b=anim.getTextKeyTime(self,bridge..': stop')
        if not a or not b or b<=a then return false end
        flight.kind,flight.phase,flight.elapsed,flight.presented='swim','surface',0,false
        flight.bridge,flight.duration=bridge,diveCfg.swimTransitionSeconds
        flight.resume={group=name,options=copy(options),authoredSeconds=b-a}
        if not present() then finish(false);return false end
        options.skip=true
        return true
    end

    local function sampleMotion()
        velocity=nil
        local p=context.position
        if p then
            if previousSample and previousSample.cell==context.cell then
                local dt=context.time-previousSample.time
                -- Accumulate a real sample window at high render FPS;
                -- replacing the origin every sub-window update never yields
                -- velocity (and sub-physics-frame deltas alternate zero/spike).
                if dt>=0 and dt<cfg.motionSample.minimumSeconds then return end
                if dt>=cfg.motionSample.minimumSeconds and dt<=cfg.motionSample.maximumSeconds then
                    local v={x=(p.x-previousSample.x)/dt,y=(p.y-previousSample.y)/dt,z=(p.z-previousSample.z)/dt}
                    local speed2=v.x*v.x+v.y*v.y+v.z*v.z
                    if speed2==speed2 and speed2<=cfg.motionSample.maximumSpeed^2 then velocity=v end
                end
            end
            previousSample={x=p.x,y=p.y,z=p.z,time=context.time,cell=context.cell}
        else previousSample=nil end
    end

    -- Estimate the time available to open the legs on the way down. A ledge
    -- can have a different floor from the takeoff point. One ray at the apex
    -- samples ahead along the observed flight; only native contact can land.
    local function descentDuration()
        local rise=flight.elapsed
        if not context.position or not context.gravity or context.gravity<=0 or rise<=0 then return nil end
        local p=context.position
        local v=flight.velocity
        local floor=floorBelow(p.x+(v and v.x or 0)*rise,p.y+(v and v.y or 0)*rise,p.z)
        if floor and floor<p.z then
            return math.sqrt(2*(p.z-floor)/context.gravity)
        end
        return rise
    end

    local function checkDive()
        if not flight or not diveCfg or not diveCfg.enabled then return end
        if flight.kind=='swim' then return end
        local active=flight.kind=='dive'
        if active and not context.diveAllowed then finish(false);return end
        if not active and not flight.diveUntil then return end
        if not active and context.time>flight.diveUntil then
            flight.diveUntil=nil
            if flight.kind=='native' then finish(false) end
            return
        end
        if context.time<(flight.nextDiveProbe or 0) or not velocity then return end
        flight.nextDiveProbe=context.time+diveCfg.probeIntervalSeconds
        if not context.diveAllowed then return end
        local target=require('scripts.Requiem.water_dive_target').predict(self,velocity,
            diveCfg,context.gravity,active)
        if active then
            if not target then finish(false) end
        elseif target and (firstPerson() or anim.hasGroup(self,diveCfg.group)) then
            cancel()
            flight.kind,flight.phase,flight.elapsed,flight.presented='dive','dive',0,false
            flight.entrySeconds=target.seconds
            deferred=nil
        end
    end

    -- Observe confirmed jumps. Never consume or modify the skill-use event;
    -- held input, ledge falls and Acrobatics_Fall cannot arm this presentation.
    I.SkillProgression.addSkillUsedHandler(function(skill, params)
        if skill=='acrobatics' and params
            and params.useType==I.SkillProgression.SKILL_USE_TYPES.Acrobatics_Jump
            and context and not context.blocked and not impact then
            local ground=groundDirection
            local runGroup=context.runGroup
            local suffix=context.armedSuffix
            local standing,walking=context.standing,context.walking
            if ground and ground.cell==context.cell and context.time-ground.time<=cfg.witnessWindowSeconds then
                -- Native leg yaw uses the movement axes even with zero air control.
                -- Capture the actual launch axes, including side/back and analog input.
                local f,s=ground.forward,ground.side
                local length=math.sqrt(f*f+s*s)
                jumpDirection={forward=length>0 and f/length or 0,side=length>0 and s/length or 0,
                    cell=ground.cell,time=context.time,airborne=not context.ground}
                runGroup=ground.runGroup
                suffix,standing,walking=ground.armedSuffix,ground.standing,ground.walking
                if ground.runZ and (context.landAllowed or ground.landingFoot) then
                    jumpDirection.runZ=ground.runZ
                    jumpDirection.runAction=ground.runAction
                    jumpDirection.useAction=ground.useAction
                    jumpDirection.landingFoot=ground.landingFoot
                end
            elseif standing and suffix then
                jumpDirection={forward=0,side=0,cell=context.cell,time=context.time,airborne=not context.ground}
            end
            local base=runGroup or standing and cfg.standingGroup or walking and cfg.walkingGroup
            if base or diveCfg and diveCfg.enabled and context.diveEligible then
                witness = {time=context.time, cell=context.cell,z=context.z,
                    bodyGroup=base,clip=base and suffix and base..suffix,
                    dive=context.diveEligible==true}
                if witness.clip and jumpDirection and (standing or jumpDirection.landingFoot) then
                    jumpDirection.landingClip=witness.clip
                end
            end
        end
    end)
    controller.addPlayBlendedAnimationHandler(function(name, options)
        if dispatching or options.skip or isRunJump(name) or name==cfg.standingGroup or name==cfg.walkingGroup or diveCfg and name==diveCfg.group then return end
        if impact and (name:match('^run') or name:match('^walk')) then
            if firstPerson() then return end
            impact.resume={group=name,options=copy(options)}
            options.skip=true
            return false
        elseif name:match('^hit') or name:match('^knock') or name:match('^death') then
            clearImpact(false)
            descent,groundSample=nil,nil
            jumpDirection,groundDirection=nil,nil
        end
        if name:match('^jump') then
            -- Stopping airborne Jump also happens on water entry, before idle
            -- Swim is announced. Ground contact is resolved by update itself.
            if flight and flight.kind=='dive' and options.startKey=='loop stop'
                and context and (not context.ground or diveAtSwimmableFloor()) then return end
            if not firstPerson() then
                native={mask=options.blendMask}
                if flight then flight.presented=false end
            end
            if options.startKey=='loop stop' and flight and
                (flight.kind~='body' or isRunJump(flight.bodyGroup)) then landing() end
            -- Keep the native Jump alive: CharacterController queries it.
        elseif name:match('^run') or name:match('^walk') then
            if not firstPerson() then alignBowStep(name,options) end
            if flight then
                if flight.kind~='body' then
                    if not firstPerson() and diveAtSwimmableFloor() then options.skip=true;return false end
                    if context and context.ground then finish(false)
                    else flight.presented=false end
                    return
                end
                if isRunJump(flight.bodyGroup) then landing() end
                if not firstPerson() then
                    deferred={group=name, options=copy(options)}
                    if not flight.presented then present() end
                    if flight.presented then
                        options.skip=true
                        return false
                    end
                end
            end
        elseif name=='idleswim' or name:match('^swim') then
            jumpDirection,groundDirection=nil,nil
            -- Native refreshes its idle alongside moving Swim, like Jump.
            -- Keep that low-priority companion beneath the surface bridge.
            if flight and flight.kind=='swim' and name=='idleswim'
                and flight.resume.group~='idleswim' and context and context.moving then return end
            if enterSwim(name,options) then return false end
            finish(false)
        elseif name:match('^idle') then
            -- Native refresh resets Idle alongside Jump even while moving.
            -- That companion event must not erase the captured landing Run.
            if context and not context.moving then deferred=nil end
        elseif name:match('^death') or name:match('^hit')
            or name:match('^knock') then finish(false)
        end
    end)

    return {
        update = function(nextContext, dt)
            context=nextContext
            if context.paused then previousSample,velocity=nil,nil;suspendImpact();return end
            if bowContact and (not context.bowEquipped or not context.ground or not context.moving
                or context.blocked or firstPerson() or context.time>bowContact.expires) then bowContact=nil end
            local landedJump, landingFoot
            if context.blocked or context.swimming then
                groundDirection,jumpDirection=nil,nil
            else
                if context.ground then
                    groundDirection=groundDirection or {}
                    groundDirection.time,groundDirection.cell=context.time,context.cell
                    groundDirection.runGroup=context.runGroup
                    groundDirection.armedSuffix=context.armedSuffix
                    groundDirection.standing,groundDirection.walking=context.standing,context.walking
                    local suffix=context.armedSuffix or ''
                    groundDirection.landingFoot=(context.runGroup or context.walking)
                        and (suffix:match('(left)%a+$') or suffix:match('(right)%a+$')) or nil
                    groundDirection.runZ=(context.runGroup and context.landAllowed or groundDirection.landingFoot) and context.z or nil
                    if groundDirection.runZ then
                        -- Camera-relative movement can rotate the actor axes in flight.
                        -- Track the bound action when available, or native axes for AutoMove.
                        local boundAction
                        if readRange then
                            boundAction=launchControl(readRange('MoveForward')-readRange('MoveBackward'),
                                readRange('MoveRight')-readRange('MoveLeft'), inputThreshold)
                        end
                        groundDirection.useAction=boundAction~=nil
                        groundDirection.runAction=boundAction or launchControl(context.forwardAxis,context.sideAxis,inputThreshold)
                    end
                    groundDirection.forward=context.moving and context.forwardAxis or 0
                    groundDirection.side=context.moving and context.sideAxis or 0
                end
                if jumpDirection then
                    if not context.landAllowed and not (jumpDirection.landingFoot and (context.armedSuffix or context.bowEquipped)) then
                        jumpDirection.runZ,jumpDirection.runAction,jumpDirection.releasedMovement=nil,nil,nil
                    end
                    if (jumpDirection.runZ or jumpDirection.landingClip) and jumpDirection.airborne
                        and context.ground and jumpDirection.cell==context.cell then
                        landedJump=jumpDirection
                    end
                    if jumpDirection.cell~=context.cell or context.ground and jumpDirection.airborne
                        or not jumpDirection.airborne and context.time-jumpDirection.time>cfg.witnessWindowSeconds then
                        jumpDirection=nil
                    elseif not context.ground then
                        jumpDirection.airborne=true
                    end
                end
            end
            sampleMotion()
            if not context.moving then deferred=nil end
            local first=firstPerson()
            if flight and flight.kind=='dive' and context.cell==flight.cell and context.swimAllowed
                and (context.swimming or context.ground and diveAtSwimmableFloor()) then
                -- At the wading boundary the solver may report bottom contact
                -- one tick before Swim. Let its actual animation select the bridge.
                descent,groundSample=nil,nil
                flight.waterWait=(flight.waterWait or 0)+math.max(0,dt)
                if flight.waterWait>diveCfg.swimTransitionSeconds then finish(false) end
                previousFirst=first
                return
            end
            updateImpact(math.max(0,dt),landedJump)
            if landedJump and landedJump.landingClip and not impact and (context.armedSuffix or context.bowEquipped) then
                -- A standing takeoff always finishes on planted feet. A held
                -- lateral launch can hand off directly to its leading foot.
                if not landedJump.landingFoot or not context.moving or landedJump.releasedMovement then
                    local p=context.position
                    local floor=p and floorBelow(p.x,p.y,p.z)
                    local settleZ=floor and p.z-floor<=cfg.impact.maxContactGap and floor+cfg.impact.standingFloorOffset
                    beginImpact(landedJump.landingClip,cfg.impact.lightSeconds,settleZ,true)
                else
                    landingFoot=landedJump.landingFoot
                    if context.bowEquipped and not firstPerson() then
                        local gait=landingFoot
                        if landedJump.landingClip:find('diagonal',1,true) then
                            gait=landedJump.forward>0 and 'forward' or 'back'
                        end
                        bowContact={foot=landingFoot,gait=gait,expires=context.time+cfg.witnessWindowSeconds}
                    end
                    finish(true)
                end
            end
            if flight and flight.kind=='swim' then
                if context.cell~=flight.cell or not context.swimming or not context.swimAllowed then
                    finish(false)
                elseif first then
                    finishSwim()
                else
                    flight.elapsed=flight.elapsed+math.max(0,dt)
                    if flight.elapsed>=flight.duration then finishSwim() end
                end
                previousFirst=first
                return
            end
            if flight and context.cell~=flight.cell then
                finish(false)
            elseif context.blocked then
                finish(context.ground and context.moving)
            end
            if witness and context.time-witness.time>cfg.witnessWindowSeconds then witness=nil end
            if not flight and witness and not context.ground and not context.blocked then
                if context.landAllowed then
                    descent=descent or {cell=witness.cell,z=witness.z,time=witness.time}
                    descent.standing=witness.bodyGroup==cfg.standingGroup
                    descent.walking=witness.bodyGroup==cfg.walkingGroup
                end
                flight={kind=witness.bodyGroup and 'body' or 'native',bodyGroup=witness.bodyGroup,clip=witness.clip,phase='rise', elapsed=0,
                    side=jumpDirection and jumpDirection.landingFoot,
                    cell=witness.cell,z=context.z,presented=false,
                    diveUntil=witness.dive and context.time+diveCfg.maximumActivationSeconds or nil}
                witness=nil
            end
            if flight then
                checkDive()
            end
            if flight then
                if context.ground then
                    if flight.kind=='body' and flight.bodyGroup==cfg.walkingGroup and context.moving then
                        finish(true)
                    else
                        landing()
                    end
                elseif flight.phase=='land' then
                    local nextWitness=witness
                    finish(false)
                    witness=nextWitness
                end
            end
            if flight then
                if flight.kind=='body' and flight.phase=='rise' then
                    if velocity then flight.velocity=velocity end
                    if context.z<flight.z-cfg.verticalEpsilon then
                        flight.duration=descentDuration()
                        flight.phase,flight.elapsed,flight.presented='fall',0,false
                    elseif not flight.duration and velocity and velocity.z>0 and context.gravity
                        and flight.elapsed>=cfg.riseSampleSeconds then
                        local remaining=velocity.z/context.gravity
                        flight.duration=flight.elapsed+remaining
                        if flight.presented and not first then
                            local name=flight.clip or flight.bodyGroup
                            local now=anim.getCurrentTime(self,name)
                            local apex=anim.getTextKeyTime(self,name..': apex')
                            if now and now>=0 and apex and apex>now then anim.setSpeed(self,name,(apex-now)/remaining) end
                        end
                    end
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
                    if not flight.landingDuration or flight.elapsed>=flight.landingDuration then finish(true) end
                end
            end
            previousFirst=first
            return landingFoot
        end,
        reset = function()
            clearImpact(false)
            groundDirection,jumpDirection=nil,nil
            groundSample,descent=nil,nil
            if cfg.impact then
                anim.cancel(self,cfg.impact.light)
                anim.cancel(self,cfg.impact.soft)
                anim.cancel(self,cfg.impact.hard)
            end
            finish(false)
            -- A restored engine animation can predate this Lua instance.
            for _,base in ipairs({group,cfg.backwardGroup,cfg.standingGroup,cfg.walkingGroup}) do
                for _,grip in ipairs({'armed','shield','hh'}) do
                    anim.cancel(self,base..grip)
                    if base==group or base==cfg.walkingGroup then
                        anim.cancel(self,base..'left'..grip)
                        anim.cancel(self,base..'right'..grip)
                    end
                end
            end
            anim.cancel(self,cfg.walkingGroup..'backshield')
            for _,base in ipairs({group,cfg.walkingGroup}) do
                anim.cancel(self,base..'leftbow')
                anim.cancel(self,base..'rightbow')
            end
            anim.cancel(self,cfg.walkingGroup..'backbow')
            anim.cancel(self,cfg.backwardGroup..'bow')
            anim.cancel(self,cfg.standingGroup..'bow')
            for _,side in ipairs({'left','right'}) do
                for _,base in ipairs({group,cfg.backwardGroup,cfg.walkingGroup,cfg.walkingGroup..'back'}) do
                    anim.cancel(self,base..'diagonal'..side..'bow')
                end
            end
            if diveCfg then
                for _,name in ipairs(swimGroups) do anim.cancel(self,diveCfg.swimTransitionPrefix..name) end
            end
            bowContact=nil
            context,native,previousFirst=nil,nil,false
            previousSample,velocity=nil,nil
        end,
        suspendImpact=suspendImpact,
        isPlanted=function() return impact~=nil end,
        -- Arm the lock before physics accepts movement on its first ground tick.
        holdsMovement=function()
            return impact~=nil or descent and descent.standing or jumpDirection and
                (jumpDirection.releasedMovement or jumpDirection.landingClip~=nil and not jumpDirection.landingFoot)
        end,
        applyJumpDirection=function(actor,rawInputThreshold)
            if not jumpDirection or require('openmw.core').isWorldPaused()
                or not self.cell or self.cell.id~=jumpDirection.cell
                or actor.isOnGround(self) or actor.isSwimming(self) then return end
            jumpDirection.airborne=true
            local c=self.controls
            -- Only onFrame receives fresh native input (including AutoMove).
            -- onUpdate may already see a sideways press projected onto forward.
            if rawInputThreshold and jumpDirection.runAction and not jumpDirection.releasedMovement then
                local action=jumpDirection.runAction
                local value
                if jumpDirection.useAction then value=readRange(action)
                elseif action=='MoveForward' then value=c.movement
                elseif action=='MoveBackward' then value=-c.movement
                elseif action=='MoveLeft' then value=-c.sideMovement
                else value=c.sideMovement end
                if value<=rawInputThreshold then jumpDirection.releasedMovement=true end
            end
            local magnitude=math.min(1,math.sqrt(c.movement*c.movement+c.sideMovement*c.sideMovement))
            c.movement,c.sideMovement=jumpDirection.forward*magnitude,jumpDirection.side*magnitude
        end,
        saveJumpDirection=function() return jumpDirection and jumpDirection.airborne and copy(jumpDirection) or nil end,
        loadJumpDirection=function(saved) jumpDirection=saved and copy(saved) end,
        saveImpact=function()
            if impact then return {group=impact.group,fromJump=impact.fromJump,cell=impact.cell,z=impact.z,
                duration=impact.duration,elapsed=impact.elapsed} end
        end,
        loadImpact=function(saved)
            if saved and cfg.impact and (saved.fromJump or saved.group==cfg.impact.soft or saved.group==cfg.impact.hard or saved.group==cfg.impact.light)
                and saved.elapsed>=0 and saved.elapsed<saved.duration then
                impact=copy(saved)
                impact.hidden=true
            end
        end,
        isActive = function() return flight~=nil or descent~=nil or impact~=nil or jumpDirection~=nil end,
        getPhase = function() return impact and (impact.settling and 'contact' or 'impact') or flight and (flight.kind=='native' and 'pendingDive' or flight.phase) end,
        getGroup = function() return impact and impact.group or flight and flight.kind~='native'
            and (flight.kind=='swim' and flight.bridge or flight.kind=='dive' and diveCfg.group or flight.clip or flight.bodyGroup) or nil end,
    }
end
return M
