-- OpenMW searches text markers across the actor's animation sources. Melee
-- tempo, contact and the visual cut use the installed bank for their actor.
return function(animation, camera, npc, actor)
    local times = {}
    local view, race, male, model, werewolf
    local function clear()
        times = {}
        view = nil
    end
    local function read(group, key)
        if not group or not key or key == '' then return nil end
        if not animation.hasAnimation(actor) then
            if view ~= nil then clear() end
            return nil
        end
        local record = npc.record(actor)
        if not record then clear(); return nil end
        local firstPerson = camera ~= nil and camera.getMode() == camera.MODE.FirstPerson
        local transformed = npc.isWerewolf(actor)
        if view ~= firstPerson or race ~= record.race or male ~= record.isMale
            or model ~= record.model or werewolf ~= transformed then
            times = {}
            view, race, male, model, werewolf = firstPerson, record.race, record.isMale, record.model, transformed
        end
        local name = group .. ': ' .. key
        local value = times[name]
        if value == nil then
            local ok, time = pcall(animation.getTextKeyTime, actor, name)
            if not ok or type(time) ~= 'number' or not (time >= 0) then return nil end
            times[name] = time
            value = time
        end
        return value
    end
    return read, clear
end
