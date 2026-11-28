-- User-designated found-item effects, 2026-11-13. Independent expectation
-- shared by catalogue, authored-source and creation tests.
local excluded = {
    bow_draw_speed=true, one_handed_armor_penetration=true, two_handed_armor_penetration=true,
    attack_speed=true, short_blade_attack_speed=true, impact_resistance=true,
    resistcommondisease=true, resistblightdisease=true, spell_absorption=true,
    stamina_cost_reduction=true, weapon_charge_cost_reduction=true, fire_spell_damage=true,
    daedra_summon_duration=true, undead_summon_duration=true, muffle=true,
    item_mark=true, item_recall=true, item_divine=true, item_almsivi=true,
    item_waterwalking=true, item_open_novice=true, item_bound_armor=true,
    -- No transferable, obtainable Requiem source.
    absorb_magicka=true, absorb_stamina=true, axe_damage=true,
    banish_daedra=true, blunt_damage=true, heavy_armor_per_piece=true,
    item_cure_blight=true, item_cure_common=true, item_detect_enchantment=true,
    item_levitation=true, item_open_apprentice=true, item_restore_health=true,
    item_telekinesis=true, light_armor_per_piece=true, long_blade_damage=true,
    medium_armor_per_piece=true, soul_trap=true, spear_damage=true,
    spell_cost_reduction=true, spell_cost_reduction_mysticism=true, staff_requiem_alt_levitation=true,
    staff_requiem_conj_summon_bonelord=true, staff_requiem_conj_summon_dremora=true, staff_requiem_fireshock=true,
    staff_requiem_firesparks=true, staff_requiem_iceshock=true, staff_requiem_lightning_jolt=true,
    staff_requiem_lightning_ray=true, staff_requiem_rest_heal_self_2=true, staff_requiem_rest_healing_aura_2=true,
    summon_duration=true, unarmored_armor=true,
}

local function permitted(keys)
    local result = {}
    for _, key in ipairs(keys or {}) do
        if not excluded[key] then result[#result + 1] = key end
    end
    return result
end

return {excluded=excluded, permitted=permitted}
