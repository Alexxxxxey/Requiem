-- Morrowind Requiem v0.60b
-- TEMPORARY development audit for TD/OAAB ALCH beverage records.
-- Prints exact runtime record IDs so the next pass can freeze them into the
-- permanent explicit consumable catalog and remove all temporary inference.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local config = require('scripts.Requiem.balance_config')
local consumableDb = require('scripts.Requiem.consumable_database')

local TAG = '[Requiem:ALCHAudit]'

local function enabled()
    return config.debug and config.debug.enableConsumableAlchAudit == true
end

local function printRows(label, rows)
    for _, row in ipairs(rows or {}) do
        if requiemDebugEnabled() then print(string.format(
            '%s %s | id=%s | name=%s | model=%s | icon=%s | reason=%s',
            TAG,
            label,
            tostring(row.id or ''),
            tostring(row.name or ''),
            tostring(row.model or ''),
            tostring(row.icon or ''),
            tostring(row.reason or '')
        )) end
    end
end

local function runAudit(_player)
    if not enabled() then return end

    local audit = consumableDb.auditSnapshot()
    local counts = audit.counts or {}

    if requiemDebugEnabled() then print(string.format(
        '%s v0.60b SUMMARY | TD_Drinks=%d | TD_AlcoholCandidates=%d | TD_OtherBeverages=%d | OAAB_Potions=%d | OAAB_RoutedCandidates=%d | SkoomaCandidates=%d | temporaryRouting=%s',
        TAG,
        tonumber(counts.tdDrinks) or 0,
        tonumber(counts.tdAlcohol) or 0,
        tonumber(counts.tdOtherBeverage) or 0,
        tonumber(counts.oaabPotions) or 0,
        tonumber(counts.oaabRouted) or 0,
        tonumber(counts.skoomaCandidates) or 0,
        tostring(config.debug and config.debug.enableTemporaryAlchAuditRouting == true)
    )) end

    printRows('TD_DRINK', audit.tdDrinks)
    printRows('OAAB_POTION', audit.oaabPotions)
    printRows('OAAB_ROUTED', audit.oaabRouted)
    printRows('SKOOMA_CANDIDATE', audit.skoomaCandidates)
end

return {
    engineHandlers = {
        onPlayerAdded = runAudit,
    },
}
