---@omw-context player
-- Morrowind Requiem v0.96z80s borderless contextual HUD/menu presentation.
-- Inspired by the compact interaction language used by Interface Reimagined /
-- Sun's Dusk style mods, but built only from OpenMW/MWUI templates.

local async = require('openmw.async')
local core = require('openmw.core')
local I = require('openmw.interfaces')
local ui = require('openmw.ui')
local util = require('openmw.util')
local uiStyle = require('scripts.Requiem.ui_style')
local itemPicker = require('scripts.Requiem.item_picker_ui')

local M = {}

local function gameColor(gmst, fallback)
    local raw = core.getGMST(gmst)
    local rgb = {}
    for value in string.gmatch(tostring(raw or ''), '(%d+)') do
        rgb[#rgb + 1] = tonumber(value)
    end
    if #rgb == 3 then
        return util.color.rgb(rgb[1] / 255, rgb[2] / 255, rgb[3] / 255)
    end
    return fallback or util.color.rgb(0.82, 0.68, 0.38)
end

local MORROWIND_GOLD = gameColor('fontColor_color_normal')
local MORROWIND_LIGHT = gameColor('fontColor_color_normal_over', MORROWIND_GOLD)

local function textLayout(label, opts)
    opts = opts or {}
    return {
        type = ui.TYPE.Text,
        template = (opts.header == false) and I.MWUI.templates.textNormal or I.MWUI.templates.textHeader,
        props = {
            text = tostring(label or ''),
            textColor = opts.color,
            autoSize = opts.width == nil,
            size = opts.width and util.vector2(opts.width, opts.height or 24) or nil,
            textSize = opts.textSize or 16,
            textAlignH = opts.alignH or ui.ALIGNMENT.Start,
            textAlignV = ui.ALIGNMENT.Center,
            textShadow = opts.shadow ~= false,
            propagateEvents = opts.propagateEvents ~= false,
        },
    }
end

local function isFancyFKey(label)
    local value = tostring(label or 'F')
    return value == 'F' or value == 'f'
end

function M.keycap(label, size)
    size = size or 25
    if isFancyFKey(label) then
        return {
            type = ui.TYPE.Image,
            props = {
                size = util.vector2(size, size),
                resource = ui.texture { path='textures/Requiem/ui/interaction_f.png' },
                color = MORROWIND_LIGHT,
                alpha = 0.88,
                propagateEvents = true,
            },
        }
    end
    return {
        type = ui.TYPE.Container,
        template = I.MWUI.templates.box,
        props = {
            size = util.vector2(size, size),
            propagateEvents = true,
        },
        content = ui.content({
            textLayout(label or 'F', {
                width = size,
                height = size,
                textSize = 14,
                alignH = ui.ALIGNMENT.Center,
                propagateEvents = true,
            }),
        }),
    }
end

-- Small in-world contextual prompt.  No broad backdrop: only the keycap and
-- shadowed text, matching the lightweight style in the supplied reference.
function M.promptLayout(keyLabel, actionLabel, detailLabel)
    local lines = {}
    -- Lock information is gameplay-critical, so keep it above the interaction
    -- verb and render it as a brighter header instead of a small secondary line.
    if detailLabel and tostring(detailLabel) ~= '' then
        lines[#lines + 1] = textLayout(detailLabel, {
            textSize = 17,
            header = true,
            alignH = ui.ALIGNMENT.Center,
            propagateEvents = true,
        })
    end
    lines[#lines + 1] = {
        type = ui.TYPE.Flex,
        props = {
            horizontal = true,
            gap = 8,
            arrange = ui.ALIGNMENT.Center,
            propagateEvents = true,
        },
        content = ui.content({
            M.keycap(keyLabel or 'F', 28),
            textLayout(actionLabel, { textSize = 18, propagateEvents = true }),
        }),
    }
    return {
        layer = 'HUD',
        type = ui.TYPE.Flex,
        props = {
            relativePosition = util.vector2(0.5, 0.56),
            anchor = util.vector2(0.5, 0.5),
            horizontal = false,
            gap = 3,
            arrange = ui.ALIGNMENT.Center,
            propagateEvents = true,
        },
        content = ui.content(lines),
    }
end

local function choiceRow(choice, width)
    choice = type(choice) == 'table' and choice or { label=tostring(choice or '') }
    if choice.icon then
        return itemPicker.itemRow {
            width=width,
            height=tonumber(choice.height) or 50,
            icon=choice.icon,
            iconSize=tonumber(choice.iconSize) or 42,
            title=choice.title or choice.label,
            detail=choice.detail,
            rightText=choice.rightText,
            rightWidth=tonumber(choice.rightWidth) or 0,
            selected=choice.selected == true,
            item=choice.item,
            tooltipKey=choice.tooltipKey,
            tooltipSpec=choice.tooltipSpec,
            onClick=choice.onClick,
        }
    end
    return {
        type = ui.TYPE.Container,
        props = {
            size = util.vector2(width, tonumber(choice.height) or 27),
            propagateEvents = false,
        },
        events = {
            mouseClick = async:callback(function()
                if choice.onClick then choice.onClick() end
                return false
            end),
        },
        content = ui.content({
            textLayout(choice.label, {
                width = width,
                height = tonumber(choice.height) or 27,
                textSize = 16,
                alignH = ui.ALIGNMENT.Start,
                propagateEvents = true,
            }),
        }),
    }
end

-- Compact choice panel: one solid dark panel, no boxed button-per-row look.
function M.choicePanel(title, choices, opts)
    opts = opts or {}
    local width = tonumber(opts.width) or 300
    local sidePadding = 24
    local contentWidth = math.max(180, width - sidePadding * 2 - 4)
    local content = {
        textLayout(title, {
            width = contentWidth,
            height = 29,
            textSize = 15,
            header = false,
            alignH = ui.ALIGNMENT.Center,
            propagateEvents = true,
        }),
    }
    for _, choice in ipairs(choices or {}) do
        content[#content + 1] = choiceRow(choice, contentWidth)
    end
    return {
        layer = opts.layer or 'Windows',
        type = ui.TYPE.Container,
        template = uiStyle.flatPanelTemplate { alpha=uiStyle.flatPanelAlpha(), padding=2 },
        props = {
            relativePosition = opts.relativePosition or util.vector2(0.5, 0.52),
            anchor = util.vector2(0.5, 0.5),
            propagateEvents = false,
        },
        content = ui.content({
            {
                type = ui.TYPE.Container,
                template = uiStyle.flatPanelTemplate {
                    alpha=0.0,
                    padding={ left=sidePadding, right=sidePadding, top=12, bottom=12 },
                },
                content = ui.content({
                    {
                        type = ui.TYPE.Flex,
                        props = {
                            horizontal = false,
                            gap = 4,
                            arrange = ui.ALIGNMENT.Start,
                        },
                        content = ui.content(content),
                    },
                }),
            },
        }),
    }
end

return M
