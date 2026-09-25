-- Morrowind Requiem v0.95d
-- Explicit weapon-archetype overrides used by directional melee damage.
-- Runtime guessing is intentionally avoided; this list is generated from the
-- frozen equipment catalog and can be curated when new content dependencies are added.

local M = {}

local HALBERDS = {
    ['ab_w_chitinhalberd'] = true,
    ['ab_w_daedrichalberd'] = true,
    ['ab_w_dreughhalberd'] = true,
    ['ab_w_ebonyhalberd'] = true,
    ['ab_w_nordiclongaxe'] = true,
    ['ab_w_silverhalberd'] = true,
    ['dwarven halberd'] = true,
    ['dwarven halberd_soultrap'] = true,
    ['glass halberd'] = true,
    ['iron halberd'] = true,
    ['shockbite halberd'] = true,
    ['steel halberd'] = true,
    ['t_bre_iron_halberd_01'] = true,
    ['t_bre_mithril_halberd_01'] = true,
    ['t_com_adamant_gisern'] = true,
    ['t_com_adamant_halberd_01'] = true,
    ['t_dae_auroran_halberd_01'] = true,
    ['t_dae_regular_halberd_01'] = true,
    ['t_de_chitin_halberd_01'] = true,
    ['t_de_chitin_halberd_fire'] = true,
    ['t_de_dreugh_halberd'] = true,
    ['t_de_dreugh_halberd_dispel'] = true,
    ['t_de_ebony_halberd_01'] = true,
    ['t_de_ebony_halberd_02'] = true,
    ['t_de_ebony_halberd_swim'] = true,
    ['t_de_indoril_halberd_01'] = true,
    ['t_he_direnni_halberd_01'] = true,
    ['t_he_steel_halberd_01'] = true,
    ['t_imp_legion_halberd_01'] = true,
    ['t_imp_legion_halberd_fire'] = true,
    ['t_imp_legion_halberd_frost'] = true,
    ['t_imp_legion_halberd_poison'] = true,
    ['t_imp_legion_halberd_shock'] = true,
    ['t_imp_legion_halberd_wounds'] = true,
    ['t_imp_silver_halberd_01'] = true,
    ['t_kha_copper_halberd_01'] = true,
    ['t_nor_orn_halberd_01'] = true,
    ['t_nor_orn_halberd_freeze'] = true,
    ['t_nor_stalhrimhalberd_01'] = true,
    ['t_orc_regular_halberd_01'] = true,
    ['t_orc_regular_halberd_disint'] = true,
    ['t_rea_regular_halberd_01'] = true,
    ['t_rea_regular_halberd_bloodlett'] = true,
    ['t_rga_yoku_halberd_01'] = true,
    ['t_we_wenbone_halberd_01'] = true,
}

function M.isHalberd(value)
    local id = value
    if type(value) ~= 'string' then
        local ok, v = pcall(function() return value and (value.recordId or value.id) end)
        if ok then id = v end
    end
    id = tostring(id or ''):lower()
    return HALBERDS[id] == true
end

function M.halberds()
    return HALBERDS
end

return M
