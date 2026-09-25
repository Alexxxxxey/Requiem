---@omw-context player
-- Morrowind Requiem v0.96z80x HIDDEN TRAPS + SECURITY TRAINING/WEAR.
--
-- Undetected traps are virtualized by the global script, so the native tooltip
-- contains no trap row at all. This player script owns the probe interaction:
--   unknown lockable -> first probe use is inspection only
--   hidden trap       -> reveal it if Probe quality is sufficient
--   detected trap     -> probe use requests the normal Lockpick minigame
--   safe lockable     -> report clear
-- Every inspection consumes deterministic fractional probe wear based on Security, including safe objects.
-- Native random PickProbe disarm is bypassed; probes only detect, lockpicks disarm.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local animation = require('openmw.animation')
local async = require('openmw.async')
local camera = require('openmw.camera')
local core = require('openmw.core')
local input = require('openmw.input')
local I = require('openmw.interfaces')
local nearby = require('openmw.nearby')
local self = require('openmw.self')
local types = require('openmw.types')
local ui = require('openmw.ui')
local util = require('openmw.util')
local balance = require('scripts.Requiem.balance_config')
local rules = require('scripts.Requiem.security_rules')

local Actor = types.Actor
local Item = types.Item
local LOCKABLE = types.Lockable
local Probe = types.Probe

local cfg = (((balance or {}).security or {}).hiddenTraps or {})
local TAG = '[Requiem:HiddenTraps] '
local STATE_VERSION = 6

-- Internal knowledge supplied by the global virtualization layer. This is NOT
-- player-visible knowledge: hiddenTrapIds merely lets the probe inspect a trap
-- whose native spell has intentionally been removed from the world object.
local hiddenTrapIds = {}
-- object.id -> detected trap spell id
local detected = {}
-- References already opened by the player or successfully disarmed. Synced from
-- the global sparse save set; used only to suppress redundant convenience HUD.
local knownSafe = {}
-- object.id -> debug-arena forced tier (1..5); real traps normally have none.
local testTierOverrides = {}

local inspectionTriggeredThisPress = false
local delegateLoggedThisPress = false
local trainingBlockedLoggedThisPress = false
-- Once an inspection has fired, native PickProbe use stays blocked until the
-- physical Use control is released. This prevents reveal -> native disarm from
-- happening later in the very same held press.
local awaitReleaseAfterInspection = false
local hideRequestedFor = {}

local L = core.l10n('Requiem')

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback end
    return v
end

local function lower(v)
    return string.lower(tostring(v or ''))
end

local function localized(key, fallback, args)
    local ok, text = pcall(L, key, args or {})
    if not ok or text == nil or tostring(text) == '' then return fallback or key end
    return tostring(text)
end

local function show(key, fallback)
    local ok, text = pcall(L, key)
    if not ok or text == nil or tostring(text) == '' then text = fallback or key end
    pcall(ui.showMessage, tostring(text))
end

local function physicalUseHeld()
    if type(input.getBooleanActionValue) == 'function' then
        local ok, held = pcall(input.getBooleanActionValue, 'Use')
        if ok then return held == true end
    end
    if type(input.isActionPressed) == 'function' and input.ACTION then
        local ok, held = pcall(input.isActionPressed, input.ACTION.Use)
        if ok then return held == true end
    end
    return false
end

local function equippedProbe()
    local ok, item = pcall(Actor.getEquipment, self, Actor.EQUIPMENT_SLOT.CarriedRight)
    if not ok or not item or not item:isValid() then return nil end
    local okProbe, isProbe = pcall(Probe.objectIsInstance, item)
    if not okProbe or isProbe ~= true then return nil end
    return item
end

local function probeInfo(probe)
    if not probe or not probe:isValid() then return nil, 0, 0, '?' end
    local okRecord, record = pcall(Probe.record, probe)
    if not okRecord or not record then return nil, 0, 0, tostring(probe.recordId or '?') end
    local maxUses = math.max(0.0, number(record.maxCondition, 0))
    local uses = maxUses
    local okData, data = pcall(Item.itemData, probe)
    if okData and data then
        local current = tonumber(data.condition)
        if current ~= nil and current >= 0 then uses = current end
    end
    return record, maxUses, uses, tostring(record.name or record.id or probe.recordId or '?')
end

local function securitySkill()
    local leveling = I.RequiemLeveling
    if leveling and type(leveling.getSkillBase) == 'function' then
        local ok, value = pcall(leveling.getSkillBase, 'security')
        if ok and tonumber(value) ~= nil then return math.max(0.0, tonumber(value)) end
    end
    local ok, stat = pcall(types.NPC.stats.skills.security, self)
    if ok and stat and tonumber(stat.base) ~= nil then return math.max(0.0, tonumber(stat.base)) end
    return 0.0
end

local function securityPerkStatus()
    local perks = I.RequiemPerks
    if not perks or type(perks.getSecurityStatus) ~= 'function' then return {} end
    local ok, status = pcall(perks.getSecurityStatus)
    if not ok or type(status) ~= 'table' then return {} end
    return status
end

local function hasSecurityRootPerk()
    return securityPerkStatus().cheapTricks == true
end

local function consumeInspectionUse(probe)
    if cfg.consumeProbeUseOnInspection == false then return true end
    if not probe or not probe:isValid() then return false end

    local _, maxUses, uses, probeName = probeInfo(probe)
    local skill = securitySkill()
    local wear = rules.probeInspectionWear(skill)
    if uses <= 0.0001 or uses + 0.0001 < wear then
        return false
    end

    -- OpenMW 0.51 lets this PLAYER script read condition but the actual equipped
    -- tool write is owned by global authority. z50 therefore supports fractional
    -- condition wear safely without relying on ModifyItemCondition.
    core.sendGlobalEvent('RequiemHiddenTrapConsumeProbeUseFallback', {
        player = self.object,
        recordId = probe.recordId,
        amount = wear,
    })
    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sCONSUME REQUEST | probe=%s | uses=%.3f/%.3f | Security=%.1f | wear=%.3f',
            TAG, probeName, uses, maxUses, skill, wear)) end
    end
    return true
end

local function getTrap(object)
    if not object or not object:isValid() then return nil end
    local okLockable, lockable = pcall(LOCKABLE.objectIsInstance, object)
    if not okLockable or lockable ~= true then return nil end
    local okTrap, trap = pcall(LOCKABLE.getTrapSpell, object)
    if not okTrap then return nil end
    return trap
end

local function trapId(trap)
    if not trap then return '' end
    return lower(trap.id or trap.recordId or '')
end

local function objectId(object)
    if not object then return '' end
    return tostring(object.id or '')
end

local function isDetected(object, idOrTrap)
    if not object then return false end
    local oid = objectId(object)
    local id = type(idOrTrap) == 'string' and lower(idOrTrap) or trapId(idOrTrap)
    return oid ~= '' and id ~= '' and detected[oid] == id
end

local function markDetected(object, idOrTrap)
    if not object then return false end
    local oid = objectId(object)
    local id = type(idOrTrap) == 'string' and lower(idOrTrap) or trapId(idOrTrap)
    if oid == '' or id == '' then return false end
    detected[oid] = id
    hiddenTrapIds[oid] = nil
    hideRequestedFor[oid] = nil
    return true
end

local function clearDetected(object)
    if not object then return end
    detected[objectId(object)] = nil
end

local function cancelInspectionAnimation(reason)
    local okPlaying, playing = pcall(animation.isPlaying, self, 'pickprobe')
    if okPlaying and playing == true then
        local okCancel, err = pcall(animation.cancel, self, 'pickprobe')
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(string.format('%sINSPECT ANIM | CANCEL | reason=%s | ok=%s%s',
                TAG,
                tostring(reason or '?'),
                tostring(okCancel),
                okCancel and '' or (' | ' .. tostring(err)))) end
        end
        return okCancel
    end
    return false
end

local function finishContextInspection(temporary, reason, delay)
    if temporary ~= true then return end
    local function fire()
        -- Finish the visual attack before the contextual equipment controller
        -- attempts to unequip/restore the right hand. OpenMW 0.51 can otherwise
        -- keep the probe/weapon state latched until the attack group ends.
        cancelInspectionAnimation('context-inspection-finished')
        self:sendEvent('RequiemSecurityContextInspectFinished', { reason=tostring(reason or 'done') })
    end
    delay = math.max(0.0, number(delay, 0.0) or 0.0)
    if delay <= 0.0001 then
        fire()
    else
        async:newUnsavableSimulationTimer(delay, fire)
    end
end

local function playInspectionAnimation(object)
    -- Do NOT use playQueued here. Queued animations are exclusive and can take
    -- ownership of the character animation queue, which interferes with movement
    -- and with OpenMW's native PickProbe security action on the following use.
    -- A one-shot upper-body blended animation is visual-only: movement remains
    -- controlled by the normal character controller and the first use is still
    -- mechanically blocked by NoAttack in onFrame.
    local okHas, hasGroup = pcall(animation.hasGroup, self, 'pickprobe')
    if not okHas or hasGroup ~= true then
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(string.format('%sINSPECT ANIM | SKIPPED | object=%s | group=pickprobe | reason=%s',
                TAG,
                tostring(object and object.recordId or '?'),
                okHas and 'group-missing' or tostring(hasGroup))) end
        end
        return false
    end

    -- Remove only a stale Requiem/native PickProbe group, never the actor's full
    -- queue. This also recovers safely from z48 saves that may still have the
    -- exclusive queued PickProbe animation active.
    cancelInspectionAnimation('restart-visual')

    local playOptions = {
        loops = 0,
        -- Block is one step above ordinary weapon animations. This lets the
        -- probe inspection visibly override a previously drawn weapon without
        -- using Scripted priority, which would freeze unrelated animations.
        priority = animation.PRIORITY.Block,
        blendMask = animation.BLEND_MASK.UpperBody,
        autoDisable = true,
        speed = 1.0,
        startKey = 'start',
        stopKey = 'stop',
        forceLoop = false,
    }
    local okPlay, err
    if I.AnimationController and type(I.AnimationController.playBlendedAnimation) == 'function' then
        okPlay, err = pcall(I.AnimationController.playBlendedAnimation, 'pickprobe', playOptions)
    else
        okPlay, err = pcall(animation.playBlended, self, 'pickprobe', playOptions)
    end
    if cfg.debugLogging ~= false then
        if okPlay then
            if requiemDebugEnabled() then print(string.format('%sINSPECT ANIM | PLAY BLENDED | object=%s | group=pickprobe | mask=UpperBody | priority=Block',
                TAG,
                tostring(object and object.recordId or '?'))) end
        else
            if requiemDebugEnabled() then print(string.format('%sINSPECT ANIM | FAILED | object=%s | group=pickprobe | %s',
                TAG,
                tostring(object and object.recordId or '?'),
                tostring(err))) end
        end
    end
    return okPlay
end

local function aimedLockable()
    if not self:isActive() then return nil end

    local okFrom, from = pcall(camera.getPosition)
    if not okFrom or not from then return nil end
    local okDir, direction = pcall(function()
        return camera.viewportToWorldVector(util.vector2(0.5, 0.5)):normalize()
    end)
    if not okDir or not direction then return nil end

    local activateDist = number(core.getGMST('iMaxActivateDist'), 192.0)
    local cameraExtra = 0.0
    local okMode, mode = pcall(camera.getMode)
    if okMode and mode ~= camera.MODE.FirstPerson then
        local okDist, thirdDist = pcall(camera.getThirdPersonDistance)
        if okDist then cameraExtra = math.max(0.0, number(thirdDist, 0.0)) end
    end

    local to = from + direction * math.max(1.0, activateDist + cameraExtra)
    local okRay, result = pcall(nearby.castRenderingRay, from, to, { ignore = self.object })
    if not okRay or not result or not result.hitObject then return nil end

    local object = result.hitObject
    local okLockable, lockable = pcall(LOCKABLE.objectIsInstance, object)
    if not okLockable or lockable ~= true then return nil end
    return object
end

local function trapSpellCost(id)
    id = lower(id)
    if id == '' or not core.magic or not core.magic.spells or not core.magic.spells.records then return nil end
    local okDirect, direct = pcall(function() return core.magic.spells.records[id] end)
    if okDirect and direct then return tonumber(direct.cost) end
    for _, spell in pairs(core.magic.spells.records) do
        if spell and lower(spell.id) == id then return tonumber(spell.cost) end
    end
    return nil
end

local function trapTierData(id, oid)
    local cost = trapSpellCost(id)
    local forced = math.floor(tonumber(testTierOverrides[tostring(oid or '')]) or 0)
    local tier = (forced >= 1 and forced <= 5) and forced or rules.trapTierForSpellCost(cost or 0.0, id)
    local row = nil
    for _, candidate in ipairs((rules.config() or {}).lockTiers or {}) do
        if tonumber(candidate.tier) == tonumber(tier) then row = candidate; break end
    end
    return tier, row, cost
end

local function requestLockpickDisarm(object, id)
    if not object or not object:isValid() then return end
    core.sendGlobalEvent('RequiemHiddenTrapRequestLockpickDisarm', {
        player = self.object,
        object = object,
        trapId = lower(id),
    })
end

local function inspect(object, probe, temporaryContextProbe)
    local _, _, uses, probeName = probeInfo(probe)
    if uses <= 0 then
        show('SecurityProbeDepleted', 'The probe has no uses left.')
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(string.format('%sINSPECT BLOCKED | object=%s | probe=%s | reason=depleted',
                TAG, tostring(object.recordId or '?'), tostring(probe.recordId or '?'))) end
        end
        finishContextInspection(temporaryContextProbe, 'depleted', 0.0)
        return
    end

    if not consumeInspectionUse(probe) then
        show('SecurityProbeDepleted', 'The probe has no uses left.')
        finishContextInspection(temporaryContextProbe, 'depleted', 0.0)
        return
    end

    -- Visual feedback only. The mechanical use remains blocked until the
    -- physical button is released.
    playInspectionAnimation(object)

    local oid = objectId(object)
    local hiddenId = lower(hiddenTrapIds[oid])
    local nativeTrap = getTrap(object)
    local nativeId = trapId(nativeTrap)
    local id = hiddenId ~= '' and hiddenId or nativeId

    if id ~= '' then
        local record = probeInfo(probe)
        local probeTier = record and rules.toolTier('probe', record.quality) or 0
        local trapTier, tierRow, cost = trapTierData(id, oid)
        local perkTier = rules.securityPerkTier(securityPerkStatus())
        local requiredPerk = rules.requiredPerkTier(tierRow)
        local toolAllowed = probeTier >= trapTier
        local perkAllowed = perkTier >= requiredPerk

        if not toolAllowed or not perkAllowed then
            -- Hidden traps use the same two access gates as locks: knowledge
            -- (Security perk tier) + equipment (probe tier). Do not tell the
            -- player which gate failed, because that would reveal that a hidden
            -- trap exists. Mechanically this is indistinguishable from a safe object.
            clearDetected(object)
            show('SecurityNoTrapDetected', 'No trap detected.')
            if cfg.debugLogging ~= false then
                local reason = not toolAllowed and 'probe-tier' or 'perk-tier'
                if requiemDebugEnabled() then print(string.format('%sINSPECT | MISSED | object=%s | objectId=%s | trap=%s | spellCost=%s | trapTier=%d | probe=%s | probeTier=%d/%d | perkTier=%d/%d | q=%.2f | usesBefore=%.3f | reason=%s',
                    TAG,
                    tostring(object.recordId or '?'), oid, id, tostring(cost or '?'), trapTier,
                    probeName, probeTier, trapTier, perkTier, requiredPerk,
                    number(record and record.quality, 0.0), uses, reason)) end
            end
            finishContextInspection(temporaryContextProbe, 'inspection-finished', number(cfg.contextProbeRestoreDelaySeconds, 0.72))
            return
        end

        markDetected(object, id)
        core.sendGlobalEvent('RequiemHiddenTrapRevealNative', {
            object = object,
            trapId = id,
        })
        local tierName = localized(rules.tierNameKey(tierRow), tostring(trapTier))
        local okText, text = pcall(L, 'SecurityTrapDetected', { tier = tierName })
        if not okText or not text or tostring(text) == '' then
            text = 'Trap detected. Use a lockpick to disarm it.'
        end
        pcall(ui.showMessage, tostring(text))
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(string.format('%sINSPECT | DETECTED | object=%s | objectId=%s | trap=%s | spellCost=%s | trapTier=%d | probe=%s | probeTier=%d | q=%.2f | usesBefore=%.3f | disarm=IMMEDIATE',
                TAG,
                tostring(object.recordId or '?'), oid, id, tostring(cost or '?'), trapTier,
                probeName, probeTier, number(record and record.quality, 0.0), uses)) end
        end

        -- A sufficient probe both discovers the trap and immediately requests
        -- the ordinary lockpick minigame. No second probe press is required.
        cancelInspectionAnimation('trap-detected-lockpick-disarm')
        finishContextInspection(temporaryContextProbe, 'trap-detected', 0.0)
        requestLockpickDisarm(object, id)
    else
        clearDetected(object)
        show('SecurityNoTrapDetected', 'No trap detected.')
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(string.format('%sINSPECT | CLEAR | object=%s | objectId=%s | probe=%s | usesBefore=%.3f',
                TAG,
                tostring(object.recordId or '?'),
                oid,
                probeName,
                uses)) end
        end
        finishContextInspection(temporaryContextProbe, 'inspection-finished', number(cfg.contextProbeRestoreDelaySeconds, 0.72))
    end
end


local function syncTrapState(data)
    if type(data) ~= 'table' then return end
    local oid = tostring(data.objectId or '')
    local id = lower(data.trapId)
    local state = tostring(data.state or '')
    local forcedTier = math.floor(tonumber(data.testTierOverride) or 0)
    if oid == '' then return end
    if forcedTier >= 1 and forcedTier <= 5 then
        testTierOverrides[oid] = forcedTier
    elseif state == 'clear' or state == 'unsupported' then
        testTierOverrides[oid] = nil
    end

    if state == 'hidden' and id ~= '' then
        hiddenTrapIds[oid] = id
        -- Do not touch detected here; a detected trap is moved to 'revealed'.
    elseif state == 'revealed' and id ~= '' then
        hiddenTrapIds[oid] = nil
        detected[oid] = id
    elseif state == 'clear' then
        hiddenTrapIds[oid] = nil
        detected[oid] = nil
    elseif state == 'safe' then
        hiddenTrapIds[oid] = nil
        detected[oid] = nil
        knownSafe[oid] = true
    elseif state == 'unsupported' then
        -- Global authority could not physically clear the native trap on this
        -- OpenMW build. Do not pretend the tooltip is hidden and allow future
        -- requests after state changes/reloads.
        hiddenTrapIds[oid] = nil
    end
    hideRequestedFor[oid] = nil
end

local function requestHideIfNativeUnknown(object)
    if cfg.virtualizeNativeTrap == false then return end
    if not object then return end
    local oid = objectId(object)
    if oid == '' or hiddenTrapIds[oid] or detected[oid] or hideRequestedFor[oid] then return end

    local trap = getTrap(object)
    local id = trapId(trap)
    if id == '' then return end

    -- Covers traps added dynamically (for example by console) after onObjectActive.
    -- Do not mark it hidden locally until global authority confirms that the
    -- native trap was actually removed; z46 cached success even when OpenMW
    -- rejected setTrapSpell('', ...).
    hideRequestedFor[oid] = true
    core.sendGlobalEvent('RequiemHiddenTrapHideNative', { object = object })
end

local function contextInspect(data)
    if cfg.enabled ~= true then return end
    local object = data and data.object
    if not object then return end
    local okValid, valid = pcall(function() return object:isValid() end)
    if not okValid or valid ~= true then return end
    local okLockable, isLockable = pcall(LOCKABLE.objectIsInstance, object)
    if not okLockable or isLockable ~= true then return end

    -- The contextual chooser can remain open for a moment while the cursor is
    -- used. Reject stale remote targets before consuming/equipping any tool.
    local okDistance, distance = pcall(function() return (object.position - self.position):length() end)
    local maxDistance = math.max(1.0, number(core.getGMST('iMaxActivateDist'), 192.0) + 48.0)
    if not okDistance or distance > maxDistance then return end

    local probe = equippedProbe()
    if not probe then return end
    if not hasSecurityRootPerk() then
        show('SecurityProbeNeedsTraining', 'The Cheap Tricks perk is required to use probes.')
        if cfg.debugLogging ~= false then if requiemDebugEnabled() then print(TAG .. 'CONTEXT BLOCK | reason=missing-Cheap-Tricks') end end
        return
    end

    requestHideIfNativeUnknown(object)
    local oid = objectId(object)
    local nativeTrap = getTrap(object)
    local nativeId = trapId(nativeTrap)
    if nativeId ~= '' and isDetected(object, nativeId) then
        cancelInspectionAnimation('context-known-trap-lockpick-disarm')
        if cfg.debugLogging ~= false then
            local _, _, uses, probeName = probeInfo(probe)
            if requiemDebugEnabled() then print(string.format('%sCONTEXT LOCKPICK DISARM REQUEST | object=%s | objectId=%s | trap=%s | probe=%s | uses=%.3f',
                TAG, tostring(object.recordId or '?'), oid, nativeId, probeName, uses)) end
        end
        requestLockpickDisarm(object, nativeId)
        return
    end

    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sCONTEXT INSPECT | object=%s | probe=%s', TAG, tostring(object.recordId or '?'), tostring(probe.recordId or '?'))) end
    end
    inspect(object, probe, data and data.temporaryProbe == true)
end

local function contextDisarm(data)
    if cfg.enabled ~= true then return end
    local object = data and data.object
    if not object or not object:isValid() then return end
    local nativeTrap = getTrap(object)
    local nativeId = trapId(nativeTrap)
    if nativeId == '' or not isDetected(object, nativeId) then return end
    cancelInspectionAnimation('context-known-trap-disarm')
    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sCONTEXT DIRECT DISARM | object=%s | objectId=%s | trap=%s',
            TAG, tostring(object.recordId or '?'), objectId(object), nativeId)) end
    end
    requestLockpickDisarm(object, nativeId)
end

local function onFrame()
    if cfg.enabled ~= true then return end

    local object = aimedLockable()
    if object then requestHideIfNativeUnknown(object) end

    local held = physicalUseHeld()
    if not held then
        if awaitReleaseAfterInspection and cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(TAG .. 'INSPECT GATE | RELEASED | probeInputReady=true') end
        end
        inspectionTriggeredThisPress = false
        delegateLoggedThisPress = false
        trainingBlockedLoggedThisPress = false
        awaitReleaseAfterInspection = false
        return
    end

    local probe = equippedProbe()
    if not probe then
        inspectionTriggeredThisPress = false
        delegateLoggedThisPress = false
        trainingBlockedLoggedThisPress = false
        awaitReleaseAfterInspection = false
        return
    end

    if not object then
        self.controls.use = self.ATTACK_TYPE.NoAttack
        return
    end

    -- Security is a trained discipline in Requiem. Without Cheap Tricks even
    -- the simplest probe inspection/disarm is unavailable.
    if not hasSecurityRootPerk() then
        self.controls.use = self.ATTACK_TYPE.NoAttack
        if not trainingBlockedLoggedThisPress then
            show('SecurityProbeNeedsTraining', 'The Cheap Tricks perk is required to use probes.')
            if cfg.debugLogging ~= false then if requiemDebugEnabled() then print(TAG .. 'BLOCK | reason=missing-Cheap-Tricks') end end
            trainingBlockedLoggedThisPress = true
        end
        return
    end

    -- Critical second-press gate: revealing a trap changes native state while
    -- Use may still be held. Never let that state change turn the *same* held
    -- press into a native disarm attempt. A release is mandatory first.
    if awaitReleaseAfterInspection then
        self.controls.use = self.ATTACK_TYPE.NoAttack
        return
    end

    local oid = objectId(object)
    local nativeTrap = getTrap(object)
    local nativeId = trapId(nativeTrap)
    if nativeId ~= '' and isDetected(object, nativeId) then
        -- A trap discovered earlier behaves the same way: using a probe on it is
        -- an explicit disarm request and immediately opens the lockpick minigame.
        self.controls.use = self.ATTACK_TYPE.NoAttack
        if not delegateLoggedThisPress then
            delegateLoggedThisPress = true
            awaitReleaseAfterInspection = true
            local _, _, uses, probeName = probeInfo(probe)
            cancelInspectionAnimation('known-trap-lockpick-disarm')
            if cfg.debugLogging ~= false then
                if requiemDebugEnabled() then print(string.format('%sLOCKPICK DISARM REQUEST | object=%s | objectId=%s | trap=%s | probe=%s | uses=%.3f | source=known-probe-press',
                    TAG, tostring(object.recordId or '?'), oid, nativeId, probeName, uses)) end
            end
            requestLockpickDisarm(object, nativeId)
        end
        return
    end

    -- Unknown trap or safe lockable: first press is inspection only.
    self.controls.use = self.ATTACK_TYPE.NoAttack
    if inspectionTriggeredThisPress then return end
    inspectionTriggeredThisPress = true
    delegateLoggedThisPress = false
    trainingBlockedLoggedThisPress = false
    awaitReleaseAfterInspection = true
    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(TAG .. 'INSPECT GATE | ARMED | waitingForUseRelease=true') end
    end
    inspect(object, probe)
end

local function onSave()
    local rows = {}
    for oid, id in pairs(detected) do
        oid = tostring(oid or '')
        id = lower(id)
        if oid ~= '' and id ~= '' then
            rows[#rows + 1] = { objectId = oid, trapId = id }
        end
    end
    return { version = STATE_VERSION, detected = rows }
end

local function onLoad(data)
    detected = {}
    knownSafe = {}
    hiddenTrapIds = {}
    testTierOverrides = {}
    hideRequestedFor = {}
    inspectionTriggeredThisPress = false
    delegateLoggedThisPress = false
    trainingBlockedLoggedThisPress = false
    awaitReleaseAfterInspection = false
    cancelInspectionAnimation('load-cleanup')
    if type(data) == 'table' and type(data.detected) == 'table' then
        for _, row in ipairs(data.detected) do
            local oid = tostring(row and row.objectId or '')
            local id = lower(row and row.trapId)
            if oid ~= '' and id ~= '' then detected[oid] = id end
        end
    end
    core.sendGlobalEvent('RequiemHiddenTrapRequestSync', { player = self.object })
end

local function onInit()
    awaitReleaseAfterInspection = false
    trainingBlockedLoggedThisPress = false
    cancelInspectionAnimation('init-cleanup')
    core.sendGlobalEvent('RequiemHiddenTrapRequestSync', { player = self.object })
    if cfg.debugLogging ~= false then if requiemDebugEnabled() then print(TAG .. 'PLAYER READY | v0.96z80x | probe=PERK_AND_QUALITY_GATED_DETECTION | tiers=1-2 CheapTricks / 3-4 LocksmithingLore / 5 MasterlyLockpicking | sufficientDetection=IMMEDIATE_LOCKPICK_DISARM | detectedActivation=NATIVE_OPEN_TRIGGERS_TRAP') end end
end

return {
    engineHandlers = {
        onInit = onInit,
        onFrame = onFrame,
        onSave = onSave,
        onLoad = onLoad,
    },
    eventHandlers = {
        RequiemHiddenTrapStateSync = syncTrapState,
        RequiemSecurityContextInspect = contextInspect,
        RequiemSecurityContextDisarm = contextDisarm,
    },
    interfaceName = 'RequiemHiddenTraps',
    interface = {
        isDetected = function(object)
            if not object or not object:isValid() then return false end
            local id = trapId(getTrap(object))
            return id ~= '' and isDetected(object, id)
        end,
        isKnownSafe = function(object)
            if not object or not object:isValid() then return false end
            return knownSafe[objectId(object)] == true
        end,
    },
}
