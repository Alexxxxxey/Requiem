---@omw-context player
-- Morrowind Requiem v0.96z80zz dedicated Detect Life test bootstrap.
-- Automatically grants/selects only the Detect Life selector when available.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local ui = require('openmw.ui')
local I = require('openmw.interfaces')

local balance = require('scripts.Requiem.balance_config')
local catalog = require('scripts.Requiem.ability_catalog')

local Actor = types.Actor
local Player = types.Player
local cfg = ((balance.detectLife or {}).testBootstrap or {})
local l10n = core.l10n('Requiem')
local TAG = '[Requiem:DetectLifeTest]'

local elapsed = 0.0
local done = false

local function setup()
    if cfg.enabled ~= true or cfg.autoGrantSelector ~= true then return false end
    if not Player.isCharGenFinished(self) then return false end
    local def = catalog.get('test_detect_life')
    if not def then return false end
    local record = core.magic.spells.records[def.spellId]
    local spellbook = Actor.spells(self)
    if not record or not spellbook then return false end

    if spellbook[def.spellId] == nil then pcall(function() spellbook:add(record) end) end
    if cfg.autoSelectSelector == true then pcall(Actor.setSelectedSpell, self, record) end

    local activated = false
    if cfg.autoActivate == true and I.RequiemAbilities then
        local alreadyActive = false
        if type(I.RequiemAbilities.isToggleActive) == 'function' then
            local okState, value = pcall(I.RequiemAbilities.isToggleActive, 'test_detect_life')
            alreadyActive = okState and value == true
        end
        if alreadyActive then
            activated = true
        elseif type(I.RequiemAbilities.activateById) == 'function' then
            -- Activate the intended ability directly. Selection changes are not
            -- guaranteed to become visible synchronously in the same frame.
            local okActivate, value = pcall(I.RequiemAbilities.activateById, 'test_detect_life')
            activated = okActivate and value == true
        elseif type(I.RequiemAbilities.activateSelected) == 'function' then
            local okActivate, value = pcall(I.RequiemAbilities.activateSelected)
            activated = okActivate and value == true
        end
    end

    ui.showMessage(l10n('DetectLifeTestReadyMessage', { feet = string.format('%.0f', tonumber(cfg.magnitudeFeet) or 150.0) }))
    if requiemDebugEnabled() then print(string.format('%s READY | selector=%s | magnitude=%.1fft | selected=%s | autoActivate=%s',
        TAG, def.spellId, tonumber(cfg.magnitudeFeet) or 150.0, tostring(cfg.autoSelectSelector == true), tostring(activated))) end
    return true
end

local function reset()
    elapsed = 0.0
    done = false
end

local function onUpdate(dt)
    if done or cfg.enabled ~= true then return end
    elapsed = elapsed + math.max(0.0, tonumber(dt) or 0.0)
    -- Run after the generic ability bootstrap so Detect Life remains selected.
    if elapsed < 1.0 then return end
    elapsed = 0.0
    done = setup()
end

return {
    engineHandlers = {
        onInit = reset,
        onLoad = reset,
        onUpdate = onUpdate,
    },
}
