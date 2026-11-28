-- Shared player furniture movement gestures. Physical WASD works even while
-- furniture disables native movement; rebound movement actions work as well.
local input=require('openmw.input')
local M={}
function M.isMovementKey(event)
    local key=input.KEY
    return event.code==key.W or event.code==key.A or event.code==key.S or event.code==key.D
end
function M.isMovementAction(action)
    local a=input.ACTION
    return action==a.MoveForward or action==a.MoveBackward or action==a.MoveLeft or action==a.MoveRight
end
return M
