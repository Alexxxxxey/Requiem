-- Morrowind Requiem v0.96z81hp1
-- Shared runtime classifier for temporary Bound equipment.
-- Runtime-generated record IDs are opaque (Generated:...), so recognition must
-- use stable player-facing identity plus authored enchantment traits.

local core = require('openmw.core')
local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')

local Weapon = types.Weapon
local Armor = types.Armor
local L = core.l10n('Requiem', 'en')
local M = {}

local BOUND_WEAPON_NAME_KEYS = {
    'SpellBoundDaggerName',
    'BoundTantoName',
    'SpellBoundShortswordName',
    'SpellBoundLongswordName',
    'BoundKatanaName',
    'SpellBoundGreatswordName',
    'SpellBoundWarAxeName',
    'SpellBoundBattleaxeName',
    'SpellBoundMaceName',
    'SpellBoundWarhammerName',
    'SpellBoundStaffName',
    'SpellBoundSpearName',
    'SpellBoundHeavyBowName',
    'SpellBoundHeavyCrossbowName',
}

local boundWeaponNames = {}
local boundBladeProfiles = {}
local handlingByNameKey={
    SpellBoundDaggerName='dagger1H',BoundTantoName='tanto1H',
    SpellBoundShortswordName='shortsword1H',SpellBoundLongswordName='straightSword1H',
    BoundKatanaName='katana1H',SpellBoundGreatswordName='claymore2H',
    SpellBoundWarAxeName='axe1H',SpellBoundBattleaxeName='axe2H',
    SpellBoundMaceName='mace1H',SpellBoundWarhammerName='warhammer2H',
    SpellBoundStaffName='staff2H',SpellBoundSpearName='spear2H',
}
local boundHandlingProfiles={}
for _, key in ipairs(BOUND_WEAPON_NAME_KEYS) do
    local name = tostring(L(key) or '')
    if name ~= '' then
        name = string.lower(name)
        boundWeaponNames[name] = true
        boundHandlingProfiles[name]=handlingByNameKey[key]
        -- These item-only forms preserve their authored construction despite
        -- opaque generated IDs; ordinary Bound spell profiles stay unchanged.
        if key == 'BoundTantoName' then boundBladeProfiles[name] = 'tanto1H' end
        if key == 'BoundKatanaName' then boundBladeProfiles[name] = 'katana1H' end
    end
end

-- GLOBAL's existing logical definitions use these same name keys. Keeping the
-- semantic mapping here also identifies the resulting opaque generated RefIds.
function M.weaponHandlingProfile(nameKey) return handlingByNameKey[nameKey] end

local BOUND_ARMOR_NAME_KEYS = {
    'BoundArmorHelmName', 'BoundArmorCuirassName', 'BoundArmorGreavesName',
    'BoundArmorBootsName', 'BoundArmorLeftPauldronName', 'BoundArmorRightPauldronName',
    'BoundArmorLeftGauntletName', 'BoundArmorRightGauntletName', 'BoundShieldName',
}
local boundArmorNames = {}
for _, key in ipairs(BOUND_ARMOR_NAME_KEYS) do
    local name = tostring(L(key) or '')
    if name ~= '' then boundArmorNames[string.lower(name)] = true end
end

local function weaponRecord(value)
    if not value then return nil end
    local ok, rec = pcall(Weapon.record, value)
    if ok and rec then return rec end
    -- Tooltips also pass a native WeaponRecord userdata. Weapon.record accepts
    -- IDs/GameObjects, so resolve its ID before classifying generated equipment.
    -- Otherwise the tooltip loses Bound/Heavy identity and uses Basic damage.
    local okId, id = pcall(function() return value.id end)
    if okId and id then
        ok, rec = pcall(Weapon.record, id)
        if ok and rec then return rec end
    end
    if type(value) == 'table' and value.type ~= nil then return value end
    return nil
end

local function armorRecord(value)
    if not value then return nil end
    local ok, rec = pcall(Armor.record, value)
    if ok and rec then return rec end
    if type(value) == 'table' and value.type ~= nil then return value end
    return nil
end

local function hasEnchantmentEffect(rec, wantedId)
    if not rec then return false end
    local enchantId = tostring(rec.enchant or '')
    if enchantId == '' then return false end
    local original=require('scripts.Requiem.smithing_upgrade_cache').originalRecordId(rec) or rec.id
    local bound=require('scripts.Requiem.bound_weapon_records').get(original)
    if bound and bound.melee and bound.enchantmentId==enchantId then
        enchantId=bound.payloadEnchantmentId
        if not enchantId or enchantId=='' then return false end
    end
    local ok, ench = pcall(function() return core.magic.enchantments.records[enchantId] end)
    if not ok or not ench then return false end
    wantedId = string.lower(tostring(wantedId or ''))
    for _, effect in ipairs(ench.effects or {}) do
        local id = ''
        pcall(function() id = string.lower(tostring(effect.id or '')) end)
        if id == wantedId then return true end
    end
    return false
end

function M.weaponState(value)
    local rec = weaponRecord(value)
    if not rec then return nil end
    local name = string.lower(tostring(rec.name or ''))
    if not boundWeaponNames[name] then return nil end

    local cfg = (((balance.perks or {}).conjuration or {}).boundWeapon or {})
    local maelstrom = hasEnchantmentEffect(rec, 'soultrap')
    local damageMaterial = maelstrom
        and tostring(cfg.maelstromDamageMaterial or 'ebony')
        or tostring(cfg.baseDamageMaterial or 'orcish')

    return {
        isBoundWeapon = true,
        mysticMaelstrom = maelstrom,
        material = 'bound',
        damageMaterial = string.lower(damageMaterial),
        bladeProfile = boundBladeProfiles[name],
        handlingProfile = boundHandlingProfiles[name],
        rangedClass = (rec.type == Weapon.TYPE.MarksmanBow or rec.type == Weapon.TYPE.MarksmanCrossbow)
            and 'heavy' or nil,
    }
end

function M.armorState(value)
    local rec = armorRecord(value)
    if not rec then return nil end
    local name = string.lower(tostring(rec.name or ''))
    if not boundArmorNames[name] then return nil end

    -- Do not reclassify Morrowind's native Bound Armor records merely because
    -- they share the same localized names. Runtime Requiem pieces have one of
    -- the authored base-AR tiers and one of the authored very-low weights.
    local conjCfg = ((balance.perks or {}).conjuration or {})
    local armorCfg = conjCfg.boundArmor or {}
    local shieldCfg = conjCfg.boundShield or {}
    local isShieldName = name == string.lower(tostring(L('BoundShieldName') or ''))
    local cfg = isShieldName and shieldCfg or armorCfg
    local baseArmor = tonumber(rec.baseArmor) or 0.0
    local weight = tonumber(rec.weight) or 0.0
    local baseTier = tonumber(cfg.baseArmorPerPiece) or 59.0
    local upgradedTier = tonumber(cfg.maelstromArmorPerPiece) or 132.0
    if math.abs(baseArmor - baseTier) > 0.01 and math.abs(baseArmor - upgradedTier) > 0.01 then return nil end
    local weightMatch = false
    if isShieldName then
        weightMatch = math.abs(weight - (tonumber(shieldCfg.weight) or 1.0)) <= 0.01
    else
        for _, authoredWeight in pairs(armorCfg.pieceWeights or {}) do
            if math.abs(weight - (tonumber(authoredWeight) or -999.0)) <= 0.01 then weightMatch = true break end
        end
    end
    if not weightMatch then return nil end

    return {
        isBoundArmor = true,
        material = 'bound',
        armorClass = 'medium',
        weight = weight,
        baseArmor = baseArmor,
        mysticMaelstrom = math.abs(baseArmor - upgradedTier) <= 0.01,
    }
end

return M
