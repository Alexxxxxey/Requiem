-- Central record registry for Requiem Crafting.
-- External dependency IDs are kept here so recipes/runtime do not hardcode them.

return {
    materials = {
        -- Simply Mining 2.9 / Tamriel_Data ore records
        ironOre       = "t_ingmine_oreiron_01",
        coal          = "t_ingmine_coal_01",
        silverOre     = "t_ingmine_oresilver_01",
        goldOre       = "t_ingmine_oregold_01",
        copperOre     = "t_ingmine_orecopper_01",
        orichalcumOre = "t_ingmine_oreorichalcum_01",
        adamantiumOre = "ingred_adamantium_ore_01",
        rawEbony      = "ingred_raw_ebony_01",
        rawGlass      = "ingred_raw_glass_01",
        rawStalhrim   = "ingred_raw_stalhrim_01",
        diamond       = "ingred_diamond_01",

        -- Requiem ingots integrated into Requiem.omwaddon in v0.65
        ironIngot       = "RQ_ingot_iron_01",
        copperIngot     = "RQ_ingot_copper_01",
        steelIngot      = "RQ_ingot_steel_01",
        silverIngot     = "RQ_ingot_silver_01",
        goldIngot       = "RQ_ingot_gold_01",
        orichalcumIngot = "RQ_ingot_orichalcum_01",
        adamantiumIngot = "RQ_ingot_adamantium_01",
        ebonyIngot      = "RQ_ingot_ebony_01",
        dwarvenIngot    = "RQ_ingot_dwarven_01",

        -- Vanilla Dwemer scrap sources
        dwemerScrap = "ingred_scrap_metal_01",
        dwemerCog   = "misc_dwrv_gear00",

        -- Organic/special smithing materials
        netchLeather = "ingred_netch_leather_01",
        chitin       = "AB_Misc_KwamaChitin", -- OAAB_Data
        dreughShell  = "AB_IngCrea_DreughShell_01", -- OAAB_Data
        boneMeal     = "ingred_bonemeal_01",
        shalkResin   = "ingred_shalk_resin_01",
        daedraHeart  = "ingred_daedras_heart_01",
        -- Bloodmoon hide resources used by the Nordic hide armor families.
        bearPelt      = "ingred_bear_pelt",
        wolfPelt      = "ingred_wolf_pelt",
        snowBearPelt  = "ingred_snowbear_pelt_unique",
        snowWolfPelt  = "ingred_snowwolf_pelt_unique",
    },

    variants = {
        silverIngots = {
            "RQ_ingot_silver_01",
            "RQ_ingot_silver_02",
            "RQ_ingot_silver_03",
            "RQ_ingot_silver_04",
        },
        goldIngots = {
            "RQ_ingot_gold_01",
            "RQ_ingot_gold_02",
            "RQ_ingot_gold_03",
        },
    },

    books = {
        basicSmithing      = "RQ_book_smithing_basic_01",
        chitinCrafting     = "RQ_book_smithing_chitin_01",
        bonemoldCrafting   = "RQ_book_smithing_bonemold_01",
        dwemerMetallurgy   = "RQ_book_smithing_dwemer_01",
        orcishSmithing     = "RQ_book_smithing_orcish_01",
        adamantiumSmithing = "RQ_book_smithing_adamantium_01",
        glassSmithing      = "RQ_book_smithing_glass_01",
        ebonySmithing      = "RQ_book_smithing_ebony_01",
        stalhrimSmithing   = "RQ_book_smithing_stalhrim_01",
        daedricSmithing    = "RQ_book_smithing_daedric_01",
        dreughCrafting     = "RQ_book_smithing_dreugh_01",
        indorilCrafting    = "RQ_book_smithing_indoril_01",
        bearArmor          = "RQ_book_smithing_bear_01",
        wolfArmor          = "RQ_book_smithing_wolf_01",
        snowBearArmor      = "RQ_book_smithing_snowbear_01",
        snowWolfArmor      = "RQ_book_smithing_snowwolf_01",
    },
}
