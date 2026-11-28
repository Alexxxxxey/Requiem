-- Requiem-owned Character Statistics and optional Stats Window Extender bridge.
-- The owned indicator page uses the shared plain-language source presenter.
-- Gameplay systems own formulas; this file only presents their public values.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local balance = require('scripts.Requiem.balance_config')
local skillModel = require('scripts.Requiem.skill_model')
local stealthNoise = require('scripts.Requiem.stealth_noise')
local impactModel = require('scripts.Requiem.impact_model')
local attributePresentation = require('scripts.Requiem.character_attribute_presentation')
local statTooltips = require('scripts.Requiem.character_stat_tooltips')

local Actor = types.Actor
local Weapon = types.Weapon

local DEBUG = true
local PROFILE_STAT = 'RequiemClassProfile'
local ATTRIBUTE_STAT = 'RequiemAttributeSnapshot'
local REFRESH_INTERVAL = 0.25

local LINE_HEADER = 'RequiemCharacterSheetHeader'
local LINE_CLASS_NAME = 'RequiemClassName'
local LINE_LEVEL_XP = 'RequiemLevelXp'
local LINE_PERK_POINTS = 'RequiemPerkPoints'
local LINE_SPECIALIZATION = 'RequiemSpecialization'
local LINE_FAVORED = 'RequiemFavoredAttributes'
local LINE_HEALTH = 'RequiemHealthFormula'
local LINE_MAGICKA = 'RequiemMagickaFormula'
local LINE_FATIGUE = 'RequiemFatigueFormula'
local LINE_CURRENT_HEADER = 'RequiemCurrentBonusesHeader'
local LINE_CURRENT_DAMAGE = 'RequiemCurrentDamage'
local LINE_CURRENT_AP = 'RequiemCurrentArmorPenetration'
local LINE_CURRENT_PHYSICAL = 'RequiemCurrentPhysicalDefense'
local LINE_CURRENT_IMPACT = 'RequiemCurrentImpactResistance'
local LINE_CURRENT_MAGIC = 'RequiemCurrentMagicDefense'
local LINE_CURRENT_ELEMENTS = 'RequiemCurrentElements'
local LINE_CURRENT_DISEASE = 'RequiemCurrentDiseasePoison'
local LINE_CURRENT_SPECIAL = 'RequiemCurrentSpecialProtection'
local LINE_CURRENT_REGEN = 'RequiemCurrentRegeneration'
local LINE_CURRENT_MOBILITY = 'RequiemCurrentMobility'
local LINE_CURRENT_MOVEMENT_NOISE = 'RequiemCurrentMovementNoise'

local L = core.l10n('Requiem', 'en')
local SW = I.StatsWindow
local AR = I.RequiemLeveling
local REGEN = I.RequiemMagickaRegen
local HEALTH_REGEN = I.RequiemHealthRegen
local DERIVED = I.RequiemDerivedAttributes
local PERKS = I.RequiemPerks
local COMBAT = I.Combat

-- Requiem owns these read-only values even when SWE is not installed.
-- The old SWE registration below is only an optional compatibility consumer.
local C = SW and SW.Constants
local supported = SW and AR and AR.getState and C and C.DefaultSections
    and SW.LineBuilders and SW.LineBuilders.SKILL

local function number(value, fallback)
    value = tonumber(value)
    if value == nil then return fallback or 0.0 end
    return value
end

local function copyArray(value)
    local out = {}
    if type(value) == 'table' then
        for i, v in ipairs(value) do out[i] = v end
    end
    return out
end

local function stateSnapshot()
    return AR.getState() or {}
end

local function currentProfile()
    local state = stateSnapshot()
    return {
        majorSkills = copyArray(state.majorSkills),
        minorSkills = copyArray(state.minorSkills),
    }
end

local function profileFromStatsWindow()
    local profile = SW.getStat(PROFILE_STAT)
    if type(profile) ~= 'table' then profile = currentProfile() end
    profile.majorSkills = profile.majorSkills or {}
    profile.minorSkills = profile.minorSkills or {}
    return profile
end

if supported then SW.trackStat(PROFILE_STAT, currentProfile)end

local function requiemSkillLine(skillId)
    return {
        label = skillModel.displayName(skillId, L),
        value = function()
            local progress = AR.getSkillProgress and AR.getSkillProgress(skillId) or nil
            return { string = progress and tostring(math.floor(tonumber(progress.base) or 0)) or '-' }
        end,
        tooltip = function()
            local progress = AR.getSkillProgress and AR.getSkillProgress(skillId) or nil
            if not progress or not SW.TooltipBuilders or not SW.TooltipBuilders.HEADER then return nil end
            local text = string.format(
                '%s\nXP %.2f / %.2f\n%s x%.2f',
                skillModel.displayDescription(skillId, L),
                tonumber(progress.skillXp) or 0.0, tonumber(progress.skillXpRequired) or 0.0,
                tostring(progress.category or 'Other'), tonumber(progress.learningMultiplier) or 1.0
            )
            return SW.TooltipBuilders.HEADER(skillModel.displayName(skillId, L), text, '')
        end,
    }
end

local function skillLine(skillId)
    if skillModel.hasCustomDisplayName(skillId) then return requiemSkillLine(skillId) end
    if core.stats.Skill.records[skillId] then
        local line = SW.LineBuilders.SKILL(skillId)
        if skillId == 'sneak' then
            -- Hide only our native adapter, retaining external Fortify/Damage
            -- Skill presentation and the default base/progression tooltip.
            local originalValue = line.value
            line.value = function()
                local stealth = I.RequiemStealth
                local value = stealth and stealth.getSourceSneak and stealth.getSourceSneak()
                if value == nil then return originalValue() end
                local stat = types.NPC.stats.skills.sneak(self)
                local colors = C.Colors or {}
                local color = value>stat.base and colors.POSITIVE or (value<stat.base and colors.DAMAGED or nil)
                return {string=tostring(math.floor(value)),color=color}
            end
        end
        if SW.TooltipBuilders and SW.TooltipBuilders.HEADER then
            -- Keep native values/colors and the source-Sneak adapter while
            -- replacing stale descriptions with canonical skill/XP details.
            line.tooltip=requiemSkillLine(skillId).tooltip
        end
        return line
    end
    return nil
end

if supported then
SW.modifySection(C.DefaultSections.MAJOR_SKILLS, {
    trackedStats = { [PROFILE_STAT] = true },
    builder = function()
        local profile = profileFromStatsWindow()
        for _, skillId in ipairs(profile.majorSkills) do
            local line = skillLine(skillId)
            if line then SW.addLineToSection(skillId, C.DefaultSections.MAJOR_SKILLS, line) end
        end
    end,
})

SW.modifySection(C.DefaultSections.MINOR_SKILLS, {
    trackedStats = { [PROFILE_STAT] = true },
    builder = function()
        local profile = profileFromStatsWindow()
        for _, skillId in ipairs(profile.minorSkills) do
            local line = skillLine(skillId)
            if line then SW.addLineToSection(skillId, C.DefaultSections.MINOR_SKILLS, line) end
        end
    end,
})

SW.modifySection(C.DefaultSections.MISC_SKILLS, {
    trackedStats = { [PROFILE_STAT] = true },
    builder = function()
        local profile = profileFromStatsWindow()
        local majorMinor = {}
        for _, skillId in ipairs(profile.majorSkills) do majorMinor[skillId] = true end
        for _, skillId in ipairs(profile.minorSkills) do majorMinor[skillId] = true end
        for _, def in ipairs(skillModel.activeDefinitions(L)) do
            if not majorMinor[def.id] then
                local line = skillLine(def.id)
                if line then SW.addLineToSection(def.id, C.DefaultSections.MISC_SKILLS, line) end
            end
        end
    end,
})

end

local function regenBreakdown()
    if REGEN and REGEN.getBreakdown then return REGEN.getBreakdown() end
    return {
        basePercentPerSecond = 0.0,
        willpower = 0.0,
        willpowerBonusPercent = 0.0,
        externalBonusPercent = 0.0,
        totalBonusPercent = 0.0,
        finalPercentPerSecond = 0.0,
    }
end

local function healthRegenBreakdown()
    if HEALTH_REGEN and type(HEALTH_REGEN.getBreakdown) == 'function' then
        local ok, value = pcall(HEALTH_REGEN.getBreakdown)
        if ok and type(value) == 'table' then return value end
    end
    return {
        basePercentPerSecond = 0.0,
        externalBonusPercent = 0.0,
        finalPercentPerSecond = 0.0,
        finalPointsPerSecond = 0.0,
        maximumHealth = 0.0,
    }
end

local function resourceRegenState()
    local resourceRegen = I.RequiemResourceRegen
    if resourceRegen and type(resourceRegen.getBreakdown) == 'function' then
        local ok, value = pcall(resourceRegen.getBreakdown)
        if ok and type(value) == 'table' then return value end
    end
    return { inCombat = true, multiplier = 1.0, outOfCombatMultiplier = 2.0, combatHoldRemaining = 0.0 }
end

local readingSnapshot, cachedResources, cachedDerived = false, nil, nil
local function resourceBreakdown()
    if readingSnapshot then return cachedResources end
    if AR and AR.getResourceBreakdown then return AR.getResourceBreakdown() end
    return nil
end

local function derivedBreakdown()
    if readingSnapshot then return cachedDerived end
    if DERIVED and DERIVED.getBreakdown then return DERIVED.getBreakdown() end
    return nil
end

local function signedPercent(value)
    value = number(value, 0.0)
    if math.abs(value) < 0.05 then value = 0.0 end
    return string.format('%+.1f%%', value)
end

local function reductionPercent(value)
    value = math.max(0.0, number(value, 0.0))
    if value < 0.05 then return '0.0%' end
    return string.format('-%.1f%%', value)
end

local function signed1(value)
    value = number(value, 0.0)
    if math.abs(value) < 0.05 then value = 0.0 end
    return string.format('%+.1f', value)
end

local function fixed1(value) return string.format('%.1f', number(value, 0.0)) end
local function fixed2(value) return string.format('%.2f', number(value, 0.0)) end
local function fixed3(value) return string.format('%.3f', number(value, 0.0)) end
local function valueText(text) return { string = tostring(text or '') } end

local function tooltipHeader(title, text)
    if SW.TooltipBuilders and SW.TooltipBuilders.HEADER then
        return SW.TooltipBuilders.HEADER(title, text, '')
    end
    return nil
end

local ATTRIBUTE_LABELS, ATTRIBUTE_ORDER = {}, {}
for _, attribute in ipairs(attributePresentation.order) do
    ATTRIBUTE_LABELS[attribute.id] = attribute.labelKey
    ATTRIBUTE_ORDER[#ATTRIBUTE_ORDER + 1] = attribute.id
end
local SPECIALIZATION_LABELS = {
    combat = 'ClassProfileCombat',
    magic = 'ClassProfileMagic',
    stealth = 'ClassProfileStealth',
}

local function attributeName(attributeId)
    local key = ATTRIBUTE_LABELS[attributeId]
    return key and L(key) or tostring(attributeId or '')
end

local function specializationName(id)
    local key = SPECIALIZATION_LABELS[id]
    return key and L(key) or tostring(id or L('StatsUnknown'))
end

local function favoredAttributesText(state)
    local names = {}
    for _, id in ipairs(state.favoredAttributes or {}) do names[#names + 1] = attributeName(id) end
    if #names == 0 then return L('StatsNone') end
    return table.concat(names, ', ')
end

local RESOURCE_PURE_KEYS = {
    health = 'maxHealth', magicka = 'maxMagicka', fatigue = 'maxFatigue',
}

local function resourceMagicBonus(resourceId)
    local b = derivedBreakdown()
    local pureBonuses = b and b.runtime and b.runtime.pureBonuses or nil
    local key = RESOURCE_PURE_KEYS[resourceId]
    return key and pureBonuses and number(pureBonuses[key], 0.0) or 0.0
end

local function effectiveResourceMaximum(resourceId, fallback)
    local b = derivedBreakdown()
    local maxResources = b and b.runtime and b.runtime.maxResources or nil
    if maxResources and maxResources[resourceId] ~= nil then return number(maxResources[resourceId], fallback) end
    return number(fallback, 0.0)
end

local function appendResourceMagicTooltip(text, resourceId, frozenBase)
    return tostring(text or '') .. '\n' .. L('StatsResourcePureBonus', {
        bonus = signed1(resourceMagicBonus(resourceId)),
        maximum = fixed1(effectiveResourceMaximum(resourceId, frozenBase)),
    })
end

local function levelProgressTooltip()
    local state = stateSnapshot()
    return L('StatsLevelProgressTooltip', {
        level = tostring(math.floor(number(state.characterLevel, 1))),
        current = fixed1(state.levelXp),
        required = fixed1(state.levelXpRequired),
        ready = state.levelReady and L('StatsYes') or L('StatsNo'),
        attributes = tostring(math.max(0, math.floor(number(state.pendingAttributePoints, 0)))),
        resources = tostring(math.max(0, math.floor(number(state.pendingResourceChoices, 0)))),
    })
end

local function resourceTooltip(id)
    local b = resourceBreakdown()
    if not b or not b[id] then return L('StatsUnavailable') end
    local r = b[id]
    -- Leveling publishes the frozen starting pool, not the retired live
    -- attribute formula. The racial modifier is already in that starting pool.
    local text = L('StatsResourceFormulaTooltip', {
        base = fixed1(r.startingBase), racial = signed1(r.racialModifier),
        investments = tostring(r.investments or 0), points = fixed1(r.pointsPerInvestment), investmentContribution = signed1(r.investmentContribution), result = fixed1(r.finalBase),
    })
    return appendResourceMagicTooltip(text, id, r.finalBase)
end

local function healthTooltip()return resourceTooltip('health')end
local function magickaTooltip()
    return resourceTooltip('magicka')
end

local function fatigueTooltip()
    return resourceTooltip('fatigue')
end

local function regenTooltip()
    local b = regenBreakdown()
    return L('StatsMagickaRegenTooltip', {
        base = fixed3(b.basePercentPerSecond), willpower = string.format('%.0f', number(b.willpower, 0.0)),
        willpowerBonus = signedPercent(b.willpowerBonusPercent), externalBonus = signedPercent(b.externalBonusPercent),
        totalBonus = signedPercent(b.totalBonusPercent), combatRate = fixed3(b.combatPercentPerSecond or b.finalPercentPerSecond),
        modeMultiplier = fixed2(b.resourceMultiplier or 1.0), finalRate = fixed3(b.finalPercentPerSecond),
        casting = L(b.castingSuppressed and 'StatsYes' or 'StatsNo'),
    })
end

local function currentPerkPoints()
    local perks = I.RequiemPerks or PERKS
    if perks and type(perks.getPerkPoints) == 'function' then
        local ok, value = pcall(perks.getPerkPoints)
        if ok then return math.max(0, math.floor(number(value, 0.0) + 0.00001)) end
    end
    return 0
end

-- ---------- Authoritative current-bonus presentation ----------

local function defenseBreakdown()
    local b = derivedBreakdown()
    return b and b.runtime and b.runtime.defenses or {}
end

local function defenseValueText(defense)
    return signedPercent(defense and defense.effective or 0.0)
end

local function defenseDetail(defense)
    defense = defense or {}
    local weakness = math.max(0.0, number(defense.weakness, 0.0))
    local args = {
        effective = signedPercent(defense.effective),
        raw = signedPercent(defense.raw),
        weakness = weakness > 0.0 and ('-' .. fixed1(weakness) .. '%') or '0.0%',
        cap = fixed1(defense.cap) .. '%',
        overcap = fixed1(defense.overcap) .. '%',
        special = fixed1(defense.specialReductionPercent) .. '%',
        final = signedPercent(defense.finalProtectionPercent),
    }
    if math.abs(number(defense.specialReductionPercent, 0.0)) > 0.001 then
        return L('StatsEffectiveValueWithSpecialTooltip', args)
    end
    return L('StatsEffectiveValueTooltip', args)
end

local function combinedDefenseTooltip(entries)
    local parts = {}
    for _, entry in ipairs(entries) do
        parts[#parts + 1] = L('StatsDefenseBlockTooltip', {
            label = L(entry.label), details = defenseDetail(entry.value),
        })
    end
    return table.concat(parts, '\n\n')
end

local function damageCurrentText()
    local b = derivedBreakdown() or {}
    local str, agi = b.strength or {}, b.agility or {}
    return L('StatsCurrentDamageValue', {
        melee = signedPercent(str.meleeDamagePercent), short = signedPercent(agi.shortBladeDamagePercent),
        ranged = signedPercent(agi.rangedDamagePercent), unarmed = signed1(str.handToHandFlatBonus),
    })
end

local damageProfiles={
    melee={label='StatsDamageMeleeLabel',group='strength',attribute='AttributeStrength',
        total='meleeDamagePercent',contribution='attributeMeleeDamagePercent',direct='pureMeleeDamagePercent',scope='StatsDamageMeleeScope'},
    short={label='StatsDamageShortLabel',group='agility',attribute='AttributeAgility',
        total='shortBladeDamagePercent',contribution='attributeShortBladeDamagePercent',direct='pureShortBladeDamagePercent',scope='StatsDamageShortScope'},
    ranged={label='StatsDamageRangedLabel',group='agility',attribute='AttributeAgility',
        total='rangedDamagePercent',contribution='attributeRangedDamagePercent',direct='pureRangedDamagePercent',scope='StatsDamageRangedScope'},
    unarmed={label='StatsDamageUnarmedLabel',group='strength',attribute='AttributeStrength',flat=true,
        total='handToHandFlatBonus',contribution='attributeHandToHandFlatBonus',direct='pureHandToHandFlatBonus',scope='StatsDamageUnarmedScope'},
}
local function damageBonusTooltip(id,breakdown)
    local profile=damageProfiles[id]
    local b=breakdown or derivedBreakdown()or{}
    local row=b[profile.group]or{}
    local function finite(value)
        value=tonumber(value)
        if value and value==value and value>-math.huge and value<math.huge then return value end
    end
    local contribution,direct,total=finite(row[profile.contribution]),finite(row[profile.direct]),finite(row[profile.total])
    local attributeValue=finite(row.value)
    if not contribution or not direct or not total then return L('StatsUnavailable')end
    local function decimal(value,signed)
        if math.abs(value)<.0005 then value=0 end
        return (string.format(signed and '%+.3f'or'%.3f',value):gsub('(%..-)0+$','%1'):gsub('%.$',''))
    end
    local function amount(value,signed)
        local text=decimal(value,signed)
        return profile.flat and L('StatsDamageAmount',{value=text})or text..'%'
    end
    -- Display the owner's actual components and result; never reconstruct the
    -- attribute curve or turn this contribution into a full attack estimate.
    return L('StatsDamageBonusTooltip',{
        attribute=L(profile.attribute),attributeValue=attributeValue and decimal(attributeValue)or'—',
        attributeBonus=amount(contribution,true),directBonus=amount(direct,true),
        attributeTerm=amount(contribution),operation=direct<0 and '-'or'+',directTerm=amount(math.abs(direct)),
        total=amount(total,true),scope=L(profile.scope),
    })
end
local function damageCurrentTooltip()
    local b=derivedBreakdown()or{}
    local parts={}
    for _,id in ipairs({'melee','short','ranged','unarmed'})do
        parts[#parts+1]=L(damageProfiles[id].label)..'\n'..damageBonusTooltip(id,b)
    end
    return table.concat(parts,'\n\n')
end

local function percentRangeText(range)
    if not range then return '-' end
    local a = number(range.min, 0.0) * 100.0
    local b = number(range.max, 0.0) * 100.0
    if math.abs(a - b) < 0.05 then return string.format('%.1f%%', b) end
    return string.format('%.1f–%.1f%%', a, b)
end

local function noArmorPenetrationSummary(signature)
    return {
        text = '-', details = L('StatsUnavailable'), cap = 80.0, signature = signature or 'none',
        values = {onehanded='—',twohanded='—',marksman='—'},
    }
end

local function zeroArmorPenetrationSummary(cap)
    local zero = '0.0%'
    return {
        text = L('StatsCurrentArmorPenetrationValue', {
            onehanded = zero, twohanded = zero, marksman = zero,
        }),
        details = L('StatsArmorPenetrationExplicitSourcesOnly', { cap = fixed1(cap) }),
        cap = cap,
        signature = 'explicit-sources-zero/' .. fixed1(cap),
        values = {onehanded=zero,twohanded=zero,marksman=zero},
    }
end

local function armorPenetrationSummary()
    local configuredCap = number(balance.characterSheet and balance.characterSheet.caps and balance.characterSheet.caps.armorPenetrationPercent, 80.0)
    if not COMBAT or type(COMBAT.getRequiemArmorPenetrationSummary) ~= 'function' then
        return noArmorPenetrationSummary('no-api')
    end

    local ok, data = pcall(COMBAT.getRequiemArmorPenetrationSummary, self)
    if not ok or not data then return noArmorPenetrationSummary('failed') end
    if data.enabled == false then
        return zeroArmorPenetrationSummary(number(data.capPercent, configuredCap))
    end

    local melee = data.melee or {}
    local ranged = data.ranged or {}
    local function range(id) return percentRangeText(melee[id]) end
    local function referenceText(value)
        if value and value.reference == 'equipped' then return L('StatsArmorPenetrationAmmoEquipped') end
        if value and value.reference == 'fixed' then return L('StatsArmorPenetrationAmmoFixed') end
        return L('StatsArmorPenetrationAmmoNeutral')
    end

    local rangedMin, rangedMax = nil, nil
    for _, r in ipairs({ ranged.bow, ranged.crossbow, ranged.thrown }) do
        if r then
            rangedMin = rangedMin and math.min(rangedMin, number(r.min, 0.0)) or number(r.min, 0.0)
            rangedMax = rangedMax and math.max(rangedMax, number(r.max, 0.0)) or number(r.max, 0.0)
        end
    end
    local marksman = percentRangeText(rangedMin and { min = rangedMin, max = rangedMax } or nil)

    local text = L('StatsCurrentArmorPenetrationValue', {
        onehanded = range('onehanded'), twohanded = range('twohanded'), marksman = marksman,
    })
    local details = L('StatsArmorPenetrationAllDetails', {
        onehanded = range('onehanded'), twohanded = range('twohanded'),
        bow = percentRangeText(ranged.bow), bowReference = referenceText(ranged.bow),
        crossbow = percentRangeText(ranged.crossbow), crossbowReference = referenceText(ranged.crossbow),
        thrown = percentRangeText(ranged.thrown), thrownReference = referenceText(ranged.thrown),
        cap = fixed1(number(data.capPercent, configuredCap)),
    })

    local signature = table.concat({
        range('onehanded'), range('twohanded'), marksman,
        percentRangeText(ranged.bow), tostring(ranged.bow and ranged.bow.reference or ''),
        percentRangeText(ranged.crossbow), tostring(ranged.crossbow and ranged.crossbow.reference or ''),
        percentRangeText(ranged.thrown), tostring(ranged.thrown and ranged.thrown.reference or ''),
    }, '/')

    return {
        text = text, details = details, cap = number(data.capPercent, configuredCap), signature = signature,
        values = {onehanded=range('onehanded'),twohanded=range('twohanded'),marksman=marksman},
        data=data,
    }
end

local function armorPenetrationTooltip()
    return armorPenetrationSummary().details
end

local function physicalDefenseBreakdown()
    if COMBAT and type(COMBAT.getRequiemDefenseDisplayStats) == 'function' then
        local ok, value = pcall(COMBAT.getRequiemDefenseDisplayStats, self)
        if ok and value then return value end
    end
    return {
        armorRating = 0.0, rawDamageReductionPercent = 0.0, damageReductionPercent = 0.0,
        damageReductionCapPercent = 80.0, damageReductionOvercapPercent = 0.0,
    }
end

local function physicalDefenseText()
    local d = physicalDefenseBreakdown()
    return L('StatsCurrentPhysicalDefenseValue', { armor = fixed1(d.armorRating), reduction = fixed1(d.damageReductionPercent) .. '%' })
end

local function physicalDefenseTooltip()
    local d = physicalDefenseBreakdown()
    return L('StatsPhysicalDefenseTooltip', {
        armor = fixed1(d.armorRating), raw = fixed1(d.rawDamageReductionPercent) .. '%', effective = fixed1(d.damageReductionPercent) .. '%',
        cap = fixed1(d.damageReductionCapPercent) .. '%', overcap = fixed1(d.damageReductionOvercapPercent) .. '%',
    })
end

local function impactResistanceBreakdown()
    if impactModel and type(impactModel.calculateImpactResistance) == 'function' then
        local ok, value = pcall(impactModel.calculateImpactResistance, self)
        if ok and type(value) == 'table' then return value end
    end
    return {
        resistance = 0.0, coverageResistance = 0.0, massResistance = 0.0,
        trainingResistance = 0.0, externalResistance = 0.0, weightedArmorMass = 0.0, armoredPieces = 0, juggernaut = false,
    }
end

local function impactResistanceCurrentText()
    local b = impactResistanceBreakdown()
    return string.format('%.1f%%', number(b.resistance, 0.0) * 100.0)
end

local function impactResistanceTooltip(b)
    b = b or impactResistanceBreakdown()
    local rcfg = ((((balance.combat or {}).impact or {}).impactResistance) or {})
    return L('StatsImpactResistanceTooltip', {
        total = fixed1(number(b.resistance, 0.0) * 100.0),
        coverage = fixed1(number(b.coverageResistance, 0.0) * 100.0),
        mass = fixed1(number(b.massResistance, 0.0) * 100.0),
        training = fixed1(number(b.trainingResistance, 0.0) * 100.0),
        external = fixed1(number(b.externalResistance, 0.0) * 100.0),
        weightedMass = fixed1(b.weightedArmorMass),
        pieces = tostring(math.floor(number(b.armoredPieces, 0.0) + 0.5)),
        cap = fixed1(number(rcfg.maximum, 0.75) * 100.0),
        juggernaut = b.juggernaut == true and L('StatsYes') or L('StatsNo'),
    })
end


local function magicDefenseText()
    local d = defenseBreakdown()
    return L('StatsCurrentMagicDefenseValue', {
        magic = defenseValueText(d.magic), absorb = defenseValueText(d.spellAbsorption),
    })
end

local function magicDefenseTooltip()
    local d = defenseBreakdown()
    return combinedDefenseTooltip({
        { label = 'StatsDefenseMagicLabel', value = d.magic },
        { label = 'StatsDefenseAbsorptionLabel', value = d.spellAbsorption },
    })
end

local function elementsText()
    local d = defenseBreakdown()
    return L('StatsCurrentElementsValue', {
        fire = defenseValueText(d.fire), frost = defenseValueText(d.frost), shock = defenseValueText(d.shock),
    })
end

local function elementsTooltip()
    local d = defenseBreakdown()
    return combinedDefenseTooltip({
        { label = 'StatsDefenseFireLabel', value = d.fire },
        { label = 'StatsDefenseFrostLabel', value = d.frost },
        { label = 'StatsDefenseShockLabel', value = d.shock },
    })
end

local function diseasePoisonText()
    local d = defenseBreakdown()
    return L('StatsCurrentDiseasePoisonValue', {
        poison = defenseValueText(d.poison), common = defenseValueText(d.diseaseCommon), blight = defenseValueText(d.diseaseBlight),
    })
end

local function diseasePoisonTooltip()
    local d = defenseBreakdown()
    return combinedDefenseTooltip({
        { label = 'StatsDefensePoisonLabel', value = d.poison },
        { label = 'StatsDefenseCommonDiseaseLabel', value = d.diseaseCommon },
        { label = 'StatsDefenseBlightDiseaseLabel', value = d.diseaseBlight },
    })
end

local function damageTakenBreakdown()
    local b = derivedBreakdown() or {}
    return b.runtime and b.runtime.damageTaken or { sources = {}, effective = {} }
end

local function specialProtectionText()
    local d = damageTakenBreakdown()
    local s = d.sources or {}
    local entries = {
        { 'StatsSpecialPhysicalLabel', s.physical and s.physical.reductionPercent or 0.0 },
        { 'StatsSpecialMagicLabel', s.magic and s.magic.reductionPercent or 0.0 },
        { 'StatsSpecialElementalLabel', s.elemental and s.elemental.reductionPercent or 0.0 },
        { 'StatsDefenseFireLabel', s.fire and s.fire.reductionPercent or 0.0 },
        { 'StatsDefenseFrostLabel', s.frost and s.frost.reductionPercent or 0.0 },
        { 'StatsDefenseShockLabel', s.shock and s.shock.reductionPercent or 0.0 },
        { 'StatsDefensePoisonLabel', s.poison and s.poison.reductionPercent or 0.0 },
    }
    local parts = {}
    for _, entry in ipairs(entries) do
        if number(entry[2], 0.0) >= 0.05 then
            parts[#parts + 1] = L(entry[1]) .. ' ' .. reductionPercent(entry[2])
        end
    end
    if #parts == 0 then return L('StatsSpecialProtectionNone') end
    return table.concat(parts, ' | ')
end

local function specialProtectionTooltip()
    local d = damageTakenBreakdown()
    local s, e = d.sources or {}, d.effective or {}
    local defenses = defenseBreakdown()
    local function src(name) return reductionPercent(s[name] and s[name].reductionPercent or 0.0) end
    local function eff(name) return reductionPercent(e[name] or 0.0) end
    local function final(name)
        local defense = defenses[name] or {}
        return signedPercent(defense.finalProtectionPercent or defense.effective or 0.0)
    end
    return L('StatsSpecialProtectionTooltip', {
        physicalSource = src('physical'), magicSource = src('magic'), elementalSource = src('elemental'),
        fireSource = src('fire'), frostSource = src('frost'), shockSource = src('shock'), poisonSource = src('poison'),
        physicalEffective = eff('physical'), magicEffective = eff('magic'), fireEffective = eff('fire'), frostEffective = eff('frost'), shockEffective = eff('shock'), poisonEffective = eff('poison'),
        magicFinal = final('magic'), fireFinal = final('fire'), frostFinal = final('frost'), shockFinal = final('shock'), poisonFinal = final('poison'),
    })
end

local function regenerationCurrentText()
    local health = healthRegenBreakdown()
    local regen = regenBreakdown()
    local b = derivedBreakdown() or {}
    local fatigue = b.runtime and b.runtime.regeneration or {}
    return L('StatsCurrentRegenerationValue', {
        health = fixed3(health.finalPercentPerSecond),
        magicka = fixed3(regen.finalPercentPerSecond),
        fatigue = fixed3(fatigue.fatiguePercentPerSecond or 0.0),
    })
end

local function regenerationCurrentTooltip()
    local health = healthRegenBreakdown()
    local regen = regenBreakdown()
    local b = derivedBreakdown() or {}
    local fatigue = b.runtime and b.runtime.regeneration or {}
    local state = resourceRegenState()
    local modeKey = state.inCombat == true and 'StatsRegenerationModeCombat' or 'StatsRegenerationModeOutOfCombat'
    return L('StatsRegenerationTooltip', {
        health = fixed3(health.finalPercentPerSecond),
        healthPoints = fixed3(health.finalPointsPerSecond or 0.0),
        healthBase = fixed3(health.basePercentPerSecond or 0.0),
        healthBonus = signedPercent(health.externalBonusPercent or 0.0),
        magicka = fixed3(regen.finalPercentPerSecond),
        fatigue = fixed3(fatigue.fatiguePercentPerSecond or 0.0),
        fatiguePoints = fixed2(fatigue.fatiguePointsPerSecond or 0.0),
        fatigueBase = fixed3(fatigue.fatigueBasePercentPerSecond or 0.0),
        fatigueBonus = signedPercent(fatigue.fatigueBonusPercent or 0.0),
        mode = L(modeKey),
        modeMultiplier = fixed2(state.multiplier or 1.0),
        outOfCombatMultiplier = fixed2(state.outOfCombatMultiplier or 2.0),
    }) .. '\n\n' .. regenTooltip()
end

local function mobilityBreakdown()
    local b = derivedBreakdown() or {}
    local m = b.runtime and b.runtime.movement or {}
    local speedSources = number(m.speedBonusPercent, 0.0)
    local armorPenalty = number(m.armorSpeedPenaltyPercent, 0.0)
    local effective = ((1.0 + speedSources / 100.0) * (1.0 - armorPenalty / 100.0) - 1.0) * 100.0
    return {
        speedSources = speedSources, armorPenalty = armorPenalty, effective = effective,
        eaw=number(m.equippedArmorWeight,0), load=number(m.mobilityLoad,m.equippedArmorWeight or 0),
        carry = b.strength and number(b.strength.carryCapacity, 0.0) or 0.0,
    }
end

local function mobilityCurrentText()
    local m = mobilityBreakdown()
    return L('StatsCurrentMobilityValue', { movement = signedPercent(m.effective), carry = fixed1(m.carry) })
end

local function mobilityCurrentTooltip()
    local m = mobilityBreakdown()
    return L('StatsMobilityTooltip', {
        speedSources = signedPercent(m.speedSources), armorPenalty = '-' .. fixed1(m.armorPenalty) .. '%',
        effectiveMovement = signedPercent(m.effective), carry = fixed1(m.carry),
    }) .. '\n' .. L('StatsMobilityLoad', {eaw=fixed1(m.eaw), load=fixed1(m.load)})
end

local function movementNoiseBreakdown()
    local stealthProfile = nil
    local ok, api = pcall(function() return I.RequiemStealth end)
    if ok and api and api.getProfile then
        local okProfile, value = pcall(api.getProfile)
        if okProfile then stealthProfile = value end
    end
    return stealthNoise.baseNoiseProfile(self, balance.stealthPrototype or {}, stealthProfile)
end

local function movementNoiseCurrentText()
    local n = movementNoiseBreakdown()
    return string.format('%.0f%%', number(n.percent, 100.0))
end

local function movementNoiseCurrentTooltip()
    local n = movementNoiseBreakdown()
    return L('StatsMovementNoiseTooltip', {
        base = string.format('%.0f%%', number(n.percent, 100.0)),
        armorWeight = fixed1(n.armorWeight),
        armorMultiplier = fixed2(n.armorMultiplier),
        modifier = fixed2(n.displayNoiseModifier),
        walkMultiplier = fixed2(number((balance.stealthPrototype or {}).noiseWalkMultiplier, 0.50)),
        runMultiplier = fixed2(number((balance.stealthPrototype or {}).noiseRunMultiplier, 1.00)),
        sprintMultiplier = fixed2(number((balance.stealthPrototype or {}).noiseSprintMultiplier, 1.35)),
        sneakMultiplier = fixed2(n.sneakMultiplier),
        swim = fixed2(n.swimMultiplier),
    })
end

-- ---------- Requiem-owned Attribute rows and dynamic tooltips ----------

-- Stats Window Extender's section modifiers are additive.  v0.64b registered
-- RequiemAttribute_* rows, leaving the native Attribute rows as the ones the
-- player naturally hovered.  v0.65a deliberately registers our lines under the
-- canonical attribute ids (strength, intelligence, ...), so they replace the
-- vanilla lines instead of living beside them.

local function attributeContributionText(attributeId)
    local breakdown=derivedBreakdown()
    return attributePresentation.contribution(attributeId,breakdown,L)
end

local function attributeCurrentValue(attributeId)
    local getter = Actor.stats.attributes[attributeId]
    local stat = getter and getter(self)
    local source
    if attributeId == 'speed' then
        -- Hide the movement owner's engine adapter without scanning the whole
        -- derived/equipment breakdown for every numeric attribute row.
        local movement = I.RequiemMovement
        if movement and type(movement.getSourceSpeed) == 'function' then
            local ok, value = pcall(movement.getSourceSpeed)
            if ok then source = { speed = { value = value } } end
        end
    end
    return attributePresentation.value(attributeId, source, stat)
end

local function attributeRowValue(attributeId)
    -- v0.65b: keep the Stats Window compact. Requiem bonuses live only in
    -- the dynamic hover tooltip; the row itself mirrors the clean vanilla
    -- presentation and shows just the current modified Attribute value.
    local value = attributeCurrentValue(attributeId)
    return value ~= nil and string.format('%.0f', value) or '—'
end

local function attributeTooltipText(attributeId)
    return L('StatsAttributeCurrentValue', {
        value = attributeRowValue(attributeId),
    }) .. '\n\n' .. L('StatsAttributeContributionHeader') .. ':\n'
        .. attributeContributionText(attributeId)
end

local function buildRequiemAttributeLine(attributeId)
    return {
        label = attributeName(attributeId),
        value = function() return valueText(attributeRowValue(attributeId)) end,
        tooltip = function()
            return tooltipHeader(attributeName(attributeId), attributeTooltipText(attributeId))
        end,
    }
end

local function attributeSnapshot()
    local parts = {}
    for _, attributeId in ipairs(ATTRIBUTE_ORDER) do
        parts[#parts + 1] = attributeId .. '=' .. attributeRowValue(attributeId)
    end
    return table.concat(parts, '|')
end

if supported then SW.trackStat(ATTRIBUTE_STAT, attributeSnapshot)end

local function attributeLineId(attributeId)
    -- Prefer an explicit StatsWindow default-line constant when the installed
    -- SWE version exposes one.  Fall back to the canonical OpenMW id used by
    -- 1.3's vanilla player.lua.
    local defaultLines = C.DefaultLines
    if type(defaultLines) == 'table' then
        local needle = string.lower(tostring(attributeId))
        for key, value in pairs(defaultLines) do
            local keyText = string.lower(tostring(key))
            local valueTextId = type(value) == 'string' and string.lower(value) or ''
            if string.find(keyText, needle, 1, true) or string.find(valueTextId, needle, 1, true) then
                if type(value) == 'string' and value ~= '' then return value end
            end
        end
    end
    return attributeId
end

local function addRequiemAttributeLines(section)
    for _, attributeId in ipairs(ATTRIBUTE_ORDER) do
        local lineId = attributeLineId(attributeId)
        SW.addLineToSection(lineId, section, buildRequiemAttributeLine(attributeId))
    end
end

local function installRequiemAttributeSection()
    local section = C.DefaultSections.ATTRIBUTES
    if not section then
        if DEBUG then if requiemDebugEnabled() then print('[Requiem:StatsWindow] ATTRIBUTES section unavailable; Requiem Attribute rows disabled') end end
        return false
    end

    -- Register immediately for the already-created section and also as its
    -- modifier builder so later SWE rebuilds cannot restore native tooltips.
    addRequiemAttributeLines(section)
    SW.modifySection(section, {
        trackedStats = { [ATTRIBUTE_STAT] = true },
        builder = function() addRequiemAttributeLines(section) end,
    })

    if DEBUG then
        local mapped = {}
        for _, attributeId in ipairs(ATTRIBUTE_ORDER) do
            mapped[#mapped + 1] = attributeId .. '->' .. tostring(attributeLineId(attributeId))
        end
        if requiemDebugEnabled() then print('[Requiem:StatsWindow] v0.65b Attribute line override armed | clean numeric values + dynamic Requiem tooltips | ids=' .. table.concat(mapped, ',')) end
    end
    return true
end

if supported then installRequiemAttributeSection()end

-- ---------- Compact Character Sheet ----------

local levelStats = supported and C.DefaultSections.LEVEL_STATS
if levelStats then
    SW.addLineToSection(LINE_HEADER, levelStats, {
        label = L('StatsRequiemHeader'),
        value = function() return valueText(L('StatsCharacterSheetWithPerks', { points = currentPerkPoints() })) end,
    })
    SW.addLineToSection(LINE_CLASS_NAME, levelStats, {
        label = L('StatsClassName'), value = function() return valueText(stateSnapshot().className or L('StatsUnknown')) end,
    })
    SW.addLineToSection(LINE_LEVEL_XP, levelStats, {
        label = L('StatsLevelProgress'),
        value = function()
            local state = stateSnapshot()
            return valueText(string.format('%.1f / %.1f', number(state.levelXp, 0.0), number(state.levelXpRequired, 0.0)))
        end,
        tooltip = function() return tooltipHeader(L('StatsLevelProgress'), levelProgressTooltip()) end,
    })
    SW.addLineToSection(LINE_PERK_POINTS, levelStats, {
        label = L('StatsPerkPoints'), value = function() return valueText(tostring(currentPerkPoints())) end,
        tooltip = function() return tooltipHeader(L('StatsPerkPoints'), L('StatsPerkPointsTooltip')) end,
    })
    SW.addLineToSection(LINE_SPECIALIZATION, levelStats, {
        label = L('ClassProfileSpecialization'), value = function() return valueText(specializationName(stateSnapshot().specialization)) end,
    })
    SW.addLineToSection(LINE_FAVORED, levelStats, {
        label = L('ClassProfileFavoredAttributesShort'), value = function() return valueText(favoredAttributesText(stateSnapshot())) end,
        tooltip = function()
            return tooltipHeader(L('ClassProfileFavoredAttributesShort'), L('StatsFavoredAttributesTooltip', { bonus = tostring(balance.chargen.favoredAttributeBonus) }))
        end,
    })

    if AR.getResourceBreakdown then
        SW.addLineToSection(LINE_HEALTH, levelStats, {
            label = L('StatsHealthFormula'),
            value = function() local b = resourceBreakdown(); return valueText(b and b.health and fixed1(effectiveResourceMaximum('health', b.health.finalBase)) or '-') end,
            tooltip = function() return tooltipHeader(L('StatsHealthFormula'), healthTooltip()) end,
        })
        SW.addLineToSection(LINE_MAGICKA, levelStats, {
            label = L('StatsMagickaFormula'),
            value = function() local b = resourceBreakdown(); return valueText(b and b.magicka and fixed1(effectiveResourceMaximum('magicka', b.magicka.finalBase)) or '-') end,
            tooltip = function() return tooltipHeader(L('StatsMagickaFormula'), magickaTooltip()) end,
        })
        SW.addLineToSection(LINE_FATIGUE, levelStats, {
            label = L('StatsFatigueFormula'),
            value = function() local b = resourceBreakdown(); return valueText(b and b.fatigue and fixed1(effectiveResourceMaximum('fatigue', b.fatigue.finalBase)) or '-') end,
            tooltip = function() return tooltipHeader(L('StatsFatigueFormula'), fatigueTooltip()) end,
        })
    end

    if DERIVED and DERIVED.getBreakdown then
        SW.addLineToSection(LINE_CURRENT_HEADER, levelStats, {
            label = L('StatsCurrentBonusesHeader'), value = function() return valueText(L('StatsCurrentBonusesSummary')) end,
        })
        SW.addLineToSection(LINE_CURRENT_DAMAGE, levelStats, {
            label = L('StatsCurrentDamage'), value = function() return valueText(damageCurrentText()) end,
            tooltip = function() return tooltipHeader(L('StatsCurrentDamage'), damageCurrentTooltip()) end,
        })
        SW.addLineToSection(LINE_CURRENT_AP, levelStats, {
            label = L('StatsCurrentArmorPenetration'), value = function() return valueText(armorPenetrationSummary().text) end,
            tooltip = function() return tooltipHeader(L('StatsCurrentArmorPenetration'), armorPenetrationTooltip()) end,
        })
        SW.addLineToSection(LINE_CURRENT_PHYSICAL, levelStats, {
            label = L('StatsCurrentPhysicalDefense'), value = function() return valueText(physicalDefenseText()) end,
            tooltip = function() return tooltipHeader(L('StatsCurrentPhysicalDefense'), physicalDefenseTooltip()) end,
        })
        SW.addLineToSection(LINE_CURRENT_IMPACT, levelStats, {
            label = L('StatsCurrentImpactResistance'), value = function() return valueText(impactResistanceCurrentText()) end,
            tooltip = function() return tooltipHeader(L('StatsCurrentImpactResistance'), impactResistanceTooltip()) end,
        })
        SW.addLineToSection(LINE_CURRENT_MAGIC, levelStats, {
            label = L('StatsCurrentMagicDefense'), value = function() return valueText(magicDefenseText()) end,
            tooltip = function() return tooltipHeader(L('StatsCurrentMagicDefense'), magicDefenseTooltip()) end,
        })
        SW.addLineToSection(LINE_CURRENT_ELEMENTS, levelStats, {
            label = L('StatsCurrentElements'), value = function() return valueText(elementsText()) end,
            tooltip = function() return tooltipHeader(L('StatsCurrentElements'), elementsTooltip()) end,
        })
        SW.addLineToSection(LINE_CURRENT_DISEASE, levelStats, {
            label = L('StatsCurrentDiseasePoison'), value = function() return valueText(diseasePoisonText()) end,
            tooltip = function() return tooltipHeader(L('StatsCurrentDiseasePoison'), diseasePoisonTooltip()) end,
        })
        SW.addLineToSection(LINE_CURRENT_SPECIAL, levelStats, {
            label = L('StatsCurrentSpecialProtection'), value = function() return valueText(specialProtectionText()) end,
            tooltip = function() return tooltipHeader(L('StatsCurrentSpecialProtection'), specialProtectionTooltip()) end,
        })
        SW.addLineToSection(LINE_CURRENT_REGEN, levelStats, {
            label = L('StatsCurrentRegeneration'), value = function() return valueText(regenerationCurrentText()) end,
            tooltip = function() return tooltipHeader(L('StatsCurrentRegeneration'), regenerationCurrentTooltip()) end,
        })
        SW.addLineToSection(LINE_CURRENT_MOBILITY, levelStats, {
            label = L('StatsCurrentMobility'), value = function() return valueText(mobilityCurrentText()) end,
            tooltip = function() return tooltipHeader(L('StatsCurrentMobility'), mobilityCurrentTooltip()) end,
        })
        SW.addLineToSection(LINE_CURRENT_MOVEMENT_NOISE, levelStats, {
            label = L('StatsCurrentMovementNoise'), value = function() return valueText(movementNoiseCurrentText()) end,
            tooltip = function() return tooltipHeader(L('StatsCurrentMovementNoise'), movementNoiseCurrentTooltip()) end,
        })
    end
elseif supported then
    if DEBUG then if requiemDebugEnabled() then print('[Requiem:StatsWindow] LEVEL_STATS unavailable; Character Sheet lines skipped') end end
end

-- Dirty SWE only when a displayed value can actually have changed.
local refreshDt = 0.0
local lastCharacterSheetSignature = nil

local function characterSheetSignature()
    local state = stateSnapshot()
    local resources = resourceBreakdown()
    local regen = regenBreakdown()
    local healthRegen = healthRegenBreakdown()
    local d = derivedBreakdown() or {}
    local favored = table.concat(state.favoredAttributes or {}, ',')

    local frozenHp = resources and resources.health and resources.health.finalBase or 0.0
    local frozenMp = resources and resources.magicka and resources.magicka.finalBase or 0.0
    local frozenFat = resources and resources.fatigue and resources.fatigue.finalBase or 0.0

    local ds, de, da, dsp, dw, di = d.strength or {}, d.endurance or {}, d.agility or {}, d.speed or {}, d.willpower or {}, d.intelligence or {}
    local runtime = d.runtime or {}
    local defenses = runtime.defenses or {}
    local physical = physicalDefenseBreakdown()
    local impact = impactResistanceBreakdown()
    local armorPenetration = armorPenetrationSummary()
    local mobility = mobilityBreakdown()
    local fatigueRegen = runtime.regeneration and runtime.regeneration.fatiguePercentPerSecond or 0.0
    local damageTaken = runtime.damageTaken or { sources = {}, effective = {} }
    local damageTakenSources = damageTaken.sources or {}
    local damageTakenEffective = damageTaken.effective or {}

    local function deff(name, field)
        local entry = defenses[name] or {}
        return number(entry[field], 0.0)
    end

    local attributeValues = {}
    for _, attributeId in ipairs(ATTRIBUTE_ORDER) do
        attributeValues[#attributeValues + 1] = fixed3(attributeCurrentValue(attributeId))
    end

    local parts = {
        math.floor(number(state.characterLevel, 0)), fixed3(state.levelXp), fixed3(state.levelXpRequired), currentPerkPoints(),
        tostring(state.specialization or ''), tostring(state.className or ''), favored,
        fixed3(effectiveResourceMaximum('health', frozenHp)), fixed3(effectiveResourceMaximum('magicka', frozenMp)), fixed3(effectiveResourceMaximum('fatigue', frozenFat)),
        fixed3(healthRegen.finalPercentPerSecond), fixed3(healthRegen.finalPointsPerSecond), fixed3(regen.finalPercentPerSecond), fixed3(ds.meleeDamagePercent), fixed3(ds.carryCapacity), fixed3(ds.handToHandFlatBonus),
        fixed3(de.fatigueRegenPercent), fixed3(da.shortBladeDamagePercent), fixed3(da.rangedDamagePercent), fixed3(dsp.movementPercent), fixed3(dw.magickaRegenPercent), fixed3(di.spellCostReductionPercent),
        fixed3(deff('magic', 'effective')), fixed3(deff('magic', 'raw')), fixed3(deff('magic', 'weakness')),
        fixed3(deff('fire', 'effective')), fixed3(deff('frost', 'effective')), fixed3(deff('shock', 'effective')),
        fixed3(deff('poison', 'effective')), fixed3(deff('diseaseCommon', 'effective')), fixed3(deff('diseaseBlight', 'effective')),
        fixed3(damageTakenSources.physical and damageTakenSources.physical.reductionPercent), fixed3(damageTakenSources.magic and damageTakenSources.magic.reductionPercent), fixed3(damageTakenSources.elemental and damageTakenSources.elemental.reductionPercent),
        fixed3(damageTakenSources.fire and damageTakenSources.fire.reductionPercent), fixed3(damageTakenSources.frost and damageTakenSources.frost.reductionPercent), fixed3(damageTakenSources.shock and damageTakenSources.shock.reductionPercent), fixed3(damageTakenSources.poison and damageTakenSources.poison.reductionPercent),
        fixed3(damageTakenEffective.physical), fixed3(damageTakenEffective.magic), fixed3(damageTakenEffective.fire), fixed3(damageTakenEffective.frost), fixed3(damageTakenEffective.shock), fixed3(damageTakenEffective.poison),
        fixed3(deff('spellAbsorption', 'effective')),
        fixed3(deff('magic', 'finalProtectionPercent')), fixed3(deff('fire', 'finalProtectionPercent')), fixed3(deff('frost', 'finalProtectionPercent')), fixed3(deff('shock', 'finalProtectionPercent')), fixed3(deff('poison', 'finalProtectionPercent')),
        fixed3(physical.armorRating), fixed3(physical.damageReductionPercent),
        fixed3(number(impact.resistance, 0.0) * 100.0), fixed3(number(impact.coverageResistance, 0.0) * 100.0), fixed3(number(impact.massResistance, 0.0) * 100.0), fixed3(number(impact.trainingResistance, 0.0) * 100.0), fixed3(impact.weightedArmorMass), tostring(impact.armoredPieces or 0), tostring(impact.juggernaut == true),
        tostring(armorPenetration.signature or ''), fixed3(mobility.effective), fixed3(mobility.eaw), fixed3(mobility.load), fixed3(fatigueRegen),
        fixed3(movementNoiseBreakdown().percent), fixed3(movementNoiseBreakdown().armorWeight),
        fixed3(ds.attributeMeleeDamagePercent), fixed3(ds.attributeCarryBonus), fixed3(ds.attributeHandToHandFlatBonus),
        fixed3(de.attributeDiseaseResistancePercent), fixed3(de.attributePoisonResistancePercent), fixed3(de.attributeFatigueRegenPercent),
        fixed3(da.attributeShortBladeDamagePercent), fixed3(da.attributeRangedDamagePercent), fixed3(dsp.attributeMovementPercent),
        fixed3(dw.attributeMagickaRegenPercent), fixed3(dw.attributeMagicResistancePercent),
        table.concat(attributeValues, ','),
    }
    return table.concat(parts, '|')
end

local function onUpdate(dt)
    if not supported then return end
    -- Performance: the character-sheet signature is intentionally expensive
    -- (armor/AP/impact/mobility/regen breakdowns plus a large signature table).
    -- There is no reason to rebuild it while the player is simply standing in
    -- the world with all UI modes closed.  v0.96z81hp4d therefore keeps this
    -- polling completely dormant during normal gameplay and wakes it only while
    -- an interface mode is actually open.  Opening the stats/inventory UI will
    -- refresh the sheet within REFRESH_INTERVAL.
    if not I.UI or type(I.UI.getMode) ~= 'function' or I.UI.getMode() == nil then
        refreshDt = 0.0
        return
    end

    refreshDt = refreshDt + math.max(0.0, number(dt, 0.0))
    if refreshDt < REFRESH_INTERVAL then return end
    refreshDt = 0.0
    local signature = characterSheetSignature()
    if signature ~= lastCharacterSheetSignature then
        lastCharacterSheetSignature = signature
        SW.setDirty()
    end
end

if supported then SW.setDirty()end
if supported and DEBUG then if requiemDebugEnabled() then print('[Requiem:StatsWindow] v0.96z79b Impact Resistance + Health/Magicka/Fatigue regeneration display + stable Movement Noise modifier + Sneak noise bridge armed') end end

local statisticsReads
local function beginStatisticsRead()
    -- One snapshot per owner; no new gameplay formulas and no SWE reads.
    local function get(api, method)
        if not api or type(api[method])~='function' then return nil end
        local ok,value=pcall(api[method]);return ok and value or nil
    end
    cachedResources=get(AR,'getResourceBreakdown')
    cachedDerived=get(DERIVED,'getBreakdown')
    statisticsReads={}
    readingSnapshot=true
end
local function endStatisticsRead()
    readingSnapshot=false;cachedResources=nil;cachedDerived=nil;statisticsReads=nil
end
local function maximum(id)
    local r=cachedResources and cachedResources[id]
    return r and fixed1(effectiveResourceMaximum(id,r.finalBase)) or '—'
end
-- The same canonical descriptions serve the optional SWE bridge above and the
-- owned page. Build only the hovered breakdown, not all tooltips every refresh.
local function statisticsRead(reader)
    if not statisticsReads[reader]then statisticsReads[reader]={pcall(reader)}end
    local result=statisticsReads[reader]
    if not result[1]then error(result[2])end
    return result[2]
end
local function strengthStats()return (derivedBreakdown()or{}).strength or{}end
local function agilityStats()return (derivedBreakdown()or{}).agility or{}end
local function fatigueRegenStats()return ((derivedBreakdown()or{}).runtime or{}).regeneration or{}end
local function atomicStat(label,reader,key,format,tooltip)
    return {label,function()return format(statisticsRead(reader)[key])end,tooltip}
end
local function damageStat(id)
    local profile=damageProfiles[id]
    return atomicStat(profile.label,profile.group=='strength'and strengthStats or agilityStats,
        profile.total,profile.flat and signed1 or signedPercent)
end
local function percent(value)return fixed1(value)..'%'end
local function perSecond(value)return L('StatsPercentPerSecond',{value=fixed3(value)})end
local function defenseStat(label,key)
    return {label,function()return defenseValueText(statisticsRead(defenseBreakdown)[key])end}
end
local function specialStat(label,key)
    return {label,function()
        local d=statisticsRead(damageTakenBreakdown)
        local value
        if key=='fire'or key=='frost'or key=='shock'then value=(d.effective or{})[key]
        else value=((d.sources or{})[key]or{}).reductionPercent end
        assert(type(value)=='number'and value==value and value>-math.huge and value<math.huge)
        return reductionPercent(value)
    end}
end
-- The hovered description reads the same owner snapshots as the visible rows.
-- Gameplay calculations stay in those owners; the presenter only names terms.
local tooltipReaders={ap=armorPenetrationSummary,physical=physicalDefenseBreakdown,
    impact=impactResistanceBreakdown,special=damageTakenBreakdown,healthRegen=healthRegenBreakdown,
    magickaRegen=regenBreakdown,fatigueRegen=fatigueRegenStats,mobility=mobilityBreakdown,noise=movementNoiseBreakdown}
local function indicatorTooltip(id)
    return statTooltips.describe(id,{L=L,derived=derivedBreakdown(),resources=resourceBreakdown(),
        balance=balance,actor=self,types=types,core=core,interfaces=I,
        aliases=function(key)return require('scripts.Requiem.timed_self_buff').effectAliases(key)end,
        read=function(key)return statisticsRead(assert(tooltipReaders[key]))end})
end
local function penetrationValue(family)
    local summary=statisticsRead(armorPenetrationSummary)
    if summary.data and summary.data.enabled==false then return '0.0%'end
    if summary.signature and summary.signature:find('explicit-sources-zero',1,true)then return '0.0%'end
    local p=statTooltips.apProfile(summary.data,family)
    if not p then return '—'end
    return p.subtype and percentRangeText({min=p.normalPercent/100,max=p.powerPercent/100})or percentRangeText(p)
end
local statisticsRows={
    {'StatsHealthFormula',function()return maximum('health')end},
    {'StatsMagickaFormula',function()return maximum('magicka')end},
    {'StatsFatigueFormula',function()return maximum('fatigue')end},
    damageStat('melee'),damageStat('short'),damageStat('ranged'),damageStat('unarmed'),
}
for _,entry in ipairs(statTooltips.apFamilies)do
    local family=entry[1]
    statisticsRows[#statisticsRows+1]={'StatsAP_'..family,function()return penetrationValue(family)end}
end
for _,row in ipairs({
    atomicStat('StatsArmorRatingLabel',physicalDefenseBreakdown,'armorRating',fixed1),
    atomicStat('StatsPhysicalReductionLabel',physicalDefenseBreakdown,'damageReductionPercent',percent),
    {'StatsCurrentImpactResistance',impactResistanceCurrentText},
    defenseStat('StatsDefenseMagicLabel','magic'),defenseStat('StatsDefenseAbsorptionLabel','spellAbsorption'),
    defenseStat('StatsDefenseFireLabel','fire'),defenseStat('StatsDefenseFrostLabel','frost'),
    defenseStat('StatsDefenseShockLabel','shock'),defenseStat('StatsDefensePoisonLabel','poison'),
    defenseStat('StatsDefenseCommonDiseaseLabel','diseaseCommon'),defenseStat('StatsDefenseBlightDiseaseLabel','diseaseBlight'),
    specialStat('StatsSpecialPhysicalReductionLabel','physical'),specialStat('StatsSpecialMagicReductionLabel','magic'),
    specialStat('StatsSpecialElementalReductionLabel','elemental'),specialStat('StatsSpecialFireReductionLabel','fire'),
    specialStat('StatsSpecialFrostReductionLabel','frost'),specialStat('StatsSpecialShockReductionLabel','shock'),
    specialStat('StatsSpecialPoisonReductionLabel','poison'),
    atomicStat('StatsHealthRegenerationLabel',healthRegenBreakdown,'finalPercentPerSecond',perSecond),
    atomicStat('StatsMagickaRegenerationLabel',regenBreakdown,'finalPercentPerSecond',perSecond),
    atomicStat('StatsFatigueRegenerationLabel',fatigueRegenStats,'fatiguePercentPerSecond',perSecond),
    atomicStat('StatsMovementSpeedLabel',mobilityBreakdown,'effective',signedPercent),
    atomicStat('StatsCarryCapacityLabel',mobilityBreakdown,'carry',fixed1),
    {'StatsCurrentMovementNoise',movementNoiseCurrentText},
})do statisticsRows[#statisticsRows+1]=row end
for _,definition in ipairs(statisticsRows)do
    local id=definition[1]
    definition[3]=function()return indicatorTooltip(id)end
end

local function statisticsSnapshot()
    beginStatisticsRead()
    local rows={}
    for index,definition in ipairs(statisticsRows)do
        local ok,value=pcall(definition[2])
        if index>=4 and not cachedDerived then ok=false end
        rows[#rows+1]={id=definition[1],title=L(definition[1]),text=ok and tostring(value) or '—',
            hasTooltip=definition[3]~=nil}
    end
    endStatisticsRead()
    return rows
end
local function statisticsTooltip(id)
    for index,definition in ipairs(statisticsRows)do
        if definition[1]==id and definition[3]then
            beginStatisticsRead()
            local ok,value=pcall(definition[3])
            if index>=4 and not cachedDerived then ok=false end
            endStatisticsRead()
            return ok and tostring(value) or L('StatsUnavailable')
        end
    end
end

return {
    interfaceName = 'RequiemCharacterStats',
    interface = { getSnapshot = statisticsSnapshot, getTooltip = statisticsTooltip },
    engineHandlers = { onUpdate = onUpdate },
}
