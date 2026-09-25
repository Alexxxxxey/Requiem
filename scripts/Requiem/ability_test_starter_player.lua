---@omw-context player
-- Morrowind Requiem v0.96z80zw test starter for the generic Ability framework.
-- Automatically grants the two selector spells; no console setup is required.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local ui = require('openmw.ui')

local balance = require('scripts.Requiem.balance_config')
local catalog = require('scripts.Requiem.ability_catalog')

local Actor = types.Actor
local Player = types.Player
local cfg = ((balance.abilities or {}).testBootstrap or {})
local l10n = core.l10n('Requiem')
local TAG = '[Requiem:AbilityTest]'

local elapsed = 0.0
local granted = false

local function number(value, fallback)
    value = tonumber(value)
    if value == nil then return fallback or 0.0 end
    return value
end

local function grantSelectors()
    if cfg.enabled ~= true or cfg.grantSelectorsOnStart ~= true then return false end
    if not Player.isCharGenFinished(self) then return false end
    local spellbook = Actor.spells(self)
    if not spellbook then return false end

    local count = 0
    local firstRecord = nil
    for _, def in ipairs(catalog.all()) do
        if def.testGrant ~= false then
        local record = core.magic.spells.records[def.spellId]
        if record then
            if spellbook[def.spellId] == nil then
                local ok = pcall(function() spellbook:add(record) end)
                if ok then count = count + 1 end
            end
            firstRecord = firstRecord or record
        end
        end
    end
    if firstRecord then pcall(Actor.setSelectedSpell, self, firstRecord) end
    if requiemDebugEnabled() then print(string.format('%s READY | selectorsAdded=%d | total=%d | selected=%s', TAG, count, #catalog.all(), firstRecord and firstRecord.id or 'none')) end
    ui.showMessage(l10n('AbilityTestReadyMessage'))
    return true
end

local function onUpdate(dt)
    if granted or cfg.enabled ~= true then return end
    elapsed = elapsed + math.max(0.0, number(dt, 0.0))
    if elapsed < 0.50 then return end
    elapsed = 0.0
    granted = grantSelectors()
end

local function onCooldownTest()
    local fatigue = Actor.stats.dynamic.fatigue(self)
    if not fatigue then return end
    local maximum = math.max(0.0, number(fatigue.base, 0.0) + number(fatigue.modifier, 0.0))
    local before = math.max(0.0, number(fatigue.current, 0.0))
    local amount = math.max(0.0, number(cfg.cooldownTestFatigueRestore, 25.0))
    fatigue.current = math.min(maximum, before + amount)
    local restored = math.max(0.0, number(fatigue.current, before) - before)
    ui.showMessage(l10n('AbilityTestCooldownResult', { amount = string.format('%.0f', restored) }))
    if requiemDebugEnabled() then print(string.format('%s COOLDOWN_TEST | restored=%.1f | fatigue=%.1f/%.1f', TAG, restored, number(fatigue.current, 0.0), maximum)) end
end

local function reset()
    elapsed = 0.0
    granted = false
end

return {
    engineHandlers = {
        onInit = reset,
        onLoad = reset,
        onUpdate = onUpdate,
    },
    eventHandlers = {
        RequiemAbilityTestCooldownActivated = onCooldownTest,
    },
}
