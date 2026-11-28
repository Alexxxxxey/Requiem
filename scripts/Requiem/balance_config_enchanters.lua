-- Each tier builds on the common repertoire of the preceding tiers.
-- Master commissions use the transferable catalogue directly in enchanting_service.
local fundamentals = {'fortify_health', 'fortify_stamina', 'carry_weight', 'resistfrost'}
local experienced = {'shield', 'fire_damage', 'frost_damage', 'resistfire', 'fortify_magicka'}
local expert = {'shock_damage', 'resistshock', 'resistmagicka', 'magicka_regeneration',
    'health_regeneration'}
local shared = {
    fundamentals={fundamentals},
    experienced={fundamentals, experienced},
    expert={fundamentals, experienced, expert},
}

local function artisan(rank, specialty)
    local effects = {}
    for _, group in ipairs(shared[rank]) do
        for _, key in ipairs(group) do effects[key] = true end
    end
    for _, key in ipairs(specialty) do effects[key] = true end
    return {rank=rank, effects=effects}
end

local function master(factionId)
    return {rank='master', factionId=factionId, minimumFactionRank=factionId and 8}
end

return {
    -- Guild of Mages
    galbedir = artisan('experienced', {
        'fortify_magicka', 'magicka_regeneration', 'shield', 'resistshock',
        'staff_requiem_staff_soultrap',
    }),
    ['tanar llervi'] = artisan('fundamentals', {
        'frost_damage', 'fortify_health', 'fortify_stamina', 'resistfrost', 'carry_weight',
        'staff_requiem_icewind',
    }),
    ['dabienne mornardl'] = artisan('expert', {
        'shock_damage', 'fire_damage', 'damage_magicka', 'resistshock',
        'spell_cost_reduction_destruction', 'staff_requiem_chain_lightning',
        'staff_requiem_fireball',
    }),
    ['janand maulinie'] = artisan('experienced', {
        'fortify_health', 'shield', 'health_regeneration', 'spell_cost_reduction_restoration',
        'spell_cost_reduction_illusion',
        'staff_requiem_illusion_calm_target',
        'staff_requiem_illusion_calm_mass',
    }),
    ['folms mirel'] = master('mages guild'),
    -- House Telvanni
    ['galar rothan'] = master('telvanni'),
    ['barusi venim'] = artisan('expert', {
        'fire_damage', 'frost_damage', 'shock_damage', 'resistfire', 'resistfrost',
        'staff_requiem_lightning_strike',
        'staff_requiem_fireball',
    }),
    ['alenus vendu'] = artisan('experienced', {
        'movement_speed', 'jump_height', 'fall_damage_reduction', 'carry_weight',
        'spell_cost_reduction_alteration',
        'staff_requiem_alt_burden',
    }),
    ['audenian valius'] = artisan('expert', {
        'visual_detection_reduction', 'spell_cost_reduction_illusion', 'fortify_magicka',
        'staff_requiem_illusion_calm_touch', 'staff_requiem_illusion_fear_touch',
        'staff_requiem_illusion_fear_mass', 'staff_requiem_illusion_sleep_target', 'staff_requiem_illusion_sleep_mass',
    }),
    ['hlendrisa seleth'] = artisan('expert', {
        'resistmagicka', 'fortify_magicka', 'magicka_regeneration',
    }),
    -- Independent workshops
    ['llether vari'] = artisan('expert', {
        'block', 'fortify_stamina',
    }),
    ['maren uvaren'] = artisan('fundamentals', {
        'movement_speed', 'fall_damage_reduction', 'fatigue_regeneration', 'carry_weight', 'resistpoison',
    }),
    miun_gei = artisan('expert', {
        'visual_detection_reduction', 'short_blade_damage',
        'pickpocket_expertise', 'lockpicking_precision',
        'ranged_damage',
    }),
    ['elbert nermarc'] = master(),
    -- Ghostgate garrison
    ['faras thirano'] = artisan('expert', {
        'turn_undead', 'shield', 'fortify_health', 'resistfire', 'resistfrost',
        'resistshock',
        'staff_requiem_rest_sunfire', 'staff_requiem_rest_sunburst',
    }),
}
