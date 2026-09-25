-- Morrowind Requiem v0.60b
-- Consumable classification resolver + TEMPORARY ALCH audit assistance.
--
-- Permanent gameplay classifications remain explicit record-ID entries from
-- consumable_classification_catalog.lua.  v0.60b additionally discovers:
--   * Tamriel Data T_*_Drink_* records using TD's documented ALCH ID taxonomy;
--   * OAAB AB_* Potion records for audit, with conservative temporary routing
--     only when invariant record data contains an obvious beverage token.
--
-- The runtime-discovered rows are development-only.  They are logged so the
-- exact IDs can be frozen into the explicit catalog in the next cleanup pass.

local types = require('openmw.types')
local config = require('scripts.Requiem.balance_config')
local catalog = require('scripts.Requiem.consumable_classification_catalog')

local M = {}

local function lower(value)
    return string.lower(tostring(value or ''))
end

local function recordId(value)
    if type(value) == 'string' then return lower(value) end
    if value == nil then return '' end

    local ok, id = pcall(function() return value.recordId end)
    if ok and id ~= nil and tostring(id) ~= '' then return lower(id) end

    ok, id = pcall(function() return value.id end)
    if ok and id ~= nil then return lower(id) end

    return ''
end

local runtime = {
    scanned = false,
    items = {},
    tdDrinks = {},
    oaabPotions = {},
    oaabRouted = {},
    skoomaCandidates = {},
    counts = {
        tdDrinks = 0,
        tdAlcohol = 0,
        tdOtherBeverage = 0,
        oaabPotions = 0,
        oaabRouted = 0,
        skoomaCandidates = 0,
    },
}

local alcoholTokens = {
    'ale', 'beer', 'brandy', 'cider', 'flin', 'greef', 'liquor', 'liqueur',
    'mazte', 'mead', 'rum', 'shein', 'sujamma', 'vodka', 'whiskey', 'whisky',
    'wine', 'spirits',
}

local nonAlcoholDrinkTokens = {
    'coffee', 'juice', 'milk', 'nectar', 'tea', 'water',
}

local function containsAny(text, tokens)
    text = lower(text)
    for _, token in ipairs(tokens) do
        if text:find(token, 1, true) then
            return token
        end
    end
    return nil
end

local function auditRoutingEnabled()
    return config.debug and config.debug.enableTemporaryAlchAuditRouting == true
end

local function rowText(record)
    return table.concat({
        lower(record and record.id),
        lower(record and record.name),
        lower(record and record.model),
        lower(record and record.icon),
    }, ' | ')
end

local function addRuntime(record, category, source, reason)
    local id = lower(record and record.id)
    if id == '' or (catalog.items or {})[id] ~= nil or runtime.items[id] ~= nil then
        return
    end
    runtime.items[id] = {
        category = category,
        source = source,
        name = tostring(record.name or ''),
        reason = reason,
        temporary = true,
    }
end

local function appendRow(target, record, reason, token)
    target[#target + 1] = {
        id = lower(record and record.id),
        name = tostring((record and record.name) or ''),
        model = tostring((record and record.model) or ''),
        icon = tostring((record and record.icon) or ''),
        reason = reason,
        token = token,
    }
end

local function sortRows(rows)
    table.sort(rows, function(a, b) return tostring(a.id) < tostring(b.id) end)
end

local function scanRuntime()
    if runtime.scanned then return end
    runtime.scanned = true

    local tempRouting = auditRoutingEnabled()

    for _, record in pairs(types.Potion.records) do
        local id = lower(record.id)
        local text = rowText(record)

        -- Skooma-like records are never routed to Food.  They stay Potion-side
        -- in the Skyrim-like inventory model and are logged for later balancing.
        if id:find('skooma', 1, true) or text:find('skooma', 1, true) then
            appendRow(runtime.skoomaCandidates, record, 'skooma-token', 'skooma')
            runtime.counts.skoomaCandidates = runtime.counts.skoomaCandidates + 1
            if tempRouting and (catalog.items or {})[id] == nil then
                addRuntime(record, 'skooma', 'runtime-audit', 'skooma-token')
            end
        end

        -- Tamriel Data formally reserves the `Drink` ALCH segment for beverage
        -- records.  We can safely route all of those to Food for UI audit while
        -- keeping alcohol-vs-nonalcoholic semantics separate for the next pass.
        if id:match('^t_.+_drink_') then
            local alcoholToken = containsAny(id, alcoholTokens) or containsAny(text, alcoholTokens)
            local nonAlcoholToken = containsAny(id, nonAlcoholDrinkTokens) or containsAny(text, nonAlcoholDrinkTokens)
            local category = alcoholToken and 'alcoholAudit' or 'beverageAudit'
            local reason = alcoholToken and ('td-drink/alcohol:' .. alcoholToken)
                or (nonAlcoholToken and ('td-drink/nonalcohol:' .. nonAlcoholToken) or 'td-drink/unknown')

            appendRow(runtime.tdDrinks, record, reason, alcoholToken or nonAlcoholToken)
            runtime.counts.tdDrinks = runtime.counts.tdDrinks + 1
            if alcoholToken then
                runtime.counts.tdAlcohol = runtime.counts.tdAlcohol + 1
            else
                runtime.counts.tdOtherBeverage = runtime.counts.tdOtherBeverage + 1
            end
            if tempRouting then
                addRuntime(record, category, 'Tamriel Data', reason)
            end
        end

        -- OAAB does not document an equivalent ALCH ID taxonomy.  Log every
        -- AB_* Potion record.  Temporary Food routing is deliberately limited
        -- to obvious invariant beverage tokens and will be replaced by explicit
        -- IDs after this audit log is reviewed.
        if id:match('^ab_') then
            appendRow(runtime.oaabPotions, record, 'oaab-potion', nil)
            runtime.counts.oaabPotions = runtime.counts.oaabPotions + 1

            local alcoholToken = containsAny(id, alcoholTokens) or containsAny(text, alcoholTokens)
            local nonAlcoholToken = containsAny(id, nonAlcoholDrinkTokens) or containsAny(text, nonAlcoholDrinkTokens)
            if alcoholToken or nonAlcoholToken then
                local category = alcoholToken and 'alcoholAudit' or 'beverageAudit'
                local token = alcoholToken or nonAlcoholToken
                local reason = alcoholToken and ('oaab-token/alcohol:' .. token)
                    or ('oaab-token/nonalcohol:' .. token)
                appendRow(runtime.oaabRouted, record, reason, token)
                runtime.counts.oaabRouted = runtime.counts.oaabRouted + 1
                if tempRouting then
                    addRuntime(record, category, 'OAAB Data', reason)
                end
            end
        end
    end

    sortRows(runtime.tdDrinks)
    sortRows(runtime.oaabPotions)
    sortRows(runtime.oaabRouted)
    sortRows(runtime.skoomaCandidates)
end

function M.classification(value)
    local id = recordId(value)
    if id == '' then return nil end
    local explicit = (catalog.items or {})[id]
    if explicit ~= nil then return explicit end
    scanRuntime()
    return runtime.items[id]
end

function M.category(value)
    local entry = M.classification(value)
    return entry and entry.category or nil
end

function M.isAlcohol(value)
    local category = M.category(value)
    return category == 'alcohol' or category == 'alcoholAudit'
end

function M.isBeverage(value)
    local category = M.category(value)
    return category == 'alcohol' or category == 'alcoholAudit' or category == 'beverageAudit'
end

function M.isSkooma(value)
    return M.category(value) == 'skooma'
end

function M.runtimeItems()
    scanRuntime()
    return runtime.items
end

function M.auditSnapshot()
    scanRuntime()
    return runtime
end

M.catalog = catalog

return M
