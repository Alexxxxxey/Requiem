-- Morrowind Requiem v0.96z81go
-- Curated spell catalog.
--
-- Requiem does not infer spell rank from magnitude/cost and does not support
-- player-made spell compositions. Every supported spell is explicitly tagged
-- here so perk systems can safely modify cost, duration, magnitude, projectile
-- behaviour and summon rules later without guessing intent from ESM data.

local M = {}

M.rankOrder = {
    novice = 0,
    apprentice = 25,
    adept = 50,
    expert = 75,
    master = 100,
}

M.rankSequence = { 'novice', 'apprentice', 'adept', 'expert', 'master' }

M.rankNameKeys = {
    novice = 'MagicRankNovice',
    apprentice = 'MagicRankApprentice',
    adept = 'MagicRankAdept',
    expert = 'MagicRankExpert',
    master = 'MagicRankMaster',
}

-- First Alteration vertical slice + existing Conjuration catalog.
-- Mage Armor ranks deliberately do not stack their AR: combat.lua reads the
-- strongest active rank. Rank III additionally carries the independent
-- Less Physical Damage layer through its spell record.
M.spells = {
    {
        id = 'requiem_alt_mage_armor_1',
        nameKey = 'SpellMageArmorIName',
        school = 'alteration', rank = 'novice',
        effectKey = 'mageArmor1',
        tags = { mageArmor = true, defensive = true },
    },
    {
        id = 'requiem_alt_mage_armor_2',
        nameKey = 'SpellMageArmorIIName',
        school = 'alteration', rank = 'adept',
        effectKey = 'mageArmor2',
        tags = { mageArmor = true, defensive = true },
    },
    {
        id = 'requiem_alt_mage_armor_3',
        nameKey = 'SpellMageArmorIIIName',
        school = 'alteration', rank = 'master',
        effectKey = 'mageArmor3',
        tags = { mageArmor = true, defensive = true, masterBarrier = true },
    },

    -- Conjuration vertical slice.
    {
        id = 'requiem_conj_summon_ancestral_ghost',
        nameKey = 'SpellSummonAncestralGhostName',
        school = 'conjuration', rank = 'novice',
        effectId = 'summonancestralghost',
        markerEffectId = 'requiem_fx_conj_ancestral_ghost',
        creatureGmst = 'sMagicAncestralGhostID',
        tags = { summon = true, undead = true, ghost = true },
    },
    {
        id = 'requiem_conj_summon_skeletal_minion',
        nameKey = 'SpellSummonSkeletalMinionName',
        school = 'conjuration', rank = 'novice',
        effectId = 'summonskeletalminion',
        markerEffectId = 'requiem_fx_conj_skeletal_minion',
        creatureGmst = 'sMagicSkeletalMinionID',
        tags = { summon = true, undead = true, melee = true },
    },
    {
        id = 'requiem_conj_summon_scamp',
        nameKey = 'SpellSummonScampName',
        school = 'conjuration', rank = 'novice',
        effectId = 'summonscamp',
        markerEffectId = 'requiem_fx_conj_scamp',
        creatureGmst = 'sMagicScampID',
        tags = { summon = true, daedra = true },
    },

    {
        id = 'requiem_conj_summon_bonewalker',
        nameKey = 'SpellSummonBonewalkerName',
        school = 'conjuration', rank = 'apprentice',
        effectId = 'summonbonewalker',
        markerEffectId = 'requiem_fx_conj_bonewalker',
        creatureGmst = 'sMagicLeastBonewalkerID',
        tags = { summon = true, undead = true, melee = true },
    },
    {
        id = 'requiem_conj_summon_clannfear',
        nameKey = 'SpellSummonClannfearName',
        school = 'conjuration', rank = 'apprentice',
        effectId = 'summonclannfear',
        markerEffectId = 'requiem_fx_conj_clannfear',
        creatureGmst = 'sMagicClannfearID',
        tags = { summon = true, daedra = true, melee = true, mobile = true },
    },
    {
        id = 'requiem_conj_summon_flame_atronach',
        nameKey = 'SpellSummonFlameAtronachName',
        school = 'conjuration', rank = 'apprentice',
        effectId = 'summonflameatronach',
        markerEffectId = 'requiem_fx_conj_flame_atronach',
        creatureGmst = 'sMagicFlameAtronachID',
        tags = { summon = true, daedra = true, atronach = true, fire = true, caster = true },
    },

    {
        id = 'requiem_conj_summon_greater_bonewalker',
        nameKey = 'SpellSummonGreaterBonewalkerName',
        school = 'conjuration', rank = 'adept',
        effectId = 'summongreaterbonewalker',
        markerEffectId = 'requiem_fx_conj_greater_bonewalker',
        creatureGmst = 'sMagicGreaterBonewalkerID',
        tags = { summon = true, undead = true, melee = true, debuff = true, tank = true },
    },
    {
        id = 'requiem_conj_summon_dremora',
        nameKey = 'SpellSummonDremoraName',
        school = 'conjuration', rank = 'adept',
        effectId = 'summondremora',
        markerEffectId = 'requiem_fx_conj_dremora',
        creatureGmst = 'sMagicDremoraID',
        -- Requiem uses a three-rank Dremora progression inspired by Oblivion:
        -- Kynval -> Markynaz -> Valkynaz. Installed matching records are only
        -- templates; the runtime still creates a dedicated Requiem summon record.
        variantSearch = {
            potent = {
                groups = { { 'dremora' }, { 'markynaz' } },
                exclude = { 'unique', 'boss', 'quest' },
                prefer = { 'summon', 'markynaz' },
            },
            superior = {
                groups = { { 'dremora' }, { 'valkynaz' } },
                exclude = { 'unique', 'boss', 'quest' },
                prefer = { 'summon', 'valkynaz' },
            },
        },
        tags = { summon = true, daedra = true, humanoid = true, melee = true },
    },
    {
        id = 'requiem_conj_summon_frost_atronach',
        nameKey = 'SpellSummonFrostAtronachName',
        school = 'conjuration', rank = 'adept',
        effectId = 'summonfrostatronach',
        markerEffectId = 'requiem_fx_conj_frost_atronach',
        creatureGmst = 'sMagicFrostAtronachID',
        tags = { summon = true, daedra = true, atronach = true, frost = true, tank = true },
    },

    {
        id = 'requiem_conj_summon_hunger',
        nameKey = 'SpellSummonHungerName',
        school = 'conjuration', rank = 'expert',
        effectId = 'summonhunger',
        markerEffectId = 'requiem_fx_conj_hunger',
        creatureGmst = 'sMagicHungerID',
        tags = { summon = true, daedra = true, caster = true, debuff = true },
    },
    {
        id = 'requiem_conj_summon_daedroth',
        nameKey = 'SpellSummonDaedrothName',
        school = 'conjuration', rank = 'expert',
        effectId = 'summondaedroth',
        markerEffectId = 'requiem_fx_conj_daedroth',
        creatureGmst = 'sMagicDaedrothID',
        tags = { summon = true, daedra = true, melee = true, caster = true },
    },
    {
        id = 'requiem_conj_summon_winged_twilight',
        nameKey = 'SpellSummonWingedTwilightName',
        school = 'conjuration', rank = 'expert',
        effectId = 'summonwingedtwilight',
        markerEffectId = 'requiem_fx_conj_winged_twilight',
        creatureGmst = 'sMagicWingedTwilightID',
        tags = { summon = true, daedra = true, mobile = true },
    },
    {
        id = 'requiem_conj_summon_storm_atronach',
        nameKey = 'SpellSummonStormAtronachName',
        school = 'conjuration', rank = 'expert',
        effectId = 'summonstormatronach',
        markerEffectId = 'requiem_fx_conj_storm_atronach',
        creatureGmst = 'sMagicStormAtronachID',
        tags = { summon = true, daedra = true, atronach = true, shock = true, caster = true },
    },

    {
        id = 'requiem_conj_summon_ogrim',
        nameKey = 'SpellSummonOgrimName',
        school = 'conjuration', rank = 'expert',
        -- Morrowind has the creature but no native Summon Ogrim magic effect.
        -- Reuse Daedroth only as the harmless marker effect template; Lua owns
        -- the actual creature instance. Prefer a summon-specific Ogrim record
        -- when one exists, with the vanilla `ogrim` record as fallback.
        effectId = 'summondaedroth',
        markerEffectId = 'requiem_fx_conj_ogrim',
        creatureId = 'ogrim',
        creatureSearch = {
            groups = { { 'ogrim' } },
            exclude = { 'titan', '_az', 'unique', 'boss' },
            prefer = { 'summon' },
        },
        -- Knowledge of Oblivion should use a real Ogrim Titan from installed
        -- data when one is available. Otherwise a dedicated Requiem variant
        -- record is generated from the ordinary Ogrim.
        variantSearch = {
            potent = {
                groups = { { 'ogrim' }, { 'titan' } },
                exclude = { 'unique', 'boss', 'quest' },
                prefer = { 'summon', 'titan' },
            },
            superior = {
                groups = { { 'ogrim' }, { 'titan' } },
                exclude = { 'unique', 'boss', 'quest' },
                prefer = { 'summon', 'titan' },
            },
        },
        tags = { summon = true, daedra = true, melee = true, tank = true },
    },

    {
        id = 'requiem_conj_summon_bonelord',
        nameKey = 'SpellSummonBonelordName',
        school = 'conjuration', rank = 'expert',
        effectId = 'summonbonelord',
        markerEffectId = 'requiem_fx_conj_bonelord',
        creatureGmst = 'sMagicBonelordID',
        tags = { summon = true, undead = true, caster = true, debuff = true, elite = true },
    },
    {
        id = 'requiem_conj_summon_lich',
        nameKey = 'SpellSummonLichName',
        school = 'conjuration', rank = 'master',
        -- Tribunal supplies a stable generic Lich creature but no native
        -- Summon Lich magic effect. Bonelord is used only as the marker
        -- effect template; Lua owns the spawned creature instance.
        effectId = 'summonbonelord',
        markerEffectId = 'requiem_fx_conj_lich',
        creatureId = 'lich',
        tags = { summon = true, undead = true, caster = true, elite = true },
    },
    {
        id = 'requiem_conj_summon_golden_saint',
        nameKey = 'SpellSummonGoldenSaintName',
        school = 'conjuration', rank = 'master',
        effectId = 'summongoldensaint',
        markerEffectId = 'requiem_fx_conj_golden_saint',
        creatureGmst = 'sMagicGoldenSaintID',
        tags = { summon = true, daedra = true, elite = true, humanoid = true, aureal = true, twoRankElite = true },
    },
    {
        id = 'requiem_conj_summon_dark_seducer',
        nameKey = 'SpellSummonDarkSeducerName',
        school = 'conjuration', rank = 'master',
        -- TD supplies the creature/spell family. The Golden Saint native effect
        -- is used only as the custom marker's visual/template source.
        effectId = 'summongoldensaint',
        markerEffectId = 'requiem_fx_conj_dark_seducer',
        creatureSearch = {
            sourcePrefixes = { 't_', 'ab_' },
            groups = { { 'seducer' }, { 'dark' } },
            exclude = { 'test', 'unique', 'boss' },
            prefer = { 'summon' },
        },
        tags = { summon = true, daedra = true, elite = true, humanoid = true, mazken = true, twoRankElite = true },
    },

    -- v0.96z81hb: agreed Bound Weapon spell lineup.
    -- Novice: dagger only. Apprentice: every other supported weapon archetype.
    -- These use Lua-owned temporary weapon instances; the marker effect only
    -- carries the spell duration/icon through the normal Requiem magic stack.
    {
        id = 'requiem_conj_bound_dagger', nameKey = 'SpellBoundDaggerName',
        school = 'conjuration', rank = 'novice', kind = 'boundWeapon',
        effectId = 'bounddagger', markerEffectId = 'requiem_fx_conj_bound_dagger',
        boundItemId = 'requiem_bound_dagger',
        tags = { boundWeapon = true, melee = true, shortBlade = true },
    },
    {
        id = 'requiem_conj_bound_shortsword', nameKey = 'SpellBoundShortswordName',
        school = 'conjuration', rank = 'apprentice', kind = 'boundWeapon',
        effectId = 'bounddagger', markerEffectId = 'requiem_fx_conj_bound_shortsword',
        boundItemId = 'requiem_bound_shortsword',
        tags = { boundWeapon = true, melee = true, shortBlade = true },
    },
    {
        id = 'requiem_conj_bound_longsword', nameKey = 'SpellBoundLongswordName',
        school = 'conjuration', rank = 'apprentice', kind = 'boundWeapon',
        effectId = 'boundlongsword', markerEffectId = 'requiem_fx_conj_bound_longsword',
        boundItemId = 'requiem_bound_longsword',
        tags = { boundWeapon = true, melee = true, oneHanded = true },
    },
    {
        id = 'requiem_conj_bound_greatsword', nameKey = 'SpellBoundGreatswordName',
        school = 'conjuration', rank = 'apprentice', kind = 'boundWeapon',
        effectId = 'boundlongsword', markerEffectId = 'requiem_fx_conj_bound_greatsword',
        boundItemId = 'requiem_bound_greatsword',
        tags = { boundWeapon = true, melee = true, twoHanded = true },
    },
    {
        id = 'requiem_conj_bound_waraxe', nameKey = 'SpellBoundWarAxeName',
        school = 'conjuration', rank = 'apprentice', kind = 'boundWeapon',
        effectId = 'boundbattleaxe', markerEffectId = 'requiem_fx_conj_bound_waraxe',
        boundItemId = 'requiem_bound_waraxe',
        tags = { boundWeapon = true, melee = true, oneHanded = true },
    },
    {
        id = 'requiem_conj_bound_battleaxe', nameKey = 'SpellBoundBattleaxeName',
        school = 'conjuration', rank = 'apprentice', kind = 'boundWeapon',
        effectId = 'boundbattleaxe', markerEffectId = 'requiem_fx_conj_bound_battleaxe',
        boundItemId = 'requiem_bound_battleaxe',
        tags = { boundWeapon = true, melee = true, twoHanded = true },
    },
    {
        id = 'requiem_conj_bound_mace', nameKey = 'SpellBoundMaceName',
        school = 'conjuration', rank = 'apprentice', kind = 'boundWeapon',
        effectId = 'boundmace', markerEffectId = 'requiem_fx_conj_bound_mace',
        boundItemId = 'requiem_bound_mace',
        tags = { boundWeapon = true, melee = true, oneHanded = true },
    },
    {
        id = 'requiem_conj_bound_warhammer', nameKey = 'SpellBoundWarhammerName',
        school = 'conjuration', rank = 'apprentice', kind = 'boundWeapon',
        effectId = 'boundmace', markerEffectId = 'requiem_fx_conj_bound_warhammer',
        boundItemId = 'requiem_bound_warhammer',
        tags = { boundWeapon = true, melee = true, twoHanded = true },
    },
    {
        id = 'requiem_conj_bound_staff', nameKey = 'SpellBoundStaffName',
        school = 'conjuration', rank = 'apprentice', kind = 'boundWeapon',
        effectId = 'boundmace', markerEffectId = 'requiem_fx_conj_bound_staff',
        boundItemId = 'requiem_bound_staff',
        tags = { boundWeapon = true, melee = true, twoHanded = true },
    },
    {
        id = 'requiem_conj_bound_spear', nameKey = 'SpellBoundSpearName',
        school = 'conjuration', rank = 'apprentice', kind = 'boundWeapon',
        effectId = 'boundspear', markerEffectId = 'requiem_fx_conj_bound_spear',
        boundItemId = 'requiem_bound_spear',
        tags = { boundWeapon = true, melee = true, twoHanded = true },
    },
    {
        id = 'requiem_conj_bound_heavy_bow', nameKey = 'SpellBoundHeavyBowName',
        school = 'conjuration', rank = 'apprentice', kind = 'boundWeapon',
        effectId = 'boundlongbow', markerEffectId = 'requiem_fx_conj_bound_heavy_bow',
        boundItemId = 'requiem_bound_heavy_bow', boundAmmoId = 'requiem_bound_arrow', boundAmmoCount = 50,
        tags = { boundWeapon = true, ranged = true, bow = true, heavy = true },
    },
    {
        id = 'requiem_conj_bound_heavy_crossbow', nameKey = 'SpellBoundHeavyCrossbowName',
        school = 'conjuration', rank = 'apprentice', kind = 'boundWeapon',
        effectId = 'boundlongbow', markerEffectId = 'requiem_fx_conj_bound_heavy_crossbow',
        boundItemId = 'requiem_bound_heavy_crossbow', boundAmmoId = 'requiem_bound_bolt', boundAmmoCount = 50,
        tags = { boundWeapon = true, ranged = true, crossbow = true, heavy = true },
    },
    {
        id = 'requiem_conj_bound_armor', nameKey = 'SpellBoundArmorName',
        school = 'conjuration', rank = 'adept', kind = 'boundArmor',
        effectId = 'boundcuirass', markerEffectId = 'requiem_fx_conj_bound_armor',
        tags = { boundArmor = true, defensive = true, mediumArmor = true },
    },
    {
        id = 'requiem_conj_bound_shield', nameKey = 'SpellBoundShieldName',
        school = 'conjuration', rank = 'adept', kind = 'boundShield',
        effectId = 'boundshield', markerEffectId = 'requiem_fx_conj_bound_shield',
        tags = { boundShield = true, defensive = true, mediumArmor = true, shield = true },
    },
    {
        id = 'requiem_conj_summon_dremora_lord',
        nameKey = 'SpellSummonDremoraLordName',
        school = 'conjuration', rank = 'master',
        effectId = nil,
        markerEffectId = nil,
        creatureGmst = nil,
        implemented = false,
        tags = { summon = true, daedra = true, elite = true, humanoid = true, melee = true },
    },
}

local byId = {}
for _, spell in ipairs(M.spells) do
    if spell.implemented == nil then spell.implemented = true end
    byId[string.lower(spell.id)] = spell
end

function M.get(id)
    if type(id) ~= 'string' then return nil end
    return byId[string.lower(id)]
end

function M.implemented()
    local out = {}
    for _, spell in ipairs(M.spells) do
        if spell.implemented ~= false then out[#out + 1] = spell end
    end
    return out
end

function M.forSchool(school, implementedOnly)
    school = string.lower(tostring(school or ''))
    local out = {}
    for _, spell in ipairs(M.spells) do
        if spell.school == school and (not implementedOnly or spell.implemented ~= false) then
            out[#out + 1] = spell
        end
    end
    return out
end

function M.hasTag(spellOrId, tag)
    local spell = type(spellOrId) == 'table' and spellOrId or M.get(spellOrId)
    return spell ~= nil and type(spell.tags) == 'table' and spell.tags[tag] == true
end

return M
