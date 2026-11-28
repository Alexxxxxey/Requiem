-- Logical Requiem enchantment capacity authority. Numeric tuning lives only in
-- balance_config.enchantingMvp.itemCapacity. No engine objects or record writes.
-- This changes logical potential capacity, never native record fields, recipient/
-- source permissions or ENCH charge/effects. Runtime and audits share the answer.
local cfg=require('scripts.Requiem.balance_config').enchantingMvp.itemCapacity
local M={}

-- Offline exact native MODEL equality to the named ordinary base after slash/
-- case normalization; the base identity establishes its existing quality tier.
-- Keys below are exact original CLOT IDs, not runtime name/model inference.
-- Special unique appearances have an explicit reviewed quality instead.
local clothing={
    ['adusamsi\'s_ring']={quality='expensive',group='jewelry',baseId='expensive_ring_03',source='native-model-base'},
    ['adusamsi\'s_robe']={quality='expensive',group='robe',baseId='expensive_robe_03',source='native-model-base'},
    ['akatosh ring']={quality='exquisite',group='jewelry',baseId='exquisite_ring_01',source='native-model-base'},
    ['akatosh\'s ring']={quality='exquisite',group='jewelry',baseId='exquisite_ring_01',source='native-model-base'},
    ['amulet of 6th house']={quality='extravagant',group='jewelry',baseId='extravagant_amulet_01',source='native-model-base'},
    ['amulet of admonition']={quality='common',group='jewelry',baseId='common_amulet_03',source='native-model-base'},
    ['amulet of almsivi intervention']={quality='common',group='jewelry',baseId='common_amulet_03',source='native-model-base'},
    ['amulet of ashamanu (unique)']={quality='expensive',group='jewelry',baseId='expensive_amulet_02',source='native-model-base'},
    ['amulet of balyna\'s antidote']={quality='common',group='jewelry',baseId='common_amulet_03',source='native-model-base'},
    ['amulet of balyna\'s soothing bal']={quality='common',group='jewelry',baseId='common_amulet_03',source='native-model-base'},
    ['amulet of divine intervention']={quality='common',group='jewelry',baseId='common_amulet_03',source='native-model-base'},
    ['amulet of domination']={quality='common',group='jewelry',baseId='common_amulet_03',source='native-model-base'},
    ['amulet of far silence']={quality='expensive',group='jewelry',baseId='expensive_amulet_02',source='native-model-base'},
    ['amulet of frost']={quality='expensive',group='jewelry',baseId='expensive_amulet_03',source='native-model-base'},
    ['amulet of health']={quality='expensive',group='jewelry',baseId='expensive_amulet_02',source='native-model-base'},
    ['amulet of igniis']={quality='extravagant',group='jewelry',baseId='extravagant_amulet_01',source='native-model-base'},
    ['amulet of infectious charm']={quality='expensive',group='jewelry',baseId='expensive_amulet_03',source='native-model-base'},
    ['amulet of levitating']={quality='expensive',group='jewelry',baseId='expensive_amulet_02',source='native-model-base'},
    ['amulet of light']={quality='common',group='jewelry',baseId='common_amulet_02',source='native-model-base'},
    ['amulet of locking']={quality='common',group='jewelry',baseId='common_amulet_03',source='native-model-base'},
    ['amulet of mark']={quality='expensive',group='jewelry',baseId='expensive_amulet_01',source='native-model-base'},
    ['amulet of mighty blows']={quality='common',group='jewelry',baseId='common_amulet_02',source='native-model-base'},
    ['amulet of opening']={quality='common',group='jewelry',baseId='common_amulet_04',source='native-model-base'},
    ['amulet of recall']={quality='extravagant',group='jewelry',baseId='extravagant_amulet_01',source='native-model-base'},
    ['amulet of rest']={quality='expensive',group='jewelry',baseId='expensive_amulet_02',source='native-model-base'},
    ['amulet of shades']={quality='extravagant',group='jewelry',baseId='extravagant_amulet_02',source='native-model-base'},
    ['amulet of shadows']={quality='extravagant',group='jewelry',baseId='extravagant_amulet_01',source='native-model-base'},
    ['amulet of shield']={quality='expensive',group='jewelry',baseId='expensive_amulet_03',source='native-model-base'},
    ['amulet of silence']={quality='extravagant',group='jewelry',baseId='extravagant_amulet_01',source='native-model-base'},
    ['amulet of slowfalling']={quality='exquisite',group='jewelry',baseId='exquisite_amulet_01',source='native-model-base'},
    ['amulet of spell absorption']={quality='extravagant',group='jewelry',baseId='extravagant_amulet_02',source='native-model-base'},
    ['amulet of stamina']={quality='common',group='jewelry',baseId='common_amulet_03',source='native-model-base'},
    ['amulet of verbosity']={quality='extravagant',group='jewelry',baseId='extravagant_amulet_01',source='native-model-base'},
    ['amulet of water walking']={quality='common',group='jewelry',baseId='common_amulet_05',source='native-model-base'},
    ['amulet_agustas_unique']={quality='extravagant',group='jewelry',baseId='extravagant_amulet_01',source='native-model-base'},
    ['amulet_aundae']={quality='extravagant',group='jewelry',baseId='extravagant_amulet_02',source='native-model-base'},
    ['amulet_berne']={quality='extravagant',group='jewelry',baseId='extravagant_amulet_02',source='native-model-base'},
    ['amulet_gaenor']={quality='extravagant',group='jewelry',baseId='extravagant_amulet_01',source='native-model-base'},
    ['amulet_gem_feeding']={quality='exquisite',group='jewelry',baseId='exquisite_amulet_01',source='native-model-base'},
    ['amulet_pop00']={quality='expensive',group='jewelry',baseId='expensive_amulet_01',source='native-model-base'},
    ['amulet_quarra']={quality='extravagant',group='jewelry',baseId='extravagant_amulet_02',source='native-model-base'},
    ['amulet_salandas']={quality='extravagant',group='jewelry',baseId='extravagant_amulet_02',source='native-model-base'},
    ['amulet_skink_unique']={quality='extravagant',group='jewelry',baseId='extravagant_amulet_01',source='native-model-base'},
    ['amulet_unity_uniq']={quality='expensive',group='jewelry',baseId='expensive_amulet_03',source='native-model-base'},
    ['amulet_usheeja']={quality='common',group='jewelry',baseId='',source='reviewed-special-quality'},
    ['amuletfleshmadewhole_uniq']={quality='extravagant',group='jewelry',baseId='extravagant_amulet_02',source='native-model-base'},
    ['ancestor\'s ring']={quality='extravagant',group='jewelry',baseId='extravagant_ring_02',source='native-model-base'},
    ['artifact_amulet of heartfire']={quality='exquisite',group='jewelry',baseId='',source='reviewed-special-quality'},
    ['artifact_amulet of heartheal']={quality='exquisite',group='jewelry',baseId='',source='reviewed-special-quality'},
    ['artifact_amulet of heartrime']={quality='exquisite',group='jewelry',baseId='',source='reviewed-special-quality'},
    ['artifact_amulet of heartthrum']={quality='exquisite',group='jewelry',baseId='',source='reviewed-special-quality'},
    ['artifact_belt_of_heartfire']={quality='exquisite',group='small',baseId='',source='reviewed-special-quality'},
    ['artifact_blood_ring']={quality='exquisite',group='jewelry',baseId='',source='reviewed-special-quality'},
    ['artifact_heart_ring']={quality='exquisite',group='jewelry',baseId='',source='reviewed-special-quality'},
    ['artifact_soul_ring']={quality='exquisite',group='jewelry',baseId='',source='reviewed-special-quality'},
    ['aryongloveleft']={quality='expensive',group='small',baseId='expensive_glove_left_01',source='native-model-base'},
    ['aryongloveright']={quality='expensive',group='small',baseId='expensive_glove_left_01',source='native-model-base'},
    ['balm amulet']={quality='common',group='jewelry',baseId='common_amulet_04',source='native-model-base'},
    ['belt of balyna\'s soothing balm']={quality='common',group='small',baseId='common_belt_02',source='native-model-base'},
    ['belt of charisma']={quality='common',group='small',baseId='common_belt_05',source='native-model-base'},
    ['belt of feet of notorgo']={quality='common',group='small',baseId='common_belt_04',source='native-model-base'},
    ['belt of fortitude']={quality='common',group='small',baseId='common_belt_05',source='native-model-base'},
    ['belt of free action']={quality='expensive',group='small',baseId='expensive_belt_02',source='native-model-base'},
    ['belt of heartfire']={quality='exquisite',group='small',baseId='',source='reviewed-special-quality'},
    ['belt of iron will']={quality='common',group='small',baseId='common_belt_03',source='native-model-base'},
    ['belt of jack of trades']={quality='common',group='small',baseId='common_belt_05',source='native-model-base'},
    ['belt of nimbleness']={quality='common',group='small',baseId='common_belt_04',source='native-model-base'},
    ['belt of northern knuck knuck']={quality='extravagant',group='small',baseId='extravagant_belt_02',source='native-model-base'},
    ['belt of orc\'s strength']={quality='common',group='small',baseId='common_belt_04',source='native-model-base'},
    ['belt of the armor of god']={quality='expensive',group='small',baseId='expensive_belt_02',source='native-model-base'},
    ['belt of vigor']={quality='common',group='small',baseId='common_belt_02',source='native-model-base'},
    ['belt of wisdom']={quality='common',group='small',baseId='common_belt_01',source='native-model-base'},
    ['belt_goval']={quality='common',group='small',baseId='common_belt_02',source='native-model-base'},
    ['bitter_hand']={quality='common',group='small',baseId='common_glove_left_01',source='native-model-base'},
    ['black_blindfold_glove']={quality='extravagant',group='small',baseId='extravagant_glove_left_01',source='native-model-base'},
    ['blind ring']={quality='common',group='jewelry',baseId='common_ring_02',source='native-model-base'},
    ['blood belt']={quality='expensive',group='small',baseId='expensive_belt_01',source='native-model-base'},
    ['blood despair amulet']={quality='expensive',group='jewelry',baseId='expensive_amulet_02',source='native-model-base'},
    ['blood ring']={quality='exquisite',group='jewelry',baseId='',source='reviewed-special-quality'},
    ['bm_amulspd1']={quality='exquisite',group='jewelry',baseId='exquisite_amulet_01',source='native-model-base'},
    ['bm_amulstr1']={quality='exquisite',group='jewelry',baseId='exquisite_amulet_01',source='native-model-base'},
    ['bm_black_glove_l_s']={quality='common',group='small',baseId='common_glove_l_moragtong',source='native-model-base'},
    ['bm_black_glove_r_s']={quality='common',group='small',baseId='common_glove_l_moragtong',source='native-model-base'},
    ['bm_nordic01_glovel']={quality='common',group='small',baseId='bm_nordic01_glovel',source='native-model-base'},
    ['bm_nordic01_glover']={quality='common',group='small',baseId='bm_nordic01_glovel',source='native-model-base'},
    ['bm_nordic01_robe']={quality='common',group='robe',baseId='bm_nordic01_robe',source='native-model-base'},
    ['bm_nordic01_robe_whitewalk']={quality='common',group='robe',baseId='bm_nordic01_robe',source='native-model-base'},
    ['bm_nordic01_shoes']={quality='common',group='small',baseId='bm_nordic01_shoes',source='native-model-base'},
    ['bm_nordic02_glovel']={quality='common',group='small',baseId='bm_nordic02_glovel',source='native-model-base'},
    ['bm_nordic02_glover']={quality='common',group='small',baseId='bm_nordic02_glovel',source='native-model-base'},
    ['bm_nordic02_shoes']={quality='common',group='small',baseId='bm_nordic02_shoes',source='native-model-base'},
    ['bm_ring_aesliip']={quality='extravagant',group='jewelry',baseId='extravagant_ring_02',source='native-model-base'},
    ['bm_ring_hircine']={quality='exquisite',group='jewelry',baseId='',source='reviewed-special-quality'},
    ['bm_ring_marksman']={quality='expensive',group='jewelry',baseId='expensive_ring_02',source='native-model-base'},
    ['bm_ring_view']={quality='exquisite',group='jewelry',baseId='exquisite_ring_01',source='native-model-base'},
    ['bm_wool01_glovel']={quality='common',group='small',baseId='bm_wool01_glovel',source='native-model-base'},
    ['bm_wool01_glover']={quality='common',group='small',baseId='bm_wool01_glovel',source='native-model-base'},
    ['bm_wool01_robe']={quality='common',group='robe',baseId='bm_wool01_robe',source='native-model-base'},
    ['bm_wool01_shoes']={quality='common',group='small',baseId='bm_wool01_shoes',source='native-model-base'},
    ['bm_wool02_glovel']={quality='common',group='small',baseId='bm_wool02_glovel',source='native-model-base'},
    ['bm_wool02_glover']={quality='common',group='small',baseId='bm_wool02_glovel',source='native-model-base'},
    ['bm_wool02_shoes']={quality='common',group='small',baseId='bm_wool02_shoes',source='native-model-base'},
    ['bone charm']={quality='extravagant',group='jewelry',baseId='extravagant_amulet_02',source='native-model-base'},
    ['bone guard belt']={quality='expensive',group='small',baseId='expensive_belt_03',source='native-model-base'},
    ['bonebiter charm']={quality='common',group='jewelry',baseId='common_amulet_01',source='native-model-base'},
    ['brawlers_belt']={quality='common',group='small',baseId='common_belt_01',source='native-model-base'},
    ['bugharz\'s belt']={quality='extravagant',group='small',baseId='extravagant_belt_01',source='native-model-base'},
    ['caius_ring']={quality='common',group='jewelry',baseId='common_ring_01',source='native-model-base'},
    ['caliginy ring']={quality='expensive',group='jewelry',baseId='expensive_ring_02',source='native-model-base'},
    ['chameleon ring']={quality='common',group='jewelry',baseId='common_ring_02',source='native-model-base'},
    ['champion belt']={quality='expensive',group='small',baseId='expensive_belt_01',source='native-model-base'},
    ['cl_ringofregeneration']={quality='expensive',group='jewelry',baseId='expensive_ring_01',source='native-model-base'},
    ['clench charm']={quality='common',group='jewelry',baseId='common_amulet_01',source='native-model-base'},
    ['common_amulet_01']={quality='common',group='jewelry',baseId='common_amulet_01',source='native-model-base'},
    ['common_amulet_02']={quality='common',group='jewelry',baseId='common_amulet_02',source='native-model-base'},
    ['common_amulet_03']={quality='common',group='jewelry',baseId='common_amulet_03',source='native-model-base'},
    ['common_amulet_04']={quality='common',group='jewelry',baseId='common_amulet_04',source='native-model-base'},
    ['common_amulet_05']={quality='common',group='jewelry',baseId='common_amulet_05',source='native-model-base'},
    ['common_belt_01']={quality='common',group='small',baseId='common_belt_01',source='native-model-base'},
    ['common_belt_02']={quality='common',group='small',baseId='common_belt_02',source='native-model-base'},
    ['common_belt_03']={quality='common',group='small',baseId='common_belt_03',source='native-model-base'},
    ['common_belt_04']={quality='common',group='small',baseId='common_belt_04',source='native-model-base'},
    ['common_belt_05']={quality='common',group='small',baseId='common_belt_05',source='native-model-base'},
    ['common_glove_l_balmolagmer']={quality='common',group='small',baseId='common_glove_l_balmolagmer',source='native-model-base'},
    ['common_glove_l_moragtong']={quality='common',group='small',baseId='common_glove_l_moragtong',source='native-model-base'},
    ['common_glove_left_01']={quality='common',group='small',baseId='common_glove_left_01',source='native-model-base'},
    ['common_glove_r_balmolagmer']={quality='common',group='small',baseId='common_glove_l_balmolagmer',source='native-model-base'},
    ['common_glove_r_moragtong']={quality='common',group='small',baseId='common_glove_l_moragtong',source='native-model-base'},
    ['common_glove_right_01']={quality='common',group='small',baseId='common_glove_left_01',source='native-model-base'},
    ['common_ring_01']={quality='common',group='jewelry',baseId='common_ring_01',source='native-model-base'},
    ['common_ring_01_arena']={quality='common',group='jewelry',baseId='common_ring_01',source='native-model-base'},
    ['common_ring_01_fg_corp01']={quality='common',group='jewelry',baseId='common_ring_01',source='native-model-base'},
    ['common_ring_01_fg_nchur01']={quality='common',group='jewelry',baseId='common_ring_01',source='native-model-base'},
    ['common_ring_01_fg_nchur02']={quality='common',group='jewelry',baseId='common_ring_01',source='native-model-base'},
    ['common_ring_01_fg_nchur03']={quality='common',group='jewelry',baseId='common_ring_01',source='native-model-base'},
    ['common_ring_01_fg_nchur04']={quality='common',group='jewelry',baseId='common_ring_01',source='native-model-base'},
    ['common_ring_01_haunt_ken']={quality='common',group='jewelry',baseId='common_ring_01',source='native-model-base'},
    ['common_ring_01_mgbwg']={quality='common',group='jewelry',baseId='common_ring_01',source='native-model-base'},
    ['common_ring_01_mge']={quality='common',group='jewelry',baseId='common_ring_01',source='native-model-base'},
    ['common_ring_01_tt_mountkand']={quality='common',group='jewelry',baseId='common_ring_01',source='native-model-base'},
    ['common_ring_02']={quality='common',group='jewelry',baseId='common_ring_02',source='native-model-base'},
    ['common_ring_03']={quality='common',group='jewelry',baseId='common_ring_03',source='native-model-base'},
    ['common_ring_04']={quality='common',group='jewelry',baseId='common_ring_04',source='native-model-base'},
    ['common_ring_05']={quality='common',group='jewelry',baseId='common_ring_05',source='native-model-base'},
    ['common_ring_05_bm_uni']={quality='common',group='jewelry',baseId='common_ring_05',source='native-model-base'},
    ['common_ring_danar']={quality='common',group='jewelry',baseId='common_ring_02',source='native-model-base'},
    ['common_ring_tsiya']={quality='common',group='jewelry',baseId='common_ring_02',source='native-model-base'},
    ['common_robe_01']={quality='common',group='robe',baseId='common_robe_01',source='native-model-base'},
    ['common_robe_02']={quality='common',group='robe',baseId='common_robe_02',source='native-model-base'},
    ['common_robe_02_h']={quality='common',group='robe',baseId='common_robe_05_a',source='native-model-base'},
    ['common_robe_02_hh']={quality='common',group='robe',baseId='common_robe_02_hh',source='native-model-base'},
    ['common_robe_02_r']={quality='common',group='robe',baseId='common_robe_02_r',source='native-model-base'},
    ['common_robe_02_rr']={quality='common',group='robe',baseId='common_robe_02_rr',source='native-model-base'},
    ['common_robe_02_t']={quality='common',group='robe',baseId='common_robe_02_t',source='native-model-base'},
    ['common_robe_02_tt']={quality='common',group='robe',baseId='common_robe_02_tt',source='native-model-base'},
    ['common_robe_03']={quality='common',group='robe',baseId='common_robe_03',source='native-model-base'},
    ['common_robe_03_a']={quality='common',group='robe',baseId='common_robe_03_a',source='native-model-base'},
    ['common_robe_03_b']={quality='common',group='robe',baseId='common_robe_03_b',source='native-model-base'},
    ['common_robe_04']={quality='common',group='robe',baseId='common_robe_04',source='native-model-base'},
    ['common_robe_05']={quality='common',group='robe',baseId='common_robe_05',source='native-model-base'},
    ['common_robe_05_a']={quality='common',group='robe',baseId='common_robe_05_a',source='native-model-base'},
    ['common_robe_05_b']={quality='common',group='robe',baseId='common_robe_05_b',source='native-model-base'},
    ['common_robe_05_c']={quality='common',group='robe',baseId='common_robe_05_c',source='native-model-base'},
    ['common_robe_eot']={quality='common',group='robe',baseId='common_robe_eot',source='native-model-base'},
    ['common_robe_unique']={quality='common',group='robe',baseId='common_robe_unique',source='native-model-base'},
    ['common_shoes_01']={quality='common',group='small',baseId='common_shoes_01',source='native-model-base'},
    ['common_shoes_02']={quality='common',group='small',baseId='common_shoes_02',source='native-model-base'},
    ['common_shoes_02_surefeet']={quality='common',group='small',baseId='common_shoes_02',source='native-model-base'},
    ['common_shoes_03']={quality='common',group='small',baseId='common_shoes_03',source='native-model-base'},
    ['common_shoes_04']={quality='common',group='small',baseId='common_shoes_04',source='native-model-base'},
    ['common_shoes_05']={quality='common',group='small',baseId='common_shoes_05',source='native-model-base'},
    ['common_shoes_06']={quality='common',group='small',baseId='common_shoes_06',source='native-model-base'},
    ['common_shoes_07']={quality='common',group='small',baseId='common_shoes_07',source='native-model-base'},
    ['crimson despair amulet']={quality='expensive',group='jewelry',baseId='expensive_amulet_03',source='native-model-base'},
    ['cruel flamebolt ring']={quality='common',group='jewelry',baseId='common_ring_05',source='native-model-base'},
    ['cruel shardbolt ring']={quality='common',group='jewelry',baseId='common_ring_05',source='native-model-base'},
    ['cruel sparkbolt ring']={quality='common',group='jewelry',baseId='common_ring_05',source='native-model-base'},
    ['cruel viperbolt ring']={quality='common',group='jewelry',baseId='common_ring_05',source='native-model-base'},
    ['crying ring']={quality='common',group='jewelry',baseId='common_ring_02',source='native-model-base'},
    ['daedric_special']={quality='common',group='jewelry',baseId='',source='reviewed-special-quality'},
    ['daedric_special01']={quality='common',group='jewelry',baseId='',source='reviewed-special-quality'},
    ['detect_enchantment_ring']={quality='expensive',group='jewelry',baseId='expensive_ring_03',source='native-model-base'},
    ['dire flamebolt ring']={quality='common',group='jewelry',baseId='common_ring_02',source='native-model-base'},
    ['dire shardbolt ring']={quality='common',group='jewelry',baseId='common_ring_02',source='native-model-base'},
    ['dire sparkbolt ring']={quality='common',group='jewelry',baseId='common_ring_02',source='native-model-base'},
    ['dire viperbolt ring']={quality='common',group='jewelry',baseId='common_ring_02',source='native-model-base'},
    ['distraction ring']={quality='common',group='jewelry',baseId='common_ring_01',source='native-model-base'},
    ['doze charm']={quality='common',group='jewelry',baseId='common_amulet_02',source='native-model-base'},
    ['ember hand']={quality='common',group='small',baseId='common_glove_left_01',source='native-model-base'},
    ['ember_hand']={quality='common',group='small',baseId='common_glove_left_01',source='native-model-base'},
    ['evil eye charm']={quality='common',group='jewelry',baseId='common_amulet_01',source='native-model-base'},
    ['expensive_amulet_01']={quality='expensive',group='jewelry',baseId='expensive_amulet_01',source='native-model-base'},
    ['expensive_amulet_02']={quality='expensive',group='jewelry',baseId='expensive_amulet_02',source='native-model-base'},
    ['expensive_amulet_03']={quality='expensive',group='jewelry',baseId='expensive_amulet_03',source='native-model-base'},
    ['expensive_amulet_aeta']={quality='expensive',group='jewelry',baseId='expensive_amulet_03',source='native-model-base'},
    ['expensive_amulet_delyna']={quality='expensive',group='jewelry',baseId='expensive_amulet_01',source='native-model-base'},
    ['expensive_amulet_methas']={quality='expensive',group='jewelry',baseId='expensive_amulet_03',source='native-model-base'},
    ['expensive_belt_01']={quality='expensive',group='small',baseId='expensive_belt_01',source='native-model-base'},
    ['expensive_belt_02']={quality='expensive',group='small',baseId='expensive_belt_02',source='native-model-base'},
    ['expensive_belt_03']={quality='expensive',group='small',baseId='expensive_belt_03',source='native-model-base'},
    ['expensive_glove_left_01']={quality='expensive',group='small',baseId='expensive_glove_left_01',source='native-model-base'},
    ['expensive_glove_left_ilmeni']={quality='expensive',group='small',baseId='expensive_glove_left_01',source='native-model-base'},
    ['expensive_glove_right_01']={quality='expensive',group='small',baseId='expensive_glove_left_01',source='native-model-base'},
    ['expensive_ring_01']={quality='expensive',group='jewelry',baseId='expensive_ring_01',source='native-model-base'},
    ['expensive_ring_01_bill']={quality='expensive',group='jewelry',baseId='expensive_ring_01',source='native-model-base'},
    ['expensive_ring_01_hrdt']={quality='expensive',group='jewelry',baseId='expensive_ring_01',source='native-model-base'},
    ['expensive_ring_02']={quality='expensive',group='jewelry',baseId='expensive_ring_02',source='native-model-base'},
    ['expensive_ring_03']={quality='expensive',group='jewelry',baseId='expensive_ring_03',source='native-model-base'},
    ['expensive_ring_aeta']={quality='expensive',group='jewelry',baseId='expensive_ring_03',source='native-model-base'},
    ['expensive_ring_erna']={quality='expensive',group='jewelry',baseId='expensive_ring_03',source='native-model-base'},
    ['expensive_robe_01']={quality='expensive',group='robe',baseId='expensive_robe_01',source='native-model-base'},
    ['expensive_robe_02']={quality='expensive',group='robe',baseId='expensive_robe_02',source='native-model-base'},
    ['expensive_robe_02_a']={quality='expensive',group='robe',baseId='expensive_robe_02_a',source='native-model-base'},
    ['expensive_robe_03']={quality='expensive',group='robe',baseId='expensive_robe_03',source='native-model-base'},
    ['expensive_shoes_01']={quality='expensive',group='small',baseId='expensive_shoes_01',source='native-model-base'},
    ['expensive_shoes_02']={quality='expensive',group='small',baseId='expensive_shoes_02',source='native-model-base'},
    ['expensive_shoes_03']={quality='expensive',group='small',baseId='expensive_shoes_03',source='native-model-base'},
    ['expensive_shoes_mournhold']={quality='expensive',group='small',baseId='expensive_shoes_mournhold',source='native-model-base'},
    ['exquisite_amulet_01']={quality='exquisite',group='jewelry',baseId='exquisite_amulet_01',source='native-model-base'},
    ['exquisite_amulet_arobar1']={quality='exquisite',group='jewelry',baseId='exquisite_amulet_01',source='native-model-base'},
    ['exquisite_amulet_hlervu1']={quality='exquisite',group='jewelry',baseId='exquisite_amulet_01',source='native-model-base'},
    ['exquisite_belt_01']={quality='exquisite',group='small',baseId='exquisite_belt_01',source='native-model-base'},
    ['exquisite_ring_01']={quality='exquisite',group='jewelry',baseId='exquisite_ring_01',source='native-model-base'},
    ['exquisite_ring_02']={quality='exquisite',group='jewelry',baseId='exquisite_ring_01',source='native-model-base'},
    ['exquisite_ring_brallion']={quality='exquisite',group='jewelry',baseId='exquisite_ring_01',source='native-model-base'},
    ['exquisite_ring_processus']={quality='exquisite',group='jewelry',baseId='exquisite_ring_01',source='native-model-base'},
    ['exquisite_robe_01']={quality='exquisite',group='robe',baseId='exquisite_robe_01',source='native-model-base'},
    ['exquisite_robe_drake\'s pride']={quality='exquisite',group='robe',baseId='exquisite_robe_01',source='native-model-base'},
    ['exquisite_shoes_01']={quality='exquisite',group='small',baseId='exquisite_shoes_01',source='native-model-base'},
    ['extravagant_amulet_01']={quality='extravagant',group='jewelry',baseId='extravagant_amulet_01',source='native-model-base'},
    ['extravagant_amulet_02']={quality='extravagant',group='jewelry',baseId='extravagant_amulet_02',source='native-model-base'},
    ['extravagant_belt_01']={quality='extravagant',group='small',baseId='extravagant_belt_01',source='native-model-base'},
    ['extravagant_belt_02']={quality='extravagant',group='small',baseId='extravagant_belt_02',source='native-model-base'},
    ['extravagant_belt_hf']={quality='extravagant',group='small',baseId='extravagant_belt_01',source='native-model-base'},
    ['extravagant_glove_left_01']={quality='extravagant',group='small',baseId='extravagant_glove_left_01',source='native-model-base'},
    ['extravagant_glove_left_maur']={quality='extravagant',group='small',baseId='extravagant_glove_left_01',source='native-model-base'},
    ['extravagant_glove_right_01']={quality='extravagant',group='small',baseId='extravagant_glove_left_01',source='native-model-base'},
    ['extravagant_glove_right_maur']={quality='extravagant',group='small',baseId='extravagant_glove_left_01',source='native-model-base'},
    ['extravagant_ring_01']={quality='extravagant',group='jewelry',baseId='extravagant_ring_01',source='native-model-base'},
    ['extravagant_ring_02']={quality='extravagant',group='jewelry',baseId='extravagant_ring_02',source='native-model-base'},
    ['extravagant_ring_aund_uni']={quality='extravagant',group='jewelry',baseId='extravagant_ring_02',source='native-model-base'},
    ['extravagant_robe_01']={quality='extravagant',group='robe',baseId='extravagant_robe_01',source='native-model-base'},
    ['extravagant_robe_01_a']={quality='extravagant',group='robe',baseId='extravagant_robe_01_a',source='native-model-base'},
    ['extravagant_robe_01_b']={quality='extravagant',group='robe',baseId='extravagant_robe_01_b',source='native-model-base'},
    ['extravagant_robe_01_c']={quality='extravagant',group='robe',baseId='extravagant_robe_01_c',source='native-model-base'},
    ['extravagant_robe_01_h']={quality='extravagant',group='robe',baseId='extravagant_robe_01_h',source='native-model-base'},
    ['extravagant_robe_01_r']={quality='extravagant',group='robe',baseId='extravagant_robe_01_r',source='native-model-base'},
    ['extravagant_robe_01_red']={quality='extravagant',group='robe',baseId='extravagant_robe_01',source='native-model-base'},
    ['extravagant_robe_01_t']={quality='extravagant',group='robe',baseId='extravagant_robe_01_t',source='native-model-base'},
    ['extravagant_robe_02']={quality='extravagant',group='robe',baseId='extravagant_robe_02',source='native-model-base'},
    ['extravagant_robe_02_elanande']={quality='extravagant',group='robe',baseId='extravagant_robe_02',source='native-model-base'},
    ['extravagant_rt_art_wild']={quality='extravagant',group='small',baseId='extravagant_glove_left_01',source='native-model-base'},
    ['extravagant_shoes_01']={quality='extravagant',group='small',baseId='extravagant_shoes_01',source='native-model-base'},
    ['extravagant_shoes_02']={quality='extravagant',group='small',baseId='extravagant_shoes_02',source='native-model-base'},
    ['eye-maze ring']={quality='expensive',group='jewelry',baseId='expensive_ring_03',source='native-model-base'},
    ['father\'s belt']={quality='expensive',group='small',baseId='expensive_belt_01',source='native-model-base'},
    ['feather belt']={quality='expensive',group='small',baseId='expensive_belt_02',source='native-model-base'},
    ['feather ring']={quality='expensive',group='jewelry',baseId='expensive_ring_02',source='native-model-base'},
    ['fenrick\'s doorjam ring']={quality='common',group='jewelry',baseId='common_ring_01',source='native-model-base'},
    ['fighter_ring']={quality='common',group='jewelry',baseId='common_ring_02',source='native-model-base'},
    ['firestone']={quality='common',group='jewelry',baseId='common_ring_02',source='native-model-base'},
    ['first barrier belt']={quality='common',group='small',baseId='common_belt_04',source='native-model-base'},
    ['first barrier ring']={quality='common',group='jewelry',baseId='common_ring_02',source='native-model-base'},
    ['flamebolt ring']={quality='common',group='jewelry',baseId='common_ring_04',source='native-model-base'},
    ['flameeater robe']={quality='extravagant',group='robe',baseId='extravagant_robe_01_t',source='native-model-base'},
    ['flameguard robe']={quality='common',group='robe',baseId='common_robe_02_t',source='native-model-base'},
    ['flamemirror robe']={quality='extravagant',group='robe',baseId='extravagant_robe_01_t',source='native-model-base'},
    ['foe-grinder']={quality='common',group='jewelry',baseId='common_ring_05',source='native-model-base'},
    ['foe-quern']={quality='common',group='jewelry',baseId='common_ring_05',source='native-model-base'},
    ['founder\'s belt']={quality='extravagant',group='small',baseId='extravagant_belt_01',source='native-model-base'},
    ['frosteater robe']={quality='extravagant',group='robe',baseId='extravagant_robe_01_t',source='native-model-base'},
    ['frostguard robe']={quality='common',group='robe',baseId='common_robe_02_t',source='native-model-base'},
    ['frostmirror robe']={quality='extravagant',group='robe',baseId='extravagant_robe_01_t',source='native-model-base'},
    ['fuddle charm']={quality='common',group='jewelry',baseId='common_amulet_01',source='native-model-base'},
    ['ghost charm']={quality='extravagant',group='jewelry',baseId='extravagant_amulet_02',source='native-model-base'},
    ['glenmoril_ring_bm']={quality='expensive',group='jewelry',baseId='expensive_ring_03',source='native-model-base'},
    ['graveward amulet']={quality='exquisite',group='jewelry',baseId='exquisite_amulet_01',source='native-model-base'},
    ['gripes charm']={quality='common',group='jewelry',baseId='common_amulet_01',source='native-model-base'},
    ['hawkshaw ring']={quality='common',group='jewelry',baseId='common_ring_02',source='native-model-base'},
    ['heart ring']={quality='exquisite',group='jewelry',baseId='',source='reviewed-special-quality'},
    ['heart_of_fire']={quality='expensive',group='jewelry',baseId='expensive_amulet_01',source='native-model-base'},
    ['heartbite ring']={quality='expensive',group='jewelry',baseId='expensive_ring_01',source='native-model-base'},
    ['hearth belt']={quality='expensive',group='small',baseId='expensive_belt_01',source='native-model-base'},
    ['heartstone']={quality='common',group='jewelry',baseId='common_ring_03',source='native-model-base'},
    ['helseth\'s collar']={quality='extravagant',group='jewelry',baseId='extravagant_amulet_02',source='native-model-base'},
    ['helseth\'s ring']={quality='expensive',group='jewelry',baseId='expensive_ring_01',source='native-model-base'},
    ['helseth\'s robe']={quality='exquisite',group='robe',baseId='',source='reviewed-special-quality'},
    ['herder\'s belt']={quality='common',group='small',baseId='common_belt_01',source='native-model-base'},
    ['hex charm']={quality='common',group='jewelry',baseId='common_amulet_01',source='native-model-base'},
    ['hlervu_locket_unique']={quality='common',group='jewelry',baseId='common_amulet_03',source='native-model-base'},
    ['hoptoad ring']={quality='common',group='jewelry',baseId='common_ring_02',source='native-model-base'},
    ['hort_ledd_robe_unique']={quality='extravagant',group='robe',baseId='extravagant_robe_01_b',source='native-model-base'},
    ['hortatorbelt']={quality='exquisite',group='small',baseId='exquisite_belt_01',source='native-model-base'},
    ['hortatorring']={quality='exquisite',group='jewelry',baseId='exquisite_ring_01',source='native-model-base'},
    ['hortatorrobe']={quality='exquisite',group='robe',baseId='exquisite_robe_01',source='native-model-base'},
    ['hroldar_ring']={quality='expensive',group='jewelry',baseId='expensive_ring_03',source='native-model-base'},
    ['hunter\'s belt']={quality='expensive',group='small',baseId='expensive_belt_03',source='native-model-base'},
    ['imperial belt']={quality='common',group='small',baseId='common_belt_01',source='native-model-base'},
    ['indoril_belt']={quality='common',group='small',baseId='common_belt_02',source='native-model-base'},
    ['juicedaw ring']={quality='extravagant',group='jewelry',baseId='extravagant_ring_01',source='native-model-base'},
    ['julielle_aumines_amulet']={quality='common',group='jewelry',baseId='common_amulet_02',source='native-model-base'},
    ['khan belt']={quality='extravagant',group='small',baseId='extravagant_belt_01',source='native-model-base'},
    ['left_hand_of_zenithar']={quality='expensive',group='small',baseId='expensive_glove_left_01',source='native-model-base'},
    ['left_hand_of_zenithar_en']={quality='expensive',group='small',baseId='expensive_glove_left_01',source='native-model-base'},
    ['life belt']={quality='common',group='small',baseId='common_belt_03',source='native-model-base'},
    ['life ring']={quality='common',group='jewelry',baseId='common_ring_03',source='native-model-base'},
    ['lifestone']={quality='common',group='jewelry',baseId='common_ring_04',source='native-model-base'},
    ['light amulet']={quality='common',group='jewelry',baseId='common_amulet_04',source='native-model-base'},
    ['light ring']={quality='expensive',group='jewelry',baseId='expensive_ring_02',source='native-model-base'},
    ['linus_iulus_maran amulet']={quality='expensive',group='jewelry',baseId='expensive_amulet_03',source='native-model-base'},
    ['linus_iulus_stendarran_belt']={quality='expensive',group='small',baseId='expensive_belt_03',source='native-model-base'},
    ['madstone']={quality='common',group='jewelry',baseId='',source='reviewed-special-quality'},
    ['mage_ring']={quality='common',group='jewelry',baseId='common_ring_03',source='native-model-base'},
    ['magickguard robe']={quality='common',group='robe',baseId='common_robe_02_t',source='native-model-base'},
    ['malipu_ataman\'s_belt']={quality='expensive',group='small',baseId='expensive_belt_01',source='native-model-base'},
    ['mandas_locket']={quality='exquisite',group='jewelry',baseId='exquisite_amulet_01',source='native-model-base'},
    ['mantle of woe']={quality='extravagant',group='robe',baseId='extravagant_robe_01',source='native-model-base'},
    ['maran amulet']={quality='expensive',group='jewelry',baseId='expensive_amulet_03',source='native-model-base'},
    ['mark_ring']={quality='expensive',group='jewelry',baseId='expensive_ring_01',source='native-model-base'},
    ['mazed_band']={quality='expensive',group='jewelry',baseId='expensive_ring_03',source='native-model-base'},
    ['mazed_band_end']={quality='expensive',group='jewelry',baseId='expensive_ring_03',source='native-model-base'},
    ['moon_and_star']={quality='exquisite',group='jewelry',baseId='',source='reviewed-special-quality'},
    ['mother\'s ring']={quality='common',group='jewelry',baseId='common_ring_01',source='native-model-base'},
    ['murdrum ring']={quality='expensive',group='jewelry',baseId='expensive_ring_02',source='native-model-base'},
    ['necromancers_amulet_uniq']={quality='exquisite',group='jewelry',baseId='exquisite_amulet_01',source='native-model-base'},
    ['nuccius_ring']={quality='extravagant',group='jewelry',baseId='extravagant_ring_01',source='native-model-base'},
    ['ondusi\'s key']={quality='common',group='jewelry',baseId='common_ring_02',source='native-model-base'},
    ['othril_ring']={quality='expensive',group='jewelry',baseId='expensive_ring_01',source='native-model-base'},
    ['peakstar_belt_unique']={quality='common',group='small',baseId='common_belt_04',source='native-model-base'},
    ['poisoneater robe']={quality='extravagant',group='robe',baseId='extravagant_robe_01_t',source='native-model-base'},
    ['poisonguard robe']={quality='common',group='robe',baseId='common_robe_02_t',source='native-model-base'},
    ['poisonmirror robe']={quality='extravagant',group='robe',baseId='extravagant_robe_01_t',source='native-model-base'},
    ['recall_ring']={quality='expensive',group='jewelry',baseId='expensive_ring_03',source='native-model-base'},
    ['red despair amulet']={quality='common',group='jewelry',baseId='common_amulet_02',source='native-model-base'},
    ['right_hand_of_zenithar']={quality='expensive',group='small',baseId='expensive_glove_left_01',source='native-model-base'},
    ['ring of aversion']={quality='expensive',group='jewelry',baseId='expensive_ring_03',source='native-model-base'},
    ['ring of azura']={quality='exquisite',group='jewelry',baseId='exquisite_ring_01',source='native-model-base'},
    ['ring of exhaustion']={quality='expensive',group='jewelry',baseId='expensive_ring_02',source='native-model-base'},
    ['ring of fire storm']={quality='expensive',group='jewelry',baseId='expensive_ring_03',source='native-model-base'},
    ['ring of fireball']={quality='expensive',group='jewelry',baseId='expensive_ring_02',source='native-model-base'},
    ['ring of fireballs']={quality='extravagant',group='jewelry',baseId='extravagant_ring_01',source='native-model-base'},
    ['ring of firefist']={quality='expensive',group='jewelry',baseId='expensive_ring_03',source='native-model-base'},
    ['ring of fleabite']={quality='common',group='jewelry',baseId='common_ring_04',source='native-model-base'},
    ['ring of hornhand']={quality='common',group='jewelry',baseId='common_ring_05',source='native-model-base'},
    ['ring of ice bolts']={quality='expensive',group='jewelry',baseId='expensive_ring_03',source='native-model-base'},
    ['ring of ice storm']={quality='expensive',group='jewelry',baseId='expensive_ring_03',source='native-model-base'},
    ['ring of icegrip']={quality='expensive',group='jewelry',baseId='expensive_ring_03',source='native-model-base'},
    ['ring of ironhand']={quality='common',group='jewelry',baseId='common_ring_05',source='native-model-base'},
    ['ring of knuckle luck']={quality='expensive',group='jewelry',baseId='expensive_ring_03',source='native-model-base'},
    ['ring of lightning bolt']={quality='expensive',group='jewelry',baseId='expensive_ring_03',source='native-model-base'},
    ['ring of lightning storm']={quality='expensive',group='jewelry',baseId='expensive_ring_02',source='native-model-base'},
    ['ring of medusa\'s gaze']={quality='extravagant',group='jewelry',baseId='extravagant_ring_02',source='native-model-base'},
    ['ring of night-eye']={quality='expensive',group='jewelry',baseId='expensive_ring_03',source='native-model-base'},
    ['ring of nullification']={quality='extravagant',group='jewelry',baseId='extravagant_ring_02',source='native-model-base'},
    ['ring of poisonblooms']={quality='common',group='jewelry',baseId='common_ring_05',source='native-model-base'},
    ['ring of shadow form']={quality='common',group='jewelry',baseId='common_ring_02',source='native-model-base'},
    ['ring of shockballs']={quality='expensive',group='jewelry',baseId='expensive_ring_03',source='native-model-base'},
    ['ring of shocking touch']={quality='common',group='jewelry',baseId='common_ring_01',source='native-model-base'},
    ['ring of sphere of negation']={quality='expensive',group='jewelry',baseId='expensive_ring_02',source='native-model-base'},
    ['ring of stormhand']={quality='expensive',group='jewelry',baseId='expensive_ring_03',source='native-model-base'},
    ['ring of tears']={quality='common',group='jewelry',baseId='common_ring_02',source='native-model-base'},
    ['ring of telekinesis_unique']={quality='expensive',group='jewelry',baseId='expensive_ring_03',source='native-model-base'},
    ['ring of the black hand']={quality='expensive',group='jewelry',baseId='expensive_ring_02',source='native-model-base'},
    ['ring of the five fingers of pai']={quality='common',group='jewelry',baseId='common_ring_03',source='native-model-base'},
    ['ring of toxic cloud']={quality='common',group='jewelry',baseId='common_ring_02',source='native-model-base'},
    ['ring of transcendent wisdom']={quality='extravagant',group='jewelry',baseId='extravagant_ring_01',source='native-model-base'},
    ['ring of transfiguring wisdom']={quality='extravagant',group='jewelry',baseId='extravagant_ring_01',source='native-model-base'},
    ['ring of vampire\'s kiss']={quality='expensive',group='jewelry',baseId='expensive_ring_02',source='native-model-base'},
    ['ring of wildfire']={quality='extravagant',group='jewelry',baseId='extravagant_ring_02',source='native-model-base'},
    ['ring of wizard\'s fire']={quality='expensive',group='jewelry',baseId='expensive_ring_02',source='native-model-base'},
    ['ring of wounds']={quality='common',group='jewelry',baseId='common_ring_03',source='native-model-base'},
    ['ring_blackjinx_uniq']={quality='extravagant',group='jewelry',baseId='extravagant_ring_01',source='native-model-base'},
    ['ring_dahrkmezalf_uniq']={quality='expensive',group='jewelry',baseId='expensive_ring_01',source='native-model-base'},
    ['ring_denstagmer_unique']={quality='exquisite',group='jewelry',baseId='',source='reviewed-special-quality'},
    ['ring_equity_uniq']={quality='expensive',group='jewelry',baseId='expensive_ring_02',source='native-model-base'},
    ['ring_fathasa_unique']={quality='exquisite',group='jewelry',baseId='exquisite_ring_01',source='native-model-base'},
    ['ring_keley']={quality='expensive',group='jewelry',baseId='expensive_ring_01',source='native-model-base'},
    ['ring_khajiit_unique']={quality='exquisite',group='jewelry',baseId='',source='reviewed-special-quality'},
    ['ring_marara_unique']={quality='exquisite',group='jewelry',baseId='exquisite_ring_01',source='native-model-base'},
    ['ring_mentor_unique']={quality='exquisite',group='jewelry',baseId='',source='reviewed-special-quality'},
    ['ring_phynaster_unique']={quality='exquisite',group='jewelry',baseId='',source='reviewed-special-quality'},
    ['ring_phynaster_unique_x']={quality='exquisite',group='jewelry',baseId='',source='reviewed-special-quality'},
    ['ring_shashev_unique']={quality='exquisite',group='jewelry',baseId='exquisite_ring_01',source='native-model-base'},
    ['ring_surrounding_unique']={quality='exquisite',group='jewelry',baseId='',source='reviewed-special-quality'},
    ['ring_vampiric_unique']={quality='exquisite',group='jewelry',baseId='',source='reviewed-special-quality'},
    ['ring_vampiric_unique_x']={quality='exquisite',group='jewelry',baseId='',source='reviewed-special-quality'},
    ['ring_warlock_unique']={quality='exquisite',group='jewelry',baseId='',source='reviewed-special-quality'},
    ['ring_warlock_unique_x']={quality='exquisite',group='jewelry',baseId='',source='reviewed-special-quality'},
    ['ring_wind_unique']={quality='exquisite',group='jewelry',baseId='',source='reviewed-special-quality'},
    ['ritual_ring']={quality='expensive',group='jewelry',baseId='expensive_ring_03',source='native-model-base'},
    ['robe of burdens']={quality='common',group='robe',baseId='common_robe_03',source='native-model-base'},
    ['robe of st roris']={quality='common',group='robe',baseId='common_robe_02',source='native-model-base'},
    ['robe of trials']={quality='expensive',group='robe',baseId='expensive_robe_02_a',source='native-model-base'},
    ['robe_lich_unique']={quality='exquisite',group='robe',baseId='',source='reviewed-special-quality'},
    ['robe_lich_unique_x']={quality='exquisite',group='robe',baseId='',source='reviewed-special-quality'},
    ['robe_of_erur_dan']={quality='common',group='robe',baseId='common_robe_04',source='native-model-base'},
    ['sacrifice ring']={quality='expensive',group='jewelry',baseId='expensive_ring_01',source='native-model-base'},
    ['sanguineamuletenterprise']={quality='extravagant',group='jewelry',baseId='extravagant_amulet_02',source='native-model-base'},
    ['sanguineamuletglibspeech']={quality='expensive',group='jewelry',baseId='expensive_amulet_02',source='native-model-base'},
    ['sanguineamuletnimblearmor']={quality='extravagant',group='jewelry',baseId='extravagant_amulet_01',source='native-model-base'},
    ['sanguinebeltbalancedarmor']={quality='extravagant',group='small',baseId='extravagant_belt_02',source='native-model-base'},
    ['sanguinebeltdeepbiting']={quality='extravagant',group='small',baseId='extravagant_belt_02',source='native-model-base'},
    ['sanguinebeltdenial']={quality='extravagant',group='small',baseId='extravagant_belt_02',source='native-model-base'},
    ['sanguinebeltfleetness']={quality='extravagant',group='small',baseId='extravagant_belt_02',source='native-model-base'},
    ['sanguinebelthewing']={quality='extravagant',group='small',baseId='extravagant_belt_02',source='native-model-base'},
    ['sanguinebeltimpaling']={quality='extravagant',group='small',baseId='extravagant_belt_02',source='native-model-base'},
    ['sanguinebeltmartialcraft']={quality='extravagant',group='small',baseId='extravagant_belt_02',source='native-model-base'},
    ['sanguinebeltsmiting']={quality='extravagant',group='small',baseId='extravagant_belt_02',source='native-model-base'},
    ['sanguinebeltstolidarmor']={quality='extravagant',group='small',baseId='extravagant_belt_02',source='native-model-base'},
    ['sanguinebeltsureflight']={quality='extravagant',group='small',baseId='extravagant_belt_02',source='native-model-base'},
    ['sanguinelglovesafekeeping']={quality='extravagant',group='small',baseId='extravagant_glove_left_01',source='native-model-base'},
    ['sanguinerglovehornyfist']={quality='extravagant',group='small',baseId='extravagant_glove_left_01',source='native-model-base'},
    ['sanguinergloveswiftblade']={quality='extravagant',group='small',baseId='extravagant_glove_left_01',source='native-model-base'},
    ['sanguineringfluidevasion']={quality='extravagant',group='jewelry',baseId='extravagant_ring_02',source='native-model-base'},
    ['sanguineringgoldenw']={quality='extravagant',group='jewelry',baseId='extravagant_ring_02',source='native-model-base'},
    ['sanguineringgreenw']={quality='extravagant',group='jewelry',baseId='extravagant_ring_02',source='native-model-base'},
    ['sanguineringredw']={quality='extravagant',group='jewelry',baseId='extravagant_ring_02',source='native-model-base'},
    ['sanguineringsilverw']={quality='extravagant',group='jewelry',baseId='extravagant_ring_02',source='native-model-base'},
    ['sanguineringsublimew']={quality='extravagant',group='jewelry',baseId='extravagant_ring_02',source='native-model-base'},
    ['sanguineringtranscendw']={quality='extravagant',group='jewelry',baseId='extravagant_ring_02',source='native-model-base'},
    ['sanguineringtransfigurw']={quality='extravagant',group='jewelry',baseId='extravagant_ring_02',source='native-model-base'},
    ['sanguineringunseenw']={quality='extravagant',group='jewelry',baseId='extravagant_ring_02',source='native-model-base'},
    ['sanguineshoesleaping']={quality='extravagant',group='small',baseId='extravagant_shoes_02',source='native-model-base'},
    ['sanguineshoesstalking']={quality='extravagant',group='small',baseId='extravagant_shoes_02',source='native-model-base'},
    ['sarandas_amulet']={quality='expensive',group='jewelry',baseId='expensive_amulet_01',source='native-model-base'},
    ['sarandas_belt']={quality='expensive',group='small',baseId='expensive_belt_01',source='native-model-base'},
    ['sarandas_ring_1']={quality='expensive',group='jewelry',baseId='expensive_ring_01',source='native-model-base'},
    ['sarandas_ring_2']={quality='expensive',group='jewelry',baseId='expensive_ring_02',source='native-model-base'},
    ['sarandas_shoes_2']={quality='exquisite',group='small',baseId='exquisite_shoes_01',source='native-model-base'},
    ['scamp slinker belt']={quality='common',group='small',baseId='common_belt_02',source='native-model-base'},
    ['second barrier belt']={quality='common',group='small',baseId='common_belt_05',source='native-model-base'},
    ['second barrier ring']={quality='expensive',group='jewelry',baseId='expensive_ring_01',source='native-model-base'},
    ['seizing']={quality='expensive',group='small',baseId='',source='reviewed-special-quality'},
    ['septim ring']={quality='exquisite',group='jewelry',baseId='exquisite_ring_01',source='native-model-base'},
    ['shadowmask ring']={quality='extravagant',group='jewelry',baseId='extravagant_ring_01',source='native-model-base'},
    ['shadowweave ring']={quality='expensive',group='jewelry',baseId='expensive_ring_03',source='native-model-base'},
    ['shame ring']={quality='expensive',group='jewelry',baseId='expensive_ring_02',source='native-model-base'},
    ['shardbolt ring']={quality='common',group='jewelry',baseId='common_ring_04',source='native-model-base'},
    ['sheogorath\'s signet ring']={quality='exquisite',group='jewelry',baseId='exquisite_ring_01',source='native-model-base'},
    ['shockeater robe']={quality='extravagant',group='robe',baseId='extravagant_robe_01_t',source='native-model-base'},
    ['shockguard robe']={quality='common',group='robe',baseId='common_robe_02_t',source='native-model-base'},
    ['shockmirror robe']={quality='extravagant',group='robe',baseId='extravagant_robe_01_t',source='native-model-base'},
    ['shoes of st. rilms']={quality='expensive',group='small',baseId='',source='reviewed-special-quality'},
    ['shoes_of_conviction']={quality='expensive',group='small',baseId='expensive_shoes_03',source='native-model-base'},
    ['silence charm']={quality='expensive',group='jewelry',baseId='expensive_amulet_01',source='native-model-base'},
    ['sleep amulet']={quality='common',group='jewelry',baseId='common_amulet_04',source='native-model-base'},
    ['slippers_of_doom']={quality='common',group='small',baseId='common_shoes_01',source='native-model-base'},
    ['soul ring']={quality='exquisite',group='jewelry',baseId='',source='reviewed-special-quality'},
    ['soulpinch charm']={quality='expensive',group='jewelry',baseId='expensive_amulet_01',source='native-model-base'},
    ['sparkbolt ring']={quality='common',group='jewelry',baseId='common_ring_04',source='native-model-base'},
    ['spirit charm']={quality='expensive',group='jewelry',baseId='expensive_amulet_01',source='native-model-base'},
    ['spiritstrike ring']={quality='extravagant',group='jewelry',baseId='extravagant_ring_01',source='native-model-base'},
    ['st. felm\'s fire']={quality='expensive',group='jewelry',baseId='expensive_ring_02',source='native-model-base'},
    ['st. sotha\'s judgement']={quality='expensive',group='jewelry',baseId='expensive_amulet_02',source='native-model-base'},
    ['stendarran belt']={quality='expensive',group='small',baseId='expensive_belt_03',source='native-model-base'},
    ['stumble charm']={quality='common',group='jewelry',baseId='common_amulet_01',source='native-model-base'},
    ['summon ancestor amulet']={quality='extravagant',group='jewelry',baseId='extravagant_amulet_02',source='native-model-base'},
    ['teeth']={quality='common',group='jewelry',baseId='',source='reviewed-special-quality'},
    ['templar belt']={quality='common',group='small',baseId='common_belt_01',source='native-model-base'},
    ['thief_ring']={quality='common',group='jewelry',baseId='common_ring_04',source='native-model-base'},
    ['third barrier belt']={quality='extravagant',group='small',baseId='extravagant_belt_02',source='native-model-base'},
    ['third barrier ring']={quality='expensive',group='jewelry',baseId='expensive_ring_01',source='native-model-base'},
    ['thong']={quality='common',group='jewelry',baseId='',source='reviewed-special-quality'},
    ['thunderfall']={quality='extravagant',group='jewelry',baseId='extravagant_amulet_01',source='native-model-base'},
    ['ulfgar_ring']={quality='expensive',group='jewelry',baseId='expensive_ring_03',source='native-model-base'},
    ['variner\'s ring']={quality='expensive',group='jewelry',baseId='expensive_ring_02',source='native-model-base'},
    ['veloth\'s robe']={quality='expensive',group='robe',baseId='expensive_robe_02_a',source='native-model-base'},
    ['viperbolt ring']={quality='common',group='jewelry',baseId='common_ring_04',source='native-model-base'},
    ['warden\'s ring']={quality='expensive',group='jewelry',baseId='expensive_ring_02',source='native-model-base'},
    ['watcher\'s belt']={quality='common',group='small',baseId='common_belt_01',source='native-model-base'},
    ['weeping robe']={quality='expensive',group='robe',baseId='expensive_robe_02',source='native-model-base'},
    ['wild sty ring']={quality='common',group='jewelry',baseId='common_ring_02',source='native-model-base'},
    ['witch charm']={quality='expensive',group='jewelry',baseId='expensive_ring_01',source='native-model-base'},
    ['woe charm']={quality='common',group='jewelry',baseId='common_amulet_01',source='native-model-base'},
    ['zenithar\'s_warning']={quality='common',group='small',baseId='common_glove_left_01',source='native-model-base'},
    ['zenithar\'s_wiles']={quality='common',group='small',baseId='common_glove_left_01',source='native-model-base'},
    ['zenithar_whispers']={quality='exquisite',group='jewelry',baseId='exquisite_amulet_01',source='native-model-base'},
}

-- Explicit technical/body-part exclusions are outside the approved material
-- roster. Return nil so the common accessor preserves winning native capacity.
local excluded={
    ['werewolfrobe']='system-werewolf-appearance',
    ['bm nord leg']='unlisted-flesh-material',
    ['bound_boots']='system-bound-equipment',
    ['bound_cuirass']='system-bound-equipment',
    ['bound_gauntlet_left']='system-bound-equipment',
    ['bound_gauntlet_right']='system-bound-equipment',
    ['bound_helm']='system-bound-equipment',
    ['bound_shield']='system-bound-equipment',
    ['bound_battle_axe']='system-bound-equipment',
    ['bound_dagger']='system-bound-equipment',
    ['bound_longbow']='system-bound-equipment',
    ['bound_longsword']='system-bound-equipment',
    ['bound_mace']='system-bound-equipment',
    ['bound_spear']='system-bound-equipment',
}
local recordMaterials={
    -- Both false Sunder records use the ordinary Dwemer / Sunder appearance.
    -- This is capacity-only metadata; physical combat/Smithing metadata stays.
    ['false_sunder']='dwemer',
    ['sunder_fake']='dwemer',
}
local armorFamilyMaterials={
    indoril='indoril', nordicIron='nordicIron', nordic_iron='nordicIron',
    trollbone='trollbone', nordic='nordicmail',
    snow_wolf_armor='snowwolf', snow_bear_armor='snowbear',
}
local metadata
local generatedMetadata=require('scripts.Requiem.reqtificator_metadata')
local extraAuthored={weaponBladeBalance='equipment_weapon_blade_balance',
    weaponProfileBalance='equipment_weapon_profile_balance',
    weaponEconomyBalance='equipment_weapon_economy_balance',
    weaponUniqueBalance='equipment_weapon_unique_balance',
    weaponHandling='equipment_weapon_handling',armorEconomyBalance='equipment_armor_economy_balance'}
local function data()
    if not metadata then
        local ok,interfaces=pcall(require,'openmw.interfaces')
        local owner=ok and interfaces.RequiemStaticData
        if owner then
            local shared=owner.getEquipmentMetadata()
            metadata={catalog=shared.catalog.items,static=shared.staticClassification.items,
                database=shared.database.items,manifest=shared.supportManifest.items,
                physical=shared.physicalMaterial.items,armor=shared.armorBalance.items,
                generated=shared.reqtificator,shared=shared}
            return metadata
        end
        -- Offline audit and LOAD contexts have no container owner. Runtime
        -- consumers retain the shared bundle instead of loading private copies.
        metadata={
            catalog=require('scripts.Requiem.equipment_catalog').items,
            static=require('scripts.Requiem.equipment_static_classification').items,
            database=require('scripts.Requiem.equipment_database').items,
            manifest=require('scripts.Requiem.equipment_set_manifest').items,
            physical=require('scripts.Requiem.equipment_physical_material').items,
            armor=require('scripts.Requiem.equipment_armor_balance').items,
            generated=require('scripts.Requiem.reqtificator_generated'),
        }
    end
    return metadata
end
local function lookup(rows,id)
    return rows[id] or (id:sub(-2)=='_x' and rows[id:sub(1,-3)] or nil)
end
local function material(id,seen)
    seen=seen or {}
    assert(not seen[id],'Capacity metadata inheritance cycle: '..id)
    seen[id]=true
    local result,origin,kind
    local d=data()
    -- Same material precedence as the canonical equipment_stats resolver.
    for _,source in ipairs({'catalog','static','database','manifest','physical'}) do
        local row=lookup(d[source],id)
        if row then
            if row.inherits then result,origin,kind=material(row.inherits,seen) end
            if row.material then result,origin=row.material,source end
            kind=row.kind or kind
        end
    end
    seen[id]=nil
    return result,origin,kind
end
local function familyMaterial(id,seen)
    seen=seen or {}
    assert(not seen[id],'Capacity armor family inheritance cycle: '..id)
    seen[id]=true
    local d=data()
    local armor=lookup(d.armor,id)
    local family=armor and armor.armorBalanceFamily
    if family and family:sub(1,9)=='inherits:' then
        local value,parentFamily=familyMaterial(family:sub(10),seen)
        seen[id]=nil
        return value,parentFamily
    end
    local support=lookup(d.manifest,id)
    local explicit=armorFamilyMaterials[family] or armorFamilyMaterials[support and support.family]
    seen[id]=nil
    return explicit,family or (support and support.family)
end
local function inScope(id)
    local d=data()
    local row=d.catalog[id]
    local support=d.manifest[id]
    return row and row.sourceGroup=='base'
        or support and support.supported==true and support.craftable==true
end
local function skipped(reason)
    return nil,{excluded=true,reason=reason}
end
local function generated(id)
    local d=data()
    local row=generatedMetadata.row(d.generated,id)
    if not row then return nil end
    -- Authored decisions remain authoritative even for an unmanaged library
    -- entry. The external catalog cannot silently activate it or alter policy.
    for _,key in ipairs({'catalog','static','database','manifest','physical','armor'}) do
        if d[key][id] then return nil end
    end
    if clothing[id] then return nil end
    for key,module in pairs(extraAuthored)do
        local layer
        if d.shared then layer=d.shared[key]
        else layer=require('scripts.Requiem.'..module) end
        if layer and layer.items and layer.items[id] then return nil end
    end
    return row
end

-- kind is weapon/armor/clothing (staff is an alias of weapon); record.type is
-- the native numeric subtype, used solely for recipient-kind exclusions.
-- Unknown/unmapped records are never assigned a generic fallback capacity.
function M.resolve(recordId,kind,record)
    local id=string.lower(tostring(recordId or ''))
    kind=kind=='staff' and 'weapon' or kind
    if excluded[id] then return skipped(excluded[id]) end
    local subtype=record and record.type
    if kind=='weapon' and (subtype==11 or subtype==12 or subtype==13) then
        return skipped('ammunition-or-thrown')
    end
    if kind=='clothing' and (subtype==0 or subtype==2 or subtype==7) then
        return skipped('unlisted-clothing-type')
    end
    local automatic=generated(id)
    if automatic then
        if automatic.kind~=kind or automatic.nativeType~=subtype then
            return nil,{reason='record-kind-or-subtype-mismatch',recordId=id}
        end
        if automatic.materialState~='known' then return skipped('reqtificator-preserve-native-capacity') end
        local value=tonumber(automatic.enchantCapacity)
        if not value or value<0 then return skipped('reqtificator-preserve-native-capacity') end
        return value,{material=automatic.material,materialState=automatic.materialState,
            source='reqtificator',kind=kind}
    end
    if kind=='clothing' then
        local row=clothing[id]
        if not row then return nil,{reason='unclassified-clothing',recordId=id} end
        local group=subtype and ({[1]='small',[3]='small',[4]='robe',[5]='small',
            [6]='small',[8]='jewelry',[9]='jewelry'})[subtype] or row.group
        if not group then return skipped('unlisted-clothing-type') end
        return assert(cfg.clothing[group][row.quality]),{
            quality=row.quality,group=group,baseId=row.baseId,
            source=row.source,kind=kind,
        }
    end
    if kind~='weapon' and kind~='armor' then return skipped('unsupported-record-kind') end
    if not inScope(id) then return skipped('outside-approved-source-scope') end
    local mat,source,actualKind=material(id)
    if actualKind and actualKind~=kind then
        return nil,{reason='record-kind-mismatch',recordId=id}
    end
    local family
    if kind=='armor' then
        local override
        override,family=familyMaterial(id)
        if override then mat,source=override,'armor-family' end
    end
    if recordMaterials[id] then mat,source=recordMaterials[id],'reviewed-record-material' end
    local value=mat and cfg.materials[mat]
    if not value then return nil,{reason='unclassified-material',material=mat,recordId=id} end
    return value,{material=mat,family=family,source=source,kind=kind}
end

-- Exact supported identities only. Museum aliases above must actually exist in
-- the canonical catalog; an arbitrary mod ID with an _x suffix is not admitted.
function M.isManaged(recordId,kind)
    local id=string.lower(tostring(recordId or ''))
    if excluded[id] then return false end
    if generated(id) then return true end
    if kind=='clothing' then return clothing[id]~=nil end
    if kind=='staff' then kind='weapon' end
    return (kind=='weapon' or kind=='armor') and inScope(id) or false
end
M.clothing=clothing
M.excluded=excluded
return M
