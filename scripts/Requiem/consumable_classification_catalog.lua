-- Morrowind Requiem v0.60
-- Explicit non-ingredient consumable classifications used only for gameplay/UI routing.
-- No runtime name/ID pattern inference: every supported record is listed explicitly.
--
-- Skyrim-like policy:
--   * alcoholic beverages -> Food tab
--   * skooma -> Potion tab
-- Native potion effects/record types are preserved in this pass.

return {
    version = 1,
    counts = {
        alcohol = 9,
        skooma = 1,
        total = 10,
    },
    items = {
        ['p_vintagecomberrybrandy1'] = { category = 'alcohol', source = 'Morrowind', name = 'Vintage Brandy' },
        ['potion_ancient_brandy'] = { category = 'alcohol', source = 'Morrowind', name = 'Ancient Dagoth Brandy' },
        ['potion_comberry_brandy_01'] = { category = 'alcohol', source = 'Morrowind', name = 'Greef' },
        ['potion_comberry_wine_01'] = { category = 'alcohol', source = 'Morrowind', name = 'Shein' },
        ['potion_cyro_brandy_01'] = { category = 'alcohol', source = 'Morrowind', name = 'Cyrodiilic Brandy' },
        ['potion_cyro_whiskey_01'] = { category = 'alcohol', source = 'Morrowind', name = 'Flin' },
        ['potion_local_brew_01'] = { category = 'alcohol', source = 'Morrowind', name = 'Mazte' },
        ['potion_local_liquor_01'] = { category = 'alcohol', source = 'Morrowind', name = 'Sujamma' },
        ['potion_nord_mead'] = { category = 'alcohol', source = 'Bloodmoon', name = 'Nord Mead' },
        ['potion_skooma_01'] = { category = 'skooma', source = 'Morrowind', name = 'Skooma' },
    },
}
