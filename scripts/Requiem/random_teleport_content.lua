---@omw-context load
-- Morrowind Requiem v0.96z81fk
-- Random Teleport / Случайный телепорт.
-- The custom effect is only a short-lived trigger marker. PLAYER chooses a
-- reachable navmesh destination; GLOBAL performs the actual teleport.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local content = require('openmw.content')
local balance = require('scripts.Requiem.balance_config')

local cfg = balance.randomTeleport or {}
local L = core.l10n('Requiem')
local TAG = '[Requiem:RandomTeleport]'

if cfg.enabled ~= false then
    local spellId = tostring(cfg.spellId or 'requiem_random_teleport')
    local effectId = tostring(cfg.effectId or 'requiem_random_teleport_effect')
    local template = content.magicEffects.records.recall
        or content.magicEffects.records.mark
        or content.magicEffects.records.almsiviintervention
        or content.magicEffects.records.nighteye

    if not template then
        if requiemDebugEnabled() then print(TAG .. ' CONTENT SKIPPED | no suitable Mysticism template') end
    else
        content.magicEffects.records[effectId] = {
            template = template,
            name = L('RandomTeleportEffectName'),
            description = L('RandomTeleportEffectDescription'),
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
            name = L('RandomTeleportSpellName'),
            type = content.spells.TYPE.Spell,
            cost = math.max(0, math.floor((tonumber(cfg.spellCost) or 45) + 0.5)),
            starterSpellFlag = false,
            isAutocalc = false,
            -- Prototype/test build: guarantee execution so destination logic is
            -- what is being tested. Cast-chance balancing can be enabled later.
            alwaysSucceedFlag = true,
            effects = {{
                id = effectId,
                range = content.RANGE.Self,
                duration = math.max(1, math.floor((tonumber(cfg.triggerDurationSeconds) or 1) + 0.5)),
                magnitudeMin = 1,
                magnitudeMax = 1,
            }},
        }

        if requiemDebugEnabled() then print(string.format(
            '%s CONTENT READY | spell=%s | school=Mysticism | cost=%d | range=%.0f..%.0f units | walkOnly=%s',
            TAG, spellId, math.max(0, math.floor((tonumber(cfg.spellCost) or 45) + 0.5)),
            math.max(0, tonumber(cfg.minDistance) or 1500),
            math.max(0, tonumber(cfg.maxDistance) or 3200),
            tostring(cfg.walkOnly ~= false)
        )) end
    end
end

return {}
