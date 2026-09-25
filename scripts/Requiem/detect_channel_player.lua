---@omw-context player
-- Morrowind Requiem v0.96z81fq
-- Maintained Detect Life / Keys / Enchantments / Containers.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local I = require('openmw.interfaces')
local self = require('openmw.self')
local types = require('openmw.types')
local ui = require('openmw.ui')
local balance = require('scripts.Requiem.balance_config')

local Actor = types.Actor
local TAG = '[Requiem:DetectChannel]'
local L = core.l10n('Requiem')
local life = balance.detectLife or {}
local objects = balance.detectObjects or {}

local providers = {
    life = { spellId=life.spellId or 'requiem_detect_life_spell', effectId=life.channelEffectId or 'requiem_detect_life_channel', magnitude=life.rangeFeet or 150, upkeep=life.magickaPerSecond or 4, name='life' },
    key = { spellId=(objects.key or {}).spellId or 'requiem_detect_key_spell', effectId=(objects.key or {}).channelEffectId or 'requiem_detect_key_channel', magnitude=(objects.key or {}).rangeFeet or 150, upkeep=(objects.key or {}).magickaPerSecond or 3, name='key' },
    enchantment = { spellId=(objects.enchantment or {}).spellId or 'requiem_detect_enchantment_spell', effectId=(objects.enchantment or {}).channelEffectId or 'requiem_detect_enchantment_channel', magnitude=(objects.enchantment or {}).rangeFeet or 150, upkeep=(objects.enchantment or {}).magickaPerSecond or 4, name='enchantment' },
    container = { spellId=(objects.container or {}).spellId or 'requiem_detect_container_spell', effectId=(objects.container or {}).channelEffectId or 'requiem_detect_container_channel', magnitude=(objects.container or {}).rangeFeet or 150, upkeep=(objects.container or {}).magickaPerSecond or 3, name='container' },
}

local activeProvider = nil
local requested = false
local applied = 0.0

local function number(v, fallback) v=tonumber(v); if v==nil then return fallback or 0 end; return v end

local function modifyEffect(effectId, delta)
    local effects = Actor.activeEffects(self)
    if not effects then return false end
    local ok, err = pcall(function() effects:modify(delta, effectId) end)
    if not ok then if requiemDebugEnabled() then print(TAG .. ' EFFECT ERROR | ' .. tostring(err)) end; return false end
    return true
end

local function clearDedicatedEffects()
    local effects = Actor.activeEffects(self)
    if not effects then return end
    for _, p in pairs(providers) do
        local ok, effect = pcall(function() return effects:getEffect(p.effectId) end)
        local mag = ok and effect and math.max(0, number(effect.magnitude,0)) or 0
        if mag > 0 then pcall(function() effects:modify(-mag, p.effectId) end) end
    end
    applied = 0
end

local function animationStart()
    return I.RequiemChannelAnimation and type(I.RequiemChannelAnimation.start)=='function' and pcall(I.RequiemChannelAnimation.start,'detect')
end
local function animationStop(reason, finish)
    if I.RequiemChannelAnimation and type(I.RequiemChannelAnimation.stop)=='function' then pcall(I.RequiemChannelAnimation.stop,reason or 'detect-stop',finish~=false) end
end

local function stop(reason)
    if activeProvider and applied > 0 then modifyEffect(activeProvider.effectId, -applied) end
    if activeProvider then animationStop(reason or 'release', true) end
    if activeProvider and (life.debugLogging==true or objects.debugLogging==true) then if requiemDebugEnabled() then print(TAG .. ' STOP | provider='..activeProvider.name..' | reason='..tostring(reason)) end end
    activeProvider=nil; applied=0; requested=false
end

local function start(providerName, reason)
    local p=providers[providerName]
    if not p then return false end
    if activeProvider then stop('provider-switch') end
    local stat=Actor.stats.dynamic.magicka(self)
    if not stat or number(stat.current,0)<=0.001 then ui.showMessage(L('DetectChannelNoMagickaMessage')); return false end
    local mag=math.max(1,number(p.magnitude,150))
    if not modifyEffect(p.effectId,mag) then return false end
    activeProvider=p; applied=mag; requested=true
    animationStart()
    if life.debugLogging==true or objects.debugLogging==true then if requiemDebugEnabled() then print(string.format('%s START | provider=%s | range=%.1fft | upkeep=%.1f/s | reason=%s',TAG,p.name,mag,number(p.upkeep,0),tostring(reason))) end end
    return true
end

local function setExternalActive(value, reason, providerName)
    if value==true then requested=true; return start(tostring(providerName or ''),reason) end
    requested=false
    if activeProvider then stop(reason or 'release') end
    return true
end

local function onUpdate(dt)
    if core.isWorldPaused() or not activeProvider then return end
    local stat=Actor.stats.dynamic.magicka(self)
    if not stat then stop('missing-magicka'); return end
    local cost=math.max(0,number(activeProvider.upkeep,0))*math.max(0,number(dt,0))
    local current=math.max(0,number(stat.current,0))
    if cost>0 and current<=cost+0.0001 then stat.current=0; ui.showMessage(L('DetectChannelNoMagickaMessage')); stop('no-magicka'); return end
    stat.current=current-cost
end

local function reset()
    if activeProvider then animationStop('reset',false) end
    clearDedicatedEffects(); activeProvider=nil; requested=false; applied=0
end

return {
    interfaceName='RequiemDetectChannel',
    interface={version=1,setExternalActive=setExternalActive,isActive=function() return activeProvider~=nil end,getProvider=function() return activeProvider and activeProvider.name or nil end},
    engineHandlers={onInit=reset,onLoad=reset,onInactive=reset,onUpdate=onUpdate},
}
