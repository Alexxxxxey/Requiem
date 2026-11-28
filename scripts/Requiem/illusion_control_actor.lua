---@omw-context player npc creature
-- Temporary mental control owns one native source and a reversible Sleep KO lease.
-- It never restores an old AI or dynamic-stat snapshot.
local core=require('openmw.core')
local self=require('openmw.self')
local types=require('openmw.types')
local nearby=require('openmw.nearby')
local util=require('openmw.util')
local I=require('openmw.interfaces')
local balance=require('scripts.Requiem.balance_config')
local rules=require('scripts.Requiem.illusion_control_rules')
local crime=require('scripts.Requiem.illusion_crime_actor')
local defenses=require('scripts.Requiem.elemental_hit_resolver')
local delivery=require('scripts.Requiem.elemental_hit_delivery')
local debug=require('scripts.Requiem.debug_log')
local Actor=types.Actor
local cfg=balance.illusion
local state,courage,nightmare,charm,silence,sound,blind
local soundLoopStopPending=false
local stopNightmare
local nightmareDispatch
local nightmareHealthBase,nightmareHealthDamage,nightmareHealthFrames=nil,0,0
local seen,seenOrder,wardPending={},{},{}
local cleanup={}

local function finite(v) return type(v)=='number' and v==v and v>-math.huge and v<math.huge end
local function number(v,d) v=tonumber(v);return finite(v) and v or (d or 0) end
local function valid(actor)
    local ref=actor and (actor.object or actor)
    if not ref or type(ref.isValid)~='function' then return false end
    local ok,value=pcall(ref.isValid,ref);return ok and value==true
end
local function grace() return math.max(0,number(cfg.controlSourceGraceSeconds or cfg.sourceGraceSeconds)) end
local function log(message) if debug.enabled() then debug.print('[Requiem:IllusionControl] '..message) end end
local sleepKnockout=require('scripts.Requiem.illusion_sleep_pose').new(log)
local pendingSleepKnockout
local nightRest
local function observer(active)
    local api=I.RequiemStealthObserver
    if api and type(api.setControlSuppressed)=='function' then api.setControlSuppressed(active) end
end
local function reply(data,result,reason,detail)
    local def=data and rules.definition(data.spellId)
    if rules.isCrimeControl(def) then
        log('RESULT | source='..tostring(data.sourceId)..' | spell='..data.spellId
            ..' | victim='..tostring(self.recordId)..' | result='..result
            ..' | reason='..tostring(reason or '-')..(detail and (' | '..detail) or ''))
    end
    if data and data.token~=nil and valid(data.attacker) then
        data.attacker:sendEvent('RequiemTargetedSpellResult',
            {token=data.token,spellId=data.spellId,result=result,reason=reason})
    end
end
local function remember(sourceId)
    seen[sourceId]=true;seenOrder[#seenOrder+1]=sourceId
    local limit=math.max(1,math.floor(number(cfg.controlRecentSourceLimit,128)))
    if #seenOrder>limit then seen[table.remove(seenOrder,1)]=nil end
end
local function payloadIdFor(def)
    if def.playerPayloadId and types.Player.objectIsInstance(self) then return def.playerPayloadId end
    return types.NPC.objectIsInstance(self) and def.humanoidPayloadId or def.creaturePayloadId
end
local function entries()
    local result={}
    for _,entry in pairs(Actor.activeSpells(self)) do
        if (type(entry)=='table' or type(entry)=='userdata') and entry.activeSpellId then
            result[#result+1]=entry
        end
    end
    return result
end
local function ownedSource(owner)
    for _,entry in ipairs(entries()) do
        if owner.activeSpellId then
            if entry.activeSpellId==owner.activeSpellId and entry.id==owner.payloadId then return entry end
        elseif entry.id==owner.payloadId and entry.caster==(owner.nativeCaster or owner.attacker)
            and not owner.previousIds[entry.activeSpellId] then
            owner.activeSpellId=entry.activeSpellId
            return entry
        end
    end
end
local function nativeRemaining(entry)
    local remaining=0
    for _,effect in pairs(entry.effects or {}) do remaining=math.max(remaining,number(effect.durationLeft)) end
    return remaining
end
local function emitXp(owner)
    if not owner.reflected and not owner.fromScroll and not owner.fromStaff and not owner.fromWeapon
        and owner.elapsed>0 and valid(owner.attacker)
        and types.Player.objectIsInstance(owner.attacker) then
        pcall(owner.attacker.sendEvent,owner.attacker,'RequiemIllusionEffectTimeXp',
            {sourceId=owner.sourceId,spellId=owner.spellId,target=self.object,totalSeconds=owner.elapsed})
    end
end
local function additiveEffectId(owner)
    if owner.kind=='charm' then return 'charm' end
    if owner.kind=='blind' then return cfg.blindPenalty.effectId end
end
local function removeOwned(owner)
    -- Additive native effects never overwrite foreign contributions.
    -- Retain this exact debt until the public modifier has accepted removal.
    local effectId=additiveEffectId(owner)
    if effectId and number(owner.appliedMagnitude)>0 then
        Actor.activeEffects(self):modify(-owner.appliedMagnitude,effectId)
        owner.appliedMagnitude=0
    end
    if owner.nativeQueued~=true then return false end
    local source=ownedSource(owner)
    if source then Actor.activeSpells(self):remove(source.activeSpellId) end
    return source~=nil
end
local function retire(owner,reason)
    emitXp(owner)
    -- A native add may still be queued. Keep its identity until that source
    -- appears, then remove the exact instance rather than all matching effects.
    local ok,found=pcall(removeOwned,owner)
    if (owner.nativeQueued and (not ok or not found))
        or (additiveEffectId(owner) and number(owner.appliedMagnitude)>0) then
        owner.cleanupGrace=grace()
        cleanup[#cleanup+1]=owner
    end
    log('STOP | spell='..owner.spellId..' | reason='..tostring(reason))
end
local function stop(reason,preserveSleepKnockout)
    local owner=state
    if not owner then return end
    -- Nightmare belongs to this exact Sleep source, never to a replacement.
    if stopNightmare then stopNightmare('sleep-'..tostring(reason)) end
    state=nil
    pendingSleepKnockout=nil
    if owner.kind=='sleep' and not preserveSleepKnockout then sleepKnockout.finish(owner.sourceId,reason) end
    pcall(observer,false)
    retire(owner,reason)
end
local function stopCourage(reason)
    local owner=courage
    if not owner then return end
    courage=nil
    retire(owner,reason)
end
stopNightmare=function(reason)
    local owner=nightmare
    if not owner then return end
    nightmare=nil
    retire(owner,reason)
end
local function stopCharm(reason)
    local owner=charm
    if not owner then return end
    charm=nil
    retire(owner,reason)
end
local function stopBlind(reason)
    local owner=blind
    if not owner then return end
    blind=nil
    retire(owner,reason)
end
local function stopSilence(reason)
    local owner=silence
    if not owner then return end
    silence=nil
    retire(owner,reason)
end
local function stopSoundLoop()
    -- The alias is private to this actor's Sound slot. Never stop the native
    -- ID, which may belong to another spell, item or mod.
    local api=core.sound
    if not api or type(api.stopSound3d)~='function' then return end
    local ok,err=pcall(api.stopSound3d,cfg.soundLoop.soundId,self)
    soundLoopStopPending=not ok
    if not ok then log('SOUND_LOOP_STOP_FAILED | '..tostring(err)) end
end
local function stopSound(reason)
    local owner=sound
    if not owner then return end
    sound=nil
    stopSoundLoop()
    retire(owner,reason)
end
local function getSoundPenalty()
    if not sound or not sound.sourceConfirmed or sound.remaining<=0 or cfg.enabled==false then return 0 end
    local source=ownedSource(sound)
    return source and nativeRemaining(source)>0 and sound.power or 0
end
local function getBlindPenalty()
    if not blind or not blind.sourceConfirmed or blind.remaining<=0
        or blind.appliedMagnitude<=0 or cfg.enabled==false then return 0 end
    local source=ownedSource(blind)
    return source and nativeRemaining(source)>0 and blind.appliedMagnitude or 0
end
local function maintainSoundLoop()
    if soundLoopStopPending then stopSoundLoop() end
    if soundLoopStopPending then error('Sound loop cleanup unavailable') end
    local loop=cfg.soundLoop
    local api=assert(core.sound,'Sound API unavailable')
    if not api.isSoundPlaying(loop.soundId,self) then
        -- Retirement stops the exact alias even if the audio action was
        -- queued before a later API error.
        api.playSound3d(loop.soundId,self,{loop=true,volume=loop.volume,pitch=loop.pitch})
    end
end
local function hasOwnedSilence()
    if not silence or not silence.sourceConfirmed or silence.remaining<=0 or cfg.enabled==false then return false end
    local source=ownedSource(silence)
    return source~=nil and nativeRemaining(source)>0
end
local function isCharmed()
    if not charm or not charm.sourceConfirmed or charm.remaining<=0
        or number(charm.appliedMagnitude)<=0 or cfg.enabled==false then return false end
    local source=ownedSource(charm)
    return source~=nil and nativeRemaining(source)>0
end
local function health() return number(Actor.stats.dynamic.health(self).current) end
local function isControlled()
    if not state or state.remaining<=0 or cfg.enabled==false then return false end
    if not state.sourceConfirmed then return state.sourceGrace>0 end
    local source=ownedSource(state)
    return source~=nil and nativeRemaining(source)>0
end
local function isEncouraged()
    if not courage or not courage.sourceConfirmed or courage.remaining<=0 or cfg.enabled==false then return false end
    local source=ownedSource(courage)
    return source~=nil and nativeRemaining(source)>0
end
local function getKind()
    local def=state and rules.definition(state.spellId)
    return def and def.kind or nil
end
local function isCalmed() return getKind()=='calm' and isControlled() end
local function isFeared() return getKind()=='fear' and isControlled() end
local function isFrenzied() return getKind()=='frenzy' and isControlled() end
local function isBedSleeping() return nightRest~=nil and nightRest.source()~=nil end
local function isSleeping() return isBedSleeping() or (getKind()=='sleep' and isControlled()) end
local function confirmedSleepSource()
    if not state and nightRest then return nightRest.source() end
    if not state or getKind()~='sleep' or state.sourceConfirmed~=true
        or state.remaining<=0 or cfg.enabled==false or not sleepKnockout.isActive(state.sourceId) then return end
    local source=ownedSource(state)
    if source and nativeRemaining(source)>0 then return state.sourceId,state.remaining end
end
local function isNightmared()
    if not nightmare or nightmare.sourceConfirmed~=true or nightmare.remaining<=0
        or confirmedSleepSource()~=nightmare.sleepSourceId then return false end
    local source=ownedSource(nightmare)
    return source~=nil and nativeRemaining(source)>0
end
local function holdCombat()
    local ai=I.AI
    if not ai or type(ai.getTargets)~='function' or type(ai.removePackages)~='function' then return end
    local targets=ai.getTargets('Combat')
    if targets and next(targets) then ai.removePackages('Combat') end
end
local function frenzyTarget()
    local behavior=cfg.frenzyBehavior or {}
    local radius=math.max(0,number(behavior.targetRadius))
    local eye=types.NPC.objectIsInstance(self)
        and number(behavior.npcEyeHeight) or number(behavior.creatureEyeHeight)
    local from=self.position+util.vector3(0,0,eye)
    local aimHeight=number(behavior.targetAimHeight)
    local mask=nearby.COLLISION_TYPE.World+nearby.COLLISION_TYPE.Door+nearby.COLLISION_TYPE.HeightMap
    local chosen,nearest
    for _,target in ipairs(nearby.actors) do
        -- A stale local reference or unsupported perception query cannot grant
        -- a target. Candidates are actors, not just hostile NPCs: Frenzy is
        -- indiscriminate and may choose the player, caster or a follower.
        local ok,distance=pcall(function()
            if target==self.object or target==self or not valid(target) or target.enabled==false
                or not Actor.objectIsInstance(target) or Actor.isDead(target) or not Actor.canMove(target)
                or not Actor.isInActorsProcessingRange(target)
                or not self.cell or not target.cell or not self.cell:isInSameSpace(target) then return end
            local value=(target.position-self.position):length()
            if not finite(value) or value<0 or value>radius or (nearest and value>=nearest) then return end
            local effects=Actor.activeEffects(target)
            local invisible=effects:getEffect('invisibility')
            local chameleon=effects:getEffect('chameleon')
            if (invisible and (not finite(invisible.magnitude) or invisible.magnitude>0))
                or (chameleon and (not finite(chameleon.magnitude) or chameleon.magnitude>=100)) then return end
            local ray=nearby.castRay(from,target.position+util.vector3(0,0,aimHeight),
                {ignore=self,collisionType=mask})
            if ray and ray.hit==false then return value end
        end)
        if ok and distance then chosen,nearest=target,distance end
    end
    return chosen
end
local function maintainBehavior()
    if not state then return end
    if types.Player.objectIsInstance(self) then return end
    if getKind()=='calm' then holdCombat();return end
    if getKind()=='frenzy' then
        if not state.sourceConfirmed or state.frenzyCombatInitialized then return end
        local ai=I.AI
        local targets=ai.getTargets('Combat')
        if not targets or not next(targets) then
            local target=frenzyTarget()
            if target then ai.startPackage({type='Combat',target=target,cancelOther=false}) end
        end
        -- Exactly one attempt for this source, including an empty visible set.
        -- The native AI may add/select other enemies. Combat has no public
        -- ownership ID, so expiry never deletes packages or restores routines.
        state.frenzyCombatInitialized=true
        return
    end
    if getKind()~='fear' or not state.sourceConfirmed or state.fearCombatInitialized then return end
    -- Native Flee runs inside Combat. Preserve any existing enemy and routines.
    -- A neutral recipient gets one hostile Combat context after Demoralize is
    -- confirmed. This Combat context may survive expiry until native AI ends it;
    -- witnessed crime is handled separately, once per source. Packages have no ownership ID,
    -- so we never try to delete another system's same-target Combat on cleanup.
    local ai=I.AI
    local targets=ai.getTargets('Combat')
    if not targets or not next(targets) then
        ai.startPackage({type='Combat',target=state.attacker,cancelOther=false})
    end
    state.fearCombatInitialized=true
end
local function breaksOnDamage()
    local def=state and rules.definition(state.spellId)
    return def and def.breakOnDamage==true
end
local function onHostileHit(attack)
    if type(attack)~='table' or attack.successful~=true
        or not valid(attack.attacker) or not Actor.objectIsInstance(attack.attacker)
        or (attack.attacker.object or attack.attacker)==self.object then return false end
    local stoppedCharm=charm~=nil
    if stoppedCharm then stopCharm('hostile-hit') end
    if nightmareDispatch and nightmareDispatch.attack==attack
        and nightmareDispatch.owner==nightmare
        and confirmedSleepSource()==nightmareDispatch.sleepSourceId then return stoppedCharm end
    -- Called only after the hit pipeline has accepted the contact. Zero damage
    -- still wakes Sleep and ends Charm. Only our exact Nightmare table is exempt
    -- from waking Sleep; arbitrary source names never grant that exemption.
    local woke = nightRest and nightRest.wake('hostile-hit')
    if getKind()~='sleep' then
        if woke then stopNightmare('bed-wake') end
        return woke or stoppedCharm
    end
    stop('hostile-hit');return true
end
local function onResolvedDamage(attack)
    local stoppedCharm=false
    local pending=nightmareDispatch
    if pending and pending.attack==attack and pending.owner==nightmare
        and confirmedSleepSource()==pending.sleepSourceId and attack.successful==true then
        -- Combat calls this synchronously after cancellation/armor/difficulty.
        -- Capture the final accepted request, not nominal DPS or an event flag.
        pending.accepted=math.max(0,number(attack.damage and attack.damage.health))
        -- Nonlethal Nightmare deliberately has no native aggression caster.
        -- Its authenticated damage may preserve Sleep, but still ends Charm.
        if pending.accepted>0 and charm then stopCharm('nightmare-hit');stoppedCharm=true end
    end
    if charm or nightRest or getKind()=='sleep' then
        stoppedCharm=onHostileHit(attack) or stoppedCharm
        if getKind()=='sleep' or not state then return stoppedCharm end
    end
    if not state or not breaksOnDamage() or not attack or attack.successful~=true then return stoppedCharm end
    local threshold=math.max(0,number(cfg.damageBreakThreshold,.001))
    for _,kind in ipairs({'health','fatigue','magicka'}) do
        if number(attack.damage and attack.damage[kind])>=threshold
            and number(attack.damage and attack.damage[kind])>0 then
            stop('damage-'..kind);return true
        end
    end
    return stoppedCharm
end
local function magnitude(id)
    local effect=Actor.activeEffects(self):getEffect(id)
    return effect and number(effect.magnitude) or 0
end
local function outsideCombat(def)
    if def.onlyOutOfCombat~=true then return true end
    if types.Player.objectIsInstance(self) then
        local threat=I.RequiemThreat
        if not threat then return false,'behavior-unavailable' end
        return not (threat.isInCombat() or threat.isEngineCombat()),'target-in-combat'
    end
    local ai=I.AI
    local ok,targets=false,nil
    if ai and type(ai.getTargets)=='function' then ok,targets=pcall(ai.getTargets,'Combat') end
    if not ok or type(targets)~='table' then return false,'behavior-unavailable' end
    if next(targets) then return false,'target-in-combat' end
    return true
end
local function addNative(owner)
    owner.previousIds={}
    for _,entry in ipairs(entries()) do owner.previousIds[entry.activeSpellId]=true end
    owner.deferredAdd=false
    -- Set before the call: an API failure can happen after enqueueing its add.
    owner.nativeQueued=true
    -- Sleep uses an inert private lifetime marker. Its native caster remains
    -- self; the original attacker still owns the sole XP/crime transaction.
    Actor.activeSpells(self):add({id=owner.payloadId,effects={0},caster=owner.nativeCaster or owner.attacker,
        stackable=false,ignoreResistances=true,ignoreSpellAbsorption=true,ignoreReflect=true})
end
local function applyCharm(data,def,power)
    if charm and charm.sourceConfirmed and not isCharmed() then stopCharm('source-ended') end
    if charm and charm.power>power then reply(data,'SPENT','stronger-active');return end
    local payloadId=def.humanoidPayloadId
    local duration=math.min(rules.maxDuration(def),number(data.durationSeconds,def.durationSeconds))
    if duration<=0 or not core.magic.spells.records[payloadId] then reply(data,'ERROR','payload-unavailable');return end
    if charm then stopCharm('refresh') end
    local owner={spellId=data.spellId,kind='charm',payloadId=payloadId,sourceId=data.sourceId,
        attacker=data.attacker,fromScroll=data.fromScroll==true,fromStaff=data.fromStaff==true,nativeCaster=self.object,power=power,appliedMagnitude=0,
        remaining=duration,elapsed=0,reflected=data.reflected==true,previousIds={},nativeQueued=false,
        sourceGrace=grace(),sourceConfirmed=false}
    charm=owner
    local ok,err=pcall(function()
        if #cleanup>0 then owner.deferredAdd=true else addNative(owner) end
    end)
    if not ok then stopCharm('apply-failed');reply(data,'ERROR','apply-failed');log('APPLY_FAILED | '..tostring(err));return end
    reply(data,'APPLIED')
    log('START | spell='..data.spellId..' | source='..data.sourceId..' | bonus='..tostring(power))
end
local function updateCharm(dt)
    local owner=charm
    if not owner then return end
    local def=rules.definition(owner.spellId)
    if cfg.enabled==false or not def or Actor.isDead(self) or not valid(owner.attacker) then
        stopCharm('disabled-dead-or-caster-ended');return
    end
    -- Combat is checked across Ward, deferred add, first confirmation and every
    -- active frame. A social bonus never suppresses or cancels native AI.
    local allowed,reason=outsideCombat(def)
    if not allowed then stopCharm(reason);return end
    if owner.deferredAdd then
        if #cleanup>0 then
            owner.sourceGrace=math.max(0,owner.sourceGrace-dt)
            if owner.sourceGrace<=0 then stopCharm('cleanup-unavailable') end
            return
        end
        local ok,err=pcall(addNative,owner)
        if not ok then stopCharm('deferred-apply-failed');log('APPLY_FAILED | '..tostring(err));return end
        owner.sourceGrace=grace();return
    end
    local source=ownedSource(owner)
    if not source then
        if owner.sourceConfirmed then
            if owner.remaining<=dt+1e-7 then owner.elapsed=owner.elapsed+math.min(dt,owner.remaining) end
            stopCharm('dispel-or-expiry');return
        end
        owner.sourceGrace=math.max(0,owner.sourceGrace-dt)
        if owner.sourceGrace<=0 then stopCharm('source-unavailable') end
        return
    end
    if nativeRemaining(source)<=0 then
        if owner.sourceConfirmed and owner.remaining<=dt+1e-7 then
            owner.elapsed=owner.elapsed+math.min(dt,owner.remaining)
        end
        stopCharm('expiry');return
    end
    if not owner.sourceConfirmed then
        -- The once-resolved integer bonus also owns priority and cleanup.
        local amount=owner.power
        if amount<=0 then stopCharm('resisted');return end
        local ok,err=pcall(function()
            Actor.activeEffects(self):modify(amount,'charm')
            owner.appliedMagnitude=amount
        end)
        if not ok then stopCharm('modifier-unavailable');log('CHARM_FAILED | '..tostring(err));return end
        owner.sourceConfirmed=true;owner.sourceGrace=0
    end
    local paidTime=math.min(dt,owner.remaining)
    owner.elapsed=owner.elapsed+paidTime
    owner.remaining=math.min(math.max(0,owner.remaining-paidTime),nativeRemaining(source))
    emitXp(owner)
    if owner.remaining<=0 then stopCharm('expiry') end
end
-- Silence has its own timed slot. Its native binary payload supplies the
-- engine status; duration was already scaled/resisted once before this call.
local function applySilence(data,def,duration)
    if silence and silence.sourceConfirmed and not hasOwnedSilence() then stopSilence('source-ended') end
    if silence and silence.durationSeconds>duration then reply(data,'SPENT','stronger-active');return end
    local payloadId=payloadIdFor(def)
    if not core.magic.spells.records[payloadId] then reply(data,'ERROR','payload-unavailable');return end
    if silence then stopSilence('refresh') end
    local owner={spellId=data.spellId,kind='silence',payloadId=payloadId,sourceId=data.sourceId,
        attacker=data.attacker,fromScroll=data.fromScroll==true,fromStaff=data.fromStaff==true,nativeCaster=self.object,power=number(def.basePower),durationSeconds=duration,
        remaining=duration,elapsed=0,reflected=data.reflected==true,
        crimeEligible=data.crimeEligible==true,crimeSubmitted=false,previousIds={},nativeQueued=false,
        sourceGrace=grace(),sourceConfirmed=false}
    silence=owner
    local ok,err=pcall(function()
        if #cleanup>0 then owner.deferredAdd=true else addNative(owner) end
    end)
    if not ok then stopSilence('apply-failed');reply(data,'ERROR','apply-failed');log('APPLY_FAILED | '..tostring(err));return end
    reply(data,'APPLIED')
    log('START | spell='..data.spellId..' | source='..data.sourceId..' | duration='..tostring(duration))
end
local function updateSilence(dt)
    local owner=silence
    if not owner then return end
    local def=rules.definition(owner.spellId)
    if cfg.enabled==false or not def or Actor.isDead(self) then stopSilence('disabled-or-dead');return end
    if owner.deferredAdd then
        if #cleanup>0 then
            owner.sourceGrace=math.max(0,owner.sourceGrace-dt)
            if owner.sourceGrace<=0 then stopSilence('cleanup-unavailable') end
            return
        end
        local ok,err=pcall(addNative,owner)
        if not ok then stopSilence('deferred-apply-failed');log('APPLY_FAILED | '..tostring(err));return end
        owner.sourceGrace=grace();return
    end
    local source=ownedSource(owner)
    if not source or nativeRemaining(source)<=0 then
        if owner.sourceConfirmed then
            if owner.remaining<=dt+1e-7 then owner.elapsed=owner.elapsed+math.min(dt,owner.remaining) end
            stopSilence(source and 'expiry' or 'dispel-or-expiry');return
        end
        owner.sourceGrace=math.max(0,owner.sourceGrace-dt)
        if owner.sourceGrace<=0 then stopSilence('source-unavailable') end
        return
    end
    owner.sourceConfirmed=true;owner.sourceGrace=0
    -- NPC native and managed casting share the same Silence aggregate. Do not
    -- suppress perception, attacks, routines or independent timed/self buffs.
    local casting=I.RequiemNpcCasting
    if casting and type(casting.cancelCast)=='function' then casting.cancelCast('silenced') end
    if not owner.crimeSubmitted then
        owner.crimeSubmitted=true
        if not owner.reflected then crime.confirm(owner) end
    end
    local paidTime=math.min(dt,owner.remaining)
    owner.elapsed=owner.elapsed+paidTime
    owner.remaining=math.min(math.max(0,owner.remaining-paidTime),nativeRemaining(source))
    emitXp(owner)
    if owner.remaining<=0 then stopSilence('expiry') end
end
-- Sound owns an inert lifetime marker and one frozen penalty. The common
-- casting controllers read it only when a new preparation begins; no native
-- Sound magnitude is added, so it cannot introduce spell failure RNG.
local function applySound(data,def,power)
    if sound and sound.sourceConfirmed and getSoundPenalty()<=0 then stopSound('source-ended') end
    if sound and sound.power>power then reply(data,'SPENT','stronger-active');return end
    local payloadId=payloadIdFor(def)
    local duration=math.min(rules.maxDuration(def),number(data.durationSeconds,def.durationSeconds))
    if duration<=0 or not core.magic.spells.records[payloadId] then reply(data,'ERROR','payload-unavailable');return end
    if sound then stopSound('refresh') end
    local owner={spellId=data.spellId,kind='sound',payloadId=payloadId,sourceId=data.sourceId,
        attacker=data.attacker,fromScroll=data.fromScroll==true,fromStaff=data.fromStaff==true,nativeCaster=self.object,power=power,
        remaining=duration,elapsed=0,reflected=data.reflected==true,
        crimeEligible=data.crimeEligible==true,crimeSubmitted=false,previousIds={},nativeQueued=false,
        sourceGrace=grace(),sourceConfirmed=false}
    sound=owner
    local ok,err=pcall(function()
        if #cleanup>0 then owner.deferredAdd=true else addNative(owner) end
    end)
    if not ok then stopSound('apply-failed');reply(data,'ERROR','apply-failed');log('APPLY_FAILED | '..tostring(err));return end
    reply(data,'APPLIED')
    log('START | spell='..data.spellId..' | source='..data.sourceId..' | penalty='..tostring(power))
end
local function updateSound(dt)
    local owner=sound
    if not owner then return end
    local def=rules.definition(owner.spellId)
    if cfg.enabled==false or not def or Actor.isDead(self) then stopSound('disabled-or-dead');return end
    if owner.deferredAdd then
        if #cleanup>0 then
            owner.sourceGrace=math.max(0,owner.sourceGrace-dt)
            if owner.sourceGrace<=0 then stopSound('cleanup-unavailable') end
            return
        end
        local ok,err=pcall(addNative,owner)
        if not ok then stopSound('deferred-apply-failed');log('APPLY_FAILED | '..tostring(err));return end
        owner.sourceGrace=grace();return
    end
    local source=ownedSource(owner)
    if not source or nativeRemaining(source)<=0 then
        if owner.sourceConfirmed then
            if owner.remaining<=dt+1e-7 then owner.elapsed=owner.elapsed+math.min(dt,owner.remaining) end
            stopSound(source and 'expiry' or 'dispel-or-expiry');return
        end
        owner.sourceGrace=math.max(0,owner.sourceGrace-dt)
        if owner.sourceGrace<=0 then stopSound('source-unavailable') end
        return
    end
    maintainSoundLoop()
    owner.sourceConfirmed=true;owner.sourceGrace=0
    if not owner.crimeSubmitted then
        owner.crimeSubmitted=true
        if not owner.reflected then crime.confirm(owner) end
    end
    local paidTime=math.min(dt,owner.remaining)
    owner.elapsed=owner.elapsed+paidTime
    owner.remaining=math.min(math.max(0,owner.remaining-paidTime),nativeRemaining(source))
    emitXp(owner)
    if owner.remaining<=0 then stopSound('expiry') end
end
-- Blind's inert marker owns time; its separate additive custom magnitude is
-- consumed by the existing weapon Avoidance and visual-perception systems.
-- Never add the native Blind effect, which would introduce another hit rule.
local function applyBlind(data,def,power)
    if blind and blind.sourceConfirmed and getBlindPenalty()<=0 then stopBlind('source-ended') end
    if blind and blind.power>power then reply(data,'SPENT','stronger-active');return end
    local payloadId=payloadIdFor(def)
    local duration=math.min(rules.maxDuration(def),number(data.durationSeconds,def.durationSeconds))
    if duration<=0 or not core.magic.spells.records[payloadId] then reply(data,'ERROR','payload-unavailable');return end
    if blind then stopBlind('refresh') end
    local owner={spellId=data.spellId,kind='blind',payloadId=payloadId,sourceId=data.sourceId,
        attacker=data.attacker,fromScroll=data.fromScroll==true,fromStaff=data.fromStaff==true,nativeCaster=self.object,power=power,appliedMagnitude=0,
        remaining=duration,elapsed=0,reflected=data.reflected==true,
        crimeEligible=data.crimeEligible==true,crimeSubmitted=false,previousIds={},nativeQueued=false,
        sourceGrace=grace(),sourceConfirmed=false}
    blind=owner
    local ok,err=pcall(function()
        if #cleanup>0 then owner.deferredAdd=true else addNative(owner) end
    end)
    if not ok then stopBlind('apply-failed');reply(data,'ERROR','apply-failed');log('APPLY_FAILED | '..tostring(err));return end
    reply(data,'APPLIED')
    log('START | spell='..data.spellId..' | source='..data.sourceId..' | penalty='..tostring(power))
end
local function updateBlind(dt)
    local owner=blind
    if not owner then return end
    local def=rules.definition(owner.spellId)
    if cfg.enabled==false or not def or Actor.isDead(self) then stopBlind('disabled-or-dead');return end
    if owner.deferredAdd then
        if #cleanup>0 then
            owner.sourceGrace=math.max(0,owner.sourceGrace-dt)
            if owner.sourceGrace<=0 then stopBlind('cleanup-unavailable') end
            return
        end
        local ok,err=pcall(addNative,owner)
        if not ok then stopBlind('deferred-apply-failed');log('APPLY_FAILED | '..tostring(err));return end
        owner.sourceGrace=grace();return
    end
    local source=ownedSource(owner)
    if not source or nativeRemaining(source)<=0 then
        if owner.sourceConfirmed then
            if owner.remaining<=dt+1e-7 then owner.elapsed=owner.elapsed+math.min(dt,owner.remaining) end
            stopBlind(source and 'expiry' or 'dispel-or-expiry');return
        end
        owner.sourceGrace=math.max(0,owner.sourceGrace-dt)
        if owner.sourceGrace<=0 then stopBlind('source-unavailable') end
        return
    end
    if not owner.sourceConfirmed then
        Actor.activeEffects(self):modify(owner.power,cfg.blindPenalty.effectId)
        owner.appliedMagnitude=owner.power
        owner.sourceConfirmed=true;owner.sourceGrace=0
    end
    if not owner.crimeSubmitted then
        owner.crimeSubmitted=true
        if not owner.reflected then crime.confirm(owner) end
    end
    local paidTime=math.min(dt,owner.remaining)
    owner.elapsed=owner.elapsed+paidTime
    owner.remaining=math.min(math.max(0,owner.remaining-paidTime),nativeRemaining(source))
    emitXp(owner)
    if owner.remaining<=0 then stopBlind('expiry') end
end
local function applyCourage(data,def)
    -- A chosen recipient receives a beneficial buff. It neither rolls hostile
    -- defenses nor changes faction, Combat, routines or another system's spells.
    remember(data.sourceId)
    local duration=math.min(rules.maxDuration(def),number(data.durationSeconds,def.durationSeconds))
    local payloadId=payloadIdFor(def)
    if duration<=0 or not core.magic.spells.records[payloadId] then reply(data,'ERROR','payload-unavailable');return end
    if courage and not isEncouraged() and courage.sourceConfirmed then stopCourage('source-ended') end
    if courage and number(courage.durationSeconds)>duration then reply(data,'SPENT','stronger-active');return end
    if courage then stopCourage('refresh') end
    local owner={spellId=data.spellId,kind=def.kind,payloadId=payloadId,sourceId=data.sourceId,
        attacker=data.attacker,fromScroll=data.fromScroll==true,fromStaff=data.fromStaff==true,fromWeapon=data.fromWeapon==true,
        weaponFearSourceId=data.fromWeapon==true and data.weaponFearSourceId or nil,
        power=number(def.basePower),durationSeconds=duration,
        remaining=duration,elapsed=0,reflected=false,previousIds={},nativeQueued=false,
        sourceGrace=grace(),sourceConfirmed=false}
    courage=owner
    local ok,err=pcall(function()
        if #cleanup>0 then owner.deferredAdd=true else addNative(owner) end
    end)
    if not ok then
        stopCourage('apply-failed');reply(data,'ERROR','apply-failed')
        log('APPLY_FAILED | '..tostring(err));return
    end
    reply(data,'APPLIED')
    log('START | spell='..data.spellId..' | source='..data.sourceId..' | duration='..tostring(duration))
end
local function updateCourage(dt)
    if not courage then return end
    local def=rules.definition(courage.spellId)
    if cfg.enabled==false or not def or Actor.isDead(self) then stopCourage('disabled-or-dead');return end
    local owner=courage
    if owner.deferredAdd then
        if #cleanup>0 then
            owner.sourceGrace=math.max(0,owner.sourceGrace-dt)
            if owner.sourceGrace<=0 then stopCourage('cleanup-unavailable') end
            return
        end
        -- A paired contact can replace an older shared control while its exact
        -- native source is being retired. Preserve Fear-before-Rally queue
        -- order when this update runs ahead of the shared control update.
        if owner.fromWeapon and state and state.sourceId==owner.weaponFearSourceId
            and state.deferredAdd then return end
        local ok,err=pcall(addNative,owner)
        if not ok then stopCourage('deferred-apply-failed');log('APPLY_FAILED | '..tostring(err));return end
        owner.sourceGrace=grace();return
    end
    local source=ownedSource(owner)
    if not source then
        if owner.sourceConfirmed then
            if owner.remaining<=dt+1e-7 then
                owner.elapsed=owner.elapsed+math.min(dt,owner.remaining);owner.remaining=0
            end
            stopCourage('dispel-or-expiry');return
        end
        owner.sourceGrace=math.max(0,owner.sourceGrace-dt)
        if owner.sourceGrace<=0 then stopCourage('source-unavailable') end
        return
    end
    if nativeRemaining(source)<=0 then
        if owner.remaining<=dt+1e-7 then owner.elapsed=owner.elapsed+math.min(dt,owner.remaining) end
        stopCourage('expiry');return
    end
    owner.sourceConfirmed=true;owner.sourceGrace=0
    -- Only a confirmed Rally can cure our Fear. Never undo Calm or foreign
    -- sources, and preserve the existing Combat context for native AI to end.
    if state and getKind()=='fear' then stop('courage') end
    local paidTime=math.min(dt,owner.remaining)
    owner.elapsed=owner.elapsed+paidTime
    owner.remaining=math.min(math.max(0,owner.remaining-paidTime),nativeRemaining(source))
    emitXp(owner)
    if owner.remaining<=0 then stopCourage('expiry') end
end
local function applyNightmare(data,def,power,sleepSourceId)
    if confirmedSleepSource()~=sleepSourceId then reply(data,'SPENT','not-sleeping');return end
    if nightmare and nightmare.sourceConfirmed and not isNightmared() then stopNightmare('source-ended') end
    if nightmare and nightmare.power>power then reply(data,'SPENT','stronger-active');return end
    local payloadId=payloadIdFor(def)
    local duration=math.min(number(def.durationSeconds),number(data.durationSeconds,def.durationSeconds))
    if duration<=0 or not core.magic.spells.records[payloadId] then reply(data,'ERROR','payload-unavailable');return end
    if nightmare then stopNightmare('refresh') end
    local owner={spellId=data.spellId,kind='nightmare',payloadId=payloadId,sourceId=data.sourceId,
        attacker=data.attacker,fromScroll=data.fromScroll==true,fromStaff=data.fromStaff==true,nativeCaster=self.object,sleepSourceId=sleepSourceId,
        power=power,remaining=duration,accumulator=0,elapsed=0,
        reflected=data.reflected==true,crimeEligible=data.crimeEligible==true,
        crimeSubmitted=false,previousIds={},nativeQueued=false,
        sourceGrace=grace(),sourceConfirmed=false}
    nightmare=owner
    local ok,err=pcall(function()
        if #cleanup>0 then owner.deferredAdd=true else addNative(owner) end
    end)
    if not ok then
        stopNightmare('apply-failed');reply(data,'ERROR','apply-failed')
        log('APPLY_FAILED | '..tostring(err));return
    end
    reply(data,'APPLIED')
    log('START | spell='..data.spellId..' | source='..data.sourceId..' | sleep='..sleepSourceId
        ..' | dps='..tostring(power))
end
local function nightmareTick(owner,seconds)
    if nightmare~=owner or confirmedSleepSource()~=owner.sleepSourceId then return false end
    local current=health()
    if nightmareHealthBase~=current then
        nightmareHealthBase=current;nightmareHealthDamage=0
    end
    local available=math.max(0,current-nightmareHealthDamage)
    if available<=0 then stopNightmare('pending-death');return false end
    local amount=math.min(available,owner.power*seconds)
    if amount<=0 then return false end
    local lethal=amount>=available
    local pending={owner=owner,sleepSourceId=owner.sleepSourceId}
    local ok,err=pcall(delivery.apply,I.Combat,lethal and owner.attacker or nil,
        amount,0,0,self,lethal,nil,function(attack)
            pending.attack=attack;nightmareDispatch=pending
        end,function(attack) pending.dispatched=attack==pending.attack end)
    nightmareDispatch=nil
    local accepted=math.min(available,amount,number(pending.accepted))
    if accepted>0 then
        -- Reserve an accepted request even on a late error: native actions may
        -- already be queued, so a refreshed source must not over-claim Health.
        nightmareHealthDamage=nightmareHealthDamage+accepted;nightmareHealthFrames=2
    end
    if accepted<=0 or pending.dispatched~=true then
        -- A late delivery failure may already have queued native work. Never
        -- replay the tick or invent effect-time XP from an unconfirmed request.
        stopNightmare('damage-unavailable')
        if not ok then log('DAMAGE_FAILED | '..tostring(err)) end
        return false
    end
    owner.elapsed=owner.elapsed+math.min(seconds,accepted/owner.power)
    emitXp(owner)
    if not ok then
        stopNightmare('presentation-failed');log('DAMAGE_FAILED | '..tostring(err));return false
    end
    if accepted>=available then stopNightmare('lethal-dispatched');return false end
    return nightmare==owner
end
local function updateNightmare(dt)
    local owner=nightmare
    if not owner then return end
    local def=rules.definition(owner.spellId)
    local sleepId,sleepRemaining=confirmedSleepSource()
    if not def or def.kind~='nightmare' or sleepId~=owner.sleepSourceId or Actor.isDead(self)
        or not valid(owner.attacker) then stopNightmare('sleep-or-caster-ended');return end
    if owner.deferredAdd then
        if #cleanup>0 then
            owner.sourceGrace=math.max(0,owner.sourceGrace-dt)
            if owner.sourceGrace<=0 then stopNightmare('cleanup-unavailable') end
            return
        end
        local ok,err=pcall(addNative,owner)
        if not ok then stopNightmare('deferred-apply-failed');log('APPLY_FAILED | '..tostring(err));return end
        owner.sourceGrace=grace();return
    end
    local source=ownedSource(owner)
    local deadline=owner.sourceConfirmed and owner.remaining<=dt+1e-7
    if not source then
        if not owner.sourceConfirmed then
            owner.sourceGrace=math.max(0,owner.sourceGrace-dt)
            if owner.sourceGrace<=0 then stopNightmare('source-unavailable') end
            return
        end
        if not deadline then stopNightmare('dispel-or-expiry');return end
    end
    if source and nativeRemaining(source)<=0 and not deadline then stopNightmare('expiry');return end
    owner.sourceConfirmed=true;owner.sourceGrace=0
    if not owner.crimeSubmitted then
        owner.crimeSubmitted=true
        if not owner.reflected then crime.confirm(owner) end
    end
    local interval=number(cfg.nightmareTickIntervalSeconds)
    if interval<=0 then stopNightmare('tick-unavailable');return end
    local elapsed=math.min(dt,owner.remaining,sleepRemaining or math.huge)
    owner.remaining=math.max(0,owner.remaining-elapsed)
    if source then owner.remaining=math.min(owner.remaining,nativeRemaining(source)) end
    owner.accumulator=owner.accumulator+elapsed
    local ending=owner.remaining<=0 or (sleepRemaining and sleepRemaining<=elapsed)
    while nightmare==owner and (owner.accumulator+1e-9>=interval or (ending and owner.accumulator>0)) do
        local seconds=math.min(interval,owner.accumulator)
        owner.accumulator=math.max(0,owner.accumulator-seconds)
        if not nightmareTick(owner,seconds) then return end
    end
    if ending and nightmare==owner then stopNightmare('expiry') end
end
local function advanceNightmare(dt)
    if not nightmare then return end
    local ok,err=pcall(updateNightmare,dt)
    if not ok then
        nightmareDispatch=nil;stopNightmare('update-failed');log('NIGHTMARE_FAILED | '..tostring(err))
    end
end
local function hit(data)
    if type(data)~='table' or type(data.sourceId)~='string' or data.sourceId==''
        or not valid(data.attacker) then return end
    local def=rules.definition(data.spellId)
    if not def or (def.kind~='calm' and def.kind~='fear' and def.kind~='frenzy'
        and def.kind~='sleep' and def.kind~='courage' and def.kind~='nightmare' and def.kind~='charm' and def.kind~='silence' and def.kind~='sound' and def.kind~='blind') then return end
    if seen[data.sourceId] then return end
    local eligible,reason=rules.eligible(self,data.attacker,def)
    if not eligible then remember(data.sourceId);reply(data,'SPENT',reason);return end
    local boundSleepSource
    if def.kind=='nightmare' then
        boundSleepSource=confirmedSleepSource()
        local pending=wardPending[data.sourceId]
        if not boundSleepSource or (data.wardChecked==true
            and (type(pending)~='table' or pending.sleepSourceId~=boundSleepSource)) then
            wardPending[data.sourceId]=nil;remember(data.sourceId)
            reply(data,'SPENT','not-sleeping');return
        end
        local combat=I.Combat
        if not combat or type(combat.onHit)~='function' or not combat.ATTACK_SOURCE_TYPES
            or combat.ATTACK_SOURCE_TYPES.Magic==nil then
            reply(data,'ERROR','damage-unavailable');return
        end
    end
    if not types.Player.objectIsInstance(self) and (def.kind=='fear' or def.kind=='frenzy') and (not I.AI or type(I.AI.getTargets)~='function'
        or type(I.AI.startPackage)~='function') then
        reply(data,'ERROR','behavior-unavailable');return
    end
    if def.kind=='frenzy' and (not nearby.actors or type(nearby.castRay)~='function'
        or not nearby.COLLISION_TYPE or not finite(nearby.COLLISION_TYPE.World)
        or not finite(nearby.COLLISION_TYPE.Door) or not finite(nearby.COLLISION_TYPE.HeightMap)) then
        reply(data,'ERROR','behavior-unavailable');return
    end
    if def.onlyOutOfCombat==true then
        -- Recheck on the returned Ward outcome as well: entering Combat during
        -- asynchronous transport must never permit a late immobilization.
        local allowed,reason=outsideCombat(def)
        if not allowed then
            wardPending[data.sourceId]=nil
            -- SPENT and ERROR both finish this source. A recovered API must
            -- not let a duplicate returned Ward receipt apply after rejection.
            remember(data.sourceId)
            reply(data,reason=='target-in-combat' and 'SPENT' or 'ERROR',reason);return
        end
    end
    -- Freeze innocence before Ward transport or our own Combat seed changes AI.
    -- Hostile-control refreshes retain the original status before either native
    -- modifier or the owned Combat seed makes this peaceful actor hostile.
    if rules.isCrimeControl(def) and data.crimeEligible==nil then
        local reason
        if def.kind~='silence' and def.kind~='sound' and def.kind~='blind' and state and rules.isCrimeControl(rules.definition(state.spellId)) and isControlled() then
            data.crimeEligible=state.crimeEligible;reason='active-hostile-control-origin'
        end
        if data.crimeEligible==nil then data.crimeEligible,reason=crime.eligibleVictim(data.attacker) end
        log('CRIME_ELIGIBILITY | source='..data.sourceId..' | victim='..tostring(self.recordId)
            ..' | eligible='..tostring(data.crimeEligible)..' | reason='..tostring(reason))
    end
    if def.kind=='courage' then applyCourage(data,def);return end
    if def.kind=='fear' and isEncouraged() then
        wardPending[data.sourceId]=nil
        remember(data.sourceId);reply(data,'SPENT','courage-protected');return
    end
    if data.wardChecked~=true then
        -- The same actual-victim handshake serves Player, NPC and Creature.
        -- GLOBAL selects that victim's Ward; unprotected actors receive PASS.
        if wardPending[data.sourceId] then return end
        wardPending[data.sourceId]={sleepSourceId=boundSleepSource,fromScroll=data.fromScroll==true,fromStaff=data.fromStaff==true}
        core.sendGlobalEvent('RequiemIllusionControlWardCheck',{target=self.object,
            attacker=data.attacker,fromScroll=data.fromScroll==true,fromStaff=data.fromStaff==true,spellId=data.spellId,sourceId=data.sourceId,
            power=data.power,durationSeconds=data.durationSeconds,wardPower=data.wardPower,
            token=data.token,reflected=data.reflected,crimeEligible=data.crimeEligible,
            absorptionMagicka=data.absorptionMagicka})
        return
    end
    local pending=wardPending[data.sourceId]
    if type(pending)=='table' then data.fromScroll=pending.fromScroll==true;data.fromStaff=pending.fromStaff==true end
    wardPending[data.sourceId]=nil
    remember(data.sourceId)
    local raw=number(data.power)
    if raw<=0 then reply(data,'SPENT','invalid-power');return end
    -- Ward/Mirror was resolved by its existing owner. Native Reflect is not a
    -- Requiem defense; absorption rolls once and Magic Resistance scales once.
    local resolved=defenses.resolve(raw,0,0,0,0,magnitude('spellabsorption'),math.random,false)
    if resolved.outcome=='absorb' then
        require('scripts.Requiem.spell_absorption').restore(self,data.absorptionMagicka)
        reply(data,'SPENT','absorbed');return
    end
    if def.kind=='silence' then
        local duration=rules.effectivePower(self,number(data.durationSeconds,def.durationSeconds))
        duration=math.min(rules.maxDuration(def),duration)
        if not finite(duration) or duration<=0 then reply(data,'SPENT','resisted');return end
        applySilence(data,def,duration);return
    end
    local power=rules.effectivePower(self,raw,def)
    -- Charm's visible native bonus, refresh priority and saved debt agree.
    if def.kind=='charm' and finite(power) then power=math.floor(power+.5) end
    if def.kind=='blind' and finite(power) then
        -- The public native additive API accepts integer magnitude. Resolve
        -- MR once, cap and round once for priority, persistence and cleanup.
        power=math.floor(math.min(number(cfg.blindPenalty.maxPower),power)+.5)
    end
    local levelLimited=def.kind~='nightmare' and def.kind~='charm' and def.kind~='sound' and def.kind~='blind'
    local targetLevel=levelLimited and rules.targetLevel(self) or 0
    if not finite(power) or power<=0 or (levelLimited and power<targetLevel) then
        reply(data,'SPENT','resisted','rawPower='..tostring(raw)..' | effectivePower='..tostring(power)
            ..' | targetLevel='..tostring(targetLevel));return
    end
    if def.kind=='charm' then applyCharm(data,def,power);return end
    if def.kind=='sound' then applySound(data,def,power);return end
    if def.kind=='blind' then applyBlind(data,def,power);return end
    if def.kind=='nightmare' then applyNightmare(data,def,power,boundSleepSource);return end
    if state and not isControlled() then stop('source-ended') end
    if state and state.power>power then reply(data,'SPENT','stronger-active');return end
    local payloadId=payloadIdFor(def)
    local duration=math.min(number(def.durationSeconds),number(data.durationSeconds,def.durationSeconds))
    if duration<=0 or not core.magic.spells.records[payloadId] then reply(data,'ERROR','payload-unavailable');return end
    local transferredKnockout=false
    local transferredSavedKnockout
    if state and def.kind=='sleep' and state.kind=='sleep' then
        transferredKnockout=sleepKnockout.transfer(state.sourceId,data.sourceId)
        if transferredKnockout and pendingSleepKnockout then
            transferredSavedKnockout={sourceId=data.sourceId}
        end
    end
    if nightRest and nightRest.wake('spell-control') then stopNightmare('bed-wake') end
    if state then stop('refresh',transferredKnockout) end
    pendingSleepKnockout=transferredSavedKnockout
    local owner={spellId=data.spellId,kind=def.kind,payloadId=payloadId,sourceId=data.sourceId,
        attacker=data.attacker,fromScroll=data.fromScroll==true,fromStaff=data.fromStaff==true,fromWeapon=data.fromWeapon==true,
        power=power,remaining=duration,elapsed=0,
        reflected=data.reflected==true,crimeEligible=data.crimeEligible==true,
        crimeSubmitted=false,previousIds={},nativeQueued=false,
        sourceGrace=grace(),sourceConfirmed=false,healthBaseline=health()}
    if def.kind=='frenzy' then owner.frenzyCombatInitialized=false end
    if def.kind=='sleep' then
        owner.nativeCaster=self.object
        owner.sleepKnockoutAttempted=transferredKnockout
    end
    state=owner
    local ok,err=pcall(function()
        -- Replacement must not race an earlier add still queued by the engine:
        -- claim/remove that instance before queueing the next private source.
        if #cleanup>0 then owner.deferredAdd=true else addNative(owner) end
        observer(true)
        local casting=I.RequiemNpcCasting
        if casting and type(casting.cancelCast)=='function' then casting.cancelCast('illusion-control') end
        maintainBehavior()
    end)
    if not ok then
        stop('apply-failed');reply(data,'ERROR','apply-failed')
        log('APPLY_FAILED | '..tostring(err));return
    end
    reply(data,'APPLIED')
    log('START | spell='..data.spellId..' | source='..data.sourceId..' | power='..tostring(power))
end
local function onWeaponContact(attack,contactId)
    -- Only the existing paid contact receipt calls this entry point. Re-read
    -- its exact weapon/private ENCH and registered origin; callers cannot
    -- supply mental power, timing, spell IDs or a different recipient.
    if type(attack)~='table' or attack.successful~=true or not attack.requiemMeleeEnchantment
        or not I.Combat or not I.Combat.ATTACK_SOURCE_TYPES
        or attack.sourceType~=I.Combat.ATTACK_SOURCE_TYPES.Melee
        or type(contactId)~='string' or contactId=='' or not valid(attack.attacker) then return false end
    local _,_,profile=require('scripts.Requiem.bow_enchantments').meleeSource(attack.weapon)
    local control=profile and profile.mentalControl
    local prefix='requiem:weapon-mental:'..tostring(attack.attacker.id)..':'..contactId
    if control then
        if control.kind~='frenzy' or not finite(control.power) or control.power<=0
            or not finite(control.durationSeconds) or control.durationSeconds<=0 then return false end
        hit({sourceId=prefix..':frenzy',spellId='requiem_illusion_frenzy_target',attacker=attack.attacker,
            power=control.power,durationSeconds=control.durationSeconds,
            absorptionMagicka=profile.cost*balance.spellAbsorptionReturn.magickaPerCost,
            wardChecked=true,fromWeapon=true,crimeEligible=false})
        return true
    end
    local sequence=profile and profile.mentalSequence
    if not sequence or not finite(sequence.power) or sequence.power<=0
        or not finite(sequence.fearDurationSeconds) or sequence.fearDurationSeconds<=0
        or not finite(sequence.courageDurationSeconds) or sequence.courageDurationSeconds<=0 then return false end
    -- Both effects belong to this victim and one paid hit. Courage is queued
    -- immediately even if Fear is resisted or existing Courage protects it.
    -- Its ordinary native confirmation remains the only authority to cure Fear.
    hit({sourceId=prefix..':fear',spellId='requiem_illusion_fear_touch',attacker=attack.attacker,
        power=sequence.power,durationSeconds=sequence.fearDurationSeconds,
        absorptionMagicka=profile.cost*balance.spellAbsorptionReturn.magickaPerCost,
        wardChecked=true,fromWeapon=true,crimeEligible=false})
    hit({sourceId=prefix..':courage',spellId='requiem_illusion_courage_touch',attacker=attack.attacker,
        durationSeconds=sequence.courageDurationSeconds,
        wardChecked=true,fromWeapon=true,weaponFearSourceId=prefix..':fear',crimeEligible=false})
    return true
end
local function update(dt)
    if core.isWorldPaused() then return end
    dt=math.max(0,number(dt))
    if nightmareHealthFrames>0 then
        nightmareHealthFrames=nightmareHealthFrames-1
        if nightmareHealthFrames==0 then nightmareHealthBase=nil;nightmareHealthDamage=0 end
    end
    -- Reconcile only our namespace, including orphaned current-save leases.
    -- Native animation/recovery belongs entirely to OpenMW.
    local nativeReady=sleepKnockout.update(dt,state and state.kind=='sleep' and state.sourceId or nil)
    if state and state.kind=='sleep' and state.sleepKnockoutAttempted and not nativeReady then
        stop('native-knockout-unavailable')
    end
    crime.update(dt)
    if soundLoopStopPending then stopSoundLoop() end
    for i=#cleanup,1,-1 do
        local owner=cleanup[i]
        local ok,found=pcall(removeOwned,owner)
        if ok and found then table.remove(cleanup,i)
        else
            owner.cleanupGrace=math.max(0,owner.cleanupGrace-dt)
            if ok and owner.cleanupGrace<=0 then table.remove(cleanup,i) end
        end
    end
    local charmOk,charmError=pcall(updateCharm,dt)
    if not charmOk then stopCharm('update-failed');log('CHARM_FAILED | '..tostring(charmError)) end
    local silenceOk,silenceError=pcall(updateSilence,dt)
    if not silenceOk then stopSilence('update-failed');log('SILENCE_FAILED | '..tostring(silenceError)) end
    local soundOk,soundError=pcall(updateSound,dt)
    if not soundOk then stopSound('update-failed');log('SOUND_FAILED | '..tostring(soundError)) end
    local blindOk,blindError=pcall(updateBlind,dt)
    if not blindOk then stopBlind('update-failed');log('BLIND_FAILED | '..tostring(blindError)) end
    updateCourage(dt)
    if nightRest then nightRest.update(dt,state~=nil) end
    if not state then advanceNightmare(dt);return end
    local def=rules.definition(state.spellId)
    if cfg.enabled==false or not def or Actor.isDead(self) then stop('disabled-or-dead');return end
    local current=health()
    if breaksOnDamage() and state.healthBaseline-current>=math.max(0,number(cfg.damageBreakThreshold,.001))
        and current<state.healthBaseline then stop('health-loss');return end
    state.healthBaseline=current
    if state.deferredAdd then
        if #cleanup>0 then
            state.sourceGrace=math.max(0,state.sourceGrace-dt)
            if state.sourceGrace<=0 then stop('cleanup-unavailable') else maintainBehavior() end
            return
        end
        -- An older queued source may have delayed this application. Recheck
        -- immediately before adding Sleep, not just at the initial Ward hit.
        local allowed,reason=outsideCombat(def)
        if not allowed then
            local owner=state
            stop(reason);reply(owner,reason=='target-in-combat' and 'SPENT' or 'ERROR',reason);return
        end
        local ok,err=pcall(addNative,state)
        if not ok then stop('deferred-apply-failed');log('APPLY_FAILED | '..tostring(err));return end
        state.sourceGrace=grace()
        maintainBehavior()
        return
    end
    local source=ownedSource(state)
    if not source then
        if state.sourceConfirmed then
            -- Native expiry may remove the entry before Lua's final update.
            -- The last observed remainder is still owed at that deadline;
            -- an earlier disappearance is a dispel and earns no new time.
            if state.remaining<=dt+1e-7 then
                state.elapsed=state.elapsed+math.min(dt,state.remaining)
                state.remaining=0
            end
            stop('dispel-or-expiry');return
        end
        state.sourceGrace=math.max(0,state.sourceGrace-dt)
        if state.sourceGrace<=0 then stop('source-unavailable') else maintainBehavior() end
        return
    end
    if def.kind=='sleep' and def.onlyOutOfCombat==true
        and state.sourceConfirmed~=true and state.sleepKnockoutAttempted~=true then
        -- The harmless native marker can arrive after the Ward reply. Reject a
        -- fresh Sleep if Combat began during that final queue boundary; an
        -- already accepted/restored or transferred KO keeps its lifecycle.
        local allowed,reason=outsideCombat(def)
        if not allowed then
            local owner=state
            stop(reason);reply(owner,reason=='target-in-combat' and 'SPENT' or 'ERROR',reason);return
        end
    end
    state.sourceConfirmed=true;state.sourceGrace=0
    if nativeRemaining(source)<=0 then
        if state.remaining<=dt+1e-7 then state.elapsed=state.elapsed+math.min(dt,state.remaining) end
        stop('expiry');return
    end
    if def.kind=='sleep' then
        local ready=true
        if pendingSleepKnockout then
            local saved=pendingSleepKnockout;pendingSleepKnockout=nil
            state.sleepKnockoutAttempted=true
            ready=sleepKnockout.load(saved,state.sourceId)
        elseif not state.sleepKnockoutAttempted then
            state.sleepKnockoutAttempted=true
            ready=sleepKnockout.begin(state.sourceId)
        else
            ready=sleepKnockout.isActive(state.sourceId)
        end
        if not ready then stop('native-knockout-unavailable');return end
        if not sleepKnockout.update(dt,state.sourceId) then stop('native-knockout-unavailable');return end
    end
    local behaviorOk,behaviorError=pcall(maintainBehavior)
    if not behaviorOk then stop('behavior-failed');log('BEHAVIOR_FAILED | '..tostring(behaviorError));return end
    if rules.isCrimeControl(def) and not state.crimeSubmitted then
        state.crimeSubmitted=true
        if not state.reflected and not state.fromWeapon then crime.confirm(state) end
    end
    advanceNightmare(dt)
    local paidTime=math.min(dt,state.remaining)
    state.elapsed=state.elapsed+paidTime
    state.remaining=math.min(math.max(0,state.remaining-paidTime),nativeRemaining(source))
    emitXp(state)
    if state.remaining<=0 then stop('expiry');return end
    observer(true)
    maintainBehavior()
end
local function copy(owner)
    if not owner then return nil end
    local saved={}
    for key,value in pairs(owner) do if key~='healthBaseline' then saved[key]=value end end
    return saved
end
local function save()
    local pendingCleanup={}
    for _,owner in ipairs(cleanup) do pendingCleanup[#pendingCleanup+1]=copy(owner) end
    local ledger
    if nightmareHealthBase==health() and nightmareHealthDamage>0 and nightmareHealthFrames>0 then
        ledger={base=nightmareHealthBase,damage=nightmareHealthDamage,frames=nightmareHealthFrames}
    end
    return {state=copy(state),courage=copy(courage),nightmare=copy(nightmare),charm=copy(charm),silence=copy(silence),sound=copy(sound),blind=copy(blind),cleanup=pendingCleanup,seenOrder=seenOrder,
        nightmareHealthLedger=ledger,nightRest=nightRest and nightRest.save(),
        sleepKnockout=pendingSleepKnockout or sleepKnockout.save()}
end
local function load(data)
    if balance.nightRest and ((data and data.nightRest) or (self.recordId==balance.nightRest.resident
        and require('scripts.Requiem.night_rest_bed').isResident(nearby,self))) then
        nightRest=require('scripts.Requiem.night_rest_actor')
        nightRest.load(data and data.nightRest)
    else nightRest=nil end
    crime.reset()
    sleepKnockout.reset();pendingSleepKnockout=nil
    state=nil;courage=nil;nightmare=nil;charm=nil;silence=nil;sound=nil;blind=nil;cleanup={};seen={};seenOrder={};wardPending={}
    soundLoopStopPending=false
    nightmareDispatch=nil;nightmareHealthBase=nil;nightmareHealthDamage=0;nightmareHealthFrames=0
    if type(data)=='table' then
        local ledger=data.nightmareHealthLedger
        if type(ledger)=='table' and finite(ledger.base) and ledger.base==health()
            and finite(ledger.damage) and ledger.damage>0 and ledger.damage<=ledger.base
            and finite(ledger.frames) and ledger.frames>0 and ledger.frames<=2 then
            nightmareHealthBase=ledger.base;nightmareHealthDamage=ledger.damage;nightmareHealthFrames=ledger.frames
        end
        for _,id in ipairs(data.seenOrder or {}) do if type(id)=='string' then remember(id) end end
        for _,owner in ipairs(data.cleanup or {}) do
            if type(owner)=='table' and type(owner.payloadId)=='string' then
                owner.previousIds=owner.previousIds or {};owner.cleanupGrace=grace()
                cleanup[#cleanup+1]=owner
            end
        end
        local owner=data.state
        local def=type(owner)=='table' and cfg.controls and cfg.controls[owner.spellId]
        if def and def.excludesPlayer and types.Player.objectIsInstance(self) then
            if owner.nativeQueued and type(owner.payloadId)=='string' then
                owner.previousIds=owner.previousIds or {}
                owner.cleanupGrace=grace()
                cleanup[#cleanup+1]=owner
            end
        elseif def and (def.kind=='calm' or def.kind=='fear' or def.kind=='frenzy' or def.kind=='sleep')
            and owner.payloadId==(payloadIdFor(def))
            and ((owner.nativeQueued==true and owner.deferredAdd~=true)
                or (owner.fromWeapon==true and owner.nativeQueued~=true and owner.deferredAdd==true))
            and type(owner.sourceId)=='string' and finite(owner.power)
            and (def.kind~='frenzy' or type(owner.frenzyCombatInitialized)=='boolean')
            and (def.kind~='sleep' or (owner.nativeCaster==self.object and type(owner.sleepKnockoutAttempted)=='boolean'))
            and finite(owner.remaining) and owner.remaining>0 and finite(owner.elapsed) and owner.elapsed>=0 then
            state=owner
            state.kind=def.kind
            state.previousIds=state.previousIds or {}
            state.remaining=math.min(state.remaining,number(def.durationSeconds))
            state.sourceGrace=grace()
            state.healthBaseline=health()
            -- The completed-attempt flag is engine-save state. An unconfirmed
            -- source may still get its first attempt; a completed one never
            -- searches again or recreates a missing Combat package on load.
        end
    end
    local owner=type(data)=='table' and data.courage
    local def=type(owner)=='table' and cfg.controls and cfg.controls[owner.spellId]
    if def and def.kind=='courage'
        and owner.payloadId==(payloadIdFor(def))
        and ((owner.nativeQueued==true and owner.deferredAdd~=true)
            or (owner.fromWeapon==true and owner.nativeQueued~=true and owner.deferredAdd==true))
        and type(owner.sourceId)=='string' and finite(owner.power)
        and finite(owner.remaining) and owner.remaining>0 and finite(owner.elapsed) and owner.elapsed>=0
        and finite(owner.durationSeconds) and owner.durationSeconds>0 then
        courage=owner
        courage.kind='courage';courage.previousIds=courage.previousIds or {}
        courage.remaining=math.min(courage.remaining,rules.maxDuration(def))
        courage.durationSeconds=math.min(courage.durationSeconds,rules.maxDuration(def))
        courage.sourceGrace=grace()
    end
    local savedSound=type(data)=='table' and data.sound
    local soundDef=type(savedSound)=='table' and cfg.controls and cfg.controls[savedSound.spellId]
    if soundDef and soundDef.kind=='sound'
        and savedSound.payloadId==(types.NPC.objectIsInstance(self) and soundDef.humanoidPayloadId or soundDef.creaturePayloadId)
        and savedSound.nativeCaster==self.object and savedSound.nativeQueued==true
        and savedSound.deferredAdd~=true and type(savedSound.sourceId)=='string'
        and finite(savedSound.power) and savedSound.power>0
        and finite(savedSound.remaining) and savedSound.remaining>0
        and finite(savedSound.elapsed) and savedSound.elapsed>=0 then
        sound=savedSound;sound.kind='sound';sound.previousIds=sound.previousIds or {}
        sound.remaining=math.min(sound.remaining,rules.maxDuration(soundDef))
        sound.sourceGrace=grace()
        -- Adopt the persisted source; only its missing audio loop may restart
        -- after source confirmation. Never replay application, payment or XP.
    else
        if type(savedSound)=='table' and type(savedSound.payloadId)=='string' and savedSound.nativeQueued==true then
            savedSound.previousIds=savedSound.previousIds or {};savedSound.cleanupGrace=grace()
            cleanup[#cleanup+1]=savedSound
        end
        -- Invalid/deferred owners cannot leave an orphaned private loop.
        local playing=false
        if core.sound and type(core.sound.isSoundPlaying)=='function' then
            local ok,result=pcall(core.sound.isSoundPlaying,cfg.soundLoop.soundId,self)
            playing=ok and result==true
        end
        if savedSound or playing then stopSoundLoop() end
    end
    local savedSilence=type(data)=='table' and data.silence
    local silenceDef=type(savedSilence)=='table' and cfg.controls and cfg.controls[savedSilence.spellId]
    if silenceDef and silenceDef.kind=='silence'
        and savedSilence.payloadId==(types.NPC.objectIsInstance(self) and silenceDef.humanoidPayloadId or silenceDef.creaturePayloadId)
        and savedSilence.nativeCaster==self.object and savedSilence.nativeQueued==true
        and savedSilence.deferredAdd~=true and type(savedSilence.sourceId)=='string'
        and finite(savedSilence.durationSeconds) and savedSilence.durationSeconds>0
        and finite(savedSilence.remaining) and savedSilence.remaining>0
        and finite(savedSilence.elapsed) and savedSilence.elapsed>=0 then
        silence=savedSilence;silence.kind='silence';silence.previousIds=silence.previousIds or {}
        silence.durationSeconds=math.min(silence.durationSeconds,rules.maxDuration(silenceDef))
        silence.remaining=math.min(silence.remaining,silence.durationSeconds)
        silence.sourceGrace=grace()
    elseif type(savedSilence)=='table' and type(savedSilence.payloadId)=='string' and savedSilence.nativeQueued==true then
        savedSilence.previousIds=savedSilence.previousIds or {};savedSilence.cleanupGrace=grace()
        cleanup[#cleanup+1]=savedSilence
    end
    local savedCharm=type(data)=='table' and data.charm
    local charmDef=type(savedCharm)=='table' and cfg.controls and cfg.controls[savedCharm.spellId]
    if charmDef and charmDef.kind=='charm' and types.NPC.objectIsInstance(self)
        and savedCharm.payloadId==charmDef.humanoidPayloadId
        and savedCharm.nativeCaster==self.object and savedCharm.nativeQueued==true
        and savedCharm.deferredAdd~=true and type(savedCharm.sourceId)=='string'
        and finite(savedCharm.power) and savedCharm.power>0
        and savedCharm.power==math.floor(savedCharm.power)
        and finite(savedCharm.remaining) and savedCharm.remaining>0
        and finite(savedCharm.elapsed) and savedCharm.elapsed>=0
        and finite(savedCharm.appliedMagnitude) and savedCharm.appliedMagnitude>=0
        and savedCharm.appliedMagnitude==math.floor(savedCharm.appliedMagnitude)
        and ((savedCharm.sourceConfirmed==true and savedCharm.appliedMagnitude==savedCharm.power)
            or (savedCharm.sourceConfirmed~=true and savedCharm.appliedMagnitude==0)) then
        -- The engine persists the native additive modifier and marker. Adopt
        -- that debt only; never apply the bonus or replay elapsed XP on load.
        charm=savedCharm;charm.kind='charm';charm.previousIds=charm.previousIds or {}
        charm.remaining=math.min(charm.remaining,number(charmDef.durationSeconds))
        charm.sourceGrace=grace()
    elseif type(savedCharm)=='table' and savedCharm.kind=='charm'
        and type(savedCharm.payloadId)=='string' and finite(savedCharm.appliedMagnitude)
        and savedCharm.appliedMagnitude>=0 then
        savedCharm.previousIds=savedCharm.previousIds or {};savedCharm.cleanupGrace=grace()
        cleanup[#cleanup+1]=savedCharm
    end
    local savedBlind=type(data)=='table' and data.blind
    local blindDef=type(savedBlind)=='table' and cfg.controls and cfg.controls[savedBlind.spellId]
    if blindDef and blindDef.kind=='blind'
        and savedBlind.payloadId==(types.NPC.objectIsInstance(self) and blindDef.humanoidPayloadId or blindDef.creaturePayloadId)
        and savedBlind.nativeCaster==self.object and savedBlind.nativeQueued==true
        and savedBlind.deferredAdd~=true and type(savedBlind.sourceId)=='string'
        and finite(savedBlind.power) and savedBlind.power>0
        and savedBlind.power<=number(cfg.blindPenalty.maxPower) and savedBlind.power==math.floor(savedBlind.power)
        and finite(savedBlind.remaining) and savedBlind.remaining>0
        and finite(savedBlind.elapsed) and savedBlind.elapsed>=0
        and finite(savedBlind.appliedMagnitude) and savedBlind.appliedMagnitude>=0
        and savedBlind.appliedMagnitude==math.floor(savedBlind.appliedMagnitude)
        and ((savedBlind.sourceConfirmed==true and savedBlind.appliedMagnitude==savedBlind.power)
            or (savedBlind.sourceConfirmed~=true and savedBlind.appliedMagnitude==0)) then
        -- Adopt the engine-persisted additive debt and exact marker. Never
        -- duplicate native magnitude, timer, payment, crime or elapsed XP.
        blind=savedBlind;blind.kind='blind';blind.previousIds=blind.previousIds or {}
        blind.remaining=math.min(blind.remaining,rules.maxDuration(blindDef))
        blind.sourceGrace=grace()
    elseif type(savedBlind)=='table' and savedBlind.kind=='blind'
        and type(savedBlind.payloadId)=='string' and finite(savedBlind.appliedMagnitude)
        and savedBlind.appliedMagnitude>=0 and savedBlind.appliedMagnitude==math.floor(savedBlind.appliedMagnitude) then
        savedBlind.previousIds=savedBlind.previousIds or {};savedBlind.cleanupGrace=grace()
        cleanup[#cleanup+1]=savedBlind
    end
    local savedNightmare=type(data)=='table' and data.nightmare
    local nightmareDef=type(savedNightmare)=='table' and cfg.controls and cfg.controls[savedNightmare.spellId]
    if nightmareDef and nightmareDef.kind=='nightmare' and type(savedNightmare.sleepSourceId)=='string'
        and ((state and state.kind=='sleep' and savedNightmare.sleepSourceId==state.sourceId)
            or (not state and nightRest and savedNightmare.sleepSourceId==nightRest.source()))
        and savedNightmare.payloadId==(types.NPC.objectIsInstance(self)
            and nightmareDef.humanoidPayloadId or nightmareDef.creaturePayloadId)
        and savedNightmare.nativeCaster==self.object and savedNightmare.nativeQueued==true
        and savedNightmare.deferredAdd~=true and type(savedNightmare.sourceId)=='string'
        and finite(savedNightmare.power) and savedNightmare.power>0
        and finite(savedNightmare.remaining) and savedNightmare.remaining>0
        and finite(savedNightmare.accumulator) and savedNightmare.accumulator>=0
        and finite(savedNightmare.elapsed) and savedNightmare.elapsed>=0 then
        nightmare=savedNightmare;nightmare.kind='nightmare'
        nightmare.previousIds=nightmare.previousIds or {}
        nightmare.remaining=math.min(nightmare.remaining,number(nightmareDef.durationSeconds))
        nightmare.sourceGrace=grace()
    elseif type(savedNightmare)=='table' and type(savedNightmare.payloadId)=='string'
        and savedNightmare.nativeQueued==true then
        -- An orphaned source or canceled deferred replacement cannot keep a
        -- private lifetime marker. Remove its exact instance after load.
        savedNightmare.previousIds=savedNightmare.previousIds or {};savedNightmare.cleanupGrace=grace()
        cleanup[#cleanup+1]=savedNightmare
    end
    -- Engine-persisted native sources are not replayed or extended on load.
    -- Ordinary unsubmitted spell replacements are canceled. A paid weapon
    -- pair resumes its unsubmitted half after the saved predecessor cleanup,
    -- preserving queue order without replaying an already queued source.
    local saved=type(data)=='table' and data.sleepKnockout
    if state and state.kind=='sleep' and state.sleepKnockoutAttempted then
        -- The shared ledger and engine raw resource load independently. Wait
        -- for our exact marker before adopting an already persisted lease.
        if type(saved)=='table' and saved.sourceId==state.sourceId then
            pendingSleepKnockout=saved
        end
    end
    observer(isControlled())
end
local function activeStatuses()
    local result={}
    for _,owner in pairs({state,courage,nightmare,charm,silence,sound,blind}) do
        if owner.sourceConfirmed and owner.remaining>0 then
            local def=rules.definition(owner.spellId)
            local source=ownedSource(owner)
            if def and source then
                result[#result+1]={kind=def.kind,key=owner.sourceId,nameKey=def.nameKey,
                    spellId=owner.spellId,iconId=(def.kind=='sleep' or def.kind=='courage')
                        and def.markerEffectId or def.vfxEffectId,
                    remaining=math.min(owner.remaining,nativeRemaining(source)),
                    duration=owner.durationSeconds or owner.remaining+owner.elapsed,
                    power=owner.appliedMagnitude or owner.power,
                    nativeId=source.activeSpellId}
            end
        end
    end
    return result
end
return {
    interfaceName='RequiemIllusionControl',
    interface={getActiveStatuses=activeStatuses,isControlled=isControlled,isCalmed=isCalmed,isFeared=isFeared,isFrenzied=isFrenzied,
        isSleeping=isSleeping,isBedSleeping=isBedSleeping,isEncouraged=isEncouraged,isNightmared=isNightmared,isCharmed=isCharmed,
        isSilenced=function()return require('scripts.Requiem.casting_status_rules').isSilenced(self)end,getKind=getKind,
        getSoundPenalty=getSoundPenalty,getBlindPenalty=getBlindPenalty,
        isUsingBed=function() return nightRest and nightRest.usingBed() or false end,
        restingAtBed=function() if nightRest then return nightRest.restingAtBed() end return false end,
        bedActivity=function() if nightRest then return nightRest.activity() end return false end,
        useScheduledBed=function(bed,key,settled,berth)
            nightRest=nightRest or require('scripts.Requiem.night_rest_actor')
            return nightRest.request({bed=bed,schedule=key,settled=settled,berth=berth},state~=nil)
        end,
        leaveScheduledBed=function()
            if nightRest and nightRest.leaveScheduled() then stopNightmare('bed-wake') end
        end,
        hearsSleepingFootsteps=function() return nightRest and nightRest.hearsFootsteps() or false end,
        onSleepingFootsteps=function()
            if nightRest and nightRest.hearsFootsteps() and nightRest.wake('footsteps') then stopNightmare('bed-wake') end
        end,
        onResolvedDamage=onResolvedDamage,onHostileHit=onHostileHit,onWeaponContact=onWeaponContact},
    engineHandlers={onInit=function()load(nil)end,onLoad=load,onSave=save,onUpdate=update,
        onActive=function() if nightRest then nightRest.active(state~=nil) end end,
        onInactive=function()
            if nightRest then nightRest.inactive() end
            crime.reset();stop('inactive');stopCourage('inactive')
            stopNightmare('inactive');stopCharm('inactive');stopSilence('inactive');stopSound('inactive');stopBlind('inactive')
            sleepKnockout.abort('inactive');pendingSleepKnockout=nil
        end},
    eventHandlers={RequiemIllusionControlHit=hit,
        RequiemUseBed=function(data)
            if not types.NPC.objectIsInstance(self) or types.Player.objectIsInstance(self) then return end
            nightRest=nightRest or require('scripts.Requiem.night_rest_actor')
            nightRest.request(data,state~=nil)
        end,
        RequiemBedWillPlace=function(data) if nightRest then nightRest.willPlace(data) end end,
        RequiemBedRefused=function(data) if nightRest then nightRest.refused(data) end end,
        RequiemLeaveBed=function()
            if nightRest and nightRest.wake('requested') then stopNightmare('bed-wake') end
        end,
        RequiemNightRestPrepare=function(data)
            if nightRest then nightRest.prepare(data.night,state~=nil) end
        end,
        RequiemIllusionCrimeWitnessCheck=crime.witness},
}
