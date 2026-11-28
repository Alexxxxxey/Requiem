---@omw-context player
-- Morrowind Requiem v0.96z81fq
-- Shared screen-space actor detection markers (Life/Undead/Daedra/Constructs/Presence).
--
-- Detect Life intentionally performs NO line-of-sight test. Living actors inside
-- the effect radius receive a small fixed-size HUD point just above their head,
-- including through walls. The marker follows camera projection directly every
-- frame: no positional smoothing, no actor-size scaling, no animated AABB tracking.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local camera = require('openmw.camera')
local core = require('openmw.core')
local nearby = require('openmw.nearby')
local self = require('openmw.self')
local types = require('openmw.types')
local ui = require('openmw.ui')
local util = require('openmw.util')

local balance = require('scripts.Requiem.balance_config')

local Actor = types.Actor
local Creature = types.Creature
local NPC = types.NPC
local cfg = balance.detectLife or {}
local TAG = '[Requiem:DetectLife]'
local LAYER = 'RequiemDetectLife'

local effectId = tostring(cfg.effectId or 'requiem_detect_life')
local channelEffectId = tostring(cfg.channelEffectId or 'requiem_detect_life_channel')
local unitsPerFoot = math.max(0.001, tonumber(cfg.unitsPerFoot) or 22.1)
local scanInterval = math.max(0.02, tonumber(cfg.scanIntervalSeconds) or 0.12)
local maxMarkers = math.max(1, math.floor(tonumber(cfg.maxMarkers) or 32))
local pointTexture = ui.texture({ path = 'textures/Requiem/detect_life_point.png' })

local scanElapsed = 999.0
local targets = {}
local markers = {}
local lastMagnitude = -1.0
local lastDebugMagnitude = -1.0
local lastDebugTargetCount = -1
local layerReadyLogged = false
local visibleLogged = {}
local projectionModeLogged = false
local headOffsets = {}
local projectionCalibration = nil

local function number(value, fallback)
    value = tonumber(value)
    if value == nil then return fallback or 0.0 end
    return value
end

local function clamp(value, lo, hi)
    return math.max(lo, math.min(hi, value))
end

local function ensureLayer()
    local ok, index = pcall(function() return ui.layers.indexOf(LAYER) end)
    if ok and index then
        if cfg.debugLogging == true and not layerReadyLogged then
            layerReadyLogged = true
            if requiemDebugEnabled() then print(string.format('%s HUD LAYER READY | layer=%s | index=%s', TAG, LAYER, tostring(index))) end
        end
        return true
    end
    local inserted, err = pcall(function()
        ui.layers.insertAfter('HUD', LAYER, { interactive = false })
    end)
    if not inserted then
        if cfg.debugLogging == true then
            if requiemDebugEnabled() then print(string.format('%s HUD LAYER ERROR | %s', TAG, tostring(err))) end
        end
        return false
    end
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format('%s HUD LAYER REQUESTED | layer=%s', TAG, LAYER)) end
    end
    return false
end

local function destroyMarker(id)
    local marker = markers[id]
    if marker then
        pcall(function() marker:destroy() end)
        markers[id] = nil
    end
    headOffsets[id] = nil
end

local function clearMarkers()
    for id in pairs(markers) do destroyMarker(id) end
end

local function effectMagnitudeFeet(id)
    local okEffects, effects = pcall(Actor.activeEffects, self)
    if not okEffects or not effects then return 0.0 end
    local okEffect, effect = pcall(function() return effects:getEffect(id) end)
    if not okEffect or not effect then return 0.0 end
    return math.max(0.0, number(effect.magnitude, 0.0))
end

local actorClassifier=require('scripts.Requiem.detection_actor')
local categoryRanges={}
local function currentMagnitudeFeet()
    local defs=balance.detection.spells
    local universal=math.max(effectMagnitudeFeet(defs.presence.effectId),effectMagnitudeFeet(defs.presence.channelEffectId))
    categoryRanges.living=math.max(universal,effectMagnitudeFeet(effectId),effectMagnitudeFeet(channelEffectId))
    local maximum=categoryRanges.living
    for _,category in ipairs({'undead','daedra','construct'})do
        local d=defs[category]
        categoryRanges[category]=math.max(universal,effectMagnitudeFeet(d.effectId),effectMagnitudeFeet(d.channelEffectId))
        maximum=math.max(maximum,categoryRanges[category])
    end
    return maximum
end
local function actorValid(actor)
    if not actor then return false end
    local ok,valid=pcall(function()return actor:isValid()end)
    return ok and valid==true
end

-- Sample the actor's top once, then keep that local Z offset stable. The point
-- therefore does not bob because arms/legs changed the animated world AABB.
local function stableHeadOffset(actor, kind)
    local cached = headOffsets[actor.id]
    if cached then return cached end

    local topOffset = kind == 'humanoid' and 150.0 or 96.0
    local ok, box = pcall(function() return actor:getBoundingBox() end)
    if ok and box then
        local halfZ = math.max(1.0, number(box.halfSize and box.halfSize.z, 64.0))
        local topZ = number(box.center and box.center.z, actor.position.z + halfZ) + halfZ
        topOffset = topZ - actor.position.z
    end

    if kind == 'humanoid' then
        topOffset = clamp(topOffset, 115.0, 210.0)
    else
        topOffset = clamp(topOffset, 35.0, 300.0)
    end

    -- Small world-space clearance keeps the dot visually above the head/top.
    topOffset = topOffset + math.max(0.0, number(cfg.headClearanceWorld, 10.0))
    headOffsets[actor.id] = topOffset
    return topOffset
end

local function markerWorldPosition(actor, kind)
    return actor.position + util.vector3(0, 0, stableHeadOffset(actor, kind))
end

local function scanTargets(magnitudeFeet)
    targets = {}
    local rangeUnits = math.max(0.0, magnitudeFeet) * unitsPerFoot
    if rangeUnits <= 0.0 then return end

    local found = {}
    for _, actor in ipairs(nearby.actors) do
        local category,kind
        if actor.id~=self.id then category,kind=actorClassifier.classify(actor) end
        if category and categoryRanges[category]>0 then
            local okDistance, distance = pcall(function() return (actor.position - self.position):length() end)
            if okDistance and distance <= categoryRanges[category]*unitsPerFoot then
                found[#found + 1] = { actor = actor, kind = kind, distance = distance, category=category }
            end
        end
    end
    table.sort(found, function(a, b) return a.distance < b.distance end)
    local limit = math.min(#found, maxMarkers)
    for i = 1, limit do targets[i] = found[i] end

    local keep = {}
    for _, target in ipairs(targets) do keep[target.actor.id] = true end
    for id in pairs(markers) do
        if not keep[id] then destroyMarker(id) end
    end

    if cfg.debugLogging == true and (#targets ~= lastDebugTargetCount or math.abs(magnitudeFeet - lastDebugMagnitude) > 0.001) then
        lastDebugTargetCount = #targets
        lastDebugMagnitude = magnitudeFeet
        if requiemDebugEnabled() then print(string.format('%s SCAN | magnitude=%.1fft | range=%.0f | nearby=%d | livingTargets=%d',
            TAG, magnitudeFeet, rangeUnits, #nearby.actors, #targets)) end
    end
end

local function getOrCreateMarker(id, kind)
    local marker = markers[id]
    if marker and marker.layout then return marker end
    if not ensureLayer() then return nil end
    marker = ui.create({
        layer = LAYER,
        type = ui.TYPE.Image,
        props = {
            resource = pointTexture,
            color = util.color.rgb(unpack(balance.detection.actorColors.living)),
            alpha = 0.0,
            visible = false,
            anchor = util.vector2(0.5, 0.5),
            position = util.vector2(0, 0),
            size = util.vector2(16, 16),
        },
    }, { noWarnUnused = true })
    markers[id] = marker
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format('%s MARKER CREATED | actor=%s | kind=%s | mode=head-point', TAG, tostring(id), tostring(kind))) end
    end
    return marker
end

local function hideMarker(marker)
    if not marker or not marker.layout then return end
    if marker.layout.props.visible ~= false then
        marker.layout.props.visible = false
        marker:update()
    end
end

local function getProjectionCalibration()
    if projectionCalibration then return projectionCalibration end

    local cameraPos = camera.getPosition()
    local centerDir = camera.viewportToWorldVector(util.vector2(0.5, 0.5)):normalize()
    local probe = camera.worldToViewportVector(cameraPos + centerDir * 1024.0)
    if not probe then return nil, 'no-probe' end

    local mode = 'normalized'
    local fullX, fullY = 1.0, 1.0
    if math.abs(probe.x - 0.5) > 0.20 or math.abs(probe.y - 0.5) > 0.20 then
        fullX = math.abs(probe.x) * 2.0
        fullY = math.abs(probe.y) * 2.0
        if fullX < 1e-6 or fullY < 1e-6 then return nil, 'bad-probe' end
        mode = string.format('calibrated(center=%.3f,%.3f full=%.1f,%.1f)', probe.x, probe.y, fullX, fullY)
    end

    projectionCalibration = { fullX = fullX, fullY = fullY, mode = mode, probeX = probe.x, probeY = probe.y }
    return projectionCalibration
end

local function getNormalizedViewport(worldPos)
    local view = camera.worldToViewportVector(worldPos)
    if not view then return nil, 'no-view' end
    local cal, err = getProjectionCalibration()
    if not cal then return nil, err end

    local x = view.x / cal.fullX
    local y = view.y / cal.fullY
    if cfg.debugLogging == true and not projectionModeLogged then
        projectionModeLogged = true
        if requiemDebugEnabled() then print(string.format('%s PROJECTION CALIBRATION | %s | rawCenter=%.3f,%.3f | sampleRaw=%.3f,%.3f -> normalized=%.3f,%.3f',
            TAG, cal.mode, cal.probeX, cal.probeY, view.x, view.y, x, y)) end
    end
    return util.vector3(x, y, view.z), cal.mode
end

local function updateTargetMarker(target, magnitudeFeet)
    local actor = target.actor
    if not actorValid(actor) then
        destroyMarker(actor and actor.id or '')
        return
    end
    local marker = getOrCreateMarker(actor.id, target.kind)
    if not marker then return end

    local worldPos = markerWorldPosition(actor, target.kind)
    local cameraPos = camera.getPosition()
    local delta = worldPos - cameraPos
    local distance = delta:length()
    if distance <= 0.001 then hideMarker(marker); return end

    local forward = camera.viewportToWorldVector(util.vector2(0.5, 0.5)):normalize()
    local forwardDot = delta:dot(forward)
    if forwardDot <= 0.0 then
        hideMarker(marker)
        return
    end

    local view, projectionMode = getNormalizedViewport(worldPos)
    local margin = math.max(0.0, number(cfg.offscreenMarginRel, 0.015))
    if not view or view.x < -margin or view.x > 1.0 + margin or view.y < -margin or view.y > 1.0 + margin then
        hideMarker(marker)
        return
    end

    -- Fixed-size point: no actor-size perspective and no smoothing. This is the
    -- key change from z81d, so camera rotation is reflected immediately.
    local diameterRel = clamp(number(cfg.markerDiameterRel, 0.017), 0.004, 0.08)
    local screen = ui.screenSize()
    local widthRel = diameterRel * (screen.y / math.max(1.0, screen.x))
    local heightRel = diameterRel

    local rangeUnits = math.max(1.0, magnitudeFeet * unitsPerFoot)
    local t = clamp(target.distance / rangeUnits, 0.0, 1.0)
    local nearAlpha = clamp(number(cfg.nearAlpha, 0.95), 0.0, 1.0)
    local farAlpha = clamp(number(cfg.farAlpha, 0.55), 0.0, 1.0)
    local alpha = nearAlpha + (farAlpha - nearAlpha) * t

    local props = marker.layout.props
    props.resource = pointTexture
    props.position = util.vector2(0, 0)
    props.size = util.vector2(0, 0)
    local c=balance.detection.actorColors[target.category]
    props.color=util.color.rgb(c[1],c[2],c[3])
    props.relativePosition = util.vector2(view.x, view.y)
    props.relativeSize = util.vector2(widthRel, heightRel)
    props.alpha = alpha
    props.visible = view.x >= 0.0 and view.x <= 1.0 and view.y >= 0.0 and view.y <= 1.0
    marker:update()

    if cfg.debugLogging == true and props.visible == true and not visibleLogged[actor.id] then
        visibleLogged[actor.id] = true
        if requiemDebugEnabled() then print(string.format('%s MARKER VISIBLE | actor=%s | mode=head-point | viewport=%.3f,%.3f | diameter=%.3f | dist=%.0f | projection=%s',
            TAG, tostring(actor.id), view.x, view.y, diameterRel, target.distance, tostring(projectionMode))) end
    end
end

local function onFrame(dt)
    if cfg.enabled == false or core.isWorldPaused() then
        clearMarkers()
        return
    end

    local oldRanges=table.concat({categoryRanges.living or 0,categoryRanges.undead or 0,categoryRanges.daedra or 0,categoryRanges.construct or 0},':')
    local magnitudeFeet = currentMagnitudeFeet()
    local rangesChanged=oldRanges~=table.concat({categoryRanges.living,categoryRanges.undead,categoryRanges.daedra,categoryRanges.construct},':')
    if magnitudeFeet <= 0.001 then
        if lastMagnitude > 0.001 then clearMarkers() end
        targets = {}
        lastMagnitude = magnitudeFeet
        return
    end

    scanElapsed = scanElapsed + math.max(0.0, number(dt, 0.0))
    if rangesChanged or scanElapsed >= scanInterval or math.abs(magnitudeFeet - lastMagnitude) > 0.001 then
        scanElapsed = 0.0
        scanTargets(magnitudeFeet)
        lastMagnitude = magnitudeFeet
    end

    for _, target in ipairs(targets) do updateTargetMarker(target, magnitudeFeet) end
end

local function resetRuntime()
    clearMarkers()
    targets = {}
    scanElapsed = 999.0
    lastMagnitude = -1.0
    lastDebugMagnitude = -1.0
    lastDebugTargetCount = -1
    layerReadyLogged = false
    visibleLogged = {}
    projectionModeLogged = false
    headOffsets = {}
    projectionCalibration = nil
end

local function onLoad(data)
    resetRuntime()
end

local function onInit()
    ensureLayer()
    scanElapsed = 999.0
    lastDebugMagnitude = -1.0
    lastDebugTargetCount = -1
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format('%s v0.96z81e armed | effect=%s | screenMarker=head-point-fixed-size | directCameraTracking=true | throughWalls=true | canonicalCategories=living,undead,daedra,construct', TAG, effectId)) end
    end
end

local function onInactive()
    clearMarkers()
    targets = {}
    headOffsets = {}
    projectionCalibration = nil
end

return {
    interfaceName = 'RequiemDetectLife',
    interface = {
        version = 1,
        effectId = effectId,
        getMagnitudeFeet = currentMagnitudeFeet,
    },
    engineHandlers = {
        onInit = onInit,
        onFrame = onFrame,
        onInactive = onInactive,
        onLoad = onLoad,
    },
}
