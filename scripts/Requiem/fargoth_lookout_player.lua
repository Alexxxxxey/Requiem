local core = require('openmw.core')
local self = require('openmw.self')
local nearby = require('openmw.nearby')
local camera = require('openmw.camera')
local ui = require('openmw.ui')
local util = require('openmw.util')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local cfg = require('scripts.Requiem.balance_config').fargothLookout
local fargoth = core.getFormId('Morrowind.esm', 0x01f7c4)
-- The authored standing point beside the stump in the original lookout route.
local depositPoint = util.vector3(-12592.300, -71155.977, -43.445)
local poll = 0

local function onWatch()
    if not self.cell or not self.cell.isExterior then return false end
    local stage = types.Player.quests(self)['ms_lookout'].stage
    return stage == 20 or stage == 21
end

local function clearRay(origin, target, actor)
    local hit = nearby.castRay(origin, target, {ignore=self.object})
    return not hit.hit or hit.hitObject == actor
end

local function sample(dt)
    poll = poll + dt
    if poll < cfg.observationInterval then return end
    poll = 0
    if I.UI.getMode() or core.isWorldPaused() or not onWatch() then return end
    local actor = nearby.getObjectByFormId(fargoth)
    if not actor or not actor:isValid() or not actor.enabled or not actor.cell
        or not self.cell:isInSameSpace(actor) or types.Actor.isDead(actor)
        or (actor.position-depositPoint):length() > cfg.depositDistance then return end
    local point = actor:getBoundingBox().center
    local view = camera.getViewTransform()
    local screen = view * point
    local size = ui.screenSize()
    local halfHeight = -screen.z * math.tan(camera.getFieldOfView() / 2)
    if halfHeight <= 0 or size.y <= 0 or math.abs(screen.y) > halfHeight
        or math.abs(screen.x) > halfHeight * size.x / size.y then return end
    local body = self:getBoundingBox()
    local eye = body.center + util.vector3(0, 0, body.halfSize.z * 0.8)
    local origin = view:inverse() * util.vector3(0, 0, 0)
    if (point-origin):length() <= camera.getViewDistance()
        and clearRay(origin, point, actor) and clearRay(eye, point, actor) then
        core.sendGlobalEvent('RequiemLookoutWitness', {actor=actor, player=self.object})
    end
end

local function uiChanged(data)
    if (data.oldMode == I.UI.MODE.Rest or data.newMode == I.UI.MODE.Rest)
        and onWatch() and self.cell.name:lower() == 'seyda neen' then
        core.sendGlobalEvent('RequiemLookoutWait', {player=self.object,
            waiting=data.newMode == I.UI.MODE.Rest and data.arg == nil})
    end
end

return {engineHandlers={onFrame=sample}, eventHandlers={UiModeChanged=uiChanged}}
