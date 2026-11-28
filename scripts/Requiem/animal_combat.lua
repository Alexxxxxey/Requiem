-- Native animal contacts extend the common Combat/Impact/poison owners.
-- This module never selects an AI action, replays a physical hit or writes HP.
local types=require('openmw.types')
local core=require('openmw.core')
local I=require('openmw.interfaces')
local balance=require('scripts.Requiem.balance_config')
local rules=require('scripts.Requiem.actor_trait_rules')
local debugLog=require('scripts.Requiem.debug_log')
local Actor,Creature=types.Actor,types.Creature
local M={}
local profiles={}
local payloadSeen=setmetatable({},{__mode='k'})
local function finite(value)
    value=tonumber(value)
    return value and value==value and value>-math.huge and value<math.huge and value or nil
end
local function alive(actor)
    local ok,value=pcall(function()
        return actor and actor:isValid() and Actor.objectIsInstance(actor) and not Actor.isDead(actor)
    end)
    return ok and value==true
end
local function sameSpace(a,b)
    local ok,value=pcall(function()return a.cell and a.cell:isInSameSpace(b)end)
    return ok and value==true
end
local function profile(actor)
    if not (balance.actorTraits or {}).enabled or not alive(actor)
        or not Creature.objectIsInstance(actor) then return end
    local id=string.lower(tostring(actor.recordId or ''))
    local result=profiles[id]
    if result==nil then result=rules.resolve(id);profiles[id]=result end
    if result.managed then return result end
end
local function attackProfile(attack)
    if type(attack)~='table' or attack.successful~=true or attack.weapon or attack.ammo
        or attack.sourceType~=I.Combat.ATTACK_SOURCE_TYPES.Melee then return end
    return profile(attack.attacker)
end
local function groupFor(attack)
    local kinds=I.Combat.ATTACK_TYPES or {}
    local n=attack.type==kinds.Chop and 1 or attack.type==kinds.Slash and 2
        or attack.type==kinds.Thrust and 3 or nil
    if not n then return end
    -- A validated Hit receipt survives the local-event delivery frame, even
    -- when the source clip has already ended or been interrupted afterward.
    if attack.requiemOwnedCreature and attack.requiemCreatureAttackGroup=='attack'..n then
        return attack.requiemCreatureAttackGroup
    end
    local animation=require('openmw.animation')
    for _,prefix in ipairs({'attack','swimattack'})do
        local group=prefix..n
        local ok,playing=pcall(animation.isPlaying,attack.attacker,group)
        if ok and playing==true then return group end
    end
end
local function controlKinds(p)return p and p.attack and p.attack.knockdownAttackKinds or {}end

function M.penetrationPercent(attack)
    local p=attackProfile(attack)
    if p and p.attack.powerArmorPenetrationPercent then
        local kind=attack.requiemNaturalAttackKind
        return (kind=='power' or kind=='runningPower') and p.attack.powerArmorPenetrationPercent or 0
    end
    return p and finite(p.attack.armorPenetrationPercent) or nil
end

-- Native attack1/2/3 Hit keys map to Chop/Slash/Thrust in OpenMW. A designated
-- group must actually be playing; native random attack.strength is not Power.
function M.impact(attack)
    local p=attackProfile(attack)
    if not p then return end
    local a,k=p.attack,controlKinds(p)
    if not a.naturalPower and not a.powerStaggerMultiplier and not next(k) then return end
    local cfg=balance.actorTraits.combat
    local group=groupFor(attack)
    local kind
    if group and k.headStrike and cfg.headStrikeGroups[group] then kind='headStrike'
    elseif group and cfg.heavyPowerGroups[group] and (k.heavyPower or a.powerStaggerMultiplier) then kind='heavyPower'
    elseif group and k.running and cfg.runningGroups[group] then kind='running'end
    local power=kind and kind~='running' or attack.requiemNaturalAttackKind=='runningPower'
        or attack.requiemNaturalAttackKind=='power'
    return {profile=p,group=group,kind=kind,mode=power and 'POWER' or 'NORMAL',
        staggerMultiplier=kind=='heavyPower' and (finite(a.powerStaggerMultiplier) or 1) or 1,
        knockdown=kind~=nil and k[kind]==true and kind~='running'}
end

local function blocked(attack)
    local guard=attack.requiemGuardResult
    return attack.blocked==true or type(guard)=='table' and (tonumber(guard.absorption) or 0)>0
end
M.blocked=blocked
local function rejectContact(victim,attack,reason)
    if debugLog.enabled() then
        debugLog.print(string.format('[Requiem:AnimalContact] REJECT | target=%s | attacker=%s | reason=%s',
            tostring(victim.id),tostring(attack.attacker.id),reason))
    end
    return false
end

-- Called only by Combat's successful-hit tail after Guard, Armor and difficulty.
-- A poison/fire contact cannot be rescued from avoidance, a block or a corpse.
function M.resolved(victim,attack)
    if type(attack)~='table' or payloadSeen[attack] then return false end
    payloadSeen[attack]=true
    local p=attackProfile(attack)
    if not p then return false end
    local health=Actor.stats.dynamic.health(victim)
    local damage=finite(attack.damage and attack.damage.health) or 0
    if not alive(victim) or not health then return rejectContact(victim,attack,'dead-target') end
    if damage<=0 then return rejectContact(victim,attack,'no-health-damage') end
    if damage>=(finite(health.current) or 0) then return rejectContact(victim,attack,'lethal-hit') end
    if blocked(attack) then return rejectContact(victim,attack,'blocked') end
    if not sameSpace(victim,attack.attacker) then return rejectContact(victim,attack,'different-space') end
    local applied=false
    local onHit=p.attack.onHit
    local poison=I.RequiemAlchemyPoison
    if onHit and onHit.spellId and poison and type(poison.applyAnimalPoison)=='function' then
        applied=poison.applyAnimalPoison(attack.attacker,onHit.spellId)==true or applied
    end
    local fire=p.attack.elementalDamage
    if fire and (finite(fire.fire) or 0)>0 and fire.spellId then
        local spell=core.magic.spells.records[fire.spellId]
        if spell then
            -- Reuse the native contact-effect transport used by ordinary weapon
            -- enchantments: ordinary resistance/absorption once, no projectile
            -- Ward/Mirror and never native Reflect.
            Actor.activeSpells(victim):add({id=fire.spellId,effects={0},caster=attack.attacker,
                ignoreReflect=true,ignoreResistances=false,ignoreSpellAbsorption=false,stackable=false})
            applied=true
        end
    end
    return applied
end

-- Shared actor-local run-up witness for native charge attacks. It observes their
-- actual displacement and animation, leaving native movement/AI untouched.
function M.new(victim,applyRunningKnockdown)
    local runtime={}
    local cfg=(balance.actorTraits or {}).combat or {}
    local running=cfg.running or {}
    -- Identity/config are fixed for this local actor until its LOAD lifecycle.
    -- Ordinary actors do no per-frame object/stat/animation/AI probing here.
    local ownProfile=Creature.objectIsInstance(victim) and rules.resolve(victim.recordId) or nil
    local ownPower=ownProfile and ownProfile.attack.naturalPower
    local ownCadence=ownProfile and ownProfile.attack.nativeCadence
    local timedAttacks=ownPower or ownCadence~=nil
    local ownRunningEligible=ownPower or controlKinds(ownProfile).running==true
    local function tracksGroup(p,group)
        if not p or type(group)~='string' then return false end
        if p.attack.naturalPower then return group:match('^attack[123]$')~=nil end
        return controlKinds(p).running==true and cfg.runningGroups[group]==true
    end
    local movement={seconds=0}
    local ownWitness
    local observed,observedOrder={},{}
    local pending,pendingOrder={},{}
    local serial,requestSerial=0,0
    local nextSwingAt=0
    local swingGroup
    local cadencePhase
    local swingPower,swingTarget,recoveryNotified
    local pendingStart
    local initialized=false
    local function now()return core.getSimulationTime()end
    local function boar(actor)
        local p=profile(actor)
        return p and controlKinds(p).running==true
    end
    local function ttl(row)
        return row and row.naturalPower and cfg.naturalPower.witnessSeconds or running.witnessTtl
    end
    local function trim(map,order)
        while #order>0 do
            local row=map[order[1]]
            if #order<=cfg.recentContactLimit and row and now()-row.time<=ttl(row)then break end
            map[table.remove(order,1)]=nil
        end
    end
    local function validWitness(data,allowNonrunning)
        if type(data)~='table' then return false end
        local p=profile(data.attacker)
        return tracksGroup(p,data.group)
            and sameSpace(victim,data.attacker)
            and data.victim==(victim.object or victim)
            and finite(data.time)
            and data.time<=now() and now()-data.time<=(p.attack.naturalPower and cfg.naturalPower.witnessSeconds or running.witnessTtl)
            and finite(data.serial) and data.serial>0 and data.serial%1==0
            and (data.running==true or allowNonrunning==true and data.running==false)
    end
    function runtime.receiveWitness(data)
        if not validWitness(data,true) then return end
        local key=tostring(data.attacker.id)
        local previous=observed[key]
        if previous and previous.serial>=data.serial then return end
        if not previous then observedOrder[#observedOrder+1]=key end
        observed[key]={attacker=data.attacker,victim=data.victim,group=data.group,
            time=data.time,serial=data.serial,running=data.running,naturalPower=profile(data.attacker).attack.naturalPower}
        trim(observed,observedOrder)
    end
    local function consumeRun(attack,group)
        local row=observed[tostring(attack.attacker.id)]
        if not row or row.attacker~=attack.attacker or row.group~=group
            or not validWitness(row) or row.used then return false end
        row.used=true
        return true
    end
    function runtime.consume(attack,impact)
        return impact and impact.kind=='running' and consumeRun(attack,impact.group) or false
    end
    -- Classify a landed native hit once, before Guard, armor, and Impact.
    function runtime.normalizeNatural(attack)
        local p=attackProfile(attack)
        if not p or not p.attack.naturalPower or attack.requiemNaturalAttackKind or not attack.damage then return end
        local group=groupFor(attack)
        local kind='normal'
        if group and consumeRun(attack,group) then kind='runningPower'
        elseif group and cfg.heavyPowerGroups[group] then kind='power' end
        attack.requiemNaturalAttackKind=kind
        local modes=balance.combat.attackModes
        local power=kind~='normal'
        attack.strength=power and modes.powerSyntheticStrength or modes.normalSyntheticStrength
        if power and attack.damage.health then
            attack.damage.health=attack.damage.health*modes.powerDamageMultiplier
        end
        if debugLog.enabled() then
            debugLog.print('[Requiem:AnimalAttack] '..p.recordId..' '..kind..' | group='..tostring(group)
                ..' | raw='..tostring(attack.damage.health))
        end
    end
    local function start(group)
        if not ownRunningEligible or not alive(victim) or not tracksGroup(ownProfile,group) then return end
        -- Adjacent native clips can share a boundary timestamp. Only the
        -- admitted clip may publish a START witness for these two families.
        if ownPower and (not pendingStart or pendingStart.group~=group) then return end
        serial=serial+1
        local t=now()
        ownWitness={attacker=victim.object or victim,group=group,time=t,serial=serial,
            running=movement.qualifiedAt~=nil and t-movement.qualifiedAt<=(ownPower and cfg.naturalPower.runupGraceSeconds or running.maxSampleGap)}
        -- Early delivery lets the ordinary physical Impact choose one reaction
        -- at contact, before that reaction starts its shared immunity.
        local ai=I.AI
        local active=ai and ai.getActivePackage and ai.getActivePackage()
        local target=active and active.type=='Combat' and active.target
        if alive(target) and sameSpace(victim,target)then
            if ownPower then
                ownWitness.running=pendingStart.target==target and pendingStart.running
                pendingStart=nil
                if debugLog.enabled() then
                    debugLog.print('[Requiem:AnimalWindup] '..ownProfile.recordId..' '..group
                        ..' | runup='..tostring(ownWitness.running))
                end
                movement.seconds=0;movement.qualifiedAt=nil
            end
            ownWitness.victim=target
            target:sendEvent('RequiemAnimalAttackWitness',ownWitness)
        end
    end
    local function setCadencePhase(anim,phase)
        local row=cadencePhase
        if not row or row.phase==phase or not anim.isPlaying(victim,row.group) then return end
        -- Read the final playing speed, including modifiers from hooks that
        -- run after ours. Ratios retain that multiplier once across all phases.
        local speed=finite(anim.getSpeed(victim,row.group))
        if not speed or speed<0 then return end
        anim.setSpeed(victim,row.group,speed*row[phase]/row[row.phase])
        row.phase=phase
    end
    -- Input producers must wait before asking the engine for another swing.
    -- A Play-hook veto is too late to prevent native preparation/restart poses.
    -- Read the same saved cooldown that admits the actual animation below.
    function runtime.isNativeAttackReady()
        if not timedAttacks or (balance.actorTraits or {}).enabled~=true then return true end
        if now()<nextSwingAt then return false end
        return not (swingGroup and require('openmw.animation').isPlaying(victim,swingGroup))
    end
    local function init()
        if initialized or not (ownRunningEligible or timedAttacks) then return end
        local controller=I.AnimationController
        if not controller or type(controller.addTextKeyHandler)~='function'then return end
        initialized=true
        if timedAttacks and controller.addPlayBlendedAnimationHandler then
            controller.addPlayBlendedAnimationHandler(function(group,options)
                if not options or options.skip then return end
                group=group:lower()
                if not (group:match('^attack[123]$') or group:match('^swimattack[123]$')) then return end
                -- OpenMW also requests attack1 with equip/unequip keys when a
                -- non-biped changes stance. Those requests are not swings.
                if (options.startKey or 'start')~='start' or (options.stopKey or 'stop')~='stop' then return end
                local ai=I.AI
                local active=ai and ai.getActivePackage and ai.getActivePackage()
                local target=active and active.type=='Combat' and active.target
                if not alive(target) or not sameSpace(victim,target) then return end
                local t=now()
                if t<nextSwingAt then
                    options.skip=true
                    return false
                end
                -- The shared contact owner may need a closing step. Ask before
                -- reserving cooldown or consuming the run-up for this swing.
                local observer=I.RequiemStealthObserver
                if observer and observer.admitNativeAttack and not observer.admitNativeAttack(group,options) then return false end
                if ownCadence then
                    -- Read the installed clip rather than guessing its frame
                    -- count. Existing animation-speed modifiers still compose.
                    local anim=require('openmw.animation')
                    local begin=anim.getTextKeyTime(victim,group..': start')
                    local hit=anim.getTextKeyTime(victim,group..': hit')
                    local stop=anim.getTextKeyTime(victim,group..': stop')
                    cadencePhase=nil
                    if begin and begin>=0 and hit and hit>begin then
                        local fraction=finite(ownCadence.strikeStartFraction)
                        local strikeSeconds=finite(ownCadence.strikeSeconds)
                        local recoverySeconds=finite(ownCadence.recoverySeconds)
                        if fraction and fraction>0 and fraction<1 and strikeSeconds and strikeSeconds>0
                            and recoverySeconds and recoverySeconds>0 and stop and stop>hit then
                            local strikeAt=begin+(hit-begin)*fraction
                            cadencePhase={group=group,phase='windup',strikeAt=strikeAt,hit=hit,
                                windup=(strikeAt-begin)/ownCadence.windupSeconds,
                                strike=(hit-strikeAt)/strikeSeconds,recovery=(stop-hit)/recoverySeconds}
                            options.speed=(options.speed or 1)*cadencePhase.windup
                        else
                            -- Unphased species (Shalk) and incomplete replacement
                            -- clips keep the existing whole pre-contact path.
                            options.speed=(options.speed or 1)*(hit-begin)
                                /(ownCadence.windupSeconds+(strikeSeconds or 0))
                        end
                    end
                    swingGroup=group
                    nextSwingAt=t+ownCadence.intervalSeconds
                    return
                end
                local tuning=cfg.naturalPower
                local run=movement.target==target and group:match('^attack')~=nil
                    and movement.qualifiedAt~=nil and t-movement.qualifiedAt<=tuning.runupGraceSeconds
                pendingStart={group=group,target=target,running=run}
                local power=run or cfg.heavyPowerGroups[group]
                swingPower=power==true;swingTarget=target;recoveryNotified=false
                if power then options.speed=(options.speed or 1)*tuning.powerPlaybackSpeed end
                swingGroup=group
                nextSwingAt=t+(power and tuning.powerIntervalSeconds or tuning.normalIntervalSeconds)
            end)
        end
        controller.addTextKeyHandler('',function(group,key)
            group=string.lower(tostring(group))
            local action=string.lower(tostring(key or '')):gsub('^.-:%s*','')
            if action=='start' then start(group)
            elseif action=='hit' and group==swingGroup then
                if cadencePhase then
                    -- A hit or a miss finishes the same physical movement.
                    -- Never stretch this tail to fill the separate cooldown.
                    setCadencePhase(require('openmw.animation'),'recovery')
                    return
                end
                -- Keep this native swing busy through recovery. Locomotion has
                -- higher priority on these creatures and can take over at once.
                local anim=require('openmw.animation')
                local stop=anim.getTextKeyTime(victim,group..': stop')
                local at=anim.getCurrentTime(victim,group)
                local speed=anim.getSpeed(victim,group)
                local remaining=nextSwingAt-now()
                -- The contact executor owns the short recovery movement too.
                -- Publish the admitted attack kind, including real run-up power;
                -- never infer a power strike from a random native strength roll.
                if ownPower and not recoveryNotified and anim.isPlaying(victim,group) then
                    recoveryNotified=true
                    local observer=I.RequiemStealthObserver
                    if observer and observer.beginNativeRecovery then
                        observer.beginNativeRecovery(group,swingTarget,swingPower,remaining)
                    end
                end
                if speed and at and at>=0 and stop and stop>at and remaining>0 then
                    local recoverySpeed=(stop-at)/remaining
                    if recoverySpeed<speed then anim.setSpeed(victim,group,recoverySpeed) end
                end
            end
        end)
    end
    function runtime.update(dt)
        if not (ownRunningEligible or timedAttacks) or (balance.actorTraits or {}).enabled~=true then return end
        init()
        if dt<=0 or core.isWorldPaused()then return end
        if not alive(victim)then movement={seconds=0};ownWitness=nil;cadencePhase=nil;return end
        local t=now()
        local position=victim.position
        if timedAttacks then
            local active=I.AI and I.AI.getActivePackage()
            local target=active and active.type=='Combat' and active.target
            local animation=require('openmw.animation')
            local playing=swingGroup and animation.isPlaying(victim,swingGroup)
            if cadencePhase then
                if not playing then cadencePhase=nil
                elseif cadencePhase.phase=='windup' then
                    local at=animation.getCurrentTime(victim,swingGroup)
                    if at and at>=cadencePhase.strikeAt and at<cadencePhase.hit then
                        setCadencePhase(animation,'strike')
                    end
                end
            end
            -- Interrupted clips (including load) may have no recovery tail.
            -- Keep the pre-swing sound guard only for the unspent part of an
            -- interrupted attack, never while its native recovery is playing.
            if target and t<nextSwingAt and not playing then
                victim.controls.use=victim.ATTACK_TYPE.NoAttack
            end
            if not ownRunningEligible then return end
            if not target or not sameSpace(victim,target) or not Actor.isOnGround(victim) or Actor.isSwimming(victim) then
                movement={seconds=0};return
            end
            if playing and animation.getActiveGroup(victim,animation.BONE_GROUP.LowerBody)~='runforward' then
                -- Do not bank animation root motion for the following attack.
                movement.position=nil;movement.seconds=0
                return
            end
            if target~=movement.target then movement={seconds=0,target=target} end
        end
        local old=movement.position
        local elapsed=movement.time and t-movement.time or 0
        if old and elapsed>0 and elapsed<=running.maxSampleGap then
            local dx,dy=position.x-old.x,position.y-old.y
            local distance=math.sqrt(dx*dx+dy*dy)
            local forward=victim.rotation*require('openmw.util').vector3(0,1,0)
            local length=math.sqrt(forward.x*forward.x+forward.y*forward.y)
            local alignment=distance>0 and length>0 and (dx*forward.x+dy*forward.y)/(distance*length) or 0
            local speed=distance/elapsed
            if ownPower and distance>0 then
                local toward=movement.target.position-position
                local length=math.sqrt(toward.x*toward.x+toward.y*toward.y)
                local towardCos=length>0 and (dx*toward.x+dy*toward.y)/(distance*length) or 0
                alignment=math.min(alignment,towardCos)
                if not victim.controls.run or speed>cfg.naturalPower.maximumRunSpeed
                    or speed>=running.minimumSpeed and alignment<running.forwardCos then
                    movement.qualifiedAt=nil;alignment=0
                end
            end
            if speed>=running.minimumSpeed and alignment>=running.forwardCos then
                movement.seconds=movement.seconds+elapsed
                if movement.seconds>=running.minimumSeconds then movement.qualifiedAt=t end
            else movement.seconds=0 end
        else movement.seconds=0;movement.qualifiedAt=nil end
        movement.position={x=position.x,y=position.y,z=position.z};movement.time=t
    end
    function runtime.request(attack,rawForce)
        if not alive(victim) or not alive(attack.attacker) or not boar(attack.attacker)
            or blocked(attack) or not sameSpace(victim,attack.attacker) then return end
        requestSerial=requestSerial+1
        local id=tostring(victim.id)..':'..requestSerial
        pending[id]={attacker=attack.attacker,time=now(),rawForce=rawForce}
        pendingOrder[#pendingOrder+1]=id;trim(pending,pendingOrder)
        attack.attacker:sendEvent('RequiemAnimalAttackQuery',{
            victim=victim.object or victim,requestId=id,time=now(),group=groupFor(attack)})
    end
    function runtime.query(data)
        if type(data)~='table' or ownPower or not ownRunningEligible or not alive(victim) or not ownWitness
            or not ownWitness.running or not alive(data.victim) or not sameSpace(victim,data.victim)
            or data.victim~=ownWitness.victim
            or type(data.requestId)~='string' or not finite(data.time)
            or data.time>now() or now()-data.time>ttl()
            or data.time<ownWitness.time or data.time-ownWitness.time>ttl()
            or data.group~=ownWitness.group then return end
        data.victim:sendEvent('RequiemAnimalAttackReply',{attacker=victim.object or victim,
            victim=data.victim,
            requestId=data.requestId,time=ownWitness.time,serial=ownWitness.serial,
            group=ownWitness.group,running=true})
    end
    function runtime.reply(data)
        if type(data)~='table' or not boar(data.attacker) or not validWitness(data) then return end
        local ticket=pending[data.requestId]
        if not ticket or ticket.attacker~=data.attacker or now()-ticket.time>ttl()then return end
        pending[data.requestId]=nil
        local key=tostring(data.attacker.id)
        local earlier=observed[key]
        if earlier and (earlier.serial>data.serial
            or earlier.serial==data.serial and (earlier.used or earlier.running~=true)) then return end
        if not earlier then observedOrder[#observedOrder+1]=key end
        observed[key]={attacker=data.attacker,victim=data.victim,time=data.time,
            group=data.group,serial=data.serial,running=true,used=true}
        trim(observed,observedOrder)
        if alive(victim)then applyRunningKnockdown(data.attacker,ticket.rawForce)end
    end
    function runtime.reset()
        movement={seconds=0};ownWitness=nil;pendingStart=nil;swingGroup=nil
        cadencePhase=nil
        swingPower=nil;swingTarget=nil;recoveryNotified=false
        observed,observedOrder,pending,pendingOrder={},{},{},{}
    end
    function runtime.save()
        trim(observed,observedOrder);trim(pending,pendingOrder)
        return{serial=serial,requestSerial=requestSerial,ownWitness=ownWitness,
            swingRemaining=timedAttacks and math.max(0,nextSwingAt-now()) or nil,swingGroup=swingGroup,pendingStart=pendingStart,
            swingPower=swingPower,swingTarget=swingTarget,recoveryNotified=recoveryNotified,
            cadencePhase=cadencePhase,
            observed=observed,observedOrder=observedOrder,pending=pending,pendingOrder=pendingOrder}
    end
    function runtime.load(data)
        runtime.reset()
        if timedAttacks then nextSwingAt=now()+math.max(0,finite(data and data.swingRemaining) or 0) end
        serial=math.max(0,finite(data and data.serial) or 0)
        requestSerial=math.max(0,finite(data and data.requestSerial) or 0)
        if type(data)=='table'then
            if timedAttacks then swingGroup=data.swingGroup end
            if ownCadence and type(data.cadencePhase)=='table' then cadencePhase=data.cadencePhase end
            swingPower=data.swingPower;swingTarget=data.swingTarget;recoveryNotified=data.recoveryNotified==true
            ownWitness=type(data.ownWitness)=='table' and data.ownWitness or nil
            if ownPower and type(data.pendingStart)=='table' then pendingStart=data.pendingStart end
            for _,key in ipairs(data.observedOrder or {})do
                local row=(data.observed or {})[key]
                if type(key)=='string' and type(row)=='table' and finite(row.time)then
                    observed[key]=row;observedOrder[#observedOrder+1]=key
                end
            end
            for _,key in ipairs(data.pendingOrder or {})do
                local row=(data.pending or {})[key]
                if type(key)=='string' and type(row)=='table' and finite(row.time)
                    and (finite(row.rawForce) or 0)>0 then
                    pending[key]=row;pendingOrder[#pendingOrder+1]=key
                end
            end
            trim(observed,observedOrder);trim(pending,pendingOrder)
        end
    end
    return runtime
end
return M
