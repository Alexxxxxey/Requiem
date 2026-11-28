---@omw-context player
-- Shared Requiem UI style switch.
-- The setting is global for all custom Requiem windows that opt into this helper.
-- "Reimagined" intentionally uses only OpenMW/Requiem resources; it does not
-- depend on or redistribute Interface Reimagined assets.

local I = require('openmw.interfaces')
local storage = require('openmw.storage')
local ui = require('openmw.ui')
local util = require('openmw.util')
local common = require('scripts.Requiem.guard_common')
local balance = require('scripts.Requiem.balance_config')

local section = storage.playerSection(common.uiSettingsGroupKey)

local M = {}

function M.mode()
    if not section then return common.uiStyleStandardValue end
    local value = section:get(common.uiStyleSettingKey)
    if value == common.uiStyleReimaginedValue then
        return common.uiStyleReimaginedValue
    end
    return common.uiStyleStandardValue
end

function M.isReimagined()
    return M.mode() == common.uiStyleReimaginedValue
end

-- Heavy MWUI frames create the layered/double-border look of the standard UI.
-- Reimagined mode keeps a thin frame but now uses the SOLID variant.  The old
-- plain box inherited a very transparent background from Interface Reimagined,
-- which made Requiem windows disappear into the 3D scene.  boxSolid keeps the
-- cleaner single-border look while giving panels a dense, readable backdrop.
function M.frameTemplate(thick)
    if M.isReimagined() then
        return I.MWUI.templates.boxSolid
    end
    return thick and I.MWUI.templates.boxSolidThick or I.MWUI.templates.box
end

-- List rows in Reimagined mode are intentionally borderless until selected.
-- Standard mode keeps the ordinary thin MWUI row box.
function M.rowTemplate()
    if M.isReimagined() then return nil end
    return I.MWUI.templates.box
end

function M.flatPanelAlpha()
    local cfg = (balance or {}).uiPresentation or {}
    return tonumber(cfg.flatPanelAlpha) or 0.60
end

-- Borderless panel used by the compact Sun's Dusk-inspired Requiem UI.
-- It intentionally avoids every MWUI box template: just a tinted image plus
-- an external content slot.  This prevents theme-dependent double/thick frames.
function M.flatPanelTemplate(opts)
    opts = opts or {}
    local p = opts.padding or 0
    if type(p) == 'number' then
        p = { left=p, right=p, top=p, bottom=p }
    else
        p = {
            left=tonumber(p.left) or 0,
            right=tonumber(p.right) or 0,
            top=tonumber(p.top) or 0,
            bottom=tonumber(p.bottom) or 0,
        }
    end
    return {
        -- Container wraps its children. Lists with a fixed viewport need
        -- their background to cover that viewport even when only one row fits.
        type = opts.fixed and ui.TYPE.Widget or ui.TYPE.Container,
        content = ui.content({
            {
                type = ui.TYPE.Image,
                props = {
                    relativeSize = util.vector2(1, 1),
                    resource = ui.texture { path='white' },
                    color = opts.color or util.color.hex('000000'),
                    alpha = opts.alpha == nil and M.flatPanelAlpha() or opts.alpha,
                    size = opts.fixed and util.vector2(0, 0) or util.vector2(p.left + p.right, p.top + p.bottom),
                    propagateEvents = true,
                },
            },
            {
                external = { slot=true },
                props = {
                    position = util.vector2(p.left, p.top),
                    relativeSize = util.vector2(1, 1),
                    size = opts.fixed and util.vector2(-p.left - p.right, -p.top - p.bottom) or nil,
                    propagateEvents = true,
                },
            },
        }),
    }
end

function M.effectBorderAlpha()
    return M.isReimagined() and 0.42 or 0.78
end

return M
