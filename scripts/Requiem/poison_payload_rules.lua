-- Shared current-version poison payload composition, without engine/config reads.
local M = {}
M.paralysisMarkerId = 'requiem_poison_paralysis'

function M.withParalysisWitness(effects)
    local result, durations = {}, {}
    for _, effect in ipairs(effects or {}) do
        local copy = {}
        for key, value in pairs(effect) do copy[key] = value end
        result[#result + 1] = copy
        if effect.id == M.paralysisMarkerId then
            local duration = tonumber(effect.duration) or 0
            if duration > 0 then durations[duration] = effect.range or 'self' end
        end
    end
    for duration, range in pairs(durations) do
        local present = false
        for _, effect in ipairs(result) do
            if effect.id == 'poison' and effect.duration == duration
                and effect.magnitudeMin == 0 and effect.magnitudeMax == 0 then present = true; break end
        end
        if not present then
            -- Native Cure Poison removes this zero-damage effect from the same
            -- active source. The receiver can then retire its inert marker,
            -- including cures from foreign spells/scrolls/potions.
            result[#result + 1] = {id='poison',range=range,duration=duration,
                magnitudeMin=0,magnitudeMax=0}
        end
    end
    return result
end

return M
