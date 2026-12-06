-- Morrowind Requiem v0.96z81dr
-- One authoritative resolver for weapon/armor metadata.
-- Runtime systems ask this module; only this module knows the equipment DB.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local types = require('openmw.types')
local upgradeCache = require('scripts.Requiem.smithing_upgrade_cache')
local boundEquipment = require('scripts.Requiem.bound_equipment')
local daedraEquipment = require('scripts.Requiem.daedra_equipment_rules')

-- OpenMW gives each attached script its own require cache. A consumer that
-- never resolves an equipment entry must not retain another full catalog.
local database, catalog, staticClassification, supportManifest, physicalMaterial
local armorBalance, armorEconomyBalance, weaponBladeBalance, weaponProfileBalance
local weaponEconomyBalance, weaponUniqueBalance, weaponHandling
local reqtificator
local generatedMetadata=require('scripts.Requiem.reqtificator_metadata')
local metadataLoaded = false

-- Only static inputs are shared; each resolver retains its own caches and state.
local function staticDataOwner()
    local ok, interfaces = pcall(require, 'openmw.interfaces')
    return ok and interfaces.RequiemStaticData or nil
end

local function equipmentDatabase()
    if not database then
        local owner = staticDataOwner()
        if owner then
            database = owner.getEquipmentDatabase()
        else
            database = require('scripts.Requiem.equipment_database')
        end
    end
    return database
end

local function loadMetadata()
    if metadataLoaded then return end
    local owner = staticDataOwner()
    if owner then
        local metadata = owner.getEquipmentMetadata()
        database = metadata.database
        catalog = metadata.catalog
        staticClassification = metadata.staticClassification
        supportManifest = metadata.supportManifest
        physicalMaterial = metadata.physicalMaterial
        armorBalance = metadata.armorBalance
        armorEconomyBalance = metadata.armorEconomyBalance
        weaponBladeBalance = metadata.weaponBladeBalance
        weaponProfileBalance = metadata.weaponProfileBalance
        weaponEconomyBalance = metadata.weaponEconomyBalance
        weaponUniqueBalance = metadata.weaponUniqueBalance
        weaponHandling = metadata.weaponHandling
        reqtificator = metadata.reqtificator
        metadataLoaded = true
        return
    end
    equipmentDatabase()
    catalog = require('scripts.Requiem.equipment_catalog')
    staticClassification = require('scripts.Requiem.equipment_static_classification')
    supportManifest = require('scripts.Requiem.equipment_set_manifest')
    physicalMaterial = require('scripts.Requiem.equipment_physical_material')
    armorBalance = require('scripts.Requiem.equipment_armor_balance')
    armorEconomyBalance = require('scripts.Requiem.equipment_armor_economy_balance')
    weaponBladeBalance = require('scripts.Requiem.equipment_weapon_blade_balance')
    weaponProfileBalance = require('scripts.Requiem.equipment_weapon_profile_balance')
    weaponEconomyBalance = require('scripts.Requiem.equipment_weapon_economy_balance')
    weaponUniqueBalance = require('scripts.Requiem.equipment_weapon_unique_balance')
    weaponHandling = require('scripts.Requiem.equipment_weapon_handling')
    reqtificator = require('scripts.Requiem.reqtificator_generated')
    metadataLoaded = true
end

local Weapon = types.Weapon
local Armor = types.Armor
local Clothing = types.Clothing

local nativeTypeNames={
    weapon={'ShortBladeOneHand','LongBladeOneHand','LongBladeTwoHand','BluntOneHand',
        'BluntTwoClose','BluntTwoWide','SpearTwoWide','AxeOneHand','AxeTwoHand',
        'MarksmanBow','MarksmanCrossbow','MarksmanThrown','Arrow','Bolt'},
    armor={'Helmet','Cuirass','LPauldron','RPauldron','Greaves','Boots',
        'LGauntlet','RGauntlet','Shield','LBracer','RBracer'},
    clothing={'Pants','Shoes','Shirt','Belt','Robe','RGlove','LGlove','Skirt','Ring','Amulet'},
}
local function generatedEntry(recordId,kind,record)
    local row=generatedMetadata.row(reqtificator,recordId,kind)
    if not row then return nil end
    local api=({weapon=Weapon,armor=Armor,clothing=Clothing})[row.kind]
    if not api or not api.record then return nil end
    if not record then
        local ok,value=pcall(api.record,recordId)
        if not ok then return nil end
        record=value
    end
    local name=nativeTypeNames[row.kind][row.nativeType+1]
    local expected=api.TYPE and api.TYPE[name]
    if not record or expected==nil or record.type~=expected then return nil end
    -- A generated baseline never grants authoring/learning permissions. New
    -- fields need an explicit consumer here instead of merging arbitrary data.
    local out={kind=row.kind,material=row.material or 'basic',
        materialState=row.materialState or 'unknown',source='reqtificator',
        sourceGroup='reqtificator',sourcePlugin=row.sourcePlugin,
        supported=false,craftable=false,upgradeable=false,smithingPolicy='excluded',
        reqtificatorGenerated=true}
    for _,key in ipairs({'damage','minRatio','weight','requiemValue','reach','baseArmor',
        'class','handlingProfile','rangedClass','bladeProfile','combatProfile','speedProfile'}) do
        out[key]=row[key]
    end
    return out
end

local M = {}
local resolvedEntryCache = {}
local unknownLogged = {}
local meleeContactEntry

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
local function rawWeaponHandlingEntry(recordId)
    return (weaponHandling.items or {})[recordId]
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

    if meleeContactEntry and recordId == meleeContactEntry.recordId then
        return meleeContactEntry.entry
    end
    loadMetadata()
    local catalogEntry = rawCatalogEntry(recordId)
    local staticEntry = rawStaticClassificationEntry(recordId)
    local overrideEntry = rawOverrideEntry(recordId)
    local supportEntry = rawSupportEntry(recordId)
    local physicalEntry = rawPhysicalMaterialEntry(recordId)
    local weaponBladeEntry = rawWeaponBladeBalanceEntry(recordId)
    local weaponProfileEntry = rawWeaponProfileBalanceEntry(recordId)
    local weaponEconomyEntry = rawWeaponEconomyBalanceEntry(recordId)
    local weaponUniqueEntry = rawWeaponUniqueBalanceEntry(recordId)
    local weaponHandlingEntry = rawWeaponHandlingEntry(recordId)
    local armorBalanceEntry = rawArmorBalanceEntry(recordId)
    local armorEconomyBalanceEntry = rawArmorEconomyBalanceEntry(recordId)

    if not catalogEntry and not staticEntry and not overrideEntry and not supportEntry and not physicalEntry and not weaponBladeEntry and not weaponProfileEntry and not weaponEconomyEntry and not weaponUniqueEntry and not weaponHandlingEntry and not armorBalanceEntry and not armorEconomyBalanceEntry then
        local generated=generatedEntry(recordId)
        resolvedEntryCache[recordId] = generated or false
        return generated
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

    -- Handling is independent from material, damage construction and skills.
    -- Only this explicit reviewed profile is merged; native numeric values are
    -- interpreted when getWeaponStats is requested, not written into the DB.
    if weaponHandlingEntry then out.handlingProfile=weaponHandlingEntry.handlingProfile end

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

local enchantingOrigins
local function enchantingProjection(key)
    if not enchantingOrigins then
        enchantingOrigins=require('openmw.storage').globalSection('RequiemEnchantingOrigins')
    end
    if enchantingOrigins.get then return enchantingOrigins:get(key) end
    return enchantingOrigins:getCopy(key)
end
local function handlingOriginId(id)
    id=tostring(id or '')
    -- Ordinary created weapons reuse the existing enchanting save owner. Read
    -- its projection only for opaque IDs, without copying the full origin map.
    for _=1,16 do
        if not lower(id):match('^generated:')then break end
        local origins=enchantingProjection('origins')
        local original=origins and origins[lower(id)]
        if not original or lower(original)==lower(id)then break end
        local ok,resolved=pcall(upgradeCache.originalRecordId,original)
        id=ok and resolved or original
    end
    return lower(daedraEquipment.originalId(id) or id)
end

local function recordIdOf(value)
    if value == nil then return '' end

    -- Generated temper variants and protected artifact instances resolve back
    -- to their original canonical record whenever the cross-context cache knows it.
    local okOriginal, original = pcall(upgradeCache.originalRecordId, value)
    if okOriginal and original and tostring(original) ~= '' then
        -- Preserve cursed native/provenance identity for transformations;
        -- physical/material/economy metadata uses the ordinary source only.
        return lower(daedraEquipment.originalId(original) or original)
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
    -- Tooltips pass WeaponRecord userdata, not a GameObject. Preserve the
    -- native ID here: recordIdOf is a lowercased catalog key, and OpenMW cannot
    -- resolve generated:0x... in place of the actual Generated:0x... RefId.
    local okId, nativeId = pcall(function() return value.id end)
    if okId and nativeId then
        ok, rec = pcall(Weapon.record, nativeId)
        if ok and rec then return rec end
    end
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

local function clothingRecord(value)
    if not value or not Clothing or not Clothing.record then return nil end
    -- Normalize the current native identity once. Do not traverse origin maps
    -- just to test a weapon/armor caller's kind on this hot shared accessor.
    local native = value
    if type(value) ~= 'string' then
        local okId, id = pcall(function() return value.recordId or value.id end)
        if okId and id then native = id end
    end
    local ok, rec = pcall(Clothing.record, native)
    if ok and rec then return rec end
    return nil
end

local function clothingSourceRecord(value, record)
    -- Reuse the current GLOBAL crafted-origin projection and the established
    -- smithing/coating caches. Names, shared assets and generated-looking IDs
    -- never establish provenance. A source from another slot is not clothing
    -- weight metadata for this record.
    local sourceId = require('scripts.Requiem.enchanting_item_overrides').sourceRecordId(value, record)
    if not sourceId then return nil end
    local ok, source = pcall(Clothing.record, sourceId)
    if ok and source and source.type == record.type then return source end
    return nil
end

local function entryFor(value,record,id)
    id=id or recordIdOf(value)
    local entry=resolveEntryById(id)
    if entry or not id:match('^generated:') then return entry end
    if not reqtificator or not next(reqtificator.items or {}) then return nil end
    -- Only the existing current-save ledger can connect a created item to an
    -- exact generated-catalog source. No new origin registry or name fallback.
    local source=require('scripts.Requiem.enchanting_item_overrides').sourceRecordId(value,record)
    local row=source and generatedMetadata.row(reqtificator,source)
    if not row then return nil end
    local original=resolveEntryById(source)
    if not original or not original.reqtificatorGenerated then return nil end
    record=record or (row.kind=='weapon' and weaponRecord(value))
        or (row.kind=='armor' and armorRecord(value))
        or (row.kind=='clothing' and clothingRecord(value))
    if not record then return nil end
    return generatedEntry(source,row.kind,record)
end

-- Tempering excludes projectile weapons by their actual native type, including
-- opaque generated copies and future mod records outside the static catalog.
function M.isTemperingExcludedWeapon(value)
    local record=weaponRecord(value)
    return record~=nil and (record.type==Weapon.TYPE.MarksmanThrown
        or record.type==Weapon.TYPE.Arrow or record.type==Weapon.TYPE.Bolt)
end

local function entryWithTemperingPolicy(value,record,id)
    local entry=entryFor(value,record,id)
    record=record or weaponRecord(value)
    if not record or (record.type~=Weapon.TYPE.MarksmanThrown
        and record.type~=Weapon.TYPE.Arrow and record.type~=Weapon.TYPE.Bolt) then return entry end
    local policy=entry and entry.craftable==true and 'craft_only' or 'excluded'
    if entry and entry.upgradeable==false and entry.smithingPolicy==policy then return entry end
    -- Never mutate a canonical source cache because of a transformed runtime
    -- item. Unknown projectiles receive only this type-proven smithing policy.
    local out=shallowCopy(entry)
    out.kind='weapon';out.upgradeable=false
    if out.craftable==nil then out.craftable=false end
    out.smithingPolicy=policy
    return out
end

-- Player-created launchers keep native copies and prices, while their physical
-- material/class/weight follow the source authenticated by the existing GLOBAL
-- transaction. A shared name, generated-looking ID or borrowed ENCH is not proof.
local function rangedOriginEntry(id, record)
    if not record or (record.type~=Weapon.TYPE.MarksmanBow
        and record.type~=Weapon.TYPE.MarksmanCrossbow) then return nil end
    id=lower(id)
    if not id:match('^generated:') then return nil end
    local kinds=enchantingProjection('kinds')
    local enchantments=enchantingProjection('enchantments')
    local enchantmentId=tostring(record.enchant or '')
    if not kinds or kinds[id]~='weapon' or enchantmentId==''
        or not enchantments or enchantments[id]~=enchantmentId then return nil end
    local origins=enchantingProjection('origins')
    local original=origins and origins[id]
    if type(original)~='string' or original=='' or lower(original)==id then return nil end
    local ok, canonical=pcall(upgradeCache.originalRecordId,original)
    original=ok and canonical or original
    original=daedraEquipment.originalId(original) or original
    local okSource, source=pcall(Weapon.record,original)
    if not okSource or not source or source.type~=record.type then return nil end
    return resolveEntryById(original)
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
local function materialFor(boundState, entry, rangedEntry)
    if boundState then return 'bound', true end
    if entry and entry.material then
        return lower(entry.material),not (entry.reqtificatorGenerated and entry.materialState=='unknown')
    end
    if rangedEntry and rangedEntry.material then return lower(rangedEntry.material), true end
    return equipmentDatabase().defaultMaterial or 'basic', false
end

function M.recordId(value)
    return recordIdOf(value)
end

function M.getEntry(value)
    return entryWithTemperingPolicy(value)
end

function M.materialState(value)
    local entry = entryFor(value)
    return entry and entry.materialState or 'unknown'
end

function M.smithingPolicy(value)
    local entry = M.getEntry(value)
    return entry and entry.smithingPolicy or 'unclassified'
end

function M.materialKey(value)
    local bound = boundEquipment.armorState(value) or boundEquipment.weaponState(value)
    if bound then return 'bound', true end
    local id = recordIdOf(value)
    local entry = entryFor(value,nil,id)
    local ranged = not (entry and entry.material) and rangedOriginEntry(id,weaponRecord(value))
    return materialFor(nil,entry,ranged)
end

function M.materialDisplayName(key)
    key = lower(key)
    return MATERIAL_DISPLAY[key] or key
end

function M.getArmorSkillOverride(value)
    local id = recordIdOf(value)
    if require('scripts.Requiem.clothing_categories').forId(id) == 'Headwear' then
        return 'unarmored'
    end
    local boundState = boundEquipment.armorState(value)
    if boundState then return 'mediumarmor' end
    local entry = entryFor(value,nil,id)
    if not entry or not entry.class then return nil end
    return CLASS_TO_SKILL[lower(entry.class)]
end

function M.getLogicalWeight(value)
    local boundState = boundEquipment.armorState(value)
    if boundState then return math.max(0.0, tonumber(boundState.weight) or 0.0) end
    local clothing = clothingRecord(value)
    if clothing then
        local source = clothingSourceRecord(value, clothing) or clothing
        return math.max(0.0, tonumber(source.weight) or 0.0)
    end
    local entry = entryFor(value)
    if entry and tonumber(entry.weight) then return math.max(0.0, tonumber(entry.weight)) end
    local rec = armorRecord(value) or weaponRecord(value)
    local rangedEntry=rangedOriginEntry(recordIdOf(value),rec)
    if rangedEntry and tonumber(rangedEntry.weight) then return math.max(0.0,tonumber(rangedEntry.weight)) end
    return rec and math.max(0.0, tonumber(rec.weight) or 0.0) or 0.0
end

function M.getRequiemValue(value)
    local clothing = clothingRecord(value)
    if clothing then
        -- Exact authored world-item prices have the same owner as before.
        -- A player-created enchantment retains its separately calculated final
        -- native value; its registered physical origin is not a price reset.
        local economy = require('scripts.Requiem.balance_config').economy or {}
        local exact = (economy.apparelValues or {})[recordIdOf(value)]
        if exact ~= nil then return math.max(0.0, tonumber(exact) or 0.0) end
        return math.max(0.0, tonumber(clothing.value) or 0.0)
    end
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
    local entry = entryWithTemperingPolicy(value,rec,id)
    if id == '' then id = lower(rec.id) end
    local boundState = boundEquipment.weaponState(value)
    local rangedEntry=not entry and not boundState and rangedOriginEntry(id,rec) or nil
    local material, explicitMaterial = materialFor(boundState,entry,rangedEntry)
    local handlingProfile=(boundState and boundState.handlingProfile) or (entry and entry.handlingProfile)
    if not handlingProfile and not entry and not boundState then
        local original=handlingOriginId(id)
        local originalEntry=original~=id and resolveEntryById(original) or nil
        handlingProfile=originalEntry and originalEntry.handlingProfile
    end
    local handling=handlingProfile and require('scripts.Requiem.melee_handling_rules').get(handlingProfile)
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
        rangedClass = (boundState and boundState.rangedClass) or (entry and entry.rangedClass)
            or (rangedEntry and rangedEntry.rangedClass) or nil,
        bladeProfile = (boundState and boundState.bladeProfile) or (entry and entry.bladeProfile) or nil,
        combatProfile = entry and entry.combatProfile or nil,
        handlingProfile = handling and handling.profileId or nil,
        handlingSpeedRating = handling and handling.speedRating or nil,
        handlingNativeSpeed = handling and handling.nativeSpeed or nil,
        handlingTempoProfile = handling and handling.tempoProfile or nil,
        weight = entry and tonumber(entry.weight) or (rangedEntry and tonumber(rangedEntry.weight))
            or tonumber(rec.weight) or 0.0,
        reach = handling and handling.reach or (entry and tonumber(entry.reach) or tonumber(rec.reach) or 0.0),
    }
end

-- Reach has already resolved this exact weapon. Only authored, ordinary,
-- unenchanted weapons can lend their static row to the victim's current hit.
local function ordinaryContactRow(record, row)
    return record and type(record.id) == 'string' and (not record.enchant or record.enchant == '')
        and not lower(record.id):match('^generated:') and type(row) == 'table'
        and row.kind == 'weapon' and row.craftable == true and row.supported == true
        and not row.artifact and not row.reqtificatorGenerated
end

function M.meleeContactSnapshot(stats, nativeId)
    if stats and not stats.boundWeapon and stats.record and stats.record.id == nativeId
        and stats.recordId == lower(nativeId) and ordinaryContactRow(stats.record, stats.entry)
        and resolvedEntryCache[stats.recordId] == stats.entry then
        return {recordId = stats.recordId, entry = stats.entry}
    end
end

-- The validated contact owns this row only during synchronous Combat.onHit.
-- Nested or failed handlers restore the outer scope. No resolver cache or
-- dynamic instance state travels between actors or survives the contact.
function M.tryMeleeContact(record, snapshot, handler, ...)
    local previous = meleeContactEntry
    meleeContactEntry = nil
    if type(snapshot) == 'table' and snapshot.recordId == lower(record.id)
        and ordinaryContactRow(record, snapshot.entry) then
        meleeContactEntry = snapshot
    end
    local ok, result = pcall(handler, ...)
    meleeContactEntry = previous
    return ok, result
end

function M.getArmorStats(value)
    local rec = armorRecord(value)
    if not rec then return nil end
    local id = recordIdOf(value)
    local entry = entryFor(value,rec,id)
    if id == '' then id = lower(rec.id) end
    local boundState = boundEquipment.armorState(value)
    local material, explicitMaterial = materialFor(boundState,entry)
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
    local entry = entryFor(value)
    return entry ~= nil and entry.supported == true
end

function M.isCraftable(value)
    local entry = entryFor(value)
    return entry ~= nil and entry.craftable == true
end

function M.isUpgradeable(value)
    if M.isTemperingExcludedWeapon(value) then return false end
    local entry = entryFor(value)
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
        tostring(kind or '?'), id, tostring(equipmentDatabase().defaultMaterial or 'basic'))) end
end

-- Migration export removed in v0.57b; the generated catalog is now authoritative.

return M
