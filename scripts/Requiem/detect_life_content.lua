---@omw-context load
-- Morrowind Requiem v0.96z81fq
-- Detection family: passive/toggle effects + maintained Mysticism spell selectors.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local content = require('openmw.content')
local balance = require('scripts.Requiem.balance_config')
local L = core.l10n('Requiem')

local function registerEffect(effectId, template, nameKey, descriptionKey, tag, appliedOnce)
    if not template then
        if requiemDebugEnabled() then print(string.format('[Requiem:%s] CONTENT SKIPPED | no template', tag)) end
        return false
    end
    content.magicEffects.records[effectId] = {
        template = template,
        name = L(nameKey), description = L(descriptionKey), baseCost = 1.0,
        school = 'mysticism', harmful = false,
        hasAttribute = false, hasSkill = false, hasDuration = false, hasMagnitude = true,
        isAppliedOnce = appliedOnce == true, nonRecastable = false, casterLinked = false,
        unreflectable = true, onSelf = true, onTouch = false, onTarget = false,
        allowsSpellmaking = false, allowsEnchanting = false,
    }
    return true
end

local function registerDetector(def)
    local passiveId = tostring(def.effectId)
    local channelId = tostring(def.channelEffectId)
    if not registerEffect(passiveId, def.template, def.nameKey, def.descriptionKey, def.tag, false) then return end
    registerEffect(channelId, def.template, def.nameKey, def.descriptionKey, def.tag .. 'Channel', true)
    local range = math.max(1.0, tonumber(def.rangeFeet) or 150.0)
    local upkeep = math.max(0.0, tonumber(def.magickaPerSecond) or 3.0)
    content.spells.records[tostring(def.spellId)] = {
        name = L(def.nameKey), type = content.spells.TYPE.Spell,
        cost = math.max(0, math.floor(upkeep + 0.5)), starterSpellFlag = false,
        isAutocalc = false, alwaysSucceedFlag = true,
        effects = {{ id = channelId, range = content.RANGE.Self, duration = 0, magnitudeMin = range, magnitudeMax = range }},
    }
    if requiemDebugEnabled() then print(string.format('[Requiem:%s] CONTENT READY | spell=%s | passiveEffect=%s | channelEffect=%s | range=%.1fft | upkeep=%.1f/s | school=Mysticism',
        def.tag, tostring(def.spellId), passiveId, channelId, range, upkeep)) end
end

local life = balance.detectLife or {}
if life.enabled ~= false then
    registerDetector({
        tag='DetectLife', effectId=life.effectId or 'requiem_detect_life', channelEffectId=life.channelEffectId or 'requiem_detect_life_channel',
        spellId=life.spellId or 'requiem_detect_life_spell', rangeFeet=life.rangeFeet, magickaPerSecond=life.magickaPerSecond,
        template=content.magicEffects.records.detectanimal or content.magicEffects.records.detectenchantment or content.magicEffects.records.nighteye,
        nameKey='DetectLifeEffectName', descriptionKey='DetectLifeEffectDescription',
    })
end

local obj = balance.detectObjects or {}
if obj.enabled ~= false then
    local key, ench, cont = obj.key or {}, obj.enchantment or {}, obj.container or {}
    registerDetector({ tag='DetectKey', effectId=key.effectId or 'requiem_detect_key', channelEffectId=key.channelEffectId or 'requiem_detect_key_channel', spellId=key.spellId or 'requiem_detect_key_spell', rangeFeet=key.rangeFeet, magickaPerSecond=key.magickaPerSecond,
        template=content.magicEffects.records.detectkey or content.magicEffects.records.detectenchantment or content.magicEffects.records.nighteye,
        nameKey='DetectKeyEffectName', descriptionKey='DetectKeyEffectDescription' })
    registerDetector({ tag='DetectEnchantment', effectId=ench.effectId or 'requiem_detect_enchantment', channelEffectId=ench.channelEffectId or 'requiem_detect_enchantment_channel', spellId=ench.spellId or 'requiem_detect_enchantment_spell', rangeFeet=ench.rangeFeet, magickaPerSecond=ench.magickaPerSecond,
        template=content.magicEffects.records.detectenchantment or content.magicEffects.records.detectkey or content.magicEffects.records.nighteye,
        nameKey='DetectEnchantmentEffectName', descriptionKey='DetectEnchantmentEffectDescription' })
    registerDetector({ tag='DetectContainer', effectId=cont.effectId or 'requiem_detect_container', channelEffectId=cont.channelEffectId or 'requiem_detect_container_channel', spellId=cont.spellId or 'requiem_detect_container_spell', rangeFeet=cont.rangeFeet, magickaPerSecond=cont.magickaPerSecond,
        template=content.magicEffects.records.detectkey or content.magicEffects.records.detectenchantment or content.magicEffects.records.nighteye,
        nameKey='DetectContainerEffectName', descriptionKey='DetectContainerEffectDescription' })
end

for _,def in pairs(balance.detection.spells) do
    registerDetector({tag='Detect'..def.key,effectId=def.effectId,channelEffectId=def.channelEffectId,
        spellId=def.spellId,rangeFeet=def.rangeFeet,magickaPerSecond=def.upkeep,
        template=content.magicEffects.records.detectanimal or content.magicEffects.records.detectkey,
        nameKey='Detect'..def.key..'EffectName',descriptionKey='SpellDetect'..def.key..'Description'})
end
return {}
