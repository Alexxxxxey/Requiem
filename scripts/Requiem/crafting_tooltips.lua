---@omw-context player
-- Morrowind Requiem v0.90
-- Crafting Framework tooltip integration.
--
-- Requiem Smithing recipes replace Crafting Framework's native item-stat text
-- with the authoritative Requiem display values.  The native recipe UI
-- (name/preview/ingredients/requirements) remains owned by Crafting Framework.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local I = require('openmw.interfaces')
local types = require('openmw.types')

local armorWeightModel = require('scripts.Requiem.armor_weight')

local l10n = core.l10n('Requiem')
local registered = false
local fallbackLinesRegistered = false
local modifierRegistered = false
local registrationLogPrinted = false

local playerSelf = nil

local function getPlayerSelf()
    if playerSelf then return playerSelf end
    local ok, value = pcall(require, 'openmw.self')
    if ok then playerSelf = value end
    return playerSelf
end

local function round(value)
    value = tonumber(value) or 0.0
    return math.floor(value + 0.5)
end

local function formatRange(minValue, maxValue)
    local lo = round(minValue)
    local hi = round(maxValue)
    if lo == hi then
        return tostring(hi)
    end
    return string.format('%d–%d', lo, hi)
end

local function rangeIsPositive(range)
    if type(range) ~= 'table' then return false end
    return math.max(
        math.abs(tonumber(range.min) or 0.0),
        math.abs(tonumber(range.max) or 0.0)
    ) > 0.000001
end

local function formatPercentRange(range, allowZero, normalPowerPair)
    if type(range) ~= 'table' then
        return nil
    end
    if not allowZero and not rangeIsPositive(range) then
        return nil
    end
    local lo = round((tonumber(range.min) or 0.0) * 100.0)
    local hi = round((tonumber(range.max) or 0.0) * 100.0)
    if normalPowerPair then
        return string.format('%d%% / %d%%', lo, hi)
    end
    if lo == hi then
        return string.format('%d%%', hi)
    end
    return string.format('%d–%d%%', lo, hi)
end

local function formatWeight(value)
    value = tonumber(value) or 0.0
    local rounded = math.floor(value * 10.0 + 0.5) / 10.0
    if math.abs(rounded - math.floor(rounded + 0.5)) < 0.001 then
        return tostring(math.floor(rounded + 0.5))
    end
    return string.format('%.1f', rounded)
end

local function formatArmor(value)
    value = tonumber(value) or 0.0
    return string.format('%.1f', math.floor(value * 10.0 + 0.5) / 10.0)
end

local function isRequiemSmithingRecipe(recipe)
    return recipe
        and recipe.profession == 'Requiem Smithing'
        and type(recipe.userData) == 'table'
        and recipe.userData.requiemKnowledge ~= nil
end

local function getRecordId(ctx)
    local record = ctx and ctx.record
    if record and record.id then
        return record.id
    end
    local item = ctx and ctx.item
    if item and item.recordId then
        return item.recordId
    end
    return nil
end

local function getWeaponStats(recipe, ctx)
    if not isRequiemSmithingRecipe(recipe) then
        return nil
    end
    if not I.Combat or not I.Combat.getRequiemWeaponDisplayStats then
        return nil
    end

    local id = getRecordId(ctx)
    if not id then
        return nil
    end

    local okRecord, record = pcall(types.Weapon.record, id)
    if not okRecord or not record then
        return nil
    end

    local actor = getPlayerSelf()
    if not actor then return nil end

    local okStats, stats = pcall(
        I.Combat.getRequiemWeaponDisplayStats,
        id,
        actor
    )
    if not okStats then
        return nil
    end
    return stats
end

local function getArmorStats(recipe, ctx)
    if not isRequiemSmithingRecipe(recipe) then
        return nil
    end
    if not I.Combat or not I.Combat.getRequiemArmorDisplayStats then
        return nil
    end

    local id = getRecordId(ctx)
    if not id then
        return nil
    end

    local okRecord, record = pcall(types.Armor.record, id)
    if not okRecord or not record then
        return nil
    end

    local actor = getPlayerSelf()
    if not actor then return nil end

    local okStats, stats = pcall(
        I.Combat.getRequiemArmorDisplayStats,
        id,
        actor
    )
    if not okStats or not stats then
        return nil
    end

    local okWeight, weight = pcall(
        armorWeightModel.getPreviewBreakdown,
        actor,
        id
    )
    if okWeight then
        stats.weight = weight
    end

    return stats
end

local function appendMeleeApLines(lines, ap)
    if type(ap) ~= 'table' then return end

    local entries = {
        chop = { range = ap.chop, key = 'requiemApChop' },
        slash = { range = ap.slash, key = 'requiemApSlash' },
        thrust = { range = ap.thrust, key = 'requiemApThrust' },
    }

    local entry = entries[ap.penetratingAttack]
    if not entry then return end

    -- Always expose the weapon family's canonical penetrating direction.
    -- A character with no AP source therefore sees e.g.
    -- "Armor Penetration — Thrust: 0%" instead of no guidance at all.
    local value = formatPercentRange(entry.range, true, true) or '0% / 0%'
    lines[#lines + 1] = l10n(entry.key) .. ': ' .. value
end

local function buildWeaponLines(stats)
    if not stats then return nil end

    local lines = { l10n('requiemStatsHeader') }

    if stats.mode == 'melee' and type(stats.directionalDamage) == 'table' then
        local d = stats.directionalDamage
        if d.chop then
            lines[#lines + 1] = l10n('requiemDamageChop') .. ': '
                .. tostring(round(d.chop.normal)) .. ' / ' .. tostring(round(d.chop.power))
        end
        if d.slash then
            lines[#lines + 1] = l10n('requiemDamageSlash') .. ': '
                .. tostring(round(d.slash.normal)) .. ' / ' .. tostring(round(d.slash.power))
        end
        if d.thrust then
            lines[#lines + 1] = l10n('requiemDamageThrust') .. ': '
                .. tostring(round(d.thrust.normal)) .. ' / ' .. tostring(round(d.thrust.power))
        end
        appendMeleeApLines(lines, stats.armorPenetration)
    else
        lines[#lines + 1] = l10n('requiemDamage') .. ': '
            .. formatRange(stats.minDamage, stats.maxDamage)

        local ap = stats.armorPenetration
        local value = formatPercentRange(ap)
        if value then
            lines[#lines + 1] = l10n('requiemArmorPenetration') .. ': ' .. value
        end
    end

    if stats.logicalWeight ~= nil then
        lines[#lines + 1] = l10n('requiemWeight') .. ': '
            .. formatWeight(stats.logicalWeight)
    end
    if stats.logicalReach ~= nil and tonumber(stats.logicalReach) ~= nil then
        lines[#lines + 1] = l10n('requiemReach') .. ': '
            .. formatWeight(stats.logicalReach)
    end

    return lines
end

local function buildArmorLines(stats)
    if not stats then return nil end

    local lines = { l10n('requiemStatsHeader') }
    lines[#lines + 1] = l10n('requiemArmorRating') .. ': '
        .. formatArmor(stats.fullConditionArmorRating)

    local weight = stats.weight
    if weight and weight.effectiveWeight ~= nil then
        lines[#lines + 1] = l10n('requiemEffectiveWeight') .. ': '
            .. formatWeight(weight.effectiveWeight)
    end

    return lines
end

local function buildStatLines(recipe, ctx)
    local weapon = getWeaponStats(recipe, ctx)
    if weapon then return buildWeaponLines(weapon) end

    local armor = getArmorStats(recipe, ctx)
    if armor then return buildArmorLines(armor) end

    return nil
end

local ui = require('openmw.ui')

-- Crafting Framework 5.0 builds the native item-info rows directly into
-- ctx.flex.content, then invokes tooltip modifiers before returning the layout.
-- textElement/statTextElement in the modifier context are *functions*, not
-- references to the rows they previously created.  The reliable integration is
-- therefore to rebuild ctx.flex.content and omit only the native stat rows.
local filterLogBudget = 12

local function trim(text)
    if type(text) ~= 'string' then return nil end
    return (text:gsub('^%s+', ''):gsub('%s+$', ''))
end

local function safeGMST(id)
    local ok, value = pcall(core.getGMST, id)
    if ok and type(value) == 'string' and value ~= '' then return value end
    return nil
end

local function buildNativeLabelSet()
    local ids = {
        'sCondition', 'sUses', 'sQuality', 'sArmorRating',
        'sAttack', 'sChop', 'sSlash', 'sThrust', 'sEnchanting',
        'sRange', 'sAttributeSpeed', 'sWeight', 'sValue',
    }
    local set = {}
    for _, id in ipairs(ids) do
        local label = safeGMST(id)
        if label then
            set[trim(label .. ':')] = true
            set[trim(label)] = true
        end
    end
    return set
end

local function childText(layout)
    if type(layout) ~= 'table' or type(layout.props) ~= 'table' then return nil end
    return trim(layout.props.text)
end

local function nativeStatRow(layout, nativeLabels)
    if type(layout) ~= 'table' or not layout.content then return false end
    -- statTextElement() in CF 5.0 creates a horizontal Flex whose first child
    -- is the localized label (e.g. "Chop: ") and second child is the value.
    local first = layout.content[1]
    local label = childText(first)
    return label ~= nil and nativeLabels[label] == true
end

local function nativeWeaponTypeLine(layout, ctx)
    if type(layout) ~= 'table' then return false end
    local text = childText(layout)
    if not text or text == '' then return false end
    local info = ctx and ctx.info
    local weaponData = info and info.weaponData
    local typeName = weaponData and trim(weaponData.typeName)
    return typeName ~= nil and typeName ~= '' and text == typeName
end

local function filterNativeStats(recipe, ctx)
    if not isRequiemSmithingRecipe(recipe) or not ctx or not ctx.flex then return end
    local content = ctx.flex.content
    if not content then return end

    local nativeLabels = buildNativeLabelSet()
    local filtered = ui.content({})
    local removed = 0
    local removedLabels = {}

    for i = 1, #content do
        local child = content[i]
        local remove = false
        if nativeStatRow(child, nativeLabels) then
            remove = true
            local label = childText(child.content and child.content[1]) or '?'
            removedLabels[#removedLabels + 1] = label
        elseif nativeWeaponTypeLine(child, ctx) then
            remove = true
            removedLabels[#removedLabels + 1] = childText(child) or 'weaponType'
        end

        if remove then
            removed = removed + 1
        else
            filtered:add(child)
        end
    end

    -- ctx.flex is the exact layout table used by ui_descriptionTooltip before
    -- it returns to ui_craftingWindow.lua.  Replace its content in-place.
    ctx.flex.content = filtered

    -- ui_descriptionTooltip's root contains only this flex. Rebuild root.content
    -- from the modified layout as well, so the returned tree cannot retain a
    -- pre-filter copy produced by ui.content:add().
    if ctx.root then
        local rootContent = ui.content({})
        rootContent:add(ctx.flex)
        ctx.root.content = rootContent
    end

    if filterLogBudget > 0 then
        filterLogBudget = filterLogBudget - 1
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:CraftingTooltip] v0.90 FILTER | id=%s | removed=%d | rows=%s',
            tostring(getRecordId(ctx) or '?'),
            removed,
            table.concat(removedLabels, ', ')
        )) end
    end
end

local function registerModifier()
    if modifierRegistered then return true end
    if not I.CraftingFramework
        or type(I.CraftingFramework.registerTooltipModifier) ~= 'function'
    then
        return false
    end

    I.CraftingFramework.registerTooltipModifier {
        id = 'requiem_stats_replace_native',
        priority = 9900,
        func = function(recipe, ctx)
            -- CF 5.0 invokes this after its native rows and after registered
            -- tooltip lines, but before the layout is returned/rendered.
            if not buildStatLines(recipe, ctx) then return end
            filterNativeStats(recipe, ctx)
        end,
    }

    modifierRegistered = true
    return true
end

-- Authoritative Requiem tooltip lines. They are registered on every supported
-- Crafting Framework build. CF 5.0 then removes only its native stat element
-- via registerTooltipModifier, leaving these line elements intact.
local function registerLine(id, priority, func)
    I.CraftingFramework.registerTooltipLine {
        id = id,
        priority = priority,
        func = func,
    }
end

local function registerFallbackLines()
    if fallbackLinesRegistered then return true end
    if not I.CraftingFramework
        or type(I.CraftingFramework.registerTooltipLine) ~= 'function'
    then
        return false
    end

    registerLine('requiem_stats_header', 9000, function(recipe, ctx)
        if getWeaponStats(recipe, ctx) or getArmorStats(recipe, ctx) then
            return l10n('requiemStatsHeader')
        end
    end)

    registerLine('requiem_weapon_damage_chop', 9010, function(recipe, ctx)
        local stats = getWeaponStats(recipe, ctx)
        local d = stats and stats.mode == 'melee' and stats.directionalDamage
        d = d and d.chop
        if not d then return nil end
        return l10n('requiemDamageChop') .. ': '
            .. tostring(round(d.normal)) .. ' / ' .. tostring(round(d.power))
    end)

    registerLine('requiem_weapon_damage_slash', 9011, function(recipe, ctx)
        local stats = getWeaponStats(recipe, ctx)
        local d = stats and stats.mode == 'melee' and stats.directionalDamage
        d = d and d.slash
        if not d then return nil end
        return l10n('requiemDamageSlash') .. ': '
            .. tostring(round(d.normal)) .. ' / ' .. tostring(round(d.power))
    end)

    registerLine('requiem_weapon_damage_thrust', 9012, function(recipe, ctx)
        local stats = getWeaponStats(recipe, ctx)
        local d = stats and stats.mode == 'melee' and stats.directionalDamage
        d = d and d.thrust
        if not d then return nil end
        return l10n('requiemDamageThrust') .. ': '
            .. tostring(round(d.normal)) .. ' / ' .. tostring(round(d.power))
    end)

    registerLine('requiem_weapon_ranged_damage', 9015, function(recipe, ctx)
        local stats = getWeaponStats(recipe, ctx)
        if not stats or stats.mode == 'melee' then return nil end
        return l10n('requiemDamage') .. ': '
            .. formatRange(stats.minDamage, stats.maxDamage)
    end)

    registerLine('requiem_weapon_ap_chop', 9020, function(recipe, ctx)
        local stats = getWeaponStats(recipe, ctx)
        local ap = stats and stats.armorPenetration
        if not ap or ap.penetratingAttack ~= 'chop' then return nil end
        local value = formatPercentRange(ap.chop, true, true) or '0% / 0%'
        return l10n('requiemApChop') .. ': ' .. value
    end)

    registerLine('requiem_weapon_ap_slash', 9030, function(recipe, ctx)
        local stats = getWeaponStats(recipe, ctx)
        local ap = stats and stats.armorPenetration
        if not ap or ap.penetratingAttack ~= 'slash' then return nil end
        local value = formatPercentRange(ap.slash, true, true) or '0% / 0%'
        return l10n('requiemApSlash') .. ': ' .. value
    end)

    registerLine('requiem_weapon_ap_thrust', 9040, function(recipe, ctx)
        local stats = getWeaponStats(recipe, ctx)
        local ap = stats and stats.armorPenetration
        if not ap or ap.penetratingAttack ~= 'thrust' then return nil end
        local value = formatPercentRange(ap.thrust, true, true) or '0% / 0%'
        return l10n('requiemApThrust') .. ': ' .. value
    end)

    registerLine('requiem_weapon_ap_ranged', 9050, function(recipe, ctx)
        local stats = getWeaponStats(recipe, ctx)
        local ap = stats and stats.armorPenetration
        if type(ap) ~= 'table' or ap.chop or ap.slash or ap.thrust then
            return nil
        end
        local value = formatPercentRange(ap)
        if not value then return nil end
        return l10n('requiemArmorPenetration') .. ': ' .. value
    end)

    registerLine('requiem_weapon_weight', 9055, function(recipe, ctx)
        local stats = getWeaponStats(recipe, ctx)
        if not stats or stats.logicalWeight == nil then return nil end
        return l10n('requiemWeight') .. ': ' .. formatWeight(stats.logicalWeight)
    end)

    registerLine('requiem_weapon_reach', 9056, function(recipe, ctx)
        local stats = getWeaponStats(recipe, ctx)
        if not stats or stats.logicalReach == nil then return nil end
        return l10n('requiemReach') .. ': ' .. formatWeight(stats.logicalReach)
    end)

    registerLine('requiem_armor_rating', 9060, function(recipe, ctx)
        local stats = getArmorStats(recipe, ctx)
        if not stats then return nil end
        return l10n('requiemArmorRating') .. ': '
            .. formatArmor(stats.fullConditionArmorRating)
    end)

    registerLine('requiem_armor_effective_weight', 9070, function(recipe, ctx)
        local stats = getArmorStats(recipe, ctx)
        local weight = stats and stats.weight
        if not weight or weight.effectiveWeight == nil then return nil end
        return l10n('requiemEffectiveWeight') .. ': '
            .. formatWeight(weight.effectiveWeight)
    end)

    fallbackLinesRegistered = true
    return true
end

local function register()
    if not I.CraftingFramework then return false end

    -- Requiem lines are always registered. On Crafting Framework 5.0 the
    -- modifier rebuilds the result tooltip flex without CF's native item-stat
    -- rows after those lines have been built. Older CF builds simply keep the
    -- appended Requiem lines.
    local fallbackOk = registerFallbackLines()
    local modifierOk = registerModifier()

    registered = modifierOk or fallbackOk
    if registered and not registrationLogPrinted then
        registrationLogPrinted = true
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:Crafting] Requiem-only stat tooltips registered | modifier=%s fallbackLines=%s',
            tostring(modifierOk), tostring(fallbackOk)
        )) end
    end
    return registered
end

return {
    register = register,
}
