---@omw-context player
-- Morrowind Requiem v0.96z81hp3d
-- Magic Window Extender 1.3.3 integration.
--
-- Uses MWE's public API only:
--   * I.MagicWindow.overrideLineBuilder('SPELL', ...)
--   * I.MagicWindow.Tooltips.registerModifier(TooltipType.SPELL, ...)
--
-- Curated Requiem spells display their explicit rank + Requiem final cost in
-- the spell list and receive a Requiem cost breakdown in the tooltip. Other
-- spells are left completely untouched.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local I = require('openmw.interfaces')
local ui = require('openmw.ui')
local util = require('openmw.util')
local self = require('openmw.self')
local types = require('openmw.types')
local abilityCatalog = require('scripts.Requiem.ability_catalog')
local spellCatalog = require('scripts.Requiem.spell_catalog')
local conjurationDuration = require('scripts.Requiem.conjuration_duration')
local balance = require('scripts.Requiem.balance_config')

local NPC = types.NPC

local l10n = core.l10n('Requiem')

local INSTALL_RETRY_SECONDS = 0.25
local installed = false
local retryTimer = 0.0

local rankL10nKeys = {
    novice = 'MagicRankNovice',
    apprentice = 'MagicRankApprentice',
    adept = 'MagicRankAdept',
    expert = 'MagicRankExpert',
    master = 'MagicRankMaster',
}

local function number(value, fallback)
    value = tonumber(value)
    if value == nil then return fallback or 0.0 end
    return value
end

local function rankLabel(rank)
    local key = rankL10nKeys[string.lower(tostring(rank or ''))]
    if not key then return tostring(rank or '?') end
    return l10n(key)
end

local function rounded(value)
    return tostring(util.round(number(value, 0.0)))
end

local function percentFromMultiplier(multiplier)
    multiplier = number(multiplier, 1.0)
    return math.max(0.0, (1.0 - multiplier) * 100.0)
end

local function breakdown(spellId)
    local costApi = I.RequiemMagicCost
    if not costApi or type(costApi.getCostBreakdown) ~= 'function' then return nil end
    local ok, result = pcall(costApi.getCostBreakdown, spellId)
    if not ok or type(result) ~= 'table' then return nil end
    return result
end

local function summonDurationPreview(spellId)
    local conj = I.RequiemConjuration
    if not conj or type(conj.getDurationPreview) ~= 'function' then return nil end
    local ok, result = pcall(conj.getDurationPreview, spellId)
    if not ok or type(result) ~= 'table' then return nil end
    return result
end

-- Bound weapons/armor use hidden runtime marker spells for their real duration.
-- The public spell record intentionally keeps the base duration, so MWE's native
-- effect line would otherwise remain stuck at 120 seconds after a duration perk.
local function perkActive(perkId)
    local api = I.RequiemPerks
    if not api or type(api.isActive) ~= 'function' then return false end
    local ok, result = pcall(api.isActive, perkId)
    return ok and result == true
end

local function playerConjurationBaseSkill()
    local ok, skill = pcall(function() return NPC.stats.skills.conjuration(self) end)
    if not ok or not skill then return 0 end
    return math.max(0, math.min(100, number(skill.base, 0.0)))
end

local function boundDurationPreview(spellId)
    local meta = spellCatalog.get(spellId)
    if not meta or meta.implemented == false then return nil end
    local isWeapon = spellCatalog.hasTag(meta, 'boundWeapon')
    local isArmor = spellCatalog.hasTag(meta, 'boundArmor')
    local isShield = spellCatalog.hasTag(meta, 'boundShield')
    if not isWeapon and not isArmor and not isShield then return nil end

    local spellCfg = ((((balance.magic or {}).conjuration or {}).spells or {})[meta.id] or {})
    local baseDuration = math.max(1, number(spellCfg.duration, 120.0))
    local duration = baseDuration
    local skill = playerConjurationBaseSkill()

    if isWeapon and perkActive('requiem.conjuration.mystic_binding') then
        duration = conjurationDuration.boundDuration(baseDuration, skill)
    elseif isArmor and perkActive('requiem.conjuration.mystic_maelstrom') then
        duration = conjurationDuration.boundArmorDuration(baseDuration, skill)
    elseif isShield and perkActive('requiem.conjuration.mystic_maelstrom') then
        duration = conjurationDuration.boundShieldDuration(baseDuration, skill)
    end

    return {
        baseDuration = baseDuration,
        normalDuration = duration,
        kind = isWeapon and 'boundWeapon' or (isShield and 'boundShield' or 'boundArmor'),
    }
end

local function secondsLabel(value)
    return l10n('MagicWindowSecondsShort', { seconds = rounded(value) })
end

local function textLine(MagicWindow, name, text, color)
    return {
        name = name,
        template = MagicWindow.Templates.BASE.textNormal,
        props = {
            text = text,
            textColor = color,
        },
    }
end

local function intervalV(MagicWindow, amount)
    local base = MagicWindow.Templates.BASE
    if base and type(base.intervalV) == 'function' then
        return base.intervalV(amount)
    end
    return {
        type = ui.TYPE.Flex,
        props = { size = util.vector2(0, amount or 4) },
    }
end

local function findNamedLayout(layout, wanted)
    if type(layout) ~= 'table' then return nil end
    if layout.name == wanted then return layout end
    if layout.content then
        for _, child in pairs(layout.content) do
            local found = findNamedLayout(child, wanted)
            if found then return found end
        end
    end
    return nil
end

local function insertBeforeEffects(tooltip, layout)
    tooltip.content = tooltip.content or ui.content {}
    local insertAt = #tooltip.content + 1
    for index, child in ipairs(tooltip.content) do
        if type(child) == 'table' and child.name == 'effects' then
            insertAt = index
            break
        end
    end
    table.insert(tooltip.content, insertAt, layout)
end

-- Requiem summon spells are executed by our own Conjuration controller.
-- Their native spell record still carries the original summon effect/duration
-- solely as metadata, so MWE's stock effect line would show stale values
-- (for example "60 sec") after perk-based duration scaling.  Hide that
-- redundant native block only for profiled Requiem summons; our live duration
-- lines above remain authoritative.
local function removeNativeEffectsBlock(tooltip)
    if type(tooltip) ~= 'table' or not tooltip.content then return false end
    for index = #tooltip.content, 1, -1 do
        local child = tooltip.content[index]
        if type(child) == 'table' and child.name == 'effects' then
            table.remove(tooltip.content, index)
            return true
        end
    end
    return false
end

local function abilityCooldownLabel(def)
    local seconds = math.max(0.0, number(def and def.cooldownSeconds, 0.0))
    if seconds <= 0.001 then return l10n('AbilityWindowNoCooldown') end
    local roundedTenths = math.floor(seconds * 10 + 0.5) / 10
    return l10n('AbilityWindowCooldown', { seconds = tostring(roundedTenths) })
end

local function makeAbilityTooltipModifier(MagicWindow)
    return function(spellId, layout)
        local def = abilityCatalog.getBySpellId(spellId)
        if not def then return nil end
        local tooltip = findNamedLayout(layout, 'tooltip')
        if not tooltip then return nil end
        local colors = (MagicWindow.Constants and MagicWindow.Constants.Colors) or {}
        local normalColor = colors.DEFAULT
        local positiveColor = colors.POSITIVE or normalColor
        local lines = {
            textLine(MagicWindow, 'requiemAbilityType', l10n('AbilityWindowTypeLabel'), positiveColor),
            textLine(MagicWindow, 'requiemAbilityActivation', l10n('AbilityWindowActivationLabel') .. ': ' .. l10n('AbilityWindowActivationValue'), normalColor),
            textLine(MagicWindow, 'requiemAbilityMagicka', l10n('AbilityWindowMagickaLabel') .. ': ' .. l10n('AbilityWindowMagickaValue'), normalColor),
            textLine(MagicWindow, 'requiemAbilityCooldown', abilityCooldownLabel(def), normalColor),
        }
        local block = {
            name = 'requiemAbilityInfo',
            type = ui.TYPE.Flex,
            props = { arrange = ui.ALIGNMENT.Start },
            content = ui.content(lines),
        }
        insertBeforeEffects(tooltip, intervalV(MagicWindow, 4))
        insertBeforeEffects(tooltip, block)
        insertBeforeEffects(tooltip, intervalV(MagicWindow, 4))
        return nil
    end
end

local function makeTooltipModifier(MagicWindow)
    return function(spellId, layout)
        local b = breakdown(spellId)
        if not b then return nil end

        local tooltip = findNamedLayout(layout, 'tooltip')
        if not tooltip then return nil end

        local C = MagicWindow.Constants
        local colors = C and C.Colors or {}
        local normalColor = colors.DEFAULT
        local positiveColor = colors.POSITIVE or normalColor

        local lines = {
            textLine(
                MagicWindow,
                'requiemRank',
                l10n('MagicWindowRankLabel') .. ': ' .. rankLabel(b.rank),
                positiveColor
            ),
            textLine(
                MagicWindow,
                'requiemFinalCost',
                l10n('MagicWindowFinalCostLabel') .. ': ' .. rounded(b.finalCost),
                positiveColor
            ),
        }

        local durationInfo = summonDurationPreview(spellId)
        local boundDurationInfo = boundDurationPreview(spellId)
        if durationInfo then
            lines[#lines + 1] = textLine(
                MagicWindow,
                'requiemSummonDuration',
                l10n('MagicWindowSummonDurationLabel') .. ': ' .. secondsLabel(durationInfo.normalDuration),
                positiveColor
            )
            if durationInfo.empoweredAvailable == true and number(durationInfo.empoweredDuration, 0.0) > 0.0 then
                lines[#lines + 1] = textLine(
                    MagicWindow,
                    'requiemSummonEmpoweredDuration',
                    l10n('MagicWindowSummonEmpoweredDurationLabel') .. ': ' .. secondsLabel(durationInfo.empoweredDuration),
                    positiveColor
                )
            end
        elseif boundDurationInfo then
            lines[#lines + 1] = textLine(
                MagicWindow,
                'requiemBoundDuration',
                l10n('MagicWindowBoundDurationLabel') .. ': ' .. secondsLabel(boundDurationInfo.normalDuration),
                positiveColor
            )
        end

        if math.abs(number(b.finalCost, 0.0) - number(b.baseCost, 0.0)) > 0.01 then
            lines[#lines + 1] = textLine(
                MagicWindow,
                'requiemBaseCost',
                l10n('MagicWindowBaseCostLabel') .. ': ' .. rounded(b.baseCost),
                normalColor
            )
        end

        if b.masteryActive == true and number(b.masteryMultiplier, 1.0) < 0.9999 then
            lines[#lines + 1] = textLine(
                MagicWindow,
                'requiemMasteryCost',
                l10n('MagicWindowMasteryDiscountLabel') .. ': -' .. rounded(percentFromMultiplier(b.masteryMultiplier)) .. '%',
                positiveColor
            )
        end

        if number(b.intelligenceReductionPercent, 0.0) > 0.01 then
            lines[#lines + 1] = textLine(
                MagicWindow,
                'requiemIntelligenceCost',
                l10n('MagicWindowIntelligenceDiscountLabel') .. ': -' .. rounded(b.intelligenceReductionPercent) .. '%',
                positiveColor
            )
        end

        if number(b.armorMassPenaltyPercent, 0.0) > 0.01 then
            lines[#lines + 1] = textLine(
                MagicWindow,
                'requiemArmorMassCost',
                l10n('MagicWindowArmorMassModifierLabel') .. ': +' .. rounded(b.armorMassPenaltyPercent) .. '%',
                normalColor
            )
        end

        if number(b.armorTierPenaltyPercent, 0.0) > 0.01 then
            lines[#lines + 1] = textLine(
                MagicWindow,
                'requiemArmorTierCost',
                l10n('MagicWindowArmorTierModifierLabel') .. ': +' .. rounded(b.armorTierPenaltyPercent) .. '%',
                normalColor
            )
        end

        if b.battleMagePerkActive == true then
            if b.battleMageSetQualified == true and number(b.battleMageMultiplier, 1.0) < 0.9999 then
                lines[#lines + 1] = textLine(
                    MagicWindow,
                    'requiemBattleMageCost',
                    l10n('MagicWindowBattleMageDiscountActive', {
                        percent = rounded(percentFromMultiplier(b.battleMageMultiplier)),
                        pieces = math.floor(number(b.armoredBodyPieces, 0) + 0.5),
                        total = math.floor(number(b.armoredBodyTotalSlots, 8) + 0.5),
                    }),
                    positiveColor
                )
            else
                lines[#lines + 1] = textLine(
                    MagicWindow,
                    'requiemBattleMageCostInactive',
                    l10n('MagicWindowBattleMageDiscountInactive', {
                        pieces = math.floor(number(b.armoredBodyPieces, 0) + 0.5),
                        total = math.floor(number(b.armoredBodyTotalSlots, 8) + 0.5),
                        required = math.floor(number(b.battleMageRequiredPieces, 7) + 0.5),
                    }),
                    normalColor
                )
            end
        end

        local block = {
            name = 'requiemSpellInfo',
            type = ui.TYPE.Flex,
            props = { arrange = ui.ALIGNMENT.Start },
            content = ui.content(lines),
        }

        insertBeforeEffects(tooltip, intervalV(MagicWindow, 4))
        insertBeforeEffects(tooltip, block)
        insertBeforeEffects(tooltip, intervalV(MagicWindow, 4))

        if durationInfo or boundDurationInfo then
            removeNativeEffectsBlock(tooltip)
        end

        return nil -- in-place modification, as documented by MWE 1.3.3
    end
end



local function customPercentEffectIds()
    local ids = {}
    local effects = (((balance.pureBonuses or {}).effects) or {})
    for _, def in pairs(effects) do
        if type(def) == 'table' and def.id and tostring(def.unit or '') == 'percent' then
            ids[#ids + 1] = string.lower(tostring(def.id))
        end
    end
    table.sort(ids)
    return ids
end

local function findPercentMagnitudeType(MagicWindow)
    local types = (((MagicWindow.Constants or {}).Magic or {}).MagnitudeDisplayType)
    if type(types) ~= 'table' then return nil, 'MagnitudeDisplayType table missing' end

    for _, key in ipairs({ 'PERCENTAGE', 'PERCENT', 'Percentage', 'Percent' }) do
        if types[key] ~= nil then return types[key], key end
    end
    for key, value in pairs(types) do
        if string.find(string.lower(tostring(key)), 'percent', 1, true) then
            return value, tostring(key)
        end
    end
    return nil, 'percentage enum not found'
end

-- Keep percentage-unit handling deliberately local to MWE's own spell/effect
-- list. Native/OpenMW tooltips, BuffTimers, chargen and other Requiem UIs are
-- left untouched and may continue to display custom magnitudes as points.
local function registerPercentEffectsForMweList(MagicWindow)
    if type(MagicWindow.Spells) ~= 'table'
        or type(MagicWindow.Spells.registerEffect) ~= 'function'
    then
        return 0, 'MWE Spells.registerEffect unavailable'
    end

    local magnitudeType, magnitudeKey = findPercentMagnitudeType(MagicWindow)
    if magnitudeType == nil then return 0, magnitudeKey end

    local registered = 0
    for _, effectId in ipairs(customPercentEffectIds()) do
        local okRecord, record = pcall(function()
            return core.magic.effects.records[effectId]
        end)
        if okRecord and record then
            local definition = {
                id = effectId,
                icon = record.icon,
                name = record.name,
                school = record.school,
                hasDuration = record.hasDuration,
                hasMagnitude = record.hasMagnitude,
                isAppliedOnce = record.isAppliedOnce,
                magnitudeType = magnitudeType,
            }
            local okRegister, err = pcall(MagicWindow.Spells.registerEffect, definition)
            if okRegister then
                registered = registered + 1
            else
                if requiemDebugEnabled() then print('[Requiem:MWE] percent list registration failed | id=' .. tostring(effectId) .. ' | ' .. tostring(err)) end
            end
        end
    end

    return registered, magnitudeKey
end

local function install()
    if installed then return true end

    local MagicWindow = I.MagicWindow
    local costApi = I.RequiemMagicCost
    if not MagicWindow or not costApi then return false end
    if type(MagicWindow.overrideLineBuilder) ~= 'function'
        or type(MagicWindow.setDirty) ~= 'function'
        or type(MagicWindow.LineBuilders) ~= 'table'
        or type(MagicWindow.LineBuilders.SPELL) ~= 'function'
        or type(MagicWindow.Tooltips) ~= 'table'
        or type(MagicWindow.Tooltips.registerModifier) ~= 'function'
        or type(MagicWindow.Constants) ~= 'table'
    then
        if requiemDebugEnabled() then print('[Requiem:MWE] Interface present but required MWE 1.3.3 API members are unavailable; integration disabled safely') end
        installed = true
        return true
    end

    local baseSpellBuilder = MagicWindow.LineBuilders.SPELL

    MagicWindow.overrideLineBuilder('SPELL', function(spellId, editMode)
        local line = baseSpellBuilder(spellId, editMode)
        if type(line) ~= 'table' then return line end

        local ability = abilityCatalog.getBySpellId(spellId)
        if ability then
            line.value = function()
                return { string = ' ' .. l10n('AbilityWindowTypeLabel') .. ' | ' .. abilityCooldownLabel(ability) }
            end
            return line
        end

        local b = breakdown(spellId)
        if not b then return line end

        line.value = function()
            local live = breakdown(spellId)
            if not live then
                return { string = '' }
            end
            local durationInfo = summonDurationPreview(spellId) or boundDurationPreview(spellId)
            local durationSuffix = ''
            if durationInfo then
                durationSuffix = ' | ' .. secondsLabel(durationInfo.normalDuration)
            end
            return {
                string = ' ' .. rankLabel(live.rank) .. ' | ' .. rounded(live.finalCost) .. durationSuffix,
            }
        end

        return line
    end)

    local percentRegistered, percentMagnitudeKey = registerPercentEffectsForMweList(MagicWindow)
    if percentRegistered == 0 then
        if requiemDebugEnabled() then print('[Requiem:MWE] WARNING | percent list metadata unavailable | reason=' .. tostring(percentMagnitudeKey)) end
    end

    MagicWindow.Tooltips.registerModifier(
        MagicWindow.Constants.TooltipType.SPELL,
        'Requiem.AbilityInfo',
        makeAbilityTooltipModifier(MagicWindow)
    )

    MagicWindow.Tooltips.registerModifier(
        MagicWindow.Constants.TooltipType.SPELL,
        'Requiem.SpellRankAndCost',
        makeTooltipModifier(MagicWindow)
    )

    MagicWindow.setDirty()
    installed = true

    if requiemDebugEnabled() then print('[Requiem:MWE] v0.96z81hp3d integrated | Rank/Cost + abilities | percent unit only in MWE list | effectMetadata=' .. tostring(percentRegistered) .. ' | magnitudeType=' .. tostring(percentMagnitudeKey)) end
    return true
end

local function onUpdate(dt)
    if installed then return end
    retryTimer = retryTimer + math.max(0.0, number(dt, 0.0))
    if retryTimer < INSTALL_RETRY_SECONDS then return end
    retryTimer = 0.0
    install()
end

if requiemDebugEnabled() then print('[Requiem:MWE] v0.96z81hp3d bridge armed | waiting for I.MagicWindow + I.RequiemMagicCost') end

return {
    engineHandlers = {
        onUpdate = onUpdate,
    },
}
