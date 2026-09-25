---@omw-context player
-- Morrowind Requiem v0.96z77a Pickpocket vertical-slice test starter.
-- Sets Pickpocket to 100, ensures 3 perk points, and asks the global authority
-- to populate one active NPC (Mebestian Ence preferred) with deterministic tiers.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local I = require('openmw.interfaces')
local self = require('openmw.self')
local ui = require('openmw.ui')

local TAG = '[Requiem:PickpocketTest] '
local elapsed = 0.0
local dispatched = false
local retried = false

local function setup()
    local leveling = I.RequiemLeveling
    if not leveling or type(leveling.debugSetSkillBase) ~= 'function' then return false end
    local ok = leveling.debugSetSkillBase('pickpocket', 100)
    if ok ~= true then return false end
    self:sendEvent('RequiemEnsurePerkPoints', { target=3, source='v0.96z77a Pickpocket test' })
    core.sendGlobalEvent('RequiemPickpocketTestRequest', { player=self.object })
    if requiemDebugEnabled() then print(TAG .. 'SETUP|skill=100|perkPoints>=3|targetRequest=true') end
    return true
end

local function onUpdate(dt)
    elapsed = elapsed + (tonumber(dt) or 0.0)
    if not dispatched and elapsed >= 2.5 then
        if setup() then dispatched = true end
    end
    if dispatched and not retried and elapsed >= 4.0 then
        retried = true
        self:sendEvent('RequiemEnsurePerkPoints', { target=3, source='v0.96z77a Pickpocket test retry' })
    end
end

local function onTargetReady(data)
    data = type(data) == 'table' and data or {}
    ui.showMessage(core.l10n('Requiem')('PickpocketTestReady'))
    if requiemDebugEnabled() then print(TAG .. 'TARGET_READY|target=' .. tostring(data.targetName or (data.target and data.target.recordId) or '?')) end
end

return {
    engineHandlers = { onUpdate = onUpdate },
    eventHandlers = { RequiemPickpocketTestTargetReady = onTargetReady },
}
