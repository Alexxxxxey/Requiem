-- Shared design-space positions for the skill miniatures and their tree view.
-- This module has no owner/UI dependencies; the caller supplies the snapshot.
local M = {}

local function finite(value, fallback)
    local n = tonumber(value)
    if n == nil or n ~= n or n == math.huge or n == -math.huge then return fallback end
    return n
end

local function coordinate(node, axis)
    return math.max(0, math.min(1, finite(node and node[axis], .5)))
end

local function point(value)
    if type(value) ~= 'table' then return nil end
    local x, y = finite(value.x), finite(value.y)
    if x == nil or y == nil then return nil end
    return {x=x, y=y}
end

function M.mini(overview, treeId)
    local groups = {{}, {}, {}}
    for _, tree in ipairs(type(overview) == 'table' and overview.trees or {}) do
        local row = finite(tree.order, 3)
        if row ~= math.floor(row) or row < 1 or row > 3 then row = 3 end
        groups[row][#groups[row]+1] = tree
    end
    for row, trees in ipairs(groups) do
        local width = (1472-12*math.max(0, #trees-1))/math.max(1, #trees)
        for column, tree in ipairs(trees) do
            if tree.id == treeId then
                local rect = {x=64+(column-1)*(width+12), y=185+(row-1)*202+29,
                    width=width, height=157}
                local points = {}
                for _, node in ipairs(tree.nodes or {}) do
                    -- Leave room for the 18px framed XP meter and a learned halo.
                    points[node.id] = {x=rect.x+16+coordinate(node, 'x')*(width-32),
                        y=rect.y+73+coordinate(node, 'y')*70}
                end
                return points, rect
            end
        end
    end
    return {}, nil
end

-- Navigate the actual thumbnail rectangles. Horizontal movement stays in its
-- row; vertical movement chooses the closest column of the next populated row.
function M.overviewFirst(overview)
    local first,top,left
    for _,tree in ipairs(type(overview)=='table' and overview.trees or {})do
        local _,rect=M.mini(overview,tree.id)
        if rect and (not top or rect.y<top or rect.y==top and rect.x<left)then
            first,top,left=tree.id,rect.y,rect.x
        end
    end
    return first
end
function M.overviewNeighbour(overview, selectedId, dx, dy)
    local trees=type(overview)=='table' and overview.trees or {}
    local _,current=M.mini(overview,selectedId)
    if not current then return M.overviewFirst(overview)end
    local best,alongBest,acrossBest
    for _,tree in ipairs(trees)do
        local _,rect=M.mini(overview,tree.id)
        local x=(rect.x+rect.width/2)-(current.x+current.width/2)
        local y=rect.y-current.y
        local along=dx~=0 and x*dx or y*dy
        if tree.id~=selectedId and along>0 and (dx==0 or y==0)then
            local across=math.abs(dx~=0 and y or x)
            if not alongBest or along<alongBest or along==alongBest and across<acrossBest then
                best,alongBest,acrossBest=tree.id,along,across
            end
        end
    end
    return best or selectedId
end

function M.main(snapshot, selectedId, zoom)
    local nodes = type(snapshot) == 'table' and snapshot.nodes or {}
    local fx, fy = .5, .5
    for _, node in ipairs(nodes) do
        if node.id == selectedId then
            fx, fy = coordinate(node, 'x'), coordinate(node, 'y')
            break
        end
    end
    zoom = finite(zoom, 1)
    if zoom <= 0 then zoom = 1 end
    local points = {}
    for _, node in ipairs(nodes) do
        points[node.id] = {
            x=45+(.09+(coordinate(node, 'x')-fx)*.82*zoom+.82*fx)*1005,
            y=185+(.08+(coordinate(node, 'y')-fy)*.80*zoom+.80*fy)*610,
        }
    end
    return points
end

-- Linear interpolation only: the caller owns timing/easing and screen scale.
-- Nodes present at only one endpoint stay there instead of flying from (0,0).
function M.mix(from, to, progress)
    from, to = type(from) == 'table' and from or {}, type(to) == 'table' and to or {}
    local t = math.max(0, math.min(1, finite(progress, 0)))
    local result = {}
    for id, value in pairs(from) do
        local a, b = point(value), point(to[id])
        if a and b then
            result[id] = {x=a.x+(b.x-a.x)*t, y=a.y+(b.y-a.y)*t}
        elseif a then result[id] = a end
    end
    for id, value in pairs(to) do
        if result[id] == nil then result[id] = point(value) end
    end
    return result
end

return M
