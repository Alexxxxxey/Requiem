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

function M.hasRequiredHands(profile,actor)
    return not profile or not profile.requireFreeHands
        or require('scripts.Requiem.casting_hands').free(actor)
end

function M.prepareTime(profile, empowered)
    if type(profile) ~= 'table' then return 0.0 end
    if empowered == true and type(profile.empowered) == 'table' then
        local override = tonumber(profile.empowered.prepareTime)
        if override ~= nil then return math.max(0.0, override) end
    end
    local duration = profile.prepareTime
    if duration == nil and profile.prepareWithChannelWindup then
        duration = (cfg.channelAnimation or {}).windupSeconds
    end
    return math.max(0.0, tonumber(duration) or 0.0)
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
    -- Prepared-only release spells commit to the native two-hand animation,
    -- but never acquire empowered gameplay merely from using that animation.
    if profile.type ~= 'channel' and not M.quickCastEnabled(profile) then return nil end
    local empowered = profile.empowered
    if type(empowered) ~= 'table' or empowered.enabled ~= true then return nil end
    return empowered
end

-- Every inert targeted carrier has one real gameplay defense owner. Unknown
-- future target effects fail closed in delivery instead of bypassing a Ward.
function M.projectileWardRoute(profile)
    if type(profile)~='table' or profile.delivery~='projectile' then return end
    if profile.targetEffect=='mental-control' then return 'mental' end
    if profile.targetEffect=='native' or profile.targetEffect=='mobility' or profile.targetEffect=='surface-light' then return 'targeted' end
end

return M
