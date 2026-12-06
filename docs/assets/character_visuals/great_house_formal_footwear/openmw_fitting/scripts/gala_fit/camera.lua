local camera = require('openmw.camera')
local core = require('openmw.core')
local input = require('openmw.input')
local util = require('openmw.util')
local ui = require('openmw.interfaces').UI
local views = {
    {42,19,48,6}, {106,7,48,5}, {24,59,46,5}, {48,8,105,24}, {69,9,65,11},
    {90,-74,44,5}, {80,4,110,-35}
}
local actor
local view = 1
local function frame()
    if not actor then return end
    local v = views[view]
    local az, pitch = math.rad(v[1]), math.rad(v[2])
    local axis = actor.rotation * util.vector3(math.sin(az), math.cos(az), 0)
    local dir = axis * math.cos(pitch) + util.vector3(0,0,math.sin(pitch))
    camera.setMode(camera.MODE.Static,true)
    camera.setStaticPosition(actor.position + util.vector3(0,0,v[4]) + dir*v[3])
    camera.setYaw(math.atan2(-dir.x,-dir.y))
    camera.setPitch(pitch)
    camera.setExtraPitch(0)
    camera.setExtraYaw(0)
    camera.setRoll(0)
    camera.showCrosshair(false)
end
return {
    eventHandlers={GalaActor=function(npc) actor=npc; if ui then ui.setHudVisibility(false) end end},
    engineHandlers={onFrame=frame,onKeyPress=function(e)
        if actor and e.code == input.KEY.N then
            view = view % #views + 1
            core.sendGlobalEvent('GalaPose',view)
        end
    end}
}
