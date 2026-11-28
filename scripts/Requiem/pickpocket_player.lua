---@omw-context player
-- Requiem deterministic Pickpocket: rear context action + live window lifetime.
-- The received NPC is the source; no native pickpocket model owns input.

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
local carriedItem = require('scripts.Requiem.carried_item')
local catalog = require('scripts.Requiem.inventory_catalog')

local cfg = ((balance.perks or {}).pickpocket or {})
local l10n = core.l10n('Requiem')
local loadoutText = core.l10n('RequiemLoadout')
local TAG = '[Requiem:PickpocketPlayer] '

local currentTarget = nil
local currentHitOffset
local currentSource = nil
local sessionSerial = 0
local sessionOpened = false
local pendingSteal = false
local view
local picker = require('scripts.Requiem.item_picker_ui')
local key = 'RequiemPickpocket'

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
    return rules.effectivePerkTier(rules.perkTier(status), pure.effectMagnitude(self, 'pickpocketPerkBonus'))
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
    if view then view.hide(); view = nil end
    picker.unregisterKeyboardMenu(key)
    currentTarget = nil
    currentHitOffset=nil
    currentSource = nil
    pendingSteal = false
    sessionOpened = false
end

local function closeSession(reason)
    local owned = currentTarget ~= nil
    clearSession()
    if owned and I.UI.getMode() == 'Interface' then I.UI.removeMode('Interface') end
    if owned and cfg.debugLogging and requiemDebugEnabled() then
        print(TAG .. 'CLOSE|reason=' .. tostring(reason))
    end
end

local function accessReason(target, ignoreDistance, hitPos)
    local reason = rules.accessReason(self, target, true)
    if reason then return reason end
    if not ignoreDistance then
        local point=hitPos or (target==currentTarget and currentHitOffset and target.position+currentHitOffset) or target.position
        if not require('scripts.Requiem.world_focus').withinReach(point) then return 'distance' end
    end
    if threatInCombat() then return 'combat' end
    if perkTier(perkStatus()) < 1 then return 'perk' end
end

local function canOffer(target,hitPos)
    return I.UI and I.UI.getWindowsForMode('Interface').Inventory and accessReason(target,false,hitPos) == nil
end

-- Read-only card eligibility: keep all non-distance gates, never open a session.
local function canPreview(target)
    return I.UI and I.UI.getWindowsForMode('Interface').Inventory and accessReason(target, true) == nil
end

local function requirement(class, required, status)
    local tier = class and class.tier or 0
    local haveTier = perkTier(status)
    if haveTier < tier then
        local key = tier == 1 and 'PerkPickpocketNimbleFingersName'
            or (tier == 2 and 'PerkPickpocketSkilledName' or 'PerkPickpocketMasterName')
        return l10n('PickpocketStatusRequiresPerk', { perk = l10n(key) })
    end
    return l10n('PickpocketStatusRequiresSkill', { skill = required })
end

local function focused()
    return currentTarget and I.UI.getMode() == 'Interface' and picker.keyboardAllowed(key)
end

local function take(row, count)
    if not row or not focused() or row.session ~= sessionSerial then return end
    local target = currentTarget
    local reason = accessReason(target)
    if reason then closeSession(reason); return false end
    if pendingSteal then return false end

    local item = row and row.item or nil
    if not valid(item) or not sameObject(item.parentContainer, target) then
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
        ui.showMessage(requirement(class, required, status))
        if cfg.debugLogging == true then
            if requiemDebugEnabled() then print(string.format('%sROW_BLOCKED|target=%s|record=%s|tier=%d|skill=%.0f|required=%d|perkTier=%d',
                TAG, tostring(target.recordId), tostring(item.recordId), class.tier, skill, required, perkTier(status))) end
        end
        return false
    end

    pendingSteal = true
    core.sendGlobalEvent('RequiemPickpocketSteal', {
        player = self.object,
        target = target,
        reach=(self.position-target.position):length(),
        item = item,
        count = count,
        expected = row.count,
        recordId = tostring(item.recordId or ''),
        tier = class.tier,
        skill = skill,
        expertise = pickpocketExpertise(),
        -- Send real ownership; GLOBAL adds the live source exactly once.
        perkTier = rules.perkTier(status),
        source = currentSource,
        session = sessionSerial,
    })
    if cfg.debugLogging == true and requiemDebugEnabled() then
        print(string.format('%sROW_STEAL_REQUEST|target=%s|record=%s|tier=%d|skill=%.0f|required=%d|session=%d',
            TAG, tostring(target.recordId), tostring(item.recordId), class.tier, skill, required, sessionSerial))
    end
    return false
end

local function pocketRows(result, target)
    local status, skill, level = perkStatus(), skillBase(), targetLevel(target)
    local expertise, tier = pickpocketExpertise(), perkTier(status)
    for _, item in ipairs(types.Actor.inventory(target):getAll()) do
        local class = rules.classify(item, isEquipped(target, item))
        if class and item.count > 0 then
            local required = rules.requiredSkill(class.tier, level, expertise)
            local available = tier >= class.tier and skill >= required
            local condition = available and l10n(class.equipped and 'PickpocketStatusAvailableEquipped'
                or 'PickpocketStatusAvailable', {skill=required}) or requirement(class, required, status)
            result[#result + 1] = {id=item.id, count=item.count, item=item, equipped=class.equipped,
                theftRisk=true, session=sessionSerial,
                disabled=not available, subtitle=not available and condition or nil, detail=function()
                    if not valid(item) or not sameObject(item.parentContainer, target) then
                        return l10n('PickpocketItemUnavailable')
                    end
                    return condition..'\n'..catalog.detail(item)
                end}
        end
    end
end

local function rows(pane)
    local result = {}
    if not valid(currentTarget) then return result end
    if pane == 'pockets' then
        pocketRows(result, currentTarget)
    elseif pane == 'player' then
        for _, item in ipairs(types.Actor.inventory(self):getAll()) do
            if carriedItem.visible(item) then
                result[#result + 1] = {id=item.id, count=item.count, item=item}
            end
        end
    end
    return result
end

local function begin(target,hitPos)
    if not I.UI or I.UI.getMode() ~= nil or not canOffer(target,hitPos) then return false end
    currentHitOffset=hitPos and hitPos-target.position or nil
    sessionSerial = sessionSerial + 1
    currentTarget, currentSource = target, 'rear-context'
    sessionOpened, pendingSteal = false, false
    local ok, err = pcall(function()
        local name = I.RequiemActorIdentity.name(target)
        view = require('scripts.Requiem.loadout_window_view').new({name='RequiemPickpocket',
            title=l10n('SkillPickpocketName'), initialPane='pockets',
            panes={{id='player',label=loadoutText('PlayerInventory')}, {id='pockets',label=name}},
            rows=rows, actions=function(row,pane)
                if pane ~= 'pockets' or not row or row.session ~= sessionSerial then return {} end
                return {{label=l10n('PickpocketTake'), enabled=not pendingSteal,
                    quantity=not row.disabled and row.count or nil, run=function(count) take(row,count) end}}
            end, close=function() closeSession('close') end})
        view.setActiveCheck(focused)
        I.UI.addMode('Interface', {windows={}})
        view.show()
        picker.registerKeyboardMenu(key, view.isOpen, 'Interface')
    end)
    if not ok then
        closeSession('open-error')
        if requiemDebugEnabled() then print(TAG .. 'OPEN_FAIL|' .. tostring(err)) end
        return false
    end
    return true
end

local function onStealResult(data)
    if type(data) ~= 'table' then return end
    local current = data.session == sessionSerial and sameObject(data.target, currentTarget)
    if current then pendingSteal = false end
    -- A completed transfer still earns XP if its reply arrives after closing.
    if data.ok == true then
        local xp = math.max(0.0, number(data.xp, 0.0))
        local leveling = I.RequiemLeveling
        if xp > 0 and leveling and type(leveling.addSkillUseXp) == 'function' then
            leveling.addSkillUseXp('pickpocket', xp, 'successful-pickpocket')
        end
        if current then
            ui.showMessage(l10n('PickpocketStolen', { item=data.name or data.recordId or '?', count=data.count or 1 }))
            if view then view.refresh() end
        end
        return
    end
    if not current then return end
    if data.reason == 'access' then
        closeSession(data.accessReason)
    elseif data.reason == 'skill' then
        ui.showMessage(l10n('PickpocketStatusRequiresSkill', { skill=data.requiredSkill or '?' }))
    elseif data.reason == 'perk' then
        ui.showMessage(l10n('PickpocketRequirementsChanged'))
    else
        ui.showMessage(l10n('PickpocketItemUnavailable'))
    end
end

local function onFrame(dt)
    if not currentTarget or not sessionOpened then return end
    local reason = accessReason(currentTarget)
    if reason then closeSession(reason)
    elseif view and focused() then view.onFrame(dt) end
end

local function onUiModeChanged(data)
    data = type(data) == 'table' and data or {}
    if I.UI.getMode() ~= data.newMode then return end -- queued obsolete transition
    if data.newMode == 'Container' then
        local target = data.arg
        if valid(target) and types.NPC.objectIsInstance(target) and not types.Actor.isDead(target) then
            I.UI.removeMode('Container')
        end
    end
    if currentTarget then
        if data.newMode == 'Interface' then
            for _, window in pairs(I.UI.getWindowsForMode('Interface')) do
                if I.UI.isWindowVisible(window) then clearSession();return end
            end
            sessionOpened = true
        elseif data.oldMode == 'Interface' then
            clearSession()
        end
    end
end

return {
    interfaceName = 'RequiemPickpocket',
    interface = { version=1, canOffer=canOffer, canPreview=canPreview, open=begin },
    engineHandlers = {
        onFrame=onFrame,
        onKeyPress=function(event) if view and focused() then view.onKeyPress(event) end end,
        onMouseWheel=function(delta) if view and focused() then view.onMouseWheel(delta) end end,
        onLoad=function() closeSession('load') end,
        onInactive=function() closeSession('inactive') end,
    },
    eventHandlers = {
        RequiemPickpocketUseContext = function()
            ui.showMessage(l10n('PickpocketUseContext'))
        end,
        RequiemPickpocketStealResult=onStealResult,
        UiModeChanged=onUiModeChanged,
    },
}
