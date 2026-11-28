---@omw-context player
-- Morrowind Requiem v0.96z81fn
-- Skyrim-like maintained Telekinesis using MaxYari Lua Physics.
--
-- Press/hold OSSC Quick Cast while this spell is selected:
--   1. raycast a portable item under the crosshair;
--   2. item-local Requiem script reads I.LuaPhysics.physicsObject;
--   3. a damped spring impulse pulls the item to a point in front of camera;
--   4. release key => impulses stop => normal physics takes over.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local camera = require('openmw.camera')
local core = require('openmw.core')
local I = require('openmw.interfaces')
local nearby = require('openmw.nearby')
local self = require('openmw.self')
local types = require('openmw.types')
local ui = require('openmw.ui')
local util = require('openmw.util')

local balance = require('scripts.Requiem.balance_config')
local cfg = balance.telekinesis or {}
local costRules=require('scripts.Requiem.magic_cost_rules')
local castingStatus=require('scripts.Requiem.casting_status_rules')
local Actor = types.Actor
local L = core.l10n('Requiem')
local TAG = '[Requiem:Telekinesis]'

local sequence = 0
local active = false
local target = nil
local physicsMissingShown = false
local engaged = false
local windupElapsed = 0.0
local activeCastSource = nil
local itemPaidSeconds = 0.0

local ITEM_TYPES = {
    types.Weapon,
    types.Armor,
    types.Clothing,
    types.Potion,
    types.Ingredient,
    types.Miscellaneous,
    types.Book,
    types.Apparatus,
    types.Lockpick,
    types.Probe,
    types.Repair,
    types.Light,
}

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback or 0.0 end
    return v
end

local function validObject(obj)
    if not obj then return false end
    local ok, yes = pcall(function() return obj:isValid() end)
    return ok and yes == true
end

local function objectIsInWorld(obj)
    if not validObject(obj) then return false end
    -- OpenMW 0.51 GameObject references do not expose an isActive() method.
    -- A world item has a cell; an inventory/container item does not.
    local ok, cell = pcall(function() return obj.cell end)
    return ok and cell ~= nil
end

local function isPortableItem(obj)
    if not validObject(obj) or obj.recordId == balance.magic.alteration.spells.requiem_alt_light.orb.recordId then return false end
    for _, itemType in ipairs(ITEM_TYPES) do
        if itemType and type(itemType.objectIsInstance) == 'function' then
            local ok, yes = pcall(itemType.objectIsInstance, obj)
            if ok and yes == true then return true end
        end
    end
    return false
end

local function currentMagicka()
    local stat = Actor.stats.dynamic.magicka(self)
    return stat and number(stat.current, 0.0) or 0.0
end

local function spendMagicka(amount)
    local stat = Actor.stats.dynamic.magicka(self)
    if not stat then return false end
    amount = math.max(0.0, number(amount, 0.0))
    local current = number(stat.current, 0.0)
    if current + 1e-6 < amount then return false end
    stat.current = math.max(0.0, current - amount)
    return true
end

local function sameSource(first, second)
    return first and second and first.kind==second.kind and first.token==second.token
        and first.recordId==second.recordId
end

local function itemProfile(source)
    local api=I.RequiemChannelScrolls
    if type(source)~='table' or source.kind~='enchantedItem' or not api
        or type(api.getProfile)~='function' or type(api.isActiveSource)~='function'
        or type(api.consumePaidTime)~='function' then return nil end
    local ok,profile,current=pcall(function()
        return api.getProfile(source),api.isActiveSource(source)
    end)
    if ok and current==true and type(profile)=='table' and profile.recordId==source.recordId
        and profile.spellId==cfg.spellId and profile.castType=='channel' then return profile end
end

local function paidTime(source)
    local ok,seconds=pcall(I.RequiemChannelScrolls.consumePaidTime,source)
    if not ok or type(seconds)~='number' or seconds~=seconds or seconds<0
        or seconds==math.huge then return nil end
    return seconds
end

local function cameraRay()
    -- As with owned elemental bolts, keep the eye and centre direction on one
    -- rendered view transform. During prepared animation viewportToWorldVector
    -- subtracts a separately tracked camera position and can tilt off-reticle.
    local okTransform, transform = pcall(function()
        return camera.getViewTransform():inverse()
    end)
    if not okTransform then return nil, nil, 'camera-view-transform-error | error=' .. tostring(transform) end
    if not transform then return nil, nil, 'camera-view-transform-unavailable' end
    local okFrom, from = pcall(function() return transform * util.vector3(0, 0, 0) end)
    if not okFrom then return nil, nil, 'camera-position-error | error=' .. tostring(from) end
    if not from then return nil, nil, 'camera-position-unavailable' end

    local okDir, direction = pcall(function()
        return (transform * util.vector3(0, 0, -1) - from):normalize()
    end)
    if not okDir then return nil, nil, 'camera-direction-error | error=' .. tostring(direction) end
    if not direction then return nil, nil, 'camera-direction-unavailable' end
    return from, direction
end

local function targetDiagnostic(obj)
    local okId, id = pcall(function() return obj.recordId end)
    local okType, kind = pcall(function() return obj.type end)
    return 'record=' .. (okId and tostring(id or '?') or '?')
        .. ' | type=' .. (okType and tostring(kind or '?') or '?')
end

local function aimedItem()
    local from, direction, diagnostic = cameraRay()
    if not from then return nil, diagnostic end
    local maxDistance = math.max(50.0, number(cfg.maxGrabDistance, 1800.0))
    local to = from + direction * maxDistance
    local ok, result = pcall(nearby.castRenderingRay, from, to, { ignore = self.object })
    if not ok then return nil, 'rendering-ray-error | error=' .. tostring(result) end
    if not result then return nil, 'rendering-ray-unavailable' end
    if not result.hitObject then
        local diagnostic = result.hit == true and 'rendering-ray-unmapped-hit' or 'rendering-ray-miss'
        local okDistance, distance = pcall(function()
            return result.hitPos and (result.hitPos - from):length()
        end)
        if okDistance and distance then diagnostic = diagnostic .. string.format(' | hitDistance=%.1f', distance) end
        return nil, diagnostic .. string.format(' | range=%.1f', maxDistance)
    end
    if not validObject(result.hitObject) then
        return nil, 'target-invalid | ' .. targetDiagnostic(result.hitObject)
    end
    if not isPortableItem(result.hitObject) then
        return nil, 'target-nonportable | ' .. targetDiagnostic(result.hitObject)
    end
    return result.hitObject
end

local function itemLabel(obj)
    if not obj then return '<nil>' end
    local ok, record = pcall(function() return obj.type.records[obj.recordId] end)
    if ok and record and tostring(record.name or '') ~= '' then return tostring(record.name) end
    return tostring(obj.recordId or obj.id or obj)
end

local function channelAnimationStart(prepared)
    local iface = I.RequiemChannelAnimation
    if not iface or type(iface.start) ~= 'function' then return false end
    local ok, result = pcall(iface.start, 'telekinesis', nil, prepared == true)
    if cfg.debugLogging == true and not ok then
        if requiemDebugEnabled() then print(TAG .. ' CHANNEL ANIMATION START ERROR | ' .. tostring(result)) end
    end
    return ok and result ~= false
end

local function channelAnimationStop(reason, finish)
    local iface = I.RequiemChannelAnimation
    if not iface or type(iface.stop) ~= 'function' then return false end
    local ok, result = pcall(iface.stop, reason or 'telekinesis-release', finish ~= false)
    if cfg.debugLogging == true and not ok then
        if requiemDebugEnabled() then print(TAG .. ' CHANNEL ANIMATION STOP ERROR | ' .. tostring(result)) end
    end
    return ok and result ~= false
end

local function channelAnimationPhase()
    local iface = I.RequiemChannelAnimation
    if not iface or type(iface.getPhase) ~= 'function' then return nil end
    local ok, phase = pcall(iface.getPhase)
    if not ok then return nil end
    return tostring(phase or '')
end

local function shouldEngagePull()
    if engaged then return true end
    if cfg.engageOnChannelHold == false then return true end

    local phase = channelAnimationPhase()
    if phase ~= nil then return phase == 'hold' end

    -- Compatibility fallback only; normal Requiem uses the animation phase.
    return windupElapsed >= math.max(0.0, number(cfg.fallbackEngageDelaySeconds, 0.34))
end

local function release(reason, finish)
    local source=activeCastSource
    local wasActive=active
    if target and validObject(target) then
        pcall(target.sendEvent, target, 'RequiemTelekinesisRelease', {
            culprit = self.object,
            reason = tostring(reason or 'release'),
        })
    end
    if active then
        channelAnimationStop(reason or 'telekinesis-release', finish~=false)
    end
    if cfg.debugLogging == true and active then
        if requiemDebugEnabled() then print(TAG .. ' RELEASE | reason=' .. tostring(reason or 'release') .. ' | target=' .. itemLabel(target)
            .. ' | engaged=' .. tostring(engaged)) end
    end
    active = false
    target = nil
    engaged = false
    windupElapsed = 0.0
    activeCastSource = nil
    itemPaidSeconds = 0.0
    -- The selected-source owner closes pending receipts/refunds through the
    -- existing controller; transferred running time remains spent.
    if wasActive and source and I.RequiemCastingController
        and type(I.RequiemCastingController.channelStopped)=='function' then
        I.RequiemCastingController.channelStopped(cfg.spellId,reason)
    end
end

local function begin(reason, source)
    if cfg.enabled == false then return false end
    if source and not itemProfile(source) then return false end
    if not source and currentMagicka() <= 0.001 then
        ui.showMessage(L('PhysicsTelekinesisNoMagickaMessage'))
        return false
    end

    local obj, diagnostic = aimedItem()
    if not obj then
        ui.showMessage(L('PhysicsTelekinesisNoTargetMessage'))
        if cfg.debugLogging == true then if requiemDebugEnabled() then print(TAG .. ' START FAILED | reason=' .. tostring(diagnostic)) end end
        return false
    end

    local prepaid=0
    if source then
        prepaid=paidTime(source)
        if not prepaid or prepaid<=0 then return false end
    end
    sequence = sequence + 1
    target = obj
    active = true
    engaged = false
    windupElapsed = 0.0
    physicsMissingShown = false
    activeCastSource=source and {kind=source.kind,token=source.token,recordId=source.recordId} or nil
    itemPaidSeconds=prepaid
    local animationStarted = channelAnimationStart(reason == 'channel-prepared')
    if source and not animationStarted then release('animation-unavailable');return false end

    if cfg.debugLogging == true then
        if requiemDebugEnabled() then print(string.format('%s ARMED | target=%s | record=%s | distance=%.1f | animationStarted=%s | waitingForHold=%s',
            TAG, itemLabel(obj), tostring(obj.recordId or '?'), (obj.position - self.position):length(),
            tostring(animationStarted), tostring(cfg.engageOnChannelHold ~= false))) end
    end
    return true
end

local function setExternalActive(value, reason, providerName, options)
    value = value == true
    local source=options and options.castSource
    if value and source and not itemProfile(source) then return false end
    if value and castingStatus.blocksSpell(self,source) then release('silence');return false end
    if value then
        if active then
            if not source and not activeCastSource or sameSource(source,activeCastSource) then return true end
            release('source-switch')
            if source and not itemProfile(source) then return false end
        end
        return begin(reason,source)
    end
    -- A delayed cancellation belongs only to its original selected source.
    if source and not sameSource(source,activeCastSource) then return false end
    release(reason)
    return true
end

local function pullPoint()
    local from, direction = cameraRay()
    if not from then return nil end
    return from
        + direction * math.max(50.0, number(cfg.holdDistance, 190.0))
        + util.vector3(0, 0, number(cfg.holdVerticalOffset, -18.0))
end

local function updateActive(dt)
    if not active then return end
    local profile=activeCastSource and itemProfile(activeCastSource)
    if activeCastSource then
        if not profile then release('item-source-changed');return end
        if cfg.enabled==false or (balance.magicCasting or {}).enabled==false then release('disabled');return end
        local animation=I.RequiemChannelAnimation
        local ok,animated=false,false
        if animation and type(animation.isActive)=='function' then ok,animated=pcall(animation.isActive) end
        if not ok or animated~=true then release('animation-interrupt');return end
    end
    if castingStatus.blocksSpell(self,activeCastSource) then release('silence');return end
    dt = math.max(0.0, number(dt, 0.0))
    windupElapsed = windupElapsed + dt

    if not objectIsInWorld(target) then
        release('target-invalid')
        return
    end

    local breakDistance = math.max(number(cfg.maxGrabDistance, 1800.0), number(cfg.breakDistance, 3000.0))
    local distance = (target.position - self.position):length()
    if distance > breakDistance then
        release('target-too-far')
        return
    end

    local firstPull=not engaged
    if firstPull then
        if not shouldEngagePull() then return end
        engaged = true
        if cfg.debugLogging == true then
            if requiemDebugEnabled() then print(string.format('%s ENGAGE | target=%s | after=%.3fs | animationPhase=%s',
                TAG, itemLabel(target), windupElapsed, tostring(channelAnimationPhase() or 'fallback-timer'))) end
        end
    end

    if activeCastSource then
        if itemPaidSeconds<=profile.chargeInterval then
            local paid=paidTime(activeCastSource)
            if not paid then release('item-payment-unavailable');return end
            itemPaidSeconds=itemPaidSeconds+paid
        end
        if itemPaidSeconds+0.000001<dt then release('item-unpaid');return end
        itemPaidSeconds=math.max(0,itemPaidSeconds-dt)
    else
        local rate=costRules.getChannelCost(cfg.spellId,math.max(0.0,number(cfg.magickaPerSecond,10.0)))
        if not rate then release('missing-cost'); return false end
        local cost=rate*dt
        if cost > 0.0 and not spendMagicka(cost) then
            ui.showMessage(L('PhysicsTelekinesisNoMagickaMessage'))
            release('no-magicka')
            return
        end
    end

    local point = pullPoint()
    if not point then
        release('camera-unavailable')
        return
    end

    local ok, err = pcall(target.sendEvent, target, 'RequiemTelekinesisPull', {
        targetPosition = point, token = sequence,
        culprit = self.object,
        dt = math.max(0.001, number(dt, 1 / 60)),
        followGain = math.max(0.1, number(cfg.followGain, 5.0)),
        damping = math.max(0.0, number(cfg.damping, 0.90)),
        response = math.max(0.01, number(cfg.response, 0.42)),
        maxPullSpeed = math.max(50.0, number(cfg.maxPullSpeed, 1500.0)),
        maxImpulse = math.max(10.0, number(cfg.maxImpulse, 1600.0)),
        massCompensationExponent = math.max(0.0, number(cfg.massCompensationExponent, 0.35)),
        minMassCompensation = math.max(0.01, number(cfg.minMassCompensation, 0.65)),
        maxMassCompensation = math.max(0.01, number(cfg.maxMassCompensation, 3.0)),
    })
    if not ok then
        if cfg.debugLogging == true then if requiemDebugEnabled() then print(TAG .. ' PULL EVENT ERROR | ' .. tostring(err)) end end
        release('event-error')
    elseif firstPull and I.RequiemMaintainedSelfBuff then
        I.RequiemMaintainedSelfBuff.onCast(cfg.spellId)
    end
end

local function onPhysicsMissing(data)
    if not active or not engaged or physicsMissingShown or type(data)~='table'
        or data.target~=target or data.token~=sequence then return end
    if activeCastSource and not itemProfile(activeCastSource) then release('item-source-changed');return end
    if castingStatus.blocksSpell(self,activeCastSource) then release('silence');return end
    physicsMissingShown = true
    local c=cfg.fallbackPlacement
    -- Actor facing, not an orbiting third-person camera: always within reach.
    local yaw=self.rotation:getYaw()
    local forward=util.vector3(math.sin(yaw),math.cos(yaw),0)
    local from=self.position+util.vector3(0,0,c.height)
    local point=from+forward*c.distance
    local ok,hit=pcall(nearby.castRay,from,point,{ignore=self})
    if not ok then
        ui.showMessage(L('PhysicsTelekinesisPlacementBlockedMessage'))
        release('fallback-ray-error');return
    end
    if hit and hit.hit and hit.hitPos then
        local distance=(hit.hitPos-from):length()-c.wallClearance
        if distance<c.minimumDistance then
            ui.showMessage(L('PhysicsTelekinesisPlacementBlockedMessage'))
            release('fallback-blocked');return
        end
        point=from+forward*distance
    end
    core.sendGlobalEvent('RequiemTelekinesisPlaceItem',{
        player=self.object,target=target,destination=point,
    })
    if requiemDebugEnabled() then print(TAG .. ' FALLBACK | teleport in front of player | target='..itemLabel(target)) end
    release('fallback-placed') -- one relocation, no continuing upkeep/hold
end

local function reset()
    sequence = sequence + 1
    release('reset',false)
    physicsMissingShown = false
end

local function onFrame(dt)
    if activeCastSource and (core.isWorldPaused() or (I.UI and I.UI.getMode and I.UI.getMode()~=nil)) then
        release('item-menu');return
    end
    if core.isWorldPaused() then return end
    updateActive(dt)
end

return {
    interfaceName = 'RequiemTelekinesis',
    interface = {
        version = 1,
        setExternalActive = setExternalActive,
        isActive = function() return active end,
        isEngaged = function() return engaged end,
        getTarget = function() return target end,
    },
    engineHandlers = {
        onInit = reset,
        onLoad = reset,
        onInactive = function() release('inactive') end,
        onFrame = onFrame,
    },
    eventHandlers = {
        RequiemTelekinesisPhysicsMissing = onPhysicsMissing,
    },
}
