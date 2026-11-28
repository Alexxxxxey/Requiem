-- Native text sizing for the perk window. MyGUI owns glyph measurement and
-- wrapping; a character-count estimate must never determine reachable text.
local ui = require('openmw.ui')
local util = require('openmw.util')
local M = {}

local function plain(value)
    return tostring(value or ''):gsub('\r\n', '\n'):gsub('\r', '\n')
end

local function colorHex(color)
    if type(color) == 'string' then
        local value = color:gsub('^#', '')
        if value:match('^%x%x%x%x%x%x$') then return value end
    elseif color ~= nil then
        -- r/g/b are public util.Color fields. Read them rather than assuming
        -- a particular font, theme or representation for the native color.
        local function channel(value)
            return math.floor(math.max(0, math.min(1, tonumber(value) or 0)) * 255 + .5)
        end
        if color.r ~= nil and color.g ~= nil and color.b ~= nil then
            return string.format('%02X%02X%02X', channel(color.r), channel(color.g), channel(color.b))
        end
    end
end

-- MyGUI parses #RRGGBB tags. Escape authored hashes before adding our own
-- section colors so literal strings and localized text remain literal.
local function escape(value)
    return (plain(value):gsub('#', '##'))
end

function M.caption(sections, defaultColor)
    local result = {}
    local base = colorHex(defaultColor) or 'E0E8F7'
    for index, section in ipairs(sections or {}) do
        result[#result + 1] = '#' .. (colorHex(section.color) or base) .. escape(section.text)
        if index < #sections then result[#result + 1] = section.after == nil and '\n\n' or plain(section.after) end
    end
    return table.concat(result)
end

local function props(options)
    local width, height = tonumber(options.width), tonumber(options.height)
    assert(width and width > 0 and height and height > 0, 'Perk text requires positive pixel bounds')
    return {
        position = util.vector2(options.x or 0, options.y or 0),
        size = util.vector2(width, height),
        textSize = options.textSize or 16,
        textColor = options.color,
        autoSize = false,
        multiline = true,
        wordWrap = true,
        textAlignH = options.center and ui.ALIGNMENT.Center or ui.ALIGNMENT.Start,
        textAlignV = ui.ALIGNMENT.Start,
        propagateEvents = true,
    }
end

-- Use for captions with intentionally fixed visible bounds. Unlike default
-- TYPE.Text this respects both the given width and authored line breaks.
function M.paragraph(options)
    options = options or {}
    local values = props(options)
    values.text = escape(options.text)
    values.textShadow = options.shadow ~= false
    return {type = ui.TYPE.Text, name = options.name, props = values}
end

-- One fixed, read-only native viewport owns wrapping AND wheel scrolling using
-- the actual installed font's measured bounds. All sections therefore remain
-- reachable without guessing a content height. Keep this as a child ui.Element
-- across parent animation updates: Element:update skips child Elements, so a
-- halo pulse cannot reset its internal scroll position. Recreate on selection
-- or viewport change and destroy with the owning window.
function M.document(sections, options)
    options = options or {}
    local values = props(options)
    values.readOnly = true
    values.text = M.caption(sections, options.color)
    return {type = ui.TYPE.TextEdit, name = options.name, props = values}
end

return M
