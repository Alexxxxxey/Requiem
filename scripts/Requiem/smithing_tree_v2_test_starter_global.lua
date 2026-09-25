---@omw-context global
-- Morrowind Requiem v0.96z81db SMITHING ARMOR POLICY TEST STARTER
-- Grants physical copies of every current recipe book plus representative
-- armor sets/materials for the current base-game Smithing policy audit.
-- It deliberately does NOT mark books as read: the player must open them to
-- verify that recipe knowledge and perk acquisition are independent.

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local world = require('openmw.world')
local types = require('openmw.types')
local records = require('scripts.Requiem.crafting_records')

local Actor = types.Actor
local TAG = '[Requiem:SmithingTreeV2TestGlobal]'

local BOOK_TARGET = 1
local TEST_ITEMS = {
    { 'ab_a_dreughbracerl', 1 },
    { 'ab_a_dreughbracerr', 1 },
    { 'ab_a_dreughpldleft', 1 },
    { 'ab_a_dreughpldright', 1 },
    { 'dreugh_helm', 1 },
    { 'ab_a_dreughhelmclose', 1 },
    { 'ab_a_dreughboots', 1 },
    { 'ab_a_dreughgreaves', 1 },
    { 'dreugh_cuirass', 1 },
    { 'dreugh_shield', 1 },
    { 'ab_ingcrea_dreughshell_01', 60 },
    { 'ingred_netch_leather_01', 30 },
    { 'repair_grandmaster_01', 1 },
    -- v0.96z81cv Imperial Legion policy probes: none should be craftable;
    -- all should resolve to Steel for tempering.
    { 'imperial cuirass_armor', 1 },
    { 'imperial_chain_cuirass', 1 },
    { 'imperial_studded_cuirass', 1 },
    { 'newtscale_cuirass', 1 },
    { 'silver_cuirass', 1 },
    { 'dragonscale_cuirass', 1 },
    { 'templar_cuirass', 1 },
    { 'rq_ingot_steel_01', 40 },
    -- v0.96z81cw Indoril: vanilla set + TD greaves gap filler.
    { 'indoril boots', 1 },
    { 'indoril cuirass', 1 },
    { 'indoril helmet', 1 },
    { 'indoril left gauntlet', 1 },
    { 'indoril right gauntlet', 1 },
    { 'indoril pauldron left', 1 },
    { 'indoril pauldron right', 1 },
    { 'indoril shield', 1 },
    { 't_de_ordinator_greaves_01', 1 },
    { 'ingred_bonemeal_01', 80 },
    { 'ingred_shalk_resin_01', 40 },
    -- v0.96z81cx base-game armor policy probes.
    { 'fur_cuirass', 1 },
    { 'nordic_leather_shield', 1 },
    { 'ingred_boar_leather', 30 },
    { 'trollbone_cuirass', 1 },
    { 'trollbone_helm', 1 },
    { 'trollbone_shield', 1 },
    { 'nordic_iron_cuirass', 1 },
    { 'nordic_iron_helm', 1 },
    { 'nordic_ringmail_cuirass', 1 },
    { 'rq_ingot_iron_01', 30 },
    { 'darkbrotherhood cuirass', 1 },
    { 'helsethguard_cuirass', 1 },
    { 'indoril_almalexia_cuirass', 1 },
    { 'indoril_mh_guard_cuirass', 1 },
    { 'bm bear boots', 1 },
    { 'bm bear cuirass', 1 },
    { 'bm bear greaves', 1 },
    { 'bm bear helmet', 1 },
    { 'bm bear left gauntlet', 1 },
    { 'bm bear left pauldron', 1 },
    { 'bm bear right gauntlet', 1 },
    { 'bm bear right pauldron', 1 },
    { 'bm bear shield', 1 },
    { 'bm wolf boots', 1 },
    { 'bm wolf cuirass', 1 },
    { 'bm wolf greaves', 1 },
    { 'bm wolf helmet', 1 },
    { 'bm wolf left gauntlet', 1 },
    { 'bm wolf left pauldron', 1 },
    { 'bm wolf right gauntlet', 1 },
    { 'bm wolf right pauldron', 1 },
    { 'bm wolf shield', 1 },
    { 'bm_bear_boots_snow', 1 },
    { 'bm_bear_cuirass_snow', 1 },
    { 'bm_bear_greaves_snow', 1 },
    { 'bm_bear_helmet_snow', 1 },
    { 'bm_bear_left_gauntlet_snow', 1 },
    { 'bm_bear_left_pauldron_snow', 1 },
    { 'bm_bear_right_gauntlet_snow', 1 },
    { 'bm_bear_right_pauldron_snow', 1 },
    { 'bm_wolf_boots_snow', 1 },
    { 'bm_wolf_cuirass_snow', 1 },
    { 'bm_wolf_greaves_snow', 1 },
    { 'bm_wolf_helmet_snow', 1 },
    { 'bm_wolf_left_gauntlet_snow', 1 },
    { 'bm_wolf_left_pauldron_snow', 1 },
    { 'bm_wolf_right_gauntlet_snow', 1 },
    { 'bm_wolf_right_pauldron_snow', 1 },
    { 'ingred_bear_pelt', 60 },
    { 'ingred_wolf_pelt', 60 },
    { 'ingred_snowbear_pelt_unique', 60 },
    { 'ingred_snowwolf_pelt_unique', 60 },
    -- v0.96z81db incomplete/faction armor policy probes.
    { 'cloth bracer left', 1 },
    { 'cloth bracer right', 1 },
    { 'left leather bracer', 1 },
    { 'right leather bracer', 1 },
    { 'heavy_leather_boots', 1 },
    { 'fur_colovian_helm', 1 },
    { 'fur_colovian_helm_red', 1 },
    { 'fur_colovian_helm_white', 1 },
    { 'cephalopod_helm', 1 },
    { 't_de_telvcephalopod_boots_01', 1 },
    { 't_de_telvcephalopod_cuirass_01', 1 },
    { 't_de_telvcephalopod_gauntl_01', 1 },
    { 't_de_telvcephalopod_gauntr_01', 1 },
    { 't_de_telvcephalopod_greaves_01', 1 },
    { 't_de_telvcephalopod_pauldl_01', 1 },
    { 't_de_telvcephalopod_pauldr_01', 1 },
    { 'mole_crab_helm', 1 },
    { 't_de_molecrab_boots_01', 1 },
    { 't_de_molecrab_bracerl_01', 1 },
    { 't_de_molecrab_bracerr_01', 1 },
    { 't_de_molecrab_cuirass_01', 1 },
    { 't_de_molecrab_greaves_01', 1 },
    { 't_de_molecrab_pauldronl_01', 1 },
    { 't_de_molecrab_pauldronr_01', 1 },
    { 'velothian_helm', 1 },
    { 'velothian shield', 1 },
    { 'velothis_shield', 1 },
    { 'veloths_shield', 1 },
    { 'veloths_tower_shield', 1 },
    { 'morag_tong_helm', 1 },
    { 't_de_moragtong_boots_01', 1 },
    { 't_de_moragtong_bracerl_01', 1 },
    { 't_de_moragtong_bracerr_01', 1 },
    { 't_de_moragtong_cuirass_01', 1 },
    { 't_de_moragtong_greaves_01', 1 },
    { 't_de_moragtong_pauldronl_01', 1 },
    { 't_de_moragtong_pauldronr_01', 1 },
    { 'goblin_shield', 1 },
    { 'slave_bracer_left', 1 },
    { 'slave_bracer_right', 1 },
    { 'silver_dukesguard_cuirass', 1 },
    { 'redoran_master_helm', 1 },
    { 'dust_adept_helm', 1 },
    { 'ab_misc_kwamachitin', 60 },
    -- v0.96z81db remaining base-game weapon/shield policy probes.
    { 'gondolier_helm', 1 },
    { 'addamantium_helm', 1 },
    { 'dreugh_cuirass_ttrm', 1 },
    { 'silver_helm_uvenim', 1 },
    { 'bm_ice minion_shield1', 1 },
    { 'short bow', 1 },
    { 'long bow', 1 },
    { 'wooden staff', 1 },
    { 'herder_crook', 1 },
    { 'imperial broadsword', 1 },
    { 'imperial shortsword', 1 },
    { 'imperial netch blade', 1 },
    { 'chitin short bow', 1 },
    { 'dreugh club', 1 },
    { 'dreugh staff', 1 },
    { 'corkbulb arrow', 5 },
    { 'corkbulb bolt', 5 },
    { 'iron fork', 1 },
    { "miner's pick", 1 },
    { 'spiked club', 1 },
    { 'goblin_club', 1 },
    { 'goblin_sword', 1 },
    { 'black dart', 3 },
    { 'fine black dart', 3 },
    { 'bm huntsman longsword', 1 },
    { 'bm riekling sword', 1 },
    { 'bm nordic pick', 1 },
    -- Representative vanilla enchanted weapons for same-model inheritance.
    { 'steel flameblade', 1 },
    { 'iron sparkaxe', 1 },
    { 'silver viperblade', 1 },
    { 'glass frostsword', 1 },
    { 'dwemer jinksword', 1 },
}

local function ensure(inv, id, target)
    id = tostring(id or '')
    target = math.max(0, math.floor(tonumber(target) or 0))
    if id == '' or target <= 0 then return 0 end

    local okHave, have = pcall(function() return inv:countOf(id) end)
    have = okHave and math.max(0, math.floor(tonumber(have) or 0)) or 0
    if have >= target then return 0 end

    local add = target - have
    local okObj, obj = pcall(world.createObject, id, add)
    if not okObj or not obj then
        if requiemDebugEnabled() then print(string.format('%s SKIP | id=%s | target=%d | error=%s', TAG, id, target, tostring(obj))) end
        return 0
    end
    local moved = pcall(obj.moveInto, obj, inv)
    if not moved then
        pcall(obj.remove, obj)
        return 0
    end
    return add
end

local function grant(player)
    if not player then return end
    local okInv, inv = pcall(Actor.inventory, player)
    if not okInv or not inv then return end

    local addedBooks, totalBooks = 0, 0
    local seen = {}
    for _, id in pairs((records or {}).books or {}) do
        id = tostring(id or '')
        if id ~= '' and not seen[id] then
            seen[id] = true
            totalBooks = totalBooks + 1
            addedBooks = addedBooks + ensure(inv, id, BOOK_TARGET)
        end
    end

    local addedKit = 0
    for _, row in ipairs(TEST_ITEMS) do
        addedKit = addedKit + ensure(inv, row[1], row[2])
    end

    if requiemDebugEnabled() then print(string.format(
        '%s READY|v0.96z81db|books=%d|booksAdded=%d|testKitAdded=%d|booksAutoRead=false|hideRecipes=34|newCraft=chitin-shortbow+dreugh-club+dreugh-staff|baseWeaponPolicy=explicit|enchantedInheritance=static-classification-active',
        TAG, totalBooks, addedBooks, addedKit
    )) end
end

return {
    engineHandlers = {
        onPlayerAdded = grant,
    },
    eventHandlers = {
        RequiemSmithingTreeV2TestGrant = function(data)
            grant(data and data.actor)
        end,
    },
}
