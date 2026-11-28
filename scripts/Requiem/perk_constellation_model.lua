-- Read-only tree view of Requiem's canonical registration and ownership.
-- The registry remains the authority for requirements and dependencies.
local M = {}

local function copy(value, seen)
    if type(value) ~= 'table' then return value end
    seen = seen or {}
    if seen[value] then return seen[value] end
    local result = {}
    seen[value] = result
    for key, item in pairs(value) do result[copy(key, seen)] = copy(item, seen) end
    return result
end

local function text(value)
    -- MyGUI must never receive page-break sentinels or other control bytes.
    -- Preserve UTF-8 bytes and ordinary line breaks; normalize CRLF first.
    return (tostring(value or ''):gsub('\r\n', '\n'):gsub('\r', '\n')
        :gsub('[%z\1-\9\11-\31\127]', ''))
end

local function call(api, name, ...)
    if api == nil or type(api[name]) ~= 'function' then return nil end
    local ok, result = pcall(api[name], ...)
    if ok then return result end
    return nil
end

local function method(object, name, ...)
    return call(object, name, object, ...)
end

local function finite(value)
    local n = tonumber(value)
    if n == nil or n ~= n or n == math.huge or n == -math.huge then return nil end
    return n
end

local function coordinate(point, axis, fallback)
    local n = type(point) == 'table' and finite(point[axis]) or nil
    if n == nil then n = type(fallback) == 'table' and finite(fallback[axis]) or nil end
    return math.max(0, math.min(1, n or 0.5))
end

local function constellation(owner, category, cache)
    if type(category) ~= 'table' then return nil end
    local mod, section, group = category.mod or false, category.type or false, category.group or false
    cache[mod] = cache[mod] or {}
    cache[mod][section] = cache[mod][section] or {}
    local entries = cache[mod][section]
    if entries[group] == nil then
        entries[group] = call(owner, 'getConstellation', category.mod, category.type, category.group) or false
    end
    return entries[group] or nil
end

local function nodesFor(owner, selected, objects, definitions)
    local nodes, byId = {}, {}
    for _, id in ipairs(selected) do
        local perk = objects[id]
        if perk ~= nil then
            local category = method(perk, 'category')
            local definition = constellation(owner, category, definitions)
            local position = type(definition) == 'table' and type(definition.positions) == 'table'
                and definition.positions[id] or nil
            local graph = method(perk, 'graph')
            local evaluation = method(perk, 'evaluateRequirements')
            local owned = method(perk, 'active') == true
            local requirements = {}
            if type(evaluation) == 'table' and type(evaluation.requirements) == 'table' then
                for _, requirement in ipairs(evaluation.requirements) do
                    if type(requirement) == 'table' and requirement.hidden ~= true then
                        requirements[#requirements + 1] = {
                            name = text(requirement.name or requirement.id),
                            satisfied = requirement.satisfied == true,
                        }
                    end
                end
            end
            local node = {
                id = id,
                name = text(method(perk, 'name') or id),
                description = text(method(perk, 'description')),
                x = coordinate(position, 'x', graph),
                y = coordinate(position, 'y', graph),
                owned = owned,
                available = not owned and type(evaluation) == 'table' and evaluation.satisfied == true
                    and call(owner, 'canAffordPerk', perk) == true,
                requirements = requirements,
            }
            nodes[#nodes + 1] = node
            byId[id] = node
        end
    end
    return nodes, byId
end

local function edgesFor(nodes, byId, objects)
    local edges = {}
    for _, node in ipairs(nodes) do
        local dependencies = method(objects[node.id], 'dependencies')
        local added = {}
        if type(dependencies) == 'table' then
            for _, parentId in ipairs(dependencies) do
                local parent = byId[parentId]
                if parent and parentId ~= node.id and not added[parentId] then
                    added[parentId] = true
                    edges[#edges + 1] = {
                        from = parentId, to = node.id,
                        owned = parent.owned and node.owned,
                        available = parent.owned and node.available,
                    }
                end
            end
        end
    end
    table.sort(edges, function(a, b)
        if a.from == b.from then return a.to < b.to end
        return a.from < b.from
    end)
    return edges
end

local function points(currency)
    return math.max(0, math.floor(finite(call(currency, 'getPerkPoints')) or 0))
end

function M.snapshot(owner, currency, treeId)
    treeId = treeId or 'destruction'
    local trees = call(owner, 'getPerkTrees')
    local snapshot = { nodes = {}, edges = {}, points = points(currency or owner), treeId = treeId,
        trees = type(trees) == 'table' and copy(trees) or {} }
    for _, tree in ipairs(snapshot.trees) do
        if type(tree) == 'table' and tree.id == treeId then
            snapshot.treeName = text(tree.name or treeId)
            break
        end
    end
    local ids = call(owner, 'getPerkIDs')
    if type(ids) ~= 'table' or owner == nil or type(owner.getPerk) ~= 'function' then
        snapshot.unavailable = true
        return snapshot
    end
    local selected, seen, objects = {}, {}, {}
    for _, id in ipairs(ids) do
        if type(id) == 'string' and not seen[id] then
            seen[id] = true
            local perk = call(owner, 'getPerk', id)
            if perk ~= nil and method(perk, 'treeId') == treeId then
                selected[#selected + 1] = id
                objects[id] = perk
            end
        end
    end
    table.sort(selected)
    local byId
    snapshot.nodes, byId = nodesFor(owner, selected, objects, {})
    snapshot.edges = edgesFor(snapshot.nodes, byId, objects)
    return snapshot
end

-- Batch read for the skill overview: one catalogue traversal and one public
-- perk lookup per unique ID, with shared constellation definitions per tree.
function M.overview(owner, currency)
    local overview = { points = points(currency or owner), trees = {} }
    local catalogue = call(owner, 'getPerkTrees')
    local byTree, objectsByTree = {}, {}
    for _, tree in ipairs(type(catalogue) == 'table' and catalogue or {}) do
        if type(tree) == 'table' and type(tree.id) == 'string' and not byTree[tree.id] then
            local row = copy(tree)
            row.name = text(row.name or row.id)
            row.nodes, row.edges, row.ownedCount, row.totalCount = {}, {}, 0, 0
            overview.trees[#overview.trees + 1] = row
            byTree[row.id], objectsByTree[row.id] = row, {}
        end
    end
    local ids = call(owner, 'getPerkIDs')
    if type(ids) ~= 'table' or owner == nil or type(owner.getPerk) ~= 'function' then
        overview.unavailable = true
        return overview
    end
    local seen = {}
    for _, id in ipairs(ids) do
        if type(id) == 'string' and not seen[id] then
            seen[id] = true
            local perk = call(owner, 'getPerk', id)
            local treeId = perk ~= nil and method(perk, 'treeId') or nil
            if objectsByTree[treeId] then objectsByTree[treeId][id] = perk end
        end
    end
    local definitions = {}
    for _, row in ipairs(overview.trees) do
        local objects, selected = objectsByTree[row.id], {}
        for id in pairs(objects) do selected[#selected + 1] = id end
        table.sort(selected)
        local byId
        row.nodes, byId = nodesFor(owner, selected, objects, definitions)
        row.edges = edgesFor(row.nodes, byId, objects)
        row.totalCount = #row.nodes
        for _, node in ipairs(row.nodes) do
            if node.owned then row.ownedCount = row.ownedCount + 1 end
        end
    end
    return overview
end

return M
