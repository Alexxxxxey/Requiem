---@omw-context player
-- MyGUI can consume printable key events before the player scripts see them.
-- Use the menu's normal key handler and held set so either route acts once.
local input = require('openmw.input')

return function(names, held, onKeyPress, isOpen)
    for _, name in ipairs(names) do
        local code = input.KEY[name]
        if code and not held[code] and input.isKeyPressed(code) then
            onKeyPress{code=code, withCtrl=input.isCtrlPressed(), withAlt=input.isAltPressed(),
                withShift=input.isShiftPressed(), withSuper=input.isSuperPressed()}
            if not isOpen() then return end
        end
    end
end
