---@omw-context player
-- Read-only companion to the engine's Training window. The existing leveling
-- owner supplies its allowance; this module never opens a mode or trains a skill.
local core = require('openmw.core')
local I = require('openmw.interfaces')
local ui = require('openmw.ui')
local util = require('openmw.util')
local uiStyle = require('scripts.Requiem.ui_style')

local L = core.l10n('Requiem')
local M = {}
local element, lastText, lastWidth, lastAlpha
local LAYER = 'Notification' -- Native non-picking layer: the panel cannot steal clicks/focus.

local function viewport()
    local index = ui.layers and ui.layers.indexOf and ui.layers.indexOf(LAYER)
    local layer = index and ui.layers[index]
    local size = layer and layer.size
    if size and size.x > 0 and size.y > 0 then return size end
    return ui.screenSize()
end

function M.hide()
    if element then element:destroy() end
    element, lastText, lastWidth, lastAlpha = nil, nil, nil, nil
end

local function caption(status)
    if type(status) ~= 'table' then return nil end
    local limit, remaining = tonumber(status.limit), tonumber(status.remaining)
    if not limit or not remaining or limit < 0 or remaining < 0
        or limit ~= limit or remaining ~= remaining
        or limit == math.huge or remaining == math.huge then return nil end
    return L('TrainingLessonsRemaining', {
        remaining = tostring(math.floor(math.min(limit, remaining))),
        limit = tostring(math.floor(limit)),
    })
end

local function layout(text, width, alpha)
    return {
        name = 'requiemTrainingStatus',
        layer = LAYER,
        type = ui.TYPE.Container,
        template = uiStyle.flatPanelTemplate { alpha = alpha, padding = 0 },
        props = {
            relativePosition = util.vector2(0.5, 0),
            position = util.vector2(0, 24),
            anchor = util.vector2(0.5, 0),
            size = util.vector2(width, 48),
            autoSize = false,
            propagateEvents = true,
        },
        content = ui.content({{
            name = 'requiemTrainingRemaining',
            type = ui.TYPE.Text,
            template = I.MWUI.templates.textNormal,
            props = {
                text = text,
                position = util.vector2(12, 8),
                size = util.vector2(math.max(1, width - 24), 32),
                autoSize = false,
                multiline = true,
                wordWrap = true,
                textSize = 16,
                textAlignH = ui.ALIGNMENT.Center,
                textAlignV = ui.ALIGNMENT.Center,
                textShadow = true,
                alpha = 1,
                propagateEvents = true,
            },
        }}),
    }
end

function M.update(status)
    if not I.UI or not I.UI.getMode or I.UI.getMode() ~= 'Training' then
        M.hide()
        return false
    end
    local text = caption(status)
    if not text then M.hide(); return false end
    local width = math.max(1, math.min(400, viewport().x - 32))
    local alpha = uiStyle.flatPanelAlpha()
    if element and text == lastText and width == lastWidth and alpha == lastAlpha then return true end
    local nextLayout = layout(text, width, alpha)
    if element then
        element.layout = nextLayout
        element:update()
    else
        element = ui.create(nextLayout)
    end
    lastText, lastWidth, lastAlpha = text, width, alpha
    return true
end

M.show = M.update
return M
