-- Morrowind Requiem v0.96v
-- Skyrim-style Sneak Eye HUD + OpenMW ownership cue preservation.
--
-- The eye is perception-only. Threat/inCombat remains owned by RequiemThreat.
-- While sneaking this replaces the native crosshair:
--   closed     = nobody currently has meaningful awareness
--   half-open  = noticing / suspicious / searching (height follows openness)
--   open       = an observer has confirmed current visual contact
--
-- v0.96v:
--   * native crosshair is suppressed EVERY frame while Sneak Eye is active;
--     OpenMW's built-in camera script can otherwise restore it after a one-shot
--     camera.showCrosshair(false) call.
--   * when the center activation ray points at an NPC/faction-owned item or
--     container that the player is not allowed to take from, the Requiem eye is
--     tinted crime-red.  This preserves OpenMW's owned-crosshair feedback even
--     though the native crosshair itself is hidden.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local self = require('openmw.self')
local ui = require('openmw.ui')
local util = require('openmw.util')
local core = require('openmw.core')
local camera = require('openmw.camera')
local nearby = require('openmw.nearby')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local balance = require('scripts.Requiem.balance_config')

local cfg = balance.stealthPrototype or {}

local texClosed = ui.texture { path = 'textures/Requiem/stealth_eye/closed.png' }
local texSearching = ui.texture { path = 'textures/Requiem/stealth_eye/searching.png' }
local texOpen = ui.texture { path = 'textures/Requiem/stealth_eye/open.png' }

local eyeElement = nil
local dotElement = nil
local lastDotVisible = nil
local lastDotResource = nil
local lastDotSize = nil
local lastDotOwned = nil
local crosshairSuppressed = false
local lastKind = nil
local lastHeight = nil
local lastAlpha = nil
local lastVisible = nil
local lastOwned = nil
local lastWidth = nil
local lastResource = nil
local lastColor = nil
local focusOwned = false
local focusRecordId = nil
local loggedOwned = nil
local loggedOwnedRecordId = nil

local COLOR_NORMAL = util.color.rgb(1.0, 1.0, 1.0)
local styledTextures = {}
local styledColors = {}

local function number(value, fallback)
    value = tonumber(value)
    if value == nil then return fallback or 0.0 end
    return value
end

local function clamp(value, low, high)
    return math.max(low, math.min(high, value))
end

local function eyeStyle()
    local hud = I.RequiemHUD
    if not hud or not hud.getCenterStyle then return nil end
    local ok, style = pcall(hud.getCenterStyle)
    if ok and type(style) == 'table' and type(style.eye) == 'table' then return style.eye end
end

local function styledTexture(path, fallback)
    if type(path) ~= 'string' or path == '' then return fallback end
    if not styledTextures[path] then
        local ok, texture = pcall(ui.texture, { path = path })
        if not ok or not texture then return fallback end
        styledTextures[path] = texture
    end
    return styledTextures[path]
end

local function normalColor(hex)
    if type(hex) ~= 'string' or hex == '' then return COLOR_NORMAL end
    if not styledColors[hex] then
        local ok, color = pcall(util.color.hex, hex)
        if not ok or not color then return COLOR_NORMAL end
        styledColors[hex] = color
    end
    return styledColors[hex]
end

local function ownedTintColor()
    local hex = tostring(cfg.sneakEyeOwnedColor or 'd34a3a')
    local ok, color = pcall(util.color.hex, hex)
    if ok and color then return color end
    return util.color.rgb(0.83, 0.29, 0.23)
end

local function updateDot(style)
    local resource = style and styledTexture(style.dot)
    if not resource then
        if dotElement and lastDotVisible ~= false then
            dotElement.layout.props.visible = false
            dotElement:update()
            lastDotVisible = false
        end
        return
    end

    local size = number(style.dotSize, 27.0)
    if not dotElement then
        dotElement = ui.create({
            name = 'RequiemSneakDot',
            layer = 'HUD',
            type = ui.TYPE.Image,
            props = {
                relativePosition = util.vector2(0.5, 0.5),
                anchor = util.vector2(0.5, 0.5),
                size = util.vector2(size, size),
                resource = resource,
                visible = false,
                alpha = 1.0,
                color = COLOR_NORMAL,
            },
        })
    end
    if lastDotVisible ~= true or lastDotResource ~= resource or lastDotSize ~= size
        or lastDotOwned ~= focusOwned then
        dotElement.layout.props.visible = true
        dotElement.layout.props.resource = resource
        dotElement.layout.props.size = util.vector2(size, size)
        dotElement.layout.props.color = focusOwned and ownedTintColor() or COLOR_NORMAL
        dotElement:update()
        lastDotVisible = true
        lastDotResource = resource
        lastDotSize = size
        lastDotOwned = focusOwned
    end
end

local function hudVisible()
    if I.UI and I.UI.isHudVisible then
        local ok, value = pcall(I.UI.isHudVisible)
        if ok and value == false then return false end
    end
    if I.UI and I.UI.getMode then
        local ok, mode = pcall(I.UI.getMode)
        if ok and mode ~= nil then return false end
    end
    return true
end

local function isSneaking()
    return self.controls and self.controls.sneak == true
end

local function sneakEyeActive()
    return cfg.enabled ~= false
        and cfg.sneakEyeEnabled ~= false
        and isSneaking()
        and hudVisible()
end

local function ensureEye()
    if eyeElement then return end
    local width = number(cfg.sneakEyeWidth, 78.0)
    local height = number(cfg.sneakEyeHeight, 39.0)
    eyeElement = ui.create({
        name = 'RequiemSneakEye',
        layer = 'HUD',
        type = ui.TYPE.Image,
        props = {
            relativePosition = util.vector2(0.5, 0.5),
            anchor = util.vector2(0.5, 0.5),
            size = util.vector2(width, height),
            resource = texClosed,
            visible = false,
            alpha = number(cfg.sneakEyeAlpha, 0.95),
            color = COLOR_NORMAL,
        },
    })
end

local function suppressNativeCrosshairEveryFrame(active)
    if active then
        -- This MUST be repeated every frame. OpenMW's own player camera script
        -- also owns crosshair visibility and can overwrite a one-shot call.
        camera.showCrosshair(false)
        crosshairSuppressed = true
        return
    end

    if crosshairSuppressed then
        -- Leaving Sneak returns ownership to the native HUD.  Do not spam this
        -- every frame outside sneak so other HUD/camera mods retain authority.
        camera.showCrosshair(true)
        crosshairSuppressed = false
    end
end

local function awareness()
    local threat = I.RequiemThreat
    if threat and threat.getAwareness then
        local ok, value = pcall(threat.getAwareness)
        if ok and type(value) == 'table' then return value end
    end
    return { openness = 0.0, reason = 'hidden', visualContact = false }
end

local function validObject(object)
    if not object then return false end
    local ok, result = pcall(object.isValid, object)
    return ok and result == true
end

local function isPlayerOwnedRecord(ownerRecordId)
    if not ownerRecordId or ownerRecordId == '' then return false end
    local id = string.lower(tostring(ownerRecordId))
    local playerRecord = string.lower(tostring(self.recordId or 'player'))
    return id == 'player' or id == playerRecord
end

local function factionOwnershipDeniesUse(owner)
    local factionId = owner and owner.factionId
    if not factionId or factionId == '' then return false end

    local okRank, playerRank = pcall(types.NPC.getFactionRank, self, factionId)
    if not okRank or number(playerRank, 0) <= 0 then return true end

    local okExpelled, expelled = pcall(types.NPC.isExpelled, self, factionId)
    if okExpelled and expelled == true then return true end

    local required = tonumber(owner.factionRank)
    if required == nil then return false end

    -- CellRef faction ranks are stored zero-based internally while the Lua NPC
    -- API exposes membership rank as 1..N (0 = no membership). Convert to the
    -- same zero-based scale used by ownership data before comparing.
    local playerRankZeroBased = math.max(0, number(playerRank, 0) - 1)
    return playerRankZeroBased < required
end

local function takingWouldBeOwnershipCrime(object)
    if not validObject(object) then return false end

    -- This cue is specifically for Steal / Steal-from interactions. NPCs,
    -- creatures, doors and arbitrary activators keep their native semantics.
    local isItem = types.Item and types.Item.objectIsInstance and types.Item.objectIsInstance(object)
    local isContainer = types.Container and types.Container.objectIsInstance and types.Container.objectIsInstance(object)
    if not isItem and not isContainer then return false end

    local okOwner, owner = pcall(function() return object.owner end)
    if not okOwner or not owner then return false end

    local ownerRecordId = owner.recordId
    if ownerRecordId and ownerRecordId ~= '' and not isPlayerOwnedRecord(ownerRecordId) then
        return true
    end

    if factionOwnershipDeniesUse(owner) then
        return true
    end

    return false
end

local function sampleOwnedFocus()
    focusOwned = false
    focusRecordId = nil

    if cfg.sneakEyeOwnedTintEnabled == false or not sneakEyeActive() then return end

    local from = camera.getPosition()
    local direction = camera.viewportToWorldVector(util.vector2(0.5, 0.5)):normalize()
    local activateDist = number(core.getGMST('iMaxActivateDist'), 192.0)
    local extra = number(cfg.sneakEyeOwnedRayExtraDistance, 0.0)

    -- In third person the camera itself sits behind the player. Extend the ray
    -- by the camera distance so the end point still reaches the player's normal
    -- activation horizon rather than stopping short in front of the camera.
    local cameraExtra = 0.0
    local okMode, mode = pcall(camera.getMode)
    if okMode and mode ~= camera.MODE.FirstPerson then
        local okDist, thirdDist = pcall(camera.getThirdPersonDistance)
        if okDist then cameraExtra = math.max(0.0, number(thirdDist, 0.0)) end
    end

    local to = from + direction * math.max(1.0, activateDist + cameraExtra + extra)
    local okRay, result = pcall(nearby.castRenderingRay, from, to, { ignore = self })
    if not okRay or not result or not result.hitObject then return end

    local object = result.hitObject
    focusOwned = takingWouldBeOwnershipCrime(object)
    if focusOwned then
        local okId, id = pcall(function() return object.recordId end)
        if okId then focusRecordId = tostring(id or '-') end
    end
end

local function updateEye()
    ensureEye()

    local active = sneakEyeActive()
    suppressNativeCrosshairEveryFrame(active)

    if not active then
        updateDot(nil)
        focusOwned = false
        focusRecordId = nil
        if lastVisible ~= false then
            eyeElement.layout.props.visible = false
            eyeElement:update()
            lastVisible = false
        end
        return
    end

    local a = awareness()
    local openness = clamp(number(a.openness, 0.0), 0.0, 1.0)
    local openThreshold = number(cfg.sneakEyeOpenThreshold, 0.90)
    local closedThreshold = number(cfg.sneakEyeClosedThreshold, 0.10)
    local style = eyeStyle()
    updateDot(style)
    local width = number(style and style.width, number(cfg.sneakEyeWidth, 78.0))
    local fullHeight = number(style and style.height, number(cfg.sneakEyeHeight, 39.0))
    local minSearchHeight = number(style and style.minSearchingHeight, number(cfg.sneakEyeMinSearchingHeight, 17.0))

    local kind
    local resource
    local height = fullHeight
    if openness >= openThreshold then
        kind = 'open'
        resource = texOpen
    elseif openness <= closedThreshold then
        kind = 'closed'
        resource = texClosed
    else
        kind = 'searching'
        resource = texSearching
        local t = clamp((openness - closedThreshold) / math.max(0.01, openThreshold - closedThreshold), 0.0, 1.0)
        height = minSearchHeight + (fullHeight - minSearchHeight) * t
    end

    if style then resource = styledTexture(style[kind], resource) end
    local colorKey = style and style.color or false
    local alpha = number(style and style.alpha, number(cfg.sneakEyeAlpha, 0.95))
    if kind == 'searching' then
        alpha = alpha * (0.78 + 0.22 * openness)
    end

    local changed = lastVisible ~= true
        or lastKind ~= kind
        or lastOwned ~= focusOwned
        or lastWidth ~= width
        or lastResource ~= resource
        or lastColor ~= colorKey
        or lastHeight == nil or math.abs(lastHeight - height) >= 0.5
        or lastAlpha == nil or math.abs(lastAlpha - alpha) >= 0.01

    if changed then
        eyeElement.layout.props.visible = true
        eyeElement.layout.props.resource = resource
        eyeElement.layout.props.size = util.vector2(width, height)
        eyeElement.layout.props.alpha = alpha
        eyeElement.layout.props.color = focusOwned and ownedTintColor() or normalColor(colorKey)
        eyeElement:update()
        lastVisible = true
        lastKind = kind
        lastOwned = focusOwned
        lastWidth = width
        lastResource = resource
        lastColor = colorKey
        lastHeight = height
        lastAlpha = alpha
    end
end

local function logOwnedFocusTransition()
    if cfg.debugLogging ~= true then return end
    if loggedOwned == focusOwned and loggedOwnedRecordId == focusRecordId then return end

    if focusOwned then
        if requiemDebugEnabled() then print(string.format('[Requiem:SneakEye] OWNED FOCUS ON | record=%s', tostring(focusRecordId or '-'))) end
    elseif loggedOwned == true then
        if requiemDebugEnabled() then print('[Requiem:SneakEye] OWNED FOCUS OFF') end
    end

    loggedOwned = focusOwned
    loggedOwnedRecordId = focusRecordId
end

local function onFrame()
    -- Rendering-ray queries are main-thread-only in OpenMW 0.51, so ownership
    -- focus and the final HUD/crosshair update live here rather than onUpdate.
    sampleOwnedFocus()
    logOwnedFocusTransition()
    updateEye()
end

local function reset()
    if eyeElement then
        eyeElement:destroy()
        eyeElement = nil
    end
    if dotElement then
        dotElement:destroy()
        dotElement = nil
    end
    lastDotVisible = nil
    lastDotResource = nil
    lastDotSize = nil
    lastDotOwned = nil
    if crosshairSuppressed then
        camera.showCrosshair(true)
    end
    crosshairSuppressed = false
    focusOwned = false
    focusRecordId = nil
    lastKind = nil
    lastHeight = nil
    lastAlpha = nil
    lastVisible = nil
    lastOwned = nil
    lastWidth = nil
    lastResource = nil
    lastColor = nil
    loggedOwned = nil
    loggedOwnedRecordId = nil
end

return {
    engineHandlers = {
        onFrame = onFrame,
        onLoad = reset,
    },
}
