---@omw-context load
-- Morrowind Requiem v0.96z81fp
-- Aimed Teleport / Направленный телепорт.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local content = require('openmw.content')
local balance = require('scripts.Requiem.balance_config')

local cfg = balance.aimedTeleport or {}
local L = core.l10n('Requiem')
local TAG = '[Requiem:AimedTeleport]'

if cfg.enabled ~= false then
    local spellId = tostring(cfg.spellId or 'requiem_aimed_teleport')
    local effectId = tostring(cfg.effectId or 'requiem_aimed_teleport_effect')
    local template = content.magicEffects.records.recall
        or content.magicEffects.records.mark
        or content.magicEffects.records.almsiviintervention
        or content.magicEffects.records.nighteye

    if not template then
        if requiemDebugEnabled() then print(TAG .. ' CONTENT SKIPPED | no suitable Mysticism template') end
    else
        content.magicEffects.records[effectId] = {
            template = template,
            name = L('AimedTeleportEffectName'),
            description = L('AimedTeleportEffectDescription'),
            baseCost = 1.0,
            school = 'mysticism',
            harmful = false,
            hasAttribute = false,
            hasSkill = false,
            hasDuration = true,
            hasMagnitude = false,
            isAppliedOnce = false,
            nonRecastable = false,
            casterLinked = false,
            unreflectable = true,
            onSelf = true,
            onTouch = false,
            onTarget = false,
            allowsSpellmaking = false,
            allowsEnchanting = false,
        }

        content.spells.records[spellId] = {
            name = L('AimedTeleportSpellName'),
            type = content.spells.TYPE.Spell,
            cost = math.max(0, math.floor((tonumber(cfg.spellCost) or 55) + 0.5)),
            starterSpellFlag = false,
            isAutocalc = false,
            alwaysSucceedFlag = true, -- prototype: test destination logic first
            effects = {{
                id = effectId,
                range = content.RANGE.Self,
                duration = math.max(1, math.floor((tonumber(cfg.triggerDurationSeconds) or 1) + 0.5)),
                magnitudeMin = 1,
                magnitudeMax = 1,
            }},
        }

        if requiemDebugEnabled() then print(string.format(
            '%s CONTENT READY | spell=%s | school=Mysticism | cost=%d | maxDistance=%.0f units | walkOnly=%s',
            TAG, spellId,
            math.max(0, math.floor((tonumber(cfg.spellCost) or 55) + 0.5)),
            math.max(0, tonumber(cfg.maxDistance) or 20000.0),
            tostring(cfg.walkOnly ~= false)
        )) end
    end
end

return {}
