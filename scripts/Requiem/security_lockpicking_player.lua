---@omw-context player
-- Morrowind Requiem v0.96z80zd lockpicking minigame controller + borderless Sun's Dusk-style panels.
--
-- Normal Activate is intercepted by the global authority. This script performs
-- Requiem perk/tool gating, selects a sufficient lockpick from inventory without
-- requiring it to be equipped, owns the minigame UI/input, and publishes 3D
-- scene poses. The global script owns condition writes, the real native Lockpick item,
-- collision-isolated lock/tension-wrench visuals, and the unlock transaction.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local ambient = require('openmw.ambient')
local animation = require('openmw.animation')
local async = require('openmw.async')
local camera = require('openmw.camera')
local lockView = require('scripts.Requiem.security_lock_view')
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
local common = require('scripts.Requiem.guard_common')
local storage = require('openmw.storage')
local uiStyle = require('scripts.Requiem.ui_style')
local itemPicker = require('scripts.Requiem.item_picker_ui')

local Actor = types.Actor
local Item = types.Item
local Lockpick = types.Lockpick
local LOCKABLE = types.Lockable

local cfg = (((balance or {}).security or {}).overhaul or {})
local mini = cfg.minigame or {}
local TAG = '[Requiem:LockMinigame] '
local L = core.l10n('Requiem')
local lockpickSettings = storage.playerSection(common.securitySettingsGroupKey)
local CONTROLS_HELP_VERSION = 2
local WHITE_TEXTURE = ui.texture { path = 'textures/Requiem/white.png' }
local lockpickIconCache = {}

-- Lockpicking audio. The custom files are reused unchanged from
-- "Skyrim-Inspired Lockpicking" by ZimAxPlomba under its Nexus asset-use
-- permission (credit required). Success/break transient sounds below reference
-- Morrowind's own installed files and are not redistributed by Requiem.
local PICK_SOUND_FILES = {
    'Sound/Requiem/lockpicking/s1.wav',
    'Sound/Requiem/lockpicking/s2.wav',
    'Sound/Requiem/lockpicking/s3.wav',
}
local RATTLE_SOUND = 'Sound/Requiem/lockpicking/rattle1.wav'
local BREAK_SOUND = 'Sound/Fx/trans/contnr_lokd.wav'
local SUCCESS_SOUND = 'Sound/Fx/trans/chain_pul2.wav'
local lastPickSound = nil
local pickSoundCursor = 0
local successSoundPlayed = false

local function soundIsPlaying(path)
    if not path then return false end
    local ok, playing = pcall(ambient.isSoundFilePlaying, path)
    return ok and playing == true
end

local function playSound(path, volume)
    if not path then return end
    pcall(ambient.playSoundFile, path, { volume = volume or 0.5 })
end

local function stopSound(path)
    if path and soundIsPlaying(path) then pcall(ambient.stopSoundFile, path) end
end

local function stopRattleSound()
    stopSound(RATTLE_SOUND)
end

local function playPickMovementSound()
    if lastPickSound and soundIsPlaying(lastPickSound) then return end
    pickSoundCursor = (pickSoundCursor % #PICK_SOUND_FILES) + 1
    local path = PICK_SOUND_FILES[pickSoundCursor]
    playSound(path, 0.45)
    lastPickSound = path
end

local session = nil
local overlayElement = nil
local helpOverlayElement = nil
local controlsHelpActive = false
local turning = false
local lastMousePos = nil
local lastPickAngle = nil
local lockAngle = 0.0
local sweetAngle = nil
local lastRealTime = nil
local closing = false
local legacyUseTriggered = false
local blockedPressureTime = 0.0
local pendingStrainSeconds = 0.0
local strainFlushElapsed = 0.0
local blockedAttemptOccurred = false
local blockedAttemptSeverity = 1.0
local replacementPauseRemaining = 0.0
local pickDirty = false
local postCloseProbe = nil
local sceneReady = false
local sceneSettleRemaining = 0.0
local successPending = false
local successSent = false
local successHoldRemaining = 0.0
local exitAnimation = nil
local sessionDriftProbeElapsed = 0.0
local sessionDriftLastReported = 0.0
local pickAnimationPhase = nil
local pickAnimationElapsed = 0.0
local brokenPickStartPos = nil
local brokenPickStartRot = nil
local pickWasShaking = false
local initialToolInsertActive = false
local controlsHintVersion = 0
local controlHints = {}
local selectorRect = nil
local selectorRowsByRecord = {}
local selectorChoices = {}
local selectionPending = false

-- The selected lockpick is a real equipped inventory item while the minigame is
-- open. The keyway still uses a disposable world clone, so inventory/equipment
-- state no longer competes with the 3D scene visual.
local minigameEquipmentCaptured = false
local preMinigameRight = nil
local preMinigameStance = nil
local activeMinigamePick = nil
local playerLockpickLoopActive = false
local playerPickSwap = nil
local pickEquipGuardUntil = 0.0
local minigameEquipmentRestore = nil

-- z74h temporary live wrench tuning state.
local wrenchTunerRect = nil
local wrenchTuneValueProps = {}
local wrenchTune = nil

-- z71i renderer state. Match Skyrim-Inspired Lockpicking's event model:
-- capture one world-space lock anchor, move the pick only on mouse input, and
-- rotate the lock only while its angle actually changes. The view is held for this session.
local sceneAnchor = nil

local TOOL_NAME_KEYS = {
    [1] = 'SecurityToolTierApprentice',
    [2] = 'SecurityToolTierJourneyman',
    [3] = 'SecurityToolTierMaster',
    [4] = 'SecurityToolTierGrandmaster',
    [5] = 'SecurityToolTierSecretMaster',
}

local PERK_NAME_KEYS = {
    [1] = 'PerkSecurityCheapTricksName',
    [2] = 'PerkSecurityLocksmithingLoreName',
    [3] = 'PerkSecurityMasterlyLockpickingName',
}

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback or 0.0 end
    return v
end

local function localized(key, args, fallback)
    local ok, text = pcall(L, key, args or {})
    if not ok or text == nil or tostring(text) == '' then return fallback or key end
    return tostring(text)
end

local function show(key, args, fallback)
    pcall(ui.showMessage, localized(key, args, fallback))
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

local function equippedLockpick()
    local ok, item = pcall(Actor.getEquipment, self, Actor.EQUIPMENT_SLOT.CarriedRight)
    if not ok or not item or not item:isValid() then return nil end
    local okPick, yes = pcall(Lockpick.objectIsInstance, item)
    if not okPick or yes ~= true then return nil end
    return item
end

local function currentRightHand()
    local ok, item = pcall(Actor.getEquipment, self, Actor.EQUIPMENT_SLOT.CarriedRight)
    if not ok or not item or not item:isValid() then return nil end
    return item
end

local function currentStance()
    local ok, stance = pcall(Actor.getStance, self)
    if ok then return stance end
    return Actor.STANCE.Nothing
end

local function setStance(stance)
    local ok = pcall(Actor.setStance, self, stance or Actor.STANCE.Nothing)
    return ok == true
end

local function setRightHand(item)
    local okEquipment, equipment = pcall(Actor.getEquipment, self)
    if not okEquipment or type(equipment) ~= 'table' then return false end
    equipment[Actor.EQUIPMENT_SLOT.CarriedRight] = (item and item:isValid()) and item or nil
    local okSet = pcall(Actor.setEquipment, self, equipment)
    return okSet == true
end

local function captureMinigameEquipment()
    if minigameEquipmentCaptured then return end
    minigameEquipmentCaptured = true
    local traps = I.RequiemHiddenTraps
    local inspection = traps and traps.prepareLockpickPresentation and traps.prepareLockpickPresentation()
    if inspection then
        preMinigameRight, preMinigameStance = inspection.previous, inspection.stance
        minigameEquipmentRestore = nil
    elseif minigameEquipmentRestore then
        -- An immediate re-entry inherits the hand from before the first lock.
        preMinigameRight = minigameEquipmentRestore.previous
        preMinigameStance = minigameEquipmentRestore.previousStance
        minigameEquipmentRestore = nil
    else
        preMinigameRight = currentRightHand()
        preMinigameStance = currentStance()
    end
    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sPLAYER PICK CAPTURE | previous=%s | stance=%s', TAG,
            tostring(preMinigameRight and preMinigameRight.recordId or 'empty'), tostring(preMinigameStance))) end
    end
    return inspection
end

local function animatedToolView(mode)
    return mode == camera.MODE.ThirdPerson or mode == camera.MODE.Preview
end

local function showActorTool(mode)
    return mode == camera.MODE.FirstPerson or animatedToolView(mode)
end

local function equipMinigamePick(pick, reason)
    if not pick or not pick:isValid() then return false end
    local okPick, isPick = pcall(Lockpick.objectIsInstance, pick)
    if not okPick or isPick ~= true then return false end
    activeMinigamePick = pick

    -- If a weapon was equipped but sheathed before opening the minigame, clear the
    -- old right-hand slot before entering Weapon stance.  Otherwise weapon-sheathing
    -- compatibility scripts can observe the stance transition while the old weapon
    -- is still authoritative and draw that weapon instead of the selected lockpick.
    local neutralizedSheathedWeapon = false
    local visible = showActorTool(lockView.mode())
    if not visible then
        if currentStance() ~= Actor.STANCE.Nothing then setStance(Actor.STANCE.Nothing) end
    elseif reason == 'minigame-start' and preMinigameStance ~= Actor.STANCE.Weapon
        and preMinigameRight and preMinigameRight:isValid() then
        setStance(Actor.STANCE.Nothing)
        neutralizedSheathedWeapon = setRightHand(nil)
    end

    local ok = setRightHand(pick)
    local stanceChanged = false
    if visible and ok and currentStance() ~= Actor.STANCE.Weapon then
        stanceChanged = setStance(Actor.STANCE.Weapon)
    end
    -- Keep a short verification window after every physical pick swap. Some
    -- equipment/sheathing mods react one or more frames later and can otherwise
    -- put the previous weapon back into CarriedRight after Requiem has equipped
    -- the pick. The guard only reasserts the selected pick; it never touches the
    -- camera or the first-person lock scene.
    pickEquipGuardUntil = core.getRealTime() + math.max(0.0, number(mini.playerPickEquipGuardSeconds, 0.55))
    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sPLAYER PICK EQUIP | reason=%s | record=%s | ok=%s | stanceChanged=%s | neutralizedSheathed=%s | guard=%.2fs',
            TAG, tostring(reason or '?'), tostring(pick.recordId or '?'), tostring(ok), tostring(stanceChanged),
            tostring(neutralizedSheathedWeapon), math.max(0.0, pickEquipGuardUntil - core.getRealTime()))) end
    end
    return ok
end

local function maintainMinigamePickGuard(now)
    if not session or not activeMinigamePick or not activeMinigamePick:isValid() then
        pickEquipGuardUntil = 0.0
        return
    end
    if number(now, core.getRealTime()) > pickEquipGuardUntil then return end

    local current = currentRightHand()
    local mode = lockView.mode()
    local same = current ~= nil and current:isValid() and current == activeMinigamePick
    local repaired = false
    local handReady = same
    if not same then
        -- A delayed equipment repair must not replay the first-person swap.
        if mode ~= camera.MODE.FirstPerson and currentStance() ~= Actor.STANCE.Nothing then
            setStance(Actor.STANCE.Nothing)
        end
        handReady = setRightHand(activeMinigamePick)
        repaired = handReady
    end
    -- Never enter Weapon stance with an empty/stale hand: that would render fists
    -- or redraw the wrong weapon if an equipment swap happened to fail.
    local wantedStance = showActorTool(mode) and Actor.STANCE.Weapon or Actor.STANCE.Nothing
    if handReady and currentStance() ~= wantedStance then
        setStance(wantedStance)
        repaired = true
    end
    if repaired and cfg.debugLogging ~= false then
        local after = currentRightHand()
        if requiemDebugEnabled() then print(string.format('%sPLAYER PICK GUARD | selected=%s | before=%s | after=%s | stance=%s', TAG,
            tostring(activeMinigamePick.recordId or '?'), tostring(current and current.recordId or 'empty'),
            tostring(after and after.recordId or 'empty'), tostring(currentStance()))) end
    end
end

local function stopLockpickLoop(reason)
    if playerLockpickLoopActive then
        pcall(animation.cancel, self, 'pickprobe')
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(string.format('%sPLAYER PICK LOOP STOP | reason=%s', TAG, tostring(reason or '?'))) end
        end
    end
    playerLockpickLoopActive = false
end

local function updateLockpickLoop(reason)
    if mini.playerLockpickAnimationEnabled == false or not session or not sceneReady
        or closing or exitAnimation ~= nil or pickAnimationPhase ~= nil or selectionPending then
        stopLockpickLoop(reason or 'inactive')
        return false
    end

    if not animatedToolView(lockView.mode()) then
        stopLockpickLoop('view')
        return false
    end

    if animation.isPlaying(self, 'pickprobe') then
        -- A native tool animation can still be finishing its draw. Do not
        -- adopt, retime or later cancel a group started by someone else.
        return playerLockpickLoopActive
    end
    playerLockpickLoopActive = false
    if not animation.hasGroup(self, 'pickprobe') then return false end
    local speed = math.max(0.05, number(mini.playerLockpickAnimationSpeed, 0.32))
    local options = {
        loops = math.max(100, math.floor(number(mini.playerLockpickAnimationLoops, 100000))),
        priority = animation.PRIORITY.Block,
        blendMask = animation.BLEND_MASK.UpperBody,
        autoDisable = false,
        speed = speed,
        startKey = 'start',
        stopKey = 'stop',
        forceLoop = true,
    }
    local ok, err
    if I.AnimationController and type(I.AnimationController.playBlendedAnimation) == 'function' then
        ok, err = pcall(I.AnimationController.playBlendedAnimation, 'pickprobe', options)
    else
        ok, err = pcall(animation.playBlended, self, 'pickprobe', options)
    end
    playerLockpickLoopActive = ok == true
    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sPLAYER PICK LOOP START | reason=%s | view=third | speed=%.2f | ok=%s%s',
            TAG, tostring(reason or '?'), speed, tostring(ok), ok and '' or (' | '..tostring(err)))) end
    end
    return ok == true
end

local function finishMinigameEquipmentRestore(label)
    local restore = minigameEquipmentRestore
    if not restore then return end
    local right = currentRightHand()
    local stance = currentStance()
    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sPLAYER PICK RESTORE END | reason=%s | finish=%s | expected=%s stance=%s | actual=%s stance=%s',
            TAG, tostring(restore.reason or '?'), tostring(label or 'ok'),
            tostring(restore.previousName or '<empty>'), tostring(restore.previousStance),
            tostring(right and right.recordId or '<empty>'), tostring(stance))) end
    end
    minigameEquipmentRestore = nil
end

local function clearPlayerPickSwap()
    if playerPickSwap and playerPickSwap.armOnly and playerPickSwap.phase ~= 'await-ready' then
        animation.cancel(self, 'pickprobe')
    end
    playerPickSwap = nil
end

local function restoreMinigameEquipment(reason)
    pickEquipGuardUntil = 0.0
    clearPlayerPickSwap()
    stopLockpickLoop('equipment-restore')
    if minigameEquipmentRestore then return end
    if not minigameEquipmentCaptured then return end

    local previous = preMinigameRight
    local previousStance = preMinigameStance or Actor.STANCE.Nothing
    if previous and not previous:isValid() then
        previous = nil
        if previousStance == Actor.STANCE.Weapon then previousStance = Actor.STANCE.Nothing end
    end
    local previousName = '<empty>'
    if previous and previous:isValid() then previousName = tostring(previous.recordId or '?') end

    -- Clear session ownership immediately, but do not teleport the previous item
    -- into the still-drawn hand. First let OpenMW *really* reach Nothing stance
    -- with the lockpick still authoritative; only then restore the old equipment.
    minigameEquipmentCaptured = false
    preMinigameRight = nil
    preMinigameStance = nil
    activeMinigamePick = nil

    local now = core.getRealTime()
    minigameEquipmentRestore = {
        stow = require('scripts.Requiem.security_tool_holster').beginToolStow(false),
        reason = tostring(reason or '?'),
        previous = previous,
        previousName = previousName,
        previousStance = previousStance,
        phase = 'sheathe-current',
        started = now,
        phaseStarted = now,
        retryAt = now,
    }
    setStance(Actor.STANCE.Nothing)
    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sPLAYER PICK RESTORE BEGIN | reason=%s | previous=%s | stance=%s',
            TAG, tostring(reason or '?'), previousName, tostring(previousStance))) end
    end
end

local function updateMinigameEquipmentRestore(now)
    local restore = minigameEquipmentRestore
    if not restore then return false end
    now = number(now, core.getRealTime())

    if restore.phase == 'sheathe-current' and restore.stow then
        if require('scripts.Requiem.security_tool_holster').waiting(restore.stow) then return true end
        require('scripts.Requiem.security_tool_holster').release(restore.stow)
        restore.stow = nil
        -- An advancing put-away clip owns the hand even beyond the ordinary
        -- restore watchdog. Give equipment submission its own budget afterward.
        restore.started = now
    end

    local timeout = math.max(0.5, number(mini.playerLockpickRestoreTimeoutSeconds, 3.0))
    if now - restore.started >= timeout then
        local previous = restore.previous
        if previous and not previous:isValid() then
            previous = nil
            if restore.previousStance == Actor.STANCE.Weapon then restore.previousStance = Actor.STANCE.Nothing end
        end
        setRightHand(previous)
        setStance(restore.previousStance)
        finishMinigameEquipmentRestore('timeout-fallback')
        return false
    end

    local retry = math.max(0.02, number(mini.playerLockpickRestoreRetryIntervalSeconds, 0.15))

    if restore.phase == 'sheathe-current' then
        if currentStance() ~= Actor.STANCE.Nothing then
            if now >= restore.retryAt then
                setStance(Actor.STANCE.Nothing)
                restore.retryAt = now + retry
            end
            return true
        end
        restore.phase = 'equip-previous'
        restore.phaseStarted = now
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(string.format('%sPLAYER PICK RESTORE SHEATHED | previous=%s', TAG, restore.previousName)) end
        end
        return true
    end

    if restore.phase == 'equip-previous' then
        local previous = restore.previous
        if previous and not previous:isValid() then
            previous = nil
            restore.previous = nil
            restore.previousName = '<empty>'
            if restore.previousStance == Actor.STANCE.Weapon then restore.previousStance = Actor.STANCE.Nothing end
        end
        local ok = setRightHand(previous)
        restore.phase = 'post-equip'
        restore.phaseStarted = now
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(string.format('%sPLAYER PICK RESTORE EQUIP | previous=%s | ok=%s | targetStance=%s',
                TAG, restore.previousName, tostring(ok), tostring(restore.previousStance))) end
        end
        return true
    end

    if restore.phase == 'post-equip' then
        local settle = math.max(0.0, number(mini.playerLockpickRestoreEquipSettleSeconds, 0.05))
        if now - restore.phaseStarted < settle then return true end
        if restore.previousStance == Actor.STANCE.Nothing then
            setStance(Actor.STANCE.Nothing)
            finishMinigameEquipmentRestore('sheathed')
            return false
        end
        setStance(restore.previousStance)
        restore.phase = 'restore-stance'
        restore.phaseStarted = now
        restore.retryAt = now + retry
        return true
    end

    if restore.phase == 'restore-stance' then
        if currentStance() == restore.previousStance then
            finishMinigameEquipmentRestore('stance-restored')
            return false
        end
        if now >= restore.retryAt then
            setStance(restore.previousStance)
            restore.retryAt = now + retry
            if cfg.debugLogging ~= false then
                if requiemDebugEnabled() then print(string.format('%sPLAYER PICK RESTORE STANCE RETRY | target=%s | current=%s',
                    TAG, tostring(restore.previousStance), tostring(currentStance()))) end
            end
        end
        return true
    end

    finishMinigameEquipmentRestore('unknown-phase')
    return false
end

local function aimedLockedObject()
    if not self:isActive() then return nil, nil end
    local ok, from, direction = pcall(lockView.ray)
    if not ok then return nil, nil end
    local activateDist = number(core.getGMST('iMaxActivateDist'), 192.0)
    local cameraExtra = 0.0
    local okMode, mode = pcall(camera.getMode)
    if okMode and mode ~= camera.MODE.FirstPerson then
        local okDist, thirdDist = pcall(camera.getThirdPersonDistance)
        if okDist then cameraExtra = math.max(0.0, number(thirdDist, 0.0)) end
    end
    local to = from + direction * math.max(1.0, activateDist + cameraExtra)
    local okRay, result = pcall(nearby.castRenderingRay, from, to, { ignore = self.object })
    if not okRay or not result or not result.hitObject then return nil, nil end
    local object = result.hitObject
    local okLockable, yes = pcall(LOCKABLE.objectIsInstance, object)
    if not okLockable or yes ~= true then return nil, nil end
    local okLocked, locked = pcall(LOCKABLE.isLocked, object)
    if not okLocked or locked ~= true then return nil, nil end
    local okLevel, level = pcall(LOCKABLE.getLockLevel, object)
    if not okLevel then return nil, nil end
    return object, number(level, 0.0)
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
    if perks and type(perks.getSecurityStatus) == 'function' then
        local ok, status = pcall(perks.getSecurityStatus)
        if ok and type(status) == 'table' then return status end
    end
    return {}
end

local function pickInfo(pick)
    if not pick or not pick:isValid() then return nil end
    local okRecord, record = pcall(Lockpick.record, pick)
    if not okRecord or not record then return nil end
    local maxCondition = math.max(0.0, number(record.maxCondition, 0.0))
    local condition = maxCondition
    local okData, data = pcall(Item.itemData, pick)
    if okData and data and tonumber(data.condition) ~= nil and tonumber(data.condition) >= 0 then
        condition = tonumber(data.condition)
    end
    return {
        object = pick,
        record = record,
        recordId = tostring(record.id or pick.recordId or ''),
        name = tostring(record.name or record.id or pick.recordId or ''),
        icon = tostring(record.icon or ''),
        count = math.max(1, math.floor(number(pick.count, 1))),
        quality = number(record.quality, 0.0),
        condition = math.max(0.0, condition),
        maxCondition = maxCondition,
        toolTier = rules.toolTier('lockpick', record.quality),
        skeletonKey = rules.isSkeletonKey(record.id or pick.recordId),
    }
end

local function lockpickAutoMode()
    if not lockpickSettings then return common.lockpickAutoBestValue end
    local value = lockpickSettings:get(common.lockpickAutoModeSettingKey)
    if value == common.lockpickAutoWeakestValue
        or value == common.lockpickAutoManualValue
        or value == common.lockpickAutoBestValue
    then
        return value
    end
    return common.lockpickAutoBestValue
end

local function chooseTool(requiredTier, allowSkeleton)
    local owner = I.RequiemEquipmentCompatibility
    local equipped = pickInfo(owner and owner.getSelectedTool and owner.getSelectedTool('lockpick') or equippedLockpick())
    if equipped and equipped.condition <= 0.0001 then equipped = nil end

    local okInv, inventory = pcall(Actor.inventory, self)
    if not okInv or not inventory then return equipped, nil, nil, nil end
    local okAll, all = pcall(inventory.getAll, inventory, Lockpick)
    if not okAll or all == nil then return equipped, nil, nil, nil end

    local weakest = nil
    local best = nil
    local skeleton = nil
    local seen = 0

    for _, pick in pairs(all) do
        seen = seen + 1
        local info = pickInfo(pick)
        if info and info.condition > 0.0001 then
            if info.skeletonKey then
                if not skeleton
                    or info.quality > skeleton.quality + 1e-6
                    or (math.abs(info.quality - skeleton.quality) <= 1e-6 and info.condition < skeleton.condition)
                then
                    skeleton = info
                end
            elseif info.toolTier >= requiredTier then
                -- "Weakest sufficient" preserves stronger grades for later.
                if not weakest
                    or info.toolTier < weakest.toolTier
                    or (info.toolTier == weakest.toolTier and info.quality < weakest.quality - 1e-6)
                    or (info.toolTier == weakest.toolTier
                        and math.abs(info.quality - weakest.quality) <= 1e-6
                        and info.condition < weakest.condition)
                then
                    weakest = info
                end

                -- "Best available" deliberately spends the strongest grade first.
                -- Quality is the durability divisor in Requiem's strain formula, so
                -- a higher-quality pick is genuinely harder to break under pressure.
                if not best
                    or info.toolTier > best.toolTier
                    or (info.toolTier == best.toolTier and info.quality > best.quality + 1e-6)
                    or (info.toolTier == best.toolTier
                        and math.abs(info.quality - best.quality) <= 1e-6
                        and info.condition < best.condition)
                then
                    best = info
                end
            end
        end
    end

    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format(
            '%sTOOL SCAN | getAllType=%s | seen=%d | requiredTier=%d | equipped=%s | weakest=%s | best=%s | skeleton=%s | autoMode=%s',
            TAG, type(all), seen, tonumber(requiredTier) or 0,
            tostring(equipped and equipped.recordId or 'none'),
            tostring(weakest and weakest.recordId or 'none'),
            tostring(best and best.recordId or 'none'),
            tostring(skeleton and skeleton.recordId or 'none'),
            tostring(lockpickAutoMode())
        )) end
    end

    return equipped, weakest, best, (allowSkeleton and skeleton or nil)
end

local function textureForLockpickIcon(path)
    path = tostring(path or '')
    if path == '' then return WHITE_TEXTURE end
    if lockpickIconCache[path] then return lockpickIconCache[path] end
    local ok, resource = pcall(ui.texture, { path = path })
    if not ok or not resource then return WHITE_TEXTURE end
    lockpickIconCache[path] = resource
    return resource
end

local function availableLockpickChoices(requiredTier)
    local grouped = {}
    local order = {}

    local function merge(info, extraCount)
        if not info or info.condition <= 0.0001 then return end
        if not info.skeletonKey and session and session.normalAllowed == false then return end
        if not info.skeletonKey and info.toolTier < requiredTier then return end
        local id = tostring(info.recordId or '')
        if id == '' then return end
        local count = math.max(1, math.floor(number(extraCount or info.count, 1)))
        local row = grouped[id]
        if not row then
            row = {
                recordId = id,
                name = tostring(info.name or id),
                icon = tostring(info.icon or ''),
                quality = number(info.quality, 0.0),
                condition = number(info.condition, 0.0),
                maxCondition = number(info.maxCondition, 0.0),
                toolTier = math.floor(number(info.toolTier, 0)),
                skeletonKey = info.skeletonKey == true,
                count = count,
            }
            grouped[id] = row
            order[#order + 1] = row
        else
            row.count = row.count + count
            -- For identical lockpicks, the most worn usable copy is the one that
            -- Requiem will consume first. Show that condition in the selector.
            if info.condition < row.condition then row.condition = info.condition end
        end
    end

    local okInv, inventory = pcall(Actor.inventory, self)
    if okInv and inventory then
        local okAll, all = pcall(inventory.getAll, inventory, Lockpick)
        if okAll and all ~= nil then
            for _, pick in pairs(all) do merge(pickInfo(pick)) end
        end
    end

    -- The currently active pick has been moved out of inventory for the 3D visual,
    -- so add it back to the catalogue explicitly.
    if session and session.recordId and session.recordId ~= '' then
        merge({
            recordId = session.recordId,
            name = session.toolName,
            icon = session.icon,
            quality = session.quality,
            condition = session.condition,
            maxCondition = session.maxCondition,
            toolTier = session.toolTier or requiredTier,
            skeletonKey = session.skeletonKey == true,
            count = 1,
        }, 1)
    end

    table.sort(order, function(a, b)
        if a.skeletonKey ~= b.skeletonKey then return a.skeletonKey ~= true end
        if a.toolTier ~= b.toolTier then return a.toolTier < b.toolTier end
        if math.abs(a.quality - b.quality) > 1e-6 then return a.quality < b.quality end
        return a.name < b.name
    end)
    return order
end

local function pointInsideSelector(pos)
    if not selectorRect or not pos then return false end
    return pos.x >= selectorRect.x and pos.x <= selectorRect.x + selectorRect.w
        and pos.y >= selectorRect.y and pos.y <= selectorRect.y + selectorRect.h
end

local function requestLockpickSelection(recordId)
    if not session or closing or selectionPending or controlsHelpActive then return end
    recordId = tostring(recordId or '')
    if recordId == '' or recordId == session.recordId then return end
    if turning or pickAnimationPhase ~= nil or successPending == true or not sceneReady then return end
    -- Do not swap a physical tool while the tension wrench is still returning.
    if lockAngle > math.rad(1.0) then
        show('SecurityPickSelectorWaitReset', nil, 'Release the lock and wait for it to return before changing lockpicks.')
        return
    end
    selectionPending = true
    core.sendGlobalEvent('RequiemSecurityMinigameSelectTool', {
        player = self.object,
        token = session.token,
        recordId = recordId,
    })
    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sSELECTOR REQUEST | token=%d | current=%s | requested=%s',
            TAG, session.token, tostring(session.recordId), recordId)) end
    end
end

local function screenSize()
    local index = ui.layers.indexOf('Windows')
    if index then
        local layer = ui.layers[index]
        if layer and layer.size then return layer.size end
    end
    return util.vector2(1920, 1080)
end

local function rotationFromTo(from, to)
    from = from:normalize()
    to = to:normalize()
    local dot = math.max(-1.0, math.min(1.0, from:dot(to)))
    if dot > 0.999999 then return util.transform.identity end
    if dot < -0.999999 then
        return util.transform.rotate(math.pi, util.vector3(0, 0, 1))
    end
    local axis = from:cross(to)
    if axis:length() <= 0.000001 then return util.transform.identity end
    return util.transform.rotate(math.acos(dot), axis:normalize())
end

local function captureSceneAnchor()
    local cameraPos, lookVec = lockView.sceneRay()

    local right = lookVec:cross(util.vector3(0, 0, 1))
    if right:length() <= 0.0001 then right = util.vector3(1, 0, 0) end
    right = right:normalize()
    local up = right:cross(lookVec)
    if up:length() <= 0.0001 then up = util.vector3(0, 0, 1) end
    up = up:normalize()

    -- z71o: fully constrain the lock-face orientation.  rotationFromTo alone
    -- aligns local +Y to the camera but leaves one roll degree of freedom, so
    -- the keyway could appear at a different screen angle on each activation.
    -- First face the lock toward the camera, then twist only around that face
    -- normal until local +Z matches our stable screen/world-up projection.
    local localFront = util.vector3(0, 1, 0)
    local localUp = util.vector3(0, 0, 1)
    local faceNormal = lookVec * -1.0
    local faceRotation = rotationFromTo(localFront, faceNormal)
    local currentUp = faceRotation * localUp
    local upDot = math.max(-1.0, math.min(1.0, currentUp:dot(up)))
    local rollCross = currentUp:cross(up)
    local rollAngle = math.atan2(faceNormal:dot(rollCross), upDot)
    faceRotation = util.transform.rotate(rollAngle, faceNormal) * faceRotation

    local cameraMode = lockView.mode()
    local baseDistance = math.max(1.0, number(mini.sceneDistance, 20.0))
    local sceneDistance = baseDistance
    local visualScale = 1.0
    if cameraMode ~= camera.MODE.FirstPerson then
        -- z71r: A 20-unit camera-space scene sits inside OpenMW's close third-person
        -- camera zone and could disappear. Place it farther down the ray of
        -- the original view and scale it by
        -- the same factor so its apparent screen size remains unchanged.
        sceneDistance = math.max(baseDistance, number(mini.thirdPersonSceneDistance, 45.0))
        visualScale = sceneDistance / baseDistance
    end
    local basePickDistance = math.max(1.0, number(mini.pickPlaneDistance, 13.0))
    if session and session.skeletonKey then
        basePickDistance = math.max(1.0, number(mini.skeletonPickPlaneDistance, 14.40))
    end
    local pickDistance = basePickDistance * visualScale

    sceneAnchor = {
        cameraPos = cameraPos,
        cameraMode = cameraMode,
        lookVec = lookVec,
        right = right,
        up = up,
        faceRotation = faceRotation,
        visualScale = visualScale,
        sceneDistance = sceneDistance,
        pickDistance = pickDistance,
        center = cameraPos + lookVec * sceneDistance,
        pickPlane = cameraPos + lookVec * pickDistance,
    }
    if cfg.debugLogging ~= false then
        local playerDistance = (cameraPos - self.position):length()
        if requiemDebugEnabled() then print(string.format('%sSCENE ANCHOR | cameraMode=%s | cameraPlayerDistance=%.2f | lockDistance=%.2f | pickDistance=%.2f | sceneScale=%.2f',
            TAG, tostring(cameraMode), playerDistance, sceneDistance, pickDistance, visualScale)) end
    end
end

local function sceneBaseTransform(angle)
    if not sceneAnchor then captureSceneAnchor() end
    local transform = sceneAnchor.faceRotation
    if angle ~= nil then transform = transform * util.transform.rotateY(angle) end
    return transform
end

local function lockFacePoint(localOffset, angle)
    if not sceneAnchor then captureSceneAnchor() end
    local base = sceneAnchor.center
    local rot = sceneBaseTransform(angle)
    local scale = math.max(0.1, number(sceneAnchor.visualScale, 1.0))
    local offset = localOffset or util.vector3(0, 0, 0)
    return base + rot * util.vector3(offset.x * scale, offset.y * scale, offset.z * scale)
end

local function pickOrbitCenter()
    return lockFacePoint(util.vector3(
        number(mini.pickOrbitLocalOffsetX, 0.0),
        number(mini.pickOrbitLocalOffsetY, 0.0),
        number(mini.pickOrbitLocalOffsetZ, 1.02)
    ), 0)
end

local function currentPickRecordId()
    if session and session.record and session.record.id then
        return string.lower(tostring(session.record.id))
    end
    return ''
end

local function pickVisualTuning()
    local recordId = currentPickRecordId()
    local seatDepth = number(mini.pickSeatDepth, 0.55)
    local faceInsertion = number(mini.pickFaceInsertionDepth, 2.75)
    if session and session.skeletonKey then
        seatDepth = number(mini.skeletonPickSeatDepth, 0.70)
        faceInsertion = number(mini.skeletonPickFaceInsertionDepth, 2.95)
    elseif recordId == 'pick_secretmaster' then
        -- Secret Master's Lockpick uses a different native mesh/pivot than the
        -- ordinary picks, so keep it slightly smaller and seat it a bit deeper.
        seatDepth = number(mini.secretMasterPickSeatDepth, 0.95)
        faceInsertion = number(mini.secretMasterPickFaceInsertionDepth, 3.10)
    end
    return seatDepth, faceInsertion
end

local function ensureWrenchTune()
    if wrenchTune then return wrenchTune end
    wrenchTune = {
        x = number(mini.wrenchLocalOffsetX, 1.60),
        y = number(mini.wrenchLocalOffsetY, 2.15),
        z = number(mini.wrenchLocalOffsetZ, -0.82),
        yaw = number(mini.wrenchVisualAngleOffsetDegrees, -22.0),
        depth = 0.0,
        roll = number(mini.wrenchVisualFaceDegrees, -105.0),
        seat = number(mini.wrenchInsertSeatDepth, -0.05),
    }
    return wrenchTune
end

local function logWrenchTune(reason)
    local t = ensureWrenchTune()
    if requiemDebugEnabled() then print(string.format(
        '%sWRENCH TUNE | reason=%s | x=%.3f | y=%.3f | z=%.3f | yaw=%.2f | depth=%.2f | roll=%.2f | seat=%.3f',
        TAG, tostring(reason or 'state'),
        t.x, t.y, t.z, t.yaw, t.depth, t.roll, t.seat
    )) end
end

local function pointInsideWrenchTuner(pos)
    if not wrenchTunerRect or not pos then return false end
    return pos.x >= wrenchTunerRect.x and pos.x <= wrenchTunerRect.x + wrenchTunerRect.w
        and pos.y >= wrenchTunerRect.y and pos.y <= wrenchTunerRect.y + wrenchTunerRect.h
end

local function lockScenePose(angle)
    if not sceneAnchor then captureSceneAnchor() end
    local lookVec = sceneAnchor.lookVec
    local center = sceneAnchor.center
    local visualScale = math.max(0.1, number(sceneAnchor.visualScale, 1.0))
    local casePos = center + lookVec * (number(mini.sceneCaseDepthOffset, 0.70) * visualScale)
    local lockPos = center
    local rotorRot = sceneBaseTransform(angle or 0)
    -- z71x: the vanilla knife mesh is ~7 world units long at scale 0.34.
    -- Keep its object origin about half that length to the left of the lower
    -- keyway; because rotation and position share the same rotor transform,
    -- the metal tip stays pinned to the lower slot while the handle turns.
    local wt = ensureWrenchTune()
    local wrenchLocalOffset = util.vector3(
        wt.x * visualScale,
        wt.y * visualScale,
        wt.z * visualScale
    )
    local wrenchPos = center + rotorRot * wrenchLocalOffset
    -- z74f: the Wooden Knife model's working axis is local +X.
    -- In z74e we only rotated it around Y/X, which never gave local +X any
    -- face-normal component, so the knife stayed parallel to the lock plate.
    --
    -- Match the lockpick's insertion inclination directly: the pick sits on a
    -- radius around the chamber and points from its visual plane back toward
    -- the keyway centre. atan2(depth, radius) is therefore the exact tilt from
    -- the face plane used by the current lockpick geometry.
    local pickPlaneDepth = math.max(0.05, sceneAnchor.sceneDistance - sceneAnchor.pickDistance)
    -- The third-person scene is a uniformly scaled copy of the first-person
    -- scene. Scale the orbit radius used by the inclination calculation too;
    -- otherwise only the depth grows (4 -> 9 at 2.25x) while the radius stays
    -- 2.65, changing the knife angle and pulling its tip out of the keyway.
    local pickOrbitRadius = math.max(0.05, number(mini.pickRadius, 2.65) * visualScale)
    -- z74g: on the vanilla Wooden Knife the pointed tip is on local -X,
    -- not +X. z74f aimed +X into the lock, which therefore made the actual
    -- blade tip point back toward the camera. Flip the long axis by 180 deg:
    -- +X now points outward and the real tip (-X) points into the keyway.
    local wrenchDepthAngle = math.pi - math.atan2(pickPlaneDepth, pickOrbitRadius)
        + math.rad(wt.depth)

    local wrenchRot = rotorRot
        * util.transform.rotateY(math.rad(wt.yaw))
        * util.transform.rotateZ(wrenchDepthAngle)
        * util.transform.rotateX(math.rad(wt.roll))
    -- Push the native knife deeper into the lower keyway so it reads as inserted,
    -- not simply overlaid on the faceplate. The knife points mostly along local X,
    -- so move it forward along its own axis after rotation.
    local insertDepth = wt.seat * visualScale
    -- The real knife tip is local -X, so seating/insertion must advance along
    -- -X as well. This keeps the tip buried in the aperture instead of pulling
    -- the handle through the lock face.
    wrenchPos = wrenchPos + (wrenchRot * util.vector3(-insertDepth, 0, 0))
    -- z72c: the custom DAE lies mostly in the face plane, so pushing only along
    -- its own X axis cannot visually bury it in the lower slot. Add a dedicated
    -- face-normal insertion toward negative local Y so the rotor aperture can
    -- occlude the tip and lower leg naturally.
    local faceInsertion = number(mini.wrenchFaceInsertionDepth, 0.72) * visualScale
    wrenchPos = wrenchPos + sceneAnchor.faceRotation * util.vector3(0, -faceInsertion, 0)
    return casePos, sceneBaseTransform(0), lockPos, rotorRot, wrenchPos, wrenchRot
end

local function pickPose(mousePos, rotorAngle)
    local size = screenSize()
    mousePos = mousePos or util.vector2(size.x * 0.5, size.y * 0.25)
    if not sceneAnchor then captureSceneAnchor() end

    local mouseDir = mousePos - util.vector2(size.x * 0.5, size.y * 0.5)
    local camDir = sceneAnchor.right * -mouseDir.x + sceneAnchor.up * -mouseDir.y
    if camDir:length() <= 0.0001 then camDir = sceneAnchor.up end
    camDir = camDir:normalize()

    local angle = math.atan2(camDir:dot(sceneAnchor.up), camDir:dot(sceneAnchor.right))
    if angle < 0 then angle = angle + (2 * math.pi) end
    if angle > math.pi then
        if lastPickAngle ~= nil then angle = lastPickAngle else angle = math.pi * 0.5 end
    end
    angle = math.max(0.0, math.min(math.pi, angle))
    lastPickAngle = angle

    -- z71x: define the pick entirely in the lock's local coordinate system.
    -- Local +Y points from the lock toward the camera. The pick origin sits on
    -- the upper semicircle and in front of the lock; its native +Y axis is then
    -- aimed back into the circular chamber. This removes the accidental world-
    -- axis roll that made the Skeleton Key appear sideways.
    local visualScale = math.max(0.1, number(sceneAnchor.visualScale, 1.0))
    local radius = number(mini.pickRadius, 2.65) * visualScale
    local depth = math.max(0.05, sceneAnchor.sceneDistance - sceneAnchor.pickDistance)
    local centerLocal = util.vector3(
        number(mini.pickOrbitLocalOffsetX, 0.0) * visualScale,
        number(mini.pickOrbitLocalOffsetY, 0.0) * visualScale,
        number(mini.pickOrbitLocalOffsetZ, 0.0) * visualScale
    )
    local radial = util.vector3(
        math.cos(angle) * radius,
        depth,
        math.sin(angle) * radius
    )
    local originLocal = centerLocal + radial
    local directionLocal = centerLocal - originLocal
    if directionLocal:length() <= 0.0001 then directionLocal = util.vector3(0, -1, 0) end
    directionLocal = directionLocal:normalize()

    local modelForward = util.vector3(0, 1, 0)
    local modelNormal = util.vector3(0, 0, 1)
    local localRotation = rotationFromTo(modelForward, directionLocal)

    -- Twist around the pick's own working axis so the broad face of native flat
    -- pick/key models is shown toward the camera as much as geometry permits.
    local cameraFacingLocal = util.vector3(0, 1, 0)
    local desiredNormal = cameraFacingLocal - directionLocal * cameraFacingLocal:dot(directionLocal)
    if desiredNormal:length() <= 0.0001 then
        desiredNormal = util.vector3(0, 0, 1) - directionLocal * directionLocal.z
    end
    if desiredNormal:length() > 0.0001 then
        desiredNormal = desiredNormal:normalize()
        local currentNormal = localRotation * modelNormal
        local normalDot = math.max(-1.0, math.min(1.0, currentNormal:dot(desiredNormal)))
        local normalCross = currentNormal:cross(desiredNormal)
        local rollAngle = math.atan2(directionLocal:dot(normalCross), normalDot)
        localRotation = util.transform.rotate(rollAngle, directionLocal) * localRotation
    end

    -- z74o: the player only turns the tension knife. The lockpick is merely
    -- held in place: its handle/root stays almost fixed in camera/lock-face
    -- space while the point where it enters the keyway follows the rotating
    -- cylinder. Aim the pick's working axis from that fixed handle anchor to
    -- the rotating chamber target instead of rigidly carrying the entire pick
    -- with the rotor.
    local rotorLocal = util.transform.rotateY(number(rotorAngle, 0.0))
    local targetLocal = rotorLocal * centerLocal
    local anchoredDirectionLocal = targetLocal - originLocal
    if anchoredDirectionLocal:length() <= 0.0001 then anchoredDirectionLocal = directionLocal end
    anchoredDirectionLocal = anchoredDirectionLocal:normalize()

    local anchoredLocalRotation = rotationFromTo(modelForward, anchoredDirectionLocal)

    -- Keep the broad face readable while the tip tracks the moving keyway.
    -- Recompute roll around the NEW working axis; this is the same camera-facing
    -- rule used above, but without rotating the handle around the cylinder.
    local anchoredDesiredNormal = cameraFacingLocal
        - anchoredDirectionLocal * cameraFacingLocal:dot(anchoredDirectionLocal)
    if anchoredDesiredNormal:length() <= 0.0001 then
        anchoredDesiredNormal = util.vector3(0, 0, 1)
            - anchoredDirectionLocal * anchoredDirectionLocal.z
    end
    if anchoredDesiredNormal:length() > 0.0001 then
        anchoredDesiredNormal = anchoredDesiredNormal:normalize()
        local anchoredCurrentNormal = anchoredLocalRotation * modelNormal
        local anchoredNormalDot = math.max(-1.0, math.min(1.0, anchoredCurrentNormal:dot(anchoredDesiredNormal)))
        local anchoredNormalCross = anchoredCurrentNormal:cross(anchoredDesiredNormal)
        local anchoredRollAngle = math.atan2(anchoredDirectionLocal:dot(anchoredNormalCross), anchoredNormalDot)
        anchoredLocalRotation = util.transform.rotate(anchoredRollAngle, anchoredDirectionLocal) * anchoredLocalRotation
    end

    local spawnPos = sceneAnchor.center + sceneAnchor.faceRotation * originLocal
    local rotation = sceneAnchor.faceRotation * anchoredLocalRotation

    -- z72c: z72b over-corrected by moving the whole pick only along the face
    -- normal. Use a hybrid seat again: advance along the pick's own working axis
    -- so meshes with different pivots still aim into the chamber, then add a
    -- smaller perpendicular bury so the rotor face actually occludes the shaft.
    local seatDepth, faceInsertion = pickVisualTuning()
    spawnPos = spawnPos + (rotation * util.vector3(0, seatDepth * visualScale, 0))
    spawnPos = spawnPos + sceneAnchor.faceRotation * util.vector3(0, -faceInsertion * visualScale, 0)
    return spawnPos, rotation, angle
end

local function clamp01(v)
    return math.max(0.0, math.min(1.0, number(v, 0.0)))
end

local function smoothStep01(v)
    v = clamp01(v)
    return v * v * (3.0 - 2.0 * v)
end

local function pickInsertionPose(progress)
    if not sceneAnchor then captureSceneAnchor() end
    local finalPos, finalRot, angle = pickPose(lastMousePos, lockAngle)
    local eased = smoothStep01(progress)
    local distance = math.max(0.0, number(mini.pickInsertDistance, 2.60)) * math.max(0.1, number(sceneAnchor.visualScale, 1.0))

    -- z74l: retract the pick along its OWN working axis, then slide it forward
    -- through the keyway. Native lockpick meshes use local +Y as the working
    -- direction after pickPose() has aimed them at the chamber centre. Moving
    -- along that same axis means the tip enters the aperture first instead of
    -- the already-angled shaft sweeping sideways through the lock face.
    local retract = finalRot * util.vector3(0, -distance * (1.0 - eased), 0)
    local pos = finalPos + retract
    return pos, finalRot, angle
end

local function wrenchInsertionPose(progress)
    if not sceneAnchor then captureSceneAnchor() end
    local _, _, _, _, finalPos, finalRot = lockScenePose(lockAngle)
    local eased = smoothStep01(progress)
    local distance = math.max(0.0, number(mini.wrenchInsertDistance, 2.70)) * math.max(0.1, number(sceneAnchor.visualScale, 1.0))

    -- z74m: keep the z74k final pose, but reverse only the knife's insertion
    -- travel. In z74l the chosen sign made the visible motion run outward from
    -- the keyway. Starting on the opposite side of the final pose makes the
    -- animation travel inward along the same blade axis.
    local retract = finalRot * util.vector3(-distance * (1.0 - eased), 0, 0)
    local pos = finalPos + retract
    return pos, finalRot
end

local function publishInitialScene(pickInsertProgress, wrenchInsertProgress)
    if not session then return end
    if not sceneAnchor then captureSceneAnchor() end
    local casePos, caseRot, lockPos, lockRot, wrenchPos, wrenchRot = lockScenePose(lockAngle)
    local pickPos, pickRot
    if pickInsertProgress ~= nil then
        pickPos, pickRot = pickInsertionPose(pickInsertProgress)
    else
        pickPos, pickRot = pickPose(lastMousePos, lockAngle)
    end
    if wrenchInsertProgress ~= nil then
        wrenchPos, wrenchRot = wrenchInsertionPose(wrenchInsertProgress)
    end
    core.sendGlobalEvent('RequiemSecurityMinigameScenePose', {
        player = self.object,
        token = session.token,
        sceneScale = math.max(0.1, number(sceneAnchor.visualScale, 1.0)),
        casePos = casePos,
        caseRot = caseRot,
        lockPos = lockPos,
        lockRot = lockRot,
        wrenchPos = wrenchPos,
        wrenchRot = wrenchRot,
        pickPos = pickPos,
        pickRot = pickRot,
    })
end

local function publishInitialToolInsertionPose(pickProgress, wrenchProgress)
    publishInitialScene(pickProgress, wrenchProgress)
end

local function publishPickPose()
    if not session then return end
    if not sceneAnchor then captureSceneAnchor() end
    local pickPos, pickRot = pickPose(lastMousePos, lockAngle)
    core.sendGlobalEvent('RequiemSecurityMinigameScenePose', {
        player = self.object,
        token = session.token,
        pickPos = pickPos,
        pickRot = pickRot,
    })
end

local function publishPickInsertionPose(progress)
    if not session then return end
    if not sceneAnchor then captureSceneAnchor() end
    local pickPos, pickRot = pickInsertionPose(progress)
    core.sendGlobalEvent('RequiemSecurityMinigameScenePose', {
        player = self.object,
        token = session.token,
        pickPos = pickPos,
        pickRot = pickRot,
    })
end

local function publishShakenToolPoses(elapsed)
    if not session then return end
    if not sceneAnchor then captureSceneAnchor() end
    local pickPos, pickRot = pickPose(lastMousePos, lockAngle)
    local _, _, _, _, wrenchPos, wrenchRot = lockScenePose(lockAngle)
    local hz = math.max(1.0, number(mini.strainShakeHz, 18.0))
    local phase = elapsed * hz * math.pi * 2.0
    local s = math.sin(phase)
    local c = math.cos(phase * 0.83)

    local amplitude = math.max(0.0, number(mini.strainShakeDistance, 0.22)) * math.max(0.1, number(sceneAnchor.visualScale, 1.0))
    pickPos = pickPos + sceneAnchor.right * (s * amplitude)
        + sceneAnchor.up * (c * amplitude * 0.28)
    local degrees = number(mini.strainShakeDegrees, 1.8)
    pickRot = pickRot * util.transform.rotate(math.rad(degrees * s), util.vector3(0, 0, 1))

    -- The separate tension wrench also chatters against the keyway when torque is
    -- blocked. Keep it subtler than the pick so the two tools read independently.
    local wrenchAmplitude = math.max(0.0, number(mini.wrenchStrainShakeDistance, 0.075)) * math.max(0.1, number(sceneAnchor.visualScale, 1.0))
    wrenchPos = wrenchPos
        + sceneAnchor.right * (-s * wrenchAmplitude)
        + sceneAnchor.up * (c * wrenchAmplitude * 0.20)
    local wrenchDegrees = number(mini.wrenchStrainShakeDegrees, 1.15)
    wrenchRot = wrenchRot * util.transform.rotateY(math.rad(-wrenchDegrees * s))

    core.sendGlobalEvent('RequiemSecurityMinigameScenePose', {
        player = self.object,
        token = session.token,
        pickPos = pickPos,
        pickRot = pickRot,
        wrenchPos = wrenchPos,
        wrenchRot = wrenchRot,
    })
end

local function publishBrokenPickPose(progress)
    if not session or not brokenPickStartPos or not brokenPickStartRot then return end
    if not sceneAnchor then captureSceneAnchor() end
    local t = clamp01(progress)
    local fall = t * t
    local dropDistance = math.max(0.0, number(mini.breakDropDistance, 3.25)) * math.max(0.1, number(sceneAnchor.visualScale, 1.0))
    local sideDistance = number(mini.breakDropSideDistance, 0.45) * math.max(0.1, number(sceneAnchor.visualScale, 1.0))
    local pos = brokenPickStartPos
        - sceneAnchor.up * (dropDistance * fall)
        + sceneAnchor.right * (sideDistance * t)
    local spin = math.rad(number(mini.breakDropSpinDegrees, 75.0)) * t
    local rot = brokenPickStartRot * util.transform.rotate(spin, util.vector3(0, 0, 1))
    core.sendGlobalEvent('RequiemSecurityMinigameScenePose', {
        player = self.object,
        token = session.token,
        brokenPickPos = pos,
        brokenPickRot = rot,
        brokenPickLanded = t >= 1.0,
    })
end

local function publishRotorPose(includeTools)
    if not session then return end
    if not sceneAnchor then captureSceneAnchor() end
    local _, _, lockPos, lockRot, wrenchPos, wrenchRot = lockScenePose(lockAngle)
    local payload = {
        player = self.object,
        token = session.token,
        lockPos = lockPos,
        lockRot = lockRot,
    }

    if includeTools ~= false then
        local pickPos, pickRot = pickPose(lastMousePos, lockAngle)
        payload.wrenchPos = wrenchPos
        payload.wrenchRot = wrenchRot
        payload.pickPos = pickPos
        payload.pickRot = pickRot
    end

    core.sendGlobalEvent('RequiemSecurityMinigameScenePose', payload)
end

local function tierWidth(list, tier, fallback)
    if type(list) ~= 'table' then return fallback end
    return number(list[math.max(1, math.min(5, math.floor(number(tier, 1))))], fallback)
end

local function sweetWidthRadians()
    local tier = session and session.tier or 1
    if tier <= 0 then tier = 5 end
    local degrees = tierWidth(mini.sweetSpotDegreesByTier, tier, 20.0)
    local bonusAt100 = math.max(0.0, number(mini.securitySweetSpotBonusAt100, 0.50))
    local skill = math.max(0.0, math.min(100.0, number(session and session.skill, 0.0)))
    local bonus = session and session.purpose ~= 'trap'
        and require('scripts.Requiem.pure_bonuses').effectMagnitude(self, 'lockpickingSweetSpot') or 0
    return math.min(math.pi, math.rad(degrees * (1.0 + bonusAt100 * (skill / 100.0))
        * (1.0 + math.max(0, number(bonus, 0)) / 100)))
end

local function partialWidthRadians()
    local tier = session and session.tier or 1
    if tier <= 0 then tier = 5 end
    return math.rad(tierWidth(mini.partialSpotDegreesByTier, tier, 24.0))
end

local function maxTurnForPick(angle)
    if angle == nil or sweetAngle == nil then return 0.0 end
    local full = math.pi / 2
    local sweet = sweetWidthRadians()
    local partial = partialWidthRadians()
    local distance = math.abs(angle - sweetAngle)
    if distance <= sweet * 0.5 then return full end
    if distance <= sweet * 0.5 + partial then
        local excess = distance - sweet * 0.5
        return full * math.max(0.0, 1.0 - excess / partial)
    end
    return 0.0
end

local function destroyHelpOverlay()
    if helpOverlayElement then
        pcall(helpOverlayElement.destroy, helpOverlayElement)
        helpOverlayElement = nil
    end
    controlsHelpActive = false
end

local lockWindow = require('scripts.Requiem.window_placement').new('RequiemLockpickSelector',
    function() return overlayElement end, function()
        return session and not closing and not controlsHelpActive and not turning
            and itemPicker.keyboardAllowed('security-lockpick-selector')
    end)

function controlHints.destroy()
    if controlHints.surface then controlHints.surface.destroy();controlHints.surface=nil end
    controlHints.stamp=nil
end

local function destroyOverlay()
    controlHints.destroy()
    lockWindow.finish()
    lockWindow.redraw=nil
    lockWindow.selected,lockWindow.offset,lockWindow.page=nil,nil,nil
    destroyHelpOverlay()
    itemPicker.unregisterKeyboardMenu('security-lockpick-selector')
    selectorRowsByRecord = {}
    selectorChoices = {}
    if overlayElement then
        pcall(overlayElement.destroy, overlayElement)
        overlayElement = nil
    end
end

local function resetLocalState(savedCamera)
    stopLockpickLoop('reset')
    lockView.finish(savedCamera)
    stopRattleSound()
    destroyOverlay()
    session = nil
    turning = false
    lastMousePos = nil
    lastPickAngle = nil
    lockAngle = 0.0
    sweetAngle = nil
    lastRealTime = nil
    closing = false
    blockedPressureTime = 0.0
    pendingStrainSeconds = 0.0
    strainFlushElapsed = 0.0
    blockedAttemptOccurred = false
    blockedAttemptSeverity = 1.0
    replacementPauseRemaining = 0.0
    pickDirty = false
    sceneAnchor = nil
    sceneReady = false
    sceneSettleRemaining = 0.0
    successPending = false
    successSent = false
    successHoldRemaining = 0.0
    exitAnimation = nil
    sessionDriftProbeElapsed = 0.0
    sessionDriftLastReported = 0.0
    pickAnimationPhase = nil
    pickAnimationElapsed = 0.0
    brokenPickStartPos = nil
    brokenPickStartRot = nil
    pickWasShaking = false
    initialToolInsertActive = false
    successSoundPlayed = false
    selectorRect = nil
    selectorRowsByRecord = {}
    selectionPending = false
    clearPlayerPickSwap()
    pickEquipGuardUntil = 0.0
    wrenchTunerRect = nil
    wrenchTuneValueProps = {}
end

local function flushStrain()
    if not session or pendingStrainSeconds <= 0.0 then
        strainFlushElapsed = 0.0
        return
    end
    core.sendGlobalEvent('RequiemSecurityMinigameStrain', {
        player = self.object,
        token = session.token,
        duration = pendingStrainSeconds,
    })
    pendingStrainSeconds = 0.0
    strainFlushElapsed = 0.0
end

local function releaseTension()
    if not session then return end
    turning = false

    -- The grace window is completely safe. Reaching a wrong mechanical stop for
    -- a brief tap must not consume durability. Both continuous strain and the
    -- discrete failed-attempt chip become eligible only after the player has
    -- actually held pressure past the configured grace period.
    local blockedDuration = math.max(0.0, blockedPressureTime)
    local grace = math.max(0.0, number(mini.strainGraceSeconds, 0.35))
    flushStrain()
    if blockedAttemptOccurred and blockedDuration > (grace + 1e-6) then
        core.sendGlobalEvent('RequiemSecurityMinigameMistake', {
            player = self.object,
            token = session.token,
            severity = blockedAttemptSeverity,
        })
    elseif blockedAttemptOccurred and cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sSAFE RELEASE | token=%s | blocked=%.3fs <= grace=%.3fs | wear=0',
            TAG, tostring(session.token), blockedDuration, grace)) end
    end

    blockedAttemptOccurred = false
    blockedAttemptSeverity = 1.0
    blockedPressureTime = 0.0
    stopRattleSound()
end

local function forceCancelMinigame(reason, removeMode)
    if not session then return end
    local token = session.token
    flushStrain()
    core.sendGlobalEvent('RequiemSecurityMinigameCancel', {
        player = self.object,
        token = token,
        reason = reason or 'cancel',
    })
    destroyOverlay()
    restoreMinigameEquipment(reason or 'cancel')
    resetLocalState()
    if removeMode == true then
        pcall(I.UI.removeMode, I.UI.MODE.Interface)
    end
end

local function beginCancelExit(reason)
    if not session or closing then return end

    -- A broken pick is a separate world object with its own fall/removal lifecycle.
    -- Do not try to blend the normal two-tool withdrawal through that exceptional
    -- state; cancel it transactionally as before. The polished exit applies to the
    -- ordinary lockpicking scene, including a partially inserted replacement pick.
    if not sceneReady or pickAnimationPhase == 'drop' or pickAnimationPhase == 'replacement-gap' then
        forceCancelMinigame(reason or 'cancel', true)
        return
    end

    local pickStart = 1.0
    local wrenchStart = 1.0
    if pickAnimationPhase == 'insert' then
        local pickDuration = math.max(0.01, number(mini.pickInsertSeconds, 0.34))
        pickStart = clamp01(pickAnimationElapsed / pickDuration)
        if initialToolInsertActive then
            local wrenchDuration = math.max(0.01, number(mini.wrenchInsertSeconds, 0.32))
            wrenchStart = clamp01(pickAnimationElapsed / wrenchDuration)
        end
    end

    closing = true
    turning = false
    stopRattleSound()
    pickWasShaking = false
    selectionPending = false
    pickAnimationPhase = nil
    pickAnimationElapsed = 0.0
    initialToolInsertActive = false

    local startAngle = math.max(0.0, lockAngle)
    exitAnimation = {
        kind = 'cancel',
        phase = startAngle > math.rad(0.25) and 'return' or 'withdraw',
        elapsed = 0.0,
        startLockAngle = startAngle,
        pickStartProgress = pickStart,
        wrenchStartProgress = wrenchStart,
        reason = reason or 'cancel',
    }
    playPickMovementSound()

    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sEXIT BEGIN | kind=cancel | token=%s | lock=%.1fdeg | pickProgress=%.2f | wrenchProgress=%.2f',
            TAG, tostring(session.token), math.deg(startAngle), pickStart, wrenchStart)) end
    end
end

local function beginSuccessExit()
    if not session or exitAnimation ~= nil then return end
    closing = true
    turning = false
    stopRattleSound()
    pickWasShaking = false
    selectionPending = false
    lockAngle = math.pi / 2
    exitAnimation = {
        kind = 'success',
        phase = 'withdraw',
        elapsed = 0.0,
        startLockAngle = lockAngle,
        pickStartProgress = 1.0,
        wrenchStartProgress = 1.0,
    }
    playPickMovementSound()
    publishRotorPose(true)
    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(TAG .. 'EXIT BEGIN | kind=success | token=' .. tostring(session.token) .. ' | lock=90.0deg') end
    end
end

local function selectorConditionText(choice, _selected)
    -- v0.96z80s: selection is communicated by a light label and slim accent.
    -- Do not add an ACTIVE/ВЫБРАНА text prefix; it only duplicates information
    -- and makes the selected row visually noisier.
    return string.format('%.1f/%.0f   Q %.2f   x%d',
        number(choice.condition, 0.0),
        number(choice.maxCondition, 0.0),
        number(choice.quality, 0.0),
        math.max(1, math.floor(number(choice.count, 1))))
end

local function refreshActiveSelectorCondition()
    if not session or not overlayElement then return end
    local row = selectorRowsByRecord[tostring(session.recordId or '')]
    if not row or not row.props then return end

    row.condition = number(session.condition, row.condition)
    row.maxCondition = number(session.maxCondition, row.maxCondition)
    row.props.text = selectorConditionText(row, true)
    pcall(overlayElement.update, overlayElement)
end

local function buildLockpickSelector()
    selectorRowsByRecord = {}
    selectorChoices = {}
    if not session then selectorRect = nil; return nil end
    local requiredTier = math.max(1, math.floor(number(session.tier, 1)))
    local choices = availableLockpickChoices(requiredTier)
    selectorChoices=choices
    if #choices == 0 then selectorRect = nil; return nil end

    local rowHeight = 52
    local titleHeight = 34
    local viewport = screenSize()
    local panelWidth,panelHeight=lockWindow.size(viewport,304,titleHeight+#choices*rowHeight+10,220,96)
    local page=math.max(1,math.floor((panelHeight-titleHeight-10)/rowHeight))
    local offset=math.max(0,math.min(lockWindow.offset or 0,#choices-page))
    if lockWindow.selected~=session.recordId or lockWindow.page~=page then
        for i,choice in ipairs(choices) do
            if choice.recordId==session.recordId then
                offset=math.min(i-1,math.max(offset,i-page))
                break
            end
        end
    end
    lockWindow.selected,lockWindow.offset,lockWindow.page=session.recordId,offset,page
    local barWidth=#choices>page and 20 or 0
    local rowWidth=panelWidth-16-barWidth
    local listArea=itemPicker.area({},rowWidth,math.min(#choices,page)*rowHeight,{padding=0})
    listArea.name='lockpickChoiceList'
    listArea.props.position=util.vector2(8,titleHeight)
    listArea.props.propagateEvents=true
    local rows = {
        listArea,
        {
            type = ui.TYPE.Text,
            template = I.MWUI.templates.textHeader,
            props = {
                position = util.vector2(10, 6),
                size = util.vector2(panelWidth - 20, 24),
                autoSize = false,
                text = localized('SecurityPickSelectorTitle', nil, 'Lockpicks'),
                textSize = 16,
                textAlignH = ui.ALIGNMENT.Center,
                textAlignV = ui.ALIGNMENT.Center,
                textShadow = true,
                propagateEvents = true,
            },
        },
    }

    for i=offset+1,math.min(#choices,offset+page) do
        local choice=choices[i]
        local selected = tostring(choice.recordId) == tostring(session.recordId)
        local y = titleHeight + (i - offset - 1) * rowHeight
        local conditionText = selectorConditionText(choice, selected)
        local conditionProps = {
            position = util.vector2(54, 25),
            size = util.vector2(rowWidth - 60, 19),
            autoSize = false,
            text = conditionText,
            textColor = selected and util.color.rgb(0.93, 0.89, 0.79) or nil,
            textSize = 12,
            textAlignH = ui.ALIGNMENT.Start,
            textAlignV = ui.ALIGNMENT.Center,
            textShadow = true,
            propagateEvents = true,
        }
        selectorRowsByRecord[tostring(choice.recordId)] = {
            props = conditionProps,
            condition = number(choice.condition, 0.0),
            maxCondition = number(choice.maxCondition, 0.0),
            quality = number(choice.quality, 0.0),
            count = math.max(1, math.floor(number(choice.count, 1))),
        }

        local rowBoxHeight = rowHeight - 2
        local accentAlpha = selected and 0.95 or 0.0
        local accentColor = util.color.rgb(0.72, 0.62, 0.40)
        local function selectionAccent()
            return {
                type = ui.TYPE.Image,
                props = {
                    position = util.vector2(1, 5),
                    size = util.vector2(2, rowBoxHeight - 10),
                    resource = WHITE_TEXTURE,
                    color = accentColor,
                    alpha = accentAlpha,
                    propagateEvents = true,
                },
            }
        end
        local rowContent = {
            {
                type = ui.TYPE.Image,
                props = {
                    position = util.vector2(5, 4),
                    size = util.vector2(42, 42),
                    resource = textureForLockpickIcon(choice.icon),
                    propagateEvents = true,
                },
            },
            {
                type = ui.TYPE.Text,
                template = I.MWUI.templates.textNormal,
                props = {
                    position = util.vector2(54, 4),
                    size = util.vector2(rowWidth - 60, 21),
                    autoSize = false,
                    text = tostring(choice.name or choice.recordId),
                    textColor = selected and util.color.rgb(0.93, 0.89, 0.79) or nil,
                    textSize = 14,
                    textAlignH = ui.ALIGNMENT.Start,
                    textAlignV = ui.ALIGNMENT.Center,
                    textShadow = true,
                    propagateEvents = true,
                },
            },
            {
                type = ui.TYPE.Text,
                template = I.MWUI.templates.textNormal,
                props = conditionProps,
            },
            selectionAccent(),
        }
        local rowLayout = {
            type = ui.TYPE.Container,
            props = {
                position = util.vector2(8, y),
                size = util.vector2(rowWidth, rowBoxHeight),
                propagateEvents = false,
            },
            events = {
                mouseClick = async:callback(function()
                    requestLockpickSelection(choice.recordId)
                    return false
                end),
            },
            content = ui.content(rowContent),
        }
        -- Keep rows borderless in both UI style modes. The active tool is
        -- indicated above without drawing a button-like box around every row.
        rows[#rows + 1] = rowLayout
    end

    if barWidth>0 then
        local bar=itemPicker.verticalScrollbar{width=barWidth,height=panelHeight-titleHeight-14,
            totalRows=#choices,visibleRows=page,offset=offset,onOffsetChanged=function(value)
                if selectorChoices~=choices or not lockWindow.redraw or not itemPicker.keyboardAllowed('security-lockpick-selector') then return end
                lockWindow.offset=value
                lockWindow.redraw()
            end}
        bar.props.position=util.vector2(panelWidth-barWidth-6,titleHeight)
        rows[#rows+1]=bar
    end
    return {
        type = ui.TYPE.Widget,
        template = uiStyle.flatPanelTemplate { fixed=true, alpha=uiStyle.flatPanelAlpha(), padding=0 },
        props = {
            size = util.vector2(panelWidth, panelHeight),
            propagateEvents = false,
        },
        content = ui.content(rows),
    }
end

local function refreshWrenchTuneLabels()
    local t = ensureWrenchTune()
    local values = {
        x = string.format('%.2f', t.x),
        y = string.format('%.2f', t.y),
        z = string.format('%.2f', t.z),
        yaw = string.format('%.1f°', t.yaw),
        depth = string.format('%.1f°', t.depth),
        roll = string.format('%.1f°', t.roll),
        seat = string.format('%.2f', t.seat),
    }
    for key, value in pairs(values) do
        local props = wrenchTuneValueProps[key]
        if props then props.text = value end
    end
    if overlayElement then pcall(overlayElement.update, overlayElement) end
end

local function adjustWrenchTune(key, delta)
    if not session or mini.wrenchLiveTuning ~= true then return end
    local t = ensureWrenchTune()
    if t[key] == nil then return end

    t[key] = number(t[key], 0.0) + number(delta, 0.0)

    -- Keep accidental clicks within sane debug ranges.
    if key == 'seat' then
        t[key] = math.max(-5.0, math.min(5.0, t[key]))
    elseif key == 'x' or key == 'y' or key == 'z' then
        t[key] = math.max(-10.0, math.min(10.0, t[key]))
    else
        while t[key] > 180.0 do t[key] = t[key] - 360.0 end
        while t[key] < -180.0 do t[key] = t[key] + 360.0 end
    end

    refreshWrenchTuneLabels()
    publishRotorPose(true)
    logWrenchTune('adjust-' .. tostring(key))
end

local function resetWrenchTune()
    wrenchTune = nil
    ensureWrenchTune()
    refreshWrenchTuneLabels()
    publishRotorPose(true)
    logWrenchTune('reset')
end

local function buildWrenchTuner()
    wrenchTunerRect = nil
    wrenchTuneValueProps = {}
    if mini.wrenchLiveTuning ~= true or not session then
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(string.format('%sWRENCH TUNER SKIP | enabled=%s | session=%s',
                TAG, tostring(mini.wrenchLiveTuning), tostring(session ~= nil))) end
        end
        return nil
    end

    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(TAG .. 'WRENCH TUNER BUILD | enabled=true') end
    end

    local panelWidth = 306
    local rowHeight = 34
    local titleHeight = 40
    local footerHeight = 46
    local rowsDef = {
        { key = 'x',     label = 'X  лево / право',      step = 0.10 },
        { key = 'y',     label = 'Y  к / от замка',      step = 0.10 },
        { key = 'z',     label = 'Z  вверх / вниз',      step = 0.10 },
        { key = 'yaw',   label = 'Угол в плоскости',     step = 2.0 },
        { key = 'depth', label = 'Наклон в глубину',     step = 2.0 },
        { key = 'roll',  label = 'Поворот ножа',         step = 5.0 },
        { key = 'seat',  label = 'Посадка острия',       step = 0.10 },
    }

    local panelHeight = titleHeight + (#rowsDef * rowHeight) + footerHeight
    local viewport = screenSize()
    local relX, relY = 0.015, 0.50

    wrenchTunerRect = {
        x = viewport.x * relX,
        y = viewport.y * relY - panelHeight * 0.5,
        w = panelWidth,
        h = panelHeight,
    }

    local rows = {
        {
            type = ui.TYPE.Text,
            template = I.MWUI.templates.textHeader,
            props = {
                position = util.vector2(8, 7),
                size = util.vector2(panelWidth - 16, 26),
                autoSize = false,
                text = 'Натяжитель DEBUG',
                textSize = 16,
                textAlignH = ui.ALIGNMENT.Center,
                textAlignV = ui.ALIGNMENT.Center,
                textShadow = true,
                propagateEvents = true,
            },
        },
    }

    local t = ensureWrenchTune()
    local function currentValue(key)
        if key == 'x' or key == 'y' or key == 'z' or key == 'seat' then
            return string.format('%.2f', t[key])
        end
        return string.format('%.1f°', t[key])
    end

    for i, row in ipairs(rowsDef) do
        local y = titleHeight + (i - 1) * rowHeight
        local valueProps = {
            position = util.vector2(146, y + 6),
            size = util.vector2(54, 22),
            autoSize = false,
            text = currentValue(row.key),
            textSize = 13,
            textAlignH = ui.ALIGNMENT.Center,
            textAlignV = ui.ALIGNMENT.Center,
            textShadow = true,
            propagateEvents = true,
        }
        wrenchTuneValueProps[row.key] = valueProps

        rows[#rows + 1] = {
            type = ui.TYPE.Text,
            template = I.MWUI.templates.textNormal,
            props = {
                position = util.vector2(10, y + 6),
                size = util.vector2(132, 22),
                autoSize = false,
                text = row.label,
                textSize = 12,
                textAlignH = ui.ALIGNMENT.Start,
                textAlignV = ui.ALIGNMENT.Center,
                textShadow = true,
                propagateEvents = true,
            },
        }

        rows[#rows + 1] = {
            type = ui.TYPE.Text,
            template = I.MWUI.templates.textNormal,
            props = valueProps,
        }

        local function button(x, label, delta)
            return {
                type = ui.TYPE.Container,
                template = uiStyle.frameTemplate(true),
                props = {
                    position = util.vector2(x, y + 3),
                    size = util.vector2(38, 27),
                    propagateEvents = false,
                },
                events = {
                    mouseClick = async:callback(function()
                        adjustWrenchTune(row.key, delta)
                        return false
                    end),
                },
                content = ui.content({
                    {
                        type = ui.TYPE.Text,
                        template = I.MWUI.templates.textNormal,
                        props = {
                            position = util.vector2(0, 0),
                            size = util.vector2(38, 27),
                            autoSize = false,
                            text = label,
                            textSize = 16,
                            textAlignH = ui.ALIGNMENT.Center,
                            textAlignV = ui.ALIGNMENT.Center,
                            textShadow = true,
                            propagateEvents = true,
                        },
                    },
                }),
            }
        end

        rows[#rows + 1] = button(207, '−', -row.step)
        rows[#rows + 1] = button(252, '+', row.step)
    end

    local footerY = titleHeight + (#rowsDef * rowHeight) + 7
    rows[#rows + 1] = {
        type = ui.TYPE.Container,
        template = uiStyle.frameTemplate(true),
        props = {
            position = util.vector2(34, footerY),
            size = util.vector2(104, 30),
            propagateEvents = false,
        },
        events = {
            mouseClick = async:callback(function()
                resetWrenchTune()
                return false
            end),
        },
        content = ui.content({
            {
                type = ui.TYPE.Text,
                template = I.MWUI.templates.textNormal,
                props = {
                    position = util.vector2(0, 0),
                    size = util.vector2(104, 30),
                    autoSize = false,
                    text = 'Сброс',
                    textSize = 13,
                    textAlignH = ui.ALIGNMENT.Center,
                    textAlignV = ui.ALIGNMENT.Center,
                    textShadow = true,
                    propagateEvents = true,
                },
            },
        }),
    }
    rows[#rows + 1] = {
        type = ui.TYPE.Container,
        template = uiStyle.frameTemplate(true),
        props = {
            position = util.vector2(168, footerY),
            size = util.vector2(104, 30),
            propagateEvents = false,
        },
        events = {
            mouseClick = async:callback(function()
                logWrenchTune('manual-log')
                show('SecurityWrenchTuneLogged', nil, 'Положение натяжителя записано в лог.')
                return false
            end),
        },
        content = ui.content({
            {
                type = ui.TYPE.Text,
                template = I.MWUI.templates.textNormal,
                props = {
                    position = util.vector2(0, 0),
                    size = util.vector2(104, 30),
                    autoSize = false,
                    text = 'В лог',
                    textSize = 13,
                    textAlignH = ui.ALIGNMENT.Center,
                    textAlignV = ui.ALIGNMENT.Center,
                    textShadow = true,
                    propagateEvents = true,
                },
            },
        }),
    }

    return {
        type = ui.TYPE.Container,
        template = uiStyle.frameTemplate(true),
        props = {
            relativePosition = util.vector2(relX, relY),
            anchor = util.vector2(0.0, 0.5),
            size = util.vector2(panelWidth, panelHeight),
            propagateEvents = false,
        },
        content = ui.content(rows),
    }
end

local function makeOverlay(data)
    local tierRow = nil
    for _, row in ipairs(cfg.lockTiers or {}) do
        if tonumber(row.tier) == tonumber(data.tier) then tierRow = row; break end
    end

    local tierName = localized(rules.tierNameKey(tierRow), nil,
        data.tier == 0 and localized('SecurityTierSpecial', nil, 'Special') or tostring(data.tier))
    local title
    if tostring(data.purpose or (session and session.purpose) or 'lock') == 'trap' then
        title = localized('SecurityTrapDisarmMinigameTitle', { tier = tierName }, 'Trap — ' .. tierName)
    else
        title = localized('SecurityMinigameTitle', { tier = tierName }, 'Lock — ' .. tierName)
    end

    local topWidth = 360
    local topHeight = 52
    local selector = buildLockpickSelector()
    local wrenchTuner = nil -- z74k: final transform frozen; live tuner UI removed

    local overlayContent = {
        {
            type = ui.TYPE.Container,
            template = uiStyle.flatPanelTemplate { alpha=uiStyle.flatPanelAlpha(), padding=2 },
            props = {
                relativePosition = util.vector2(0.5, 0.02),
                anchor = util.vector2(0.5, 0.0),
                size = util.vector2(topWidth, topHeight),
                propagateEvents = true,
            },
            content = ui.content({
                {
                    type = ui.TYPE.Text,
                    template = I.MWUI.templates.textHeader,
                    props = {
                        position = util.vector2(12, 10),
                        size = util.vector2(topWidth - 24, 30),
                        autoSize = false,
                        text = title,
                        textSize = 19,
                        textAlignH = ui.ALIGNMENT.Center,
                        textAlignV = ui.ALIGNMENT.Center,
                        textShadow = true,
                        propagateEvents = true,
                    },
                },
            }),
        },
    }
    if selector then overlayContent[#overlayContent + 1] = selector end
    if wrenchTuner then overlayContent[#overlayContent + 1] = wrenchTuner end

    local overlay = {
        type = ui.TYPE.Widget,
        layer = 'Windows',
        props = {
            relativeSize = util.vector2(1, 1),
            propagateEvents = false,
        },
        events = {
            mouseMove = async:callback(function(event)
                if closing or controlsHelpActive or selectionPending then return false end
                if session and event and event.position then
                    if pointInsideSelector(event.position) or pointInsideWrenchTuner(event.position) then return false end
                    -- The pick is mechanically clamped while tension is applied.
                    -- Ignore mouse movement entirely until the turn button is released.
                    if turning or lockAngle > math.rad(1.0) then return false end
                    lastMousePos = event.position
                    if sceneReady and replacementPauseRemaining <= 0.0
                        and pickAnimationPhase == nil and successPending ~= true then
                        pickDirty = true
                        playPickMovementSound()
                    end
                end
                return false
            end),
            mousePress = async:callback(function(event)
                if closing or controlsHelpActive or selectionPending then return false end
                if event and event.position and (pointInsideSelector(event.position) or pointInsideWrenchTuner(event.position)) then return false end
                if session and sceneReady and replacementPauseRemaining <= 0.0
                    and pickAnimationPhase == nil and successPending ~= true
                    and lockAngle <= math.rad(1.0) then
                    turning = true
                    -- Freeze exactly the angle visible at the instant tension starts.
                    -- Do not sample a later cursor position while the button is held.
                    pickDirty = false
                    if cfg.debugLogging ~= false then if requiemDebugEnabled() then print(TAG .. 'INPUT | PRESS | token=' .. tostring(session.token)) end end
                end
                return false
            end),
            mouseRelease = async:callback(function(event)
                if closing or controlsHelpActive then return false end
                if session and sceneReady and successPending ~= true and turning then
                    -- Intentionally do not copy event.position here. The pick remains
                    -- at the held angle until the next post-release mouse movement.
                    releaseTension()
                    if cfg.debugLogging ~= false then if requiemDebugEnabled() then print(TAG .. 'INPUT | RELEASE | token=' .. tostring(session.token)) end end
                end
                return false
            end),
        },
        content = ui.content(overlayContent),
    }

    if selector then
        local screen=screenSize()
        local size=selector.props.size
        local defaultX=screen.x>size.x and (screen.x*.985-size.x)/(screen.x-size.x) or 1
        local function bounds()
            local x,y=lockWindow.origin(screen,size.x,size.y,defaultX,.5)
            selectorRect={x=x,y=y,w=size.x,h=size.y}
        end
        lockWindow.screen=screen
        lockWindow.redraw=function() if session and overlayElement then makeOverlay(session) end end
        lockWindow.attach(selector,selector.content[2],screen,{ownerRoot=overlay,defaultX=defaultX,
            resize=lockWindow.redraw,moved=bounds})
        bounds()
    else
        lockWindow.finish()
        lockWindow.redraw=nil
    end
    if overlayElement then
        overlayElement.layout=overlay
        overlayElement:update()
        return true
    end
    local ok, created = pcall(function() return ui.create(overlay, { noWarnUnused = true }) end)
    if ok then
        overlayElement = created
        itemPicker.registerKeyboardMenu('security-lockpick-selector',function()
            return session~=nil and overlayElement~=nil
        end)
        return true
    end
    if requiemDebugEnabled() then print(TAG .. 'UI CREATE FAILED | ' .. tostring(created)) end
    return false
end

local function lockUiViewportSize()
    if ui.layers and ui.layers.indexOf then
        local index = ui.layers.indexOf('Windows')
        local layer = index and ui.layers[index] or nil
        if layer and layer.size and layer.size.x > 0 and layer.size.y > 0 then
            return layer.size
        end
    end
    return ui.screenSize()
end

local function makeControlsHelpOverlay()
    if controlsHintVersion >= CONTROLS_HELP_VERSION or helpOverlayElement then return true end

    controlsHelpActive = true
    turning = false
    stopRattleSound()

    local title = localized('SecurityMinigameHelpTitle', nil, 'Lockpicking')
    local body = localized('SecurityMinigameHelpBody', nil,
        'Move the mouse to set the lockpick angle.\nHold the mouse button to apply tension; the pick is locked while held.\n\nWatch how far the cylinder turns: a little movement means you are close.\nA hard stop means the angle is poor. Release and adjust.\nBrief taps during the grace period are safe; holding past the warning damages the pick.\n\nHigher Security widens the correct zone; higher-quality picks resist strain better.\nUse the list on the right to switch tools; identical picks use the most worn copy first.\n\nEsc — leave the lock.')
    local okLabel = localized('SecurityMinigameHelpOk', nil, 'OK')

    local viewport = lockUiViewportSize()

    -- z74d: the help text grew during the lockpicking usability pass and no
    -- longer fit comfortably inside the old 420x420 panel in Russian.
    -- Give it more horizontal room (which also reduces wrapping) and a little
    -- more vertical room, while still keeping it safely inside the viewport.
    local panelWidth = math.min(560, math.max(420, viewport.x - 80))
    local panelHeight = math.min(520, math.max(420, viewport.y - 80))
    local buttonWidth = 120
    local buttonHeight = 36
    local bodyHeight = panelHeight - 135

    local panel = {
        type = ui.TYPE.Container,
        template = uiStyle.frameTemplate(true),
        props = {
            relativePosition = util.vector2(0.5, 0.5),
            anchor = util.vector2(0.5, 0.5),
            size = util.vector2(panelWidth, panelHeight),
            propagateEvents = false,
        },
        content = ui.content({
            {
                type = ui.TYPE.Text,
                template = I.MWUI.templates.textHeader,
                props = {
                    position = util.vector2(20, 16),
                    size = util.vector2(panelWidth - 40, 30),
                    autoSize = false,
                    text = title,
                    textSize = 20,
                    textAlignH = ui.ALIGNMENT.Center,
                    textAlignV = ui.ALIGNMENT.Center,
                    textShadow = true,
                    propagateEvents = true,
                },
            },
            {
                type = ui.TYPE.Text,
                template = I.MWUI.templates.textNormal,
                props = {
                    position = util.vector2(24, 58),
                    size = util.vector2(panelWidth - 48, bodyHeight),
                    autoSize = false,
                    text = body,
                    textSize = 15,
                    textAlignH = ui.ALIGNMENT.Start,
                    textAlignV = ui.ALIGNMENT.Start,
                    textShadow = true,
                    propagateEvents = true,
                },
            },
            {
                type = ui.TYPE.Text,
                template = I.MWUI.templates.textHeader,
                props = {
                    position = util.vector2((panelWidth - buttonWidth) * 0.5, panelHeight - buttonHeight - 16),
                    size = util.vector2(buttonWidth, buttonHeight),
                    autoSize = false,
                    text = okLabel,
                    textSize = 17,
                    textAlignH = ui.ALIGNMENT.Center,
                    textAlignV = ui.ALIGNMENT.Center,
                    textShadow = true,
                    propagateEvents = false,
                },
                events = {
                    mouseClick = async:callback(function()
                        controlsHintVersion = CONTROLS_HELP_VERSION
                        controlsHelpActive = false
                        if helpOverlayElement then
                            pcall(helpOverlayElement.destroy, helpOverlayElement)
                            helpOverlayElement = nil
                        end
                        turning = false
                        blockedPressureTime = 0.0
                        blockedAttemptOccurred = false
                        blockedAttemptSeverity = 1.0
                        pendingStrainSeconds = 0.0
                        strainFlushElapsed = 0.0
                        local currentSize = screenSize()
                        lastMousePos = util.vector2(currentSize.x * 0.5, currentSize.y * 0.22)
                        pickDirty = true
                        if cfg.debugLogging ~= false then if requiemDebugEnabled() then print(TAG .. 'CONTROLS HELP ACKNOWLEDGED') end end
                        return false
                    end),
                },
            },
        }),
    }

    local help = {
        type = ui.TYPE.Widget,
        layer = 'Windows',
        props = {
            size = viewport,
            propagateEvents = false,
        },
        events = {
            mouseMove = async:callback(function() return false end),
            mousePress = async:callback(function() return false end),
            mouseRelease = async:callback(function() return false end),
            mouseClick = async:callback(function() return false end),
        },
        content = ui.content({ panel }),
    }

    if cfg.debugLogging ~= false then
        local raw = ui.screenSize()
        if requiemDebugEnabled() then print(string.format('%sCONTROLS HELP LAYOUT | screen=%.0fx%.0f | windows=%.0fx%.0f | panel=%dx%d | textAutoSize=OFF',
            TAG, raw.x, raw.y, viewport.x, viewport.y, panelWidth, panelHeight)) end
    end

    local ok, created = pcall(function() return ui.create(help, { noWarnUnused = true }) end)
    if ok then
        helpOverlayElement = created
        return true
    end
    controlsHelpActive = false
    if requiemDebugEnabled() then print(TAG .. 'CONTROLS HELP CREATE FAILED | ' .. tostring(created)) end
    return false
end

local function makeInputFallbackOverlay()
    local fallback = {
        type = ui.TYPE.Widget,
        layer = 'Windows',
        props = {
            relativeSize = util.vector2(1, 1),
            propagateEvents = false,
        },
        events = {
            mouseMove = async:callback(function(event)
                if closing or controlsHelpActive or selectionPending then return false end
                if session and event and event.position then
                    if turning or lockAngle > math.rad(1.0) then return false end
                    lastMousePos = event.position
                    if sceneReady and replacementPauseRemaining <= 0.0
                        and pickAnimationPhase == nil and successPending ~= true then
                        pickDirty = true
                        playPickMovementSound()
                    end
                end
                return false
            end),
            mousePress = async:callback(function(event)
                if closing or controlsHelpActive or selectionPending then return false end
                if session and sceneReady and replacementPauseRemaining <= 0.0
                    and pickAnimationPhase == nil and successPending ~= true
                    and lockAngle <= math.rad(1.0) then
                    turning = true
                    pickDirty = false
                    if cfg.debugLogging ~= false then if requiemDebugEnabled() then print(TAG .. 'FALLBACK INPUT | PRESS | token=' .. tostring(session.token)) end end
                end
                return false
            end),
            mouseRelease = async:callback(function(event)
                if closing or controlsHelpActive then return false end
                if session and sceneReady and successPending ~= true and turning then
                    releaseTension()
                    if cfg.debugLogging ~= false then if requiemDebugEnabled() then print(TAG .. 'FALLBACK INPUT | RELEASE | token=' .. tostring(session.token)) end end
                end
                return false
            end),
        },
        content = ui.content({}),
    }
    local ok, created = pcall(function() return ui.create(fallback, { noWarnUnused = true }) end)
    if ok then
        overlayElement = created
        itemPicker.registerKeyboardMenu('security-lockpick-selector',function()
            return session~=nil and overlayElement~=nil
        end)
        if requiemDebugEnabled() then print(TAG .. 'UI INPUT FALLBACK ACTIVE') end
        return true
    end
    if requiemDebugEnabled() then print(TAG .. 'UI INPUT FALLBACK FAILED | ' .. tostring(created)) end
    return false
end

if I.AnimationController and I.AnimationController.addPlayBlendedAnimationHandler then
    I.AnimationController.addPlayBlendedAnimationHandler(function(group, options)
        if session and not closing and lockView.mode() == camera.MODE.FirstPerson
            and group == 'pickprobe' and options.startKey == 'equip start' then
            -- The native opening draw otherwise moves the camera bone along
            -- with the pick. Keep its attach key and its normal arm motion.
            options.blendMask = animation.BLEND_MASK.RightArm
        end
    end)
end

local function startMinigame(data)
    if type(data) ~= 'table' or tonumber(data.token) == nil then return end
    if session then forceCancelMinigame('replaced', false) end

    lockView.begin()
    local inspection = captureMinigameEquipment()
    local pendingProbe = inspection and inspection.pending
    local holster = not pendingProbe and require('scripts.Requiem.security_tool_holster').begin() or nil
    if not pendingProbe and not holster then equipMinigamePick(data.pickObject, 'minigame-start') end

    session = {
        entryHolster = holster,
        entryProbePending = pendingProbe,
        entryPick = (pendingProbe or holster) and data.pickObject or nil,
        token = tonumber(data.token),
        purpose = tostring(data.purpose or 'lock'),
        openingSneak = self.controls.sneak,
        trapId = tostring(data.trapId or ''),
        lockLevel = number(data.lockLevel, 0.0),
        tier = math.floor(number(data.tier, 0)),
        recordId = tostring(data.recordId or ''),
        toolName = tostring(data.toolName or ''),
        icon = tostring(data.icon or ''),
        toolTier = math.max(1, math.floor(number(data.toolTier, data.tier or 1))),
        quality = number(data.quality, 0.0),
        condition = number(data.condition, 0.0),
        maxCondition = number(data.maxCondition, 0.0),
        skill = number(data.skill, 0.0),
        wear = 0.0,
        skeletonKey = data.skeletonKey == true,
        normalAllowed = data.normalAllowed ~= false,
        uiExitIgnoreUntil = (data.purpose == 'trap')
            and (core.getRealTime() + math.max(0.0, number(mini.trapUiExitArmDelaySeconds, 0.20)))
            or 0.0,
    }
    turning = false
    lockAngle = 0.0
    lastPickAngle = math.pi * 0.5
    sweetAngle = math.random() * math.pi
    lastRealTime = core.getRealTime()
    closing = false
    blockedPressureTime = 0.0
    pendingStrainSeconds = 0.0
    strainFlushElapsed = 0.0
    blockedAttemptOccurred = false
    blockedAttemptSeverity = 1.0
    selectionPending = false

    local size = screenSize()
    lastMousePos = util.vector2(size.x * 0.5, size.y * 0.22)
    sceneReady = false
    sceneSettleRemaining = math.max(0.0, number(mini.sceneSettleSeconds, 0.08))
    successPending = false
    successSent = false
    successHoldRemaining = 0.0
    exitAnimation = nil
    pickAnimationPhase = nil
    pickAnimationElapsed = 0.0
    brokenPickStartPos = nil
    brokenPickStartRot = nil
    pickWasShaking = false
    initialToolInsertActive = false
    successSoundPlayed = false
    pcall(I.UI.addMode, I.UI.MODE.Interface, { windows = {} })
    local overlayCallOk, overlayResult = pcall(makeOverlay, data)
    if not overlayCallOk then
        if requiemDebugEnabled() then print(TAG .. 'UI LAYOUT FAILED | ' .. tostring(overlayResult)) end
        overlayResult = false
    end
    if overlayResult ~= true then
        makeInputFallbackOverlay()
    end
    -- z74e: first-time lockpicking instruction modal removed completely.
    -- The normal compact lock UI remains; no saved hint state can reopen it.
    controlsHelpActive = false
    -- The opening view is already held. Spawn the world objects once the
    -- Interface transition settles, using that same captured ray.
    session.startPlayerPos = self.position
    session.maxDisplacement = number(core.getGMST('iMaxActivateDist'), 192)
    sessionDriftProbeElapsed = 0.0
    sessionDriftLastReported = 0.0
    pickDirty = false

    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sPLAYER START POS | token=%d | pos=(%.2f,%.2f,%.2f)',
            TAG, session.token, self.position.x, self.position.y, self.position.z)) end
        if requiemDebugEnabled() then print(string.format('%sSTART | token=%d | tier=%s | tool=%s | Security=%.1f | sweetCenter=%.1fdeg | sweetWidth=%.1fdeg | partial=%.1fdeg',
            TAG,
            session.token,
            tostring(session.tier),
            session.recordId,
            session.skill,
            math.deg(sweetAngle),
            math.deg(sweetWidthRadians()),
            math.deg(partialWidthRadians()))) end
    end
end

local function offerMinigame(data)
    if cfg.enabled ~= true or mini.enabled == false or session or type(data) ~= 'table' then return end
    local object = data.object
    if not object or not object:isValid() then return end
    local purpose = tostring(data.purpose or 'lock')
    local lockLevel = number(data.lockLevel, 0.0)
    local tierRow = nil
    if purpose == 'trap' then
        local wantedTier = math.max(1, math.min(5, math.floor(number(data.tier, 1))))
        for _, row in ipairs(cfg.lockTiers or {}) do
            if tonumber(row.tier) == wantedTier then tierRow = row; break end
        end
        if tierRow then lockLevel = number(data.lockLevel, number(tierRow.maxLevel, wantedTier * 20)) end
    else
        local keyRecordId = tostring(data.keyRecordId or '')
        if rules.isKeyOnlyLock(lockLevel, object.recordId, keyRecordId) then
            show('SecurityLockSpecial', nil, 'This lock can only be opened with its proper key.')
            if cfg.debugLogging ~= false then
                if requiemDebugEnabled() then print(string.format('%sBLOCK | object=%s | level=%.1f | key=%s | reason=explicit-key-only-lock',
                    TAG, tostring(object.recordId or '?'), lockLevel, keyRecordId ~= '' and keyRecordId or '<none>')) end
            end
            return
        end
        tierRow = rules.lockTier(lockLevel, object.recordId, keyRecordId)
    end
    if purpose ~= 'trap' and not tierRow then
        show('SecurityLockSpecial', nil, 'This lock requires its proper key.')
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(string.format('%sBLOCK | object=%s | level=%.1f | reason=key-only-special-lock',
                TAG, tostring(object.recordId or '?'), lockLevel)) end
        end
        return
    end

    local requiredTier = tierRow and math.max(1, math.floor(number(tierRow.tier, 1))) or 5
    local equipped, weakest, best, skeleton = chooseTool(requiredTier, true)
    local autoMode = lockpickAutoMode()

    local perkBonus = purpose ~= 'trap'
        and require('scripts.Requiem.pure_bonuses').effectMagnitude(self, 'lockpickingPerkBonus') or 0
    local perkTier = tierRow and rules.securityPerkTier(securityPerkStatus(), perkBonus) or 0
    local requiredPerk = tierRow and rules.requiredPerkTier(tierRow) or 0
    local normalAllowed = tierRow ~= nil and perkTier >= requiredPerk
    local chosen = nil
    local selection = nil

    local function showTrainingGate(tierName, perkName)
        if purpose == 'trap' then
            show('SecurityTrapRequiresTraining', { tier = tierName, perk = perkName }, 'Trap: insufficient Security training.')
        else
            show('SecurityLockRequiresTraining', { tier = tierName, perk = perkName }, 'Insufficient Security training.')
        end
    end

    local function showToolGate(tierName, toolName)
        if purpose == 'trap' then
            show('SecurityTrapRequiresLockpick', { tier = tierName, tool = toolName }, 'A better lockpick is required to disarm this trap.')
        else
            show('SecurityLockRequiresTool', { tier = tierName, tool = toolName }, 'A better lockpick is required.')
        end
    end

    -- Explicit equipment is authoritative. If the player has deliberately equipped
    -- a lockpick, never silently replace it with the Skeleton Key.
    if equipped then
        chosen = equipped
        selection = 'equipped'
        if not chosen.skeletonKey then
            if not tierRow then
                if purpose == 'trap' then
                    show('SecurityTrapDisarmFailed', nil, 'This trap cannot be classified for disarming.')
                else
                    show('SecurityLockSpecial', nil, 'This lock requires its proper key.')
                end
                return
            end
            if perkTier < requiredPerk then
                local tierName = localized(rules.tierNameKey(tierRow), nil, tostring(tierRow.tier))
                local perkName = localized(PERK_NAME_KEYS[requiredPerk], nil, tostring(requiredPerk))
                showTrainingGate(tierName, perkName)
                if cfg.debugLogging ~= false then
                    if requiemDebugEnabled() then print(string.format('%sBLOCK | object=%s | tier=%d | equipped=%s | perk=%d/%d | reason=equipped-perk',
                        TAG, tostring(object.recordId or '?'), tierRow.tier, chosen.recordId, perkTier, requiredPerk)) end
                end
                return
            end
            if chosen.toolTier < requiredTier then
                local tierName = localized(rules.tierNameKey(tierRow), nil, tostring(tierRow.tier))
                local toolName = localized(TOOL_NAME_KEYS[requiredTier], nil, tostring(requiredTier))
                showToolGate(tierName, toolName)
                if cfg.debugLogging ~= false then
                    if requiemDebugEnabled() then print(string.format('%sBLOCK | object=%s | tier=%d | equipped=%s toolTier=%d/%d | reason=equipped-too-weak',
                        TAG, tostring(object.recordId or '?'), tierRow.tier, chosen.recordId, chosen.toolTier, requiredTier)) end
                end
                return
            end
        end
    elseif autoMode == common.lockpickAutoManualValue then
        if purpose == 'trap' then
            show('SecurityTrapManualEquipRequired', nil, 'Equip a lockpick before attempting to disarm this trap.')
        else
            show('SecurityLockManualEquipRequired', nil, 'Equip a lockpick before attempting this lock.')
        end
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(string.format('%sBLOCK | object=%s | tier=%s | reason=manual-mode-no-equipped-pick',
                TAG, tostring(object.recordId or '?'), tostring(tierRow and tierRow.tier or 'SPECIAL'))) end
        end
        return
    else
        if not tierRow then
            if purpose == 'trap' then
                show('SecurityTrapDisarmFailed', nil, 'This trap cannot be classified for disarming.')
            else
                show('SecurityLockSpecial', nil, 'This lock requires its proper key.')
            end
            return
        end

        -- The Skeleton Key bypasses ordinary perk/tool gates. In "best" mode it
        -- is, by definition, the strongest available automatic choice. In
        -- "weakest sufficient" mode it is kept as a fallback only when no normal
        -- pick can satisfy the lock.
        if autoMode == common.lockpickAutoBestValue and skeleton then
            chosen = skeleton
            selection = 'auto-best-skeleton'
        else
            if perkTier < requiredPerk then
                if skeleton and autoMode == common.lockpickAutoWeakestValue and not weakest then
                    chosen = skeleton
                    selection = 'auto-weakest-skeleton-fallback'
                else
                    local tierName = localized(rules.tierNameKey(tierRow), nil, tostring(tierRow.tier))
                    local perkName = localized(PERK_NAME_KEYS[requiredPerk], nil, tostring(requiredPerk))
                    showTrainingGate(tierName, perkName)
                    if cfg.debugLogging ~= false then
                        if requiemDebugEnabled() then print(string.format('%sBLOCK | object=%s | tier=%d | perk=%d/%d | reason=perk',
                            TAG, tostring(object.recordId or '?'), tierRow.tier, perkTier, requiredPerk)) end
                    end
                    return
                end
            else
                if autoMode == common.lockpickAutoWeakestValue then
                    chosen = weakest
                    selection = 'auto-weakest'
                    if not chosen and skeleton then
                        chosen = skeleton
                        selection = 'auto-weakest-skeleton-fallback'
                    end
                else
                    chosen = best
                    selection = 'auto-best'
                    if skeleton and (not chosen or skeleton.quality > chosen.quality + 1e-6) then
                        chosen = skeleton
                        selection = 'auto-best-skeleton'
                    end
                end
            end

            if not chosen then
                local tierName = localized(rules.tierNameKey(tierRow), nil, tostring(tierRow.tier))
                local toolName = localized(TOOL_NAME_KEYS[requiredTier], nil, tostring(requiredTier))
                showToolGate(tierName, toolName)
                if cfg.debugLogging ~= false then
                    if requiemDebugEnabled() then print(string.format('%sBLOCK | object=%s | tier=%d | autoMode=%s | reason=no-sufficient-inventory-pick',
                        TAG, tostring(object.recordId or '?'), tierRow.tier, tostring(autoMode))) end
                end
                return
            end
        end
    end

    if not chosen then return end
    local skill = securitySkill()
    core.sendGlobalEvent('RequiemSecurityMinigameBegin', {
        player = self.object,
        object = object,
        purpose = purpose,
        trapId = tostring(data.trapId or ''),
        difficultyLevel = lockLevel,
        recordId = chosen.recordId,
        expectedTier = tierRow and tierRow.tier or 0,
        skill = skill,
        skeletonKey = chosen.skeletonKey,
        preferEquipped = selection == 'equipped',
        normalAllowed = normalAllowed,
        autoMode = autoMode,
        selection = selection,
    })

    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sOFFER ACCEPTED | purpose=%s | object=%s | level=%.1f tier=%s | selected=%s toolTier=%d | selection=%s | skeleton=%s',
            TAG,
            purpose,
            tostring(object.recordId or '?'),
            lockLevel,
            tostring(tierRow and tierRow.tier or 'SPECIAL'),
            chosen.recordId,
            chosen.toolTier,
            tostring(selection),
            tostring(chosen.skeletonKey))) end
    end
end

local function offerTrapDisarm(data)
    if type(data) ~= 'table' then return end
    data.purpose = 'trap'
    data.lockLevel = number(data.lockLevel, math.max(1, math.min(5, math.floor(number(data.tier, 1)))) * 20)
    offerMinigame(data)
end

local function onResult(data)
    if type(data) ~= 'table' then return end
    if session and data.token ~= nil and tonumber(data.token) ~= tonumber(session.token) then return end

    local result = tostring(data.result or '')
    if result == 'opened' or result == 'trap-disarmed' then
        local tierRow = nil
        for _, row in ipairs(cfg.lockTiers or {}) do if tonumber(row.tier) == tonumber(data.tier) then tierRow = row; break end end
        local tierName = localized(rules.tierNameKey(tierRow), nil, tostring(data.tier or ''))
        if result == 'trap-disarmed' then
            show('SecurityTrapDisarmedWithLockpick', { tier = tierName }, 'Trap disarmed.')
        else
            show('SecurityLockOpened', { tier = tierName }, 'Lock opened.')
        end
        local xpTable = mini.successXpByTier or {}
        local tier = math.max(1, math.min(5, math.floor(number(data.tier, 1))))
        local rawXp = math.max(0.0, number(xpTable[tier], 0.0))
        if rawXp > 0.0
            and I.RequiemLeveling
            and type(I.RequiemLeveling.addSkillUseXp) == 'function'
        then
            local source = (result == 'trap-disarmed' and 'trap-disarm-tier-' or 'lockpicking-tier-') .. tostring(tier)
            local okXp, accepted, awarded, category, multiplier = pcall(
                I.RequiemLeveling.addSkillUseXp,
                'security',
                rawXp,
                source
            )
            if cfg.debugLogging ~= false then
                if requiemDebugEnabled() then print(string.format(
                    '%sSUCCESS XP | purpose=%s | tier=%d | raw=%.2f | ok=%s | accepted=%s | awarded=%s | class=%s | learning=%s',
                    TAG,
                    result == 'trap-disarmed' and 'trap' or 'lock',
                    tier,
                    rawXp,
                    tostring(okXp),
                    tostring(accepted),
                    tostring(awarded),
                    tostring(category),
                    tostring(multiplier)
                )) end
            end
        end
    elseif result == 'key-only' then
        show('SecurityLockSpecial', nil, 'This lock can only be opened with its proper key.')
    elseif result == 'broke' then
        show('SecurityLockpickInsufficientCondition', nil, 'The lockpick broke.')
    elseif result == 'depleted' or result == 'tool-missing' then
        show('SecurityLockpickDepleted', nil, 'The lockpick is no longer available.')
    elseif result == 'trap-present' then
        show('SecurityTrapMustBeHandledFirst', nil, 'A trap must be dealt with before the lock can be picked.')
    elseif result == 'trap-missing' then
        show('SecurityTrapAlreadyGone', nil, 'The trap is no longer armed.')
    elseif result == 'trap-clear-failed' then
        show('SecurityTrapDisarmFailed', nil, 'The trap could not be disarmed.')
    elseif result ~= '' and result ~= 'changed' then
        show('SecurityMinigameFailed', nil, 'Lockpicking failed.')
    end

    if session then
        closing = true
        local beforeClosePos = self.position
        local startPos = session.startPlayerPos or beforeClosePos
        local preCloseDisplacement = (beforeClosePos - startPos):length()
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(string.format('%sPLAYER PRE-CLOSE | token=%d | result=%s | pos=(%.2f,%.2f,%.2f) | displacementFromStart=%.3f',
                TAG, session.token, result, beforeClosePos.x, beforeClosePos.y, beforeClosePos.z, preCloseDisplacement)) end
        end
        postCloseProbe = {
            startPos = beforeClosePos,
            started = core.getRealTime(),
            stage = 1,
            result = result,
        }
        destroyOverlay()
        -- Match Skyrim-Inspired Lockpicking: do not tear Interface down in the
        -- same frame as unlock + scene removal. This avoids a camera/UI transition
        -- racing the deferred world-object teleports/removals.
        async:newUnsavableSimulationTimer(0.25, function()
            if not session and I.UI.getMode() == I.UI.MODE.Interface then
                pcall(I.UI.removeMode, I.UI.MODE.Interface)
            end
        end)
        restoreMinigameEquipment('result-' .. (result ~= '' and result or 'unknown'))
        resetLocalState()
    end
    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sRESULT | %s | before=%s after=%s strainDamage=%s', TAG, result, tostring(data.before), tostring(data.after), tostring(data.damage))) end
    end
end


local function onReEquipPick(data)
    if type(data) ~= 'table' then return end
    local pick = data.object
    if not pick or not pick:isValid() then return end
    local okEquip, errEquip = pcall(function()
        local equipment = Actor.getEquipment(self)
        equipment[Actor.EQUIPMENT_SLOT.CarriedRight] = pick
        Actor.setEquipment(self, equipment)
    end)
    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sPICK RE-EQUIP | token=%s | record=%s | ok=%s | error=%s',
            TAG, tostring(data.token or '?'), tostring(pick.recordId or '?'), tostring(okEquip), tostring(okEquip and 'none' or errEquip))) end
    end
end

local function onCondition(data)
    if not session or type(data) ~= 'table' or tonumber(data.token) ~= tonumber(session.token) then return end
    session.condition = math.max(0.0, number(data.condition, session.condition))
    session.maxCondition = math.max(0.0, number(data.maxCondition, session.maxCondition))
    refreshActiveSelectorCondition()
end

local function lockpickCameraViewName()
    local mode = lockView.mode()
    if mode == camera.MODE.FirstPerson then return 'first' end
    if mode == camera.MODE.ThirdPerson or mode == camera.MODE.Preview then return 'third' end
    return 'other'
end

local function playPickHandTransition(action)
    -- Keep the native ready pose on the torso and camera bone while the hand
    -- plays the installed model's actual equip/unequip keys.
    -- OpenMW retains the final pose until released. Replaying the same group
    -- with new keys only takes effect after its finished state is cleared.
    animation.cancel(self, 'pickprobe')
    I.AnimationController.playBlendedAnimation('pickprobe', {
        startKey = action .. ' start', stopKey = action .. ' stop',
        blendMask = animation.BLEND_MASK.RightArm, priority = animation.PRIORITY.Weapon,
        autoDisable = false,
    })
end

local function beginPlayerPickSwap(pick, reason)
    if not pick or not pick:isValid() then return false end
    local okPick, isPick = pcall(Lockpick.objectIsInstance, pick)
    if not okPick or isPick ~= true then return false end

    local current = currentRightHand()
    if current and current:isValid() and current == pick then
        activeMinigamePick = pick
        return false
    end

    activeMinigamePick = pick
    pickEquipGuardUntil = 0.0

    -- Leave the arms free for the native sheath/draw before resuming tool use.
    stopLockpickLoop('swap')
    local armOnly = lockView.mode() == camera.MODE.FirstPerson and I.AnimationController
        and animation.getTextKeyTime(self, 'pickprobe: unequip start') ~= nil
        and animation.getTextKeyTime(self, 'pickprobe: unequip stop') ~= nil
        and animation.getTextKeyTime(self, 'pickprobe: equip start') ~= nil
        and animation.getTextKeyTime(self, 'pickprobe: equip stop') ~= nil
    local phase = 'sheath'
    if armOnly and animation.isPlaying(self, 'pickprobe') then
        phase = 'await-ready'
    elseif armOnly then
        playPickHandTransition('unequip')
    else
        setStance(Actor.STANCE.Nothing)
    end
    playerPickSwap = {
        armOnly = armOnly,
        pick = pick,
        recordId = tostring(pick.recordId or '?'),
        reason = tostring(reason or 'selector'),
        phase = phase,
        phaseStarted = core.getRealTime(),
    }
    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sPLAYER PICK SWAP BEGIN | reason=%s | to=%s | view=%s', TAG,
            tostring(reason or '?'), tostring(pick.recordId or '?'), lockpickCameraViewName())) end
    end
    return true
end

local function onToolReplaced(data)
    if not session or type(data) ~= 'table' or tonumber(data.token) ~= tonumber(session.token) then return end

    -- Capture the nominal pose of the pick that just broke before switching the UI
    -- metadata to the replacement. The global authority keeps the zero-condition
    -- native Lockpick alive until this fall animation ends.
    if sceneAnchor then
        brokenPickStartPos, brokenPickStartRot = pickPose(lastMousePos, lockAngle)
    end

    session.recordId = tostring(data.recordId or session.recordId or '')
    session.toolName = tostring(data.toolName or session.recordId)
    session.icon = tostring(data.icon or session.icon or '')
    session.toolTier = math.max(1, math.floor(number(data.toolTier, session.toolTier or session.tier)))
    session.quality = number(data.quality, session.quality)
    session.condition = number(data.condition, 0.0)
    session.maxCondition = number(data.maxCondition, session.maxCondition)
    session.skeletonKey = data.skeletonKey == true
    if lockView.mode() ~= camera.MODE.FirstPerson or not beginPlayerPickSwap(data.pickObject, 'replacement') then
        equipMinigamePick(data.pickObject, 'replacement')
    end
    turning = false
    blockedPressureTime = 0.0
    pendingStrainSeconds = 0.0
    strainFlushElapsed = 0.0
    blockedAttemptOccurred = false
    blockedAttemptSeverity = 1.0
    selectionPending = false
    lockAngle = 0.0
    replacementPauseRemaining = 0.0
    pickWasShaking = false
    stopRattleSound()
    playSound(BREAK_SOUND, 0.65)
    publishRotorPose()

    pickAnimationElapsed = 0.0
    if data.brokenVisual == true and brokenPickStartPos and brokenPickStartRot then
        pickAnimationPhase = 'drop'
        publishBrokenPickPose(0.0)
    else
        pickAnimationPhase = 'replacement-gap'
    end

    show('SecurityLockpickInsufficientCondition', nil, 'The lockpick broke under excessive pressure.')
    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sTOOL BROKE | token=%d | broken=%s | replacement=%s | q=%.2f | condition=%.2f/%.2f | phase=%s',
            TAG, session.token, tostring(data.brokenRecordId or '?'), session.recordId,
            session.quality, session.condition, session.maxCondition, tostring(pickAnimationPhase))) end
    end
end


local function updatePlayerPickSwap(now)
    local swap = playerPickSwap
    if not swap then return false end
    if not session or closing then
        clearPlayerPickSwap()
        return false
    end
    if not swap.pick:isValid() then
        forceCancelMinigame('tool-changed', true)
        return false
    end

    local elapsed = math.max(0.0, number(now, core.getRealTime()) - number(swap.phaseStarted, now))
    if swap.armOnly and animation.isPlaying(self, 'pickprobe') then return true end
    if swap.phase == 'await-ready' then
        playPickHandTransition('unequip')
        swap.phase = 'sheath'
        return true
    end
    if swap.phase == 'sheath' then
        local duration = math.max(0.02, number(mini.playerLockpickSwapSheathSeconds, 0.30))
        if not swap.armOnly and elapsed < duration then return true end

        local ok = setRightHand(swap.pick)
        if not ok then
            forceCancelMinigame('tool-changed', true)
            return false
        end
        if swap.armOnly then
            playPickHandTransition('equip')
        else
            setStance(Actor.STANCE.Weapon)
        end
        swap.phase = 'draw'
        swap.phaseStarted = number(now, core.getRealTime())
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(string.format('%sPLAYER PICK SWAP DRAW | reason=%s | to=%s | ok=%s | view=%s', TAG,
                swap.reason, swap.recordId, tostring(ok), lockpickCameraViewName())) end
        end
        return true
    end

    if swap.phase == 'draw' then
        local duration = math.max(0.02, number(mini.playerLockpickSwapDrawSeconds, 0.22))
        if not swap.armOnly and elapsed < duration then return true end

        local reason = swap.reason
        local recordId = swap.recordId
        clearPlayerPickSwap()
        pickEquipGuardUntil = now + math.max(0.0, number(mini.playerPickEquipGuardSeconds, 0.55))
        -- Manual selection waits here. After a break, the drop/gap sequence
        -- releases the spent pick and starts insertion once the hand is ready.
        if pickAnimationPhase == 'switch-wait' then
            pickAnimationPhase = 'insert'
            pickAnimationElapsed = 0.0
            initialToolInsertActive = false
            playPickMovementSound()
            publishPickInsertionPose(0.0)
        end
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(string.format('%sPLAYER PICK SWAP END | reason=%s | to=%s | view=%s', TAG,
                reason, recordId, lockpickCameraViewName())) end
        end
        return false
    end

    playerPickSwap = nil
    return false
end


local function onToolSelected(data)
    if not session or type(data) ~= 'table' or tonumber(data.token) ~= tonumber(session.token) then return end
    selectionPending = false
    if data.ok ~= true then
        show('SecurityPickSelectorUnavailable', nil, 'That lockpick is no longer available.')
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(string.format('%sSELECTOR REJECTED | token=%d | requested=%s | reason=%s',
                TAG, session.token, tostring(data.recordId or '?'), tostring(data.reason or '?'))) end
        end
        destroyOverlay()
        makeOverlay(session)
        return
    end

    session.recordId = tostring(data.recordId or session.recordId or '')
    session.toolName = tostring(data.toolName or session.recordId)
    session.icon = tostring(data.icon or '')
    session.toolTier = math.max(1, math.floor(number(data.toolTier, session.tier)))
    session.quality = number(data.quality, session.quality)
    session.condition = number(data.condition, session.condition)
    session.maxCondition = number(data.maxCondition, session.maxCondition)
    session.skeletonKey = data.skeletonKey == true
    local swapStarted = showActorTool(lockView.mode()) and beginPlayerPickSwap(data.pickObject, 'selector')
    if not swapStarted then equipMinigamePick(data.pickObject, 'selector') end

    turning = false
    lockAngle = 0.0
    blockedPressureTime = 0.0
    pendingStrainSeconds = 0.0
    strainFlushElapsed = 0.0
    blockedAttemptOccurred = false
    blockedAttemptSeverity = 1.0
    pickWasShaking = false
    stopRattleSound()
    publishRotorPose(not swapStarted)

    destroyOverlay()
    makeOverlay(session)
    pickAnimationPhase = swapStarted and 'switch-wait' or 'insert'
    pickAnimationElapsed = 0.0
    initialToolInsertActive = false
    if not swapStarted then
        playPickMovementSound()
        publishPickInsertionPose(0.0)
    end

    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sSELECTOR APPLIED | token=%d | tool=%s | q=%.2f | condition=%.2f/%.2f | actorSwap=%s | phase=%s',
            TAG, session.token, session.recordId, session.quality, session.condition, session.maxCondition,
            tostring(swapStarted), tostring(pickAnimationPhase))) end
    end
end


-- Display only: the existing overlay owns mouse tension/angle, the selector
-- owns W/S/arrows, and native Interface exit owns Escape and its animation.
function controlHints.update()
    if not session or not overlayElement or closing or controlsHelpActive
        or I.UI.getMode()~='Interface' or not itemPicker.keyboardAllowed('security-lockpick-selector') then
        controlHints.destroy();return
    end
    local screen=screenSize()
    local ready=sceneReady and replacementPauseRemaining<=0 and pickAnimationPhase==nil
        and not selectionPending and not successPending
    local neutral=lockAngle<=math.rad(1.0)
    local angle=ready and not turning and neutral
    local tension=ready and (turning or neutral)
    local change=sceneReady and not selectionPending and pickAnimationPhase==nil and not successPending
        and not turning and neutral and #selectorChoices>1
    local stamp=table.concat({screen.x,screen.y,tostring(angle),tostring(tension),tostring(change)},':')
    if controlHints.surface and controlHints.stamp==stamp then return end
    local hints=require('scripts.Requiem.loadout_action_hints')
    if not controlHints.surface then controlHints.surface=hints.new{passive=true} end
    controlHints.surface.update(screen,{
        {id='lockAngle',keyLabel=L('SecurityMinigameMouseControl'),label=L('SecurityMinigameAngleAction'),enabled=angle},
        {id='lockTension',keyLabel=L('SettingsBindingMouseLeft'),label=L('SecurityMinigameTensionAction'),enabled=tension},
        {id='lockTool',keyLabel=hints.keyLabel('W')..'/'..hints.keyLabel('S'),label=L('SecurityMinigameToolAction'),enabled=change},
        {id='lockExit',keyLabel=hints.keyLabel('Escape'),label=L('SecurityMinigameExitAction')},
    })
    controlHints.stamp=stamp
end

local function onKeyPress(key)
    if not session or not overlayElement or not itemPicker.keyboardAllowed('security-lockpick-selector') then return end
    local direction=itemPicker.navigationDirection(key)
    if not direction then return end
    local selectedIndex=nil
    for index,choice in ipairs(selectorChoices) do
        if tostring(choice.recordId)==tostring(session.recordId) then selectedIndex=index; break end
    end
    -- This selector shows its whole small tool catalogue. Reuse the ordinary
    -- selection transaction and its tension/animation/pending gates; moving the
    -- highlight must never apply tension, wear, or attempt to open the lock.
    local nextIndex=itemPicker.selectionStep(#selectorChoices,selectedIndex,direction,0,math.max(1,#selectorChoices))
    local choice=nextIndex and selectorChoices[nextIndex] or nil
    if choice then requestLockpickSelection(choice.recordId) end
end

local function onFrame()
    controlHints.update()
    if lockWindow.redraw then
        local size=screenSize()
        if size.x~=lockWindow.screen.x or size.y~=lockWindow.screen.y then lockWindow.redraw() end
    end
    -- Keep physical equipment presentation out of onUpdate(). onUpdate already
    -- sits at LuaJIT's upvalue ceiling. Equipment restoration continues even after
    -- the lock session itself has ended, because it must wait for native stance
    -- transitions instead of teleporting a weapon into the hand in one frame.
    local now = core.getRealTime()
    updateMinigameEquipmentRestore(now)
    if minigameEquipmentRestore then
        legacyUseTriggered = false
        return
    end
    if session then
        if Actor.isDead(self) or (self.position - session.startPlayerPos):length() > session.maxDisplacement then
            forceCancelMinigame('interrupted', true)
            return
        end
        if not lockView.update() then
            forceCancelMinigame('camera-changed', true)
            return
        end
        self.controls.movement = 0
        self.controls.sideMovement = 0
        self.controls.sneak = session.openingSneak
        self.controls.yawChange = 0
        self.controls.pitchChange = 0
        self.controls.jump = false
        self.controls.use = self.ATTACK_TYPE.NoAttack
        if session.entryProbePending then
            local traps = I.RequiemHiddenTraps
            if traps and traps.isProbePresentationPending and traps.isProbePresentationPending() then return end
            session.entryProbePending = nil
            session.entryHolster = require('scripts.Requiem.security_tool_holster').begin()
            if not session.entryHolster then
                equipMinigamePick(session.entryPick, 'minigame-start')
                session.entryPick = nil
            end
        end
        if session.entryHolster then
            if require('scripts.Requiem.security_tool_holster').waiting(session.entryHolster) then return end
            if session.entryHolster.failed then forceCancelMinigame('weapon-sheath-failed', true); return end
            equipMinigamePick(session.entryPick, 'minigame-start')
            session.entryHolster, session.entryPick = nil, nil
        end
        updatePlayerPickSwap(now)
        if playerPickSwap == nil then
            maintainMinigamePickGuard(now)
        end
    end
    if session or cfg.enabled ~= true or mini.enabled == false then
        legacyUseTriggered = false
        return
    end
    local held = physicalUseHeld()
    if not held then
        legacyUseTriggered = false
        return
    end
    if not equippedLockpick() then
        legacyUseTriggered = false
        return
    end

    -- Never allow OpenMW's native random PickProbe resolution to run in parallel
    -- with the activation-driven Requiem minigame.
    self.controls.use = self.ATTACK_TYPE.NoAttack
    if legacyUseTriggered then return end
    local object, lockLevel = aimedLockedObject()
    if not object then return end
    legacyUseTriggered = true
    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sLEGACY PICK USE BLOCKED | object=%s | level=%.1f | use normal Activate to open the minigame', TAG, tostring(object.recordId or '?'), lockLevel)) end
    end
end

local function probePostClose()
    if not postCloseProbe then return end
    local elapsed = core.getRealTime() - postCloseProbe.started
    local targets = { 0.10, 0.35, 0.70 }
    local target = targets[postCloseProbe.stage]
    if not target or elapsed < target then return end
    local pos = self.position
    local displacement = (pos - postCloseProbe.startPos):length()
    if cfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sPLAYER POST-CLOSE | stage=%d | t=%.2f | result=%s | pos=(%.2f,%.2f,%.2f) | displacement=%.3f',
            TAG, postCloseProbe.stage, elapsed, tostring(postCloseProbe.result),
            pos.x, pos.y, pos.z, displacement)) end
    end
    postCloseProbe.stage = postCloseProbe.stage + 1
    if postCloseProbe.stage > #targets then postCloseProbe = nil end
end

local function updateReplacementGap()
    if playerPickSwap or pickAnimationElapsed < math.max(0.0, number(mini.replacementGapSeconds, 0.08)) then return end
    core.sendGlobalEvent('RequiemSecurityMinigameDiscardBrokenPick', {
        player = self.object,
        token = session.token,
        reason = 'replacement-ready',
    })
    destroyOverlay()
    makeOverlay(session)
    pickAnimationPhase = 'insert'
    pickAnimationElapsed = 0.0
    playPickMovementSound()
    publishPickInsertionPose(0.0)
end

local function updateSceneEntry(dt)
    if session.entryHolster or session.entryProbePending then return end
    sceneSettleRemaining = math.max(0.0, sceneSettleRemaining - dt)
    if sceneSettleRemaining <= 0.0 and not lockView.waitingForDraw() then
        captureSceneAnchor()
        pickAnimationPhase = 'insert'
        pickAnimationElapsed = 0.0
        initialToolInsertActive = true
        playPickMovementSound()
        publishInitialScene(0.0, 0.0)
        sceneReady = true
        pickDirty = false
        if cfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(string.format('%sSCENE READY | token=%d | settle=%.3fs',
                TAG, session.token, number(mini.sceneSettleSeconds, 0.08))) end
        end
    end
end

local function onUpdate()
    probePostClose()
    if not session then return end

    local now = core.getRealTime()
    local dt = lastRealTime and math.max(0.0, now - lastRealTime) or 0.0
    lastRealTime = now
    if dt <= 0 then return end

    -- Diagnose real actor displacement while the minigame is still open. This is
    -- deliberately observational only: Requiem never teleports/restores the player.
    sessionDriftProbeElapsed = sessionDriftProbeElapsed + dt
    if sessionDriftProbeElapsed >= 0.20 and session.startPlayerPos then
        sessionDriftProbeElapsed = 0.0
        local drift = (self.position - session.startPlayerPos):length()
        if drift >= 0.50 and math.abs(drift - sessionDriftLastReported) >= 0.25 then
            sessionDriftLastReported = drift
            if cfg.debugLogging ~= false then
                if requiemDebugEnabled() then print(string.format('%sPLAYER SESSION DRIFT | token=%d | pos=(%.2f,%.2f,%.2f) | displacement=%.3f',
                    TAG, session.token, self.position.x, self.position.y, self.position.z, drift)) end
            end
        end
    end

    if not sceneReady then
        updateSceneEntry(dt)
        return
    end

    updateLockpickLoop('update')

    -- Final scene polish. A successful lock stays visibly turned while both tools
    -- withdraw, and only then is the authoritative unlock/disarm event sent. On
    -- cancel, return the cylinder to zero first, then withdraw the tools. This is
    -- presentation-only: it does not alter success, wear, XP, traps, or ownership.
    if exitAnimation ~= nil then
        local exit = exitAnimation
        exit.elapsed = exit.elapsed + dt

        if exit.phase == 'return' then
            local duration = math.max(0.01, number(mini.cancelReturnSeconds, 0.18))
            local t = clamp01(exit.elapsed / duration)
            lockAngle = math.max(0.0, number(exit.startLockAngle, 0.0) * (1.0 - smoothStep01(t)))
            publishRotorPose(true)
            if t >= 1.0 then
                lockAngle = 0.0
                publishRotorPose(true)
                exit.phase = 'withdraw'
                exit.elapsed = 0.0
                if cfg.debugLogging ~= false then
                    if requiemDebugEnabled() then print(TAG .. 'EXIT RETURN END | token=' .. tostring(session.token)) end
                end
            end
            return
        end

        if exit.phase == 'withdraw' then
            local duration
            if exit.kind == 'success' then
                duration = math.max(0.01, number(mini.successWithdrawSeconds, 0.24))
                lockAngle = math.pi / 2
            else
                duration = math.max(0.01, number(mini.cancelWithdrawSeconds, 0.24))
                lockAngle = 0.0
            end
            local t = clamp01(exit.elapsed / duration)
            local remaining = 1.0 - t
            local pickProgress = clamp01(number(exit.pickStartProgress, 1.0) * remaining)
            local wrenchProgress = clamp01(number(exit.wrenchStartProgress, 1.0) * remaining)
            publishInitialScene(pickProgress, wrenchProgress)

            if t >= 1.0 then
                if exit.kind == 'success' then
                    local pending = pendingStrainSeconds
                    pendingStrainSeconds = 0.0
                    strainFlushElapsed = 0.0
                    successSent = true
                    exitAnimation = nil
                    if cfg.debugLogging ~= false then
                        if requiemDebugEnabled() then print(TAG .. 'EXIT WITHDRAW END | kind=success | token=' .. tostring(session.token)) end
                    end
                    core.sendGlobalEvent('RequiemSecurityMinigameSuccess', {
                        player = self.object,
                        token = session.token,
                        pendingStrainSeconds = pending,
                    })
                else
                    local token = session.token
                    local reason = exit.reason or 'cancel'
                    if cfg.debugLogging ~= false then
                        if requiemDebugEnabled() then print(TAG .. 'EXIT WITHDRAW END | kind=cancel | token=' .. tostring(token)) end
                    end
                    core.sendGlobalEvent('RequiemSecurityMinigameCancel', {
                        player = self.object,
                        token = token,
                        reason = reason,
                    })
                    destroyOverlay()
                    restoreMinigameEquipment(reason)
                    resetLocalState()
                    pcall(I.UI.removeMode, I.UI.MODE.Interface)
                end
            end
            return
        end
    end

    -- Presentation-only pick animation. Input stays locked while the pick is
    -- entering the keyway or while a broken pick falls away.
    if pickAnimationPhase ~= nil then
        pickAnimationElapsed = pickAnimationElapsed + dt

        if pickAnimationPhase == 'insert' then
            local pickDuration = math.max(0.01, number(mini.pickInsertSeconds, 0.34))
            local duration = pickDuration
            if initialToolInsertActive then
                duration = math.max(duration, math.max(0.01, number(mini.wrenchInsertSeconds, 0.32)))
            end
            local t = clamp01(pickAnimationElapsed / duration)
            if initialToolInsertActive then
                local pickT = clamp01(pickAnimationElapsed / pickDuration)
                local wrenchDuration = math.max(0.01, number(mini.wrenchInsertSeconds, 0.32))
                local wrenchT = clamp01(pickAnimationElapsed / wrenchDuration)
                publishInitialToolInsertionPose(pickT, wrenchT)
            else
                publishPickInsertionPose(clamp01(pickAnimationElapsed / pickDuration))
            end
            if t >= 1.0 then
                pickAnimationPhase = nil
                pickAnimationElapsed = 0.0
                if initialToolInsertActive then
                    initialToolInsertActive = false
                    publishInitialScene(nil, nil)
                    if cfg.debugLogging ~= false then
                        if requiemDebugEnabled() then print(TAG .. 'TOOLS INSERT END | token=' .. tostring(session.token) .. ' | pick=' .. tostring(session.recordId) .. ' | wrench=separate-3d') end
                    end
                else
                    publishPickPose()
                    if cfg.debugLogging ~= false then
                        if requiemDebugEnabled() then print(TAG .. 'PICK INSERT END | token=' .. tostring(session.token) .. ' | tool=' .. tostring(session.recordId)) end
                    end
                end
            end
        elseif pickAnimationPhase == 'drop' then
            local duration = math.max(0.01, number(mini.breakDropSeconds, 0.30))
            local t = clamp01(pickAnimationElapsed / duration)
            publishBrokenPickPose(t)
            if t >= 1.0 then
                pickAnimationPhase = 'replacement-gap'
                pickAnimationElapsed = 0.0
                brokenPickStartPos = nil
                brokenPickStartRot = nil
                if cfg.debugLogging ~= false then
                    if requiemDebugEnabled() then print(TAG .. 'BROKEN PICK DROP END | token=' .. tostring(session.token)) end
                end
            end
        elseif pickAnimationPhase == 'replacement-gap' then
            updateReplacementGap()
        end
        return
    end

    -- On a successful full turn, keep the lock visibly at 90 degrees for a short
    -- Skyrim-style beat, then withdraw both tools before the global authority
    -- actually unlocks/disarms and removes the scene.
    if successPending then
        if not successSent and exitAnimation == nil then
            successHoldRemaining = math.max(0.0, successHoldRemaining - dt)
            if successHoldRemaining <= 0.0 then
                if cfg.debugLogging ~= false then
                    if requiemDebugEnabled() then print(TAG .. 'SUCCESS HOLD END | token=' .. tostring(session.token)) end
                end
                beginSuccessExit()
            end
        end
        return
    end

    if pickDirty and replacementPauseRemaining <= 0.0 and not turning then
        publishPickPose()
        pickDirty = false
    end

    local turnSpeed = math.rad(number(mini.turnSpeedDegreesPerSecond, 135.0))
    local returnSpeed = turnSpeed * number(mini.returnSpeedMultiplier, 1.25)
    local fullTurn = math.pi / 2
    local beforeLockAngle = lockAngle

    if turning then
        local allowed = maxTurnForPick(lastPickAngle)
        lockAngle = math.min(allowed, lockAngle + turnSpeed * dt)

        local blocked = allowed < (fullTurn - 0.001) and lockAngle >= (allowed - 0.001)
        if blocked then
            if not soundIsPlaying(RATTLE_SOUND) then playSound(RATTLE_SOUND, 0.48) end
            blockedAttemptOccurred = true
            local allowedRatio = math.max(0.0, math.min(1.0, allowed / fullTurn))
            local sevMin = math.max(0.0, number(mini.failedAttemptSeverityMin, 0.75))
            local sevMax = math.max(sevMin, number(mini.failedAttemptSeverityMax, 1.50))
            blockedAttemptSeverity = math.max(blockedAttemptSeverity, sevMax - (sevMax - sevMin) * allowedRatio)
            local before = blockedPressureTime
            blockedPressureTime = blockedPressureTime + dt
            pickWasShaking = true
            publishShakenToolPoses(blockedPressureTime)
            local grace = math.max(0.0, number(mini.strainGraceSeconds, 0.35))
            local beforeDamageTime = math.max(0.0, before - grace)
            local afterDamageTime = math.max(0.0, blockedPressureTime - grace)
            local damagingDt = math.max(0.0, afterDamageTime - beforeDamageTime)
            if damagingDt > 0.0 then
                pendingStrainSeconds = pendingStrainSeconds + damagingDt
                strainFlushElapsed = strainFlushElapsed + dt
                if strainFlushElapsed >= math.max(0.03, number(mini.strainFlushIntervalSeconds, 0.10)) then
                    flushStrain()
                end
            end
        else
            blockedPressureTime = 0.0
            stopRattleSound()
            if pickWasShaking then
                pickWasShaking = false
                publishPickPose()
                publishRotorPose(true)
            end
        end

        if lockAngle >= (fullTurn - 0.001) then
            -- Snap to the exact visual end-stop, publish that pose first, and only
            -- then start the success hold. z71g resolved/removes the scene before
            -- the player could really see the final 90-degree turn.
            lockAngle = fullTurn
            turning = false
            blockedPressureTime = 0.0
            if pickWasShaking then
                pickWasShaking = false
                publishPickPose()
                publishRotorPose(true)
            end
            blockedAttemptOccurred = false
            blockedAttemptSeverity = 1.0
            successPending = true
            closing = true
            stopRattleSound()
            if not successSoundPlayed then
                playSound(SUCCESS_SOUND, 0.75)
                successSoundPlayed = true
            end
            successHoldRemaining = math.max(0.0, number(mini.successHoldSeconds, 0.45))
            publishRotorPose(true)
            if cfg.debugLogging ~= false then
                if requiemDebugEnabled() then print(string.format('%sSUCCESS HOLD BEGIN | token=%d | hold=%.3fs',
                    TAG, session.token, successHoldRemaining)) end
            end
            return
        end
    else
        blockedPressureTime = 0.0
        stopRattleSound()
        if pickWasShaking then
            pickWasShaking = false
            publishPickPose()
        end
        lockAngle = math.max(0.0, lockAngle - returnSpeed * dt)
    end

    -- The cylinder and knife rotate under torque. The pick handle stays almost
    -- anchored while its tip tracks the moving keyway point, so the player looks
    -- like they are holding the pick steady rather than rotating both tools.
    if math.abs(lockAngle - beforeLockAngle) > 0.000001 then
        -- When blocked, the wrench pose was already published with shake; update
        -- only the cylinder so the base wrench pose does not overwrite that jitter.
        publishRotorPose(not pickWasShaking)
    end
end

local function onUiModeChanged(data)
    if not session or type(data) ~= 'table' then return end
    if data.oldMode == 'Interface' then
        -- Once success has reached the full 90-degree turn, it is committed: Esc
        -- must not retroactively cancel it. Likewise, during an animated cancel we
        -- temporarily restore Interface mode so the camera/cursor host stays stable
        -- until the visible return/withdraw sequence is finished.
        if closing then
            if successPending or exitAnimation ~= nil then
                pcall(I.UI.addMode, I.UI.MODE.Interface, { windows = {} })
                if cfg.debugLogging ~= false then
                    if requiemDebugEnabled() then print(TAG .. 'UI MODE EXIT | held for exit animation | token=' .. tostring(session.token)) end
                end
            end
            return
        end

        local now = core.getRealTime()
        local ignoreUntil = number(session.uiExitIgnoreUntil, 0.0)
        if session.purpose == 'trap' and now < ignoreUntil then
            if cfg.debugLogging ~= false then
                if requiemDebugEnabled() then print(string.format('%sUI MODE EXIT | ignored stale trap-start transition | token=%s | remaining=%.3fs',
                    TAG, tostring(session.token), math.max(0.0, ignoreUntil - now))) end
            end
            return
        end
        if cfg.debugLogging ~= false then if requiemDebugEnabled() then print(TAG .. 'UI MODE EXIT | animated cancel') end end
        beginCancelExit('ui-exit')
        if session and exitAnimation ~= nil then
            pcall(I.UI.addMode, I.UI.MODE.Interface, { windows = {} })
        end
    end
end

local function onSave()
    return {
        camera = lockView.savedCamera(),
        previousHand = minigameEquipmentCaptured and {item = preMinigameRight, stance = preMinigameStance}
            or minigameEquipmentRestore and {item = minigameEquipmentRestore.previous, stance = minigameEquipmentRestore.previousStance},
        controlsHintVersion = controlsHintVersion,
        -- Legacy field retained for old saves/tools; v2 is tracked separately.
        controlsHintShown = controlsHintVersion >= CONTROLS_HELP_VERSION,
    }
end

local function onLoad(data)
    minigameEquipmentRestore = nil
    resetLocalState(data and data.camera)
    if data and data.previousHand then
        minigameEquipmentCaptured = true
        preMinigameRight, preMinigameStance = data.previousHand.item, data.previousHand.stance
        restoreMinigameEquipment('load')
    end
    if type(data) == 'table' and tonumber(data.controlsHintVersion) ~= nil then
        controlsHintVersion = math.max(0, math.floor(number(data.controlsHintVersion, 0)))
    elseif type(data) == 'table' and data.controlsHintShown == true then
        -- Old z73e-z73q acknowledgement counts as v1, so the new useful v2 help
        -- appears exactly once even on an existing test save.
        controlsHintVersion = 1
    else
        controlsHintVersion = 0
    end
end

local function onInit()
    minigameEquipmentRestore = nil
    resetLocalState()
    controlsHintVersion = 0
    postCloseProbe = nil
    legacyUseTriggered = false
    if cfg.debugLogging ~= false then if requiemDebugEnabled() then print(TAG .. 'PLAYER READY | v0.96z80zh | NATIVE ITEM PICK + SAFE DAE LOCK + fixed-zero keyway + custom DAE tension wrench + controlled local pivot/depth + third-person scaled scene anchor + CLASSIC CIRCULAR KEYHOLE ACTIVE + TRUE KEYHOLE APERTURE + visibility-tuned SecretMaster/Skeleton pass + stable lower-slot wrench + centred circular chamber + non-inverted controls + dual-tool blocked shake + fixed broken-pick cleanup + lockpicking audio + pick insert/drop + success/cancel exit animations | real Lockpick item visual | equipped pick authoritative + configurable auto best/weakest/manual | pressure grace=0.35s | pressure damage | success wear=OFF') end end
end

return {
    engineHandlers = {
        onInit = onInit,
        onLoad = onLoad,
        onSave = onSave,
        onUpdate = onUpdate,
        onFrame = onFrame,
        onTeleported = function() forceCancelMinigame('teleported', true) end,
        onInactive = function() forceCancelMinigame('inactive', true) end,
        onKeyPress = onKeyPress,
    },
    eventHandlers = {
        RequiemSecurityMinigameOffer = offerMinigame,
        RequiemSecurityTrapDisarmOffer = offerTrapDisarm,
        RequiemSecurityMinigameStart = startMinigame,
        RequiemSecurityMinigameResult = onResult,
        RequiemSecurityMinigameCondition = onCondition,
        RequiemSecurityMinigameToolReplaced = onToolReplaced,
        RequiemSecurityMinigameToolSelected = onToolSelected,
        RequiemSecurityMinigameReEquipPick = onReEquipPick,
        UiModeChanged = onUiModeChanged,
    },
}
