---@omw-context load
-- Morrowind Requiem v0.96z66 native lock tooltip bridge.
--
-- OpenMW builds the line in C++ as: sLockLevel .. ': ' .. numericLockLevel.
-- Lua cannot replace the numeric value per object, but the formatting tag at the
-- end of sLockLevel remains active for the C++-appended suffix. We therefore keep
-- only the first localized word visible ("Lock" / "Замок") and switch to the
-- camouflage colour immediately before ': <number>'. The native row remains a
-- normal-height row with a useful label and no floating Requiem overlay.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local content = require('openmw.content')
local balance = require('scripts.Requiem.balance_config')

local cfg = (((balance or {}).security or {}).overhaul or {})
local tip = cfg.nativeLockTooltip or {}
local TAG = '[Requiem:SecurityTooltip] '

if cfg.enabled == true and tip.enabled ~= false and tip.hideNumericSuffix == true then
    local oldLock = content.gameSettings.records.sLockLevel
    local oldTrapped = content.gameSettings.records.sTrapped
    local hiddenColor = tostring(tip.hiddenNativeColorName or 'journal_topic')
    local label = tostring(oldLock or 'Lock'):match('^%S+') or tostring(oldLock or 'Lock')

    content.gameSettings.records.sLockLevel = '#{fontcolourhtml=header}' .. label .. '#{fontcolourhtml=' .. hiddenColor .. '}'
    if oldTrapped ~= nil and tostring(oldTrapped) ~= '' then
        content.gameSettings.records.sTrapped = '#{fontcolourhtml=normal}' .. tostring(oldTrapped)
    end

    if tip.debugLogging ~= false then
        if requiemDebugEnabled() then print(string.format('%sNATIVE LABEL ONLY | old=%s | visible=%s | numericSuffixColour=%s | trapColourReset=%s',
            TAG,
            tostring(oldLock),
            tostring(label),
            hiddenColor,
            tostring(oldTrapped ~= nil and tostring(oldTrapped) ~= ''))) end
    end
else
    if requiemDebugEnabled() then print(TAG .. 'PATCH DISABLED') end
end
