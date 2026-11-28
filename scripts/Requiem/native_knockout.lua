-- Actor-local native knockout ownership. Negative Fatigue is the public path
-- into OpenMW's real knockout state; the extra amount is borrowed, not damage.
-- Combat exposes the owner through its actor-local interface. OpenMW gives each
-- script a separate require cache, so consumers delegate through that interface
-- rather than relying on a module singleton shared between script sandboxes.
-- Native fatigue changes remain visible in raw + offset.
local self = require('openmw.self')
local Actor = require('openmw.types').Actor
local balance = require('scripts.Requiem.balance_config')
local I = require('openmw.interfaces')

local module = {}

function module.new()
local M = {}
local offset = 0.0
local leases = {}
local pendingRelease = {}

local function finite(value)
    value = tonumber(value)
    if value and value == value and value > -math.huge and value < math.huge then return value end
end

local function validKey(key)
    return type(key) == 'string' and #key > 0
end

local function copyKeys(source)
    local result = {}
    for key, value in pairs(source) do
        if validKey(key) and value == true then result[key] = true end
    end
    return result
end

local function fatigueState()
    local ok, stat, current, base, maximum = pcall(function()
        local value = Actor.stats.dynamic.fatigue(self)
        if not value then return nil end
        local raw = finite(value.current)
        local rawBase = finite(value.base)
        local modifier = finite(value.modifier) or 0.0
        if not raw or not rawBase then return nil end
        return value, raw, rawBase, math.max(0.0, rawBase + modifier)
    end)
    if not ok then return nil end
    return stat, current, base, maximum
end

local function write(stat, current)
    return pcall(function() stat.current = current end)
end

local function dead()
    local ok, value = pcall(function()
        return finite(Actor.stats.dynamic.health(self).current)
    end)
    return ok and value ~= nil and value <= 0.0
end

local function floorFor(maximum)
    local cfg = ((balance.combat or {}).impact or {})
    local minimum = math.max(0.0, finite(cfg.knockdownFatigueReserveMinimum) or 25.0)
    local multiplier = math.max(0.0, finite(cfg.knockdownFatigueReserveMaxMultiplier) or 1.0)
    return -math.max(0.001, minimum, maximum * multiplier)
end

local function hold(stat, current, base, maximum)
    -- Zero base already causes native knockout. Never alter the resource base
    -- or add another borrow just to make its current value negative as well.
    if base == 0.0 then return true end
    local extra = math.max(0.0, current - floorFor(maximum))
    if extra == 0.0 then return true end
    if not write(stat, current - extra) then return false end
    offset = offset + extra
    return true
end

local function restoreAll()
    if offset > 0.0 then
        local stat, current, _, maximum = fatigueState()
        if not stat or not write(stat, math.min(maximum, current + offset)) then return false end
    end
    offset = 0.0
    leases = {}
    pendingRelease = {}
    return true
end

function M.has(key)
    return validKey(key) and leases[key] == true
end

function M.isActive()
    return next(leases) ~= nil
end

function M.virtualCurrent()
    local stat, current = fatigueState()
    if not stat then return nil end
    return current + offset
end

function M.begin(key)
    if not validKey(key) or dead() then return false end
    local stat, current, base, maximum = fatigueState()
    if not stat then return false end
    if not hold(stat, current, base, maximum) then return false end
    leases[key] = true
    pendingRelease[key] = nil
    return true
end

function M.finish(key)
    if not M.has(key) then return false end
    for other in pairs(leases) do
        if other ~= key then
            leases[key] = nil
            pendingRelease[key] = nil
            return true
        end
    end
    if not restoreAll() then
        -- Losing the last lease before a failed stat write would orphan its
        -- debt. Preserve it for the next update/current-save reconciliation.
        pendingRelease[key] = true
        return false
    end
    return true
end

function M.transfer(from, to)
    if not validKey(to) or not M.has(from) then return false end
    if from == to then return true end
    leases[to] = true
    pendingRelease[to] = nil
    leases[from] = nil
    pendingRelease[from] = nil
    return true
end

function M.releaseOthers(prefix, keepKey)
    if type(prefix) ~= 'string' or #prefix == 0 then return false end
    local stale = {}
    for key in pairs(leases) do
        if key:sub(1, #prefix) == prefix and key ~= keepKey then stale[#stale + 1] = key end
    end
    local ok = true
    for _, key in ipairs(stale) do
        if not M.finish(key) then ok = false end
    end
    return ok
end

function M.setVirtualCurrent(value)
    value = finite(value)
    if not value then return false end
    local stat, _, base, maximum = fatigueState()
    if not stat then return false end
    local current = value - offset
    local extra = 0.0
    if M.isActive() and base ~= 0.0 then
        extra = math.max(0.0, current - floorFor(maximum))
    end
    if not write(stat, current - extra) then return false end
    offset = offset + extra
    return true
end

function M.update()
    if not M.isActive() then return true end
    if dead() then return restoreAll() end
    local retry = {}
    for key in pairs(pendingRelease) do retry[#retry + 1] = key end
    for _, key in ipairs(retry) do M.finish(key) end
    if not M.isActive() then return true end
    -- Do not reinject an offset whose last owner has already stopped but whose
    -- restore is waiting for an available stat setter.
    local holding = false
    for key in pairs(leases) do
        if not pendingRelease[key] then holding = true; break end
    end
    if not holding then return false end
    local stat, current, base, maximum = fatigueState()
    return stat ~= nil and hold(stat, current, base, maximum)
end

function M.onSave()
    return { version = 1, offset = offset, leases = copyKeys(leases), pendingRelease = copyKeys(pendingRelease) }
end

function M.onLoad(data)
    -- The engine has already restored raw Fatigue. Replacing metadata must not
    -- return the old Lua runtime's borrow or inject the saved amount again.
    offset = 0.0
    leases = {}
    pendingRelease = {}
    if type(data) ~= 'table' or data.version ~= 1 or type(data.leases) ~= 'table' then return end
    local savedOffset = finite(data.offset)
    if not savedOffset or savedOffset < 0.0 then return end
    local savedLeases = copyKeys(data.leases)
    if next(savedLeases) == nil then return end
    offset = savedOffset
    leases = savedLeases
    if type(data.pendingRelease) == 'table' then
        for key in pairs(copyKeys(data.pendingRelease)) do
            if leases[key] then pendingRelease[key] = true end
        end
    end
end

function M.snapshot()
    local _, current = fatigueState()
    local virtual = current and current + offset or nil
    return { raw = current, virtual = virtual, rawCurrent = current, virtualCurrent = virtual,
        offset = offset, leases = copyKeys(leases), pendingRelease = copyKeys(pendingRelease) }
end

return M
end

local function owner()
    local combat = I.Combat
    return combat and combat.requiemNativeKnockout
end

for _, method in ipairs({ 'begin', 'finish', 'transfer', 'has', 'isActive',
    'update', 'virtualCurrent', 'setVirtualCurrent', 'releaseOthers', 'onSave', 'onLoad', 'snapshot' }) do
    local name = method
    module[name] = function(...)
        local adapter = owner()
        if adapter and type(adapter[name]) == 'function' then return adapter[name](...) end
        -- Consumers may be loaded before Combat's interface is installed, but
        -- they must never create an independent offset in their own sandbox.
        if name == 'snapshot' then return { offset = 0.0, leases = {}, pendingRelease = {} } end
        if name == 'virtualCurrent' or name == 'onSave' or name == 'onLoad' then return nil end
        return false
    end
end

return module
