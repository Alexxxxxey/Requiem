---@omw-context player
-- Morrowind Requiem v0.96z75a
-- Requiem-owned perk registry, currency, effects and current-state persistence.
-- The script path stays stable for its existing OpenMW registration. No external
-- Perk Framework interface, source module or saved ownership is consulted.
--
print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local ui = require('openmw.ui')
local self = require('openmw.self')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local balance = require('scripts.Requiem.balance_config')
local smithingCommon = require('scripts.Requiem.smithing_perk_common')
local smithingGate = require('scripts.Requiem.smithing_recipe_gate')
local smithingKnowledgeDefs = require('scripts.Requiem.crafting_knowledge').definitions
local perkTreeUi = require('scripts.Requiem.perk_tree_ui')
local perkRegistry = require('scripts.Requiem.perk_registry')
local armorWeightModel = require('scripts.Requiem.armor_weight')

local Actor = types.Actor
local Armor = types.Armor
local NPC = types.NPC
local cfg = balance.perks or {}
local DEBUG = cfg.debugLogging ~= false
local l10n = core.l10n('Requiem')

local active = {
    oneHandedMastery = false,
    oneHandedMastery2 = false,
    oneHandedPenetratingStrikes = false,
    oneHandedFlurry1 = false,
    oneHandedFlurry2 = false,
    oneHandedStormOfSteel = false,
    oneHandedPowerfulStrike = false,
    oneHandedPowerfulCharge = false,
    oneHandedStunningCharge = false,
    twoHandedMastery = false,
    twoHandedMastery2 = false,
    twoHandedBarbaricMight = false,
    twoHandedDevastatingStrike = false,
    twoHandedDevastatingCharge = false,
    twoHandedCleave = false,
    twoHandedDevastatingCleave = false,
    twoHandedMightyStrike = false,
    weaponFocusTier1 = {},
    weaponFocusTier2 = {},
    weaponFocusTier3 = {},
    block = { improvedBlocking=false, strongGrip=false, masterfulParry=false, experiencedBlocking=false, elementalProtection=false, defensiveStance=false, unstoppableCharge=false },
    legendarySmith = false,
    conjuration = {
        novice = false, apprentice = false, adept = false, expert = false, master = false,
        empoweredCasting = false,
        cognitiveFlexibility1 = false, cognitiveFlexibility2 = false,
        stabilizedBinding = false, extendedBinding = false, elementalBinding = false,
        oblivionKnowledge = false, oblivionDominion = false,
        necromancy = false, ritualism = false, darkInfusion = false, mysticBinding = false, mysticMaelstrom = false, mysticBanishment = false, mysticDisruption = false,
    },
    destruction = {novice=false,apprentice=false,adept=false,expert=false,master=false,empoweredCasting=false,
        pyromancy=false,cremation=false,fire_mastery=false,
        cryomancy=false,deep_freeze=false,frost_mastery=false,
        electromancy=false,electrostatic_discharge=false,lightning_mastery=false},
    mysticism = { magic_resistance_1=false,magic_resistance_2=false,magic_resistance_3=false,metamagical_thesis=false,magical_absorption=false,improved_wards=false, spatial_mastery=false, empowered_teleportation=false, mystic_dodge=false, novice=false, apprentice=false, adept=false, expert=false, master=false, empoweredCasting=false },
    restoration = { novice=false, apprentice=false, adept=false, expert=false, master=false,
        empoweredCasting=false,focusedMind=false,improvedHealing=false,respite=false,exorcism=false },
    illusion = { novice=false, apprentice=false, adept=false, expert=false, visual_manipulation=false, acoustic_manipulation=false,
        emotional_manipulation=false, mind_manipulation=false, pain_and_suffering=false },
    alteration = {
        novice = false, apprentice = false, adept = false, expert = false, master = false,
        improvedMageArmor = false, empoweredCasting = false, stability = false, spellArmor = false,
    },
    evasion = { agility = false, dodge = false, finesse = false, agileSpellcasting = false, dexterity = false, vexingFlanker = false, windWalker = false, meteoricReflexes = false },
    armor = {
        conditioning = false,
        relentlessOnslaught = false,
        combatTraining = false,
        fortitude = false,
        powerOfTheCombatant = false,
        juggernaut = false,
        combatCasting = false,
        combatTrance = false,
        combatMeditation = false,
        battleMage = false,
    },
    smithing = {},
    sneak = { stealth1=false, stealth2=false, muffledMovement=false, acrobatics=false, shadowrunner=false, deftStrike=false, anatomicalLore=false, advancedAnatomicalLore=false },
    security = { cheapTricks=false, locksmithingLore=false, masterlyLockpicking=false },
    pickpocket = { nimbleFingers=false, skilledPickpocket=false, masterPickpocket=false },
    marksman = { rangedCombatTraining=false, ranger=false, eagleEye=false, marksmanFocus=false, preciseAim=false, piercingShot=false, penetratingShot=false, quickShot=false, rapidReload=false, powerShot=false, stunningPrecision=false, staggeringThrow=false },
    speechcraft = { haggling = false, silverTongue = false, merchant = false, fencing = false },
    alchemy = {
        fundamentals = false,
        potionPractical = false, potionAdvanced = false, potionMaster = false,
        poisonPractical = false, poisonAdvanced = false, poisonMaster = false,
        nightVision = false, regeneration = false, immunization = false,
        fortifiedMuscles = false, alchemicalIntellect = false,
    },
    enchanting = { fundamentals = false, experienced = false, expert = false, master = false },
}
for _, group in ipairs(smithingCommon.groups) do active.smithing[group.key] = false end

-- v0.79 static weapon-focus metadata. Numeric balance lives in balance_config.lua.
local FOCUS_TIER1_DEFS = {
    { key='dagger', id='requiem.onehanded.dagger_focus_1', skill='onehanded', subtype='shortblade_1h', cfgGroup='onehanded', nameKey='PerkOneHandedDaggerFocus1Name', descKey='PerkOneHandedDaggerFocus1Description', kind='ap', parent='requiem.onehanded.penetrating_strikes', parentNameKey='PerkOneHandedPenetratingStrikesName', x=0.3, y=0.64 },
    { key='sword', id='requiem.onehanded.sword_focus_1', skill='onehanded', subtype='sword_1h', cfgGroup='onehanded', nameKey='PerkOneHandedSwordFocus1Name', descKey='PerkOneHandedSwordFocus1Description', kind='speed', parent='requiem.onehanded.penetrating_strikes', parentNameKey='PerkOneHandedPenetratingStrikesName', x=0.44, y=0.54 },
    { key='warAxe', id='requiem.onehanded.war_axe_focus_1', skill='onehanded', subtype='waraxe_1h', cfgGroup='onehanded', nameKey='PerkOneHandedWarAxeFocus1Name', descKey='PerkOneHandedWarAxeFocus1Description', kind='damage', parent='requiem.onehanded.penetrating_strikes', parentNameKey='PerkOneHandedPenetratingStrikesName', x=0.8, y=0.64 },
    { key='mace', id='requiem.onehanded.mace_focus_1', skill='onehanded', subtype='mace_1h', cfgGroup='onehanded', nameKey='PerkOneHandedMaceFocus1Name', descKey='PerkOneHandedMaceFocus1Description', kind='power', parent='requiem.onehanded.penetrating_strikes', parentNameKey='PerkOneHandedPenetratingStrikesName', x=0.94, y=0.74 },
    { key='greatsword', id='requiem.twohanded.greatsword_focus_1', skill='twohanded', subtype='greatsword_2h', cfgGroup='twohanded', nameKey='PerkTwoHandedGreatswordFocus1Name', descKey='PerkTwoHandedGreatswordFocus1Description', kind='speed', parent='requiem.twohanded.barbaric_might', parentNameKey='PerkTwoHandedBarbaricMightName', x=0.08, y=0.34 },
    { key='battleaxe', id='requiem.twohanded.battleaxe_focus_1', skill='twohanded', subtype='battleaxe_2h', cfgGroup='twohanded', nameKey='PerkTwoHandedBattleaxeFocus1Name', descKey='PerkTwoHandedBattleaxeFocus1Description', kind='damage', parent='requiem.twohanded.barbaric_might', parentNameKey='PerkTwoHandedBarbaricMightName', x=0.30, y=0.34 },
    { key='warhammer', id='requiem.twohanded.warhammer_focus_1', skill='twohanded', subtype='warhammer_2h', cfgGroup='twohanded', nameKey='PerkTwoHandedWarhammerFocus1Name', descKey='PerkTwoHandedWarhammerFocus1Description', kind='power', parent='requiem.twohanded.barbaric_might', parentNameKey='PerkTwoHandedBarbaricMightName', x=0.70, y=0.34 },
    { key='spear', id='requiem.twohanded.spear_focus_1', skill='twohanded', subtype='spear_2h', cfgGroup='twohanded', nameKey='PerkTwoHandedSpearFocus1Name', descKey='PerkTwoHandedSpearFocus1Description', kind='ap', parent='requiem.twohanded.barbaric_might', parentNameKey='PerkTwoHandedBarbaricMightName', x=0.92, y=0.34 },
}
for _, def in ipairs(FOCUS_TIER1_DEFS) do active.weaponFocusTier1[def.key] = false end

local FOCUS_TIER2_DEFS = {
    { key='dagger', id='requiem.onehanded.dagger_focus_2', skill='onehanded', subtype='shortblade_1h', cfgGroup='onehanded', nameKey='PerkOneHandedDaggerFocus2Name', descKey='PerkOneHandedDaggerFocus2Description', kind='ap', parent='requiem.onehanded.dagger_focus_1', parentNameKey='PerkOneHandedDaggerFocus1Name', x=0.3, y=0.44 },
    { key='sword', id='requiem.onehanded.sword_focus_2', skill='onehanded', subtype='sword_1h', cfgGroup='onehanded', nameKey='PerkOneHandedSwordFocus2Name', descKey='PerkOneHandedSwordFocus2Description', kind='speed', parent='requiem.onehanded.sword_focus_1', parentNameKey='PerkOneHandedSwordFocus1Name', x=0.44, y=0.34 },
    { key='warAxe', id='requiem.onehanded.war_axe_focus_2', skill='onehanded', subtype='waraxe_1h', cfgGroup='onehanded', nameKey='PerkOneHandedWarAxeFocus2Name', descKey='PerkOneHandedWarAxeFocus2Description', kind='damage', parent='requiem.onehanded.war_axe_focus_1', parentNameKey='PerkOneHandedWarAxeFocus1Name', x=0.8, y=0.44 },
    { key='mace', id='requiem.onehanded.mace_focus_2', skill='onehanded', subtype='mace_1h', cfgGroup='onehanded', nameKey='PerkOneHandedMaceFocus2Name', descKey='PerkOneHandedMaceFocus2Description', kind='power', parent='requiem.onehanded.mace_focus_1', parentNameKey='PerkOneHandedMaceFocus1Name', x=0.94, y=0.54 },
    { key='greatsword', id='requiem.twohanded.greatsword_focus_2', skill='twohanded', subtype='greatsword_2h', cfgGroup='twohanded', nameKey='PerkTwoHandedGreatswordFocus2Name', descKey='PerkTwoHandedGreatswordFocus2Description', kind='speed', parent='requiem.twohanded.greatsword_focus_1', parentNameKey='PerkTwoHandedGreatswordFocus1Name', x=0.08, y=0.19 },
    { key='battleaxe', id='requiem.twohanded.battleaxe_focus_2', skill='twohanded', subtype='battleaxe_2h', cfgGroup='twohanded', nameKey='PerkTwoHandedBattleaxeFocus2Name', descKey='PerkTwoHandedBattleaxeFocus2Description', kind='damage', parent='requiem.twohanded.battleaxe_focus_1', parentNameKey='PerkTwoHandedBattleaxeFocus1Name', x=0.30, y=0.19 },
    { key='warhammer', id='requiem.twohanded.warhammer_focus_2', skill='twohanded', subtype='warhammer_2h', cfgGroup='twohanded', nameKey='PerkTwoHandedWarhammerFocus2Name', descKey='PerkTwoHandedWarhammerFocus2Description', kind='power', parent='requiem.twohanded.warhammer_focus_1', parentNameKey='PerkTwoHandedWarhammerFocus1Name', x=0.70, y=0.19 },
    { key='spear', id='requiem.twohanded.spear_focus_2', skill='twohanded', subtype='spear_2h', cfgGroup='twohanded', nameKey='PerkTwoHandedSpearFocus2Name', descKey='PerkTwoHandedSpearFocus2Description', kind='ap', parent='requiem.twohanded.spear_focus_1', parentNameKey='PerkTwoHandedSpearFocus1Name', x=0.92, y=0.19 },
}
for _, def in ipairs(FOCUS_TIER2_DEFS) do active.weaponFocusTier2[def.key] = false end

local FOCUS_TIER3_DEFS = {
    { key='dagger', id='requiem.onehanded.dagger_focus_3', skill='onehanded', subtype='shortblade_1h', cfgGroup='onehanded', nameKey='PerkOneHandedDaggerFocus3Name', descKey='PerkOneHandedDaggerFocus3Description', kind='ap', parent='requiem.onehanded.dagger_focus_2', parentNameKey='PerkOneHandedDaggerFocus2Name', x=0.3, y=0.24 },
    { key='sword', id='requiem.onehanded.sword_focus_3', skill='onehanded', subtype='sword_1h', cfgGroup='onehanded', nameKey='PerkOneHandedSwordFocus3Name', descKey='PerkOneHandedSwordFocus3Description', kind='speed', parent='requiem.onehanded.sword_focus_2', parentNameKey='PerkOneHandedSwordFocus2Name', x=0.44, y=0.14 },
    { key='warAxe', id='requiem.onehanded.war_axe_focus_3', skill='onehanded', subtype='waraxe_1h', cfgGroup='onehanded', nameKey='PerkOneHandedWarAxeFocus3Name', descKey='PerkOneHandedWarAxeFocus3Description', kind='damage', parent='requiem.onehanded.war_axe_focus_2', parentNameKey='PerkOneHandedWarAxeFocus2Name', x=0.8, y=0.24 },
    { key='mace', id='requiem.onehanded.mace_focus_3', skill='onehanded', subtype='mace_1h', cfgGroup='onehanded', nameKey='PerkOneHandedMaceFocus3Name', descKey='PerkOneHandedMaceFocus3Description', kind='power', parent='requiem.onehanded.mace_focus_2', parentNameKey='PerkOneHandedMaceFocus2Name', x=0.94, y=0.34 },
    { key='greatsword', id='requiem.twohanded.greatsword_focus_3', skill='twohanded', subtype='greatsword_2h', cfgGroup='twohanded', nameKey='PerkTwoHandedGreatswordFocus3Name', descKey='PerkTwoHandedGreatswordFocus3Description', kind='speed', parent='requiem.twohanded.greatsword_focus_2', parentNameKey='PerkTwoHandedGreatswordFocus2Name', x=0.08, y=0.05 },
    { key='battleaxe', id='requiem.twohanded.battleaxe_focus_3', skill='twohanded', subtype='battleaxe_2h', cfgGroup='twohanded', nameKey='PerkTwoHandedBattleaxeFocus3Name', descKey='PerkTwoHandedBattleaxeFocus3Description', kind='damage', parent='requiem.twohanded.battleaxe_focus_2', parentNameKey='PerkTwoHandedBattleaxeFocus2Name', x=0.30, y=0.05 },
    { key='warhammer', id='requiem.twohanded.warhammer_focus_3', skill='twohanded', subtype='warhammer_2h', cfgGroup='twohanded', nameKey='PerkTwoHandedWarhammerFocus3Name', descKey='PerkTwoHandedWarhammerFocus3Description', kind='power', parent='requiem.twohanded.warhammer_focus_2', parentNameKey='PerkTwoHandedWarhammerFocus2Name', x=0.70, y=0.05 },
    { key='spear', id='requiem.twohanded.spear_focus_3', skill='twohanded', subtype='spear_2h', cfgGroup='twohanded', nameKey='PerkTwoHandedSpearFocus3Name', descKey='PerkTwoHandedSpearFocus3Description', kind='ap', parent='requiem.twohanded.spear_focus_2', parentNameKey='PerkTwoHandedSpearFocus2Name', x=0.92, y=0.05 },
}
for _, def in ipairs(FOCUS_TIER3_DEFS) do active.weaponFocusTier3[def.key] = false end

local registryAvailable = false
local registered = false

-- Sole save-specific ownership/currency authority. funding records both the
-- permanently learned set and its original paid/free-test provenance.
local stateData = {
    starterUnlocked = false,
    starterPoints = 0,
    funding = {},
    smithingKnowledge = {},
}

local function number(v, fallback)
    v = tonumber(v)
    if v == nil then return fallback or 0.0 end
    return v
end

local function int(v, fallback)
    return math.max(0, math.floor(number(v, fallback or 0) + 0.00001))
end

local function copyTable(value)
    if type(value) ~= 'table' then return value end
    local out = {}
    for k, v in pairs(value) do out[k] = copyTable(v) end
    return out
end

local function normalizeState()
    if type(stateData) ~= 'table' then stateData = {} end
    stateData.starterUnlocked = stateData.starterUnlocked == true
    stateData.starterPoints = int(stateData.starterPoints, 0)
    if type(stateData.funding) ~= 'table' then stateData.funding = {} end
    if type(stateData.smithingKnowledge) ~= 'table' then stateData.smithingKnowledge = {} end
end

local function getBaseSkill(skillId)
    local leveling = I.RequiemLeveling
    if leveling and type(leveling.getSkillBase) == 'function' then
        local ok, value = pcall(leveling.getSkillBase, skillId)
        if ok and value ~= nil then return math.max(0.0, number(value, 0.0)) end
    end
    local getter = NPC.stats and NPC.stats.skills and NPC.stats.skills[skillId]
    if not getter then return 0.0 end
    local ok, stat = pcall(getter, self)
    if not ok or not stat then return 0.0 end
    return math.max(0.0, number(stat.base, 0.0))
end

local function hasSmithingKnowledge(knowledge)
    normalizeState()
    return stateData.smithingKnowledge[knowledge] == true
end

local function ownedPerkRequirement(perkId, labelKey)
    return {
        id = 'requiem.requirement.parent_perk.' .. tostring(perkId),
        -- Both UI links and refund cascades read canonical requirement.graph;
        -- tree.parent is presentation metadata only.
        graph = { kind = 'perk', mode = 'any', perkIds = { perkId } },
        check = function()
            normalizeState()
            if stateData.funding[perkId] ~= nil then return true end
            local group = smithingCommon.byPerkId[perkId]
            return group ~= nil and active.smithing[group.key] == true
        end,
        localizedName = function()
            return l10n('PerkRequirementParent', { perk = l10n(labelKey) })
        end,
    }
end

local function minimumBaseSkillRequirement(skillId, value, labelKey)
    return {
        id = string.format('requiem.requirement.%s.%d', skillId, value),
        check = function()
            return getBaseSkill(skillId) >= value
        end,
        requiemSkillRequirement = true,
        localizedName = function()
            local ok, text = pcall(l10n, labelKey, { value = value })
            if ok and text then return text end
            return string.format('%s %d', skillId, value)
        end,
    }
end

local function grantPoints(amount, reason)
    normalizeState()
    amount = int(amount, 0)
    if amount <= 0 then return 0, stateData.starterPoints end
    stateData.starterUnlocked = true
    stateData.starterPoints = stateData.starterPoints + amount
    if DEBUG then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:Perks] POINT GRANT | +%d | available %d | %s',
            amount, stateData.starterPoints, tostring(reason or 'unspecified')
        )) end
    end
    return amount, stateData.starterPoints
end

-- Developer/bootstrap helper. Unlike grantPoints(), this is idempotent: repeated
-- startup signals only top the available Requiem pool up to the requested
-- minimum and can never duplicate test points.
local function ensureMinimumPerkPoints(target, reason)
    normalizeState()
    target = math.max(0, int(target, 0))
    local current = math.max(0, int(stateData.starterPoints, 0))
    local missing = math.max(0, target - current)
    if missing <= 0 then
        if DEBUG then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:Perks] POINT ENSURE | target %d | available %d | +0 | %s',
                target, current, tostring(reason or 'unspecified')
            )) end
        end
        return 0, current
    end
    return grantPoints(missing, reason or 'minimum perk-point ensure')
end

local function grantStartingPerkPoints()
    normalizeState()
    if stateData.starterUnlocked then
        return 0, stateData.starterPoints
    end
    return grantPoints(int(cfg.startingPerkPoints, 5), 'Requiem tutorial starting points')
end

local function markFundingOnAdd(id)
    normalizeState()
    if stateData.funding[id] ~= nil then return end

    if cfg.freeTestPerks == true then
        stateData.funding[id] = 'freeTest'
        return
    end

    if stateData.starterPoints > 0 then
        stateData.funding[id] = 'requiem'
        stateData.starterPoints = stateData.starterPoints - 1
        if DEBUG then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:Perks] POINT SPEND | %s | remaining %d',
                tostring(id), stateData.starterPoints
            )) end
        end
        return
    end

    -- Acquisition is admitted by the owned registry before this callback.
    -- A direct/internal call without funds is a contract violation.
    error('Requiem perk acquired without sufficient points: '..tostring(id))
end

local function markFundingOnRemove(id)
    normalizeState()
    local source = stateData.funding[id]
    if source == nil then return end
    stateData.funding[id] = nil

    if source == 'requiem' then
        stateData.starterPoints = stateData.starterPoints + 1
        if DEBUG then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:Perks] POINT REFUND | %s | available %d',
                tostring(id), stateData.starterPoints
            )) end
        end
    end
end

local function currentPoints()
    normalizeState()
    return stateData.starterPoints
end

local function pointRequirement(perkId)
    return {
        id = 'requiem.requirement.perk_point.' .. tostring(perkId),
        hideInUi = true,
        check = function()
            normalizeState()
            -- Owned perks must continue satisfying this requirement even when
            -- the remaining pool reaches zero. Acquisition requirements never
            -- erase previously purchased ownership.
            if stateData.funding[perkId] ~= nil then return true end
            if cfg.freeTestPerks == true then return true end
            return stateData.starterPoints > 0
        end,
        localizedName = function()
            return l10n('PerkRequirementRequiemPoint', { points = currentPoints() })
        end,
    }
end

local function descriptionWithPoints(description)
    return tostring(description or '')
end

local function descriptionWithVisibleRequirements(description, requirementLines)
    -- Parent-perk requirements are already visible from the constellation links.
    -- Only the numeric skill requirement belongs in the tooltip. Existing callers
    -- always pass the skill line first.
    local line = requirementLines and requirementLines[1] or nil
    if line == nil or tostring(line) == '' then return descriptionWithPoints(description) end
    local requirements = l10n('PerkVisibleRequirementsHeader') .. '\n' .. tostring(line)
    return descriptionWithPoints(requirements .. '\n\n' .. tostring(description or ''))
end

local function setActive(key, value, id)
    if value == true then
        markFundingOnAdd(id)
    else
        markFundingOnRemove(id)
    end

    active[key] = value == true
    if DEBUG then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:Perks] %s | %s | funding=%s | RequiemPoints=%d | Registry=%s',
            value and 'ADD' or 'REMOVE', tostring(id),
            tostring(stateData.funding[id] or 'none'), stateData.starterPoints,
            tostring(registryAvailable)
        )) end
    end
end

local function setWeaponFocusTier1Active(key, value, id)
    if value == true then markFundingOnAdd(id) else markFundingOnRemove(id) end
    active.weaponFocusTier1[key] = value == true
    if DEBUG then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:MeleePerks] %s | %s | focus=%s | points=%d',
            value and 'ADD' or 'REMOVE', tostring(id), tostring(key), currentPoints()
        )) end
    end
end

local function setWeaponFocusTier2Active(key, value, id)
    if value == true then markFundingOnAdd(id) else markFundingOnRemove(id) end
    active.weaponFocusTier2[key] = value == true
    if DEBUG then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:MeleePerks] %s | %s | focus2=%s | points=%d',
            value and 'ADD' or 'REMOVE', tostring(id), tostring(key), currentPoints()
        )) end
    end
end

local function setWeaponFocusTier3Active(key, value, id)
    if value == true then markFundingOnAdd(id) else markFundingOnRemove(id) end
    active.weaponFocusTier3[key] = value == true
    if DEBUG then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:MeleePerks] %s | %s | focus3=%s | points=%d',
            value and 'ADD' or 'REMOVE', tostring(id), tostring(key), currentPoints()
        )) end
    end
end

local function syncMysticBanishmentMarker(enabled)
    local pcfg = ((cfg.conjuration or {}).mysticBanishment or {})
    local abilityId = tostring(pcfg.markerAbilityId or 'requiem_mystic_banishment_marker_ability')
    local okSpells, spells = pcall(Actor.spells, self)
    if not okSpells or not spells then return false end
    if enabled == true then
        pcall(spells.add, spells, abilityId)
    else
        pcall(spells.remove, spells, abilityId)
    end
    return true
end

local function setConjurationActive(key, value, id)
    if value == true then markFundingOnAdd(id) else markFundingOnRemove(id) end
    active.conjuration[key] = value == true
    if key == 'mysticBanishment' then syncMysticBanishmentMarker(value == true) end
    if DEBUG then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:ConjurationPerks] %s | %s | key=%s | points=%d',
            value and 'ADD' or 'REMOVE', tostring(id), tostring(key), currentPoints()
        )) end
    end
end

local function setAlterationActive(key, value, id)
    if value == true then markFundingOnAdd(id) else markFundingOnRemove(id) end
    active.alteration[key] = value == true
    if DEBUG then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:AlterationPerks] %s | %s | key=%s | points=%d',
            value and 'ADD' or 'REMOVE', tostring(id), tostring(key), currentPoints()
        )) end
    end
end

local function setDestructionActive(key,value,id)
    if value == true then markFundingOnAdd(id) else markFundingOnRemove(id) end
    active.destruction[key]=value==true
end

local function setMysticismActive(key, value, id)
    if value == true then markFundingOnAdd(id) else markFundingOnRemove(id) end
    active.mysticism[key] = value == true
end

local function setRestorationActive(key,value,id)
    if value == true then markFundingOnAdd(id) else markFundingOnRemove(id) end
    active.restoration[key]=value==true
end
local restorationPerkSuffix={empoweredCasting='empowered_casting',
    focusedMind='focused_mind',improvedHealing='improved_healing'}

local function setIllusionActive(key,value,id)
    if value == true then markFundingOnAdd(id) else markFundingOnRemove(id) end
    active.illusion[key]=value==true
end

local function setArmorCastingActive(branch, key, value, id)
    if value == true then markFundingOnAdd(id) else markFundingOnRemove(id) end
    active[branch][key] = value == true
    if DEBUG then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:ArmorCastingPerks] %s | %s | branch=%s key=%s | points=%d',
            value and 'ADD' or 'REMOVE', tostring(id), tostring(branch), tostring(key), currentPoints()
        )) end
    end
end

local function setEvasionActive(key, value, id)
    if value == true then markFundingOnAdd(id) else markFundingOnRemove(id) end
    active.evasion[key] = value == true
    if DEBUG then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:EvasionPerks] %s | %s | key=%s | points=%d',
            value and 'ADD' or 'REMOVE', tostring(id), tostring(key), currentPoints()
        )) end
    end
end

local function setArmorPhysicalActive(key, value, id)
    if value == true then markFundingOnAdd(id) else markFundingOnRemove(id) end
    active.armor[key] = value == true
    if DEBUG then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:ArmorPhysicalPerks] %s | %s | key=%s | points=%d',
            value and 'ADD' or 'REMOVE', tostring(id), tostring(key), currentPoints()
        )) end
    end
end

local function setSneakActive(key, value, id)
    if value == true then markFundingOnAdd(id) else markFundingOnRemove(id) end
    active.sneak[key] = value == true
    if DEBUG then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:SneakPerks] %s | %s | key=%s | points=%d',
            value and 'ADD' or 'REMOVE', tostring(id), tostring(key), currentPoints()
        )) end
    end
end

local function setSecurityActive(key, value, id)
    if value == true then markFundingOnAdd(id) else markFundingOnRemove(id) end
    active.security[key] = value == true
    if DEBUG then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:SecurityPerks] %s | %s | key=%s | points=%d',
            value and 'ADD' or 'REMOVE', tostring(id), tostring(key), currentPoints()
        )) end
    end
end

local function setPickpocketActive(key, value, id)
    if value == true then markFundingOnAdd(id) else markFundingOnRemove(id) end
    active.pickpocket[key] = value == true
    if DEBUG then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:PickpocketPerks] %s | %s | key=%s | points=%d',
            value and 'ADD' or 'REMOVE', tostring(id), tostring(key), currentPoints()
        )) end
    end
end

local function setMarksmanActive(key, value, id)
    if value == true then markFundingOnAdd(id) else markFundingOnRemove(id) end
    active.marksman[key] = value == true
    if DEBUG then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:MarksmanPerks] %s | %s | key=%s | points=%d',
            value and 'ADD' or 'REMOVE', tostring(id), tostring(key), currentPoints()
        )) end
    end
end

local function setSpeechcraftActive(key, value, id)
    if value == true then markFundingOnAdd(id) else markFundingOnRemove(id) end
    active.speechcraft[key] = value == true
    if DEBUG then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:SpeechcraftPerks] %s | %s | key=%s | points=%d',
            value and 'ADD' or 'REMOVE', tostring(id), tostring(key), currentPoints()
        )) end
    end
end

local function alchemyStatus()
    local acfg = cfg.alchemy or {}
    local root = acfg.fundamentals or {}
    local pcfg = acfg.potions or {}
    local xcfg = acfg.poisons or {}
    local canBrew = active.alchemy.fundamentals == true
    local rootCap = canBrew and tostring(root.tierCap or 'cheap') or 'bargain'

    local potionRank, potionCap = canBrew and 1 or 0, rootCap
    if canBrew and active.alchemy.potionPractical then potionRank, potionCap = 2, tostring((pcfg.practical or {}).tierCap or 'standard') end
    if canBrew and active.alchemy.potionAdvanced then potionRank, potionCap = 3, tostring((pcfg.advanced or {}).tierCap or 'quality') end
    if canBrew and active.alchemy.potionMaster then potionRank, potionCap = 4, tostring((pcfg.master or {}).tierCap or 'exclusive') end

    local poisonRank, poisonCap = canBrew and 1 or 0, rootCap
    if canBrew and active.alchemy.poisonPractical then poisonRank, poisonCap = 2, tostring((xcfg.practical or {}).tierCap or 'standard') end
    if canBrew and active.alchemy.poisonAdvanced then poisonRank, poisonCap = 3, tostring((xcfg.advanced or {}).tierCap or 'quality') end
    if canBrew and active.alchemy.poisonMaster then poisonRank, poisonCap = 4, tostring((xcfg.master or {}).tierCap or 'exclusive') end

    return {
        fundamentals = canBrew, canBrew = canBrew,
        potionPractical = active.alchemy.potionPractical == true,
        potionAdvanced = active.alchemy.potionAdvanced == true,
        potionMaster = active.alchemy.potionMaster == true,
        poisonPractical = active.alchemy.poisonPractical == true,
        poisonAdvanced = active.alchemy.poisonAdvanced == true,
        poisonMaster = active.alchemy.poisonMaster == true,
        nightVision = active.alchemy.nightVision == true,
        regeneration = active.alchemy.regeneration == true,
        immunization = active.alchemy.immunization == true,
        fortifiedMuscles = active.alchemy.fortifiedMuscles == true,
        alchemicalIntellect = active.alchemy.alchemicalIntellect == true,
        potionRank = potionRank, poisonRank = poisonRank,
        potionTierCapKey = potionCap, poisonTierCapKey = poisonCap,
        -- Compatibility for existing positive-potion consumers.
        rank = potionRank, tierCapKey = potionCap,
    }
end

local function publishAlchemyPerkCap()
    local status = alchemyStatus()
    core.sendGlobalEvent('RequiemAlchemyPerkCapChanged', {
        actor = self, canBrew = status.canBrew, rank = status.rank, tierKey = status.tierCapKey,
        potionRank = status.potionRank, poisonRank = status.poisonRank,
        potionTierKey = status.potionTierCapKey, poisonTierKey = status.poisonTierCapKey,
        poisonPractical = status.poisonPractical,
    })
end

local function setAlchemyActive(key, value, id)
    if value == true then markFundingOnAdd(id) else markFundingOnRemove(id) end
    active.alchemy[key] = value == true
    publishAlchemyPerkCap()
    if DEBUG then
        local status = alchemyStatus()
        if requiemDebugEnabled() then print(string.format('[Requiem:AlchemyPerks] %s | %s | key=%s | rank=%d | cap=%s | points=%d',
            value and 'ADD' or 'REMOVE', tostring(id), tostring(key), status.rank, status.tierCapKey, currentPoints())) end
    end
end

local function alchemyMutationBonuses()
    local mcfg = ((cfg.alchemy or {}).mutations or {})
    if mcfg.enabled == false then
        return {
            nightVision=false, regeneration=false, immunization=false,
            fortifiedMuscles=false, alchemicalIntellect=false,
            healthPercentMaxPerSecond=0.0, fatigueRegenerationPercent=0.0,
            commonDiseaseResistancePercent=0.0, blightDiseaseResistancePercent=0.0,
            poisonResistancePercent=0.0, strength=0.0, intelligence=0.0,
        }
    end

    local regeneration = mcfg.regeneration or {}
    local immunization = mcfg.immunization or {}
    local muscles = mcfg.fortifiedMuscles or {}
    local intellect = mcfg.alchemicalIntellect or {}
    return {
        nightVision = active.alchemy.nightVision == true,
        regeneration = active.alchemy.regeneration == true,
        immunization = active.alchemy.immunization == true,
        fortifiedMuscles = active.alchemy.fortifiedMuscles == true,
        alchemicalIntellect = active.alchemy.alchemicalIntellect == true,

        healthPercentMaxPerSecond = active.alchemy.regeneration and math.max(0.0, number(regeneration.healthPercentMaxPerSecond, 0.10)) or 0.0,
        fatigueRegenerationPercent = active.alchemy.regeneration and math.max(0.0, number(regeneration.fatigueRegenerationPercent, 10.0)) or 0.0,
        commonDiseaseResistancePercent = active.alchemy.immunization and math.max(0.0, number(immunization.commonDiseaseResistancePercent, 25.0)) or 0.0,
        blightDiseaseResistancePercent = active.alchemy.immunization and math.max(0.0, number(immunization.blightDiseaseResistancePercent, 25.0)) or 0.0,
        poisonResistancePercent = active.alchemy.immunization and math.max(0.0, number(immunization.poisonResistancePercent, 25.0)) or 0.0,
        strength = active.alchemy.fortifiedMuscles and math.max(0.0, number(muscles.strengthBonus, 10.0)) or 0.0,
        intelligence = active.alchemy.alchemicalIntellect and math.max(0.0, number(intellect.intelligenceBonus, 10.0)) or 0.0,
    }
end

local function enchantingStatus()
    local ecfg = cfg.enchanting or {}
    local fundamentals = active.enchanting.fundamentals == true
    local experienced = active.enchanting.experienced == true
    local expert = active.enchanting.expert == true
    local master = active.enchanting.master == true

    local maxSoulPower = 0
    if fundamentals then maxSoulPower = math.max(maxSoulPower, number((ecfg.fundamentals or {}).maxSoulPower, 60)) end
    if experienced then maxSoulPower = math.max(maxSoulPower, number((ecfg.experienced or {}).maxSoulPower, 120)) end
    if expert then maxSoulPower = math.max(maxSoulPower, number((ecfg.expert or {}).maxSoulPower, 180)) end
    if master then maxSoulPower = math.max(maxSoulPower, number((ecfg.master or {}).maxSoulPower, 600)) end

    local skill = getBaseSkill('enchant')
    local rootSkill = math.max(0.0, number((ecfg.fundamentals or {}).minimumBaseSkill, 5))
    local maximumReduction = math.max(0.0, math.min(0.95, number((ecfg.fundamentals or {}).maximumWeaponChargeCostReduction, 0.40)))
    local chargeReduction = 0.0
    if fundamentals then
        local denominator = math.max(1.0, 100.0 - rootSkill)
        local t = math.max(0.0, math.min(1.0, (skill - rootSkill) / denominator))
        chargeReduction = maximumReduction * t
    end

    return {
        fundamentals = fundamentals,
        experienced = experienced,
        expert = expert,
        master = master,
        canEnchant = fundamentals,
        canRecharge = fundamentals,
        canDisenchant = fundamentals,
        maxSoulPower = maxSoulPower,
        maxEffects = master and math.max(2, int((ecfg.master or {}).maxEffects, 2)) or 1,
        skill = skill,
        weaponChargeCostReduction = chargeReduction,
    }
end

local function setEnchantingActive(key, value, id)
    if value == true then markFundingOnAdd(id) else markFundingOnRemove(id) end
    active.enchanting[key] = value == true
    if DEBUG then
        local status = enchantingStatus()
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:EnchantingPerks] %s | %s | key=%s | soulCap=%.0f | maxEffects=%d | weaponChargeReduction=%.1f%% | points=%d',
            value and 'ADD' or 'REMOVE', tostring(id), tostring(key),
            status.maxSoulPower, status.maxEffects, status.weaponChargeCostReduction * 100.0, currentPoints()
        )) end
    end
end

local smithingResyncDelay = nil

local function syncSmithingKnowledge(knowledge)
    normalizeState()
    local count = smithingGate.syncKnowledge(knowledge, active.smithing, stateData.smithingKnowledge)
    if DEBUG then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:SmithingPerks] RECIPE SYNC | knowledge=%s | learned=%s | recipes=%d',
            tostring(knowledge), tostring(hasSmithingKnowledge(knowledge)), count
        )) end
    end
    return count
end

local function syncAllSmithingRecipes()
    normalizeState()
    return smithingGate.syncAll(active.smithing, stateData.smithingKnowledge)
end

local function setSmithingActive(perkKey, value, perkId)
    if value == true then
        markFundingOnAdd(perkId)
    else
        markFundingOnRemove(perkId)
    end
    active.smithing[perkKey] = value == true
    local count = syncAllSmithingRecipes()
    if DEBUG then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:SmithingPerks] %s | %s | capability=%s | recipesResynced=%d | points=%d',
            value and 'ADD' or 'REMOVE', tostring(perkId), tostring(perkKey), count, currentPoints()
        )) end
    end
end

local function installSmithingRecipeGate()
    local smithCfg = cfg.smithing or {}
    if smithCfg.enabled == false or smithCfg.gateRecipes == false then return end
    local ok, total, err = smithingGate.install()
    if not ok then
        if DEBUG then if requiemDebugEnabled() then print('[Requiem:SmithingPerks] Recipe gate unavailable: ' .. tostring(err)) end end
        return
    end
    normalizeState()
    smithingGate.syncAll(active.smithing, stateData.smithingKnowledge)
    if DEBUG then
        local counts = smithingGate.counts()
        local parts = {}
        for knowledge, _ in pairs(smithingKnowledgeDefs) do
            parts[#parts + 1] = string.format('%s=%d', knowledge, counts[knowledge] or 0)
        end
        table.sort(parts)
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:SmithingPerks] Recipe gate installed | total=%d | rule=BOOK+PERK | %s%s',
            total or 0, table.concat(parts, ' | '), err and (' | warning=' .. tostring(err)) or ''
        )) end
    end
end

local function learnSmithingKnowledge(data)
    if type(data) ~= 'table' then return end
    local knowledge = tostring(data.knowledge or '')
    local def = smithingKnowledgeDefs[knowledge]
    if not def then return end

    normalizeState()
    local first = stateData.smithingKnowledge[knowledge] ~= true
    stateData.smithingKnowledge[knowledge] = true

    -- Reading the book teaches recipes immediately, but each individual recipe
    -- still remains hidden until its technical capability perk is owned.
    smithingResyncDelay = 0.20
    syncSmithingKnowledge(knowledge)

    if first then
        if DEBUG then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:SmithingPerks] BOOK READ | %s -> %s | source=%s | rule=recipe-knowledge-only',
                tostring(data.recordId or '?'), knowledge, tostring(data.source or '?')
            )) end
        end
        local bookName = def.displayNameKey and l10n(def.displayNameKey) or knowledge
        pcall(ui.showMessage, l10n('SmithingKnowledgeLearned', { book = bookName }))
    end
end

local function treeName(key)
    return l10n(key)
end

local registry = perkRegistry.new {
    isOwned = function(id)
        normalizeState()
        return stateData.funding[id] ~= nil
    end,
    capture = function() return { state=copyTable(stateData), active=copyTable(active) } end,
    restore = function(saved)
        stateData=copyTable(saved.state)
        active=copyTable(saved.active)
        syncMysticBanishmentMarker(active.conjuration.mysticBanishment == true)
        publishAlchemyPerkCap()
        installSmithingRecipeGate()
    end,
}

local function frameworkRequirements(framework)
    if framework and type(framework.requirements) == 'function' then
        local ok, result = pcall(framework.requirements)
        if ok and type(result) == 'table' then return result end
    end
    return nil
end

local function registerTreePerk(framework, perk, tree)
    -- General Requiem UI rule: every perk tooltip shows its numeric skill
    -- requirement. Parent requirements stay visual-only through tree links.
    local skillLine = nil
    for _, requirement in ipairs(perk.requirements or {}) do
        if requirement.requiemSkillRequirement == true and type(requirement.localizedName) == 'function' then
            local ok, line = pcall(requirement.localizedName)
            if ok and line then skillLine = tostring(line); break end
        end
    end
    if skillLine and type(perk.localizedDescription) == 'function' then
        local original = perk.localizedDescription
        perk.localizedDescription = function()
            local text = tostring(original() or '')
            if string.find(text, skillLine, 1, true) then return text end
            local visible = l10n('PerkVisibleRequirementsHeader') .. '\n' .. skillLine
            local split = string.find(text, '\n\n', 1, true)
            if split then
                return string.sub(text, 1, split + 1) .. visible .. '\n\n' .. string.sub(text, split + 2)
            end
            return visible .. '\n\n' .. text
        end
    end
    local decorated = perkTreeUi.withTree(perk, tree)
    framework.registerPerk(decorated)
end

-- v0.96z81cb: the third Alchemy branch permanently alters the body.
-- It is intentionally independent of potion/poison quality caps; only the
-- shared Fundamentals root is required before entering the mutation branch.
local function registerAlchemyMutationPerks(framework, alchemyCfg, R, skillsSection)
    local mcfg = (alchemyCfg and alchemyCfg.mutations) or {}
    if mcfg.enabled == false then return 0 end

    local defs = {
        {
            key='nightVision', id='requiem.alchemy.night_vision',
            name='PerkAlchemyNightVisionName', desc='PerkAlchemyNightVisionDescription',
            req=int((mcfg.nightVision or {}).minimumBaseSkill, 25),
            parent='requiem.alchemy.fundamentals', parentName='PerkAlchemyFundamentalsName',
            order=80, x=0.50, y=0.68,
        },
        {
            key='regeneration', id='requiem.alchemy.regeneration',
            name='PerkAlchemyRegenerationName', desc='PerkAlchemyRegenerationDescription',
            req=int((mcfg.regeneration or {}).minimumBaseSkill, 50),
            parent='requiem.alchemy.night_vision', parentName='PerkAlchemyNightVisionName',
            order=90, x=0.50, y=0.49,
        },
        {
            key='immunization', id='requiem.alchemy.immunization',
            name='PerkAlchemyImmunizationName', desc='PerkAlchemyImmunizationDescription',
            req=int((mcfg.immunization or {}).minimumBaseSkill, 75),
            parent='requiem.alchemy.regeneration', parentName='PerkAlchemyRegenerationName',
            order=100, x=0.50, y=0.30,
        },
        {
            key='fortifiedMuscles', id='requiem.alchemy.fortified_muscles',
            name='PerkAlchemyFortifiedMusclesName', desc='PerkAlchemyFortifiedMusclesDescription',
            req=int((mcfg.fortifiedMuscles or {}).minimumBaseSkill, 75),
            parent='requiem.alchemy.immunization', parentName='PerkAlchemyImmunizationName',
            order=110, x=0.42, y=0.11,
        },
        {
            key='alchemicalIntellect', id='requiem.alchemy.alchemical_intellect',
            name='PerkAlchemyAlchemicalIntellectName', desc='PerkAlchemyAlchemicalIntellectDescription',
            req=int((mcfg.alchemicalIntellect or {}).minimumBaseSkill, 100),
            parent='requiem.alchemy.immunization', parentName='PerkAlchemyImmunizationName',
            order=120, x=0.58, y=0.11,
        },
    }

    for _, def in ipairs(defs) do
        local requirements = { minimumBaseSkillRequirement('alchemy', def.req, 'PerkRequirementAlchemy') }
        if def.parent then
            requirements[#requirements + 1] = (R and type(R.hasPerk) == 'function')
                and R.hasPerk(def.parent)
                or ownedPerkRequirement(def.parent, def.parentName)
        end
        requirements[#requirements + 1] = pointRequirement(def.id)

        local perkKey, perkId, nameKey, descKey, req, parentId, order, x, y =
            def.key, def.id, def.name, def.desc, def.req, def.parent, def.order, def.x, def.y
        registerTreePerk(framework, {
            id = perkId,
            requirements = requirements,
            cost = 0,
            art = 'textures\\levelup\\mage',
            localizedName = function() return l10n(nameKey) end,
            localizedDescription = function()
                local params = {}
                if perkKey == 'nightVision' then
                    params.magnitude = math.floor(math.max(0.0, number((mcfg.nightVision or {}).magnitude, 50.0)) + 0.5)
                elseif perkKey == 'regeneration' then
                    params.health = number((mcfg.regeneration or {}).healthPercentMaxPerSecond, 0.10)
                    params.fatigue = number((mcfg.regeneration or {}).fatigueRegenerationPercent, 10.0)
                elseif perkKey == 'immunization' then
                    params.disease = number((mcfg.immunization or {}).commonDiseaseResistancePercent, 25.0)
                    params.blight = number((mcfg.immunization or {}).blightDiseaseResistancePercent, 25.0)
                    params.poison = number((mcfg.immunization or {}).poisonResistancePercent, 25.0)
                elseif perkKey == 'fortifiedMuscles' then
                    params.strength = number((mcfg.fortifiedMuscles or {}).strengthBonus, 10.0)
                elseif perkKey == 'alchemicalIntellect' then
                    params.intelligence = number((mcfg.alchemicalIntellect or {}).intelligenceBonus, 10.0)
                end
                return descriptionWithVisibleRequirements(
                    l10n(descKey, params),
                    { l10n('PerkRequirementAlchemy', { value = req }) }
                )
            end,
            onAdd = function() setAlchemyActive(perkKey, true, perkId) end,
            onRemove = function() setAlchemyActive(perkKey, false, perkId) end,
        }, {
            id='alchemy', type=skillsSection, group=treeName('PerkTreeAlchemyName'),
            order=order, x=x, y=y, parent=parentId,
        })
    end
    return #defs
end

local function logFrameworkUiCapabilities(framework)
    if not DEBUG or type(framework) ~= 'table' then return end
    local keys = {}
    for key, value in pairs(framework) do
        if type(value) == 'function' then keys[#keys + 1] = tostring(key) end
    end
    table.sort(keys)
    if requiemDebugEnabled() then print('[Requiem:PerkTreeUI] Requiem registry API: ' .. table.concat(keys, ', ')) end
end

local function registerPerks()
    if registered or cfg.enabled == false then return end
    local framework = registry
    registryAvailable = true
    logFrameworkUiCapabilities(framework)

    local oneMasterCfg = cfg.oneHandedMastery or {}
    local oneMaster2Cfg = cfg.oneHandedMastery2 or {}
    local onePenCfg = cfg.oneHandedPenetratingStrikes or {}
    local oneFlurry1Cfg = cfg.oneHandedFlurry1 or {}
    local oneFlurry2Cfg = cfg.oneHandedFlurry2 or {}
    local oneStormCfg = cfg.oneHandedStormOfSteel or {}
    local onePowerfulCfg = cfg.oneHandedPowerfulStrike or {}
    local oneChargeCfg = cfg.oneHandedPowerfulCharge or {}
    local oneStunningCfg = cfg.oneHandedStunningCharge or {}
    local twoMasterCfg = cfg.twoHandedMastery or {}
    local twoMaster2Cfg = cfg.twoHandedMastery2 or {}
    local twoBarbaricCfg = cfg.twoHandedBarbaricMight or {}
    local twoDevastatingCfg = cfg.twoHandedDevastatingStrike or {}
    local twoChargeCfg = cfg.twoHandedDevastatingCharge or {}
    local twoCleaveCfg = cfg.twoHandedCleave or {}
    local twoDevCleaveCfg = cfg.twoHandedDevastatingCleave or {}
    local twoMightyCfg = cfg.twoHandedMightyStrike or {}
    local focusTier1Cfg = cfg.weaponFocusTier1 or {}
    local blockCfg = cfg.block or {}
    local conjCfg = cfg.conjuration or {}
    local altCfg = cfg.alteration or {}
    local evasionCfg = cfg.evasion or {}
    local armorCfg = cfg.armor or {}
    local sneakCfg = cfg.sneak or {}
    local securityCfg = cfg.security or {}
    local pickpocketCfg = cfg.pickpocket or {}
    local marksmanCfg = cfg.marksman or {}
    local speechcraftCfg = cfg.speechcraft or {}
    local alchemyCfg = cfg.alchemy or {}
    local enchantingCfg = cfg.enchanting or {}
    local impactResistanceCfg = ((((balance.combat or {}).impact or {}).impactResistance) or {})
    local impactTrainingWeights = impactResistanceCfg.classTrainingWeights or {}
    local impactTrainingMaximum = math.max(0.0, number(impactResistanceCfg.maximumTrainingResistance, 0.20))
    local evasionTrainingImpactMax = impactTrainingMaximum * math.max(0.0, number(impactTrainingWeights.lightarmor, 0.33)) * 100.0
    local armorMediumTrainingImpactMax = impactTrainingMaximum * math.max(0.0, number(impactTrainingWeights.mediumarmor, 0.67)) * 100.0
    local armorHeavyTrainingImpactMax = impactTrainingMaximum * math.max(0.0, number(impactTrainingWeights.heavyarmor, 1.00)) * 100.0
    local armorConditioningReq = int((armorCfg.conditioning or {}).minimumBaseSkill, 5)
    local armorRelentlessReq = int((armorCfg.relentlessOnslaught or {}).minimumBaseSkill, 20)
    local armorCombatTrainingReq = int((armorCfg.combatTraining or {}).minimumBaseSkill, 25)
    local armorFortitudeReq = int((armorCfg.fortitude or {}).minimumBaseSkill, 50)
    local armorPowerReq = int((armorCfg.powerOfTheCombatant or {}).minimumBaseSkill, 75)
    local armorJuggernautReq = int((armorCfg.juggernaut or {}).minimumBaseSkill, 100)
    local skillsSection = treeName('PerkTreeSkillsSection')
    local R = frameworkRequirements(framework)

    local oneMasterReq = int(oneMasterCfg.minimumBaseSkill, 5)
    local oneMaster2Req = int(oneMaster2Cfg.minimumBaseSkill, 5)
    local onePenReq = int(onePenCfg.minimumBaseSkill, 20)
    local oneFlurry1Req = int(oneFlurry1Cfg.minimumBaseSkill, 25)
    local oneFlurry2Req = int(oneFlurry2Cfg.minimumBaseSkill, 50)
    local oneStormReq = int(oneStormCfg.minimumBaseSkill, 75)
    local onePowerfulReq = int(onePowerfulCfg.minimumBaseSkill, 50)
    local oneChargeReq = int(oneChargeCfg.minimumBaseSkill, 50)
    local oneStunningReq = int(oneStunningCfg.minimumBaseSkill, 100)
    local twoMasterReq = int(twoMasterCfg.minimumBaseSkill, 5)
    local twoMaster2Req = int(twoMaster2Cfg.minimumBaseSkill, 5)
    local twoBarbaricReq = int(twoBarbaricCfg.minimumBaseSkill, 20)
    local twoDevastatingReq = int(twoDevastatingCfg.minimumBaseSkill, 50)
    local twoChargeReq = int(twoChargeCfg.minimumBaseSkill, 50)
    local twoCleaveReq = int(twoCleaveCfg.minimumBaseSkill, 75)
    local twoDevCleaveReq = int(twoDevCleaveCfg.minimumBaseSkill, 100)
    local twoMightyReq = int(twoMightyCfg.minimumBaseSkill, 100)
    local blockImprovedReq = int((blockCfg.improvedBlocking or {}).minimumBaseSkill, 5)
    local blockStrongReq = int((blockCfg.strongGrip or {}).minimumBaseSkill, 20)
    local blockParryReq = int((blockCfg.masterfulParry or {}).minimumBaseSkill, 25)
    local blockExperiencedReq = int((blockCfg.experiencedBlocking or {}).minimumBaseSkill, 40)
    local blockElementalReq = int((blockCfg.elementalProtection or {}).minimumBaseSkill, 50)
    local blockDefensiveReq = int((blockCfg.defensiveStance or {}).minimumBaseSkill, 75)
    local blockChargeReq = int((blockCfg.unstoppableCharge or {}).minimumBaseSkill, 100)
    local evasionAgilityReq = int((evasionCfg.agility or {}).minimumBaseSkill, 5)
    local evasionDodgeReq = int((evasionCfg.dodge or {}).minimumBaseSkill, 20)
    local evasionFinesseReq = int((evasionCfg.finesse or {}).minimumBaseSkill, 25)
    local evasionAgileReq = int((evasionCfg.agileSpellcasting or {}).minimumBaseSkill, 30)
    local evasionDexterityReq = int((evasionCfg.dexterity or {}).minimumBaseSkill, 50)
    local evasionVexingReq = int((evasionCfg.vexingFlanker or {}).minimumBaseSkill, 50)
    local evasionWindReq = int((evasionCfg.windWalker or {}).minimumBaseSkill, 75)
    local evasionMeteoricReq = int((evasionCfg.meteoricReflexes or {}).minimumBaseSkill, 100)
    local sneakStealth1Req = int((sneakCfg.stealth1 or {}).minimumBaseSkill, 5)
    local sneakStealth2Req = int((sneakCfg.stealth2 or {}).minimumBaseSkill, 20)
    local sneakMuffledReq = int((sneakCfg.muffledMovement or {}).minimumBaseSkill, 25)
    local sneakAcrobaticsReq = int((sneakCfg.acrobatics or {}).minimumBaseSkill, 75)
    local sneakShadowrunnerReq = int((sneakCfg.shadowrunner or {}).minimumBaseSkill, 100)
    local sneakDeftStrikeReq = int((sneakCfg.deftStrike or {}).minimumBaseSkill, 25)
    local sneakAnatomicalLoreReq = int((sneakCfg.anatomicalLore or {}).minimumBaseSkill, 50)
    local sneakAdvancedAnatomicalLoreReq = int((sneakCfg.advancedAnatomicalLore or {}).minimumBaseSkill, 75)
    local securityCheapTricksReq = int((securityCfg.cheapTricks or {}).minimumBaseSkill, 5)
    local securityLocksmithingLoreReq = int((securityCfg.locksmithingLore or {}).minimumBaseSkill, 45)
    local securityMasterlyLockpickingReq = int((securityCfg.masterlyLockpicking or {}).minimumBaseSkill, 90)
    local pickpocketNimbleReq = int((pickpocketCfg.nimbleFingers or {}).minimumBaseSkill, 5)
    local pickpocketSkilledReq = int((pickpocketCfg.skilledPickpocket or {}).minimumBaseSkill, 45)
    local pickpocketMasterReq = int((pickpocketCfg.masterPickpocket or {}).minimumBaseSkill, 90)
    local marksmanTrainingReq = int((marksmanCfg.rangedCombatTraining or {}).minimumBaseSkill, 5)
    local marksmanRangerReq = int((marksmanCfg.ranger or {}).minimumBaseSkill, 15)
    local marksmanEagleEyeReq = int((marksmanCfg.eagleEye or {}).minimumBaseSkill, 25)
    local marksmanFocusReq = int((marksmanCfg.marksmanFocus or {}).minimumBaseSkill, 50)
    local marksmanPreciseReq = int((marksmanCfg.preciseAim or {}).minimumBaseSkill, 20)
    local marksmanStaggeringThrowReq = int((marksmanCfg.staggeringThrow or {}).minimumBaseSkill, 20)
    local marksmanPiercingReq = int((marksmanCfg.piercingShot or {}).minimumBaseSkill, 45)
    local marksmanPenetratingReq = int((marksmanCfg.penetratingShot or {}).minimumBaseSkill, 80)
    local marksmanQuickShotReq = int((marksmanCfg.quickShot or {}).minimumBaseSkill, 60)
    local marksmanRapidReloadReq = int((marksmanCfg.rapidReload or {}).minimumBaseSkill, 60)
    local marksmanPowerShotReq = int((marksmanCfg.powerShot or {}).minimumBaseSkill, 75)
    local marksmanStunningPrecisionReq = int((marksmanCfg.stunningPrecision or {}).minimumBaseSkill, 100)
    local speechcraftHagglingReq = int((speechcraftCfg.haggling or {}).minimumBaseSkill, 5)
    local speechcraftSilverTongueReq = int((speechcraftCfg.silverTongue or {}).minimumBaseSkill, 25)
    local speechcraftMerchantReq = int((speechcraftCfg.merchant or {}).minimumBaseSkill, 50)
    local speechcraftFencingReq = int((speechcraftCfg.fencing or {}).minimumBaseSkill, 100)
    local alchemyFundamentalsReq = int((alchemyCfg.fundamentals or {}).minimumBaseSkill, 5)
    local alchemyPotionCfg = alchemyCfg.potions or {}
    local alchemyPoisonCfg = alchemyCfg.poisons or {}
    local alchemyPotionPracticalReq = int((alchemyPotionCfg.practical or {}).minimumBaseSkill, 25)
    local alchemyPotionAdvancedReq = int((alchemyPotionCfg.advanced or {}).minimumBaseSkill, 50)
    local alchemyPotionMasterReq = int((alchemyPotionCfg.master or {}).minimumBaseSkill, 75)
    local alchemyPoisonPracticalReq = int((alchemyPoisonCfg.practical or {}).minimumBaseSkill, 25)
    local alchemyPoisonAdvancedReq = int((alchemyPoisonCfg.advanced or {}).minimumBaseSkill, 50)
    local alchemyPoisonMasterReq = int((alchemyPoisonCfg.master or {}).minimumBaseSkill, 75)
    local enchantingFundamentalsReq = int((enchantingCfg.fundamentals or {}).minimumBaseSkill, 5)
    local enchantingExperiencedReq = int((enchantingCfg.experienced or {}).minimumBaseSkill, 40)
    local enchantingExpertReq = int((enchantingCfg.expert or {}).minimumBaseSkill, 70)
    local enchantingMasterReq = int((enchantingCfg.master or {}).minimumBaseSkill, 100)
    local armorCastingReq = {
        combatCasting = int((armorCfg.combatCasting or {}).minimumBaseSkill, 25),
        combatTrance = int((armorCfg.combatTrance or {}).minimumBaseSkill, 50),
        combatMeditation = int((armorCfg.combatMeditation or {}).minimumBaseSkill, 75),
        battleMage = int((armorCfg.battleMage or {}).minimumBaseSkill, 100),
    }
    local conjReq = {
        novice = int((conjCfg.novice or {}).minimumBaseSkill, 0),
        apprentice = int((conjCfg.apprentice or {}).minimumBaseSkill, 25),
        adept = int((conjCfg.adept or {}).minimumBaseSkill, 50),
        expert = int((conjCfg.expert or {}).minimumBaseSkill, 75),
        master = int((conjCfg.master or {}).minimumBaseSkill, 100),
        empoweredCasting = int((conjCfg.empoweredCasting or {}).minimumBaseSkill, 25),
        cognitiveFlexibility1 = int((conjCfg.cognitiveFlexibility1 or {}).minimumBaseSkill, 50),
        cognitiveFlexibility2 = int((conjCfg.cognitiveFlexibility2 or {}).minimumBaseSkill, 100),
        stabilizedBinding = int((conjCfg.stabilizedBinding or {}).minimumBaseSkill, 25),
        extendedBinding = int((conjCfg.extendedBinding or {}).minimumBaseSkill, 50),
        elementalBinding = int((conjCfg.elementalBinding or {}).minimumBaseSkill, 50),
        oblivionKnowledge = int((conjCfg.oblivionKnowledge or {}).minimumBaseSkill, 75),
        oblivionDominion = int((conjCfg.oblivionDominion or {}).minimumBaseSkill, 100),
        necromancy = int((conjCfg.necromancy or {}).minimumBaseSkill, 25),
        ritualism = int((conjCfg.ritualism or {}).minimumBaseSkill, 50),
        darkInfusion = int((conjCfg.darkInfusion or {}).minimumBaseSkill, 75),
        mysticBinding = int((conjCfg.mysticBinding or {}).minimumBaseSkill, 25),
        mysticMaelstrom = int((conjCfg.mysticMaelstrom or {}).minimumBaseSkill, 50),
        mysticBanishment = int((conjCfg.mysticBanishment or {}).minimumBaseSkill, 75),
        mysticDisruption = int((conjCfg.mysticDisruption or {}).minimumBaseSkill, 100),
    }
    local altReq = {
        novice = int((altCfg.novice or {}).minimumBaseSkill, 0),
        apprentice = int((altCfg.apprentice or {}).minimumBaseSkill, 25),
        adept = int((altCfg.adept or {}).minimumBaseSkill, 50),
        expert = int((altCfg.expert or {}).minimumBaseSkill, 75),
        master = int((altCfg.master or {}).minimumBaseSkill, 100),
        improvedMageArmor = int((altCfg.improvedMageArmor or {}).minimumBaseSkill, 25),
        empoweredCasting = int((altCfg.empoweredCasting or {}).minimumBaseSkill, 25),
    }

    -- Static zero Framework cost is intentional. Requiem owns currency.
    --
    -- Historical IDs for the two old combat test perks are deliberately kept
    -- as the new mastery roots. Existing test saves therefore retain ownership
    -- instead of silently losing a purchased perk during the v0.68 migration.
    registerTreePerk(framework, {
        id = 'requiem.longblade.measured_technique',
        requirements = {
            minimumBaseSkillRequirement('onehanded', oneMasterReq, 'PerkRequirementOneHanded'),
            pointRequirement('requiem.longblade.measured_technique'),
        },
        cost = 0,
        localizedName = function() return l10n('PerkOneHandedMasteryName') end,
        localizedDescription = function()
            return descriptionWithPoints(l10n('PerkOneHandedMasteryDescription', {
                damage = math.floor((number(oneMasterCfg.damageMultiplier, 1.20) - 1.0) * 100 + 0.5),
                weight = math.floor((1.0 - number(oneMasterCfg.weaponWeightFatigueMultiplier, 0.50)) * 100 + 0.5),
                fatiguePerSkill = number(oneMasterCfg.normalAttackFatigueReductionPerSkillPoint, 0.0075) * 100.0,
                fatigueMax = number(oneMasterCfg.maximumNormalAttackFatigueReduction, 0.75) * 100.0,
            }))
        end,
        art = 'textures\\levelup\\warrior',
        onAdd = function()
            setActive('oneHandedMastery', true, 'requiem.longblade.measured_technique')
        end,
        onRemove = function()
            setActive('oneHandedMastery', false, 'requiem.longblade.measured_technique')
        end,
    }, { id = 'onehanded', type = skillsSection, group = treeName('PerkTreeOneHandedName'), order = 10, x = 0.5, y = 0.95 })

    registerTreePerk(framework, {
        id = 'requiem.onehanded.mastery_2',
        requirements = {
            minimumBaseSkillRequirement('onehanded', oneMaster2Req, 'PerkRequirementOneHanded'),
            (R and type(R.hasPerk) == 'function')
                and R.hasPerk('requiem.longblade.measured_technique')
                or ownedPerkRequirement('requiem.longblade.measured_technique', 'PerkOneHandedMasteryName'),
            pointRequirement('requiem.onehanded.mastery_2'),
        },
        cost = 0,
        localizedName = function() return l10n('PerkOneHandedMastery2Name') end,
        localizedDescription = function()
            return descriptionWithPoints(l10n('PerkOneHandedMastery2Description', {
                damage = math.floor((number(oneMaster2Cfg.damageMultiplier, 1.40) - 1.0) * 100 + 0.5),
                weight = math.floor((1.0 - number(oneMaster2Cfg.weaponWeightFatigueMultiplier, 0.50)) * 100 + 0.5),
            }))
        end,
        art = 'textures\\levelup\\warrior',
        onAdd = function() setActive('oneHandedMastery2', true, 'requiem.onehanded.mastery_2') end,
        onRemove = function() setActive('oneHandedMastery2', false, 'requiem.onehanded.mastery_2') end,
    }, { id = 'onehanded', type = skillsSection, group = treeName('PerkTreeOneHandedName'), order = 11, x = 0.88, y = 0.86, parent = 'requiem.longblade.measured_technique' })

    registerTreePerk(framework, {
        id = 'requiem.onehanded.penetrating_strikes',
        requirements = {
            minimumBaseSkillRequirement('onehanded', onePenReq, 'PerkRequirementOneHanded'),
            (R and type(R.hasPerk) == 'function')
                and R.hasPerk('requiem.longblade.measured_technique')
                or ownedPerkRequirement('requiem.longblade.measured_technique', 'PerkOneHandedMasteryName'),
            pointRequirement('requiem.onehanded.penetrating_strikes'),
        },
        cost = 0,
        localizedName = function() return l10n('PerkOneHandedPenetratingStrikesName') end,
        localizedDescription = function()
            return descriptionWithPoints(l10n('PerkOneHandedPenetratingStrikesDescription', {
                fatigue = math.floor((1.0 - number(onePenCfg.powerAttackFatigueMultiplier, 0.50)) * 100 + 0.5),
                armorPenetration = number(onePenCfg.armorPenetration, 5.0),
            }))
        end,
        art = 'textures\\levelup\\warrior',
        onAdd = function()
            setActive('oneHandedPenetratingStrikes', true, 'requiem.onehanded.penetrating_strikes')
        end,
        onRemove = function()
            setActive('oneHandedPenetratingStrikes', false, 'requiem.onehanded.penetrating_strikes')
        end,
    }, { id = 'onehanded', type = skillsSection, group = treeName('PerkTreeOneHandedName'), order = 20, x = 0.58, y = 0.78 })

    registerTreePerk(framework, {
        id = 'requiem.axe.crushing_swing',
        requirements = {
            minimumBaseSkillRequirement('twohanded', twoMasterReq, 'PerkRequirementTwoHanded'),
            pointRequirement('requiem.axe.crushing_swing'),
        },
        cost = 0,
        localizedName = function() return l10n('PerkTwoHandedMasteryName') end,
        localizedDescription = function()
            return descriptionWithPoints(l10n('PerkTwoHandedMasteryDescription', {
                damage = math.floor((number(twoMasterCfg.damageMultiplier, 1.20) - 1.0) * 100 + 0.5),
                weight = math.floor((1.0 - number(twoMasterCfg.weaponWeightFatigueMultiplier, 0.50)) * 100 + 0.5),
                fatiguePerSkill = number(twoMasterCfg.normalAttackFatigueReductionPerSkillPoint, 0.0075) * 100.0,
                fatigueMax = number(twoMasterCfg.maximumNormalAttackFatigueReduction, 0.75) * 100.0,
            }))
        end,
        art = 'textures\\levelup\\barbarian',
        onAdd = function()
            setActive('twoHandedMastery', true, 'requiem.axe.crushing_swing')
        end,
        onRemove = function()
            setActive('twoHandedMastery', false, 'requiem.axe.crushing_swing')
        end,
    }, { id = 'twohanded', type = skillsSection, group = treeName('PerkTreeTwoHandedName'), order = 10, x = 0.5, y = 0.95 })

    registerTreePerk(framework, {
        id = 'requiem.twohanded.mastery_2',
        requirements = {
            minimumBaseSkillRequirement('twohanded', twoMaster2Req, 'PerkRequirementTwoHanded'),
            (R and type(R.hasPerk) == 'function')
                and R.hasPerk('requiem.axe.crushing_swing')
                or ownedPerkRequirement('requiem.axe.crushing_swing', 'PerkTwoHandedMasteryName'),
            pointRequirement('requiem.twohanded.mastery_2'),
        },
        cost = 0,
        localizedName = function() return l10n('PerkTwoHandedMastery2Name') end,
        localizedDescription = function()
            return descriptionWithPoints(l10n('PerkTwoHandedMastery2Description', {
                damage = math.floor((number(twoMaster2Cfg.damageMultiplier, 1.40) - 1.0) * 100 + 0.5),
                weight = math.floor((1.0 - number(twoMaster2Cfg.weaponWeightFatigueMultiplier, 0.50)) * 100 + 0.5),
            }))
        end,
        art = 'textures\\levelup\\barbarian',
        onAdd = function() setActive('twoHandedMastery2', true, 'requiem.twohanded.mastery_2') end,
        onRemove = function() setActive('twoHandedMastery2', false, 'requiem.twohanded.mastery_2') end,
    }, { id = 'twohanded', type = skillsSection, group = treeName('PerkTreeTwoHandedName'), order = 11, x = 0.30, y = 0.86, parent = 'requiem.axe.crushing_swing' })

    registerTreePerk(framework, {
        id = 'requiem.twohanded.barbaric_might',
        requirements = {
            minimumBaseSkillRequirement('twohanded', twoBarbaricReq, 'PerkRequirementTwoHanded'),
            (R and type(R.hasPerk) == 'function')
                and R.hasPerk('requiem.axe.crushing_swing')
                or ownedPerkRequirement('requiem.axe.crushing_swing', 'PerkTwoHandedMasteryName'),
            pointRequirement('requiem.twohanded.barbaric_might'),
        },
        cost = 0,
        localizedName = function() return l10n('PerkTwoHandedBarbaricMightName') end,
        localizedDescription = function()
            return descriptionWithPoints(l10n('PerkTwoHandedBarbaricMightDescription', {
                fatigue = math.floor((1.0 - number(twoBarbaricCfg.powerAttackFatigueMultiplier, 0.50)) * 100 + 0.5),
                armorPenetration = number(twoBarbaricCfg.armorPenetration, 5.0),
            }))
        end,
        art = 'textures\\levelup\\barbarian',
        onAdd = function()
            setActive('twoHandedBarbaricMight', true, 'requiem.twohanded.barbaric_might')
        end,
        onRemove = function()
            setActive('twoHandedBarbaricMight', false, 'requiem.twohanded.barbaric_might')
        end,
    }, { id = 'twohanded', type = skillsSection, group = treeName('PerkTreeTwoHandedName'), order = 20, x = 0.5, y = 0.78 })

    registerTreePerk(framework, {
        id = 'requiem.onehanded.powerful_strike',
        requirements = {
            minimumBaseSkillRequirement('onehanded', onePowerfulReq, 'PerkRequirementOneHanded'),
            (R and type(R.hasPerk) == 'function')
                and R.hasPerk('requiem.onehanded.penetrating_strikes')
                or ownedPerkRequirement('requiem.onehanded.penetrating_strikes', 'PerkOneHandedPenetratingStrikesName'),
            pointRequirement('requiem.onehanded.powerful_strike'),
        },
        cost = 0,
        localizedName = function() return l10n('PerkOneHandedPowerfulStrikeName') end,
        localizedDescription = function()
            return descriptionWithPoints(l10n('PerkOneHandedPowerfulStrikeDescription', {
                damage = math.floor((number(onePowerfulCfg.powerAttackDamageMultiplier, 1.20) - 1.0) * 100 + 0.5),
            }))
        end,
        art = 'textures\\levelup\\warrior',
        onAdd = function() setActive('oneHandedPowerfulStrike', true, 'requiem.onehanded.powerful_strike') end,
        onRemove = function() setActive('oneHandedPowerfulStrike', false, 'requiem.onehanded.powerful_strike') end,
    }, { id = 'onehanded', type = skillsSection, group = treeName('PerkTreeOneHandedName'), order = 40, x = 0.55, y = 0.64, parent = 'requiem.onehanded.penetrating_strikes' })

    registerTreePerk(framework, {
        id = 'requiem.twohanded.devastating_strike',
        requirements = {
            minimumBaseSkillRequirement('twohanded', twoDevastatingReq, 'PerkRequirementTwoHanded'),
            (R and type(R.hasPerk) == 'function')
                and R.hasPerk('requiem.twohanded.barbaric_might')
                or ownedPerkRequirement('requiem.twohanded.barbaric_might', 'PerkTwoHandedBarbaricMightName'),
            pointRequirement('requiem.twohanded.devastating_strike'),
        },
        cost = 0,
        localizedName = function() return l10n('PerkTwoHandedDevastatingStrikeName') end,
        localizedDescription = function()
            return descriptionWithPoints(l10n('PerkTwoHandedDevastatingStrikeDescription', {
                damage = math.floor((number(twoDevastatingCfg.powerAttackDamageMultiplier, 1.20) - 1.0) * 100 + 0.5),
            }))
        end,
        art = 'textures\\levelup\\barbarian',
        onAdd = function() setActive('twoHandedDevastatingStrike', true, 'requiem.twohanded.devastating_strike') end,
        onRemove = function() setActive('twoHandedDevastatingStrike', false, 'requiem.twohanded.devastating_strike') end,
    }, { id = 'twohanded', type = skillsSection, group = treeName('PerkTreeTwoHandedName'), order = 40, x = 0.42, y = 0.60, parent = 'requiem.twohanded.barbaric_might' })

    -- v0.85 Charge perks are parallel branches from Penetrating/Barbaric, as in Requiem.
    registerTreePerk(framework, {
        id = 'requiem.onehanded.powerful_charge',
        requirements = {
            minimumBaseSkillRequirement('onehanded', oneChargeReq, 'PerkRequirementOneHanded'),
            (R and type(R.hasPerk) == 'function')
                and R.hasPerk('requiem.onehanded.penetrating_strikes')
                or ownedPerkRequirement('requiem.onehanded.penetrating_strikes', 'PerkOneHandedPenetratingStrikesName'),
            pointRequirement('requiem.onehanded.powerful_charge'),
        },
        cost = 0,
        localizedName = function() return l10n('PerkOneHandedPowerfulChargeName') end,
        localizedDescription = function()
            return descriptionWithPoints(l10n('PerkOneHandedPowerfulChargeDescription', {
                weight = math.floor((1.0 - number(oneChargeCfg.weaponWeightPenaltyMultiplier, 0.75)) * 100 + 0.5),
            }))
        end,
        art = 'textures\\levelup\\warrior',
        onAdd = function() setActive('oneHandedPowerfulCharge', true, 'requiem.onehanded.powerful_charge') end,
        onRemove = function() setActive('oneHandedPowerfulCharge', false, 'requiem.onehanded.powerful_charge') end,
    }, { id = 'onehanded', type = skillsSection, group = treeName('PerkTreeOneHandedName'), order = 41, x = 0.68, y = 0.54, parent = 'requiem.onehanded.penetrating_strikes' })

    registerTreePerk(framework, {
        id = 'requiem.twohanded.devastating_charge',
        requirements = {
            minimumBaseSkillRequirement('twohanded', twoChargeReq, 'PerkRequirementTwoHanded'),
            (R and type(R.hasPerk) == 'function')
                and R.hasPerk('requiem.twohanded.barbaric_might')
                or ownedPerkRequirement('requiem.twohanded.barbaric_might', 'PerkTwoHandedBarbaricMightName'),
            pointRequirement('requiem.twohanded.devastating_charge'),
        },
        cost = 0,
        localizedName = function() return l10n('PerkTwoHandedDevastatingChargeName') end,
        localizedDescription = function()
            return descriptionWithPoints(l10n('PerkTwoHandedDevastatingChargeDescription', {
                weight = math.floor((1.0 - number(twoChargeCfg.weaponWeightPenaltyMultiplier, 0.75)) * 100 + 0.5),
            }))
        end,
        art = 'textures\\levelup\\barbarian',
        onAdd = function() setActive('twoHandedDevastatingCharge', true, 'requiem.twohanded.devastating_charge') end,
        onRemove = function() setActive('twoHandedDevastatingCharge', false, 'requiem.twohanded.devastating_charge') end,
    }, { id = 'twohanded', type = skillsSection, group = treeName('PerkTreeTwoHandedName'), order = 41, x = 0.58, y = 0.60, parent = 'requiem.twohanded.barbaric_might' })

    -- One-Handed speed/offensive branch. Flurry values are total replacements,
    -- while Storm of Steel is adapted to Morrowind's free-offhand fighting style.
    registerTreePerk(framework, {
        id = 'requiem.onehanded.flurry_1',
        requirements = {
            minimumBaseSkillRequirement('onehanded', oneFlurry1Req, 'PerkRequirementOneHanded'),
            (R and type(R.hasPerk) == 'function') and R.hasPerk('requiem.longblade.measured_technique')
                or ownedPerkRequirement('requiem.longblade.measured_technique', 'PerkOneHandedMasteryName'),
            pointRequirement('requiem.onehanded.flurry_1'),
        },
        cost = 0,
        localizedName = function() return l10n('PerkOneHandedFlurry1Name') end,
        localizedDescription = function()
            return descriptionWithPoints(l10n('PerkOneHandedFlurry1Description', { speed = math.floor(number(oneFlurry1Cfg.attackSpeedBonus, 0.10) * 100 + 0.5) }))
        end,
        art = 'textures\\levelup\\warrior',
        onAdd = function() setActive('oneHandedFlurry1', true, 'requiem.onehanded.flurry_1') end,
        onRemove = function() setActive('oneHandedFlurry1', false, 'requiem.onehanded.flurry_1') end,
    }, { id = 'onehanded', type = skillsSection, group = treeName('PerkTreeOneHandedName'), order = 25, x = 0.12, y = 0.78, parent = 'requiem.longblade.measured_technique' })

    registerTreePerk(framework, {
        id = 'requiem.onehanded.flurry_2',
        requirements = {
            minimumBaseSkillRequirement('onehanded', oneFlurry2Req, 'PerkRequirementOneHanded'),
            (R and type(R.hasPerk) == 'function') and R.hasPerk('requiem.onehanded.flurry_1')
                or ownedPerkRequirement('requiem.onehanded.flurry_1', 'PerkOneHandedFlurry1Name'),
            pointRequirement('requiem.onehanded.flurry_2'),
        },
        cost = 0,
        localizedName = function() return l10n('PerkOneHandedFlurry2Name') end,
        localizedDescription = function()
            return descriptionWithPoints(l10n('PerkOneHandedFlurry2Description', { speed = math.floor(number(oneFlurry2Cfg.attackSpeedBonus, 0.25) * 100 + 0.5) }))
        end,
        art = 'textures\\levelup\\warrior',
        onAdd = function() setActive('oneHandedFlurry2', true, 'requiem.onehanded.flurry_2') end,
        onRemove = function() setActive('oneHandedFlurry2', false, 'requiem.onehanded.flurry_2') end,
    }, { id = 'onehanded', type = skillsSection, group = treeName('PerkTreeOneHandedName'), order = 45, x = 0.06, y = 0.6, parent = 'requiem.onehanded.flurry_1' })

    registerTreePerk(framework, {
        id = 'requiem.onehanded.storm_of_steel',
        requirements = {
            minimumBaseSkillRequirement('onehanded', oneStormReq, 'PerkRequirementOneHanded'),
            (R and type(R.hasPerk) == 'function') and R.hasPerk('requiem.onehanded.flurry_1')
                or ownedPerkRequirement('requiem.onehanded.flurry_1', 'PerkOneHandedFlurry1Name'),
            pointRequirement('requiem.onehanded.storm_of_steel'),
        },
        cost = 0,
        localizedName = function() return l10n('PerkOneHandedStormOfSteelName') end,
        localizedDescription = function()
            return descriptionWithPoints(l10n('PerkOneHandedStormOfSteelDescription', {
                damage = math.floor((number(oneStormCfg.freeOffhandPowerAttackDamageMultiplier, 1.25) - 1.0) * 100 + 0.5),
            }))
        end,
        art = 'textures\\levelup\\warrior',
        onAdd = function() setActive('oneHandedStormOfSteel', true, 'requiem.onehanded.storm_of_steel') end,
        onRemove = function() setActive('oneHandedStormOfSteel', false, 'requiem.onehanded.storm_of_steel') end,
    }, { id = 'onehanded', type = skillsSection, group = treeName('PerkTreeOneHandedName'), order = 75, x = 0.2, y = 0.34, parent = 'requiem.onehanded.flurry_1' })

    registerTreePerk(framework, {
        id = 'requiem.onehanded.stunning_charge',
        requirements = {
            minimumBaseSkillRequirement('onehanded', oneStunningReq, 'PerkRequirementOneHanded'),
            (R and type(R.hasPerk) == 'function') and R.hasPerk('requiem.onehanded.powerful_strike')
                or ownedPerkRequirement('requiem.onehanded.powerful_strike', 'PerkOneHandedPowerfulStrikeName'),
            (R and type(R.hasPerk) == 'function') and R.hasPerk('requiem.onehanded.powerful_charge')
                or ownedPerkRequirement('requiem.onehanded.powerful_charge', 'PerkOneHandedPowerfulChargeName'),
            pointRequirement('requiem.onehanded.stunning_charge'),
        },
        cost = 0,
        localizedName = function() return l10n('PerkOneHandedStunningChargeName') end,
        localizedDescription = function() return descriptionWithPoints(l10n('PerkOneHandedStunningChargeDescription')) end,
        art = 'textures\\levelup\\warrior',
        onAdd = function() setActive('oneHandedStunningCharge', true, 'requiem.onehanded.stunning_charge') end,
        onRemove = function() setActive('oneHandedStunningCharge', false, 'requiem.onehanded.stunning_charge') end,
    }, { id = 'onehanded', type = skillsSection, group = treeName('PerkTreeOneHandedName'), order = 100, x = 0.615, y = 0.04, parent = 'requiem.onehanded.powerful_charge' })

    -- Two-Handed capstone branch.
    registerTreePerk(framework, {
        id = 'requiem.twohanded.cleave',
        requirements = {
            minimumBaseSkillRequirement('twohanded', twoCleaveReq, 'PerkRequirementTwoHanded'),
            (R and type(R.hasPerk) == 'function') and R.hasPerk('requiem.twohanded.devastating_strike')
                or ownedPerkRequirement('requiem.twohanded.devastating_strike', 'PerkTwoHandedDevastatingStrikeName'),
            (R and type(R.hasPerk) == 'function') and R.hasPerk('requiem.twohanded.devastating_charge')
                or ownedPerkRequirement('requiem.twohanded.devastating_charge', 'PerkTwoHandedDevastatingChargeName'),
            pointRequirement('requiem.twohanded.cleave'),
        },
        cost = 0,
        localizedName = function() return l10n('PerkTwoHandedCleaveName') end,
        localizedDescription = function()
            return descriptionWithPoints(l10n('PerkTwoHandedCleaveDescription', { targets = int(twoCleaveCfg.maximumSecondaryTargets, 3) }))
        end,
        art = 'textures\\levelup\\barbarian',
        onAdd = function() setActive('twoHandedCleave', true, 'requiem.twohanded.cleave') end,
        onRemove = function() setActive('twoHandedCleave', false, 'requiem.twohanded.cleave') end,
    }, { id = 'twohanded', type = skillsSection, group = treeName('PerkTreeTwoHandedName'), order = 75, x = 0.50, y = 0.46, parent = 'requiem.twohanded.devastating_charge' })

    registerTreePerk(framework, {
        id = 'requiem.twohanded.devastating_cleave',
        requirements = {
            minimumBaseSkillRequirement('twohanded', twoDevCleaveReq, 'PerkRequirementTwoHanded'),
            (R and type(R.hasPerk) == 'function') and R.hasPerk('requiem.twohanded.cleave')
                or ownedPerkRequirement('requiem.twohanded.cleave', 'PerkTwoHandedCleaveName'),
            pointRequirement('requiem.twohanded.devastating_cleave'),
        },
        cost = 0,
        localizedName = function() return l10n('PerkTwoHandedDevastatingCleaveName') end,
        localizedDescription = function() return descriptionWithPoints(l10n('PerkTwoHandedDevastatingCleaveDescription')) end,
        art = 'textures\\levelup\\barbarian',
        onAdd = function() setActive('twoHandedDevastatingCleave', true, 'requiem.twohanded.devastating_cleave') end,
        onRemove = function() setActive('twoHandedDevastatingCleave', false, 'requiem.twohanded.devastating_cleave') end,
    }, { id = 'twohanded', type = skillsSection, group = treeName('PerkTreeTwoHandedName'), order = 100, x = 0.50, y = 0.29, parent = 'requiem.twohanded.cleave' })

    registerTreePerk(framework, {
        id = 'requiem.twohanded.mighty_strike',
        requirements = {
            minimumBaseSkillRequirement('twohanded', twoMightyReq, 'PerkRequirementTwoHanded'),
            (R and type(R.hasPerk) == 'function') and R.hasPerk('requiem.twohanded.devastating_cleave')
                or ownedPerkRequirement('requiem.twohanded.devastating_cleave', 'PerkTwoHandedDevastatingCleaveName'),
            pointRequirement('requiem.twohanded.mighty_strike'),
        },
        cost = 0,
        localizedName = function() return l10n('PerkTwoHandedMightyStrikeName') end,
        localizedDescription = function()
            return descriptionWithPoints(l10n('PerkTwoHandedMightyStrikeDescription', {
                damage = math.floor((number(twoMightyCfg.damageMultiplier, 1.25) - 1.0) * 100 + 0.5),
                armorPenetration = number(twoMightyCfg.armorPenetration, 20.0),
            }))
        end,
        art = 'textures\\levelup\\barbarian',
        onAdd = function() setActive('twoHandedMightyStrike', true, 'requiem.twohanded.mighty_strike') end,
        onRemove = function() setActive('twoHandedMightyStrike', false, 'requiem.twohanded.mighty_strike') end,
    }, { id = 'twohanded', type = skillsSection, group = treeName('PerkTreeTwoHandedName'), order = 101, x = 0.50, y = 0.12, parent = 'requiem.twohanded.devastating_cleave' })

    -- v0.78 weapon focus rank I: branches from the common power-attack perk.
    for index, def in ipairs(FOCUS_TIER1_DEFS) do
        local currentDef = def
        local fcfg = ((focusTier1Cfg[currentDef.cfgGroup] or {})[currentDef.key] or {})
        local currentCfg = fcfg
        local req = int(currentCfg.minimumBaseSkill, 25)
        registerTreePerk(framework, {
            id = currentDef.id,
            requirements = {
                minimumBaseSkillRequirement(currentDef.skill, req, currentDef.skill == 'onehanded' and 'PerkRequirementOneHanded' or 'PerkRequirementTwoHanded'),
                (R and type(R.hasPerk) == 'function')
                    and R.hasPerk(currentDef.parent)
                    or ownedPerkRequirement(currentDef.parent, currentDef.parentNameKey),
                pointRequirement(currentDef.id),
            },
            cost = 0,
            localizedName = function() return l10n(currentDef.nameKey) end,
            localizedDescription = function()
                local ap = number(currentCfg.armorPenetration, 0.0)
                if currentDef.kind == 'speed' then
                    return descriptionWithPoints(l10n(currentDef.descKey, {
                        speed = math.floor(number(currentCfg.attackSpeedBonus, 0.0) * 100 + 0.5), armorPenetration = ap,
                    }))
                elseif currentDef.kind == 'damage' then
                    return descriptionWithPoints(l10n(currentDef.descKey, {
                        damage = math.floor((number(currentCfg.damageMultiplier, 1.0) - 1.0) * 100 + 0.5), armorPenetration = ap,
                    }))
                elseif currentDef.kind == 'power' then
                    return descriptionWithPoints(l10n(currentDef.descKey, {
                        power = math.floor((number(currentCfg.powerAttackDamageMultiplier, 1.0) - 1.0) * 100 + 0.5), armorPenetration = ap,
                    }))
                end
                return descriptionWithPoints(l10n(currentDef.descKey, { armorPenetration = ap }))
            end,
            art = currentDef.skill == 'onehanded' and 'textures\\levelup\\warrior' or 'textures\\levelup\\barbarian',
            onAdd = function() setWeaponFocusTier1Active(currentDef.key, true, currentDef.id) end,
            onRemove = function() setWeaponFocusTier1Active(currentDef.key, false, currentDef.id) end,
        }, {
            id = currentDef.skill, type = skillsSection,
            group = treeName(currentDef.skill == 'onehanded' and 'PerkTreeOneHandedName' or 'PerkTreeTwoHandedName'),
            order = 30 + index, x = currentDef.x, y = currentDef.y, parent = currentDef.parent,
        })
    end

    -- v0.79 weapon focus rank II: cumulative replacement values at skill 50.
    local focusTier2Cfg = cfg.weaponFocusTier2 or {}
    for index, def in ipairs(FOCUS_TIER2_DEFS) do
        local currentDef = def
        local currentCfg = ((focusTier2Cfg[currentDef.cfgGroup] or {})[currentDef.key] or {})
        local req = int(currentCfg.minimumBaseSkill, 50)
        registerTreePerk(framework, {
            id = currentDef.id,
            requirements = {
                minimumBaseSkillRequirement(currentDef.skill, req, currentDef.skill == 'onehanded' and 'PerkRequirementOneHanded' or 'PerkRequirementTwoHanded'),
                (R and type(R.hasPerk) == 'function')
                    and R.hasPerk(currentDef.parent)
                    or ownedPerkRequirement(currentDef.parent, currentDef.parentNameKey),
                pointRequirement(currentDef.id),
            },
            cost = 0,
            localizedName = function() return l10n(currentDef.nameKey) end,
            localizedDescription = function()
                local ap = number(currentCfg.armorPenetration, 0.0)
                if currentDef.kind == 'speed' then
                    return descriptionWithPoints(l10n(currentDef.descKey, { speed = math.floor(number(currentCfg.attackSpeedBonus, 0.0) * 100 + 0.5), armorPenetration = ap }))
                elseif currentDef.kind == 'damage' then
                    return descriptionWithPoints(l10n(currentDef.descKey, { damage = math.floor((number(currentCfg.damageMultiplier, 1.0) - 1.0) * 100 + 0.5), armorPenetration = ap }))
                elseif currentDef.kind == 'power' then
                    return descriptionWithPoints(l10n(currentDef.descKey, { power = math.floor((number(currentCfg.powerAttackDamageMultiplier, 1.0) - 1.0) * 100 + 0.5), armorPenetration = ap }))
                end
                return descriptionWithPoints(l10n(currentDef.descKey, { armorPenetration = ap }))
            end,
            art = currentDef.skill == 'onehanded' and 'textures\\levelup\\warrior' or 'textures\\levelup\\barbarian',
            onAdd = function() setWeaponFocusTier2Active(currentDef.key, true, currentDef.id) end,
            onRemove = function() setWeaponFocusTier2Active(currentDef.key, false, currentDef.id) end,
        }, {
            id = currentDef.skill, type = skillsSection,
            group = treeName(currentDef.skill == 'onehanded' and 'PerkTreeOneHandedName' or 'PerkTreeTwoHandedName'),
            order = 50 + index, x = currentDef.x, y = currentDef.y, parent = currentDef.parent,
        })
    end


    -- v0.79 weapon focus rank III: final specialization rank at skill 75.
    local focusTier3Cfg = cfg.weaponFocusTier3 or {}
    for index, def in ipairs(FOCUS_TIER3_DEFS) do
        local currentDef = def
        local currentCfg = ((focusTier3Cfg[currentDef.cfgGroup] or {})[currentDef.key] or {})
        local req = int(currentCfg.minimumBaseSkill, 75)
        registerTreePerk(framework, {
            id = currentDef.id,
            requirements = {
                minimumBaseSkillRequirement(currentDef.skill, req, currentDef.skill == 'onehanded' and 'PerkRequirementOneHanded' or 'PerkRequirementTwoHanded'),
                (R and type(R.hasPerk) == 'function')
                    and R.hasPerk(currentDef.parent)
                    or ownedPerkRequirement(currentDef.parent, currentDef.parentNameKey),
                pointRequirement(currentDef.id),
            },
            cost = 0,
            localizedName = function() return l10n(currentDef.nameKey) end,
            localizedDescription = function()
                local ap = number(currentCfg.armorPenetration, 0.0)
                if currentDef.kind == 'speed' then
                    return descriptionWithPoints(l10n(currentDef.descKey, { speed = math.floor(number(currentCfg.attackSpeedBonus, 0.0) * 100 + 0.5), armorPenetration = ap }))
                elseif currentDef.kind == 'damage' then
                    return descriptionWithPoints(l10n(currentDef.descKey, { damage = math.floor((number(currentCfg.damageMultiplier, 1.0) - 1.0) * 100 + 0.5), armorPenetration = ap }))
                elseif currentDef.kind == 'power' then
                    return descriptionWithPoints(l10n(currentDef.descKey, { power = math.floor((number(currentCfg.powerAttackDamageMultiplier, 1.0) - 1.0) * 100 + 0.5), armorPenetration = ap }))
                end
                return descriptionWithPoints(l10n(currentDef.descKey, { armorPenetration = ap }))
            end,
            art = currentDef.skill == 'onehanded' and 'textures\\levelup\\warrior' or 'textures\\levelup\\barbarian',
            onAdd = function() setWeaponFocusTier3Active(currentDef.key, true, currentDef.id) end,
            onRemove = function() setWeaponFocusTier3Active(currentDef.key, false, currentDef.id) end,
        }, {
            id = currentDef.skill, type = skillsSection,
            group = treeName(currentDef.skill == 'onehanded' and 'PerkTreeOneHandedName' or 'PerkTreeTwoHandedName'),
            order = 70 + index, x = currentDef.x, y = currentDef.y, parent = currentDef.parent,
        })
    end


    -- v0.88 full Block tree. Shield durability and weapon parrying deliberately
    -- diverge: shield perks raise stable absorption, while weapon builds can reach
    -- Masterful Parry without buying shield-only perks.
    local blockTree = { id='block', type=skillsSection, group=treeName('PerkTreeBlockName') }
    local function parentReq(id, nameKey)
        return (R and type(R.hasPerk) == 'function') and R.hasPerk(id) or ownedPerkRequirement(id, nameKey)
    end
    local function setBlockActive(key, value, id)
        if value == true then markFundingOnAdd(id) else markFundingOnRemove(id) end
        active.block[key] = value == true
        if DEBUG then if requiemDebugEnabled() then print(string.format('[Requiem:BlockPerks] %s | %s | key=%s', value and 'ADD' or 'REMOVE', id, key)) end end
    end
    local blockDefs = {
        { key='improvedBlocking', id='requiem.block.improved_blocking', req=blockImprovedReq, name='PerkBlockImprovedBlockingName', desc='PerkBlockImprovedBlockingDescription', params={ percent=math.floor((number((blockCfg.improvedBlocking or {}).absorptionMultiplier,1.25)-1)*100+0.5), skillPer=number((blockCfg.improvedBlocking or {}).skillAbsorptionBonusPerPoint,0.003)*100.0, skillMax=number((blockCfg.improvedBlocking or {}).maximumSkillAbsorptionBonus,0.30)*100.0 }, x=.50,y=.94, order=10 },
        { key='strongGrip', id='requiem.block.strong_grip', req=blockStrongReq, name='PerkBlockStrongGripName', desc='PerkBlockStrongGripDescription', params={ absorb=math.floor((number((blockCfg.strongGrip or {}).shieldAbsorptionMultiplier,1.40)-1)*100+0.5), weight=math.floor((1-number((blockCfg.strongGrip or {}).shieldEffectiveWeightMultiplier,0.25))*100+0.5) }, x=.30,y=.78, order=20, parents={{'requiem.block.improved_blocking','PerkBlockImprovedBlockingName'}} },
        { key='masterfulParry', id='requiem.block.masterful_parry', req=blockParryReq, name='PerkBlockMasterfulParryName', desc='PerkBlockMasterfulParryDescription', x=.70,y=.78, order=21, parents={{'requiem.block.improved_blocking','PerkBlockImprovedBlockingName'}} },
        { key='experiencedBlocking', id='requiem.block.experienced_blocking', req=blockExperiencedReq, name='PerkBlockExperiencedBlockingName', desc='PerkBlockExperiencedBlockingDescription', params={ absorb=math.floor((number((blockCfg.experiencedBlocking or {}).absorptionMultiplier,1.50)-1)*100+0.5), fatigue=math.floor((1-number((blockCfg.experiencedBlocking or {}).guardFatigueMultiplier,0.75))*100+0.5), refund=math.floor(number((blockCfg.experiencedBlocking or {}).fatigueRefundFraction,0.25)*100+0.5) }, x=.50,y=.62, order=30, parents={{'requiem.block.improved_blocking','PerkBlockImprovedBlockingName'}} },
        { key='elementalProtection', id='requiem.block.elemental_protection', req=blockElementalReq, name='PerkBlockElementalProtectionName', desc='PerkBlockElementalProtectionDescription', params={ percent=math.floor(number((blockCfg.elementalProtection or {}).lessElementalDamage,0.50)*100+0.5) }, x=.25,y=.46, order=40, parents={{'requiem.block.strong_grip','PerkBlockStrongGripName'}} },
        { key='defensiveStance', id='requiem.block.defensive_stance', req=blockDefensiveReq, name='PerkBlockDefensiveStanceName', desc='PerkBlockDefensiveStanceDescription', x=.65,y=.34, order=50, parents={{'requiem.block.experienced_blocking','PerkBlockExperiencedBlockingName'}} },
        { key='unstoppableCharge', id='requiem.block.unstoppable_charge', req=blockChargeReq, name='PerkBlockUnstoppableChargeName', desc='PerkBlockUnstoppableChargeDescription', x=.50,y=.14, order=60, parents={{'requiem.block.strong_grip','PerkBlockStrongGripName'},{'requiem.block.defensive_stance','PerkBlockDefensiveStanceName'}} },
    }
    for _, def in ipairs(blockDefs) do
        local reqs = { minimumBaseSkillRequirement('block', def.req, 'PerkRequirementBlock') }
        for _, parent in ipairs(def.parents or {}) do reqs[#reqs+1] = parentReq(parent[1], parent[2]) end
        reqs[#reqs+1] = pointRequirement(def.id)
        registerTreePerk(framework, {
            id=def.id, requirements=reqs, cost=0,
            localizedName=function() return l10n(def.name) end,
            localizedDescription=function() return descriptionWithPoints(l10n(def.desc, def.params or {})) end,
            art='textures\\levelup\\knight',
            onAdd=function() setBlockActive(def.key,true,def.id) end,
            onRemove=function() setBlockActive(def.key,false,def.id) end,
        }, { id=blockTree.id,type=blockTree.type,group=blockTree.group,order=def.order,x=def.x,y=def.y,parent=(def.parents and def.parents[1] and def.parents[1][1] or nil), parents=(def.key=='unstoppableCharge') and {'requiem.block.strong_grip','requiem.block.defensive_stance'} or nil })
    end
    if type(framework.registerConstellation) == 'function' then
        framework.registerConstellation({
            mod='Morrowind Requiem', type=skillsSection, group=treeName('PerkTreeBlockName'),
            shapeSize={520,700},
            positions={
                ['requiem.block.improved_blocking']={0.50,0.94},
                ['requiem.block.strong_grip']={0.30,0.78},
                ['requiem.block.masterful_parry']={0.70,0.78},
                ['requiem.block.experienced_blocking']={0.50,0.62},
                ['requiem.block.elemental_protection']={0.25,0.46},
                ['requiem.block.defensive_stance']={0.65,0.34},
                ['requiem.block.unstoppable_charge']={0.50,0.14},
            },
        })
        if DEBUG then if requiemDebugEnabled() then print('[Requiem:PerkTreeUI] Registered constellation | Block | nodes=7') end end
    end

    -- v0.96z27 Marksmanship pass. Damage comes from fixed perk multipliers;
    -- the root perk unlocks skill-scaled ranged Fatigue efficiency and ammunition
    -- AP. Ranger owns Light-weapon mobility.
    if marksmanCfg.enabled ~= false then
        local trainingId = 'requiem.marksman.ranged_combat_training'
        local rangerId = 'requiem.marksman.ranger'
        local eagleEyeId = 'requiem.marksman.eagle_eye'
        local marksmanFocusId = 'requiem.marksman.marksman_focus'
        local preciseId = 'requiem.marksman.precise_aim'
        local piercingId = 'requiem.marksman.piercing_shot'
        local penetratingId = 'requiem.marksman.penetrating_shot'
        local quickShotId = 'requiem.marksman.quick_shot'
        local rapidReloadId = 'requiem.marksman.rapid_reload'
        local powerShotId = 'requiem.marksman.power_shot'
        local stunningPrecisionId = 'requiem.marksman.stunning_precision'
        local staggeringThrowId = 'requiem.marksman.staggering_throw'

        local function marksmanReqLines(skill, parentKey)
            local out = { l10n('PerkRequirementMarksman', { value = skill }) }
            if parentKey then out[#out + 1] = l10n('PerkRequirementParent', { perk = l10n(parentKey) }) end
            return table.concat(out, '\n')
        end

        registerTreePerk(framework, {
            id = trainingId,
            requirements = {
                minimumBaseSkillRequirement('marksman', marksmanTrainingReq, 'PerkRequirementMarksman'),
                pointRequirement(trainingId),
            },
            cost = 0,
            localizedName = function() return l10n('PerkMarksmanRangedCombatTrainingName') end,
            localizedDescription = function()
                local training = marksmanCfg.rangedCombatTraining or {}
                local damageMult = math.max(0.0, number(training.damageMultiplier, 1.20))
                local fatiguePerSkill = math.max(0.0, number(training.fatigueReductionPerSkillPoint, 0.0040))
                local fatigueMax = math.max(0.0, number(training.maximumFatigueReduction, 0.40))
                return descriptionWithVisibleRequirements(
                    l10n('PerkMarksmanRangedCombatTrainingDescription', {
                        damage = (damageMult - 1.0) * 100.0,
                        fatiguePerSkill = fatiguePerSkill * 100.0,
                        fatigueMax = fatigueMax * 100.0,
                    }), marksmanReqLines(marksmanTrainingReq)
                )
            end,
            art = 'textures\\levelup\\thief',
            onAdd = function() setMarksmanActive('rangedCombatTraining', true, trainingId) end,
            onRemove = function() setMarksmanActive('rangedCombatTraining', false, trainingId) end,
        }, { id='marksman', type=skillsSection, group=treeName('PerkTreeMarksmanName'), order=14, x=0.50, y=0.90 })

        registerTreePerk(framework, {
            id = rangerId,
            requirements = {
                minimumBaseSkillRequirement('marksman', marksmanRangerReq, 'PerkRequirementMarksman'),
                parentReq(trainingId, 'PerkMarksmanRangedCombatTrainingName'),
                pointRequirement(rangerId),
            },
            cost = 0,
            localizedName = function() return l10n('PerkMarksmanRangerName') end,
            localizedDescription = function()
                return descriptionWithVisibleRequirements(
                    l10n('PerkMarksmanRangerDescription'), marksmanReqLines(marksmanRangerReq, 'PerkMarksmanRangedCombatTrainingName')
                )
            end,
            art = 'textures\\levelup\\thief',
            onAdd = function() setMarksmanActive('ranger', true, rangerId) end,
            onRemove = function() setMarksmanActive('ranger', false, rangerId) end,
        }, { id='marksman', type=skillsSection, group=treeName('PerkTreeMarksmanName'), order=15, x=0.24, y=0.66, parent=trainingId })

        registerTreePerk(framework, {
            id = staggeringThrowId,
            requirements = {
                minimumBaseSkillRequirement('marksman', marksmanStaggeringThrowReq, 'PerkRequirementMarksman'),
                ownedPerkRequirement(trainingId, 'PerkMarksmanRangedCombatTrainingName'),
                pointRequirement(staggeringThrowId),
            },
            cost = 0,
            localizedName = function() return l10n('PerkMarksmanStaggeringThrowName') end,
            localizedDescription = function()
                local multiplier = math.max(0.0, number((marksmanCfg.staggeringThrow or {}).staggerForceMultiplier, 1.0))
                return descriptionWithVisibleRequirements(
                    l10n('PerkMarksmanStaggeringThrowDescription', { multiplier = multiplier }),
                    marksmanReqLines(marksmanStaggeringThrowReq, 'PerkMarksmanRangedCombatTrainingName')
                )
            end,
            art = 'textures\\levelup\\thief',
            onAdd = function() setMarksmanActive('staggeringThrow', true, staggeringThrowId) end,
            onRemove = function() setMarksmanActive('staggeringThrow', false, staggeringThrowId) end,
        }, { id='marksman', type=skillsSection, group=treeName('PerkTreeMarksmanName'), order=25, x=0.08, y=0.66, parent=trainingId })


        registerTreePerk(framework, {
            id = eagleEyeId,
            requirements = {
                minimumBaseSkillRequirement('marksman', marksmanEagleEyeReq, 'PerkRequirementMarksman'),
                parentReq(trainingId, 'PerkMarksmanRangedCombatTrainingName'),
                pointRequirement(eagleEyeId),
            },
            cost = 0,
            localizedName = function() return l10n('PerkMarksmanEagleEyeName') end,
            localizedDescription = function()
                local eagleCfg = marksmanCfg.eagleEye or {}
                local zoom = math.max(0.05, number(eagleCfg.zoomFovMultiplier, 0.50))
                local fatigue = math.max(0.0, number(eagleCfg.fatiguePerSecond, 2.0))
                return descriptionWithVisibleRequirements(
                    l10n('PerkMarksmanEagleEyeDescription', { zoom = 1.0 / zoom, fatigue = fatigue }),
                    marksmanReqLines(marksmanEagleEyeReq, 'PerkMarksmanRangedCombatTrainingName')
                )
            end,
            art = 'textures\\levelup\\thief',
            onAdd = function() setMarksmanActive('eagleEye', true, eagleEyeId) end,
            onRemove = function() setMarksmanActive('eagleEye', false, eagleEyeId) end,
        }, { id='marksman', type=skillsSection, group=treeName('PerkTreeMarksmanName'), order=19, x=0.40, y=0.69, parent=trainingId })

        registerTreePerk(framework, {
            id = marksmanFocusId,
            requirements = {
                minimumBaseSkillRequirement('marksman', marksmanFocusReq, 'PerkRequirementMarksman'),
                parentReq(eagleEyeId, 'PerkMarksmanEagleEyeName'),
                pointRequirement(marksmanFocusId),
            },
            cost = 0,
            localizedName = function() return l10n('PerkMarksmanFocusName') end,
            localizedDescription = function()
                local timeScale = math.max(0.05, number((marksmanCfg.marksmanFocus or {}).simulationTimeScaleMultiplier, 0.50))
                return descriptionWithVisibleRequirements(
                    l10n('PerkMarksmanFocusDescription', { percent = (1.0 - timeScale) * 100.0 }),
                    marksmanReqLines(marksmanFocusReq, 'PerkMarksmanEagleEyeName')
                )
            end,
            art = 'textures\\levelup\\thief',
            onAdd = function() setMarksmanActive('marksmanFocus', true, marksmanFocusId) end,
            onRemove = function() setMarksmanActive('marksmanFocus', false, marksmanFocusId) end,
        }, { id='marksman', type=skillsSection, group=treeName('PerkTreeMarksmanName'), order=20, x=0.40, y=0.50, parent=eagleEyeId })

        registerTreePerk(framework, {
            id = quickShotId,
            requirements = {
                minimumBaseSkillRequirement('marksman', marksmanQuickShotReq, 'PerkRequirementMarksman'),
                parentReq(marksmanFocusId, 'PerkMarksmanFocusName'),
                pointRequirement(quickShotId),
            },
            cost = 0,
            localizedName = function() return l10n('PerkMarksmanQuickShotName') end,
            localizedDescription = function()
                local mult = math.max(0.0, number((marksmanCfg.quickShot or {}).bowDrawSpeedMultiplier, 1.50))
                return descriptionWithVisibleRequirements(
                    l10n('PerkMarksmanQuickShotDescription', { percent = (mult - 1.0) * 100.0 }),
                    marksmanReqLines(marksmanQuickShotReq, 'PerkMarksmanFocusName')
                )
            end,
            art = 'textures\\levelup\\thief',
            onAdd = function() setMarksmanActive('quickShot', true, quickShotId) end,
            onRemove = function() setMarksmanActive('quickShot', false, quickShotId) end,
        }, { id='marksman', type=skillsSection, group=treeName('PerkTreeMarksmanName'), order=21, x=0.28, y=0.30, parent=marksmanFocusId })

        registerTreePerk(framework, {
            id = rapidReloadId,
            requirements = {
                minimumBaseSkillRequirement('marksman', marksmanRapidReloadReq, 'PerkRequirementMarksman'),
                parentReq(marksmanFocusId, 'PerkMarksmanFocusName'),
                pointRequirement(rapidReloadId),
            },
            cost = 0,
            localizedName = function() return l10n('PerkMarksmanRapidReloadName') end,
            localizedDescription = function()
                local mult = math.max(0.0, number((marksmanCfg.rapidReload or {}).crossbowReloadSpeedMultiplier, 1.50))
                return descriptionWithVisibleRequirements(
                    l10n('PerkMarksmanRapidReloadDescription', { percent = (mult - 1.0) * 100.0 }),
                    marksmanReqLines(marksmanRapidReloadReq, 'PerkMarksmanFocusName')
                )
            end,
            art = 'textures\\levelup\\thief',
            onAdd = function() setMarksmanActive('rapidReload', true, rapidReloadId) end,
            onRemove = function() setMarksmanActive('rapidReload', false, rapidReloadId) end,
        }, { id='marksman', type=skillsSection, group=treeName('PerkTreeMarksmanName'), order=22, x=0.52, y=0.30, parent=marksmanFocusId })

        registerTreePerk(framework, {
            id = powerShotId,
            requirements = {
                minimumBaseSkillRequirement('marksman', marksmanPowerShotReq, 'PerkRequirementMarksman'),
                parentReq(marksmanFocusId, 'PerkMarksmanFocusName'),
                pointRequirement(powerShotId),
            },
            cost = 0,
            localizedName = function() return l10n('PerkMarksmanPowerShotName') end,
            localizedDescription = function()
                local forceBonus = (math.max(0.0, number((marksmanCfg.powerShot or {}).impactForceMultiplier, 2.0)) - 1.0) * 100.0
                return descriptionWithVisibleRequirements(
                    l10n('PerkMarksmanPowerShotDescription', { forceBonus = forceBonus }),
                    marksmanReqLines(marksmanPowerShotReq, 'PerkMarksmanFocusName')
                )
            end,
            art = 'textures\\levelup\\thief',
            onAdd = function() setMarksmanActive('powerShot', true, powerShotId) end,
            onRemove = function() setMarksmanActive('powerShot', false, powerShotId) end,
        }, { id='marksman', type=skillsSection, group=treeName('PerkTreeMarksmanName'), order=23, x=0.40, y=0.12, parent=marksmanFocusId })

        registerTreePerk(framework, {
            id = preciseId,
            requirements = {
                minimumBaseSkillRequirement('marksman', marksmanPreciseReq, 'PerkRequirementMarksman'),
                parentReq(trainingId, 'PerkMarksmanRangedCombatTrainingName'),
                pointRequirement(preciseId),
            },
            cost = 0,
            localizedName = function() return l10n('PerkMarksmanPreciseAimName') end,
            localizedDescription = function()
                local trainingMult = math.max(0.0, number((marksmanCfg.rangedCombatTraining or {}).damageMultiplier, 1.20))
                local preciseMult = math.max(0.0, number((marksmanCfg.preciseAim or {}).damageMultiplier, 1.20))
                return descriptionWithVisibleRequirements(
                    l10n('PerkMarksmanPreciseAimDescription', {
                        percent = (preciseMult - 1.0) * 100.0,
                        total = (trainingMult * preciseMult - 1.0) * 100.0,
                    }), marksmanReqLines(marksmanPreciseReq, 'PerkMarksmanRangedCombatTrainingName')
                )
            end,
            art = 'textures\\levelup\\thief',
            onAdd = function() setMarksmanActive('preciseAim', true, preciseId) end,
            onRemove = function() setMarksmanActive('preciseAim', false, preciseId) end,
        }, { id='marksman', type=skillsSection, group=treeName('PerkTreeMarksmanName'), order=16, x=0.72, y=0.66, parent=trainingId })

        registerTreePerk(framework, {
            id = piercingId,
            requirements = {
                minimumBaseSkillRequirement('marksman', marksmanPiercingReq, 'PerkRequirementMarksman'),
                parentReq(preciseId, 'PerkMarksmanPreciseAimName'),
                pointRequirement(piercingId),
            },
            cost = 0,
            localizedName = function() return l10n('PerkMarksmanPiercingShotName') end,
            localizedDescription = function()
                local mult = number((marksmanCfg.piercingShot or {}).ammoArmorPenetrationMultiplier, 1.50)
                return descriptionWithVisibleRequirements(
                    l10n('PerkMarksmanPiercingShotDescription', { percent = (mult - 1.0) * 100.0, multiplier = mult }),
                    marksmanReqLines(marksmanPiercingReq, 'PerkMarksmanPreciseAimName')
                )
            end,
            art = 'textures\\levelup\\thief',
            onAdd = function() setMarksmanActive('piercingShot', true, piercingId) end,
            onRemove = function() setMarksmanActive('piercingShot', false, piercingId) end,
        }, { id='marksman', type=skillsSection, group=treeName('PerkTreeMarksmanName'), order=17, x=0.72, y=0.43, parent=preciseId })

        registerTreePerk(framework, {
            id = penetratingId,
            requirements = {
                minimumBaseSkillRequirement('marksman', marksmanPenetratingReq, 'PerkRequirementMarksman'),
                parentReq(piercingId, 'PerkMarksmanPiercingShotName'),
                pointRequirement(penetratingId),
            },
            cost = 0,
            localizedName = function() return l10n('PerkMarksmanPenetratingShotName') end,
            localizedDescription = function()
                local mult = number((marksmanCfg.penetratingShot or {}).ammoArmorPenetrationMultiplier, 2.00)
                return descriptionWithVisibleRequirements(
                    l10n('PerkMarksmanPenetratingShotDescription', { multiplier = mult }),
                    marksmanReqLines(marksmanPenetratingReq, 'PerkMarksmanPiercingShotName')
                )
            end,
            art = 'textures\\levelup\\thief',
            onAdd = function() setMarksmanActive('penetratingShot', true, penetratingId) end,
            onRemove = function() setMarksmanActive('penetratingShot', false, penetratingId) end,
        }, { id='marksman', type=skillsSection, group=treeName('PerkTreeMarksmanName'), order=18, x=0.72, y=0.18, parent=piercingId })

        registerTreePerk(framework, {
            id = stunningPrecisionId,
            requirements = {
                minimumBaseSkillRequirement('marksman', marksmanStunningPrecisionReq, 'PerkRequirementMarksman'),
                parentReq(powerShotId, 'PerkMarksmanPowerShotName'),
                parentReq(penetratingId, 'PerkMarksmanPenetratingShotName'),
                pointRequirement(stunningPrecisionId),
            },
            cost = 0,
            localizedName = function() return l10n('PerkMarksmanStunningPrecisionName') end,
            localizedDescription = function()
                local duration = math.max(0.05, number((marksmanCfg.stunningPrecision or {}).stunDurationSeconds, 1.0))
                local req = table.concat({
                    l10n('PerkRequirementMarksman', { value = marksmanStunningPrecisionReq }),
                    l10n('PerkRequirementParent', { perk = l10n('PerkMarksmanPowerShotName') }),
                    l10n('PerkRequirementParent', { perk = l10n('PerkMarksmanPenetratingShotName') }),
                }, '\n')
                return descriptionWithVisibleRequirements(
                    l10n('PerkMarksmanStunningPrecisionDescription', { duration = duration }), req
                )
            end,
            art = 'textures\\levelup\\thief',
            onAdd = function() setMarksmanActive('stunningPrecision', true, stunningPrecisionId) end,
            onRemove = function() setMarksmanActive('stunningPrecision', false, stunningPrecisionId) end,
        }, { id='marksman', type=skillsSection, group=treeName('PerkTreeMarksmanName'), order=24, x=0.61, y=0.03, parent=powerShotId })

        if type(framework.registerConstellation) == 'function' then
            framework.registerConstellation({
                mod='Morrowind Requiem', type=skillsSection, group=treeName('PerkTreeMarksmanName'),
                shapeSize={560,700},
                positions={
                    [trainingId]={0.50,0.90}, [rangerId]={0.16,0.69},
                    [eagleEyeId]={0.40,0.69}, [marksmanFocusId]={0.40,0.50},
                    [quickShotId]={0.24,0.30}, [rapidReloadId]={0.48,0.30},
                    [powerShotId]={0.36,0.12},
                    [preciseId]={0.78,0.69}, [piercingId]={0.78,0.46}, [penetratingId]={0.78,0.20},
                    [stunningPrecisionId]={0.61,0.03},
                    [staggeringThrowId]={0.08,0.66},
                },
            })
            if DEBUG then if requiemDebugEnabled() then print('[Requiem:PerkTreeUI] Registered constellation | Marksman | nodes=12 | training + Ranger + Staggering Throw + Eagle Eye/Focus -> Quick Shot|Rapid Reload|Power Shot + damage/AP branch -> Stunning Precision') end end
        end
    end

    -- v0.96z1: complete Requiem-style Sneak constellation. Detection-side
    -- passives and the assassination branch are live. v0.96z17 removes the
    -- unimplemented Light Steps pressure-plate node and rewires movement cleanly.
    if sneakCfg.enabled ~= false then
        local stealth1Id = 'requiem.sneak.stealth_1'
        local stealth2Id = 'requiem.sneak.stealth_2'
        local muffledId = 'requiem.sneak.muffled_movement'
        local acrobaticsId = 'requiem.sneak.acrobatics'
        local shadowrunnerId = 'requiem.sneak.shadowrunner'
        local deftStrikeId = 'requiem.sneak.deft_strike'
        local anatomicalLoreId = 'requiem.sneak.anatomical_lore'
        local advancedAnatomicalLoreId = 'requiem.sneak.advanced_anatomical_lore'

        local function parentReq(id, nameKey)
            return (R and type(R.hasPerk) == 'function')
                and R.hasPerk(id)
                or ownedPerkRequirement(id, nameKey)
        end

        local function reqLines(skill, parentNameKey)
            local out = { l10n('PerkRequirementSneak', { value = skill }) }
            if parentNameKey then
                out[#out + 1] = l10n('PerkRequirementParent', { perk = l10n(parentNameKey) })
            end
            return out
        end

        registerTreePerk(framework, {
            id = stealth1Id,
            requirements = {
                minimumBaseSkillRequirement('sneak', sneakStealth1Req, 'PerkRequirementSneak'),
                pointRequirement(stealth1Id),
            },
            cost = 0,
            localizedName = function() return l10n('PerkSneakStealth1Name') end,
            localizedDescription = function()
                return descriptionWithVisibleRequirements(
                    l10n('PerkSneakStealth1Description', {
                        percent = number((sneakCfg.stealth1 or {}).detectionReductionPerSkillPoint, 0.0036) * 100.0,
                    }), reqLines(sneakStealth1Req)
                )
            end,
            art = 'textures\\levelup\\thief',
            onAdd = function() setSneakActive('stealth1', true, stealth1Id) end,
            onRemove = function() setSneakActive('stealth1', false, stealth1Id) end,
        }, { id='sneak', type=skillsSection, group=treeName('PerkTreeSneakName'), order=5, x=0.50, y=0.92 })

        registerTreePerk(framework, {
            id = stealth2Id,
            requirements = {
                minimumBaseSkillRequirement('sneak', sneakStealth2Req, 'PerkRequirementSneak'),
                parentReq(stealth1Id, 'PerkSneakStealth1Name'),
                pointRequirement(stealth2Id),
            },
            cost = 0,
            localizedName = function() return l10n('PerkSneakStealth2Name') end,
            localizedDescription = function()
                return descriptionWithVisibleRequirements(
                    l10n('PerkSneakStealth2Description', {
                        percent = number((sneakCfg.stealth2 or {}).detectionReductionPerSkillPoint, 0.0045) * 100.0,
                        previous = number((sneakCfg.stealth1 or {}).detectionReductionPerSkillPoint, 0.0036) * 100.0,
                    }), reqLines(sneakStealth2Req, 'PerkSneakStealth1Name')
                )
            end,
            art = 'textures\\levelup\\thief',
            onAdd = function() setSneakActive('stealth2', true, stealth2Id) end,
            onRemove = function() setSneakActive('stealth2', false, stealth2Id) end,
        }, { id='sneak', type=skillsSection, group=treeName('PerkTreeSneakName'), order=6, x=0.25, y=0.73, parent=stealth1Id })

        registerTreePerk(framework, {
            id = muffledId,
            requirements = {
                minimumBaseSkillRequirement('sneak', sneakMuffledReq, 'PerkRequirementSneak'),
                parentReq(stealth1Id, 'PerkSneakStealth1Name'),
                pointRequirement(muffledId),
            },
            cost = 0,
            localizedName = function() return l10n('PerkSneakMuffledMovementName') end,
            localizedDescription = function()
                local mult = math.max(0.0, number((sneakCfg.muffledMovement or {}).movementNoiseMultiplier, 0.85))
                return descriptionWithVisibleRequirements(
                    l10n('PerkSneakMuffledMovementDescription', { percent = math.floor((1.0 - mult) * 100 + 0.5) }),
                    reqLines(sneakMuffledReq, 'PerkSneakStealth1Name')
                )
            end,
            art = 'textures\\levelup\\thief',
            onAdd = function() setSneakActive('muffledMovement', true, muffledId) end,
            onRemove = function() setSneakActive('muffledMovement', false, muffledId) end,
        }, { id='sneak', type=skillsSection, group=treeName('PerkTreeSneakName'), order=7, x=0.50, y=0.73, parent=stealth1Id })

        registerTreePerk(framework, {
            id = acrobaticsId,
            requirements = {
                minimumBaseSkillRequirement('sneak', sneakAcrobaticsReq, 'PerkRequirementSneak'),
                parentReq(muffledId, 'PerkSneakMuffledMovementName'),
                pointRequirement(acrobaticsId),
            },
            cost = 0,
            localizedName = function() return l10n('PerkSneakAcrobaticsName') end,
            localizedDescription = function()
                return descriptionWithVisibleRequirements(
                    l10n('PerkSneakAcrobaticsDescription', {
                        bonus = math.floor(number((sneakCfg.acrobatics or {}).effectiveSkillBonus, 10.0) + 0.5),
                        knockdown = math.floor((1.0 - number((sneakCfg.acrobatics or {}).specialKnockdownForceMultiplier, 0.50)) * 100.0 + 0.5),
                    }), reqLines(sneakAcrobaticsReq, 'PerkSneakMuffledMovementName')
                )
            end,
            art = 'textures\\levelup\\thief',
            onAdd = function() setSneakActive('acrobatics', true, acrobaticsId) end,
            onRemove = function() setSneakActive('acrobatics', false, acrobaticsId) end,
        }, { id='sneak', type=skillsSection, group=treeName('PerkTreeSneakName'), order=9, x=0.50, y=0.35, parent=muffledId })

        registerTreePerk(framework, {
            id = shadowrunnerId,
            requirements = {
                minimumBaseSkillRequirement('sneak', sneakShadowrunnerReq, 'PerkRequirementSneak'),
                parentReq(acrobaticsId, 'PerkSneakAcrobaticsName'),
                pointRequirement(shadowrunnerId),
            },
            cost = 0,
            localizedName = function() return l10n('PerkSneakShadowrunnerName') end,
            localizedDescription = function()
                local scfg = sneakCfg.shadowrunner or {}
                return descriptionWithVisibleRequirements(
                    l10n('PerkSneakShadowrunnerDescription', {
                        bonus = math.floor(number(scfg.effectiveSkillBonus, 10.0) + 0.5),
                        visual = math.floor((1.0 - number(scfg.visualDetectionMultiplier, 0.90)) * 100 + 0.5),
                        noise = math.floor((1.0 - number(scfg.movementNoiseMultiplier, 0.90)) * 100 + 0.5),
                        fall = math.floor((1.0 - number(scfg.fallDamageMultiplier, 0.75)) * 100 + 0.5),
                    }), reqLines(sneakShadowrunnerReq, 'PerkSneakAcrobaticsName')
                )
            end,
            art = 'textures\\levelup\\thief',
            onAdd = function() setSneakActive('shadowrunner', true, shadowrunnerId) end,
            onRemove = function() setSneakActive('shadowrunner', false, shadowrunnerId) end,
        }, { id='sneak', type=skillsSection, group=treeName('PerkTreeSneakName'), order=10, x=0.50, y=0.15, parent=acrobaticsId })

        registerTreePerk(framework, {
            id = deftStrikeId,
            requirements = {
                minimumBaseSkillRequirement('sneak', sneakDeftStrikeReq, 'PerkRequirementSneak'),
                parentReq(stealth1Id, 'PerkSneakStealth1Name'),
                pointRequirement(deftStrikeId),
            },
            cost = 0,
            localizedName = function() return l10n('PerkSneakDeftStrikeName') end,
            localizedDescription = function()
                return descriptionWithVisibleRequirements(
                    l10n('PerkSneakDeftStrikeDescription', {
                        penetration = math.floor(number((sneakCfg.deftStrike or {}).armorPenetrationPercent, 50.0) + 0.5),
                    }), reqLines(sneakDeftStrikeReq, 'PerkSneakStealth1Name')
                )
            end,
            art = 'textures\\levelup\\thief',
            onAdd = function() setSneakActive('deftStrike', true, deftStrikeId) end,
            onRemove = function() setSneakActive('deftStrike', false, deftStrikeId) end,
        }, { id='sneak', type=skillsSection, group=treeName('PerkTreeSneakName'), order=11, x=0.78, y=0.73, parent=stealth1Id })

        registerTreePerk(framework, {
            id = anatomicalLoreId,
            requirements = {
                minimumBaseSkillRequirement('sneak', sneakAnatomicalLoreReq, 'PerkRequirementSneak'),
                parentReq(deftStrikeId, 'PerkSneakDeftStrikeName'),
                pointRequirement(anatomicalLoreId),
            },
            cost = 0,
            localizedName = function() return l10n('PerkSneakAnatomicalLoreName') end,
            localizedDescription = function()
                local acfg = sneakCfg.anatomicalLore or {}
                return descriptionWithVisibleRequirements(
                    l10n('PerkSneakAnatomicalLoreDescription', {
                        melee = number(acfg.meleeMultiplier, 5.0), ranged = number(acfg.rangedMultiplier, 2.0),
                    }), reqLines(sneakAnatomicalLoreReq, 'PerkSneakDeftStrikeName')
                )
            end,
            art = 'textures\\levelup\\thief',
            onAdd = function() setSneakActive('anatomicalLore', true, anatomicalLoreId) end,
            onRemove = function() setSneakActive('anatomicalLore', false, anatomicalLoreId) end,
        }, { id='sneak', type=skillsSection, group=treeName('PerkTreeSneakName'), order=12, x=0.78, y=0.52, parent=deftStrikeId })

        registerTreePerk(framework, {
            id = advancedAnatomicalLoreId,
            requirements = {
                minimumBaseSkillRequirement('sneak', sneakAdvancedAnatomicalLoreReq, 'PerkRequirementSneak'),
                parentReq(anatomicalLoreId, 'PerkSneakAnatomicalLoreName'),
                pointRequirement(advancedAnatomicalLoreId),
            },
            cost = 0,
            localizedName = function() return l10n('PerkSneakAdvancedAnatomicalLoreName') end,
            localizedDescription = function()
                local acfg = sneakCfg.advancedAnatomicalLore or {}
                return descriptionWithVisibleRequirements(
                    l10n('PerkSneakAdvancedAnatomicalLoreDescription', {
                        melee = number(acfg.meleeMultiplier, 5.0), ranged = number(acfg.rangedMultiplier, 2.0),
                    }), reqLines(sneakAdvancedAnatomicalLoreReq, 'PerkSneakAnatomicalLoreName')
                )
            end,
            art = 'textures\\levelup\\thief',
            onAdd = function() setSneakActive('advancedAnatomicalLore', true, advancedAnatomicalLoreId) end,
            onRemove = function() setSneakActive('advancedAnatomicalLore', false, advancedAnatomicalLoreId) end,
        }, { id='sneak', type=skillsSection, group=treeName('PerkTreeSneakName'), order=13, x=0.78, y=0.30, parent=anatomicalLoreId })

        if type(framework.registerConstellation) == 'function' then
            framework.registerConstellation({
                mod='Morrowind Requiem', type=skillsSection, group=treeName('PerkTreeSneakName'),
                shapeSize={560,760},
                positions={
                    [stealth1Id]={0.50,0.92}, [stealth2Id]={0.25,0.73}, [muffledId]={0.50,0.73},
                    [acrobaticsId]={0.50,0.35}, [shadowrunnerId]={0.50,0.15},
                    [deftStrikeId]={0.78,0.73}, [anatomicalLoreId]={0.78,0.52}, [advancedAnatomicalLoreId]={0.78,0.30},
                },
            })
            if DEBUG then if requiemDebugEnabled() then print('[Requiem:PerkTreeUI] Registered constellation | Sneak | nodes=8 | mastery + movement + assassination branches') end end
        end
    end

    -- v0.96z50 Security: classic three-step Requiem training with five
    -- actual lock/tool tiers. Perks grant knowledge; tool quality remains a
    -- separate hard gate enforced by security_lockpicking_player.lua.
    if securityCfg.enabled ~= false then
        local cheapId = 'requiem.security.cheap_tricks'
        local loreId = 'requiem.security.locksmithing_lore'
        local masterId = 'requiem.security.masterly_lockpicking'
        local function securityReqLines(skill)
            return { l10n('PerkRequirementSecurity', { value = skill }) }
        end

        registerTreePerk(framework, {
            id = cheapId,
            requirements = {
                minimumBaseSkillRequirement('security', securityCheapTricksReq, 'PerkRequirementSecurity'),
                pointRequirement(cheapId),
            },
            cost = 0,
            localizedName = function() return l10n('PerkSecurityCheapTricksName') end,
            localizedDescription = function()
                return descriptionWithVisibleRequirements(
                    l10n('PerkSecurityCheapTricksDescription'),
                    securityReqLines(securityCheapTricksReq)
                )
            end,
            art = 'textures\\levelup\\thief',
            onAdd = function() setSecurityActive('cheapTricks', true, cheapId) end,
            onRemove = function() setSecurityActive('cheapTricks', false, cheapId) end,
        }, { id='security', type=skillsSection, group=treeName('PerkTreeSecurityName'), order=20, x=0.50, y=0.86 })

        registerTreePerk(framework, {
            id = loreId,
            requirements = {
                minimumBaseSkillRequirement('security', securityLocksmithingLoreReq, 'PerkRequirementSecurity'),
                parentReq(cheapId, 'PerkSecurityCheapTricksName'),
                pointRequirement(loreId),
            },
            cost = 0,
            localizedName = function() return l10n('PerkSecurityLocksmithingLoreName') end,
            localizedDescription = function()
                return descriptionWithVisibleRequirements(
                    l10n('PerkSecurityLocksmithingLoreDescription'),
                    securityReqLines(securityLocksmithingLoreReq)
                )
            end,
            art = 'textures\\levelup\\thief',
            onAdd = function() setSecurityActive('locksmithingLore', true, loreId) end,
            onRemove = function() setSecurityActive('locksmithingLore', false, loreId) end,
        }, { id='security', type=skillsSection, group=treeName('PerkTreeSecurityName'), order=21, x=0.50, y=0.52, parent=cheapId })

        registerTreePerk(framework, {
            id = masterId,
            requirements = {
                minimumBaseSkillRequirement('security', securityMasterlyLockpickingReq, 'PerkRequirementSecurity'),
                parentReq(loreId, 'PerkSecurityLocksmithingLoreName'),
                pointRequirement(masterId),
            },
            cost = 0,
            localizedName = function() return l10n('PerkSecurityMasterlyLockpickingName') end,
            localizedDescription = function()
                return descriptionWithVisibleRequirements(
                    l10n('PerkSecurityMasterlyLockpickingDescription'),
                    securityReqLines(securityMasterlyLockpickingReq)
                )
            end,
            art = 'textures\\levelup\\thief',
            onAdd = function() setSecurityActive('masterlyLockpicking', true, masterId) end,
            onRemove = function() setSecurityActive('masterlyLockpicking', false, masterId) end,
        }, { id='security', type=skillsSection, group=treeName('PerkTreeSecurityName'), order=22, x=0.50, y=0.18, parent=loreId })

        if type(framework.registerConstellation) == 'function' then
            framework.registerConstellation({
                mod='Morrowind Requiem', type=skillsSection, group=treeName('PerkTreeSecurityName'),
                shapeSize={420,620},
                positions={
                    [cheapId]={0.50,0.86},
                    [loreId]={0.50,0.52},
                    [masterId]={0.50,0.18},
                },
            })
            if DEBUG then if requiemDebugEnabled() then print('[Requiem:PerkTreeUI] Registered constellation | Security | nodes=3 | requirements=5/45/90 | access=Novice+Apprentice / Adept+Expert / Master') end end
        end
    end

    -- v0.96z76 Pickpocket: deterministic three-step training. Perks unlock
    -- categories; target level raises a hard Pickpocket requirement.
    if pickpocketCfg.enabled ~= false then
        local nimbleId = 'requiem.pickpocket.nimble_fingers'
        local skilledId = 'requiem.pickpocket.skilled_pickpocket'
        local masterId = 'requiem.pickpocket.master_pickpocket'
        local function pickpocketReqLines(skill)
            return { l10n('PerkRequirementPickpocket', { value = skill }) }
        end

        registerTreePerk(framework, {
            id = nimbleId,
            requirements = {
                minimumBaseSkillRequirement('pickpocket', pickpocketNimbleReq, 'PerkRequirementPickpocket'),
                pointRequirement(nimbleId),
            },
            cost = 0,
            localizedName = function() return l10n('PerkPickpocketNimbleFingersName') end,
            localizedDescription = function()
                return descriptionWithVisibleRequirements(
                    l10n('PerkPickpocketNimbleFingersDescription', { targetPenalty = int(pickpocketCfg.maximumTargetSkillPenalty, 10) }),
                    pickpocketReqLines(pickpocketNimbleReq)
                )
            end,
            art = 'textures\\levelup\\thief',
            onAdd = function() setPickpocketActive('nimbleFingers', true, nimbleId) end,
            onRemove = function() setPickpocketActive('nimbleFingers', false, nimbleId) end,
        }, { id='pickpocket', type=skillsSection, group=treeName('PerkTreePickpocketName'), order=23, x=0.50, y=0.86 })

        registerTreePerk(framework, {
            id = skilledId,
            requirements = {
                minimumBaseSkillRequirement('pickpocket', pickpocketSkilledReq, 'PerkRequirementPickpocket'),
                parentReq(nimbleId, 'PerkPickpocketNimbleFingersName'),
                pointRequirement(skilledId),
            },
            cost = 0,
            localizedName = function() return l10n('PerkPickpocketSkilledName') end,
            localizedDescription = function()
                return descriptionWithVisibleRequirements(
                    l10n('PerkPickpocketSkilledDescription'),
                    pickpocketReqLines(pickpocketSkilledReq)
                )
            end,
            art = 'textures\\levelup\\thief',
            onAdd = function() setPickpocketActive('skilledPickpocket', true, skilledId) end,
            onRemove = function() setPickpocketActive('skilledPickpocket', false, skilledId) end,
        }, { id='pickpocket', type=skillsSection, group=treeName('PerkTreePickpocketName'), order=24, x=0.50, y=0.52, parent=nimbleId })

        registerTreePerk(framework, {
            id = masterId,
            requirements = {
                minimumBaseSkillRequirement('pickpocket', pickpocketMasterReq, 'PerkRequirementPickpocket'),
                parentReq(skilledId, 'PerkPickpocketSkilledName'),
                pointRequirement(masterId),
            },
            cost = 0,
            localizedName = function() return l10n('PerkPickpocketMasterName') end,
            localizedDescription = function()
                return descriptionWithVisibleRequirements(
                    l10n('PerkPickpocketMasterDescription'),
                    pickpocketReqLines(pickpocketMasterReq)
                )
            end,
            art = 'textures\\levelup\\thief',
            onAdd = function() setPickpocketActive('masterPickpocket', true, masterId) end,
            onRemove = function() setPickpocketActive('masterPickpocket', false, masterId) end,
        }, { id='pickpocket', type=skillsSection, group=treeName('PerkTreePickpocketName'), order=25, x=0.50, y=0.18, parent=skilledId })

        if type(framework.registerConstellation) == 'function' then
            framework.registerConstellation({
                mod='Morrowind Requiem', type=skillsSection, group=treeName('PerkTreePickpocketName'),
                shapeSize={420,620},
                positions={
                    [nimbleId]={0.50,0.86},
                    [skilledId]={0.50,0.52},
                    [masterId]={0.50,0.18},
                },
            })
            if DEBUG then if requiemDebugEnabled() then print('[Requiem:PerkTreeUI] Registered constellation | Pickpocket | nodes=3 | requirements=5/45/90 | deterministic item tiers') end end
        end
    end

    -- v0.96z80zu: shared Alchemy root with independent potion / poison branches.
    -- Fundamentals is a hard brewing prerequisite. Branch nodes raise the
    -- quality ceiling of their own family; apparatus/ingredient caps still win.
    -- Poisoncraft also scales charges per weapon application with base Alchemy.
    if alchemyCfg.enabled ~= false then
        local potionCfg = alchemyCfg.potions or {}
        local poisonCfg = alchemyCfg.poisons or {}
        local defs = {
            { key='fundamentals', id='requiem.alchemy.fundamentals', name='PerkAlchemyFundamentalsName', desc='PerkAlchemyFundamentalsDescription', req=alchemyFundamentalsReq, cap=tostring((alchemyCfg.fundamentals or {}).tierCap or 'cheap'), parent=nil, parentName=nil, order=10, x=0.50, y=0.88, family='both' },

            { key='potionPractical', id='requiem.alchemy.potion_practical', name='PerkAlchemyPotionPracticalName', desc='PerkAlchemyPotionPracticalDescription', req=alchemyPotionPracticalReq, cap=tostring((potionCfg.practical or {}).tierCap or 'standard'), parent='requiem.alchemy.fundamentals', parentName='PerkAlchemyFundamentalsName', order=20, x=0.27, y=0.64, family='potion' },
            { key='potionAdvanced', id='requiem.alchemy.potion_advanced', name='PerkAlchemyPotionAdvancedName', desc='PerkAlchemyPotionAdvancedDescription', req=alchemyPotionAdvancedReq, cap=tostring((potionCfg.advanced or {}).tierCap or 'quality'), parent='requiem.alchemy.potion_practical', parentName='PerkAlchemyPotionPracticalName', order=30, x=0.27, y=0.41, family='potion' },
            { key='potionMaster', id='requiem.alchemy.potion_master', name='PerkAlchemyPotionMasterName', desc='PerkAlchemyPotionMasterDescription', req=alchemyPotionMasterReq, cap=tostring((potionCfg.master or {}).tierCap or 'exclusive'), parent='requiem.alchemy.potion_advanced', parentName='PerkAlchemyPotionAdvancedName', order=40, x=0.27, y=0.18, family='potion' },

            { key='poisonPractical', id='requiem.alchemy.poison_practical', name='PerkAlchemyPoisonPracticalName', desc='PerkAlchemyPoisonPracticalDescription', req=alchemyPoisonPracticalReq, cap=tostring((poisonCfg.practical or {}).tierCap or 'standard'), parent='requiem.alchemy.fundamentals', parentName='PerkAlchemyFundamentalsName', order=50, x=0.73, y=0.64, family='poison' },
            { key='poisonAdvanced', id='requiem.alchemy.poison_advanced', name='PerkAlchemyPoisonAdvancedName', desc='PerkAlchemyPoisonAdvancedDescription', req=alchemyPoisonAdvancedReq, cap=tostring((poisonCfg.advanced or {}).tierCap or 'quality'), parent='requiem.alchemy.poison_practical', parentName='PerkAlchemyPoisonPracticalName', order=60, x=0.73, y=0.41, family='poison' },
            { key='poisonMaster', id='requiem.alchemy.poison_master', name='PerkAlchemyPoisonMasterName', desc='PerkAlchemyPoisonMasterDescription', req=alchemyPoisonMasterReq, cap=tostring((poisonCfg.master or {}).tierCap or 'exclusive'), parent='requiem.alchemy.poison_advanced', parentName='PerkAlchemyPoisonAdvancedName', order=70, x=0.73, y=0.18, family='poison' },
        }
        local alchemyTierNameKeys = {
            bargain='AlchemyMvpTierBargain', cheap='AlchemyMvpTierCheap', standard='AlchemyMvpTierStandard',
            quality='AlchemyMvpTierQuality', exclusive='AlchemyMvpTierExclusive',
        }
        for _, def in ipairs(defs) do
            local requirements = { minimumBaseSkillRequirement('alchemy', def.req, 'PerkRequirementAlchemy') }
            if def.parent then
                requirements[#requirements + 1] = (R and type(R.hasPerk) == 'function') and R.hasPerk(def.parent) or ownedPerkRequirement(def.parent, def.parentName)
            end
            requirements[#requirements + 1] = pointRequirement(def.id)
            local perkKey, perkId, nameKey, descKey, req, cap, parentId, order = def.key, def.id, def.name, def.desc, def.req, def.cap, def.parent, def.order
            registerTreePerk(framework, {
                id = perkId, requirements = requirements, cost = 0, art = 'textures\\levelup\\mage',
                localizedName = function() return l10n(nameKey) end,
                localizedDescription = function()
                    local tierNameKey = alchemyTierNameKeys[cap]
                    local qualityName = tierNameKey and l10n(tierNameKey) or cap
                    local params = { quality = qualityName }
                    if perkKey == 'poisonPractical' then
                        local chargeCfg = balance.alchemyPoison
                        local practical = chargeCfg.poisonPractical
                        local poisonRules = require('scripts.Requiem.weapon_poison_rules')
                        params.skillStep = practical.skillStep
                        params.chargesPerStep = practical.chargesPerStep
                        params.minimumCharges = poisonRules.applicationCharges(0, false, chargeCfg)
                        params.exampleSkill = 100
                        params.exampleCharges = poisonRules.applicationCharges(params.exampleSkill, true, chargeCfg)
                    end
                    return descriptionWithVisibleRequirements(
                        l10n(descKey, params),
                        { l10n('PerkRequirementAlchemy', { value = req }) }
                    )
                end,
                onAdd = function() setAlchemyActive(perkKey, true, perkId) end,
                onRemove = function() setAlchemyActive(perkKey, false, perkId) end,
            }, { id='alchemy', type=skillsSection, group=treeName('PerkTreeAlchemyName'), order=order, x=def.x, y=def.y, parent=parentId })
        end
        registerAlchemyMutationPerks(framework, alchemyCfg, R, skillsSection)
        if type(framework.registerConstellation) == 'function' then
            framework.registerConstellation({
                mod='Morrowind Requiem', type=skillsSection, group=treeName('PerkTreeAlchemyName'), shapeSize={760,720},
                positions={
                    ['requiem.alchemy.fundamentals']={0.50,0.88},
                    ['requiem.alchemy.potion_practical']={0.27,0.64}, ['requiem.alchemy.potion_advanced']={0.27,0.41}, ['requiem.alchemy.potion_master']={0.27,0.18},
                    ['requiem.alchemy.poison_practical']={0.73,0.64}, ['requiem.alchemy.poison_advanced']={0.73,0.41}, ['requiem.alchemy.poison_master']={0.73,0.18},
                    ['requiem.alchemy.night_vision']={0.50,0.68}, ['requiem.alchemy.regeneration']={0.50,0.49}, ['requiem.alchemy.immunization']={0.50,0.30},
                    ['requiem.alchemy.fortified_muscles']={0.42,0.11}, ['requiem.alchemy.alchemical_intellect']={0.58,0.11},
                },
            })
            if DEBUG then if requiemDebugEnabled() then print('[Requiem:PerkTreeUI] Registered constellation | Alchemy | root + Potion/Mutation/Poison branches | mutation=NightVision->Regeneration->Immunization->Muscles/Intellect') end end
        end
    end

    -- v0.96z81m: compact four-node Enchanting tree.
    -- Soul gates are based on captured soul value, not on the soul gem record.
    if enchantingCfg.enabled ~= false then
        local defs = {
            { key='fundamentals', id='requiem.enchanting.fundamentals', name='PerkEnchantingFundamentalsName', desc='PerkEnchantingFundamentalsDescription', req=enchantingFundamentalsReq, cap=number((enchantingCfg.fundamentals or {}).maxSoulPower, 60), parent=nil, parentName=nil, order=10, x=0.50, y=0.86 },
            { key='experienced', id='requiem.enchanting.experienced', name='PerkEnchantingExperiencedName', desc='PerkEnchantingExperiencedDescription', req=enchantingExperiencedReq, cap=number((enchantingCfg.experienced or {}).maxSoulPower, 120), parent='requiem.enchanting.fundamentals', parentName='PerkEnchantingFundamentalsName', order=20, x=0.50, y=0.63 },
            { key='expert', id='requiem.enchanting.expert', name='PerkEnchantingExpertName', desc='PerkEnchantingExpertDescription', req=enchantingExpertReq, cap=number((enchantingCfg.expert or {}).maxSoulPower, 180), parent='requiem.enchanting.experienced', parentName='PerkEnchantingExperiencedName', order=30, x=0.50, y=0.40 },
            { key='master', id='requiem.enchanting.master', name='PerkEnchantingMasterName', desc='PerkEnchantingMasterDescription', req=enchantingMasterReq, cap=number((enchantingCfg.master or {}).maxSoulPower, 600), parent='requiem.enchanting.expert', parentName='PerkEnchantingExpertName', order=40, x=0.50, y=0.17 },
        }
        local dualPercent = math.floor(number((((balance.enchantingMvp or {}).creation or {}).dualEffectPowerMultiplier), 0.60) * 100 + 0.5)
        local reductionPercent = math.floor(number((enchantingCfg.fundamentals or {}).maximumWeaponChargeCostReduction, 0.40) * 100 + 0.5)
        for _, def in ipairs(defs) do
            local requirements = { minimumBaseSkillRequirement('enchant', def.req, 'PerkRequirementEnchanting') }
            if def.parent then
                requirements[#requirements + 1] = (R and type(R.hasPerk) == 'function')
                    and R.hasPerk(def.parent)
                    or ownedPerkRequirement(def.parent, def.parentName)
            end
            requirements[#requirements + 1] = pointRequirement(def.id)
            local perkKey, perkId, nameKey, descKey = def.key, def.id, def.name, def.desc
            local req, cap, parentId, order = def.req, def.cap, def.parent, def.order
            registerTreePerk(framework, {
                id = perkId,
                requirements = requirements,
                cost = 0,
                art = 'textures\\levelup\\mage',
                localizedName = function() return l10n(nameKey) end,
                localizedDescription = function()
                    local params = {
                        soul = math.floor(cap + 0.5),
                        reduction = reductionPercent,
                        dual = dualPercent,
                    }
                    return descriptionWithVisibleRequirements(
                        l10n(descKey, params),
                        { l10n('PerkRequirementEnchanting', { value = req }) }
                    )
                end,
                onAdd = function() setEnchantingActive(perkKey, true, perkId) end,
                onRemove = function() setEnchantingActive(perkKey, false, perkId) end,
            }, {
                id='enchanting', type=skillsSection, group=treeName('PerkTreeEnchantingName'),
                order=order, x=def.x, y=def.y, parent=parentId,
            })
        end
        if type(framework.registerConstellation) == 'function' then
            framework.registerConstellation({
                mod='Morrowind Requiem', type=skillsSection, group=treeName('PerkTreeEnchantingName'),
                shapeSize={420,650},
                positions={
                    ['requiem.enchanting.fundamentals']={0.50,0.86},
                    ['requiem.enchanting.experienced']={0.50,0.63},
                    ['requiem.enchanting.expert']={0.50,0.40},
                    ['requiem.enchanting.master']={0.50,0.17},
                },
            })
            if DEBUG then
                if requiemDebugEnabled() then print('[Requiem:PerkTreeUI] Registered constellation | Enchanting | nodes=4 | soul caps=60/120/180/600 | master dual effects=60%+60%') end
            end
        end
    end

    -- v0.95a: Speechcraft splits after Haggling, matching Requiem's commerce/social shape.
    -- Silver Tongue owns dialogue-check skill, while Merchant -> Fencing remains the commerce branch.
    -- Leadership and Masquerade are intentionally deferred.
    if speechcraftCfg.enabled ~= false then
        local hagglingId = 'requiem.speechcraft.haggling'
        local silverTongueId = 'requiem.speechcraft.silver_tongue'
        local merchantId = 'requiem.speechcraft.merchant'
        local fencingId = 'requiem.speechcraft.fencing'

        registerTreePerk(framework, {
            id = hagglingId,
            requirements = {
                minimumBaseSkillRequirement('speechcraft', speechcraftHagglingReq, 'PerkRequirementSpeechcraft'),
                pointRequirement(hagglingId),
            },
            cost = 0,
            localizedName = function() return l10n('PerkSpeechcraftHagglingName') end,
            localizedDescription = function()
                return descriptionWithVisibleRequirements(
                    l10n('PerkSpeechcraftHagglingDescription', {
                        worstBuy = math.floor(number(((balance.economy or {}).trade or {}).maxFactor, 2.50) * 100 + 0.5),
                        bestBuy = math.floor(number(((balance.economy or {}).trade or {}).minFactor, 1.50) * 100 + 0.5),
                    }),
                    { l10n('PerkRequirementSpeechcraft', { value = speechcraftHagglingReq }) }
                )
            end,
            art = 'textures\\levelup\\thief',
            onAdd = function() setSpeechcraftActive('haggling', true, hagglingId) end,
            onRemove = function() setSpeechcraftActive('haggling', false, hagglingId) end,
        }, { id = 'speechcraft', type = skillsSection, group = treeName('PerkTreeSpeechcraftName'), order = 5, x = 0.50, y = 0.88 })

        registerTreePerk(framework, {
            id = silverTongueId,
            requirements = {
                minimumBaseSkillRequirement('speechcraft', speechcraftSilverTongueReq, 'PerkRequirementSpeechcraft'),
                (R and type(R.hasPerk) == 'function')
                    and R.hasPerk(hagglingId)
                    or ownedPerkRequirement(hagglingId, 'PerkSpeechcraftHagglingName'),
                pointRequirement(silverTongueId),
            },
            cost = 0,
            localizedName = function() return l10n('PerkSpeechcraftSilverTongueName') end,
            localizedDescription = function()
                local buyPct = math.floor((1.0 - number((speechcraftCfg.silverTongue or {}).oppositeSexBuyMultiplier, 0.90)) * 100 + 0.5)
                local sellPct = math.floor((number((speechcraftCfg.silverTongue or {}).oppositeSexSellMultiplier, 1.10) - 1.0) * 100 + 0.5)
                return descriptionWithVisibleRequirements(
                    l10n('PerkSpeechcraftSilverTongueDescription', {
                        buy = buyPct,
                        sell = sellPct,
                        dialogue = math.floor(number((speechcraftCfg.silverTongue or {}).dialogueCheckBonus, 15.0) + 0.5),
                        oppositeDialogue = math.floor(number((speechcraftCfg.silverTongue or {}).dialogueCheckBonus, 15.0)
                            + math.max(0.0, number((speechcraftCfg.silverTongue or {}).oppositeSexDialogueExtraBonus, 0.0)) + 0.5),
                    }),
                    {
                        l10n('PerkRequirementSpeechcraft', { value = speechcraftSilverTongueReq }),
                        l10n('PerkRequirementParent', { perk = l10n('PerkSpeechcraftHagglingName') }),
                    }
                )
            end,
            art = 'textures\\levelup\\thief',
            onAdd = function() setSpeechcraftActive('silverTongue', true, silverTongueId) end,
            onRemove = function() setSpeechcraftActive('silverTongue', false, silverTongueId) end,
        }, { id = 'speechcraft', type = skillsSection, group = treeName('PerkTreeSpeechcraftName'), order = 6, x = 0.30, y = 0.62, parent = hagglingId })

        registerTreePerk(framework, {
            id = merchantId,
            requirements = {
                minimumBaseSkillRequirement('speechcraft', speechcraftMerchantReq, 'PerkRequirementSpeechcraft'),
                (R and type(R.hasPerk) == 'function')
                    and R.hasPerk(hagglingId)
                    or ownedPerkRequirement(hagglingId, 'PerkSpeechcraftHagglingName'),
                pointRequirement(merchantId),
            },
            cost = 0,
            localizedName = function() return l10n('PerkSpeechcraftMerchantName') end,
            localizedDescription = function()
                local merchantCfg = speechcraftCfg.merchant or {}
                local sellPct = math.floor((number(merchantCfg.sellMultiplier, 1.15) - 1.0) * 100 + 0.5)
                local investment = merchantCfg.investment or {}
                return descriptionWithVisibleRequirements(
                    l10n('PerkSpeechcraftMerchantDescription', {
                        sell = sellPct,
                        cost = math.floor(number(investment.cost, 500)),
                        bonus = math.floor(number(investment.goldBonus, 500)),
                    }),
                    {
                        l10n('PerkRequirementSpeechcraft', { value = speechcraftMerchantReq }),
                        l10n('PerkRequirementParent', { perk = l10n('PerkSpeechcraftHagglingName') }),
                    }
                )
            end,
            art = 'textures\\levelup\\thief',
            onAdd = function() setSpeechcraftActive('merchant', true, merchantId) end,
            onRemove = function() setSpeechcraftActive('merchant', false, merchantId) end,
        }, { id = 'speechcraft', type = skillsSection, group = treeName('PerkTreeSpeechcraftName'), order = 7, x = 0.70, y = 0.62, parent = hagglingId })

        registerTreePerk(framework, {
            id = fencingId,
            requirements = {
                minimumBaseSkillRequirement('speechcraft', speechcraftFencingReq, 'PerkRequirementSpeechcraft'),
                (R and type(R.hasPerk) == 'function')
                    and R.hasPerk(merchantId)
                    or ownedPerkRequirement(merchantId, 'PerkSpeechcraftMerchantName'),
                pointRequirement(fencingId),
            },
            cost = 0,
            localizedName = function() return l10n('PerkSpeechcraftFencingName') end,
            localizedDescription = function()
                return descriptionWithVisibleRequirements(
                    l10n('PerkSpeechcraftFencingDescription'),
                    {
                        l10n('PerkRequirementSpeechcraft', { value = speechcraftFencingReq }),
                        l10n('PerkRequirementParent', { perk = l10n('PerkSpeechcraftMerchantName') }),
                    }
                )
            end,
            art = 'textures\\levelup\\thief',
            onAdd = function() setSpeechcraftActive('fencing', true, fencingId) end,
            onRemove = function() setSpeechcraftActive('fencing', false, fencingId) end,
        }, { id = 'speechcraft', type = skillsSection, group = treeName('PerkTreeSpeechcraftName'), order = 8, x = 0.70, y = 0.24, parent = merchantId })

        if type(framework.registerConstellation) == 'function' then
            framework.registerConstellation({
                mod = 'Morrowind Requiem', type = skillsSection, group = treeName('PerkTreeSpeechcraftName'),
                shapeSize = { 520, 560 },
                positions = {
                    ['requiem.speechcraft.haggling'] = { 0.50, 0.90 },
                    ['requiem.speechcraft.silver_tongue'] = { 0.30, 0.62 },
                    ['requiem.speechcraft.merchant'] = { 0.70, 0.62 },
                    ['requiem.speechcraft.fencing'] = { 0.70, 0.24 },
                },
            })
            if DEBUG then if requiemDebugEnabled() then print('[Requiem:PerkTreeUI] Registered constellation | Speechcraft | nodes=4 | edges=3 via R.hasPerk | Haggling -> Silver Tongue | Haggling -> Merchant -> Fencing') end end
        end
    end

    -- v0.70c: first physical Armor branch. Conditioning is the common root
    -- for both the physical fighter and battlemage sides.
    if armorCfg.enabled ~= false then
        local conditioningId = 'requiem.armor.conditioning'
        local conditioningReduction = math.floor(number((armorCfg.conditioning or {}).armorWeightReduction, 0.05) * 100 + 0.5)
        registerTreePerk(framework, {
            id = conditioningId,
            requirements = {
                minimumBaseSkillRequirement('armor', armorConditioningReq, 'PerkRequirementArmor'),
                pointRequirement(conditioningId),
            },
            cost = 0,
            localizedName = function() return l10n('PerkArmorConditioningName') end,
            localizedDescription = function()
                return descriptionWithVisibleRequirements(
                    l10n('PerkArmorConditioningDescription', {
                        percent = conditioningReduction,
                        mediumImpact = armorMediumTrainingImpactMax,
                        heavyImpact = armorHeavyTrainingImpactMax,
                    }),
                    { l10n('PerkRequirementArmor', { value = armorConditioningReq }) }
                )
            end,
            art = 'textures\\levelup\\knight',
            onAdd = function() setArmorPhysicalActive('conditioning', true, conditioningId) end,
            onRemove = function() setArmorPhysicalActive('conditioning', false, conditioningId) end,
        }, { id = 'armor', type = skillsSection, group = treeName('PerkTreeArmorName'), order = 5, x = 0.50, y = 0.92 })

        local relentlessId = 'requiem.armor.relentless_onslaught'
        local relentlessReduction = math.floor(number((armorCfg.relentlessOnslaught or {}).armorWeightReduction, 0.15) * 100 + 0.5)
        local rushCfg = (armorCfg.relentlessOnslaught or {}).bullRush or {}
        registerTreePerk(framework, {
            id = relentlessId,
            requirements = {
                minimumBaseSkillRequirement('armor', armorRelentlessReq, 'PerkRequirementArmor'),
                (R and type(R.hasPerk) == 'function')
                    and R.hasPerk(conditioningId)
                    or ownedPerkRequirement(conditioningId, 'PerkArmorConditioningName'),
                pointRequirement(relentlessId),
            },
            cost = 0,
            localizedName = function() return l10n('PerkArmorRelentlessOnslaughtName') end,
            localizedDescription = function()
                return descriptionWithVisibleRequirements(
                    l10n('PerkArmorRelentlessOnslaughtDescription', {
                        percent = relentlessReduction,
                    }),
                    {
                        l10n('PerkRequirementArmor', { value = armorRelentlessReq }),
                        l10n('PerkRequirementParent', { perk = l10n('PerkArmorConditioningName') }),
                    }
                )
            end,
            art = 'textures\\levelup\\knight',
            onAdd = function() setArmorPhysicalActive('relentlessOnslaught', true, relentlessId) end,
            onRemove = function() setArmorPhysicalActive('relentlessOnslaught', false, relentlessId) end,
        }, { id = 'armor', type = skillsSection, group = treeName('PerkTreeArmorName'), order = 20, parent = conditioningId })

        local combatTrainingId = 'requiem.armor.combat_training'
        local combatTrainingReduction = math.floor(number((armorCfg.combatTraining or {}).armorWeightReduction, 0.15) * 100 + 0.5)
        registerTreePerk(framework, {
            id = combatTrainingId,
            requirements = {
                minimumBaseSkillRequirement('armor', armorCombatTrainingReq, 'PerkRequirementArmor'),
                (R and type(R.hasPerk) == 'function')
                    and R.hasPerk(conditioningId)
                    or ownedPerkRequirement(conditioningId, 'PerkArmorConditioningName'),
                pointRequirement(combatTrainingId),
            },
            cost = 0,
            localizedName = function() return l10n('PerkArmorCombatTrainingName') end,
            localizedDescription = function()
                return descriptionWithVisibleRequirements(
                    l10n('PerkArmorCombatTrainingDescription', { percent = combatTrainingReduction }),
                    {
                        l10n('PerkRequirementArmor', { value = armorCombatTrainingReq }),
                        l10n('PerkRequirementParent', { perk = l10n('PerkArmorConditioningName') }),
                    }
                )
            end,
            art = 'textures\\levelup\\knight',
            onAdd = function() setArmorPhysicalActive('combatTraining', true, combatTrainingId) end,
            onRemove = function() setArmorPhysicalActive('combatTraining', false, combatTrainingId) end,
        }, { id = 'armor', type = skillsSection, group = treeName('PerkTreeArmorName'), order = 25, parent = conditioningId })

        local fortitudeId = 'requiem.armor.fortitude'
        local fortitudeCfg = armorCfg.fortitude or {}
        local fortitudeReduction = math.floor(number(fortitudeCfg.armorWeightReduction, 0.20) * 100 + 0.5)
        registerTreePerk(framework, {
            id = fortitudeId,
            requirements = {
                minimumBaseSkillRequirement('armor', armorFortitudeReq, 'PerkRequirementArmor'),
                (R and type(R.hasPerk) == 'function')
                    and R.hasPerk(combatTrainingId)
                    or ownedPerkRequirement(combatTrainingId, 'PerkArmorCombatTrainingName'),
                pointRequirement(fortitudeId),
            },
            cost = 0,
            localizedName = function() return l10n('PerkArmorFortitudeName') end,
            localizedDescription = function()
                return descriptionWithVisibleRequirements(
                    l10n('PerkArmorFortitudeDescription', {
                        fatigue = number(fortitudeCfg.maxFatigueBonus, 40),
                        carry = number(fortitudeCfg.carryWeightBonus, 20),
                        percent = fortitudeReduction,
                    }),
                    {
                        l10n('PerkRequirementArmor', { value = armorFortitudeReq }),
                        l10n('PerkRequirementParent', { perk = l10n('PerkArmorCombatTrainingName') }),
                    }
                )
            end,
            art = 'textures\\levelup\\knight',
            onAdd = function() setArmorPhysicalActive('fortitude', true, fortitudeId) end,
            onRemove = function() setArmorPhysicalActive('fortitude', false, fortitudeId) end,
        }, { id = 'armor', type = skillsSection, group = treeName('PerkTreeArmorName'), order = 50, parent = combatTrainingId })

        local powerId = 'requiem.armor.power_of_the_combatant'
        local powerCfg = armorCfg.powerOfTheCombatant or {}
        local powerReduction = math.floor(number(powerCfg.armorWeightReduction, 0.10) * 100 + 0.5)
        registerTreePerk(framework, {
            id = powerId,
            requirements = {
                minimumBaseSkillRequirement('armor', armorPowerReq, 'PerkRequirementArmor'),
                (R and type(R.hasPerk) == 'function')
                    and R.hasPerk(fortitudeId)
                    or ownedPerkRequirement(fortitudeId, 'PerkArmorFortitudeName'),
                pointRequirement(powerId),
            },
            cost = 0,
            localizedName = function() return l10n('PerkArmorPowerOfTheCombatantName') end,
            localizedDescription = function()
                return descriptionWithVisibleRequirements(
                    l10n('PerkArmorPowerOfTheCombatantDescription', {
                        instant = number(powerCfg.instantFatigueRestore, 100),
                        perSecond = number(powerCfg.fatigueRestorePerSecond, 25),
                        duration = number(powerCfg.durationSeconds, 30),
                        percent = powerReduction,
                    }),
                    {
                        l10n('PerkRequirementArmor', { value = armorPowerReq }),
                        l10n('PerkRequirementParent', { perk = l10n('PerkArmorFortitudeName') }),
                    }
                )
            end,
            art = 'textures\\levelup\\knight',
            onAdd = function() setArmorPhysicalActive('powerOfTheCombatant', true, powerId) end,
            onRemove = function() setArmorPhysicalActive('powerOfTheCombatant', false, powerId) end,
        }, { id = 'armor', type = skillsSection, group = treeName('PerkTreeArmorName'), order = 75, parent = fortitudeId })

        local juggernautId = 'requiem.armor.juggernaut'
        local juggernautCfg = armorCfg.juggernaut or {}
        local juggernautReduction = math.floor(number(juggernautCfg.armorWeightReduction, 0.10) * 100 + 0.5)
        local juggernautArmor = math.floor((number(juggernautCfg.armorRatingMultiplier, 1.10) - 1.0) * 100 + 0.5)
        local juggernautStagger = math.floor((1.0 - number(juggernautCfg.incomingStaggerForceMultiplier, 0.10)) * 100 + 0.5)
        local juggernautRequired = int(juggernautCfg.requiredArmoredBodyPieces, 7)
        local juggernautTotal = int(juggernautCfg.totalArmoredBodySlots, 8)
        registerTreePerk(framework, {
            id = juggernautId,
            requirements = {
                minimumBaseSkillRequirement('armor', armorJuggernautReq, 'PerkRequirementArmor'),
                (R and type(R.hasPerk) == 'function')
                    and R.hasPerk(powerId)
                    or ownedPerkRequirement(powerId, 'PerkArmorPowerOfTheCombatantName'),
                pointRequirement(juggernautId),
            },
            cost = 0,
            localizedName = function() return l10n('PerkArmorJuggernautName') end,
            localizedDescription = function()
                return descriptionWithVisibleRequirements(
                    l10n('PerkArmorJuggernautDescription', {
                        percent = juggernautReduction,
                        armor = juggernautArmor,
                        stagger = juggernautStagger,
                        requiredPieces = juggernautRequired,
                        totalPieces = juggernautTotal,
                    }),
                    {
                        l10n('PerkRequirementArmor', { value = armorJuggernautReq }),
                        l10n('PerkRequirementParent', { perk = l10n('PerkArmorPowerOfTheCombatantName') }),
                    }
                )
            end,
            art = 'textures\\levelup\\knight',
            onAdd = function() setArmorPhysicalActive('juggernaut', true, juggernautId) end,
            onRemove = function() setArmorPhysicalActive('juggernaut', false, juggernautId) end,
        }, { id = 'armor', type = skillsSection, group = treeName('PerkTreeArmorName'), order = 100, parent = powerId })
    end

    -- v0.76: modern Requiem Evasion tree with Meteoric Reflexes adapted to true Avoidance (Combat Reflexes intentionally omitted).
    if evasionCfg.enabled ~= false then
        local agilityId = 'requiem.evasion.agility'
        local dodgeId = 'requiem.evasion.dodge'
        local finesseId = 'requiem.evasion.finesse'
        local agileId = 'requiem.evasion.agile_spellcasting'
        local dexterityId = 'requiem.evasion.dexterity'
        local vexingId = 'requiem.evasion.vexing_flanker'
        local windId = 'requiem.evasion.wind_walker'
        local meteoricId = 'requiem.evasion.meteoric_reflexes'
        local agilityCfg = evasionCfg.agility or {}
        local dodgePerkCfg = evasionCfg.dodge or {}
        local finesseCfg = evasionCfg.finesse or {}
        local dexterityCfg = evasionCfg.dexterity or {}
        local vexingCfg = evasionCfg.vexingFlanker or {}
        local windCfg = evasionCfg.windWalker or {}
        local meteoricCfg = evasionCfg.meteoricReflexes or {}

        registerTreePerk(framework, {
            id = agilityId,
            requirements = {
                minimumBaseSkillRequirement('evasion', evasionAgilityReq, 'PerkRequirementEvasion'),
                pointRequirement(agilityId),
            },
            cost = 0,
            localizedName = function() return l10n('PerkEvasionAgilityName') end,
            localizedDescription = function()
                return descriptionWithVisibleRequirements(
                    l10n('PerkEvasionAgilityDescription', {
                        weight = math.floor(number(agilityCfg.armorWeightReduction, 0.50) * 100 + 0.5),
                        fall = math.floor((1.0 - number(agilityCfg.fallDamageMultiplier, 0.75)) * 100 + 0.5),
                        impact = evasionTrainingImpactMax,
                    }),
                    { l10n('PerkRequirementEvasion', { value = evasionAgilityReq }) }
                )
            end,
            art = 'textures\\levelup\\thief',
            onAdd = function() setEvasionActive('agility', true, agilityId) end,
            onRemove = function() setEvasionActive('agility', false, agilityId) end,
        }, { id = 'evasion', type = skillsSection, group = treeName('PerkTreeEvasionName'), order = 5 })

        registerTreePerk(framework, {
            id = dodgeId,
            requirements = {
                minimumBaseSkillRequirement('evasion', evasionDodgeReq, 'PerkRequirementEvasion'),
                (R and type(R.hasPerk) == 'function') and R.hasPerk(agilityId)
                    or ownedPerkRequirement(agilityId, 'PerkEvasionAgilityName'),
                pointRequirement(dodgeId),
            },
            cost = 0,
            localizedName = function() return l10n('PerkEvasionDodgeName') end,
            localizedDescription = function()
                return descriptionWithVisibleRequirements(
                    l10n('PerkEvasionDodgeDescription', {
                        chance = math.floor(number(dodgePerkCfg.passiveAvoidanceChance, 0.10) * 100 + 0.5),
                    }),
                    {
                        l10n('PerkRequirementEvasion', { value = evasionDodgeReq }),
                        l10n('PerkRequirementParent', { perk = l10n('PerkEvasionAgilityName') }),
                    }
                )
            end,
            art = 'textures\\levelup\\thief',
            onAdd = function() setEvasionActive('dodge', true, dodgeId) end,
            onRemove = function() setEvasionActive('dodge', false, dodgeId) end,
        }, { id = 'evasion', type = skillsSection, group = treeName('PerkTreeEvasionName'), order = 20, parent = agilityId })

        registerTreePerk(framework, {
            id = finesseId,
            requirements = {
                minimumBaseSkillRequirement('evasion', evasionFinesseReq, 'PerkRequirementEvasion'),
                (R and type(R.hasPerk) == 'function') and R.hasPerk(agilityId)
                    or ownedPerkRequirement(agilityId, 'PerkEvasionAgilityName'),
                pointRequirement(finesseId),
            },
            cost = 0,
            localizedName = function() return l10n('PerkEvasionFinesseName') end,
            localizedDescription = function()
                return descriptionWithVisibleRequirements(
                    l10n('PerkEvasionFinesseDescription', {
                        damage = math.floor((number(finesseCfg.powerAttackDamageMultiplier, 1.12) - 1.0) * 100 + 0.5),
                    }),
                    {
                        l10n('PerkRequirementEvasion', { value = evasionFinesseReq }),
                        l10n('PerkRequirementParent', { perk = l10n('PerkEvasionAgilityName') }),
                    }
                )
            end,
            art = 'textures\\levelup\\thief',
            onAdd = function() setEvasionActive('finesse', true, finesseId) end,
            onRemove = function() setEvasionActive('finesse', false, finesseId) end,
        }, { id = 'evasion', type = skillsSection, group = treeName('PerkTreeEvasionName'), order = 25, parent = agilityId })

        registerTreePerk(framework, {
            id = agileId,
            requirements = {
                minimumBaseSkillRequirement('evasion', evasionAgileReq, 'PerkRequirementEvasion'),
                (R and type(R.hasPerk) == 'function') and R.hasPerk(agilityId)
                    or ownedPerkRequirement(agilityId, 'PerkEvasionAgilityName'),
                pointRequirement(agileId),
            },
            cost = 0,
            localizedName = function() return l10n('PerkEvasionAgileSpellcastingName') end,
            localizedDescription = function()
                return descriptionWithVisibleRequirements(
                    l10n('PerkEvasionAgileSpellcastingDescription'),
                    {
                        l10n('PerkRequirementEvasion', { value = evasionAgileReq }),
                        l10n('PerkRequirementParent', { perk = l10n('PerkEvasionAgilityName') }),
                    }
                )
            end,
            art = 'textures\\levelup\\mage',
            onAdd = function() setEvasionActive('agileSpellcasting', true, agileId) end,
            onRemove = function() setEvasionActive('agileSpellcasting', false, agileId) end,
        }, { id = 'evasion', type = skillsSection, group = treeName('PerkTreeEvasionName'), order = 30, parent = agilityId })

        registerTreePerk(framework, {
            id = dexterityId,
            requirements = {
                minimumBaseSkillRequirement('evasion', evasionDexterityReq, 'PerkRequirementEvasion'),
                (R and type(R.hasPerk) == 'function') and R.hasPerk(finesseId)
                    or ownedPerkRequirement(finesseId, 'PerkEvasionFinesseName'),
                pointRequirement(dexterityId),
            },
            cost = 0,
            localizedName = function() return l10n('PerkEvasionDexterityName') end,
            localizedDescription = function()
                return descriptionWithVisibleRequirements(
                    l10n('PerkEvasionDexterityDescription', {
                        percent = math.floor((1.0 - number(dexterityCfg.powerAttackFatigueMultiplier, 0.76)) * 100 + 0.5),
                    }),
                    {
                        l10n('PerkRequirementEvasion', { value = evasionDexterityReq }),
                        l10n('PerkRequirementParent', { perk = l10n('PerkEvasionFinesseName') }),
                    }
                )
            end,
            art = 'textures\\levelup\\thief',
            onAdd = function() setEvasionActive('dexterity', true, dexterityId) end,
            onRemove = function() setEvasionActive('dexterity', false, dexterityId) end,
        }, { id = 'evasion', type = skillsSection, group = treeName('PerkTreeEvasionName'), order = 50, parent = finesseId })

        registerTreePerk(framework, {
            id = vexingId,
            requirements = {
                minimumBaseSkillRequirement('evasion', evasionVexingReq, 'PerkRequirementEvasion'),
                (R and type(R.hasPerk) == 'function') and R.hasPerk(finesseId)
                    or ownedPerkRequirement(finesseId, 'PerkEvasionFinesseName'),
                pointRequirement(vexingId),
            },
            cost = 0,
            localizedName = function() return l10n('PerkEvasionVexingFlankerName') end,
            localizedDescription = function()
                return descriptionWithVisibleRequirements(
                    l10n('PerkEvasionVexingFlankerDescription', {
                        damage = math.floor((number(vexingCfg.runningMeleeDamageMultiplier, 1.16) - 1.0) * 100 + 0.5),
                    }),
                    {
                        l10n('PerkRequirementEvasion', { value = evasionVexingReq }),
                        l10n('PerkRequirementParent', { perk = l10n('PerkEvasionFinesseName') }),
                    }
                )
            end,
            art = 'textures\\levelup\\thief',
            onAdd = function() setEvasionActive('vexingFlanker', true, vexingId) end,
            onRemove = function() setEvasionActive('vexingFlanker', false, vexingId) end,
        }, { id = 'evasion', type = skillsSection, group = treeName('PerkTreeEvasionName'), order = 51, parent = finesseId })

        registerTreePerk(framework, {
            id = windId,
            requirements = {
                minimumBaseSkillRequirement('evasion', evasionWindReq, 'PerkRequirementEvasion'),
                (R and type(R.hasPerk) == 'function') and R.hasPerk(dexterityId)
                    or ownedPerkRequirement(dexterityId, 'PerkEvasionDexterityName'),
                pointRequirement(windId),
            },
            cost = 0,
            localizedName = function() return l10n('PerkEvasionWindWalkerName') end,
            localizedDescription = function()
                return descriptionWithVisibleRequirements(
                    l10n('PerkEvasionWindWalkerDescription', {
                        speed = math.floor(number(windCfg.movementSpeedBonusPercent, 10.0) + 0.5),
                        weight = math.floor(number(windCfg.armorWeightReduction, 0.25) * 100 + 0.5),
                    }),
                    {
                        l10n('PerkRequirementEvasion', { value = evasionWindReq }),
                        l10n('PerkRequirementParent', { perk = l10n('PerkEvasionDexterityName') }),
                    }
                )
            end,
            art = 'textures\\levelup\\thief',
            onAdd = function() setEvasionActive('windWalker', true, windId) end,
            onRemove = function() setEvasionActive('windWalker', false, windId) end,
        }, { id = 'evasion', type = skillsSection, group = treeName('PerkTreeEvasionName'), order = 75, parent = dexterityId })

        registerTreePerk(framework, {
            id = meteoricId,
            requirements = {
                minimumBaseSkillRequirement('evasion', evasionMeteoricReq, 'PerkRequirementEvasion'),
                (R and type(R.hasPerk) == 'function') and R.hasPerk(windId)
                    or ownedPerkRequirement(windId, 'PerkEvasionWindWalkerName'),
                (R and type(R.hasPerk) == 'function') and R.hasPerk(vexingId)
                    or ownedPerkRequirement(vexingId, 'PerkEvasionVexingFlankerName'),
                (R and type(R.hasPerk) == 'function') and R.hasPerk(dodgeId)
                    or ownedPerkRequirement(dodgeId, 'PerkEvasionDodgeName'),
                pointRequirement(meteoricId),
            },
            cost = 0,
            localizedName = function() return l10n('PerkEvasionMeteoricReflexesName') end,
            localizedDescription = function()
                return descriptionWithVisibleRequirements(
                    l10n('PerkEvasionMeteoricReflexesDescription', {
                        chance = math.floor(number(meteoricCfg.passiveAvoidanceChance, 0.50) * 100 + 0.5),
                    }),
                    {
                        l10n('PerkRequirementEvasion', { value = evasionMeteoricReq }),
                        l10n('PerkRequirementParent', { perk = l10n('PerkEvasionWindWalkerName') }),
                        l10n('PerkRequirementParent', { perk = l10n('PerkEvasionVexingFlankerName') }),
                        l10n('PerkRequirementParent', { perk = l10n('PerkEvasionDodgeName') }),
                    }
                )
            end,
            art = 'textures\\levelup\\thief',
            onAdd = function() setEvasionActive('meteoricReflexes', true, meteoricId) end,
            onRemove = function() setEvasionActive('meteoricReflexes', false, meteoricId) end,
        }, { id = 'evasion', type = skillsSection, group = treeName('PerkTreeEvasionName'), order = 100, parent = windId })

        if type(framework.registerConstellation) == 'function' then
            framework.registerConstellation({
                mod = 'Morrowind Requiem', type = skillsSection, group = treeName('PerkTreeEvasionName'),
                shapeSize = { 520, 700 },
                positions = {
                    [agilityId] = {0.5,0.91},
                    [dodgeId] = {0.14,0.73},
                    [finesseId] = {0.55,0.72},
                    [agileId] = {0.9,0.72},
                    [dexterityId] = {0.55,0.5},
                    [vexingId] = {0.8,0.5},
                    [windId] = {0.55,0.3},
                    [meteoricId] = {0.55,0.08},
                },
            })
            if DEBUG then
                if requiemDebugEnabled() then print('[Requiem:PerkTreeUI] Registered constellation | Morrowind Requiem -> Skills -> Evasion | nodes=8 | Agility -> Dodge + Finesse -> Dexterity/Wind Walker + Vexing Flanker -> Meteoric Reflexes; Agile Spellcasting side branch') end
            end
        end
    end

    if armorCfg.enabled ~= false then
        local armorTree = { id = 'armor', type = skillsSection, group = treeName('PerkTreeArmorName') }
        local armorDefs = {
            { key='combatCasting', id='requiem.armor.combat_casting', name='PerkArmorCombatCastingName', desc='PerkArmorCombatCastingDescription', parent='requiem.armor.conditioning', parentName='PerkArmorConditioningName', order=25 },
            { key='combatTrance', id='requiem.armor.combat_trance', name='PerkArmorCombatTranceName', desc='PerkArmorCombatTranceDescription', parent='requiem.armor.combat_casting', parentName='PerkArmorCombatCastingName', order=50 },
            { key='combatMeditation', id='requiem.armor.combat_meditation', name='PerkArmorCombatMeditationName', desc='PerkArmorCombatMeditationDescription', parent='requiem.armor.combat_trance', parentName='PerkArmorCombatTranceName', order=75 },
            { key='battleMage', id='requiem.armor.battle_mage', name='PerkArmorBattleMageName', desc='PerkArmorBattleMageDescription', parent='requiem.armor.combat_meditation', parentName='PerkArmorCombatMeditationName', order=100 },
        }
        for _, def in ipairs(armorDefs) do
            local key, perkId = def.key, def.id
            local nameKey, descKey = def.name, def.desc
            local parentId, parentName = def.parent, def.parentName
            local perkOrder = def.order
            local reqs = {
                minimumBaseSkillRequirement('armor', armorCastingReq[key], 'PerkRequirementArmor'),
            }
            if parentId then
                reqs[#reqs + 1] = (R and type(R.hasPerk) == 'function')
                    and R.hasPerk(parentId)
                    or ownedPerkRequirement(parentId, parentName)
            end
            reqs[#reqs + 1] = pointRequirement(perkId)
            registerTreePerk(framework, {
                id = perkId,
                requirements = reqs,
                cost = 0,
                localizedName = function() return l10n(nameKey) end,
                localizedDescription = function()
                    local visibleReqs = {
                        l10n('PerkRequirementArmor', { value = armorCastingReq[key] }),
                    }
                    if parentId then
                        visibleReqs[#visibleReqs + 1] = l10n('PerkRequirementParent', { perk = l10n(parentName) })
                    end
                    local descParams = {}
                    if key == 'battleMage' then
                        local pcfg = armorCfg.battleMage or {}
                        descParams.globalDiscount = math.floor((1.0 - number(pcfg.globalSpellCostMultiplier, 0.85)) * 100 + 0.5)
                        descParams.requiredPieces = int(pcfg.requiredArmoredBodyPieces, 7)
                        descParams.totalPieces = int(pcfg.totalArmoredBodySlots, 8)
                    end
                    return descriptionWithVisibleRequirements(
                        l10n(descKey, descParams),
                        visibleReqs
                    )
                end,
                art = 'textures\\levelup\\knight',
                onAdd = function() setArmorCastingActive('armor', key, true, perkId) end,
                onRemove = function() setArmorCastingActive('armor', key, false, perkId) end,
            }, {
                id = armorTree.id, type = armorTree.type, group = armorTree.group,
                order = perkOrder, parent = parentId,
            })
        end

        if type(framework.registerConstellation) == 'function' then
            framework.registerConstellation({
                mod = 'Morrowind Requiem', type = skillsSection, group = armorTree.group,
                shapeSize = { 560, 560 },
                positions = {
                    ['requiem.armor.conditioning'] = { 0.50, 0.92 },
                    ['requiem.armor.relentless_onslaught'] = { 0.20, 0.72 },
                    ['requiem.armor.combat_training'] = { 0.38, 0.72 },
                    ['requiem.armor.fortitude'] = { 0.38, 0.50 },
                    ['requiem.armor.power_of_the_combatant'] = { 0.38, 0.28 },
                    ['requiem.armor.juggernaut'] = { 0.38, 0.08 },
                    ['requiem.armor.combat_casting'] = { 0.72, 0.74 },
                    ['requiem.armor.combat_trance'] = { 0.72, 0.54 },
                    ['requiem.armor.combat_meditation'] = { 0.72, 0.34 },
                    ['requiem.armor.battle_mage'] = { 0.72, 0.14 },
                },
            })
            if DEBUG then
                if requiemDebugEnabled() then print('[Requiem:PerkTreeUI] Registered constellation | Morrowind Requiem -> ' .. skillsSection .. ' -> ' .. armorTree.group .. ' | nodes=10 | common Conditioning root + physical/battlemage split') end
            end
        end
    end

    if altCfg.enabled ~= false then
        local altTree = { id = 'alteration', type = skillsSection, group = treeName('PerkTreeAlterationName') }
        local mastery = {
            { key='novice', id='requiem.alteration.novice', name='PerkAlterationNoviceName', desc='PerkAlterationNoviceDescription', parent=nil, order=10 },
            { key='apprentice', id='requiem.alteration.apprentice', name='PerkAlterationApprenticeName', desc='PerkAlterationApprenticeDescription', parent='requiem.alteration.novice', parentName='PerkAlterationNoviceName', order=20 },
            { key='adept', id='requiem.alteration.adept', name='PerkAlterationAdeptName', desc='PerkAlterationAdeptDescription', parent='requiem.alteration.apprentice', parentName='PerkAlterationApprenticeName', order=30 },
            { key='expert', id='requiem.alteration.expert', name='PerkAlterationExpertName', desc='PerkAlterationExpertDescription', parent='requiem.alteration.adept', parentName='PerkAlterationAdeptName', order=40 },
            { key='master', id='requiem.alteration.master', name='PerkAlterationMasterName', desc='PerkAlterationMasterDescription', parent='requiem.alteration.expert', parentName='PerkAlterationExpertName', order=50 },
        }
        local masteryDiscount = math.floor((1.0 - number(altCfg.masteryCostMultiplier, 0.45)) * 100 + 0.5)

        for _, def in ipairs(mastery) do
            local perkKey, perkId = def.key, def.id
            local perkName, perkDesc = def.name, def.desc
            local parentId, parentName = def.parent, def.parentName
            local perkOrder = def.order
            local requirements = {
                minimumBaseSkillRequirement('alteration', altReq[perkKey], 'PerkRequirementAlteration'),
            }
            if parentId then
                requirements[#requirements + 1] = (R and type(R.hasPerk) == 'function')
                    and R.hasPerk(parentId)
                    or ownedPerkRequirement(parentId, parentName)
            end
            requirements[#requirements + 1] = pointRequirement(perkId)
            registerTreePerk(framework, {
                id = perkId,
                requirements = requirements,
                cost = 0,
                localizedName = function() return l10n(perkName) end,
                localizedDescription = function()
                    return descriptionWithPoints(l10n(perkDesc, {
                        percent = masteryDiscount,
                        durationPercent = (altCfg.durationPercentPerSkillByRank or {})[perkKey] or 0,
                    }))
                end,
                art = 'textures\\levelup\\mage',
                onAdd = function() setAlterationActive(perkKey, true, perkId) end,
                onRemove = function() setAlterationActive(perkKey, false, perkId) end,
            }, {
                id = altTree.id, type = altTree.type, group = altTree.group,
                order = perkOrder, parent = parentId,
            })
        end

        local improvedCfg = altCfg.improvedMageArmor or {}
        registerTreePerk(framework, {
            id = 'requiem.alteration.improved_mage_armor',
            requirements = {
                minimumBaseSkillRequirement('alteration', altReq.improvedMageArmor, 'PerkRequirementAlteration'),
                (R and type(R.hasPerk) == 'function')
                    and R.hasPerk('requiem.alteration.novice')
                    or ownedPerkRequirement('requiem.alteration.novice', 'PerkAlterationNoviceName'),
                pointRequirement('requiem.alteration.improved_mage_armor'),
            },
            cost = 0,
            localizedName = function() return l10n('PerkAlterationImprovedMageArmorName') end,
            localizedDescription = function()
                return descriptionWithPoints(l10n('PerkAlterationImprovedMageArmorDescription', {
                    armoredMin = math.floor(number(improvedCfg.armoredBonusAtMinimum, 0.10) * 100 + 0.5),
                    armoredMax = math.floor(number(improvedCfg.armoredBonusAtMaximum, 0.30) * 100 + 0.5),
                    unarmoredMin = math.floor(number(improvedCfg.unarmoredBonusAtMinimum, 0.25) * 100 + 0.5),
                    unarmoredMax = math.floor(number(improvedCfg.unarmoredBonusAtMaximum, 0.75) * 100 + 0.5),
                }))
            end,
            art = 'textures\\levelup\\mage',
            onAdd = function() setAlterationActive('improvedMageArmor', true, 'requiem.alteration.improved_mage_armor') end,
            onRemove = function() setAlterationActive('improvedMageArmor', false, 'requiem.alteration.improved_mage_armor') end,
        }, {
            id = altTree.id, type = altTree.type, group = altTree.group,
            order = 25, parent = 'requiem.alteration.novice',
        })

        registerTreePerk(framework, {
            id = 'requiem.alteration.empowered_casting',
            requirements = {
                minimumBaseSkillRequirement('alteration', altReq.empoweredCasting, 'PerkRequirementAlteration'),
                ownedPerkRequirement('requiem.alteration.apprentice', 'PerkAlterationApprenticeName'),
                pointRequirement('requiem.alteration.empowered_casting'),
            },
            cost = 0,
            localizedName = function() return l10n('PerkAlterationEmpoweredCastingName') end,
            localizedDescription = function()
                local def = (((balance.magicCasting or {}).spells or {}).requiem_alt_mage_armor_1 or {}).empowered or {}
                return descriptionWithPoints(l10n('PerkAlterationEmpoweredCastingDescription', {
                    duration = def.durationMultiplier or 1, cost = def.magickaMultiplier or 1,
                }))
            end,
            art = 'textures\\levelup\\mage',
            onAdd = function() setAlterationActive('empoweredCasting', true, 'requiem.alteration.empowered_casting') end,
            onRemove = function() setAlterationActive('empoweredCasting', false, 'requiem.alteration.empowered_casting') end,
        }, {
            id = altTree.id, type = altTree.type, group = altTree.group,
            order = 24, parent = 'requiem.alteration.apprentice',
        })

        for _, def in ipairs({
            {key='stability', suffix='stability', name='Stability', order=35,
                parent='requiem.alteration.adept', parentName='PerkAlterationAdeptName'},
            {key='spellArmor', suffix='spell_armor', name='SpellArmor', order=45,
                parent='requiem.alteration.improved_mage_armor', parentName='PerkAlterationImprovedMageArmorName'},
        }) do
            local key, id, name = def.key, 'requiem.alteration.' .. def.suffix, def.name
            local pcfg = altCfg[key]
            local reqs = {minimumBaseSkillRequirement('alteration', pcfg.minimumBaseSkill, 'PerkRequirementAlteration')}
            if def.parent then reqs[#reqs+1]=ownedPerkRequirement(def.parent, def.parentName) end
            reqs[#reqs+1]=pointRequirement(id)
            registerTreePerk(framework, {
                id=id, requirements=reqs, cost=0,
                localizedName=function()return l10n('PerkAlteration'..name..'Name')end,
                localizedDescription=function()
                    return descriptionWithPoints(l10n('PerkAlteration'..name..'Description', {
                        duration=math.floor(((altCfg.stability.durationMultiplier)-1)*100+.5),
                        upkeep=math.floor((1-altCfg.stability.channelUpkeepMultiplier)*100+.5),
                        armored=math.floor(altCfg.spellArmor.armoredElementalSpecialProtection*100+.5),
                        unarmored=math.floor(altCfg.spellArmor.unarmoredElementalSpecialProtection*100+.5),
                    }))
                end,
                art='textures\\levelup\\mage',
                onAdd=function()setAlterationActive(key,true,id)end,
                onRemove=function()setAlterationActive(key,false,id)end,
            }, {id=altTree.id,type=altTree.type,group=altTree.group,order=def.order,parent=def.parent})
        end

        if type(framework.registerConstellation) == 'function' then
            framework.registerConstellation({
                mod = 'Morrowind Requiem', type = skillsSection, group = altTree.group,
                shapeSize = { 500, 560 },
                positions = {
                    ['requiem.alteration.novice'] = { 0.50, 0.92 },
                    ['requiem.alteration.apprentice'] = { 0.50, 0.72 },
                    ['requiem.alteration.improved_mage_armor'] = { 0.18, 0.65 },
                    ['requiem.alteration.spell_armor'] = { 0.18, 0.32 },
                    ['requiem.alteration.stability'] = { 0.82, 0.42 },
                    ['requiem.alteration.empowered_casting'] = { 0.82, 0.65 },
                    ['requiem.alteration.adept'] = { 0.50, 0.52 },
                    ['requiem.alteration.expert'] = { 0.50, 0.32 },
                    ['requiem.alteration.master'] = { 0.50, 0.12 },
                },
            })
            if DEBUG and requiemDebugEnabled() then
                print('[Requiem:PerkTreeUI] Registered constellation | Morrowind Requiem -> ' .. skillsSection .. ' -> ' .. altTree.group .. ' | nodes=9 | mastery + Improved Mage Armor + Empowered Alteration + Stability + Spell Armor')
            end
        end
    end

    -- Destruction base tree: graph requirements are authoritative for edges.
    do
        local destCfg = cfg.destruction or {}
        if destCfg.enabled ~= false then
            local tree = { id='destruction', type=skillsSection, group=treeName('PerkTreeDestructionName') }
            local positions = {}
            local previousId, previousName
            for index, def in ipairs({
                {key='novice', name='Novice',pos={0.5,0.94}}, {key='apprentice', name='Apprentice',pos={0.5,0.76}},
                {key='adept', name='Adept',pos={0.5,0.55}}, {key='expert', name='Expert',pos={0.5,0.33}},
                {key='master', name='Master',pos={0.5,0.11}}, {key='empoweredCasting', name='EmpoweredCasting',pos={0.74,0.48}},
            }) do
                local key = def.key
                local id = 'requiem.destruction.' .. (key == 'empoweredCasting' and 'empowered_casting' or key)
                local name = 'PerkDestruction' .. def.name .. 'Name'
                local desc = 'PerkDestruction' .. def.name .. 'Description'
                local parent, parentName = previousId, previousName
                if key == 'empoweredCasting' then
                    parent,parentName='requiem.destruction.apprentice','PerkDestructionApprenticeName'
                end
                local requirements = {
                    minimumBaseSkillRequirement('destruction', (destCfg[key] or {}).minimumBaseSkill, 'PerkRequirementDestruction'),
                }
                if parent then requirements[#requirements+1] = ownedPerkRequirement(parent, parentName) end
                requirements[#requirements+1] = pointRequirement(id)
                registerTreePerk(framework, {
                    id=id, requirements=requirements, cost=0,
                    localizedName=function() return l10n(name) end,
                    localizedDescription=function()
                        return descriptionWithPoints(l10n(desc, {
                            percent=math.floor((1-number(destCfg.masteryCostMultiplier, 0.45))*100+0.5),
                        }))
                    end,
                    art='textures\\levelup\\mage',
                    onAdd=function() setDestructionActive(key, true, id) end,
                    onRemove=function() setDestructionActive(key, false, id) end,
                }, {id=tree.id, type=tree.type, group=tree.group, order=index*10, parent=parent})
                positions[id] = def.pos
                previousId, previousName = id, name
            end
            -- Each branch perk has one graph prerequisite: Apprentice for the
            -- first tier, then the preceding perk in its own elemental branch.
            for _,branch in ipairs({
                {x=0.02, names={'Pyromancy','Cremation','FireMastery'},
                    keys={'pyromancy','cremation','fire_mastery'}},
                {x=0.26, names={'Cryomancy','DeepFreeze','FrostMastery'},
                    keys={'cryomancy','deep_freeze','frost_mastery'}},
                {x=0.98, names={'Electromancy','ElectrostaticDischarge','LightningMastery'},
                    keys={'electromancy','electrostatic_discharge','lightning_mastery'}},
            }) do
                for tier,key in ipairs(branch.keys) do
                    local id='requiem.destruction.'..key
                    local parent=tier==1 and 'requiem.destruction.apprentice'
                        or 'requiem.destruction.'..branch.keys[tier-1]
                    local requirements={minimumBaseSkillRequirement('destruction',
                        (destCfg[key] or {}).minimumBaseSkill,'PerkRequirementDestruction'),
                        ownedPerkRequirement(parent,tier==1 and 'PerkDestructionApprenticeName'
                            or 'PerkDestruction'..branch.names[tier-1]..'Name')}
                    requirements[#requirements+1]=pointRequirement(id)
                    local name='PerkDestruction'..branch.names[tier]..'Name'
                    local desc='PerkDestruction'..branch.names[tier]..'Description'
                    registerTreePerk(framework,{
                        id=id,requirements=requirements,cost=0,
                        localizedName=function() return l10n(name) end,
                        localizedDescription=function()
                            local balanceCfg=balance.destructionPerks
                            return descriptionWithPoints(l10n(desc,{
                                perSkill=balanceCfg.elementalPowerPerBaseSkillPercent,
                                extra=balanceCfg.mastery.extraPowerPercent,
                                cost=balanceCfg.mastery.costReductionPercent,
                                resistance=balanceCfg.mastery.resistanceBonusPercent,
                                freezeDuration=balanceCfg.freeze.durationSeconds,
                                freezeCooldown=balanceCfg.freeze.cooldownSeconds,
                                shockCooldown=balanceCfg.shock.cooldownSeconds,
                            }))
                        end,
                        art='textures\\levelup\\mage',
                        onAdd=function() setDestructionActive(key,true,id) end,
                        onRemove=function() setDestructionActive(key,false,id) end,
                    },{id=tree.id,type=tree.type,group=tree.group,order=60+tier*10,parent=parent})
                    positions[id]={branch.x,({0.55,0.33,0.11})[tier]}
                end
            end
            if type(framework.registerConstellation) == 'function' then
                framework.registerConstellation({mod='Morrowind Requiem', type=tree.type,
                    group=tree.group, shapeSize={960,760}, positions=positions})
            end
        end
    end
    -- End Destruction base tree.

    -- Mysticism base tree: graph requirements are authoritative for edges.
    do
        local mystCfg = cfg.mysticism or {}
        if mystCfg.enabled ~= false then
            local tree = { id='mysticism', type=skillsSection, group=treeName('PerkTreeMysticismName') }
            local positions = {}
            local previousId, previousName
            for index, def in ipairs({
                {key='novice', name='Novice',pos={0.5,0.94}}, {key='apprentice', name='Apprentice',pos={0.5,0.76}},
                {key='adept', name='Adept',pos={0.5,0.58}}, {key='expert', name='Expert',pos={0.5,0.38}},
                {key='master', name='Master',pos={0.5,0.16}}, {key='empoweredCasting', name='EmpoweredCasting',pos={0.74,0.64}},
                {key='empowered_teleportation', name='EmpoweredTeleportation',pos={0.74,0.22}},
                {key='spatial_mastery', name='SpatialMastery',pos={0.74,0.04}},
                {key='improved_wards',name='ImprovedWards',pos={0.02,0.82}},
                {key='magic_resistance_1',name='MagicResistanceI',parent='apprentice',parentName='Apprentice',pos={0.02,0.6}},
                {key='magic_resistance_2',name='MagicResistanceII',parent='magic_resistance_1',parentName='MagicResistanceI',pos={0.02,0.4}},
                {key='magic_resistance_3',name='MagicResistanceIII',parent='magic_resistance_2',parentName='MagicResistanceII',pos={0.02,0.2}},
                {key='metamagical_thesis',name='MetamagicalThesis',parent='expert',parentName='Expert',pos={0.98,0.28}},
                {key='magical_absorption',name='MagicalAbsorption',parent='metamagical_thesis',parentName='MetamagicalThesis',pos={0.98,0.08}},
            }) do
                local key = def.key
                local id = 'requiem.mysticism.' .. (key == 'empoweredCasting' and 'empowered_casting' or key)
                local name = 'PerkMysticism' .. def.name .. 'Name'
                local desc = 'PerkMysticism' .. def.name .. 'Description'
                local parent, parentName = previousId, previousName
                if def.independent then
                    parent,parentName=nil,nil
                elseif def.parent then
                    parent,parentName='requiem.mysticism.'..def.parent,'PerkMysticism'..def.parentName..'Name'
                elseif key == 'improved_wards' then
                    parent,parentName='requiem.mysticism.novice','PerkMysticismNoviceName'
                elseif key == 'empoweredCasting' then
                    parent, parentName = 'requiem.mysticism.apprentice', 'PerkMysticismApprenticeName'
                elseif key == 'empowered_teleportation' then
                    parent, parentName = 'requiem.mysticism.expert', 'PerkMysticismExpertName'
                elseif key == 'spatial_mastery' then
                    parent, parentName = 'requiem.mysticism.empowered_teleportation', 'PerkMysticismEmpoweredTeleportationName'
                end
                local requirements = {
                    minimumBaseSkillRequirement('mysticism', (mystCfg[key] or {}).minimumBaseSkill, 'PerkRequirementMysticism'),
                }
                if parent then requirements[#requirements+1] = ownedPerkRequirement(parent, parentName) end
                requirements[#requirements+1] = pointRequirement(id)
                registerTreePerk(framework, {
                    id=id, requirements=requirements, cost=0,
                    localizedName=function() return l10n(name) end,
                    localizedDescription=function()
                        if (mystCfg[key] or {}).bonusPercent then
                            return descriptionWithPoints(l10n(desc,{percent=mystCfg[key].bonusPercent}))
                        end
                        if key == 'spatial_mastery' then
                            return descriptionWithPoints(l10n(desc, {
                                baseCooldown=balance.spatialTeleport.cooldownSeconds,
                                cooldown=balance.spatialTeleport.masteryCooldownSeconds,
                                multiplier=balance.spatialTeleport.masteryDodgeDistanceMultiplier,
                            }))
                        end
                        return descriptionWithPoints(l10n(desc, {
                            percent=math.floor((1-number(mystCfg.masteryCostMultiplier, 0.45))*100+0.5),
                        }))
                    end,
                    art='textures\\levelup\\mage',
                    onAdd=function() setMysticismActive(key, true, id) end,
                    onRemove=function() setMysticismActive(key, false, id) end,
                }, {id=tree.id, type=tree.type, group=tree.group, order=index*10, parent=parent})
                positions[id] = def.pos
                previousId, previousName = id, name
            end
            local dodgeId = 'requiem.mysticism.mystic_dodge'
            registerTreePerk(framework, {
                id=dodgeId, cost=0,
                requirements={minimumBaseSkillRequirement('mysticism', mystCfg.mystic_dodge.minimumBaseSkill,
                    'PerkRequirementMysticism'), ownedPerkRequirement('requiem.mysticism.adept', 'PerkMysticismAdeptName'), pointRequirement(dodgeId)},
                localizedName=function() return l10n('MysticDodgeName') end,
                localizedDescription=function() return descriptionWithPoints(l10n('MysticDodgePerkDescription')) end,
                art='textures\\levelup\\mage',
                onAdd=function() setMysticismActive('mystic_dodge', true, dodgeId) end,
                onRemove=function() setMysticismActive('mystic_dodge', false, dodgeId) end,
            }, {id=tree.id,type=tree.type,group=tree.group,order=70,parent='requiem.mysticism.adept'})
            positions[dodgeId] = {0.26,0.40}
            if type(framework.registerConstellation) == 'function' then
                framework.registerConstellation({mod='Morrowind Requiem', type=tree.type,
                    group=tree.group, shapeSize={500,560}, positions=positions})
            end
        end
    end
    -- End Mysticism base tree.

    -- Illusion base tree: only implemented spell families and prerequisites.
    do
        local illusionCfg=cfg.illusion or {}
        if illusionCfg.enabled~=false then
            local tree={id='illusion',type=skillsSection,group=treeName('PerkTreeIllusionName')}
            local positions={}
            for index,def in ipairs({
                {key='novice',name='Novice',x=0.5,y=0.94},
                {key='apprentice',name='Apprentice',parent='novice',parentName='Novice',x=0.5,y=0.76},
                {key='adept',name='Adept',parent='apprentice',parentName='Apprentice',x=0.5,y=0.55},
                {key='expert',name='Expert',parent='adept',parentName='Adept',x=0.5,y=0.31},
                {key='visual_manipulation',name='VisualManipulation',parent='apprentice',parentName='Apprentice',x=0.26,y=0.55},
                {key='acoustic_manipulation',name='AcousticManipulation',parent='apprentice',parentName='Apprentice',x=0.02,y=0.55},
                {key='emotional_manipulation',name='EmotionalManipulation',parent='apprentice',parentName='Apprentice',x=0.98,y=0.55},
                {key='mind_manipulation',name='MindManipulation',parent='emotional_manipulation',parentName='EmotionalManipulation',x=0.98,y=0.31},
                {key='pain_and_suffering',name='PainAndSuffering',parent='mind_manipulation',parentName='MindManipulation',x=0.98,y=0.07},
            }) do
                local key=def.key
                local id='requiem.illusion.'..key
                local name='PerkIllusion'..def.name..'Name'
                local description='PerkIllusion'..def.name..'Description'
                local parent=def.parent and 'requiem.illusion.'..def.parent or nil
                local requirements={minimumBaseSkillRequirement('illusion',
                    (illusionCfg[key] or {}).minimumBaseSkill,'PerkRequirementIllusion')}
                if parent then
                    requirements[#requirements+1]=ownedPerkRequirement(parent,'PerkIllusion'..def.parentName..'Name')
                end
                requirements[#requirements+1]=pointRequirement(id)
                registerTreePerk(framework,{
                    id=id,requirements=requirements,cost=0,
                    localizedName=function()return l10n(name)end,
                    localizedDescription=function()
                        if key=='emotional_manipulation' or key=='mind_manipulation' or key=='pain_and_suffering' then
                            local family=illusionCfg[key] or {}
                            return descriptionWithPoints(l10n(description,{
                                percent=number(family.powerBonusAtSkill100,0)*100,
                                skill=number(family.scalingSkillCap,100),
                            }))
                        end
                        if key=='visual_manipulation' or key=='acoustic_manipulation' then
                            local family=illusionCfg[key] or {}
                            return descriptionWithPoints(l10n(description,{
                                percent=number(family.upkeepReductionAtSkill100,0)*100,
                                skill=number(family.scalingSkillCap,100),
                            }))
                        end
                        return descriptionWithPoints(l10n(description,{
                            percent=math.floor((1-number(illusionCfg.masteryCostMultiplier,.45))*100+.5),
                        }))
                    end,
                    art='textures\\levelup\\mage',
                    onAdd=function()setIllusionActive(key,true,id)end,
                    onRemove=function()setIllusionActive(key,false,id)end,
                },{id=tree.id,type=tree.type,group=tree.group,order=index*10,parent=parent})
                positions[id]={def.x,def.y}
            end
            if type(framework.registerConstellation)=='function' then
                framework.registerConstellation({mod='Morrowind Requiem',type=tree.type,
                    group=tree.group,shapeSize={500,440},positions=positions})
            end
        end
    end
    -- End Illusion base tree.

    -- Restoration rank mastery; prerequisites also create the visible graph.
    do
        local restCfg=cfg.restoration or {}
        if restCfg.enabled~=false then
            local tree={id='restoration',type=skillsSection,group=treeName('PerkTreeRestorationName')}
            local positions={}
            local previousId,previousName
            for index,def in ipairs({
                {key='novice',name='Novice',pos={0.5,0.94}}, {key='apprentice',name='Apprentice',pos={0.5,0.76}},
                {key='adept',name='Adept',pos={0.5,0.55}}, {key='expert',name='Expert',pos={0.5,0.33}},
                {key='master',name='Master',pos={0.5,0.11}}, {key='empoweredCasting',name='EmpoweredCasting',pos={0.74,0.55}},
            }) do
                local id='requiem.restoration.'..(def.key=='empoweredCasting' and 'empowered_casting' or def.key)
                local name='PerkRestoration'..def.name..'Name'
                local description='PerkRestoration'..def.name..'Description'
                local parent,parentName=previousId,previousName
                if def.key=='empoweredCasting' then
                    parent,parentName='requiem.restoration.apprentice','PerkRestorationApprenticeName'
                end
                local requirements={minimumBaseSkillRequirement('restoration',
                    (restCfg[def.key] or {}).minimumBaseSkill,'PerkRequirementRestoration')}
                if parent then requirements[#requirements+1]=ownedPerkRequirement(parent,parentName) end
                requirements[#requirements+1]=pointRequirement(id)
                local key=def.key
                registerTreePerk(framework,{
                    id=id,requirements=requirements,cost=0,
                    localizedName=function() return l10n(name) end,
                    localizedDescription=function() return descriptionWithPoints(l10n(description,{
                        percent=math.floor((1-number(restCfg.masteryCostMultiplier,0.45))*100+0.5),
                    })) end,
                    art='textures\\levelup\\mage',
                    onAdd=function() setRestorationActive(key,true,id) end,
                    onRemove=function() setRestorationActive(key,false,id) end,
                },{id=tree.id,type=tree.type,group=tree.group,order=index*10,parent=parent})
                positions[id]=def.pos
                previousId,previousName=id,name
            end
            for index,def in ipairs({
                {key='focusedMind',suffix='focused_mind',name='FocusedMind',
                    parent='requiem.restoration.apprentice',parentName='PerkRestorationApprenticeName',x=0.02,y=0.55},
                {key='improvedHealing',suffix='improved_healing',name='ImprovedHealing',
                    parent='requiem.restoration.apprentice',parentName='PerkRestorationApprenticeName',x=0.26,y=0.55},
                {key='respite',suffix='respite',name='Respite',
                    parent='requiem.restoration.improved_healing',parentName='PerkRestorationImprovedHealingName',x=0.26,y=0.29},
                {key='exorcism',suffix='exorcism',name='Exorcism',
                    parent='requiem.restoration.apprentice',parentName='PerkRestorationApprenticeName',x=0.98,y=0.55},
            }) do
                local id='requiem.restoration.'..def.suffix
                local requirements={}
                if restCfg[def.key].minimumBaseSkill~=nil then
                    requirements[#requirements+1]=minimumBaseSkillRequirement('restoration',
                        restCfg[def.key].minimumBaseSkill,'PerkRequirementRestoration')
                end
                requirements[#requirements+1]=ownedPerkRequirement(def.parent,def.parentName)
                requirements[#requirements+1]=pointRequirement(id)
                local key=def.key
                registerTreePerk(framework,{
                    id=id,requirements=requirements,cost=0,
                    localizedName=function()return l10n('PerkRestoration'..def.name..'Name')end,
                    localizedDescription=function()return descriptionWithPoints(l10n('PerkRestoration'..def.name..'Description'))end,
                    art='textures\\levelup\\mage',
                    onAdd=function()setRestorationActive(key,true,id)end,
                    onRemove=function()setRestorationActive(key,false,id)end,
                },{id=tree.id,type=tree.type,group=tree.group,order=60+index*10,parent=def.parent,
                    x=def.x,y=def.y})
                positions[id]={def.x,def.y}
            end
            if type(framework.registerConstellation)=='function' then
                framework.registerConstellation({mod='Morrowind Requiem',type=tree.type,
                    group=tree.group,shapeSize={500,560},positions=positions})
            end
        end
    end
    -- End Restoration base tree.

    if conjCfg.enabled ~= false then
        local conjTree = { id = 'conjuration', type = skillsSection, group = treeName('PerkTreeConjurationName') }
        local mastery = {
            { key='novice', id='requiem.conjuration.novice', name='PerkConjurationNoviceName', desc='PerkConjurationNoviceDescription', parent=nil, order=10 },
            { key='apprentice', id='requiem.conjuration.apprentice', name='PerkConjurationApprenticeName', desc='PerkConjurationApprenticeDescription', parent='requiem.conjuration.novice', parentName='PerkConjurationNoviceName', order=20 },
            { key='adept', id='requiem.conjuration.adept', name='PerkConjurationAdeptName', desc='PerkConjurationAdeptDescription', parent='requiem.conjuration.apprentice', parentName='PerkConjurationApprenticeName', order=30 },
            { key='expert', id='requiem.conjuration.expert', name='PerkConjurationExpertName', desc='PerkConjurationExpertDescription', parent='requiem.conjuration.adept', parentName='PerkConjurationAdeptName', order=40 },
            { key='master', id='requiem.conjuration.master', name='PerkConjurationMasterName', desc='PerkConjurationMasterDescription', parent='requiem.conjuration.expert', parentName='PerkConjurationExpertName', order=50 },
        }
        local masteryDiscount = math.floor((1.0 - number(conjCfg.masteryCostMultiplier, 0.45)) * 100 + 0.5)

        for _, def in ipairs(mastery) do
            -- Copy loop fields before creating callbacks. This avoids relying on
            -- Lua-version-specific generic-for closure semantics.
            local perkKey, perkId = def.key, def.id
            local perkName, perkDesc = def.name, def.desc
            local parentId, parentName = def.parent, def.parentName
            local perkOrder = def.order
            local requirements = {
                minimumBaseSkillRequirement('conjuration', conjReq[perkKey], 'PerkRequirementConjuration'),
            }
            if parentId then
                requirements[#requirements + 1] = (R and type(R.hasPerk) == 'function')
                    and R.hasPerk(parentId)
                    or ownedPerkRequirement(parentId, parentName)
            end
            requirements[#requirements + 1] = pointRequirement(perkId)

            registerTreePerk(framework, {
                id = perkId,
                requirements = requirements,
                cost = 0,
                localizedName = function() return l10n(perkName) end,
                localizedDescription = function()
                    return descriptionWithPoints(l10n(perkDesc, { percent = masteryDiscount }))
                end,
                art = 'textures\\levelup\\mage',
                onAdd = function() setConjurationActive(perkKey, true, perkId) end,
                onRemove = function() setConjurationActive(perkKey, false, perkId) end,
            }, {
                id = conjTree.id, type = conjTree.type, group = conjTree.group,
                order = perkOrder, parent = parentId,
            })
        end

        local function parentRequirement(perkId, nameKey)
            return (R and type(R.hasPerk) == 'function')
                and R.hasPerk(perkId)
                or ownedPerkRequirement(perkId, nameKey)
        end

        registerTreePerk(framework, {
            id = 'requiem.conjuration.empowered_casting',
            requirements = {
                minimumBaseSkillRequirement('conjuration', conjReq.empoweredCasting, 'PerkRequirementConjuration'),
                parentRequirement('requiem.conjuration.apprentice', 'PerkConjurationApprenticeName'),
                pointRequirement('requiem.conjuration.empowered_casting'),
            },
            cost = 0,
            localizedName = function() return l10n('PerkConjurationEmpoweredCastingName') end,
            localizedDescription = function() return descriptionWithPoints(l10n('PerkConjurationEmpoweredCastingDescription')) end,
            art = 'textures\\levelup\\mage',
            onAdd = function() setConjurationActive('empoweredCasting', true, 'requiem.conjuration.empowered_casting') end,
            onRemove = function() setConjurationActive('empoweredCasting', false, 'requiem.conjuration.empowered_casting') end,
        }, {
            id = conjTree.id, type = conjTree.type, group = conjTree.group,
            order = 24, parent = 'requiem.conjuration.apprentice',
        })

        registerTreePerk(framework, {
            id = 'requiem.conjuration.stabilized_binding',
            requirements = {
                minimumBaseSkillRequirement('conjuration', conjReq.stabilizedBinding, 'PerkRequirementConjuration'),
                parentRequirement('requiem.conjuration.apprentice', 'PerkConjurationApprenticeName'),
                pointRequirement('requiem.conjuration.stabilized_binding'),
            },
            cost = 0,
            localizedName = function() return l10n('PerkConjurationStabilizedBindingName') end,
            localizedDescription = function()
                return descriptionWithPoints(l10n('PerkConjurationStabilizedBindingDescription'))
            end,
            art = 'textures\\levelup\\mage',
            onAdd = function() setConjurationActive('stabilizedBinding', true, 'requiem.conjuration.stabilized_binding') end,
            onRemove = function() setConjurationActive('stabilizedBinding', false, 'requiem.conjuration.stabilized_binding') end,
        }, {
            id = conjTree.id, type = conjTree.type, group = conjTree.group,
            order = 25, parent = 'requiem.conjuration.apprentice',
        })

        registerTreePerk(framework, {
            id = 'requiem.conjuration.necromancy',
            requirements = {
                minimumBaseSkillRequirement('conjuration', conjReq.necromancy, 'PerkRequirementConjuration'),
                parentRequirement('requiem.conjuration.apprentice', 'PerkConjurationApprenticeName'),
                pointRequirement('requiem.conjuration.necromancy'),
            },
            cost = 0,
            localizedName = function() return l10n('PerkConjurationNecromancyName') end,
            localizedDescription = function()
                return descriptionWithPoints(l10n('PerkConjurationNecromancyDescription', {
                    percent = math.floor((number((conjCfg.necromancy or {}).undeadDurationMultiplier, 1.50) - 1.0) * 100 + 0.5),
                }))
            end,
            art = 'textures\\levelup\\mage',
            onAdd = function() setConjurationActive('necromancy', true, 'requiem.conjuration.necromancy') end,
            onRemove = function() setConjurationActive('necromancy', false, 'requiem.conjuration.necromancy') end,
        }, {
            id = conjTree.id, type = conjTree.type, group = conjTree.group,
            order = 26, parent = 'requiem.conjuration.apprentice',
        })

        registerTreePerk(framework, {
            id = 'requiem.conjuration.extended_binding',
            requirements = {
                minimumBaseSkillRequirement('conjuration', conjReq.extendedBinding, 'PerkRequirementConjuration'),
                parentRequirement('requiem.conjuration.stabilized_binding', 'PerkConjurationStabilizedBindingName'),
                pointRequirement('requiem.conjuration.extended_binding'),
            },
            cost = 0,
            localizedName = function() return l10n('PerkConjurationExtendedBindingName') end,
            localizedDescription = function()
                local pcfg = conjCfg.extendedBinding or {}
                return descriptionWithPoints(l10n('PerkConjurationExtendedBindingDescription', {
                    multiplier = number(pcfg.summonRangeMultiplier, 5.0),
                    cost = math.floor((1.0 - number(pcfg.summonCostMultiplier, 0.75)) * 100 + 0.5),
                }))
            end,
            art = 'textures\\levelup\\mage',
            onAdd = function() setConjurationActive('extendedBinding', true, 'requiem.conjuration.extended_binding') end,
            onRemove = function() setConjurationActive('extendedBinding', false, 'requiem.conjuration.extended_binding') end,
        }, {
            id = conjTree.id, type = conjTree.type, group = conjTree.group,
            order = 36, parent = 'requiem.conjuration.stabilized_binding',
        })

        registerTreePerk(framework, {
            id = 'requiem.conjuration.elemental_binding',
            requirements = {
                minimumBaseSkillRequirement('conjuration', conjReq.elementalBinding, 'PerkRequirementConjuration'),
                parentRequirement('requiem.conjuration.adept', 'PerkConjurationAdeptName'),
                pointRequirement('requiem.conjuration.elemental_binding'),
            },
            cost = 0,
            localizedName = function() return l10n('PerkConjurationElementalBindingName') end,
            localizedDescription = function() return descriptionWithPoints(l10n('PerkConjurationElementalBindingDescription')) end,
            art = 'textures\\levelup\\mage',
            onAdd = function() setConjurationActive('elementalBinding', true, 'requiem.conjuration.elemental_binding') end,
            onRemove = function() setConjurationActive('elementalBinding', false, 'requiem.conjuration.elemental_binding') end,
        }, {
            id = conjTree.id, type = conjTree.type, group = conjTree.group,
            order = 38, parent = 'requiem.conjuration.adept',
        })

        registerTreePerk(framework, {
            id = 'requiem.conjuration.oblivion_knowledge',
            requirements = {
                minimumBaseSkillRequirement('conjuration', conjReq.oblivionKnowledge, 'PerkRequirementConjuration'),
                parentRequirement('requiem.conjuration.elemental_binding', 'PerkConjurationElementalBindingName'),
                parentRequirement('requiem.conjuration.expert', 'PerkConjurationExpertName'),
                pointRequirement('requiem.conjuration.oblivion_knowledge'),
            },
            cost = 0,
            localizedName = function() return l10n('PerkConjurationOblivionKnowledgeName') end,
            localizedDescription = function() return descriptionWithPoints(l10n('PerkConjurationOblivionKnowledgeDescription')) end,
            art = 'textures\\levelup\\mage',
            onAdd = function() setConjurationActive('oblivionKnowledge', true, 'requiem.conjuration.oblivion_knowledge') end,
            onRemove = function() setConjurationActive('oblivionKnowledge', false, 'requiem.conjuration.oblivion_knowledge') end,
        }, {
            id = conjTree.id, type = conjTree.type, group = conjTree.group,
            order = 48, parent = 'requiem.conjuration.elemental_binding',
        })

        registerTreePerk(framework, {
            id = 'requiem.conjuration.mystic_binding',
            requirements = {
                minimumBaseSkillRequirement('conjuration', conjReq.mysticBinding, 'PerkRequirementConjuration'),
                parentRequirement('requiem.conjuration.novice', 'PerkConjurationNoviceName'),
                pointRequirement('requiem.conjuration.mystic_binding'),
            },
            cost = 0,
            localizedName = function() return l10n('PerkConjurationMysticBindingName') end,
            localizedDescription = function() return descriptionWithPoints(l10n('PerkConjurationMysticBindingDescription')) end,
            art = 'textures\\levelup\\mage',
            onAdd = function() setConjurationActive('mysticBinding', true, 'requiem.conjuration.mystic_binding') end,
            onRemove = function() setConjurationActive('mysticBinding', false, 'requiem.conjuration.mystic_binding') end,
        }, { id=conjTree.id, type=conjTree.type, group=conjTree.group, order=39, parent='requiem.conjuration.novice' })

        registerTreePerk(framework, {
            id = 'requiem.conjuration.mystic_maelstrom',
            requirements = {
                minimumBaseSkillRequirement('conjuration', conjReq.mysticMaelstrom, 'PerkRequirementConjuration'),
                parentRequirement('requiem.conjuration.mystic_binding', 'PerkConjurationMysticBindingName'),
                pointRequirement('requiem.conjuration.mystic_maelstrom'),
            },
            cost = 0,
            localizedName = function() return l10n('PerkConjurationMysticMaelstromName') end,
            localizedDescription = function() return descriptionWithPoints(l10n('PerkConjurationMysticMaelstromDescription')) end,
            art = 'textures\\levelup\\mage',
            onAdd = function() setConjurationActive('mysticMaelstrom', true, 'requiem.conjuration.mystic_maelstrom') end,
            onRemove = function() setConjurationActive('mysticMaelstrom', false, 'requiem.conjuration.mystic_maelstrom') end,
        }, { id=conjTree.id, type=conjTree.type, group=conjTree.group, order=44, parent='requiem.conjuration.mystic_binding' })

        registerTreePerk(framework, {
            id = 'requiem.conjuration.mystic_banishment',
            requirements = {
                minimumBaseSkillRequirement('conjuration', conjReq.mysticBanishment, 'PerkRequirementConjuration'),
                parentRequirement('requiem.conjuration.mystic_maelstrom', 'PerkConjurationMysticMaelstromName'),
                pointRequirement('requiem.conjuration.mystic_banishment'),
            },
            cost = 0,
            localizedName = function() return l10n('PerkConjurationMysticBanishmentName') end,
            localizedDescription = function() return descriptionWithPoints(l10n('PerkConjurationMysticBanishmentDescription')) end,
            art = 'textures\\levelup\\mage',
            onAdd = function() setConjurationActive('mysticBanishment', true, 'requiem.conjuration.mystic_banishment') end,
            onRemove = function() setConjurationActive('mysticBanishment', false, 'requiem.conjuration.mystic_banishment') end,
        }, {
            id = conjTree.id, type = conjTree.type, group = conjTree.group,
            order = 49, parent = 'requiem.conjuration.mystic_maelstrom',
        })

        registerTreePerk(framework, {
            id = 'requiem.conjuration.mystic_disruption',
            requirements = {
                minimumBaseSkillRequirement('conjuration', conjReq.mysticDisruption, 'PerkRequirementConjuration'),
                parentRequirement('requiem.conjuration.mystic_banishment', 'PerkConjurationMysticBanishmentName'),
                pointRequirement('requiem.conjuration.mystic_disruption'),
            },
            cost = 0,
            localizedName = function() return l10n('PerkConjurationMysticDisruptionName') end,
            localizedDescription = function() return descriptionWithPoints(l10n('PerkConjurationMysticDisruptionDescription')) end,
            art = 'textures\\levelup\\mage',
            onAdd = function() setConjurationActive('mysticDisruption', true, 'requiem.conjuration.mystic_disruption') end,
            onRemove = function() setConjurationActive('mysticDisruption', false, 'requiem.conjuration.mystic_disruption') end,
        }, { id=conjTree.id, type=conjTree.type, group=conjTree.group, order=59, parent='requiem.conjuration.mystic_banishment' })

        registerTreePerk(framework, {
            id = 'requiem.conjuration.oblivion_dominion',
            requirements = {
                minimumBaseSkillRequirement('conjuration', conjReq.oblivionDominion, 'PerkRequirementConjuration'),
                parentRequirement('requiem.conjuration.oblivion_knowledge', 'PerkConjurationOblivionKnowledgeName'),
                parentRequirement('requiem.conjuration.master', 'PerkConjurationMasterName'),
                pointRequirement('requiem.conjuration.oblivion_dominion'),
            },
            cost = 0,
            localizedName = function() return l10n('PerkConjurationOblivionDominionName') end,
            localizedDescription = function() return descriptionWithPoints(l10n('PerkConjurationOblivionDominionDescription')) end,
            art = 'textures\\levelup\\mage',
            onAdd = function() setConjurationActive('oblivionDominion', true, 'requiem.conjuration.oblivion_dominion') end,
            onRemove = function() setConjurationActive('oblivionDominion', false, 'requiem.conjuration.oblivion_dominion') end,
        }, {
            id = conjTree.id, type = conjTree.type, group = conjTree.group,
            order = 58, parent = 'requiem.conjuration.oblivion_knowledge',
        })

        registerTreePerk(framework, {
            id = 'requiem.conjuration.ritualism',
            requirements = {
                minimumBaseSkillRequirement('conjuration', conjReq.ritualism, 'PerkRequirementConjuration'),
                parentRequirement('requiem.conjuration.necromancy', 'PerkConjurationNecromancyName'),
                pointRequirement('requiem.conjuration.ritualism'),
            },
            cost = 0,
            localizedName = function() return l10n('PerkConjurationRitualismName') end,
            localizedDescription = function()
                return descriptionWithPoints(l10n('PerkConjurationRitualismDescription', {
                    percent = math.floor((number((conjCfg.ritualism or {}).undeadDurationMultiplier, 1.50) - 1.0) * 100 + 0.5),
                }))
            end,
            art = 'textures\\levelup\\mage',
            onAdd = function() setConjurationActive('ritualism', true, 'requiem.conjuration.ritualism') end,
            onRemove = function() setConjurationActive('ritualism', false, 'requiem.conjuration.ritualism') end,
        }, {
            id = conjTree.id, type = conjTree.type, group = conjTree.group,
            order = 37, parent = 'requiem.conjuration.necromancy',
        })

        registerTreePerk(framework, {
            id = 'requiem.conjuration.dark_infusion',
            requirements = {
                minimumBaseSkillRequirement('conjuration', conjReq.darkInfusion, 'PerkRequirementConjuration'),
                parentRequirement('requiem.conjuration.ritualism', 'PerkConjurationRitualismName'),
                pointRequirement('requiem.conjuration.dark_infusion'),
            },
            cost = 0,
            localizedName = function() return l10n('PerkConjurationDarkInfusionName') end,
            localizedDescription = function()
                local pcfg = conjCfg.darkInfusion or {}
                return descriptionWithPoints(l10n('PerkConjurationDarkInfusionDescription', {
                    damage = math.floor((number(pcfg.damageMultiplier, 1.20) - 1.0) * 100 + 0.5),
                    health = math.floor((number(pcfg.healthMultiplier, 1.30) - 1.0) * 100 + 0.5),
                }))
            end,
            art = 'textures\\levelup\\mage',
            onAdd = function() setConjurationActive('darkInfusion', true, 'requiem.conjuration.dark_infusion') end,
            onRemove = function() setConjurationActive('darkInfusion', false, 'requiem.conjuration.dark_infusion') end,
        }, {
            id = conjTree.id, type = conjTree.type, group = conjTree.group,
            order = 47, parent = 'requiem.conjuration.ritualism',
        })

        registerTreePerk(framework, {
            id = 'requiem.conjuration.cognitive_flexibility_1',
            requirements = {
                minimumBaseSkillRequirement('conjuration', conjReq.cognitiveFlexibility1, 'PerkRequirementConjuration'),
                parentRequirement('requiem.conjuration.adept', 'PerkConjurationAdeptName'),
                pointRequirement('requiem.conjuration.cognitive_flexibility_1'),
            },
            cost = 0,
            localizedName = function() return l10n('PerkConjurationCognitiveFlexibility1Name') end,
            localizedDescription = function()
                return descriptionWithPoints(l10n('PerkConjurationCognitiveFlexibility1Description', {
                    limit = int((conjCfg.cognitiveFlexibility1 or {}).summonLimit, 2),
                }))
            end,
            art = 'textures\\levelup\\mage',
            onAdd = function() setConjurationActive('cognitiveFlexibility1', true, 'requiem.conjuration.cognitive_flexibility_1') end,
            onRemove = function() setConjurationActive('cognitiveFlexibility1', false, 'requiem.conjuration.cognitive_flexibility_1') end,
        }, {
            id = conjTree.id, type = conjTree.type, group = conjTree.group,
            order = 35, parent = 'requiem.conjuration.adept',
        })

        registerTreePerk(framework, {
            id = 'requiem.conjuration.cognitive_flexibility_2',
            requirements = {
                minimumBaseSkillRequirement('conjuration', conjReq.cognitiveFlexibility2, 'PerkRequirementConjuration'),
                parentRequirement('requiem.conjuration.master', 'PerkConjurationMasterName'),
                parentRequirement('requiem.conjuration.cognitive_flexibility_1', 'PerkConjurationCognitiveFlexibility1Name'),
                pointRequirement('requiem.conjuration.cognitive_flexibility_2'),
            },
            cost = 0,
            localizedName = function() return l10n('PerkConjurationCognitiveFlexibility2Name') end,
            localizedDescription = function()
                return descriptionWithPoints(l10n('PerkConjurationCognitiveFlexibility2Description', {
                    limit = int((conjCfg.cognitiveFlexibility2 or {}).summonLimit, 3),
                }))
            end,
            art = 'textures\\levelup\\mage',
            onAdd = function() setConjurationActive('cognitiveFlexibility2', true, 'requiem.conjuration.cognitive_flexibility_2') end,
            onRemove = function() setConjurationActive('cognitiveFlexibility2', false, 'requiem.conjuration.cognitive_flexibility_2') end,
        }, {
            id = conjTree.id, type = conjTree.type, group = conjTree.group,
            order = 55, parent = 'requiem.conjuration.cognitive_flexibility_1',
        })

        if type(framework.registerConstellation) == 'function' then
            framework.registerConstellation({
                mod = 'Morrowind Requiem', type = skillsSection, group = conjTree.group,
                shapeSize = { 700, 560 },
                -- Strictly rising branches: mystic weapons far left, casting/limit
                -- left, mastery centre, binding/Oblivion right, Necromancy far right.
                positions = {
                    ['requiem.conjuration.novice'] = {0.48,0.94},
                    ['requiem.conjuration.apprentice'] = {0.48,0.8},
                    ['requiem.conjuration.empowered_casting'] = {0.24,0.66},
                    ['requiem.conjuration.cognitive_flexibility_1'] = {0.24,0.5},
                    ['requiem.conjuration.cognitive_flexibility_2'] = {0.24,0.06},
                    ['requiem.conjuration.stabilized_binding'] = {0.72,0.7},
                    ['requiem.conjuration.extended_binding'] = {0.72,0.6},
                    ['requiem.conjuration.elemental_binding'] = {0.72,0.5},
                    ['requiem.conjuration.oblivion_knowledge'] = {0.72,0.3},
                    ['requiem.conjuration.oblivion_dominion'] = {0.72,0.06},
                    ['requiem.conjuration.necromancy'] = {0.96,0.7},
                    ['requiem.conjuration.ritualism'] = {0.96,0.46},
                    ['requiem.conjuration.dark_infusion'] = {0.96,0.22},
                    ['requiem.conjuration.adept'] = {0.48,0.66},
                    ['requiem.conjuration.expert'] = {0.48,0.5},
                    ['requiem.conjuration.mystic_binding'] = {0.01,0.72},
                    ['requiem.conjuration.mystic_maelstrom'] = {0.01,0.52},
                    ['requiem.conjuration.mystic_banishment'] = {0.01,0.32},
                    ['requiem.conjuration.mystic_disruption'] = {0.01,0.12},
                    ['requiem.conjuration.master'] = {0.48,0.3},
                },
            })
            if DEBUG then
                if requiemDebugEnabled() then print('[Requiem:PerkTreeUI] Registered constellation | Morrowind Requiem -> ' .. skillsSection .. ' -> ' .. conjTree.group .. ' | nodes=16 | mastery + empowerment/limit + daedric variants + binding + necromancy') end
            end
        end
    end

    local smithCfg = cfg.smithing or {}
    if smithCfg.enabled ~= false then
        local function registerSmithing(group)
            local groupCfg = smithCfg[group.configKey] or {}
            local skillReq = int(groupCfg.minimumBaseSkill, group.key == 'basic_smithing' and 5 or 15)
            local requirements = {
                minimumBaseSkillRequirement('armorer', skillReq, 'PerkRequirementArmorer'),
            }
            -- The visual tree is also the gameplay prerequisite tree.
            -- This prevents a player from skipping straight from Fundamentals
            -- to a late-material perk merely because its book and Armorer
            -- threshold are satisfied.
            local uiMeta = group.ui or {}
            if uiMeta.parent then
                local parentGroup = smithingCommon.byPerkId[uiMeta.parent]
                if R and type(R.hasPerk) == 'function' then
                    -- Built-in hasPerk carries machine-readable graph metadata,
                    -- so the same gameplay prerequisite also draws the
                    -- dependency edge in Constellation mode.
                    requirements[#requirements + 1] = R.hasPerk(uiMeta.parent)
                else
                    requirements[#requirements + 1] = ownedPerkRequirement(
                        uiMeta.parent,
                        parentGroup and parentGroup.nameKey or 'PerkSmithingBasicName'
                    )
                end
            end
            requirements[#requirements + 1] = pointRequirement(group.perkId)

            registerTreePerk(framework, {
                id = group.perkId,
                requirements = requirements,
                cost = 0,
                localizedName = function() return l10n(group.nameKey) end,
                localizedDescription = function()
                    return descriptionWithPoints(l10n(group.descriptionKey, { skill = skillReq }))
                end,
                art = groupCfg.art or 'textures\\levelup\\warrior',
                onAdd = function()
                    setSmithingActive(group.key, true, group.perkId)
                end,
                onRemove = function()
                    setSmithingActive(group.key, false, group.perkId)
                end,
            }, {
                id = 'smithing',
                type = skillsSection,
                group = treeName('PerkTreeSmithingName'),
                order = uiMeta.order or 0,
                parent = uiMeta.parent,
                -- IMPORTANT: do not set graph.x/y here. In Expanded 0.13.7.1
                -- per-perk graph coordinates take precedence over authored
                -- registerConstellation.positions. v0.51c accidentally set
                -- every Smithing node to 0.5/0.5, stacking the whole tree at
                -- one point. The registered constellation below owns layout.
            })
        end

        for _, group in ipairs(smithingCommon.groups) do registerSmithing(group) end

        -- v0.52 capstone for explicitly configured artifact items. It does not
        -- replace a material perk: artifact rules require Legendary Smith plus
        -- their own material perk (Daedric, Dwemer, etc.).
        local legendaryCfg = smithCfg.legendary or {}
        local legendaryReq = int(legendaryCfg.minimumBaseSkill, 100)
        local legendaryRequirements = {
            minimumBaseSkillRequirement('armorer', legendaryReq, 'PerkRequirementArmorer'),
        }
        if R and type(R.hasPerk) == 'function' then
            legendaryRequirements[#legendaryRequirements + 1] = R.hasPerk('requiem.smithing.basic')
        else
            legendaryRequirements[#legendaryRequirements + 1] = ownedPerkRequirement(
                'requiem.smithing.basic', 'PerkSmithingBasicName'
            )
        end
        legendaryRequirements[#legendaryRequirements + 1] = pointRequirement('requiem.smithing.legendary')

        registerTreePerk(framework, {
            id = 'requiem.smithing.legendary',
            requirements = legendaryRequirements,
            cost = 0,
            localizedName = function() return l10n('PerkSmithingLegendaryName') end,
            localizedDescription = function()
                return descriptionWithPoints(l10n('PerkSmithingLegendaryDescription', { skill = legendaryReq }))
            end,
            art = legendaryCfg.art or 'textures\\levelup\\warrior',
            onAdd = function() setActive('legendarySmith', true, 'requiem.smithing.legendary') end,
            onRemove = function() setActive('legendarySmith', false, 'requiem.smithing.legendary') end,
        }, {
            id = 'smithing', type = skillsSection, group = treeName('PerkTreeSmithingName'), order = 100,
        })

        if type(framework.registerConstellation) == 'function' then
            local smithingGroup = treeName('PerkTreeSmithingName')
            framework.registerConstellation({
                mod = 'Morrowind Requiem',
                type = skillsSection,
                group = smithingGroup,
                shapeSize = { 500, 660 },
                -- v0.96z81cq: one foundation + two clean progression branches.
                positions = {
                    ['requiem.smithing.basic']      = { 0.50, 0.94 },

                    -- Light armor: insect shells -> complex shells -> glass.
                    ['requiem.smithing.chitin']     = { 0.24, 0.72 },
                    ['requiem.smithing.dreugh']     = { 0.21, 0.46 },
                    ['requiem.smithing.glass']      = { 0.18, 0.18 },

                    -- Medium/heavy: bone -> complex metals -> ebony -> daedric.
                    ['requiem.smithing.bonemold']   = { 0.70, 0.76 },
                    ['requiem.smithing.dwemer']     = { 0.74, 0.56 },
                    ['requiem.smithing.ebony']      = { 0.79, 0.34 },
                    ['requiem.smithing.daedric']    = { 0.84, 0.12 },

                    ['requiem.smithing.legendary']  = {0.95,0.7},
                },
            })
            if DEBUG then
                if requiemDebugEnabled() then print('[Requiem:PerkTreeUI] Registered constellation | Morrowind Requiem -> ' .. skillsSection .. ' -> ' .. smithingGroup .. ' | nodes=9 | branches=light + medium/heavy + legendary | books=recipe-knowledge-only') end
            end
        end
    end

    registered = true
    if DEBUG then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:Perks] Registered 17 melee progression perks + 24 weapon focus rank-I/II/III perks + 7 Block perks + 5 Armor physical perks + 8 Evasion perks + 4 Armor casting perks + 8 Conjuration perks + 9 Smithing perks + 8 Sneak perks + 3 Security perks + 3 Pickpocket perks + 11 Marksman perks + 4 active Speechcraft perks + 12 Alchemy perks (shared root + Potion/Mutation/Poison branches) + 4 Enchanting perks | Requiem registry + currency | starter=%d | 1H Mastery %d -> Penetrating %d | 2H Mastery %d -> Barbaric %d | Block Improved %d / Parry %d / Experienced %d / Elemental %d / Defensive %d / Charge %d',
            int(cfg.startingPerkPoints, 5),
            oneMasterReq, onePenReq, twoMasterReq, twoBarbaricReq,
            blockImprovedReq, blockParryReq, blockExperiencedReq, blockElementalReq, blockDefensiveReq, blockChargeReq
        )) end
    end
end

-- Register the existing canonical definitions in this player-owned registry.
registerPerks()
installSmithingRecipeGate()

local evasionBodyQualified

local function attackStaminaMultiplier(skillId, mode)
    local mult = 1.0
    if mode == 'POWER' and skillId == 'onehanded' and active.oneHandedPenetratingStrikes then
        mult = mult * math.max(0.0, number(
            (cfg.oneHandedPenetratingStrikes or {}).powerAttackFatigueMultiplier,
            0.50
        ))
    end
    if mode == 'POWER' and skillId == 'twohanded' and active.twoHandedBarbaricMight then
        mult = mult * math.max(0.0, number(
            (cfg.twoHandedBarbaricMight or {}).powerAttackFatigueMultiplier,
            0.50
        ))
    end
    if mode == 'POWER' and active.evasion.dexterity and evasionBodyQualified() then
        mult = mult * math.max(0.0, number(
            (((cfg.evasion or {}).dexterity or {}).powerAttackFatigueMultiplier),
            0.76
        ))
    end
    return mult
end

local function normalAttackSkillFatigueMultiplier(skillId, explicitSkill)
    skillId = tostring(skillId or '')
    local masteryCfg = nil
    local unlocked = false
    if skillId == 'onehanded' then
        masteryCfg = cfg.oneHandedMastery or {}
        unlocked = active.oneHandedMastery or active.oneHandedMastery2
    elseif skillId == 'twohanded' then
        masteryCfg = cfg.twoHandedMastery or {}
        unlocked = active.twoHandedMastery or active.twoHandedMastery2
    else
        return 1.0
    end
    if not unlocked then return 1.0 end

    local skill = tonumber(explicitSkill)
    if skill == nil then skill = getBaseSkill(skillId) end
    skill = math.max(0.0, math.min(100.0, number(skill, 0.0)))
    local perPoint = math.max(0.0, number(masteryCfg.normalAttackFatigueReductionPerSkillPoint, 0.0075))
    local maximum = math.max(0.0, math.min(1.0, number(masteryCfg.maximumNormalAttackFatigueReduction, 0.75)))
    local reduction = math.min(maximum, skill * perPoint)
    return math.max(0.0, 1.0 - reduction)
end

local function weaponWeightFatigueMultiplier(skillId)
    local mult = 1.0
    if skillId == 'onehanded' then
        if active.oneHandedMastery2 then
            mult = math.max(0.0, number((cfg.oneHandedMastery2 or {}).weaponWeightFatigueMultiplier, 0.50))
        elseif active.oneHandedMastery then
            mult = math.max(0.0, number((cfg.oneHandedMastery or {}).weaponWeightFatigueMultiplier, 0.50))
        end
        if active.oneHandedPowerfulCharge then
            mult = mult * math.max(0.0, number((cfg.oneHandedPowerfulCharge or {}).weaponWeightPenaltyMultiplier, 0.75))
        end
        return mult
    end
    if skillId == 'twohanded' then
        if active.twoHandedMastery2 then
            mult = math.max(0.0, number((cfg.twoHandedMastery2 or {}).weaponWeightFatigueMultiplier, 0.50))
        elseif active.twoHandedMastery then
            mult = math.max(0.0, number((cfg.twoHandedMastery or {}).weaponWeightFatigueMultiplier, 0.50))
        end
        if active.twoHandedDevastatingCharge then
            mult = mult * math.max(0.0, number((cfg.twoHandedDevastatingCharge or {}).weaponWeightPenaltyMultiplier, 0.75))
        end
        return mult
    end
    return mult
end

local function guardFatigueMultiplier()
    if not active.block.experiencedBlocking then return 1.0 end
    return math.max(0.0, number((((cfg.block or {}).experiencedBlocking or {}).guardFatigueMultiplier), 0.75))
end

-- Explicit-effect API. Raw skill values do not grant these gameplay bonuses by
-- themselves; individual perks can explicitly unlock a skill-scaled application
-- (for example mastery attack efficiency or Improved Blocking).
local function armorWeightMultiplier(skillId)
    skillId = tostring(skillId)
    if skillId == 'evasion' then
        local reduction = 0.0
        local evasionCfg = cfg.evasion or {}
        if active.evasion.agility then
            reduction = reduction + math.max(0.0, number((evasionCfg.agility or {}).armorWeightReduction, 0.50))
        end
        if active.evasion.windWalker then
            reduction = reduction + math.max(0.0, number((evasionCfg.windWalker or {}).armorWeightReduction, 0.25))
        end
        return math.max(0.0, 1.0 - reduction)
    end
    if skillId ~= 'armor' then return 1.0 end
    local reduction = 0.0
    local armorCfg = cfg.armor or {}
    if active.armor.conditioning then
        reduction = reduction + math.max(0.0, number((armorCfg.conditioning or {}).armorWeightReduction, 0.05))
    end
    if active.armor.relentlessOnslaught then
        reduction = reduction + math.max(0.0, number((armorCfg.relentlessOnslaught or {}).armorWeightReduction, 0.15))
    end
    if active.armor.combatTraining then
        reduction = reduction + math.max(0.0, number((armorCfg.combatTraining or {}).armorWeightReduction, 0.15))
    end
    if active.armor.fortitude then
        reduction = reduction + math.max(0.0, number((armorCfg.fortitude or {}).armorWeightReduction, 0.20))
    end
    if active.armor.powerOfTheCombatant then
        reduction = reduction + math.max(0.0, number((armorCfg.powerOfTheCombatant or {}).armorWeightReduction, 0.10))
    end
    if active.armor.juggernaut then
        reduction = reduction + math.max(0.0, number((armorCfg.juggernaut or {}).armorWeightReduction, 0.10))
    end
    return math.max(0.0, 1.0 - reduction)
end
local function armorPassiveBonuses()
    local armorCfg = cfg.armor or {}
    local out = { maxFatigue = 0.0, carryWeight = 0.0 }
    if active.armor.fortitude then
        local fcfg = armorCfg.fortitude or {}
        out.maxFatigue = out.maxFatigue + math.max(0.0, number(fcfg.maxFatigueBonus, 40.0))
        out.carryWeight = out.carryWeight + math.max(0.0, number(fcfg.carryWeightBonus, 20.0))
    end
    return out
end

local ARMORED_BODY_SLOTS = {
    Actor.EQUIPMENT_SLOT.Helmet,
    Actor.EQUIPMENT_SLOT.Cuirass,
    Actor.EQUIPMENT_SLOT.Greaves,
    Actor.EQUIPMENT_SLOT.Boots,
    Actor.EQUIPMENT_SLOT.LeftPauldron,
    Actor.EQUIPMENT_SLOT.RightPauldron,
    Actor.EQUIPMENT_SLOT.LeftGauntlet,
    Actor.EQUIPMENT_SLOT.RightGauntlet,
}
local ARMORED_BODY_SLOT_SET = {}
for _, slot in ipairs(ARMORED_BODY_SLOTS) do ARMORED_BODY_SLOT_SET[slot] = true end

local function armoredBodyPieceCount()
    local ok, equipment = pcall(Actor.getEquipment, self)
    if not ok or type(equipment) ~= 'table' then return 0 end
    local pieces = 0
    for slot, item in pairs(equipment) do
        if ARMORED_BODY_SLOT_SET[slot] and item and Armor.objectIsInstance(item) then
            local skillId = tostring(armorWeightModel.getArmorSkillId(item) or '')
            if skillId == 'mediumarmor' or skillId == 'heavyarmor' then
                pieces = pieces + 1
            end
        end
    end
    return pieces
end

local function evasionRestrictedBodyPieceCount()
    return armoredBodyPieceCount()
end

evasionBodyQualified = function()
    return evasionRestrictedBodyPieceCount() == 0
end

local function evasionFallDamageMultiplier()
    if not active.evasion.agility or not evasionBodyQualified() then return 1.0 end
    return math.max(0.0, number((((cfg.evasion or {}).agility or {}).fallDamageMultiplier), 0.75))
end

local function sneakHeavyArmorWorn()
    local ok, equipment = pcall(Actor.getEquipment, self)
    if not ok or type(equipment) ~= 'table' then return false end
    local includeShield = ((balance.stealthPrototype or {}).sneakHeavyArmorIncludesShield == true)
    for _, item in pairs(equipment) do
        if item and Armor.objectIsInstance(item) then
            local rec = Armor.record(item)
            local isShield = rec and rec.type == Armor.TYPE.Shield
            if (includeShield or not isShield) and tostring(armorWeightModel.getArmorSkillId(item) or '') == 'heavyarmor' then
                return true
            end
        end
    end
    return false
end

local function sneakAcrobaticsKnockdownForceMultiplier()
    if not active.sneak.acrobatics or sneakHeavyArmorWorn() then return 1.0 end
    return math.max(0.0, number((((cfg.sneak or {}).acrobatics or {}).specialKnockdownForceMultiplier), 0.50))
end

local function sneakFallDamageMultiplier()
    if not active.sneak.shadowrunner or sneakHeavyArmorWorn() then return 1.0 end
    return math.max(0.0, number((((cfg.sneak or {}).shadowrunner or {}).fallDamageMultiplier), 0.75))
end

local function combinedFallDamageMultiplier()
    return evasionFallDamageMultiplier() * sneakFallDamageMultiplier()
end

local function evasionPowerAttackDamageMultiplier()
    if not active.evasion.finesse or not evasionBodyQualified() then return 1.0 end
    return math.max(0.0, number((((cfg.evasion or {}).finesse or {}).powerAttackDamageMultiplier), 1.12))
end

local function evasionRunningMeleeDamageMultiplier()
    if not active.evasion.vexingFlanker or not evasionBodyQualified() then return 1.0 end
    return math.max(0.0, number((((cfg.evasion or {}).vexingFlanker or {}).runningMeleeDamageMultiplier), 1.16))
end

local function evasionMovementSpeedBonusPercent()
    if not active.evasion.windWalker or not evasionBodyQualified() then return 0.0 end
    return math.max(0.0, number((((cfg.evasion or {}).windWalker or {}).movementSpeedBonusPercent), 10.0))
end

local function juggernautSetStatus()
    local jcfg = ((cfg.armor or {}).juggernaut or {})
    local required = math.max(0, int(jcfg.requiredArmoredBodyPieces, 7))
    local total = math.max(required, int(jcfg.totalArmoredBodySlots, 8))
    local pieces = armoredBodyPieceCount()
    local owned = active.armor.juggernaut == true
    return pieces, required, total, owned and pieces >= required, owned
end

local function armorRatingMultiplier(skillId)
    if tostring(skillId) ~= 'armor' then return 1.0 end
    local _, _, _, qualified = juggernautSetStatus()
    if not qualified then return 1.0 end
    return math.max(0.0, number((((cfg.armor or {}).juggernaut or {}).armorRatingMultiplier), 1.10))
end

local function incomingStaggerForceMultiplier()
    local _, _, _, qualified = juggernautSetStatus()
    if not qualified then return 1.0 end
    return math.max(0.0, number((((cfg.armor or {}).juggernaut or {}).incomingStaggerForceMultiplier), 0.10))
end
local function athleticsFatigueMultiplier() return 1.0 end
local function guardAbsorptionMultiplier(toolKind)
    toolKind = tostring(toolKind or '')
    local bcfg = cfg.block or {}
    local mult = 1.0
    if (toolKind == 'shield' or toolKind == 'weapon') and active.block.improvedBlocking then
        local improved = bcfg.improvedBlocking or {}
        mult = mult * math.max(0.0, number(improved.absorptionMultiplier, 1.25))
        local skill = math.max(0.0, math.min(100.0, getBaseSkill('block')))
        local perPoint = math.max(0.0, number(improved.skillAbsorptionBonusPerPoint, 0.003))
        local maximum = math.max(0.0, number(improved.maximumSkillAbsorptionBonus, 0.30))
        mult = mult * (1.0 + math.min(maximum, skill * perPoint))
    end
    if toolKind == 'shield' and active.block.strongGrip then
        mult = mult * math.max(0.0, number((bcfg.strongGrip or {}).shieldAbsorptionMultiplier, 1.40))
    end
    if (toolKind == 'shield' or toolKind == 'weapon') and active.block.experiencedBlocking then
        mult = mult * math.max(0.0, number((bcfg.experiencedBlocking or {}).absorptionMultiplier, 1.50))
    end
    return mult
end
local function guardPerfectWindowMultiplier(_toolKind) return 1.0 end
local function guardPerfectAbsorption()
    if active.block.masterfulParry then return math.max(0.0, number((((cfg.block or {}).masterfulParry or {}).absorption),1.0)) end
    return math.max(0.0, number(((balance.combat or {}).guard or {}).perfectBaseAbsorption,0.75))
end
local function guardPerfectFatigueCostMultiplier()
    if active.block.masterfulParry then return math.max(0.0, number((((cfg.block or {}).masterfulParry or {}).fatigueCostMultiplier),0.55)) end
    return math.max(0.0, number(((balance.combat or {}).guard or {}).perfectBaseFatigueCostMultiplier,0.75))
end
local function guardPerfectAttackerFatiguePerIncomingRaw()
    if active.block.masterfulParry then return math.max(0.0, number((((cfg.block or {}).masterfulParry or {}).attackerFatiguePerIncomingRaw),0.25)) end
    return math.max(0.0, number(((balance.combat or {}).guard or {}).perfectBaseAttackerFatiguePerIncomingRaw,0.15))
end
local function guardContactFatigueRefundFraction()
    if not active.block.experiencedBlocking then return 0.0 end
    return math.max(0.0, number((((cfg.block or {}).experiencedBlocking or {}).fatigueRefundFraction),0.25))
end
local function shieldWeightMultiplier()
    if not active.block.strongGrip then return 1.0 end
    return math.max(0.0, number((((cfg.block or {}).strongGrip or {}).shieldEffectiveWeightMultiplier),0.25))
end
local function canRunWhileGuarding() return active.block.defensiveStance == true end
local function canSprintWhileGuarding() return active.block.unstoppableCharge == true end
local function hasElementalProtection() return active.block.elementalProtection == true end
local function elementalProtectionDamageTakenMultiplier()
    if not active.block.elementalProtection then return 1.0 end
    local less = math.max(0.0, math.min(1.0, number((((cfg.block or {}).elementalProtection or {}).lessElementalDamage),0.50)))
    return 1.0 - less
end
local function unarmoredEvasionChances() return 0.0, 0.0 end

local function activeWeaponFocusConfig(weaponSubtype)
    weaponSubtype = tostring(weaponSubtype or '')
    local tier3Cfg = cfg.weaponFocusTier3 or {}
    for _, def in ipairs(FOCUS_TIER3_DEFS) do
        if def.subtype == weaponSubtype and active.weaponFocusTier3[def.key] == true then
            return ((tier3Cfg[def.cfgGroup] or {})[def.key] or {}), def, 3
        end
    end
    local tier2Cfg = cfg.weaponFocusTier2 or {}
    for _, def in ipairs(FOCUS_TIER2_DEFS) do
        if def.subtype == weaponSubtype and active.weaponFocusTier2[def.key] == true then
            return ((tier2Cfg[def.cfgGroup] or {})[def.key] or {}), def, 2
        end
    end
    local tier1Cfg = cfg.weaponFocusTier1 or {}
    for _, def in ipairs(FOCUS_TIER1_DEFS) do
        if def.subtype == weaponSubtype and active.weaponFocusTier1[def.key] == true then
            return ((tier1Cfg[def.cfgGroup] or {})[def.key] or {}), def, 1
        end
    end
    return nil, nil, 0
end

local function marksmanStatus()
    local mcfg = cfg.marksman or {}
    local skill = getBaseSkill('marksman')
    local root = active.marksman.rangedCombatTraining == true
    local precise = active.marksman.preciseAim == true
    local trainingCfg = mcfg.rangedCombatTraining or {}
    local preciseCfg = mcfg.preciseAim or {}

    local damageMult = 1.0
    if root then
        damageMult = damageMult * math.max(0.0, number(trainingCfg.damageMultiplier, 1.20))
        if precise then
            damageMult = damageMult * math.max(0.0, number(preciseCfg.damageMultiplier, 1.20))
        end
    end

    local fatigueReduction = 0.0
    if root then
        local perPoint = math.max(0.0, number(trainingCfg.fatigueReductionPerSkillPoint, 0.0040))
        local maximum = math.max(0.0, number(trainingCfg.maximumFatigueReduction, 0.40))
        fatigueReduction = math.min(maximum, math.max(0.0, skill) * perPoint)
    end
    local rangedFatigueMult = math.max(0.0, 1.0 - fatigueReduction)

    local apMult = 0.0
    if root then
        if active.marksman.penetratingShot then
            apMult = math.max(0.0, number((mcfg.penetratingShot or {}).ammoArmorPenetrationMultiplier, 2.00))
        elseif active.marksman.piercingShot then
            apMult = math.max(0.0, number((mcfg.piercingShot or {}).ammoArmorPenetrationMultiplier, 1.50))
        else
            apMult = math.max(0.0, number((mcfg.rangedCombatTraining or {}).ammoArmorPenetrationMultiplier, 1.00))
        end
    end
    return {
        skill = skill,
        damageMultiplier = damageMult,
        rangedFatigueMultiplier = rangedFatigueMult,
        rangedFatigueReduction = fatigueReduction,
        ammoArmorPenetrationMultiplier = apMult,
        rangedCombatTraining = root,
        ranger = active.marksman.ranger == true,
        eagleEye = active.marksman.eagleEye == true,
        marksmanFocus = active.marksman.marksmanFocus == true,
        preciseAim = precise,
        piercingShot = active.marksman.piercingShot == true,
        penetratingShot = active.marksman.penetratingShot == true,
        quickShot = active.marksman.quickShot == true,
        rapidReload = active.marksman.rapidReload == true,
        powerShot = active.marksman.powerShot == true,
        stunningPrecision = active.marksman.stunningPrecision == true,
        staggeringThrow = active.marksman.staggeringThrow == true,
    }
end

local function attackDamageMultiplier(skillId, weaponSubtype)
    local value = 1.0
    if skillId == 'onehanded' then
        if active.oneHandedMastery2 then
            value = value * math.max(0.0, number((cfg.oneHandedMastery2 or {}).damageMultiplier, 1.40))
        elseif active.oneHandedMastery then
            value = value * math.max(0.0, number((cfg.oneHandedMastery or {}).damageMultiplier, 1.20))
        end
    elseif skillId == 'marksman' then
        value = value * marksmanStatus().damageMultiplier
    elseif skillId == 'twohanded' then
        if active.twoHandedMastery2 then
            value = value * math.max(0.0, number((cfg.twoHandedMastery2 or {}).damageMultiplier, 1.40))
        elseif active.twoHandedMastery then
            value = value * math.max(0.0, number((cfg.twoHandedMastery or {}).damageMultiplier, 1.20))
        end
        if active.twoHandedMightyStrike then
            value = value * math.max(0.0, number((cfg.twoHandedMightyStrike or {}).damageMultiplier, 1.25))
        end
    end
    local fcfg = activeWeaponFocusConfig(weaponSubtype)
    if fcfg then value = value * math.max(0.0, number(fcfg.damageMultiplier, 1.0)) end
    return value
end

local function weaponFocusPowerAttackDamageMultiplier(weaponSubtype)
    local fcfg = activeWeaponFocusConfig(weaponSubtype)
    if not fcfg then return 1.0 end
    return math.max(0.0, number(fcfg.powerAttackDamageMultiplier, 1.0))
end

local function generalMeleePowerAttackDamageMultiplier(weaponSubtype)
    weaponSubtype = tostring(weaponSubtype or '')
    if string.find(weaponSubtype, '_1h', 1, true) and active.oneHandedPowerfulStrike then
        return math.max(0.0, number((cfg.oneHandedPowerfulStrike or {}).powerAttackDamageMultiplier, 1.20))
    end
    if string.find(weaponSubtype, '_2h', 1, true) and active.twoHandedDevastatingStrike then
        return math.max(0.0, number((cfg.twoHandedDevastatingStrike or {}).powerAttackDamageMultiplier, 1.20))
    end
    return 1.0
end

local function freeOffhandPowerAttackDamageMultiplier(weaponSubtype)
    weaponSubtype = tostring(weaponSubtype or '')
    if not string.find(weaponSubtype, '_1h', 1, true) or not active.oneHandedStormOfSteel then return 1.0 end
    local ok, equipment = pcall(Actor.getEquipment, self)
    if not ok or type(equipment) ~= 'table' or equipment[Actor.EQUIPMENT_SLOT.CarriedLeft] ~= nil then return 1.0 end
    return math.max(0.0, number((cfg.oneHandedStormOfSteel or {}).freeOffhandPowerAttackDamageMultiplier, 1.25))
end

local function combinedPowerAttackDamageMultiplier(weaponSubtype)
    return evasionPowerAttackDamageMultiplier()
        * generalMeleePowerAttackDamageMultiplier(weaponSubtype)
        * weaponFocusPowerAttackDamageMultiplier(weaponSubtype)
        * freeOffhandPowerAttackDamageMultiplier(weaponSubtype)
end

local function weaponAttackSpeedMultiplier(weaponSubtype)
    weaponSubtype = tostring(weaponSubtype or '')
    local speedBonus = 0.0
    if string.find(weaponSubtype, '_1h', 1, true) then
        if active.oneHandedFlurry2 then
            speedBonus = speedBonus + math.max(0.0, number((cfg.oneHandedFlurry2 or {}).attackSpeedBonus, 0.25))
        elseif active.oneHandedFlurry1 then
            speedBonus = speedBonus + math.max(0.0, number((cfg.oneHandedFlurry1 or {}).attackSpeedBonus, 0.10))
        end
    end
    local fcfg = activeWeaponFocusConfig(weaponSubtype)
    if fcfg then speedBonus = speedBonus + math.max(0.0, number(fcfg.attackSpeedBonus, 0.0)) end
    return math.max(0.05, 1.0 + speedBonus)
end

local function canSprintPowerAttack(weaponSubtype)
    weaponSubtype = tostring(weaponSubtype or '')
    if string.find(weaponSubtype, '_1h', 1, true) then
        return active.oneHandedPowerfulCharge == true
    end
    if string.find(weaponSubtype, '_2h', 1, true) then
        return active.twoHandedDevastatingCharge == true
    end
    return false
end

local function armorPenetrationPercent(weaponSubtype, skillId)
    local value = 0.0
    if skillId == 'onehanded' and active.oneHandedPenetratingStrikes then
        value = value + math.max(0.0, number(
            (cfg.oneHandedPenetratingStrikes or {}).armorPenetration,
            5.0
        ))
    elseif skillId == 'twohanded' and active.twoHandedBarbaricMight then
        value = value + math.max(0.0, number(
            (cfg.twoHandedBarbaricMight or {}).armorPenetration,
            5.0
        ))
    end
    if skillId == 'twohanded' and active.twoHandedMightyStrike then
        value = value + math.max(0.0, number(
            (cfg.twoHandedMightyStrike or {}).armorPenetration,
            20.0
        ))
    end
    local fcfg = activeWeaponFocusConfig(weaponSubtype)
    if fcfg then value = value + math.max(0.0, number(fcfg.armorPenetration, 0.0)) end
    return value
end

-- v0.63f explicit physical Avoidance sources.
-- Future Light Armor / Unarmored perks can return entries like:
-- { id='requiem.evasion.dodge', chance=0.10, stackGroup='evasion', stackMode='additive' }
-- Raw skill values are never converted into chance here.
local function physicalAvoidanceSources()
    local out = {}
    if not evasionBodyQualified() then return out end

    -- Meteoric Reflexes upgrades the Evasion-family passive chance rather than
    -- adding a second independent roll: Dodge 10% -> Meteoric 50% total.
    if active.evasion.meteoricReflexes then
        local mcfg = ((cfg.evasion or {}).meteoricReflexes or {})
        out[#out + 1] = {
            id = 'requiem.evasion.meteoric_reflexes',
            label = 'Meteoric Reflexes',
            chance = math.max(0.0, number(mcfg.passiveAvoidanceChance, 0.50)),
            stackGroup = tostring(mcfg.avoidanceStackGroup or 'evasion'),
            stackMode = 'additive',
            melee = true,
            ranged = true,
        }
    elseif active.evasion.dodge then
        local dcfg = ((cfg.evasion or {}).dodge or {})
        out[#out + 1] = {
            id = 'requiem.evasion.dodge',
            label = 'Dodge',
            chance = math.max(0.0, number(dcfg.passiveAvoidanceChance, 0.10)),
            stackGroup = tostring(dcfg.avoidanceStackGroup or 'evasion'),
            stackMode = 'additive',
            melee = true,
            ranged = true,
        }
    end
    return out
end

local function hasMagicMastery(school, rank)
    school, rank = tostring(school), tostring(rank)
    if school == 'conjuration' then return active.conjuration[rank] == true end
    if school == 'alteration' then return active.alteration[rank] == true end
    if school == 'destruction' then return active.destruction[rank] == true end
    if school == 'mysticism' then return active.mysticism[rank] == true end
    if school == 'restoration' then return active.restoration[rank] == true end
    if school == 'illusion' then return active.illusion[rank] == true end
    return false
end

local function armorCastingPenaltyMultipliers(spellRank)
    spellRank = tostring(spellRank or '')
    local lightMultiplier = 1.0
    local armoredMultiplier = 1.0

    if active.evasion.agileSpellcasting then
        lightMultiplier = math.max(0.0, number(
            ((cfg.evasion or {}).agileSpellcasting or {}).lightPenaltyMultiplier,
            0.0
        ))
    end

    local armorCfg = cfg.armor or {}
    local candidates = {
        { key = 'combatCasting', active = active.armor.combatCasting },
        { key = 'combatTrance', active = active.armor.combatTrance },
        { key = 'combatMeditation', active = active.armor.combatMeditation },
        { key = 'battleMage', active = active.armor.battleMage },
    }
    for _, entry in ipairs(candidates) do
        if entry.active then
            local pcfg = armorCfg[entry.key] or {}
            local ranks = pcfg.ranks or {}
            if ranks[spellRank] == true then
                armoredMultiplier = math.min(armoredMultiplier, math.max(0.0, number(
                    pcfg.armoredPenaltyMultiplier, 0.00
                )))
            end
        end
    end

    return lightMultiplier, armoredMultiplier
end

local function battleMageSpellCostMultiplier(armoredBodyPieces)
    local armorCfg = cfg.armor or {}
    local pcfg = armorCfg.battleMage or {}
    local required = math.max(0, int(pcfg.requiredArmoredBodyPieces, 7))
    local totalSlots = math.max(required, int(pcfg.totalArmoredBodySlots, 8))
    local pieces = math.max(0, int(armoredBodyPieces, 0))
    local owned = active.armor.battleMage == true
    local qualified = owned and pieces >= required
    if not qualified then
        return 1.0, false, required, owned, totalSlots
    end
    return math.max(0.0, number(pcfg.globalSpellCostMultiplier, 0.85)), true, required, owned, totalSlots
end

local function conjurationSummonLimit()
    local conjCfg = cfg.conjuration or {}
    if active.conjuration.cognitiveFlexibility2 then
        return int((conjCfg.cognitiveFlexibility2 or {}).summonLimit, 3)
    end
    if active.conjuration.cognitiveFlexibility1 then
        return int((conjCfg.cognitiveFlexibility1 or {}).summonLimit, 2)
    end
    return int((((balance.magic or {}).conjuration or {}).baseSummonLimit), 1)
end

local function restoreActiveFromFunding()
    normalizeState()
    active.oneHandedMastery = stateData.funding['requiem.longblade.measured_technique'] ~= nil
    active.oneHandedMastery2 = stateData.funding['requiem.onehanded.mastery_2'] ~= nil
    active.oneHandedPenetratingStrikes = stateData.funding['requiem.onehanded.penetrating_strikes'] ~= nil
    active.oneHandedFlurry1 = stateData.funding['requiem.onehanded.flurry_1'] ~= nil
    active.oneHandedFlurry2 = stateData.funding['requiem.onehanded.flurry_2'] ~= nil
    active.oneHandedStormOfSteel = stateData.funding['requiem.onehanded.storm_of_steel'] ~= nil
    active.oneHandedPowerfulStrike = stateData.funding['requiem.onehanded.powerful_strike'] ~= nil
    active.oneHandedPowerfulCharge = stateData.funding['requiem.onehanded.powerful_charge'] ~= nil
    active.oneHandedStunningCharge = stateData.funding['requiem.onehanded.stunning_charge'] ~= nil
    active.twoHandedMastery = stateData.funding['requiem.axe.crushing_swing'] ~= nil
    active.twoHandedMastery2 = stateData.funding['requiem.twohanded.mastery_2'] ~= nil
    active.twoHandedBarbaricMight = stateData.funding['requiem.twohanded.barbaric_might'] ~= nil
    active.twoHandedDevastatingStrike = stateData.funding['requiem.twohanded.devastating_strike'] ~= nil
    active.twoHandedDevastatingCharge = stateData.funding['requiem.twohanded.devastating_charge'] ~= nil
    active.twoHandedCleave = stateData.funding['requiem.twohanded.cleave'] ~= nil
    active.twoHandedDevastatingCleave = stateData.funding['requiem.twohanded.devastating_cleave'] ~= nil
    active.twoHandedMightyStrike = stateData.funding['requiem.twohanded.mighty_strike'] ~= nil
    for _, def in ipairs(FOCUS_TIER1_DEFS) do
        active.weaponFocusTier1[def.key] = stateData.funding[def.id] ~= nil
    end
    for _, def in ipairs(FOCUS_TIER2_DEFS) do
        active.weaponFocusTier2[def.key] = stateData.funding[def.id] ~= nil
    end
    for _, def in ipairs(FOCUS_TIER3_DEFS) do
        active.weaponFocusTier3[def.key] = stateData.funding[def.id] ~= nil
    end
    for key, id in pairs({ improvedBlocking='requiem.block.improved_blocking', strongGrip='requiem.block.strong_grip', masterfulParry='requiem.block.masterful_parry', experiencedBlocking='requiem.block.experienced_blocking', elementalProtection='requiem.block.elemental_protection', defensiveStance='requiem.block.defensive_stance', unstoppableCharge='requiem.block.unstoppable_charge' }) do active.block[key] = stateData.funding[id] ~= nil end
    active.legendarySmith = stateData.funding['requiem.smithing.legendary'] ~= nil
    for key in pairs(active.destruction) do
        local suffix = key == 'empoweredCasting' and 'empowered_casting' or key
        active.destruction[key] = stateData.funding['requiem.destruction.' .. suffix] ~= nil
    end
    for key in pairs(active.mysticism) do
        local suffix = key == 'empoweredCasting' and 'empowered_casting' or key
        active.mysticism[key] = stateData.funding['requiem.mysticism.' .. suffix] ~= nil
    end
    for key in pairs(active.restoration) do
        local suffix=restorationPerkSuffix[key] or key
        active.restoration[key]=stateData.funding['requiem.restoration.'..suffix]~=nil
    end
    for key in pairs(active.illusion) do
        active.illusion[key]=stateData.funding['requiem.illusion.'..key]~=nil
    end
    active.conjuration.novice = stateData.funding['requiem.conjuration.novice'] ~= nil
    active.conjuration.apprentice = stateData.funding['requiem.conjuration.apprentice'] ~= nil
    active.conjuration.adept = stateData.funding['requiem.conjuration.adept'] ~= nil
    active.conjuration.expert = stateData.funding['requiem.conjuration.expert'] ~= nil
    active.conjuration.master = stateData.funding['requiem.conjuration.master'] ~= nil
    active.conjuration.empoweredCasting = stateData.funding['requiem.conjuration.empowered_casting'] ~= nil
    active.conjuration.cognitiveFlexibility1 = stateData.funding['requiem.conjuration.cognitive_flexibility_1'] ~= nil
    active.conjuration.cognitiveFlexibility2 = stateData.funding['requiem.conjuration.cognitive_flexibility_2'] ~= nil
    active.conjuration.stabilizedBinding = stateData.funding['requiem.conjuration.stabilized_binding'] ~= nil
    active.conjuration.extendedBinding = stateData.funding['requiem.conjuration.extended_binding'] ~= nil
    active.conjuration.elementalBinding = stateData.funding['requiem.conjuration.elemental_binding'] ~= nil
    active.conjuration.oblivionKnowledge = stateData.funding['requiem.conjuration.oblivion_knowledge'] ~= nil
    active.conjuration.oblivionDominion = stateData.funding['requiem.conjuration.oblivion_dominion'] ~= nil
    active.conjuration.necromancy = stateData.funding['requiem.conjuration.necromancy'] ~= nil
    active.conjuration.ritualism = stateData.funding['requiem.conjuration.ritualism'] ~= nil
    active.conjuration.darkInfusion = stateData.funding['requiem.conjuration.dark_infusion'] ~= nil
    active.conjuration.mysticBinding = stateData.funding['requiem.conjuration.mystic_binding'] ~= nil
    active.conjuration.mysticMaelstrom = stateData.funding['requiem.conjuration.mystic_maelstrom'] ~= nil
    active.conjuration.mysticBanishment = stateData.funding['requiem.conjuration.mystic_banishment'] ~= nil
    active.conjuration.mysticDisruption = stateData.funding['requiem.conjuration.mystic_disruption'] ~= nil
    syncMysticBanishmentMarker(active.conjuration.mysticBanishment)
    active.alteration.novice = stateData.funding['requiem.alteration.novice'] ~= nil
    active.alteration.apprentice = stateData.funding['requiem.alteration.apprentice'] ~= nil
    active.alteration.adept = stateData.funding['requiem.alteration.adept'] ~= nil
    active.alteration.expert = stateData.funding['requiem.alteration.expert'] ~= nil
    active.alteration.master = stateData.funding['requiem.alteration.master'] ~= nil
    active.alteration.stability = stateData.funding['requiem.alteration.stability'] ~= nil
    active.alteration.spellArmor = stateData.funding['requiem.alteration.spell_armor'] ~= nil
    active.alteration.improvedMageArmor = stateData.funding['requiem.alteration.improved_mage_armor'] ~= nil
    active.alteration.empoweredCasting = stateData.funding['requiem.alteration.empowered_casting'] ~= nil
    active.evasion.agility = stateData.funding['requiem.evasion.agility'] ~= nil
    active.evasion.dodge = stateData.funding['requiem.evasion.dodge'] ~= nil
    active.evasion.finesse = stateData.funding['requiem.evasion.finesse'] ~= nil
    active.evasion.agileSpellcasting = stateData.funding['requiem.evasion.agile_spellcasting'] ~= nil
    active.evasion.dexterity = stateData.funding['requiem.evasion.dexterity'] ~= nil
    active.evasion.vexingFlanker = stateData.funding['requiem.evasion.vexing_flanker'] ~= nil
    active.evasion.windWalker = stateData.funding['requiem.evasion.wind_walker'] ~= nil
    active.evasion.meteoricReflexes = stateData.funding['requiem.evasion.meteoric_reflexes'] ~= nil
    active.armor.conditioning = stateData.funding['requiem.armor.conditioning'] ~= nil
    active.armor.relentlessOnslaught = stateData.funding['requiem.armor.relentless_onslaught'] ~= nil
    active.armor.combatTraining = stateData.funding['requiem.armor.combat_training'] ~= nil
    active.armor.fortitude = stateData.funding['requiem.armor.fortitude'] ~= nil
    active.armor.powerOfTheCombatant = stateData.funding['requiem.armor.power_of_the_combatant'] ~= nil
    active.armor.juggernaut = stateData.funding['requiem.armor.juggernaut'] ~= nil
    active.armor.combatCasting = stateData.funding['requiem.armor.combat_casting'] ~= nil
    active.armor.combatTrance = stateData.funding['requiem.armor.combat_trance'] ~= nil
    active.armor.combatMeditation = stateData.funding['requiem.armor.combat_meditation'] ~= nil
    active.armor.battleMage = stateData.funding['requiem.armor.battle_mage'] ~= nil
    active.sneak.stealth1 = stateData.funding['requiem.sneak.stealth_1'] ~= nil
    active.sneak.stealth2 = stateData.funding['requiem.sneak.stealth_2'] ~= nil
    active.sneak.muffledMovement = stateData.funding['requiem.sneak.muffled_movement'] ~= nil
    active.sneak.acrobatics = stateData.funding['requiem.sneak.acrobatics'] ~= nil
    active.sneak.shadowrunner = stateData.funding['requiem.sneak.shadowrunner'] ~= nil
    active.sneak.deftStrike = stateData.funding['requiem.sneak.deft_strike'] ~= nil
    active.sneak.anatomicalLore = stateData.funding['requiem.sneak.anatomical_lore'] ~= nil
    active.sneak.advancedAnatomicalLore = stateData.funding['requiem.sneak.advanced_anatomical_lore'] ~= nil
    active.security.cheapTricks = stateData.funding['requiem.security.cheap_tricks'] ~= nil
    active.security.locksmithingLore = stateData.funding['requiem.security.locksmithing_lore'] ~= nil
    active.security.masterlyLockpicking = stateData.funding['requiem.security.masterly_lockpicking'] ~= nil
    active.pickpocket.nimbleFingers = stateData.funding['requiem.pickpocket.nimble_fingers'] ~= nil
    active.pickpocket.skilledPickpocket = stateData.funding['requiem.pickpocket.skilled_pickpocket'] ~= nil
    active.pickpocket.masterPickpocket = stateData.funding['requiem.pickpocket.master_pickpocket'] ~= nil
    active.marksman.rangedCombatTraining = stateData.funding['requiem.marksman.ranged_combat_training'] ~= nil
    active.marksman.ranger = stateData.funding['requiem.marksman.ranger'] ~= nil
    active.marksman.eagleEye = stateData.funding['requiem.marksman.eagle_eye'] ~= nil
    active.marksman.marksmanFocus = stateData.funding['requiem.marksman.marksman_focus'] ~= nil
    active.marksman.preciseAim = stateData.funding['requiem.marksman.precise_aim'] ~= nil
    active.marksman.piercingShot = stateData.funding['requiem.marksman.piercing_shot'] ~= nil
    active.marksman.penetratingShot = stateData.funding['requiem.marksman.penetrating_shot'] ~= nil
    active.marksman.quickShot = stateData.funding['requiem.marksman.quick_shot'] ~= nil
    active.marksman.rapidReload = stateData.funding['requiem.marksman.rapid_reload'] ~= nil
    active.marksman.powerShot = stateData.funding['requiem.marksman.power_shot'] ~= nil
    active.marksman.stunningPrecision = stateData.funding['requiem.marksman.stunning_precision'] ~= nil
    active.marksman.staggeringThrow = stateData.funding['requiem.marksman.staggering_throw'] ~= nil
    active.speechcraft.haggling = stateData.funding['requiem.speechcraft.haggling'] ~= nil
    active.speechcraft.silverTongue = stateData.funding['requiem.speechcraft.silver_tongue'] ~= nil
    active.speechcraft.merchant = stateData.funding['requiem.speechcraft.merchant'] ~= nil
    active.speechcraft.fencing = stateData.funding['requiem.speechcraft.fencing'] ~= nil
    active.alchemy.fundamentals = stateData.funding['requiem.alchemy.fundamentals'] ~= nil
    active.alchemy.potionPractical = stateData.funding['requiem.alchemy.potion_practical'] ~= nil
    active.alchemy.potionAdvanced = stateData.funding['requiem.alchemy.potion_advanced'] ~= nil
    active.alchemy.potionMaster = stateData.funding['requiem.alchemy.potion_master'] ~= nil
    active.alchemy.poisonPractical = stateData.funding['requiem.alchemy.poison_practical'] ~= nil
    active.alchemy.poisonAdvanced = stateData.funding['requiem.alchemy.poison_advanced'] ~= nil
    active.alchemy.poisonMaster = stateData.funding['requiem.alchemy.poison_master'] ~= nil
    active.alchemy.nightVision = stateData.funding['requiem.alchemy.night_vision'] ~= nil
    active.alchemy.regeneration = stateData.funding['requiem.alchemy.regeneration'] ~= nil
    active.alchemy.immunization = stateData.funding['requiem.alchemy.immunization'] ~= nil
    active.alchemy.fortifiedMuscles = stateData.funding['requiem.alchemy.fortified_muscles'] ~= nil
    active.alchemy.alchemicalIntellect = stateData.funding['requiem.alchemy.alchemical_intellect'] ~= nil
    active.enchanting.fundamentals = stateData.funding['requiem.enchanting.fundamentals'] ~= nil
    active.enchanting.experienced = stateData.funding['requiem.enchanting.experienced'] ~= nil
    active.enchanting.expert = stateData.funding['requiem.enchanting.expert'] ~= nil
    active.enchanting.master = stateData.funding['requiem.enchanting.master'] ~= nil
    for _, group in ipairs(smithingCommon.groups) do
        active.smithing[group.key] = stateData.funding[group.perkId] ~= nil
    end
    smithingGate.syncAll(active.smithing, stateData.smithingKnowledge)
end

local function onInit()
    stateData = {
        starterUnlocked = false,
        starterPoints = 0,
        funding = {},
        smithingKnowledge = {},
    }
    for key in pairs(active.illusion) do active.illusion[key]=false end
    active.oneHandedMastery = false
    active.sneak.stealth1 = false
    active.sneak.stealth2 = false
    active.sneak.muffledMovement = false
    active.sneak.acrobatics = false
    active.sneak.shadowrunner = false
    active.sneak.deftStrike = false
    active.sneak.anatomicalLore = false
    active.sneak.advancedAnatomicalLore = false
    for key in pairs(active.security) do active.security[key] = false end
    for key in pairs(active.marksman) do active.marksman[key] = false end
    active.speechcraft.haggling = false
    active.speechcraft.silverTongue = false
    active.speechcraft.merchant = false
    active.speechcraft.fencing = false
    for key in pairs(active.alchemy) do active.alchemy[key] = false end
    for key in pairs(active.enchanting) do active.enchanting[key] = false end
    active.oneHandedMastery2 = false
    active.oneHandedPenetratingStrikes = false
    active.oneHandedFlurry1 = false
    active.oneHandedFlurry2 = false
    active.oneHandedStormOfSteel = false
    active.oneHandedPowerfulStrike = false
    active.oneHandedPowerfulCharge = false
    active.oneHandedStunningCharge = false
    active.twoHandedMastery = false
    active.twoHandedMastery2 = false
    active.twoHandedBarbaricMight = false
    active.twoHandedDevastatingStrike = false
    active.twoHandedDevastatingCharge = false
    active.twoHandedCleave = false
    active.twoHandedDevastatingCleave = false
    active.twoHandedMightyStrike = false
    for _, def in ipairs(FOCUS_TIER1_DEFS) do active.weaponFocusTier1[def.key] = false end
    for _, def in ipairs(FOCUS_TIER2_DEFS) do active.weaponFocusTier2[def.key] = false end
    for _, def in ipairs(FOCUS_TIER3_DEFS) do active.weaponFocusTier3[def.key] = false end
    for key in pairs(active.block) do active.block[key] = false end
    active.legendarySmith = false
    active.conjuration.novice = false
    active.conjuration.apprentice = false
    active.conjuration.adept = false
    active.conjuration.expert = false
    active.conjuration.master = false
    active.conjuration.empoweredCasting = false
    active.alteration.empoweredCasting = false
    active.conjuration.cognitiveFlexibility1 = false
    active.conjuration.cognitiveFlexibility2 = false
    active.conjuration.stabilizedBinding = false
    active.conjuration.extendedBinding = false
    active.conjuration.elementalBinding = false
    active.conjuration.oblivionKnowledge = false
    active.conjuration.oblivionDominion = false
    active.conjuration.necromancy = false
    active.conjuration.ritualism = false
    active.conjuration.darkInfusion = false
    active.conjuration.mysticBinding = false
    active.conjuration.mysticMaelstrom = false
    active.conjuration.mysticBanishment = false
    active.conjuration.mysticDisruption = false
    syncMysticBanishmentMarker(false)
    active.evasion.agility = false
    active.evasion.dodge = false
    active.evasion.finesse = false
    active.evasion.agileSpellcasting = false
    active.evasion.dexterity = false
    active.evasion.vexingFlanker = false
    active.evasion.windWalker = false
    active.evasion.meteoricReflexes = false
    active.armor.conditioning = false
    active.armor.relentlessOnslaught = false
    active.armor.combatTraining = false
    active.armor.fortitude = false
    active.armor.powerOfTheCombatant = false
    active.armor.juggernaut = false
    active.armor.combatCasting = false
    active.armor.combatTrance = false
    active.armor.combatMeditation = false
    active.armor.battleMage = false
    active.sneak.stealth1 = false
    active.sneak.stealth2 = false
    active.sneak.muffledMovement = false
    active.sneak.acrobatics = false
    active.sneak.shadowrunner = false
    active.sneak.deftStrike = false
    active.sneak.anatomicalLore = false
    active.sneak.advancedAnatomicalLore = false
    for _, group in ipairs(smithingCommon.groups) do active.smithing[group.key] = false end
    installSmithingRecipeGate()
    smithingResyncDelay = 0.50
    publishAlchemyPerkCap()
    if DEBUG then if requiemDebugEnabled() then print('[Requiem:Perks] New-game Requiem perk currency initialized') end end
end

local function onLoad(savedData)
    for key in pairs(active.illusion) do active.illusion[key]=false end
    active.oneHandedMastery = false
    active.oneHandedMastery2 = false
    active.oneHandedPenetratingStrikes = false
    active.oneHandedFlurry1 = false
    active.oneHandedFlurry2 = false
    active.oneHandedStormOfSteel = false
    active.oneHandedPowerfulStrike = false
    active.oneHandedPowerfulCharge = false
    active.oneHandedStunningCharge = false
    active.twoHandedMastery = false
    active.twoHandedMastery2 = false
    active.twoHandedBarbaricMight = false
    active.twoHandedDevastatingStrike = false
    active.twoHandedDevastatingCharge = false
    active.twoHandedCleave = false
    active.twoHandedDevastatingCleave = false
    active.twoHandedMightyStrike = false
    for _, def in ipairs(FOCUS_TIER1_DEFS) do active.weaponFocusTier1[def.key] = false end
    for _, def in ipairs(FOCUS_TIER2_DEFS) do active.weaponFocusTier2[def.key] = false end
    for _, def in ipairs(FOCUS_TIER3_DEFS) do active.weaponFocusTier3[def.key] = false end
    for key in pairs(active.block) do active.block[key] = false end
    active.legendarySmith = false
    active.conjuration.novice = false
    active.conjuration.apprentice = false
    active.conjuration.adept = false
    active.conjuration.expert = false
    active.conjuration.master = false
    active.conjuration.empoweredCasting = false
    active.alteration.empoweredCasting = false
    active.conjuration.cognitiveFlexibility1 = false
    active.conjuration.cognitiveFlexibility2 = false
    active.conjuration.stabilizedBinding = false
    active.conjuration.extendedBinding = false
    active.conjuration.elementalBinding = false
    active.conjuration.oblivionKnowledge = false
    active.conjuration.oblivionDominion = false
    active.conjuration.necromancy = false
    active.conjuration.ritualism = false
    active.conjuration.darkInfusion = false
    active.conjuration.mysticBinding = false
    active.conjuration.mysticMaelstrom = false
    active.conjuration.mysticBanishment = false
    active.conjuration.mysticDisruption = false
    syncMysticBanishmentMarker(false)
    active.evasion.agility = false
    active.evasion.dodge = false
    active.evasion.finesse = false
    active.evasion.agileSpellcasting = false
    active.evasion.dexterity = false
    active.evasion.vexingFlanker = false
    active.evasion.windWalker = false
    active.evasion.meteoricReflexes = false
    active.armor.conditioning = false
    active.armor.relentlessOnslaught = false
    active.armor.combatTraining = false
    active.armor.fortitude = false
    active.armor.powerOfTheCombatant = false
    active.armor.juggernaut = false
    active.armor.combatCasting = false
    active.armor.combatTrance = false
    active.armor.combatMeditation = false
    active.armor.battleMage = false
    for key in pairs(active.alchemy) do active.alchemy[key] = false end
    for key in pairs(active.enchanting) do active.enchanting[key] = false end
    for key in pairs(active.security) do active.security[key] = false end
    for _, group in ipairs(smithingCommon.groups) do active.smithing[group.key] = false end
    installSmithingRecipeGate()
    smithingResyncDelay = 0.50

    if type(savedData) == 'table' and type(savedData.requiemPerkState) == 'table' then
        stateData = copyTable(savedData.requiemPerkState)
        normalizeState()
        restoreActiveFromFunding()
        publishAlchemyPerkCap()
        if DEBUG then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:Perks] Loaded save-specific perk state | starterUnlocked=%s | points=%d',
                tostring(stateData.starterUnlocked), stateData.starterPoints
            )) end
        end
        return
    end

    stateData = {
        starterUnlocked = false,
        starterPoints = 0,
        funding = {},
        smithingKnowledge = {},
    }
    restoreActiveFromFunding()
    publishAlchemyPerkCap()
    if DEBUG then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:Perks] Fresh perk state initialized | points=%d',
            stateData.starterPoints
        )) end
    end
end

local function onUpdate(dt)
    if smithingResyncDelay == nil then return end
    smithingResyncDelay = smithingResyncDelay - number(dt, 0.0)
    if smithingResyncDelay <= 0 then
        smithingResyncDelay = nil
        installSmithingRecipeGate()
        if DEBUG then
            if requiemDebugEnabled() then print('[Requiem:SmithingPerks] Post-book delayed recipe resync complete') end
        end
    end
end

local function onSave()
    normalizeState()
    return { requiemPerkState = copyTable(stateData) }
end

-- Learned perks are permanent. Keep explicit rejection at the public owner
-- boundary so other callers cannot remove them by bypassing the window.
local function rejectPerkRemoval()
    return false, 'permanent-perks'
end

return {
    interfaceName = 'RequiemPerks',
    interface = {
        isAvailable = function() return registryAvailable end,
        getPerkIDs = registry.getPerkIDs,
        getPerk = registry.getPerk,
        getPerkTrees = registry.getPerkTrees,
        getConstellation = registry.getConstellation,
        canAffordPerk = registry.canAffordPerk,
        purchasePerk = registry.purchasePerk,
        refundPerk = rejectPerkRemoval,
        respecPerks = rejectPerkRemoval,
        getPlayerPerks = registry.getPlayerPerks,
        isActive = registry.isOwned,
        hasSmithingKnowledge = hasSmithingKnowledge,
        getSmithingKnowledge = function()
            normalizeState()
            return copyTable(stateData.smithingKnowledge)
        end,
        grantStartingPerkPoints = grantStartingPerkPoints,
        grantPerkPoints = grantPoints,
        getMarksmanStatus = function() return marksmanStatus() end,
        marksmanAmmoArmorPenetrationMultiplier = function() return marksmanStatus().ammoArmorPenetrationMultiplier end,
        getStarterPerkPoints = function()
            normalizeState()
            return stateData.starterPoints
        end,
        getPerkPoints = function()
            normalizeState()
            return stateData.starterPoints
        end,
        attackStaminaMultiplier = attackStaminaMultiplier,
        normalAttackSkillFatigueMultiplier = normalAttackSkillFatigueMultiplier,
        weaponWeightFatigueMultiplier = weaponWeightFatigueMultiplier,
        attackDamageMultiplier = attackDamageMultiplier,
        armorPenetrationPercent = armorPenetrationPercent,
        guardFatigueMultiplier = guardFatigueMultiplier,
        guardPerfectAbsorption = guardPerfectAbsorption,
        guardPerfectFatigueCostMultiplier = guardPerfectFatigueCostMultiplier,
        guardPerfectAttackerFatiguePerIncomingRaw = guardPerfectAttackerFatiguePerIncomingRaw,
        guardContactFatigueRefundFraction = guardContactFatigueRefundFraction,
        shieldWeightMultiplier = shieldWeightMultiplier,
        canRunWhileGuarding = canRunWhileGuarding,
        canSprintWhileGuarding = canSprintWhileGuarding,
        hasElementalProtection = hasElementalProtection,
        elementalProtectionDamageTakenMultiplier = elementalProtectionDamageTakenMultiplier,
        armorWeightMultiplier = armorWeightMultiplier,
        canDodge = function() return active.evasion.dodge == true end,
        fallDamageMultiplier = combinedFallDamageMultiplier,
        sneakAcrobaticsKnockdownForceMultiplier = sneakAcrobaticsKnockdownForceMultiplier,
        powerAttackDamageMultiplier = combinedPowerAttackDamageMultiplier,
        weaponAttackSpeedMultiplier = weaponAttackSpeedMultiplier,
        canSprintPowerAttack = canSprintPowerAttack,
        runningMeleeDamageMultiplier = evasionRunningMeleeDamageMultiplier,
        getWeaponFocusTier1Status = function()
            local out = {}
            for _, def in ipairs(FOCUS_TIER1_DEFS) do out[def.key] = active.weaponFocusTier1[def.key] == true end
            return out
        end,
        getWeaponFocusTier2Status = function()
            local out = {}
            for _, def in ipairs(FOCUS_TIER2_DEFS) do out[def.key] = active.weaponFocusTier2[def.key] == true end
            return out
        end,
        getWeaponFocusTier3Status = function()
            local out = {}
            for _, def in ipairs(FOCUS_TIER3_DEFS) do out[def.key] = active.weaponFocusTier3[def.key] == true end
            return out
        end,
        evasionMovementSpeedBonusPercent = evasionMovementSpeedBonusPercent,
        getEvasionStatus = function()
            return {
                agility = active.evasion.agility == true,
                dodge = active.evasion.dodge == true,
                finesse = active.evasion.finesse == true,
                agileSpellcasting = active.evasion.agileSpellcasting == true,
                dexterity = active.evasion.dexterity == true,
                vexingFlanker = active.evasion.vexingFlanker == true,
                windWalker = active.evasion.windWalker == true,
                meteoricReflexes = active.evasion.meteoricReflexes == true,
                restrictedBodyPieces = evasionRestrictedBodyPieceCount(),
                qualified = evasionBodyQualified(),
            }
        end,
        getSneakStatus = function()
            return {
                stealth1 = active.sneak.stealth1 == true,
                stealth2 = active.sneak.stealth2 == true,
                muffledMovement = active.sneak.muffledMovement == true,
                acrobatics = active.sneak.acrobatics == true,
                shadowrunner = active.sneak.shadowrunner == true,
                deftStrike = active.sneak.deftStrike == true,
                anatomicalLore = active.sneak.anatomicalLore == true,
                advancedAnatomicalLore = active.sneak.advancedAnatomicalLore == true,
                heavyArmorWorn = sneakHeavyArmorWorn(),
                acrobaticsKnockdownForceMultiplier = sneakAcrobaticsKnockdownForceMultiplier(),
                sneakAttackAuthorityActive = true,
            }
        end,
        getSneakAttackBonuses = function()
            local scfg = cfg.sneak or {}
            local deft = scfg.deftStrike or {}
            local anatomical = scfg.anatomicalLore or {}
            local advanced = scfg.advancedAnatomicalLore or {}
            return {
                authorityActive = true,
                deftStrike = active.sneak.deftStrike == true,
                armorPenetrationPercent = active.sneak.deftStrike and math.max(0.0, number(deft.armorPenetrationPercent, 50.0)) or 0.0,
                anatomicalLore = active.sneak.anatomicalLore == true,
                advancedAnatomicalLore = active.sneak.advancedAnatomicalLore == true,
                meleeMultiplier = active.sneak.advancedAnatomicalLore and math.max(1.0, number(advanced.meleeMultiplier, 5.0))
                    or (active.sneak.anatomicalLore and math.max(1.0, number(anatomical.meleeMultiplier, 5.0)) or 1.0),
                rangedMultiplier = active.sneak.advancedAnatomicalLore and math.max(1.0, number(advanced.rangedMultiplier, 2.0))
                    or (active.sneak.anatomicalLore and math.max(1.0, number(anatomical.rangedMultiplier, 2.0)) or 1.0),
            }
        end,
        getSecurityStatus = function()
            return {
                cheapTricks = active.security.cheapTricks == true,
                locksmithingLore = active.security.locksmithingLore == true,
                masterlyLockpicking = active.security.masterlyLockpicking == true,
            }
        end,
        getPickpocketStatus = function()
            return {
                nimbleFingers = active.pickpocket.nimbleFingers == true,
                skilledPickpocket = active.pickpocket.skilledPickpocket == true,
                masterPickpocket = active.pickpocket.masterPickpocket == true,
            }
        end,
        getSpeechcraftStatus = function()
            return {
                haggling = active.speechcraft.haggling == true,
                silverTongue = active.speechcraft.silverTongue == true,
                merchant = active.speechcraft.merchant == true,
                fencing = active.speechcraft.fencing == true,
            }
        end,
        getAlchemyStatus = function() return alchemyStatus() end,
        getAlchemyMutationBonuses = function() return alchemyMutationBonuses() end,
        getEnchantingStatus = function() return enchantingStatus() end,
        enchantingWeaponChargeCostReduction = function() return enchantingStatus().weaponChargeCostReduction end,
        getArmorPassiveBonuses = armorPassiveBonuses,
        armorRatingMultiplier = armorRatingMultiplier,
        incomingStaggerForceMultiplier = incomingStaggerForceMultiplier,
        getJuggernautSetStatus = function()
            local pieces, required, total, qualified, owned = juggernautSetStatus()
            return { pieces = pieces, required = required, total = total, qualified = qualified, owned = owned }
        end,
        athleticsFatigueMultiplier = athleticsFatigueMultiplier,
        guardAbsorptionMultiplier = guardAbsorptionMultiplier,
        guardPerfectWindowMultiplier = guardPerfectWindowMultiplier,
        unarmoredEvasionChances = unarmoredEvasionChances,
        physicalAvoidanceSources = physicalAvoidanceSources,
        hasMagicMastery = hasMagicMastery,
        getArmorCastingPenaltyMultipliers = armorCastingPenaltyMultipliers,
        getBattleMageSpellCostMultiplier = battleMageSpellCostMultiplier,
        getConjurationSummonLimit = conjurationSummonLimit,
    },
    engineHandlers = {
        onInit = onInit,
        onLoad = onLoad,
        onSave = onSave,
        onUpdate = onUpdate,
    },
    eventHandlers = {
        RequiemSmithingBookRead = learnSmithingKnowledge,
        RequiemGrantPerkPoints = function(data)
            local amount = type(data) == 'table' and data.amount or data
            grantPoints(amount, type(data) == 'table' and data.source or 'local event')
        end,
        RequiemEnsurePerkPoints = function(data)
            local target = type(data) == 'table' and data.target or data
            ensureMinimumPerkPoints(target, type(data) == 'table' and data.source or 'local ensure event')
        end,
    },
}
