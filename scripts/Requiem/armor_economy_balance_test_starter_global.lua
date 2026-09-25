---@omw-context global
-- Morrowind Requiem v0.96z81dm COMPLETE ARMOR WEIGHT/VALUE AUDIT

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local balance = require('scripts.Requiem.balance_config')
local layer = require('scripts.Requiem.equipment_armor_economy_balance')

local TAG = '[Requiem:ArmorEconomyTest]'
local done = false

local function sortedKeys(t)
    local out = {}
    for k in pairs(t or {}) do out[#out + 1] = k end
    table.sort(out)
    return out
end

local function runOnce()
    if done then return end
    done = true

    local cfg = balance.economy or {}
    local values = cfg.armorSetValue or {}
    local weights = cfg.armorSetWeight or {}
    local special = cfg.armorSpecialEconomy or {}
    local counts = layer.counts or {}

    if requiemDebugEnabled() then print(string.format(
        '%s READY | version=v0.96z81dm | records=%d | weightOverrides=%d | valueOverrides=%d | shields=%d | standard=%d | special=%d | inherited=%d | durabilityIgnored=true',
        TAG,
        tonumber(counts.records) or 0,
        tonumber(counts.weight) or 0,
        tonumber(counts.value) or 0,
        tonumber(counts.shields) or 0,
        tonumber(counts.standard) or 0,
        tonumber(counts.special) or 0,
        tonumber(counts.inherited) or 0
    )) end

    for _, family in ipairs(sortedKeys(values)) do
        if requiemDebugEnabled() then print(string.format(
            '%s STANDARD | family=%s | noShieldWeight=%s | noShieldValue=%s',
            TAG, family, tostring(weights[family] or '-'), tostring(values[family] or '-')
        )) end
    end
    for _, key in ipairs(sortedKeys(special)) do
        local row = special[key] or {}
        if requiemDebugEnabled() then print(string.format(
            '%s SPECIAL | key=%s | setWeight=%s | setValue=%s | directWeight=%s | directValue=%s',
            TAG, key, tostring(row.setWeight or '-'), tostring(row.setValue or '-'),
            tostring(row.weight or '-'), tostring(row.value or '-')
        )) end
    end
end

return {
    engineHandlers = {
        onInit = runOnce,
        onLoad = runOnce,
    },
}
