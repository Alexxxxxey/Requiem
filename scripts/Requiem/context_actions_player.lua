---@omw-context player
-- Morrowind Requiem v0.96z80x shared world-context actions.
-- Ready Weapon (normally F) is the Requiem contextual action while the crosshair
-- is on a supported target. Native Activate remains untouched, so pickup/opening
-- and Requiem's extra action can coexist on different controls.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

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
local itemPicker = require('scripts.Requiem.item_picker_ui')
local common = require('scripts.Requiem.guard_common')
local securityRules = require('scripts.Requiem.security_rules')
local bookReadRules = require('scripts.Requiem.book_read_rules')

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
local worldCardUntil = 0
local promptDelegated = false
local choice = nil
local probeHints
local probeChoices = {}
local probeChoiceIndex = nil
local probeChoiceOffset = 0
local PROBE_VISIBLE_ROWS = 5
local ownsInterfaceMode = false
local placement=require('scripts.Requiem.window_placement')
local probeWindow=placement.new('ProbeChoice',function()return choice end,function()
    return ownsInterfaceMode and itemPicker.keyboardAllowed('context-probe')
end)
local probePageRows = PROBE_VISIBLE_ROWS
local probeViewport
local target = nil
local scanTimer = 0
local rayPending = false
local raySerial = 0
local missTime = 0
local frameScanAt
local frameSurface
local controlsCaptured = false
local probeAvailabilityCached = false
local probeAvailabilityCacheUntil = 0.0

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
    probeWindow.finish()
    itemPicker.unregisterKeyboardMenu('context-probe')
    itemPicker.hideTooltip()
    if choice then choice:destroy(); choice = nil end
    if probeHints then probeHints.destroy() end
    probeChoices={};probeChoiceIndex=nil;probeChoiceOffset=0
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
    if choice or (target and target.kind ~= 'lock-info' and target.binding ~= 'Activate') then captureControls() else releaseControls() end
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

local function withinContextUseDistance(object, hitPos)
    if not validObject(object) then return false end
    local maxDistance=require('scripts.Requiem.world_interaction_range').limit()

    -- Use the aimed surface, with the same actual camera compensation as
    -- native activation. Object origins are only for non-ray callers.
    local ok,distance=pcall(function()
        return require('scripts.Requiem.world_focus').interactionDistance(hitPos or object.position)
    end)
    return ok and distance<=maxDistance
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

local function withinBookReadDistance(object,hitPos)
    return withinContextUseDistance(object,hitPos)
end

-- Presentation uses this same classifier, skipping only reach. Preview results
-- are descriptors, never assigned to the actual target or used to capture F.
local function targetFromRayResult(result,preview)
    local object = result and result.hitObject
    if not validObject(object) then return nil end
    local function admit(t,inRange)
        if not inRange and not preview then return nil end
        t.outOfRange=not inRange
        t.disabled=not inRange
        t.rangeLimited=t.kind~='lock-info'
        t.activationInRange=inRange
        t.hitOffset=result.hitPos and result.hitPos-object.position or nil
        return t
    end
    local chairs=I.RequiemChair
    if chairs then
        local title,allowed,tooFar=chairs.describe(object,result.hitPos,preview)
        if title then return admit({kind='chair',object=object,title=title,binding='Activate',blocked=not allowed},not tooFar) end
    end
    local beds=I.RequiemBed
    local title,tooFar
    if beds then title,tooFar=beds.describe(object,result.hitPos,preview) end
    if title then return admit({kind='bed',object=object,title=title,binding='Activate'},not tooFar) end

    local near=withinContextUseDistance(object,result.hitPos)
    if contextCfg.enabled == false then
        local detail=lockDetail(object)
        if detail then return admit({kind='lock-info',object=object,recordId=lower(object.recordId),detail=detail},near) end
        return nil
    end
    if I.RequiemPackGuar then
        local _,label,order=I.RequiemPackGuar.describe(object)
        if order then return admit({kind='pack-guar',object=object,order=order,label=label},near) end
    end
    if bookReadRules.canReadWorld(object,self) then
        return admit({kind='book-read',object=object,recordId=lower(object.recordId)},withinBookReadDistance(object,result.hitPos))
    end
    local pockets=I.RequiemPickpocket
    if pockets then
        local allowed=pockets.canOffer(object,result.hitPos)
        if allowed or (preview and pockets.canPreview and pockets.canPreview(object)) then
            return admit({kind='pickpocket',object=object,recordId=lower(object.recordId)},allowed)
        end
    end
    local smithing=smithingStation(object)
    if smithing then
        local api=I.RequiemSmithingUpgrade
        local portable=api and type(api.isPortableMode)=='function' and api.isPortableMode()==true
        if not portable then
            return admit(smithing,near)
        end
    end
    local enchanting=configuredContextTarget(
        object,'enchanting',contextCfg.enchantingTargetRecordIds,contextCfg.enchantingTargetRecordIdPatterns)
    if enchanting then return admit(enchanting,near) end
    local cooking=configuredContextTarget(
        object,'cooking',contextCfg.cookingTargetRecordIds,contextCfg.cookingTargetRecordIdPatterns)
    if not cooking then
        local compat=I.RequiemSunsDuskCompat
        if compat and type(compat.isActive)=='function' and compat.isActive()==true
            and type(compat.isCookingTarget)=='function' then
            local ok,yes=pcall(compat.isCookingTarget,object)
            if ok and yes==true then
                cooking={kind='cooking',object=object,recordId=lower(object.recordId),source='suns-dusk-compat'}
            end
        end
    end
    if cooking then return admit(cooking,near) end
    if near or preview then
        local okContainer,isContainer=pcall(Container.objectIsInstance,object)
        local okDoor,isDoor=pcall(Door.objectIsInstance,object)
        if (okContainer and isContainer==true) or (okDoor and isDoor==true) then
            local detail=lockDetail(object)
            if detectedTrap(object) then
                if trapDisarmContextActionEnabled() and hasSecurityRootPerk()
                    and hasUsableProbeInInventory and hasUsableProbeInInventory() then
                    return admit({kind='trap-disarm',object=object,recordId=lower(object.recordId),detail=detail},near)
                end
            elseif not knownSafeLockable(object) and canOfferTrapInspection()
                and not suppressDoorInspectionInSettlement(object) then
                return admit({kind='container',object=object,recordId=lower(object.recordId),detail=detail},near)
            end
            if detail then return admit({kind='lock-info',object=object,recordId=lower(object.recordId),detail=detail},near) end
        end
    end
    local okApp,isApp=pcall(Apparatus.objectIsInstance,object)
    if okApp and isApp==true and not takingWouldBeOwnershipCrime(object) then
        return admit({kind='alchemy',object=object,recordId=lower(object.recordId)},near)
    end
    return nil
end

local function rayEndpoints()
    return require('scripts.Requiem.world_focus').rayEndpoints()
end

local function targetSame(a, b)
    if not a or not b then return a == b end
    return a.kind == b.kind and a.object == b.object and a.stationKind == b.stationKind and a.detail == b.detail and a.blocked == b.blocked and a.order == b.order
end

local function promptLabels(t)
    if not t then return nil, nil end
    if t.kind == 'lock-info' then return nil,t.detail end
    if t.blocked then return nil,nil end
    if t.kind == 'bed' then return localized('BedLieDown',nil,'Lie down'),nil end
    if t.kind == 'chair' then return localized('ChairSit',nil,'Sit down'),nil end
    if t.kind == 'pack-guar' then return t.label,nil end
    if t.kind == 'book-read' then
        return localized('ContextBookReadAction',nil,'Read'),nil
    elseif t.kind == 'smithing' then
        return localized('ContextSmithingAction', nil, 'Smithing'), nil
    elseif t.kind == 'container' then
        return localized('ContextTrapInspectAction', nil, 'Check for traps'), t.detail
    elseif t.kind == 'pickpocket' then
        return localized('ContextPickpocketAction', nil, 'Pick pockets'), nil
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

local survivalPromptHidden=false
local function survivalOwnsPrimary(object)
    local compat=I.RequiemSunsDuskCompat
    return compat and compat.hasWorldPrimaryAction and compat.hasWorldPrimaryAction(object)==true
end

local function promptKey(t)
    if t.binding=='Activate' then return false end
    if input.KEY and input.KEY.F and type(input.getKeyName)=='function' then return input.getKeyName(input.KEY.F) end
    return 'F'
end

local function worldPrompt(t,fading)
    if not t or survivalOwnsPrimary(t.object) then return nil end
    local action,detail=promptLabels(t)
    if not action and not detail and not t.title then return nil end
    return {title=t.title,binding=t.binding,object=t.object,kind=t.kind,stationKind=t.stationKind,
        action=action,detail=detail,key=promptKey(t),fading=fading==true,
        disabled=t.disabled,outOfRange=t.outOfRange,rangeLimited=t.rangeLimited,
        activationInRange=t.activationInRange}
end

local function showPrompt(t)
    destroyPrompt()
    if t and survivalOwnsPrimary(t.object) then survivalPromptHidden=true;return end
    if core.getRealTime()<worldCardUntil then promptDelegated=true;return end
    -- Stock OpenMW already draws the native bed tooltip. The bed descriptor
    -- is for the optional world card, which replaces that native tooltip.
    if not t or t.kind=='bed' or choice then return end
    local action, detail = promptLabels(t)
    if not action and not detail then return end
    prompt = ui.create(contextUi.promptLayout(promptKey(t), action, detail), { noWarnUnused=true })
end

local function setTarget(newTarget)
    if targetSame(target, newTarget) then
        if target then target.activationInRange=newTarget.activationInRange;target.hitOffset=newTarget.hitOffset end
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
    if target and target.kind ~= 'pickpocket' then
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
    frameScanAt=nil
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

-- Called by the world card from onFrame, where synchronous rendering rays are
-- available. Reuse the same classifier, target, controls and miss grace instead
-- of drawing a partial card while the periodic asynchronous scan catches up.
local function refreshWorldPrompt(object)
    if not validObject(object) or choice or I.UI.getMode()~=nil or core.isWorldPaused() then return false end
    local from,to=rayEndpoints()
    local result=nearby.castRenderingRay(from,to,{ignore=self.object})
    local now=core.getRealTime()
    local elapsed=frameScanAt and math.max(0,now-frameScanAt) or 0
    frameScanAt=now
    -- An older queued HUD scan must not overwrite this newer frame sample.
    -- Input revalidation rays have their own callbacks and remain untouched.
    raySerial=raySerial+1;rayPending=false
    scanTimer=number(contextCfg.scanInterval,0.05)
    local matched=result and result.hitObject==object
    if matched and result.hitPos then
        frameSurface={object=object,origin=object.position,hitPos=result.hitPos}
    elseif frameSurface and (frameSurface.object~=object
        or (frameSurface.origin-object.position):length()>0) then frameSurface=nil end
    local current=matched and targetFromRayResult(result) or nil
    local sample=matched and result or nil
    if not matched then
        local ok,focused=pcall(function()
            local owner=ui._requiemWorldTooltips
            return owner and owner.version==1 and owner.getTarget(self)
        end)
        if ok and focused==object then
            -- Native focus confirms identity, not an input hit. This point is
            -- only for the display classifier; F still casts its own fresh ray.
            sample={hitObject=object,hitPos=frameSurface and frameSurface.hitPos or object.position}
            if bookReadRules.canReadWorld(object,self) then current=targetFromRayResult(sample) end
        end
    end
    local display=current or (sample and targetFromRayResult(sample,true))
    if display and display.outOfRange then
        -- A visible disabled row cannot retain the previous in-range F target.
        missTime=0;setTarget(nil)
    else applyScanResult(current,elapsed) end
    return worldPrompt(display),sample and withinContextUseDistance(object,sample.hitPos)

end

local function equippedProbe()
    local owner = I.RequiemEquipmentCompatibility
    return owner and owner.getSelectedTool and owner.getSelectedTool('probe')
end

local function probeCondition(item, record)
    local current = require('scripts.Requiem.security_tools').condition(item)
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
                            count=(row and row.count or 0)+math.max(1, math.floor(number(item.count, 1))),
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

local function requestProbeInspection(object, probe, hitOffset)
    if not validObject(object) then return end
    local point=hitOffset and object.position+hitOffset or object.position
    if not require('scripts.Requiem.world_focus').withinReach(point) then
        return
    end
    self:sendEvent('RequiemSecurityContextInspect', { object=object, probe=probe, hitOffset=hitOffset })
end

local function requestTrapDisarm(object, hitOffset)
    if not validObject(object) then return end
    local point=hitOffset and object.position+hitOffset or object.position
    if not require('scripts.Requiem.world_focus').withinReach(point) then return end
    self:sendEvent('RequiemSecurityContextDisarm', { object=object,hitOffset=hitOffset })
end

local function equipProbeAndInspect(row, object, hitOffset)
    -- A one-off choice does not replace either hand or the persistent tool slot.
    closeChoice()
    if not row or not require('scripts.Requiem.security_tools').carried(self.object, row.item, 'probe') then return end
    requestProbeInspection(object, row.item, hitOffset)
end

local function rebuildProbeChoice(reveal)
    itemPicker.hideTooltip()
    for index,entry in ipairs(probeChoices)do entry.selected=index==probeChoiceIndex end
    probeViewport=placement.viewport()
    if not probeHints then probeHints=require('scripts.Requiem.loadout_action_hints').newMenu(function()
        return choice~=nil and ownsInterfaceMode and itemPicker.keyboardAllowed('context-probe')
    end) end
    local entry=probeChoiceIndex and probeChoices[probeChoiceIndex]
    local inset=probeHints.update(probeViewport,{
        {id='probeSelect',label=core.l10n('RequiemMagic')('Select'),key='Enter',enabled=entry and entry.onClick~=nil or false,
            run=function()if entry and entry.onClick then entry.onClick()end end},
        {id='probeCancel',label=localized('ContextCancel',nil,'Cancel'),key='Escape',run=closeChoice},
    })
    local layout,pageRows,offset=contextUi.choicePanel(
        localized('ContextProbeChoiceTitle',nil,'Choose a probe:'),probeChoices,
        {width=350,window=probeWindow,screen=probeViewport,bottomInset=inset,resize=function()rebuildProbeChoice(true)end,
            visibleRows=PROBE_VISIBLE_ROWS,offset=probeChoiceOffset,reveal=reveal and probeChoiceIndex,
            onOffsetChanged=function(value)
                probeChoiceOffset=value
                rebuildProbeChoice()
            end})
    probePageRows,probeChoiceOffset=pageRows,offset
    if choice then choice.layout=layout;choice:update()
    else choice=ui.create(layout,{noWarnUnused=true})end
    itemPicker.registerKeyboardMenu('context-probe',function()return choice~=nil end)
end

local function openProbeChoice(object,hitOffset)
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
            -- All needed information is inline; do not attach an item hover
            -- callback that can recreate a tooltip after selecting the probe.
            height=50,
            onClick=function() equipProbeAndInspect(picked, object,hitOffset) end,
        }
    end
    if #choices == 0 then
        choices[#choices+1] = { label=localized('ContextProbeNoTools', nil, 'No usable probes'), onClick=nil }
    end

    if I.UI and I.UI.getMode and I.UI.getMode() == nil and I.UI.addMode then
        ownsInterfaceMode = pcall(I.UI.addMode, 'Interface', { windows={} })
    end
    probeChoices=choices
    rebuildProbeChoice()
    captureControls()
end

local function onKeyPress(event)
    if not choice or not ownsInterfaceMode or not itemPicker.keyboardAllowed('context-probe') then return false end
    if probeHints and probeHints.onKeyPress(event) then return true end
    local direction=itemPicker.navigationDirection(event)
    if direction then
        local index,offset=itemPicker.selectionStep(#probeChoices,probeChoiceIndex,direction,probeChoiceOffset,probePageRows)
        if index~=probeChoiceIndex or offset~=probeChoiceOffset then
            probeChoiceIndex=index;probeChoiceOffset=offset
            rebuildProbeChoice()
        end
        return true
    end
    if not itemPicker.isSelectionConfirmKey(event) then return false end
    local entry=probeChoiceIndex and probeChoices[probeChoiceIndex] or nil
    if entry and entry.onClick then entry.onClick()end
    return true
end

local function onMouseWheel(vertical,_horizontal)
    if not choice or not itemPicker.keyboardAllowed('context-probe') then return false end
    local maximum=math.max(0,#probeChoices-probePageRows)
    local offset=itemPicker.wheelOffset(probeChoiceOffset,maximum,vertical)
    if offset~=probeChoiceOffset then probeChoiceOffset=offset;rebuildProbeChoice()end
    return true
end

local function actionContainer(t)
    if not trapContextActionEnabled() or not hasSecurityRootPerk() then return end
    if not hasUsableProbeInInventory() then
        setTarget(nil)
        return
    end
    local probe = equippedProbe()
    if probe then
        requestProbeInspection(t.object, probe,t.hitOffset)
    elseif trapAutoEquipProbeEnabled() then
        openProbeChoice(t.object,t.hitOffset)
    else
        ui.showMessage(localized('SecurityContextEquipProbeFirst', nil, 'Equip a probe first.'))
    end
end

local function actionTrapDisarm(t)
    requestTrapDisarm(t.object,t.hitOffset)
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
    if contextCfg.enabled == false or survivalOwnsPrimary() then return end
    local previous=target
    if not previous or choice or previous.binding=='Activate' or previous.kind=='lock-info' then return end
    -- Every action uses a fresh ray and the same classifier/range as its card.
    local from,to=rayEndpoints()
    nearby.asyncCastRenderingRay(async:callback(function(result)
        if target~=previous or choice or I.UI.getMode()~=nil then return end
        local t=targetFromRayResult(result)
        if not t or t.kind~=previous.kind or t.object~=previous.object then setTarget(nil);return end
        if t.kind=='pack-guar' then
            if t.order==previous.order then I.RequiemPackGuar.command(t.object,t.order) end
        elseif t.kind=='book-read' then
            destroyPrompt()
            core.sendGlobalEvent('RequiemBookRead',{player=self.object,item=t.object,
                reach=(self.position-t.object.position):length()})
        elseif t.kind=='pickpocket' then
            destroyPrompt()
            if not I.RequiemPickpocket.open(t.object,result.hitPos) then setTarget(nil) end
        elseif t.kind=='smithing' then
            destroyPrompt()
            local api=I.RequiemSmithingUpgrade
            if api and type(api.openHub)=='function' then api.openHub(t.stationKind) end
        elseif t.kind=='container' then actionContainer(t)
        elseif t.kind=='trap-disarm' then destroyPrompt();actionTrapDisarm(t)
        elseif t.kind=='alchemy' then
            destroyPrompt()
            local api=I.RequiemAlchemyMvp
            if api and type(api.open)=='function' then
                api.open({worldActivator=t.object,worldActivatorHitOffset=t.hitOffset,nearbyApparatus=nearbyLegalApparatus()})
            end
        elseif t.kind=='enchanting' then
            destroyPrompt()
            local api=I.RequiemEnchanting
            if api and type(api.open)=='function' then api.open({source='world-context',worldActivator=t.object}) end
        elseif t.kind=='cooking' then
            destroyPrompt()
            local api=I.RequiemCooking
            if api and type(api.open)=='function' then api.open({source='world-context',worldActivator=t.object}) end
        end
    end),from,to,{ignore=self.object})
end

input.registerTriggerHandler('ToggleWeapon', async:callback(function()
    runContextAction()
end))

local function onUpdate(dt)
    -- Even with contextual actions disabled, scan for passive lock information.
    if contextCfg.enabled == false and choice then destroyChoice() end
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

local function onFrame()
    if probeHints then probeHints.onFrame() end
    if not choice and target and survivalOwnsPrimary(target.object) then
        survivalPromptHidden=true;destroyPrompt()
    elseif survivalPromptHidden then
        survivalPromptHidden=false;showPrompt(target)
    end
    if promptDelegated and core.getRealTime()>=worldCardUntil
        and I.UI.getMode()==nil and not core.isWorldPaused() then
        promptDelegated=false
        showPrompt(target)
    end
    if not choice then return end
    local viewport=placement.viewport()
    if viewport.x~=probeViewport.x or viewport.y~=probeViewport.y then rebuildProbeChoice(true) end
end

local function reset()
    worldCardUntil=0;promptDelegated=false
    raySerial = raySerial + 1
    rayPending = false
    scanTimer = 0
    missTime = 0
    frameScanAt=nil
    frameSurface=nil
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
    interfaceName='RequiemContextActions',
    interface={version=1,
        -- Presentation only. Action admission/input and the scan owner stay here.
        isOwnershipCrime=takingWouldBeOwnershipCrime,
        setWorldCardActive=function(enabled)
            worldCardUntil=enabled and core.getRealTime()+number(contextCfg.presentationLeaseSeconds,.2) or 0
            if not enabled then frameScanAt=nil;frameSurface=nil end
            if enabled then promptDelegated=true;destroyPrompt()end
        end,
        isWorldCardActive=function()return core.getRealTime()<worldCardUntil end,
        refreshWorldPrompt=refreshWorldPrompt,
        getWorldPrompt=function(object)
            if choice or not target or not validObject(target.object)
                or (object and target.object~=object) or survivalOwnsPrimary(target.object) then return nil end
            return worldPrompt(target,missTime>0)
        end,
    },
    engineHandlers={onInit=onInit,onLoad=function() reset() end,onUpdate=onUpdate,onFrame=onFrame,onKeyPress=onKeyPress,onMouseWheel=onMouseWheel,onInactive=reset},
}
