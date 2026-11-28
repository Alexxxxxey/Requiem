---@omw-context player npc creature
-- Morrowind Requiem v0.96z81fq
-- Existing maintained-effect provider: Detect family and catalog concentration spells.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local I = require('openmw.interfaces')
local self = require('openmw.self')
local types = require('openmw.types')
local _, camera = pcall(require,'openmw.camera')
local nearby = require('openmw.nearby')
local util = require('openmw.util')
local hasUI, ui = pcall(require,'openmw.ui')
local actorCaster=self.type~=nil and (self.type==types.NPC or self.type==types.Creature)
if not hasUI then ui={showMessage=function()end} end
local balance = require('scripts.Requiem.balance_config')
local channelRules = require('scripts.Requiem.channel_rules')
local scrollRules = require('scripts.Requiem.channel_scroll_rules')
local castVfx = require('scripts.Requiem.casting_vfx')
local costRules = require('scripts.Requiem.magic_cost_rules')
local castingStatus=require('scripts.Requiem.casting_status_rules')
local stream=require('scripts.Requiem.stream_channel')
local restorationHealing=require('scripts.Requiem.restoration_healing')
local restorationPerks=require('scripts.Requiem.restoration_perks')

local Actor = types.Actor
local TAG = '[Requiem:DetectChannel]'
local L = core.l10n('Requiem')
local life = balance.detectLife or {}
local objects = balance.detectObjects or {}

local providers = {
    life = { spellId=life.spellId or 'requiem_detect_life_spell', effectId=life.channelEffectId or 'requiem_detect_life_channel', magnitude=life.rangeFeet or 150, upkeep=life.magickaPerSecond or 4, name='life' },
    key = { spellId=(objects.key or {}).spellId or 'requiem_detect_key_spell', effectId=(objects.key or {}).channelEffectId or 'requiem_detect_key_channel', magnitude=(objects.key or {}).rangeFeet or 150, upkeep=(objects.key or {}).magickaPerSecond or 3, name='key' },
    enchantment = { spellId=(objects.enchantment or {}).spellId or 'requiem_detect_enchantment_spell', effectId=(objects.enchantment or {}).channelEffectId or 'requiem_detect_enchantment_channel', magnitude=(objects.enchantment or {}).rangeFeet or 150, upkeep=(objects.enchantment or {}).magickaPerSecond or 4, name='enchantment' },
    container = { spellId=(objects.container or {}).spellId or 'requiem_detect_container_spell', effectId=(objects.container or {}).channelEffectId or 'requiem_detect_container_channel', magnitude=(objects.container or {}).rangeFeet or 150, upkeep=(objects.container or {}).magickaPerSecond or 3, name='container' },
}

for id, profile in pairs(balance.magicCasting.spells) do
    if profile.type == 'channel' and profile.channelInterface == 'RequiemDetectChannel' then
        local def = profile.channel
        providers[id] = { spellId=id, effectId=def.effectId, magnitude=def.magnitude,
            name=id, channel=def, animationProfile=profile.animationProfile, requireSpellStance=profile.requireSpellStance }
    end
end

local activeProvider = nil
local activeCastSource = nil
local requested = false
local applied = 0.0
local ownedEffectId = nil
local ownedNative = false
local combatWindow = nil
local spentMagicka = 0
local activeEmpowered=false
local upkeepMultiplier=1
local healingXp=false
local staffPaidSeconds=0
local pendingTouchTarget=nil
local activeTouchTarget=nil
local touchSequence=0
local activeTouchToken=nil

local function validTouchTarget(target)
    if not target or target==self.object then return false end
    local ok,valid=pcall(function()
        local sameSpace=target.cell==self.cell or (self.cell and self.cell.isInSameSpace
            and self.cell:isInSameSpace(target.cell))
        return types.Actor.objectIsInstance(target) and sameSpace
            and restorationHealing.canReceiveHealing(target)
            and (target.position-self.position):length()<=balance.magicCasting.touchRange
    end)
    return ok and valid==true
end

local function aimedTouchTarget()
    local ok,target=pcall(function()
        local from=camera.getPosition()
        local direction=camera.viewportToWorldVector(util.vector2(.5,.5)):normalize()
        local ray=nearby.castRay(from,from+direction*balance.magicCasting.targeted.range,
            {ignore=self.object})
        return ray and ray.hitObject
    end)
    if ok and validTouchTarget(target) then return target end
end

local function clearTouchPreparation() pendingTouchTarget=nil end

local function number(v, fallback) v=tonumber(v); if v==nil then return fallback or 0 end; return v end

local function validScrollSource(source, providerName)
    if type(source)~='table' or source.kind~='scroll' then return false end
    local p=providers[providerName]
    local scroll=scrollRules.byRecord(source.recordId)
    -- Four Detect providers have short routing aliases; the paid source maps
    -- to their canonical spell, just like full-ID shared channel providers.
    if not p or not scroll or scroll.castType~='channel'
        or source.recordId~=scroll.recordId or p.spellId~=scroll.spellId then return false end
    local api=I.RequiemChannelScrolls
    if not api or type(api.isActiveSource)~='function' then return false end
    local ok,active=pcall(api.isActiveSource,source)
    return ok and active==true
end

local function isStaffSource(source)
    return type(source)=='table' and source.kind=='staff'
end
local function isItemSource(source)
    return type(source)=='table' and source.kind=='enchantedItem'
end
local function chargeApi(source)
    if isStaffSource(source) then return I.RequiemStaffCasting end
    if isItemSource(source) then return I.RequiemChannelScrolls end
end

local function validExternalSource(source, providerName)
    if isItemSource(source) then
        local p=providers[providerName]
        local api=chargeApi(source)
        if not p or not api or type(api.getProfile)~='function'
            or type(api.isActiveSource)~='function' or type(api.consumePaidTime)~='function' then return false end
        local ok,def,active=pcall(function() return api.getProfile(source),api.isActiveSource(source) end)
        return ok and type(def)=='table' and def.recordId==source.recordId
            and def.castType=='channel' and def.spellId==p.spellId and active==true
    end
    if not isStaffSource(source) then return validScrollSource(source,providerName) end
    local p=providers[providerName]
    local api=I.RequiemStaffCasting
    -- The paid item owner authenticates the exact held source AND spell ID;
    -- native utilities share the same contribution/cleanup owner as streams.
    if not p or not p.channel or not (p.channel.stream or p.channel.movement or p.channel.nativeEffect) or not api
        or type(api.isActiveSource)~='function' or type(api.consumePaidTime)~='function'
        or type(api.onChannelStopped)~='function' then return false end
    local ok,active=pcall(api.isActiveSource,source,p.spellId)
    return ok and active==true
end

local function modifyEffect(effectId, delta)
    local effects = Actor.activeEffects(self)
    if not effects then return false end
    local ok, err = pcall(function() effects:modify(delta, effectId) end)
    if not ok then if requiemDebugEnabled() then print(TAG .. ' EFFECT ERROR | ' .. tostring(err)) end; return false end
    return true
end

local function clearDedicatedEffects()
    local effects = Actor.activeEffects(self)
    if not effects then return end
    for _, p in pairs(providers) do
        if not p.channel or not p.channel.nativeEffect then
            local ok, effect = pcall(function() return effects:getEffect(p.effectId) end)
            local mag = ok and effect and math.max(0, number(effect.magnitude,0)) or 0
            if mag > 0 then pcall(function() effects:modify(-mag, p.effectId) end) end
        end
    end
end

local function animationStart(profile, prepared, empowered, spellId)
    local api=I.RequiemChannelAnimation
    if not api or type(api.start)~='function' then return false end
    local castProfile=balance.magicCasting.spells[spellId]
    local mode=prepared and castProfile and castProfile.masterRitual and castProfile.animationHand=='both'
        and 'channelPrepared' or empowered and 'channelEmpowered' or nil
    local ok,result=pcall(api.start,profile or 'detect',nil,prepared,mode)
    return ok and result~=false
end
local function animationStop(reason, finish)
    if I.RequiemChannelAnimation and type(I.RequiemChannelAnimation.stop)=='function' then pcall(I.RequiemChannelAnimation.stop,reason or 'detect-stop',finish~=false) end
end

local function log(p, message)
    if p and p.channel and requiemDebugEnabled() then
        print('[Requiem:' .. p.channel.logTag .. '] ' .. message)
    end
end
local function inCombat()
    if actorCaster then return I.AI and next(I.AI.getTargets('Combat') or {})~=nil end
    local threat = I.RequiemThreat
    return threat and (threat.isInCombat() or threat.isEngineCombat()) or false
end
local function skillValue(movement, spellId, castSource)
    if isItemSource(castSource) then
        local def=require('scripts.Requiem.channel_item_profiles').byRecord(castSource.recordId)
        assert(def and def.spellId==spellId,'Unauthenticated channel item power')
        return def.effectiveSkill
    end
    if isStaffSource(castSource) then castSource=nil end
    return scrollRules.skillValue(spellId, castSource, function()
        if self.type and self.type==types.Creature then return types.Creature.record(self).magicSkill end
        return types.NPC.stats.skills[movement.skill](self).base
    end)
end
local function refreshMovement()
    if I.RequiemMovement and I.RequiemMovement.refresh then pcall(I.RequiemMovement.refresh) end
end
local function removeOwned()
    if applied > 0 and ownedEffectId then
        if not modifyEffect(ownedEffectId, -applied) then return false end
    end
    applied=0; ownedEffectId=nil; ownedNative=false
    return true
end
local function stop(reason)
    local p = activeProvider
    local source=activeCastSource
    local staffMode=isStaffSource(source)
    if activeTouchTarget and activeTouchToken then
        pcall(function() activeTouchTarget:sendEvent('RequiemRestorationTouchStop',
            {caster=self.object,token=activeTouchToken}) end)
    end
    activeTouchTarget=nil;activeTouchToken=nil;clearTouchPreparation()
    if p and p.channel and p.channel.stream then stream.stop(reason) end
    removeOwned()
    if p and not staffMode then animationStop(reason or 'release', true) end
    if p and p.channel then
        if not staffMode then castVfx.stop(reason) end
        log(p, string.format('STOP | reason=%s | spent=%.3f | grossUpkeep=true', tostring(reason), spentMagicka))
    elseif p and (life.debugLogging==true or objects.debugLogging==true) and requiemDebugEnabled() then
        print(TAG .. ' STOP | provider='..p.name..' | reason='..tostring(reason))
    end
    activeProvider=nil; activeCastSource=nil; requested=false; combatWindow=nil
    healingXp=false
    if p and staffMode then
        local api=I.RequiemStaffCasting
        if api and type(api.onChannelStopped)=='function' then pcall(api.onChannelStopped,source,reason) end
    elseif p and (p.channel or source) and I.RequiemCastingController and I.RequiemCastingController.channelStopped then
        I.RequiemCastingController.channelStopped(p.spellId,reason)
    end
    refreshMovement()
end

local function canStart(providerName, acquire, castSource)
    if castingStatus.blocksMagic(self) then return false end
    local p = providers[providerName]
    if not p then return false end
    if not castSource and not require('scripts.Requiem.spell_cast_profiles').hasRequiredHands(
        balance.magicCasting.spells[p.spellId],self) then return false,'CastingControllerFreeHandsRequired' end
    if not isStaffSource(castSource) and castingStatus.blocksSpell(self,castSource) then return false,'IllusionSilenceCastingBlocked' end
    if p and p.channel and p.channel.healingPerSecond
        and not restorationHealing.canReceiveHealing(self) then
        return false,'RestorationHealingLivingOnly'
    end
    if p and p.channel and p.channel.touchTarget then
        local target=activeProvider==p and activeTouchTarget or pendingTouchTarget
        if acquire or (not target and activeProvider~=p) then
            target=aimedTouchTarget()
            pendingTouchTarget=target
        end
        if not validTouchTarget(target) then
            clearTouchPreparation()
            return false,'RestorationHealingTouchTargetRequired'
        end
    end
    if p and p.channel and p.channel.maxWaterDepth then
        local cell = self.cell
        if not cell or not cell.hasWater then return true end
        -- Deliberately permissive feet-depth limit, independent of pose,
        -- swimming state, camera and breathing effects.
        local ok, depth = pcall(function()
            return channelRules.waterDepth(self.position.z, cell.waterLevel)
        end)
        if not ok or depth ~= depth then return false, 'ChannelWaterStateUnavailable' end
        if depth > p.channel.maxWaterDepth then
            return false, 'ChannelWaterTooDeep', string.format('depth=%.1f | limit=%.1f', depth, p.channel.maxWaterDepth)
        end
    end
    return true
end

local function start(providerName, reason, options)
    local p=providers[providerName]
    if not p then return false end
    local source=options and options.castSource
    if source~=nil and not validExternalSource(source,providerName) then return false end
    local externalMode=source~=nil
    local staffMode=isStaffSource(source)
    if p.channel and p.channel.stream and balance.destructionStreams.ownedDelivery.enabled ~= true then
        return false
    end
    local castTarget=actorCaster and options and options.target
    if actorCaster and p.channel and (p.channel.touchTarget or p.channel.stream)
        and (not castTarget or not castTarget:isValid()) then return false end
    if castTarget and p.channel and p.channel.touchTarget then pendingTouchTarget=castTarget end
    local allowed, reasonKey = canStart(providerName,nil,source)
    if not allowed then if reasonKey then ui.showMessage(L(reasonKey)) end;return false end
    local preparedTarget=p.channel and p.channel.touchTarget and pendingTouchTarget or nil
    if activeProvider then stop('provider-switch') end
    -- The stop callback can release a newer controller/source owner. Never
    -- apply a consumed scroll after that source was canceled while switching.
    if externalMode and not validExternalSource(source,providerName) then return false end
    if not staffMode and castingStatus.blocksSpell(self,source) then return false end
    if preparedTarget then pendingTouchTarget=preparedTarget end
    if not removeOwned() or not Actor.canMove(self) then return false end
    -- An authenticated source owns the stance contract, including native
    -- Nothing after removal of the last selected scroll. Ordinary spells keep
    -- their original Spell-only gate.
    if not externalMode and p.requireSpellStance and Actor.getStance(self) ~= Actor.STANCE.Spell then return false end
    if not externalMode then
        local stat=Actor.stats.dynamic.magicka(self)
        if not stat or number(stat.current,0)<=0.001 then ui.showMessage(L('DetectChannelNoMagickaMessage')); return false end
        if p.channel and not costRules.getChannelCost(p.spellId,(p.channel.upkeepPerSecond or p.channel.outOfCombatDrainPerSecond)) then return false end
    end
    local perks=I.RequiemActorPerks or I.RequiemPerks
    local profile=balance.magicCasting.spells[p.spellId]
    local empowered=profile and profile.empowered
    activeEmpowered=not externalMode and p.channel and profile and profile.channelEmpowered==true and options
        and options.empowered==true and empowered and empowered.enabled==true
        and perks and perks.isActive and perks.isActive(empowered.requiredPerk)==true or false
    upkeepMultiplier=activeEmpowered and
        (empowered.upkeepMultiplier or (p.channel.stream
            and balance.destructionStreams.empoweredUpkeepMultiplier) or 1) or 1
    local prepaid=0
    if chargeApi(source) and not (p.channel and p.channel.stream) then
        prepaid=chargeApi(source).consumePaidTime(source)
        if type(prepaid)~='number' or prepaid~=prepaid or prepaid<=0 or prepaid==math.huge then return false end
    end
    local mag=math.max(1,number(p.magnitude,150))
    if not modifyEffect(p.effectId,mag) then return false end
    spentMagicka = 0
    staffPaidSeconds=prepaid
    healingXp=false
    activeProvider=p; applied=mag; ownedEffectId=p.effectId; requested=true
    activeCastSource=externalMode and {kind=source.kind,token=source.token,recordId=source.recordId} or nil
    if p.channel and p.channel.touchTarget then
        activeTouchTarget=pendingTouchTarget
        clearTouchPreparation()
        touchSequence=touchSequence+1
        activeTouchToken=touchSequence
    end
    ownedNative=actorCaster or (p.channel and p.channel.nativeEffect==true) or false
    -- The authenticated staff owner keeps its weapon pose and validates it on
    -- every source check; spell/scroll hand animations must not replace it.
    local animated=actorCaster or staffMode or animationStart(p.animationProfile, reason == 'channel-prepared',activeEmpowered,p.spellId)
    if (p.channel or externalMode) and not animated then stop('animation-unavailable'); return false end
    if p.channel then
        combatWindow = { combat = not p.channel.upkeepPerSecond and inCombat() or false, grace = 0 }
        if not staffMode then
            if reason == 'channel-prepared' then castVfx.maintainHands(p.spellId)
            else castVfx.start(p.spellId) end
        end
        local move = p.channel.movement
        local skill = move and skillValue(move,p.spellId,activeCastSource) or 0
        local ratio = move and channelRules.speedMultiplier(move, skill) or 1
        local rate = p.channel.upkeepPerSecond or (combatWindow.combat and p.channel.combatDrainPerSecond or p.channel.outOfCombatDrainPerSecond)
        log(p, string.format('START | skill=%.2f | speed=%.3f | combat=%s | drain=%.3f/s',
            skill, ratio, tostring(combatWindow.combat), externalMode and 0 or costRules.getChannelCost(p.spellId,rate*upkeepMultiplier)))
        if p.channel.stream and not stream.start(p.spellId,activeEmpowered,activeCastSource,castTarget) then
            stop('stream-delivery-unavailable')
            return false
        end
        if I.RequiemSpellNoise then I.RequiemSpellNoise.emitCast(p.channel.noiseSpellId or p.spellId, activeEmpowered) end
        refreshMovement()
    elseif I.RequiemMaintainedSelfBuff then
        I.RequiemMaintainedSelfBuff.onCast(p.spellId)
    end
    if not p.channel and (life.debugLogging==true or objects.debugLogging==true) then if requiemDebugEnabled() then print(string.format('%s START | provider=%s | range=%.1fft | upkeep=%.1f/s | reason=%s',TAG,p.name,mag,number(p.upkeep,0),tostring(reason))) end end
    return true
end

local function setExternalActive(value, reason, providerName, options)
    if value==true then requested=true; return start(tostring(providerName or ''),reason,options) end
    local source=options and options.castSource
    if source~=nil then
        -- A stale staff release/payment callback must not stop a newer spell
        -- or another staff channel. Stopping needs identity, not current held
        -- authorization: release itself may already have invalidated it.
        if type(source)~='table' or not activeCastSource or source.kind~=activeCastSource.kind
            or source.token~=activeCastSource.token or source.recordId~=activeCastSource.recordId
            or not activeProvider or activeProvider.name~=providerName then return false end
    end
    requested=false
    if activeProvider then stop(reason or 'release') end
    return true
end

local function onUpdate(dt)
    if isItemSource(activeCastSource)
        and (core.isWorldPaused() or (I.UI and I.UI.getMode and I.UI.getMode()~=nil)) then
        stop('item-menu');return
    end
    if core.isWorldPaused() then return end
    if not activeProvider then removeOwned(); return end
    if not activeCastSource and activeProvider.requireSpellStance
        and Actor.getStance(self) ~= Actor.STANCE.Spell then stop('stance'); return end
    if not canStart(activeProvider.name,nil,activeCastSource) then stop('environment'); return end
    if balance.magicCasting.enabled==false then stop('disabled'); return end
    local sourceValid
    if activeCastSource then sourceValid=validExternalSource(activeCastSource,activeProvider.name)
    elseif actorCaster then sourceValid=requested
    else
        local selected = Actor.getSelectedSpell(self)
        sourceValid=selected and selected.id==activeProvider.spellId
    end
    if Actor.isDead(self) or not Actor.canMove(self) or not sourceValid then stop('interrupt'); return end
    local animation=I.RequiemChannelAnimation
    local staffMode=isStaffSource(activeCastSource)
    if activeCastSource and not staffMode then
        local ok,active=false,false
        if animation and type(animation.isActive)=='function' then ok,active=pcall(animation.isActive) end
        if not ok or active~=true then stop('animation-interrupt'); return end
    elseif not actorCaster and not staffMode and activeProvider.channel and animation and not animation.isActive() then
        stop('animation-interrupt'); return
    end
    dt=math.max(0,number(dt,0))
    local cost=0
    local p=activeProvider
    local paymentApi=chargeApi(activeCastSource)
    if paymentApi and not (p.channel and p.channel.stream) then
        local staff,staffProfiles
        if isItemSource(activeCastSource) then staff=paymentApi.getProfile(activeCastSource)
        else
            staffProfiles=require('scripts.Requiem.staff_profiles')
            staff=staffProfiles.byRecord(activeCastSource.recordId)
        end
        if not staff and staffMode then
            -- An approved coated/tempered instance retains its original timing.
            local original=require('scripts.Requiem.smithing_upgrade_cache').originalRecordId(activeCastSource.recordId)
            staff=original and staffProfiles.byRecord(original)
        end
        if not staff then stop('staff-source-unavailable');return end
        if staffPaidSeconds<=(staff.chargeInterval or staff.tickSeconds) then
            local ok,paid=pcall(paymentApi.consumePaidTime,activeCastSource)
            if not ok or type(paid)~='number' or paid~=paid or paid<0 or paid==math.huge then
                stop('staff-payment-unavailable');return
            end
            staffPaidSeconds=staffPaidSeconds+paid
        end
        if staffPaidSeconds+0.000001<dt then stop('staff-unpaid');return end
        staffPaidSeconds=math.max(0,staffPaidSeconds-dt)
    end
    if p.channel and not staffMode then castVfx.maintainHands() end
    if not activeCastSource then
        local stat=Actor.stats.dynamic.magicka(self)
        if not stat then stop('missing-magicka'); return end
        if p.channel then
            if p.channel.upkeepPerSecond then
                local rate = costRules.getChannelCost(p.spellId,p.channel.upkeepPerSecond*upkeepMultiplier)
                if not rate then stop('missing-cost'); return end
                cost = rate * dt
            else
                local combat = inCombat()
                if combat and not combatWindow.combat then
                    log(p, string.format('COMBAT_ENTER | grace=%.2fs', p.channel.combatGraceSeconds))
                end
                local oocTime, combatTime, transition = channelRules.upkeepWindow(combatWindow, combat, dt, p.channel.combatGraceSeconds)
                local multiplier = costRules.getChannelCost(p.spellId,1)
                if not multiplier then stop('missing-cost'); return end
                local oocRate = multiplier*p.channel.outOfCombatDrainPerSecond
                local combatRate = multiplier*p.channel.combatDrainPerSecond
                cost = oocRate * oocTime + combatRate * combatTime
                if transition=='COMBAT_DRAIN' or transition=='COMBAT_EXIT' then
                    log(p, string.format('%s | drain=%.3f/s',transition,combat and combatRate or oocRate))
                end
            end
        else
            local rate=costRules.getChannelCost(p.spellId,math.max(0,number(p.upkeep,0)))
            if not rate then stop('missing-cost'); return end
            cost=rate*dt
        end
        local current=math.max(0,number(stat.current,0))
        if current<=0 or (cost>0 and current<=cost) then
            if p.channel then spentMagicka = spentMagicka + current end
            stat.current=0; ui.showMessage(L('DetectChannelNoMagickaMessage')); stop('magicka'); return
        end
        stat.current=current-cost
    end
    if p.channel and p.channel.stream then
        if staffMode then
            -- GLOBAL payment acknowledgements create this credit. Real frame
            -- time advances existing flight; only paid time emits new segments.
            local ok,paid=pcall(I.RequiemStaffCasting.consumePaidTime,activeCastSource)
            if not ok or type(paid)~='number' or paid~=paid or paid<0 or paid==math.huge then
                stop('staff-payment-unavailable');return
            end
            stream.update(dt,paid)
        else stream.update(dt) end
    end
    if p.channel and p.channel.healingPerSecond then
        local perks=I.RequiemActorPerks or I.RequiemPerks
        local power=restorationPerks.snapshot(self,function(id)
            return perks and perks.isActive and perks.isActive(id)==true
        end)
        local magnitudeMultiplier=activeEmpowered and
            number(balance.magicCasting.spells[p.spellId].empowered.magnitudeMultiplier,1) or 1
        local amount=p.channel.healingPerSecond*power.healingMultiplier*magnitudeMultiplier*dt
        local restored,stamina=0,0
        if p.channel.touchTarget then
            local ok=pcall(function() activeTouchTarget:sendEvent('RequiemRestorationTouchTick',
                {caster=self.object,token=activeTouchToken,
                    amount=amount,respiteEnabled=power.respiteEnabled}) end)
            if not ok then stop('target-unavailable');return end
        else
            restored,stamina=restorationHealing.apply(self,amount,power.respiteEnabled)
        end
        if (restored>0 or stamina>0) and not healingXp then
            healingXp=true
            if I.SkillProgression then I.SkillProgression.skillUsed('restoration',{
                useType=I.SkillProgression.SKILL_USE_TYPES.Spellcast_Success}) end
        end
    end
    if p.channel then spentMagicka = spentMagicka + cost end
end

local function reset(data)
    -- ActiveEffect modifiers survive saves. Restore only OUR native contribution;
    -- never clear Levitate from unrelated vanilla spells, potions or scrolls.
    if type(data)=='table' then
        applied=number(data.applied,0); ownedEffectId=data.nativeEffectId; ownedNative=ownedEffectId~=nil
    end
    stream.reset(data and data.stream)
    stop('reset')
    clearTouchPreparation()
    if not actorCaster then clearDedicatedEffects() end
end
local function movementProfile()
    if isItemSource(activeCastSource) and not validExternalSource(activeCastSource,activeProvider.name) then return nil end
    local def=activeProvider and activeProvider.channel
    local move=def and def.movement
    if not move then return nil end
    return { mode=move.mode,
        multiplier=channelRules.speedMultiplier(move,skillValue(move,activeProvider.spellId,activeCastSource)) }
end
local function preview(id)
    local def=channelRules.definition(id)
    if not def then return nil end
    if def.upkeepPerSecond then
        local profile=balance.magicCasting.spells[id]
        local empowered=profile and profile.channelEmpowered and profile.empowered
        local healingEmpowered=def.healingPerSecond and empowered and empowered.enabled==true
        local streamDef=def.stream and balance.destructionStreams.spells[id]
        local secondaryKey
        if streamDef then
            if balance.magicCasting.spells[id].masterRitual then secondaryKey=nil
            elseif streamDef.hitscan then secondaryKey=streamDef.secondaryKey
            else
                secondaryKey=(streamDef.element=='fire' and balance.destructionStreams.burningEnabled and 'StreamBurnMechanics')
                    or (streamDef.element=='frost' and 'StreamFrostMechanics')
                    or (streamDef.element=='shock' and 'StreamShockMechanics')
            end
        end
        return {mechanicsKey=def.mechanicsKey, upkeep=costRules.getChannelCost(id,def.upkeepPerSecond),
            preparation=balance.magicCasting.spells[id].prepareTime,
            range=def.touchTarget and balance.magicCasting.touchRange or def.range,
            dps=def.healingPerSecond or def.dps,
            empoweredHealingDps=healingEmpowered and def.healingPerSecond
                *number(empowered.magnitudeMultiplier,1) or nil,
            empoweredHealingUpkeep=healingEmpowered and costRules.getChannelCost(id,
                def.upkeepPerSecond*number(empowered.upkeepMultiplier,1)) or nil,
            secondaryKey=secondaryKey,
            empoweredMechanicsKey=streamDef and streamDef.empoweredMechanicsKey,
            burnDps=streamDef and streamDef.burnDps or balance.destructionStreams.burnDps,
            burnDuration=streamDef and streamDef.burnDuration or balance.destructionStreams.burnDuration,
            resourceDps=streamDef and (streamDef.resourceDps or (streamDef.hitscan and 0))
                or balance.destructionStreams.resourceDps,
            empoweredResourceDps=streamDef and balance.magicCasting.spells[id].empowered.enabled
                and (streamDef.resourceDps or 0)
                *balance.destructionStreams.empoweredDamageMultiplier or nil,
            expertHitscan=streamDef and streamDef.hitscan==true,
            resourceEffect=streamDef and streamDef.resourceEffect or nil,
            empoweredDps=def.stream and balance.magicCasting.spells[id].empowered.enabled
                and def.dps*balance.destructionStreams.empoweredDamageMultiplier or nil,
            empoweredUpkeep=def.stream and balance.magicCasting.spells[id].empowered.enabled
                and costRules.getChannelCost(id,def.upkeepPerSecond*balance.destructionStreams.empoweredUpkeepMultiplier) or nil}
    end
    return { mechanicsKey=def.mechanicsKey, outOfCombat=costRules.getChannelCost(id,def.outOfCombatDrainPerSecond),
        combat=costRules.getChannelCost(id,def.combatDrainPerSecond), grace=def.combatGraceSeconds,
        speed=def.movement and channelRules.speedMultiplier(def.movement,skillValue(def.movement,id)) }
end

local function touchApplied(data)
    if activeTouchTarget and data and data.token==activeTouchToken
        and data.target==activeTouchTarget and not healingXp then
        healingXp=true
        if I.SkillProgression then I.SkillProgression.skillUsed('restoration',{
            useType=I.SkillProgression.SKILL_USE_TYPES.Spellcast_Success}) end
    end
end

return {
    interfaceName='RequiemDetectChannel',
    interface={version=4,getActiveSelfSpell=function()
        local p=activeProvider
        if p and not (p.channel and (p.channel.stream or p.channel.touchTarget)) then return p.spellId end
    end,canStart=canStart,cancelPreparation=clearTouchPreparation,getMovementProfile=movementProfile,getPreview=preview,setExternalActive=setExternalActive,isActive=function() return activeProvider~=nil end,getProvider=function() return activeProvider and activeProvider.name or nil end},
    eventHandlers={RequiemRestorationTouchApplied=touchApplied,RequiemStreamHit=stream.hit,RequiemStreamFailed=function()stop('stream-unavailable');ui.showMessage(L('TargetedSpellProjectileUnavailable'))end},
    engineHandlers={onInit=reset,onLoad=reset,onInactive=function()stop('inactive')end,onUpdate=onUpdate,
        onSave=function()local data=ownedNative and {nativeEffectId=ownedEffectId,applied=applied} or {};data.stream=stream.save();return data end},
}
