-- One native weapon group supplies the input clock, the hit key and recovery.
-- Keep the engine-selected wind-up timestamps: OpenMW checks them before it
-- will enter Strike, even when the player has Always Use Best Attack enabled.
local M = {}

function M.new()
    local swimGroup

    local function apply(group, options, first, last, swimming)
        local direction, phase = first:match('^(%a+) (.+)$')
        if direction ~= 'slash' and direction ~= 'chop' and direction ~= 'thrust' then
            if group == swimGroup and (first == 'start' or first:find('equip', 1, true)) then
                swimGroup = nil
            end
            return first, last, false
        end
        if phase == 'start' and last == direction .. ' max attack' then
            swimGroup = swimming and group or nil
            if swimGroup and direction ~= 'thrust' then
                -- Hold the swimming grip while the invisible native wind-up advances.
                options.blendMask = 0
                options.blendmask = 0
            end
        elseif phase == 'max attack' and last == direction .. ' hit' then
            if swimming then swimGroup = group end
            if group == swimGroup then
                first, last = 'thrust max attack', 'thrust hit'
                -- On some rigs Thrust precedes Chop. Let the engine advance
                -- to Follow even if the completed hit has an earlier KF time.
                options.autoDisable = true
                options.autodisable = true
            end
        elseif group == swimGroup and phase:match('follow start$') then
            first, last = 'thrust medium follow start', 'thrust medium follow stop'
        end
        if group ~= swimGroup then return first, last, false end
        options.startKey, options.stopKey = first, last
        options.startkey, options.stopkey = first, last
        return first, last, true
    end
    return {
        apply = apply,
        reset = function() swimGroup = nil end,
    }
end

return M
