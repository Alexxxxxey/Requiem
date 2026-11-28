-- Requiem-owned perk catalogue and transactions. Funding in the host remains
-- the sole ownership source; this module stores no character state or currency.
local M = {}

local function copy(value, seen)
    if type(value) ~= 'table' then return value end
    seen = seen or {}
    if seen[value] then return seen[value] end
    local out = {}
    seen[value] = out
    for key, item in pairs(value) do out[copy(key, seen)] = copy(item, seen) end
    return out
end

local function resolve(value)
    if type(value) == 'function' then return value() end
    return value
end

local function sortedKeys(values)
    local keys = {}
    for key in pairs(values) do keys[#keys + 1] = key end
    table.sort(keys)
    return keys
end

local function finite(value)
    local n = tonumber(value)
    if n and n == n and n ~= math.huge and n ~= -math.huge then return n end
end

function M.new(options)
    assert(type(options) == 'table', 'Perk registry needs host callbacks')
    assert(type(options.isOwned) == 'function', 'Perk registry needs isOwned')
    assert(type(options.capture) == 'function', 'Perk registry needs capture')
    assert(type(options.restore) == 'function', 'Perk registry needs restore')
    local definitions, constellations = {}, {}
    local busy = false
    local api = {}

    local function owned(id)
        return options.isOwned(id) == true
    end

    local function omitted(requirement)
        return resolve(requirement.omit) == true
    end

    local function evaluate(definition)
        local result = { satisfied = true, requirements = {} }
        for _, requirement in ipairs(definition.requirements or {}) do
            if not omitted(requirement) then
                -- A broken check must never make a purchase available.
                local ok, met = pcall(requirement.check)
                met = ok and met == true
                local labelOk, label = pcall(resolve, requirement.localizedName)
                if not labelOk or label == nil then label = requirement.id or '' end
                result.requirements[#result.requirements + 1] = {
                    id = requirement.id,
                    name = tostring(label),
                    satisfied = met,
                    hidden = resolve(requirement.hideInUi) == true
                        or (resolve(requirement.hidden) == true and not met),
                }
                if not met then result.satisfied = false end
            end
        end
        table.sort(result.requirements, function(a, b)
            if a.name == b.name then return tostring(a.id) < tostring(b.id) end
            return a.name < b.name
        end)
        return result
    end

    local function dependencies(definition)
        local found = {}
        local visit
        visit = function(requirement)
            if type(requirement) ~= 'table' or omitted(requirement) then return end
            local graph = requirement.graph
            if type(graph) ~= 'table' then return end
            if graph.kind == 'perk' or graph.kind == 'optionalPerk' then
                for _, id in ipairs(graph.perkIds or {}) do
                    if id ~= definition.id and definitions[id] then found[id] = true end
                end
            elseif graph.kind == 'group' then
                for _, child in ipairs(graph.requirements or {}) do visit(child) end
            end
        end
        for _, requirement in ipairs(definition.requirements or {}) do visit(requirement) end
        return sortedKeys(found)
    end

    -- Only perk ownership prerequisites participate in a refund. A temporary
    -- skill/stat shortfall does not revoke an already purchased perk.
    local graphMet
    graphMet = function(requirement, remaining)
        if type(requirement) ~= 'table' or omitted(requirement) then return true, false end
        local graph = requirement.graph
        if type(graph) ~= 'table' then return true, false end
        if graph.kind == 'perk' or graph.kind == 'optionalPerk' then
            local any, all, count = false, true, 0
            for _, id in ipairs(graph.perkIds or {}) do
                if graph.kind ~= 'optionalPerk' or definitions[id] then
                    count = count + 1
                    local has = remaining[id] == true
                    any, all = any or has, all and has
                end
            end
            if graph.kind == 'optionalPerk' and count == 0 then return true, false end
            return (graph.mode == 'all' and all) or (graph.mode ~= 'all' and any), true
        end
        if graph.kind == 'group' then
            local any, all, count, relevantGroup = false, true, 0, false
            for _, child in ipairs(graph.requirements or {}) do
                if type(child) == 'table' and not omitted(child) then
                    local met, relevant = graphMet(child, remaining)
                    relevantGroup = relevantGroup or relevant
                    -- An unrelated alternative may still satisfy an OR group.
                    -- Other skill/stat checks in an AND group cannot revoke
                    -- an existing purchase during a prerequisite refund.
                    if not relevant and graph.mode == 'any' and type(child.check) == 'function' then
                        local ok, value = pcall(child.check)
                        met = ok and value == true
                    end
                    count = count + 1
                    any, all = any or met, all and met
                end
            end
            if count == 0 or not relevantGroup then return true, false end
            return (graph.mode == 'any' and any) or (graph.mode ~= 'any' and all), true
        end
        -- Negated and registration-only conditions are not positive links.
        return true, false
    end

    function api.registerPerk(definition)
        assert(not busy, 'Cannot register perks during a transaction')
        assert(type(definition) == 'table' and type(definition.id) == 'string'
            and definition.id ~= '', 'Perk definition needs an id')
        assert(not definitions[definition.id], 'Duplicate perk: ' .. definition.id)
        assert(type(definition.requirements) == 'table', 'Perk definition needs requirements')
        assert(type(definition.onAdd) == 'function' and type(definition.onRemove) == 'function',
            'Perk definition needs lifecycle callbacks')
        for _, requirement in ipairs(definition.requirements) do
            assert(type(requirement) == 'table' and type(requirement.check) == 'function',
                'Perk requirement needs a check')
        end
        definitions[definition.id] = copy(definition)
    end

    function api.registerConstellation(definition)
        assert(not busy, 'Cannot register constellations during a transaction')
        assert(type(definition) == 'table', 'Constellation definition needs a table')
        local normalized = copy(definition)
        normalized.positions = {}
        for id, point in pairs(definition.positions or {}) do
            assert(type(point) == 'table', 'Constellation point needs a table')
            local x, y = finite(point.x or point[1]), finite(point.y or point[2])
            if x and y then normalized.positions[id] = { x = x, y = y } end
        end
        local mod, section, group = definition.mod or '', definition.type or '', definition.group or ''
        constellations[mod] = constellations[mod] or {}
        constellations[mod][section] = constellations[mod][section] or {}
        constellations[mod][section][group] = normalized
    end

    function api.getPerkIDs()
        return sortedKeys(definitions)
    end

    function api.isRegistered(id)
        return definitions[id] ~= nil
    end

    -- Gameplay queries use this path without allocating a UI wrapper or any
    -- metadata tables. Unknown funding entries never become active perks.
    function api.isOwned(id)
        return definitions[id] ~= nil and owned(id)
    end

    function api.getPlayerPerks()
        local ids = {}
        for _, id in ipairs(api.getPerkIDs()) do
            if owned(id) then ids[#ids + 1] = id end
        end
        return ids
    end

    function api.getPerkTrees()
        local trees = {}
        for _, id in ipairs(api.getPerkIDs()) do
            local definition = definitions[id]
            local treeId, category = definition.treeId, definition.category or {}
            if type(treeId) == 'string' and not trees[treeId] then
                trees[treeId] = {
                    id = treeId, name = tostring(category.group or treeId),
                    order = tonumber(category.layoutRow) or 99,
                    layoutOrder = category.layoutOrder or treeId,
                }
            end
        end
        local rows = {}
        for _, id in ipairs(sortedKeys(trees)) do rows[#rows + 1] = trees[id] end
        table.sort(rows, function(a, b)
            if a.order ~= b.order then return a.order < b.order end
            if tostring(a.layoutOrder) ~= tostring(b.layoutOrder) then
                return tostring(a.layoutOrder) < tostring(b.layoutOrder)
            end
            return a.id < b.id
        end)
        return rows
    end

    function api.getConstellation(mod, section, group)
        local byMod = constellations[mod]
        local bySection = byMod and byMod[section]
        return copy(bySection and bySection[group])
    end

    function api.getPerk(id)
        local definition = definitions[id]
        if not definition then return nil end
        -- Fresh wrappers and copied tables prevent UI clients changing the
        -- catalogue, while closures retain one authoritative registration.
        return {
            id = function() return id end,
            name = function() return tostring(resolve(definition.localizedName) or id) end,
            description = function() return tostring(resolve(definition.localizedDescription) or '') end,
            treeId = function() return definition.treeId end,
            category = function() return copy(definition.category or {}) end,
            graph = function() return copy(definition.graph or definition.requirements.graph or {}) end,
            active = function() return owned(id) end,
            hidden = function() return resolve(definition.hidden) == true end,
            dependencies = function() return dependencies(definition) end,
            evaluateRequirements = function() return evaluate(definition) end,
        }
    end

    function api.canAffordPerk(perk)
        local id = type(perk) == 'string' and perk
            or (type(perk) == 'table' and type(perk.id) == 'function' and perk:id())
        local definition = id and definitions[id]
        -- Requiem's price is its point requirement, never a second budget.
        return definition ~= nil and evaluate(definition).satisfied
    end

    local function transaction(action)
        if busy then return false, 'busy' end
        busy = true
        local captured, checkpoint = pcall(options.capture)
        if not captured then busy = false; return false, 'capture-failed' end
        local ok, result, reason, affected = pcall(action)
        if not ok then
            local restored, restoreError = pcall(options.restore, checkpoint)
            busy = false
            if not restored then error('Perk rollback failed: ' .. tostring(restoreError)) end
            return false, 'callback-failed: ' .. tostring(result)
        end
        busy = false
        return result, reason, affected
    end

    function api.purchasePerk(id)
        return transaction(function()
            local definition = definitions[id]
            if not definition then return false, 'unknown-perk' end
            if owned(id) then return false, 'already-owned' end
            if not evaluate(definition).satisfied then return false, 'requirements' end
            definition.onAdd()
            assert(owned(id), 'onAdd did not record ownership: ' .. id)
            return true, nil, { id }
        end)
    end

    local function refundCascade(id)
        local remaining, remove = {}, {}
        for _, activeId in ipairs(api.getPlayerPerks()) do remaining[activeId] = true end
        if not remaining[id] then return {} end
        remaining[id], remove[id] = nil, true
        local changed = true
        while changed do
            changed = false
            for _, activeId in ipairs(sortedKeys(remaining)) do
                local definition, met, affected = definitions[activeId], true, false
                for _, parent in ipairs(dependencies(definition)) do
                    if remove[parent] then affected = true; break end
                end
                if affected then
                    for _, requirement in ipairs(definition.requirements or {}) do
                        local satisfied, relevant = graphMet(requirement, remaining)
                        if relevant and not satisfied then met = false; break end
                    end
                end
                if not met then
                    remaining[activeId], remove[activeId] = nil, true
                    changed = true
                end
            end
        end
        return sortedKeys(remove)
    end

    -- Dependents run onRemove before their prerequisites. Deterministic cycle
    -- handling also ensures every callback runs exactly once.
    local function removalOrder(ids)
        local selected, visited, ordered = {}, {}, {}
        for _, id in ipairs(ids) do selected[id] = true end
        local visit
        visit = function(id)
            if visited[id] then return end
            visited[id] = true
            for _, child in ipairs(ids) do
                if not visited[child] then
                    for _, parent in ipairs(dependencies(definitions[child])) do
                        if parent == id then visit(child); break end
                    end
                end
            end
            ordered[#ordered + 1] = id
        end
        for _, id in ipairs(sortedKeys(selected)) do visit(id) end
        return ordered
    end

    local function remove(ids)
        local ordered = removalOrder(ids)
        for _, id in ipairs(ordered) do
            definitions[id].onRemove()
            assert(not owned(id), 'onRemove did not clear ownership: ' .. id)
        end
        return true, nil, ordered
    end

    function api.refundPerk(id)
        return transaction(function()
            if not definitions[id] then return false, 'unknown-perk' end
            if not owned(id) then return false, 'not-owned' end
            return remove(refundCascade(id))
        end)
    end

    function api.respecPerks()
        return transaction(function() return remove(api.getPlayerPerks()) end)
    end

    function api.requirements()
        return {
            hasPerk = function(...)
                local ids = { ... }
                return {
                    id = 'requiem.requirement.owned_perk',
                    graph = { kind = 'perk', mode = 'any', perkIds = copy(ids) },
                    check = function()
                        for _, id in ipairs(ids) do if owned(id) then return true end end
                        return false
                    end,
                    localizedName = function()
                        local names = {}
                        for _, id in ipairs(ids) do
                            local perk = api.getPerk(id)
                            names[#names + 1] = perk and perk:name() or id
                        end
                        return table.concat(names, ' / ')
                    end,
                }
            end,
        }
    end

    return api
end

return M
