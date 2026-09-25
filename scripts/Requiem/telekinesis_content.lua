---@omw-context load
-- Morrowind Requiem v0.96z81fn
-- Physics Telekinesis selector spell. Gameplay is implemented by PLAYER +
-- item-local scripts while the OSSC Quick Cast key is held.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local content = require('openmw.content')
local balance = require('scripts.Requiem.balance_config')

local cfg = balance.telekinesis or {}
local L = core.l10n('Requiem')
local TAG = '[Requiem:Telekinesis]'

if cfg.enabled ~= false then
    local spellId = tostring(cfg.spellId or 'requiem_telekinesis')
    local effectId = tostring(cfg.effectId or 'requiem_telekinesis_pull')
    local template = content.magicEffects.records.telekinesis
        or content.magicEffects.records.recall
        or content.magicEffects.records.mark

    if not template then
        if requiemDebugEnabled() then print(TAG .. ' CONTENT SKIPPED | no Telekinesis/Mysticism template') end
    else
        local rangeFeet = math.max(1.0, (tonumber(cfg.maxGrabDistance) or 1800.0) / 22.1)
        local upkeep = math.max(0.0, tonumber(cfg.magickaPerSecond) or 10.0)

        content.magicEffects.records[effectId] = {
            template = template,
            name = L('PhysicsTelekinesisEffectName'),
            description = L('PhysicsTelekinesisEffectDescription'),
            baseCost = 1.0,
            school = 'mysticism',
            harmful = false,
            hasAttribute = false,
            hasSkill = false,
            hasDuration = false,
            hasMagnitude = true,
            isAppliedOnce = true,
            nonRecastable = true,
            casterLinked = false,
            unreflectable = true,
            onSelf = true,
            onTouch = false,
            onTarget = false,
            allowsSpellmaking = false,
            allowsEnchanting = false,
        }

        content.spells.records[spellId] = {
            name = L('PhysicsTelekinesisSpellName'),
            type = content.spells.TYPE.Spell,
            cost = math.max(0, math.floor(upkeep + 0.5)),
            starterSpellFlag = false,
            isAutocalc = false,
            alwaysSucceedFlag = true,
            effects = {{
                id = effectId,
                range = content.RANGE.Self,
                duration = 0,
                magnitudeMin = rangeFeet,
                magnitudeMax = rangeFeet,
            }},
        }

        if requiemDebugEnabled() then print(string.format(
            '%s CONTENT READY | spell=%s | school=Mysticism | range=%.0f units (%.1fft) | upkeep=%.1f/s | physics=LuaPhysics',
            TAG, spellId, tonumber(cfg.maxGrabDistance) or 1800.0, rangeFeet, upkeep
        )) end
    end
end

return {}
