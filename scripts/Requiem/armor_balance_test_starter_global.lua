---@omw-context global
-- Morrowind Requiem v0.96z81dk ARMOR BALANCE TEST STARTER
-- Development-only startup validation for the family AR targets. The existing
-- Character Stuff Wonderland Requiem test chest remains the automatic item
-- source for hands-on inspection.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local balance = require('scripts.Requiem.balance_config')
local armorBalance = require('scripts.Requiem.equipment_armor_balance')

local TAG = '[Requiem:ArmorBalanceTest]'
local done = false

local function runOnce()
    if done then return end
    done = true

    local cfg = balance.combat and balance.combat.armorRating or {}
    local targets = cfg.familyTargetsNoShield or {}
    local counts = {}
    local sourceCounts = {}
    for _, row in pairs(armorBalance.items or {}) do
        local family = tostring(row.armorBalanceFamily or '?')
        local source = tostring(row.armorBalanceSource or '?')
        counts[family] = (counts[family] or 0) + 1
        sourceCounts[source] = (sourceCounts[source] or 0) + 1
    end

    if requiemDebugEnabled() then print(string.format('%s READY | version=v0.96z81dk | noShieldSlotWeight=%.2f | records=%d | standard=%d | explicit=%d | inherited=%d | testCell=Character Stuff Wonderland', TAG, tonumber(armorBalance.noShieldSlotWeight) or 0.90, (function() local n=0 for _ in pairs(armorBalance.items or {}) do n=n+1 end return n end)(), sourceCounts['standard-family'] or 0, sourceCounts['explicit-record'] or 0, sourceCounts['static-model-base'] or 0)) end

    local familyNames = {}
    for family in pairs(targets) do familyNames[#familyNames + 1] = family end
    table.sort(familyNames)
    for _, family in ipairs(familyNames) do
        local row = targets[family]
        if requiemDebugEnabled() then print(string.format('%s TARGET | family=%s | class=%s | noShieldAR=%s | records=%d', TAG, family, tostring(row.class), tostring(row.armorRating), counts[family] or 0)) end
    end
end

return {
    engineHandlers = {
        onInit = runOnce,
        onLoad = runOnce,
    },
}
