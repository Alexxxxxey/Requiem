---@omw-context local
-- Morrowind Requiem v0.96z81fr
-- Makes only actors marked by the dedicated conjuration visual-test fixture
-- passive.  Normal world creatures are untouched.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local self = require('openmw.self')
local types = require('openmw.types')
local I = require('openmw.interfaces')

local Actor = types.Actor
local AI = I.AI
local PASSIVE_EVENT = 'RequiemConjurationVisualTestPassive'

local passive = false
local label = nil
local elapsed = 0.0

local function forcePassive()
    if not passive then return end

    pcall(function()
        local fight = Actor.stats.ai.fight(self)
        if fight then fight.base = 0 end
    end)
    pcall(function()
        local alarm = Actor.stats.ai.alarm(self)
        if alarm then alarm.base = 0 end
    end)
    pcall(function()
        local flee = Actor.stats.ai.flee(self)
        if flee then flee.base = 0 end
    end)
    pcall(function()
        local hello = Actor.stats.ai.hello(self)
        if hello then hello.base = 0 end
    end)

    if AI and AI.removePackages then
        pcall(AI.removePackages, 'Combat')
        pcall(AI.removePackages, 'Pursue')
    end
end

local function onPassive(data)
    local first = not passive
    passive = true
    if type(data) == 'table' then label = tostring(data.label or label or '') end
    forcePassive()
    if first then
        if requiemDebugEnabled() then print(string.format('[Requiem:ConjurationVisualTest] PASSIVE | %s | id=%s',
            tostring(label or self.recordId or '?'), tostring(self.recordId or ''))) end
    end
end

return {
    engineHandlers = {
        onUpdate = function(dt)
            if not passive then return end
            elapsed = elapsed + (tonumber(dt) or 0.0)
            if elapsed >= 0.10 then
                elapsed = 0.0
                forcePassive()
            end
        end,
    },
    eventHandlers = {
        [PASSIVE_EVENT] = onPassive,
    },
}
