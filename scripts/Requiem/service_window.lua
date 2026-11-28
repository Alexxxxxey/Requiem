-- Shared shell for service menus whose rows and descriptions are sized by
-- the owner. A small UI layer can be smaller than even a one-row form.
local picker = require('scripts.Requiem.item_picker_ui')

local function new(key, getElement, isActive, rebuild)
    local placement, implementation, screen, w, h, scale
    local hints,inset
    local function setActions(actions)
        if not hints then hints=require('scripts.Requiem.loadout_action_hints').newMenu(isActive) end
        local viewport=require('scripts.Requiem.window_placement').viewport()
        inset=hints.update(viewport,actions)
        return inset
    end
    local function measure(defaultW, defaultH, minW, minH)
        if not placement then
            implementation = require('scripts.Requiem.window_placement')
            placement = implementation.new(key, getElement, isActive)
        end
        screen = implementation.viewport()
        w, h = placement.size(screen, defaultW, defaultH, minW, minH,nil,screen.y-(inset or 0))
        scale = math.min(1, w / minW, h / minH)
        return math.floor(w / scale + .5), math.floor(h / scale + .5)
    end
    local function build(content, options)
        options = options or {}
        options.fixed = true
        if scale < 1 then
            for _, node in ipairs(content) do implementation.fitSmallLayout(node, scale) end
            options.padding = {left=18*scale,right=18*scale,top=14*scale,bottom=14*scale}
            options.gap = (options.gap or 6) * scale
        end
        local root = picker.fixedWindow(content, w, h, options)
        return placement.attach(root, content[1], screen, {resize=rebuild,bottomInset=inset or 0})
    end
    local function onFrame()
        if hints then hints.onFrame() end
        if not getElement() or not screen then return end
        local current = implementation.viewport()
        if current.x ~= screen.x or current.y ~= screen.y then rebuild() end
    end
    local function finish()
        if placement then placement.finish() end
        if hints then hints.destroy() end
    end
    return {measure=measure, build=build, onFrame=onFrame, finish=finish,setActions=setActions,
        onKeyPress=function(event)return hints and hints.onKeyPress(event) or false end}
end

return {new=new}
