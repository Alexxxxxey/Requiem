---@omw-context player
-- Morrowind Requiem v0.96z81f test starter for Detect Key + Detect Enchantment.
-- Generic Ability bootstrap grants all selector spells. This script directly
-- toggles both new detect effects on after chargen so testing needs no keybind.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local ui = require('openmw.ui')
local I = require('openmw.interfaces')

local balance = require('scripts.Requiem.balance_config')

local Player = types.Player
local cfg = ((balance.detectObjects or {}).testBootstrap or {})
local l10n = core.l10n('Requiem')
local TAG = '[Requiem:DetectObjectsTest]'
local elapsed = 0.0
local done = false

local function activate(id, enabled)
    if enabled ~= true or not I.RequiemAbilities or type(I.RequiemAbilities.activateById) ~= 'function' then return false end
    if type(I.RequiemAbilities.isToggleActive) == 'function' then
        local okState, value = pcall(I.RequiemAbilities.isToggleActive, id)
        if okState and value == true then return true end
    end
    local ok, value = pcall(I.RequiemAbilities.activateById, id)
    return ok and value == true
end

local function setup()
    if cfg.enabled ~= true or not Player.isCharGenFinished(self) then return false end
    local key = activate('test_detect_key', cfg.autoActivateKey)
    local enchantment = activate('test_detect_enchantment', cfg.autoActivateEnchantment)
    ui.showMessage(l10n('DetectObjectsTestReadyMessage', { feet = string.format('%.0f', tonumber(cfg.magnitudeFeet) or 150.0) }))
    if requiemDebugEnabled() then print(string.format('%s READY | magnitude=%.1fft | keyActive=%s | enchantActive=%s',
        TAG, tonumber(cfg.magnitudeFeet) or 150.0, tostring(key), tostring(enchantment))) end
    return true
end

local function reset()
    elapsed = 0.0
    done = false
end

local function onUpdate(dt)
    if done or cfg.enabled ~= true then return end
    elapsed = elapsed + math.max(0.0, tonumber(dt) or 0.0)
    if elapsed < 1.15 then return end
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
