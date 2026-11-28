local camera = require('openmw.camera')
local input = require('openmw.input')
local util = require('openmw.util')

local actor
local presets = {
    {angle = 0, height = 125, radius = 45},
    {angle = 42, height = 125, radius = 45},
    {angle = 180, height = 120, radius = 48},
    {angle = 0, height = 71, radius = 205},
}
local index = 1
local angle = 0
local function selectView(n)
    index = n
    angle = presets[n].angle
end

return {
    eventHandlers = {BretonV4Portrait = function(subject)
        actor = subject
        selectView(1)
    end},
    engineHandlers = {
        onKeyPress = function(e)
            if not actor then return end
            for i = 1, #presets do
                if e.code == input.KEY['_' .. i] then selectView(i) return end
            end
            if e.code == input.KEY.V then selectView(index % #presets + 1)
            elseif e.code == input.KEY.LeftArrow then angle = angle - 15
            elseif e.code == input.KEY.RightArrow then angle = angle + 15 end
        end,
        onFrame = function()
            if not actor or not actor:isValid() then return end
            local p = presets[index]
            local a = math.rad(angle)
            local target = actor.position + util.vector3(0, 0, p.height)
            local offset = util.vector3(p.radius * math.sin(a), p.radius * math.cos(a), 2)
            camera.setMode(camera.MODE.Static, true)
            camera.showCrosshair(false)
            camera.setStaticPosition(target + offset)
            camera.setYaw(math.atan2(-offset.x, -offset.y))
            camera.setPitch(math.atan2(offset.z, p.radius))
            camera.setRoll(0)
            camera.setExtraYaw(0)
            camera.setExtraPitch(0)
        end,
    },
}
