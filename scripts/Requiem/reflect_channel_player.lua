---@omw-context player npc creature
-- Requiem-owned Mirror/Ward channel. Native Reflect is never granted.
-- One local owner per eligible actor. Player preparation stays in the casting
-- controller; NPC/Creature spell activation is explicit until combat AI exists.

local self = require('openmw.self')
local types = require('openmw.types')
local wardActorRules=require('scripts.Requiem.ward_actor_rules')
-- This file is registered for CREATURE, including animals. Do not construct
-- channels, load spell/equipment catalogs or poll anything for those actors.
if not wardActorRules.isEligible(self) then
    local function no()return false end
    local function zero()return 0 end
    return {interfaceName='RequiemReflectChannel',interface={version=5,
        isActive=no,isRequested=no,getWardBreakLockout=zero,getPhysicalDamageReductionPercent=zero,
        getProvider=function()return 'reflect'end,getPreview=function()return nil end,setExternalActive=no},
        engineHandlers={},eventHandlers={}}
end

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local animation = require('openmw.animation')
local core = require('openmw.core')
local I = require('openmw.interfaces')
local util = require('openmw.util')
local vfs = require('openmw.vfs')
local balance = require('scripts.Requiem.balance_config')
local castingStatus=require('scripts.Requiem.casting_status_rules')

local Actor = types.Actor
local Player = types.Player
local isPlayer = wardActorRules.isPlayer(self)
-- Input, camera and UI are unavailable in NPC/Creature local scripts.
local async = isPlayer and require('openmw.async') or nil
local camera = isPlayer and require('openmw.camera') or nil
local input = isPlayer and require('openmw.input') or nil
local ui = isPlayer and require('openmw.ui') or nil
local cfg = balance.reflectChannel or {}
local testCfg = cfg.testBootstrap or {}
local TAG = '[Requiem:ReflectChannel]'
local L = core.l10n('Requiem')
local active = false
local lastSentActive = false
local insufficientShown = false
local fightingBlocked = false
local fightingWasEnabled = true
local useActionBound = false
local reflectVfxActive = false
local REFLECT_VFX_LEFT = 'requiem_reflect_channel_left'
local REFLECT_VFX_RIGHT = 'requiem_reflect_channel_right'
local REFLECT_VFX_HEAD = 'requiem_reflect_head'
local REFLECT_VFX_MYST_LEFT = 'requiem_reflect_myst_left'
local REFLECT_VFX_MYST_RIGHT = 'requiem_reflect_myst_right'
local headVfxActive = false
local headVfxMode = nil
local mysticHandsActive = false
local handSustainMode = nil
local wardBreakLockout = 0.0
local wardBreakStaggerTimer = 0.0
local wardBreakStaggerGroup = nil

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback or 0 end
    return v
end

local externalRequested = false
local requestedProvider = 'reflect'
local currentProvider = 'reflect'

local wardProfiles=require('scripts.Requiem.ward_profiles')
local costRules=require('scripts.Requiem.magic_cost_rules')
local castSnapshot
local activeStaffSource
local activeBlockingSource
local blockingSources=require('scripts.Requiem.blocking_ward_sources')
local staffPaidTime=0
local requestedEmpowered=false
local nativeChannelPose=false
local nativeFingerHold
local function showMessage(key)
    if isPlayer then ui.showMessage(L(key)) end
end
local function eligibleActor()
    return wardActorRules.isEligible(self)
end
local function actorCanMaintain()
    if not eligibleActor() or self.enabled == false then return false end
    local ok, value=pcall(function()return not Actor.isDead(self) and Actor.canMove(self)end)
    return ok and value == true
end
local function mysticismSkill()
    if types.Creature and types.Creature.objectIsInstance then
        local ok, creature=pcall(types.Creature.objectIsInstance,self)
        if ok and creature then
            local got,record=pcall(types.Creature.record,self)
            return math.max(0,number(got and record and record.magicSkill,0))
        end
    end
    local skills=types.NPC and types.NPC.stats and types.NPC.stats.skills
    local ok,stat=pcall(function()return skills and skills.mysticism and skills.mysticism(self)end)
    return math.max(0,number(ok and stat and stat.modified,number(ok and stat and stat.base,0)))
end
local function staffProfile(provider)
    if provider=='hasedoki' or provider=='chrysamere' or provider=='bitterMercy' then return balance.staffTest[provider] end
end
local function snapshot(provider,empowered)
    if staffProfile(provider) or wardProfiles.isBlockingProvider(provider) then return wardProfiles.snapshot(provider,0,false,false) end
    local skill=mysticismSkill()
    local perks=I.RequiemActorPerks or I.RequiemPerks
    local perk=perks and perks.isActive and perks.isActive('requiem.mysticism.improved_wards')==true
    local result=wardProfiles.snapshot(provider,skill,perk,empowered)
    result.baseUpkeep=result.upkeep
    result.upkeep=costRules.getChannelCost(wardProfiles.definition(provider).selectorSpellId,result.baseUpkeep)
    return result
end
local function normalizeProvider(provider) return wardProfiles.provider(provider) end
local function activeProfile()return wardProfiles.definition(currentProvider)end

local function sameBlockingSource(a,b)
    return a and b and a.provider==b.provider and a.object==b.object and a.slot==b.slot
        and a.recordId==b.recordId and a.enchantmentId==b.enchantmentId
end
local function blockingReady(source)
    local guard=I.RequiemGuard
    if not guard or type(guard.isWardReady)~='function' then return false end
    local ok,ready=pcall(guard.isWardReady,source)
    if not ok or ready~=true then return false end
    local gui=isPlayer and I.UI
    if gui and type(gui.getMode)=='function' then
        local modeOk,mode=pcall(gui.getMode)
        if not modeOk or mode~=nil then return false end
    end
    return true
end
local function validBlockingSource(source)
    if not source or not blockingReady(source) then return false end
    return sameBlockingSource(source,blockingSources.validate(self,source))
end

local function validStaffSource(source,provider)
    local profile=staffProfile(provider)
    local api=I.RequiemStaffCasting
    if not profile or type(source)~='table' or source.kind~='staff' or not api
        or type(api.isActiveSource)~='function' or type(api.consumePaidTime)~='function'
        or type(api.onChannelStopped)~='function' then return false end
    local ok,valid=pcall(api.isActiveSource,source,profile.spellId)
    return ok and valid==true
end
local function staffStopped(source,reason)
    local api=I.RequiemStaffCasting
    if source and api and api.onChannelStopped then pcall(api.onChannelStopped,source,reason) end
end
local function takeStaffCredit(source)
    local ok,seconds=pcall(I.RequiemStaffCasting.consumePaidTime,source)
    return ok and type(seconds)=='number' and seconds>0 and seconds<math.huge and seconds or 0
end

local function reflectVisualCfg()
    return type(cfg.visuals) == 'table' and cfg.visuals or {}
end

local function magicEffectRecord(effectId)
    local ok, rec = pcall(function()
        return core.magic.effects.records[string.lower(tostring(effectId or ''))]
    end)
    if ok then return rec end
    return nil
end

local function resolveReflectVisualEffect()
    local vcfg = reflectVisualCfg()
    local candidates = { vcfg.effectId or 'reflect' }
    if type(vcfg.fallbackEffectIds) == 'table' then
        for _, id in ipairs(vcfg.fallbackEffectIds) do candidates[#candidates + 1] = id end
    end
    for _, id in ipairs(candidates) do
        local rec = magicEffectRecord(id)
        if rec then return rec, tostring(id) end
    end
    return nil, nil
end

local function resolveStaticModel(recordId)
    if not recordId or tostring(recordId) == '' then return nil end
    local ok, rec = pcall(types.Static.record, tostring(recordId))
    if ok and rec and rec.model and tostring(rec.model) ~= '' then return tostring(rec.model) end
    return nil
end

local function resolveHandsModel()
    local vcfg = reflectVisualCfg()
    local staticId = tostring(vcfg.handStaticId or 'VFX_Hands')
    return resolveStaticModel(staticId) or staticId
end

local function isThirdPersonCamera()
    if not isPlayer then return true end
    local ok, mode = pcall(camera.getMode)
    if not ok then return false end
    return mode == camera.MODE.ThirdPerson
        or mode == camera.MODE.Preview
        or mode == camera.MODE.Vanity
end

local function removeActorVfx(id)
    -- Offscreen actor scripts can be initialized or restored without a skeleton.
    if animation.hasAnimation and not animation.hasAnimation(self) then return end
    pcall(animation.removeVfx, self, id)
end

local function removeHeadVfx()
    removeActorVfx(REFLECT_VFX_HEAD)
    headVfxActive = false
    headVfxMode = nil
end

local function removeMysticHandVfx()
    removeActorVfx(REFLECT_VFX_MYST_LEFT)
    removeActorVfx(REFLECT_VFX_MYST_RIGHT)
    mysticHandsActive = false
end

local function removeSustainHands()
    removeActorVfx(REFLECT_VFX_LEFT)
    removeActorVfx(REFLECT_VFX_RIGHT)
    removeMysticHandVfx()
    handSustainMode = nil
end

local function removeReflectVfx()
    removeSustainHands()
    removeHeadVfx()
    reflectVfxActive = false
end

local function addActorVfxModel(bone, vfxId, model, particle, loop, transform)
    if not model or tostring(model) == '' then return false end
    local options = {
        loop = loop ~= false,
        boneName = bone,
        vfxId = vfxId,
        useAmbientLight = true,
        transform = transform,
    }
    if particle and tostring(particle) ~= '' then
        options.particleTextureOverride = tostring(particle)
    end
    local ok, err = pcall(animation.addVfx, self, tostring(model), options)
    if cfg.debugLogging == true and not ok then
        if requiemDebugEnabled() then print(TAG .. ' VFX ATTACH FAILED | bone=' .. tostring(bone)
            .. ' | model=' .. tostring(model) .. ' | ' .. tostring(err)) end
    end
    return ok == true
end

local function addActorVfx(bone, vfxId, particle, loop)
    return addActorVfxModel(bone, vfxId, resolveHandsModel(), particle, loop)
end

local function firstExistingBone(candidates)
    for _, bone in ipairs(candidates or {}) do
        local ok, has = pcall(animation.hasBone, self, bone)
        if ok and has then return bone end
    end
    return nil
end

local function resolveParticleForEffect(effectId, fallback)
    local rec = magicEffectRecord(effectId)
    local particle = rec and rec.particle or nil
    if particle and tostring(particle) ~= '' then
        return tostring(particle), tostring(effectId)
    end
    return fallback or '', nil
end

local function resolveSustainAuraVisual(primaryParticle)
    local vcfg = reflectVisualCfg()
    local effect, effectId = resolveReflectVisualEffect()
    if not effect then return nil, tostring(primaryParticle or ''), 'none', '' end

    -- v0.96z81ef: the large purple Mysticism hit visual becomes the sustained
    -- channel indicator.  Do NOT use Mark.castStatic here: that produced the
    -- unrelated red/orange body effect seen in the previous prototype.
    local staticId = effect.hitStatic
    if not staticId or tostring(staticId) == '' then staticId = effect.castStatic end
    local model = resolveStaticModel(staticId)
    local particle = effect.particle
    if not particle or tostring(particle) == '' then particle = primaryParticle end
    return model, tostring(particle or ''), tostring(effectId or 'reflect'), tostring(staticId or '')
end

local function ensureHeadVfx(primaryParticle)
    local vcfg = reflectVisualCfg()
    if not active or vcfg.sustainAura == false or not isThirdPersonCamera() then
        if headVfxMode ~= nil then removeHeadVfx() end
        return false
    end

    -- v0.96z81em / OpenMW 0.51 compatibility:
    -- animation.addVfx has no transform/autoTransform options in 0.51, so the
    -- old local offset was silently ignored.  The large third-person aura is
    -- now owned by the GLOBAL script and spawned in world space at an exact
    -- position through world.vfx.spawn.  Keep this function as the local visual
    -- state gate only; hand VFX remain actor-attached.
    if headVfxMode ~= 'world' then
        removeHeadVfx()
        headVfxMode = 'world'
        headVfxActive = false
        if cfg.debugLogging == true then
            if requiemDebugEnabled() then print(TAG .. ' VFX SUSTAIN AURA | mode=world-space-0.51 | owner=global | active=true') end
        end
    end
    return true
end

local function ensureSustainHands(primaryParticle)
    local vcfg = reflectVisualCfg()
    local third = isThirdPersonCamera()
    local want = false
    if third then
        want = vcfg.thirdPersonHandSustain == true
    else
        want = vcfg.firstPersonHandSustain == true
    end
    if not active or not want then
        if handSustainMode ~= nil then removeSustainHands() end
        return false
    end

    local hands=require('scripts.Requiem.cast_animation').hands(castSnapshot and castSnapshot.empowered and 'channelEmpowered' or nil)
    local desiredMode = (third and 'third' or 'first')..hands
    if handSustainMode == desiredMode then return true end

    removeSustainHands()
    local particle = tostring(primaryParticle or '')
    local okL = hands~='right' and addActorVfx('Bip01 L Hand', REFLECT_VFX_LEFT, particle, true)
    local okR = hands~='left' and addActorVfx('Bip01 R Hand', REFLECT_VFX_RIGHT, particle, true)
    local extra = false
    if not third then
        local model = resolveHandsModel()
        local extraTransform = util.transform.scale(1.35, 1.35, 1.35)
        local leftBone = firstExistingBone({'Bip01 L Forearm', 'Bip01 L Hand'})
        local rightBone = firstExistingBone({'Bip01 R Forearm', 'Bip01 R Hand'})
        local okML = hands~='right' and leftBone and addActorVfxModel(leftBone, REFLECT_VFX_MYST_LEFT, model, particle, true, extraTransform) or false
        local okMR = hands~='left' and rightBone and addActorVfxModel(rightBone, REFLECT_VFX_MYST_RIGHT, model, particle, true, extraTransform) or false
        mysticHandsActive = okML or okMR
        extra = mysticHandsActive
    else
        mysticHandsActive = false
    end
    handSustainMode = (okL or okR or extra) and desiredMode or nil
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format('%s VFX SUSTAIN HANDS | mode=%s | particle=%s | left=%s | right=%s | extra=%s',
            TAG, tostring(desiredMode), tostring(particle), tostring(okL), tostring(okR), tostring(extra))) end
    end
    return handSustainMode ~= nil
end

local function updateReflectVisualCameraMode()
    if not active then return end
    local effect = select(1, resolveReflectVisualEffect())
    local particle = effect and effect.particle or ''
    ensureHeadVfx(particle)
    ensureSustainHands(particle)
end

local function startReflectVfx()
    local vcfg = reflectVisualCfg()
    if vcfg.enabled == false then return false end
    removeReflectVfx()
    local effect, effectId = resolveReflectVisualEffect()
    local particle = effect and effect.particle or ''

    -- v0.96z81eq visual layout:
    --   * first person  -> same overhead world-space aura as third person + hand particles;
    --   * third person  -> overhead world aura + light hand sustain.
    -- Incoming/reflected hits never replace or pulse the maintained VFX.
    local aura = ensureHeadVfx(particle)
    local hands = ensureSustainHands(particle)
    reflectVfxActive = aura or hands
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format('%s VFX START | effect=%s | particle=%s | sustainAura=%s | sustainHands=%s',
            TAG, tostring(effectId or 'none'), tostring(particle or ''), tostring(aura), tostring(hands))) end
    end
    return reflectVfxActive
end

local function bindUseActionBlock()
    if not isPlayer then return false end
    if useActionBound or cfg.blockWeaponAttacksWhileChanneling == false then return useActionBound end
    local ok, err = pcall(input.bindAction, 'Use', async:callback(function(_, resolvedUse)
        -- AttackTempo reads the resolved built-in Use action.  While a
        -- maintained spell is requested/active, make that action false before
        -- combat scripts and the engine can turn it into a weapon attack.
        if (active and not activeBlockingSource) or externalRequested then return false end
        return resolvedUse
    end), {})
    if ok then
        useActionBound = true
        if cfg.debugLogging == true then if requiemDebugEnabled() then print(TAG .. ' USE ACTION BLOCK BOUND') end end
    else
        if requiemDebugEnabled() then print(TAG .. ' USE ACTION BLOCK FAILED | ' .. tostring(err)) end
    end
    return useActionBound
end

local function neutralizeActorUse()
    if not self.controls then return end
    if (active and not activeBlockingSource) or externalRequested then
        self.controls.use = self.ATTACK_TYPE.NoAttack
    end
end


local function blockWeaponAttacks()
    if cfg.blockWeaponAttacksWhileChanneling == false then return end
    if activeBlockingSource then return end -- The ordinary Guard owns its own input/pose.
    neutralizeActorUse()
    if activeStaffSource then return end -- Staff owner retains the weapon stance/switch.
    if not isPlayer then return end -- The actor's local controls are the only lease.
    if fightingBlocked then
        -- Other scripts/controllers can rewrite switches.  Channel authority
        -- wins for as long as the spell is actively maintained.
        pcall(Player.setControlSwitch, self, Player.CONTROL_SWITCH.Fighting, false)
        return
    end
    local ok, enabled = pcall(Player.getControlSwitch, self, Player.CONTROL_SWITCH.Fighting)
    fightingWasEnabled = (not ok) or enabled ~= false
    pcall(Player.setControlSwitch, self, Player.CONTROL_SWITCH.Fighting, false)
    fightingBlocked = true
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(TAG .. ' ATTACK BLOCK ON | previous=' .. tostring(fightingWasEnabled)) end
    end
end

local function restoreWeaponAttacks(reason)
    if not isPlayer then return end
    if not fightingBlocked then return end
    pcall(Player.setControlSwitch, self, Player.CONTROL_SWITCH.Fighting, fightingWasEnabled == true)
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(TAG .. ' ATTACK BLOCK OFF | restore=' .. tostring(fightingWasEnabled) .. ' | reason=' .. tostring(reason or 'stop')) end
    end
    fightingBlocked = false
    fightingWasEnabled = true
end

local function channelAnimationStart(prepared)
    local iface = I.RequiemChannelAnimation
    if not iface or type(iface.start) ~= 'function' then
        if isPlayer then return false end
        -- Reuse the own arm gesture for actors without the player's
        -- presentation interface. No queued animation or movement lease.
        local controller=I.AnimationController
        if not controller
            or type(controller.playBlendedAnimation)~='function' then return false end
        local route=require('scripts.Requiem.cast_animation').resolve({animationProfile='reflect'},
            castSnapshot and castSnapshot.empowered and 'channelEmpowered' or 'channel')
        if not animation.hasGroup(self,route.group) then return false end
        local options={startKey='ready',stopKey='stop',speed=0,autoDisable=false,loops=0,
            priority=animation.PRIORITY.Block,
            blendMask=route.leftArmOnly and animation.BLEND_MASK.LeftArm
                or route.rightArmOnly and animation.BLEND_MASK.RightArm
                or (animation.BLEND_MASK.LeftArm+animation.BLEND_MASK.RightArm)}
        local ok=pcall(controller.playBlendedAnimation,route.group,options)
        nativeChannelPose=ok and options.skip~=true and route.group or false
        if nativeChannelPose then nativeFingerHold=require('scripts.Requiem.cast_animation').holdFingers(route) end
        return nativeChannelPose~=false
    end
    local ok, result = pcall(iface.start, 'reflect', nil, prepared == true, castSnapshot and castSnapshot.empowered and 'channelEmpowered' or nil)
    if cfg.debugLogging == true and not ok then
        if requiemDebugEnabled() then print(TAG .. ' CHANNEL ANIMATION START ERROR | ' .. tostring(result)) end
    end
    return ok and result ~= false
end

local function actorAnimationValid()
    if isPlayer or activeStaffSource or activeBlockingSource then return true end
    if nativeChannelPose then
        local ok,time=pcall(animation.getCurrentTime,self,nativeChannelPose)
        return ok and type(time)=='number' and time>=0
            and pcall(animation.setSpeed,self,nativeChannelPose,0)
    end
    local iface=I.RequiemChannelAnimation
    if not iface or type(iface.isActive)~='function' then return false end
    local ok,value=pcall(iface.isActive)
    return ok and value==true
end

local function lowerOrdinaryGuard()
    if isPlayer then return true end
    local guard=I.RequiemGuard
    if not guard then return true end
    if type(guard.getState)=='function' then
        local ok,state=pcall(guard.getState)
        if not ok then return false end
        if state=='IDLE' then return true end
    elseif not blockingReady() then return true end
    if type(guard.lowerGuard)~='function' or not pcall(guard.lowerGuard,'spell-ward') then return false end
    if type(guard.getState)=='function' then
        local ok,state=pcall(guard.getState)
        return ok and state=='IDLE'
    end
    return not blockingReady()
end

local function channelAnimationStop(reason, finish)
    if nativeFingerHold then nativeFingerHold.cancel();nativeFingerHold=nil end
    if nativeChannelPose then
        pcall(animation.cancel,self,nativeChannelPose)
        nativeChannelPose=false
        return true
    end
    local iface = I.RequiemChannelAnimation
    if not iface or type(iface.stop) ~= 'function' then return false end
    local ok, result = pcall(iface.stop, reason or 'reflect-stop', finish ~= false)
    if cfg.debugLogging == true and not ok then
        if requiemDebugEnabled() then print(TAG .. ' CHANNEL ANIMATION STOP ERROR | ' .. tostring(result)) end
    end
    return ok and result ~= false
end

local function removeGuard()
    local spells = Actor.spells(self)
    if not spells then return end
    local guardId = tostring(cfg.guardSpellId or 'requiem_reflect_channel_guard')
    pcall(spells.remove, spells, guardId)
end

local function sendState(force)
    if not active and not force and lastSentActive == false then return end
    local dir,origin
    if isPlayer then
        dir=camera.viewportToWorldVector(util.vector2(0.5, 0.5)):normalize()
        origin=camera.getPosition()
    else
        dir=self.rotation*util.vector3(0,1,0)
        origin=self.position+util.vector3(0,0,cfg.actorOriginHeight)
    end
    core.sendGlobalEvent('RequiemReflectChannelState', {
        active = active,
        actor = self,
        player = self,
        direction = dir,
        origin = origin,
        thirdPerson = isThirdPersonCamera(),
        provider = currentProvider,
        snapshot=castSnapshot,
        blockingSource=activeBlockingSource,
    })
    lastSentActive = active
end

local function setActive(value, reason)
    value = value == true
    if active == value then return end
    active = value
    local stoppedSource=not active and activeStaffSource or nil
    local stoppedBlocking=not active and activeBlockingSource or nil
    if active then
        castSnapshot=snapshot(currentProvider,requestedEmpowered)
        if not activeStaffSource and not activeBlockingSource and testCfg.enabled == true and testCfg.restoreMagickaOnChannelStart == true then
            local stat = Actor.stats.dynamic.magicka(self)
            if stat then
                local maximum = math.max(0, (tonumber(stat.base) or 0) + (tonumber(stat.modifier) or 0))
                if maximum > 0 then stat.current = maximum end
            end
        end
        removeGuard()
        blockWeaponAttacks()
        if not activeStaffSource and not activeBlockingSource and not channelAnimationStart(reason == 'channel-prepared') then
            active=false;externalRequested=false;removeGuard();restoreWeaponAttacks('animation-unavailable');sendState(true);return
        end
        startReflectVfx()
        if isPlayer and not activeBlockingSource and I.RequiemMaintainedSelfBuff then
            I.RequiemMaintainedSelfBuff.onCast(activeProfile().selectorSpellId)
        end
        if cfg.showLifecycleMessages == true then
            showMessage(currentProvider ~= 'reflect' and 'ArcaneWardStartMessage' or 'ReflectChannelStartMessage')
        end
        if cfg.debugLogging == true then if requiemDebugEnabled() then print(TAG .. ' START | provider=' .. tostring(currentProvider) .. ' | reason=' .. tostring(reason or 'hold')) end end
    else
        removeGuard()
        removeReflectVfx()
        restoreWeaponAttacks(reason or 'reflect-release')
        local finishRelease = tostring(reason or '') ~= 'ward-break'
        if not stoppedSource and not stoppedBlocking then channelAnimationStop(reason or 'reflect-release', finishRelease) end
        activeStaffSource=nil;staffPaidTime=0
        activeBlockingSource=nil
        if cfg.showLifecycleMessages == true and tostring(reason or '') ~= 'ward-break' then
            showMessage(currentProvider ~= 'reflect' and 'ArcaneWardStopMessage' or 'ReflectChannelStopMessage')
        end
        if cfg.debugLogging == true then if requiemDebugEnabled() then print(TAG .. ' STOP | provider=' .. tostring(currentProvider) .. ' | reason=' .. tostring(reason or 'release')) end end
    end
    sendState(true)
    staffStopped(stoppedSource,reason)
end

-- Equipped reflection is a source of the existing Ward, not a second Guard.
-- Explicit spell/staff channels win; a worn item never preempts their pool.
local function syncBlockingWard()
    if activeBlockingSource then
        if not validBlockingSource(activeBlockingSource) then
            externalRequested=false;setActive(false,'block-source-lost')
        else return true end
    end
    if active or externalRequested or wardBreakLockout>0 or not blockingReady() then return false end
    local source=blockingSources.find(self,nil,blockingReady)
    if not source then return false end
    activeBlockingSource=source
    currentProvider=source.provider;requestedProvider=source.provider;requestedEmpowered=false
    setActive(true,'equipment-block')
    return active
end

local function playWardBreakSound()
    local wcfg = type(cfg.wardPower) == 'table' and cfg.wardPower or {}
    local fileName = tostring(wcfg.breakSoundFile or 'Sound/Fx/envrn/crystal1.wav')
    local volume = math.max(0.0, number(wcfg.breakSoundVolume, 1.0))
    local pitch = math.max(0.05, number(wcfg.breakSoundPitch, 1.08))
    local played = false
    local mode = 'none'
    local err = ''

    local okExists, exists = pcall(vfs.fileExists, fileName)
    if okExists and exists == true then
        local okPlay, playErr = pcall(core.sound.playSoundFile3d, fileName, self, {
            volume = volume,
            pitch = pitch,
            loop = false,
        })
        played = okPlay == true
        mode = played and 'vanilla-crystal-file' or 'file-failed'
        if not okPlay then err = tostring(playErr) end
    end

    if not played then
        local fallbackId = tostring(wcfg.breakSoundFallbackId or 'Heavy Armor Hit')
        local okFallback, fallbackErr = pcall(core.sound.playSound3d, fallbackId, self, {
            volume = volume,
            pitch = 1.0,
            loop = false,
        })
        played = okFallback == true
        mode = played and ('fallback:' .. fallbackId) or 'fallback-failed'
        if not okFallback then err = tostring(fallbackErr) end
    end

    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format('%s WARD BREAK SOUND | played=%s | mode=%s | file=%s | error=%s',
            TAG, tostring(played), tostring(mode), fileName, err)) end
    end
    return played
end

local function stopWardBreakStagger(reason)
    if wardBreakStaggerGroup then
        pcall(animation.cancel, self, wardBreakStaggerGroup)
        if cfg.debugLogging == true then
            if requiemDebugEnabled() then print(string.format('%s WARD BREAK STAGGER END | group=%s | reason=%s',
                TAG, tostring(wardBreakStaggerGroup), tostring(reason or 'timer'))) end
        end
    end
    wardBreakStaggerGroup = nil
    wardBreakStaggerTimer = 0.0
end

local function playWardBreakStagger()
    local wcfg = type(cfg.wardPower) == 'table' and cfg.wardPower or {}
    local preferred = tostring(wcfg.breakStaggerGroup or 'hit1')
    local candidates = { preferred, 'hit1', 'hit2', 'hit3' }
    local chosen = nil
    local seen = {}
    for _, group in ipairs(candidates) do
        if group ~= '' and not seen[group] then
            seen[group] = true
            local okHas, has = pcall(animation.hasGroup, self, group)
            if okHas and has == true then chosen = group; break end
        end
    end
    if not chosen then
        if cfg.debugLogging == true then if requiemDebugEnabled() then print(TAG .. ' WARD BREAK STAGGER FAILED | no hit animation group') end end
        return false
    end

    -- Do NOT use playQueued here. A queued hit animation owns the ordinary
    -- animation lane exclusively and some animation replacers do not hand that
    -- lane back cleanly, which can leave locomotion frozen. Use the normal
    -- blended Hit-priority lane and also keep a short failsafe timer.
    stopWardBreakStagger('replace')
    pcall(animation.cancel, self, chosen)
    local speed = math.max(0.10, number(wcfg.breakStaggerSpeed, 1.0))
    local duration = math.max(0.10, number(wcfg.breakStaggerDurationSeconds, 0.55))
    local controller = I.AnimationController
    local ok, err = false, 'AnimationController unavailable'
    if controller and type(controller.playBlendedAnimation) == 'function' then
        ok, err = pcall(controller.playBlendedAnimation, chosen, {
            loops = 0,
            speed = speed,
            autoDisable = true,
            priority = animation.PRIORITY.Hit,
            blendMask = animation.BLEND_MASK.All,
        })
    end
    if ok then
        wardBreakStaggerGroup = chosen
        wardBreakStaggerTimer = duration
    end
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format('%s WARD BREAK STAGGER | group=%s | mode=blended-hit | speed=%.2f | failsafe=%.2f | started=%s | error=%s',
            TAG, tostring(chosen), speed, duration, tostring(ok), ok and '' or tostring(err))) end
    end
    return ok == true
end

local function onWardBreak(data)
    if type(data)=='table' and data.provider~=nil then
        if normalizeProvider(data.provider)~=currentProvider then return end
        if data.blockingSource and not sameBlockingSource(activeBlockingSource,data.blockingSource) then return end
    end
    local blockingBreak=activeBlockingSource~=nil
    local wcfg = type(cfg.wardPower) == 'table' and cfg.wardPower or {}
    local requested = type(data) == 'table' and number(data.lockoutSeconds, 0.0) or 0.0
    local duration = math.max(0.0, requested > 0 and requested or number(wcfg.breakLockoutSeconds, 1.25))
    wardBreakLockout = math.max(wardBreakLockout, duration)
    externalRequested = false
    if active then
        setActive(false, 'ward-break')
    else
        removeReflectVfx()
        restoreWeaponAttacks('ward-break')
        if not blockingBreak then channelAnimationStop('ward-break', false) end
    end
    playWardBreakSound()
    -- A magical break does not take away the physical block or its pose.
    if not blockingBreak then playWardBreakStagger() end
    showMessage(currentProvider ~= 'reflect' and 'ArcaneWardBrokenMessage' or 'ReflectChannelWardBrokenMessage')
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format('%s WARD BREAK PLAYER | lockout=%.2f | spell=%s | power=%.1f | previous=%.1f',
            TAG, wardBreakLockout, tostring(type(data) == 'table' and data.spellId or '?'),
            number(type(data) == 'table' and data.incomingPower, 0.0),
            number(type(data) == 'table' and data.previousPower, 0.0))) end
    end
end

local function onFrame()
    if castingStatus.blocksMagic(self) then externalRequested=false;setActive(false,'quest-duel');return end
    if cfg.enabled == false or core.isWorldPaused() then
        if activeBlockingSource or not isPlayer then externalRequested=false;setActive(false,'actor-inactive') end
        return
    end
    if not isPlayer and not actorCanMaintain() then externalRequested=false;setActive(false,'actor-ineligible');return end
    if syncBlockingWard() then
        updateReflectVisualCameraMode();sendState(false);return
    end
    if not isPlayer and not active and not externalRequested then return end
    if not activeStaffSource and castingStatus.blocksSpell(self) then externalRequested=false;setActive(false,'silence');return end
    if not useActionBound then bindUseActionBlock() end
    neutralizeActorUse()
    if Actor.isDead(self) then externalRequested=false;setActive(false,'death');return end
    if activeStaffSource then
        if not validStaffSource(activeStaffSource,currentProvider) then
            externalRequested=false;setActive(false,'staff-source-lost');return
        end
        blockWeaponAttacks();updateReflectVisualCameraMode();sendState(false)
        return
    end
    local magicka = Actor.stats.dynamic.magicka(self)
    local current = magicka and math.max(0, number(magicka.current, 0)) or 0

    if externalRequested and current > 0.001 then
        currentProvider = requestedProvider
        setActive(true, 'ossc-controller')
        insufficientShown = false
    elseif active then
        setActive(false, externalRequested and 'no-magicka' or 'ossc-release')
        if externalRequested and not insufficientShown then
            showMessage(currentProvider ~= 'reflect' and 'ArcaneWardNoMagickaMessage' or 'ReflectChannelNoMagickaMessage')
            insufficientShown = true
        end
    end

    if active then
        blockWeaponAttacks()
        updateReflectVisualCameraMode()
        sendState(false)
    end
end

local function setExternalActive(value, reason, provider, options)
    value = value == true
    if value and castingStatus.blocksMagic(self) then return false end
    if value and not isPlayer and (cfg.enabled==false or core.isWorldPaused() or not actorCanMaintain()) then return false end
    local nextProvider=normalizeProvider(provider)
    local source=options and options.castSource
    -- Only the actual same-actor Guard/equipment poll may start this source.
    if wardProfiles.isBlockingProvider(nextProvider) then return false end
    if not value and activeBlockingSource then return false end
    if not value and source~=nil then
        if not activeStaffSource or type(source)~='table' or source.kind~='staff'
            or source.token~=activeStaffSource.token or source.recordId~=activeStaffSource.recordId
            or normalizeProvider(provider)~=currentProvider then return false end
    end
    if value and (source~=nil or staffProfile(nextProvider)) then
        if cfg.enabled==false or not staffProfile(nextProvider)
            or wardBreakLockout>0 or not validStaffSource(source,nextProvider) then return false end
        if active then
            if activeStaffSource and source.token==activeStaffSource.token
                and source.recordId==activeStaffSource.recordId then return true end
            externalRequested=false;setActive(false,'provider-switch')
        end
        if not validStaffSource(source,nextProvider) then return false end
        local paid=takeStaffCredit(source)
        if paid<=0 then return false end
        activeStaffSource=source;staffPaidTime=paid
        requestedProvider=nextProvider;currentProvider=nextProvider;requestedEmpowered=false
        externalRequested=true;setActive(true,reason or 'staff-paid')
        return active
    end
    if value and castingStatus.blocksSpell(self) then
        externalRequested=false;setActive(false,'silence');return false
    end
    if value and not isPlayer then
        local stat=Actor.stats.dynamic.magicka(self)
        local preview=snapshot(nextProvider,options and options.empowered==true)
        if not stat or number(stat.current,0)<=0.001 or preview.upkeep==nil then return false end
        if not lowerOrdinaryGuard() then return false end
    end
    if value then
        local nextProvider = normalizeProvider(provider)
        if active and (nextProvider ~= currentProvider or activeStaffSource) then
            setActive(false, 'provider-switch')
        end
        requestedProvider = nextProvider
        requestedEmpowered=options and options.empowered==true or false
    end
    if value and wardBreakLockout > 0.0 then
        externalRequested = false
        if cfg.debugLogging == true then
            if requiemDebugEnabled() then print(string.format('%s REQUEST BLOCKED | reason=ward-break-lockout | remaining=%.2f | source=%s',
                TAG, wardBreakLockout, tostring(reason or 'external'))) end
        end
        return false
    end
    if value and reason == 'channel-prepared' then
        local stat=Actor.stats.dynamic.magicka(self)
        if not stat or number(stat.current,0)<=0.001 then return false end
        currentProvider=requestedProvider
        setActive(true, reason)
        if not active then return false end
    end
    externalRequested = value
    if externalRequested then neutralizeActorUse() end
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(TAG .. ' REQUEST | active=' .. tostring(externalRequested) .. ' | provider=' .. tostring(requestedProvider) .. ' | source=' .. tostring(reason or 'external')) end
    end
    -- onFrame owns magicka validation and final activation, but turning off is
    -- latency-sensitive and can be applied immediately on button release.
    if not externalRequested and active then setActive(false, reason or 'external-release') end
    return true
end

local function onUpdate(dt)
    if castingStatus.blocksMagic(self) then externalRequested=false;setActive(false,'quest-duel');return end
    if core.isWorldPaused() then
        if activeBlockingSource or not isPlayer then externalRequested=false;setActive(false,'actor-inactive') end
        return
    end
    dt = math.max(0, number(dt, 0))
    if wardBreakLockout > 0.0 then
        local before = wardBreakLockout
        wardBreakLockout = math.max(0.0, wardBreakLockout - dt)
        if before > 0.0 and wardBreakLockout <= 0.0 and cfg.debugLogging == true then
            if requiemDebugEnabled() then print(TAG .. ' WARD BREAK LOCKOUT END') end
        end
    end
    if wardBreakStaggerTimer > 0.0 then
        wardBreakStaggerTimer = math.max(0.0, wardBreakStaggerTimer - dt)
        if wardBreakStaggerTimer <= 0.0 then stopWardBreakStagger('failsafe-timeout') end
    end
    -- NPC/Creature scripts do not receive the player's rendering-frame input
    -- path. Advance the same activation/source owner once per simulation step.
    if not isPlayer then onFrame() end
    if not active then return end
    if not actorAnimationValid() then
        externalRequested=false;setActive(false,'animation-lost');return
    end
    if activeBlockingSource then
        if cfg.enabled==false or not validBlockingSource(activeBlockingSource) then
            externalRequested=false;setActive(false,'block-source-lost')
        end
        return
    end
    if activeStaffSource then
        if not validStaffSource(activeStaffSource,currentProvider) then
            externalRequested=false;setActive(false,'staff-source-lost');return
        end
        -- Keep at most one paid interval ahead; GLOBAL remains the only charge writer.
        -- A missing payment stops protection instead of allowing an unpaid Ward.
        if staffPaidTime<=staffProfile(currentProvider).tickSeconds then
            staffPaidTime=staffPaidTime+takeStaffCredit(activeStaffSource)
        end
        if staffPaidTime<dt then
            externalRequested=false;setActive(false,'staff-payment-unavailable');return
        end
        staffPaidTime=staffPaidTime-dt
        if currentProvider=='chrysamere' and dt>0 then
            -- Flat artifact healing belongs to the same paid held interval as
            -- reflection, without spell scaling, Respite, Magicka or school XP.
            require('scripts.Requiem.restoration_healing').restore(self,
                staffProfile(currentProvider).healingPerSecond*dt)
        end
        return
    end
    if castingStatus.blocksSpell(self) then externalRequested=false;setActive(false,'silence');return end
    local stat = Actor.stats.dynamic.magicka(self)
    if not stat then return end
    local current = math.max(0, number(stat.current, 0))
    local rate=costRules.getChannelCost(activeProfile().selectorSpellId,castSnapshot.baseUpkeep)
    if not rate then externalRequested=false;setActive(false,'missing-cost');return end
    local cost=math.max(0,rate)*dt
    if current <= cost + 0.0001 then
        stat.current = 0
        externalRequested=false
        setActive(false, 'no-magicka')
        return
    end
    stat.current = current - cost

end

local function reset()
    local previousSource=activeStaffSource
    local previousBlocking=activeBlockingSource~=nil or wardProfiles.isBlockingProvider(currentProvider)
    activeStaffSource=nil;staffPaidTime=0
    activeBlockingSource=nil
    active = false
    externalRequested = false
    requestedProvider = 'reflect'
    currentProvider = 'reflect'
    castSnapshot=nil;requestedEmpowered=false
    lastSentActive = false
    insufficientShown = false
    wardBreakLockout = 0.0
    stopWardBreakStagger('reset')
    removeGuard()
    removeReflectVfx()
    restoreWeaponAttacks('reset')
    if not previousSource and not previousBlocking then channelAnimationStop('reset', false) end
    sendState(true)
    staffStopped(previousSource,'reset')
end

local function onWardMagickaRefund(data)
    local amount=math.max(0,number(data and data.amount,0))
    if amount<=0 then return end
    local stat=Actor.stats.dynamic.magicka(self)
    local maximum=math.max(0,number(stat.base,0)+number(stat.modifier,0))
    stat.current=math.min(maximum,number(stat.current,0)+amount)
end

return {
    interfaceName = 'RequiemReflectChannel',
    interface = {
        version = 6,
        getActiveSelfSpell = function()
            if active and not activeBlockingSource then return activeProfile().selectorSpellId end
        end,
        isActive = function() return active end,
        isRequested = function() return externalRequested end,
        getWardBreakLockout = function() return wardBreakLockout end,
        getProvider = function() return currentProvider end,
        getPhysicalDamageReductionPercent = function()
            return active and castSnapshot and castSnapshot.physicalDR or 0
        end,
        getPreview=function(id,empowered)return snapshot(wardProfiles.provider(id),empowered)end,
        setExternalActive = setExternalActive,
    },
    eventHandlers = {
        RequiemReflectWardBreak = onWardBreak,
        RequiemWardMagickaRefund = onWardMagickaRefund,
    },
    engineHandlers = {
        onInit = function() reset(); bindUseActionBlock() end,
        onLoad = reset,
        onInactive = function() externalRequested=false;setActive(false,'inactive');reset() end,
        onFrame = isPlayer and onFrame or nil,
        onUpdate = onUpdate,
    },
}
