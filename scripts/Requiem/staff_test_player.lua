---@omw-context local
-- Dedicated-button owner for explicitly registered Requiem weapons of any type.
-- Native Self enchantments alone never opt an unreviewed weapon into this path.
-- Ordinary attacks remain available. Fireball waits
-- for button-up; the channel starts after preparation while held. Cosmetic staff
-- segments stop at MIN hit and never cross the native melee HIT key.
local core=require('openmw.core')
local self=require('openmw.self')
local types=require('openmw.types')
local actorRules=require('scripts.Requiem.ward_actor_rules')
local isPlayer=actorRules.isPlayer(self)
if not isPlayer and not actorRules.isEligible(self) then
    -- This script is registered on Creature, but animals never load the item
    -- registry/charge/timeline dependencies or poll a cast owner every frame.
    local function denied()return false end
    return {interfaceName='RequiemStaffCasting',interface={startWard=denied,stopWard=denied,
        isActiveSource=denied,isBusy=denied,onChannelStopped=denied,consumePaidTime=function()return 0 end},
        engineHandlers={}}
end
local castingStatus=require('scripts.Requiem.casting_status_rules')
local input=isPlayer and require('openmw.input') or nil
local gameplayInput=isPlayer and require('scripts.Requiem.gameplay_input') or nil
local storage=isPlayer and require('openmw.storage') or nil
local common=require('scripts.Requiem.guard_common')
-- Read only: the built-in inputBinding renderer owns assignments.
local bindings=storage and storage.playerSection('OMWInputBindings') or nil
local animation=require('openmw.animation')
local I=require('openmw.interfaces')
local ui=isPlayer and require('openmw.ui') or nil
local cfg=require('scripts.Requiem.balance_config').staffTest
local flight=nil -- Created only for a spell profile that opts into Flight.
local function flightProfile(profile)
    local casting=require('scripts.Requiem.balance_config').magicCasting
    local spell=casting.spells[profile.spellId]
    local key=spell and spell.animationProfile
    local visual=key and casting.channelAnimation.profiles[key]
    if profile.kind=='channel' and visual and visual.flightAnimatedCompatibility then
        if not flight then flight=require('scripts.Requiem.flight_animated_compat').new() end
        return key
    end
end
local charge=require('scripts.Requiem.staff_charge')
local profiles=require('scripts.Requiem.staff_profiles')
local castAnimation=require('scripts.Requiem.cast_animation')
local L=core.l10n('Requiem')
local records,state={},nil
local registered=false -- Registry-only handshake; developer grants are explicit.
local paymentSerial,lastPayment=0,nil
local heldLast=true
local retryAt,cooldownUntil=0,0
local externalHeld=false
local function physicalInput()
    return bindings:get(common.staffCastBindingSettingKey)==nil and input.isMouseButtonPressed(2)==true
end
if isPlayer then gameplayInput.registerPhysical(common.staffCastActionKey..':physical',physicalInput) end
local function heldInput()
    if not isPlayer then return externalHeld end
    local assigned=bindings:get(common.staffCastBindingSettingKey)~=nil
    if assigned then return gameplayInput.booleanAction(common.staffCastActionKey) end
    return gameplayInput.filter(common.staffCastActionKey..':physical',physicalInput())
end
local function actorWardProfile(profile)
    return profile and profile.kind=='channel' and profile.channelInterface=='RequiemReflectChannel'
        and type(profile.ward)=='table'
        and (profile.channelProvider=='hasedoki' or profile.channelProvider=='chrysamere'
            or profile.channelProvider=='bitterMercy')
end
local function equipped()
    local object=types.Actor.getEquipment(self,types.Actor.EQUIPMENT_SLOT.CarriedRight)
    if not object or not object:isValid() then return end
    local profile=profiles.forItem(object)
    if profile and (profile.hybridActivation or profile.allowRegisteredTransforms
        or (profile.recordId or records[profile.key])==object.recordId) then
        return object,profile
    end
end
local function sourceStillEquipped()
    if equipped()==state.weapon then return true end
    -- The paid binding deliberately replaces its source weapon. Keep the same
    -- cast recovery only for that exact bound instance, not arbitrary switches.
    local api=I.RequiemBoundWeapons
    return state.phase=='recovery' and state.profile.boundMarkerSpellId and api
        and api.isEnchantmentReplacement
        and api.isEnchantmentReplacement(types.Actor.getEquipment(self,types.Actor.EQUIPMENT_SLOT.CarriedRight),state.weapon)
end
local function allowed()
    if castingStatus.blocksMagic(self) then return false end
    if core.isWorldPaused() or types.Actor.isDead(self)
        or types.Actor.getStance(self)~=types.Actor.STANCE.Weapon then return false end
    if isPlayer then
        if not gameplayInput.allowed() or not types.Player.getControlSwitch(self,types.Player.CONTROL_SWITCH.Controls)
            or not types.Player.getControlSwitch(self,types.Player.CONTROL_SWITCH.Fighting) then return false end
    elseif not actorRules.isEligible(self) then return false end
    if not types.Actor.canMove(self) then return false end
    for _,group in ipairs({'hit1','hit2','hit3','hit4','hit5','swimhit1','swimhit2','swimhit3'}) do
        if animation.isPlaying(self,group) then return false end
    end
    if I.RequiemCastingController and I.RequiemCastingController.getMode()~='none' then return false end
    if I.RequiemGuard and I.RequiemGuard.getState()~='IDLE' then return false end
    return true
end
local function paymentEvent(name,receipt)
    core.sendGlobalEvent(name,{actor=self.object,token=receipt.token,item=receipt.item,
        recordId=receipt.recordId,cellId=receipt.cellId})
end
local function channelProvider(profile)
    return I[profile.channelInterface or 'RequiemDetectChannel']
end
local function cancel(reason,keepAnimation)
    local previous=state
    state=nil -- Provider stop calls our callback; detach before re-entering it.
    if not isPlayer then externalHeld=false end
    if not previous then return end
    if previous.timeline then previous.timeline.stopFingers() end
    if previous.flight then previous.flight.stop() end
    if previous.payment and not previous.payment.launched then
        paymentEvent('RequiemStaffTestCancel',previous.payment)
    end
    local provider=channelProvider(previous.profile)
    if previous.source and provider then
        provider.setExternalActive(false,reason or 'staff-stop',previous.profile.channelProvider or previous.profile.spellId,
            {castSource=previous.source})
    end
    if not keepAnimation then
        if previous.timeline then previous.timeline.cancel()
        else pcall(animation.cancel,self,cfg.animationGroup) end
    end
end
local function keyTime(key)
    local ok,value=pcall(animation.getTextKeyTime,self,cfg.animationGroup..': '..key)
    if ok and type(value)=='number' and value>=0 then return value end
end
local function play(first,last,speed)
    local options={requiemStaffCast=true,startKey=first,stopKey=last,autoDisable=false,loops=0,
        speed=speed or cfg.animationSpeed,blendMask=animation.BLEND_MASK.UpperBody,
        priority={[animation.BONE_GROUP.RightArm]=animation.PRIORITY.Block,
            [animation.BONE_GROUP.LeftArm]=animation.PRIORITY.Block,
            [animation.BONE_GROUP.Torso]=animation.PRIORITY.Block}}
    -- OpenMW Animation::play only updates priority when this group already
    -- exists: new speed/start/stop keys are ignored, even after completion.
    -- Remove our previous segment before starting the next one at its exact
    -- boundary pose. Merely setSpeed(1) would retain the old stop key.
    if not pcall(animation.cancel,self,cfg.animationGroup) then return false end
    local ok=pcall(I.AnimationController.playBlendedAnimation,cfg.animationGroup,options)
    return ok and not options.skip
end
local function start(object,profile)
    if not castingStatus.magicAttempt(self) then return end
    local info,reason=charge.inspect(object,self)
    if not info then
        if ui then ui.showMessage(L(reason=='empty' and 'StaffFireballNoCharge' or 'StaffFireballChargeUnavailable')) end;return
    end
    if profile.kind=='self' then
        local api=I[profile.releaseInterface]
        local ok,accepted,why=false,false,nil
        if api and api.canRelease and api.applied then ok,accepted,why=pcall(api.canRelease,profile.spellId) end
        if not ok or not accepted then if ui then ui.showMessage(L(why or 'StaffFireballChargeUnavailable')) end;return end
    end
    if profile.animation then
        local now=core.getSimulationTime()
        local timeline=castAnimation.new(function()end)
        local route=castAnimation.resolve({type=profile.kind=='channel' and 'channel' or 'release',animationProfile=profile.animation.profile,
            animationHand=profile.animationHand},'staffPrepared')
        state={weapon=object,profile=profile,animation=route,cell=self.cell,phase='windup',timeline=timeline,
            readyAt=now+cfg.prepareSeconds,deadline=now+cfg.prepareSeconds+cfg.animationTimeoutSeconds}
        state.flightProfile=flightProfile(profile)
        if state.flightProfile then state.flight=flight;flight.probe() end
        if not timeline.start(route,cfg.prepareSeconds,profile.spellId) then
            cancel();if ui then ui.showMessage(L('StaffFireballAnimationUnavailable')) end
        end
        return
    end
    local first,release=keyTime('thrust start'),keyTime('thrust min hit')
    local ready=keyTime('thrust max attack')
    local recovery,finish=keyTime('thrust small follow start'),keyTime('thrust small follow stop')
    if not first or not ready or not release or not recovery or not finish
        or ready<=first or release<=ready or finish<=recovery or cfg.prepareSeconds<=0 then
        if ui then ui.showMessage(L('StaffFireballAnimationUnavailable')) end;return
    end
    local now=core.getSimulationTime()
    state={weapon=object,profile=profile,cell=self.cell,phase='windup',ready=ready,release=release,finish=finish,
        readyAt=now+cfg.prepareSeconds,
        deadline=now+cfg.prepareSeconds+cfg.animationTimeoutSeconds}
    if not play('thrust start','thrust max attack',(ready-first)/cfg.prepareSeconds) then
        cancel();if ui then ui.showMessage(L('StaffFireballAnimationUnavailable')) end
    end
end
local function promoteReady(now)
    if not state or state.phase~='windup' then return end
    if state.timeline then
        if state.timeline.phase()=='hold' then state.phase='ready' end
        return
    end
    if now<state.readyAt then return end
    local ok,time=pcall(animation.getCurrentTime,self,cfg.animationGroup)
    if ok and type(time)=='number' and time>=state.ready then
        if not pcall(animation.setSpeed,self,cfg.animationGroup,0) then cancel();return end
        state.phase='ready' -- Unlimited hold, no projectile and no recovery timer.
    end
end
local function channelCurrent(source,spellId)
    local active=state
    return active and active.source and type(source)=='table' and source.kind=='staff'
        and source.token==active.source.token and source.recordId==active.weapon.recordId
        and (not spellId or spellId==active.profile.spellId)
        and (active.phase=='channel' or active.phase=='payment') and heldInput()
        and equipped()==active.weapon and self.cell==active.cell and allowed() or false
end
local function consumePaidTime(source)
    if not channelCurrent(source) or not state.credit then return 0 end
    local credit=state.credit
    state.credit=nil
    credit.receipt.launched=true
    paymentEvent('RequiemStaffTestFinalize',credit.receipt)
    return credit.seconds
end
local function requestPayment(now)
    -- Hold the release pose while GLOBAL reserves charge on the exact item.
    if state.timeline and not state.flightDelegated
        and not pcall(animation.setSpeed,self,(state.animation or state.profile.animation).group,0) then
        cancel('animation-unavailable');return
    end
    state.phase='payment'
    if state.timeline and state.profile.kind=='channel' and not state.flightDelegated then state.timeline.holdFingers() end
    state.deadline=now+cfg.animationTimeoutSeconds
    paymentSerial=paymentSerial+1
    lastPayment={token=tostring(paymentSerial),item=state.weapon,
        recordId=state.weapon.recordId,cellId=state.cell.id,
        perkReduction=require('scripts.Requiem.weapon_charge_cost').localPerkReduction()}
    state.payment=lastPayment
    if state.profile.kind=='channel' then
        state.source=state.source or {kind='staff',token=lastPayment.token,recordId=state.weapon.recordId}
        state.nextPaymentAt=now+(state.profile.prefetchPayment and 0 or state.profile.tickSeconds)
    end
    paymentEvent('RequiemStaffTestPay',lastPayment)
end
local function paid(data)
    local receipt=lastPayment
    if not state or state.phase~='payment' or not receipt or data.token~=receipt.token
        or data.item~=receipt.item or data.recordId~=receipt.recordId then return end
    if not data.ok then
        if ui then ui.showMessage(L(data.reason=='empty' and 'StaffFireballNoCharge' or 'StaffFireballChargeUnavailable')) end
        cancel('payment-failed');return
    end
    if equipped()~=state.weapon or self.cell~=state.cell or not allowed() then cancel('interrupt');return end
    if state.timeline and not state.flightDelegated then
        local valid,time=pcall(animation.getCurrentTime,self,(state.animation or state.profile.animation).group)
        if not valid or type(time)~='number' or time<0 then cancel('animation-lost');return end
    end
    if state.profile.kind=='channel' then
        if not heldInput() then cancel('release');return end
        state.credit={seconds=state.profile.tickSeconds,receipt=receipt}
        state.phase='channel'
        local provider=channelProvider(state.profile)
        if not state.channelStarted then
            if not provider or not provider.setExternalActive(true,'staff-paid',state.profile.channelProvider or state.profile.spellId,
                {castSource=state.source}) then
                cancel('provider-unavailable');if ui then ui.showMessage(L('StaffFireballChargeUnavailable')) end;return
            end
            state.channelStarted=true
        end
        local group=state.timeline and (state.animation or state.profile.animation).group or cfg.animationGroup
        if not state.flightDelegated and not pcall(animation.setSpeed,self,group,0) then cancel('animation-unavailable') end
        if state and state.timeline and not state.flightDelegated then state.timeline.holdFingers() end
        return
    end
    local ok,launched,reason=false,false,nil
    if state.profile.kind=='self' then
        local executor=I[state.profile.releaseInterface]
        if executor and executor.canRelease and executor.applied then
            ok,launched,reason=pcall(executor.canRelease,state.profile.spellId)
            if ok and launched then
                -- Reuse the owned instantaneous heal and its existing perks/VFX.
                -- No native payload, Magicka owner, school XP or scroll scaling.
                ok,launched,reason=pcall(executor.applied,state.profile.spellId,false)
            end
        end
    elseif state.profile.kind=='spell' then
        local executor=I.RequiemCastingController
        if executor and executor.releaseStaff then
            ok,launched,reason=pcall(executor.releaseStaff,state.weapon,state.weapon.recordId)
        end
    else
        local executor=I.RequiemTargetedSpells
        if executor then ok,launched,reason=pcall(executor.releaseStaffTest,state.weapon,state.weapon.recordId) end
    end
    if not ok or not launched then
        cancel('launch-failed')
        if ui then ui.showMessage(L(reason=='empty' and 'StaffFireballNoCharge' or 'StaffFireballChargeUnavailable')) end
        return
    end
    receipt.launched=true
    state.phase='recovery'
    state.deadline=core.getSimulationTime()+cfg.animationTimeoutSeconds
    paymentEvent('RequiemStaffTestFinalize',receipt)
    if state.profile.kind=='self' and I.RequiemSpellNoise then I.RequiemSpellNoise.emitCast(state.profile.spellId,false) end
    if core.sound then core.sound.playSound3d(state.profile.releaseSound or cfg.releaseSound,self) end
    if state.timeline then
        if not pcall(animation.setSpeed,self,(state.animation or state.profile.animation).group,cfg.animationSpeed) then cancel() end
    elseif not play('thrust small follow start','thrust small follow stop') then cancel() end
end
local function beginRelease(now)
    state.phase='release';state.deadline=now+cfg.animationTimeoutSeconds
    if state.timeline then
        if not state.timeline.resume() then cancel() end
    elseif not play('thrust max attack','thrust min hit') then cancel() end
end
local function finishChannel()
    local previous=state
    local finishTimeline=previous and previous.timeline and previous.channelStarted and not previous.flightDelegated
    cancel('release',finishTimeline)
    if not previous or (previous.timeline and not finishTimeline) then return end
    previous.phase='recovery';previous.source=nil;previous.credit=nil;previous.payment=nil
    previous.deadline=core.getSimulationTime()+cfg.animationTimeoutSeconds
    state=previous
    cooldownUntil=core.getSimulationTime()+cfg.cooldownSeconds
    if previous.timeline then
        -- The shared timeline is already past RELEASE, frozen for concentration.
        -- Finish that same owned casting state instead of switching to a melee follow-through.
        if not pcall(animation.setSpeed,self,(previous.animation or previous.profile.animation).group,cfg.animationSpeed) then cancel() end
    elseif not play('thrust small follow start','thrust small follow stop') then cancel() end
end
local function weaponAttackPlaying(profile)
    -- Profiles may specify a custom attack group. The common native groups also
    -- cover approved swords/axes/maces/spears/crossbows/thrown weapons, including
    -- the alternate one-handed group used by ReAnimation. Only check on a new
    -- cast press; the cast's own READY/recovery timeline has a separate owner.
    if profile.weaponAnimationGroup and animation.isPlaying(self,profile.weaponAnimationGroup) then return true end
    for _,group in ipairs({'weapononehand','weapononehand1','weapontwohand',
        'weapontwowide','bowandarrow','crossbow','throwweapon'}) do
        if animation.isPlaying(self,group) then return true end
    end
    return false
end
local function frame()
    if not isPlayer then return end
    local held=heldInput()
    if held and not heldLast and castingStatus.blocksMagic(self) then
        castingStatus.magicAttempt(self);cancel('quest-duel');heldLast=held;return
    end
    if not gameplayInput.allowed() then
        cancel('gameplay-input-blocked')
        heldLast=held
        return
    end
    local object,profile=equipped()
    if not cfg.enabled then object=nil end
    -- Native enchanted-item Use must not spend charge on an owned selector.
    -- Only an explicitly registered hybrid also has a Weapon casting action.
    if types.Actor.getStance(self)==types.Actor.STANCE.Spell
        and types.Actor.getSelectedSpell(self)==nil then
        local selected=types.Actor.getSelectedEnchantedItem(self)
        if (cfg.enabled and charge.isStaff(selected))
            or require('scripts.Requiem.bow_enchantments').meleeSource(selected) then
            self.controls.use=self.ATTACK_TYPE.NoAttack
        end
    end
    if object and types.Actor.getStance(self)==types.Actor.STANCE.Weapon then
        -- Registered after other Requiem input consumers. Do not take/release
        -- the global boolean Controls override (other menus can own it).
        if state then self.controls.use=self.ATTACK_TYPE.NoAttack end
        if not heldLast and held and not state and not input.getBooleanActionValue('Use')
            and not weaponAttackPlaying(profile) and allowed()
            and core.getSimulationTime()>=cooldownUntil then
            start(object,profile)
            if state then self.controls.use=self.ATTACK_TYPE.NoAttack end
        end
    end
    if state and (not sourceStillEquipped() or self.cell~=state.cell or not allowed()) then cancel() end
    promoteReady(core.getSimulationTime())
    if state and state.profile.kind=='channel' then
        if not held and state.phase~='recovery' then finishChannel()
        elseif held and state.phase=='ready' then beginRelease(core.getSimulationTime()) end
    elseif state and heldLast and not held then
        if state.phase=='windup' then cancel()
        elseif state.phase=='ready' then beginRelease(core.getSimulationTime()) end
    end
    heldLast=held
end
local function update(dt)
    if not cfg.enabled then cancel();return end
    local now=core.getSimulationTime()
    if isPlayer and not registered and not core.isWorldPaused() and now>=retryAt then
        retryAt=now+cfg.recordRequestSeconds
        core.sendGlobalEvent('RequiemStaffTestRequest',{actor=self.object})
    end
    if not state then return end
    if not sourceStillEquipped() or self.cell~=state.cell or not allowed()
        or (state.phase~='ready' and state.phase~='channel' and now>state.deadline) then cancel();return end
    self.controls.use=self.ATTACK_TYPE.NoAttack
    if state.timeline then
        if state.channelStarted and state.source and state.flight then
            if state.flight.available(state.flightProfile) then
                if not state.flightDelegated then
                    if not state.timeline.suspend() then cancel('animation-lost');return end
                    state.flightDelegated=true;state.flight.begin()
                end
                state.flight.update(dt or 0)
            elseif state.flightDelegated then
                state.flight.stop()
                if not state.timeline.restoreHold() then cancel('animation-lost');return end
                state.flightDelegated=false
            end
        end
        if state.flightDelegated then
            -- Only the pose was suspended. Exact-item payment/source guards
            -- stay active, including while a GLOBAL reply is in flight.
        elseif state.phase=='payment' or state.phase=='channel' then
            local group=(state.animation or state.profile.animation).group
            local ok,time=pcall(animation.getCurrentTime,self,group)
            if not ok or type(time)~='number' or time<0
                or not pcall(animation.setSpeed,self,group,0) then cancel('animation-lost');return end
            if state.profile.kind=='channel' then state.timeline.holdFingers() end
        else
            state.timeline.update(dt or 0)
        end
        if state.timeline.phase()=='none' then cancel();return end
    end
    promoteReady(now)
    if not state then return end
    if state.profile.kind=='channel' and state.phase~='recovery' then
        if not heldInput() then finishChannel();return end
        if state.phase=='ready' then beginRelease(now) end
    end
    if not state then return end
    if state.timeline then
        if state.phase=='release' and state.timeline.phase()=='recovery' then
            cooldownUntil=now+cfg.cooldownSeconds
            requestPayment(now)
        elseif state.phase=='channel' and not state.credit and now>=state.nextPaymentAt then
            requestPayment(now)
        end
        return
    end
    local ok,time=pcall(animation.getCurrentTime,self,cfg.animationGroup)
    if not ok or type(time)~='number' or time<0 then cancel();return end
    if state.phase=='release' and time>=state.release then
        cooldownUntil=now+cfg.cooldownSeconds
        requestPayment(now)
    elseif state.phase=='channel' and not state.credit and now>=state.nextPaymentAt then
        requestPayment(now)
    elseif state.phase=='recovery' and time>=state.finish then cancel() end
end
local function reset(data)
    -- Do not cancel an unrelated in-memory receipt while restoring a save.
    if state then
        if state.timeline then state.timeline.cancel()
        else pcall(animation.cancel,self,cfg.animationGroup) end
    end
    if flight then flight.reset() end
    state=nil;records=data and data.records or {};registered=false;heldLast=true;retryAt=0;cooldownUntil=0
    externalHeld=false
    paymentSerial=data and data.paymentSerial or 0
    lastPayment=data and data.lastPayment or nil
    if lastPayment then paymentEvent(lastPayment.launched and 'RequiemStaffTestFinalize'
        or 'RequiemStaffTestCancel',lastPayment) end
    -- The existing targeted executor clears transient flight on load.
end
-- Actor callers request an existing paid artifact Ward explicitly. This is a
-- mechanics entry point, not a decision layer; no NPC/creature AI starts it.
local function startWard(item)
    if isPlayer or not actorRules.isEligible(self) or not cfg.enabled or state or not allowed()
        or core.getSimulationTime()<cooldownUntil then return false end
    local object,profile=equipped()
    if not object or (item~=nil and item~=object) or not actorWardProfile(profile) then return false end
    externalHeld=true
    start(object,profile)
    if not state then externalHeld=false;return false end
    return true
end
local function stopWard(source,reason)
    if isPlayer or not state then return false end
    if source~=nil and (type(source)~='table' or not state.source
        or source.kind~='staff' or source.token~=state.source.token
        or source.recordId~=state.source.recordId) then return false end
    cancel(reason or 'actor-stop')
    return true
end
return {interfaceName='RequiemStaffCasting',interface={isActiveSource=channelCurrent,consumePaidTime=consumePaidTime,
    startWard=startWard,stopWard=stopWard,
    isBusy=function() return state~=nil end,
    onChannelStopped=function(source,reason)
        -- Each script restores its saved receipt independently. The provider's
        -- load cleanup must not cancel an unrelated old in-memory payment.
        if reason=='reset' then
            if state and state.source and source.token==state.source.token then
                if state.flight then state.flight.stop() end
                if state.timeline then state.timeline.cancel()
                else pcall(animation.cancel,self,cfg.animationGroup) end
                state=nil
            end
            return
        end
        if state and state.source and source.token==state.source.token then cancel(reason) end
    end},engineHandlers={onFrame=isPlayer and frame or nil,onUpdate=update,onLoad=reset,onInactive=cancel,
    onSave=function() return {records=records,paymentSerial=paymentSerial,lastPayment=lastPayment} end},
    eventHandlers={
        RequiemFlightAnimatedPresence=function(data) if flight then flight.presence(data) end end,
        RequiemStaffTestPaid=paid,
        RequiemStaffTestRecord=function(data) records=data.records;registered=true end,
        RequiemStaffTestGranted=function() if ui then ui.showMessage(L('StaffTestGranted')) end end,
        RequiemBowEnchantTestGranted=function() if ui then ui.showMessage(L('BowFireTestGranted')) end end,
    }}
