-- Morrowind Requiem v0.96z74s Security deterministic rules.
-- Pure helper module: all tunable numbers live in balance_config.lua.

local balance = require('scripts.Requiem.balance_config')
local cfg = (((balance or {}).security or {}).overhaul or {})

local M = {}

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback or 0.0 end
    return v
end

function M.config()
    return cfg
end

local function listedInsensitive(value, rows)
    local wanted = string.lower(tostring(value or ''))
    if wanted == '' then return false end
    for _, candidate in ipairs(rows or {}) do
        if wanted == string.lower(tostring(candidate or '')) then return true end
    end
    return false
end

-- Key-only is an explicit content flag, never inferred from Lock Level.  This is
-- important for compatibility: unusual/modded numeric lock levels remain ordinary
-- pickable locks unless either their object record or their assigned key is listed.
function M.isKeyOnlyLock(lockLevel, recordId, keyRecordId)
    local special = cfg.specialLocks or {}
    if listedInsensitive(recordId, special.keyOnlyRecordIds) then return true end
    if listedInsensitive(keyRecordId, special.keyOnlyKeyRecordIds) then return true end
    return false
end

function M.lockTier(lockLevel, recordId, keyRecordId)
    local level = number(lockLevel, 0)
    if level <= 0 then level = 1 end
    if M.isKeyOnlyLock(level, recordId, keyRecordId) then return nil end

    local lastRow = nil
    local lastMax = -math.huge
    for _, row in ipairs(cfg.lockTiers or {}) do
        local lo = number(row.minLevel, 1)
        local hi = number(row.maxLevel, lo)
        if hi > lastMax then
            lastMax = hi
            lastRow = row
        end
        if level >= lo and level <= hi then return row end
    end

    -- Requiem has five gameplay tiers. Numeric lock levels above the configured
    -- world range are still ordinary locks and saturate at Master rather than
    -- silently becoming quest/key-only locks.
    if lastRow and level > lastMax then return lastRow end
    return nil
end

-- Object adapter for magic and future security callers. All engine numeric
-- difficulty stays here and goes through the same canonical lockTier resolver.
-- Scripts, quests and mere possession of an assigned key are NOT extra flags.
function M.resolveLock(object)
    local types = require('openmw.types')
    if not object or not object:isValid() or
        not (types.Door.objectIsInstance(object) or types.Container.objectIsInstance(object)) then
        return { result = 'INVALID_TARGET' }
    end
    local lockable = types.Lockable
    if not lockable.isLocked(object) then return { result = 'UNLOCKED' } end
    local key = lockable.getKeyRecord(object)
    local keyId = key and key.id or ''
    local level = lockable.getLockLevel(object)
    if M.isKeyOnlyLock(level, object.recordId, keyId) then return { result = 'KEY_ONLY' } end
    local row = M.lockTier(level, object.recordId, keyId)
    return { result = row and 'LOCKED' or 'INVALID_TARGET', tier = row and row.tier }
end

function M.toolTier(kind, quality)
    local thresholds = kind == 'probe' and cfg.probeQualityThresholds or cfg.lockpickQualityThresholds
    local q = number(quality, 0.0)
    local tier = 0
    for i, threshold in ipairs(thresholds or {}) do
        if q + 1e-6 >= number(threshold, math.huge) then tier = i end
    end
    return tier
end

function M.toolThreshold(kind, tier)
    local thresholds = kind == 'probe' and cfg.probeQualityThresholds or cfg.lockpickQualityThresholds
    return number((thresholds or {})[tonumber(tier) or 0], 0.0)
end

function M.trapTierForSpellCost(cost, spellId)
    local id = string.lower(tostring(spellId or ''))
    local override = id ~= '' and (cfg.trapTierOverrides or {})[id] or nil
    if override ~= nil then
        return math.max(1, math.min(5, math.floor(number(override, 1))))
    end

    local value = math.max(0.0, number(cost, 0.0))
    local limits = cfg.trapSpellCostTierMax or { 5.0, 15.0, 30.0, 60.0 }
    for tier = 1, 4 do
        if value <= number(limits[tier], math.huge) + 1e-6 then return tier end
    end
    return 5
end

function M.trapTierRowForSpellCost(cost, spellId)
    local tier = M.trapTierForSpellCost(cost, spellId)
    for _, row in ipairs(cfg.lockTiers or {}) do
        if tonumber(row.tier) == tier then return row end
    end
    return nil
end

function M.wearMultiplier(securitySkill)
    local perPoint = math.max(0.0, number(cfg.wearReductionPerSkillPoint, 0.005))
    local floor = math.max(0.0, math.min(1.0, number(cfg.minimumWearMultiplier, 0.50)))
    local skill = math.max(0.0, number(securitySkill, 0.0))
    return math.max(floor, 1.0 - skill * perPoint)
end

function M.wearForLockTier(tierRow, securitySkill)
    if type(tierRow) ~= 'table' then return 0.0 end
    return math.max(0.0, number(tierRow.baseWear, 1.0)) * M.wearMultiplier(securitySkill)
end

function M.probeInspectionWear(securitySkill)
    return math.max(0.0, number(cfg.probeInspectionBaseWear, 1.0)) * M.wearMultiplier(securitySkill)
end

function M.requiredPerkTier(tierRow)
    if type(tierRow) ~= 'table' then return 99 end
    return math.max(1, math.floor(number(tierRow.requiredPerkTier, tierRow.tier or 99)))
end

function M.securityPerkTier(status, bonus)
    status = status or {}
    local tier = status.masterlyLockpicking == true and 3 or status.locksmithingLore == true and 2 or status.cheapTricks == true and 1 or 0
    return math.min(3, tier + math.max(0, math.floor(number(bonus, 0))))
end

function M.tierNameKey(tierRow)
    if type(tierRow) ~= 'table' then return 'SecurityTierSpecial' end
    return tostring(tierRow.nameKey or 'SecurityTierSpecial')
end

function M.isSkeletonKey(recordId)
    local id = string.lower(tostring(recordId or ''))
    for _, candidate in ipairs(((cfg.skeletonKey or {}).recordIds or {})) do
        if id == string.lower(tostring(candidate or '')) then return true end
    end
    return false
end

function M.skeletonKeyWear()
    return math.max(0.0, number((cfg.skeletonKey or {}).wearPerLock, 1.0))
end

return M
