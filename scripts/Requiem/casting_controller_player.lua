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
-- Prepared release resumes the same timeline; its release key gates one direct effect.
-- Own gestures share hand selection; providers retain channel gameplay ownership.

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
if I.AnimationController and I.AnimationController.addTextKeyHandler then
    I.AnimationController.addTextKeyHandler('',castVfx.filterReadyMagicTextKey)
end
local common = require('scripts.Requiem.guard_common')
local gameplayInput = require('scripts.Requiem.gameplay_input')
local READY_USE_INPUT = 'RequiemPreparedUse'
local conjurationDuration = require('scripts.Requiem.conjuration_duration')
local mageArmorDuration = require('scripts.Requiem.mage_armor_duration')
local castingStatus = require('scripts.Requiem.casting_status_rules')

local function mageArmorDurationPreview(spellId)
    local stat = types.NPC.stats.skills.alteration(self)
    local skill = stat and stat.base or 0
    return mageArmorDuration.preview(spellId, skill, function(id)
        local api = I.RequiemPerks
        return api and type(api.isActive) == 'function' and api.isActive(id) == true
    end)
end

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
local pressPreparationSeconds = nil
local powerReady = false
local profileReady = false
local pressKind = nil -- legacy-normal | channel | profiled-release | blocked
local pressSpellId = nil
local pressProvider = nil
local pressProfile = nil
local pressScrollSource = nil
local preparationAnimationStarted = false
local pressCostReservation = nil
local quickReleasePending = false

-- PART 2 Ready-Magic state, intentionally separate from Quick Cast so the
-- accepted channel/legacy paths above are minimally disturbed.
local readyActionBound = false
-- The resolved upstream value remains observable after our native Use return
-- is intercepted, including menu entry between binding resolution and onFrame.
local rawResolvedUse = false
gameplayInput.registerCastingAction(common.quickCastActionKey)
gameplayInput.registerPhysical(READY_USE_INPUT, function() return rawResolvedUse end, true)
local rawReadyCast = false
local lastRawReadyCast = false
local readyElapsed = 0.0
local readyPreparationSeconds = nil
local readyPrepared = false
local readySpellId = nil
local readyProfile = nil
local readyEmpowered = false
local readyEmpoweredDef = nil
local readyAnimationStarted = false
local readyCostReservation = nil
local readyCostReservationAmount = nil
local readyChannelProvider = nil
local readyScrollSource = nil
local pendingScrollRelease = nil
local readyReleasePending = false
local nativePulsePhase = 0
local delayedPreparationRelease = nil

-- Cast context is consumed by Conjuration when the successful active-spell
-- marker appears. It carries only effect metadata, never the casting itself.
local contextSerial = 0
local pendingContexts = {}

local currentCastMode = 'none'
local castModeSafety = 0.0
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

local function selectedStaffEnchantment()
    -- Owned staff/hit-only ENCH records carry display/charge metadata. They
    -- must not enter a native/OSSC fallback; learned spells remain usable.
    if selectedSpellId() ~= nil or not Actor.getSelectedEnchantedItem then return false end
    local item=Actor.getSelectedEnchantedItem(self)
    return item~=nil and (require('scripts.Requiem.staff_charge').isStaff(item)
        or require('scripts.Requiem.bow_enchantments').meleeSource(item)~=nil
        or require('scripts.Requiem.channel_item_profiles').forItem(item,true)~=nil)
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
    local profile = profiles.get(id)
    if profile and profile.type == 'channel' and profile.channelProvider then return profile.channelProvider end
    if profile and profile.type == 'channel' and profile.channelInterface then return id end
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

local function channelInterface(provider)
    local profile = profiles.get(provider)
    if profile and profile.channelInterface then return I[profile.channelInterface] end
    if provider == 'telekinesis' then return I.RequiemTelekinesis end
    if tostring(provider or ''):find('detect-', 1, true) == 1 then return I.RequiemDetectChannel end
    return I.RequiemReflectChannel
end

local channelPreparation = nil
local ritualControlState = nil
local function setRitualMovementLocked(locked, reason)
    local Player=types.Player
    local switches=Player and Player.CONTROL_SWITCH
    if not switches then return end
    if locked then
        if not ritualControlState then
            ritualControlState={
                controls=Player.getControlSwitch(self,switches.Controls),
                jumping=Player.getControlSwitch(self,switches.Jumping),
            }
        end
        Player.setControlSwitch(self,switches.Controls,false)
        Player.setControlSwitch(self,switches.Jumping,false)
        if self.controls then
            self.controls.movement=0; self.controls.sideMovement=0
            self.controls.jump=false; self.controls.run=false
        end
    elseif ritualControlState then
        Player.setControlSwitch(self,switches.Controls,ritualControlState.controls~=false)
        Player.setControlSwitch(self,switches.Jumping,ritualControlState.jumping~=false)
        ritualControlState=nil
    end
end

local function setChannel(active, reason, provider, options)
    if not active and channelPreparation and channelPreparation.provider == provider then
        channelPreparation.cancel(reason)
        channelPreparation = nil
    end
    local scrolls = I.RequiemChannelScrolls
    local scrollSource = options and options.castSource
    if active and castingStatus.blocksSpell(self,scrollSource) then return false end
    if active and scrollSource then
        if not scrolls or not scrolls.isCurrentSource(scrollSource) then return false end
        if not scrolls.isActiveSource(scrollSource) then
            -- Preparation owns the animation while the GLOBAL authority debits
            -- exactly one scroll. A waiting receipt is not a running effect.
            return scrolls.requestActivation(scrollSource, function(paid)
                local owner = (pressScrollSource and pressScrollSource.token == scrollSource.token)
                    or (readyScrollSource and readyScrollSource.token == scrollSource.token)
                if not owner then return end
                if not paid or not scrolls.isActiveSource(scrollSource)
                    or not setChannel(true, reason, provider, options) then
                    scrolls.cancel(scrollSource, 'scroll-start-failed')
                    if I.RequiemCastingController then I.RequiemCastingController.interrupt('scroll-start-failed') end
                end
            end)
        end
    end
    local iface = channelInterface(provider)
    if not iface or type(iface.setExternalActive) ~= 'function' then
        if cfg.debugLogging == true then if requiemDebugEnabled() then print(TAG .. ' CHANNEL ROUTE FAILED | provider=' .. tostring(provider) .. ' | interface unavailable') end end
        return false
    end

    local ok, result
    local providerName = tostring(provider or ''):gsub('^detect%-', '')
    if tostring(provider or ''):find('detect-', 1, true) == 1 then
        ok, result = pcall(iface.setExternalActive, active == true, reason or 'ossc-quickcast', providerName, options)
    else
        ok, result = pcall(iface.setExternalActive, active == true, reason or 'ossc-quickcast', provider, options)
    end
    if not ok then
        if requiemDebugEnabled() then print(TAG .. ' CHANNEL ROUTE ERROR | provider=' .. tostring(provider) .. ' | ' .. tostring(result)) end
        return false
    end
    local started = result ~= false
    if active and scrollSource then
        if started and not scrolls.confirmActivated(scrollSource) then
            -- A provider replacement/stop may have invalidated this receipt
            -- during its start callback. Never keep an unpaid held effect.
            pcall(iface.setExternalActive, false, 'scroll-confirm-failed', providerName, options)
            started = false
        end
        if not started then
            scrolls.cancel(scrollSource, 'provider-rejected')
            ui.showMessage(L(scrollSource.kind=='enchantedItem' and 'ChannelItemStartFailed' or 'ChannelScrollStartFailedMessage'))
        end
    end
    if active and started then
        local spellId
        if scrollSource then
            -- The authenticated capability exposes kind/token/recordId only.
            local definitions=require(scrollSource.kind=='enchantedItem'
                and 'scripts.Requiem.channel_item_profiles' or 'scripts.Requiem.channel_scroll_rules')
            local definition=definitions.declaredByRecord(scrollSource.recordId)
            spellId=definition and definition.spellId
        else spellId=selectedSpellId() end
        castVfx.release(spellId)
    end
    return started
end

local function startPreparationAnimation(preparationSeconds, castProfile, castMode, spellId)
    local anim = I.RequiemChannelAnimation
    if not anim or type(anim.start) ~= 'function' then return false end
    local profileKey = (type(castProfile) == 'table' and tostring(castProfile.animationProfile or 'default')) or 'default'
    local ok, result = pcall(anim.start, profileKey, preparationSeconds, false, castMode, spellId, castProfile)
    return ok and result ~= false
end

local function stopPreparationAnimation(reason, finish)
    local anim = I.RequiemChannelAnimation
    if not anim or type(anim.stop) ~= 'function' then return false end
    local ok, result = pcall(anim.stop, reason or 'cast-preparation', finish == true)
    return ok and result ~= false
end

local function startCastingVfx(spellId, source)
    local ok, detail = castVfx.start(spellId, source=='ready-empowered' and 'preparedEmpowered' or nil,
        {preparing=true,profile=profiles.get(spellId)})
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

local function startPreparedWindupSound(spellId, source, prepareTime, loopSound)
    stopPreparedWindupSound('replace')

    local audio = preparationSoundConfig()
    if audio.enabled == false or number(prepareTime, 0.0) <= 0.0 then return false end
    if not core.sound or type(core.sound.playSound3d) ~= 'function' then return false end

    local school = spellSchool(spellId)
    local soundId = tostring(((audio.soundBySpell or {})[lower(spellId)])
        or ((audio.soundBySchool or {})[school]) or audio.fallbackSoundId or '')
    if soundId == '' then return false end
    local spellLoop = (audio.loopBySpell or {})[lower(spellId)]
    if spellLoop == nil then spellLoop = true end

    local ok, err = pcall(core.sound.playSound3d, soundId, self, {
        volume = math.max(0.0, number(audio.volume, 0.55)),
        pitch = math.max(0.01, number(audio.pitch, 1.0)),
        loop = loopSound ~= false and spellLoop,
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
    castVfx.release(spellId)
    local audio = cfg.preparedReleaseAudio or {}
    if audio.enabled == false or not core.sound or type(core.sound.playSound3d) ~= 'function' then return false end
    local school = spellSchool(spellId)
    local soundId = tostring(((audio.soundBySpell or {})[lower(spellId)])
        or ((audio.soundBySchool or {})[school]) or audio.fallbackSoundId or '')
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
    return gameplayInput.booleanAction(common.quickCastActionKey)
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
    local nativeKey = tostring(cfg.osscNativeQuickCastActionKey or 'OSSC_QuickCast')
    if input.actions and input.actions[nativeKey] then
        input.bindAction(nativeKey, async:callback(function(_, value)
            if selectedStaffEnchantment() then return false end
            local profile = profiles.get(selectedSpellId())
            if profile and not profiles.quickCastEnabled(profile) then return false end
            return value
        end), {})
    end
    local ok, err = pcall(input.bindAction, 'Use', async:callback(function(_, resolvedUse)
        rawResolvedUse = resolvedUse == true
        local permittedUse = gameplayInput.filter(READY_USE_INPUT, rawResolvedUse)
        if gameplayInput.castingBlocked() then
            rawReadyCast = false
            -- Text fields and native menu controls retain their ordinary input.
            return resolvedUse
        end
        local scroll = I.RequiemChannelScrolls and I.RequiemChannelScrolls.selected()
        if spellStance() and selectedStaffEnchantment()
            and (cfg.enabled==false or not scroll or scroll.kind~='enchantedItem') then
            rawReadyCast = false
            return false
        end
        local intercept = false
        if cfg.enabled ~= false and resolvedUse == true and spellStance() then
            local profile = profiles.get(selectedSpellId())
            intercept = scroll ~= nil or currentCastMode == 'channel' or channelSpellProvider(selectedSpellId()) ~= nil or (profile ~= nil and (profile.type == 'channel' or tostring(profile.type or 'release') == 'release'))
        end
        if currentCastMode == 'channel' or readyScrollSource or pendingScrollRelease then intercept = true end
        rawReadyCast = intercept and permittedUse
        -- Profiled release/concentration spells own Use; no native second cast.
        -- Legacy channels use the same provider as Quick; only legacy one-shot
        -- spells retain the ordinary native Ready-Magic path.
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

local function triggerUnprofiled(mode)
    if selectedStaffEnchantment() then return false end
    local api=I.MagExp_Player
    if not api or not api.Helpers or not api.consumeSpellCost then return false end
    local item=Actor.getSelectedEnchantedItem(self)
    local spellId=selectedSpellId()
    if not spellId and item then
        local record=item.type.record(item)
        spellId=record and record.enchant
    end
    if not spellId or spellId=='' then return false end
    -- The public framework owns native spell/item delivery. Requiem profiles
    -- never reach this unprofiled route or receive an additional payload.
    local itemRecordId=item and item.recordId
    local chance=item and 100 or api.Helpers.getSpellCastChance(spellId,self)
    if not api.consumeSpellCost(spellId,item) then return false end
    if type(chance)=='number' and math.random()*100>=chance then
        setCastMode('none','native-spell-failed')
        return false
    end
    core.sendGlobalEvent('MagExp_CastRequest',{attacker=self.object,spellId=spellId,item=item,itemRecordId=itemRecordId,
        startPos=camera.getPosition(),direction=camera.viewportToWorldVector(util.vector2(.5,.5)):normalize(),isFree=true})
    setCastMode(mode,'framework-release')
    return true
end

local function triggerNative(mode)
    if selectedStaffEnchantment() then return false end
    setCastMode(mode, 'ready-release')
    nativePulsePhase = 1
    if cfg.debugLogging == true then if requiemDebugEnabled() then print(TAG .. ' NATIVE PULSE QUEUED | mode=' .. tostring(mode)) end end
    return true
end

local function profileUsesDirectExecutor(profile)
    local executor = profiles.releaseExecutor(profile)
    return executor == 'conjuration-direct' or executor == 'bound-weapon-direct' or executor == 'bound-armor-direct' or executor == 'bound-shield-direct' or executor == 'self-buff-direct' or executor == 'targeted-direct' or executor == 'ability-direct' or executor == 'item-restoration'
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

local function executeProfiledRelease(spellId, profile, source, empowered, empoweredDef, reservationToken, castSource, staffProfile)
    local releaseStatus=require('scripts.Requiem.casting_status_rules')
    if releaseStatus.blocksMagic(self)
        or (not staffProfile and releaseStatus.blocksSpell(self,castSource)) then
        if reservationToken then refundReservedMagicCost(reservationToken,'silenced') end
        return false
    end
    if castSource then
        local scrolls = I.RequiemChannelScrolls
        local def = type(castSource) == 'table'
            and (castSource.kind=='enchantedItem'
                and require('scripts.Requiem.channel_item_profiles').byRecord(castSource.recordId)
                or castSource.kind=='scroll'
                and require('scripts.Requiem.channel_scroll_rules').byRecord(castSource.recordId))
        if not def or def.castType ~= 'release' or def.spellId ~= spellId
            or reservationToken ~= nil
            or not scrolls or type(scrolls.isActiveSource) ~= 'function'
            or not scrolls.isActiveSource(castSource) then return false end
        empowered, empoweredDef = false, nil
    end
    local function revealCaster()
        local owner=I.RequiemMaintainedSelfBuff
        if owner then owner.onCast(spellId) end
    end
    local executor = profiles.releaseExecutor(profile)
    if castSource and castSource.kind=='enchantedItem'
        and executor~='item-restoration'
        and not (executor=='bound-armor-direct'
            and require('scripts.Requiem.channel_item_profiles').byRecord(castSource.recordId).boundArmorBonus)
        and not (executor=='ability-direct' and profile.releaseInterface=='RequiemMysticismTeleport')
        and not (executor=='targeted-direct' and profile.targetEffect=='knock'
            and require('scripts.Requiem.knock').maxTier(spellId,false,castSource)~=nil) then return false end
    if staffProfile and executor~='self-buff-direct' and executor~='conjuration-direct'
        and not (executor=='bound-weapon-direct' and staffProfile.boundMarkerSpellId) then return false end
    local magickaMultiplier = empowered and math.max(0.0, number(empoweredDef and empoweredDef.magickaMultiplier, 1.0)) or 1.0
    local durationMultiplier = staffProfile and (staffProfile.durationMultiplier or 1)
        or empowered and math.max(0.0, number(empoweredDef and empoweredDef.durationMultiplier, 1.0)) or 1.0

    if executor=='item-restoration' then
        local api=I[profile.releaseInterface]
        if not castSource or castSource.kind~='enchantedItem' or not api
            or type(api.releaseItem)~='function' or api.releaseItem(spellId,castSource)~=true then return false end
        playPreparedReleaseSound(spellId)
        revealCaster()
        setCastMode('none','item-restoration-release')
        return true
    end

    if executor == 'ability-direct' then
        local api = I[profile.releaseInterface]
        if not api or type(api.release) ~= 'function' then
            if reservationToken then refundReservedMagicCost(reservationToken, 'ability-missing') end
            return false
        end
        if api.canRelease and not api.canRelease(spellId) then
            if reservationToken then refundReservedMagicCost(reservationToken, 'ability-unavailable') end
            return false
        end
        local paid = castSource ~= nil or reservationToken ~= nil
        if not paid then paid = commitDirectMagicCost(spellId, magickaMultiplier, source) end
        if not paid then return false end
        if reservationToken and not commitReservedMagicCost(reservationToken, spellId, source) then return false end
        local accepted = api.release(spellId, empowered == true, castSource)
        if castSource and accepted ~= true then return false end
        playPreparedReleaseSound(spellId)
        setCastMode('none', 'ability-direct-release')
        return true -- authoritative direct path; no native/OSSC fallback
    end

    if executor == 'targeted-direct' then
        local api = I.RequiemTargetedSpells
        if not api or type(api.release) ~= 'function' then
            if reservationToken then refundReservedMagicCost(reservationToken, 'targeted-executor-missing') end
            return false
        end
        local deferTargetCost = profile.deferTargetCost == true
        local targetCostToken = reservationToken
        local paid = castSource ~= nil or reservationToken ~= nil
        if not paid then
            if deferTargetCost then
                paid,targetCostToken=reserveDirectMagicCost(spellId,magickaMultiplier,
                    source..'-targeted-reserve')
            else
                paid = commitDirectMagicCost(spellId, magickaMultiplier,
                    source .. (empowered and '-empowered' or '-normal'))
            end
        end
        if not paid then return false end
        if reservationToken and not deferTargetCost then
            commitReservedMagicCost(reservationToken, spellId, source .. '-release')
        end
        local accepted = api.release(spellId, empowered == true, deferTargetCost and targetCostToken or nil, castSource)
        if castSource and accepted ~= true then return false end
        playPreparedReleaseSound(spellId)
        setCastMode('none', 'targeted-direct-release')
        return true -- Effect failure is still a paid cast; never native fallback.
    end

    if executor == 'self-buff-direct' then
        local fixedArmorScroll, cloakScroll, restorationScroll, illusionScroll, scrollActive
        if castSource then
            local scrolls = I.RequiemChannelScrolls
            local def = type(castSource) == 'table'
                and require('scripts.Requiem.channel_scroll_rules').byRecord(castSource.recordId)
            if not def or def.recordId ~= castSource.recordId or def.spellId ~= spellId
                or def.castType ~= 'release' or type(scrolls.consumeRelease) ~= 'function' then return false end
            if def.school == 'destruction' and def.destructionKind == 'cloak' then
                local cloakCfg = balance.destructionCloaks or {}
                local cloak = (cloakCfg.spells or {})[spellId]
                if not cloak or not profile or profile.releaseInterface ~= 'RequiemElementalCloak'
                    or not profile.directEffects or #profile.directEffects ~= 2
                    or profile.directEffects[1] ~= 0 or profile.directEffects[2] ~= 1 then return false end
                -- The native source supplies only the existing inert selector
                -- and defensive resistance; offensive ticks remain owned.
                local okPayload, payload = pcall(function() return core.magic.spells.records[spellId] end)
                local effects = okPayload and payload and payload.effects
                if not effects or payload.type ~= core.magic.SPELL_TYPE.Spell or #effects ~= 2 then return false end
                for index, entry in ipairs(effects) do
                    local id = index == 1 and spellId .. '_selector' or cloak.defensiveEffect
                    local magnitude = index == 1 and 1 or cloak.defensiveBonus
                    if entry.id ~= id or entry.range ~= core.magic.RANGE.Self or entry.area ~= 0
                        or entry.magnitudeMin ~= magnitude or entry.magnitudeMax ~= magnitude
                        or entry.duration ~= cloakCfg.duration then return false end
                end
                cloakScroll = def
            elseif def.school == 'illusion' then
                illusionScroll = require('scripts.Requiem.channel_scroll_rules')
                    .illusionDefinition(spellId, castSource, 'self')
                if not illusionScroll or not profile.managedSelfBuff
                    or profile.releaseInterface ~= 'RequiemMaintainedSelfBuff' then return false end
            elseif def.school == 'restoration' then
                restorationScroll = require('scripts.Requiem.channel_scroll_rules')
                    .restorationDefinition(spellId, castSource, 'self')
                if not restorationScroll or not profile
                    or profile.releaseInterface ~= 'RequiemRestorationHealing'
                    or profile.directSpellVariants or profile.exclusiveRecast then return false end
                if profile.directEffects and (#profile.directEffects ~= 1
                    or profile.directEffects[1] ~= 0) then return false end
                local kind = restorationScroll.restorationKind
                local healing = balance.restorationHealing
                local disease = balance.restorationDiseaseCure
                local effectId = kind == 'healSelf2' and spellId .. '_selector'
                    or kind == 'healingAura1' and healing.healingAura1.markerEffectId
                    or kind == 'cureCommon' and disease.common.effectId
                    or kind == 'cureBlight' and disease.blight.effectId
                    or kind == 'curePoison' and balance.restorationPoisonCure.effectId
                local duration = kind == 'healingAura1' and healing.healingAura1.durationSeconds or 0
                -- Reuse the original curated spell's single Cure/inert marker.
                -- Preflight before spending or replacing a stronger Aura.
                local okPayload, payload = pcall(function() return core.magic.spells.records[spellId] end)
                local effects = okPayload and payload and payload.effects
                if not effectId or not effects or payload.type ~= core.magic.SPELL_TYPE.Spell
                    or #effects ~= 1 then return false end
                local entry = effects[1]
                if entry.id ~= effectId or entry.range ~= core.magic.RANGE.Self
                    or number(entry.area, 0) ~= 0 or entry.duration ~= duration
                    or number(entry.magnitudeMin, 0) ~= 0
                    or number(entry.magnitudeMax, 0) ~= 0 then return false end
            else
                local effect = (((balance.pureBonuses or {}).effects or {}).mageArmorScroll or {})
                local function positiveFinite(value)
                    return type(value) == 'number' and value == value and value > 0 and value < math.huge
                end
                if not def or def.recordId ~= castSource.recordId or def.spellId ~= spellId
                    or def.castType ~= 'release' or type(def.armorSpellId) ~= 'string'
                    or def.armorSpellId == '' or not positiveFinite(def.armorRating)
                    or not positiveFinite(def.armorDuration) or def.armorDuration % 1 ~= 0
                    or type(effect.id) ~= 'string' or effect.id == ''
                    or not profile or profile.exclusiveGroup ~= 'mageArmor'
                    or type(scrolls.consumeRelease) ~= 'function' then return false end
                -- Preflight the exact private native record before spending the
                -- receipt or replacing armor. It must have one fixed AR effect;
                -- mastery, Stability, empowerment and the master's DR never apply.
                local okPayload, payload = pcall(function() return core.magic.spells.records[def.armorSpellId] end)
                local validPayload = okPayload and payload and payload.effects
                    and payload.type == core.magic.SPELL_TYPE.Spell
                if validPayload then
                    local count = 0
                    for _, entry in ipairs(payload.effects) do
                        count = count + 1
                        if entry.id ~= effect.id or entry.range ~= core.magic.RANGE.Self
                            or entry.area ~= 0 or entry.magnitudeMin ~= def.armorRating
                            or entry.magnitudeMax ~= def.armorRating or entry.duration ~= def.armorDuration then
                            validPayload = false
                        end
                    end
                    validPayload = validPayload and count == 1
                end
                if not validPayload then return false end
            end
            local okActive, active = pcall(Actor.activeSpells, self)
            if not okActive or not active or type(active.add) ~= 'function'
                or type(active.remove) ~= 'function' then return false end
            if not cloakScroll and not restorationScroll and not illusionScroll then fixedArmorScroll = def end
            scrollActive = active
        end
        local function familyProfile(activeSpellId)
            local direct=cfg.spells and cfg.spells[activeSpellId]
            if direct then return direct end
            for _,candidate in pairs(cfg.spells or {}) do
                if type(candidate.directSpellVariants)=='table' then
                    for _,variantId in pairs(candidate.directSpellVariants) do
                        if variantId==activeSpellId then return candidate end
                    end
                end
            end
        end
        local appliedApi = profile and profile.releaseInterface and I[profile.releaseInterface]
        if profile and profile.releaseInterface and
            (not appliedApi or type(appliedApi.applied) ~= 'function') then
            if reservationToken then refundReservedMagicCost(reservationToken, 'self-buff-provider-missing') end
            return false
        end
        if (restorationScroll or illusionScroll) and type(appliedApi.canRelease) ~= 'function' then return false end
        if appliedApi and type(appliedApi.canRelease) == 'function' then
            local ok, allowed, message = pcall(appliedApi.canRelease, spellId,
                (restorationScroll or illusionScroll) and castSource or nil)
            if not ok or allowed ~= true then
                if reservationToken then refundReservedMagicCost(reservationToken, 'self-buff-ineligible') end
                if ok and message then ui.showMessage(L(message)) end
                return false
            end
        end
        -- Optional native self-buff family policy. Compare only Requiem-owned
        -- sources in the same family; unrelated race, item and potion bonuses
        -- remain independent. Reject weaker casts before charging Magicka.
        if profile and profile.exclusiveGroup and profile.exclusiveFamilyStrength then
            local current=Actor.activeSpells(self)
            if current then for _,entry in pairs(current) do
                local owned=(type(entry)=='table' or type(entry)=='userdata')
                    and familyProfile(entry.id)
                if owned and owned.exclusiveGroup==profile.exclusiveGroup
                    and (tonumber(owned.exclusiveFamilyStrength) or 0)>profile.exclusiveFamilyStrength then
                    if reservationToken then refundReservedMagicCost(reservationToken,'self-buff-weaker-family') end
                    ui.showMessage(L(profile.exclusiveStrongerMessage or 'RestorationProtectionStrongerActive'))
                    return false
                end
            end end
        end
        if profile.managedSelfBuff then
            -- Maintained effects own their marker/native delta and award XP
            -- while active. Never route them through ordinary cast XP/native add.
            if castSource then
                if not illusionScroll or not I.RequiemChannelScrolls.consumeRelease(castSource, spellId) then return false end
                local ok, applied = pcall(appliedApi.applied, spellId, false, castSource)
                if not ok or applied ~= true then return false end
                if I.RequiemSpellNoise then I.RequiemSpellNoise.emitCast(spellId, false) end
                playPreparedReleaseSound(spellId)
                setCastMode('none', 'maintained-scroll-release')
                return true
            end
            local token=reservationToken
            if not token then
                local paid
                paid,token=reserveDirectMagicCost(spellId,magickaMultiplier,source..'-maintained')
                if not paid then return false end
            end
            local ok,applied=pcall(appliedApi.applied,spellId,empowered==true,nil)
            if not ok or applied~=true then
                refundReservedMagicCost(token,'maintained-apply-failed')
                return false
            end
            commitReservedMagicCost(token,spellId,source..'-maintained-release')
            if I.RequiemSpellNoise then I.RequiemSpellNoise.emitCast(spellId,empowered==true) end
            playPreparedReleaseSound(spellId)
            setCastMode('none','maintained-release')
            return true
        end
        local paid = staffProfile ~= nil or castSource ~= nil or reservationToken ~= nil
        if not paid then
            paid = commitDirectMagicCost(spellId, magickaMultiplier, source .. (empowered and '-empowered' or '-normal'))
        end
        if not paid then return false end

        local active = scrollActive or Actor.activeSpells(self)
        if not active then
            if reservationToken then refundReservedMagicCost(reservationToken, 'self-buff-active-spells-missing') end
            return false
        end
        if (fixedArmorScroll or cloakScroll or restorationScroll)
            and not I.RequiemChannelScrolls.consumeRelease(castSource, spellId) then return false end

        -- Mage Armor is an exclusive family: recasting or switching ranks
        -- refreshes/replaces the previous barrier instead of stacking AR or the
        -- master's Less Physical Damage layer with itself.
        if type(profile) == 'table' and tostring(profile.exclusiveGroup or '') == 'mageArmor' then
            local removeIds = {}
            for _, entry in pairs(active) do
                if mageArmorDuration.isArmorSpell(entry and entry.id) and entry.activeSpellId then
                    removeIds[#removeIds + 1] = entry.activeSpellId
                end
            end
            for _, activeId in ipairs(removeIds) do
                pcall(function() active:remove(activeId) end)
            end
        end
        if type(profile)=='table' and profile.exclusiveGroup and profile.exclusiveFamilyStrength then
            local removeIds={}
            for _,entry in pairs(active) do
                local owned=(type(entry)=='table' or type(entry)=='userdata')
                    and familyProfile(entry.id)
                if owned and owned.exclusiveGroup==profile.exclusiveGroup
                    and (tonumber(owned.exclusiveFamilyStrength) or 0)<=profile.exclusiveFamilyStrength
                    and entry.activeSpellId then
                    removeIds[#removeIds+1]=entry.activeSpellId
                end
            end
            for _,activeId in ipairs(removeIds) do active:remove(activeId) end
        end
        if type(profile) == 'table' and type(profile.exclusiveSpellIds) == 'table' then
            local family={}
            for _,id in ipairs(profile.exclusiveSpellIds) do family[id]=true end
            local removeIds={}
            for _,entry in pairs(active) do
                if entry and family[entry.id] and entry.activeSpellId then
                    removeIds[#removeIds+1]=entry.activeSpellId
                end
            end
            if #removeIds>0 and profile.exclusiveRecast=='toggle' then
                for _,activeId in ipairs(removeIds) do
                    local okRemove,errRemove=pcall(active.remove,active,activeId)
                    if not okRemove then
                        if requiemDebugEnabled() then print(TAG .. ' SELF BUFF DIRECT REMOVE FAILED | spell=' .. tostring(spellId) .. ' | ' .. tostring(errRemove)) end
                        if reservationToken then refundReservedMagicCost(reservationToken, 'self-buff-remove-failed') end
                        return false
                    end
                end
                if reservationToken and not commitReservedMagicCost(reservationToken,spellId,source..'-release') then
                    if requiemDebugEnabled() then print(TAG .. ' SELF BUFF DIRECT WARNING | effect removed but Magicka reservation commit failed | token=' .. tostring(reservationToken)) end
                end
                if I.RequiemSpellNoise then I.RequiemSpellNoise.emitCast(spellId,empowered) end
                playPreparedReleaseSound(spellId)
                setCastMode('none','self-buff-direct-toggle-off')
                if cfg.debugLogging == true and requiemDebugEnabled() then
                    print(TAG .. ' SELF BUFF DIRECT TOGGLE OFF | spell=' .. tostring(spellId) .. ' | removed=' .. tostring(#removeIds))
                end
                return true
            end
            for _,activeId in ipairs(removeIds) do active:remove(activeId) end
        end

        local effectIndices = {}
        if not fixedArmorScroll and type(profile) == 'table' and type(profile.directEffects) == 'table' then
            for _, index in ipairs(profile.directEffects) do
                local value = tonumber(index)
                if value ~= nil then effectIndices[#effectIndices + 1] = math.max(0, math.floor(value)) end
            end
        end
        if #effectIndices == 0 then effectIndices[1] = 0 end

        local armorDuration = not fixedArmorScroll and mageArmorDurationPreview(spellId) or nil
        local appliedSpellId = fixedArmorScroll and fixedArmorScroll.armorSpellId or spellId
        if armorDuration then
            if armorDuration.stabilityMultiplier ~= 1 then
                local final = empowered and armorDuration.empoweredDuration or armorDuration.normalDuration
                require('scripts.Requiem.debug_log').print(string.format(
                    '[Requiem:Alteration:Stability] DURATION | spell=%s | base=%.1f | x%.2f | final=%.1f',
                    spellId, final/armorDuration.stabilityMultiplier, armorDuration.stabilityMultiplier, final))
            end
            appliedSpellId = empowered and armorDuration.empoweredRecordId or armorDuration.recordId
        end
        if not fixedArmorScroll and type(profile and profile.directSpellVariants) == 'table' then
            local variant = empowered and 'empowered' or 'normal'
            if profile.directSpellStabilityPerk and hasPerk(profile.directSpellStabilityPerk) then
                variant = variant .. 'Stability'
            end
            appliedSpellId = profile.directSpellVariants[variant]
            if not appliedSpellId then
                if reservationToken then refundReservedMagicCost(reservationToken, 'self-buff-variant-missing') end
                return false
            end
        end
        local timedBuff=require('scripts.Requiem.timed_self_buff')
        local pureBuff=not fixedArmorScroll and timedBuff.config(spellId) or nil
        local okAdd,errAdd,buffResult
        if pureBuff then
            okAdd,errAdd,buffResult=pcall(timedBuff.apply,self,spellId,empowered,function(id)
                local perks=I.RequiemActorPerks or I.RequiemPerks
                return perks and perks.isActive and perks.isActive(id)==true
            end)
        else
            okAdd,errAdd=pcall(active.add, active, {
                id = appliedSpellId, effects = effectIndices, caster = self, stackable = false,
                ignoreResistances = true, ignoreSpellAbsorption = true, ignoreReflect = true,
            })
        end
        if not okAdd then
            if requiemDebugEnabled() then print(TAG .. ' SELF BUFF DIRECT APPLY FAILED | spell=' .. tostring(spellId) .. ' | ' .. tostring(errAdd)) end
            if reservationToken then refundReservedMagicCost(reservationToken, 'self-buff-direct-apply-failed') end
            return false
        end
        if appliedApi then
            local applied = appliedApi.applied(spellId, empowered == true, castSource)
            if castSource and applied~=true then return false end
            if applied~=false and I.RequiemSpellNoise then I.RequiemSpellNoise.emitCast(spellId, empowered == true) end
            if not staffProfile and not castSource and profile.castSchool and I.SkillProgression then
                I.SkillProgression.skillUsed(profile.castSchool,
                    {useType=I.SkillProgression.SKILL_USE_TYPES.Spellcast_Success})
            end
        end
        if reservationToken and not commitReservedMagicCost(reservationToken, spellId, source .. '-release') then
            if requiemDebugEnabled() then print(TAG .. ' SELF BUFF DIRECT WARNING | effect applied but Magicka reservation commit failed | token=' .. tostring(reservationToken)) end
        end
        if pureBuff then
            if I.RequiemSpellNoise then I.RequiemSpellNoise.emitCast(spellId,empowered) end
            if not staffProfile and buffResult=='applied' and I.SkillProgression then
                I.SkillProgression.skillUsed('alteration', {useType=I.SkillProgression.SKILL_USE_TYPES.Spellcast_Success})
            end
        elseif not appliedApi and type(profile and profile.directSpellVariants) == 'table' then
            if I.RequiemSpellNoise then I.RequiemSpellNoise.emitCast(spellId,empowered) end
            if not staffProfile and profile.castSchool and I.SkillProgression then
                I.SkillProgression.skillUsed(profile.castSchool,
                    {useType=I.SkillProgression.SKILL_USE_TYPES.Spellcast_Success})
            end
        elseif not appliedApi then
            revealCaster()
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
        if staffProfile and (not I.RequiemBoundWeapons
            or not core.magic.spells.records[staffProfile.boundMarkerSpellId]) then return false end
        local paid = staffProfile ~= nil or castSource ~= nil or reservationToken ~= nil
        if not paid then
            paid = commitDirectMagicCost(spellId, magickaMultiplier, source .. (empowered and '-empowered' or '-normal'))
        end
        if not paid then return false end

        local markerSpellId = staffProfile and staffProfile.boundMarkerSpellId or spellId
        local perkApi = I.RequiemPerks
        if not staffProfile and perkApi and type(perkApi.isActive) == 'function' then
            local okBinding, hasBinding = pcall(perkApi.isActive, 'requiem.conjuration.mystic_binding')
            if okBinding and hasBinding == true then
                local baseSkill = require('scripts.Requiem.channel_scroll_rules').skillValue(spellId, castSource, function()
                    local skill = NPC.stats.skills.conjuration(self)
                    return skill and tonumber(skill.base) or 0
                end)
                markerSpellId = conjurationDuration.boundMarkerId(spellId, baseSkill)
            end
        end
        local active = Actor.activeSpells(self)
        if castSource then
            -- Preflight before committing the exact-copy receipt. Applying the
            -- existing marker is the cast attempt; its native lifetime drives
            -- the same bound equipment creation, replacement and cleanup.
            if not core.magic.spells.records[markerSpellId] or not active
                or type(active.add) ~= 'function'
                or type(I.RequiemChannelScrolls.consumeRelease) ~= 'function'
                or not I.RequiemChannelScrolls.consumeRelease(castSource, spellId) then return false end
        end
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
        if not staffProfile then playPreparedReleaseSound(spellId) end -- Item controller owns release audio.
        revealCaster()
        setCastMode('none', 'bound-direct-release')
        if cfg.debugLogging == true then
            if requiemDebugEnabled() then print(string.format('%s BOUND DIRECT RELEASE | spell=%s marker=%s | source=%s | heldPose=%s', TAG, tostring(spellId), tostring(markerSpellId), tostring(source), tostring(profileMaterializesInHeldPose(profile)))) end
        end
        return true
    end

    if executor == 'bound-armor-direct' then
        local paid = castSource ~= nil or reservationToken ~= nil
        if not paid then
            paid = commitDirectMagicCost(spellId, magickaMultiplier, source .. (empowered and '-empowered' or '-normal'))
        end
        if not paid then return false end

        local markerSpellId = spellId
        local isItem=castSource and castSource.kind=='enchantedItem'
        local itemProfile=isItem and require('scripts.Requiem.channel_item_profiles').byRecord(castSource.recordId)
        local hasMaelstrom=false
        local perkApi = I.RequiemPerks
        if perkApi and type(perkApi.isActive) == 'function' then
            local ok,active = pcall(perkApi.isActive, 'requiem.conjuration.mystic_maelstrom')
            hasMaelstrom=ok and active==true
        end
        if isItem or hasMaelstrom then
            local baseSkill = require('scripts.Requiem.channel_scroll_rules').skillValue(spellId, castSource, function()
                local skill = NPC.stats.skills.conjuration(self)
                return skill and tonumber(skill.base) or 0
            end)
            if isItem then
                markerSpellId=require('scripts.Requiem.bound_armor_item_rules').markerId(itemProfile,baseSkill,hasMaelstrom)
            else markerSpellId=conjurationDuration.boundArmorMarkerId(spellId,baseSkill)end
            if not markerSpellId then return false end
        end

        local active = Actor.activeSpells(self)
        if castSource then
            -- Preflight before committing the exact-copy receipt. Applying the
            -- existing marker is the cast attempt; its native lifetime drives
            -- the same bound equipment creation, replacement and cleanup.
            if not core.magic.spells.records[markerSpellId] or not active
                or type(active.add) ~= 'function'
                or type(I.RequiemChannelScrolls.consumeRelease) ~= 'function'
                or not I.RequiemChannelScrolls.consumeRelease(castSource, spellId) then return false end
        end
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
        revealCaster()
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

        local paid = castSource ~= nil or reservationToken ~= nil
        if not paid then
            paid = commitDirectMagicCost(spellId, magickaMultiplier, source .. (empowered and '-empowered' or '-normal'))
        end
        if not paid then return false end

        local markerSpellId = spellId
        local perkApi = I.RequiemPerks
        if perkApi and type(perkApi.isActive) == 'function' then
            local okMaelstrom, hasMaelstrom = pcall(perkApi.isActive, 'requiem.conjuration.mystic_maelstrom')
            if okMaelstrom and hasMaelstrom == true then
                local baseSkill = require('scripts.Requiem.channel_scroll_rules').skillValue(spellId, castSource, function()
                    local skill = NPC.stats.skills.conjuration(self)
                    return skill and tonumber(skill.base) or 0
                end)
                markerSpellId = conjurationDuration.boundShieldMarkerId(spellId, baseSkill)
            end
        end

        local active = Actor.activeSpells(self)
        if castSource then
            -- Preflight before committing the exact-copy receipt. Applying the
            -- existing marker is the cast attempt; its native lifetime drives
            -- the same bound equipment creation, replacement and cleanup.
            if not core.magic.spells.records[markerSpellId] or not active
                or type(active.add) ~= 'function'
                or type(I.RequiemChannelScrolls.consumeRelease) ~= 'function'
                or not I.RequiemChannelScrolls.consumeRelease(castSource, spellId) then return false end
        end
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
        revealCaster()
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

        local paid = staffProfile ~= nil or castSource ~= nil or reservationToken ~= nil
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
            castSource = castSource,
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
        revealCaster()
        setCastMode('none', 'prepared-direct-release')
        if cfg.debugLogging == true then
            if requiemDebugEnabled() then print(string.format('%s DIRECT RELEASE | spell=%s | source=%s | empowered=%s | magicka=x%.2f | duration=x%.2f | instance=%s',
                TAG, tostring(spellId), tostring(source), tostring(empowered == true), magickaMultiplier, durationMultiplier, tostring(instanceId))) end
        end
        return true
    end

    return false
end

local function requestScrollRelease(spellId, profile, route, castSource)
    local scrolls = I.RequiemChannelScrolls
    if pendingScrollRelease or not scrolls or not scrolls.isCurrentSource(castSource) then return false end
    local pending = {source=castSource, route=route, completed=false}
    pendingScrollRelease = pending
    setCastMode('scroll-release-wait', 'scroll-release-payment')
    local ok, accepted = pcall(scrolls.requestActivation, castSource, function(paid)
        if pendingScrollRelease ~= pending then return end
        local executed, result = false, false
        if paid and scrolls.isCurrentSource(castSource) then
            executed, result = pcall(executeProfiledRelease, spellId, profile, route, false, nil, nil, castSource)
        end
        pending.completed = true
        pending.success = executed and result == true
        -- Executors commit the receipt immediately before their one-shot
        -- dispatch. Failure before that point refunds; a dispatched cast stays spent.
        scrolls.finish(castSource, pending.success and 'scroll-released' or 'scroll-release-failed')
        stopCastingVfx(pending.success and 'scroll-released' or 'scroll-release-failed')
        if not pending.success then ui.showMessage(L(castSource.kind=='enchantedItem' and 'ChannelItemStartFailed' or 'ChannelScrollStartFailedMessage')) end
    end)
    if not ok or accepted ~= true then
        pendingScrollRelease = nil
        scrolls.cancel(castSource, 'scroll-payment-rejected')
        return false
    end
    return true
end

local function scrollReleaseAllowed()
    local elemental = I.RequiemElementalControl
    return cfg.enabled ~= false and Actor.canMove(self) and not (elemental
        and ((elemental.isFrozen and elemental.isFrozen())
            or (elemental.isShocked and elemental.isShocked())))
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

-- Profiled channels share the ordinary preparation audio/VFX/animation path.
-- The maintained effect and upkeep start only after this timer completes.
local function beginChannelPreparation(spellId, profile, provider, source, castSource)
    if castingStatus.blocksSpell(self,castSource) then return false end
    local iface = channelInterface(provider)
    if iface and iface.canStart then
        local providerName = tostring(provider):gsub("^detect%-", "")
        local allowed, message, diagnostic = iface.canStart(providerName, true,castSource)
        if not allowed then
            if diagnostic and requiemDebugEnabled() then
                print('[Requiem:' .. tostring(profile and profile.channel and profile.channel.logTag or provider) .. '] PREPARE_REJECT | ' .. diagnostic)
            end
            if message then ui.showMessage(L(message)) end
            return false
        end
    end
    local empowered = not castSource and source=='ready-channel' and empoweredForReady(profile) or false
    local options={empowered=empowered==true, castSource=castSource}
    local duration = profile and profile.type == 'channel' and profiles.prepareTime(profile, empowered)
        * castingStatus.castTimeMultiplier(self,castSource) or 0
    if duration <= 0 then
        local started = setChannel(true, source, provider, options)
        if started and profile and profile.type == 'channel' then
            startPreparedWindupSound(spellId, source, cfg.channelAnimation.windupSeconds, false)
        end
        return started
    end
    if requiemDebugEnabled() then print('[Requiem:' .. tostring(profile.channel and profile.channel.logTag or provider) .. '] PREPARE_START | duration=' .. tostring(duration)) end
    startCastingVfx(spellId, empowered and 'ready-empowered' or source)
    local animated = startPreparationAnimation(duration, { type='channel', animationProfile = profile.preparationAnimationProfile or 'default', masterRitual=profile.masterRitual,animationHand=profile.animationHand },
        profile.masterRitual and 'masterRitual' or (empowered and 'preparedEmpowered' or nil), spellId)
    if profile.waitForPreparedAnimation and not animated then
        stopCastingVfx('animation-unavailable'); stopPreparationAnimation('animation-unavailable', false)
        if iface and iface.cancelPreparation then iface.cancelPreparation() end
        return false
    end
    startPreparedWindupSound(spellId, source, duration, false)
    if profile.ritualLockMovementDuringPreparation then setRitualMovementLocked(true,'channel-prepare') end
    channelPreparation = { provider=provider, options=options, elapsed=0, duration=duration, animationStarted=animated, waitForAnimation=profile.waitForPreparedAnimation,
        masterRitual=profile.masterRitual,lockMovement=profile.channel and profile.channel.lockMovement,
        lockMovementDuringPreparation=profile.ritualLockMovementDuringPreparation,
        cancel=function(reason)
            if reason ~= 'channel-prepared' and requiemDebugEnabled() then
                print('[Requiem:' .. tostring(profile.channel and profile.channel.logTag or provider) .. '] STOP | reason=prepare_cancel | detail=' .. tostring(reason))
            end
            stopPreparedAudio(reason)
            stopCastingVfx(reason)
            stopPreparationAnimation(reason, false)
            if iface and iface.cancelPreparation then iface.cancelPreparation() end
            if profile.ritualLockMovementDuringPreparation then setRitualMovementLocked(false,reason) end
        end }
    setCastMode('preparing', 'channel-preparation')
    return true
end

local function updateChannelPreparation(provider, dt)
    local pending = channelPreparation
    if not pending or pending.provider ~= provider then return false end
    local iface = channelInterface(provider)
    if iface and iface.canStart and not iface.canStart(tostring(provider):gsub("^detect%-", ""),false,pending.options and pending.options.castSource) then
        pending.cancel('environment'); channelPreparation=nil; return false
    end
    local anim = I.RequiemChannelAnimation
    if pending.animationStarted and anim and anim.isActive and not anim.isActive() then
        pending.cancel('preparation-interrupt')
        channelPreparation = nil
        return false
    end
    pending.elapsed = pending.elapsed + math.max(0, number(dt, 0))
    if pending.elapsed < pending.duration then return true end
    if pending.masterRitual then
        local phase=anim and anim.getPhase and anim.getPhase() or 'none'
        if not pending.releaseStarted then
            if pending.elapsed<pending.duration or phase~='hold' then return true end
            if not stopPreparationAnimation('ritual-release',true) then
                pending.cancel('release-failed');channelPreparation=nil;return false
            end
            pending.releaseStarted=true
            return true
        end
        if phase~='recovery' then return true end
    elseif pending.waitForAnimation and not preparationAnimationReady() then return true end
    stopPreparedAudio('channel-prepared')
    channelPreparation = nil
    if setChannel(true, 'channel-prepared', provider, pending.options) then
        setCastMode('channel', 'channel-prepared')
        if pending.lockMovementDuringPreparation and not pending.lockMovement then
            setRitualMovementLocked(false,'channel-active')
        end
    else
        pending.cancel('channel-start-failed')
    end
    return false -- caller validates the provider, including a rejected start
end

local function resetPressState()
    if pressScrollSource then
        local source = pressScrollSource
        pressScrollSource = nil
        if I.RequiemChannelScrolls then I.RequiemChannelScrolls.finish(source, 'quick-reset') end
    end
    quickReleasePending = false
    pressElapsed = 0.0
    pressPreparationSeconds = nil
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
    if not castingStatus.magicAttempt(self) then return end
    if pendingScrollRelease then return end
    if readyProfile or readyChannelProvider or quickReleasePending then return end
    if selectedStaffEnchantment() then pressKind='blocked'; return end
    pressElapsed = 0.0
    powerReady = false
    profileReady = false
    pressSpellId = selectedSpellId()
    pressProvider = channelSpellProvider(pressSpellId)
    pressProfile = profiles.get(pressSpellId)
    local scrolls = I.RequiemChannelScrolls
    local scroll = scrolls and scrolls.selected()
    if scroll then
        if scroll.kind=='enchantedItem' then
            pressKind='blocked';ui.showMessage(L('CastingControllerQuickCastDisabled'));return
        end
        pressSpellId = scroll.spellId
        pressProvider = channelSpellProvider(pressSpellId)
        pressProfile = profiles.get(pressSpellId)
        pressScrollSource = scrolls.begin(scroll.item, function() return rawQuickCast end,
            function() return scrollReleaseAllowed() end)
        if not pressScrollSource then pressKind='blocked'; return end
    end
    if not scroll and pressSpellId and castingStatus.blocksSpell(self) then
        pressKind='blocked';ui.showMessage(L('IllusionSilenceCastingBlocked'));return
    end
    preparationAnimationStarted = false
    pressCostReservation = nil

    if pressProfile and not profiles.quickCastEnabled(pressProfile) then
        pressKind='blocked'; ui.showMessage(L('CastingControllerQuickCastDisabled')); return
    end

    if pressProfile and tostring(pressProfile.type or 'release') == 'release' then
        if not profiles.quickCastEnabled(pressProfile) then
            pressKind = 'blocked'
            ui.showMessage(L('CastingControllerQuickCastDisabled'))
            if cfg.debugLogging == true then if requiemDebugEnabled() then print(TAG .. ' PROFILE QUICK BLOCKED | spell=' .. tostring(pressSpellId)) end end
            return
        end

        pressKind = 'profiled-release'
        if not pressScrollSource and profileUsesDirectExecutor(pressProfile) then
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
            * castingStatus.castTimeMultiplier(self,pressScrollSource)
        pressPreparationSeconds = prepareTime
        startCastingVfx(pressSpellId, 'quick')
        preparationAnimationStarted = startPreparationAnimation(prepareTime, pressProfile, 'quick', pressSpellId)
        if not preparationAnimationStarted then
            if pressCostReservation then refundReservedMagicCost(pressCostReservation, 'animation-unavailable') end
            stopCastingVfx('animation-unavailable'); resetPressState()
            pressKind='blocked'; setCastMode('none','animation-unavailable'); return
        end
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
        local started = beginChannelPreparation(pressSpellId, pressProfile, pressProvider, 'quick-channel', pressScrollSource)
        if not started then
            resetPressState(); pressKind = 'blocked'; setCastMode('none', 'channel-start-failed')
        end
        if cfg.debugLogging == true then
            if requiemDebugEnabled() then print(TAG .. ' DOWN | kind=channel | provider=' .. tostring(pressProvider) .. ' | spell=' .. tostring(pressSpellId) .. ' | started=' .. tostring(started)) end
        end
    else
        pressKind = 'legacy-normal'
        preparationAnimationStarted=startPreparationAnimation(cfg.channelAnimation.windupSeconds,{animationProfile='boundWeapon'})
        if cfg.debugLogging == true then if requiemDebugEnabled() then print(TAG .. ' DOWN | kind=legacy-normal | spell=' .. tostring(pressSpellId or '<item-or-none>')) end end
    end
end

local function updateHeld(dt)
    if pendingScrollRelease and pendingScrollRelease.route == 'quick' then return end
    local releaseSelectionMatches = lower(selectedSpellId()) == lower(pressSpellId)
    if pressKind == 'profiled-release' and pressScrollSource then
        releaseSelectionMatches = I.RequiemChannelScrolls
            and (quickReleasePending and I.RequiemChannelScrolls.isCurrentSource(pressScrollSource)
                or I.RequiemChannelScrolls.isReleaseSource(pressScrollSource))
    end
    if pressKind == 'profiled-release' and (not releaseSelectionMatches
        or not Actor.canMove(self)
        or (preparationAnimationStarted and I.RequiemChannelAnimation.getPhase() == 'none')) then
        stopPreparedAudio('quick-interrupt'); stopCastingVfx('quick-interrupt')
        stopPreparationAnimation('quick-interrupt', false)
        if pressCostReservation then refundReservedMagicCost(pressCostReservation, 'quick-interrupt') end
        resetPressState(); setCastMode('none', 'quick-interrupt'); return
    end
    if quickReleasePending then return end
    if pressKind == 'channel' then
        local iface = channelInterface(pressProvider)
        local managed = pressProfile and pressProfile.type == 'channel'
        local selectionMatches = lower(selectedSpellId()) == lower(pressSpellId)
        if pressScrollSource then
            selectionMatches = I.RequiemChannelScrolls and I.RequiemChannelScrolls.isCurrentSource(pressScrollSource)
        end
        if selectionMatches and Actor.canMove(self)
            and updateChannelPreparation(pressProvider, dt) then return end
        local waiting = pressScrollSource and I.RequiemChannelScrolls
            and I.RequiemChannelScrolls.isPendingSource(pressScrollSource)
        if not selectionMatches or not Actor.canMove(self)
            or (managed and (not iface or (not waiting and iface.isActive and not iface.isActive()))) then
            setChannel(false, 'interrupt', pressProvider)
            resetPressState()
            setCastMode('none', 'channel-interrupt')
            return
        end
    end
    pressElapsed = pressElapsed + math.max(0, number(dt, 0))

    if pressKind == 'profiled-release' then
        if profileReady then return end
        local threshold = number(pressPreparationSeconds,0)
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

local function finishQuickRelease()
    if not quickReleasePending or not pressProfile then return end
    quickReleasePending=false -- consume before dispatch
    if pressScrollSource then
        local scrolls = I.RequiemChannelScrolls
        if scrolls and requestScrollRelease(pressSpellId, pressProfile, 'quick', pressScrollSource) then return end
        stopCastingVfx('scroll-release-rejected')
        resetPressState(); setCastMode('none', 'scroll-release-rejected'); return
    end
    if cfg.debugLogging == true then if requiemDebugEnabled() then print(string.format('%s PROFILE RELEASE CAST | held=%.3f | spell=%s', TAG, pressElapsed, tostring(pressSpellId))) end end
    local directProfile = profileUsesDirectExecutor(pressProfile)
    local executed,direct=pcall(executeProfiledRelease,pressSpellId,pressProfile,'quick',false,nil,pressCostReservation)
    if not executed then
        if pressCostReservation then refundReservedMagicCost(pressCostReservation,'release-error') end
        direct=false
    end
    stopCastingVfx(direct and 'quick-release' or 'quick-release-failed')
    if direct then
        pressCostReservation = nil
    elseif directProfile then
        -- Direct profiles never fall back to a second native cast. Any
        -- reservation is refunded by the direct executor on failure.
        pressCostReservation = nil
        setCastMode('none', 'quick-direct-failed')
    else
        -- Unprofiled spell transport uses the public framework API.
        prepareMagicCost(pressSpellId, 1.0, 'quick-normal')
        enqueueContext(pressSpellId, 'quick', false, nil)
        triggerUnprofiled('normal')
    end
    resetPressState()
    setCastMode('none','quick-release-complete')
end

local function endPress()
    if quickReleasePending then return end
    if pendingScrollRelease and pendingScrollRelease.route == 'quick' then return end
    if pressKind == 'profiled-release' then updateHeld(0) end
    if pressKind == 'channel' then
        setChannel(false, 'ossc-quickcast-up', pressProvider)
        stopPreparedAudio('channel-release'); stopCastingVfx('channel-release')
        if cfg.debugLogging == true then if requiemDebugEnabled() then print(string.format('%s UP | kind=channel | held=%.3f | spell=%s', TAG, pressElapsed, tostring(pressSpellId))) end end
        setCastMode('none', 'channel-release')

    elseif pressKind == 'profiled-release' then
        if profileReady then
            stopPreparedAudio('quick-release')
            if preparationAnimationStarted then stopPreparationAnimation('profile-release', true) end
            if pressScrollSource and (not I.RequiemChannelScrolls
                or not I.RequiemChannelScrolls.latchRelease(pressScrollSource)) then
                stopPreparationAnimation('scroll-release-rejected',false)
                stopCastingVfx('scroll-release-rejected');resetPressState()
                setCastMode('none','scroll-release-rejected');return
            end
            if not preparationAnimationStarted
                or I.RequiemChannelAnimation.getPhase()~='release' then
                if pressCostReservation then refundReservedMagicCost(pressCostReservation,'resume-failed') end
                stopCastingVfx('resume-failed');resetPressState();setCastMode('none','resume-failed');return
            end
            quickReleasePending=true
            setCastMode('quick-releasing','quick-resume')
            return
        else
            stopPreparedAudio('quick-cancel-early')
            stopCastingVfx('quick-cancel-early')
            if preparationAnimationStarted then stopPreparationAnimation('profile-cancel-early', false) end
            if pressCostReservation then
                refundReservedMagicCost(pressCostReservation, 'quick-cancel-early')
                pressCostReservation = nil
            end
            if cfg.debugLogging == true then
                if requiemDebugEnabled() then print(string.format('%s PROFILE CANCEL EARLY | held=%.3f | required=%.3f | spell=%s', TAG, pressElapsed, pressPreparationSeconds, tostring(pressSpellId))) end
            end
            setCastMode('none', 'profile-cancel-early')
        end

    elseif pressKind == 'legacy-normal' then
        local mode = powerReady and 'power' or 'normal'
        if cfg.debugLogging == true then if requiemDebugEnabled() then print(string.format('%s UP | kind=%s | held=%.3f | spell=%s', TAG, mode, pressElapsed, tostring(pressSpellId or '<item-or-none>'))) end end
        if preparationAnimationStarted then stopPreparationAnimation('framework-release',true) end
        triggerUnprofiled(mode)

    elseif pressKind == 'blocked' then
        if cfg.debugLogging == true then if requiemDebugEnabled() then print(TAG .. ' PROFILE BLOCKED RELEASE | spell=' .. tostring(pressSpellId)) end end
        setCastMode('none', 'profile-blocked')
    end

    resetPressState()
end

local function resetReadyState()
    if readyScrollSource then
        local source = readyScrollSource
        readyScrollSource = nil
        if I.RequiemChannelScrolls then I.RequiemChannelScrolls.finish(source, 'ready-reset') end
    end
    readyReleasePending = false
    readyChannelProvider = nil
    readyElapsed = 0.0
    readyPreparationSeconds = nil
    readyPrepared = false
    readySpellId = nil
    readyProfile = nil
    readyEmpowered = false
    readyEmpoweredDef = nil
    readyAnimationStarted = false
    readyCostReservation = nil
    readyCostReservationAmount = nil
end

local function beginReadyPress()
    if not castingStatus.magicAttempt(self) then return end
    if pendingScrollRelease then return end
    -- Do not allow two preparation authorities to overlap.
    if pressKind ~= nil or readyProfile then return end
    local scrolls = I.RequiemChannelScrolls
    local scroll = scrolls and scrolls.selected()
    if selectedStaffEnchantment() and (not scroll or scroll.kind~='enchantedItem') then return end
    readySpellId = selectedSpellId()
    readyProfile = profiles.get(readySpellId)
    readyChannelProvider = channelSpellProvider(readySpellId)
    if scroll then
        readySpellId = scroll.spellId
        readyProfile = profiles.get(readySpellId)
        readyChannelProvider = channelSpellProvider(readySpellId)
        -- Consuming the last selected scroll makes OpenMW lower Spell stance.
        -- The paid held source owns its lifetime after that native auto-clear.
        local function stanceMatches()
            return spellStance() or (scroll.kind~='enchantedItem' and (not scroll.item:isValid() or scroll.item.count <= 0)
                and Actor.getSelectedEnchantedItem(self) == nil
                and Actor.getStance(self) == Actor.STANCE.Nothing)
        end
        readyScrollSource = scrolls.begin(scroll.item, function()
            return rawReadyCast and stanceMatches()
        end, function() return scrollReleaseAllowed() and stanceMatches() end)
        if not readyScrollSource then resetReadyState(); return end
    end
    if not scroll and readySpellId and castingStatus.blocksSpell(self) then
        resetReadyState();setCastMode('none','silenced')
        ui.showMessage(L('IllusionSilenceCastingBlocked'));return
    end
    -- Older maintained spells have providers but no release profile. Reuse
    -- their preparation/hold/release owner instead of falling into native cast.
    if not readyProfile and readyChannelProvider then
        readyProfile = {type='channel',requireSpellStance=true}
    end
    if readyProfile and readyProfile.requireSpellStance and not spellStance() then
        resetReadyState(); setCastMode('none','stance'); return
    end
    if not profiles.hasRequiredHands(readyProfile,self) then
        ui.showMessage(L('CastingControllerFreeHandsRequired'))
        resetReadyState();setCastMode('none','hands-occupied');return
    end
    if readyProfile and readyProfile.type == 'channel' then
        readyChannelProvider = channelSpellProvider(readySpellId)
        if readyChannelProvider and beginChannelPreparation(readySpellId, profiles.get(readySpellId), readyChannelProvider, 'ready-channel', readyScrollSource) then
            if not channelPreparation then setCastMode('channel', 'ready-channel') end
        else
            resetReadyState()
            setCastMode('none', 'channel-start-failed')
        end
        return
    end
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
    readyCostReservationAmount = nil
    if readyScrollSource then readyEmpowered, readyEmpoweredDef = false, nil
    else readyEmpowered, readyEmpoweredDef = empoweredForReady(readyProfile) end
    local magickaMultiplier = readyEmpowered and math.max(0.0, number(readyEmpoweredDef and readyEmpoweredDef.magickaMultiplier, 1.0)) or 1.0
    if not readyScrollSource and profileUsesDirectExecutor(readyProfile) then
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
        if readyProfile.masterRitual then readyCostReservationAmount=number(reason,0) end
    end
    local prepareTime = profiles.prepareTime(readyProfile, readyEmpowered)
        * castingStatus.castTimeMultiplier(self,readyScrollSource)
    readyPreparationSeconds = prepareTime
    startCastingVfx(readySpellId, readyEmpowered and 'ready-empowered' or 'ready')
    readyAnimationStarted = startPreparationAnimation(prepareTime, readyProfile, readyEmpowered and 'preparedEmpowered' or 'preparedNormal', readySpellId)
    if not readyAnimationStarted then
        if readyCostReservation then refundReservedMagicCost(readyCostReservation, 'animation-unavailable') end
        stopCastingVfx('animation-unavailable'); resetReadyState();setCastMode('none','animation-unavailable');return
    end
    if readyProfile.masterRitual then setRitualMovementLocked(true,'release-prepare') end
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
    if pendingScrollRelease and pendingScrollRelease.route == 'ready' then return end
    if readyChannelProvider then
        local iface = channelInterface(readyChannelProvider)
        local selectionMatches = lower(selectedSpellId()) == lower(readySpellId)
        if readyScrollSource then
            selectionMatches = I.RequiemChannelScrolls and I.RequiemChannelScrolls.isCurrentSource(readyScrollSource)
        end
        -- An authenticated held scroll already checks stance, including native
        -- auto-lowering after its last copy is consumed. Spell rules stay intact.
        local stanceMatches = readyScrollSource ~= nil or not readyProfile.requireSpellStance or spellStance()
        if selectionMatches and Actor.canMove(self)
            and stanceMatches
            and updateChannelPreparation(readyChannelProvider, dt) then return end
        local waiting = readyScrollSource and I.RequiemChannelScrolls
            and I.RequiemChannelScrolls.isPendingSource(readyScrollSource)
        if not selectionMatches or not Actor.canMove(self)
            or not stanceMatches
            or not iface or (not waiting and iface.isActive and not iface.isActive()) then
            setChannel(false, 'interrupt', readyChannelProvider)
            resetReadyState()
            setCastMode('none', 'channel-interrupt')
        end
        return
    end
    if not readyProfile then return end
    local selectionMatches = lower(selectedSpellId()) == lower(readySpellId)
    if readyScrollSource then
        selectionMatches = I.RequiemChannelScrolls and
            (readyReleasePending and I.RequiemChannelScrolls.isCurrentSource(readyScrollSource)
                or I.RequiemChannelScrolls.isReleaseSource(readyScrollSource))
    end
    if not selectionMatches or not spellStance() or not Actor.canMove(self)
        or not profiles.hasRequiredHands(readyProfile,self)
        or (readyAnimationStarted and I.RequiemChannelAnimation.getPhase()=='none') then
        stopPreparedAudio('ready-spell-changed')
        stopCastingVfx('ready-spell-changed')
        if readyAnimationStarted then stopPreparationAnimation('ready-spell-changed', false) end
        if readyCostReservation then
            refundReservedMagicCost(readyCostReservation, 'ready-spell-changed')
            readyCostReservation = nil
        end
        if cfg.debugLogging == true then if requiemDebugEnabled() then print(TAG .. ' READY CANCEL | selected spell changed') end end
        resetReadyState()
        setRitualMovementLocked(false,'ready-interrupt')
        setCastMode('none', 'ready-spell-changed')
        return
    end

    if readyReleasePending then return end
    readyElapsed = readyElapsed + math.max(0.0, number(dt, 0.0))
    if readyPrepared then return end
    local threshold = number(readyPreparationSeconds,0)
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
    if pendingScrollRelease and pendingScrollRelease.route == 'ready' then return end
    if readyReleasePending then return end
    if readyProfile and not readyChannelProvider then updateReadyHeld(0) end
    if readyChannelProvider then
        setChannel(false, 'release', readyChannelProvider)
        stopPreparedAudio('channel-release'); stopCastingVfx('channel-release')
        resetReadyState()
        setRitualMovementLocked(false,'channel-release')
        setCastMode('none', 'channel-release')
        return
    end
    if not readyProfile then
        resetReadyState()
        setRitualMovementLocked(false,'ready-cancel-early')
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
            if requiemDebugEnabled() then print(string.format('%s READY CANCEL EARLY | held=%.3f | required=%.3f | spell=%s', TAG, readyElapsed, readyPreparationSeconds, tostring(readySpellId))) end
        end
        resetReadyState()
        setRitualMovementLocked(false,'ready-cancel-early')
        setCastMode('none', 'ready-cancel-early')
        return
    end

    if readyScrollSource and (not I.RequiemChannelScrolls
        or not I.RequiemChannelScrolls.latchRelease(readyScrollSource)) then
        stopPreparedAudio('scroll-release-rejected'); stopCastingVfx('scroll-release-rejected')
        stopPreparationAnimation('scroll-release-rejected', false)
        resetReadyState(); setCastMode('none', 'scroll-release-rejected'); return
    end
    stopPreparedAudio('ready-resume')
    if stopPreparationAnimation('ready-resume', true) then
        readyReleasePending = true
        setCastMode('ready-releasing', 'ready-resume')
    else
        if readyCostReservation then refundReservedMagicCost(readyCostReservation,'resume-failed') end
        stopCastingVfx('resume-failed');resetReadyState();setRitualMovementLocked(false,'resume-failed');setCastMode('none','resume-failed')
    end
end

local function finishReadyRelease()
    if not readyReleasePending or not readyProfile then return end
    readyReleasePending = false -- consume before dispatch; never commit twice
    local spellId = readySpellId
    local profile = readyProfile
    if not profiles.hasRequiredHands(profile,self) then
        updateReadyHeld(0);return
    end
    local empowered = readyEmpowered == true
    local empoweredDef = readyEmpoweredDef
    local magickaMultiplier = empowered and math.max(0.0, number(empoweredDef and empoweredDef.magickaMultiplier, 1.0)) or 1.0
    stopPreparedAudio('ready-release')

    if readyScrollSource then
        if requestScrollRelease(spellId, profile, 'ready', readyScrollSource) then return end
        stopCastingVfx('scroll-release-rejected'); resetReadyState()
        setCastMode('none', 'scroll-release-rejected'); return
    end

    local directProfile = profileUsesDirectExecutor(profile)
    local executed,direct = pcall(executeProfiledRelease,spellId,profile,'ready',empowered,empoweredDef,readyCostReservation)
    if not executed then
        if requiemDebugEnabled() then print(TAG..' READY RELEASE ERROR | spell='..tostring(spellId)..' | '..tostring(direct)) end
        if readyCostReservation then refundReservedMagicCost(readyCostReservation,'release-error') end
        direct=false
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
        -- Controlled animation must never trigger a second native/OSSC cast.
        if readyCostReservation then refundReservedMagicCost(readyCostReservation,'unsupported-direct-profile') end
        setCastMode('none','unsupported-direct-profile')
    end
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format('%s READY RELEASE CAST | spell=%s | empowered=%s | direct=%s | magicka=x%.2f | duration=x%.2f', TAG, tostring(spellId), tostring(empowered), tostring(direct), magickaMultiplier, empowered and number(empoweredDef and empoweredDef.durationMultiplier, 1.0) or 1.0)) end
    end
    resetReadyState()
    setRitualMovementLocked(false,'ready-release')
end

local function updateScrollRelease()
    local pending = pendingScrollRelease
    if not pending then return end
    local scrolls = I.RequiemChannelScrolls
    if not pending.completed and (not scrolls or not scrolls.isCurrentSource(pending.source)) then
        if scrolls then scrolls.cancel(pending.source, 'scroll-release-interrupted') end
        pending.completed = true
        stopCastingVfx('scroll-release-interrupted')
    end
    if pending.completed then
        pendingScrollRelease = nil
        if pending.route == 'quick' then resetPressState() else resetReadyState() end
        setCastMode('none', 'scroll-release-complete')
    end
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
    pendingScrollRelease = nil
    if readyChannelProvider then setChannel(false, reason or 'reset', readyChannelProvider) end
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
    setRitualMovementLocked(false,reason or 'reset')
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
        and currentCastMode ~= 'ready-releasing'
        and currentCastMode ~= 'quick-releasing'
    then
        setCastMode('none', 'ossc-cast-finished')
    end
end

local function onFrame(dt)
    local quickInput = readRequiemQuickCast()
    if gameplayInput.castingBlocked() then
        -- A menu is an interruption, never a synthetic button release. In
        -- particular READY/empowered holds must not cast when text entry starts.
        if currentCastMode ~= 'none' or pressSpellId or readySpellId
            or pressCostReservation or readyCostReservation or pendingScrollRelease
            or channelPreparation or readyChannelProvider or readyReleasePending
            or nativePulsePhase ~= 0 then
            resetInput('menu-input')
        end
        rawQuickCast, lastRawQuickCast = false, false
        rawReadyCast, lastRawReadyCast = false, false
        return
    end
    if cfg.enabled == false then
        if channelPreparation or readyProfile or pressKind or pressScrollSource or pendingScrollRelease then resetInput('disabled') end
        return
    end
    -- Cancel only an ordinary spell owner. Native enchantment use and every
    -- authenticated scroll route keep their own item-casting authority.
    local activeScroll=pressScrollSource or readyScrollSource or (pendingScrollRelease and pendingScrollRelease.source)
    if castingStatus.blocksSpell(self,activeScroll)
        and (channelPreparation or readyProfile or (pressSpellId and pressKind and pressKind~='blocked')) then
        local quickHeld,readyHeld=rawQuickCast,rawReadyCast
        resetInput('silenced')
        -- Cancellation consumes this press. A one-frame native Silence must
        -- not make a still-held button look newly pressed when it disappears.
        rawQuickCast,lastRawQuickCast=quickHeld,quickHeld
        rawReadyCast,lastRawReadyCast=readyHeld,readyHeld
    end
    updateScrollRelease()
    local elemental=I.RequiemElementalControl
    if elemental and ((elemental.isFrozen and elemental.isFrozen())
        or (elemental.isShocked and elemental.isShocked())) then
        if currentCastMode~='none' or channelPreparation or readyProfile then
            resetInput('elemental-control')
        end
        if self.controls then self.controls.use=self.ATTACK_TYPE.NoAttack end
        return
    end
    if ritualControlState then setRitualMovementLocked(true,'maintain') end
    if delayedPreparationRelease then
        delayedPreparationRelease.remaining = delayedPreparationRelease.remaining - math.max(0.0, number(dt, 0.0))
        if delayedPreparationRelease.remaining <= 0 then
            local reason = delayedPreparationRelease.reason
            delayedPreparationRelease = nil
            stopPreparationAnimation(reason, true)
            if cfg.debugLogging == true then if requiemDebugEnabled() then print(TAG .. ' BOUND HELD-POSE RELEASE | reason=' .. tostring(reason)) end end
        end
    end
    if readyReleasePending then updateReadyHeld(0) end -- validate before commit
    if quickReleasePending then updateHeld(0) end
    if not readyActionBound then bindReadyAction() end

    -- v0.96z81fw: own the physical Quick Cast action.  OSSC's native action is
    -- observed only to diagnose a double-binding; it is never wrapped/intercepted.
    rawQuickCast = quickInput
    if nativeOsscQuickCastPressed() then warnOsscBindingConflict() end

    if rawQuickCast and not lastRawQuickCast then
        beginPress()
    elseif rawQuickCast and lastRawQuickCast then
        updateHeld(dt)
    elseif not rawQuickCast and lastRawQuickCast then
        endPress()
    end
    lastRawQuickCast = rawQuickCast

    if rawReadyCast and not lastRawReadyCast then
        beginReadyPress()
    elseif rawReadyCast and lastRawReadyCast then
        updateReadyHeld(dt)
    elseif not rawReadyCast and lastRawReadyCast then
        endReadyPress()
    end
    lastRawReadyCast = rawReadyCast

    if readyReleasePending and I.RequiemChannelAnimation.getPhase()=='recovery' then finishReadyRelease() end
    if quickReleasePending and I.RequiemChannelAnimation.getPhase()=='recovery' then finishQuickRelease() end

    if (currentCastMode == 'channel' or channelPreparation or readyProfile or quickReleasePending or pendingScrollRelease) and self.controls then self.controls.use = self.ATTACK_TYPE.NoAttack end
    applyNativePulse()
end

local function onUpdate(dt)
    castVfx.updateMageArmor()
    require('scripts.Requiem.timed_self_buff').observe(self)
    dt = math.max(0, number(dt, 0))
    expireContexts(dt)
    if currentCastMode == 'none' or currentCastMode == 'channel'
        or currentCastMode == 'preparing' or currentCastMode == 'ready'
        or currentCastMode == 'ready-preparing' or currentCastMode == 'empowered-preparing'
        or currentCastMode == 'empowered-ready' or currentCastMode == 'ready-releasing' or currentCastMode == 'quick-releasing'
        or currentCastMode == 'scroll-release-wait'
    then return end
    castModeSafety = math.max(0, castModeSafety - dt)
    if castModeSafety <= 0 then setCastMode('none', 'safety-timeout') end
end

local function onInit()
    resetInput('init')
    bindReadyAction()
    if requiemDebugEnabled() then print(TAG .. ' OWN CASTING | input=' .. tostring(common.quickCastActionKey) .. ' | explicit own gestures | equipment-aware hands | OSSC optional and should be disabled') end
end

local function onSave()
    -- Save only cleanup credit, never an unfinished ritual or channel owner.
    return {
        ritualControls=ritualControlState and {
            controls=ritualControlState.controls,jumping=ritualControlState.jumping,
        } or nil,
        ritualRefund=readyProfile and readyProfile.masterRitual
            and readyCostReservation and readyCostReservationAmount or nil,
    }
end

local function onLoad(saved)
    local refunded=false
    if readyCostReservation then
        refunded=refundReservedMagicCost(readyCostReservation,'load')
        readyCostReservation=nil -- do not retry after a failed API call and double-credit saved cleanup
    end
    castVfx.clearMageArmor()
    resetInput('load')
    if type(saved)=='table' then
        if not refunded and number(saved.ritualRefund,0)>0 then
            local stat=Actor.stats.dynamic.magicka(self)
            if stat then
                local maximum=math.max(0,number(stat.base,0)+number(stat.modifier,0))
                local restored=math.max(0,number(stat.current,0))+number(saved.ritualRefund,0)
                stat.current=maximum>0 and math.min(maximum,restored) or restored
            end
        end
        if type(saved.ritualControls)=='table' and not ritualControlState then
            ritualControlState=saved.ritualControls
            setRitualMovementLocked(false,'load')
        end
    end
    bindReadyAction()
end

-- Accepted cast ownership, not a raw held key or lingering release-mode label.
-- Keep the gate through READY and the queued release, then clear it with the
-- existing cast transaction. Recovery and maintained buffs own no such hold.
local function blocksMagickaRegeneration()
    return currentCastMode=='channel' or channelPreparation~=nil
        or pressKind=='profiled-release' or pressKind=='channel'
        or (pressKind=='legacy-normal' and pressSpellId~=nil)
        or readyProfile~=nil or readyChannelProvider~=nil
        or quickReleasePending or readyReleasePending or pendingScrollRelease~=nil
end

return {
    interfaceName = 'RequiemCastingController',
    interface = {
        version = 6,
        -- Charge and staff animation already belong to RequiemStaffCasting.
        -- Reuse the ordinary self-buff/summon application, family and placement rules.
        releaseStaff=function(weapon,recordId)
            if gameplayInput.castingBlocked() then return false end
            local staff=require('scripts.Requiem.staff_profiles').forItem(weapon)
            if not staff or staff.kind~='spell' or weapon.recordId~=recordId
                or Actor.getEquipment(self,Actor.EQUIPMENT_SLOT.CarriedRight)~=weapon
                or Actor.getStance(self)~=Actor.STANCE.Weapon then return false end
            return executeProfiledRelease(staff.spellId,profiles.get(staff.spellId),
                'staff',false,nil,nil,nil,staff)
        end,
        interrupt = function(reason) resetInput(reason or 'external-control') end,
        channelStopped = function(provider, reason)
            provider = channelSpellProvider(provider) or provider
            local chargedItem=readyScrollSource and readyScrollSource.kind=='enchantedItem'
            local owned = false
            if pressKind == 'channel' and pressProvider == provider then resetPressState(); owned = true end
            if readyChannelProvider == provider then resetReadyState(); owned = true end
            if owned then
                -- Consume this physical press even if provider/menu update
                -- runs before the controller's frame callback.
                if chargedItem then lastRawReadyCast=rawReadyCast end
                setRitualMovementLocked(false,reason or 'channel-stopped')
                stopPreparedAudio(reason or 'channel-stopped')
                setCastMode('none', reason or 'channel-stopped')
            end
        end,
        getMode = function() return currentCastMode end,
        isMovementLocked = function() return ritualControlState~=nil end,
        isPowerCast = function() return currentCastMode == 'power' or currentCastMode == 'empowered' or currentCastMode == 'empowered-ready' or (readyReleasePending and readyEmpowered) end,
        isEmpoweredCast = function() return currentCastMode == 'empowered' or currentCastMode == 'empowered-ready' or (readyReleasePending and readyEmpowered) or currentCastMode == 'empowered-preparing' end,
        isChanneling = function() return currentCastMode == 'channel' end,
        blocksMagickaRegeneration = blocksMagickaRegeneration,
        getQuickCastActionKey = function() return common.quickCastActionKey end,
        getSelectedProfile = function() return profiles.get(selectedSpellId()) end,
        getMageArmorDurationPreview = mageArmorDurationPreview,
        consumeCastContext = consumeCastContext,
    },
    engineHandlers = {
        onInit = onInit,
        onSave = onSave,
        onLoad = onLoad,
        onInactive = function() castVfx.clearMageArmor(); resetInput('inactive') end,
        onFrame = function(dt)
            onFrame(dt)
            castVfx.update(dt, cfg.enabled~=false and Actor.canMove(self)
                and currentCastMode~='channel' and spellStance() and selectedSpellId() or nil)
        end,
        onUpdate = onUpdate,
    },
    eventHandlers = {
        OSSC_CastingState = onOsscCastingState,
    },
}
