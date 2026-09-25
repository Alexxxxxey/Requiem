-- Morrowind Requiem v0.51d
-- Exact UI metadata adapter for ErnPerkFramework Expanded / Overhaul 0.13.7.1.
--
-- Framework 0.13.7.1 expects:
--   category = { mod="...", type="...", group="...", order=N }
-- Classic menu: mod tab -> type section -> group collapsible skill chain.
-- Constellation: mod galaxy -> type nebula -> group constellation.
-- Optional graph.x/y are normalized node coordinates.

local M = {}

local function copy(dst, src)
    for k, v in pairs(src or {}) do dst[k] = v end
    return dst
end

function M.apply(perk, tree)
    if type(perk) ~= 'table' then return perk end
    if type(tree) ~= 'table' then return perk end

    local groupName = tree.group or tree.category
    if type(groupName) == 'string' and groupName ~= '' then
        perk.category = {
            mod = tree.mod or 'Morrowind Requiem',
            type = tree.type or 'Skills',
            group = groupName,
            order = tonumber(tree.order) or 0,
        }
    end

    if tree.x ~= nil and tree.y ~= nil then
        perk.graph = perk.graph or {}
        perk.graph.x = tonumber(tree.x) or 0.5
        perk.graph.y = tonumber(tree.y) or 0.5
    end

    return perk
end

function M.withTree(perk, tree)
    return M.apply(copy({}, perk), tree)
end

return M
