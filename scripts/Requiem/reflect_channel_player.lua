---@omw-context player
-- Morrowind Requiem v0.96z81fi OPENMW 0.51 NATIVE REFLECT ABILITY FALLBACK
-- Channel state is owned by Requiem Casting Controller / OSSC Quick Cast.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local animation = require('openmw.animation')
local async = require('openmw.async')
local camera = require('openmw.camera')
local core = require('openmw.core')
local I = require('openmw.interfaces')
local input = require('openmw.input')
local self = require('openmw.self')
local types = require('openmw.types')
local ui = require('openmw.ui')
local util = require('openmw.util')
local vfs = require('openmw.vfs')
local balance = require('scripts.Requiem.balance_config')

local Actor = types.Actor
local Player = types.Player
local cfg = balance.reflectChannel or {}
local testCfg = cfg.testBootstrap or {}
local TAG = '[Requiem:ReflectChannel]'
local L = core.l10n('Requiem')
local active = false
local lastSentActive = false
local guardAccumulator = 0.0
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

local function normalizeProvider(provider)
    return tostring(provider or '') == 'ward' and 'ward' or 'reflect'
end

local function activeProfile()
    if currentProvider == 'ward' then
        return type(cfg.wardSpell) == 'table' and cfg.wardSpell or {}
    end
    return cfg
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
    local ok, mode = pcall(camera.getMode)
    if not ok then return false end
    return mode == camera.MODE.ThirdPerson
        or mode == camera.MODE.Preview
        or mode == camera.MODE.Vanity
end

local function removeHeadVfx()
    pcall(animation.removeVfx, self, REFLECT_VFX_HEAD)
    headVfxActive = false
    headVfxMode = nil
end

local function removeMysticHandVfx()
    pcall(animation.removeVfx, self, REFLECT_VFX_MYST_LEFT)
    pcall(animation.removeVfx, self, REFLECT_VFX_MYST_RIGHT)
    mysticHandsActive = false
end

local function removeSustainHands()
    pcall(animation.removeVfx, self, REFLECT_VFX_LEFT)
    pcall(animation.removeVfx, self, REFLECT_VFX_RIGHT)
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

    local desiredMode = third and 'third' or 'first'
    if handSustainMode == desiredMode then return true end

    removeSustainHands()
    local particle = tostring(primaryParticle or '')
    local okL = addActorVfx('Bip01 L Hand', REFLECT_VFX_LEFT, particle, true)
    local okR = addActorVfx('Bip01 R Hand', REFLECT_VFX_RIGHT, particle, true)
    local extra = false
    if not third then
        local model = resolveHandsModel()
        local extraTransform = util.transform.scale(1.35, 1.35, 1.35)
        local leftBone = firstExistingBone({'Bip01 L Forearm', 'Bip01 L Hand'})
        local rightBone = firstExistingBone({'Bip01 R Forearm', 'Bip01 R Hand'})
        local okML = leftBone and addActorVfxModel(leftBone, REFLECT_VFX_MYST_LEFT, model, particle, true, extraTransform) or false
        local okMR = rightBone and addActorVfxModel(rightBone, REFLECT_VFX_MYST_RIGHT, model, particle, true, extraTransform) or false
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
    if useActionBound or cfg.blockWeaponAttacksWhileChanneling == false then return useActionBound end
    local ok, err = pcall(input.bindAction, 'Use', async:callback(function(_, resolvedUse)
        -- AttackTempo reads the resolved built-in Use action.  While a
        -- maintained spell is requested/active, make that action false before
        -- combat scripts and the engine can turn it into a weapon attack.
        if active or externalRequested then return false end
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
    if active or externalRequested then
        self.controls.use = self.ATTACK_TYPE.NoAttack
    end
end


local function blockWeaponAttacks()
    if cfg.blockWeaponAttacksWhileChanneling == false then return end
    neutralizeActorUse()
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
    if not fightingBlocked then return end
    pcall(Player.setControlSwitch, self, Player.CONTROL_SWITCH.Fighting, fightingWasEnabled == true)
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(TAG .. ' ATTACK BLOCK OFF | restore=' .. tostring(fightingWasEnabled) .. ' | reason=' .. tostring(reason or 'stop')) end
    end
    fightingBlocked = false
    fightingWasEnabled = true
end

local function channelAnimationStart()
    local iface = I.RequiemChannelAnimation
    if not iface or type(iface.start) ~= 'function' then return false end
    local ok, result = pcall(iface.start, 'reflect')
    if cfg.debugLogging == true and not ok then
        if requiemDebugEnabled() then print(TAG .. ' CHANNEL ANIMATION START ERROR | ' .. tostring(result)) end
    end
    return ok and result ~= false
end

local function channelAnimationStop(reason, finish)
    local iface = I.RequiemChannelAnimation
    if not iface or type(iface.stop) ~= 'function' then return false end
    local ok, result = pcall(iface.stop, reason or 'reflect-stop', finish ~= false)
    if cfg.debugLogging == true and not ok then
        if requiemDebugEnabled() then print(TAG .. ' CHANNEL ANIMATION STOP ERROR | ' .. tostring(result)) end
    end
    return ok and result ~= false
end

local lastGuardReflectMagnitude = nil

local function currentNativeReflectMagnitude()
    local effects = Actor.activeEffects(self)
    if not effects or type(effects.getEffect) ~= 'function' then return -1 end
    local effectId = core.magic and core.magic.EFFECT_TYPE and core.magic.EFFECT_TYPE.Reflect or 'reflect'
    local ok, effect = pcall(effects.getEffect, effects, effectId)
    if not ok or not effect then return -1 end
    return tonumber(effect.magnitude) or 0
end

local function logGuardMagnitude(reason)
    if cfg.debugLogging ~= true then return end
    local mag = currentNativeReflectMagnitude()
    if lastGuardReflectMagnitude == nil or math.abs(mag - lastGuardReflectMagnitude) > 0.01 then
        if requiemDebugEnabled() then print(string.format('%s NATIVE REFLECT GUARD | reason=%s | magnitude=%.1f',
            TAG, tostring(reason or '?'), mag)) end
        lastGuardReflectMagnitude = mag
    end
end

local function removeGuard()
    local spells = Actor.spells(self)
    if not spells then return end
    local guardId = tostring(cfg.guardSpellId or 'requiem_reflect_channel_guard')
    pcall(spells.remove, spells, guardId)
    logGuardMagnitude('removed')
end

local function ensureGuard()
    local spells = Actor.spells(self)
    if not spells then return end
    local guardId = tostring(cfg.guardSpellId or 'requiem_reflect_channel_guard')
    local hasGuard = spells[guardId] ~= nil
    if not hasGuard then
        local ok, err = pcall(spells.add, spells, guardId)
        if cfg.debugLogging == true then
            if requiemDebugEnabled() then print(string.format('%s NATIVE REFLECT ABILITY ADD | ok=%s | id=%s | err=%s',
                TAG, tostring(ok), guardId, ok and '' or tostring(err))) end
        end
    end
    logGuardMagnitude('ensure')
end

local function sendState(force)
    if not active and not force and lastSentActive == false then return end
    local dir = camera.viewportToWorldVector(util.vector2(0.5, 0.5)):normalize()
    local origin = camera.getPosition()
    core.sendGlobalEvent('RequiemReflectChannelState', {
        active = active,
        player = self,
        direction = dir,
        origin = origin,
        thirdPerson = isThirdPersonCamera(),
        provider = currentProvider,
    })
    lastSentActive = active
end

local function setActive(value, reason)
    value = value == true
    if active == value then return end
    active = value
    guardAccumulator = 0
    if active then
        if testCfg.enabled == true and testCfg.restoreMagickaOnChannelStart == true then
            local stat = Actor.stats.dynamic.magicka(self)
            if stat then
                local maximum = math.max(0, (tonumber(stat.base) or 0) + (tonumber(stat.modifier) or 0))
                if maximum > 0 then stat.current = maximum end
            end
        end
        ensureGuard()
        blockWeaponAttacks()
        channelAnimationStart()
        startReflectVfx()
        if cfg.showLifecycleMessages == true then
            ui.showMessage(L(currentProvider == 'ward' and 'ArcaneWardStartMessage' or 'ReflectChannelStartMessage'))
        end
        if cfg.debugLogging == true then if requiemDebugEnabled() then print(TAG .. ' START | provider=' .. tostring(currentProvider) .. ' | reason=' .. tostring(reason or 'hold')) end end
    else
        removeGuard()
        removeReflectVfx()
        restoreWeaponAttacks(reason or 'reflect-release')
        local finishRelease = tostring(reason or '') ~= 'ward-break'
        channelAnimationStop(reason or 'reflect-release', finishRelease)
        if cfg.showLifecycleMessages == true and tostring(reason or '') ~= 'ward-break' then
            ui.showMessage(L(currentProvider == 'ward' and 'ArcaneWardStopMessage' or 'ReflectChannelStopMessage'))
        end
        if cfg.debugLogging == true then if requiemDebugEnabled() then print(TAG .. ' STOP | provider=' .. tostring(currentProvider) .. ' | reason=' .. tostring(reason or 'release')) end end
    end
    sendState(true)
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
        channelAnimationStop('ward-break', false)
    end
    playWardBreakSound()
    playWardBreakStagger()
    ui.showMessage(L(currentProvider == 'ward' and 'ArcaneWardBrokenMessage' or 'ReflectChannelWardBrokenMessage'))
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format('%s WARD BREAK PLAYER | lockout=%.2f | spell=%s | power=%.1f | previous=%.1f',
            TAG, wardBreakLockout, tostring(type(data) == 'table' and data.spellId or '?'),
            number(type(data) == 'table' and data.incomingPower, 0.0),
            number(type(data) == 'table' and data.previousPower, 0.0))) end
    end
end

local function onFrame()
    if cfg.enabled == false or core.isWorldPaused() then return end
    if not useActionBound then bindUseActionBlock() end
    neutralizeActorUse()
    local magicka = Actor.stats.dynamic.magicka(self)
    local current = magicka and math.max(0, number(magicka.current, 0)) or 0

    if externalRequested and current > 0.001 then
        currentProvider = requestedProvider
        setActive(true, 'ossc-controller')
        insufficientShown = false
    elseif active then
        setActive(false, externalRequested and 'no-magicka' or 'ossc-release')
        if externalRequested and not insufficientShown then
            ui.showMessage(L(currentProvider == 'ward' and 'ArcaneWardNoMagickaMessage' or 'ReflectChannelNoMagickaMessage'))
            insufficientShown = true
        end
    end

    if active then
        blockWeaponAttacks()
        updateReflectVisualCameraMode()
        sendState(false)
    end
end

local function setExternalActive(value, reason, provider)
    value = value == true
    if value then
        local nextProvider = normalizeProvider(provider)
        if active and nextProvider ~= currentProvider then
            setActive(false, 'provider-switch')
        end
        requestedProvider = nextProvider
    end
    if value and wardBreakLockout > 0.0 then
        externalRequested = false
        if cfg.debugLogging == true then
            if requiemDebugEnabled() then print(string.format('%s REQUEST BLOCKED | reason=ward-break-lockout | remaining=%.2f | source=%s',
                TAG, wardBreakLockout, tostring(reason or 'external'))) end
        end
        return false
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
    if core.isWorldPaused() then return end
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
    if not active then return end
    local stat = Actor.stats.dynamic.magicka(self)
    if not stat then return end
    local current = math.max(0, number(stat.current, 0))
    local cost = math.max(0, number(activeProfile().magickaPerSecond, number(cfg.magickaPerSecond, 8.0))) * dt
    if current <= cost + 0.0001 then
        stat.current = 0
        setActive(false, 'no-magicka')
        return
    end
    stat.current = current - cost

    guardAccumulator = guardAccumulator + dt
    if guardAccumulator >= 0.50 then
        guardAccumulator = 0
        ensureGuard()
    end
end

local function reset()
    active = false
    externalRequested = false
    requestedProvider = 'reflect'
    currentProvider = 'reflect'
    lastSentActive = false
    guardAccumulator = 0
    insufficientShown = false
    wardBreakLockout = 0.0
    stopWardBreakStagger('reset')
    removeGuard()
    removeReflectVfx()
    restoreWeaponAttacks('reset')
    channelAnimationStop('reset', false)
    sendState(true)
end

return {
    interfaceName = 'RequiemReflectChannel',
    interface = {
        version = 4,
        isActive = function() return active end,
        isRequested = function() return externalRequested end,
        getWardBreakLockout = function() return wardBreakLockout end,
        getProvider = function() return currentProvider end,
        getPhysicalDamageReductionPercent = function()
            if not active or currentProvider ~= 'ward' then return 0.0 end
            local w = type(cfg.wardSpell) == 'table' and cfg.wardSpell or {}
            return math.max(0.0, number(w.physicalDamageReductionPercent, 50.0))
        end,
        setExternalActive = setExternalActive,
    },
    eventHandlers = {
        RequiemReflectWardBreak = onWardBreak,
    },
    engineHandlers = {
        onInit = function() reset(); bindUseActionBlock() end,
        onLoad = reset,
        onInactive = reset,
        onFrame = onFrame,
        onUpdate = onUpdate,
    },
}
