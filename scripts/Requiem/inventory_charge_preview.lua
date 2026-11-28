-- Read-only decoration of IE's existing charge bar. Charge owners supply the
-- same quote used by gameplay; this module neither estimates costs nor pays.
local I = require('openmw.interfaces')
local ui = require('openmw.ui')
local util = require('openmw.util')
local M = {}
local ownedBars = setmetatable({}, { __mode = 'k' })

local function finite(value)
    value = tonumber(value)
    return value and value == value and math.abs(value) ~= math.huge and value or nil
end

-- The highlighted part is the charge spent next, at the trailing edge of the
-- currently filled portion. An unaffordable quote highlights only what remains.
function M.fractions(current, maximum, cost)
    current, maximum, cost = finite(current), finite(maximum), finite(cost)
    if not current or not maximum or maximum <= 0 or not cost or cost < 0 then return nil end
    current = math.max(0, math.min(maximum, current))
    local remaining = math.max(0, current - cost)
    return {
        current = current, maximum = maximum, cost = cost,
        filled = current / maximum, start = remaining / maximum,
        width = (current - remaining) / maximum,
    }
end

local function asLayout(node)
    return node and (node.layout or node)
end

local function copy(source)
    local result = {}
    for key, value in pairs(source or {}) do result[key] = value end
    return result
end

-- Display only: payment quotes and bar geometry retain their exact values.
-- Callers that supply a custom caption should use this for its charge numbers.
function M.formatCharge(value)
    value = finite(value)
    if not value then return nil end
    value = math.floor(value + 0.5)
    local helpers = I.InventoryExtender and I.InventoryExtender.Helpers
    if helpers and type(helpers.addSeparators) == 'function' then
        local ok, text = pcall(helpers.addSeparators, value)
        if ok and text ~= nil then return tostring(text) end
    end
    return tostring(value)
end

local function previewColor()
    local constants = I.InventoryExtender and I.InventoryExtender.Constants
    local colors = constants and constants.Colors
    if colors and colors.GOLD then return colors.GOLD end
    return util.color and util.color.rgb and util.color.rgb(1, 0.8, 0)
end

local function decorate(original, item, quote)
    if not original or original.name ~= 'value' or not original.content then return nil end
    local fractions = M.fractions(quote.current, quote.maximum, quote.cost)
    if not fractions then return nil end
    local fillIndex, textIndex
    for index, child in ipairs(original.content) do
        local row = asLayout(child)
        if row and row.name ~= 'requiemChargeCostPreview'
            and row.type == ui.TYPE.Image and row.props
            and row.props.relativeSize and row.props.resource then
            fillIndex = fillIndex or index
        elseif row and row.props and type(row.props.text) == 'string' then
            textIndex = textIndex or index
        end
    end
    -- Unknown templates keep their original appearance. Never create a second
    -- bar, touch a condition bar, or introduce a new dependency resource.
    if not fillIndex or not textIndex or textIndex <= fillIndex then return nil end
    local color = previewColor()
    if fractions.width > 0 and not color then return nil end
    local bar, children = copy(original), {}
    for index, child in ipairs(original.content) do
        local row = asLayout(child)
        if row and row.name == 'requiemChargeCostPreview' then
            -- Another OpenMW script instance or a copied native layout has no
            -- entry in our weak cache, but its stable marker name is shared.
        elseif index == fillIndex then
            local fill = copy(row)
            fill.props = copy(row.props)
            fill.props.relativeSize = util.vector2(fractions.filled, row.props.relativeSize.y)
            children[#children + 1] = fill
            if fractions.width > 0 then
                children[#children + 1] = {
                    name = 'requiemChargeCostPreview', type = ui.TYPE.Image,
                    props = {
                        relativePosition = util.vector2(fractions.start, 0),
                        relativeSize = util.vector2(fractions.width, row.props.relativeSize.y),
                        resource = row.props.resource, color = color,
                    },
                }
            end
        elseif index == textIndex then
            local text = copy(row)
            text.props = copy(row.props)
            text.props.text = type(quote.text) == 'string' and quote.text
                or M.formatCharge(fractions.current) .. '/' .. M.formatCharge(fractions.maximum)
            children[#children + 1] = text
        else
            children[#children + 1] = child
        end
    end
    bar.content = ui.content(children)
    ownedBars[bar] = { item = item, original = original, quote = quote }
    return bar
end

local function chargeContent(node, item, quote)
    if not node.content then return false end
    local rows, changed = {}, false
    for _, child in ipairs(node.content) do
        local row = asLayout(child)
        local owned = row and ownedBars[row]
        local original = owned and owned.original or row
        local replacement
        if owned and owned.item == item and quote == nil then
            -- The general equipment finalizer can run after the exact owner.
            -- Keep that owner's quote instead of replacing it with a guess.
        elseif original and original.name == 'value' then
            if type(quote) == 'table' then replacement = decorate(original, item, quote) end
            if not replacement and owned then replacement = original end
        elseif row and chargeContent(row, item, quote) then
            changed = true
        end
        rows[#rows + 1] = replacement or child
        changed = changed or replacement ~= nil and replacement ~= child
    end
    if changed then node.content = ui.content(rows) end
    return changed
end

-- quote = {current, maximum, cost, text?}; nil preserves an existing exact quote for
-- this same item, false clears it. A changed item never inherits the old quote.
-- Channels may quote one second of upkeep; hybrid owners select the action.
-- This helper deliberately supplies no tooltip/label or gameplay interpretation.
function M.modify(item, layout, quote)
    local tooltip = layout and layout.content and layout.content.padding
        and layout.content.padding.content and layout.content.padding.content.tooltip
    if not tooltip or not tooltip.content then return layout end
    for _, child in ipairs(tooltip.content) do
        local row = asLayout(child)
        if row and row.name == 'charge' then chargeContent(row, item, quote) end
    end
    return layout
end

return M
