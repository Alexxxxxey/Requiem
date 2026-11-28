-- Swimming and magical flight have their own weapon rules.
local M = {}
function M.inJump(actor, object)
    if actor.isOnGround(object) and not object.controls.jump then return false end
    if actor.isSwimming(object) then return false end
    local levitate = actor.activeEffects(object):getEffect('levitate')
    return not levitate or (levitate.magnitude or 0) <= 0
end
return M
