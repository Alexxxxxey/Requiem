---@omw-context player
-- Morrowind Requiem v0.96z80c deterministic Pickpocket controller with victim detection.
-- TES-style entry: Sneak + Activate NPC only. The pocket view itself uses
-- Inventory Extender's native Container/pickpocket UI.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local I = require('openmw.interfaces')
local types = require('openmw.types')
local self = require('openmw.self')
local ui = require('openmw.ui')
local rules = require('scripts.Requiem.pickpocket_rules')
local balance = require('scripts.Requiem.balance_config')
local pure = require('scripts.Requiem.pure_bonuses')

local cfg = ((balance.perks or {}).pickpocket or {})
local l10n = core.l10n('Requiem')
local TAG = '[Requiem:PickpocketPlayer] '

local currentTarget = nil
local currentSource = nil
local pendingSteal = false
local ieHandlersInstalled = false

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback or 0 end
    return v
end

local function valid(o)
    return o and o.isValid and o:isValid()
end

local function sameObject(a, b)
    return valid(a) and valid(b) and tostring(a.id) == tostring(b.id)
end

local function perkStatus()
    local p = I.RequiemPerks
    if p and type(p.getPickpocketStatus) == 'function' then
        local ok, status = pcall(p.getPickpocketStatus)
        if ok and type(status) == 'table' then return status end
    end
    local function active(id)
        if p and type(p.isActive) == 'function' then
            local ok, value = pcall(p.isActive, id)
            return ok and value == true
        end
        return false
    end
    return {
        nimbleFingers = active('requiem.pickpocket.nimble_fingers'),
        skilledPickpocket = active('requiem.pickpocket.skilled_pickpocket'),
        masterPickpocket = active('requiem.pickpocket.master_pickpocket'),
    }
end

local function perkTier(status)
    return rules.perkTier(status)
end

local function skillBase()
    local leveling = I.RequiemLeveling
    if leveling and type(leveling.getSkillBase) == 'function' then
        local ok, value = pcall(leveling.getSkillBase, 'pickpocket')
        if ok and value ~= nil then return math.max(0, number(value, 0)) end
    end
    return 0
end

local function pickpocketExpertise()
    if not pure or type(pure.effectMagnitude) ~= 'function' then return 0 end
    return math.max(0, math.floor(number(pure.effectMagnitude(self, 'pickpocketExpertise'), 0)))
end

local function threatInCombat()
    local threat = I.RequiemThreat
    if threat and type(threat.isInCombat) == 'function' then
        local ok, value = pcall(threat.isInCombat)
        return ok and value == true
    end
    return false
end

local function victimDetection(target)
    local threat = I.RequiemThreat
    if threat and type(threat.getObserverState) == 'function' then
        local ok, state = pcall(threat.getObserverState, target)
        if ok and type(state) == 'table' then
            return state.detected == true, state
        end
    end
    if threat and type(threat.isDetectedBy) == 'function' then
        local ok, detected = pcall(threat.isDetectedBy, target)
        if ok then return detected == true, nil end
    end
    return false, nil
end

local function targetLevel(target)
    if not valid(target) or not types.Actor or not types.Actor.stats or not types.Actor.stats.level then return 1 end
    local ok, stat = pcall(types.Actor.stats.level, target)
    if not ok or not stat then return 1 end
    return math.max(1, math.floor(number(stat.current, 1)))
end

local function isEquipped(target, item)
    if not valid(target) or not valid(item) or not target.type or type(target.type.hasEquipped) ~= 'function' then return false end
    local ok, equipped = pcall(target.type.hasEquipped, target, item)
    return ok and equipped == true
end

local function clearSession()
    currentTarget = nil
    currentSource = nil
    pendingSteal = false
end

local function inventoryExtenderReady()
    local ie = I.InventoryExtender
    return ie
        and type(ie.registerRowUseHandler) == 'function'
        and type(ie.registerRowPickupHandler) == 'function'
        and I.UI and type(I.UI.setMode) == 'function'
end

local function begin(target, source)
    if not valid(target) then return end
    if threatInCombat() then
        ui.showMessage(l10n('PickpocketBlockedCombat'))
        return
    end
    local status = perkStatus()
    if status.nimbleFingers ~= true then
        ui.showMessage(l10n('PickpocketRequiresFirstPerk', { perk = l10n('PerkPickpocketNimbleFingersName') }))
        return
    end
    if not inventoryExtenderReady() then
        ui.showMessage(l10n('PickpocketInventoryExtenderRequired'))
        if requiemDebugEnabled() then print(TAG .. 'OPEN_FAIL|reason=InventoryExtender API unavailable') end
        return
    end

    currentTarget = target
    currentSource = source or 'unknown'
    pendingSteal = false
    local ok, err = pcall(I.UI.setMode, 'Container', { target = target })
    if not ok then
        if requiemDebugEnabled() then print(TAG .. 'OPEN_FAIL|reason=setMode|error=' .. tostring(err)) end
        clearSession()
        return
    end
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format('%sOPEN_IE|target=%s|source=%s|skill=%.0f|perkTier=%d',
            TAG, tostring(target.recordId), tostring(currentSource), skillBase(), perkTier(status))) end
    end
end

local function rowTarget(ctx, windowType)
    if windowType ~= 'Container' then return nil end
    if not I.UI or type(I.UI.getMode) ~= 'function' or I.UI.getMode() ~= 'Container' then return nil end
    if type(ctx) ~= 'table' or type(ctx.pickpocket) ~= 'table' or ctx.pickpocket.active ~= true then return nil end
    local target = ctx.windowArgs and ctx.windowArgs.Container or nil
    if not valid(target) then return nil end
    return target
end

local function showRequirementFailure(class, required, status)
    local tier = class and class.tier or 0
    local haveTier = perkTier(status)
    if haveTier < tier then
        local key = tier == 1 and 'PerkPickpocketNimbleFingersName'
            or (tier == 2 and 'PerkPickpocketSkilledName' or 'PerkPickpocketMasterName')
        ui.showMessage(l10n('PickpocketStatusRequiresPerk', { perk = l10n(key) }))
        return
    end
    ui.showMessage(l10n('PickpocketStatusRequiresSkill', { skill = required }))
end

local function handleInventoryExtenderRow(row, ctx, windowType)
    local target = rowTarget(ctx, windowType)
    if not target then return true end
    if not valid(currentTarget) then
        currentTarget = target
        currentSource = 'inventory-extender'
    elseif not sameObject(target, currentTarget) then
        currentTarget = target
        currentSource = 'inventory-extender'
    end

    -- Requiem is authoritative for every row in a Requiem-started pickpocket
    -- session. Returning false prevents IE's random rollTake/normal transfer.
    if pendingSteal then return false end
    if threatInCombat() then
        ui.showMessage(l10n('PickpocketBlockedCombat'))
        if I.UI and type(I.UI.removeMode) == 'function' then pcall(I.UI.removeMode, 'Container') end
        return false
    end

    local item = row and row.item or nil
    if not valid(item) then
        ui.showMessage(l10n('PickpocketItemUnavailable'))
        return false
    end

    local class = rules.classify(item, isEquipped(target, item))
    if not class then
        ui.showMessage(l10n('PickpocketItemUnavailable'))
        return false
    end

    local status = perkStatus()
    local skill = skillBase()
    local required = rules.requiredSkill(class.tier, targetLevel(target), pickpocketExpertise())
    if perkTier(status) < class.tier or skill < required then
        showRequirementFailure(class, required, status)
        if cfg.debugLogging == true then
            if requiemDebugEnabled() then print(string.format('%sIE_ROW_BLOCKED|target=%s|record=%s|tier=%d|skill=%.0f|required=%d|perkTier=%d',
                TAG, tostring(target.recordId), tostring(item.recordId), class.tier, skill, required, perkTier(status))) end
        end
        return false
    end

    local detected, detection = victimDetection(target)
    pendingSteal = true
    core.sendGlobalEvent('RequiemPickpocketSteal', {
        player = self.object,
        target = target,
        item = item,
        recordId = tostring(item.recordId or ''),
        tier = class.tier,
        skill = skill,
        expertise = pickpocketExpertise(),
        perkTier = perkTier(status),
        source = currentSource or 'inventory-extender',
        detectedByTarget = detected,
        detectionScore = detection and detection.awarenessScore or 0.0,
        detectionVisualContact = detection and detection.visualContact == true or false,
    })
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format('%sIE_ROW_STEAL_REQUEST|target=%s|record=%s|tier=%d|skill=%.0f|required=%d|victimDetected=%s|awareness=%.1f|visual=%s',
            TAG, tostring(target.recordId), tostring(item.recordId), class.tier, skill, required,
            tostring(detected), number(detection and detection.awarenessScore, 0.0), tostring(detection and detection.visualContact == true))) end
    end
    return false
end

local function installInventoryExtenderHandlers()
    if ieHandlersInstalled or not I.InventoryExtender then return false end
    local ie = I.InventoryExtender
    if type(ie.registerRowUseHandler) ~= 'function' or type(ie.registerRowPickupHandler) ~= 'function' then return false end

    ie.registerRowUseHandler('RequiemPickpocket', handleInventoryExtenderRow)
    ie.registerRowPickupHandler('RequiemPickpocket', handleInventoryExtenderRow)
    ieHandlersInstalled = true
    if requiemDebugEnabled() then print(TAG .. 'IE_HANDLERS_INSTALLED|use=true|pickup=true|authority=REQUIEM') end
    return true
end

local function refreshInventoryExtender()
    local ie = I.InventoryExtender
    if not ie then return end
    if type(ie.update) == 'function' then
        pcall(ie.update)
    elseif type(ie.refresh) == 'function' then
        pcall(ie.refresh)
    end
end

local function onStealResult(data)
    if type(data) ~= 'table' then return end
    pendingSteal = false

    if data.ok == true then
        local xp = math.max(0.0, number(data.xp, 0.0))
        local leveling = I.RequiemLeveling
        if xp > 0 and leveling and type(leveling.addSkillUseXp) == 'function' then
            local okXp = pcall(leveling.addSkillUseXp, 'pickpocket', xp, 'successful-pickpocket')
            if cfg.debugLogging == true then if requiemDebugEnabled() then print(string.format('%sXP_AWARD|xp=%.2f|ok=%s|tier=%s', TAG, xp, tostring(okXp), tostring(data.tier or '?'))) end end
        end

        if data.seen == true then
            -- Defensive compatibility path. v0.96z77a Requiem-successes should
            -- always return seen=false; if another subsystem reports otherwise,
            -- close the pocket window rather than allowing repeated thefts.
            ui.showMessage(l10n('PickpocketStolenSeen', { item = data.name or data.recordId or '?', count = data.count or 1 }))
            if I.UI and type(I.UI.removeMode) == 'function' then pcall(I.UI.removeMode, 'Container') end
        else
            ui.showMessage(l10n('PickpocketStolen', { item = data.name or data.recordId or '?', count = data.count or 1 }))
            refreshInventoryExtender()
        end
        return
    end

    if data.reason == 'caught' then
        ui.showMessage(l10n('PickpocketCaught', { target = data.targetName or '?' }))
        if I.UI and type(I.UI.removeMode) == 'function' then pcall(I.UI.removeMode, 'Container') end
        return
    elseif data.reason == 'skill' then
        ui.showMessage(l10n('PickpocketStatusRequiresSkill', { skill = data.requiredSkill or '?' }))
    elseif data.reason == 'perk' then
        ui.showMessage(l10n('PickpocketRequirementsChanged'))
    else
        ui.showMessage(l10n('PickpocketItemUnavailable'))
    end
    refreshInventoryExtender()
end

local function onUpdate()
    installInventoryExtenderHandlers()

    local mode = I.UI and I.UI.getMode and I.UI.getMode() or nil
    if currentTarget and mode == 'Container' and threatInCombat() then
        ui.showMessage(l10n('PickpocketBlockedCombat'))
        if I.UI and type(I.UI.removeMode) == 'function' then pcall(I.UI.removeMode, 'Container') end
    end
end

local function onUiModeChanged(data)
    data = type(data) == 'table' and data or {}
    if data.oldMode == 'Container' then
        if cfg.debugLogging == true and currentTarget then
            if requiemDebugEnabled() then print(TAG .. 'CLOSE_IE|target=' .. tostring(currentTarget.recordId) .. '|source=' .. tostring(currentSource)) end
        end
        clearSession()
    end
end

installInventoryExtenderHandlers()

return {
    engineHandlers = { onUpdate = onUpdate },
    eventHandlers = {
        RequiemPickpocketActivation = function(data)
            if type(data) == 'table' then begin(data.target, data.source or 'sneak') end
        end,
        RequiemPickpocketStealResult = onStealResult,
        UiModeChanged = onUiModeChanged,
    },
}
