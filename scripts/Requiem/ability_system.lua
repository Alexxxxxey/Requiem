---@omw-context player
-- Morrowind Requiem v0.96z80zz
-- Generic active abilities:
--   * selected through ordinary Magic-window spell selection;
--   * activated through a separate bindable Requiem action;
--   * no Magicka cost and no native spell-cast animation;
--   * independent per-ability cooldowns, including zero cooldown;
--   * Lua/event authority, so native once-per-day Power recharge is not used.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local gameplayInput = require('scripts.Requiem.gameplay_input')
local self = require('openmw.self')
local types = require('openmw.types')
local ui = require('openmw.ui')
local I = require('openmw.interfaces')

local balance = require('scripts.Requiem.balance_config')
local common = require('scripts.Requiem.guard_common')
local catalog = require('scripts.Requiem.ability_catalog')

local Actor = types.Actor
local NPC = types.NPC
local cfg = balance.abilities or {}
local DEBUG = cfg.debugLogging == true
local TAG = '[Requiem:Ability]'
local l10n = core.l10n('Requiem')

local cooldowns = {}
local toggles = {}
local appliedMagnitudes = {}
local abilityPressed = false

local function number(value, fallback)
    value = tonumber(value)
    if value == nil then return fallback or 0.0 end
    return value
end

local function currentRace()
    local ok, record = pcall(NPC.record, self)
    if not ok or not record then return '' end
    return string.lower(tostring(record.race or ''))
end

local function raceAllowed(def)
    local required = def and tostring(def.requiredRace or '') or ''
    if required == '' then return true end
    return currentRace() == string.lower(required)
end

local function perkAllowed(def)
    local required = def and tostring(def.requiredPerkId or '') or ''
    if required == '' then return true end
    local perks = I.RequiemPerks
    if not perks or type(perks.isActive) ~= 'function' then return false end
    local ok, owned = pcall(perks.isActive, required)
    return ok and owned == true
end

local function abilityAllowed(def)
    return raceAllowed(def) and perkAllowed(def)
end

local function selectedAbility()
    local ok, spell = pcall(Actor.getSelectedSpell, self)
    if not ok or not spell then return nil end
    return catalog.getBySpellId(spell.id)
end

local function remaining(def)
    if not def then return 0.0 end
    return math.max(0.0, number(cooldowns[def.id], 0.0))
end

local function modifyOwnedEffect(def, desired)
    if def.mode == 'toggleState' then return true, 'state-only' end
    local effectId = tostring(def.effectId or '')
    if effectId == '' then return false, 'missing-effect-id' end
    desired = math.max(0.0, number(desired, 0.0))
    local old = math.max(0.0, number(appliedMagnitudes[def.id], 0.0))
    local delta = desired - old
    if math.abs(delta) <= 0.0001 then return true, 'unchanged' end

    local effects = Actor.activeEffects(self)
    if not effects then return false, 'missing-active-effects' end
    local ok, err = pcall(function() effects:modify(delta, effectId) end)
    if not ok then return false, tostring(err) end
    appliedMagnitudes[def.id] = desired
    return true, 'ok'
end

local function activateToggle(def)
    local newState = toggles[def.id] ~= true
    local desired = newState and math.max(0.0, number(def.magnitude, 0.0)) or 0.0
    local ok, reason = modifyOwnedEffect(def, desired)
    if not ok then
        if DEBUG then if requiemDebugEnabled() then print(TAG .. ' TOGGLE ERROR | ' .. tostring(def.id) .. ' | ' .. tostring(reason)) end end
        return false
    end
    toggles[def.id] = newState
    if def.debugTag and requiemDebugEnabled() then print(def.debugTag .. ' MODE | enabled=' .. tostring(newState)) end
    local name = l10n(def.nameKey)
    ui.showMessage(newState and l10n(def.onMessageKey or 'AbilityToggleOnMessage', { name = name }) or l10n(def.offMessageKey or 'AbilityToggleOffMessage', { name = name }))
    return true
end

local function activateEvent(def)
    if type(self.sendEvent) ~= 'function' or not def.activationEvent then return false end
    local ok, err = pcall(self.sendEvent, self, def.activationEvent, { abilityId = def.id })
    if not ok then
        if DEBUG then if requiemDebugEnabled() then print(TAG .. ' EVENT ERROR | ' .. tostring(def.id) .. ' | ' .. tostring(err)) end end
        return false
    end
    return true
end

local function activate(def)
    if not def or cfg.enabled == false then return false, 'disabled' end
    if not require('scripts.Requiem.casting_status_rules').magicAttempt(self) then return false,'quest-duel' end
    if not raceAllowed(def) then return false, 'wrong-race' end
    if not perkAllowed(def) then return false, 'missing-perk' end
    local left = remaining(def)
    if left > 0.001 then
        ui.showMessage(l10n('AbilityCooldownMessage', { seconds = string.format('%.1f', left) }))
        return false, 'cooldown'
    end

    local ok = false
    if def.mode == 'toggleEffect' or def.mode == 'toggleState' then
        ok = activateToggle(def)
    elseif def.mode == 'event' then
        ok = activateEvent(def)
    end
    if not ok then return false, 'activation-failed' end

    local cd = math.max(0.0, number(def.cooldownSeconds, 0.0))
    cooldowns[def.id] = cd
    if DEBUG then
        if requiemDebugEnabled() then print(string.format('%s ACTIVATE | id=%s | mode=%s | cooldown=%.3fs | Magicka=0 | nativeCast=false',
            TAG, tostring(def.id), tostring(def.mode), cd)) end
    end
    return true, 'ok'
end

local function blockNativeCastForSelectedAbility()
    local def = selectedAbility()
    if not def or not abilityAllowed(def) then return end
    if Actor.getStance(self) ~= Actor.STANCE.Spell then return end
    local controls = self.controls
    if not controls or not self.ATTACK_TYPE then return end
    controls.use = self.ATTACK_TYPE.NoAttack
end

local function setToggleState(id, active, silent)
    local def = catalog.get(id)
    if not def or (def.mode ~= 'toggleEffect' and def.mode ~= 'toggleState') then return false, 'not-toggle' end
    if active == true and not require('scripts.Requiem.casting_status_rules').magicAttempt(self) then
        return false,'quest-duel'
    end
    if active == true and not raceAllowed(def) then return false, 'wrong-race' end
    if active == true and not perkAllowed(def) then return false, 'missing-perk' end
    local desired = active == true and math.max(0.0, number(def.magnitude, 0.0)) or 0.0
    local ok, reason = modifyOwnedEffect(def, desired)
    if not ok then return false, reason end
    toggles[def.id] = active == true
    if silent ~= true then
        local name = l10n(def.nameKey)
        ui.showMessage(active == true and l10n(def.onMessageKey or 'AbilityToggleOnMessage', { name = name }) or l10n(def.offMessageKey or 'AbilityToggleOffMessage', { name = name }))
    end
    return true, 'ok'
end

local function onFrame()
    if cfg.enabled == false then return end

    local nextPressed = gameplayInput.booleanAction(common.abilityActionKey)
    local justPressed = nextPressed and not abilityPressed
    abilityPressed = nextPressed
    if not gameplayInput.allowed() then return end

    -- Selector spells are display/selection records only. If the player presses
    -- the ordinary native Use/Cast action while one is selected, suppress the
    -- native spell path so there is no accidental Magicka transaction or cast animation.
    blockNativeCastForSelectedAbility()

    if not justPressed or core.isWorldPaused() then return end

    local def = selectedAbility()
    if not def then return end
    activate(def)
end

local function onUpdate(dt)
    dt = math.max(0.0, number(dt, 0.0))
    if core.isWorldPaused() then return end
    -- Perk-owned selectors follow live ownership, including removal/reacquisition.
    local spells = Actor.spells(self)
    for _, def in ipairs(catalog.all()) do
        if def.autoGrantPerk and spells and I.RequiemPerks and I.RequiemPerks.isActive then
            if abilityAllowed(def) then
                local record = core.magic.spells.records[def.spellId]
                if record and not spells[def.spellId] then spells:add(record) end
            else
                if spells[def.spellId] then spells:remove(def.spellId) end
                toggles[def.id] = false
            end
        end
    end
    for id, value in pairs(cooldowns) do
        value = math.max(0.0, number(value, 0.0) - dt)
        cooldowns[id] = value
    end
end

local function onInactive()
    abilityPressed = false
end

local function onSave()
    return {
        cooldowns = cooldowns,
        toggles = toggles,
        appliedMagnitudes = appliedMagnitudes,
    }
end

local function onLoad(data)
    cooldowns = {}
    toggles = {}
    appliedMagnitudes = {}
    abilityPressed = false
    if type(data) ~= 'table' then return end
    if type(data.cooldowns) == 'table' then
        for id, value in pairs(data.cooldowns) do cooldowns[id] = math.max(0.0, number(value, 0.0)) end
    end
    if type(data.toggles) == 'table' then
        for id, value in pairs(data.toggles) do toggles[id] = value == true end
    end
    if type(data.appliedMagnitudes) == 'table' then
        for id, value in pairs(data.appliedMagnitudes) do appliedMagnitudes[id] = math.max(0.0, number(value, 0.0)) end
    end
end

local function onInit()
    abilityPressed = false
    if DEBUG then
        if requiemDebugEnabled() then print(string.format('%s v0.96z80zz armed | abilities=%d | separateAction=%s | Magicka=0 | nativeCast=false',
            TAG, #catalog.all(), tostring(common.abilityActionKey))) end
    end
end

return {
    interfaceName = 'RequiemAbilities',
    interface = {
        version = 1,
        getSelectedAbility = selectedAbility,
        getById = catalog.get,
        getBySpellId = catalog.getBySpellId,
        getCooldownRemaining = function(id)
            local def = catalog.get(id)
            return remaining(def)
        end,
        isToggleActive = function(id) return toggles[tostring(id or '')] == true end,
        setToggleActive = function(id, active, silent) return setToggleState(id, active == true, silent == true) end,
        deactivateById = function(id, silent) return setToggleState(id, false, silent == true) end,
        activateSelected = function()
            local def = selectedAbility()
            if not def then return false, 'no-selected-ability' end
            return activate(def)
        end,
        activateById = function(id)
            local def = catalog.get(id)
            if not def then return false, 'unknown-ability' end
            return activate(def)
        end,
    },
    engineHandlers = {
        onInit = onInit,
        onFrame = onFrame,
        onUpdate = onUpdate,
        onInactive = onInactive,
        onSave = onSave,
        onLoad = onLoad,
    },
}
