---@omw-context load
-- Morrowind Requiem: Requiem-owned Ward/Mirror content.
print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local content = require('openmw.content')
local core = require('openmw.core')
local balance = require('scripts.Requiem.balance_config')
local cfg = balance.reflectChannel or {}
local testCfg = cfg.testBootstrap or {}
local wardCfg = type(cfg.wardPower) == 'table' and cfg.wardPower or {}
local L = core.l10n('Requiem')

local function onContentFilesLoaded()
    if cfg.enabled == false then return end
    local selector = tostring(cfg.selectorSpellId or 'requiem_shalidors_mirror')
    local reflectEffect = tostring(cfg.reflectEffectId or 'requiem_reflect_ward_power')
    local wardSpellCfg = type(cfg.wardSpell) == 'table' and cfg.wardSpell or {}
    local wardSelector = tostring(wardSpellCfg.selectorSpellId or 'requiem_arcane_ward_1')
    local wardEffect = tostring(wardSpellCfg.wardEffectId or 'requiem_arcane_ward_power')
    local bolt = tostring(cfg.testBoltSpellId or 'requiem_reflect_channel_test_bolt')

    local strength = math.max(1.0, tonumber(wardCfg.maxPower) or 200.0)
    local wardTemplate = content.magicEffects.records.fortifymagicka
    if not wardTemplate then
        error('[Requiem:ReflectChannel] no template MagicEffect available for Ward Power')
    end

    -- Display/runtime authority for the maintained barrier. The magnitude of
    -- this effect is the maximum WardPower pool. The global runtime reads the
    -- same magnitude from the spell record, so the number shown in the Magic
    -- window can never silently diverge from the amount the barrier can absorb.
    content.magicEffects.records[reflectEffect] = {
        template = wardTemplate,
        name = L('ReflectWardPowerEffectName'),
        description = L('ReflectWardPowerEffectDescription'),
        baseCost = 0.1,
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

    content.spells.records[selector] = {
        name = L('ShalidorsMirrorSpellName'),
        type = content.spells.TYPE.Spell,
        cost = 0,
        starterSpellFlag = false,
        isAutocalc = false,
        alwaysSucceedFlag = true,
        effects = {{
            id = reflectEffect, range = content.RANGE.Self,
            duration = 0, magnitudeMin = strength, magnitudeMax = strength,
        }},
    }

    if wardSpellCfg.enabled ~= false then
        local wardStrength = math.max(1.0, tonumber(wardSpellCfg.maxPower) or 20.0)
        content.magicEffects.records[wardEffect] = {
            template = wardTemplate,
            name = L('ArcaneWardPowerEffectName'),
            description = L('ArcaneWardPowerEffectDescription'),
            baseCost = 0.1,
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

        content.spells.records[wardSelector] = {
            name = L('ArcaneWardSpellName'),
            type = content.spells.TYPE.Spell,
            cost = 0,
            starterSpellFlag = false,
            isAutocalc = false,
            alwaysSucceedFlag = true,
            effects = {{
                id = wardEffect, range = content.RANGE.Self,
                duration = 0, magnitudeMin = wardStrength, magnitudeMax = wardStrength,
            }},
        }
    end

    local testHealthDamage = math.max(0, tonumber(testCfg.testBoltHealthDamage) or 5)
    local testSecondaryPower = math.max(0, tonumber(testCfg.testBoltSecondaryPower) or 75)
    content.spells.records[bolt] = {
        name = L('ReflectChannelTestBoltName'),
        type = content.spells.TYPE.Spell,
        cost = 0,
        starterSpellFlag = false,
        isAutocalc = false,
        alwaysSucceedFlag = true,
        effects = {
            {
                id = 'firedamage', range = content.RANGE.Target,
                duration = 1, magnitudeMin = testHealthDamage, magnitudeMax = testHealthDamage, area = 0,
            },
            {
                -- WardPower test component: contributes magnitude without
                -- instantly killing the spawned test caster when reflected.
                id = 'damagefatigue', range = content.RANGE.Target,
                duration = 1, magnitudeMin = testSecondaryPower, magnitudeMax = testSecondaryPower, area = 0,
            },
        },
    }

    local second=cfg.wardSpell2
    content.spells.records[second.selectorSpellId]={
        name=L('WardIISpellName'),type=content.spells.TYPE.Spell,cost=0,starterSpellFlag=false,
        isAutocalc=false,alwaysSucceedFlag=true,
        effects={{id=wardEffect,range=content.RANGE.Self,duration=0,magnitudeMin=second.maxPower,magnitudeMax=second.maxPower}},
    }

    if requiemDebugEnabled() then print(string.format('[Requiem:ReflectChannel] CONTENT READY | Mirror=%s %.1fWP | Ward=%s %.1fWP physDR=%.0f%% | school=Mysticism | testBolt=%s | nativeReflect=false',
        selector, strength, wardSelector, math.max(1.0, tonumber(wardSpellCfg.maxPower) or 20.0),
        math.max(0.0, tonumber(wardSpellCfg.physicalDamageReductionPercent) or 50.0),
        bolt)) end
end

return { engineHandlers = { onContentFilesLoaded = onContentFilesLoaded } }
