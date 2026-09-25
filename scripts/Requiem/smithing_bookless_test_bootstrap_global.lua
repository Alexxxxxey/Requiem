---@omw-context global
-- Morrowind Requiem v0.95e SMITHING BOOKLESS TEST bootstrap
-- Dedicated startup validation for the temporary no-book-gate testing phase.
-- This script does not grant or remove any books/items; it only validates the
-- active developer-facing switches so old saves are not mutated unexpectedly.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local balance = require('scripts.Requiem.balance_config')

local TAG = '[Requiem:SmithingBooklessTest]'
local checked = false

local function onPlayerAdded(player)
    if checked then return end
    checked = true

    local perkCfg = (((balance or {}).perks or {}).smithing or {})
    local craftDebug = ((((balance or {}).crafting or {}).debug) or {})

    local booksRequired = perkCfg.requireKnowledgeBooks ~= false
    local booksGranted = craftDebug.grantAllSmithingBooksOnStart == true
    local ok = (not booksRequired) and (not booksGranted)

    if requiemDebugEnabled() then print(string.format(
        '%s READY|v0.95e|requireKnowledgeBooks=%s|grantAllSmithingBooksOnStart=%s|status=%s|TEST=Smithing perks must depend on skill/parent/perk points only; no smithing books should be auto-added on startup',
        TAG,
        tostring(booksRequired),
        tostring(booksGranted),
        ok and 'OK' or 'BAD_CONFIG'
    )) end
end

return {
    engineHandlers = {
        onPlayerAdded = onPlayerAdded,
    },
}
