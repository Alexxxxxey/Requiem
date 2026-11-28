-- Morrowind Requiem v0.47n
-- Shared armor-class resolver.
--
-- OpenMW 0.51 Combat.getArmorSkill expects a live Armor object in several
-- engine/UI paths. Crafting previews only have an ArmorRecord / record ID, so
-- record-only callers need the vanilla implicit weight-class calculation.

local core = require('openmw.core')
local I = require('openmw.interfaces')
local types = require('openmw.types')
local equipmentStats = require('scripts.Requiem.equipment_stats')

local Armor = types.Armor

local FALLBACK_GMST = {
    iHelmWeight = 5.0,
    iPauldronWeight = 10.0,
    iCuirassWeight = 30.0,
    iGauntletWeight = 5.0,
    iGreavesWeight = 15.0,
    iBootsWeight = 20.0,
    iShieldWeight = 15.0,
    fLightMaxMod = 0.60,
    fMedMaxMod = 0.90,
}

local BASE_WEIGHT_GMST_BY_TYPE = {
    [Armor.TYPE.Helmet] = 'iHelmWeight',
    [Armor.TYPE.Cuirass] = 'iCuirassWeight',
    [Armor.TYPE.LPauldron] = 'iPauldronWeight',
    [Armor.TYPE.RPauldron] = 'iPauldronWeight',
    [Armor.TYPE.LGauntlet] = 'iGauntletWeight',
    [Armor.TYPE.RGauntlet] = 'iGauntletWeight',
    [Armor.TYPE.LBracer] = 'iGauntletWeight',
    [Armor.TYPE.RBracer] = 'iGauntletWeight',
    [Armor.TYPE.Greaves] = 'iGreavesWeight',
    [Armor.TYPE.Boots] = 'iBootsWeight',
    [Armor.TYPE.Shield] = 'iShieldWeight',
}

local function number(value, fallback)
    value = tonumber(value)
    if value == nil then return fallback or 0.0 end
    return value
end

local function gmst(id)
    return number(core.getGMST(id), FALLBACK_GMST[id])
end

local function validSkillId(skillId)
    return skillId == 'lightarmor'
        or skillId == 'mediumarmor'
        or skillId == 'heavyarmor'
        or skillId == 'unarmored'
end

local function resolveRecord(itemOrRecordId)
    if not itemOrRecordId then return nil end

    local candidate = itemOrRecordId
    local okId, id = pcall(function() return candidate.id end)
    if okId and id then
        candidate = id
    end

    local ok, record = pcall(Armor.record, candidate)
    if not ok then return nil end
    return record
end

local function weightClass(weight, baseWeight)
    local lightMax = baseWeight * gmst('fLightMaxMod')
    local mediumMax = baseWeight * gmst('fMedMaxMod')

    if weight <= lightMax then
        return 'lightarmor'
    elseif weight <= mediumMax then
        return 'mediumarmor'
    end
    return 'heavyarmor'
end

local function getSkillIdFromRecord(recordOrRecordId)
    local explicitSkill = equipmentStats.getArmorSkillOverride(recordOrRecordId)
    if explicitSkill then return explicitSkill end

    local record = resolveRecord(recordOrRecordId)
    local gmstId = record and BASE_WEIGHT_GMST_BY_TYPE[record.type]
    if not gmstId then return nil end
    return weightClass(math.max(0.0, number(record.weight, 0.0)), gmst(gmstId))
end

-- OpenMW's inventory sounds use the native piece weight, including the
-- engine's rounding tolerance, independently of Requiem's gameplay class.
local function nativeSoundClass(record)
    local gmstId = BASE_WEIGHT_GMST_BY_TYPE[record.type]
    if not gmstId then return 'heavyarmor' end
    return weightClass(record.weight - 0.0005, math.floor(gmst(gmstId)))
end

local function getSkillId(itemOrRecordId)
    if not itemOrRecordId then return nil end

    -- Prefer the engine/interface answer for a live item. This preserves any
    -- external getArmorSkill override and keeps equipped gameplay untouched.
    local okInstance, isInstance = pcall(Armor.objectIsInstance, itemOrRecordId)
    if okInstance and isInstance and I.Combat and I.Combat.getArmorSkill then
        local okSkill, skillId = pcall(I.Combat.getArmorSkill, itemOrRecordId)
        if okSkill and validSkillId(skillId) then
            return skillId
        end
    end

    -- Record-only preview path for OpenMW 0.51.
    return getSkillIdFromRecord(itemOrRecordId)
end

return {
    nativeSoundClass = nativeSoundClass,
    resolveRecord = resolveRecord,
    getSkillId = getSkillId,
    getSkillIdFromRecord = getSkillIdFromRecord,
}
