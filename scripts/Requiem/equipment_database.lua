-- Morrowind Requiem v0.96z81db
-- Canonical equipment metadata database.
--
-- IMPORTANT DESIGN RULE:
--   record.id is the only authoritative lookup key.
--   Gameplay code must not infer material/class from the item's name/id.
--
-- Entries are PARTIAL OVERRIDES. Unspecified properties remain native or use
-- the relevant Requiem archetype defaults. This lets ordinary equipment keep a
-- compact entry while artifacts/oddities can override individual properties.
--
-- Supported fields (all optional):
--   material      = 'iron'|'steel'|...         -- smithing/damage material tier
--   temperMaterial= 'iron'|'steel'|...         -- optional tempering resource override; does not change combat material
--   class         = 'light'|'medium'|'heavy'   -- armor class override
--   damage        = number                     -- canonical max raw weapon base
--   minRatio      = number                     -- weapon min/max ratio override
--   speedProfile  = string                     -- attack-tempo profile override
--   weight        = number                     -- Requiem logical weight override
--   reach         = number                     -- Requiem logical reach metadata
--   baseArmor     = number                     -- native-style baseArmor override
--   artifact      = true                       -- Legendary Smith requirement
--   rangedClass   = 'light'|'heavy'            -- bow/crossbow Ranger construction class
--   supported     = true|false                 -- ordinary support policy (normally from equipment_set_manifest.lua)
--   upgradeable   = true|false                 -- tempering policy
--   craftable     = true|false                 -- Requiem Smithing recipe policy
--   policyReviewed= true|false                 -- explicit human-reviewed gameplay policy
--   materialState = 'known'|'not_required'    -- audit state; not_required != unclassified
--   smithingPolicy= 'excluded'|...            -- explicit audit/policy label
--   materialPerk  = string                     -- smithing perk override
--   requiredPerks = { ... }
--   maxTier       = number
--   multiplier    = number
--   preserveRecordId = true
--   inherits      = '<record id>'              -- inherit another DB entry
--
-- equipment_catalog.lua is the complete generated record baseline. This file
-- remains the human-curated override layer for artifacts/oddities/combat values.
-- Ordinary supported-set policy lives in equipment_set_manifest.lua and is merged
-- last by equipment_stats.lua, so material/crafting/tempering selection cannot drift.

return {
    version = 1,
    defaultMaterial = 'basic',

    items = {
        ----------------------------------------------------------------------
        -- MORROWIND: formal weapon artifacts
        ----------------------------------------------------------------------
        ['cleaverstfelms'] = { artifact = true, material = 'steel' },
        ['axe_queen_of_bats_unique'] = { artifact = true, material = 'steel' },

        ['mace of molag bal_unique'] = { artifact = true, material = 'daedric' },
        ['daedric_scourge_unique'] = { artifact = true, material = 'daedric' },
        ['warhammer_crusher_unique'] = { artifact = true, material = 'ebony' },
        ['sunder'] = { artifact = true, material = 'dwemer' },

        ['crosierstllothis'] = { artifact = true, material = 'steel' },
        ['staff_hasedoki_unique'] = { artifact = true, material = 'ebony' },
        ['staff_magnus_unique'] = { artifact = true, material = 'ebony' },
        ['dwarven_hammer_volendrung'] = { artifact = true, material = 'dwemer' },

        ['ebony_bow_auriel'] = { artifact = true, material = 'ebony', rangedClass = 'heavy' },
        ['longbow_shadows_unique'] = { artifact = true, material = 'ebony', rangedClass = 'light' },
        -- Reworked Sanguine bow uses Steel/Heavy damage and tempering; native
        -- weight/value and its original world/quest identity remain separate.
        ['shortbow of sanguine sureflight'] = { material='steel', rangedClass='heavy',
            temperMaterial='steel', materialPerk='requiem.smithing.basic',
            model='meshes/w/w_longbow_steel.nif', modelMatchBase='steel longbow' },

        ['katana_bluebrand_unique'] = { artifact = true, material = 'ebony' },
        ['katana_goldbrand_unique'] = { artifact = true, material = 'ebony' },
        ['claymore_chrysamere_unique'] = { artifact = true, material = 'steel' },
        ['daedric_crescent_unique'] = { artifact = true, material = 'daedric' },
        ['claymore_iceblade_unique'] = { artifact = true, material = 'steel' },
        ['longsword_umbra_unique'] = { artifact = true, material = 'ebony' },

        ['dagger_fang_unique'] = { artifact = true, material = 'bonemold' },
        ['fork_horripilation_unique'] = { artifact = true, material = 'iron' },
        ['keening'] = { artifact = true, material = 'dwemer' },
        ["mehrunes'_razor_unique"] = { artifact = true, material = 'daedric' },
        ['spear_mercy_unique'] = { artifact = true, material = 'daedric' },

        ----------------------------------------------------------------------
        -- MORROWIND: formal armor artifacts
        ----------------------------------------------------------------------
        ['boots_apostle_unique'] = { artifact = true, material = 'netch' },
        ['tenpaceboots'] = { artifact = true, material = 'netch', class = 'light', weight = 10.0 },
        ['tenpaceboots_x'] = { artifact = true, material = 'netch', class = 'light', weight = 10.0 },
        ['cuirass_savior_unique'] = { artifact = true, material = 'netch' },
        ['dragonbone_cuirass_unique'] = { artifact = true, material = 'bonemold' },
        ['ebon_plate_cuirass_unique'] = { artifact = true, material = 'ebony' },
        ['lords_cuirass_unique'] = { artifact = true, material = 'steel' },

        ['gauntlet_fists_l_unique'] = { artifact = true, material = 'steel' },
        ['gauntlet_fists_r_unique'] = { artifact = true, material = 'steel' },
        ['wraithguard'] = { artifact = true, material = 'dwemer' },
        ['wraithguard_jury_rig'] = { artifact = true, material = 'dwemer' },

        ['helm_bearclaw_unique'] = { artifact = true, material = 'steel' },
        ['daedric_helm_clavicusvile'] = { artifact = true, material = 'daedric' },

        ['ebony_shield_auriel'] = { artifact = true, material = 'ebony' },
        ['towershield_eleidon_unique'] = { artifact = true, material = 'steel' },
        ['spell_breaker_unique'] = { artifact = true, material = 'dwemer' },

        ----------------------------------------------------------------------
        -- MORROWIND: lore/museum artifacts
        ----------------------------------------------------------------------
        ['boots of blinding speed[unique]'] = { artifact = true, material = 'netch' },
        ['boots of blinding speed_x'] = { artifact = true, material = 'netch' },
        ['bloodworm_helm_unique'] = { artifact = true, material = 'bonemold' },
        ['daedric warhammer_ttgd'] = { artifact = true, material = 'daedric' },

        ----------------------------------------------------------------------
        -- TRIBUNAL
        ----------------------------------------------------------------------
        ['mace of slurring'] = { artifact = true, material = 'steel' },
        ['stendar_hammer_unique'] = { artifact = true, material = 'steel' },
        ['sword of almalexia'] = { artifact = true, material = 'dwemer' },
        ['bladepiece_01'] = { artifact = true, material = 'dwemer' },
        ['nerevarblade_01'] = { artifact = true, material = 'dwemer' },
        ['nerevarblade_01_flame'] = { artifact = true, material = 'dwemer' },
        ['bipolar blade'] = { artifact = true, material = 'steel' },
        ['glass dagger_symmachus_unique'] = { artifact = true, material = 'glass' },

        ----------------------------------------------------------------------
        -- BLOODMOON
        ----------------------------------------------------------------------
        ['bm_mace_aevar_uni'] = { artifact = true, material = 'silver' },
        ['bm_hunterspear_unique'] = { artifact = true, material = 'daedric' },
        -- Valbrandr's vanilla HitOnMe checks this literal weapon ID.
        -- Keep ordinary smithing requirements and preserve it when coating.
        ['solvistapp'] = { preserveRecordId = true },

        ----------------------------------------------------------------------
        -- OFFICIAL BETHESDA PLUG-INS
        ----------------------------------------------------------------------
        ['helm_tohan_unique'] = { artifact = true, material = 'adamantium' },
        ['ward of akavir'] = { artifact = true, material = 'chitin' },

        ----------------------------------------------------------------------
        -- v0.56 test anchors. Ordinary equipment now also exists in the generated
        -- equipment_catalog.lua; entries here intentionally override that baseline.
        ----------------------------------------------------------------------
        ['steel dagger'] = { material = 'steel' },
        ['steel longsword'] = { material = 'steel', damage = 48.0 },
        ['steel war axe'] = { material = 'steel' },
        ['steel mace'] = { material = 'steel' },
        ['steel claymore'] = { material = 'steel', damage = 102.0 },
        ['steel battle axe'] = { material = 'steel' },
        ['steel warhammer'] = { material = 'steel' },
        ['iron longsword'] = { material = 'iron' },
        ['iron claymore'] = { material = 'iron' },

        ----------------------------------------------------------------------
        -- v0.89 ordinary equipment audit / material corrections
        ----------------------------------------------------------------------
        -- Vanilla Imperial steel shield is part of the Imperial Steel armor set.
        ['imperial shield'] = { material = 'steel', class = 'heavy' },

        -- Bloodmoon Ice/Stalhrim equipment predates the generated material
        -- naming convention and otherwise falls back to Basic.
        ['bm ice dagger'] = { material = 'stalhrim' },
        ['bm ice longsword'] = { material = 'stalhrim' },
        ['bm ice mace'] = { material = 'stalhrim' },
        ['bm ice war axe'] = { material = 'stalhrim' },
        ['bm_ice_boots'] = { material = 'stalhrim', class = 'medium' },
        ['bm_ice_cuirass'] = { material = 'stalhrim', class = 'medium' },
        ['bm_ice_gauntletl'] = { material = 'stalhrim', class = 'medium' },
        ['bm_ice_gauntletr'] = { material = 'stalhrim', class = 'medium' },
        ['bm_ice_greaves'] = { material = 'stalhrim', class = 'medium' },
        ['bm_ice_helmet'] = { material = 'stalhrim', class = 'medium' },
        ['bm_ice_pauldronl'] = { material = 'stalhrim', class = 'medium' },
        ['bm_ice_pauldronr'] = { material = 'stalhrim', class = 'medium' },
        ['bm_ice_shield'] = { material = 'stalhrim', class = 'medium' },


        ----------------------------------------------------------------------
        -- v0.96z81cq Dreugh armor reclassification.
        -- OpenMW 0.51 cannot mutate ARMOR records through openmw.content, so
        -- Requiem keeps this compatibility-safe in the canonical Lua metadata
        -- layer: class + logical weight only; native baseArmor is untouched.
        -- Weights are exactly 2/3 of the old medium-class slot maxima, placing
        -- Dreugh at the heavy end of Light Armor without touching models/icons.
        ----------------------------------------------------------------------
        ['dreugh_cuirass'] = { material = 'dreugh', class = 'light', weight = 18.0 },
        ['dreugh_cuirass_ttrm'] = { material = 'dreugh', class = 'light', weight = 18.0 },
        ['dreugh_helm'] = { material = 'dreugh', class = 'light', weight = 3.0 },
        ['dreugh_shield'] = { material = 'dreugh', class = 'light', weight = 9.0 },

        ['ab_a_dreughboots'] = { material = 'dreugh', class = 'light', weight = 12.0 },
        ['ab_a_dreughbracerl'] = { material = 'dreugh', class = 'light', weight = 3.0 },
        ['ab_a_dreughbracerr'] = { material = 'dreugh', class = 'light', weight = 3.0 },
        ['ab_a_dreughgreaves'] = { material = 'dreugh', class = 'light', weight = 9.0 },
        ['ab_a_dreughhelmclose'] = { material = 'dreugh', class = 'light', weight = 3.0 },
        ['ab_a_dreughpldleft'] = { material = 'dreugh', class = 'light', weight = 6.0 },
        ['ab_a_dreughpldright'] = { material = 'dreugh', class = 'light', weight = 6.0 },

        ['t_de_dreugh_boots_01'] = { material = 'dreugh', class = 'light', weight = 12.0 },
        ['t_de_dreugh_bracerl_01'] = { material = 'dreugh', class = 'light', weight = 3.0 },
        ['t_de_dreugh_bracerr_01'] = { material = 'dreugh', class = 'light', weight = 3.0 },
        ['t_de_dreugh_greaves_01'] = { material = 'dreugh', class = 'light', weight = 9.0 },
        ['t_de_dreugh_helm_closed'] = { material = 'dreugh', class = 'light', weight = 3.0 },
        ['t_de_dreugh_hunter_helm_01'] = { material = 'dreugh', class = 'light', weight = 3.0 },
        ['t_de_dreugh_hunter_helm_02'] = { material = 'dreugh', class = 'light', weight = 3.0 },
        ['t_de_dreugh_pauldronl_01'] = { material = 'dreugh', class = 'light', weight = 6.0 },
        ['t_de_dreugh_pauldronl_swim'] = { material = 'dreugh', class = 'light', weight = 6.0 },
        ['t_de_dreugh_pauldronr_01'] = { material = 'dreugh', class = 'light', weight = 6.0 },
        ['t_de_dreugh_pauldronr_swim'] = { material = 'dreugh', class = 'light', weight = 6.0 },
        ['t_de_dreugh_shield_swim'] = { material = 'dreugh', class = 'light', weight = 9.0 },
        ['t_de_uni_dreugh_tyrant_helm'] = { material = 'dreugh', class = 'light', weight = 3.0 },

        -- Armor-class override examples. These already match vanilla, but make
        -- the authoritative class override path directly testable in v0.57b.
        ['iron cuirass'] = { material = 'iron', class = 'heavy' },
        ['steel cuirass'] = { material = 'steel', class = 'heavy' },
        ['bonemold cuirass'] = { material = 'bonemold', class = 'medium' },
        ['chitin cuirass'] = { material = 'chitin', class = 'light' },
    },
}
