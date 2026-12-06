local Actor = require('openmw.types').Actor

-- This private scene has to survive simultaneous bites in the same update.
-- Leave Requiem's base stat owner alone; refill only when the reserve runs low.
return function(actor)
    local health = Actor.stats.dynamic.health(actor)
    local current = health.current
    if current <= 0 then return end
    local modifier = health.modifier
    if modifier < 10000 then
        modifier = 10000
        health.modifier = modifier
    end
    if current < 2500 then health.current = health.base + modifier end
end
