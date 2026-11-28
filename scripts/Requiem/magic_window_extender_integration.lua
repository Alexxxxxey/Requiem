---@omw-context player
-- Morrowind Requiem v0.96z81hp3d
-- Magic Window Extender 1.3.3 integration.
--
-- Uses MWE's public API only:
--   * I.MagicWindow.overrideLineBuilder('SPELL', ...)
--   * I.MagicWindow.Tooltips.registerModifier(TooltipType.SPELL, ...)
--   * I.MagicWindow.Spells.registerSpell(...) for Cloak display/filter metadata
--   * I.MagicWindow.trackStat(...) for a scroll-only magic-item list
--
-- Curated Requiem spells display their explicit rank + Requiem final cost in
-- the spell list and receive a Requiem cost breakdown in the tooltip. Other
-- spells are left completely untouched.

local magicIcons=require('scripts.Requiem.magic_icons')
local print = require('scripts.Requiem.debug_log').print
local requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local I = require('openmw.interfaces')
local ui = require('openmw.ui')
local util = require('openmw.util')
local self = require('openmw.self')
local types = require('openmw.types')
local abilityCatalog = require('scripts.Requiem.ability_catalog')
local spellCatalog = require('scripts.Requiem.spell_catalog')
local knock = require('scripts.Requiem.knock')
local conjurationDuration = require('scripts.Requiem.conjuration_duration')
local balance = require('scripts.Requiem.balance_config')
local channelScrollRules = require('scripts.Requiem.channel_scroll_rules')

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
    if not key then return l10n('SpellRankUnassigned') end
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
    if costApi and type(costApi.getCostBreakdown) == 'function' then
        local ok, result = pcall(costApi.getCostBreakdown, spellId)
        if ok and type(result) == 'table' then return result end
    end
    local meta = require('scripts.Requiem.spell_presentation').get(spellId)
    local record = meta and core.magic.spells.records[spellId]
    if not record then return nil end
    -- Legacy costs remain native. Never apply catalog discounts just for UI.
    return {school=meta.school, rank=meta.rank, finalCost=record.cost, baseCost=record.cost, legacy=true}
end

local alterationPerks = require('scripts.Requiem.alteration_perks')
local function hasAlterationPerk(id)
    local p = I.RequiemActorPerks or I.RequiemPerks
    return p and p.isActive and p.isActive(id) == true
end

local function channelPreview(spellId)
    local api = I.RequiemDetectChannel
    return api and api.getPreview and api.getPreview(spellId) or nil
end

local function summonDurationPreview(spellId, castSource)
    local conj = I.RequiemConjuration
    if not conj or type(conj.getDurationPreview) ~= 'function' then return nil end
    local ok, result = pcall(conj.getDurationPreview, spellId, castSource)
    if not ok or type(result) ~= 'table' then return nil end
    return result
end

local function mageArmorDurationPreview(spellId)
    local api = I.RequiemCastingController
    if not api or type(api.getMageArmorDurationPreview) ~= 'function' then return nil end
    return api.getMageArmorDurationPreview(spellId)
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

-- Normal casting quotes for the sortable personal spell book. Keep the
-- underlying number separate from units. Some channel owners quote two rates.
local function listCost(record, meta)
    local id = record.id
    if meta and meta.lifetime=='maintained' then
        local upkeep=require('scripts.Requiem.illusion_rules').preview(self,id,false,perkActive)
        if upkeep then return upkeep.upkeep,true end
    end
    if meta and (meta.concentration or meta.lifetime=='channelled') then
        local preview=channelPreview(id)
        if preview then return preview.upkeep or preview.outOfCombat,true,preview.combat end
        if meta.ward then
            local owner=I.RequiemReflectChannel
            local normal=owner and owner.getPreview and owner.getPreview(id,false)
            return normal and normal.upkeep,true
        end
        if meta.upkeep then return require('scripts.Requiem.magic_cost_rules').getChannelCost(id,meta.upkeep),true end
        return nil
    end
    local quote=meta and breakdown(id)
    return quote and quote.finalCost or record.cost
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
    -- Our Magic window, shop and starting spells consume plain localized fields.
    -- Only the optional adapter needs to wrap those fields in external templates.
    if not MagicWindow then return {name = name, text = text} end
    return {
        name = name,
        template = MagicWindow.Templates.BASE.textNormal,
        props = {
            text = require('scripts.Requiem.spell_presentation').wrap(text),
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
        if layout and not tooltip then return nil end
        local colors = (MagicWindow and MagicWindow.Constants and MagicWindow.Constants.Colors) or {}
        local normalColor = colors.DEFAULT
        local positiveColor = colors.POSITIVE or normalColor
        local lines = {
            textLine(MagicWindow, 'requiemAbilityType', l10n('AbilityWindowTypeLabel'), positiveColor),
            textLine(MagicWindow, 'requiemAbilityActivation', l10n('AbilityWindowActivationLabel') .. ': ' .. l10n('AbilityWindowActivationValue'), normalColor),
            textLine(MagicWindow, 'requiemAbilityMagicka', l10n('AbilityWindowMagickaLabel') .. ': ' .. l10n('AbilityWindowMagickaValue'), normalColor),
            textLine(MagicWindow, 'requiemAbilityCooldown', abilityCooldownLabel(def), normalColor),
        }
        if def.id == 'mystic_dodge' then
            lines[#lines+1]=textLine(MagicWindow,'requiemSpatialCooldown',l10n('SpatialTeleportCooldownTooltip',{
                seconds=require('scripts.Requiem.spatial_teleport_rules').cooldown()}),normalColor)
        end
        if not layout then
            if def.descriptionKey then
                table.insert(lines, 2, {name='requiemDescription', text=l10n(def.descriptionKey)})
            end
            return lines
        end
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
    local restorationPerks=require('scripts.Requiem.restoration_perks')
    local function quantity(value)
        return (string.format('%.2f',number(value,0)):gsub('0+$',''):gsub('%.$',''))
    end
    return function(spellId, layout)
        local b = breakdown(spellId)
        if not b then return nil end

        local tooltip = findNamedLayout(layout, 'tooltip')
        if layout and not tooltip then return nil end

        local C = MagicWindow and MagicWindow.Constants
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
                l10n(b.legacy and 'MagicWindowBaseCostLabel' or 'MagicWindowFinalCostLabel') .. ': ' .. rounded(b.finalCost),
                positiveColor
            ),
        }

        local presentation = require('scripts.Requiem.spell_presentation').get(spellId)
        local illusionRules=require('scripts.Requiem.illusion_rules')
        local maintained=illusionRules.preview(self,spellId,false,perkActive)
        if maintained then
            local def=illusionRules.definition(spellId)
            local prefix=def.tooltipPrefix
            lines[#lines+1]=textLine(MagicWindow,prefix..'Normal',
                l10n(def.normalMechanicsKey,{
                    magnitude=maintained.magnitude,rate=quantity(maintained.upkeep)}),normalColor)
            if def.canEmpower~=false and def.empoweredMechanicsKey then
                local empowered=illusionRules.preview(self,spellId,true,perkActive)
                lines[#lines+1]=textLine(MagicWindow,prefix..'Empowered',
                    l10n(def.empoweredMechanicsKey,{
                        magnitude=empowered.magnitude,rate=quantity(empowered.upkeep)}),positiveColor)
            end
            lines[#lines+1]=textLine(MagicWindow,'requiemIllusionFamilyScaling',
                l10n(def.scalingMechanicsKey,{
                    percent=quantity((1-maintained.familyMultiplier)*100)}),normalColor)
            if def.scopeMechanicsKey then
                lines[#lines+1]=textLine(MagicWindow,'requiemMaintainedScope',
                    l10n(def.scopeMechanicsKey,{
                        cap=quantity(balance.combat.avoidance.maxChance*100)}),normalColor)
            end
            lines[#lines+1]=textLine(MagicWindow,'requiemMaintainedExperience',
                l10n('IllusionMaintainedExperience'),normalColor)
        end
        local controlRules=require('scripts.Requiem.illusion_control_rules')
        local control=controlRules.preview(self,spellId,false,perkActive)
        if control then
            local def=controlRules.definition(spellId)
            local prefix=def.tooltipPrefix
            local empowered=controlRules.preview(self,spellId,true,true)
            lines[#lines+1]=textLine(MagicWindow,prefix..(def.durationScaling and 'Duration' or 'Power'),
                l10n(def.normalMechanicsKey,{power=quantity(control.power),
                    duration=quantity(control.durationSeconds)}),normalColor)
            lines[#lines+1]=textLine(MagicWindow,prefix..'Empowered',
                l10n(def.empoweredMechanicsKey,{power=quantity(empowered.power),
                    duration=quantity(empowered.durationSeconds)}),positiveColor)
            local mindFamily=def.family=='mind'
            local family=balance.perks.illusion[def.familyPerkKey] or {}
            lines[#lines+1]=textLine(MagicWindow,def.scalingMechanicsKey and prefix..'Scaling'
                    or (mindFamily and 'requiemMindScaling' or 'requiemEmotionScaling'),
                l10n(def.scalingMechanicsKey or (mindFamily and 'IllusionMindScalingMechanics'
                    or (def.durationScaling and 'IllusionEmotionDurationScalingMechanics'
                        or 'IllusionEmotionScalingMechanics')),{
                    percent=quantity((control.familyMultiplier-1)*100),
                    skill=quantity(number(family.scalingSkillCap,100))}),normalColor)
            lines[#lines+1]=textLine(MagicWindow,prefix..'Resistance',
                l10n(def.resistanceMechanicsKey),normalColor)
            if def.scopeMechanicsKey then
                lines[#lines+1]=textLine(MagicWindow,prefix..'Scope',
                    l10n(def.scopeMechanicsKey,{radius=quantity(def.radiusFeet)}),normalColor)
            end
            lines[#lines+1]=textLine(MagicWindow,prefix..'Experience',
                l10n(def.experienceMechanicsKey),normalColor)
        end
        if tooltip and balance.destructionCloaks.spells[spellId] then
            -- MWE calculates its stock school from the native multi-effect
            -- record. Requiem's explicit Destruction line below is the
            -- authoritative presentation for these Cloaks.
            for index = #tooltip.content, 1, -1 do
                local child = tooltip.content[index]
                if type(child) == 'table' and child.name == 'school' then
                    table.remove(tooltip.content, index)
                end
            end
        end
        local concentration = channelPreview(spellId)
        local restorationPower=restorationPerks.snapshot(self,perkActive)
        local legacyChannel = presentation and presentation.concentration
        local legacyUpkeep = presentation and presentation.upkeep
        if presentation and presentation.lifetime == 'channelled' and not concentration then
            lines[2] = textLine(MagicWindow, 'requiemChannelUpkeep', l10n('SpellUpkeepUnavailable'), normalColor)
        end
        if presentation and presentation.ward then
            local api=I.RequiemReflectChannel
            local rules=require('scripts.Requiem.ward_profiles')
            local normal=api and api.getPreview and api.getPreview(spellId,false) or rules.snapshot(spellId,0,false,false)
            local empowered=api and api.getPreview and api.getPreview(spellId,true) or rules.snapshot(spellId,0,false,true)
            if not (api and api.getPreview) then
                local costs=require('scripts.Requiem.magic_cost_rules')
                normal.upkeep=costs.getChannelCost(spellId,normal.upkeep)
                empowered.upkeep=costs.getChannelCost(spellId,empowered.upkeep)
            end
            legacyUpkeep=normal.upkeep
            lines[#lines+1]=textLine(MagicWindow,'requiemWardProfiles',l10n('WardProfilesMechanics',{
                power=normal.maxPower,dr=normal.physicalDR,empPower=empowered.maxPower,empDR=empowered.physicalDR,
                empUpkeep=empowered.upkeep,refund=normal.refundFraction*100,
            }),normalColor)
        end
        if legacyChannel and not presentation.ward then
            legacyUpkeep=require('scripts.Requiem.magic_cost_rules').getChannelCost(spellId,presentation.upkeep)
        end
        if legacyChannel then
            local available = type(legacyUpkeep) == 'number' and legacyUpkeep == legacyUpkeep
                and legacyUpkeep >= 0 and legacyUpkeep < math.huge
            local label = available and l10n('ChannelFlatUpkeep', {
                rate=string.format('%.2f', legacyUpkeep),
            }) or l10n('SpellUpkeepUnavailable')
            lines[2] = textLine(MagicWindow, 'requiemChannelUpkeep', label, positiveColor)
        end
        if concentration and concentration.upkeep then
            lines[2] = textLine(MagicWindow, 'requiemChannelUpkeep', l10n('ChannelFlatUpkeep', {
                rate=string.format('%.2f',concentration.upkeep),
            }), positiveColor)
            lines[#lines+1] = textLine(MagicWindow, 'requiemConcentration', l10n(concentration.mechanicsKey or 'WaterBreathingMechanics', {
                preparation=string.format('%.2f',concentration.preparation or 0),
                range=concentration.range,
                dps=restorationPerks.healingSpell(spellId)
                    and quantity((concentration.dps or 0)*restorationPower.healingMultiplier)
                    or concentration.dps,
                resource=concentration.resourceDps,
            }), normalColor)
            if concentration.secondaryKey then
                lines[#lines+1]=textLine(MagicWindow,'requiemStreamSecondary',l10n(concentration.secondaryKey,{
                    dps=concentration.burnDps,duration=concentration.burnDuration,
                    resource=concentration.resourceDps,empResource=concentration.empoweredResourceDps,
                }),normalColor)
            end
            if concentration.empoweredDps then
                lines[#lines+1]=textLine(MagicWindow,'requiemStreamEmpowered',l10n(
                    concentration.empoweredMechanicsKey or (concentration.expertHitscan and (concentration.resourceDps==0
                        and 'ExpertFireChannelEmpoweredMechanics'
                        or concentration.resourceEffect=='damagefatigue'
                            and 'ExpertFrostChannelEmpoweredMechanics'
                            or 'ExpertShockChannelEmpoweredMechanics')
                        or 'DestructionStreamEmpoweredMechanics'),{
                    dps=concentration.empoweredDps,
                    resource=concentration.empoweredResourceDps or 0,
                    rate=string.format('%.2f',concentration.empoweredUpkeep),
                }),normalColor)
            end
        elseif concentration then
            lines[2] = textLine(MagicWindow, 'requiemChannelUpkeep', l10n('ChannelUpkeep', {
                ooc=string.format('%.2f',concentration.outOfCombat), combat=string.format('%.2f',concentration.combat),
            }), positiveColor)
            lines[#lines+1] = textLine(MagicWindow, 'requiemConcentration', l10n(concentration.mechanicsKey or 'LevitationMechanics', {
                speed=string.format('%.1f',(concentration.speed or 0)*100), grace=concentration.grace,
            }), normalColor)
        end

        local restorationHealing=balance.restorationHealing
        if spellId==restorationHealing.healSelf2.spellId then
            local heal=restorationHealing.healSelf2
            lines[#lines+1]=textLine(MagicWindow,'requiemHealSelfInstant',
                l10n(heal.mechanicsKey,{health=quantity(heal.restoreHealth*restorationPower.healingMultiplier)}),normalColor)
        end
        for _,aura in pairs(restorationHealing) do
            if type(aura)=='table' and aura.family=='restorationHealingAura'
                and (spellId==aura.spellId or spellId==aura.touchSpellId) then
                local touch=spellId==aura.touchSpellId
                lines[#lines+1]=textLine(MagicWindow,'requiemHealingAura',
                    l10n(touch and aura.touchMechanicsKey or aura.mechanicsKey,{
                        rate=quantity(aura.healthPerSecond*restorationPower.healingMultiplier),
                        durationMinutes=aura.durationSeconds/60,
                        range=balance.magicCasting.touchRange,
                    }),normalColor)
                break
            end
        end
        if spellId == balance.restorationPoisonProtection.protection1.spellId then
            local protection=balance.restorationPoisonProtection.protection1
            lines[#lines+1]=textLine(MagicWindow,'requiemPoisonProtection',
                l10n('RestorationPoisonProtectionMechanics',{
                    bonus=protection.bonusPercent,durationMinutes=protection.durationSeconds/60,
                }),normalColor)
        end
        local poisonCure=balance.restorationPoisonCure
        if spellId==poisonCure.selfId or spellId==poisonCure.touchId then
            lines[#lines+1]=textLine(MagicWindow,'requiemCurePoison',
                l10n(spellId==poisonCure.touchId and 'RestorationCurePoisonTouchMechanics'
                    or 'RestorationCurePoisonSelfMechanics',
                    {range=balance.magicCasting.touchRange}),normalColor)
        end
        for _,cure in pairs(balance.restorationDiseaseCure) do
            if type(cure)=='table' and spellId==cure.touchId then
                lines[#lines+1]=textLine(MagicWindow,'requiemCureTouchRange',
                    l10n('RestorationCureTouchRange',{range=balance.magicCasting.touchRange}),
                    normalColor)
                break
            end
        end
        local sun=balance.restorationSun.spells[spellId]
        if sun then
            lines[#lines+1]=textLine(MagicWindow,'requiemSunDamage',
                l10n(sun.delivery=='explosion' and 'RestorationSunburstMechanics'
                    or 'RestorationSunfireMechanics',
                    {damage=quantity(sun.healthSun*restorationPerks.sunMultiplier(self,perkActive)),
                        radius=sun.radiusFeet or 0}),normalColor)
        end
        if restorationPerks.healingSpell(spellId) and restorationPower.respiteEnabled then
            lines[#lines+1]=textLine(MagicWindow,'requiemRestorationRespite',
                l10n('RestorationRespiteMechanics'),positiveColor)
        end
        if presentation and presentation.school=='restoration' and
            require('scripts.Requiem.spell_cast_profiles').empoweredDefinition(
                require('scripts.Requiem.spell_cast_profiles').get(spellId)) then
            lines[#lines+1]=textLine(MagicWindow,'requiemRestorationEmpowered',
                l10n('RestorationEmpoweredMechanics',{
                    magnitude=quantity(balance.restorationEmpowerment.magnitudeMultiplier),
                    cost=quantity(balance.restorationEmpowerment.magickaMultiplier),
                }),positiveColor)
        end

        local stabilityMeta = spellCatalog.get(spellId)
        if stabilityMeta and (stabilityMeta.lifetime == 'timed' or stabilityMeta.lifetime == 'channelled') then
            local mult = alterationPerks.multiplier(spellId, stabilityMeta.lifetime, hasAlterationPerk)
            if mult ~= 1 then
                lines[#lines+1]=textLine(MagicWindow,'requiemStability',l10n(
                    stabilityMeta.lifetime == 'timed' and 'StabilityDurationTooltip' or 'StabilityUpkeepTooltip',
                    {percent=math.floor(math.abs(mult-1)*100+.5)}),positiveColor)
            end
        end
        local durationInfo = summonDurationPreview(spellId)
        local boundDurationInfo = boundDurationPreview(spellId)
        local armorDurationInfo = mageArmorDurationPreview(spellId)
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

        if armorDurationInfo then
            local armorCfg = ((((balance.magic or {}).alteration or {}).spells or {})[spellId] or {})
            lines[#lines + 1] = textLine(MagicWindow, 'requiemArmorDuration',
                l10n('MagicWindowMageArmorDurationLabel') .. ': ' .. secondsLabel(armorDurationInfo.normalDuration), positiveColor)
            if armorDurationInfo.empoweredAvailable then
                lines[#lines + 1] = textLine(MagicWindow, 'requiemArmorEmpoweredDuration',
                    l10n('MagicWindowMageArmorEmpoweredDurationLabel') .. ': ' .. secondsLabel(armorDurationInfo.empoweredDuration), positiveColor)
            end
            lines[#lines + 1] = textLine(MagicWindow, 'requiemArmorBaseRating',
                l10n('MagicWindowMageArmorBaseRating', { value = armorCfg.armorRating or 0 }), positiveColor)
            if number(armorCfg.lessPhysicalDamagePercent, 0) > 0 then
                lines[#lines + 1] = textLine(MagicWindow, 'requiemArmorPhysicalReduction',
                    l10n('MagicWindowMageArmorPhysicalReduction', { percent = armorCfg.lessPhysicalDamagePercent }), positiveColor)
            end
        end

        if not concentration and not legacyChannel and not (presentation and presentation.lifetime == 'channelled') and math.abs(number(b.finalCost, 0.0) - number(b.baseCost, 0.0)) > 0.01 then
            lines[#lines + 1] = textLine(
                MagicWindow,
                'requiemBaseCost',
                l10n('MagicWindowBaseCostLabel') .. ': ' .. rounded(b.baseCost),
                normalColor
            )
        end

        if not legacyChannel and b.masteryActive == true and number(b.masteryMultiplier, 1.0) < 0.9999 then
            lines[#lines + 1] = textLine(
                MagicWindow,
                'requiemMasteryCost',
                l10n('MagicWindowMasteryDiscountLabel') .. ': -' .. rounded(percentFromMultiplier(b.masteryMultiplier)) .. '%',
                positiveColor
            )
        end

        if not legacyChannel and number(b.intelligenceReductionPercent, 0.0) > 0.01 then
            lines[#lines + 1] = textLine(
                MagicWindow,
                'requiemIntelligenceCost',
                l10n('MagicWindowIntelligenceDiscountLabel') .. ': -' .. rounded(b.intelligenceReductionPercent) .. '%',
                positiveColor
            )
        end

        if not legacyChannel and number(b.armorMassPenaltyPercent, 0.0) > 0.01 then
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

        local entry = spellCatalog.get(spellId)
        if entry and entry.tags and entry.tags.element then
            local element=entry.tags.element
            local rules=require('scripts.Requiem.destruction_perk_rules')
            local elemental=require('scripts.Requiem.elemental_caster_profile').profile(spellId)
            local unlocked=rules.controlUnlocked(elemental,entry.rank)
            local threshold=rules.threshold(element,entry.rank)
            lines[#lines+1]=textLine(MagicWindow,'requiemElementalPerkStatus',
                l10n(element=='fire' and 'FirePerkMechanicsStatus'
                    or 'ElementalControlMechanicsStatus',{
                    power=string.format('%.2f',(rules.healthPowerMultiplier(elemental)-1)*100),
                    state=l10n(unlocked and 'ElementalControlUnlocked' or 'ElementalControlLocked'),
                    threshold=threshold or 0,
                    kind=l10n(element=='frost' and 'ElementalFreezeName' or 'ElementalShockName'),
                }),normalColor)
        end
        if entry and entry.tags and entry.tags.masterRitual then
            local ritualKey=spellId=='requiem_fire_storm' and 'MasterRitualReleaseMechanics'
                or (balance.magicCasting.spells[spellId].ritualLockMovementDuringPreparation
                    and 'MasterRitualMechanics' or 'MasterRitualMovingMechanics')
            lines[#lines+1]=textLine(MagicWindow,'requiemMasterRitual',l10n(ritualKey,{
                preparation=string.format('%.2f',balance.masterDestruction.ritual.preparationSeconds),
            }),normalColor)
        end
        if spellId=='requiem_fire_storm' then
            local storm=balance.masterDestruction.fireStorm
            lines[#lines+1]=textLine(MagicWindow,'requiemFireStorm',l10n('FireStormMechanics',{
                health=storm.healthElemental,radius=storm.radiusFeet,
                burn=storm.burnDps,duration=storm.burnDuration,
            }),normalColor)
        end
        if spellId=='requiem_firenova' then
            local nova=balance.destructionExpert.firenova
            local scale=balance.destructionProjectiles.empoweredMagnitudeMultiplier
            local profile=balance.magicCasting.spells[spellId]
            local empoweredCost=math.ceil(number(b.finalCost,0)
                *number((profile.empowered or {}).magickaMultiplier,1)-.000001)
            lines[#lines+1]=textLine(MagicWindow,'requiemFirenova',l10n('FirenovaMechanics',{
                health=nova.healthElemental,radius=nova.radiusFeet,
                burn=nova.burnDps,duration=nova.burnDuration,
                empHealth=nova.healthElemental*scale,empBurn=nova.burnDps*scale,
                preparation=string.format('%.2f',profile.prepareTime),
                cost=empoweredCost,
            }),normalColor)
        end
        local bolt=balance.destructionProjectiles.spells[spellId]
        if bolt then
            local key=({requiem_firebolt='FireboltMechanics',requiem_icy_shard='IcyShardMechanics',
                requiem_lightning_bolt='LightningBoltMechanics',requiem_lightning_jolt='LightningJoltMechanics',
                requiem_incinerate='IncinerateMechanics',requiem_icy_lance='IcyLanceMechanics',
                requiem_lightning_strike='LightningStrikeMechanics'})[spellId]
            local scale=balance.destructionProjectiles.empoweredMagnitudeMultiplier
            lines[#lines+1]=textLine(MagicWindow,'requiemElementalBolt',l10n(key,{
                health=bolt.healthElemental or bolt.dotHealthDps or 0,
                frost=bolt.healthElemental or 0,physical=bolt.healthPhysical or 0,
                fatigue=bolt.fatigueDamage or 0,magicka=bolt.magickaDamage or bolt.dotMagickaDps or 0,
                burn=bolt.burnDps or 0,duration=bolt.burnDuration or bolt.dotDuration or 0,
                empHealth=(bolt.healthElemental or 0)*scale,
                empFrost=(bolt.healthElemental or 0)*scale,
                empPhysical=(bolt.healthPhysical or 0)*scale,
                empFatigue=(bolt.fatigueDamage or 0)*scale,
                empMagicka=(bolt.magickaDamage or 0)*scale,
                empBurn=(bolt.burnDps or 0)*scale,
            }),normalColor)
            local empoweredCost=math.ceil(number(b.finalCost,0)*number((balance.magicCasting.spells[spellId].empowered or {}).magickaMultiplier,1)-.000001)
            lines[#lines+1]=textLine(MagicWindow,'requiemElementalBoltEmpowered',
                l10n('DestructionBoltEmpoweredMechanics',{
                    magnitude=balance.destructionProjectiles.empoweredMagnitudeMultiplier,cost=empoweredCost,
                }),normalColor)
        end
        local adept=balance.destructionAdept.spells[spellId]
        if adept then
            local key=({requiem_fireball='FireballMechanics',
                requiem_icesphere='IcesphereMechanics',
                requiem_chain_lightning='ChainLightningMechanics'})[spellId]
            lines[#lines+1]=textLine(MagicWindow,'requiemDestructionAdept',l10n(key,{
                health=adept.healthElemental or adept.healthDps or 0,
                fatigue=adept.fatigueDps or 0,magicka=adept.magickaDamage or 0,
                empHealth=(adept.healthElemental or adept.healthDps or 0)
                    *balance.destructionAdept.empoweredMagnitudeMultiplier,
                empFatigue=(adept.fatigueDps or 0)
                    *balance.destructionAdept.empoweredMagnitudeMultiplier,
                empMagicka=(adept.magickaDamage or 0)
                    *balance.destructionAdept.empoweredMagnitudeMultiplier,
                empBurn=(adept.burnDps or 0)
                    *balance.destructionAdept.empoweredMagnitudeMultiplier,
                radius=adept.radiusFeet or adept.jumpRadiusFeet or 0,
                range=adept.rangeFeet or 0,speed=adept.speed,
                targets=adept.maxTargets or 0,
                delay=string.format('%.2f',adept.jumpDelay or 0),
                burn=adept.burnDps or 0,duration=adept.burnDuration or 0,
            }),normalColor)
            local empoweredCost=math.ceil(number(b.finalCost,0)
                *number((balance.magicCasting.spells[spellId].empowered or {}).magickaMultiplier,1)-.000001)
            lines[#lines+1]=textLine(MagicWindow,'requiemDestructionAdeptEmpowered',
                l10n('DestructionAdeptEmpoweredMechanics',{
                    magnitude=balance.destructionAdept.empoweredMagnitudeMultiplier,
                    cost=empoweredCost,
                }),normalColor)
        end
        local cloak=balance.destructionCloaks.spells[spellId]
        if cloak then
            local key=({requiem_fire_cloak='FireCloakMechanics',
                requiem_frost_cloak='FrostCloakMechanics',
                requiem_lightning_cloak='LightningCloakMechanics'})[spellId]
            local scale=balance.destructionCloaks.empoweredMagnitudeMultiplier
            lines[#lines+1]=textLine(MagicWindow,'requiemElementalCloak',l10n(key,{
                duration=balance.destructionCloaks.duration,
                radius=balance.destructionCloaks.radiusFeet,
                health=cloak.healthDps,fatigue=cloak.fatigueDps or 0,
                magicka=cloak.magickaDps or 0,
                empHealth=cloak.healthDps*scale,
                empFatigue=(cloak.fatigueDps or 0)*scale,
                empMagicka=(cloak.magickaDps or 0)*scale,
                resistance=cloak.defensiveBonus,
            }),normalColor)
            local empoweredCost=math.ceil(number(b.finalCost,0)
                *number((balance.magicCasting.spells[spellId].empowered or {}).magickaMultiplier,1)-.000001)
            lines[#lines+1]=textLine(MagicWindow,'requiemElementalCloakEmpowered',
                l10n('DestructionCloakEmpoweredMechanics',{
                    magnitude=scale,cost=empoweredCost}),normalColor)
        end
        if entry and entry.tags and entry.tags.jumpCharge then
            local jumpRules = require('scripts.Requiem.jump_charge_rules')
            local skill = types.NPC.stats.skills.alteration(self).base
            lines[#lines+1] = textLine(MagicWindow, 'requiemJumpCharge', l10n('JumpChargeMechanics', {
                normal=string.format('%.2f', jumpRules.multiplier(skill, false)),
                empowered=string.format('%.2f', jumpRules.multiplier(skill, true)),
                lifetime=balance.jumpCharge.lifetime,
            }), normalColor)
        end
        if entry and entry.tags and entry.tags.mobility then
            local kind=entry.tags.mobility
            local c=balance.mobilityMagic[kind]
            lines[#lines+1]=textLine(MagicWindow,'requiemMobility',l10n(kind=='feather' and 'FeatherMechanics' or 'BurdenMechanics',{
                duration=alterationPerks.duration(spellId,c.duration,hasAlterationPerk), normal=c.normal, empowered=c.empowered,
                jumpNormal=string.format('%.2f',c.jumpNormal), jumpEmpowered=string.format('%.2f',c.jumpEmpowered),
                fallNormal=string.format('%.2f',c.fallNormal or 1), fallEmpowered=string.format('%.2f',c.fallEmpowered or 1),
            }),normalColor)
        end
        if entry and entry.tags and entry.tags.pureBuff then
            local buffs=require('scripts.Requiem.timed_self_buff')
            local normal=buffs.preview(spellId,false,hasAlterationPerk)
            local empowered=buffs.preview(spellId,true,hasAlterationPerk)
            lines[#lines+1]=textLine(MagicWindow,'requiemTimedBuff',l10n('TransmuteMusclesMechanics',{
                health=normal.values.maxHealth, carry=normal.values.carryWeight, h2h=normal.values.handToHandDamage,
                healthEmp=empowered.values.maxHealth, carryEmp=empowered.values.carryWeight, h2hEmp=empowered.values.handToHandDamage,
                duration=normal.duration,
            }),positiveColor)
        end
        if entry and entry.tags and (entry.tags.nativeLight or entry.tags.surfaceLight) then
            local light=balance.magic.alteration.spells[spellId]
            local normal=alterationPerks.duration(spellId,light.duration,hasAlterationPerk)
            local empowered=alterationPerks.duration(spellId,
                math.floor(light.duration*light.empoweredDurationMultiplier+0.5),hasAlterationPerk)
            lines[#lines+1]=textLine(MagicWindow,'requiemAlterationLight',l10n('SpellLightMechanics',{
                magnitude=balance.magic.alteration.spells.requiem_alt_light.magnitude,duration=normal,empoweredDuration=empowered,
            }),positiveColor)
        end
        local knockDef, knockSpell = knock.definition(spellId)
        if knockDef then
            lines[#lines + 1] = textLine(MagicWindow, 'requiemKnockNormal',
                l10n('KnockNormalTier') .. ': ' .. l10n(knock.tierNameKey(knock.maxTier(spellId, false))), positiveColor)
            local profile = require('scripts.Requiem.spell_cast_profiles').get(spellId)
            if require('scripts.Requiem.spell_cast_profiles').empoweredDefinition(profile) then
                lines[#lines + 1] = textLine(MagicWindow, 'requiemKnockEmpowered',
                    l10n('KnockEmpoweredTier') .. ': ' .. l10n(knock.tierNameKey(knock.maxTier(spellId, true))), positiveColor)
            end
        end

        if spellId == balance.aimedTeleport.spellId or spellId == balance.randomTeleport.spellId then
            local rules=require('scripts.Requiem.spatial_teleport_rules')
            lines[#lines+1]=textLine(MagicWindow,'requiemSpatialCooldown',l10n('SpatialTeleportCooldownTooltip',{seconds=rules.cooldown()}),normalColor)
            if spellId == balance.aimedTeleport.spellId then
                lines[#lines+1]=textLine(MagicWindow,'requiemSpatialRange',l10n('SpatialTeleportRangeTooltip',{
                    meters=math.floor(rules.aimedRange()/balance.spatialTeleport.unitsPerMeter+0.5),
                }),normalColor)
            end
        end

        if presentation then
            if presentation.mechanicsKey then
                lines[#lines+1]=textLine(MagicWindow, 'requiemLegacyMechanics', l10n(presentation.mechanicsKey,presentation.values),normalColor)
            end
            local profile = require('scripts.Requiem.spell_cast_profiles').get(spellId)
            local profiles = require('scripts.Requiem.spell_cast_profiles')
            local channel = concentration or legacyChannel or presentation.lifetime == 'channelled'
            local modes = l10n('SpellCastModes', {
                quick=l10n(profiles.quickCastEnabled(profile) and 'SpellModeAvailable' or 'SpellModeUnavailable'),
                empowered=l10n(((not channel or (profile and profile.channelEmpowered)) and profiles.empoweredDefinition(profile)) and (profiles.empoweredDefinition(profile).requiredPerk and 'SpellModePerk' or 'SpellModeAvailable') or 'SpellModeUnavailable'),
            })
            table.insert(lines, 1, textLine(MagicWindow, 'requiemSchool', l10n('ChargenEffectSchool')..': '..l10n('SpellSchool'..presentation.school), positiveColor))
            table.insert(lines, 4, textLine(MagicWindow, 'requiemDescription', l10n(presentation.descriptionKey, presentation.values), normalColor))
            table.insert(lines, 5, textLine(MagicWindow, 'requiemCastModes', modes, normalColor))
            if maintained then
                table.insert(lines,5,textLine(MagicWindow,'requiemMaintainedToggle',
                    l10n('IllusionMaintainedToggle'),normalColor))
            elseif channel then
                table.insert(lines, 5, textLine(MagicWindow, 'requiemChannelHold', l10n('SpellChannelHold'), normalColor))
            else
                table.insert(lines, 5, textLine(MagicWindow, 'requiemReleaseHold',
                    l10n('SpellReleaseHold'), normalColor))
            end
        end

        if not layout then return lines end
        local block = {
            name = 'requiemSpellInfo',
            type = ui.TYPE.Flex,
            props = { arrange = ui.ALIGNMENT.Start },
            content = ui.content(lines),
        }

        insertBeforeEffects(tooltip, intervalV(MagicWindow, 4))
        insertBeforeEffects(tooltip, block)
        insertBeforeEffects(tooltip, intervalV(MagicWindow, 4))

        if (presentation and (presentation.legacy or presentation.lifetime == 'channelled')) or durationInfo or boundDurationInfo or armorDurationInfo or concentration or legacyChannel or (entry and entry.tags and (entry.tags.maintainedSelfBuff or entry.tags.illusionControl or entry.tags.jumpCharge or entry.tags.mobility or entry.tags.pureBuff or entry.tags.nativeLight or entry.tags.surfaceLight or entry.tags.elementalProjectile or entry.tags.elementalNova or entry.tags.elementalCloak or entry.tags.restorationHealingInstant or entry.tags.restorationHealingAura or entry.tags.restorationPoisonProtection or entry.tags.restorationDiseaseCure or entry.tags.restorationPoisonCure or entry.tags.restorationSun)) or knock.definition(spellId) then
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
    local blind=((balance.illusion or {}).blindPenalty or {})
    if blind.effectId then ids[#ids+1]=string.lower(tostring(blind.effectId)) end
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
                icon = magicIcons.effect(record),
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

-- MWE's school filter matches ANY effect in a spell. A Cloak deliberately
-- keeps a native Restoration-family Resist effect for gameplay, so its
-- public record must stay intact. Present only the Destruction selector to
-- MWE through its supported spell-override API; this affects filtering and
-- effect display, never casting, activeSpells or the actual resistance.
local function registerCloakSchoolOverrides(MagicWindow)
    if type(MagicWindow.Spells) ~= 'table'
        or type(MagicWindow.Spells.registerSpell) ~= 'function'
    then return 0, 'MWE Spells.registerSpell unavailable' end
    local registered = 0
    for spellId in pairs(balance.destructionCloaks.spells) do
        local record = core.magic.spells.records[spellId]
        local selector
        for _, effect in ipairs(record and record.effects or {}) do
            if string.lower(tostring(effect.id or '')) == spellId..'_selector'
                and effect.effect and effect.effect.school == 'destruction' then
                selector = effect
                break
            end
        end
        if selector then
            local ok, err = pcall(MagicWindow.Spells.registerSpell, {
                id = spellId, effects = {selector},
            })
            if ok then registered = registered + 1
            elseif requiemDebugEnabled() then
                print('[Requiem:MWE] Cloak school override failed | id='..spellId..' | '..tostring(err))
            end
        elseif requiemDebugEnabled() then
            print('[Requiem:MWE] Cloak selector unavailable | id='..spellId)
        end
    end
    return registered
end

local function makeChannelScrollTooltipModifier(MagicWindow)
    local chargePreview = require('scripts.Requiem.inventory_charge_preview')
    return function(item, layout)
        local def = item and channelScrollRules.byRecord(item.recordId)
        local items = require('scripts.Requiem.channel_item_profiles')
        local charged = not def and items.forItem(item)
        if not def and not charged then return nil end
        local tooltip = findNamedLayout(layout, 'tooltip')
        if layout and (not tooltip or not tooltip.content) then return nil end
        local params = charged and items.descriptionParams(charged, item)
        if charged and not params then return nil end
        -- Keep the exact profile/item values for payments, remaining uses and
        -- payable channel time; round only the numbers passed to the text.
        local displayParams
        if params then
            displayParams = {}
            for key, value in pairs(params) do displayParams[key] = value end
            for _, key in ipairs({'charge', 'maxCharge', 'cost', 'rate'}) do
                if params[key] ~= nil then
                    displayParams[key] = chargePreview.formatCharge(params[key])
                end
            end
        end
        local description = charged
            and (l10n(charged.descriptionKey,displayParams)..'\n'
                ..l10n(items.chargeDescriptionKey(charged), displayParams))
            or l10n(def.descriptionKey, channelScrollRules.descriptionParams(def))
        local preview = def and summonDurationPreview(def.spellId, {kind='scroll', recordId=def.recordId})
        if preview then
            description = description .. '\n' .. l10n('MagicWindowSummonDurationLabel')
                .. ': ' .. secondsLabel(preview.normalDuration)
        end
        if not layout then return description end
        local existing = findNamedLayout(tooltip, 'requiemChannelScroll')
        if existing then existing.props.text = description
        else
            -- Text ignores line breaks; the public paragraph template wraps
            -- within a fixed width and grows vertically with the description.
            tooltip.content:add({
                name = 'requiemChannelScroll',
                template = MagicWindow.Templates.BASE.textParagraph,
                props = {
                    text = description,
                    textColor = MagicWindow.Constants.Colors.DEFAULT,
                    size = util.vector2(320, 0),
                    autoSize = true,
                },
            })
        end
        if params then
            local kept={}
            for _,row in ipairs(tooltip.content)do
                if (row.layout or row).name~='effects'then kept[#kept+1]=row end
            end
            if #kept~=#tooltip.content then tooltip.content=ui.content(kept)end
            local quote = {current=params.charge, maximum=params.maxCharge, cost=params.rate or params.cost}
            if params.rate then
                quote.text = displayParams.charge .. ' / ' .. displayParams.maxCharge .. ' · '
                    .. l10n('StaffChannelChargeShort', {cost=displayParams.rate})
            end
            chargePreview.modify(item, layout, quote)
        end
        return layout
    end
end

local function selectableItems()
    local scrolls = {}
    for _, item in ipairs(types.Actor.inventory(self):getAll(types.Book)) do
        local record = types.Book.record(item)
        local enchant = record.enchant and core.magic.enchantments.records[record.enchant]
        if record.isScroll and enchant
            and enchant.type ~= core.magic.ENCHANTMENT_TYPE.ConstantEffect
            and enchant.type ~= core.magic.ENCHANTMENT_TYPE.CastOnStrike
        then
            scrolls[#scrolls + 1] = item
        end
    end
    if types.Clothing then
        local items = require('scripts.Requiem.channel_item_profiles')
        for _, item in ipairs(types.Actor.inventory(self):getAll(types.Clothing)) do
            if items.forItem(item) then scrolls[#scrolls + 1] = item end
        end
    end
    if types.Armor then
        local items = require('scripts.Requiem.channel_item_profiles')
        for _,item in ipairs(types.Actor.inventory(self):getAll(types.Armor))do
            if items.forItem(item)then scrolls[#scrolls+1]=item end
        end
    end
    return scrolls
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
        or type(MagicWindow.trackStat) ~= 'function'
        or not MagicWindow.Constants.TrackedStats
        or not MagicWindow.Constants.TrackedStats.MAGIC_ITEMS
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
            local presentation = require('scripts.Requiem.spell_presentation').get(spellId)
            if channelPreview(spellId) or (presentation and (presentation.concentration or presentation.lifetime == 'channelled')) then return { string = ' ' .. rankLabel(live.rank) .. ' | ' .. l10n('ChannelType') } end
            local durationInfo = summonDurationPreview(spellId) or boundDurationPreview(spellId) or mageArmorDurationPreview(spellId)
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
    local cloakRegistered, cloakReason = registerCloakSchoolOverrides(MagicWindow)
    if cloakRegistered ~= 3 and requiemDebugEnabled() then
        print('[Requiem:MWE] WARNING | Cloak school overrides='..tostring(cloakRegistered)
            ..'/3 | reason='..tostring(cloakReason))
    end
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
    if MagicWindow.Constants.TooltipType.MAGIC_ITEM then
        MagicWindow.Tooltips.registerModifier(
            MagicWindow.Constants.TooltipType.MAGIC_ITEM,
            'Requiem.ChannelScroll',
            makeChannelScrollTooltipModifier(MagicWindow)
        )
    end

    -- Filter the public list source, retaining MWE's existing section builder,
    -- search/school filters, editing, selection and scroll tooltip callbacks.
    -- Use the native scroll flag, not the Requiem catalog, so other mods' scrolls
    -- remain visible too. Only the explicitly approved charged clothing sources are
    -- added alongside them; ordinary books and passive jewelry stay excluded.
    MagicWindow.trackStat(MagicWindow.Constants.TrackedStats.MAGIC_ITEMS, selectableItems)

    MagicWindow.setDirty()
    installed = true

    if requiemDebugEnabled() then print('[Requiem:MWE] v0.96z81hp3d integrated | Rank/Cost + abilities | percent unit only in MWE list | effectMetadata=' .. tostring(percentRegistered) .. ' | magnitudeType=' .. tostring(percentMagnitudeKey)..' | cloakSchoolOverrides='..tostring(cloakRegistered)) end
    return true
end

local function onUpdate(dt)
    if installed then return end
    retryTimer = retryTimer + math.max(0.0, number(dt, 0.0))
    if retryTimer < INSTALL_RETRY_SECONDS then return end
    retryTimer = 0.0
    install()
end

-- The current PLAYER owns the window and imports these functions directly.
-- They resolve Requiem/native data without installing extender callbacks.
local spellFields, abilityFields, itemText
local function getSpellFields(spellId)
    if not spellFields then
        spellFields = makeTooltipModifier(nil)
        abilityFields = makeAbilityTooltipModifier(nil)
    end
    return abilityFields(spellId) or spellFields(spellId)
end

return {
    interfaceName = 'RequiemSpellDetails',
    interface = {
        getSpellFields = getSpellFields,
        getListCost = listCost,
        selectableItems = selectableItems,
        getItemDescription = function(item)
            if not itemText then itemText = makeChannelScrollTooltipModifier(nil) end
            return itemText(item)
        end,
    },
    engineHandlers = {
        onUpdate = onUpdate,
    },
}
