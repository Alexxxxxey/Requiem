-- Morrowind Requiem v0.96z81fy PREPARED RELEASE EXECUTORS
-- Declarative per-spell casting profiles.
--
-- PART 2 extends the same per-spell records with optional Ready-Magic
-- empowerment. Aimed placement is deliberately still deferred to PART 3.

local balance = require('scripts.Requiem.balance_config')

local cfg = balance.magicCasting or {}
local profiles = cfg.spells or {}
local byId = {}

for id, profile in pairs(profiles) do
    if type(profile) == 'table' then
        byId[string.lower(tostring(id))] = profile
    end
end

local M = {}

function M.get(id)
    if id == nil then return nil end
    return byId[string.lower(tostring(id))]
end

function M.has(id)
    return M.get(id) ~= nil
end

function M.prepareTime(profile, empowered)
    if type(profile) ~= 'table' then return 0.0 end
    if empowered == true and type(profile.empowered) == 'table' then
        local override = tonumber(profile.empowered.prepareTime)
        if override ~= nil then return math.max(0.0, override) end
    end
    return math.max(0.0, tonumber(profile.prepareTime) or 0.0)
end

function M.quickCastEnabled(profile)
    if type(profile) ~= 'table' then return true end
    local quick = profile.quickCast
    if type(quick) ~= 'table' then return true end
    return quick.enabled ~= false
end

function M.releaseExecutor(profile)
    if type(profile) ~= 'table' then return nil end
    local value = tostring(profile.releaseExecutor or '')
    if value == '' then return nil end
    return value
end

function M.empoweredDefinition(profile)
    if type(profile) ~= 'table' then return nil end
    local empowered = profile.empowered
    if type(empowered) ~= 'table' or empowered.enabled ~= true then return nil end
    return empowered
end

return M
