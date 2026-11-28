-- Morrowind Requiem v0.38
-- Player-only Leveling Core for OpenMW 0.51.
--
-- v0.20 replaces the visible native Class window with Requiem's configurable
-- Major/Minor class profile. The engine ClassRecord remains untouched; this script owns:
--   * Skill XP requirement and class/specialization learning multipliers
--   * Skill cap 100
--   * Skill Book = +20 fixed Skill XP
--   * Level XP from every new historical skill maximum
--   * Skyrim-like Character Level XP curve over the active Requiem skills
--   * 2 Attribute points per level, max +1 to each Attribute per level
--   * +1 pending Resource Choice per level
--   * new Health / Magicka / Fatigue base formulas
--
-- Profile slot counts come from balance_config.chargen.class. On new chargen
-- the same configured counts also drive validation and Requiem starting stats.
-- Existing saves only migrate the profile and keep their current stats.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local core = require('openmw.core')
local I = require('openmw.interfaces')
local self = require('openmw.self')
local storage = require('openmw.storage')
local types = require('openmw.types')
local ui = require('openmw.ui')
local balance = require('scripts.Requiem.balance_config')
local skillModel = require('scripts.Requiem.skill_model')

local Actor = types.Actor
local NPC = types.NPC
local Weapon = types.Weapon

local DEBUG = false
local DEBUG_LOGGING = true

local SKILL_CAP = balance.leveling.skillCap
local BOOK_SKILL_XP = balance.leveling.bookSkillXp

local OTHER_LEARNING_MULT = balance.leveling.learning.other
local MINOR_LEARNING_MULT = balance.leveling.learning.minor
local MAJOR_LEARNING_MULT = balance.leveling.learning.major
local SPECIALIZATION_BONUS = balance.leveling.learning.specializationBonus

local CLASS_MAJOR_COUNT = balance.chargen.class.majorSkillCount or 3
local CLASS_MINOR_COUNT = balance.chargen.class.minorSkillCount or 3
local CLASS_FAVORED_COUNT = balance.chargen.class.favoredAttributeCount or 2

local STARTING_SKILL_BASE = balance.chargen.skills.base
local STARTING_MAJOR_BONUS = balance.chargen.skills.majorBonus
local STARTING_MINOR_BONUS = balance.chargen.skills.minorBonus
local STARTING_SPECIALIZATION_BONUS = balance.chargen.skills.specializationBonus
local STARTING_FAVORED_ATTRIBUTE_BONUS = balance.chargen.favoredAttributeBonus

local ATTRIBUTE_POINTS_PER_LEVEL = balance.leveling.attributePointsPerLevel
local RESOURCE_CHOICES_PER_LEVEL = balance.leveling.resourceChoicesPerLevel
local RESOURCE_POINTS_PER_INVESTMENT = balance.leveling.resourcePointsPerInvestment

local LEVEL_XP_CURVE_MULT = balance.leveling.levelXp.curveMultiplier
local LEVEL_XP_BASE = balance.leveling.levelXp.base
local LEVEL_XP_PER_LEVEL = balance.leveling.levelXp.perLevel

local STATE_SECTION_NAME = 'Requiem.Leveling'
local STATE_SCHEMA_VERSION = 1

local CONVERTED_CONTACT_SKILL_EVENT =
    'Requiem_ConvertedContactSkillUse'

-- Progression is save-specific. openmw.storage.playerSection is persistent
-- across characters, so using it as the authoritative progression state causes a
-- NEW GAME to inherit the previous character. Keep it only as a one-time legacy
-- migration source for pre-v0.20b saves; current state is serialized by
-- onSave/onLoad with the player script itself.
local legacyState = storage.playerSection(STATE_SECTION_NAME)
local stateData = {}
local loadedFromSave = false

-- Engine/display synchronization is not latency-critical and several of the
-- OpenMW stat getters allocate temporary Lua objects. Keep progression events
-- immediate, but run the passive sync at 10 Hz instead of every frame.
local passiveSyncElapsed = 0.0
local PASSIVE_SYNC_INTERVAL = 0.10

local function deepCopy(value, seen)
    if type(value) ~= 'table' then
        return value
    end
    seen = seen or {}
    if seen[value] then
        return seen[value]
    end
    local out = {}
    seen[value] = out
    for k, v in pairs(value) do
        out[deepCopy(k, seen)] = deepCopy(v, seen)
    end
    return out
end

local state = {}
function state:get(key)
    return stateData[key]
end
function state:getCopy(key)
    return deepCopy(stateData[key])
end
function state:set(key, value)
    stateData[key] = deepCopy(value)
end
function state:reset(values)
    stateData = deepCopy(values or {})
end

local l10n = core.l10n('Requiem')

local ATTRIBUTE_IDS = {
    'strength',
    'intelligence',
    'willpower',
    'agility',
    'speed',
    'endurance',
    'personality',
}

local RACIAL_RESOURCE_MODIFIERS = balance.resources.racialModifiers

local lastResourceSignature = nil
local lastDisplayedLevelProgress = nil
local initializedThisContext = false
local applyingDirectSkillXp = false

local function clamp(value, minValue, maxValue)
    if value < minValue then
        return minValue
    end
    if value > maxValue then
        return maxValue
    end
    return value
end

local function copyArray(value)
    local out = {}
    if not value then
        return out
    end
    for i = 1, #value do
        out[i] = value[i]
    end
    return out
end

local function arrayToSet(value)
    local out = {}
    if value then
        for i = 1, #value do
            out[value[i]] = true
        end
    end
    return out
end

local function allSkillIds()
    return skillModel.activeIds()
end

local function getSkillStat(skillId)
    local getter = NPC.stats.skills[skillId]
    if not getter then
        return nil
    end
    return getter(self)
end

local function getVirtualSkills()
    local skills = state:getCopy('virtualSkills')
    if type(skills) ~= 'table' then skills = {} end
    return skills
end

local function getVirtualSkillData(skillId)
    if not skillModel.isVirtual(skillId) then return nil end
    local skills = getVirtualSkills()
    local data = skills[skillId]
    if type(data) ~= 'table' then return nil end
    return {
        base = math.max(0, math.floor(tonumber(data.base) or 0)),
        progress = clamp(tonumber(data.progress) or 0.0, 0.0, 0.999999),
    }
end

local function mirrorVirtualSkillToLegacy(skillId, base, progress)
    local sources = skillModel.mirrorSources(skillId)
    if type(sources) ~= 'table' then return end
    for _, sourceId in ipairs(sources) do
        local stat = getSkillStat(sourceId)
        if stat then
            stat.base = math.max(0, math.min(SKILL_CAP, math.floor(tonumber(base) or 0)))
            stat.progress = clamp(tonumber(progress) or 0.0, 0.0, 0.999999)
        end
    end
end

local function syncLegacyWeaponSkillMirrors()
    local one = getVirtualSkillData('onehanded')
    local two = getVirtualSkillData('twohanded')
    if not one or not two then return end

    local sharedBase = math.min(tonumber(one.base) or 0, tonumber(two.base) or 0)
    local sharedProgress = 0.0
    if (tonumber(one.base) or 0) < (tonumber(two.base) or 0) then
        sharedProgress = tonumber(one.progress) or 0.0
    elseif (tonumber(two.base) or 0) < (tonumber(one.base) or 0) then
        sharedProgress = tonumber(two.progress) or 0.0
    else
        sharedProgress = math.min(tonumber(one.progress) or 0.0, tonumber(two.progress) or 0.0)
    end

    local values = {
        shortblade = { one.base, one.progress },
        spear = { two.base, two.progress },
        longblade = { sharedBase, sharedProgress },
        axe = { sharedBase, sharedProgress },
        bluntweapon = { sharedBase, sharedProgress },
    }
    for sourceId, value in pairs(values) do
        local stat = getSkillStat(sourceId)
        if stat then
            stat.base = math.max(0, math.min(SKILL_CAP, math.floor(tonumber(value[1]) or 0)))
            stat.progress = clamp(tonumber(value[2]) or 0.0, 0.0, 0.999999)
        end
    end
end

local function setVirtualSkillData(skillId, base, progress)
    if not skillModel.isVirtual(skillId) then return false end
    local skills = getVirtualSkills()
    skills[skillId] = {
        base = math.max(0, math.min(SKILL_CAP, math.floor(tonumber(base) or 0))),
        progress = clamp(tonumber(progress) or 0.0, 0.0, 0.999999),
    }
    state:set('virtualSkills', skills)
    mirrorVirtualSkillToLegacy(skillId, skills[skillId].base, skills[skillId].progress)
    if skillId == 'onehanded' or skillId == 'twohanded' then
        syncLegacyWeaponSkillMirrors()
    end
    return true
end

local function getBaseSkill(skillId)
    skillId = skillModel.canonical(skillId)
    if not skillId then return nil end
    if skillModel.isVirtual(skillId) then
        local data = getVirtualSkillData(skillId)
        return data and data.base or nil
    end
    local stat = getSkillStat(skillId)
    if not stat then return nil end
    return tonumber(stat.base)
end

local function getEngineClassRecord()
    local npcRecord = NPC.record(self)
    if not npcRecord or not npcRecord.class then
        return nil
    end
    return NPC.classes.records[npcRecord.class]
end

local function normalizeProfileSkillLists(majorSkills, minorSkills)
    local used = {}
    local function normalize(list, count)
        local out = {}
        for _, rawId in ipairs(list or {}) do
            for _, id in ipairs(skillModel.profileCandidates(rawId)) do
                if id and skillModel.isActive(id) and not used[id] and #out < count then
                    out[#out + 1] = id
                    used[id] = true
                    break
                end
            end
        end
        for _, id in ipairs(allSkillIds()) do
            if #out >= count then break end
            if not used[id] then
                out[#out + 1] = id
                used[id] = true
            end
        end
        return out
    end
    return normalize(majorSkills, CLASS_MAJOR_COUNT), normalize(minorSkills, CLASS_MINOR_COUNT)
end

local function getDefaultClassProfile()
    local classRecord = getEngineClassRecord()
    local profile = {
        majorSkills = {},
        minorSkills = {},
        favoredAttributes = {},
        specialization = classRecord and classRecord.specialization or 'combat',
        className = classRecord and classRecord.name or nil,
        source = 'engine-first-configured',
    }

    if classRecord then
        for i = 1, math.min(CLASS_MAJOR_COUNT, #classRecord.majorSkills) do
            profile.majorSkills[#profile.majorSkills + 1] =
                classRecord.majorSkills[i]
        end
        for i = 1, math.min(CLASS_MINOR_COUNT, #classRecord.minorSkills) do
            profile.minorSkills[#profile.minorSkills + 1] =
                classRecord.minorSkills[i]
        end
        for i = 1, math.min(CLASS_FAVORED_COUNT, #classRecord.attributes) do
            local id=classRecord.attributes[i]
            for _,activeId in ipairs(ATTRIBUTE_IDS)do
                if id==activeId then profile.favoredAttributes[#profile.favoredAttributes + 1]=id;break end
            end
        end
    end

    profile.majorSkills, profile.minorSkills = normalizeProfileSkillLists(
        profile.majorSkills, profile.minorSkills
    )
    -- Bypass starts confirm this profile without a picker. Keep native favored
    -- attributes where active; fill a retired Luck/missing choice in the same
    -- canonical attribute order instead of leaving an incomplete profile.
    local favored = {}
    for _, id in ipairs(profile.favoredAttributes) do favored[id] = true end
    for _, id in ipairs(ATTRIBUTE_IDS) do
        if #profile.favoredAttributes >= CLASS_FAVORED_COUNT then break end
        if not favored[id] then
            profile.favoredAttributes[#profile.favoredAttributes + 1] = id
            favored[id] = true
        end
    end
    return profile
end

local function getClassProfile()
    local majorSkills = state:getCopy('majorSkills')
    local minorSkills = state:getCopy('minorSkills')
    local favoredAttributes = state:getCopy('favoredAttributes')
    local specialization = state:get('specialization')
    local className = state:get('className')

    if type(majorSkills) == 'table' and type(minorSkills) == 'table' then
        majorSkills, minorSkills = normalizeProfileSkillLists(majorSkills, minorSkills)
    end

    if type(majorSkills) ~= 'table'
        or type(minorSkills) ~= 'table'
        or #majorSkills ~= CLASS_MAJOR_COUNT
        or #minorSkills ~= CLASS_MINOR_COUNT
    then
        return getDefaultClassProfile()
    end

    local source = 'stored'
    if type(className) ~= 'string' or className == '' then
        local fallback = getDefaultClassProfile()
        className = fallback.className
        source = 'stored+migrated-name'
    end
    if type(favoredAttributes) ~= 'table' or #favoredAttributes ~= CLASS_FAVORED_COUNT then
        local fallback = getDefaultClassProfile()
        favoredAttributes = copyArray(fallback.favoredAttributes)
        source = 'stored+migrated-favored'
    end

    return {
        majorSkills = majorSkills,
        minorSkills = minorSkills,
        favoredAttributes = favoredAttributes,
        specialization = specialization,
        className = className,
        source = source,
    }
end

local function getLearningMultiplier(skillId)
    local profile = getClassProfile()
    local major = arrayToSet(profile.majorSkills)
    local minor = arrayToSet(profile.minorSkills)

    local multiplier = OTHER_LEARNING_MULT
    local category = 'Other'

    if major[skillId] then
        multiplier = MAJOR_LEARNING_MULT
        category = 'Major'
    elseif minor[skillId] then
        multiplier = MINOR_LEARNING_MULT
        category = 'Minor'
    end

    local skillDefinition = skillModel.getDefinition(skillId)
    local skillSpecialization =
        skillDefinition and skillDefinition.specialization or nil

    if profile.specialization
        and skillSpecialization == profile.specialization
    then
        multiplier = multiplier + SPECIALIZATION_BONUS
    end

    return multiplier, category, profile.specialization, skillSpecialization
end

local function skillXpRequirement(baseSkill)
    return math.max(1.0, math.min(SKILL_CAP, tonumber(baseSkill) or 1.0))
end

local function levelXpRequirement(level)
    return LEVEL_XP_CURVE_MULT
        * (LEVEL_XP_BASE + LEVEL_XP_PER_LEVEL * level)
end

local function clearVanillaLevelContributions()
    local levelStat = Actor.stats.level(self)

    if levelStat.skillIncreasesForAttribute then
        for _, attributeId in ipairs(ATTRIBUTE_IDS) do
            levelStat.skillIncreasesForAttribute[attributeId] = 0
        end
    end

    if levelStat.skillIncreasesForSpecialization then
        levelStat.skillIncreasesForSpecialization.combat = 0
        levelStat.skillIncreasesForSpecialization.magic = 0
        levelStat.skillIncreasesForSpecialization.stealth = 0
    end
end



local function getHighestEverSkills()
    local highest = state:getCopy('highestEverSkills')
    if type(highest) ~= 'table' then
        highest = {}
    end
    return highest
end

local function saveHighestEverSkills(highest)
    state:set('highestEverSkills', highest)
end

local function getCharacterLevel()
    local stored = tonumber(state:get('characterLevel'))
    if stored then
        return math.max(1, math.floor(stored))
    end
    return math.max(1, math.floor(Actor.stats.level(self).current))
end

local function setCharacterLevel(level)
    level = math.max(1, math.floor(level))
    state:set('characterLevel', level)
    Actor.stats.level(self).current = level
end


local function syncDisplayedLevelProgress(forceLog)
    local level = getCharacterLevel()
    local levelXp = tonumber(state:get('levelXp')) or 0.0
    local required = levelXpRequirement(level)
    local ready = required > 0 and levelXp + 1e-9 >= required

    -- Native TES3/OpenMW level progress is intentionally used as the
    -- sleep/rest eligibility bridge:
    --
    --   0..9  -> not ready
    --   10    -> ready; the engine may start the native LevelUp path on sleep
    --
    -- Requiem keeps the precise LevelXP in persistent storage. Crossing
    -- the requirement no longer changes Character Level immediately.
    local displayProgress = 0
    if ready then
        displayProgress = 10
    elseif required > 0 then
        displayProgress = math.floor(
            clamp((levelXp / required) * 10.0, 0.0, 9.999999)
        )
        displayProgress = math.max(0, math.min(9, displayProgress))
    end

    local levelStat = Actor.stats.level(self)
    levelStat.progress = displayProgress

    -- Our LevelXP is written directly rather than through vanilla
    -- levelUpProgress, so the built-in "rest to level" message is not
    -- guaranteed to fire. Emit one exactly when our bridge reaches 10.
    if ready
        and lastDisplayedLevelProgress ~= 10
    then
        ui.showMessage(l10n('LevelReadySleep'))
    end

    if DEBUG_LOGGING
        and (
            forceLog
            or lastDisplayedLevelProgress ~= displayProgress
        )
    then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:LevelDisplay] Level: %d | LevelXP %.2f / %.2f | Native display: %d / 10 | ReadyForSleep: %s',
            level,
            levelXp,
            required,
            displayProgress,
            tostring(ready)
        )) end
    end

    lastDisplayedLevelProgress = displayProgress
end

local function awardLevelXp(amount, reason)
    amount = tonumber(amount) or 0.0
    if amount <= 0 then
        return 0
    end

    local level = getCharacterLevel()
    local levelXp = tonumber(state:get('levelXp')) or 0.0
    levelXp = levelXp + amount
    state:set('levelXp', levelXp)

    local required = levelXpRequirement(level)
    local ready = levelXp + 1e-9 >= required

    -- v0.19: accumulating LevelXP never changes Character Level and never
    -- creates rewards. The native rest/sleep level-up path is the only gate
    -- that may call commitReadyCharacterLevel().
    clearVanillaLevelContributions()

    if DEBUG_LOGGING then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:LevelXP] +%.2f XP | Reason: %s | Level: %d | Progress: %.2f / %.2f | ReadyForSleep: %s | Pending Attr: %d | Pending Resource: %d',
            amount,
            tostring(reason or 'unknown'),
            level,
            levelXp,
            required,
            tostring(ready),
            math.max(
                0,
                math.floor(
                    tonumber(state:get('pendingAttributePoints')) or 0
                )
            ),
            math.max(
                0,
                math.floor(
                    tonumber(state:get('pendingResourceChoices')) or 0
                )
            )
        )) end
    end

    -- Kept for old callers, but levels are no longer gained here.
    return 0
end

local function awardHistoricalSkillLevels(skillId, oldBase, newBase, reason)
    local highest = getHighestEverSkills()
    local previousHighest =
        math.floor(tonumber(highest[skillId]) or oldBase or 0)

    -- Development helper: console-lowered skills should be immediately
    -- testable again without creating a new character/save. In release
    -- builds DEBUG must be false so jail/other real skill decreases cannot
    -- be used to farm Character Level XP.
    if DEBUG and previousHighest > math.floor(oldBase) then
        if DEBUG_LOGGING then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:DEBUG] Re-seed historical max for %s: %d -> %d',
                tostring(skillId),
                previousHighest,
                math.floor(oldBase)
            )) end
        end
        previousHighest = math.floor(oldBase)
        highest[skillId] = previousHighest
    end

    local fromLevel = math.max(previousHighest + 1, math.floor(oldBase) + 1)
    local toLevel = math.min(SKILL_CAP, math.floor(newBase))

    if toLevel < fromLevel then
        return
    end

    for reached = fromLevel, toLevel do
        awardLevelXp(reached, string.format(
            '%s %d via %s',
            skillId,
            reached,
            tostring(reason or 'skill')
        ))
        highest[skillId] = reached
    end

    saveHighestEverSkills(highest)
end

local function suppressVanillaLevelUpContributions(options)
    if not options then
        return
    end

    options.levelUpProgress = nil
    options.levelUpAttribute = nil
    options.levelUpAttributeIncreaseValue = nil
    options.levelUpSpecialization = nil
    options.levelUpSpecializationIncreaseValue = nil
end

local function applyVirtualSkillXp(skillId, amount, sourceName)
    skillId = skillModel.canonical(skillId)
    if not skillModel.isVirtual(skillId) then return false end
    local data = getVirtualSkillData(skillId)
    if not data then return false end

    local base = math.floor(tonumber(data.base) or 0)
    if base >= SKILL_CAP then
        setVirtualSkillData(skillId, SKILL_CAP, 0.0)
        return true
    end

    local progressXp = clamp(tonumber(data.progress) or 0.0, 0.0, 0.999999)
        * skillXpRequirement(base)
    local xp = math.max(0.0, tonumber(amount) or 0.0)
    local oldBase = base

    while xp > 1e-9 and base < SKILL_CAP do
        local required = skillXpRequirement(base)
        local remaining = math.max(0.0, required - progressXp)
        if xp + 1e-9 < remaining then
            progressXp = progressXp + xp
            xp = 0.0
            break
        end
        xp = xp - remaining
        progressXp = 0.0
        base = base + 1
    end

    local finalProgress = 0.0
    if base < SKILL_CAP then
        finalProgress = clamp(progressXp / skillXpRequirement(base), 0.0, 0.999999)
    end
    setVirtualSkillData(skillId, base, finalProgress)

    if base > oldBase then
        awardHistoricalSkillLevels(skillId, oldBase, base, sourceName or 'virtual-skill-xp')
        self:sendEvent('RequiemVirtualSkillLevelUp', {
            skillId = skillId,
            base = base,
        })
    end

    if DEBUG_LOGGING then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:VirtualSkillXP] %s | +%.3f XP | Skill %d -> %d | Progress %.2f / %.2f | source=%s',
            tostring(skillId), tonumber(amount) or 0.0, oldBase, base,
            finalProgress * skillXpRequirement(base), skillXpRequirement(base),
            tostring(sourceName or 'unknown')
        )) end
    end
    return true
end

local function applyFixedSkillXp(skillId, amount, sourceName)
    if applyingDirectSkillXp then
        return
    end

    skillId = skillModel.canonical(skillId)
    if not skillId then return end
    if skillModel.isVirtual(skillId) then
        applyVirtualSkillXp(skillId, amount, sourceName)
        return
    end

    local stat = getSkillStat(skillId)
    if not stat then
        return
    end

    local base = math.floor(tonumber(stat.base) or 0)
    if base >= SKILL_CAP then
        stat.progress = 0.0
        return
    end

    applyingDirectSkillXp = true

    local progress = clamp(tonumber(stat.progress) or 0.0, 0.0, 0.999999)
    local xp = math.max(0.0, tonumber(amount) or 0.0)
    local progressXp = progress * skillXpRequirement(base)

    local oldBase = base

    while xp > 1e-9 and base < SKILL_CAP do
        local required = skillXpRequirement(base)
        local remaining = math.max(0.0, required - progressXp)

        if xp + 1e-9 < remaining then
            progressXp = progressXp + xp
            xp = 0.0
            break
        end

        xp = xp - remaining
        progressXp = 0.0
        base = base + 1
    end

    local finalProgress = 0.0
    if base < SKILL_CAP then
        finalProgress =
            clamp(progressXp / skillXpRequirement(base), 0.0, 0.999999)
    end

    stat.base = base
    stat.progress = finalProgress

    if base > oldBase then
        awardHistoricalSkillLevels(
            skillId,
            oldBase,
            base,
            sourceName or 'fixed-skill-xp'
        )
    end

    if DEBUG_LOGGING then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:SkillXP] %s | +%.2f fixed XP | Skill %d -> %d | Progress %.2f / %.2f',
            skillId,
            amount,
            oldBase,
            base,
            finalProgress * skillXpRequirement(base),
            skillXpRequirement(base)
        )) end
    end

    applyingDirectSkillXp = false
end

local function isCharGenFinished()
    if not types.Player or not types.Player.isCharGenFinished then
        return true
    end
    local ok, finished = pcall(types.Player.isCharGenFinished, self)
    return ok and finished == true
end

local function isGameplayReady()
    -- The saved starting-stat commit is the gameplay boundary inside the
    -- tutorial. Reading readiness must never initialize state or write stats:
    -- input consumers also call this while simulation is paused.
    return state:get('startingStatsApplied') == true or isCharGenFinished()
end

-- Paid native lessons have an explicit Trainer source. Keep their allowance in
-- the existing character save, not playerSection (shared across characters).
-- Reading a status is inert; XP readiness is not an actual level transition.
local function getTrainingStatus()
    if not isGameplayReady() then return nil end
    local level = getCharacterLevel()
    local limit = math.max(0, math.floor(tonumber(balance.leveling.maxTrainingLessonsPerLevel) or 0))
    local ledger = state:getCopy('trainingLessons')
    local used = 0
    if type(ledger) == 'table' and (tonumber(ledger.level) or 0) >= level then
        used = math.max(0, math.floor(tonumber(ledger.used) or 0))
    end
    return { level = level, used = used, limit = limit, remaining = math.max(0, limit - used) }
end

local function consumeTrainingLesson()
    local status = getTrainingStatus()
    if not status or status.remaining <= 0 then return false end
    local ledger = state:getCopy('trainingLessons')
    state:set('trainingLessons', {
        level = math.max(status.level, type(ledger) == 'table' and tonumber(ledger.level) or status.level),
        used = status.used + 1,
    })
    return true
end

local function onSkillUsed(skillId, params)
    -- Race/class editing and movement before the paper-stage commit must not
    -- count as gameplay XP. The following tutorial room uses ordinary XP.
    if not isGameplayReady() then
        return false
    end

    -- v0.90j: Speechcraft progression is owned exclusively by Requiem social
    -- barriers. The legacy Persuasion modal may still be visually reachable
    -- in OpenMW 0.51, but its native skill-use events must never grant XP.
    if skillId == 'speechcraft'
        and balance.speechcraft
        and balance.speechcraft.enabled == true
    then
        if DEBUG_LOGGING then
            if requiemDebugEnabled() then print('[Requiem:SpeechcraftXP] native Speechcraft XP suppressed; Requiem social-barrier authority') end
        end
        return false
    end

    -- Requiem's lockpicking minigame awards deterministic Security XP directly
    -- after a verified successful unlock. Suppress OpenMW's native pick-lock
    -- progression event so there can never be a second, difficulty-independent award.
    if skillId == 'security'
        and params
        and I.SkillProgression
        and I.SkillProgression.SKILL_USE_TYPES
        and params.useType == I.SkillProgression.SKILL_USE_TYPES.Security_PickLock
        and balance.security
        and balance.security.overhaul
        and balance.security.overhaul.minigame
        and balance.security.overhaul.minigame.enabled ~= false
    then
        if DEBUG_LOGGING then
            if requiemDebugEnabled() then print('[Requiem:SecurityXP] native Security_PickLock XP suppressed; minigame success authority') end
        end
        return false
    end

    -- Smithing progresses only from Requiem crafting and tempering.
    -- Vanilla repair hammers no longer have a progression role.
    if skillId == 'armorer'
        and params
        and I.SkillProgression
        and I.SkillProgression.SKILL_USE_TYPES
        and params.useType == I.SkillProgression.SKILL_USE_TYPES.Armorer_Repair
    then
        if DEBUG_LOGGING then
            if requiemDebugEnabled() then print('[Requiem:SmithingXP] vanilla Armorer repair XP suppressed') end
        end
        return false
    end

    -- v0.68f: merged Evasion/Armor hit progression is awarded directly from
    -- Requiem's final physical-damage observer in combat.lua. Suppress every
    -- native armor-family hit event so mixed/light/unarmored equipment cannot
    -- double-dip through OpenMW's legacy skill progression.
    if params
        and I.SkillProgression
        and I.SkillProgression.SKILL_USE_TYPES
        and params.useType == I.SkillProgression.SKILL_USE_TYPES.Armor_HitByOpponent
        and (skillId == 'lightarmor'
            or skillId == 'mediumarmor'
            or skillId == 'heavyarmor'
            or skillId == 'unarmored')
    then
        if DEBUG_LOGGING then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:DefenseSkillXP] native %s hit XP suppressed; explicit final-damage authority',
                tostring(skillId)
            )) end
        end
        return false
    end

    -- v0.66: native melee families mix one- and two-handed weapons. Resolve
    -- combat progression from the ACTUAL equipped Weapon.TYPE, never from the
    -- old Long Blade/Axe/Blunt/Spear skill family.
    if skillModel.isLegacyMelee(skillId) then
        local targetSkill = nil
        local okItem, item = pcall(Actor.getEquipment, self, Actor.EQUIPMENT_SLOT.CarriedRight)
        if okItem and item then
            local okWeapon, isWeapon = pcall(Weapon.objectIsInstance, item)
            if okWeapon and isWeapon then
                local okRecord, record = pcall(Weapon.record, item)
                if okRecord and record then
                    targetSkill = skillModel.weaponSkillForRecord(record)
                end
            end
        end

        local rawGain = params and tonumber(params.skillGain) or 0.0
        if targetSkill and skillModel.isVirtual(targetSkill) and rawGain > 0.0 then
            local multiplier, category = getLearningMultiplier(targetSkill)
            applyVirtualSkillXp(
                targetSkill,
                rawGain * multiplier,
                'weapon-' .. tostring(skillId)
            )
            if DEBUG_LOGGING then
                if requiemDebugEnabled() then print(string.format(
                    '[Requiem:WeaponSkillRedirect] %s -> %s | Category %s | raw %.4f | learning x%.2f | awarded %.4f',
                    tostring(skillId), tostring(targetSkill), tostring(category),
                    rawGain, multiplier, rawGain * multiplier
                )) end
            end
        elseif DEBUG_LOGGING and rawGain > 0.0 then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:WeaponSkillRedirect] %s suppressed | no supported equipped melee Weapon.TYPE',
                tostring(skillId)
            )) end
        end
        return false
    end

    local canonicalSkill = skillModel.canonical(skillId)
    if not canonicalSkill then
        -- Hand-to-Hand is intentionally non-progressing in Requiem.
        return false
    end
    if canonicalSkill ~= skillId then
        -- Legacy armor/unarmored skill events are progression carriers only.
        local rawGain = params and tonumber(params.skillGain) or 0.0
        if rawGain > 0.0 and skillModel.isVirtual(canonicalSkill) then
            local multiplier, category = getLearningMultiplier(canonicalSkill)
            applyVirtualSkillXp(
                canonicalSkill,
                rawGain * multiplier,
                'legacy-' .. tostring(skillId)
            )
            if DEBUG_LOGGING then
                if requiemDebugEnabled() then print(string.format(
                    '[Requiem:SkillRedirect] %s -> %s | Category %s | raw %.4f | learning x%.2f | awarded %.4f',
                    tostring(skillId), tostring(canonicalSkill), tostring(category),
                    rawGain, multiplier, rawGain * multiplier
                )) end
            end
        end
        return false
    end

    local stat = getSkillStat(skillId)
    if not stat or not params then
        return
    end

    local base = tonumber(stat.base) or 0.0
    if base >= SKILL_CAP then
        stat.progress = 0.0
        return false
    end

    local existingProgress = tonumber(stat.progress) or 0.0
    if existingProgress >= 1.0 then
        if DEBUG_LOGGING then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:SkillOverflowBlocked] Skill: %s | Base: %.0f | Progress: %.4f (%.1f%%) | Further Skill XP blocked; load a pre-v0.17.2 save or repair this test state.',
                tostring(skillId),
                base,
                existingProgress,
                existingProgress * 100.0
            )) end
        end
        return false
    end

    local rawGain = tonumber(params.skillGain)
    if not rawGain or rawGain <= 0 then
        return
    end

    local okRequirement, vanillaRequirement = pcall(
        I.SkillProgression.getSkillProgressRequirement,
        skillId
    )
    if not okRequirement
        or type(vanillaRequirement) ~= 'number'
        or vanillaRequirement <= 0
    then
        return
    end

    local multiplier = getLearningMultiplier(skillId)
    local targetRequirement = skillXpRequirement(base)
    local incomingGain = rawGain

    -- OpenMW's default handler later adds:
    --   params.skillGain / getSkillProgressRequirement(skillId)
    -- to SkillStat.progress.
    --
    -- Rescale the gain so the resulting normalized progress is exactly:
    --   RawSkillXP * LearningMultiplier / CurrentBaseSkill.
    params.skillGain =
        rawGain * multiplier * vanillaRequirement / targetRequirement

    if DEBUG_LOGGING
        and (
            params.requiemConvertedContact
            or params.useType
                == I.SkillProgression.SKILL_USE_TYPES.Weapon_SuccessfulHit
        )
    then
        local _, category = getLearningMultiplier(skillId)
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:SkillUse] Skill: %s | Category: %s | RawGain %.4f | ContactScale %.2f | Learning x%.2f | TargetReq %.2f | AdjustedGain %.4f | Converted: %s | Outcome: %s',
            tostring(skillId),
            tostring(category),
            incomingGain,
            tonumber(params.requiemContactScale) or 1.0,
            multiplier,
            targetRequirement,
            params.skillGain,
            tostring(params.requiemConvertedContact == true),
            tostring(params.requiemContactOutcome or 'CLEAN')
        )) end
    end
end

local function onSkillLevelUp(skillId, source, options)
    -- Native Training emits this source only after its purchase checks pass.
    -- It charges the lesson even when Requiem later suppresses a legacy/capped
    -- skill gain, so count the transaction rather than successful stat writes.
    -- The UI gate closes exhausted Training on Lua's next admission check.
    -- It cannot cancel payment already queued in the same native input batch;
    -- this is a progression backstop, not a purchase-cancellation/refund hook.
    if source == I.SkillProgression.SKILL_INCREASE_SOURCES.Trainer
        and isGameplayReady() and not consumeTrainingLesson()
    then
        suppressVanillaLevelUpContributions(options)
        return false
    end
    if skillModel.isDisabledNative(skillId) then
        suppressVanillaLevelUpContributions(options)
        local canonical = nil
        if skillModel.isLegacyMelee(skillId) then
            local bestBase = math.huge
            for _, candidate in ipairs(skillModel.legacyTrainingCandidates(skillId)) do
                local candidateBase = tonumber(getBaseSkill(candidate)) or 0
                if skillModel.isVirtual(candidate) and candidateBase < bestBase then
                    canonical = candidate
                    bestBase = candidateBase
                end
            end
        else
            canonical = skillModel.canonical(skillId)
        end
        if canonical and skillModel.isActive(canonical) and isGameplayReady() then
            if source == I.SkillProgression.SKILL_INCREASE_SOURCES.Book then
                applyFixedSkillXp(canonical, BOOK_SKILL_XP, 'legacy-book-' .. tostring(skillId))
            elseif source == I.SkillProgression.SKILL_INCREASE_SOURCES.Trainer then
                local base = math.floor(tonumber(getBaseSkill(canonical)) or 0)
                if base < SKILL_CAP then
                    applyFixedSkillXp(canonical, skillXpRequirement(base), 'legacy-trainer-' .. tostring(skillId))
                end
            end
        end
        return false
    end
    if not isGameplayReady() then
        if options then
            suppressVanillaLevelUpContributions(options)
        end
        return false
    end

    local stat = getSkillStat(skillId)
    if not stat or not options then
        return
    end

    local oldBase = math.floor(tonumber(stat.base) or 0)

    -- Skill Books are no longer direct +1 skill effects.
    -- They grant +20 fixed Skill XP, which can be a full level at low skill
    -- or only partial progress at high skill.
    if source == I.SkillProgression.SKILL_INCREASE_SOURCES.Book then
        suppressVanillaLevelUpContributions(options)
        applyFixedSkillXp(skillId, BOOK_SKILL_XP, 'book')
        return false
    end

    local increase = tonumber(options.skillIncreaseValue) or 0

    if increase > 0 then
        if oldBase >= SKILL_CAP then
            stat.progress = 0.0
            suppressVanillaLevelUpContributions(options)
            return false
        end

        local allowed = math.min(increase, SKILL_CAP - oldBase)
        options.skillIncreaseValue = allowed

        awardHistoricalSkillLevels(
            skillId,
            oldBase,
            oldBase + allowed,
            source or 'skill-level-up'
        )
    end

    -- Jail/negative skill changes never reduce highestEver and never create
    -- attribute multipliers / vanilla level progress.
    suppressVanillaLevelUpContributions(options)
end

local function normalizeRaceKey(value)
    if type(value) ~= 'string' then
        return ''
    end
    return value:lower()
end

local function getRaceResourceModifiers()
    local npcRecord = NPC.record(self)
    if not npcRecord then
        return { health = 0.0, magicka = 0.0, fatigue = 0.0 }, 'unknown'
    end

    local raceId = normalizeRaceKey(npcRecord.race)
    local raceRecord = NPC.races.records[npcRecord.race]
    local raceName = raceRecord and normalizeRaceKey(raceRecord.name) or ''

    local modifiers =
        RACIAL_RESOURCE_MODIFIERS[raceId]
        or RACIAL_RESOURCE_MODIFIERS[raceName]
        or { health = 0.0, magicka = 0.0, fatigue = 0.0 }

    return modifiers, raceId ~= '' and raceId or raceName
end

local function getInvestment(resource)
    return math.max(
        0,
        math.floor(tonumber(state:get(resource .. 'Investments')) or 0)
    )
end

local STARTING_RESOURCE_STATE_KEYS = {
    health = 'startingHealthBase',
    magicka = 'startingMagickaBase',
    fatigue = 'startingFatigueBase',
}

local function canonicalStartingAttributes()
    local npcRecord = NPC.record(self)
    if not npcRecord or not npcRecord.race then
        return nil
    end

    local raceRecord = NPC.races.records[npcRecord.race]
    if not raceRecord or not raceRecord.attributes then
        return nil
    end

    local profile = getClassProfile()
    local favored = arrayToSet(profile.favoredAttributes or {})
    local values = {}

    for _, attributeId in ipairs(ATTRIBUTE_IDS) do
        local racial = raceRecord.attributes[attributeId]
        if racial then
            local raceBase
            if npcRecord.isMale == false then
                raceBase = tonumber(racial.female)
            else
                raceBase = tonumber(racial.male)
            end
            if raceBase then
                values[attributeId] = raceBase
                    + (favored[attributeId]
                        and STARTING_FAVORED_ATTRIBUTE_BONUS
                        or 0)
            end
        end
    end

    return values
end

local function currentBaseAttributes()
    return {
        strength = tonumber(Actor.stats.attributes.strength(self).base) or 0.0,
        intelligence = tonumber(Actor.stats.attributes.intelligence(self).base) or 0.0,
        willpower = tonumber(Actor.stats.attributes.willpower(self).base) or 0.0,
        agility = tonumber(Actor.stats.attributes.agility(self).base) or 0.0,
        endurance = tonumber(Actor.stats.attributes.endurance(self).base) or 0.0,
    }
end

local function startingResourceBasesFromAttributes(attributes)
    attributes = attributes or currentBaseAttributes()
    local racial, raceKey = getRaceResourceModifiers()

    local strength = tonumber(attributes.strength) or 0.0
    local intelligence = tonumber(attributes.intelligence) or 0.0
    local willpower = tonumber(attributes.willpower) or 0.0
    local agility = tonumber(attributes.agility) or 0.0
    local endurance = tonumber(attributes.endurance) or 0.0

    local healthAttributeContribution =
        endurance * balance.resources.health.enduranceMultiplier
    local magickaAttributeContribution =
        intelligence * balance.resources.magicka.intelligenceMultiplier
    local fatigueAttributeSum = strength + endurance + agility + willpower
    local fatigueAttributeContribution =
        fatigueAttributeSum * balance.resources.fatigue.attributeSumMultiplier

    return {
        raceKey = raceKey,
        racial = racial,
        attributes = {
            strength = strength,
            intelligence = intelligence,
            willpower = willpower,
            agility = agility,
            endurance = endurance,
        },
        healthAttributeContribution = healthAttributeContribution,
        magickaAttributeContribution = magickaAttributeContribution,
        fatigueAttributeSum = fatigueAttributeSum,
        fatigueAttributeContribution = fatigueAttributeContribution,
        health = math.max(
            balance.resources.health.minimum,
            balance.resources.health.base
                + healthAttributeContribution
                + racial.health
        ),
        magicka = math.max(
            balance.resources.magicka.minimum,
            balance.resources.magicka.base
                + magickaAttributeContribution
                + racial.magicka
        ),
        fatigue = math.max(
            balance.resources.fatigue.minimum,
            balance.resources.fatigue.base
                + fatigueAttributeContribution
                + racial.fatigue
        ),
    }
end

local function frozenStartingResourceBases()
    local health = tonumber(state:get(STARTING_RESOURCE_STATE_KEYS.health))
    local magicka = tonumber(state:get(STARTING_RESOURCE_STATE_KEYS.magicka))
    local fatigue = tonumber(state:get(STARTING_RESOURCE_STATE_KEYS.fatigue))
    if health == nil or magicka == nil or fatigue == nil then
        return nil
    end
    return health, magicka, fatigue
end

local function ensureFrozenStartingResourceBases(reason)
    local health, magicka, fatigue = frozenStartingResourceBases()
    if health ~= nil then
        return health, magicka, fatigue
    end

    -- v0.61c migration: existing Requiem saves did not store their chargen
    -- resource baselines. Reconstruct them from race + stored favored
    -- attributes instead of current Attribute values, because those may have
    -- legitimately increased through level-ups (or been changed by console).
    local attributes
    if state:get('startingStatsApplied') == true then
        attributes = canonicalStartingAttributes()
    end
    local breakdown = startingResourceBasesFromAttributes(attributes)

    -- v0.63i: freeze the first valid Requiem baseline unconditionally.
    --
    -- Previously this was stored only after startingStatsApplied=true. On a
    -- fresh/new-game context there is a legitimate window where the leveling
    -- state is already active but custom starting stats have not been applied
    -- yet. During that window a console/script Attribute change made this
    -- function rebuild the supposedly "frozen" resources from CURRENT
    -- Attributes every frame. Strength could therefore leak back into Max
    -- Fatigue (and the same class of bug was possible for Health/Magicka).
    --
    -- The provisional baseline is safe to store: applyStartingClassStats()
    -- explicitly overwrites all three keys when custom chargen stats are
    -- applied later.
    state:set(STARTING_RESOURCE_STATE_KEYS.health, breakdown.health)
    state:set(STARTING_RESOURCE_STATE_KEYS.magicka, breakdown.magicka)
    state:set(STARTING_RESOURCE_STATE_KEYS.fatigue, breakdown.fatigue)

    if DEBUG_LOGGING then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:Resources] v0.63i frozen resource bases | HP %.2f | MP %.2f | FAT %.2f | source=%s | reason=%s',
            breakdown.health,
            breakdown.magicka,
            breakdown.fatigue,
            state:get('startingStatsApplied') == true and 'canonical-chargen' or 'provisional-current-start',
            tostring(reason or 'ensure')
        )) end
    end

    return breakdown.health, breakdown.magicka, breakdown.fatigue
end

local function getResourceBreakdown()
    local racial, raceKey = getRaceResourceModifiers()
    local healthInvestments = getInvestment('health')
    local magickaInvestments = getInvestment('magicka')
    local fatigueInvestments = getInvestment('fatigue')

    local startingHealth, startingMagicka, startingFatigue =
        ensureFrozenStartingResourceBases('breakdown')

    local healthInvestmentContribution =
        healthInvestments * RESOURCE_POINTS_PER_INVESTMENT
    local magickaInvestmentContribution =
        magickaInvestments * RESOURCE_POINTS_PER_INVESTMENT
    local fatigueInvestmentContribution =
        fatigueInvestments * RESOURCE_POINTS_PER_INVESTMENT

    local healthRaw = startingHealth + healthInvestmentContribution
    local magickaRaw = startingMagicka + magickaInvestmentContribution
    local fatigueRaw = startingFatigue + fatigueInvestmentContribution

    return {
        raceKey = raceKey,
        health = {
            startingBase = startingHealth,
            racialModifier = racial.health,
            investments = healthInvestments,
            pointsPerInvestment = RESOURCE_POINTS_PER_INVESTMENT,
            investmentContribution = healthInvestmentContribution,
            raw = healthRaw,
            finalBase = math.max(balance.resources.health.minimum, healthRaw),
        },
        magicka = {
            startingBase = startingMagicka,
            racialModifier = racial.magicka,
            investments = magickaInvestments,
            pointsPerInvestment = RESOURCE_POINTS_PER_INVESTMENT,
            investmentContribution = magickaInvestmentContribution,
            raw = magickaRaw,
            finalBase = math.max(balance.resources.magicka.minimum, magickaRaw),
        },
        fatigue = {
            startingBase = startingFatigue,
            racialModifier = racial.fatigue,
            investments = fatigueInvestments,
            pointsPerInvestment = RESOURCE_POINTS_PER_INVESTMENT,
            investmentContribution = fatigueInvestmentContribution,
            raw = fatigueRaw,
            finalBase = math.max(balance.resources.fatigue.minimum, fatigueRaw),
        },
    }
end

local function resourceTargets()
    local breakdown = getResourceBreakdown()
    return breakdown.health.finalBase,
        breakdown.magicka.finalBase,
        breakdown.fatigue.finalBase
end

local function currentResourceSignature()
    local npcRecord = NPC.record(self)
    local startingHealth, startingMagicka, startingFatigue =
        ensureFrozenStartingResourceBases('signature')

    -- v0.63i: OpenMW can recalculate native dynamic-stat bases when an
    -- Attribute is changed directly (console, script, magic, etc.). Our
    -- starting Health/Magicka/Fatigue are deliberately frozen at chargen, so
    -- include the ACTUAL engine bases in the signature. Any native drift then
    -- invalidates the cache and applyResourceFormulas() restores Requiem's
    -- authoritative bases on the next update.
    local healthStat = Actor.stats.dynamic.health(self)
    local magickaStat = Actor.stats.dynamic.magicka(self)
    local fatigueStat = Actor.stats.dynamic.fatigue(self)

    local values = {
        npcRecord and npcRecord.race or '',
        startingHealth,
        startingMagicka,
        startingFatigue,
        getInvestment('health'),
        getInvestment('magicka'),
        getInvestment('fatigue'),
        tonumber(healthStat and healthStat.base) or 0.0,
        tonumber(magickaStat and magickaStat.base) or 0.0,
        tonumber(fatigueStat and fatigueStat.base) or 0.0,
    }

    local parts = {}
    for i = 1, #values do
        parts[i] = tostring(values[i])
    end
    return table.concat(parts, '|')
end

local function setDynamicBaseAndClamp(stat, newBase, minimumCurrent)
    stat.base = newBase

    local maxAfterModifier = math.max(0.0, newBase + (tonumber(stat.modifier) or 0.0))
    local current = tonumber(stat.current) or 0.0

    if current > maxAfterModifier then
        stat.current = maxAfterModifier
    elseif minimumCurrent and current < minimumCurrent then
        stat.current = math.min(minimumCurrent, maxAfterModifier)
    end
end

local function applyResourceFormulas(forceLog)
    local signature = currentResourceSignature()
    if not forceLog and signature == lastResourceSignature then
        return
    end

    local health, magicka, fatigue = resourceTargets()
    local healthStat = Actor.stats.dynamic.health(self)
    local magickaStat = Actor.stats.dynamic.magicka(self)
    local fatigueStat = Actor.stats.dynamic.fatigue(self)

    local oldHealthBase = tonumber(healthStat.base) or 0.0
    local oldMagickaBase = tonumber(magickaStat.base) or 0.0
    local oldFatigueBase = tonumber(fatigueStat.base) or 0.0

    setDynamicBaseAndClamp(
        healthStat,
        health,
        1.0
    )
    setDynamicBaseAndClamp(
        magickaStat,
        magicka,
        nil
    )
    setDynamicBaseAndClamp(
        fatigueStat,
        fatigue,
        nil
    )

    -- Store the POST-correction signature. Otherwise the cache would observe
    -- our own repair as a second change on the following frame.
    lastResourceSignature = currentResourceSignature()

    if DEBUG_LOGGING and not forceLog then
        local driftHealth = math.abs(oldHealthBase - health) > 0.001
        local driftMagicka = math.abs(oldMagickaBase - magicka) > 0.001
        local driftFatigue = math.abs(oldFatigueBase - fatigue) > 0.001
        if driftHealth or driftMagicka or driftFatigue then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:Resources:AUTHORITY] native base drift corrected | HP %.2f->%.2f | MP %.2f->%.2f | FAT %.2f->%.2f',
                oldHealthBase, health,
                oldMagickaBase, magicka,
                oldFatigueBase, fatigue
            )) end
        end
    end

    if DEBUG_LOGGING and forceLog then
        local racial, raceKey = getRaceResourceModifiers()
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:Resources] Race: %s | HP %.2f | MP %.2f | FAT %.2f | Racial %.1f / %.1f / %.1f | Investments %d / %d / %d',
            tostring(raceKey),
            health,
            magicka,
            fatigue,
            racial.health,
            racial.magicka,
            racial.fatigue,
            getInvestment('health'),
            getInvestment('magicka'),
            getInvestment('fatigue')
        )) end
    end
end

local function reportExistingSkillOverflow()
    local found = false

    for _, skillId in ipairs(allSkillIds()) do
        local stat = getSkillStat(skillId)
        if stat then
            local progress = tonumber(stat.progress) or 0.0
            if progress >= 1.0 then
                found = true
                if DEBUG_LOGGING then
                    if requiemDebugEnabled() then print(string.format(
                        '[Requiem:RecoveryNeeded] Skill: %s | Base: %.0f | Progress: %.4f (%.1f%%) | This save contains invalid overflow from the v0.17.2 display crash.',
                        skillId,
                        tonumber(stat.base) or 0.0,
                        progress,
                        progress * 100.0
                    )) end
                end
            end
        end
    end

    if found and DEBUG_LOGGING then
        if requiemDebugEnabled() then print(
            '[Requiem:RecoveryNeeded] Do not use this save for progression balance validation. Prefer a save from before v0.17.2.'
        ) end
    end
end

local function sameArray(a, b)
    if type(a) ~= 'table' or type(b) ~= 'table' or #a ~= #b then return false end
    for i = 1, #a do if a[i] ~= b[i] then return false end end
    return true
end

local function ensureSkillModelMigration()
    local virtualSkills = getVirtualSkills()
    local changed = false
    local highest = getHighestEverSkills()

    for id, def in pairs(skillModel.virtual) do
        if type(virtualSkills[id]) ~= 'table' then
            local bestBase, bestProgress = math.max(0, math.floor(tonumber(def.migrationBase) or 0)), 0.0
            for _, sourceId in ipairs(def.migrationSources or {}) do
                local stat = getSkillStat(sourceId)
                local base = stat and math.floor(tonumber(stat.base) or 0) or 0
                local progress = stat and clamp(tonumber(stat.progress) or 0.0, 0.0, 0.999999) or 0.0
                if base > bestBase or (base == bestBase and progress > bestProgress) then
                    bestBase, bestProgress = base, progress
                end
            end
            virtualSkills[id] = { base = bestBase, progress = bestProgress }
            highest[id] = math.max(math.floor(tonumber(highest[id]) or 0), bestBase)
            changed = true
            if DEBUG_LOGGING then
                if requiemDebugEnabled() then print(string.format(
                    '[Requiem:SkillMigration] %s seeded from legacy sources => %d (%.1f%%)',
                    id, bestBase, bestProgress * 100.0
                )) end
            end
        end
    end

    if changed then
        state:set('virtualSkills', virtualSkills)
        saveHighestEverSkills(highest)
    end
    -- Keep the legacy native records as compatibility mirrors for trainer UI,
    -- old scripts and vanilla systems. They never own progression themselves.
    for id, data in pairs(virtualSkills) do
        if skillModel.isVirtual(id) and type(data) == 'table' then
            mirrorVirtualSkillToLegacy(id, data.base, data.progress)
        end
    end
    syncLegacyWeaponSkillMirrors()

    local oldMajor = state:getCopy('majorSkills') or {}
    local oldMinor = state:getCopy('minorSkills') or {}
    local major, minor = normalizeProfileSkillLists(oldMajor, oldMinor)
    if not sameArray(oldMajor, major) or not sameArray(oldMinor, minor) then
        state:set('majorSkills', major)
        state:set('minorSkills', minor)
        if DEBUG_LOGGING then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:SkillMigration] class profile canonicalized | Major: %s | Minor: %s',
                table.concat(major, ', '), table.concat(minor, ', ')
            )) end
        end
    end
end

local function initializeState(allowStagedProfile)
    -- An explicitly confirmed Requiem draft may be read by the tutorial perk
    -- menu. Native skill/stat rewrites and XP stay gated until papers commit
    -- that same profile; native tutorial completion adds no second reset.
    if not isGameplayReady() then
        return allowStagedProfile == true
            and state:get('schemaVersion') == STATE_SCHEMA_VERSION
            and state:get('classProfileConfirmed') == true
            and state:get('startingStatsApplied') ~= true
    end
    if initializedThisContext then
        return true
    end

    initializedThisContext = true

    if state:get('schemaVersion') ~= STATE_SCHEMA_VERSION then
        local highest = {}
        for _, skillId in ipairs(allSkillIds()) do
            highest[skillId] =
                math.floor(tonumber(getBaseSkill(skillId)) or 0)
        end

        local profile = getDefaultClassProfile()
        local engineLevel =
            math.max(1, math.floor(Actor.stats.level(self).current))

        state:reset({
            schemaVersion = STATE_SCHEMA_VERSION,
            characterLevel = engineLevel,
            levelXp = 0.0,
            pendingAttributePoints = 0,
            pendingResourceChoices = 0,
            healthInvestments = 0,
            magickaInvestments = 0,
            fatigueInvestments = 0,
            highestEverSkills = highest,
            majorSkills = copyArray(profile.majorSkills),
            minorSkills = copyArray(profile.minorSkills),
            favoredAttributes = copyArray(profile.favoredAttributes),
            specialization = profile.specialization,
            className = profile.className,
            classProfileConfirmed = false,
            startingStatsApplied = false,
        })

        if DEBUG_LOGGING then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:LevelingInit] New v0.17 state | Existing Character Level used as baseline: %d | LevelXP: 0',
                engineLevel
            )) end
        end
    end

    ensureSkillModelMigration()
    if DEBUG_LOGGING then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:SkillModel] v0.92s armed | active skills=%d | Athletics/Acrobatics retired | Mercantile->Speechcraft | One-Handed/Two-Handed replace native melee families | Evasion=Light Armor+Unarmored | Armor=Medium Armor+Heavy Armor | Hand-to-Hand progression OFF | Armorer display=Smithing',
            #allSkillIds()
        )) end
    end
    setCharacterLevel(getCharacterLevel())
    clearVanillaLevelContributions()
    syncDisplayedLevelProgress(true)
    applyResourceFormulas(true)
    reportExistingSkillOverflow()

    if DEBUG_LOGGING then
        local profile = getClassProfile()
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:ClassProfile] Source: %s | Name: %s | Major: %s | Minor: %s | Favored: %s | Specialization: %s',
            tostring(profile.source),
            tostring(profile.className or ''),
            table.concat(profile.majorSkills, ', '),
            table.concat(profile.minorSkills, ', '),
            table.concat(profile.favoredAttributes or {}, ', '),
            tostring(profile.specialization)
        )) end
        if requiemDebugEnabled() then print(
            '[Requiem:LevelingInit] State initialized after chargen; existing saves keep their current stats and only migrate the profile.'
        ) end
    end

    return true
end

local function validateSkillList(list, expectedCount)
    if type(list) ~= 'table' or #list ~= expectedCount then
        return false, 'expected exactly ' .. tostring(expectedCount) .. ' skills'
    end

    local seen = {}
    for i = 1, expectedCount do
        local skillId = list[i]
        if type(skillId) ~= 'string'
            or not skillModel.isActive(skillId)
        then
            return false, 'unknown skill: ' .. tostring(skillId)
        end
        if seen[skillId] then
            return false, 'duplicate skill: ' .. tostring(skillId)
        end
        seen[skillId] = true
    end

    return true
end

local function validateAttributeList(list)
    if type(list) ~= 'table' or #list ~= CLASS_FAVORED_COUNT then
        return false, 'expected exactly ' .. tostring(CLASS_FAVORED_COUNT) .. ' favored attributes'
    end

    local valid = {}
    for _, attributeId in ipairs(ATTRIBUTE_IDS) do
        valid[attributeId] = true
    end

    local seen = {}
    for i = 1, CLASS_FAVORED_COUNT do
        local attributeId = list[i]
        if type(attributeId) ~= 'string' or not valid[attributeId] then
            return false, 'unknown attribute: ' .. tostring(attributeId)
        end
        if seen[attributeId] then
            return false, 'duplicate favored attribute: ' .. tostring(attributeId)
        end
        seen[attributeId] = true
    end

    return true
end

local function getRaceRecord()
    local npcRecord = NPC.record(self)
    if not npcRecord or not npcRecord.race then
        return nil, nil
    end
    return NPC.races.records[npcRecord.race], npcRecord
end

-- One read-only calculation serves both the draft preview and the eventual
-- starting-stat commit. It ignores the engine's transient native class bonuses.
local function calculateStartingClassStats(majorSkills, minorSkills, favoredAttributes, specialization, raceId, isMale)
    local raceRecord, npcRecord
    if raceId ~= nil then
        raceRecord = NPC.races.records[raceId]
        npcRecord = {race=raceId,isMale=isMale~=false}
    else
        raceRecord, npcRecord = getRaceRecord()
    end
    if not raceRecord or not npcRecord then
        return nil, 'player race is unavailable'
    end

    local major = arrayToSet(majorSkills)
    local minor = arrayToSet(minorSkills)
    local favored = arrayToSet(favoredAttributes)
    local values = { attributes = {}, skills = {}, appliesStartingStats = true }
    local racialSkills = raceRecord.skills or {}

    for _, attributeId in ipairs(ATTRIBUTE_IDS) do
        local racial = raceRecord.attributes and raceRecord.attributes[attributeId]
        if racial then
            local raceBase = tonumber(racial[npcRecord.isMale == false and 'female' or 'male'])
            if raceBase then
                values.attributes[attributeId] = raceBase
                    + (favored[attributeId] and STARTING_FAVORED_ATTRIBUTE_BONUS or 0)
            end
        end
    end

    local function skillValue(skillId, definition, raceBonus)
        local value = STARTING_SKILL_BASE + raceBonus
        if major[skillId] then
            value = value + STARTING_MAJOR_BONUS
        elseif minor[skillId] then
            value = value + STARTING_MINOR_BONUS
        end
        if specialization ~= nil and definition.specialization == specialization then
            value = value + STARTING_SPECIALIZATION_BONUS
        end
        return math.max(0, math.min(SKILL_CAP, math.floor(value)))
    end

    for _, skillId in ipairs(allSkillIds()) do
        if not skillModel.isVirtual(skillId) and core.stats.Skill.records[skillId] then
            values.skills[skillId] = skillValue(skillId, skillModel.getDefinition(skillId),
                tonumber(racialSkills[skillId]) or 0)
        end
    end
    for id, def in pairs(skillModel.virtual) do
        local raceBonus = 0
        for _, sourceId in ipairs(def.migrationSources or {}) do
            raceBonus = math.max(raceBonus, tonumber(racialSkills[sourceId]) or 0)
        end
        values.skills[id] = skillValue(id, def, raceBonus)
    end
    return values
end

-- Race selection happens before class choices. Reuse the exact same racial
-- baseline/virtual-source rules without initializing progression or writing NPC.
local function previewRaceProfile(raceId, isMale)
    if type(raceId) ~= 'string' or raceId == '' then
        return nil, 'race id is required'
    end
    return calculateStartingClassStats({}, {}, {}, nil, raceId, isMale)
end

local function previewClassProfile(majorSkills, minorSkills, specialization, favoredAttributes, applyStartingStats)
    if applyStartingStats ~= false then
        return calculateStartingClassStats(majorSkills, minorSkills, favoredAttributes, specialization)
    end
    -- A debug/profile-only edit changes learning categories, not current stats.
    -- Do not initialize progression just to read these values.
    local values = { attributes = {}, skills = {}, appliesStartingStats = false }
    for _, attributeId in ipairs(ATTRIBUTE_IDS) do
        local getter = Actor.stats.attributes[attributeId]
        if getter then values.attributes[attributeId] = tonumber(getter(self).base) end
    end
    for _, skillId in ipairs(allSkillIds()) do
        values.skills[skillId] = getBaseSkill(skillId)
    end
    return values
end

local function applyStartingClassStats(
    majorSkills,
    minorSkills,
    favoredAttributes,
    specialization
)
    local values, err = calculateStartingClassStats(majorSkills, minorSkills, favoredAttributes, specialization)
    if not values then return false, err end
    local _, npcRecord = getRaceRecord()

    for attributeId, value in pairs(values.attributes) do
        local getter = Actor.stats.attributes[attributeId]
        if getter then getter(self).base = value end
    end

    local highest = {}
    for _, skillId in ipairs(allSkillIds()) do
        if not skillModel.isVirtual(skillId) then
            local stat, value = getSkillStat(skillId), values.skills[skillId]
            if stat and value ~= nil then
                stat.base = value
                stat.progress = 0.0
                highest[skillId] = value
            end
        end
    end
    for id in pairs(skillModel.virtual) do
        local value = values.skills[id]
        setVirtualSkillData(id, value, 0.0)
        highest[id] = value
    end

    saveHighestEverSkills(highest)
    state:set('characterLevel', 1)
    Actor.stats.level(self).current = 1
    state:set('levelXp', 0.0)
    state:set('pendingAttributePoints', 0)
    state:set('pendingResourceChoices', 0)
    state:set('healthInvestments', 0)
    state:set('magickaInvestments', 0)
    state:set('fatigueInvestments', 0)

    local startingResources = startingResourceBasesFromAttributes(currentBaseAttributes())
    state:set(STARTING_RESOURCE_STATE_KEYS.health, startingResources.health)
    state:set(STARTING_RESOURCE_STATE_KEYS.magicka, startingResources.magicka)
    state:set(STARTING_RESOURCE_STATE_KEYS.fatigue, startingResources.fatigue)

    clearVanillaLevelContributions()
    syncDisplayedLevelProgress(true)
    lastResourceSignature = nil
    applyResourceFormulas(true)

    if DEBUG_LOGGING then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:ChargenStats] Applied | Race: %s | Favored: %s | Major: %s | Minor: %s | Specialization: %s | Skill base/racial: %d + race | Major +%d | Minor +%d | Spec +%d | Favored Attr +%d',
            tostring(npcRecord.race),
            table.concat(favoredAttributes, ', '),
            table.concat(majorSkills, ', '),
            table.concat(minorSkills, ', '),
            tostring(specialization),
            STARTING_SKILL_BASE,
            STARTING_MAJOR_BONUS,
            STARTING_MINOR_BONUS,
            STARTING_SPECIALIZATION_BONUS,
            STARTING_FAVORED_ATTRIBUTE_BONUS
        )) end
    end

    -- Publish gameplay readiness only after all native stats and resources
    -- succeeded. A failed paper-stage application remains gated and retryable.
    state:set('startingStatsApplied', true)
    return true
end

local function validateClassProfile(majorSkills, minorSkills, specialization, favoredAttributes, className)
    local okMajor, errMajor = validateSkillList(majorSkills, CLASS_MAJOR_COUNT)
    if not okMajor then
        return false, errMajor
    end

    local okMinor, errMinor = validateSkillList(minorSkills, CLASS_MINOR_COUNT)
    if not okMinor then
        return false, errMinor
    end

    local all = {}
    for _, skillId in ipairs(majorSkills) do
        all[skillId] = true
    end
    for _, skillId in ipairs(minorSkills) do
        if all[skillId] then
            return false, 'skill cannot be both Major and Minor: ' .. skillId
        end
        all[skillId] = true
    end

    if specialization ~= 'combat'
        and specialization ~= 'magic'
        and specialization ~= 'stealth'
    then
        return false, 'specialization must be combat, magic, or stealth'
    end

    local okFavored, errFavored = validateAttributeList(favoredAttributes)
    if not okFavored then
        return false, errFavored
    end

    if className ~= nil then
        if type(className) ~= 'string' or className == '' then
            return false, 'class name must be a non-empty string'
        end
        if #className > 192 then
            return false, 'class name is too long'
        end
    end

    return true
end

local function setClassProfile(majorSkills, minorSkills, specialization, favoredAttributes, applyStartingStats, className)
    local valid, validationError = validateClassProfile(majorSkills, minorSkills, specialization, favoredAttributes, className)
    if not valid then return false, validationError end

    if applyStartingStats == true then
        local okStart, errStart = applyStartingClassStats(
            majorSkills,
            minorSkills,
            favoredAttributes,
            specialization
        )
        if not okStart then
            return false, errStart
        end
    end

    state:set('majorSkills', copyArray(majorSkills))
    state:set('minorSkills', copyArray(minorSkills))
    state:set('favoredAttributes', copyArray(favoredAttributes))
    state:set('specialization', specialization)
    if className ~= nil then state:set('className', className) end
    state:set('classProfileConfirmed', true)

    if DEBUG_LOGGING then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:ClassProfile] Updated | Name: %s | Major: %s | Minor: %s | Favored: %s | Specialization: %s | Starting stats: %s',
            tostring(state:get('className') or ''),
            table.concat(majorSkills, ', '),
            table.concat(minorSkills, ', '),
            table.concat(favoredAttributes, ', '),
            specialization,
            tostring(applyStartingStats == true)
        )) end
    end

    return true
end

local function stageClassProfile(majorSkills, minorSkills, specialization, favoredAttributes, className)
    if isCharGenFinished() or state:get('startingStatsApplied') == true then
        return false, 'class staging is only available during native chargen'
    end
    local valid, validationError = validateClassProfile(majorSkills, minorSkills, specialization, favoredAttributes, className)
    if not valid then return false, validationError end
    local values, calculationError = calculateStartingClassStats(majorSkills, minorSkills, favoredAttributes, specialization)
    if not values then return false, calculationError end

    -- Seed the ordinary save-specific owner from the real draft, never from
    -- the native placeholder class. The independent perk owner retains its
    -- single funding/currency ledger when this draft is confirmed again.
    if state:get('schemaVersion') ~= STATE_SCHEMA_VERSION then
        state:reset({schemaVersion=STATE_SCHEMA_VERSION, characterLevel=1, levelXp=0,
            pendingAttributePoints=0, pendingResourceChoices=0,
            healthInvestments=0, magickaInvestments=0, fatigueInvestments=0,
            highestEverSkills={}, startingStatsApplied=false})
    end
    local resources = startingResourceBasesFromAttributes(values.attributes)
    for resourceId, key in pairs(STARTING_RESOURCE_STATE_KEYS) do
        state:set(key, resources[resourceId])
    end
    state:set('highestEverSkills', values.skills)
    return setClassProfile(majorSkills, minorSkills, specialization, favoredAttributes, false, className)
end

local function finalizeStartingProfileAtPapers()
    -- This uses the existing save-specific progression owner, not an editor
    -- completion flag. Papers may later be removed without closing gameplay.
    if state:get('startingStatsApplied') == true then return true end
    if isCharGenFinished() then
        return false, 'paper-stage starting stats require unfinished native chargen'
    end
    if state:get('schemaVersion') ~= STATE_SCHEMA_VERSION
        or state:get('classProfileConfirmed') ~= true then
        return false, 'confirm the Requiem character profile first'
    end

    -- OnActivate enables Inventory before the papers have been taken. Require
    -- the actual BOOK in the player inventory as well as its native permission.
    local native = I.UI
    if not native or not native.getWindowsForMode or not native.WINDOW then return false end
    local windows = native.getWindowsForMode('Interface') or {}
    if not windows[native.WINDOW.Inventory] then return false end
    local okPaper, count = pcall(function()
        return Actor.inventory(self):countOf('chargen statssheet')
    end)
    if not okPaper or (tonumber(count) or 0) <= 0 then return false end

    local profile = {
        majorSkills = state:getCopy('majorSkills'),
        minorSkills = state:getCopy('minorSkills'),
        specialization = state:get('specialization'),
        favoredAttributes = state:getCopy('favoredAttributes'),
        className = state:get('className'),
    }
    if type(profile.className) ~= 'string' or profile.className == '' then
        return false, 'confirmed class name is missing'
    end
    local valid, validationError = validateClassProfile(profile.majorSkills,
        profile.minorSkills, profile.specialization, profile.favoredAttributes, profile.className)
    if not valid then return false, validationError end
    -- Native stat setters can fail. The commit marker is written at the end
    -- of the shared application, so a partial attempt cannot enable XP/input.
    local ok, applied, err = pcall(applyStartingClassStats, profile.majorSkills,
        profile.minorSkills, profile.favoredAttributes, profile.specialization)
    if not ok then return false, applied end
    return applied, err
end

local function stagedClassSkill(skillId)
    if isGameplayReady() or not initializeState(true) then return nil end
    local profile = getClassProfile()
    local values = calculateStartingClassStats(profile.majorSkills, profile.minorSkills,
        profile.favoredAttributes, profile.specialization)
    return values and values.skills[skillModel.canonical(skillId)] or nil
end

local function setTemporaryChargenClassProfile(majorSkills, minorSkills, specialization, favoredAttributes)
    -- Internal bridge contract only. These counts describe the deterministic
    -- MWScript carrier, not the configurable final class design.
    local okMajor, errMajor = validateSkillList(majorSkills, 3)
    if not okMajor then return false, errMajor end
    local okMinor, errMinor = validateSkillList(minorSkills, 3)
    if not okMinor then return false, errMinor end
    if type(favoredAttributes) ~= 'table' or #favoredAttributes ~= 2 then
        return false, 'temporary chargen carrier expects exactly 2 favored attributes'
    end

    local validAttributes = {}
    for _, id in ipairs(ATTRIBUTE_IDS) do validAttributes[id] = true end
    local seenAttributes = {}
    for i = 1, 2 do
        local id = favoredAttributes[i]
        if type(id) ~= 'string' or not validAttributes[id] then
            return false, 'unknown temporary favored attribute: ' .. tostring(id)
        end
        if seenAttributes[id] then
            return false, 'duplicate temporary favored attribute: ' .. tostring(id)
        end
        seenAttributes[id] = true
    end

    local all = {}
    for _, skillId in ipairs(majorSkills) do all[skillId] = true end
    for _, skillId in ipairs(minorSkills) do
        if all[skillId] then
            return false, 'temporary skill cannot be both Major and Minor: ' .. skillId
        end
        all[skillId] = true
    end
    if specialization ~= 'combat' and specialization ~= 'magic' and specialization ~= 'stealth' then
        return false, 'invalid temporary specialization'
    end

    local okStart, errStart = applyStartingClassStats(
        majorSkills, minorSkills, favoredAttributes, specialization
    )
    if not okStart then return false, errStart end

    state:set('majorSkills', copyArray(majorSkills))
    state:set('minorSkills', copyArray(minorSkills))
    state:set('favoredAttributes', copyArray(favoredAttributes))
    state:set('specialization', specialization)
    state:set('classProfileConfirmed', true)

    if DEBUG_LOGGING then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:ClassProfile] Temporary chargen carrier applied | Major: %s | Minor: %s | Favored: %s | Specialization: %s',
            table.concat(majorSkills, ', '), table.concat(minorSkills, ', '),
            table.concat(favoredAttributes, ', '), specialization
        )) end
    end
    return true
end

local function applyStoredStartingClassStats()
    if not initializeState() then
        return false, 'chargen is not finished'
    end
    local profile = getClassProfile()
    return applyStartingClassStats(
        profile.majorSkills,
        profile.minorSkills,
        profile.favoredAttributes or {},
        profile.specialization
    )
end

local function spendAttributePoints(attributeId, amount)
    amount = math.max(0, math.floor(tonumber(amount) or 0))
    if amount <= 0 then
        return 0
    end

    local getter = Actor.stats.attributes[attributeId]
    if not getter then
        return 0
    end

    local pending =
        math.max(0, math.floor(tonumber(state:get('pendingAttributePoints')) or 0))
    if pending <= 0 then
        return 0
    end

    local stat = getter(self)
    local currentBase = tonumber(stat.base) or 0
    local spendable = math.min(amount, pending)

    if spendable <= 0 then
        return 0
    end

    stat.base = currentBase + spendable
    state:set('pendingAttributePoints', pending - spendable)

    if DEBUG_LOGGING then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:AttributeSpend] %s +%d | %.0f -> %.0f | Pending: %d',
            attributeId,
            spendable,
            currentBase,
            currentBase + spendable,
            pending - spendable
        )) end
    end

    return spendable
end

local function spendResourceChoices(resourceId, amount)
    amount = math.max(0, math.floor(tonumber(amount) or 0))
    if amount <= 0 then
        return 0
    end

    if resourceId ~= 'health'
        and resourceId ~= 'magicka'
        and resourceId ~= 'fatigue'
    then
        return 0
    end

    local pending =
        math.max(0, math.floor(tonumber(state:get('pendingResourceChoices')) or 0))
    local spendable = math.min(amount, pending)
    if spendable <= 0 then
        return 0
    end

    local key = resourceId .. 'Investments'
    local oldInvestments =
        math.max(0, math.floor(tonumber(state:get(key)) or 0))
    state:set(key, oldInvestments + spendable)
    state:set('pendingResourceChoices', pending - spendable)

    lastResourceSignature = nil
    applyResourceFormulas(true)

    if DEBUG_LOGGING then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:ResourceSpend] %s +%d choice(s) = +%.0f max resource | Pending: %d',
            resourceId,
            spendable,
            spendable * RESOURCE_POINTS_PER_INVESTMENT,
            pending - spendable
        )) end
    end

    return spendable
end

local commitReadyCharacterLevel

local function applyLevelRewards(attributes, resources, expectedLevel)
    if not initializeState() or state:get('classProfileConfirmed') ~= true then return false end
    if expectedLevel ~= getCharacterLevel() then return false end
    if type(attributes) ~= 'table' or type(resources) ~= 'table' then return false end
    local pendingAttributes = math.max(0, tonumber(state:get('pendingAttributePoints')) or 0)
    local pendingResources = math.max(0, tonumber(state:get('pendingResourceChoices')) or 0)
    -- Exactly one level per dialog; never accept an accumulated multi-level draft.
    if pendingAttributes ~= ATTRIBUTE_POINTS_PER_LEVEL or pendingResources ~= RESOURCE_CHOICES_PER_LEVEL then return false end
    local limit = balance.leveling.maxAttributeIncreasePerLevel
    local allowed = {}; for _, id in ipairs(ATTRIBUTE_IDS) do allowed[id] = true end
    local function validate(values, keys, maximum)
        local total = 0
        for id, amount in pairs(values) do
            if not keys[id] or type(amount) ~= 'number' or amount ~= amount
                or amount < 0 or amount > maximum or amount ~= math.floor(amount) then return nil end
            total = total + amount
        end
        return total
    end
    if validate(attributes, allowed, limit) ~= pendingAttributes
        or validate(resources, {health=true,magicka=true,fatigue=true}, pendingResources) ~= pendingResources then
        return false
    end
    -- Validate the entire draft before any spend; stale/incomplete drafts do
    -- not partly consume a reward. All permanent writes remain in this owner.
    for id, amount in pairs(attributes) do
        if amount > 0 and (not Actor.stats.attributes[id] or not Actor.stats.attributes[id](self)) then return false end
    end
    for id, amount in pairs(attributes) do spendAttributePoints(id, amount) end
    for id, amount in pairs(resources) do spendResourceChoices(id, amount) end
    -- A pending reward already came through sleep (or explicit debug commit).
    -- Continue that sequence one level at a time; XP readiness alone never
    -- enters here. Current save/load preserves its pending transaction.
    commitReadyCharacterLevel()
    return true
end

commitReadyCharacterLevel = function()
    initializeState()

    local level = getCharacterLevel()
    local levelXp = tonumber(state:get('levelXp')) or 0.0
    local required = levelXpRequirement(level)

    if levelXp + 1e-9 < required then
        if DEBUG_LOGGING then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:SleepLevelUp] Commit ignored: Level %d is not ready | LevelXP %.2f / %.2f',
                level,
                levelXp,
                required
            )) end
        end
        return false
    end

    -- Never stack a second unspent reward transaction on top of the current
    -- one. Confirming it may commit the next ready level in the same sequence.
    local pendingAttributes = math.max(
        0,
        math.floor(
            tonumber(state:get('pendingAttributePoints')) or 0
        )
    )
    local pendingResources = math.max(
        0,
        math.floor(
            tonumber(state:get('pendingResourceChoices')) or 0
        )
    )
    if pendingAttributes > 0 or pendingResources > 0 then
        if DEBUG_LOGGING then
            if requiemDebugEnabled() then print(string.format(
                '[Requiem:SleepLevelUp] Commit blocked by unspent rewards | Pending Attr: %d | Pending Resource: %d',
                pendingAttributes,
                pendingResources
            )) end
        end
        return false
    end

    local perkPoints = math.max(0, math.floor(balance.leveling.perkPointsPerLevel))
    if perkPoints > 0 then
        local owner = I.RequiemPerks
        if not owner or type(owner.grantPerkPoints) ~= 'function' then return false end
        -- One synchronous commit, using the existing currency owner. Reloading,
        -- opening the window and allocating the reward never grant points again.
        owner.grantPerkPoints(perkPoints, 'character level ' .. tostring(level + 1))
    end

    local oldLevel = level
    levelXp = levelXp - required
    level = level + 1

    state:set('levelXp', levelXp)
    state:set(
        'pendingAttributePoints',
        ATTRIBUTE_POINTS_PER_LEVEL
    )
    state:set(
        'pendingResourceChoices',
        RESOURCE_CHOICES_PER_LEVEL
    )

    setCharacterLevel(level)
    clearVanillaLevelContributions()

    -- The native LevelUp implementation is being overridden by our UI.
    -- Re-seed its progress bridge from the carried LevelXP for the *new*
    -- level. onUpdate will keep it authoritative afterwards.
    local newRequired = levelXpRequirement(level)
    local readyAgain = levelXp + 1e-9 >= newRequired
    Actor.stats.level(self).progress = readyAgain and 10 or math.max(
        0,
        math.min(
            9,
            math.floor(
                clamp(
                    (levelXp / newRequired) * 10.0,
                    0.0,
                    9.999999
                )
            )
        )
    )
    lastDisplayedLevelProgress = nil

    if DEBUG_LOGGING then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:SleepLevelUp] COMMIT | Character Level %d -> %d | Spent %.2f LevelXP | Carry %.2f / %.2f | Awarded Attr: %d | Resource: %d | ReadyAgain: %s',
            oldLevel,
            level,
            required,
            levelXp,
            newRequired,
            math.max(
                0,
                math.floor(
                    tonumber(state:get('pendingAttributePoints')) or 0
                )
            ),
            RESOURCE_CHOICES_PER_LEVEL,
            tostring(readyAgain)
        )) end
    end

    return true
end

local function getStateSnapshot()
    if not initializeState(true) then
        return nil
    end

    local profile = getClassProfile()
    local health, magicka, fatigue = resourceTargets()
    local level = getCharacterLevel()
    local levelXp = tonumber(state:get('levelXp')) or 0.0

    return {
        schemaVersion = STATE_SCHEMA_VERSION,
        characterLevel = level,
        levelXp = levelXp,
        levelXpRequired = levelXpRequirement(level),
        levelReady =
            levelXp + 1e-9 >= levelXpRequirement(level),

        pendingAttributePoints =
            tonumber(state:get('pendingAttributePoints')) or 0,
        pendingResourceChoices =
            tonumber(state:get('pendingResourceChoices')) or 0,

        healthInvestments = getInvestment('health'),
        magickaInvestments = getInvestment('magicka'),
        fatigueInvestments = getInvestment('fatigue'),

        maxHealthBase = health,
        maxMagickaBase = magicka,
        maxFatigueBase = fatigue,

        majorSkills = copyArray(profile.majorSkills),
        minorSkills = copyArray(profile.minorSkills),
        favoredAttributes = copyArray(profile.favoredAttributes or {}),
        specialization = profile.specialization,
        className = profile.className,
        classProfileConfirmed = state:get('classProfileConfirmed') == true,
        startingStatsApplied = state:get('startingStatsApplied') == true,

        bookSkillXp = BOOK_SKILL_XP,
        skillCap = SKILL_CAP,
    }
end

local function getSkillProgress(skillId)
    skillId = skillModel.canonical(skillId)
    if not skillId or not skillModel.isActive(skillId) then return nil end

    local base, normalized = stagedClassSkill(skillId), 0
    if base ~= nil then
        -- A staged class has no earned progression until its native commit.
    elseif skillModel.isVirtual(skillId) then
        local data = getVirtualSkillData(skillId)
        if not data then return nil end
        base = tonumber(data.base) or 0
        normalized = clamp(tonumber(data.progress) or 0.0, 0.0, 1.0)
    else
        local stat = getSkillStat(skillId)
        if not stat then return nil end
        base = tonumber(stat.base) or 0
        normalized = clamp(tonumber(stat.progress) or 0.0, 0.0, 1.0)
    end

    local requirement = skillXpRequirement(base)
    local multiplier, category, classSpec, skillSpec =
        getLearningMultiplier(skillId)

    return {
        skillId = skillId,
        base = base,
        progress = normalized,
        skillXp = normalized * requirement,
        skillXpRequired = requirement,
        learningMultiplier = multiplier,
        category = category,
        classSpecialization = classSpec,
        skillSpecialization = skillSpec,
        highestEver =
            (state:getCopy('highestEverSkills') or {})[skillId],
    }
end

local function onConvertedContactSkillUse(data)
    if not initializeState() then
        return
    end

    if type(data) ~= 'table' then
        return
    end

    local sourceSkillId = data.skillId
    local skillId = skillModel.canonical(sourceSkillId)
    local scale = tonumber(data.scale) or 0.0

    if type(skillId) ~= 'string'
        or not skillModel.isActive(skillId)
        or scale <= 0
    then
        return
    end

    local currentBase = tonumber(getBaseSkill(skillId)) or 0
    if currentBase >= SKILL_CAP then return end

    if DEBUG_LOGGING then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:ConvertedSkillXP] Received | Skill: %s | Source: %s | Outcome: %s | Scale x%.2f',
            skillId,
            tostring(data.source or 'unknown'),
            tostring(data.outcome or 'unknown'),
            scale
        )) end
    end

    if skillModel.isVirtual(skillId) then
        local multiplier = getLearningMultiplier(skillId)
        applyVirtualSkillXp(skillId, scale * multiplier, data.source or 'converted-contact')
        return
    end

    I.SkillProgression.skillUsed(skillId, {
        useType =
            I.SkillProgression.SKILL_USE_TYPES.Weapon_SuccessfulHit,
        scale = scale,
        requiemConvertedContact = true,
        requiemContactScale = scale,
        requiemContactOutcome = data.outcome,
        requiemContactSource = data.source,
    })
end

local function resetRuntimeFlags()
    initializedThisContext = false
    lastResourceSignature = nil
    lastDisplayedLevelProgress = nil
    applyingDirectSkillXp = false
end

local function onInit()
    -- A genuinely new game must never import persistent player_storage.bin.
    loadedFromSave = false
    stateData = {}
    resetRuntimeFlags()
    if DEBUG_LOGGING then
        if requiemDebugEnabled() then print('[Requiem:SaveState] New game context: fresh progression state') end
    end
end

local function onLoad(savedData)
    loadedFromSave = true
    resetRuntimeFlags()

    if type(savedData) == 'table' and type(savedData.levelingState) == 'table' then
        stateData = deepCopy(savedData.levelingState)
        if DEBUG_LOGGING then
            if requiemDebugEnabled() then print('[Requiem:SaveState] Loaded save-specific progression state') end
        end
        return
    end

    -- Migration path for v0.19/v0.20a saves, which stored progression in
    -- player_storage.bin rather than in the save. This import is NEVER used by
    -- onInit/new-game contexts.
    local legacy = legacyState:asTable()
    if type(legacy) == 'table' and legacy.schemaVersion ~= nil then
        stateData = deepCopy(legacy)
        if DEBUG_LOGGING then
            if requiemDebugEnabled() then print('[Requiem:SaveState] Migrated legacy persistent progression state into this save') end
        end
    else
        stateData = {}
    end
end

local function onSave()
    return {
        levelingState = deepCopy(stateData),
    }
end

local function onUpdate(_dt)
    passiveSyncElapsed = passiveSyncElapsed + math.max(0.0, tonumber(_dt) or 0.0)
    if passiveSyncElapsed < PASSIVE_SYNC_INTERVAL then
        return
    end
    passiveSyncElapsed = 0.0

    if not initializeState() then
        return
    end

    -- Engine level is display/world truth; our stored level is progression truth.
    local desiredLevel = getCharacterLevel()
    if math.floor(Actor.stats.level(self).current) ~= desiredLevel then
        Actor.stats.level(self).current = desiredLevel
    end

    -- Keep the native x/10 progress synchronized with Requiem
    -- LevelXP. In v0.19 the value 10 is intentional: it is the bridge that
    -- lets OpenMW's normal sleep/rest flow request its LevelUp UI.
    syncDisplayedLevelProgress(false)

    -- If attributes/race/resource investments changed, refresh Max Resources.
    applyResourceFormulas(false)
end

if I.SkillProgression
    and I.SkillProgression.addSkillUsedHandler
    and I.SkillProgression.addSkillLevelUpHandler
then
    -- Requiem's combat script is listed before this player-only script.
    -- Its Unarmored suppression handler therefore gets first refusal on vanilla
    -- Unarmored hit progression; explicit Evasion XP continues into this handler.
    I.SkillProgression.addSkillUsedHandler(onSkillUsed)
    I.SkillProgression.addSkillLevelUpHandler(onSkillLevelUp)
end

local function debugSetSkillBase(skillId, targetBase)
    -- Developer-only setter. The caller/bootstrap owns the enable toggle.
    -- Do not add a second hidden testBootstrap gate here: v0.70 proved that
    -- duplicating the toggle can silently leave virtual skills at their real
    -- value while a test setup claims to have raised them.
    if not initializeState() then
        return false, 'chargen is not finished'
    end

    skillId = skillModel.canonical(skillId)
    if not skillId then return false, 'unknown skill' end

    local target = math.max(0, math.min(SKILL_CAP, math.floor(tonumber(targetBase) or 0)))
    local current = math.floor(tonumber(getBaseSkill(skillId)) or 0)
    if current >= target then
        return true, current
    end

    if skillModel.isVirtual(skillId) then
        setVirtualSkillData(skillId, target, 0.0)
    else
        local stat = getSkillStat(skillId)
        if not stat then return false, 'skill stat unavailable' end
        stat.base = target
        stat.progress = 0.0
    end

    -- This is test setup, not progression. Seed the historical maximum to the
    -- injected value so the next real skill increase does not retroactively
    -- award Character Level XP for the debug jump.
    local highest = getHighestEverSkills()
    highest[skillId] = math.max(math.floor(tonumber(highest[skillId]) or 0), target)
    saveHighestEverSkills(highest)

    if DEBUG_LOGGING then
        if requiemDebugEnabled() then print(string.format(
            '[Requiem:PerkTestBootstrap] DEBUG SKILL FLOOR | %s %d -> %d | historical max seeded | no level XP',
            tostring(skillId), current, target
        )) end
    end
    return true, target
end

local function debugAddLevelXp(amount)
    -- Explicit console helper, independent of the historical-skill DEBUG flag.
    -- No argument fills the current level bar; it never commits a level itself.
    if not initializeState() then return false, 'chargen is not finished' end
    if state:get('classProfileConfirmed') ~= true then
        return false, 'confirm the Requiem character profile first'
    end

    local current = tonumber(state:get('levelXp')) or 0
    local required = levelXpRequirement(getCharacterLevel())
    if amount == nil then amount = math.max(0, required - current) end
    amount = tonumber(amount)
    if not amount or amount ~= amount or amount < 0 or amount == math.huge
        or current + amount == math.huge then
        return false, 'XP must be a finite non-negative number'
    end

    awardLevelXp(amount, 'debug-console')
    syncDisplayedLevelProgress(true)
    return true, amount, tonumber(state:get('levelXp')) or 0, required
end

local interface = {
    version = 13,

    isGameplayReady = isGameplayReady,
    getTrainingStatus = getTrainingStatus,
    getState = getStateSnapshot,
    getResourceBreakdown = function()
        if not initializeState() then return nil end
        return getResourceBreakdown()
    end,
    getSkillProgress = getSkillProgress,
    getEngineClassProfile = function()
        -- Reading the engine class itself does not require Requiem state.
        local profile = getDefaultClassProfile()
        return {
            majorSkills = copyArray(profile.majorSkills),
            minorSkills = copyArray(profile.minorSkills),
            favoredAttributes = copyArray(profile.favoredAttributes or {}),
            specialization = profile.specialization,
            className = profile.className,
            source = profile.source,
        }
    end,

    getSkillBase = function(skillId)
        if not initializeState(true) then return nil end
        local staged = stagedClassSkill(skillId)
        if staged ~= nil then return staged end
        return getBaseSkill(skillId)
    end,
    getAvailableSkills = function()
        local out = {}
        for _, def in ipairs(skillModel.activeDefinitions(l10n)) do
            out[#out + 1] = deepCopy(def)
        end
        return out
    end,

    addSkillXp = function(skillId, amount)
        if not initializeState() then return false end
        applyFixedSkillXp(skillId, amount, 'interface')
        return true
    end,

    -- Gameplay-use XP goes through the class/specialization learning multiplier.
    -- Fixed rewards such as crafting continue to use addSkillXp() above.
    addSkillUseXp = function(skillId, rawAmount, sourceName)
        if not initializeState() then return false end
        local canonicalSkill = skillModel.canonical(skillId)
        if not canonicalSkill or not skillModel.isActive(canonicalSkill) then
            return false
        end
        local amount = math.max(0.0, tonumber(rawAmount) or 0.0)
        if amount <= 0.0 then return true, 0.0 end
        local multiplier, category = getLearningMultiplier(canonicalSkill)
        local awarded = amount * multiplier
        applyFixedSkillXp(
            canonicalSkill,
            awarded,
            sourceName or 'gameplay-use'
        )
        return true, awarded, category, multiplier
    end,

    debugSetSkillBase = debugSetSkillBase,
    debugAddLevelXp = debugAddLevelXp,
    applyLevelRewards = applyLevelRewards,

    spendAttributePoints = function(attributeId, amount)
        if not initializeState() then return 0 end
        return spendAttributePoints(attributeId, amount)
    end,

    spendResourceChoices = function(resourceId, amount)
        if not initializeState() then return 0 end
        return spendResourceChoices(resourceId, amount)
    end,

    -- Read-only and available during unfinished native chargen; drafts may be partial.
    previewClassProfile = previewClassProfile,
    previewRaceProfile = previewRaceProfile,

    -- Confirm the native-stage draft for tutorial menus without changing the
    -- actor, then commit it exactly once when the player actually takes papers.
    stageClassProfile = stageClassProfile,
    finalizeStartingProfileAtPapers = finalizeStartingProfileAtPapers,

    setClassProfile = function(majorSkills, minorSkills, specialization, favoredAttributes, applyStartingStats, className)
        if not initializeState() then return false, 'chargen is not finished' end
        return setClassProfile(majorSkills, minorSkills, specialization, favoredAttributes, applyStartingStats, className)
    end,
    setTemporaryChargenClassProfile = function(majorSkills, minorSkills, specialization, favoredAttributes)
        -- Legacy compatibility hook. Native-first chargen no longer calls it.
        if not initializeState() then return false, 'chargen is not finished' end
        return setTemporaryChargenClassProfile(majorSkills, minorSkills, specialization, favoredAttributes)
    end,

    applyStoredStartingStats = function()
        return applyStoredStartingClassStats()
    end,

    getLevelXpRequirement = levelXpRequirement,
    getSkillXpRequirement = skillXpRequirement,

    commitReadyCharacterLevel = function()
        if not initializeState() then return false end
        return commitReadyCharacterLevel()
    end,
}

return {
    interfaceName = 'RequiemLeveling',
    interface = interface,
    engineHandlers = {
        onInit = onInit,
        onLoad = onLoad,
        onSave = onSave,
        onUpdate = onUpdate,
    },
    eventHandlers = {
        [CONVERTED_CONTACT_SKILL_EVENT] =
            onConvertedContactSkillUse,
    },
}
