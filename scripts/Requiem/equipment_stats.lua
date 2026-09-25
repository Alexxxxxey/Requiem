-- Morrowind Requiem v0.96z81dr
-- One authoritative resolver for weapon/armor metadata.
-- Runtime systems ask this module; only this module knows the equipment DB.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local types = require('openmw.types')
local database = require('scripts.Requiem.equipment_database')
local catalog = require('scripts.Requiem.equipment_catalog')
local staticClassification = require('scripts.Requiem.equipment_static_classification')
local supportManifest = require('scripts.Requiem.equipment_set_manifest')
local physicalMaterial = require('scripts.Requiem.equipment_physical_material')
local armorBalance = require('scripts.Requiem.equipment_armor_balance')
local armorEconomyBalance = require('scripts.Requiem.equipment_armor_economy_balance')
local weaponBladeBalance = require('scripts.Requiem.equipment_weapon_blade_balance')
local weaponProfileBalance = require('scripts.Requiem.equipment_weapon_profile_balance')
local weaponEconomyBalance = require('scripts.Requiem.equipment_weapon_economy_balance')
local weaponUniqueBalance = require('scripts.Requiem.equipment_weapon_unique_balance')
local upgradeCache = require('scripts.Requiem.smithing_upgrade_cache')
local boundEquipment = require('scripts.Requiem.bound_equipment')

local Weapon = types.Weapon
local Armor = types.Armor

local M = {}
local resolvedEntryCache = {}
local unknownLogged = {}

local function lower(value)
    return string.lower(tostring(value or ''))
end

local function shallowCopy(src)
    local out = {}
    for k, v in pairs(src or {}) do out[k] = v end
    return out
end

local function merge(base, overlay)
    local out = shallowCopy(base)
    for k, v in pairs(overlay or {}) do
        if k ~= 'inherits' then out[k] = v end
    end
    return out
end

local function rawCatalogEntry(recordId)
    local items = catalog.items or {}
    local raw = items[recordId]
    if not raw and string.sub(recordId, -2) == '_x' then
        raw = items[string.sub(recordId, 1, -3)]
    end
    return raw
end

local function rawStaticClassificationEntry(recordId)
    local items = staticClassification.items or {}
    local raw = items[recordId]
    if not raw and string.sub(recordId, -2) == '_x' then
        raw = items[string.sub(recordId, 1, -3)]
    end
    return raw
end

local function rawOverrideEntry(recordId)
    local items = database.items or {}
    local raw = items[recordId]
    if not raw and string.sub(recordId, -2) == '_x' then
        raw = items[string.sub(recordId, 1, -3)]
    end
    return raw
end

local function rawSupportEntry(recordId)
    local items = supportManifest.items or {}
    local raw = items[recordId]
    if not raw and string.sub(recordId, -2) == '_x' then
        raw = items[string.sub(recordId, 1, -3)]
    end
    return raw
end

local function rawWeaponBladeBalanceEntry(recordId)
    local items = weaponBladeBalance.items or {}
    local raw = items[recordId]
    if not raw and string.sub(recordId, -2) == '_x' then
        raw = items[string.sub(recordId, 1, -3)]
    end
    return raw
end

local function rawWeaponProfileBalanceEntry(recordId)
    local items = weaponProfileBalance.items or {}
    local raw = items[recordId]
    if not raw and string.sub(recordId, -2) == '_x' then
        raw = items[string.sub(recordId, 1, -3)]
    end
    return raw
end

local function rawWeaponEconomyBalanceEntry(recordId)
    local items = weaponEconomyBalance.items or {}
    local raw = items[recordId]
    if not raw and string.sub(recordId, -2) == '_x' then
        raw = items[string.sub(recordId, 1, -3)]
    end
    return raw
end

local function rawPhysicalMaterialEntry(recordId)
    local items = physicalMaterial.items or {}
    local raw = items[recordId]
    if not raw and string.sub(recordId, -2) == '_x' then
        raw = items[string.sub(recordId, 1, -3)]
    end
    return raw
end

local function rawWeaponUniqueBalanceEntry(recordId)
    local items = weaponUniqueBalance.items or {}
    local raw = items[recordId]
    if not raw and string.sub(recordId, -2) == '_x' then
        raw = items[string.sub(recordId, 1, -3)]
    end
    return raw
end

local function rawArmorBalanceEntry(recordId)
    local items = armorBalance.items or {}
    local raw = items[recordId]
    if not raw and string.sub(recordId, -2) == '_x' then
        raw = items[string.sub(recordId, 1, -3)]
    end
    return raw
end

local function rawArmorEconomyBalanceEntry(recordId)
    local items = armorEconomyBalance.items or {}
    local raw = items[recordId]
    if not raw and string.sub(recordId, -2) == '_x' then
        raw = items[string.sub(recordId, 1, -3)]
    end
    return raw
end

local function resolveEntryById(recordId, depth)
    recordId = lower(recordId)
    if recordId == '' then return nil end

    if resolvedEntryCache[recordId] ~= nil then
        local cached = resolvedEntryCache[recordId]
        return cached ~= false and cached or nil
    end

    local catalogEntry = rawCatalogEntry(recordId)
    local staticEntry = rawStaticClassificationEntry(recordId)
    local overrideEntry = rawOverrideEntry(recordId)
    local supportEntry = rawSupportEntry(recordId)
    local physicalEntry = rawPhysicalMaterialEntry(recordId)
    local weaponBladeEntry = rawWeaponBladeBalanceEntry(recordId)
    local weaponProfileEntry = rawWeaponProfileBalanceEntry(recordId)
    local weaponEconomyEntry = rawWeaponEconomyBalanceEntry(recordId)
    local weaponUniqueEntry = rawWeaponUniqueBalanceEntry(recordId)
    local armorBalanceEntry = rawArmorBalanceEntry(recordId)
    local armorEconomyBalanceEntry = rawArmorEconomyBalanceEntry(recordId)

    if not catalogEntry and not staticEntry and not overrideEntry and not supportEntry and not physicalEntry and not weaponBladeEntry and not weaponProfileEntry and not weaponEconomyEntry and not weaponUniqueEntry and not armorBalanceEntry and not armorEconomyBalanceEntry then
        resolvedEntryCache[recordId] = false
        return nil
    end

    depth = (depth or 0) + 1
    if depth > 16 then
        error('Requiem equipment database inheritance cycle near: ' .. recordId)
    end

    local out = {}

    -- Generated catalog is the canonical baseline for every record captured in
    -- the v0.57a migration snapshot.
    if catalogEntry then
        if catalogEntry.inherits then
            local inherited = resolveEntryById(catalogEntry.inherits, depth)
            if inherited then out = merge(out, inherited) end
        end
        out = merge(out, catalogEntry)
    end

    -- Generated static classification is development-time metadata. It may
    -- correct the old migration material guess and add explicit tempering policy
    -- for same-model variants, but never performs inference during gameplay.
    if staticEntry then
        if staticEntry.inherits then
            local inherited = resolveEntryById(staticEntry.inherits, depth)
            if inherited then out = merge(out, inherited) end
        end
        out = merge(out, staticEntry)
    end

    -- Curated record overrides redefine artifacts/oddities and native-derived
    -- gameplay characteristics.
    if overrideEntry then
        if overrideEntry.inherits then
            local inherited = resolveEntryById(overrideEntry.inherits, depth)
            if inherited then out = merge(out, inherited) end
        end
        out = merge(out, overrideEntry)
    end

    -- v0.95c: the canonical ordinary support manifest is the final authority
    -- for selection/crafting/tempering policy. Physical material is applied
    -- separately afterwards so exclusions do not erase material identity.
    if supportEntry then
        out = merge(out, supportEntry)
    end

    -- v0.96z81de: physical material is a separate final authority. Smithing
    -- policy may exclude an item from crafting/tempering without erasing what
    -- the item is physically made from. This layer intentionally cannot alter
    -- craftable/upgradeable/smithingPolicy.
    if physicalEntry then
        out = merge(out, physicalEntry)
    end

    -- v0.96z81dn: explicit blade-construction profile is an independent weapon
    -- combat layer. It changes damage/directional identity only and cannot alter
    -- physical material, smithing policy, weight or objective value.
    if weaponBladeEntry then
        out = merge(out, weaponBladeEntry)
    end

    -- v0.96z81do: explicit construction profiles for 2H swords and 1H blunt
    -- weapons. This layer affects combat identity only.
    if weaponProfileEntry then
        out = merge(out, weaponProfileEntry)
    end

    -- v0.96z81dq: ordinary weapon economy is an independent final numeric
    -- layer. It may override logical weight and objective RequiemValue only;
    -- combat identity, material and smithing policy remain independent.
    if weaponEconomyEntry then
        out = merge(out, weaponEconomyEntry)
    end

    -- v0.96z81dr: named unique/artifact weapon layer comes after the ordinary
    -- economy layer and may override physical damage, logical mass and value.
    -- It does not alter material, AP direction or smithing policy.
    if weaponUniqueEntry then
        out = merge(out, weaponUniqueEntry)
    end

    -- v0.96z81dk: armor balance is a final numeric/class layer. It may set
    -- Requiem baseArmor and the explicit armor class for managed armor families,
    -- but never changes material or smithing policy.
    if armorBalanceEntry then
        out = merge(out, armorBalanceEntry)
    end

    -- v0.96z81dm: complete armor economy/mass is the final numeric presentation
    -- layer. It can override logical weight and objective RequiemValue only;
    -- Armor Rating, material and smithing policy remain independent.
    if armorEconomyBalanceEntry then
        out = merge(out, armorEconomyBalanceEntry)
    end

    -- v0.96z81db+: classification state is explicit audit metadata. A record
    -- with Basic fallback is no longer automatically treated as "unclassified":
    -- reviewed exclusions use materialState='not_required', while reviewed
    -- records whose physical material still needs a decision use 'pending'.
    if supportEntry and out.policyReviewed == nil then
        out.policyReviewed = true
    end
    if out.materialState == nil then
        local material = lower(out.material)
        if material ~= '' and material ~= 'basic' then
            out.materialState = 'known'
        elseif out.policyReviewed then
            out.materialState = 'pending'
        else
            out.materialState = 'unknown'
        end
    end
    if out.smithingPolicy == nil then
        if out.craftable == true and out.upgradeable == true then
            out.smithingPolicy = 'craft_and_temper'
        elseif out.craftable == true then
            out.smithingPolicy = 'craft_only'
        elseif out.upgradeable == true then
            out.smithingPolicy = 'temper_only'
        elseif out.craftable == false and out.upgradeable == false then
            out.smithingPolicy = 'excluded'
        else
            out.smithingPolicy = 'unclassified'
        end
    end

    resolvedEntryCache[recordId] = out
    return out
end

local function recordIdOf(value)
    if value == nil then return '' end

    -- Generated temper variants and protected artifact instances resolve back
    -- to their original canonical record whenever the cross-context cache knows it.
    local okOriginal, original = pcall(upgradeCache.originalRecordId, value)
    if okOriginal and original and tostring(original) ~= '' then
        return lower(original)
    end

    local okRecordId, recordId = pcall(function() return value.recordId end)
    if okRecordId and recordId and tostring(recordId) ~= '' then
        return lower(recordId)
    end

    local okId, id = pcall(function() return value.id end)
    if okId and id and tostring(id) ~= '' then
        return lower(id)
    end

    if type(value) == 'string' then return lower(value) end
    return ''
end

local function weaponRecord(value)
    if not value then return nil end
    local ok, rec = pcall(Weapon.record, value)
    if ok and rec then return rec end
    local id = recordIdOf(value)
    if id ~= '' then
        ok, rec = pcall(Weapon.record, id)
        if ok and rec then return rec end
    end
    return nil
end

local function armorRecord(value)
    if not value then return nil end
    local ok, rec = pcall(Armor.record, value)
    if ok and rec then return rec end
    local id = recordIdOf(value)
    if id ~= '' then
        ok, rec = pcall(Armor.record, id)
        if ok and rec then return rec end
    end
    return nil
end

local CLASS_TO_SKILL = {
    light = 'lightarmor',
    medium = 'mediumarmor',
    heavy = 'heavyarmor',
}

local MATERIAL_DISPLAY = {
    basic = 'Basic',
    iron = 'Iron',
    netch = 'Netch',
    leather = 'Leather',
    wood = 'Wood',
    corkbulb = 'Corkbulb',
    flesh = 'Flesh',
    bear = 'Bear Pelt',
    wolf = 'Wolf Pelt',
    snowbear = 'Snow Bear Pelt',
    snowwolf = 'Snow Wolf Pelt',
    chitin = 'Chitin',
    dreugh = 'Dreugh',
    bonemold = 'Bonemold',
    bone = 'Bone',
    silver = 'Silver',
    steel = 'Steel',
    dwemer = 'Dwemer',
    nordic = 'Nordic',
    orcish = 'Orcish',
    adamantium = 'Adamantium',
    glass = 'Glass',
    stalhrim = 'Stalhrim',
    ebony = 'Ebony',
    daedric = 'Daedric',
    bound = 'Bound',
}

-- v0.57b+: no material inference from record ID/name exists at runtime.
-- Known records resolve through equipment_catalog.lua + generated static classification + curated overrides.
-- A future/unlisted mod record receives the conservative Basic (Iron-like) tier.
local function materialKey(value)
    local boundArmorState = boundEquipment.armorState(value)
    if boundArmorState then return 'bound', true end
    local boundState = boundEquipment.weaponState(value)
    if boundState then return 'bound', true end
    local id = recordIdOf(value)
    local entry = resolveEntryById(id)
    if entry and entry.material then return lower(entry.material), true end
    return database.defaultMaterial or 'basic', false
end

function M.recordId(value)
    return recordIdOf(value)
end

function M.getEntry(value)
    return resolveEntryById(recordIdOf(value))
end

function M.materialState(value)
    local entry = resolveEntryById(recordIdOf(value))
    return entry and entry.materialState or 'unknown'
end

function M.smithingPolicy(value)
    local entry = resolveEntryById(recordIdOf(value))
    return entry and entry.smithingPolicy or 'unclassified'
end

function M.materialKey(value)
    return materialKey(value)
end

function M.materialDisplayName(key)
    key = lower(key)
    return MATERIAL_DISPLAY[key] or key
end

function M.getArmorSkillOverride(value)
    local boundState = boundEquipment.armorState(value)
    if boundState then return 'mediumarmor' end
    local entry = resolveEntryById(recordIdOf(value))
    if not entry or not entry.class then return nil end
    return CLASS_TO_SKILL[lower(entry.class)]
end

function M.getLogicalWeight(value)
    local boundState = boundEquipment.armorState(value)
    if boundState then return math.max(0.0, tonumber(boundState.weight) or 0.0) end
    local entry = resolveEntryById(recordIdOf(value))
    if entry and tonumber(entry.weight) then return math.max(0.0, tonumber(entry.weight)) end
    local rec = armorRecord(value) or weaponRecord(value)
    return rec and math.max(0.0, tonumber(rec.weight) or 0.0) or 0.0
end

function M.getRequiemValue(value)
    local entry = resolveEntryById(recordIdOf(value))
    if entry and tonumber(entry.requiemValue) then
        return math.max(0.0, tonumber(entry.requiemValue))
    end
    local rec = armorRecord(value) or weaponRecord(value)
    if rec then return math.max(0.0, tonumber(rec.value) or 0.0) end

    -- Generic non-equipment fallback for callers that pass another record type.
    local okValue, raw = pcall(function() return value and value.value end)
    if okValue and raw ~= nil then return math.max(0.0, tonumber(raw) or 0.0) end
    return 0.0
end

function M.getWeaponStats(value)
    local rec = weaponRecord(value)
    if not rec then return nil end
    local id = recordIdOf(value)
    if id == '' then id = lower(rec.id) end
    local entry = resolveEntryById(id)
    local boundState = boundEquipment.weaponState(value)
    local material, explicitMaterial = materialKey(value)
    return {
        record = rec,
        recordId = id,
        entry = entry,
        known = entry ~= nil or boundState ~= nil,
        material = material,
        -- Bound equipment displays its own material identity while combat uses
        -- the separately authored Orcish/Ebony damage tier.
        damageMaterial = boundState and boundState.damageMaterial or material,
        boundWeapon = boundState ~= nil,
        mysticMaelstrom = boundState and boundState.mysticMaelstrom == true or false,
        explicitMaterial = explicitMaterial,
        source = entry and entry.source or nil,
        sourceGroup = entry and entry.sourceGroup or nil,
        damage = entry and tonumber(entry.damage) or nil,
        -- Immutable native/load-order snapshot. Reference only; not used as Requiem damage yet.
        nativeDamage = entry and entry.nativeDamage or nil,
        minRatio = entry and tonumber(entry.minRatio) or nil,
        speedProfile = entry and entry.speedProfile or nil,
        rangedClass = (boundState and boundState.rangedClass) or (entry and entry.rangedClass) or nil,
        bladeProfile = entry and entry.bladeProfile or nil,
        combatProfile = entry and entry.combatProfile or nil,
        weight = entry and tonumber(entry.weight) or tonumber(rec.weight) or 0.0,
        reach = entry and tonumber(entry.reach) or tonumber(rec.reach) or 0.0,
    }
end

function M.getArmorStats(value)
    local rec = armorRecord(value)
    if not rec then return nil end
    local id = recordIdOf(value)
    if id == '' then id = lower(rec.id) end
    local entry = resolveEntryById(id)
    local boundState = boundEquipment.armorState(value)
    local material, explicitMaterial = materialKey(value)
    return {
        record = rec,
        recordId = id,
        entry = entry,
        known = entry ~= nil or boundState ~= nil,
        material = material,
        boundArmor = boundState ~= nil,
        explicitMaterial = explicitMaterial,
        source = entry and entry.source or nil,
        sourceGroup = entry and entry.sourceGroup or nil,
        armorSkillOverride = boundState and 'mediumarmor' or (entry and CLASS_TO_SKILL[lower(entry.class)] or nil),
        baseArmor = boundState and boundState.baseArmor or (entry and tonumber(entry.baseArmor) or tonumber(rec.baseArmor) or 0.0),
        -- Immutable native/load-order snapshot. Reference only; not used as Requiem AR override.
        nativeBaseArmor = entry and tonumber(entry.nativeBaseArmor) or tonumber(rec.baseArmor) or 0.0,
        weight = boundState and boundState.weight or (entry and tonumber(entry.weight) or tonumber(rec.weight) or 0.0),
        requiemValue = entry and tonumber(entry.requiemValue) or tonumber(rec.value) or 0.0,
    }
end

function M.isSupported(value)
    local entry = resolveEntryById(recordIdOf(value))
    return entry ~= nil and entry.supported == true
end

function M.isCraftable(value)
    local entry = resolveEntryById(recordIdOf(value))
    return entry ~= nil and entry.craftable == true
end

function M.isUpgradeable(value)
    local entry = resolveEntryById(recordIdOf(value))
    return entry ~= nil and entry.upgradeable ~= false and (entry.supported == true or entry.artifact == true)
end

function M.logUnknown(value, kind)
    local id = recordIdOf(value)
    if id == '' or resolveEntryById(id) then return end
    local key = tostring(kind or '?') .. ':' .. id
    if unknownLogged[key] then return end
    unknownLogged[key] = true
    if requiemDebugEnabled() then print(string.format(
        '[Requiem:EquipmentDB:UNKNOWN] kind=%s id=%s fallbackMaterial=%s',
        tostring(kind or '?'), id, tostring(database.defaultMaterial or 'basic'))) end
end

-- Migration export removed in v0.57b; the generated catalog is now authoritative.

return M
