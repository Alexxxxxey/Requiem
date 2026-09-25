---@omw-context load
-- Morrowind Requiem v0.96z45 LEGACY HIDDEN TRAPS load-stage tooltip patch (UNUSED in z45).
-- OpenMW 0.51 does not expose per-object native tooltip rewriting, so the
-- native global "Trapped" GMST is blanked while actual trap records remain.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local content = require('openmw.content')
local balance = require('scripts.Requiem.balance_config')

local cfg = (((balance or {}).security or {}).hiddenTraps or {})
local TAG = '[Requiem:HiddenTraps] '

if cfg.enabled == true and cfg.hideNativeTooltip ~= false then
    local old = content.gameSettings.records.sTrapped
    content.gameSettings.records.sTrapped = ''
    if requiemDebugEnabled() then print(TAG .. 'TOOLTIP HIDDEN | sTrapped=' .. tostring(old) .. ' -> <blank>') end
else
    if requiemDebugEnabled() then print(TAG .. 'TOOLTIP PATCH DISABLED') end
end
