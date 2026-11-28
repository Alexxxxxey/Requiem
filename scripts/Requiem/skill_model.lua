-- Morrowind Requiem v0.92s
-- Canonical Requiem skill model.
--
-- Native OpenMW skill records remain present for engine compatibility, but
-- Requiem no longer treats every native record as a player-facing/progressing
-- skill. Armor and melee weapon disciplines are consolidated into virtual
-- Requiem skills. Hand-to-Hand remains a combat method, not a progressing skill.

local core = require('openmw.core')
local types = require('openmw.types')

local Weapon = types.Weapon
local M = {}
local specializationOverrides = { alchemy = 'stealth', marksman = 'combat' }

M.virtual = {
    evasion = {
        id = 'evasion',
        nameKey = 'SkillEvasionName',
        descriptionKey = 'SkillEvasionDescription',
        specialization = 'stealth',
        attribute = 'agility',
        migrationSources = { 'lightarmor', 'unarmored' },
        mirrorSources = { 'lightarmor', 'unarmored' },
    },
    armor = {
        id = 'armor',
        nameKey = 'SkillArmorName',
        descriptionKey = 'SkillArmorDescription',
        specialization = 'combat',
        attribute = 'endurance',
        migrationSources = { 'mediumarmor', 'heavyarmor' },
        mirrorSources = { 'mediumarmor', 'heavyarmor' },
    },
    onehanded = {
        id = 'onehanded',
        nameKey = 'SkillOneHandedName',
        descriptionKey = 'SkillOneHandedDescription',
        specialization = 'combat',
        attribute = 'strength',
        -- Historical native skills mix handedness. Migration deliberately uses
        -- the best matching legacy value so old test saves never lose training.
        migrationSources = { 'shortblade', 'longblade', 'axe', 'bluntweapon' },
        mirrorSources = {},
    },
    twohanded = {
        id = 'twohanded',
        nameKey = 'SkillTwoHandedName',
        descriptionKey = 'SkillTwoHandedDescription',
        specialization = 'combat',
        attribute = 'strength',
        migrationSources = { 'longblade', 'axe', 'bluntweapon', 'spear' },
        mirrorSources = {},
    },
    pickpocket = {
        id = 'pickpocket',
        nameKey = 'SkillPickpocketName',
        descriptionKey = 'SkillPickpocketDescription',
        specialization = 'stealth',
        attribute = 'agility',
        -- No vanilla source skill exists. Existing saves start at the same
        -- Requiem baseline as a freshly created character.
        migrationSources = {},
        mirrorSources = {},
        migrationBase = 5,
    },
}

-- Deterministic legacy mappings. Mixed-handedness weapon skills are handled by
-- weapon type at runtime and therefore intentionally do not live here.
M.legacyToCanonical = {
    -- v0.68f: Athletics/Acrobatics remain native engine records only for
    -- compatibility with legacy content/magic. They are not active Requiem
    -- skills and their native SkillUse events never award progression.
    athletics = false,
    acrobatics = false,
    lightarmor = 'evasion',
    unarmored = 'evasion',
    mediumarmor = 'armor',
    heavyarmor = 'armor',
    handtohand = false,
    -- v0.92s: Mercantile is no longer a Requiem skill. Legacy content that
    -- names it is canonicalized to Speechcraft for profile/book/trainer compatibility.
    mercantile = 'speechcraft',
}

local legacyMeleeSkills = {
    shortblade = true,
    longblade = true,
    axe = true,
    bluntweapon = true,
    spear = true,
}

-- Used only when an old class/trainer/book names a family rather than a concrete
-- weapon instance. Combat XP never uses this approximation: it resolves actual
-- handedness from Weapon.TYPE.
local legacyProfileCandidates = {
    -- Existing saves/classes that used the retired physical skills receive a
    -- coherent one-time profile migration. Acrobatics prefers Evasion.
    -- Athletics prefers Evasion, then Armor if Evasion was already consumed.
    acrobatics = { 'evasion' },
    athletics = { 'evasion', 'armor' },
    mercantile = { 'speechcraft' },
    shortblade = { 'onehanded' },
    longblade = { 'onehanded', 'twohanded' },
    axe = { 'twohanded', 'onehanded' },
    bluntweapon = { 'twohanded', 'onehanded' },
    spear = { 'twohanded' },
}

local skillByWeaponType = {
    [Weapon.TYPE.MarksmanBow] = 'marksman',
    [Weapon.TYPE.MarksmanCrossbow] = 'marksman',
    [Weapon.TYPE.MarksmanThrown] = 'marksman',
}
for _, specialization in pairs(require('scripts.Requiem.weapon_specializations').all()) do
    skillByWeaponType[specialization.weaponType] = specialization.skill
end

local displayNameKeys = {
    armorer = 'SkillSmithingName',
}

local displayDescriptionKeys = {
    armorer = 'SkillSmithingDescription',
    block = 'SkillBlockDescription',
    marksman = 'SkillMarksmanDescription',
    enchant = 'SkillEnchantDescription',
    alchemy = 'SkillAlchemyDescription',
    destruction = 'SkillDestructionDescription',
    alteration = 'SkillAlterationDescription',
    illusion = 'SkillIllusionDescription',
    conjuration = 'SkillConjurationDescription',
    mysticism = 'SkillMysticismDescription',
    restoration = 'SkillRestorationDescription',
    security = 'SkillSecurityDescription',
    sneak = 'SkillSneakDescription',
    speechcraft = 'SkillSpeechcraftDescription',
}

local function lower(skillId)
    return type(skillId) == 'string' and string.lower(skillId) or skillId
end

function M.canonical(skillId)
    skillId = lower(skillId)
    local mapped = M.legacyToCanonical[skillId]
    if mapped == false then return nil end
    return mapped or skillId
end

function M.profileCandidates(skillId)
    skillId = lower(skillId)
    local candidates = legacyProfileCandidates[skillId]
    if candidates then
        local out = {}
        for i, id in ipairs(candidates) do out[i] = id end
        return out
    end
    local canonical = M.canonical(skillId)
    return canonical and { canonical } or {}
end

function M.profileCanonical(skillId)
    local candidates = M.profileCandidates(skillId)
    return candidates[1]
end

function M.legacyTrainingCandidates(skillId)
    return M.profileCandidates(skillId)
end

function M.legacyTrainingTarget(skillId)
    local candidates = M.legacyTrainingCandidates(skillId)
    return candidates[1]
end

function M.isLegacyMelee(skillId)
    return legacyMeleeSkills[lower(skillId)] == true
end

function M.weaponSkillForType(weaponType)
    return skillByWeaponType[weaponType]
end

function M.weaponSkillForRecord(record)
    return record and M.weaponSkillForType(record.type) or nil
end

function M.isVirtual(skillId)
    return type(skillId) == 'string' and M.virtual[string.lower(skillId)] ~= nil
end

function M.hasDisplayOverride(skillId)
    skillId = M.canonical(skillId)
    if not skillId then return false end
    return M.virtual[skillId] ~= nil or displayNameKeys[skillId] ~= nil or displayDescriptionKeys[skillId] ~= nil
end

function M.hasCustomDisplayName(skillId)
    skillId=M.canonical(skillId)
    return skillId~=nil and (M.virtual[skillId]~=nil or displayNameKeys[skillId]~=nil)
end

function M.isLegacy(skillId)
    skillId = lower(skillId)
    return M.legacyToCanonical[skillId] ~= nil or legacyMeleeSkills[skillId] == true
end

function M.isDisabledNative(skillId)
    return M.isLegacy(skillId)
end

function M.getDefinition(skillId)
    skillId = M.canonical(skillId)
    if not skillId then return nil end
    local custom = M.virtual[skillId]
    if custom then return custom end
    local record = core.stats.Skill.records[skillId]
    if not record then return nil end
    return {
        id = record.id,
        specialization = specializationOverrides[skillId] or record.specialization,
        attribute = record.attribute,
        native = true,
        record = record,
    }
end

function M.isActive(skillId)
    local canonical = M.canonical(skillId)
    if not canonical then return false end
    if M.virtual[canonical] then return true end
    return core.stats.Skill.records[canonical] ~= nil
        and not M.isDisabledNative(canonical)
end

function M.activeIds()
    local out = {}
    for _, record in ipairs(core.stats.Skill.records) do
        if not M.isDisabledNative(record.id) then
            out[#out + 1] = record.id
        end
    end
    for id in pairs(M.virtual) do out[#out + 1] = id end
    table.sort(out)
    return out
end

function M.displayName(skillId, l10n)
    skillId = M.canonical(skillId)
    if not skillId then return '-' end
    local custom = M.virtual[skillId]
    if custom then
        return l10n and l10n(custom.nameKey) or skillId
    end
    local key = displayNameKeys[skillId]
    if key and l10n then return l10n(key) end
    local record = core.stats.Skill.records[skillId]
    return record and (record.name or record.id) or tostring(skillId)
end

function M.displayDescription(skillId, l10n)
    skillId = M.canonical(skillId)
    if not skillId then return '' end
    local custom = M.virtual[skillId]
    if custom then
        return l10n and l10n(custom.descriptionKey) or ''
    end
    local key = displayDescriptionKeys[skillId]
    if key and l10n then return l10n(key) end
    local record = core.stats.Skill.records[skillId]
    return record and (record.description or '') or ''
end

function M.activeDefinitions(l10n)
    local out = {}
    for _, id in ipairs(M.activeIds()) do
        local def = M.getDefinition(id)
        if def then
            out[#out + 1] = {
                id = id,
                name = M.displayName(id, l10n),
                description = M.displayDescription(id, l10n),
                specialization = def.specialization,
                attribute = def.attribute,
                virtual = M.isVirtual(id),
            }
        end
    end
    return out
end

function M.migrationSources(skillId)
    local def = M.virtual[M.canonical(skillId) or '']
    if not def then return nil end
    local out = {}
    for i, id in ipairs(def.migrationSources or {}) do out[i] = id end
    return out
end

function M.mirrorSources(skillId)
    local def = M.virtual[M.canonical(skillId) or '']
    if not def then return nil end
    local out = {}
    for i, id in ipairs(def.mirrorSources or {}) do out[i] = id end
    return out
end

-- Backward-compatible helper name for older internal call sites. New code should
-- choose migrationSources() or mirrorSources() explicitly.
function M.nativeSources(skillId)
    return M.migrationSources(skillId)
end

return M
