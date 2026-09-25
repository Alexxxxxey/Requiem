---@omw-context player
-- Morrowind Requiem v0.96z80x shared world-context actions.
-- Ready Weapon (normally F) is the Requiem contextual action while the crosshair
-- is on a supported target. Native Activate remains untouched, so pickup/opening
-- and Requiem's extra action can coexist on different controls.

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
local storage = require('openmw.storage')
local types = require('openmw.types')
local ui = require('openmw.ui')
local util = require('openmw.util')

local balance = require('scripts.Requiem.balance_config')
local contextUi = require('scripts.Requiem.context_ui')
local common = require('scripts.Requiem.guard_common')
local securityRules = require('scripts.Requiem.security_rules')

local Actor = types.Actor
local Apparatus = types.Apparatus
local Container = types.Container
local Door = types.Door
local Item = types.Item
local LOCKABLE = types.Lockable
local NPC = types.NPC
local Probe = types.Probe

local L = core.l10n('Requiem')
local smithCfg = ((((balance or {}).perks or {}).smithing or {}).tempering or {})
local alchemyCfg = ((balance or {}).alchemyMvp or {})
local contextCfg = ((balance or {}).contextActions or {})
local TAG = '[Requiem:ContextAction] '
local trapSettings = storage.playerSection(common.trapConvenienceSettingsGroupKey)
local legacySecuritySettings = storage.playerSection(common.securitySettingsGroupKey)
local hasUsableProbeInInventory

local prompt = nil
local choice = nil
local ownsInterfaceMode = false
local target = nil
local scanTimer = 0
local rayPending = false
local raySerial = 0
local missTime = 0
local controlsCaptured = false
local CHOICE_TARGET_MAX_EXTRA = 48.0
local probeAvailabilityCached = false
local probeAvailabilityCacheUntil = 0.0
local temporaryProbeState = nil
local temporaryProbeSerial = 0
local probeRestoreGeneration = 0
local CONTEXT_PROBE_VFX_ID = 'requiem_context_probe_visual'

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback or 0 end
    return v
end

local function lower(v)
    return string.lower(tostring(v or ''))
end

local function localized(key, args, fallback)
    local ok, text = pcall(L, key, args or {})
    if ok and text and tostring(text) ~= '' then return tostring(text) end
    return tostring(fallback or key)
end

local function validObject(object)
    if not object then return false end
    local ok, valid = pcall(object.isValid, object)
    return ok and valid == true
end

local function destroyPrompt()
    if prompt then prompt:destroy(); prompt = nil end
end

local function destroyChoice()
    if choice then choice:destroy(); choice = nil end
    if ownsInterfaceMode and I.UI and I.UI.removeMode then
        pcall(I.UI.removeMode, 'Interface')
    end
    ownsInterfaceMode = false
end

local function captureControls()
    if controlsCaptured then return end
    if I.Controls and I.Controls.overrideCombatControls then
        pcall(I.Controls.overrideCombatControls, true)
        controlsCaptured = true
    end
end

local function releaseControls()
    if not controlsCaptured then return end
    controlsCaptured = false
    if I.Controls and I.Controls.overrideCombatControls then
        pcall(I.Controls.overrideCombatControls, false)
    end
end

local function refreshControls()
    if choice or target then captureControls() else releaseControls() end
end

local function playerRecordId()
    return lower(self.recordId or 'player')
end

local function isPlayerOwnedRecord(ownerRecordId)
    local id = lower(ownerRecordId)
    return id ~= '' and (id == 'player' or id == playerRecordId())
end

local function factionOwnershipDeniesUse(owner)
    local factionId = owner and owner.factionId
    if not factionId or factionId == '' then return false end
    local okRank, playerRank = pcall(NPC.getFactionRank, self, factionId)
    if not okRank or number(playerRank, 0) <= 0 then return true end
    local okExpelled, expelled = pcall(NPC.isExpelled, self, factionId)
    if okExpelled and expelled == true then return true end
    local required = tonumber(owner.factionRank)
    if required == nil then return false end
    return math.max(0, number(playerRank, 0) - 1) < required
end

local function takingWouldBeOwnershipCrime(object)
    if not validObject(object) then return true end
    local okOwner, owner = pcall(function() return object.owner end)
    if not okOwner or not owner then return false end
    local ownerRecordId = owner.recordId
    if ownerRecordId and ownerRecordId ~= '' and not isPlayerOwnedRecord(ownerRecordId) then return true end
    return factionOwnershipDeniesUse(owner)
end

local function matchPatternList(id, patterns)
    for _, pattern in ipairs(patterns or {}) do
        pattern = lower(pattern)
        if pattern ~= '' and string.find(id, pattern, 1, true) then return pattern end
    end
    return nil
end

local function configuredContextTarget(object, kind, exactIds, patterns)
    if not validObject(object) then return nil end
    local id = lower(object.recordId)
    if id == '' then return nil end
    for _, recordId in ipairs(exactIds or {}) do
        if id == lower(recordId) then
            return { kind=kind, object=object, recordId=id }
        end
    end
    local matched = matchPatternList(id, patterns or {})
    if matched then
        return { kind=kind, object=object, recordId=id }
    end
    return nil
end

local function smithingStation(object)
    if not validObject(object) then return nil end
    local id = lower(object.recordId)
    local matched = matchPatternList(id, smithCfg.anvilRecordIdPatterns or { 'anvil' })
    if matched then return { kind='smithing', stationKind='anvil', object=object, recordId=id } end
    matched = matchPatternList(id, smithCfg.forgeRecordIdPatterns or { 'forge' })
    if matched then return { kind='smithing', stationKind='forge', object=object, recordId=id } end
    matched = matchPatternList(id, smithCfg.stationRecordIdPatterns or {})
    if matched then
        return { kind='smithing', stationKind=string.find(id, 'forge', 1, true) and 'forge' or 'anvil', object=object, recordId=id }
    end
    return nil
end

local function keyRecordId(object)
    local ok, keyRecord = pcall(LOCKABLE.getKeyRecord, object)
    if not ok or not keyRecord then return '' end
    return lower(keyRecord.id or keyRecord.recordId)
end

local function lockDetail(object)
    local okLockable, isLockable = pcall(LOCKABLE.objectIsInstance, object)
    if not okLockable or isLockable ~= true then return nil end
    -- getLockLevel can remain non-zero after a lock has been opened, so only
    -- advertise a Requiem lock tier while the object is actually locked.
    local okLocked, locked = pcall(LOCKABLE.isLocked, object)
    if not okLocked or locked ~= true then return nil end
    local okLevel, level = pcall(LOCKABLE.getLockLevel, object)
    level = okLevel and number(level, 0) or 0
    if level <= 0 then return nil end
    local keyId = keyRecordId(object)
    if securityRules.isKeyOnlyLock(level, object.recordId, keyId) then
        return localized('ContextLockNeedsKey', nil, 'Key required')
    end
    local row = securityRules.lockTier(level, object.recordId, keyId)
    local tier = row and localized(securityRules.tierNameKey(row), nil, tostring(level)) or tostring(math.floor(level + 0.5))
    return localized('ContextLockTier', { tier=tier }, 'Lock: ' .. tier)
end

local function withinContextUseDistance(object, extra, hitPos)
    if not validObject(object) then return false end
    local maxDistance = math.max(1.0, number(core.getGMST('iMaxActivateDist'), 192.0) + number(extra, 0))

    -- Large statics (fireplaces, ovens, long anvils, etc.) can have their record
    -- origin far away from the visible surface the player is actually aiming at.
    -- Prefer the rendering-ray hit point so contextual reach matches what the
    -- player sees, and fall back to the reference origin for non-ray callers.
    if hitPos then
        local okHit, hitDistance = pcall(function()
            local cameraDistance = (hitPos - camera.getPosition()):length()
            local playerDistance = (hitPos - self.position):length()
            return math.min(cameraDistance, playerDistance)
        end)
        if okHit and hitDistance ~= nil then
            return hitDistance <= maxDistance
        end
    end

    local ok, distance = pcall(function() return (object.position - self.position):length() end)
    return ok and distance <= maxDistance
end

local function settingEnabled(key, legacySection)
    local value = trapSettings and trapSettings:get(key) or nil
    if value == nil and legacySection then value = legacySection:get(key) end
    if value == nil then return true end
    return value ~= false
end

local function trapContextActionEnabled()
    return settingEnabled(common.trapContextActionSettingKey, legacySecuritySettings)
end

local function trapDisarmContextActionEnabled()
    return settingEnabled(common.trapDisarmContextActionSettingKey)
end

local function trapSettlementSuppressionEnabled()
    return settingEnabled(common.trapSettlementSuppressionSettingKey)
end

local function trapAutoEquipProbeEnabled()
    return settingEnabled(common.trapAutoEquipProbeSettingKey)
end

local function hasSecurityRootPerk()
    local perks = I.RequiemPerks
    if not perks or type(perks.getSecurityStatus) ~= 'function' then return false end
    local ok, status = pcall(perks.getSecurityStatus)
    return ok and type(status) == 'table' and status.cheapTricks == true
end

local function canOfferTrapInspection()
    return trapContextActionEnabled()
        and hasSecurityRootPerk()
        and hasUsableProbeInInventory
        and hasUsableProbeInInventory()
end

local function detectedTrap(object)
    local api = I.RequiemHiddenTraps
    if not api or type(api.isDetected) ~= 'function' then return false end
    local ok, yes = pcall(api.isDetected, object)
    return ok and yes == true
end

local function knownSafeLockable(object)
    local api = I.RequiemHiddenTraps
    if not api or type(api.isKnownSafe) ~= 'function' then return false end
    local ok, yes = pcall(api.isKnownSafe, object)
    return ok and yes == true
end

local function suppressDoorInspectionInSettlement(object)
    if not trapSettlementSuppressionEnabled() then return false end
    if contextCfg.suppressNamedExteriorDoorTrapChecks == false then return false end
    local okDoor, isDoor = pcall(Door.objectIsInstance, object)
    if not okDoor or isDoor ~= true then return false end
    local cell = object.cell or self.cell
    if not cell or cell.isExterior ~= true then return false end
    return tostring(cell.name or '') ~= ''
end

local function targetFromRayResult(result)
    local object = result and result.hitObject
    if not validObject(object) then return nil end

    local smithing = smithingStation(object)
    if smithing then
        local api = I.RequiemSmithingUpgrade
        local portable = api and type(api.isPortableMode) == 'function' and api.isPortableMode() == true
        if not portable then return smithing end
    end

    local enchanting = configuredContextTarget(
        object, 'enchanting', contextCfg.enchantingTargetRecordIds, contextCfg.enchantingTargetRecordIdPatterns)
    if enchanting and withinContextUseDistance(object, CHOICE_TARGET_MAX_EXTRA, result and result.hitPos) then return enchanting end

    local cooking = configuredContextTarget(
        object, 'cooking', contextCfg.cookingTargetRecordIds, contextCfg.cookingTargetRecordIdPatterns)
    if not cooking then
        local compat = I.RequiemSunsDuskCompat
        if compat and type(compat.isActive) == 'function' and compat.isActive() == true
            and type(compat.isCookingTarget) == 'function' then
            local ok, yes = pcall(compat.isCookingTarget, object)
            if ok and yes == true then
                cooking = { kind='cooking', object=object, recordId=lower(object.recordId), source='suns-dusk-compat' }
            end
        end
    end
    if cooking and withinContextUseDistance(object, CHOICE_TARGET_MAX_EXTRA, result and result.hitPos) then return cooking end

    if withinContextUseDistance(object, CHOICE_TARGET_MAX_EXTRA, result and result.hitPos) then
        local okContainer, isContainer = pcall(Container.objectIsInstance, object)
        local okDoor, isDoor = pcall(Door.objectIsInstance, object)
        if (okContainer and isContainer == true) or (okDoor and isDoor == true) then
            if detectedTrap(object) then
                if trapDisarmContextActionEnabled() then
                    return { kind='trap-disarm', object=object, recordId=lower(object.recordId), detail=lockDetail(object) }
                end
                return nil
            end
            -- Once the player has opened this reference, or Requiem has already
            -- cleared/disarmed its trap, do not keep offering redundant inspection.
            if knownSafeLockable(object) then return nil end
            if canOfferTrapInspection() and not suppressDoorInspectionInSettlement(object) then
                return { kind='container', object=object, recordId=lower(object.recordId), detail=lockDetail(object) }
            end
        end
    end

    local okApp, isApp = pcall(Apparatus.objectIsInstance, object)
    if okApp and isApp == true and withinContextUseDistance(object, CHOICE_TARGET_MAX_EXTRA, result and result.hitPos) and not takingWouldBeOwnershipCrime(object) then
        return {
            kind='alchemy',
            object=object,
            recordId=lower(object.recordId),
        }
    end
    return nil
end

local function rayEndpoints()
    local from = camera.getPosition()
    local dir = camera.viewportToWorldVector(util.vector2(0.5, 0.5)):normalize()
    local distance = math.max(number(core.getGMST('iMaxActivateDist'), 192.0), number(smithCfg.forgeDistance, 320.0))
    return from, from + dir * distance
end

local function targetSame(a, b)
    if not a or not b then return a == b end
    return a.kind == b.kind and a.object == b.object and a.stationKind == b.stationKind and a.detail == b.detail
end

local function promptLabels(t)
    if not t then return nil, nil end
    if t.kind == 'smithing' then
        return localized('ContextSmithingAction', nil, 'Smithing'), nil
    elseif t.kind == 'container' then
        return localized('ContextTrapInspectAction', nil, 'Check for traps'), t.detail
    elseif t.kind == 'trap-disarm' then
        return localized('ContextTrapDisarmAction', nil, 'Disarm trap'), t.detail
    elseif t.kind == 'alchemy' then
        return localized('ContextAlchemyAction', nil, 'Alchemy'), nil
    elseif t.kind == 'enchanting' then
        return localized('ContextEnchantingAction', nil, 'Enchanting'), nil
    elseif t.kind == 'cooking' then
        return localized('ContextCookingAction', nil, 'Cooking'), nil
    end
    return nil, nil
end

local function showPrompt(t)
    destroyPrompt()
    if not t or choice then return end
    local action, detail = promptLabels(t)
    if not action then return end
    local keyLabel = 'F'
    if input.KEY and input.KEY.F and type(input.getKeyName) == 'function' then
        local ok, name = pcall(input.getKeyName, input.KEY.F)
        if ok and name and tostring(name) ~= '' then keyLabel = tostring(name) end
    end
    prompt = ui.create(contextUi.promptLayout(keyLabel, action, detail), { noWarnUnused=true })
end

local function setTarget(newTarget)
    if targetSame(target, newTarget) then
        refreshControls()
        return
    end
    target = newTarget
    if not choice then showPrompt(target) end
    refreshControls()
end

local function applyScanResult(newTarget, elapsed)
    if newTarget then
        missTime = 0
        setTarget(newTarget)
        return
    end
    if target then
        missTime = missTime + (elapsed or number(contextCfg.scanInterval, 0.05))
        if missTime < number(contextCfg.graceTime, 0.20) then
            refreshControls()
            return
        end
    end
    missTime = 0
    setTarget(nil)
end

local function scan(elapsed)
    if choice then return end
    if I.UI and I.UI.getMode and I.UI.getMode() ~= nil then
        setTarget(nil)
        return
    end
    if rayPending then return end
    local from, to = rayEndpoints()
    rayPending = true
    raySerial = raySerial + 1
    local serial = raySerial
    nearby.asyncCastRenderingRay(async:callback(function(result)
        if serial ~= raySerial then return end
        rayPending = false
        if choice or (I.UI and I.UI.getMode and I.UI.getMode() ~= nil) then return end
        applyScanResult(targetFromRayResult(result), elapsed)
    end), from, to, { ignore=self.object })
end

local function equippedProbe()
    local ok, item = pcall(Actor.getEquipment, self, Actor.EQUIPMENT_SLOT.CarriedRight)
    if not ok or not validObject(item) then return nil end
    local okProbe, isProbe = pcall(Probe.objectIsInstance, item)
    if okProbe and isProbe == true then return item end
    return nil
end

local function probeCondition(item, record)
    local current = number(record and record.maxCondition, 0)
    local okData, itemData = pcall(Item.itemData, item)
    if okData and itemData and tonumber(itemData.condition) ~= nil then current = tonumber(itemData.condition) end
    return current, number(record and record.maxCondition, current)
end

local function availableProbes()
    local inv = Actor.inventory(self)
    if not inv then return {} end
    local okAll, all = pcall(inv.getAll, inv, Probe)
    if not okAll or all == nil then return {} end
    local grouped = {}
    for _, item in pairs(all) do
        if validObject(item) and number(item.count, 0) > 0 then
            local okRec, record = pcall(Probe.record, item)
            if okRec and record then
                local id = lower(record.id or item.recordId)
                local cur, max = probeCondition(item, record)
                if cur > 0 then
                    local row = grouped[id]
                    -- Same policy as lockpicks: use the most worn usable copy first.
                    if not row or cur < row.condition then
                        grouped[id] = {
                            id=id, item=item, record=record,
                            name=tostring(record.name or id),
                            icon=tostring(record.icon or ''),
                            condition=cur, maxCondition=max,
                            quality=number(record.quality, 0),
                            count=math.max(1, math.floor(number(item.count, 1))),
                        }
                    else
                        row.count = row.count + math.max(1, math.floor(number(item.count, 1)))
                    end
                end
            end
        end
    end
    local rows = {}
    for _, row in pairs(grouped) do rows[#rows+1] = row end
    table.sort(rows, function(a,b)
        if a.quality == b.quality then return lower(a.name) < lower(b.name) end
        return a.quality < b.quality
    end)
    return rows
end

hasUsableProbeInInventory = function()
    local now = core.getRealTime()
    if now < probeAvailabilityCacheUntil then return probeAvailabilityCached end
    probeAvailabilityCached = #availableProbes() > 0
    probeAvailabilityCacheUntil = now + math.max(0.05, number(contextCfg.probeAvailabilityCacheSeconds, 0.20))
    return probeAvailabilityCached
end

local function closeChoice()
    destroyChoice()
    if target then showPrompt(target) end
    refreshControls()
end

local function currentRightHand()
    local ok, item = pcall(Actor.getEquipment, self, Actor.EQUIPMENT_SLOT.CarriedRight)
    if ok and validObject(item) then return item end
    return nil
end

local function setRightHand(item)
    local okEquipment, equipment = pcall(Actor.getEquipment, self)
    if not okEquipment or type(equipment) ~= 'table' then return false end
    equipment[Actor.EQUIPMENT_SLOT.CarriedRight] = validObject(item) and item or nil
    return pcall(Actor.setEquipment, self, equipment)
end

local function currentStance()
    local ok, stance = pcall(Actor.getStance, self)
    if ok then return stance end
    return Actor.STANCE.Nothing
end

local function setStance(stance)
    if stance == nil then stance = Actor.STANCE.Nothing end
    local ok = pcall(Actor.setStance, self, stance)
    return ok == true
end

local function removeTemporaryProbeVisual()
    pcall(animation.removeVfx, self, CONTEXT_PROBE_VFX_ID)
end

local function showTemporaryProbeVisual(probe)
    removeTemporaryProbeVisual()
    if not validObject(probe) then return false end
    local okRecord, record = pcall(Probe.record, probe)
    if not okRecord or not record or not record.model or tostring(record.model) == '' then return false end
    local boneName = 'Weapon Bone'
    local okBone, hasBone = pcall(animation.hasBone, self, boneName)
    if not okBone or hasBone ~= true then boneName = 'Bip01 R Hand' end
    local ok, err = pcall(animation.addVfx, self, tostring(record.model), {
        boneName = boneName,
        loop = true,
        vfxId = CONTEXT_PROBE_VFX_ID,
        useAmbientLighting = false,
    })
    if contextCfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sPROBE VISUAL | model=%s | bone=%s | ok=%s%s', TAG,
            tostring(record.model), boneName, tostring(ok), ok and '' or (' | '..tostring(err)))) end
    end
    return ok == true
end

local function sameItem(a, b)
    if not validObject(a) or not validObject(b) then return not validObject(a) and not validObject(b) end
    return a == b
end

local function restoreTemporaryProbe(reason)
    local state = temporaryProbeState
    if not state then return end
    temporaryProbeState = nil
    probeRestoreGeneration = probeRestoreGeneration + 1
    local generation = probeRestoreGeneration

    -- OpenMW 0.51 can defer/ignore a right-hand swap while pickprobe is still in
    -- its attack phase. End that phase first, hide our guaranteed probe visual,
    -- request a specific-item unequip, and only then restore the previous hand.
    pcall(animation.cancel, self, 'pickprobe')
    removeTemporaryProbeVisual()
    if validObject(state.probe) then
        pcall(function() self:sendEvent('Unequip', { item=state.probe }) end)
    end
    setStance(Actor.STANCE.Nothing)

    local function applyRestore(stage)
        if probeRestoreGeneration ~= generation then return end
        local previous = validObject(state.previousRight) and state.previousRight or nil
        local current = currentRightHand()
        local ok = true
        if not sameItem(current, previous) then
            if validObject(current) and current == state.probe then
                pcall(function() self:sendEvent('Unequip', { item=current }) end)
            end
            ok = setRightHand(previous)
        end
        if previous then
            -- Restore exactly the stance that existed before the temporary probe.
            setStance(state.previousStance or Actor.STANCE.Nothing)
        else
            -- Explicitly keep the actor out of Weapon stance; otherwise OpenMW's
            -- empty right hand is rendered as raised fists after PickProbe.
            setStance(Actor.STANCE.Nothing)
        end
        local after = currentRightHand()
        if contextCfg.debugLogging ~= false then
            if requiemDebugEnabled() then print(string.format('%sPROBE RESTORE APPLY | reason=%s | stage=%s | previous=%s | current=%s | ok=%s | stance=%s', TAG,
                tostring(reason or '?'), tostring(stage),
                tostring(previous and previous.recordId or 'empty'),
                tostring(after and after.recordId or 'empty'), tostring(ok), tostring(currentStance()))) end
        end
    end

    -- First pass after the cancelled attack has advanced one simulation beat,
    -- then two verification retries for animation/equipment mods that react late.
    local first = math.max(0.02, number(contextCfg.probeRestoreSettleSeconds, 0.06))
    local retry = math.max(first + 0.02, number(contextCfg.probeRestoreRetrySeconds, 0.18))
    local finalRetry = math.max(retry + 0.02, number(contextCfg.probeRestoreFinalRetrySeconds, 0.36))
    applyRestore('immediate-neutralize')
    async:newUnsavableSimulationTimer(first, function() applyRestore('settled') end)
    async:newUnsavableSimulationTimer(retry, function() applyRestore('verify') end)
    async:newUnsavableSimulationTimer(finalRetry, function() applyRestore('final-verify') end)

    if contextCfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sPROBE RESTORE | reason=%s | previous=%s | deferred=true', TAG, tostring(reason or '?'),
            tostring(state.previousRight and state.previousRight.recordId or 'empty'))) end
    end
end

local function requestProbeInspection(object, temporary)
    if not validObject(object) then return end
    self:sendEvent('RequiemSecurityContextInspect', { object=object, temporaryProbe=temporary == true })
end

local function requestTrapDisarm(object)
    if not validObject(object) then return end
    self:sendEvent('RequiemSecurityContextDisarm', { object=object })
end

local function equipProbeAndInspect(row, object)
    if not row or not validObject(row.item) or not validObject(object) then
        closeChoice()
        return
    end
    restoreTemporaryProbe('new-selection')
    temporaryProbeSerial = temporaryProbeSerial + 1
    local serial = temporaryProbeSerial
    temporaryProbeState = {
        serial=serial,
        previousRight=currentRightHand(),
        previousStance=currentStance(),
        probe=row.item,
        target=object,
    }
    probeRestoreGeneration = probeRestoreGeneration + 1
    local okSet = setRightHand(row.item)
    local okStance = true
    if okSet and currentStance() ~= Actor.STANCE.Weapon then
        okStance = setStance(Actor.STANCE.Weapon)
    end
    local okVisual = okSet and showTemporaryProbeVisual(row.item)
    probeAvailabilityCacheUntil = 0.0
    closeChoice()
    if not okSet or not okStance then
        restoreTemporaryProbe(not okSet and 'equip-failed' or 'stance-failed')
        return
    end
    if contextCfg.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sPROBE EQUIP | probe=%s | target=%s | stance=%s | visual=%s | autoInspect=deferred', TAG, row.id, tostring(object.recordId or '?'), tostring(currentStance()), tostring(okVisual))) end
    end
    async:newUnsavableSimulationTimer(math.max(0.02, number(contextCfg.probeEquipSettleSeconds, 0.14)), function()
        local state = temporaryProbeState
        if not state or state.serial ~= serial then return end
        if not validObject(state.probe) or not validObject(state.target) then
            restoreTemporaryProbe('stale-before-inspect')
            return
        end
        requestProbeInspection(state.target, true)
    end)
end

local function openProbeChoice(object)
    if not validObject(object) then return end
    local rows = availableProbes()
    destroyPrompt()
    destroyChoice()
    local choices = {}
    for _, row in ipairs(rows) do
        local picked = row
        local label = localized('ContextProbeChoiceRow', {
            probe=row.name,
            condition=string.format('%.1f', row.condition),
            max=string.format('%.0f', row.maxCondition),
            count=row.count,
        }, string.format('%s  %.1f/%.0f  x%d', row.name, row.condition, row.maxCondition, row.count))
        choices[#choices+1] = {
            label=label,
            title=row.name,
            detail=string.format('%.1f/%.0f', row.condition, row.maxCondition),
            rightText='x' .. tostring(row.count),
            rightWidth=42,
            icon=row.icon,
            item=row.item,
            tooltipKey='probe|'..tostring(row.id),
            height=50,
            onClick=function() equipProbeAndInspect(picked, object) end,
        }
    end
    if #choices == 0 then
        choices[#choices+1] = { label=localized('ContextProbeNoTools', nil, 'No usable probes'), onClick=nil }
    end
    choices[#choices+1] = { label=localized('ContextCancel', nil, 'Cancel'), onClick=closeChoice }

    if I.UI and I.UI.getMode and I.UI.getMode() == nil and I.UI.addMode then
        ownsInterfaceMode = pcall(I.UI.addMode, 'Interface', { windows={} })
    end
    choice = ui.create(contextUi.choicePanel(
        localized('ContextProbeChoiceTitle', nil, 'Choose a probe:'),
        choices,
        { width=350, relativePosition=util.vector2(0.5,0.52) }
    ), { noWarnUnused=true })
    captureControls()
end

local function actionContainer(t)
    if not trapContextActionEnabled() or not hasSecurityRootPerk() then return end
    if not hasUsableProbeInInventory() then
        setTarget(nil)
        return
    end
    local probe = equippedProbe()
    if probe then
        requestProbeInspection(t.object, false)
    elseif trapAutoEquipProbeEnabled() then
        openProbeChoice(t.object)
    else
        ui.showMessage(localized('SecurityContextEquipProbeFirst', nil, 'Equip a probe first.'))
    end
end

local function actionTrapDisarm(t)
    requestTrapDisarm(t.object)
end

local function nearbyLegalApparatus()
    local radius = number(alchemyCfg.worldLaboratoryRadius, 240.0)
    local out = {}
    for _, object in pairs(nearby.items or {}) do
        if validObject(object) then
            local okApp, isApp = pcall(Apparatus.objectIsInstance, object)
            if okApp and isApp == true and not takingWouldBeOwnershipCrime(object) then
                local okDistance, distance = pcall(function() return (object.position - self.position):length() end)
                if okDistance and distance <= radius then out[#out+1] = object end
            end
        end
    end
    return out
end

local function runContextAction()
    if contextCfg.enabled == false then return end
    local t = target
    if not t or choice then return end
    if t.kind == 'smithing' then
        destroyPrompt()
        local api = I.RequiemSmithingUpgrade
        if api and type(api.openHub) == 'function' then api.openHub(t.stationKind) end
    elseif t.kind == 'container' then
        actionContainer(t)
    elseif t.kind == 'trap-disarm' then
        destroyPrompt()
        actionTrapDisarm(t)
    elseif t.kind == 'alchemy' then
        destroyPrompt()
        local api = I.RequiemAlchemyMvp
        if api and type(api.open) == 'function' then
            api.open({
                worldActivator=t.object,
                nearbyApparatus=nearbyLegalApparatus(),
            })
        end
    elseif t.kind == 'enchanting' then
        destroyPrompt()
        local api = I.RequiemEnchanting
        if api and type(api.open) == 'function' then
            api.open({ source='world-context', worldActivator=t.object })
        end
    elseif t.kind == 'cooking' then
        destroyPrompt()
        local api = I.RequiemCooking
        if api and type(api.open) == 'function' then
            api.open({ source='world-context', worldActivator=t.object })
        end
    end
end

input.registerTriggerHandler('ToggleWeapon', async:callback(function()
    runContextAction()
end))

local function onUpdate(dt)
    if contextCfg.enabled == false then
        raySerial = raySerial + 1
        rayPending = false
        scanTimer = 0
        missTime = 0
        target = nil
        destroyPrompt()
        destroyChoice()
        releaseControls()
        return
    end
    local delta = number(dt, 0)
    if choice then
        -- ESC / an external UI-mode close must also tear down our panel and
        -- release the combat-control override; otherwise F could stay captured.
        if ownsInterfaceMode and I.UI and I.UI.getMode and I.UI.getMode() == nil then
            target = nil
            destroyPrompt()
            destroyChoice()
            releaseControls()
            return
        end
        refreshControls()
        return
    end
    scanTimer = scanTimer - delta
    if scanTimer <= 0 then
        local interval = number(contextCfg.scanInterval, 0.05)
        scanTimer = interval
        scan(interval)
    else
        refreshControls()
    end
end

local function reset()
    restoreTemporaryProbe('reset')
    raySerial = raySerial + 1
    rayPending = false
    scanTimer = 0
    missTime = 0
    target = nil
    destroyPrompt()
    destroyChoice()
    releaseControls()
    probeAvailabilityCacheUntil = 0.0
    probeAvailabilityCached = false
end

local function onInit()
    reset()
    if contextCfg.debugLogging ~= false then if requiemDebugEnabled() then print(TAG .. "READY | z81bm F/ToggleWeapon contextual HUD + optional Sun's Dusk cooking-station bridge + smithing/alchemy/enchanting/cooking + trap actions") end end
end

return {
    engineHandlers={onInit=onInit,onLoad=function() reset() end,onUpdate=onUpdate,onInactive=reset},
    eventHandlers={
        RequiemSecurityContextInspectFinished=function(data)
            restoreTemporaryProbe(data and data.reason or 'inspection-finished')
        end,
    },
}
