---@omw-context player
-- Existing normal resolver plus explicit empowered spatial mode.
-- Input, preparation and payment remain owned by the common casting controller.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local camera = require('openmw.camera')
local nearby = require('openmw.nearby')
local self = require('openmw.self')
local types = require('openmw.types')
local util = require('openmw.util')

local balance = require('scripts.Requiem.balance_config')
local cfg = balance.aimedTeleport or {}
local Actor = types.Actor
local TAG = '[Requiem:AimedTeleport]'

local safety=require('scripts.Requiem.teleport_safety')
local spatialRules=require('scripts.Requiem.spatial_teleport_rules')
local phase=require('scripts.Requiem.teleport_phase')
local function number(v,f)return tonumber(v) or f end

local function navOptions()
    local options = {}
    if nearby.NAVIGATOR_FLAGS and nearby.NAVIGATOR_FLAGS.Walk and cfg.walkOnly ~= false then
        options.includeFlags = nearby.NAVIGATOR_FLAGS.Walk
    end

    local okBounds, bounds = pcall(Actor.getPathfindingAgentBounds, self)
    if okBounds and bounds then options.agentBounds = bounds end

    options.searchAreaHalfExtents = util.vector3(
        math.max(10.0, number(cfg.navSearchHorizontal, 180.0)),
        math.max(10.0, number(cfg.navSearchHorizontal, 180.0)),
        math.max(10.0, number(cfg.navSearchVertical, 240.0))
    )
    return options
end

local function cameraRay()
    local okFrom, from = pcall(camera.getPosition)
    if not okFrom or not from then return nil, nil end

    local okDir, direction = pcall(function()
        return camera.viewportToWorldVector(util.vector2(0.5, 0.5)):normalize()
    end)
    if not okDir or not direction then return nil, nil end

    return from, direction
end

local function resolveDestination(empowered,aim)
    local from,direction=aim and aim.from,aim and aim.direction
    if empowered and direction then
        local point,reason,blocked,details=phase.resolve(self,direction)
        if point then return point,reason,details end
        if blocked then return nil,reason end
        if cfg.debugLogging and requiemDebugEnabled() then print(TAG..' PHASE REJECT | reason='..tostring(reason)) end
    end
    if not from then return nil, 'camera-unavailable', nil, nil end

    local maxDistance = spatialRules.aimedRange()
    local rayEnd = from + direction * maxDistance

    local okRay, hit = pcall(nearby.castRenderingRay, from, rayEnd, { ignore = self.object })
    if not okRay or not hit or hit.hit ~= true or not hit.hitPos then
        return nil, 'no-visible-surface', nil, nil
    end

    local hitPos = hit.hitPos
    local hitDistance = (hitPos - from):length()
    local minDistance = math.max(0.0, number(cfg.minDistance, 140.0))
    if hitDistance < minDistance then
        return nil, 'too-close', hitPos, nil
    end

    -- Move the navmesh search center toward the player, never through the
    -- surface that the player actually sees.
    local backoff = math.max(0.0, number(cfg.surfaceBackoff, 70.0))
    local desired = hitPos - direction * math.min(backoff, math.max(0.0, hitDistance - minDistance))

    local okNav, navPos = pcall(nearby.findNearestNavMeshPosition, desired, navOptions())
    if not okNav or not navPos then
        return nil, 'no-walk-navmesh', hitPos, desired
    end

    local snapDistance = (navPos - desired):length()
    local maxSnap = math.max(1.0, number(cfg.maxNavSnapDistance, 240.0))
    if snapDistance > maxSnap then
        return nil, 'navmesh-too-far', hitPos, desired
    end

    local playerDistance = (navPos - self.position):length()
    if playerDistance < minDistance then
        return nil, 'landing-too-close', hitPos, desired
    end
    if playerDistance > maxDistance then
        return nil, 'landing-too-far', hitPos, desired
    end

    -- Reject a nav point that lies materially farther along the viewing ray
    -- than the surface we hit. This guards against snapping to the far side of
    -- thin walls when navmesh exists on both sides.
    local candidateAlong = (navPos - from):dot(direction)
    if candidateAlong > hitDistance + 35.0 then
        return nil, 'behind-hit-surface', hitPos, desired
    end

    local safe,reason,details=safety.directed(self,navPos,{requirePath=false})
    if safe and (safe-self.position):length()>maxDistance then return nil,'landing-too-far' end
    return safe,reason,details
end

return require('scripts.Requiem.teleport_local_cast')(cfg,'RequiemAimedTeleport','RequiemAimedTeleportRequest',resolveDestination,function()
    local from,direction=cameraRay();return {from=from,direction=direction}
end)
