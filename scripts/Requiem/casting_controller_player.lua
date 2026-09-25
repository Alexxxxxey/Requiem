---@omw-context player
-- Morrowind Requiem v0.96z81hh BOUND WEAPON RIGHT-HAND MATERIALIZATION
--
-- Prepared RELEASE spell semantics:
--   * profiled release spells use their own preparation time;
--   * direct profiled release spells reserve/pay Magicka when preparation begins;
--   * early release cancels and refunds that reservation; READY release is guaranteed;
--   * per-spell Quick Cast access remains authoritative;
--   * existing maintained/channel Quick Cast spells keep their accepted path;
--   * unprofiled spells keep the legacy tap/hold-power path.
--
-- Ready Magic / Empowered casting uses the same preparation authority:
--   * hold Use until the per-spell preparation finishes;
--   * Magicka is reserved immediately when preparation begins;
--   * release before READY cancels and refunds; release after READY casts normally,
--     or empowered when the profile allows
--     it and the required perk is owned;
--   * Conjuration empowerment currently means duration x2 / Magicka x1.5.
--
-- Prepared release is now single-animation: release executes immediately; no second native/OSSC cast animation.
-- Channel migration remains deferred; curated summons now support aimed placement.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local async = require('openmw.async')
local core = require('openmw.core')
local camera = require('openmw.camera')
local nearby = require('openmw.nearby')
local util = require('openmw.util')
local input = require('openmw.input')
local I = require('openmw.interfaces')
local self = require('openmw.self')
local types = require('openmw.types')
local ui = require('openmw.ui')
local balance = require('scripts.Requiem.balance_config')
local profiles = require('scripts.Requiem.spell_cast_profiles')
local castVfx = require('scripts.Requiem.casting_vfx')
local common = require('scripts.Requiem.guard_common')
local conjurationDuration = require('scripts.Requiem.conjuration_duration')

local Actor = types.Actor
local NPC = types.NPC
local cfg = balance.magicCasting or {}
local reflectCfg = balance.reflectChannel or {}
local telekinesisCfg = balance.telekinesis or {}
local detectLifeCfg = balance.detectLife or {}
local detectObjectsCfg = balance.detectObjects or {}
local conjMagicCfg = ((balance.magic or {}).conjuration or {})
local summonPlacementCfg = conjMagicCfg.placement or {}
local conjPerkCfg = ((balance.perks or {}).conjuration or {})
local TAG = '[Requiem:CastingController]'
local L = core.l10n('Requiem')

-- Existing PART 1 Quick Cast state.
local rawQuickCast = false
local lastRawQuickCast = false
local pressElapsed = 0.0
local powerReady = false
local profileReady = false
local pressKind = nil -- legacy-normal | channel | profiled-release | blocked
local pressSpellId = nil
local pressProvider = nil
local pressProfile = nil
local preparationAnimationStarted = false
local pressCostReservation = nil

-- PART 2 Ready-Magic state, intentionally separate from Quick Cast so the
-- accepted channel/legacy paths above are minimally disturbed.
local readyActionBound = false
local rawReadyCast = false
local lastRawReadyCast = false
local readyElapsed = 0.0
local readyPrepared = false
local readySpellId = nil
local readyProfile = nil
local readyEmpowered = false
local readyEmpoweredDef = nil
local readyAnimationStarted = false
local readyCostReservation = nil
local nativePulsePhase = 0
local delayedPreparationRelease = nil

-- Cast context is consumed by Conjuration when the successful active-spell
-- marker appears. It carries only effect metadata, never the casting itself.
local contextSerial = 0
local pendingContexts = {}

local currentCastMode = 'none'
local castModeSafety = 0.0
local warnedNoApi = false
local warnedOsscBindingConflict = false

-- Prepared spell audio:
--   PREPARING -> the ordinary school cast cue;
--   READY     -> silent while the prepared spell is held;
--   RELEASE   -> a distinct one-shot school hit cue.
local preparationSoundId = nil
local preparationSoundSpellId = nil
local preparationSoundSource = nil

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback or 0 end
    return v
end

local function lower(v)
    return string.lower(tostring(v or ''))
end

local function selectedSpellId()
    local ok, spell = pcall(Actor.getSelectedSpell, self)
    if not ok or not spell then return nil end
    local id = tostring(spell.id or '')
    if id == '' then return nil end
    return id
end

local function spellStance()
    local ok, stance = pcall(Actor.getStance, self)
    return ok and stance == Actor.STANCE.Spell
end

local function hasPerk(perkId)
    perkId = tostring(perkId or '')
    if perkId == '' then return true end
    local perks = I.RequiemPerks
    if not perks then return false end
    if type(perks.isActive) == 'function' then
        local ok, value = pcall(perks.isActive, perkId)
        if ok then return value == true end
    end
    return false
end

local function summonPlacementRange()
    local baseRange = math.max(50.0, number(summonPlacementCfg.baseRange, 450.0))
    local extended = hasPerk('requiem.conjuration.extended_binding')
    local multiplier = extended and math.max(1.0, number((conjPerkCfg.extendedBinding or {}).summonRangeMultiplier, 5.0)) or 1.0
    return baseRange * multiplier, extended, multiplier
end

local function summonNavOptions()
    local options = {}
    if nearby.NAVIGATOR_FLAGS and nearby.NAVIGATOR_FLAGS.Walk then
        options.includeFlags = nearby.NAVIGATOR_FLAGS.Walk
    end
    local okBounds, bounds = pcall(Actor.getPathfindingAgentBounds, self)
    if okBounds and bounds then options.agentBounds = bounds end
    options.searchAreaHalfExtents = util.vector3(
        math.max(20.0, number(summonPlacementCfg.navSearchHorizontal, 220.0)),
        math.max(20.0, number(summonPlacementCfg.navSearchHorizontal, 220.0)),
        math.max(20.0, number(summonPlacementCfg.navSearchVertical, 280.0))
    )
    return options
end

local function resolveSummonPlacement()
    if summonPlacementCfg.enabled == false then return nil end
    local okFrom, from = pcall(camera.getPosition)
    if not okFrom or not from then return nil end
    local okDir, direction = pcall(function()
        return camera.viewportToWorldVector(util.vector2(0.5, 0.5)):normalize()
    end)
    if not okDir or not direction then return nil end

    local maxDistance, extended, multiplier = summonPlacementRange()
    local rayEnd = from + direction * maxDistance
    local desired = rayEnd
    local hitSurface = false
    local okRay, hit = pcall(nearby.castRenderingRay, from, rayEnd, { ignore = self.object })
    if okRay and hit and hit.hit == true and hit.hitPos then
        hitSurface = true
        local hitDistance = (hit.hitPos - from):length()
        local backoff = math.max(0.0, number(summonPlacementCfg.surfaceBackoff, 55.0))
        desired = hit.hitPos - direction * math.min(backoff, math.max(0.0, hitDistance - 20.0))
    end

    local okNav, navPos = pcall(nearby.findNearestNavMeshPosition, desired, summonNavOptions())
    if not okNav or not navPos then
        if cfg.debugLogging == true then
            if requiemDebugEnabled() then print(string.format('%s SUMMON TARGET FALLBACK | reason=no-navmesh | range=%.0f | extended=%s | hit=%s',
                TAG, maxDistance, tostring(extended), tostring(hitSurface))) end
        end
        return nil
    end
    if (navPos - desired):length() > math.max(20.0, number(summonPlacementCfg.maxNavSnapDistance, 260.0)) then
        if cfg.debugLogging == true then
            if requiemDebugEnabled() then print(string.format('%s SUMMON TARGET FALLBACK | reason=navmesh-too-far | range=%.0f | extended=%s',
                TAG, maxDistance, tostring(extended))) end
        end
        return nil
    end

    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format('%s SUMMON TARGET | x=%.1f y=%.1f z=%.1f | range=%.0f | extended=%s x%.1f | hit=%s',
            TAG, navPos.x, navPos.y, navPos.z, maxDistance, tostring(extended), multiplier, tostring(hitSurface))) end
    end
    return {
        spawnX = navPos.x, spawnY = navPos.y, spawnZ = navPos.z,
        spawnRange = maxDistance, extendedBinding = extended,
    }
end

local function empoweredForReady(profile)
    local def = profiles.empoweredDefinition(profile)
    if not def then return false, nil end
    local required = tostring(def.requiredPerk or '')
    if required == '' then return true, def end
    return hasPerk(required), def
end

local function channelSpellProvider(spellId)
    if not spellId then return nil end
    local id = lower(spellId)
    if id == lower(reflectCfg.selectorSpellId or 'requiem_shalidors_mirror') then return 'reflect' end
    local wardCfg = type(reflectCfg.wardSpell) == 'table' and reflectCfg.wardSpell or {}
    if wardCfg.enabled ~= false and id == lower(wardCfg.selectorSpellId or 'requiem_arcane_ward_1') then return 'ward' end
    if telekinesisCfg.enabled ~= false and id == lower(telekinesisCfg.spellId or 'requiem_telekinesis') then return 'telekinesis' end
    if detectLifeCfg.enabled ~= false and id == lower(detectLifeCfg.spellId or 'requiem_detect_life_spell') then return 'detect-life' end
    local dk = detectObjectsCfg.key or {}
    local de = detectObjectsCfg.enchantment or {}
    local dc = detectObjectsCfg.container or {}
    if detectObjectsCfg.enabled ~= false and id == lower(dk.spellId or 'requiem_detect_key_spell') then return 'detect-key' end
    if detectObjectsCfg.enabled ~= false and id == lower(de.spellId or 'requiem_detect_enchantment_spell') then return 'detect-enchantment' end
    if detectObjectsCfg.enabled ~= false and id == lower(dc.spellId or 'requiem_detect_container_spell') then return 'detect-container' end
    return nil
end

local function osscApiReady()
    return I.OSSC and type(I.OSSC.triggerQuickCast) == 'function'
end

local function channelInterface(provider)
    if provider == 'telekinesis' then return I.RequiemTelekinesis end
    if tostring(provider or ''):find('detect-', 1, true) == 1 then return I.RequiemDetectChannel end
    return I.RequiemReflectChannel
end

local function setChannel(active, reason, provider)
    local iface = channelInterface(provider)
    if not iface or type(iface.setExternalActive) ~= 'function' then
        if cfg.debugLogging == true then if requiemDebugEnabled() then print(TAG .. ' CHANNEL ROUTE FAILED | provider=' .. tostring(provider) .. ' | interface unavailable') end end
        return false
    end

    local ok, result
    if provider == 'telekinesis' then
        ok, result = pcall(iface.setExternalActive, active == true, reason or 'ossc-quickcast')
    elseif tostring(provider or ''):find('detect-', 1, true) == 1 then
        ok, result = pcall(iface.setExternalActive, active == true, reason or 'ossc-quickcast', tostring(provider):sub(8))
    else
        ok, result = pcall(iface.setExternalActive, active == true, reason or 'ossc-quickcast', provider)
    end
    if not ok then
        if requiemDebugEnabled() then print(TAG .. ' CHANNEL ROUTE ERROR | provider=' .. tostring(provider) .. ' | ' .. tostring(result)) end
        return false
    end
    return result ~= false
end

local function startPreparationAnimation(preparationSeconds, castProfile)
    local anim = I.RequiemChannelAnimation
    if not anim or type(anim.start) ~= 'function' then return false end
    local profileKey = (type(castProfile) == 'table' and tostring(castProfile.animationProfile or 'default')) or 'default'
    local ok, result = pcall(anim.start, profileKey, preparationSeconds)
    return ok and result ~= false
end

local function stopPreparationAnimation(reason, finish)
    local anim = I.RequiemChannelAnimation
    if not anim or type(anim.stop) ~= 'function' then return false end
    local ok, result = pcall(anim.stop, reason or 'cast-preparation', finish == true)
    return ok and result ~= false
end

local function startCastingVfx(spellId, source)
    local ok, detail = castVfx.start(spellId)
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format('%s CAST VFX START | spell=%s | source=%s | effect=%s | particle=%s | castStatic=%s | handModel=%s | castModel=%s | left=%s | right=%s | cast=%s | ok=%s',
            TAG, tostring(spellId), tostring(source or 'unknown'), tostring(detail and detail.effectId or 'none'),
            tostring(detail and detail.particle or ''), tostring(detail and detail.castStatic or ''),
            tostring(detail and detail.handModel or ''), tostring(detail and detail.castModel or ''),
            tostring(detail and detail.left or false), tostring(detail and detail.right or false),
            tostring(detail and detail.cast or false), tostring(ok))) end
    end
    return ok
end

local function stopCastingVfx(reason)
    local stopped, spellId, effectId = castVfx.stop(reason)
    if cfg.debugLogging == true and stopped then
        if requiemDebugEnabled() then print(string.format('%s CAST VFX STOP | spell=%s | effect=%s | reason=%s',
            TAG, tostring(spellId), tostring(effectId), tostring(reason or 'unknown'))) end
    end
    return stopped
end

local function preparationAnimationReady()
    local anim = I.RequiemChannelAnimation
    if not anim then return false end
    if type(anim.isPrepared) == 'function' then
        local ok, value = pcall(anim.isPrepared)
        if ok then return value == true end
    end
    if type(anim.getPhase) == 'function' then
        local ok, phase = pcall(anim.getPhase)
        return ok and tostring(phase or '') == 'hold'
    end
    return false
end

local function spellSchool(spellId)
    spellId = tostring(spellId or '')
    if spellId == '' then return '' end
    local okSpell, spell = pcall(function()
        return core.magic.spells.records[spellId] or core.magic.spells.records[lower(spellId)]
    end)
    if not okSpell or not spell or not spell.effects then return '' end
    for _, entry in ipairs(spell.effects) do
        local effectId = entry and (entry.id or entry.effectId)
        local effect = effectId and core.magic.effects.records[effectId] or nil
        if effect and effect.school then
            local school = effect.school
            if type(school) == 'table' and school.id then school = school.id end
            return lower(school)
        end
    end
    return ''
end

local function preparationSoundConfig()
    local audio = cfg.preparedWindupAudio
    if type(audio) ~= 'table' then return {} end
    return audio
end

local function stopPreparedWindupSound(reason)
    local soundId = preparationSoundId
    if not soundId then return false end

    local stopped = false
    local err = nil
    if core.sound and type(core.sound.stopSound3d) == 'function' then
        local ok, result = pcall(core.sound.stopSound3d, soundId, self)
        stopped = ok
        if not ok then err = result end
    end

    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(TAG .. ' PREP SOUND STOP | spell=' .. tostring(preparationSoundSpellId) ..
            ' | source=' .. tostring(preparationSoundSource) .. ' | sound=' .. tostring(soundId) ..
            ' | reason=' .. tostring(reason or 'unknown') .. ' | ok=' .. tostring(stopped) ..
            (err and (' | error=' .. tostring(err)) or '')) end
    end

    preparationSoundId = nil
    preparationSoundSpellId = nil
    preparationSoundSource = nil
    return stopped
end

local function startPreparedWindupSound(spellId, source, prepareTime)
    stopPreparedWindupSound('replace')

    local audio = preparationSoundConfig()
    if audio.enabled == false or number(prepareTime, 0.0) <= 0.0 then return false end
    if not core.sound or type(core.sound.playSound3d) ~= 'function' then return false end

    local school = spellSchool(spellId)
    local soundId = tostring(((audio.soundBySchool or {})[school]) or audio.fallbackSoundId or '')
    if soundId == '' then return false end

    local ok, err = pcall(core.sound.playSound3d, soundId, self, {
        volume = math.max(0.0, number(audio.volume, 0.55)),
        pitch = math.max(0.01, number(audio.pitch, 1.0)),
        loop = true,
    })
    if ok then
        preparationSoundId = soundId
        preparationSoundSpellId = tostring(spellId or '')
        preparationSoundSource = tostring(source or 'prepared')
    end
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(TAG .. ' PREP SOUND START | spell=' .. tostring(spellId) .. ' | source=' .. tostring(source) ..
            ' | school=' .. tostring(school) .. ' | sound=' .. soundId .. ' | prepare=' ..
            string.format('%.3f', math.max(0.0, number(prepareTime, 0.0))) .. ' | ok=' .. tostring(ok) ..
            (ok and '' or (' | error=' .. tostring(err)))) end
    end
    return ok
end

local function stopPreparedAudio(reason)
    return stopPreparedWindupSound(reason)
end

local function playPreparedReleaseSound(spellId)
    local audio = cfg.preparedReleaseAudio or {}
    if audio.enabled == false or not core.sound or type(core.sound.playSound3d) ~= 'function' then return false end
    local school = spellSchool(spellId)
    local soundId = tostring(((audio.soundBySchool or {})[school]) or audio.fallbackSoundId or '')
    if soundId == '' then return false end
    local ok, err = pcall(core.sound.playSound3d, soundId, self, {
        volume = math.max(0.0, number(audio.volume, 1.0)),
        pitch = math.max(0.01, number(audio.pitch, 1.0)),
        loop = false,
    })
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(TAG .. ' RELEASE SOUND | spell=' .. tostring(spellId) .. ' | school=' .. tostring(school) .. ' | sound=' .. soundId .. ' | ok=' .. tostring(ok) .. (ok and '' or (' | error=' .. tostring(err)))) end
    end
    return ok
end

local function actionValue(actionKey)
    if type(input.getBooleanActionValue) ~= 'function' then return false end
    local ok, value = pcall(input.getBooleanActionValue, actionKey)
    return ok and value == true
end

local function readRequiemQuickCast()
    return actionValue(common.quickCastActionKey)
end

local function nativeOsscQuickCastPressed()
    local key = tostring(cfg.osscNativeQuickCastActionKey or 'OSSC_QuickCast')
    if key == '' or not input.actions or not input.actions[key] then return false end
    return actionValue(key)
end

local function warnOsscBindingConflict()
    if warnedOsscBindingConflict then return end
    warnedOsscBindingConflict = true
    if requiemDebugEnabled() then print(TAG .. ' OSSC QUICK CAST BINDING CONFLICT | native OSSC action is active; it must be unbound and the key assigned to ' .. tostring(common.quickCastActionKey)) end
    ui.showMessage(L('CastingControllerOsscBindingConflict'))
end

local function bindReadyAction()
    if readyActionBound then return true end
    local ok, err = pcall(input.bindAction, 'Use', async:callback(function(_, resolvedUse)
        local intercept = false
        if cfg.enabled ~= false and resolvedUse == true and spellStance() then
            local profile = profiles.get(selectedSpellId())
            intercept = profile ~= nil and tostring(profile.type or 'release') == 'release'
        end
        rawReadyCast = intercept and resolvedUse == true
        -- Only migrated RELEASE spells are suppressed. Existing channel spells
        -- and every unprofiled spell keep the native Ready-Magic path.
        if intercept then return false end
        return resolvedUse
    end), {})
    if not ok then
        if requiemDebugEnabled() then print(TAG .. ' READY ACTION BIND FAILED | error=' .. tostring(err)) end
        return false
    end
    readyActionBound = true
    if cfg.debugLogging == true then if requiemDebugEnabled() then print(TAG .. ' READY ACTION BOUND | Use -> profiled release preparation only') end end
    return true
end

local function setCastMode(mode, reason)
    currentCastMode = tostring(mode or 'none')
    castModeSafety = currentCastMode == 'none' and 0 or math.max(0.5, number(cfg.castModeSafetySeconds, 3.0))
    if cfg.debugLogging == true then if requiemDebugEnabled() then print(TAG .. ' MODE | ' .. currentCastMode .. ' | reason=' .. tostring(reason or '?')) end end
end

local function triggerOssc(mode)
    if not osscApiReady() then
        if not warnedNoApi then
            warnedNoApi = true
            if requiemDebugEnabled() then print(TAG .. ' ERROR | mandatory OSSC API unavailable: OSSC.triggerQuickCast') end
            ui.showMessage(L('CastingControllerMissingOssc'))
        end
        return false
    end

    setCastMode(mode, 'release')
    local ok, result = pcall(I.OSSC.triggerQuickCast)
    if not ok then
        if requiemDebugEnabled() then print(TAG .. ' OSSC TRIGGER ERROR | mode=' .. tostring(mode) .. ' | ' .. tostring(result)) end
        setCastMode('none', 'trigger-error')
        return false
    end
    if result == false then
        if cfg.debugLogging == true then if requiemDebugEnabled() then print(TAG .. ' OSSC TRIGGER REJECTED | mode=' .. tostring(mode)) end end
        setCastMode('none', 'trigger-rejected')
        return false
    end
    if cfg.debugLogging == true then if requiemDebugEnabled() then print(TAG .. ' OSSC TRIGGER | mode=' .. tostring(mode) .. ' | return=' .. tostring(result)) end end
    return true
end

local function triggerNative(mode)
    setCastMode(mode, 'ready-release')
    nativePulsePhase = 1
    if cfg.debugLogging == true then if requiemDebugEnabled() then print(TAG .. ' NATIVE PULSE QUEUED | mode=' .. tostring(mode)) end end
    return true
end

local function profileUsesDirectExecutor(profile)
    local executor = profiles.releaseExecutor(profile)
    return executor == 'conjuration-direct' or executor == 'bound-weapon-direct' or executor == 'bound-armor-direct' or executor == 'bound-shield-direct' or executor == 'self-buff-direct'
end

local function profileMaterializesInHeldPose(profile)
    return type(profile) == 'table' and profile.materializeInHeldPose == true
end

local function schedulePreparationRelease(reason)
    delayedPreparationRelease = {
        remaining = math.max(0.0, number(cfg.boundWeaponMaterializeHoldSeconds, 0.12)),
        reason = tostring(reason or 'bound-weapon-materialized'),
    }
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format('%s BOUND HELD-POSE WINDOW | %.3fs | reason=%s', TAG, delayedPreparationRelease.remaining, delayedPreparationRelease.reason)) end
    end
end

local function reserveDirectMagicCost(spellId, multiplier, source)
    local api = I.RequiemMagicCostTransaction
    if not api or type(api.reserveDirectCast) ~= 'function' then
        if requiemDebugEnabled() then print(TAG .. ' MAGIC COST RESERVATION API MISSING | spell=' .. tostring(spellId)) end
        return false, nil, 'missing-reservation-api'
    end
    local ok, success, tokenOrReason, finalCost = pcall(api.reserveDirectCast, spellId, multiplier or 1.0, source or 'prepared-reserve')
    if not ok then
        if requiemDebugEnabled() then print(TAG .. ' MAGIC COST RESERVE ERROR | spell=' .. tostring(spellId) .. ' | ' .. tostring(success)) end
        return false, nil, 'reserve-error'
    end
    if success ~= true then
        local reason = tostring(tokenOrReason or 'rejected')
        if reason == 'insufficient-magicka' then ui.showMessage(L('CastingControllerNotEnoughMagicka')) end
        if cfg.debugLogging == true then
            if requiemDebugEnabled() then print(TAG .. ' MAGIC COST RESERVE REJECT | spell=' .. tostring(spellId) .. ' | reason=' .. reason .. ' | required=' .. tostring(finalCost)) end
        end
        return false, nil, reason
    end
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(TAG .. ' MAGIC COST RESERVED | spell=' .. tostring(spellId) .. ' | token=' .. tostring(tokenOrReason) .. ' | final=' .. tostring(finalCost)) end
    end
    return true, tokenOrReason, finalCost
end

local function commitReservedMagicCost(token, spellId, source)
    if not token then return true end
    local api = I.RequiemMagicCostTransaction
    if not api or type(api.commitDirectReservation) ~= 'function' then
        if requiemDebugEnabled() then print(TAG .. ' MAGIC COST RESERVATION COMMIT API MISSING | token=' .. tostring(token)) end
        return false
    end
    local ok, success, detail = pcall(api.commitDirectReservation, token, spellId, source or 'prepared-release')
    if not ok or success ~= true then
        if requiemDebugEnabled() then print(TAG .. ' MAGIC COST RESERVATION COMMIT ERROR | token=' .. tostring(token) .. ' | detail=' .. tostring(detail or success)) end
        return false
    end
    return true
end

local function refundReservedMagicCost(token, reason)
    if not token then return true end
    local api = I.RequiemMagicCostTransaction
    if not api or type(api.refundDirectReservation) ~= 'function' then
        if requiemDebugEnabled() then print(TAG .. ' MAGIC COST RESERVATION REFUND API MISSING | token=' .. tostring(token)) end
        return false
    end
    local ok, success, detail = pcall(api.refundDirectReservation, token, reason or 'cancelled')
    if not ok or success ~= true then
        if requiemDebugEnabled() then print(TAG .. ' MAGIC COST RESERVATION REFUND ERROR | token=' .. tostring(token) .. ' | detail=' .. tostring(detail or success)) end
        return false
    end
    return true
end

local function prepareMagicCost(spellId, multiplier, source)
    local api = I.RequiemMagicCostTransaction
    if not api or type(api.prepareCast) ~= 'function' then
        if requiemDebugEnabled() then print(TAG .. ' MAGIC COST TRANSACTION API MISSING | spell=' .. tostring(spellId) .. ' | native/base cost will be used') end
        return false
    end
    local ok, result = pcall(api.prepareCast, spellId, multiplier or 1.0, source or 'casting-controller')
    if not ok then
        if requiemDebugEnabled() then print(TAG .. ' MAGIC COST PREPARE ERROR | spell=' .. tostring(spellId) .. ' | ' .. tostring(result)) end
        return false
    end
    return result ~= false
end


local function commitDirectMagicCost(spellId, multiplier, source)
    local api = I.RequiemMagicCostTransaction
    if not api or type(api.commitDirectCast) ~= 'function' then
        if requiemDebugEnabled() then print(TAG .. ' DIRECT MAGIC COST API MISSING | spell=' .. tostring(spellId)) end
        return false, 'missing-cost-api'
    end
    local ok, success, detail, finalCost = pcall(api.commitDirectCast, spellId, multiplier or 1.0, source or 'prepared-direct')
    if not ok then
        if requiemDebugEnabled() then print(TAG .. ' DIRECT MAGIC COST ERROR | spell=' .. tostring(spellId) .. ' | ' .. tostring(success)) end
        return false, 'cost-error'
    end
    if success ~= true then
        local reason = tostring(detail or 'rejected')
        if reason == 'insufficient-magicka' then ui.showMessage(L('CastingControllerNotEnoughMagicka')) end
        if cfg.debugLogging == true then if requiemDebugEnabled() then print(TAG .. ' DIRECT MAGIC COST REJECT | spell=' .. tostring(spellId) .. ' | reason=' .. reason) end end
        return false, reason
    end
    return true, detail, finalCost
end

local function executeProfiledRelease(spellId, profile, source, empowered, empoweredDef, reservationToken)
    local executor = profiles.releaseExecutor(profile)
    local magickaMultiplier = empowered and math.max(0.0, number(empoweredDef and empoweredDef.magickaMultiplier, 1.0)) or 1.0
    local durationMultiplier = empowered and math.max(0.0, number(empoweredDef and empoweredDef.durationMultiplier, 1.0)) or 1.0

    if executor == 'self-buff-direct' then
        local paid = reservationToken ~= nil
        if not paid then
            paid = commitDirectMagicCost(spellId, magickaMultiplier, source .. (empowered and '-empowered' or '-normal'))
        end
        if not paid then return false end

        local active = Actor.activeSpells(self)
        if not active then
            if reservationToken then refundReservedMagicCost(reservationToken, 'self-buff-active-spells-missing') end
            return false
        end

        -- Mage Armor is an exclusive family: recasting or switching ranks
        -- refreshes/replaces the previous barrier instead of stacking AR or the
        -- master's Less Physical Damage layer with itself.
        if type(profile) == 'table' and tostring(profile.exclusiveGroup or '') == 'mageArmor' then
            local mageArmorIds = {
                requiem_alt_mage_armor_1 = true,
                requiem_alt_mage_armor_2 = true,
                requiem_alt_mage_armor_3 = true,
            }
            local removeIds = {}
            for _, entry in pairs(active) do
                if mageArmorIds[lower(entry and entry.id or '')] and entry.activeSpellId then
                    removeIds[#removeIds + 1] = entry.activeSpellId
                end
            end
            for _, activeId in ipairs(removeIds) do
                pcall(function() active:remove(activeId) end)
            end
        end

        local effectIndices = {}
        if type(profile) == 'table' and type(profile.directEffects) == 'table' then
            for _, index in ipairs(profile.directEffects) do
                local value = tonumber(index)
                if value ~= nil then effectIndices[#effectIndices + 1] = math.max(0, math.floor(value)) end
            end
        end
        if #effectIndices == 0 then effectIndices[1] = 0 end

        local okAdd, errAdd = pcall(active.add, active, {
            id = spellId, effects = effectIndices, caster = self, stackable = false,
            ignoreResistances = true, ignoreSpellAbsorption = true, ignoreReflect = true,
        })
        if not okAdd then
            if requiemDebugEnabled() then print(TAG .. ' SELF BUFF DIRECT APPLY FAILED | spell=' .. tostring(spellId) .. ' | ' .. tostring(errAdd)) end
            if reservationToken then refundReservedMagicCost(reservationToken, 'self-buff-direct-apply-failed') end
            return false
        end
        if reservationToken and not commitReservedMagicCost(reservationToken, spellId, source .. '-release') then
            if requiemDebugEnabled() then print(TAG .. ' SELF BUFF DIRECT WARNING | effect applied but Magicka reservation commit failed | token=' .. tostring(reservationToken)) end
        end
        playPreparedReleaseSound(spellId)
        setCastMode('none', 'self-buff-direct-release')
        if cfg.debugLogging == true and requiemDebugEnabled() then
            print(string.format('%s SELF BUFF DIRECT RELEASE | spell=%s | source=%s | effects=%d | exclusive=%s',
                TAG, tostring(spellId), tostring(source), #effectIndices, tostring(profile and profile.exclusiveGroup or '')))
        end
        return true
    end

    if executor == 'bound-weapon-direct' then
        local paid = reservationToken ~= nil
        if not paid then
            paid = commitDirectMagicCost(spellId, magickaMultiplier, source .. (empowered and '-empowered' or '-normal'))
        end
        if not paid then return false end

        local markerSpellId = spellId
        local perkApi = I.RequiemPerks
        if perkApi and type(perkApi.isActive) == 'function' then
            local okBinding, hasBinding = pcall(perkApi.isActive, 'requiem.conjuration.mystic_binding')
            if okBinding and hasBinding == true then
                local skill = NPC.stats.skills.conjuration(self)
                local baseSkill = skill and tonumber(skill.base) or 0
                markerSpellId = conjurationDuration.boundMarkerId(spellId, baseSkill)
            end
        end
        local active = Actor.activeSpells(self)
        local okAdd, errAdd = pcall(active.add, active, {
            id = markerSpellId,
            effects = { 0 },
            stackable = true,
            ignoreResistances = true,
            ignoreSpellAbsorption = true,
            ignoreReflect = true,
        })
        if not okAdd then
            if requiemDebugEnabled() then print(TAG .. ' BOUND DIRECT APPLY FAILED | spell=' .. tostring(spellId) .. ' | ' .. tostring(errAdd)) end
            if reservationToken then refundReservedMagicCost(reservationToken, 'bound-direct-apply-failed') end
            return false
        end
        if reservationToken and not commitReservedMagicCost(reservationToken, spellId, source .. '-release') then
            if requiemDebugEnabled() then print(TAG .. ' BOUND DIRECT WARNING | marker applied but Magicka reservation commit failed | token=' .. tostring(reservationToken)) end
        end
        playPreparedReleaseSound(spellId)
        setCastMode('none', 'bound-direct-release')
        if cfg.debugLogging == true then
            if requiemDebugEnabled() then print(string.format('%s BOUND DIRECT RELEASE | spell=%s marker=%s | source=%s | heldPose=%s', TAG, tostring(spellId), tostring(markerSpellId), tostring(source), tostring(profileMaterializesInHeldPose(profile)))) end
        end
        return true
    end

    if executor == 'bound-armor-direct' then
        local paid = reservationToken ~= nil
        if not paid then
            paid = commitDirectMagicCost(spellId, magickaMultiplier, source .. (empowered and '-empowered' or '-normal'))
        end
        if not paid then return false end

        local markerSpellId = spellId
        local perkApi = I.RequiemPerks
        if perkApi and type(perkApi.isActive) == 'function' then
            local okMaelstrom, hasMaelstrom = pcall(perkApi.isActive, 'requiem.conjuration.mystic_maelstrom')
            if okMaelstrom and hasMaelstrom == true then
                local skill = NPC.stats.skills.conjuration(self)
                local baseSkill = skill and tonumber(skill.base) or 0
                markerSpellId = conjurationDuration.boundArmorMarkerId(spellId, baseSkill)
            end
        end

        local active = Actor.activeSpells(self)
        local okAdd, errAdd = pcall(active.add, active, {
            id = markerSpellId, effects = { 0 }, stackable = true,
            ignoreResistances = true, ignoreSpellAbsorption = true, ignoreReflect = true,
        })
        if not okAdd then
            if requiemDebugEnabled() then print(TAG .. ' BOUND ARMOR DIRECT APPLY FAILED | spell=' .. tostring(spellId) .. ' | ' .. tostring(errAdd)) end
            if reservationToken then refundReservedMagicCost(reservationToken, 'bound-armor-direct-apply-failed') end
            return false
        end
        if reservationToken and not commitReservedMagicCost(reservationToken, spellId, source .. '-release') then
            if requiemDebugEnabled() then print(TAG .. ' BOUND ARMOR DIRECT WARNING | marker applied but Magicka reservation commit failed | token=' .. tostring(reservationToken)) end
        end
        playPreparedReleaseSound(spellId)
        setCastMode('none', 'bound-armor-direct-release')
        if cfg.debugLogging == true then
            if requiemDebugEnabled() then print(string.format('%s BOUND ARMOR DIRECT RELEASE | spell=%s marker=%s | source=%s', TAG, tostring(spellId), tostring(markerSpellId), tostring(source))) end
        end
        return true
    end

    if executor == 'bound-shield-direct' then
        local shieldApi = I.RequiemBoundShield
        if not shieldApi or type(shieldApi.canCast) ~= 'function' then
            if requiemDebugEnabled() then print(TAG .. ' BOUND SHIELD DIRECT MISSING | interface=RequiemBoundShield') end
            if reservationToken then refundReservedMagicCost(reservationToken, 'bound-shield-interface-missing') end
            return false
        end
        local okCan, canCast = pcall(shieldApi.canCast, true)
        if not okCan or canCast ~= true then
            if reservationToken then refundReservedMagicCost(reservationToken, 'bound-shield-incompatible') end
            if cfg.debugLogging == true then
                if requiemDebugEnabled() then print(string.format('%s BOUND SHIELD DIRECT REJECT | spell=%s compatible=%s', TAG, tostring(spellId), tostring(okCan and canCast))) end
            end
            return false
        end

        local paid = reservationToken ~= nil
        if not paid then
            paid = commitDirectMagicCost(spellId, magickaMultiplier, source .. (empowered and '-empowered' or '-normal'))
        end
        if not paid then return false end

        local markerSpellId = spellId
        local perkApi = I.RequiemPerks
        if perkApi and type(perkApi.isActive) == 'function' then
            local okMaelstrom, hasMaelstrom = pcall(perkApi.isActive, 'requiem.conjuration.mystic_maelstrom')
            if okMaelstrom and hasMaelstrom == true then
                local skill = NPC.stats.skills.conjuration(self)
                local baseSkill = skill and tonumber(skill.base) or 0
                markerSpellId = conjurationDuration.boundShieldMarkerId(spellId, baseSkill)
            end
        end

        local active = Actor.activeSpells(self)
        local okAdd, errAdd = pcall(active.add, active, {
            id = markerSpellId, effects = { 0 }, stackable = true,
            ignoreResistances = true, ignoreSpellAbsorption = true, ignoreReflect = true,
        })
        if not okAdd then
            if requiemDebugEnabled() then print(TAG .. ' BOUND SHIELD DIRECT APPLY FAILED | spell=' .. tostring(spellId) .. ' | ' .. tostring(errAdd)) end
            if reservationToken then refundReservedMagicCost(reservationToken, 'bound-shield-direct-apply-failed') end
            return false
        end
        if reservationToken and not commitReservedMagicCost(reservationToken, spellId, source .. '-release') then
            if requiemDebugEnabled() then print(TAG .. ' BOUND SHIELD DIRECT WARNING | marker applied but Magicka reservation commit failed | token=' .. tostring(reservationToken)) end
        end
        playPreparedReleaseSound(spellId)
        setCastMode('none', 'bound-shield-direct-release')
        if cfg.debugLogging == true then
            if requiemDebugEnabled() then print(string.format('%s BOUND SHIELD DIRECT RELEASE | spell=%s marker=%s | source=%s', TAG, tostring(spellId), tostring(markerSpellId), tostring(source))) end
        end
        return true
    end

    if executor == 'conjuration-direct' then
        local conjuration = I.RequiemConjuration
        if not conjuration or type(conjuration.castDirect) ~= 'function' then
            if requiemDebugEnabled() then print(TAG .. ' DIRECT EXECUTOR MISSING | executor=conjuration-direct | spell=' .. tostring(spellId)) end
            if reservationToken then refundReservedMagicCost(reservationToken, 'direct-executor-missing') end
            return false
        end
        if type(conjuration.canDirectCast) == 'function' then
            local okCan, can = pcall(conjuration.canDirectCast, spellId)
            if not okCan or can ~= true then
                if requiemDebugEnabled() then print(TAG .. ' DIRECT EXECUTOR REJECT | executor=conjuration-direct | spell=' .. tostring(spellId)) end
                if reservationToken then refundReservedMagicCost(reservationToken, 'direct-executor-rejected') end
                return false
            end
        end

        local paid = reservationToken ~= nil
        if not paid then
            paid = commitDirectMagicCost(spellId, magickaMultiplier, source .. (empowered and '-empowered' or '-normal'))
        end
        if not paid then return false end

        local placement = resolveSummonPlacement() or {}
        local ok, success, instanceId = pcall(conjuration.castDirect, spellId, {
            source = source,
            empowered = empowered == true,
            durationMultiplier = durationMultiplier,
            spawnX = placement.spawnX,
            spawnY = placement.spawnY,
            spawnZ = placement.spawnZ,
            spawnRange = placement.spawnRange,
            extendedBinding = placement.extendedBinding == true,
        })
        if not ok or success ~= true then
            if requiemDebugEnabled() then print(TAG .. ' DIRECT EXECUTOR ERROR | executor=conjuration-direct | spell=' .. tostring(spellId) .. ' | result=' .. tostring(success)) end
            if reservationToken then refundReservedMagicCost(reservationToken, 'direct-executor-failed') end
            return false
        end
        if reservationToken and not commitReservedMagicCost(reservationToken, spellId, source .. '-release') then
            if requiemDebugEnabled() then print(TAG .. ' DIRECT EXECUTOR WARNING | summon succeeded but Magicka reservation commit failed | token=' .. tostring(reservationToken)) end
        end
        playPreparedReleaseSound(spellId)
        setCastMode('none', 'prepared-direct-release')
        if cfg.debugLogging == true then
            if requiemDebugEnabled() then print(string.format('%s DIRECT RELEASE | spell=%s | source=%s | empowered=%s | magicka=x%.2f | duration=x%.2f | instance=%s',
                TAG, tostring(spellId), tostring(source), tostring(empowered == true), magickaMultiplier, durationMultiplier, tostring(instanceId))) end
        end
        return true
    end

    return false
end

local function enqueueContext(spellId, source, empowered, empoweredDef)
    contextSerial = contextSerial + 1
    local ctx = {
        serial = contextSerial,
        spellId = tostring(spellId),
        source = tostring(source),
        empowered = empowered == true,
        elapsed = 0.0,
        durationMultiplier = empowered and math.max(0.0, number(empoweredDef and empoweredDef.durationMultiplier, 1.0)) or 1.0,
        magickaMultiplier = empowered and math.max(0.0, number(empoweredDef and empoweredDef.magickaMultiplier, 1.0)) or 1.0,
    }
    pendingContexts[#pendingContexts + 1] = ctx
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format(
            '%s CONTEXT QUEUE | serial=%d | spell=%s | source=%s | empowered=%s | duration=x%.2f | magicka=x%.2f | queue=%d',
            TAG, ctx.serial, ctx.spellId, ctx.source, tostring(ctx.empowered), ctx.durationMultiplier, ctx.magickaMultiplier, #pendingContexts
        )) end
    end
    return ctx
end

local function consumeCastContext(spellId)
    spellId = lower(spellId)
    for i = #pendingContexts, 1, -1 do
        local ctx = pendingContexts[i]
        if lower(ctx.spellId) == spellId then
            table.remove(pendingContexts, i)
            if cfg.debugLogging == true then
                if requiemDebugEnabled() then print(string.format('%s CONTEXT CONSUME | serial=%d | spell=%s | remaining=%d', TAG, ctx.serial, tostring(ctx.spellId), #pendingContexts)) end
            end
            return ctx
        end
    end
    return nil
end

local function resetPressState()
    pressElapsed = 0.0
    powerReady = false
    profileReady = false
    pressKind = nil
    pressSpellId = nil
    pressProvider = nil
    pressProfile = nil
    preparationAnimationStarted = false
    pressCostReservation = nil
end

local function beginPress()
    pressElapsed = 0.0
    powerReady = false
    profileReady = false
    pressSpellId = selectedSpellId()
    pressProvider = channelSpellProvider(pressSpellId)
    pressProfile = profiles.get(pressSpellId)
    preparationAnimationStarted = false
    pressCostReservation = nil

    if pressProfile and tostring(pressProfile.type or 'release') == 'release' then
        if not profiles.quickCastEnabled(pressProfile) then
            pressKind = 'blocked'
            ui.showMessage(L('CastingControllerQuickCastDisabled'))
            if cfg.debugLogging == true then if requiemDebugEnabled() then print(TAG .. ' PROFILE QUICK BLOCKED | spell=' .. tostring(pressSpellId)) end end
            return
        end

        pressKind = 'profiled-release'
        if profileUsesDirectExecutor(pressProfile) then
            local reserved, token, reason = reserveDirectMagicCost(pressSpellId, 1.0, 'quick-preparation')
            if not reserved then
                pressKind = 'blocked'
                setCastMode('none', 'quick-reserve-rejected')
                if cfg.debugLogging == true then if requiemDebugEnabled() then print(TAG .. ' PROFILE PREPARE BLOCKED | spell=' .. tostring(pressSpellId) .. ' | reason=' .. tostring(reason)) end end
                return
            end
            pressCostReservation = token
        end
        local prepareTime = profiles.prepareTime(pressProfile, false)
        startCastingVfx(pressSpellId, 'quick')
        preparationAnimationStarted = startPreparationAnimation(prepareTime, pressProfile)
        startPreparedWindupSound(pressSpellId, 'quick', prepareTime)
        setCastMode('preparing', 'profiled-quickcast-down')
        if prepareTime <= 0 then profileReady = true; setCastMode('ready', 'zero-prepare'); stopPreparedWindupSound('quick-ready-zero') end
        if cfg.debugLogging == true then
            if requiemDebugEnabled() then print(string.format('%s PROFILE DOWN | spell=%s | prepare=%.3f | animation=%s', TAG, tostring(pressSpellId), prepareTime, tostring(preparationAnimationStarted))) end
        end
        return
    end

    if pressProvider then
        pressKind = 'channel'
        setCastMode('channel', 'quickcast-down')
        local started = setChannel(true, 'ossc-quickcast-down', pressProvider)
        if cfg.debugLogging == true then
            if requiemDebugEnabled() then print(TAG .. ' DOWN | kind=channel | provider=' .. tostring(pressProvider) .. ' | spell=' .. tostring(pressSpellId) .. ' | started=' .. tostring(started)) end
        end
    else
        pressKind = 'legacy-normal'
        if cfg.debugLogging == true then if requiemDebugEnabled() then print(TAG .. ' DOWN | kind=legacy-normal | spell=' .. tostring(pressSpellId or '<item-or-none>')) end end
    end
end

local function updateHeld(dt)
    pressElapsed = pressElapsed + math.max(0, number(dt, 0))

    if pressKind == 'profiled-release' then
        if profileReady then return end
        local threshold = profiles.prepareTime(pressProfile, false)
        local animationReady = preparationAnimationStarted and preparationAnimationReady()
        if (preparationAnimationStarted and animationReady) or ((not preparationAnimationStarted) and pressElapsed >= threshold) then
            profileReady = true
            setCastMode('ready', 'profile-prepared')
            stopPreparedWindupSound('quick-ready-silent')
            if cfg.showSpellReadyMessage ~= false then ui.showMessage(L('CastingControllerSpellReady')) end
            if cfg.debugLogging == true then
                if requiemDebugEnabled() then print(string.format('%s PROFILE READY | held=%.3f | required=%.3f | animationReady=%s | spell=%s', TAG, pressElapsed, threshold, tostring(animationReady), tostring(pressSpellId))) end
            end
        end
        return
    end

    if pressKind ~= 'legacy-normal' or powerReady then return end
    local threshold = math.max(0.05, number(cfg.powerHoldSeconds, 0.45))
    if pressElapsed >= threshold then
        powerReady = true
        setCastMode('power', 'legacy-threshold')
        if cfg.showPowerReadyMessage ~= false then ui.showMessage(L('CastingControllerPowerReady')) end
        if cfg.debugLogging == true then
            if requiemDebugEnabled() then print(string.format('%s LEGACY POWER READY | held=%.3f | threshold=%.3f | spell=%s', TAG, pressElapsed, threshold, tostring(pressSpellId or '<item-or-none>'))) end
        end
    end
end

local function endPress()
    if pressKind == 'channel' then
        setChannel(false, 'ossc-quickcast-up', pressProvider)
        if cfg.debugLogging == true then if requiemDebugEnabled() then print(string.format('%s UP | kind=channel | held=%.3f | spell=%s', TAG, pressElapsed, tostring(pressSpellId))) end end
        setCastMode('none', 'channel-release')

    elseif pressKind == 'profiled-release' then
        if profileReady then
            stopPreparedAudio('quick-release')
            if preparationAnimationStarted then stopPreparationAnimation('profile-release', true) end
            if cfg.debugLogging == true then if requiemDebugEnabled() then print(string.format('%s PROFILE RELEASE CAST | held=%.3f | spell=%s', TAG, pressElapsed, tostring(pressSpellId))) end end
            local directProfile = profileUsesDirectExecutor(pressProfile)
            local direct = executeProfiledRelease(pressSpellId, pressProfile, 'quick', false, nil, pressCostReservation)
            stopCastingVfx(direct and 'quick-release' or 'quick-release-failed')
            if direct then
                pressCostReservation = nil
            elseif directProfile then
                -- Direct profiles never fall back to a second native cast. Any
                -- reservation is refunded by the direct executor on failure.
                pressCostReservation = nil
                setCastMode('none', 'quick-direct-failed')
            else
                -- Future non-direct profiled spell executors may still use OSSC.
                prepareMagicCost(pressSpellId, 1.0, 'quick-normal')
                enqueueContext(pressSpellId, 'quick', false, nil)
                triggerOssc('normal')
            end
        else
            stopPreparedAudio('quick-cancel-early')
            stopCastingVfx('quick-cancel-early')
            if preparationAnimationStarted then stopPreparationAnimation('profile-cancel-early', false) end
            if pressCostReservation then
                refundReservedMagicCost(pressCostReservation, 'quick-cancel-early')
                pressCostReservation = nil
            end
            if cfg.debugLogging == true then
                if requiemDebugEnabled() then print(string.format('%s PROFILE CANCEL EARLY | held=%.3f | required=%.3f | spell=%s', TAG, pressElapsed, profiles.prepareTime(pressProfile, false), tostring(pressSpellId))) end
            end
            setCastMode('none', 'profile-cancel-early')
        end

    elseif pressKind == 'legacy-normal' then
        local mode = powerReady and 'power' or 'normal'
        if cfg.debugLogging == true then if requiemDebugEnabled() then print(string.format('%s UP | kind=%s | held=%.3f | spell=%s', TAG, mode, pressElapsed, tostring(pressSpellId or '<item-or-none>'))) end end
        triggerOssc(mode)

    elseif pressKind == 'blocked' then
        if cfg.debugLogging == true then if requiemDebugEnabled() then print(TAG .. ' PROFILE BLOCKED RELEASE | spell=' .. tostring(pressSpellId)) end end
        setCastMode('none', 'profile-blocked')
    end

    resetPressState()
end

local function resetReadyState()
    readyElapsed = 0.0
    readyPrepared = false
    readySpellId = nil
    readyProfile = nil
    readyEmpowered = false
    readyEmpoweredDef = nil
    readyAnimationStarted = false
    readyCostReservation = nil
end

local function beginReadyPress()
    -- Do not allow two preparation authorities to overlap.
    if pressKind ~= nil then return end
    readySpellId = selectedSpellId()
    readyProfile = profiles.get(readySpellId)
    if not readyProfile or tostring(readyProfile.type or 'release') ~= 'release' then
        resetReadyState()
        return
    end

    if readyProfile.requireSpellStance == true and not spellStance() then
        ui.showMessage(L('CastingControllerBoundWeaponNeedsMagicReady'))
        if cfg.debugLogging == true then if requiemDebugEnabled() then print(TAG .. ' BOUND PREPARE BLOCKED | spell stance required | spell=' .. tostring(readySpellId)) end end
        resetReadyState()
        setCastMode('none', 'bound-requires-spell-stance')
        return
    end

    readyElapsed = 0.0
    readyPrepared = false
    readyCostReservation = nil
    readyEmpowered, readyEmpoweredDef = empoweredForReady(readyProfile)
    local magickaMultiplier = readyEmpowered and math.max(0.0, number(readyEmpoweredDef and readyEmpoweredDef.magickaMultiplier, 1.0)) or 1.0
    if profileUsesDirectExecutor(readyProfile) then
        local reserved, token, reason = reserveDirectMagicCost(readySpellId, magickaMultiplier, readyEmpowered and 'ready-empowered-preparation' or 'ready-preparation')
        if not reserved then
            if cfg.debugLogging == true then
                if requiemDebugEnabled() then print(TAG .. ' READY PREPARE BLOCKED | spell=' .. tostring(readySpellId) .. ' | empowered=' .. tostring(readyEmpowered) .. ' | reason=' .. tostring(reason)) end
            end
            resetReadyState()
            setCastMode('none', 'ready-reserve-rejected')
            return
        end
        readyCostReservation = token
    end
    local prepareTime = profiles.prepareTime(readyProfile, readyEmpowered)
    startCastingVfx(readySpellId, readyEmpowered and 'ready-empowered' or 'ready')
    readyAnimationStarted = startPreparationAnimation(prepareTime, readyProfile)
    startPreparedWindupSound(readySpellId, readyEmpowered and 'ready-empowered' or 'ready', prepareTime)
    setCastMode(readyEmpowered and 'empowered-preparing' or 'ready-preparing', 'ready-magic-down')
    if prepareTime <= 0 then
        readyPrepared = true
        setCastMode(readyEmpowered and 'empowered-ready' or 'ready', 'ready-zero-prepare')
        stopPreparedWindupSound(readyEmpowered and 'ready-empowered-zero' or 'ready-zero')
    end
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format(
            '%s READY DOWN | spell=%s | prepare=%.3f | empowered=%s | perk=%s | animation=%s',
            TAG, tostring(readySpellId), prepareTime, tostring(readyEmpowered),
            tostring(readyEmpoweredDef and readyEmpoweredDef.requiredPerk or 'none'), tostring(readyAnimationStarted)
        )) end
    end
end

local function updateReadyHeld(dt)
    if not readyProfile then return end
    if lower(selectedSpellId()) ~= lower(readySpellId) then
        stopPreparedAudio('ready-spell-changed')
        stopCastingVfx('ready-spell-changed')
        if readyAnimationStarted then stopPreparationAnimation('ready-spell-changed', false) end
        if readyCostReservation then
            refundReservedMagicCost(readyCostReservation, 'ready-spell-changed')
            readyCostReservation = nil
        end
        if cfg.debugLogging == true then if requiemDebugEnabled() then print(TAG .. ' READY CANCEL | selected spell changed') end end
        resetReadyState()
        setCastMode('none', 'ready-spell-changed')
        return
    end

    readyElapsed = readyElapsed + math.max(0.0, number(dt, 0.0))
    if readyPrepared then return end
    local threshold = profiles.prepareTime(readyProfile, readyEmpowered)
    local animationReady = readyAnimationStarted and preparationAnimationReady()
    if (readyAnimationStarted and animationReady) or ((not readyAnimationStarted) and readyElapsed >= threshold) then
        readyPrepared = true
        setCastMode(readyEmpowered and 'empowered-ready' or 'ready', 'ready-profile-prepared')
        stopPreparedWindupSound(readyEmpowered and 'ready-empowered-silent' or 'ready-silent')
        if cfg.showSpellReadyMessage ~= false then
            ui.showMessage(L(readyEmpowered and 'CastingControllerEmpoweredReady' or 'CastingControllerSpellReady'))
        end
        if cfg.debugLogging == true then
            if requiemDebugEnabled() then print(string.format('%s READY PREPARED | held=%.3f | required=%.3f | animationReady=%s | spell=%s | empowered=%s', TAG, readyElapsed, threshold, tostring(animationReady), tostring(readySpellId), tostring(readyEmpowered))) end
        end
    end
end

local function endReadyPress()
    if not readyProfile then
        resetReadyState()
        return
    end

    if not readyPrepared then
        stopPreparedAudio('ready-cancel-early')
        stopCastingVfx('ready-cancel-early')
        if readyAnimationStarted then stopPreparationAnimation('ready-cancel-early', false) end
        if readyCostReservation then
            refundReservedMagicCost(readyCostReservation, 'ready-cancel-early')
            readyCostReservation = nil
        end
        if cfg.debugLogging == true then
            if requiemDebugEnabled() then print(string.format('%s READY CANCEL EARLY | held=%.3f | required=%.3f | spell=%s', TAG, readyElapsed, profiles.prepareTime(readyProfile, readyEmpowered), tostring(readySpellId))) end
        end
        resetReadyState()
        setCastMode('none', 'ready-cancel-early')
        return
    end

    local spellId = readySpellId
    local profile = readyProfile
    local empowered = readyEmpowered == true
    local empoweredDef = readyEmpoweredDef
    local magickaMultiplier = empowered and math.max(0.0, number(empoweredDef and empoweredDef.magickaMultiplier, 1.0)) or 1.0
    stopPreparedAudio('ready-release')
    local heldPoseMaterialization = readyAnimationStarted and profileMaterializesInHeldPose(profile)
    if readyAnimationStarted and not heldPoseMaterialization then stopPreparationAnimation('ready-release', true) end

    local directProfile = profileUsesDirectExecutor(profile)
    local direct = executeProfiledRelease(spellId, profile, 'ready', empowered, empoweredDef, readyCostReservation)
    if heldPoseMaterialization then
        if direct then schedulePreparationRelease('bound-weapon-materialized')
        else stopPreparationAnimation('bound-weapon-release-failed', false) end
    end
    stopCastingVfx(direct and 'ready-release' or 'ready-release-failed')
    if direct then
        readyCostReservation = nil
    elseif directProfile then
        -- Never resurrect the old native second-cast path for direct profiles.
        -- The executor refunds its reservation if it fails before effect release.
        readyCostReservation = nil
        setCastMode('none', 'ready-direct-failed')
    else
        -- Compatibility fallback for future non-direct profiled effects.
        prepareMagicCost(spellId, magickaMultiplier, empowered and 'ready-empowered' or 'ready-normal')
        enqueueContext(spellId, 'ready', empowered, empoweredDef)
        triggerNative(empowered and 'empowered' or 'normal')
    end
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format('%s READY RELEASE CAST | spell=%s | empowered=%s | direct=%s | magicka=x%.2f | duration=x%.2f', TAG, tostring(spellId), tostring(empowered), tostring(direct), magickaMultiplier, empowered and number(empoweredDef and empoweredDef.durationMultiplier, 1.0) or 1.0)) end
    end
    resetReadyState()
end

local function applyNativePulse()
    if nativePulsePhase == 1 then
        if self.controls then self.controls.use = self.ATTACK_TYPE.Any end
        nativePulsePhase = 2
    elseif nativePulsePhase == 2 then
        if self.controls then self.controls.use = self.ATTACK_TYPE.NoAttack end
        nativePulsePhase = 0
        if cfg.debugLogging == true then if requiemDebugEnabled() then print(TAG .. ' NATIVE PULSE RELEASE') end end
    end
end

local function expireContexts(dt)
    local timeout = math.max(0.5, number(cfg.castContextTimeoutSeconds, 4.0))
    for i = #pendingContexts, 1, -1 do
        local ctx = pendingContexts[i]
        ctx.elapsed = number(ctx.elapsed, 0.0) + dt
        if ctx.elapsed >= timeout then
            if cfg.debugLogging == true then if requiemDebugEnabled() then print(TAG .. ' CONTEXT EXPIRE | serial=' .. tostring(ctx.serial) .. ' | spell=' .. tostring(ctx.spellId)) end end
            table.remove(pendingContexts, i)
        end
    end
end

local function resetInput(reason)
    stopPreparedAudio(reason or 'reset')
    stopCastingVfx(reason or 'reset')
    if pressKind == 'channel' then setChannel(false, reason or 'reset', pressProvider) end
    if pressKind == 'profiled-release' and preparationAnimationStarted then stopPreparationAnimation(reason or 'reset', false) end
    if readyProfile and readyAnimationStarted then stopPreparationAnimation(reason or 'reset-ready', false) end
    if pressCostReservation then
        refundReservedMagicCost(pressCostReservation, reason or 'reset')
        pressCostReservation = nil
    end
    if readyCostReservation then
        refundReservedMagicCost(readyCostReservation, reason or 'reset-ready')
        readyCostReservation = nil
    end
    rawQuickCast = false
    lastRawQuickCast = false
    rawReadyCast = false
    lastRawReadyCast = false
    resetPressState()
    resetReadyState()
    nativePulsePhase = 0
    pendingContexts = {}
    delayedPreparationRelease = nil
    if self.controls then self.controls.use = self.ATTACK_TYPE.NoAttack end
    setCastMode('none', reason or 'reset')
end

local function parseCastingState(data)
    if type(data) == 'boolean' then return data end
    if type(data) ~= 'table' then return nil end
    if data.isCasting ~= nil then return data.isCasting == true end
    if data.casting ~= nil then return data.casting == true end
    if data.active ~= nil then return data.active == true end
    if data.state ~= nil then
        local s = lower(data.state)
        if s == 'start' or s == 'started' or s == 'casting' or s == 'active' then return true end
        if s == 'stop' or s == 'stopped' or s == 'finished' or s == 'inactive' then return false end
    end
    return nil
end

local function onOsscCastingState(data)
    local active = parseCastingState(data)
    if cfg.debugLogging == true then if requiemDebugEnabled() then print(TAG .. ' OSSC CASTING STATE | active=' .. tostring(active) .. ' | payload=' .. tostring(data)) end end
    if active == false
        and currentCastMode ~= 'channel'
        and currentCastMode ~= 'preparing'
        and currentCastMode ~= 'ready'
        and currentCastMode ~= 'ready-preparing'
        and currentCastMode ~= 'empowered-preparing'
        and currentCastMode ~= 'empowered-ready'
    then
        setCastMode('none', 'ossc-cast-finished')
    end
end

local function onFrame(dt)
    if cfg.enabled == false or core.isWorldPaused() then return end
    if delayedPreparationRelease then
        delayedPreparationRelease.remaining = delayedPreparationRelease.remaining - math.max(0.0, number(dt, 0.0))
        if delayedPreparationRelease.remaining <= 0 then
            local reason = delayedPreparationRelease.reason
            delayedPreparationRelease = nil
            stopPreparationAnimation(reason, true)
            if cfg.debugLogging == true then if requiemDebugEnabled() then print(TAG .. ' BOUND HELD-POSE RELEASE | reason=' .. tostring(reason)) end end
        end
    end
    if not readyActionBound then bindReadyAction() end

    -- v0.96z81fw: own the physical Quick Cast action.  OSSC's native action is
    -- observed only to diagnose a double-binding; it is never wrapped/intercepted.
    rawQuickCast = readRequiemQuickCast()
    if nativeOsscQuickCastPressed() then warnOsscBindingConflict() end

    if osscApiReady() then
        if rawQuickCast and not lastRawQuickCast then
            beginPress()
        elseif rawQuickCast and lastRawQuickCast then
            updateHeld(dt)
        elseif not rawQuickCast and lastRawQuickCast then
            endPress()
        end
        lastRawQuickCast = rawQuickCast
    end

    if rawReadyCast and not lastRawReadyCast then
        beginReadyPress()
    elseif rawReadyCast and lastRawReadyCast then
        updateReadyHeld(dt)
    elseif not rawReadyCast and lastRawReadyCast then
        endReadyPress()
    end
    lastRawReadyCast = rawReadyCast

    applyNativePulse()
end

local function onUpdate(dt)
    dt = math.max(0, number(dt, 0))
    expireContexts(dt)
    if currentCastMode == 'none' or currentCastMode == 'channel'
        or currentCastMode == 'preparing' or currentCastMode == 'ready'
        or currentCastMode == 'ready-preparing' or currentCastMode == 'empowered-preparing'
        or currentCastMode == 'empowered-ready'
    then return end
    castModeSafety = math.max(0, castModeSafety - dt)
    if castModeSafety <= 0 then setCastMode('none', 'safety-timeout') end
end

local function onInit()
    resetInput('init')
    bindReadyAction()
    if requiemDebugEnabled() then print(TAG .. ' v0.96z81gs CAST VFX PARITY | input=' .. tostring(common.quickCastActionKey) .. ' | Quick+Ready/Empowered share timed windup | profiled summons release DIRECTLY | native OSSC Quick Cast must be unbound') end
end

return {
    interfaceName = 'RequiemCastingController',
    interface = {
        version = 4,
        getMode = function() return currentCastMode end,
        isPowerCast = function() return currentCastMode == 'power' or currentCastMode == 'empowered' or currentCastMode == 'empowered-ready' end,
        isEmpoweredCast = function() return currentCastMode == 'empowered' or currentCastMode == 'empowered-ready' or currentCastMode == 'empowered-preparing' end,
        isChanneling = function() return currentCastMode == 'channel' end,
        getQuickCastActionKey = function() return common.quickCastActionKey end,
        getSelectedProfile = function() return profiles.get(selectedSpellId()) end,
        consumeCastContext = consumeCastContext,
    },
    engineHandlers = {
        onInit = onInit,
        onLoad = function() resetInput('load'); bindReadyAction() end,
        onInactive = function() resetInput('inactive') end,
        onFrame = onFrame,
        onUpdate = onUpdate,
    },
    eventHandlers = {
        OSSC_CastingState = onOsscCastingState,
    },
}
