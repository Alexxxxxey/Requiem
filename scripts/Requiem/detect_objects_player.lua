---@omw-context player
-- Morrowind Requiem v0.96z81fq
-- Detect Key + Detect Enchantment through-wall HUD markers.
--
-- Native-Morrowind semantics retained:
--   * loose matching item -> marker over the item
--   * matching item inside a nearby container -> one marker over the container
--   * matching item in a nearby actor inventory -> one marker over the actor
-- The player's own inventory is intentionally ignored.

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
local Armor = types.Armor
local Book = types.Book
local Clothing = types.Clothing
local Container = types.Container
local Item = types.Item
local Miscellaneous = types.Miscellaneous
local Weapon = types.Weapon

local cfg = balance.detectObjects or {}
local keyCfg = cfg.key or {}
local enchantCfg = cfg.enchantment or {}
local containerCfg = cfg.container or {}
local TAG = '[Requiem:DetectObjects]'
local LAYER = 'RequiemDetectObjects'
local unitsPerFoot = math.max(0.001, tonumber(cfg.unitsPerFoot) or 22.1)
local scanInterval = math.max(0.02, tonumber(cfg.scanIntervalSeconds) or 0.18)
local maxMarkersPerEffect = math.max(1, math.floor(tonumber(cfg.maxMarkersPerEffect) or 48))
local pointTexture = ui.texture({ path = 'textures/Requiem/detect_life_point.png' })

local detectors = {
    key = {
        effectId = tostring(keyCfg.effectId or 'requiem_detect_key'),
        channelEffectId = tostring(keyCfg.channelEffectId or 'requiem_detect_key_channel'),
        color = util.color.rgb(tonumber(keyCfg.colorR) or 1.0, tonumber(keyCfg.colorG) or 0.78, tonumber(keyCfg.colorB) or 0.18),
        screenOffsetXRel = tonumber(keyCfg.screenOffsetXRel) or -0.010,
    },
    enchantment = {
        effectId = tostring(enchantCfg.effectId or 'requiem_detect_enchantment'),
        channelEffectId = tostring(enchantCfg.channelEffectId or 'requiem_detect_enchantment_channel'),
        color = util.color.rgb(tonumber(enchantCfg.colorR) or 0.20, tonumber(enchantCfg.colorG) or 0.82, tonumber(enchantCfg.colorB) or 1.0),
        screenOffsetXRel = tonumber(enchantCfg.screenOffsetXRel) or 0.010,
    },
    container = {
        effectId = tostring(containerCfg.effectId or 'requiem_detect_container'),
        channelEffectId = tostring(containerCfg.channelEffectId or 'requiem_detect_container_channel'),
        color = util.color.rgb(tonumber(containerCfg.colorR) or 0.30, tonumber(containerCfg.colorG) or 1.00, tonumber(containerCfg.colorB) or 0.42),
        screenOffsetXRel = tonumber(containerCfg.screenOffsetXRel) or 0.000,
    },
}

local scanElapsed = 999.0
local targets = {}
local markers = {}
local topOffsets = {}
local projectionCalibration = nil
local layerReadyLogged = false
local projectionModeLogged = false
local visibleLogged = {}
local lastDebugSignature = ''

local function number(value, fallback)
    value = tonumber(value)
    if value == nil then return fallback or 0.0 end
    return value
end

local function clamp(value, lo, hi)
    return math.max(lo, math.min(hi, value))
end

local function validObject(obj)
    if not obj then return false end
    local ok, value = pcall(function() return obj:isValid() end)
    return ok and value == true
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
    local inserted, err = pcall(function() ui.layers.insertAfter('HUD', LAYER, { interactive = false }) end)
    if not inserted then
        if cfg.debugLogging == true then if requiemDebugEnabled() then print(string.format('%s HUD LAYER ERROR | %s', TAG, tostring(err))) end end
        return false
    end
    if cfg.debugLogging == true then if requiemDebugEnabled() then print(string.format('%s HUD LAYER REQUESTED | layer=%s', TAG, LAYER)) end end
    return false
end

local function activeEffectMagnitudeFeet(effectId)
    local okEffects, effects = pcall(Actor.activeEffects, self)
    if not okEffects or not effects then return 0.0 end
    local okEffect, effect = pcall(function() return effects:getEffect(effectId) end)
    if not okEffect or not effect then return 0.0 end
    return math.max(0.0, number(effect.magnitude, 0.0))
end

local function detectorMagnitudeFeet(detector)
    return math.max(activeEffectMagnitudeFeet(detector.effectId), activeEffectMagnitudeFeet(detector.channelEffectId))
end

local function currentMagnitudes()
    return {
        key = detectorMagnitudeFeet(detectors.key),
        enchantment = detectorMagnitudeFeet(detectors.enchantment),
        container = detectorMagnitudeFeet(detectors.container),
    }
end

local function itemIsKey(item)
    if not validObject(item) or not Miscellaneous.objectIsInstance(item) then return false end
    local ok, record = pcall(Miscellaneous.record, item)
    return ok and record ~= nil and record.isKey == true
end

local enchantedRecordResolvers = {
    { type = Weapon, resolver = Weapon.record },
    { type = Armor, resolver = Armor.record },
    { type = Clothing, resolver = Clothing.record },
    { type = Book, resolver = Book.record }, -- enchanted scrolls/books
}

local function itemIsEnchanted(item)
    if not validObject(item) then return false end
    for _, entry in ipairs(enchantedRecordResolvers) do
        if entry.type.objectIsInstance(item) then
            local ok, record = pcall(entry.resolver, item)
            if not ok or not record then return false end
            local enchant = record.enchant
            return enchant ~= nil and tostring(enchant) ~= ''
        end
    end
    return false
end

local function inventoryFlags(inventory, wantKey, wantEnchantment)
    local hasKey, hasEnchantment = false, false
    if not inventory then return false, false, false end

    local unresolved = false
    local okResolved, resolved = pcall(function() return inventory:isResolved() end)
    if okResolved and resolved == false then unresolved = true end

    if wantKey then
        local ok, items = pcall(function() return inventory:getAll(Miscellaneous) end)
        if ok and items then
            for _, item in ipairs(items) do
                if itemIsKey(item) then hasKey = true; break end
            end
        end
    end

    if wantEnchantment then
        for _, entry in ipairs(enchantedRecordResolvers) do
            local ok, items = pcall(function() return inventory:getAll(entry.type) end)
            if ok and items then
                for _, item in ipairs(items) do
                    if itemIsEnchanted(item) then hasEnchantment = true; break end
                end
            end
            if hasEnchantment then break end
        end
    end

    return hasKey, hasEnchantment, unresolved
end

local function objectDistance(obj)
    if not validObject(obj) then return nil end
    local ok, distance = pcall(function() return (obj.position - self.position):length() end)
    if not ok then return nil end
    return distance
end

local function addCandidate(list, host, hostKind, hasKey, hasEnchantment, distance, counts)
    if not distance then return end
    if hasKey then
        list.key[#list.key + 1] = { host = host, hostKind = hostKind, distance = distance }
        counts.key[hostKind] = counts.key[hostKind] + 1
    end
    if hasEnchantment then
        list.enchantment[#list.enchantment + 1] = { host = host, hostKind = hostKind, distance = distance }
        counts.enchantment[hostKind] = counts.enchantment[hostKind] + 1
    end
end

local function markerId(detectorName, host)
    return detectorName .. ':' .. tostring(host.id)
end

local function destroyMarker(id)
    local marker = markers[id]
    if marker then pcall(function() marker:destroy() end) end
    markers[id] = nil
    visibleLogged[id] = nil
end

local function clearMarkers()
    local ids = {}
    for id in pairs(markers) do ids[#ids + 1] = id end
    for _, id in ipairs(ids) do destroyMarker(id) end
end

local function stableTopOffset(host, hostKind)
    local cacheKey = tostring(host.id) .. ':' .. hostKind
    local cached = topOffsets[cacheKey]
    if cached then return cached end

    local fallback = hostKind == 'actor' and 150.0 or 28.0
    local topOffset = fallback
    local ok, box = pcall(function() return host:getBoundingBox() end)
    if ok and box then
        local halfZ = math.max(1.0, number(box.halfSize and box.halfSize.z, fallback * 0.5))
        local topZ = number(box.center and box.center.z, host.position.z + halfZ) + halfZ
        topOffset = topZ - host.position.z
    end

    if hostKind == 'actor' then
        topOffset = clamp(topOffset, 35.0, 300.0) + math.max(0.0, number(cfg.actorHeadClearanceWorld, 10.0))
    else
        topOffset = clamp(topOffset, 4.0, 220.0) + math.max(0.0, number(cfg.objectClearanceWorld, 10.0))
    end
    topOffsets[cacheKey] = topOffset
    return topOffset
end

local function hostWorldPosition(target)
    return target.host.position + util.vector3(0, 0, stableTopOffset(target.host, target.hostKind))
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
    local x, y = view.x / cal.fullX, view.y / cal.fullY
    if cfg.debugLogging == true and not projectionModeLogged then
        projectionModeLogged = true
        if requiemDebugEnabled() then print(string.format('%s PROJECTION CALIBRATION | %s', TAG, cal.mode)) end
    end
    return util.vector3(x, y, view.z), cal.mode
end

local function getOrCreateMarker(id, detectorName, hostKind)
    local marker = markers[id]
    if marker and marker.layout then return marker end
    if not ensureLayer() then return nil end
    local detector = detectors[detectorName]
    marker = ui.create({
        layer = LAYER,
        type = ui.TYPE.Image,
        props = {
            resource = pointTexture,
            color = detector.color,
            alpha = 0.0,
            visible = false,
            anchor = util.vector2(0.5, 0.5),
            position = util.vector2(0, 0),
            size = util.vector2(16, 16),
        },
    }, { noWarnUnused = true })
    markers[id] = marker
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format('%s MARKER CREATED | detector=%s | host=%s | hostKind=%s', TAG, detectorName, tostring(id), hostKind)) end
    end
    return marker
end

local function hideMarker(marker)
    if marker and marker.layout and marker.layout.props.visible ~= false then
        marker.layout.props.visible = false
        marker:update()
    end
end

local function updateMarker(target, detectorName, magnitudeFeet)
    local host = target.host
    if not validObject(host) then destroyMarker(markerId(detectorName, host or {id='invalid'})); return end
    local id = markerId(detectorName, host)
    local marker = getOrCreateMarker(id, detectorName, target.hostKind)
    if not marker then return end

    local worldPos = hostWorldPosition(target)
    local delta = worldPos - camera.getPosition()
    local distance = delta:length()
    if distance <= 0.001 then hideMarker(marker); return end
    local forward = camera.viewportToWorldVector(util.vector2(0.5, 0.5)):normalize()
    if delta:dot(forward) <= 0.0 then hideMarker(marker); return end

    local view, projectionMode = getNormalizedViewport(worldPos)
    local margin = math.max(0.0, number(cfg.offscreenMarginRel, 0.015))
    if not view or view.x < -margin or view.x > 1.0 + margin or view.y < -margin or view.y > 1.0 + margin then
        hideMarker(marker)
        return
    end

    local detector = detectors[detectorName]
    local diameterRel = clamp(number(cfg.markerDiameterRel, 0.015), 0.004, 0.08)
    local screen = ui.screenSize()
    local widthRel = diameterRel * (screen.y / math.max(1.0, screen.x))
    local rangeUnits = math.max(1.0, magnitudeFeet * unitsPerFoot)
    local t = clamp(target.distance / rangeUnits, 0.0, 1.0)
    local alpha = clamp(number(cfg.nearAlpha, 0.95) + (number(cfg.farAlpha, 0.58) - number(cfg.nearAlpha, 0.95)) * t, 0.0, 1.0)

    local px = view.x + number(detector.screenOffsetXRel, 0.0)
    local props = marker.layout.props
    props.relativePosition = util.vector2(px, view.y)
    props.relativeSize = util.vector2(widthRel, diameterRel)
    props.alpha = alpha
    props.visible = px >= 0.0 and px <= 1.0 and view.y >= 0.0 and view.y <= 1.0
    marker:update()

    if cfg.debugLogging == true and props.visible == true and not visibleLogged[id] then
        visibleLogged[id] = true
        if requiemDebugEnabled() then print(string.format('%s MARKER VISIBLE | detector=%s | host=%s | hostKind=%s | viewport=%.3f,%.3f | dist=%.0f | projection=%s',
            TAG, detectorName, tostring(host.id), target.hostKind, px, view.y, target.distance, tostring(projectionMode))) end
    end
end

local function scanTargets(magnitudes)
    targets = { key = {}, enchantment = {}, container = {} }
    local wantKey = magnitudes.key > 0.001
    local wantEnchantment = magnitudes.enchantment > 0.001
    local wantContainer = magnitudes.container > 0.001
    if not wantKey and not wantEnchantment and not wantContainer then clearMarkers(); return end

    local ranges = {
        key = magnitudes.key * unitsPerFoot,
        enchantment = magnitudes.enchantment * unitsPerFoot,
        container = magnitudes.container * unitsPerFoot,
    }
    local found = { key = {}, enchantment = {}, container = {} }
    local counts = {
        key = { world = 0, container = 0, actor = 0 },
        enchantment = { world = 0, container = 0, actor = 0 },
        container = { world = 0, container = 0, actor = 0 },
    }
    local unresolved = 0

    -- Loose world items.
    for _, item in ipairs(nearby.items) do
        local distance = objectDistance(item)
        if distance then
            local hasKey = wantKey and distance <= ranges.key and itemIsKey(item)
            local hasEnchantment = wantEnchantment and distance <= ranges.enchantment and itemIsEnchanted(item)
            addCandidate(found, item, 'world', hasKey, hasEnchantment, distance, counts)
        end
    end

    -- Container contents. One marker per containing object, regardless of how
    -- many matching items it contains.
    for _, container in ipairs(nearby.containers) do
        local distance = objectDistance(container)
        if distance and wantContainer and distance <= ranges.container then
            found.container[#found.container + 1] = { host = container, hostKind = 'container', distance = distance }
            counts.container.container = counts.container.container + 1
        end
        if distance and ((wantKey and distance <= ranges.key) or (wantEnchantment and distance <= ranges.enchantment)) then
            local okInv, inventory = pcall(Container.inventory, container)
            if okInv and inventory then
                local hasKey, hasEnchantment, isUnresolved = inventoryFlags(
                    inventory,
                    wantKey and distance <= ranges.key,
                    wantEnchantment and distance <= ranges.enchantment
                )
                if isUnresolved then unresolved = unresolved + 1 end
                addCandidate(found, container, 'container', hasKey, hasEnchantment, distance, counts)
            end
        end
    end

    -- Actor inventories, including equipped items. The player is excluded.
    for _, actor in ipairs(nearby.actors) do
        if validObject(actor) and actor.id ~= self.id then
            local distance = objectDistance(actor)
            if distance and ((wantKey and distance <= ranges.key) or (wantEnchantment and distance <= ranges.enchantment)) then
                local okInv, inventory = pcall(Actor.inventory, actor)
                if okInv and inventory then
                    local hasKey, hasEnchantment, isUnresolved = inventoryFlags(
                        inventory,
                        wantKey and distance <= ranges.key,
                        wantEnchantment and distance <= ranges.enchantment
                    )
                    if isUnresolved then unresolved = unresolved + 1 end
                    addCandidate(found, actor, 'actor', hasKey, hasEnchantment, distance, counts)
                end
            end
        end
    end

    local keep = {}
    for detectorName, list in pairs(found) do
        table.sort(list, function(a, b) return a.distance < b.distance end)
        local limit = math.min(#list, maxMarkersPerEffect)
        for i = 1, limit do
            targets[detectorName][i] = list[i]
            keep[markerId(detectorName, list[i].host)] = true
        end
    end
    local remove = {}
    for id in pairs(markers) do if not keep[id] then remove[#remove + 1] = id end end
    for _, id in ipairs(remove) do destroyMarker(id) end

    if cfg.debugLogging == true then
        local signature = string.format('K%.1f:%d/%d/%d|E%.1f:%d/%d/%d|C%.1f:%d|U%d',
            magnitudes.key, counts.key.world, counts.key.container, counts.key.actor,
            magnitudes.enchantment, counts.enchantment.world, counts.enchantment.container, counts.enchantment.actor,
            magnitudes.container, counts.container.container, unresolved)
        if signature ~= lastDebugSignature then
            lastDebugSignature = signature
            if requiemDebugEnabled() then print(string.format('%s SCAN | key=%.1fft world=%d container=%d actor=%d | enchant=%.1fft world=%d container=%d actor=%d | containers=%.1fft count=%d | unresolvedInventories=%d | nearbyItems=%d nearbyContainers=%d nearbyActors=%d',
                TAG,
                magnitudes.key, counts.key.world, counts.key.container, counts.key.actor,
                magnitudes.enchantment, counts.enchantment.world, counts.enchantment.container, counts.enchantment.actor,
                magnitudes.container, counts.container.container,
                unresolved, #nearby.items, #nearby.containers, #nearby.actors)) end
        end
    end
end

local function onFrame(dt)
    if cfg.enabled == false or core.isWorldPaused() then clearMarkers(); return end
    local magnitudes = currentMagnitudes()
    if magnitudes.key <= 0.001 and magnitudes.enchantment <= 0.001 and magnitudes.container <= 0.001 then
        targets = { key = {}, enchantment = {}, container = {} }
        clearMarkers()
        return
    end

    scanElapsed = scanElapsed + math.max(0.0, number(dt, 0.0))
    if scanElapsed >= scanInterval then
        scanElapsed = 0.0
        scanTargets(magnitudes)
    end

    for detectorName, list in pairs(targets) do
        local magnitude = magnitudes[detectorName] or 0.0
        if magnitude > 0.001 then
            for _, target in ipairs(list) do updateMarker(target, detectorName, magnitude) end
        end
    end
end

local function resetRuntime()
    clearMarkers()
    targets = { key = {}, enchantment = {}, container = {} }
    scanElapsed = 999.0
    topOffsets = {}
    projectionCalibration = nil
    layerReadyLogged = false
    projectionModeLogged = false
    visibleLogged = {}
    lastDebugSignature = ''
end

local function onInit()
    ensureLayer()
    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format('%s v0.96z81fq armed | key=%s | enchant=%s | container=%s | loose+container+actor inventories | throughWalls=true | playerInventory=false',
            TAG, detectors.key.effectId, detectors.enchantment.effectId, detectors.container.effectId)) end
    end
end

return {
    interfaceName = 'RequiemDetectObjects',
    interface = {
        version = 2,
        getKeyMagnitudeFeet = function() return detectorMagnitudeFeet(detectors.key) end,
        getEnchantmentMagnitudeFeet = function() return detectorMagnitudeFeet(detectors.enchantment) end,
        getContainerMagnitudeFeet = function() return detectorMagnitudeFeet(detectors.container) end,
    },
    engineHandlers = {
        onInit = onInit,
        onFrame = onFrame,
        onInactive = resetRuntime,
        onLoad = resetRuntime,
    },
}
