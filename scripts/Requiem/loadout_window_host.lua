---@omw-context player
-- Personal inventory and magic share a blank Interface lease. Native Inventory
-- remains available in other modes where the engine pairs it with a second pane.
local I = require('openmw.interfaces')
local input = require('openmw.input')
local self = require('openmw.self')
local types = require('openmw.types')
local common = require('scripts.Requiem.guard_common')
local picker = require('scripts.Requiem.item_picker_ui')
local pollKeys = require('scripts.Requiem.poll_menu_keys')
local M = {}

function M.new(permission, view, preview)
    local key = 'RequiemLoadout.' .. permission
    local owns, opening = false, false
    local held = {}
    local menuKeys = {'W','A','S','D','E','H','Backspace'}
    if permission=='Inventory' then
        menuKeys[#menuKeys+1]='R'
        menuKeys[#menuKeys+1]='C'
    end
    local polledCodes = {}
    for _, name in ipairs(menuKeys) do
        local code=input.KEY[name]
        if code then polledCodes[code]=true end
    end
    local host = {}
    local bindings = require('openmw.storage').playerSection('OMWInputBindings')
    local favoriteDown = false
    local function favoriteBinding()
        return bindings:get(common.markFavoriteBindingSettingKey)
    end
    function view.isFavoriteClick()
        local binding=favoriteBinding()
        return binding and binding.device=='mouse' and binding.button==1
    end
    local function favoritePressed()
        local binding = favoriteBinding()
        if not binding or not binding.button then return false end
        if binding.device == 'keyboard' then
            if permission=='Inventory' and binding.button==input.KEY.C then return false end
            return input.isKeyPressed(binding.button)
        end
        -- A left click belongs to its row. Polling it here would mark a second
        -- time on release, or mark an item while dragging the title or a tab.
        if binding.device == 'mouse' then return binding.button~=1 and input.isMouseButtonPressed(binding.button) end
        if binding.device == 'controller' then return input.isControllerButtonPressed(binding.button) end
        return false
    end
    local function nativeVisible()
        for _, name in ipairs({'Inventory', 'Magic', 'Map', 'Stats'}) do
            if I.UI.isWindowVisible(I.UI.WINDOW[name]) then return true end
        end
        return false
    end
    local function focused()
        return owns and I.UI.getMode() == 'Interface' and not nativeVisible()
            and picker.keyboardAllowed(key)
    end
    if preview then view.previewEvents=preview.panelEvents end
    view.setActiveCheck(focused)
    host.isOpen = view.isOpen

    function host.close()
        if not owns then return end
        local mode = I.UI.getMode()
        local remove = mode ~= 'Interface' or focused()
        owns = false
        held = {}
        view.hide()
        if preview then preview.close() end
        picker.unregisterKeyboardMenu(key)
        if remove then I.UI.removeMode('Interface') end
    end
    host.reset = host.close
    function host.open()
        if owns then return focused() end
        if I.UI.getMode() ~= nil or types.Actor.isDead(self)
            or not I.UI.getWindowsForMode('Interface')[I.UI.WINDOW[permission]]
            or not types.Player.getControlSwitch(self, types.Player.CONTROL_SWITCH.Controls) then return false end
        I.UI.addMode('Interface', {windows={}})
        owns = true
        opening = true
        favoriteDown = favoritePressed()
        -- The picker may open this pane in the very same Enter/WASD input
        -- batch. Its confirmation must never use the first inventory item.
        for _, name in ipairs({'E','R','H','Backspace','Enter','NP_Enter','Escape','UpArrow','DownArrow','LeftArrow','RightArrow','W','A','S','D','C'}) do
            local code=input.KEY[name]
            if code and input.isKeyPressed(code) then held[code]=true end
        end
        local ok, err = pcall(function()
            view.show()
            if preview then preview.update(view) end
            picker.registerKeyboardMenu(key, view.isOpen, 'Interface')
        end)
        if not ok then
            owns = false
            if preview then preview.close() end
            view.hide()
            picker.unregisterKeyboardMenu(key)
            I.UI.removeMode('Interface')
            print('[Requiem:' .. permission .. '] ' .. tostring(err))
            return false
        end
        return true
    end
    function host.onFrame(dt)
        if not owns then return end
        if not focused() then host.close(); return end
        -- MyGUI can consume a press before onKeyPress. Poll the assigned
        -- physical button too, sharing one edge with the direct event path.
        local down = favoritePressed()
        if down and not favoriteDown and not opening then view.onFavoriteShortcut() end
        favoriteDown = down
        pollKeys(menuKeys, held, host.onKeyPress, view.isOpen)
        opening = false
        for code in pairs(held) do if not input.isKeyPressed(code) then held[code]=nil end end
        view.onFrame(dt)
        if preview then preview.update(view) end
    end
    function host.onKeyPress(event)
        if not event or not event.code or held[event.code] or not focused() then return end
        -- Other keys (arrows, Page Up/Down) keep their native key repeat.
        if opening or polledCodes[event.code] then held[event.code]=true end
        if opening then return end
        local binding = favoriteBinding()
        if permission=='Inventory' and event.code==input.KEY.C then
            view.onKeyPress(event)
        elseif binding and binding.device == 'keyboard' and binding.button == event.code then
            if not favoriteDown then
                favoriteDown = true
                view.onFavoriteShortcut()
            end
        else
            view.onKeyPress(event)
        end
    end
    function host.onKeyRelease(event)
        if not owns or not event then return end
        held[event.code] = nil
        local binding = favoriteBinding()
        if binding and binding.device == 'keyboard' and binding.button == event.code then favoriteDown = false end
    end
    function host.onMouseWheel(delta) if focused() then view.onMouseWheel(delta) end end
    return host
end
return M
