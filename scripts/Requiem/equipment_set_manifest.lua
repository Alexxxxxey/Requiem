-- Morrowind Requiem v0.96z81db
-- Canonical ordinary equipment support policy.
--
-- This is the authoritative human-curated selection layer for ordinary
-- weapons/armor. equipment_catalog.lua remains the complete generated
-- record snapshot; equipment_stats.lua merges this policy on top of it.
--
-- Every selected item has explicit policy fields:
--   supported   -- Requiem actively balances/supports this ordinary record
--   material    -- authoritative material used by tempering/crafting/economy
--   upgradeable -- may be tempered (ammo is intentionally false)
--   craftable   -- must have exactly one Requiem Smithing recipe when true
--   kind/family -- audit/display metadata
--   rangedClass -- 'light'|'heavy' for canonical bows/crossbows
--   policyReviewed -- explicit human decision exists for this record
--   materialState -- 'known'|'pending'|'not_required'|'unknown'
--   smithingPolicy -- 'craft_and_temper'|'craft_only'|'temper_only'|'excluded'|'unclassified'

return {
    version = 5,
    worldDistribution = 'todo',
    policy = {
        artifacts = 'separate-equipment-database-overrides',
        enchantedVariants = 'static-model-classified',
        useDependencyRecords = true,
        externalEquipmentSources = 'base+oaab+tamriel-data-only',
        wepAssets = 'disabled',
        unlistedOrdinaryTempering = false,
    },

    items = {
        ----------------------------------------------------------------------
        -- IRON
        ----------------------------------------------------------------------
        ['iron_gauntlet_left'] = { family = 'iron', kind = 'armor', supported = true, material = 'iron', upgradeable = true, craftable = true },
        ['iron_gauntlet_right'] = { family = 'iron', kind = 'armor', supported = true, material = 'iron', upgradeable = true, craftable = true },
        ['iron_bracer_left'] = { family = 'iron', kind = 'armor', supported = true, material = 'iron', upgradeable = true, craftable = true },
        ['iron_bracer_right'] = { family = 'iron', kind = 'armor', supported = true, material = 'iron', upgradeable = true, craftable = true },
        ['iron_pauldron_left'] = { family = 'iron', kind = 'armor', supported = true, material = 'iron', upgradeable = true, craftable = true },
        ['iron_pauldron_right'] = { family = 'iron', kind = 'armor', supported = true, material = 'iron', upgradeable = true, craftable = true },
        ['iron_helmet'] = { family = 'iron', kind = 'armor', supported = true, material = 'iron', upgradeable = true, craftable = true },
        ['iron boots'] = { family = 'iron', kind = 'armor', supported = true, material = 'iron', upgradeable = true, craftable = true },
        ['iron_greaves'] = { family = 'iron', kind = 'armor', supported = true, material = 'iron', upgradeable = true, craftable = true },
        ['iron_cuirass'] = { family = 'iron', kind = 'armor', supported = true, material = 'iron', upgradeable = true, craftable = true },
        ['iron_shield'] = { family = 'iron', kind = 'armor', supported = true, material = 'iron', upgradeable = true, craftable = true },
        ['iron_towershield'] = { family = 'iron', kind = 'armor', supported = true, material = 'iron', upgradeable = true, craftable = true },
        ['iron dagger'] = { family = 'iron', kind = 'weapon', supported = true, material = 'iron', upgradeable = true, craftable = true },
        ['iron tanto'] = { family = 'iron', kind = 'weapon', supported = true, material = 'iron', upgradeable = true, craftable = true },
        ['iron shortsword'] = { family = 'iron', kind = 'weapon', supported = true, material = 'iron', upgradeable = true, craftable = true },
        ['iron wakizashi'] = { family = 'iron', kind = 'weapon', supported = true, material = 'iron', upgradeable = true, craftable = true },
        ['iron longsword'] = { family = 'iron', kind = 'weapon', supported = true, material = 'iron', upgradeable = true, craftable = true },
        ['iron broadsword'] = { family = 'iron', kind = 'weapon', supported = true, material = 'iron', upgradeable = true, craftable = true },
        ['iron saber'] = { family = 'iron', kind = 'weapon', supported = true, material = 'iron', upgradeable = true, craftable = true },
        ['iron war axe'] = { family = 'iron', kind = 'weapon', supported = true, material = 'iron', upgradeable = true, craftable = true },
        ['iron club'] = { family = 'iron', kind = 'weapon', supported = true, material = 'iron', upgradeable = true, craftable = true },
        ['iron mace'] = { family = 'iron', kind = 'weapon', supported = true, material = 'iron', upgradeable = true, craftable = true },
        ['iron spear'] = { family = 'iron', kind = 'weapon', supported = true, material = 'iron', upgradeable = true, craftable = true },
        ['iron halberd'] = { family = 'iron', kind = 'weapon', supported = true, material = 'iron', upgradeable = true, craftable = true },
        ['iron claymore'] = { family = 'iron', kind = 'weapon', supported = true, material = 'iron', upgradeable = true, craftable = true },
        ['iron battle axe'] = { family = 'iron', kind = 'weapon', supported = true, material = 'iron', upgradeable = true, craftable = true },
        ['iron warhammer'] = { family = 'iron', kind = 'weapon', supported = true, material = 'iron', upgradeable = true, craftable = true },
        ['iron long spear'] = { family = 'iron', kind = 'weapon', supported = true, material = 'iron', upgradeable = true, craftable = true },
        ['iron throwing knife'] = { family = 'iron', kind = 'weapon', supported = true, material = 'iron', upgradeable = false, craftable = true },
        ['iron arrow'] = { family = 'iron', kind = 'weapon', supported = true, material = 'iron', upgradeable = false, craftable = true, note = 'ammunition-not-temperable' },
        ['iron bolt'] = { family = 'iron', kind = 'weapon', supported = true, material = 'iron', upgradeable = false, craftable = true, note = 'ammunition-not-temperable' },
        ['ab_w_ironlongbow'] = { family = 'iron', kind = 'weapon', supported = true, material = 'iron', rangedClass = 'heavy', upgradeable = true, craftable = true },

        ----------------------------------------------------------------------
        -- STEEL
        ----------------------------------------------------------------------
        ['steel_gauntlet_left'] = { family = 'steel', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = true },
        ['steel_gauntlet_right'] = { family = 'steel', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = true },
        ['steel_pauldron_left'] = { family = 'steel', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = true },
        ['steel_pauldron_right'] = { family = 'steel', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = true },
        ['steel_helm'] = { family = 'steel', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = true },
        ['steel_boots'] = { family = 'steel', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = true },
        ['steel_greaves'] = { family = 'steel', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = true },
        ['steel_cuirass'] = { family = 'steel', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = true },
        ['steel_shield'] = { family = 'steel', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = true },
        ['steel_towershield'] = { family = 'steel', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = true },
        ['steel_gauntlet_left_ancient'] = { family = 'steel', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = false, note = 'ancient-found-only' },
        ['steel_gauntlet_right_ancient'] = { family = 'steel', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = false, note = 'ancient-found-only' },
        ['steel_pauldron_left_ancient'] = { family = 'steel', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = false, note = 'ancient-found-only' },
        ['steel_pauldron_right_ancient'] = { family = 'steel', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = false, note = 'ancient-found-only' },
        ['steel_helm_ancient'] = { family = 'steel', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = false, note = 'ancient-found-only' },
        ['steel_boots_ancient'] = { family = 'steel', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = false, note = 'ancient-found-only' },
        ['steel_greaves_ancient'] = { family = 'steel', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = false, note = 'ancient-found-only' },
        ['steel_cuirass_ancient'] = { family = 'steel', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = false, note = 'ancient-found-only' },
        ['steel_towershield_ancient'] = { family = 'steel', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = false, note = 'ancient-found-only' },
        ['steel dagger'] = { family = 'steel', kind = 'weapon', supported = true, material = 'steel', upgradeable = true, craftable = true },
        ['steel tanto'] = { family = 'steel', kind = 'weapon', supported = true, material = 'steel', upgradeable = true, craftable = true },
        ['steel shortsword'] = { family = 'steel', kind = 'weapon', supported = true, material = 'steel', upgradeable = true, craftable = true },
        ['steel wakizashi'] = { family = 'steel', kind = 'weapon', supported = true, material = 'steel', upgradeable = true, craftable = true },
        ['steel longsword'] = { family = 'steel', kind = 'weapon', supported = true, material = 'steel', upgradeable = true, craftable = true },
        ['steel broadsword'] = { family = 'steel', kind = 'weapon', supported = true, material = 'steel', upgradeable = true, craftable = true },
        ['steel saber'] = { family = 'steel', kind = 'weapon', supported = true, material = 'steel', upgradeable = true, craftable = true },
        ['steel katana'] = { family = 'steel', kind = 'weapon', supported = true, material = 'steel', upgradeable = true, craftable = true },
        ['steel axe'] = { family = 'steel', kind = 'weapon', supported = true, material = 'steel', upgradeable = true, craftable = true },
        ['steel war axe'] = { family = 'steel', kind = 'weapon', supported = true, material = 'steel', upgradeable = true, craftable = true },
        ['steel club'] = { family = 'steel', kind = 'weapon', supported = true, material = 'steel', upgradeable = true, craftable = true },
        ['steel mace'] = { family = 'steel', kind = 'weapon', supported = true, material = 'steel', upgradeable = true, craftable = true },
        ['steel staff'] = { family = 'steel', kind = 'weapon', supported = true, material = 'steel', upgradeable = true, craftable = true },
        ['steel spear'] = { family = 'steel', kind = 'weapon', supported = true, material = 'steel', upgradeable = true, craftable = true },
        ['steel halberd'] = { family = 'steel', kind = 'weapon', supported = true, material = 'steel', upgradeable = true, craftable = true },
        ['steel claymore'] = { family = 'steel', kind = 'weapon', supported = true, material = 'steel', upgradeable = true, craftable = true },
        ['steel dai-katana'] = { family = 'steel', kind = 'weapon', supported = true, material = 'steel', upgradeable = true, craftable = true },
        ['steel battle axe'] = { family = 'steel', kind = 'weapon', supported = true, material = 'steel', upgradeable = true, craftable = true },
        ['steel warhammer'] = { family = 'steel', kind = 'weapon', supported = true, material = 'steel', upgradeable = true, craftable = true },
        ['steel dart'] = { family = 'steel', kind = 'weapon', supported = true, material = 'steel', upgradeable = false, craftable = true },
        ['steel throwing knife'] = { family = 'steel', kind = 'weapon', supported = true, material = 'steel', upgradeable = false, craftable = true },
        ['steel throwing star'] = { family = 'steel', kind = 'weapon', supported = true, material = 'steel', upgradeable = false, craftable = true },
        ['steel arrow'] = { family = 'steel', kind = 'weapon', supported = true, material = 'steel', upgradeable = false, craftable = true, note = 'ammunition-not-temperable' },
        ['steel bolt'] = { family = 'steel', kind = 'weapon', supported = true, material = 'steel', upgradeable = false, craftable = true, note = 'ammunition-not-temperable' },
        ['steel longbow'] = { family = 'steel', kind = 'weapon', supported = true, material = 'steel', rangedClass = 'heavy', upgradeable = true, craftable = true },
        ['steel crossbow'] = { family = 'steel', kind = 'weapon', supported = true, material = 'steel', rangedClass = 'light', upgradeable = true, craftable = true },

        ----------------------------------------------------------------------
        -- IMPERIAL LEGION ARMOR
        -- v0.96z81cv policy: faction-issued/found gear, never player-crafted.
        -- All ordinary vanilla Legion armor is temperable with Steel regardless
        -- of its native visual construction (chain, silver, dragonscale, etc.).
        -- Unique/enchanted variants and Duke's Guard armor are intentionally out.
        ----------------------------------------------------------------------
        ['imperial left gauntlet'] = { family = 'imperial_legion', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = false, note = 'imperial-legion-issued' },
        ['imperial right gauntlet'] = { family = 'imperial_legion', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = false, note = 'imperial-legion-issued' },
        ['imperial left pauldron'] = { family = 'imperial_legion', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = false, note = 'imperial-legion-issued' },
        ['imperial right pauldron'] = { family = 'imperial_legion', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = false, note = 'imperial-legion-issued' },
        ['imperial helmet armor'] = { family = 'imperial_legion', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = false, note = 'imperial-legion-issued' },
        ['imperial boots'] = { family = 'imperial_legion', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = false, note = 'imperial-legion-issued' },
        ['imperial_greaves'] = { family = 'imperial_legion', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = false, note = 'imperial-legion-issued' },
        ['imperial cuirass_armor'] = { family = 'imperial_legion', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = false, note = 'imperial-legion-issued' },
        ['imperial shield'] = { family = 'imperial_legion', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = false, note = 'imperial-legion-issued' },

        ['imperial_chain_coif_helm'] = { family = 'imperial_legion', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = false, note = 'imperial-legion-issued' },
        ['imperial_chain_cuirass'] = { family = 'imperial_legion', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = false, note = 'imperial-legion-issued' },
        ['imperial_chain_greaves'] = { family = 'imperial_legion', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = false, note = 'imperial-legion-issued' },
        ['imperial_chain_pauldron_left'] = { family = 'imperial_legion', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = false, note = 'imperial-legion-issued' },
        ['imperial_chain_pauldron_right'] = { family = 'imperial_legion', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = false, note = 'imperial-legion-issued' },

        ['imperial_studded_cuirass'] = { family = 'imperial_legion', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = false, note = 'imperial-legion-issued' },
        ['newtscale_cuirass'] = { family = 'imperial_legion', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = false, note = 'imperial-legion-issued' },

        ['silver_cuirass'] = { family = 'imperial_legion', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = false, note = 'imperial-legion-issued' },
        ['silver_helm'] = { family = 'imperial_legion', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = false, note = 'imperial-legion-issued' },

        ['dragonscale_cuirass'] = { family = 'imperial_legion', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = false, note = 'imperial-legion-issued' },
        ['dragonscale_helm'] = { family = 'imperial_legion', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = false, note = 'imperial-legion-issued' },
        ['dragonscale_towershield'] = { family = 'imperial_legion', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = false, note = 'imperial-legion-issued' },

        ['templar boots'] = { family = 'imperial_legion', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = false, note = 'imperial-legion-issued' },
        ['templar bracer left'] = { family = 'imperial_legion', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = false, note = 'imperial-legion-issued' },
        ['templar bracer right'] = { family = 'imperial_legion', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = false, note = 'imperial-legion-issued' },
        ['templar_cuirass'] = { family = 'imperial_legion', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = false, note = 'imperial-legion-issued' },
        ['templar_greaves'] = { family = 'imperial_legion', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = false, note = 'imperial-legion-issued' },
        ['templar_helmet_armor'] = { family = 'imperial_legion', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = false, note = 'imperial-legion-issued' },
        ['templar_pauldron_left'] = { family = 'imperial_legion', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = false, note = 'imperial-legion-issued' },
        ['templar_pauldron_right'] = { family = 'imperial_legion', kind = 'armor', supported = true, material = 'steel', upgradeable = true, craftable = false, note = 'imperial-legion-issued' },

        ----------------------------------------------------------------------
        -- NETCH
        ----------------------------------------------------------------------
        ['netch_leather_gauntlet_left'] = { family = 'netch', kind = 'armor', supported = true, material = 'netch', upgradeable = true, craftable = true },
        ['netch_leather_gauntlet_right'] = { family = 'netch', kind = 'armor', supported = true, material = 'netch', upgradeable = true, craftable = true },
        ['netch_leather_pauldron_left'] = { family = 'netch', kind = 'armor', supported = true, material = 'netch', upgradeable = true, craftable = true },
        ['netch_leather_pauldron_right'] = { family = 'netch', kind = 'armor', supported = true, material = 'netch', upgradeable = true, craftable = true },
        ['netch_leather_helm'] = { family = 'netch', kind = 'armor', supported = true, material = 'netch', upgradeable = true, craftable = true },
        ['netch_leather_boots'] = { family = 'netch', kind = 'armor', supported = true, material = 'netch', upgradeable = true, craftable = true },
        ['netch_leather_greaves'] = { family = 'netch', kind = 'armor', supported = true, material = 'netch', upgradeable = true, craftable = true },
        ['netch_leather_cuirass'] = { family = 'netch', kind = 'armor', supported = true, material = 'netch', upgradeable = true, craftable = true },
        ['netch_leather_shield'] = { family = 'netch', kind = 'armor', supported = true, material = 'netch', upgradeable = true, craftable = true },
        ['netch_leather_towershield'] = { family = 'netch', kind = 'armor', supported = true, material = 'netch', upgradeable = true, craftable = true },
        ['netch_leather_boiled_helm'] = { family = 'netch', kind = 'armor', supported = true, material = 'netch', upgradeable = true, craftable = true },
        ['netch_leather_boiled_cuirass'] = { family = 'netch', kind = 'armor', supported = true, material = 'netch', upgradeable = true, craftable = true },

        ----------------------------------------------------------------------
        -- SILVER
        ----------------------------------------------------------------------
        ['silver dagger'] = { family = 'silver', kind = 'weapon', supported = true, material = 'silver', upgradeable = true, craftable = true },
        ['silver shortsword'] = { family = 'silver', kind = 'weapon', supported = true, material = 'silver', upgradeable = true, craftable = true },
        ['silver longsword'] = { family = 'silver', kind = 'weapon', supported = true, material = 'silver', upgradeable = true, craftable = true },
        ['silver war axe'] = { family = 'silver', kind = 'weapon', supported = true, material = 'silver', upgradeable = true, craftable = true },
        ['silver spear'] = { family = 'silver', kind = 'weapon', supported = true, material = 'silver', upgradeable = true, craftable = true },
        ['silver staff'] = { family = 'silver', kind = 'weapon', supported = true, material = 'silver', upgradeable = true, craftable = true },
        ['silver claymore'] = { family = 'silver', kind = 'weapon', supported = true, material = 'silver', upgradeable = true, craftable = true },
        ['silver dart'] = { family = 'silver', kind = 'weapon', supported = true, material = 'silver', upgradeable = false, craftable = true },
        ['silver throwing star'] = { family = 'silver', kind = 'weapon', supported = true, material = 'silver', upgradeable = false, craftable = true },
        ['ab_w_silverwarhammer'] = { family = 'silver', kind = 'weapon', supported = true, material = 'silver', upgradeable = true, craftable = true },
        ['bm nordic silver dagger'] = { family = 'silver', kind = 'weapon', supported = true, material = 'silver', upgradeable = true, craftable = true },
        ['bm nordic silver shortsword'] = { family = 'silver', kind = 'weapon', supported = true, material = 'silver', upgradeable = true, craftable = true },
        ['bm nordic silver longsword'] = { family = 'silver', kind = 'weapon', supported = true, material = 'silver', upgradeable = true, craftable = true },
        ['bm nordic silver mace'] = { family = 'silver', kind = 'weapon', supported = true, material = 'silver', upgradeable = true, craftable = true },
        ['bm nordic silver axe'] = { family = 'silver', kind = 'weapon', supported = true, material = 'silver', upgradeable = true, craftable = true },
        ['bm nordic silver claymore'] = { family = 'silver', kind = 'weapon', supported = true, material = 'silver', upgradeable = true, craftable = true },
        ['bm nordic silver battleaxe'] = { family = 'silver', kind = 'weapon', supported = true, material = 'silver', upgradeable = true, craftable = true },
        ['silver arrow'] = { family = 'silver', kind = 'weapon', supported = true, material = 'silver', upgradeable = false, craftable = true, note = 'ammunition-not-temperable' },
        ['silver bolt'] = { family = 'silver', kind = 'weapon', supported = true, material = 'silver', upgradeable = false, craftable = true, note = 'ammunition-not-temperable' },
        ['ab_w_silverlongbow'] = { family = 'silver', kind = 'weapon', supported = true, material = 'silver', rangedClass = 'light', upgradeable = true, craftable = true },

        ----------------------------------------------------------------------
        -- CHITIN
        ----------------------------------------------------------------------
        ['chitin guantlet - left'] = { family = 'chitin', kind = 'armor', supported = true, material = 'chitin', upgradeable = true, craftable = true },
        ['chitin guantlet - right'] = { family = 'chitin', kind = 'armor', supported = true, material = 'chitin', upgradeable = true, craftable = true },
        ['chitin pauldron - left'] = { family = 'chitin', kind = 'armor', supported = true, material = 'chitin', upgradeable = true, craftable = true },
        ['chitin pauldron - right'] = { family = 'chitin', kind = 'armor', supported = true, material = 'chitin', upgradeable = true, craftable = true },
        ['chitin helm'] = { family = 'chitin', kind = 'armor', supported = true, material = 'chitin', upgradeable = true, craftable = true },
        ['chitin_mask_helm'] = { family = 'chitin', kind = 'armor', supported = true, material = 'chitin', upgradeable = true, craftable = true },
        ['chitin boots'] = { family = 'chitin', kind = 'armor', supported = true, material = 'chitin', upgradeable = true, craftable = true },
        ['chitin greaves'] = { family = 'chitin', kind = 'armor', supported = true, material = 'chitin', upgradeable = true, craftable = true },
        ['chitin cuirass'] = { family = 'chitin', kind = 'armor', supported = true, material = 'chitin', upgradeable = true, craftable = true },
        ['chitin_shield'] = { family = 'chitin', kind = 'armor', supported = true, material = 'chitin', upgradeable = true, craftable = true },
        ['chitin_towershield'] = { family = 'chitin', kind = 'armor', supported = true, material = 'chitin', upgradeable = true, craftable = true },
        ['chitin_watchman_helm'] = { family = 'chitin', kind = 'armor', supported = true, material = 'chitin', upgradeable = true, craftable = true },
        ['chitin dagger'] = { family = 'chitin', kind = 'weapon', supported = true, material = 'chitin', upgradeable = true, craftable = true },
        ['chitin shortsword'] = { family = 'chitin', kind = 'weapon', supported = true, material = 'chitin', upgradeable = true, craftable = true },
        ['chitin club'] = { family = 'chitin', kind = 'weapon', supported = true, material = 'chitin', upgradeable = true, craftable = true },
        ['chitin war axe'] = { family = 'chitin', kind = 'weapon', supported = true, material = 'chitin', upgradeable = true, craftable = true },
        ['chitin spear'] = { family = 'chitin', kind = 'weapon', supported = true, material = 'chitin', upgradeable = true, craftable = true },
        ['chitin throwing star'] = { family = 'chitin', kind = 'weapon', supported = true, material = 'chitin', upgradeable = false, craftable = true },
        ['ab_w_chitingreatmace'] = { family = 'chitin', kind = 'weapon', supported = true, material = 'chitin', upgradeable = true, craftable = true },
        ['ab_w_chitinhalberd'] = { family = 'chitin', kind = 'weapon', supported = true, material = 'chitin', upgradeable = true, craftable = true },
        ['ab_w_chitinlongspear'] = { family = 'chitin', kind = 'weapon', supported = true, material = 'chitin', upgradeable = true, craftable = true },
        ['ab_w_chitinlongsword'] = { family = 'chitin', kind = 'weapon', supported = true, material = 'chitin', upgradeable = true, craftable = true },
        ['ab_w_chitinmace'] = { family = 'chitin', kind = 'weapon', supported = true, material = 'chitin', upgradeable = true, craftable = true },
        ['ab_w_chitindart'] = { family = 'chitin', kind = 'weapon', supported = true, material = 'chitin', upgradeable = false, craftable = true },
        ['chitin arrow'] = { family = 'chitin', kind = 'weapon', supported = true, material = 'chitin', upgradeable = false, craftable = true, note = 'ammunition-not-temperable' },
        ['chitin short bow'] = { family = 'chitin', kind = 'weapon', supported = true, material = 'chitin', rangedClass = 'light', upgradeable = true, craftable = true },
        ['ab_w_chitinlongbow'] = { family = 'chitin', kind = 'weapon', supported = true, material = 'chitin', rangedClass = 'light', upgradeable = true, craftable = true },
        ['t_de_chitin_crossbow'] = { family = 'chitin', kind = 'weapon', supported = true, material = 'chitin', rangedClass = 'light', upgradeable = true, craftable = true },

        ----------------------------------------------------------------------
        -- DREUGH
        -- Full ordinary set: vanilla cuirass/helm/shield + OAAB Data pieces
        -- filling the missing body slots. OAAB closed helm is an alternative.
        -- TD near-duplicates/special Hunter/Warlord/Fins variants stay out of
        -- the ordinary craft set until the full equipment audit.
        ----------------------------------------------------------------------
        ['ab_a_dreughbracerl'] = { family = 'dreugh', kind = 'armor', supported = true, material = 'dreugh', upgradeable = true, craftable = true },
        ['ab_a_dreughbracerr'] = { family = 'dreugh', kind = 'armor', supported = true, material = 'dreugh', upgradeable = true, craftable = true },
        ['ab_a_dreughpldleft'] = { family = 'dreugh', kind = 'armor', supported = true, material = 'dreugh', upgradeable = true, craftable = true },
        ['ab_a_dreughpldright'] = { family = 'dreugh', kind = 'armor', supported = true, material = 'dreugh', upgradeable = true, craftable = true },
        ['dreugh_helm'] = { family = 'dreugh', kind = 'armor', supported = true, material = 'dreugh', upgradeable = true, craftable = true },
        ['ab_a_dreughhelmclose'] = { family = 'dreugh', kind = 'armor', supported = true, material = 'dreugh', upgradeable = true, craftable = true },
        ['ab_a_dreughboots'] = { family = 'dreugh', kind = 'armor', supported = true, material = 'dreugh', upgradeable = true, craftable = true },
        ['ab_a_dreughgreaves'] = { family = 'dreugh', kind = 'armor', supported = true, material = 'dreugh', upgradeable = true, craftable = true },
        ['dreugh_cuirass'] = { family = 'dreugh', kind = 'armor', supported = true, material = 'dreugh', upgradeable = true, craftable = true },
        ['dreugh_cuirass_ttrm'] = { family = 'dreugh', kind = 'armor', supported = true, material = 'dreugh', upgradeable = true, craftable = false, note = 'duplicate-record-same-dreugh-temper-no-duplicate-recipe' },
        ['dreugh_shield'] = { family = 'dreugh', kind = 'armor', supported = true, material = 'dreugh', upgradeable = true, craftable = true },
        ['dreugh club'] = { family = 'dreugh', kind = 'weapon', supported = true, material = 'dreugh', upgradeable = true, craftable = true },
        ['dreugh staff'] = { family = 'dreugh', kind = 'weapon', supported = true, material = 'dreugh', upgradeable = true, craftable = true },

        ----------------------------------------------------------------------
        -- BONEMOLD
        ----------------------------------------------------------------------
        ['bonemold_bracer_left'] = { family = 'bonemold', kind = 'armor', supported = true, material = 'bonemold', upgradeable = true, craftable = true },
        ['bonemold_bracer_right'] = { family = 'bonemold', kind = 'armor', supported = true, material = 'bonemold', upgradeable = true, craftable = true },
        ['bonemold_pauldron_l'] = { family = 'bonemold', kind = 'armor', supported = true, material = 'bonemold', upgradeable = true, craftable = true },
        ['bonemold_pauldron_r'] = { family = 'bonemold', kind = 'armor', supported = true, material = 'bonemold', upgradeable = true, craftable = true },
        ['bonemold_helm'] = { family = 'bonemold', kind = 'armor', supported = true, material = 'bonemold', upgradeable = true, craftable = true },
        ['bonemold_boots'] = { family = 'bonemold', kind = 'armor', supported = true, material = 'bonemold', upgradeable = true, craftable = true },
        ['bonemold_greaves'] = { family = 'bonemold', kind = 'armor', supported = true, material = 'bonemold', upgradeable = true, craftable = true },
        ['bonemold_cuirass'] = { family = 'bonemold', kind = 'armor', supported = true, material = 'bonemold', upgradeable = true, craftable = true },
        ['bonemold_shield'] = { family = 'bonemold', kind = 'armor', supported = true, material = 'bonemold', upgradeable = true, craftable = true },
        ['bonemold_towershield'] = { family = 'bonemold', kind = 'armor', supported = true, material = 'bonemold', upgradeable = true, craftable = true },
        ['bonemold_armun-an_cuirass'] = { family = 'bonemold', kind = 'armor', supported = true, material = 'bonemold', upgradeable = true, craftable = true },
        ['bonemold_armun-an_helm'] = { family = 'bonemold', kind = 'armor', supported = true, material = 'bonemold', upgradeable = true, craftable = true },
        ['bonemold_armun-an_pauldron_l'] = { family = 'bonemold', kind = 'armor', supported = true, material = 'bonemold', upgradeable = true, craftable = true },
        ['bonemold_armun-an_pauldron_r'] = { family = 'bonemold', kind = 'armor', supported = true, material = 'bonemold', upgradeable = true, craftable = true },
        ['bonemold_chuzei_helm'] = { family = 'bonemold', kind = 'armor', supported = true, material = 'bonemold', upgradeable = true, craftable = true },
        ['bonemold_gah-julan_cuirass'] = { family = 'bonemold', kind = 'armor', supported = true, material = 'bonemold', upgradeable = true, craftable = true },
        ['bonemold_gah-julan_helm'] = { family = 'bonemold', kind = 'armor', supported = true, material = 'bonemold', upgradeable = true, craftable = true },
        ['bonemold_gah-julan_pauldron_l'] = { family = 'bonemold', kind = 'armor', supported = true, material = 'bonemold', upgradeable = true, craftable = true },
        ['bonemold_gah-julan_pauldron_r'] = { family = 'bonemold', kind = 'armor', supported = true, material = 'bonemold', upgradeable = true, craftable = true },
        ['bonemold_tshield_hlaaluguard'] = { family = 'bonemold', kind = 'armor', supported = true, material = 'bonemold', upgradeable = true, craftable = true },
        ['bonemold_tshield_redoranguard'] = { family = 'bonemold', kind = 'armor', supported = true, material = 'bonemold', upgradeable = true, craftable = true },
        ['bonemold_tshield_telvanniguard'] = { family = 'bonemold', kind = 'armor', supported = true, material = 'bonemold', upgradeable = true, craftable = true },
        ['bonemold arrow'] = { family = 'bonemold', kind = 'weapon', supported = true, material = 'bonemold', upgradeable = false, craftable = true, note = 'ammunition-not-temperable' },
        ['bonemold bolt'] = { family = 'bonemold', kind = 'weapon', supported = true, material = 'bonemold', upgradeable = false, craftable = true, note = 'ammunition-not-temperable' },
        ['bonemold long bow'] = { family = 'bonemold', kind = 'weapon', supported = true, material = 'bonemold', rangedClass = 'light', upgradeable = true, craftable = true },
        ['t_de_bonemold_dart_01'] = { family = 'bonemold', kind = 'weapon', supported = true, material = 'bonemold', upgradeable = false, craftable = true },
        ['t_de_bonemold_throwstar_01'] = { family = 'bonemold', kind = 'weapon', supported = true, material = 'bonemold', upgradeable = false, craftable = true },

        ----------------------------------------------------------------------
        -- INDORIL / ORDINATOR
        -- Temporary policy: treat the armor as a bone/resin construction and
        -- gate crafting through Bone Armor (25) + the separate Indoril book.
        -- The TD greaves are the one explicit TD armor exception used only to
        -- complete the otherwise vanilla Ordinator set.
        ----------------------------------------------------------------------
        ['indoril boots'] = { family = 'indoril', kind = 'armor', supported = true, material = 'bonemold', upgradeable = true, craftable = true },
        ['indoril cuirass'] = { family = 'indoril', kind = 'armor', supported = true, material = 'bonemold', upgradeable = true, craftable = true },
        ['indoril helmet'] = { family = 'indoril', kind = 'armor', supported = true, material = 'bonemold', upgradeable = true, craftable = true },
        ['indoril left gauntlet'] = { family = 'indoril', kind = 'armor', supported = true, material = 'bonemold', upgradeable = true, craftable = true },
        ['indoril right gauntlet'] = { family = 'indoril', kind = 'armor', supported = true, material = 'bonemold', upgradeable = true, craftable = true },
        ['indoril pauldron left'] = { family = 'indoril', kind = 'armor', supported = true, material = 'bonemold', upgradeable = true, craftable = true },
        ['indoril pauldron right'] = { family = 'indoril', kind = 'armor', supported = true, material = 'bonemold', upgradeable = true, craftable = true },
        ['indoril shield'] = { family = 'indoril', kind = 'armor', supported = true, material = 'bonemold', upgradeable = true, craftable = true },
        ['t_de_ordinator_greaves_01'] = { family = 'indoril', kind = 'armor', supported = true, material = 'bonemold', upgradeable = true, craftable = true, note = 'td-gap-filler-vanilla-indoril-set' },

        ----------------------------------------------------------------------
        -- DWEMER
        ----------------------------------------------------------------------
        ['dwemer_bracer_left'] = { family = 'dwemer', kind = 'armor', supported = true, material = 'dwemer', upgradeable = true, craftable = true },
        ['dwemer_bracer_right'] = { family = 'dwemer', kind = 'armor', supported = true, material = 'dwemer', upgradeable = true, craftable = true },
        ['dwemer_pauldron_left'] = { family = 'dwemer', kind = 'armor', supported = true, material = 'dwemer', upgradeable = true, craftable = true },
        ['dwemer_pauldron_right'] = { family = 'dwemer', kind = 'armor', supported = true, material = 'dwemer', upgradeable = true, craftable = true },
        ['dwemer_helm'] = { family = 'dwemer', kind = 'armor', supported = true, material = 'dwemer', upgradeable = true, craftable = true },
        ['dwemer_boots'] = { family = 'dwemer', kind = 'armor', supported = true, material = 'dwemer', upgradeable = true, craftable = true },
        ['dwemer_greaves'] = { family = 'dwemer', kind = 'armor', supported = true, material = 'dwemer', upgradeable = true, craftable = true },
        ['dwemer_cuirass'] = { family = 'dwemer', kind = 'armor', supported = true, material = 'dwemer', upgradeable = true, craftable = true },
        ['dwemer_shield'] = { family = 'dwemer', kind = 'armor', supported = true, material = 'dwemer', upgradeable = true, craftable = true },
        ['dwarven shortsword'] = { family = 'dwemer', kind = 'weapon', supported = true, material = 'dwemer', upgradeable = true, craftable = true },
        ['dwarven mace'] = { family = 'dwemer', kind = 'weapon', supported = true, material = 'dwemer', upgradeable = true, craftable = true },
        ['dwarven war axe'] = { family = 'dwemer', kind = 'weapon', supported = true, material = 'dwemer', upgradeable = true, craftable = true },
        ['dwarven spear'] = { family = 'dwemer', kind = 'weapon', supported = true, material = 'dwemer', upgradeable = true, craftable = true },
        ['dwarven halberd'] = { family = 'dwemer', kind = 'weapon', supported = true, material = 'dwemer', upgradeable = true, craftable = true },
        ['dwarven claymore'] = { family = 'dwemer', kind = 'weapon', supported = true, material = 'dwemer', upgradeable = true, craftable = true },
        ['dwarven battle axe'] = { family = 'dwemer', kind = 'weapon', supported = true, material = 'dwemer', upgradeable = true, craftable = true },
        ['dwarven warhammer'] = { family = 'dwemer', kind = 'weapon', supported = true, material = 'dwemer', upgradeable = true, craftable = true },
        ['ab_w_dwrvdagger'] = { family = 'dwemer', kind = 'weapon', supported = true, material = 'dwemer', upgradeable = true, craftable = true },
        ['ab_w_dwrvlongsword'] = { family = 'dwemer', kind = 'weapon', supported = true, material = 'dwemer', upgradeable = true, craftable = true },
        ['ab_w_dwrvlongspear'] = { family = 'dwemer', kind = 'weapon', supported = true, material = 'dwemer', upgradeable = true, craftable = true },
        ['t_dwe_regular_greatmace_01'] = { family = 'dwemer', kind = 'weapon', supported = true, material = 'dwemer', upgradeable = true, craftable = true },
        ['ab_w_dwrvknife'] = { family = 'dwemer', kind = 'weapon', supported = true, material = 'dwemer', upgradeable = false, craftable = true },
        ['ab_w_dwrvstar'] = { family = 'dwemer', kind = 'weapon', supported = true, material = 'dwemer', upgradeable = false, craftable = true },
        ['t_dwe_regular_arrow_01'] = { family = 'dwemer', kind = 'weapon', supported = true, material = 'dwemer', upgradeable = false, craftable = true, note = 'ammunition-not-temperable' },
        ['ab_w_dwrvbolt'] = { family = 'dwemer', kind = 'weapon', supported = true, material = 'dwemer', upgradeable = false, craftable = true, note = 'ammunition-not-temperable' },
        ['dwarven crossbow'] = { family = 'dwemer', kind = 'weapon', supported = true, material = 'dwemer', rangedClass = 'heavy', upgradeable = true, craftable = true },
        ['t_dwe_regular_longbow_01'] = { family = 'dwemer', kind = 'weapon', supported = true, material = 'dwemer', rangedClass = 'heavy', upgradeable = true, craftable = true },

        ----------------------------------------------------------------------
        -- ORCISH
        ----------------------------------------------------------------------
        ['orcish_bracer_left'] = { family = 'orcish', kind = 'armor', supported = true, material = 'orcish', upgradeable = true, craftable = true },
        ['orcish_bracer_right'] = { family = 'orcish', kind = 'armor', supported = true, material = 'orcish', upgradeable = true, craftable = true },
        ['orcish_pauldron_left'] = { family = 'orcish', kind = 'armor', supported = true, material = 'orcish', upgradeable = true, craftable = true },
        ['orcish_pauldron_right'] = { family = 'orcish', kind = 'armor', supported = true, material = 'orcish', upgradeable = true, craftable = true },
        ['orcish_helm'] = { family = 'orcish', kind = 'armor', supported = true, material = 'orcish', upgradeable = true, craftable = true },
        ['orcish_boots'] = { family = 'orcish', kind = 'armor', supported = true, material = 'orcish', upgradeable = true, craftable = true },
        ['orcish_greaves'] = { family = 'orcish', kind = 'armor', supported = true, material = 'orcish', upgradeable = true, craftable = true },
        ['orcish_cuirass'] = { family = 'orcish', kind = 'armor', supported = true, material = 'orcish', upgradeable = true, craftable = true },
        ['orcish_towershield'] = { family = 'orcish', kind = 'armor', supported = true, material = 'orcish', upgradeable = true, craftable = true },
        ['orcish battle axe'] = { family = 'orcish', kind = 'weapon', supported = true, material = 'orcish', upgradeable = true, craftable = true },
        ['orcish warhammer'] = { family = 'orcish', kind = 'weapon', supported = true, material = 'orcish', upgradeable = true, craftable = true },
        ['t_orc_regular_waraxe_01'] = { family = 'orcish', kind = 'weapon', supported = true, material = 'orcish', upgradeable = true, craftable = true, note = 'td-gap-filler-1h-axe' },
        ['ab_w_orcishmace'] = { family = 'orcish', kind = 'weapon', supported = true, material = 'orcish', upgradeable = true, craftable = true },
        ['t_orc_regular_dagger_01'] = { family = 'orcish', kind = 'weapon', supported = true, material = 'orcish', upgradeable = true, craftable = true },
        ['t_orc_regular_shortsword_01'] = { family = 'orcish', kind = 'weapon', supported = true, material = 'orcish', upgradeable = true, craftable = true },
        ['t_orc_regular_longsword_01'] = { family = 'orcish', kind = 'weapon', supported = true, material = 'orcish', upgradeable = true, craftable = true },
        ['t_orc_regular_claymore_01'] = { family = 'orcish', kind = 'weapon', supported = true, material = 'orcish', upgradeable = true, craftable = true },
        ['t_orc_regular_halberd_01'] = { family = 'orcish', kind = 'weapon', supported = true, material = 'orcish', upgradeable = true, craftable = true },
        ['t_orc_regular_longspear_01'] = { family = 'orcish', kind = 'weapon', supported = true, material = 'orcish', upgradeable = true, craftable = true },
        ['t_orc_regular_throwingknife_01'] = { family = 'orcish', kind = 'weapon', supported = true, material = 'orcish', upgradeable = false, craftable = true },
        ['t_orc_regular_throwingstar_01'] = { family = 'orcish', kind = 'weapon', supported = true, material = 'orcish', upgradeable = false, craftable = true },
        ['orcish bolt'] = { family = 'orcish', kind = 'weapon', supported = true, material = 'orcish', upgradeable = false, craftable = true, note = 'ammunition-not-temperable' },
        ['ab_w_orcisharrow'] = { family = 'orcish', kind = 'weapon', supported = true, material = 'orcish', upgradeable = false, craftable = true, note = 'ammunition-not-temperable' },
        ['t_orc_regular_bow_01'] = { family = 'orcish', kind = 'weapon', supported = true, material = 'orcish', rangedClass = 'heavy', upgradeable = true, craftable = true, note = 'td-orcish-short-bow-heavy-construction' },
        ['t_orc_regular_crossbow_01'] = { family = 'orcish', kind = 'weapon', supported = true, material = 'orcish', rangedClass = 'heavy', upgradeable = true, craftable = true },

        ----------------------------------------------------------------------
        -- ADAMANTIUM
        ----------------------------------------------------------------------
        ['adamantium_bracer_left'] = { family = 'adamantium', kind = 'armor', supported = true, material = 'adamantium', upgradeable = true, craftable = true },
        ['adamantium_bracer_right'] = { family = 'adamantium', kind = 'armor', supported = true, material = 'adamantium', upgradeable = true, craftable = true },
        ['adamantium_pauldron_left'] = { family = 'adamantium', kind = 'armor', supported = true, material = 'adamantium', upgradeable = true, craftable = true },
        ['adamantium_pauldron_right'] = { family = 'adamantium', kind = 'armor', supported = true, material = 'adamantium', upgradeable = true, craftable = true },
        ['adamantium_helm'] = { family = 'adamantium', kind = 'armor', supported = true, material = 'adamantium', upgradeable = true, craftable = true },
        ['addamantium_helm'] = { family = 'adamantium', kind = 'armor', supported = true, material = 'adamantium', upgradeable = true, craftable = false, note = 'duplicate-record-same-adamantium-temper-no-duplicate-recipe' },
        ['adamantium boots'] = { family = 'adamantium', kind = 'armor', supported = true, material = 'adamantium', upgradeable = true, craftable = true },
        ['adamantium_greaves'] = { family = 'adamantium', kind = 'armor', supported = true, material = 'adamantium', upgradeable = true, craftable = true },
        ['adamantium_cuirass'] = { family = 'adamantium', kind = 'armor', supported = true, material = 'adamantium', upgradeable = true, craftable = true },
        ['adamantium_shortsword'] = { family = 'adamantium', kind = 'weapon', supported = true, material = 'adamantium', upgradeable = true, craftable = true },
        ['adamantium_mace'] = { family = 'adamantium', kind = 'weapon', supported = true, material = 'adamantium', upgradeable = true, craftable = true },
        ['adamantium_spear'] = { family = 'adamantium', kind = 'weapon', supported = true, material = 'adamantium', upgradeable = true, craftable = true },
        ['adamantium_claymore'] = { family = 'adamantium', kind = 'weapon', supported = true, material = 'adamantium', upgradeable = true, craftable = true },
        ['adamantium_axe'] = { family = 'adamantium', kind = 'weapon', supported = true, material = 'adamantium', upgradeable = true, craftable = true },
        ['t_com_adamant_dagger_01'] = { family = 'adamantium', kind = 'weapon', supported = true, material = 'adamantium', upgradeable = true, craftable = true },
        ['t_com_adamant_longsword_01'] = { family = 'adamantium', kind = 'weapon', supported = true, material = 'adamantium', upgradeable = true, craftable = true },
        ['t_com_adamant_broadsword_01'] = { family = 'adamantium', kind = 'weapon', supported = true, material = 'adamantium', upgradeable = true, craftable = true },
        ['t_com_adamant_waraxe_01'] = { family = 'adamantium', kind = 'weapon', supported = true, material = 'adamantium', upgradeable = true, craftable = true },
        ['t_com_adamant_warhammer_01'] = { family = 'adamantium', kind = 'weapon', supported = true, material = 'adamantium', upgradeable = true, craftable = true },
        ['t_com_adamant_halberd_01'] = { family = 'adamantium', kind = 'weapon', supported = true, material = 'adamantium', upgradeable = true, craftable = true },
        ['t_com_adamant_knife'] = { family = 'adamantium', kind = 'weapon', supported = true, material = 'adamantium', upgradeable = false, craftable = true },
        ['t_com_adamant_star'] = { family = 'adamantium', kind = 'weapon', supported = true, material = 'adamantium', upgradeable = false, craftable = true },
        ['t_com_adamant_dart'] = { family = 'adamantium', kind = 'weapon', supported = true, material = 'adamantium', upgradeable = false, craftable = true },
        ['t_com_adamant_arrow_01'] = { family = 'adamantium', kind = 'weapon', supported = true, material = 'adamantium', upgradeable = false, craftable = true, note = 'ammunition-not-temperable' },
        ['t_com_adamant_bolt_01'] = { family = 'adamantium', kind = 'weapon', supported = true, material = 'adamantium', upgradeable = false, craftable = true, note = 'ammunition-not-temperable' },
        ['t_com_adamant_bow_01'] = { family = 'adamantium', kind = 'weapon', supported = true, material = 'adamantium', rangedClass = 'heavy', upgradeable = true, craftable = true },
        ['t_com_adamant_crossbow_01'] = { family = 'adamantium', kind = 'weapon', supported = true, material = 'adamantium', rangedClass = 'heavy', upgradeable = true, craftable = true },

        ----------------------------------------------------------------------
        -- GLASS
        ----------------------------------------------------------------------
        ['glass_bracer_left'] = { family = 'glass', kind = 'armor', supported = true, material = 'glass', upgradeable = true, craftable = true },
        ['glass_bracer_right'] = { family = 'glass', kind = 'armor', supported = true, material = 'glass', upgradeable = true, craftable = true },
        ['glass_pauldron_left'] = { family = 'glass', kind = 'armor', supported = true, material = 'glass', upgradeable = true, craftable = true },
        ['glass_pauldron_right'] = { family = 'glass', kind = 'armor', supported = true, material = 'glass', upgradeable = true, craftable = true },
        ['glass_helm'] = { family = 'glass', kind = 'armor', supported = true, material = 'glass', upgradeable = true, craftable = true },
        ['glass_boots'] = { family = 'glass', kind = 'armor', supported = true, material = 'glass', upgradeable = true, craftable = true },
        ['glass_greaves'] = { family = 'glass', kind = 'armor', supported = true, material = 'glass', upgradeable = true, craftable = true },
        ['glass_cuirass'] = { family = 'glass', kind = 'armor', supported = true, material = 'glass', upgradeable = true, craftable = true },
        ['glass_shield'] = { family = 'glass', kind = 'armor', supported = true, material = 'glass', upgradeable = true, craftable = true },
        ['glass_towershield'] = { family = 'glass', kind = 'armor', supported = true, material = 'glass', upgradeable = true, craftable = true },
        ['glass dagger'] = { family = 'glass', kind = 'weapon', supported = true, material = 'glass', upgradeable = true, craftable = true },
        ['glass longsword'] = { family = 'glass', kind = 'weapon', supported = true, material = 'glass', upgradeable = true, craftable = true },
        ['glass staff'] = { family = 'glass', kind = 'weapon', supported = true, material = 'glass', upgradeable = true, craftable = true },
        ['glass war axe'] = { family = 'glass', kind = 'weapon', supported = true, material = 'glass', upgradeable = true, craftable = true },
        ['glass halberd'] = { family = 'glass', kind = 'weapon', supported = true, material = 'glass', upgradeable = true, craftable = true },
        ['glass claymore'] = { family = 'glass', kind = 'weapon', supported = true, material = 'glass', upgradeable = true, craftable = true },
        ['t_de_glass_shortsword_01'] = { family = 'glass', kind = 'weapon', supported = true, material = 'glass', upgradeable = true, craftable = true },
        ['ab_w_glassmace'] = { family = 'glass', kind = 'weapon', supported = true, material = 'glass', upgradeable = true, craftable = true },
        ['ab_w_glassbattleaxe'] = { family = 'glass', kind = 'weapon', supported = true, material = 'glass', upgradeable = true, craftable = true },
        ['ab_w_glasswarhammer'] = { family = 'glass', kind = 'weapon', supported = true, material = 'glass', upgradeable = true, craftable = true },
        ['ab_w_glassspear'] = { family = 'glass', kind = 'weapon', supported = true, material = 'glass', upgradeable = true, craftable = true },
        ['t_de_glass_longspear_01'] = { family = 'glass', kind = 'weapon', supported = true, material = 'glass', upgradeable = true, craftable = true },
        ['ab_w_glasskatana'] = { family = 'glass', kind = 'weapon', supported = true, material = 'glass', upgradeable = true, craftable = true },
        ['ab_w_glassdkatana'] = { family = 'glass', kind = 'weapon', supported = true, material = 'glass', upgradeable = true, craftable = true },
        ['ab_w_glasstanto'] = { family = 'glass', kind = 'weapon', supported = true, material = 'glass', upgradeable = true, craftable = true },
        ['ab_w_glasswakizashi'] = { family = 'glass', kind = 'weapon', supported = true, material = 'glass', upgradeable = true, craftable = true },
        ['ab_w_glassdart'] = { family = 'glass', kind = 'weapon', supported = true, material = 'glass', upgradeable = false, craftable = true },
        ['glass throwing knife'] = { family = 'glass', kind = 'weapon', supported = true, material = 'glass', upgradeable = false, craftable = true },
        ['glass throwing star'] = { family = 'glass', kind = 'weapon', supported = true, material = 'glass', upgradeable = false, craftable = true },
        ['glass arrow'] = { family = 'glass', kind = 'weapon', supported = true, material = 'glass', upgradeable = false, craftable = true, note = 'ammunition-not-temperable' },
        ['t_de_glass_bolt_01'] = { family = 'glass', kind = 'weapon', supported = true, material = 'glass', upgradeable = false, craftable = true, note = 'ammunition-not-temperable' },
        ['t_de_glass_bow_01'] = { family = 'glass', kind = 'weapon', supported = true, material = 'glass', rangedClass = 'light', upgradeable = true, craftable = true },

        ----------------------------------------------------------------------
        -- EBONY
        ----------------------------------------------------------------------
        ['ebony_bracer_left'] = { family = 'ebony', kind = 'armor', supported = true, material = 'ebony', upgradeable = true, craftable = true },
        ['ebony_bracer_right'] = { family = 'ebony', kind = 'armor', supported = true, material = 'ebony', upgradeable = true, craftable = true },
        ['ebony_pauldron_left'] = { family = 'ebony', kind = 'armor', supported = true, material = 'ebony', upgradeable = true, craftable = true },
        ['ebony_pauldron_right'] = { family = 'ebony', kind = 'armor', supported = true, material = 'ebony', upgradeable = true, craftable = true },
        ['ebony_closed_helm'] = { family = 'ebony', kind = 'armor', supported = true, material = 'ebony', upgradeable = true, craftable = true },
        ['ebony_boots'] = { family = 'ebony', kind = 'armor', supported = true, material = 'ebony', upgradeable = true, craftable = true },
        ['ebony_greaves'] = { family = 'ebony', kind = 'armor', supported = true, material = 'ebony', upgradeable = true, craftable = true },
        ['ebony_cuirass'] = { family = 'ebony', kind = 'armor', supported = true, material = 'ebony', upgradeable = true, craftable = true },
        ['ebony_shield'] = { family = 'ebony', kind = 'armor', supported = true, material = 'ebony', upgradeable = true, craftable = true },
        ['ebony_towershield'] = { family = 'ebony', kind = 'armor', supported = true, material = 'ebony', upgradeable = true, craftable = true },
        ['ebony shortsword'] = { family = 'ebony', kind = 'weapon', supported = true, material = 'ebony', upgradeable = true, craftable = true },
        ['ebony longsword'] = { family = 'ebony', kind = 'weapon', supported = true, material = 'ebony', upgradeable = true, craftable = true },
        ['ebony broadsword'] = { family = 'ebony', kind = 'weapon', supported = true, material = 'ebony', upgradeable = true, craftable = true },
        ['ebony scimitar'] = { family = 'ebony', kind = 'weapon', supported = true, material = 'ebony', upgradeable = true, craftable = true },
        ['ebony mace'] = { family = 'ebony', kind = 'weapon', supported = true, material = 'ebony', upgradeable = true, craftable = true },
        ['ebony spear'] = { family = 'ebony', kind = 'weapon', supported = true, material = 'ebony', upgradeable = true, craftable = true },
        ['ebony staff'] = { family = 'ebony', kind = 'weapon', supported = true, material = 'ebony', upgradeable = true, craftable = true },
        ['ebony war axe'] = { family = 'ebony', kind = 'weapon', supported = true, material = 'ebony', upgradeable = true, craftable = true },
        ['ab_w_ebonydagger'] = { family = 'ebony', kind = 'weapon', supported = true, material = 'ebony', upgradeable = true, craftable = true },
        ['ab_w_ebonyclaymore'] = { family = 'ebony', kind = 'weapon', supported = true, material = 'ebony', upgradeable = true, craftable = true },
        ['t_de_ebony_battleaxe_01'] = { family = 'ebony', kind = 'weapon', supported = true, material = 'ebony', upgradeable = true, craftable = true, note = 'td-gap-filler-2h-axe' },
        ['ab_w_ebonywarhammer'] = { family = 'ebony', kind = 'weapon', supported = true, material = 'ebony', upgradeable = true, craftable = true },
        ['ab_w_ebonyhalberd'] = { family = 'ebony', kind = 'weapon', supported = true, material = 'ebony', upgradeable = true, craftable = true },
        ['ab_w_ebonykatana'] = { family = 'ebony', kind = 'weapon', supported = true, material = 'ebony', upgradeable = true, craftable = true },
        ['ab_w_ebonydaikatana'] = { family = 'ebony', kind = 'weapon', supported = true, material = 'ebony', upgradeable = true, craftable = true },
        ['ab_w_ebonytanto'] = { family = 'ebony', kind = 'weapon', supported = true, material = 'ebony', upgradeable = true, craftable = true },
        ['ab_w_ebonywakizashi'] = { family = 'ebony', kind = 'weapon', supported = true, material = 'ebony', upgradeable = true, craftable = true },
        ['ab_w_ebonyknife'] = { family = 'ebony', kind = 'weapon', supported = true, material = 'ebony', upgradeable = false, craftable = true },
        ['ebony dart'] = { family = 'ebony', kind = 'weapon', supported = true, material = 'ebony', upgradeable = false, craftable = true },
        ['ebony throwing star'] = { family = 'ebony', kind = 'weapon', supported = true, material = 'ebony', upgradeable = false, craftable = true },
        ['ebony arrow'] = { family = 'ebony', kind = 'weapon', supported = true, material = 'ebony', upgradeable = false, craftable = true, note = 'ammunition-not-temperable' },
        ['ab_w_ebonybolt'] = { family = 'ebony', kind = 'weapon', supported = true, material = 'ebony', upgradeable = false, craftable = true, note = 'ammunition-not-temperable' },
        ['ab_w_ebonybow'] = { family = 'ebony', kind = 'weapon', supported = true, material = 'ebony', rangedClass = 'heavy', upgradeable = true, craftable = true },
        ['t_de_ebony_crossbow_01'] = { family = 'ebony', kind = 'weapon', supported = true, material = 'ebony', rangedClass = 'heavy', upgradeable = true, craftable = true },

        ----------------------------------------------------------------------
        -- DAEDRIC
        ----------------------------------------------------------------------
        ['daedric_gauntlet_left'] = { family = 'daedric', kind = 'armor', supported = true, material = 'daedric', upgradeable = true, craftable = true },
        ['daedric_gauntlet_right'] = { family = 'daedric', kind = 'armor', supported = true, material = 'daedric', upgradeable = true, craftable = true },
        ['daedric_pauldron_left'] = { family = 'daedric', kind = 'armor', supported = true, material = 'daedric', upgradeable = true, craftable = true },
        ['daedric_pauldron_right'] = { family = 'daedric', kind = 'armor', supported = true, material = 'daedric', upgradeable = true, craftable = true },
        ['daedric_god_helm'] = { family = 'daedric', kind = 'armor', supported = true, material = 'daedric', upgradeable = true, craftable = true },
        ['daedric_fountain_helm'] = { family = 'daedric', kind = 'armor', supported = true, material = 'daedric', upgradeable = true, craftable = true },
        ['daedric_terrifying_helm'] = { family = 'daedric', kind = 'armor', supported = true, material = 'daedric', upgradeable = true, craftable = true },
        ['daedric_boots'] = { family = 'daedric', kind = 'armor', supported = true, material = 'daedric', upgradeable = true, craftable = true },
        ['daedric_greaves'] = { family = 'daedric', kind = 'armor', supported = true, material = 'daedric', upgradeable = true, craftable = true },
        ['daedric_cuirass'] = { family = 'daedric', kind = 'armor', supported = true, material = 'daedric', upgradeable = true, craftable = true },
        ['daedric_shield'] = { family = 'daedric', kind = 'armor', supported = true, material = 'daedric', upgradeable = true, craftable = true },
        ['daedric_towershield'] = { family = 'daedric', kind = 'armor', supported = true, material = 'daedric', upgradeable = true, craftable = true },
        ['daedric dagger'] = { family = 'daedric', kind = 'weapon', supported = true, material = 'daedric', upgradeable = true, craftable = true },
        ['daedric tanto'] = { family = 'daedric', kind = 'weapon', supported = true, material = 'daedric', upgradeable = true, craftable = true },
        ['daedric shortsword'] = { family = 'daedric', kind = 'weapon', supported = true, material = 'daedric', upgradeable = true, craftable = true },
        ['daedric wakizashi'] = { family = 'daedric', kind = 'weapon', supported = true, material = 'daedric', upgradeable = true, craftable = true },
        ['daedric longsword'] = { family = 'daedric', kind = 'weapon', supported = true, material = 'daedric', upgradeable = true, craftable = true },
        ['daedric katana'] = { family = 'daedric', kind = 'weapon', supported = true, material = 'daedric', upgradeable = true, craftable = true },
        ['daedric club'] = { family = 'daedric', kind = 'weapon', supported = true, material = 'daedric', upgradeable = true, craftable = true },
        ['daedric mace'] = { family = 'daedric', kind = 'weapon', supported = true, material = 'daedric', upgradeable = true, craftable = true },
        ['daedric staff'] = { family = 'daedric', kind = 'weapon', supported = true, material = 'daedric', upgradeable = true, craftable = true },
        ['daedric spear'] = { family = 'daedric', kind = 'weapon', supported = true, material = 'daedric', upgradeable = true, craftable = true },
        ['daedric war axe'] = { family = 'daedric', kind = 'weapon', supported = true, material = 'daedric', upgradeable = true, craftable = true },
        ['daedric dai-katana'] = { family = 'daedric', kind = 'weapon', supported = true, material = 'daedric', upgradeable = true, craftable = true },
        ['daedric claymore'] = { family = 'daedric', kind = 'weapon', supported = true, material = 'daedric', upgradeable = true, craftable = true },
        ['daedric battle axe'] = { family = 'daedric', kind = 'weapon', supported = true, material = 'daedric', upgradeable = true, craftable = true },
        ['daedric warhammer'] = { family = 'daedric', kind = 'weapon', supported = true, material = 'daedric', upgradeable = true, craftable = true },
        ['daedric dart'] = { family = 'daedric', kind = 'weapon', supported = true, material = 'daedric', upgradeable = false, craftable = true },
        ['ab_w_daedrichalberd'] = { family = 'daedric', kind = 'weapon', supported = true, material = 'daedric', upgradeable = true, craftable = true },
        ['ab_w_daelongpear'] = { family = 'daedric', kind = 'weapon', supported = true, material = 'daedric', upgradeable = true, craftable = true },
        ['ab_w_daedricknife'] = { family = 'daedric', kind = 'weapon', supported = true, material = 'daedric', upgradeable = false, craftable = true },
        ['ab_w_daedricstar'] = { family = 'daedric', kind = 'weapon', supported = true, material = 'daedric', upgradeable = false, craftable = true },
        ['daedric arrow'] = { family = 'daedric', kind = 'weapon', supported = true, material = 'daedric', upgradeable = false, craftable = true, note = 'ammunition-not-temperable' },
        ['t_dae_regular_bolt_01'] = { family = 'daedric', kind = 'weapon', supported = true, material = 'daedric', upgradeable = false, craftable = true, note = 'ammunition-not-temperable' },
        ['daedric long bow'] = { family = 'daedric', kind = 'weapon', supported = true, material = 'daedric', rangedClass = 'heavy', upgradeable = true, craftable = true },
        ['t_dae_regular_crossbow_01'] = { family = 'daedric', kind = 'weapon', supported = true, material = 'daedric', rangedClass = 'heavy', upgradeable = true, craftable = true },

        ----------------------------------------------------------------------
        -- NORDIC FUR / LEATHER (found-only, Basic tempering)
        ----------------------------------------------------------------------
        ['fur_boots'] = { family = 'nordic_fur', kind = 'armor', supported = true, material = 'leather', upgradeable = true, craftable = false, note = 'found-only-leather-temper' },
        ['fur_bracer_left'] = { family = 'nordic_fur', kind = 'armor', supported = true, material = 'leather', upgradeable = true, craftable = false, note = 'found-only-leather-temper' },
        ['fur_bracer_right'] = { family = 'nordic_fur', kind = 'armor', supported = true, material = 'leather', upgradeable = true, craftable = false, note = 'found-only-leather-temper' },
        ['fur_cuirass'] = { family = 'nordic_fur', kind = 'armor', supported = true, material = 'leather', upgradeable = true, craftable = false, note = 'found-only-leather-temper' },
        ['fur_bearskin_cuirass'] = { family = 'nordic_fur', kind = 'armor', supported = true, material = 'leather', upgradeable = true, craftable = false, note = 'found-only-leather-temper' },
        ['fur_gauntlet_left'] = { family = 'nordic_fur', kind = 'armor', supported = true, material = 'leather', upgradeable = true, craftable = false, note = 'found-only-leather-temper' },
        ['fur_gauntlet_right'] = { family = 'nordic_fur', kind = 'armor', supported = true, material = 'leather', upgradeable = true, craftable = false, note = 'found-only-leather-temper' },
        ['fur_greaves'] = { family = 'nordic_fur', kind = 'armor', supported = true, material = 'leather', upgradeable = true, craftable = false, note = 'found-only-leather-temper' },
        ['fur_helm'] = { family = 'nordic_fur', kind = 'armor', supported = true, material = 'leather', upgradeable = true, craftable = false, note = 'found-only-leather-temper' },
        ['fur_pauldron_left'] = { family = 'nordic_fur', kind = 'armor', supported = true, material = 'leather', upgradeable = true, craftable = false, note = 'found-only-leather-temper' },
        ['fur_pauldron_right'] = { family = 'nordic_fur', kind = 'armor', supported = true, material = 'leather', upgradeable = true, craftable = false, note = 'found-only-leather-temper' },
        ['nordic_leather_shield'] = { family = 'nordic_fur', kind = 'armor', supported = true, material = 'leather', upgradeable = true, craftable = false, note = 'found-only-leather-temper' },

        ----------------------------------------------------------------------
        -- TROLLBONE (found-only, Bone Armor tempering)
        ----------------------------------------------------------------------
        ['trollbone_cuirass'] = { family = 'trollbone', kind = 'armor', supported = true, material = 'bone', upgradeable = true, craftable = false, note = 'found-only-bonemeal-temper' },
        ['trollbone_helm'] = { family = 'trollbone', kind = 'armor', supported = true, material = 'bone', upgradeable = true, craftable = false, note = 'found-only-bonemeal-temper' },
        ['trollbone_shield'] = { family = 'trollbone', kind = 'armor', supported = true, material = 'bone', upgradeable = true, craftable = false, note = 'found-only-bonemeal-temper' },

        ----------------------------------------------------------------------
        -- NORDIC IRON + RINGMAIL (found-only, Iron tempering)
        ----------------------------------------------------------------------
        ['nordic_iron_cuirass'] = { family = 'nordic_iron', kind = 'armor', supported = true, material = 'iron', upgradeable = true, craftable = false, note = 'found-only-iron-temper' },
        ['nordic_iron_helm'] = { family = 'nordic_iron', kind = 'armor', supported = true, material = 'iron', upgradeable = true, craftable = false, note = 'found-only-iron-temper' },
        ['nordic_ringmail_cuirass'] = { family = 'nordic_ringmail', kind = 'armor', supported = true, material = 'iron', upgradeable = true, craftable = false, note = 'found-only-iron-temper' },

        ----------------------------------------------------------------------
        -- DARK BROTHERHOOD (faction gear: no craft, no temper)
        ----------------------------------------------------------------------
        ['darkbrotherhood boots'] = { family = 'dark_brotherhood', kind = 'armor', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'faction-locked-no-temper' },
        ['darkbrotherhood cuirass'] = { family = 'dark_brotherhood', kind = 'armor', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'faction-locked-no-temper' },
        ['darkbrotherhood gauntlet_l'] = { family = 'dark_brotherhood', kind = 'armor', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'faction-locked-no-temper' },
        ['darkbrotherhood gauntlet_r'] = { family = 'dark_brotherhood', kind = 'armor', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'faction-locked-no-temper' },
        ['darkbrotherhood greaves'] = { family = 'dark_brotherhood', kind = 'armor', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'faction-locked-no-temper' },
        ['darkbrotherhood helm'] = { family = 'dark_brotherhood', kind = 'armor', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'faction-locked-no-temper' },
        ['darkbrotherhood pauldron_l'] = { family = 'dark_brotherhood', kind = 'armor', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'faction-locked-no-temper' },
        ['darkbrotherhood pauldron_r'] = { family = 'dark_brotherhood', kind = 'armor', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'faction-locked-no-temper' },

        ----------------------------------------------------------------------
        -- ROYAL GUARD (faction gear: no craft, no temper)
        ----------------------------------------------------------------------
        ['helsethguard_boots'] = { family = 'royal_guard', kind = 'armor', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'faction-locked-no-temper' },
        ['helsethguard_cuirass'] = { family = 'royal_guard', kind = 'armor', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'faction-locked-no-temper' },
        ['helsethguard_gauntlet_left'] = { family = 'royal_guard', kind = 'armor', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'faction-locked-no-temper' },
        ['helsethguard_gauntlet_right'] = { family = 'royal_guard', kind = 'armor', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'faction-locked-no-temper' },
        ['helsethguard_greaves'] = { family = 'royal_guard', kind = 'armor', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'faction-locked-no-temper' },
        ['helsethguard_helmet'] = { family = 'royal_guard', kind = 'armor', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'faction-locked-no-temper' },
        ['helsethguard_pauldron_left'] = { family = 'royal_guard', kind = 'armor', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'faction-locked-no-temper' },
        ['helsethguard_pauldron_right'] = { family = 'royal_guard', kind = 'armor', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'faction-locked-no-temper' },

        ----------------------------------------------------------------------
        -- HER HAND / ALMALEXIA'S HAND (faction gear: no craft; Ebony tempering)
        ----------------------------------------------------------------------
        ['indoril_almalexia_boots'] = { family = 'her_hand', kind = 'armor', supported = true, material = 'chitin', temperMaterial = 'ebony', materialPerk = 'requiem.smithing.ebony', upgradeable = true, craftable = false, policyReviewed = true, materialState = 'known', smithingPolicy = 'temper_only', note = 'faction-found-only-ebony-temper' },
        ['indoril_almalexia_cuirass'] = { family = 'her_hand', kind = 'armor', supported = true, material = 'chitin', temperMaterial = 'ebony', materialPerk = 'requiem.smithing.ebony', upgradeable = true, craftable = false, policyReviewed = true, materialState = 'known', smithingPolicy = 'temper_only', note = 'faction-found-only-ebony-temper' },
        ['indoril_almalexia_gauntlet_l'] = { family = 'her_hand', kind = 'armor', supported = true, material = 'chitin', temperMaterial = 'ebony', materialPerk = 'requiem.smithing.ebony', upgradeable = true, craftable = false, policyReviewed = true, materialState = 'known', smithingPolicy = 'temper_only', note = 'faction-found-only-ebony-temper' },
        ['indoril_almalexia_gauntlet_r'] = { family = 'her_hand', kind = 'armor', supported = true, material = 'chitin', temperMaterial = 'ebony', materialPerk = 'requiem.smithing.ebony', upgradeable = true, craftable = false, policyReviewed = true, materialState = 'known', smithingPolicy = 'temper_only', note = 'faction-found-only-ebony-temper' },
        ['indoril_almalexia_greaves'] = { family = 'her_hand', kind = 'armor', supported = true, material = 'chitin', temperMaterial = 'ebony', materialPerk = 'requiem.smithing.ebony', upgradeable = true, craftable = false, policyReviewed = true, materialState = 'known', smithingPolicy = 'temper_only', note = 'faction-found-only-ebony-temper' },
        ['indoril_almalexia_helmet'] = { family = 'her_hand', kind = 'armor', supported = true, material = 'chitin', temperMaterial = 'ebony', materialPerk = 'requiem.smithing.ebony', upgradeable = true, craftable = false, policyReviewed = true, materialState = 'known', smithingPolicy = 'temper_only', note = 'faction-found-only-ebony-temper' },
        ['indoril_almalexia_pauldron_l'] = { family = 'her_hand', kind = 'armor', supported = true, material = 'chitin', temperMaterial = 'ebony', materialPerk = 'requiem.smithing.ebony', upgradeable = true, craftable = false, policyReviewed = true, materialState = 'known', smithingPolicy = 'temper_only', note = 'faction-found-only-ebony-temper' },
        ['indoril_almalexia_pauldron_r'] = { family = 'her_hand', kind = 'armor', supported = true, material = 'chitin', temperMaterial = 'ebony', materialPerk = 'requiem.smithing.ebony', upgradeable = true, craftable = false, policyReviewed = true, materialState = 'known', smithingPolicy = 'temper_only', note = 'faction-found-only-ebony-temper' },
        ['indoril_almalexia_shield'] = { family = 'her_hand', kind = 'armor', supported = true, material = 'chitin', temperMaterial = 'ebony', materialPerk = 'requiem.smithing.ebony', upgradeable = true, craftable = false, policyReviewed = true, materialState = 'known', smithingPolicy = 'temper_only', note = 'faction-found-only-ebony-temper' },
        ['indoril_mh_guard_boots'] = { family = 'her_hand', kind = 'armor', supported = true, material = 'chitin', temperMaterial = 'ebony', materialPerk = 'requiem.smithing.ebony', upgradeable = true, craftable = false, policyReviewed = true, materialState = 'known', smithingPolicy = 'temper_only', note = 'faction-found-only-ebony-temper' },
        ['indoril_mh_guard_cuirass'] = { family = 'her_hand', kind = 'armor', supported = true, material = 'chitin', temperMaterial = 'ebony', materialPerk = 'requiem.smithing.ebony', upgradeable = true, craftable = false, policyReviewed = true, materialState = 'known', smithingPolicy = 'temper_only', note = 'faction-found-only-ebony-temper' },
        ['indoril_mh_guard_gauntlet_l'] = { family = 'her_hand', kind = 'armor', supported = true, material = 'chitin', temperMaterial = 'ebony', materialPerk = 'requiem.smithing.ebony', upgradeable = true, craftable = false, policyReviewed = true, materialState = 'known', smithingPolicy = 'temper_only', note = 'faction-found-only-ebony-temper' },
        ['indoril_mh_guard_gauntlet_r'] = { family = 'her_hand', kind = 'armor', supported = true, material = 'chitin', temperMaterial = 'ebony', materialPerk = 'requiem.smithing.ebony', upgradeable = true, craftable = false, policyReviewed = true, materialState = 'known', smithingPolicy = 'temper_only', note = 'faction-found-only-ebony-temper' },
        ['indoril_mh_guard_greaves'] = { family = 'her_hand', kind = 'armor', supported = true, material = 'chitin', temperMaterial = 'ebony', materialPerk = 'requiem.smithing.ebony', upgradeable = true, craftable = false, policyReviewed = true, materialState = 'known', smithingPolicy = 'temper_only', note = 'faction-found-only-ebony-temper' },
        ['indoril_mh_guard_helmet'] = { family = 'her_hand', kind = 'armor', supported = true, material = 'chitin', temperMaterial = 'ebony', materialPerk = 'requiem.smithing.ebony', upgradeable = true, craftable = false, policyReviewed = true, materialState = 'known', smithingPolicy = 'temper_only', note = 'faction-found-only-ebony-temper' },
        ['indoril_mh_guard_pauldron_l'] = { family = 'her_hand', kind = 'armor', supported = true, material = 'chitin', temperMaterial = 'ebony', materialPerk = 'requiem.smithing.ebony', upgradeable = true, craftable = false, policyReviewed = true, materialState = 'known', smithingPolicy = 'temper_only', note = 'faction-found-only-ebony-temper' },
        ['indoril_mh_guard_pauldron_r'] = { family = 'her_hand', kind = 'armor', supported = true, material = 'chitin', temperMaterial = 'ebony', materialPerk = 'requiem.smithing.ebony', upgradeable = true, craftable = false, policyReviewed = true, materialState = 'known', smithingPolicy = 'temper_only', note = 'faction-found-only-ebony-temper' },
        ['indoril_mh_guard_shield'] = { family = 'her_hand', kind = 'armor', supported = true, material = 'chitin', temperMaterial = 'ebony', materialPerk = 'requiem.smithing.ebony', upgradeable = true, craftable = false, policyReviewed = true, materialState = 'known', smithingPolicy = 'temper_only', note = 'faction-found-only-ebony-temper' },

        ----------------------------------------------------------------------
        -- BLOODMOON HIDE ARMOR (Basic Smithing + recipe books)
        ----------------------------------------------------------------------
        ['bm bear boots'] = { family = 'bear_armor', kind = 'armor', supported = true, material = 'bear', upgradeable = true, craftable = true, note = 'basic-hide-craft' },
        ['bm bear cuirass'] = { family = 'bear_armor', kind = 'armor', supported = true, material = 'bear', upgradeable = true, craftable = true, note = 'basic-hide-craft' },
        ['bm bear greaves'] = { family = 'bear_armor', kind = 'armor', supported = true, material = 'bear', upgradeable = true, craftable = true, note = 'basic-hide-craft' },
        ['bm bear helmet'] = { family = 'bear_armor', kind = 'armor', supported = true, material = 'bear', upgradeable = true, craftable = true, note = 'basic-hide-craft' },
        ['bm bear left gauntlet'] = { family = 'bear_armor', kind = 'armor', supported = true, material = 'bear', upgradeable = true, craftable = true, note = 'basic-hide-craft' },
        ['bm bear left pauldron'] = { family = 'bear_armor', kind = 'armor', supported = true, material = 'bear', upgradeable = true, craftable = true, note = 'basic-hide-craft' },
        ['bm bear right gauntlet'] = { family = 'bear_armor', kind = 'armor', supported = true, material = 'bear', upgradeable = true, craftable = true, note = 'basic-hide-craft' },
        ['bm bear right pauldron'] = { family = 'bear_armor', kind = 'armor', supported = true, material = 'bear', upgradeable = true, craftable = true, note = 'basic-hide-craft' },
        ['bm bear shield'] = { family = 'bear_armor', kind = 'armor', supported = true, material = 'bear', upgradeable = true, craftable = true, note = 'basic-hide-craft' },
        ['bm wolf boots'] = { family = 'wolf_armor', kind = 'armor', supported = true, material = 'wolf', upgradeable = true, craftable = true, note = 'basic-hide-craft' },
        ['bm wolf cuirass'] = { family = 'wolf_armor', kind = 'armor', supported = true, material = 'wolf', upgradeable = true, craftable = true, note = 'basic-hide-craft' },
        ['bm wolf greaves'] = { family = 'wolf_armor', kind = 'armor', supported = true, material = 'wolf', upgradeable = true, craftable = true, note = 'basic-hide-craft' },
        ['bm wolf helmet'] = { family = 'wolf_armor', kind = 'armor', supported = true, material = 'wolf', upgradeable = true, craftable = true, note = 'basic-hide-craft' },
        ['bm wolf left gauntlet'] = { family = 'wolf_armor', kind = 'armor', supported = true, material = 'wolf', upgradeable = true, craftable = true, note = 'basic-hide-craft' },
        ['bm wolf left pauldron'] = { family = 'wolf_armor', kind = 'armor', supported = true, material = 'wolf', upgradeable = true, craftable = true, note = 'basic-hide-craft' },
        ['bm wolf right gauntlet'] = { family = 'wolf_armor', kind = 'armor', supported = true, material = 'wolf', upgradeable = true, craftable = true, note = 'basic-hide-craft' },
        ['bm wolf right pauldron'] = { family = 'wolf_armor', kind = 'armor', supported = true, material = 'wolf', upgradeable = true, craftable = true, note = 'basic-hide-craft' },
        ['bm wolf shield'] = { family = 'wolf_armor', kind = 'armor', supported = true, material = 'wolf', upgradeable = true, craftable = true, note = 'basic-hide-craft' },
        ['bm_bear_boots_snow'] = { family = 'snow_bear_armor', kind = 'armor', supported = true, material = 'snowbear', upgradeable = true, craftable = true, note = 'basic-hide-craft' },
        ['bm_bear_cuirass_snow'] = { family = 'snow_bear_armor', kind = 'armor', supported = true, material = 'snowbear', upgradeable = true, craftable = true, note = 'basic-hide-craft' },
        ['bm_bear_greaves_snow'] = { family = 'snow_bear_armor', kind = 'armor', supported = true, material = 'snowbear', upgradeable = true, craftable = true, note = 'basic-hide-craft' },
        ['bm_bear_helmet_snow'] = { family = 'snow_bear_armor', kind = 'armor', supported = true, material = 'snowbear', upgradeable = true, craftable = true, note = 'basic-hide-craft' },
        ['bm_bear_left_gauntlet_snow'] = { family = 'snow_bear_armor', kind = 'armor', supported = true, material = 'snowbear', upgradeable = true, craftable = true, note = 'basic-hide-craft' },
        ['bm_bear_left_pauldron_snow'] = { family = 'snow_bear_armor', kind = 'armor', supported = true, material = 'snowbear', upgradeable = true, craftable = true, note = 'basic-hide-craft' },
        ['bm_bear_right_gauntlet_snow'] = { family = 'snow_bear_armor', kind = 'armor', supported = true, material = 'snowbear', upgradeable = true, craftable = true, note = 'basic-hide-craft' },
        ['bm_bear_right_pauldron_snow'] = { family = 'snow_bear_armor', kind = 'armor', supported = true, material = 'snowbear', upgradeable = true, craftable = true, note = 'basic-hide-craft' },
        ['bm_wolf_boots_snow'] = { family = 'snow_wolf_armor', kind = 'armor', supported = true, material = 'snowwolf', upgradeable = true, craftable = true, note = 'basic-hide-craft' },
        ['bm_wolf_cuirass_snow'] = { family = 'snow_wolf_armor', kind = 'armor', supported = true, material = 'snowwolf', upgradeable = true, craftable = true, note = 'basic-hide-craft' },
        ['bm_wolf_greaves_snow'] = { family = 'snow_wolf_armor', kind = 'armor', supported = true, material = 'snowwolf', upgradeable = true, craftable = true, note = 'basic-hide-craft' },
        ['bm_wolf_helmet_snow'] = { family = 'snow_wolf_armor', kind = 'armor', supported = true, material = 'snowwolf', upgradeable = true, craftable = true, note = 'basic-hide-craft' },
        ['bm_wolf_left_gauntlet_snow'] = { family = 'snow_wolf_armor', kind = 'armor', supported = true, material = 'snowwolf', upgradeable = true, craftable = true, note = 'basic-hide-craft' },
        ['bm_wolf_left_pauldron_snow'] = { family = 'snow_wolf_armor', kind = 'armor', supported = true, material = 'snowwolf', upgradeable = true, craftable = true, note = 'basic-hide-craft' },
        ['bm_wolf_right_gauntlet_snow'] = { family = 'snow_wolf_armor', kind = 'armor', supported = true, material = 'snowwolf', upgradeable = true, craftable = true, note = 'basic-hide-craft' },
        ['bm_wolf_right_pauldron_snow'] = { family = 'snow_wolf_armor', kind = 'armor', supported = true, material = 'snowwolf', upgradeable = true, craftable = true, note = 'basic-hide-craft' },

        ----------------------------------------------------------------------
        -- LOW-TIER LEATHER / PADDED ODDS (found-only, Basic tempering)
        ----------------------------------------------------------------------
        ['cloth bracer left'] = { family = 'basic_leather', kind = 'armor', supported = true, material = 'leather', upgradeable = true, craftable = false, note = 'found-only-leather-temper' },
        ['cloth bracer right'] = { family = 'basic_leather', kind = 'armor', supported = true, material = 'leather', upgradeable = true, craftable = false, note = 'found-only-leather-temper' },
        ['left leather bracer'] = { family = 'basic_leather', kind = 'armor', supported = true, material = 'leather', upgradeable = true, craftable = false, note = 'found-only-leather-temper' },
        ['right leather bracer'] = { family = 'basic_leather', kind = 'armor', supported = true, material = 'leather', upgradeable = true, craftable = false, note = 'found-only-leather-temper' },
        ['heavy_leather_boots'] = { family = 'basic_leather', kind = 'armor', supported = true, material = 'leather', upgradeable = true, craftable = false, note = 'found-only-leather-temper' },

        ----------------------------------------------------------------------
        -- COLOVIAN FUR HELMS (found-only, explicitly not temperable)
        ----------------------------------------------------------------------
        ['fur_colovian_helm'] = { family = 'colovian_fur', kind = 'armor', supported = true, material = 'leather', upgradeable = false, craftable = false, note = 'found-only-no-temper' },
        ['fur_colovian_helm_red'] = { family = 'colovian_fur', kind = 'armor', supported = true, material = 'leather', upgradeable = false, craftable = false, note = 'found-only-no-temper' },
        ['fur_colovian_helm_white'] = { family = 'colovian_fur', kind = 'armor', supported = true, material = 'leather', upgradeable = false, craftable = false, note = 'found-only-no-temper' },

        ----------------------------------------------------------------------
        -- TELVANNI ORGANIC ARMOR
        -- Vanilla helms + Tamriel Data gap-fillers form full ordinary sets.
        -- Found-only; temper with Chitin and require Insect Carapaces (25).
        ----------------------------------------------------------------------
        ['cephalopod_helm'] = { family = 'telvanni_cephalopod', kind = 'armor', supported = true, material = 'chitin', upgradeable = true, craftable = false, note = 'td-gap-filler-found-only-chitin-temper' },
        ['t_de_telvcephalopod_boots_01'] = { family = 'telvanni_cephalopod', kind = 'armor', supported = true, material = 'chitin', upgradeable = true, craftable = false, note = 'td-gap-filler-found-only-chitin-temper' },
        ['t_de_telvcephalopod_cuirass_01'] = { family = 'telvanni_cephalopod', kind = 'armor', supported = true, material = 'chitin', upgradeable = true, craftable = false, note = 'td-gap-filler-found-only-chitin-temper' },
        ['t_de_telvcephalopod_gauntl_01'] = { family = 'telvanni_cephalopod', kind = 'armor', supported = true, material = 'chitin', upgradeable = true, craftable = false, note = 'td-gap-filler-found-only-chitin-temper' },
        ['t_de_telvcephalopod_gauntr_01'] = { family = 'telvanni_cephalopod', kind = 'armor', supported = true, material = 'chitin', upgradeable = true, craftable = false, note = 'td-gap-filler-found-only-chitin-temper' },
        ['t_de_telvcephalopod_greaves_01'] = { family = 'telvanni_cephalopod', kind = 'armor', supported = true, material = 'chitin', upgradeable = true, craftable = false, note = 'td-gap-filler-found-only-chitin-temper' },
        ['t_de_telvcephalopod_pauldl_01'] = { family = 'telvanni_cephalopod', kind = 'armor', supported = true, material = 'chitin', upgradeable = true, craftable = false, note = 'td-gap-filler-found-only-chitin-temper' },
        ['t_de_telvcephalopod_pauldr_01'] = { family = 'telvanni_cephalopod', kind = 'armor', supported = true, material = 'chitin', upgradeable = true, craftable = false, note = 'td-gap-filler-found-only-chitin-temper' },
        ['mole_crab_helm'] = { family = 'telvanni_mole_crab', kind = 'armor', supported = true, material = 'chitin', upgradeable = true, craftable = false, note = 'td-gap-filler-found-only-chitin-temper' },
        ['t_de_molecrab_boots_01'] = { family = 'telvanni_mole_crab', kind = 'armor', supported = true, material = 'chitin', upgradeable = true, craftable = false, note = 'td-gap-filler-found-only-chitin-temper' },
        ['t_de_molecrab_bracerl_01'] = { family = 'telvanni_mole_crab', kind = 'armor', supported = true, material = 'chitin', upgradeable = true, craftable = false, note = 'td-gap-filler-found-only-chitin-temper' },
        ['t_de_molecrab_bracerr_01'] = { family = 'telvanni_mole_crab', kind = 'armor', supported = true, material = 'chitin', upgradeable = true, craftable = false, note = 'td-gap-filler-found-only-chitin-temper' },
        ['t_de_molecrab_cuirass_01'] = { family = 'telvanni_mole_crab', kind = 'armor', supported = true, material = 'chitin', upgradeable = true, craftable = false, note = 'td-gap-filler-found-only-chitin-temper' },
        ['t_de_molecrab_greaves_01'] = { family = 'telvanni_mole_crab', kind = 'armor', supported = true, material = 'chitin', upgradeable = true, craftable = false, note = 'td-gap-filler-found-only-chitin-temper' },
        ['t_de_molecrab_pauldronl_01'] = { family = 'telvanni_mole_crab', kind = 'armor', supported = true, material = 'chitin', upgradeable = true, craftable = false, note = 'td-gap-filler-found-only-chitin-temper' },
        ['t_de_molecrab_pauldronr_01'] = { family = 'telvanni_mole_crab', kind = 'armor', supported = true, material = 'chitin', upgradeable = true, craftable = false, note = 'td-gap-filler-found-only-chitin-temper' },

        ----------------------------------------------------------------------
        -- VELOTHIAN (found-only, no craft, no temper)
        ----------------------------------------------------------------------
        ['velothian_helm'] = { family = 'velothian', kind = 'armor', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'found-only-no-temper' },
        ['velothian shield'] = { family = 'velothian', kind = 'armor', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'found-only-no-temper' },
        ['velothis_shield'] = { family = 'velothian', kind = 'armor', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'found-only-no-temper' },
        ['veloths_shield'] = { family = 'velothian', kind = 'armor', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'found-only-no-temper' },
        ['veloths_tower_shield'] = { family = 'velothian', kind = 'armor', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'found-only-no-temper' },

        ----------------------------------------------------------------------
        -- MORAG TONG
        -- Vanilla helm + Tamriel Data body pieces complete the ordinary set.
        -- Physical material is chitin. The set is faction/found-only (no recipes),
        -- but tempering follows ordinary Chitin equipment: Chitin resource +
        -- requiem.smithing.chitin.
        ----------------------------------------------------------------------
        ['morag_tong_helm'] = { family = 'morag_tong', kind = 'armor', supported = true, material = 'chitin', temperMaterial = 'chitin', upgradeable = true, craftable = false, policyReviewed = true, materialState = 'known', smithingPolicy = 'temper_only', note = 'faction-found-only-chitin-temper' },
        ['t_de_moragtong_boots_01'] = { family = 'morag_tong', kind = 'armor', supported = true, material = 'chitin', temperMaterial = 'chitin', upgradeable = true, craftable = false, policyReviewed = true, materialState = 'known', smithingPolicy = 'temper_only', note = 'td-gap-filler-faction-found-only-chitin-temper' },
        ['t_de_moragtong_bracerl_01'] = { family = 'morag_tong', kind = 'armor', supported = true, material = 'chitin', temperMaterial = 'chitin', upgradeable = true, craftable = false, policyReviewed = true, materialState = 'known', smithingPolicy = 'temper_only', note = 'td-gap-filler-faction-found-only-chitin-temper' },
        ['t_de_moragtong_bracerr_01'] = { family = 'morag_tong', kind = 'armor', supported = true, material = 'chitin', temperMaterial = 'chitin', upgradeable = true, craftable = false, policyReviewed = true, materialState = 'known', smithingPolicy = 'temper_only', note = 'td-gap-filler-faction-found-only-chitin-temper' },
        ['t_de_moragtong_cuirass_01'] = { family = 'morag_tong', kind = 'armor', supported = true, material = 'chitin', temperMaterial = 'chitin', upgradeable = true, craftable = false, policyReviewed = true, materialState = 'known', smithingPolicy = 'temper_only', note = 'td-gap-filler-faction-found-only-chitin-temper' },
        ['t_de_moragtong_greaves_01'] = { family = 'morag_tong', kind = 'armor', supported = true, material = 'chitin', temperMaterial = 'chitin', upgradeable = true, craftable = false, policyReviewed = true, materialState = 'known', smithingPolicy = 'temper_only', note = 'td-gap-filler-faction-found-only-chitin-temper' },
        ['t_de_moragtong_pauldronl_01'] = { family = 'morag_tong', kind = 'armor', supported = true, material = 'chitin', temperMaterial = 'chitin', upgradeable = true, craftable = false, policyReviewed = true, materialState = 'known', smithingPolicy = 'temper_only', note = 'td-gap-filler-faction-found-only-chitin-temper' },
        ['t_de_moragtong_pauldronr_01'] = { family = 'morag_tong', kind = 'armor', supported = true, material = 'chitin', temperMaterial = 'chitin', upgradeable = true, craftable = false, policyReviewed = true, materialState = 'known', smithingPolicy = 'temper_only', note = 'td-gap-filler-faction-found-only-chitin-temper' },

        ----------------------------------------------------------------------
        -- MISC FOUND-ONLY ARMOR POLICY
        ----------------------------------------------------------------------
        ['goblin_shield'] = { family = 'goblin', kind = 'armor', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'found-only-no-temper' },
        ['goblin_shield_durgok_uni'] = { family = 'goblin', kind = 'armor', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'unique-no-temper' },
        ['slave_bracer_left'] = { family = 'slave_bracer', kind = 'armor', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'found-only-no-temper' },
        ['slave_bracer_right'] = { family = 'slave_bracer', kind = 'armor', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'found-only-no-temper' },
        ['silver_dukesguard_cuirass'] = { family = 'dukes_guard', kind = 'armor', supported = true, material = 'silver', temperMaterial = 'steel', upgradeable = true, craftable = false, note = 'found-only-steel-temper' },
        ['redoran_master_helm'] = { family = 'redoran_master', kind = 'armor', supported = true, material = 'bone', upgradeable = true, craftable = false, note = 'found-only-bonemeal-temper' },
        ['dust_adept_helm'] = { family = 'telvanni_dust_adept', kind = 'armor', supported = true, material = 'bone', upgradeable = true, craftable = false, note = 'found-only-bonemeal-temper' },

        ----------------------------------------------------------------------
        -- v0.96z81da REMAINING BASE-GAME ARMOR / SHIELDS / WEAPONS
        -- Explicit found-only policy. Enchanted same-model variants are classified
        -- offline into equipment_static_classification.lua; no gameplay inference.
        ----------------------------------------------------------------------
        ['gondolier_helm'] = { family = 'misc_found_only', kind = 'armor', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'no-craft-no-temper' },
        ['silver_helm_uvenim'] = { family = 'imperial_special', kind = 'armor', supported = true, material = 'silver', temperMaterial = 'steel', upgradeable = true, craftable = false, note = 'steel-temper-only' },
        ['bm_ice minion_shield1'] = { family = 'riekling', kind = 'armor', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'no-craft-no-temper' },

        -- Plain wooden bows: found-only, but their bow construction can be
        -- maintained with leather under Fundamentals. Their combat material
        -- remains Basic; temperMaterial only selects the tempering resource.
        ['short bow'] = { family = 'wood_bow', kind = 'weapon', supported = true, material = 'basic', temperMaterial = 'leather', materialPerk = 'requiem.smithing.basic', upgradeable = true, craftable = false, policyReviewed = true, materialState = 'pending', smithingPolicy = 'temper_only', note = 'leather-temper-only' },
        ['long bow'] = { family = 'wood_bow', kind = 'weapon', supported = true, material = 'basic', temperMaterial = 'leather', materialPerk = 'requiem.smithing.basic', upgradeable = true, craftable = false, policyReviewed = true, materialState = 'pending', smithingPolicy = 'temper_only', note = 'leather-temper-only' },
        ['wooden staff'] = { family = 'wood_weapon', kind = 'weapon', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'no-craft-no-temper' },
        ['herder_crook'] = { family = 'wood_weapon', kind = 'weapon', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'no-craft-no-temper' },

        -- Vanilla Imperial weapons are not forge recipes. Steel is the repair /
        -- tempering resource. Imperial Netch Blade keeps its intrinsic Netch
        -- combat material but explicitly tempers with Steel.
        ['imperial broadsword'] = { family = 'imperial_weapon', kind = 'weapon', supported = true, material = 'steel', upgradeable = true, craftable = false, note = 'legion-found-only-steel-temper' },
        ['imperial shortsword'] = { family = 'imperial_weapon', kind = 'weapon', supported = true, material = 'steel', upgradeable = true, craftable = false, note = 'legion-found-only-steel-temper' },
        ['imperial netch blade'] = { family = 'imperial_weapon', kind = 'weapon', supported = true, material = 'netch', temperMaterial = 'steel', materialPerk = 'requiem.smithing.basic', upgradeable = true, craftable = false, note = 'legion-found-only-steel-temper' },

        -- Ammunition / improvised / faction weapons explicitly excluded.
        ['corkbulb arrow'] = { family = 'corkbulb_ammo', kind = 'weapon', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'ammo-no-craft' },
        ['corkbulb bolt'] = { family = 'corkbulb_ammo', kind = 'weapon', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'ammo-no-craft' },
        ['iron fork'] = { family = 'improvised_weapon', kind = 'weapon', supported = true, material = 'iron', upgradeable = false, craftable = false, note = 'no-craft-no-temper' },
        ["miner's pick"] = { family = 'improvised_weapon', kind = 'weapon', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'no-craft-no-temper' },
        ['spiked club'] = { family = 'improvised_weapon', kind = 'weapon', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'no-craft-no-temper' },
        ['goblin_club'] = { family = 'goblin_weapon', kind = 'weapon', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'no-craft-no-temper' },
        ['goblin_sword'] = { family = 'goblin_weapon', kind = 'weapon', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'no-craft-no-temper' },
        ['black dart'] = { family = 'tribunal_dart', kind = 'weapon', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'no-craft-no-temper' },
        ['bleeder dart'] = { family = 'tribunal_dart', kind = 'weapon', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'no-craft-no-temper' },
        ['carmine dart'] = { family = 'tribunal_dart', kind = 'weapon', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'no-craft-no-temper' },
        ['spring dart'] = { family = 'tribunal_dart', kind = 'weapon', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'no-craft-no-temper' },
        ['fine black dart'] = { family = 'tribunal_dart', kind = 'weapon', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'no-craft-no-temper' },
        ['fine bleeder dart'] = { family = 'tribunal_dart', kind = 'weapon', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'no-craft-no-temper' },
        ['fine carmine dart'] = { family = 'tribunal_dart', kind = 'weapon', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'no-craft-no-temper' },
        ['fine spring dart'] = { family = 'tribunal_dart', kind = 'weapon', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'no-craft-no-temper' },
        ['spite_dart'] = { family = 'tribunal_dart', kind = 'weapon', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'no-craft-no-temper' },
        ['her dart'] = { family = 'tribunal_dart', kind = 'weapon', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'no-craft-no-temper' },
        ['bm huntsman axe'] = { family = 'huntsman', kind = 'weapon', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'no-craft-no-temper' },
        ['bm huntsman crossbow'] = { family = 'huntsman', kind = 'weapon', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'no-craft-no-temper' },
        ['bm huntsman longsword'] = { family = 'huntsman', kind = 'weapon', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'no-craft-no-temper' },
        ['bm huntsman spear'] = { family = 'huntsman', kind = 'weapon', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'no-craft-no-temper' },
        ['bm huntsman war axe'] = { family = 'huntsman', kind = 'weapon', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'no-craft-no-temper' },
        ['bm huntsmanbolt'] = { family = 'huntsman', kind = 'weapon', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'ammo-no-craft' },
        ['bm riekling lance'] = { family = 'riekling', kind = 'weapon', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'no-craft-no-temper' },
        ['bm riekling sword'] = { family = 'riekling', kind = 'weapon', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'no-craft-no-temper' },
        ['bm riekling sword_rusted'] = { family = 'riekling', kind = 'weapon', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'no-craft-no-temper' },
        ['bm_ice_minion_lance'] = { family = 'riekling', kind = 'weapon', supported = true, material = 'basic', upgradeable = false, craftable = false, policyReviewed = true, materialState = 'not_required', smithingPolicy = 'excluded', note = 'no-craft-no-temper' },
        ['bm_arrow_riekling_uni'] = { family = 'riekling', kind = 'weapon', supported = true, material = 'chitin', upgradeable = false, craftable = false, note = 'ammo-no-craft' },
        ['bm nordic pick'] = { family = 'improvised_weapon', kind = 'weapon', supported = true, material = 'nordic', upgradeable = false, craftable = false, note = 'no-craft-no-temper' },

        ----------------------------------------------------------------------
        -- NORDIC
        ----------------------------------------------------------------------
        ['bm_nordicmail_gauntletl'] = { family = 'nordic', kind = 'armor', supported = true, material = 'nordic', upgradeable = true, craftable = true },
        ['bm_nordicmail_gauntletr'] = { family = 'nordic', kind = 'armor', supported = true, material = 'nordic', upgradeable = true, craftable = true },
        ['bm_nordicmail_pauldronl'] = { family = 'nordic', kind = 'armor', supported = true, material = 'nordic', upgradeable = true, craftable = true },
        ['bm_nordicmail_pauldronr'] = { family = 'nordic', kind = 'armor', supported = true, material = 'nordic', upgradeable = true, craftable = true },
        ['bm_nordicmail_helmet'] = { family = 'nordic', kind = 'armor', supported = true, material = 'nordic', upgradeable = true, craftable = true },
        ['bm_nordicmail_boots'] = { family = 'nordic', kind = 'armor', supported = true, material = 'nordic', upgradeable = true, craftable = true },
        ['bm_nordicmail_greaves'] = { family = 'nordic', kind = 'armor', supported = true, material = 'nordic', upgradeable = true, craftable = true },
        ['bm_nordicmail_cuirass'] = { family = 'nordic', kind = 'armor', supported = true, material = 'nordic', upgradeable = true, craftable = true },
        ['bm_nordicmail_shield'] = { family = 'nordic', kind = 'armor', supported = true, material = 'nordic', upgradeable = true, craftable = true },
        ['nordic battle axe'] = { family = 'nordic', kind = 'weapon', supported = true, material = 'nordic', upgradeable = true, craftable = true },
        ['nordic broadsword'] = { family = 'nordic', kind = 'weapon', supported = true, material = 'nordic', upgradeable = true, craftable = true },
        ['nordic claymore'] = { family = 'nordic', kind = 'weapon', supported = true, material = 'nordic', upgradeable = true, craftable = true },
        ['ab_w_nordicmace'] = { family = 'nordic', kind = 'weapon', supported = true, material = 'nordic', upgradeable = true, craftable = true, note = 'oaab-gap-filler-1h-blunt' },
        ['ab_w_nordiclongaxe'] = { family = 'nordic', kind = 'weapon', supported = true, material = 'nordic', upgradeable = true, craftable = true, note = 'oaab-polearm-halberd-profile' },
        ['t_nor_ancient_longbow_01'] = { family = 'nordic', kind = 'weapon', supported = true, material = 'nordic', rangedClass = 'heavy', upgradeable = true, craftable = false, note = 'ancient-found-only-full-size-bow' },

        ----------------------------------------------------------------------
        -- STALHRIM
        ----------------------------------------------------------------------
        ['bm_ice_gauntletl'] = { family = 'stalhrim', kind = 'armor', supported = true, material = 'stalhrim', upgradeable = true, craftable = true },
        ['bm_ice_gauntletr'] = { family = 'stalhrim', kind = 'armor', supported = true, material = 'stalhrim', upgradeable = true, craftable = true },
        ['bm_ice_pauldronl'] = { family = 'stalhrim', kind = 'armor', supported = true, material = 'stalhrim', upgradeable = true, craftable = true },
        ['bm_ice_pauldronr'] = { family = 'stalhrim', kind = 'armor', supported = true, material = 'stalhrim', upgradeable = true, craftable = true },
        ['bm_ice_helmet'] = { family = 'stalhrim', kind = 'armor', supported = true, material = 'stalhrim', upgradeable = true, craftable = true },
        ['bm_ice_boots'] = { family = 'stalhrim', kind = 'armor', supported = true, material = 'stalhrim', upgradeable = true, craftable = true },
        ['bm_ice_greaves'] = { family = 'stalhrim', kind = 'armor', supported = true, material = 'stalhrim', upgradeable = true, craftable = true },
        ['bm_ice_cuirass'] = { family = 'stalhrim', kind = 'armor', supported = true, material = 'stalhrim', upgradeable = true, craftable = true },
        ['bm_ice_shield'] = { family = 'stalhrim', kind = 'armor', supported = true, material = 'stalhrim', upgradeable = true, craftable = true },
        ['bm ice dagger'] = { family = 'stalhrim', kind = 'weapon', supported = true, material = 'stalhrim', upgradeable = true, craftable = true },
        ['bm ice longsword'] = { family = 'stalhrim', kind = 'weapon', supported = true, material = 'stalhrim', upgradeable = true, craftable = true },
        ['bm ice mace'] = { family = 'stalhrim', kind = 'weapon', supported = true, material = 'stalhrim', upgradeable = true, craftable = true },
        ['bm ice war axe'] = { family = 'stalhrim', kind = 'weapon', supported = true, material = 'stalhrim', upgradeable = true, craftable = true },
        ['t_nor_stalhrimshortsword_01'] = { family = 'stalhrim', kind = 'weapon', supported = true, material = 'stalhrim', upgradeable = true, craftable = true },
        ['t_nor_stalhrimbroadsword_01'] = { family = 'stalhrim', kind = 'weapon', supported = true, material = 'stalhrim', upgradeable = true, craftable = true },
        ['t_nor_stalhrimclaymore_01'] = { family = 'stalhrim', kind = 'weapon', supported = true, material = 'stalhrim', upgradeable = true, craftable = true },
        ['t_nor_stalhrimbattleaxe_01'] = { family = 'stalhrim', kind = 'weapon', supported = true, material = 'stalhrim', upgradeable = true, craftable = true },
        ['t_nor_stalhrimwarhammer_01'] = { family = 'stalhrim', kind = 'weapon', supported = true, material = 'stalhrim', upgradeable = true, craftable = true },
        ['t_nor_stalhrimspear_01'] = { family = 'stalhrim', kind = 'weapon', supported = true, material = 'stalhrim', upgradeable = true, craftable = true },
        ['t_nor_stalhrimhalberd_01'] = { family = 'stalhrim', kind = 'weapon', supported = true, material = 'stalhrim', upgradeable = true, craftable = true },
        ['t_nor_stalhrimstaff_01'] = { family = 'stalhrim', kind = 'weapon', supported = true, material = 'stalhrim', upgradeable = true, craftable = true },
        ['ab_w_stalhrimarrow'] = { family = 'stalhrim', kind = 'weapon', supported = true, material = 'stalhrim', upgradeable = false, craftable = true, note = 'ammunition-not-temperable' },
        ['ab_w_stalhrimbow'] = { family = 'stalhrim', kind = 'weapon', supported = true, material = 'stalhrim', rangedClass = 'heavy', upgradeable = true, craftable = true },
    },

    -- v0.95d source policy: no WEP records or assets. Additional ordinary
    -- equipment may be selected only from OAAB Data or Tamriel Data.

}
