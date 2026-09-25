-- Morrowind Requiem v0.96z81dk
-- Final physical armor-balance layer.
--
-- Standard families use complete-set Armor Rating targets WITHOUT a shield.
-- Lone pieces, faction sub-families and artifacts use an "equivalent no-shield
-- quality" target on the same scale. Coverage still comes from combat.lua slot
-- weights, so a 300-quality artifact cuirass does not itself grant 300 AR.
--
-- This module changes only class/baseArmor balance metadata. Smithing policy,
-- material, weight, price, durability and enchantments remain independent.

local balance = require('scripts.Requiem.balance_config')
local supportManifest = require('scripts.Requiem.equipment_set_manifest')
local physicalMaterial = require('scripts.Requiem.equipment_physical_material')

local armorCfg = balance.combat and balance.combat.armorRating or {}
local familyTargets = armorCfg.familyTargetsNoShield or {}
local specialTargets = armorCfg.specialEquivalentTargets or {}
local classMultiplier = armorCfg.classMultiplier or { light = 0.75, medium = 1.0, heavy = 1.2 }
local curveScale = tonumber(armorCfg.curveScale) or 17.4
local curveExponent = tonumber(armorCfg.curveExponent) or 0.441

-- Existing Requiem armor slots excluding shield sum to exactly 0.90:
-- cuirass .30 + helm .10 + greaves .10 + boots .10 + pauldrons .20 + hands .10.
local NO_SHIELD_SLOT_WEIGHT = 0.90

local function derivedBaseArmor(targetArmorRating, armorClass)
    local target = tonumber(targetArmorRating) or 0.0
    local classMult = tonumber(classMultiplier[armorClass]) or 1.0
    if target <= 0.0 or classMult <= 0.0 or curveScale <= 0.0 or curveExponent <= 0.0 then
        return nil
    end

    local perPieceRating = target / NO_SHIELD_SLOT_WEIGHT
    return (perPieceRating / (curveScale * classMult)) ^ (1.0 / curveExponent)
end

local items = {}

local function assign(recordId, target, label, source)
    if not recordId or not target then return end
    local baseArmor = derivedBaseArmor(target.armorRating, target.class)
    if not baseArmor then return end
    items[string.lower(recordId)] = {
        kind = 'armor',
        armorBalanceFamily = label,
        armorBalanceSource = source,
        class = target.class,
        baseArmor = baseArmor,
        armorBalanceTargetNoShield = target.armorRating,
        armorBalanceVersion = 'v0.96z81dk',
    }
end

-- Standard complete families.
for recordId, row in pairs(supportManifest.items or {}) do
    if row.kind == 'armor' and row.supported == true and row.family then
        local target = familyTargets[row.family]
        if target then assign(recordId, target, row.family, 'standard-family') end
    end
end

-- Incomplete ordinary families that cannot sensibly share one manifest family
-- target with all visually related equipment (most notably Imperial Legion).
local specialRecordTargetKey = {
    -- Imperial Steel.
    ['imperial left gauntlet'] = 'imperialSteel',
    ['imperial right gauntlet'] = 'imperialSteel',
    ['imperial left pauldron'] = 'imperialSteel',
    ['imperial right pauldron'] = 'imperialSteel',
    ['imperial helmet armor'] = 'imperialSteel',
    ['imperial boots'] = 'imperialSteel',
    ['imperial_greaves'] = 'imperialSteel',
    ['imperial cuirass_armor'] = 'imperialSteel',
    ['imperial shield'] = 'imperialSteel',

    -- Imperial Chain. Pauldrons are normalized to Medium for a coherent set.
    ['imperial_chain_coif_helm'] = 'imperialChain',
    ['imperial_chain_cuirass'] = 'imperialChain',
    ['imperial_chain_greaves'] = 'imperialChain',
    ['imperial_chain_pauldron_left'] = 'imperialChain',
    ['imperial_chain_pauldron_right'] = 'imperialChain',

    ['imperial_studded_cuirass'] = 'imperialStudded',
    ['newtscale_cuirass'] = 'imperialNewtscale',
    ['silver_cuirass'] = 'imperialSilver',
    ['silver_helm'] = 'imperialSilver',
    ['dragonscale_cuirass'] = 'imperialDragonscale',
    ['dragonscale_helm'] = 'imperialDragonscale',
    ['dragonscale_towershield'] = 'imperialDragonscale',
    ['templar boots'] = 'imperialTemplar',
    ['templar bracer left'] = 'imperialTemplar',
    ['templar bracer right'] = 'imperialTemplar',
    ['templar_cuirass'] = 'imperialTemplar',
    ['templar_greaves'] = 'imperialTemplar',
    ['templar_helmet_armor'] = 'imperialTemplar',
    ['templar_pauldron_left'] = 'imperialTemplar',
    ['templar_pauldron_right'] = 'imperialTemplar',

    ['trollbone_cuirass'] = 'trollbone',
    ['trollbone_helm'] = 'trollbone',
    ['trollbone_shield'] = 'trollbone',
    ['nordic_iron_cuirass'] = 'nordicIron',
    ['nordic_iron_helm'] = 'nordicIron',
    ['nordic_ringmail_cuirass'] = 'nordicRingmail',
    ['cloth bracer left'] = 'basicLeather',
    ['cloth bracer right'] = 'basicLeather',
    ['left leather bracer'] = 'basicLeather',
    ['right leather bracer'] = 'basicLeather',
    ['heavy_leather_boots'] = 'basicLeather',
    ['fur_colovian_helm'] = 'colovianFur',
    ['fur_colovian_helm_red'] = 'colovianFur',
    ['fur_colovian_helm_white'] = 'colovianFur',

    ['cephalopod_helm'] = 'telvanniCephalopod',
    ['t_de_telvcephalopod_boots_01'] = 'telvanniCephalopod',
    ['t_de_telvcephalopod_cuirass_01'] = 'telvanniCephalopod',
    ['t_de_telvcephalopod_gauntl_01'] = 'telvanniCephalopod',
    ['t_de_telvcephalopod_gauntr_01'] = 'telvanniCephalopod',
    ['t_de_telvcephalopod_greaves_01'] = 'telvanniCephalopod',
    ['t_de_telvcephalopod_pauldl_01'] = 'telvanniCephalopod',
    ['t_de_telvcephalopod_pauldr_01'] = 'telvanniCephalopod',

    ['mole_crab_helm'] = 'telvanniMoleCrab',
    ['t_de_molecrab_boots_01'] = 'telvanniMoleCrab',
    ['t_de_molecrab_bracerl_01'] = 'telvanniMoleCrab',
    ['t_de_molecrab_bracerr_01'] = 'telvanniMoleCrab',
    ['t_de_molecrab_cuirass_01'] = 'telvanniMoleCrab',
    ['t_de_molecrab_greaves_01'] = 'telvanniMoleCrab',
    ['t_de_molecrab_pauldronl_01'] = 'telvanniMoleCrab',
    ['t_de_molecrab_pauldronr_01'] = 'telvanniMoleCrab',

    ['velothian_helm'] = 'velothianChitin',
    ['velothian shield'] = 'velothianChitin',
    ['veloths_shield'] = 'velothianChitin',
    ['velothis_shield'] = 'velothianSteel',
    ['veloths_tower_shield'] = 'velothianNetch',
    ['goblin_shield'] = 'goblinShield',
    ['goblin_shield_durgok_uni'] = 'goblinShield',
    ['slave_bracer_left'] = 'slaveBracer',
    ['slave_bracer_right'] = 'slaveBracer',
    ['silver_dukesguard_cuirass'] = 'dukesGuard',
    ['redoran_master_helm'] = 'redoranMaster',
    ['dust_adept_helm'] = 'dustAdept',
    ['gondolier_helm'] = 'gondolier',
    ['silver_helm_uvenim'] = 'imperialSilverHelm',
    ['bm_ice minion_shield1'] = 'rieklingShield',

    -- Formal artifacts.
    ['boots_apostle_unique'] = 'artifactApostleBoots',
    ['tenpaceboots'] = 'artifactTenPaceBoots',
    ['cuirass_savior_unique'] = 'artifactSaviorsHide',
    ['boots of blinding speed[unique]'] = 'artifactBlindingSpeed',
    ['boots of blinding speed_x'] = 'artifactBlindingSpeed',
    ['conoon_chodala_boots_unique'] = 'uniqueConoonBoots',
    ['ebon_plate_cuirass_unique'] = 'artifactEbonyMail',
    ['dragonbone_cuirass_unique'] = 'artifactDragonbone',
    ['lords_cuirass_unique'] = 'artifactLordsMail',
    ['gauntlet_fists_l_unique'] = 'artifactRandagulf',
    ['gauntlet_fists_r_unique'] = 'artifactRandagulf',
    ['wraithguard'] = 'artifactWraithguard',
    ['wraithguard_jury_rig'] = 'artifactWraithguard',
    ['helm_bearclaw_unique'] = 'artifactBearclaw',
    ['daedric_helm_clavicusvile'] = 'artifactClavicus',
    ['ebony_shield_auriel'] = 'artifactAurielShield',
    ['towershield_eleidon_unique'] = 'artifactEleidonWard',
    ['spell_breaker_unique'] = 'artifactSpellBreaker',
    ['bloodworm_helm_unique'] = 'artifactBloodworm',

    -- Other named unique/enchanted base-game armor not represented by a managed
    -- ordinary family record.
    ["azura's servant"] = 'uniqueAzurasServant',
    ["saint's shield"] = 'uniqueSaintShield',
    ['dwemer_shield_battle_unique'] = 'uniqueDwemerBattleShield',
    ['bonedancer gauntlet'] = 'chitinUniqueGauntlet',
    ['boneweave gauntlet'] = 'chitinUniqueGauntlet',
    ['left gauntlet of the horny fist'] = 'chitinUniqueGauntlet',
    ['right gauntlet of horny fist'] = 'chitinUniqueGauntlet',
    ['bonemold_founders_helm'] = 'bonemoldUnique',
    ['bonemold_gah-julan_hhda'] = 'bonemoldUnique',
    ['bonemold_tshield_hrlb'] = 'bonemoldUnique',
    ['lbonemold brace of horny fist'] = 'bonemoldUnique',
    ['rbonemold bracer of horny fist'] = 'bonemoldUnique',
    ['daedric_cuirass_htab'] = 'daedricUnique',
    ['daedric_greaves_htab'] = 'daedricUnique',
    ['dwemer_boots of flying'] = 'dwemerUnique',
    ['ebony_bracer_left_tgeb'] = 'ebonyUnique',
    ['ebony_bracer_right_tgeb'] = 'ebonyUnique',
    ['ebony_closed_helm_fghl'] = 'ebonyUnique',
    ['ebony_cuirass_soscean'] = 'ebonyUnique',
    ['imperial helmet armor_dae_curse'] = 'imperialSteel',
}

for recordId, targetKey in pairs(specialRecordTargetKey) do
    assign(recordId, specialTargets[targetKey], targetKey, 'explicit-record')
end

-- Same-model enchanted/named variants inherit the already-balanced base record
-- offline through the physical-material audit's explicit modelMatchBase metadata.
-- This is deterministic metadata, not runtime model inference.
local inherited = true
local passes = 0
while inherited and passes < 4 do
    inherited = false
    passes = passes + 1
    for recordId, row in pairs(physicalMaterial.items or {}) do
        if row.kind == 'armor' and row.modelMatchBase and not items[string.lower(recordId)] then
            local base = items[string.lower(row.modelMatchBase)]
            if base then
                items[string.lower(recordId)] = {
                    kind = 'armor',
                    armorBalanceFamily = 'inherits:' .. string.lower(row.modelMatchBase),
                    armorBalanceSource = 'static-model-base',
                    class = base.class,
                    baseArmor = base.baseArmor,
                    armorBalanceTargetNoShield = base.armorBalanceTargetNoShield,
                    armorBalanceVersion = 'v0.96z81dk',
                }
                inherited = true
            end
        end
    end
end

return {
    version = 'v0.96z81dk',
    noShieldSlotWeight = NO_SHIELD_SLOT_WEIGHT,
    items = items,
}
