-- Attack Tempo and Combat Stamina must admit the same physical input.
local M = {}
function M.dodging(movement)
    return movement and movement.isDodging and movement.isDodging() or false
end

function M.blocked(actor, object, movement)
    if M.dodging(movement) then return true end
    if movement and movement.isWeaponTransferActive and movement.isWeaponTransferActive() then return true end
    -- Swimming and magical flight have their own weapon rules.
    if actor.isOnGround(object) and not object.controls.jump then return false end
    if actor.isSwimming(object) then return false end
    local levitate = actor.activeEffects(object):getEffect('levitate')
    return not levitate or (levitate.magnitude or 0) <= 0
end
return M
