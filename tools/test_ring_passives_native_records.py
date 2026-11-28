#!/usr/bin/env python3
"""113 reviewed worn Ring8 links: source evidence and isolated native edits."""
import hashlib
from pathlib import Path
import struct
import tempfile

from build_ingredient_harvest_patch import Record, header_count, records, sub
from build_staff_records import (ADDONS, EN_NAMES, ROOT, SOURCE, build,
                                build_apparel_overrides, read_apparel_config,
                                read_apparel_source, read_apparel_values, read_apparel_names)
from test_apparel_enchantment_removal import clothing, with_fields
from test_shoe_speech_native_records import approved_name, assert_only_link


# Independently reviewed Morrowind identities, never inferred from display names.
RINGS = {
    "helseth's ring": ('helseth_ring_en', 'requiem_ring_helseth_en'),
    "variner's ring": ('love_en', 'requiem_ring_variner_en'),
    'bm_ring_aesliip': ('bm_aesliip', 'requiem_ring_aesliip_en'),
    'bm_ring_marksman': ('deadlyslay_en', 'requiem_ring_raven_eye_en'),
    'life ring': ("veloth's benison_en", 'requiem_ring_life_en'),
    'cl_ringofregeneration': ('cl_ringofregeneration_en', 'requiem_ring_regeneration_en'),
    'feather ring': ('feather_en', 'requiem_ring_feather_en'),
    'first barrier ring': ('first barrier_en', 'requiem_ring_barrier_1_en'),
    'second barrier ring': ('second barrier_en', 'requiem_ring_barrier_2_en'),
    'third barrier ring': ('third barrier_en', 'requiem_ring_barrier_3_en'),
    'mage_ring': ('mage_en', 'requiem_ring_mage_en'),
    'fighter_ring': ('fighter_en', 'requiem_ring_fighter_en'),
    'thief_ring': ('thief_en', 'requiem_ring_thief_en'),
    "ancestor's ring": ('summon ancestral ghost_en', 'requiem_ring_ancestor_en'),
    'ring of shadow form': ('shadow form_en', 'requiem_ring_shadow_form_en'),
    'chameleon ring': ('chameleon_en', 'requiem_ring_chameleon_en'),
    'eye-maze ring': ("golanar's eye-maze_en", 'requiem_ring_eye_maze_en'),
    'shadowweave ring': ('shadowweave_en', 'requiem_ring_shadowweave_en'),
    'shadowmask ring': ('shadowmask_en', 'requiem_ring_shadowmask_en'),
    'ring of transcendent wisdom': ('dynamic transcendant wisdom_en', 'requiem_ring_transcendent_en'),
    'ring of transfiguring wisdom': ('dynamic transfiguring wisdom_e', 'requiem_ring_transfiguring_en'),
    'juicedaw ring': ("ulms juicedaw's feather_en", 'requiem_ring_juicedaw_en'),
    'lifestone': ('vitality_en', 'requiem_ring_lifestone_en'),
    'heartstone': ('fortitude_en', 'requiem_ring_heartstone_en'),
    'ring of night-eye': ('night-eye_en', 'requiem_ring_night_eye_en'),
    'light ring': ('light_en', 'requiem_ring_light_en'),
    'hoptoad ring': ("tinur's hoptoad_en", 'requiem_ring_hoptoad_en'),
    'caius_ring': ("caius' sloppy luck", 'requiem_ring_caius_en'),
    'akatosh ring': ("akatosh's blessing_en", 'requiem_ring_akatosh_en'),
    'septim ring': ("septim's blessing_en", 'requiem_ring_septim_en'),
    'ring_denstagmer_unique': ("denstagmer's ward", 'requiem_ring_denstagmer_en'),
    'ring_phynaster_unique': ("phynaster's barrier", 'requiem_ring_phynaster_en'),
    'ring_mentor_unique': ("the master's circle", 'requiem_ring_mentor_en'),
    'ring_wind_unique': ('wind whisper', 'requiem_ring_wind_en'),
    'ring_warlock_unique': ("warlock's sphere", 'requiem_ring_warlock_en'),
    'ring_keley': ('heal_minor', 'requiem_ring_keley_en'),
    "mother's ring": ("mother's kiss_en", 'requiem_ring_mother_en'),
    'hortatorring': ('hortatorring_uniq', 'requiem_ring_hortator_en'),
    'expensive_ring_01_hrdt': ('summon ancestral ghost_en', 'requiem_ring_nervion_en'),
    'witch charm': ('far silence_en', 'requiem_ring_witch_en'),
    'ring of azura': ("azura's ring", 'requiem_ring_azura_en'),
    'ring_khajiit_unique': ('aura of khajiit', 'requiem_ring_khajiit_en'),
    'ring_marara_unique': ("marara's boon", 'requiem_ring_marara_en'),
    'ring_fathasa_unique': ('fire_fathasa_unique_en', 'requiem_ring_fathasa_en'),
    'blood ring': ('ward of gilvoth', 'requiem_ring_blood_en'),
    'heart ring': ('ward of dagoth', 'requiem_ring_heart_en'),
    'soul ring': ('ward of araynys', 'requiem_ring_soul_en'),
    "sheogorath's signet ring": ("sheogorath's seal", 'requiem_ring_sheogorath_en'),
    'nuccius_ring': ('nuccius_curse_en', 'requiem_ring_nuccius_en'),
    'murdrum ring': ("sanil's murdrum_en", 'requiem_ring_murdrum_en'),
    'foe-grinder': ('foe-grinder_en', 'requiem_ring_foe_grinder_en'),
    'foe-quern': ('foe-quern_en', 'requiem_ring_foe_quern_en'),
    'ring_surrounding_unique': ('chameleon dance', 'requiem_ring_surrounding_en'),
    'ring_equity_uniq': ('equity_ring_en_unique', 'requiem_ring_equity_en'),
    'ring_vampiric_unique': ("vampire's touch", 'requiem_ring_vampiric_en'),
    'ring_blackjinx_uniq': ('black_jinx_en_unique','requiem_ring_blackjinx_en'),
    'ring_dahrkmezalf_uniq': ('dahrk_mezalf_en_unique','requiem_ring_dahrk_mezalf_en'),
    'ring_shashev_unique': ("devil's bite_en",'requiem_ring_shashev_en'),
    "warden's ring": ("almalexia's grace_en",'requiem_ring_warden_en'),
    "ring of medusa's gaze": ("medusa's gaze_en",'requiem_ring_medusa_en'),
    'ring of aversion': ("brevusa's averted eyes_en",'requiem_ring_aversion_en'),
    'heartbite ring': ('heartbite_en','requiem_ring_heartbite_en'),
    'sacrifice ring': ('blood sacrifice_en','requiem_ring_sacrifice_en'),
    "st. felm's fire": ("god's fire_en",'requiem_ring_felm_en'),
    'ring of fleabite': ('fleabite_en', 'requiem_ring_fleabite_en'),
    'ring of hornhand': ('hornhand_en', 'requiem_ring_hornhand_en'),
    'ring of ironhand': ('ironhand_en', 'requiem_ring_ironhand_en'),
    'ring of knuckle luck': ('knuckle luck_en', 'requiem_ring_knuckle_luck_en'),
    'ring of exhaustion': ('exhaustion_en', 'requiem_ring_exhaustion_en'),
    'ring of nullification': ('ri_drainmagicka_en', 'requiem_ring_nullification_en'),
    'spiritstrike ring': ('flay spirit [ranged]_en', 'requiem_ring_spiritstrike_en'),
    "ring of vampire's kiss": ("vampire's kiss_en", 'requiem_ring_vampire_kiss_en'),
    'ring of the black hand': ('black hand_en', 'requiem_ring_black_hand_en'),
    'ring of the five fingers of pai': ('five fingers of pain_en', 'requiem_ring_five_fingers_en'),
    'firestone': ('burning touch_enu', 'requiem_ring_firestone_en'),
    'ring of fireball': ('fireball_en', 'requiem_ring_fireball_en'),
    'ring of fireballs': ('fireball_en', 'requiem_ring_fireballs_en'),
    'ring of fire storm': ('fire storm_en', 'requiem_ring_fire_storm_en'),
    'ring of ice bolts': ('ice bolt_en', 'requiem_ring_ice_bolts_en'),
    'ring of ice storm': ('ice storm_en', 'requiem_ring_ice_storm_en'),
    'ring of lightning bolt': ('lightning bolt_en', 'requiem_ring_lightning_bolt_en'),
    'ring of lightning storm': ('lightning storm_en', 'requiem_ring_lightning_storm_en'),
    'ring of shockballs': ('shockball_en', 'requiem_ring_shockballs_en'),
    'ring of wildfire': ('wild fire_en', 'requiem_ring_wildfire_en'),
    'flamebolt ring': ('flamebolt_enu', 'requiem_ring_flamebolt_en'),
    'dire flamebolt ring': ('dire flamebolt_en', 'requiem_ring_dire_flamebolt_en'),
    'cruel flamebolt ring': ('cruel flamebolt_enu', 'requiem_ring_cruel_flamebolt_en'),
    'shardbolt ring': ('shardbolt_en', 'requiem_ring_shardbolt_en'),
    'dire shardbolt ring': ('dire shardbolt_en', 'requiem_ring_dire_shardbolt_en'),
    'cruel shardbolt ring': ('cruel shardbolt_enu', 'requiem_ring_cruel_shardbolt_en'),
    'sparkbolt ring': ('sparkbolt_en', 'requiem_ring_sparkbolt_en'),
    'dire sparkbolt ring': ('dire sparkbolt_en', 'requiem_ring_dire_sparkbolt_en'),
    'cruel sparkbolt ring': ('cruel sparkbolt_enu', 'requiem_ring_cruel_sparkbolt_en'),
    'ring of shocking touch': ('shocking touch_enu', 'requiem_ring_shocking_touch_en'),
    'blind ring': ('blind_enu', 'requiem_ring_blind_en'),
    'caliginy ring': ("alad's caliginy_en", 'requiem_ring_caliginy_en'),
    'crying ring': ('crying eye_enu', 'requiem_ring_crying_en'),
    'ring of tears': ('crying eye_enu', 'requiem_ring_tears_en'),
    'wild sty ring': ("erelvam's wild sty_en", 'requiem_ring_wild_sty_en'),
    'distraction ring': ('distraction_en', 'requiem_ring_distraction_en'),
    'shame ring': ('weariness_en', 'requiem_ring_shame_en'),
    'ring of wounds': ('weeping wound_en', 'requiem_ring_wounds_en'),
    'ring of sphere of negation': ('sphere of negation_en', 'requiem_ring_sphere_negation_en'),
    "ring of wizard's fire": ("wizard's fire_en", 'requiem_ring_wizards_fire_en'),
    'viperbolt ring': ('viperbolt_en', 'requiem_ring_viperbolt_en'),
    'dire viperbolt ring': ('dire viperbolt_en', 'requiem_ring_dire_viperbolt_en'),
    'cruel viperbolt ring': ('cruel viperbolt_enu', 'requiem_ring_cruel_viperbolt_en'),
    'ring of poisonblooms': ('poisonbloom_en', 'requiem_ring_poisonblooms_en'),
    'ring of toxic cloud': ('toxic cloud_en', 'requiem_ring_toxic_cloud_en'),
    'ring of firefist': ('firefist_en', 'requiem_ring_firefist_en'),
    'ring of icegrip': ('icegrip_en', 'requiem_ring_icegrip_en'),
    'ring of stormhand': ('stormhand_en', 'requiem_ring_stormhand_en'),
    "fenrick's doorjam ring": ("fenrick's doorjam_en", 'requiem_ring_fenrick_en'),
}
NAMES = {
    "helseth's ring": 'Royal Signet Ring',
    "variner's ring": "Variner's Ring",
    'bm_ring_aesliip': "Aesliip's Ring",
    'bm_ring_marksman': 'Ring of the Raven Eye',
    'life ring': 'Life Ring', 'cl_ringofregeneration': 'Ring of Regeneration',
    'feather ring': 'Feather Ring', 'first barrier ring': 'First Barrier Ring',
    'second barrier ring': 'Second Barrier Ring', 'third barrier ring': 'Third Barrier Ring',
    'mage_ring': "Mage's Ring", 'fighter_ring': "Fighter's Ring",
    'thief_ring': "Thief's Ring", "ancestor's ring": "Ancestor's Ring",
    'ring of shadow form': 'Ring of Shadow Form', 'chameleon ring': 'Chameleon Ring',
    'eye-maze ring': 'Eye-Maze Ring', 'shadowweave ring': 'Shadowweave Ring',
    'shadowmask ring': 'Shadowmask Ring',
    'ring of transcendent wisdom': 'Ring of Transcendent Wisdom',
    'ring of transfiguring wisdom': 'Ring of Transfiguring Wisdom',
    'juicedaw ring': 'Juicedaw Ring', 'lifestone': 'Lifestone', 'heartstone': 'Heartstone',
    'ring of night-eye': 'Ring of Night-Eye', 'light ring': 'Light Ring',
    'hoptoad ring': 'Hoptoad Ring', 'caius_ring': "Caius' Ring",
    'akatosh ring': "Akatosh's Ring", 'septim ring': 'Septim Ring',
    'ring_denstagmer_unique': "Denstagmer's Ring", 'ring_phynaster_unique': 'Ring of Phynaster',
    'ring_mentor_unique': "Mentor's Ring", 'ring_wind_unique': 'Ring of the Wind',
    'ring_warlock_unique': "Warlock's Ring",
    'ring_keley': 'Engraved Ring of Healing', "mother's ring": "Mother's Ring",
    'hortatorring': 'Ring of the Hortator', 'expensive_ring_01_hrdt': "Nervion's Ancestor Ring",
    'witch charm': 'Witch Charm', 'ring of azura': 'Ring of Azura',
    'ring_khajiit_unique': 'Ring of Khajiit', 'ring_marara_unique': "Marara's Ring",
    'ring_fathasa_unique': "Fathasa's Ring",
    'blood ring': 'Blood Ring',
    'heart ring': 'Heart Ring',
    'soul ring': 'Soul Ring',
    "sheogorath's signet ring": "Sheogorath's Signet Ring",
    'nuccius_ring': "Nuccius's Cursed Ring",
    'murdrum ring': 'Murdrum Ring',
    'foe-grinder': 'Foe-Grinder',
    'foe-quern': 'Foe-Quern',
    'ring_surrounding_unique': 'Ring of Surroundings',
    'ring_equity_uniq': 'Ring of Equity',
    'ring_vampiric_unique': 'Vampiric Ring',
    'ring_blackjinx_uniq': 'Black Jinx',
    'ring_dahrkmezalf_uniq': 'Ring of Dahrk Mezalf',
    'ring_shashev_unique': "Shashev's Ring",
    "warden's ring": "Warden's Ring",
    "ring of medusa's gaze": "Ring of Medusa's Gaze",
    'ring of aversion': 'Ring of Aversion',
    'heartbite ring': 'Heartbite Ring',
    'sacrifice ring': 'Sacrifice Ring',
    "st. felm's fire": "St. Felm's Fire",
    'ring of fleabite': 'Ring of Fleabite',
    'ring of hornhand': 'Ring of Hornhand',
    'ring of ironhand': 'Ring of Ironhand',
    'ring of knuckle luck': 'Ring of Knuckle Luck',
    'ring of exhaustion': 'Ring of Exhaustion',
    'ring of nullification': 'Ring of Nullification',
    'spiritstrike ring': 'Spiritstrike Ring',
    "ring of vampire's kiss": "Ring of Vampire's Kiss",
    'ring of the black hand': 'Ring of the Black Hand',
    'ring of the five fingers of pai': 'Ring of the Five Fingers of Pai',
    'firestone': 'Firestone',
    'ring of fireball': 'Ring of Fireball',
    'ring of fireballs': 'Ring of Fireballs',
    'ring of fire storm': 'Ring of Fire Storm',
    'ring of ice bolts': 'Ring of Ice Bolts',
    'ring of ice storm': 'Ring of Ice Storm',
    'ring of lightning bolt': 'Ring of Lightning Bolt',
    'ring of lightning storm': 'Ring of Lightning Storm',
    'ring of shockballs': 'Ring of Shockballs',
    'ring of wildfire': 'Ring of Wildfire',
    'flamebolt ring': 'Flamebolt Ring',
    'dire flamebolt ring': 'Dire Flamebolt Ring',
    'cruel flamebolt ring': 'Cruel Flamebolt Ring',
    'shardbolt ring': 'Shardbolt Ring',
    'dire shardbolt ring': 'Dire Shardbolt Ring',
    'cruel shardbolt ring': 'Cruel Shardbolt Ring',
    'sparkbolt ring': 'Sparkbolt Ring',
    'dire sparkbolt ring': 'Dire Sparkbolt Ring',
    'cruel sparkbolt ring': 'Cruel Sparkbolt Ring',
    'ring of shocking touch': 'Ring of Shocking Touch',
    'blind ring': 'Blind Ring',
    'caliginy ring': 'Caliginy Ring',
    'crying ring': 'Crying Ring',
    'ring of tears': 'Ring of Tears',
    'wild sty ring': 'Wild Sty Ring',
    'distraction ring': 'Distraction Ring',
    'shame ring': 'Shame Ring',
    'ring of wounds': 'Ring of Wounds',
    'ring of sphere of negation': 'Ring of Sphere of Negation',
    "ring of wizard's fire": "Ring of Wizard's Fire",
    'viperbolt ring': 'Viperbolt Ring',
    'dire viperbolt ring': 'Dire Viperbolt Ring',
    'cruel viperbolt ring': 'Cruel Viperbolt Ring',
    'ring of poisonblooms': 'Ring of Poisonblooms',
    'ring of toxic cloud': 'Ring of Toxic Cloud',
    'ring of firefist': 'Ring of Firefist',
    'ring of icegrip': 'Ring of Icegrip',
    'ring of stormhand': 'Ring of Stormhand',
    "fenrick's doorjam ring": "Fenrick's Doorjam Ring",
}
SOURCE_PAYLOADS = {
    "veloth's benison_en": ((2,3,15,1), [(75,-1,-1,0,0,1,10,10)]),
    'cl_ringofregeneration_en': ((2,30,150,65535), [(75,-1,-1,0,0,120,1,1)]),
    'feather_en': ((2,10,50,1), [(8,-1,-1,0,0,10,20,20)]),
    'first barrier_en': ((2,5,25,1), [(3,-1,-1,0,0,10,5,5)]),
    'second barrier_en': ((2,30,150,1), [(3,-1,-1,0,0,30,10,10)]),
    'third barrier_en': ((2,15,75,1), [(3,-1,-1,0,0,10,15,15)]),
    'mage_en': ((2,15,75,1), [(79,-1,a,0,0,30,5,5) for a in (1,2)]),
    'fighter_en': ((2,15,75,1), [(79,-1,a,0,0,30,5,5) for a in (5,0)]),
    'thief_en': ((2,23,115,1), [(79,-1,a,0,0,30,5,5) for a in (3,4,6)]),
    'summon ancestral ghost_en': ((2,21,105,1), [(106,-1,-1,0,0,60,1,1)]),
    'shadow form_en': ((2,3,15,1), [(40,-1,-1,0,0,5,6,15)]),
    'chameleon_en': ((2,5,25,1), [(40,-1,-1,0,0,10,10,10)]),
    "golanar's eye-maze_en": ((2,13,65,1), [(40,-1,-1,0,0,10,10,40)]),
    'shadowweave_en': ((2,20,100,1), [(40,-1,-1,0,0,10,20,20),(42,-1,-1,0,0,10,20,20)]),
    'shadowmask_en': ((2,28,140,1), [(40,-1,-1,0,0,10,40,70)]),
    'dynamic transcendant wisdom_en': ((2,15,75,1), [(83,13,-1,0,0,30,10,10)]),
    'dynamic transfiguring wisdom_e': ((2,11,55,1), [(83,9,-1,0,0,30,7,7)]),
    "ulms juicedaw's feather_en": ((2,25,125,1), [(8,-1,-1,0,0,10,50,50)]),
    'vitality_en': ((2,19,95,1), [(80,-1,-1,0,0,30,5,20)]),
    'fortitude_en': ((2,19,95,1), [(79,-1,5,0,0,30,5,20)]),
    'night-eye_en': ((2,6,30,1), [(43,-1,-1,0,0,30,20,20)]),
    'light_en': ((2,5,25,1), [(41,-1,-1,2,0,15,20,20)]),
    "tinur's hoptoad_en": ((2,30,150,1), [(9,-1,-1,0,0,10,20,20)]),
    "caius' sloppy luck": ((2,60,300,1), [(79,-1,7,0,0,30,20,20),(83,18,-1,0,0,30,20,20)]),
    "akatosh's blessing_en": ((2,120,600,1), [(83,s,-1,0,0,60,10,10) for s in (13,14,15,9)]),
    "septim's blessing_en": ((2,120,600,1), [(117,-1,-1,0,0,60,10,10),*[(83,s,-1,0,0,60,10,10) for s in (17,4,25)]]),
    "denstagmer's ward": ((3,0,0,0), [(e,-1,-1,0,0,1,30,30) for e in (90,91,92)]),
    "phynaster's barrier": ((3,0,0,0), [(e,-1,-1,0,0,1,20,20) for e in (97,93,92)]),
    "the master's circle": ((3,0,0,65534), [(79,-1,a,0,0,1,10,10) for a in (1,2)]),
    'wind whisper': ((3,0,0,65534), [(79,-1,3,0,0,1,30,30)]),
    "warlock's sphere": ((2,248,1240,1), [(68,-1,-1,0,0,30,10,20),(79,-1,4,0,0,30,10,20)]),
    'heal_minor': ((2,5,20,0), [(75,-1,-1,0,0,1,1,5)]),
    "mother's kiss_en": ((2,4,20,1), [(75,-1,-1,0,0,1,10,20)]),
    'hortatorring_uniq': ((2,17,85,1), [(80,-1,-1,0,0,30,8,15)]),
    'far silence_en': ((2,30,150,1), [(46,-1,-1,2,0,10,1,1)]),
    "azura's ring": ((3,0,0,65534), [(43,-1,-1,0,0,1,20,20),(77,-1,-1,0,0,1,3,3)]),
    'aura of khajiit': ((2,53,265,1), [(39,-1,-1,0,0,30,1,1),(79,-1,4,0,0,30,10,20)]),
    "marara's boon": ((3,0,0,65534), [(68,-1,-1,0,0,1,20,20),(83,20,-1,0,0,1,10,10),(98,-1,-1,0,0,1,40,40)]),
    'fire_fathasa_unique_en': ((3,0,0,65534), [(4,-1,-1,0,0,1,15,15)]),
    'ward of gilvoth': ((2, 184, 920, 1), [(80, -1, -1, 0, 0, 30, 10, 20), (4, -1, -1, 0, 0, 30, 10, 20), (90, -1, -1, 0, 0, 30, 10, 20), (93, -1, -1, 0, 0, 30, 10, 20), (57, -1, -1, 0, 0, 1, 10, 20)]),
    'ward of dagoth': ((2, 568, 2840, 1), [(57, -1, -1, 0, 0, 1, 20, 50), (5, -1, -1, 0, 0, 30, 10, 20), (91, -1, -1, 0, 0, 30, 30, 50), (90, -1, -1, 0, 0, 30, 30, 50), (93, -1, -1, 0, 0, 30, 30, 50), (92, -1, -1, 0, 0, 30, 30, 50), (99, -1, -1, 0, 0, 30, 30, 50)]),
    'ward of araynys': ((2, 98, 490, 1), [(57, -1, -1, 0, 0, 1, 10, 20), (81, -1, -1, 0, 0, 30, 10, 20), (80, -1, -1, 0, 0, 30, 10, 20), (92, -1, -1, 0, 0, 30, 10, 20), (99, -1, -1, 0, 0, 30, 10, 20)]),
    "sheogorath's seal": ((3, 0, 0, 65534), [(17, -1, 2, 0, 0, 0, 10, 10), (79, -1, 6, 0, 0, 0, 10, 10)]),
    'nuccius_curse_en': ((2, 19, 95, 1), [(23, -1, -1, 0, 0, 1, 10, 10), (83, 8, -1, 0, 0, 60, 5, 5)]),
    "sanil's murdrum_en": ((2, 45, 225, 1), [(83, 19, -1, 0, 0, 30, 10, 10), (39, -1, -1, 0, 0, 30, 1, 1)]),
    'foe-grinder_en': ((2, 120, 600, 1), [(83, 4, -1, 0, 0, 120, 20, 20)]),
    'foe-quern_en': ((2, 30, 150, 1), [(83, 4, -1, 0, 0, 120, 5, 5)]),
    'chameleon dance': ((2, 38, 190, 1), [(40, -1, -1, 0, 0, 30, 20, 30)]),
    'equity_ring_en_unique': ((2, 1530, 3060, 0), [(67, -1, -1, 0, 0, 30, 100, 100), (68, -1, -1, 0, 0, 30, 70, 70)]),
    "vampire's touch": ((2,150,300,0), [(88,-1,-1,1,0,10,20,30),(86,-1,-1,1,0,10,20,30)]),
    'blood sacrifice_en': ((2, 10, 50, 1), [(23, -1, -1, 1, 0, 1, 10, 40)]),
    'heartbite_en': ((2, 12, 60, 1), [(23, -1, -1, 1, 0, 1, 10, 50)]),
    "brevusa's averted eyes_en": ((2, 10, 50, 1), [(39, -1, -1, 0, 0, 10, 1, 1)]),
    "god's fire_en": ((2, 13, 65, 1), [(14, -1, -1, 2, 0, 1, 11, 60)]),
    "medusa's gaze_en": ((2, 15, 75, 1), [(45, -1, -1, 2, 0, 5, 1, 1)]),
    "almalexia's grace_en": ((2, 28, 140, 1), [(57, -1, -1, 2, 0, 1, 50, 100)]),
    'black_jinx_en_unique': ((2, 735, 3675, 1), [(85, -1, 7, 1, 1, 120, 10, 50), (7, -1, -1, 1, 1, 120, 25, 100)]),
    'dahrk_mezalf_en_unique': ((2, 347, 1735, 1), [(54, -1, -1, 2, 1, 60, 1, 50), (53, -1, -1, 2, 1, 60, 1, 50), (38, -1, -1, 2, 1, 10, 1, 25), (37, -1, -1, 2, 1, 10, 1, 25)]),
    "devil's bite_en": ((2, 121, 605, 1), [(45, -1, -1, 2, 0, 15, 1, 1), (27, -1, -1, 2, 0, 15, 5, 10)]),
    'fleabite_en': ((2,3,15,1), [(25,-1,-1,1,0,1,9,18)]),
    'hornhand_en': ((2,5,25,1), [(25,-1,-1,1,0,1,15,36)]),
    'ironhand_en': ((2,6,30,1), [(25,-1,-1,1,0,1,21,42)]),
    'knuckle luck_en': ((2,12,60,1), [(25,-1,-1,1,0,1,3,120)]),
    'exhaustion_en': ((2,56,280,1), [(20,-1,-1,2,0,30,5,20)]),
    'ri_drainmagicka_en': ((2,2,10,1), [(19,-1,-1,2,0,1,3,7)]),
    'flay spirit [ranged]_en': ((2,68,340,1), [(19,-1,-1,2,0,30,5,10)]),
    "vampire's kiss_en": ((2,2,10,1), [(86,-1,-1,0,0,1,1,10)]),
    'black hand_en': ((2,7,35,1), [(23,-1,-1,1,0,1,5,12),(27,-1,-1,1,0,1,5,12)]),
    'five fingers of pain_en': ((2,5,25,1), [(23,-1,-1,1,0,1,3,5),(14,-1,-1,1,0,1,3,5),(16,-1,-1,1,0,1,3,5),(15,-1,-1,1,0,1,3,5)]),
    'burning touch_enu': ((2,3,15,1), [(14,-1,-1,1,0,1,1,25)]),
    'fireball_en': ((2,9,45,1), [(14,-1,-1,2,20,1,1,25)]),
    'fire storm_en': ((2,66,330,1), [(14,-1,-1,1,20,10,1,50)]),
    'ice bolt_en': ((2,5,25,1), [(16,-1,-1,2,0,1,1,25)]),
    'ice storm_en': ((2,6,30,1), [(16,-1,-1,1,20,1,1,25)]),
    'lightning bolt_en': ((2,7,35,1), [(15,-1,-1,2,0,1,1,25)]),
    'lightning storm_en': ((2,77,385,1), [(15,-1,-1,1,20,10,2,40)]),
    'shockball_en': ((2,9,45,1), [(15,-1,-1,2,20,1,1,15)]),
    'wild fire_en': ((2,20,100,1), [(14,-1,-1,2,0,5,6,15)]),
    'flamebolt_enu': ((2,1,5,1), [(14,-1,-1,2,0,1,1,4)]),
    'dire flamebolt_en': ((2,3,15,1), [(14,-1,-1,2,0,1,5,11)]),
    'cruel flamebolt_enu': ((2,5,25,1), [(14,-1,-1,2,0,1,8,16)]),
    'shardbolt_en': ((2,1,5,1), [(16,-1,-1,2,0,1,1,4)]),
    'dire shardbolt_en': ((2,3,15,1), [(16,-1,-1,2,0,1,5,11)]),
    'cruel shardbolt_enu': ((2,2,10,1), [(16,-1,-1,2,0,1,3,7)]),
    'sparkbolt_en': ((2,1,5,1), [(15,-1,-1,2,0,1,1,4)]),
    'dire sparkbolt_en': ((2,4,20,1), [(15,-1,-1,2,0,1,5,11)]),
    'cruel sparkbolt_enu': ((2,3,15,1), [(15,-1,-1,2,0,1,3,7)]),
    'shocking touch_enu': ((2,5,25,1), [(15,-1,-1,1,0,1,1,25)]),
    'blind_enu': ((2,1,5,1), [(47,-1,-1,1,0,5,1,10)]),
    "alad's caliginy_en": ((2,10,50,1), [(47,-1,-1,1,0,10,10,30)]),
    'crying eye_enu': ((2,2,10,1), [(47,-1,-1,2,0,5,1,10)]),
    "erelvam's wild sty_en": ((2,10,50,1), [(47,-1,-1,1,0,10,1,40)]),
    'distraction_en': ((2,4,20,1), [(17,-1,1,2,0,10,1,10)]),
    'weariness_en': ((2,1,5,1), [(20,-1,-1,2,0,1,1,10)]),
    'weeping wound_en': ((2,5,25,1), [(18,-1,-1,2,0,3,1,10)]),
    'sphere of negation_en': ((2,9,45,1), [(18,-1,-1,2,20,1,15,26)]),
    "wizard's fire_en": ((2,8,40,1), [(18,-1,-1,2,0,1,16,35)]),
    'viperbolt_en': ((2,2,10,1), [(27,-1,-1,2,0,1,1,4)]),
    'dire viperbolt_en': ((2,5,25,1), [(27,-1,-1,2,0,1,5,11)]),
    'cruel viperbolt_enu': ((2,3,15,1), [(27,-1,-1,2,0,1,3,7)]),
    'poisonbloom_en': ((2,6,30,1), [(27,-1,-1,2,10,1,3,6)]),
    'toxic cloud_en': ((2,144,720,1), [(27,-1,-1,1,20,10,2,60)]),
    'firefist_en': ((2,6,30,1), [(23,-1,-1,1,0,1,5,12),(14,-1,-1,1,0,1,5,12)]),
    'icegrip_en': ((2,6,30,1), [(23,-1,-1,1,0,1,5,12),(16,-1,-1,1,0,1,5,12)]),
    'stormhand_en': ((2,6,30,1), [(23,-1,-1,1,0,1,5,12),(15,-1,-1,1,0,1,5,12)]),
    "fenrick's doorjam_en": ((2,1,5,1), [(12,-1,-1,1,0,1,10,10)]),
}
DLC_FILES = {"helseth's ring": 'Tribunal.esm', "variner's ring": 'Tribunal.esm',
             'bm_ring_aesliip': 'Bloodmoon.esm', 'bm_ring_marksman': 'Bloodmoon.esm'}
SOURCE_SCRIPTS = {'ring_keley': b'chargen_ring_keley', 'ring of azura': b'ringazurascript'}


def denied(fn):
    try:
        fn()
    except ValueError:
        return
    raise AssertionError('invalid ring assignment/source accepted')


def actual_addons(selected, assignments):
    if not SOURCE.is_file():
        return False
    masters = [SOURCE.with_name(n) for n in ('Morrowind.esm','Tribunal.esm','Bloodmoon.esm')]
    before = {p: hashlib.sha256(p.read_bytes()).digest() for p in masters}
    source = read_apparel_source(SOURCE, selected)
    prices = read_apparel_values()
    names = read_apparel_names()
    for rid, row in source.items():
        assert row.flags == (0x2000 if rid == "helseth's ring" else
                             0x400 if rid in ('cl_ringofregeneration','ring of azura','bm_ring_aesliip') else 0)
        assert dict(row.fields).get('SCRI',b'').rstrip(b'\0').lower() == SOURCE_SCRIPTS.get(rid,b'')
    # The same-name Fireball items are distinct, used sources with one shared ENCH.
    for rid, value, capacity in (('ring of fireball',59,150),('ring of fireballs',171,600)):
        fields = dict(source[rid].fields)
        assert fields['FNAM'].rstrip(b'\0').decode('cp1251') == 'Кольцо огненных шаров'
        assert struct.unpack_from('<HH',fields['CTDT'],8) == (value,capacity)
        assert fields['ENAM'].rstrip(b'\0').lower() == b'fireball_en'
    for rid, capacity in (('crying ring',150),('ring of tears',10)):
        fields = dict(source[rid].fields)
        assert struct.unpack_from('<HH',fields['CTDT'],8) == (8,capacity)
        assert fields['ENAM'].rstrip(b'\0').lower() == b'crying eye_enu'
    payloads, quests = set(), {'ancestor':0, 'barrier':0, 'sadrith':0,
                              'shadow_form':0, 'chameleon':0, 'eye_maze':0, 'juicedaw':0,
                              'caius':0, 'light':0, 'akatosh':0, 'septim':0}
    unused_akatosh, warlock_holder, warlock_quest, vampiric_holder = False, False, False, False
    fourth_refs, fifth_refs, sixth_refs, seventh_refs = set(), set(), set(), set()
    seventh_ids = {'ring of fleabite','ring of hornhand','ring of ironhand','ring of knuckle luck',
        'ring of exhaustion','ring of nullification','spiritstrike ring',"ring of vampire's kiss",
        'ring of the black hand','ring of the five fingers of pai'}
    seventh_lists = set()
    eighth_ids = {'firestone','ring of fireball','ring of fireballs','ring of fire storm',
        'ring of ice bolts','ring of ice storm','ring of lightning bolt','ring of lightning storm',
        'ring of shockballs','ring of wildfire'}
    eighth_lists, eighth_refs = set(), set()
    ninth_ids = {'flamebolt ring','dire flamebolt ring','cruel flamebolt ring',
        'shardbolt ring','dire shardbolt ring','cruel shardbolt ring',
        'sparkbolt ring','dire sparkbolt ring','cruel sparkbolt ring','ring of shocking touch'}
    ninth_lists, ninth_refs, ninth_results = set(), set(), {}
    tenth_ids = {'blind ring','caliginy ring','crying ring','ring of tears','wild sty ring',
        'distraction ring','shame ring','ring of wounds','ring of sphere of negation',"ring of wizard's fire"}
    tenth_lists, tenth_refs, tenth_shared = set(), set(), set()
    eleventh_ids = {'viperbolt ring','dire viperbolt ring','cruel viperbolt ring',
        'ring of poisonblooms','ring of toxic cloud','ring of firefist','ring of icegrip','ring of stormhand'}
    eleventh_lists, eleventh_refs = set(), set()
    for row in records(SOURCE):
        fields = dict(row.fields)
        if row.kind == b'WEAP' and row.rid == 'steel poisonsword':
            assert fields['ENAM'].rstrip(b'\0').lower() == b'poisonbloom_en'
            eleventh_refs.add('shared_poisonbloom_weapon')
        if row.kind in (b'CLOT',b'ARMO',b'WEAP'):
            for native_kind,rid,enchantment in ((b'ARMO','the_chiding_cuirass',b'weariness_en'),
                    (b'WEAP','daunting mace',b'weariness_en'),(b'CLOT','weeping robe',b'weeping wound_en')):
                if row.kind == native_kind and row.rid == rid:
                    assert fields['ENAM'].rstrip(b'\0').lower() == enchantment
                    tenth_shared.add(rid)
        if row.kind == b'CLOT' and row.rid == 'ring of fleabite':
            # The official master keeps its historical mistranslation; only our
            # approved display override corrects the Ring8 item name.
            assert fields['FNAM'].rstrip(b'\0').decode('cp1251') == 'Амулет блошиного укуса'
        if row.kind == b'LEVI' and row.rid == 'l_m_rings':
            seventh_lists = {v.rstrip(b'\0').decode('ascii').lower() for t,v in row.fields if t == 'INAM'} & seventh_ids
            eighth_lists = {v.rstrip(b'\0').decode('ascii').lower() for t,v in row.fields if t == 'INAM'} & eighth_ids
            ninth_lists = {v.rstrip(b'\0').decode('ascii').lower() for t,v in row.fields if t == 'INAM'} & ninth_ids
            tenth_lists = {v.rstrip(b'\0').decode('ascii').lower() for t,v in row.fields if t == 'INAM'} & tenth_ids
            eleventh_lists = {v.rstrip(b'\0').decode('ascii').lower() for t,v in row.fields if t == 'INAM'} & eleventh_ids
        if row.kind == b'NPC_':
            holder = fields['NAME'].rstrip(b'\0').lower()
            for actor,item,label in ((b'ghoragdush gro-kashug',b'viperbolt ring','viperbolt_holder'),
                    (b'synette jeline',b'cruel viperbolt ring','cruel_viperbolt_holder'),
                    (b'senise thindo',b'ring of poisonblooms','poisonblooms_holder'),
                    (b'mallam ryon',b'ring of toxic cloud','toxic_cloud_holder'),
                    (b'therana',b'ring of firefist','firefist_holder'),
                    (b'odral helvi',b'ring of stormhand','stormhand_holder')):
                if holder == actor:
                    assert any(t == 'NPCO' and v[4:].rstrip(b'\0').lower() == item for t,v in row.fields)
                    eleventh_refs.add(label)
            for actor,item,label in ((b'aren maren',b'blind ring','blind_holder'),
                    (b'milar maryon',b'caliginy ring','caliginy_holder'),
                    (b'dralas gilu',b'crying ring','crying_holder'),
                    (b'balen sedrethi',b'wild sty ring','wild_sty_holder'),
                    (b'saras orelu',b'ring of sphere of negation','sphere_holder'),
                    (b'arara uvulas',b"ring of wizard's fire",'wizards_fire_holder')):
                if holder == actor:
                    assert any(t == 'NPCO' and v[4:].rstrip(b'\0').lower() == item for t,v in row.fields)
                    tenth_refs.add(label)
            for actor,item,label in ((b'unila berendas',b'ring of fireball','fireball_holder'),
                    (b'reynel uvirith',b'ring of fireballs','fireballs_holder')):
                if holder == actor:
                    assert any(t == 'NPCO' and v[4:].rstrip(b'\0').lower() == item for t,v in row.fields)
                    eighth_refs.add(label)
        if row.kind == b'NPC_' and fields['NAME'].rstrip(b'\0').lower() == b'ingokning':
            assert any(t == 'NPCO' and v[4:].rstrip(b'\0').lower() == b'ring of knuckle luck' for t,v in row.fields)
            seventh_refs.add('knuckle_holder')
        if row.kind == b'CONT' and fields['NAME'].rstrip(b'\0').lower() == b'chest_small_01_maren':
            assert all(any(t == 'NPCO' and v[4:].rstrip(b'\0').lower() == item for t,v in row.fields)
                       for item in (b'ring of hornhand',b'ring of exhaustion'))
            seventh_refs.add('hornhand_exhaustion_chest')
        if row.kind == b'CELL' and any(t == 'NAME' and v.rstrip(b'\0').lower() == b'ring of ironhand' for t,v in row.fields):
            seventh_refs.add('ironhand_world')
        if row.kind == b'CELL' and any(t == 'NAME' and v.rstrip(b'\0').lower() == b'ring of exhaustion' for t,v in row.fields):
            seventh_refs.add('exhaustion_world')
        if row.kind in (b'NPC_',b'CREA'):
            holder=fields['NAME'].rstrip(b'\0').lower()
            for native_holder,item,label in (
                    (b'alven salas',b'ring_blackjinx_uniq','black_holder'),
                    (b'dahrk mezalf',b'ring_dahrkmezalf_uniq','dahrk_holder'),
                    (b'shashev',b'ring_shashev_unique','shashev_holder'),
                    (b'galdal omayn',b"warden's ring",'warden_holder'),
                    (b'vorar helas',b"ring of medusa's gaze",'medusa_holder')):
                if holder==native_holder:
                    assert any(t=='NPCO' and v[4:].rstrip(b'\0').lower()==item for t,v in row.fields)
                    sixth_refs.add(label)
        if row.kind==b'LEVI':
            for item,label in ((b"warden's ring",'warden_list'),(b"ring of medusa's gaze",'medusa_list'),
                    (b'ring of aversion','aversion_list'),(b'heartbite ring','heartbite_list'),
                    (b'sacrifice ring','sacrifice_list'),(b"st. felm's fire",'felm_list')):
                if any(t=='INAM' and v.rstrip(b'\0').lower()==item for t,v in row.fields):sixth_refs.add(label)
        if row.kind==b'CELL' and any(t=='NAME' and v.rstrip(b'\0').lower()==b'ring of aversion' for t,v in row.fields):
            sixth_refs.add('aversion_world')
        if row.kind == b'CREA':
            if fields['NAME'].rstrip(b'\0').lower()==b'skeleton_aldredaynia':
                assert any(t=='NPCO' and v[4:].rstrip(b'\0').lower()==b'ring_vampiric_unique'
                           and struct.unpack_from('<i',v)[0]==1 for t,v in row.fields)
                vampiric_holder=True
            for holder,item,label in ((b'dagoth gilvoth',b'blood ring','blood'),
                    (b'dagoth araynys',b'soul ring','soul'),
                    (b'golden saint_staada',b"sheogorath's signet ring",'signet')):
                if fields['NAME'].rstrip(b'\0').lower() == holder:
                    assert any(t=='NPCO' and v[4:].rstrip(b'\0').lower()==item
                               and struct.unpack_from('<i',v)[0]==1 for t,v in row.fields)
                    fifth_refs.add(label)
        if row.kind == b'CELL' and any(t=='NAME' and v.rstrip(b'\0').lower()==b'heart ring' for t,v in row.fields):
            fifth_refs.add('heart_world')
        if row.kind == b'CONT' and fields['NAME'].rstrip(b'\0').lower()==b'chest_small_llethri':
            assert any(t=='NPCO' and v[4:].rstrip(b'\0').lower()==b'ring_surrounding_unique' for t,v in row.fields)
            fifth_refs.add('surrounding_chest')
        if row.kind == b'SCPT':
            script_id = fields['SCHD'].split(b'\0')[0].lower()
            text = fields.get('SCTX',b'').lower()
            if script_id == b'daedraazura':
                assert b'player->getitemcount "sheogorath\'s signet ring" > 0' in text
                assert b'journal "da_azura" 30' in text
                fifth_refs.add('signet_quest')
            if script_id == b'chargen_ring_keley':
                assert b'enablemagicmenu' in text and b'short onpcadd' in text
                assert b'set state to 30' in text and b'cast ' not in text
                fourth_refs.add('keley_tutorial')
            elif script_id == b'ringazurascript':
                assert b'cast "hand of azura" player' in text
                assert b'rotate z 30' in text and b'cellchanged' in text
                assert b'set doonce to 1' in text and b'activate' in text
                fourth_refs.add('azura_source_script')
            elif script_id == b'chargendoorentercaptain':
                assert b'player->getitemcount, "ring_keley" < 1' in text and b'activate' in text
                fourth_refs.add('keley_door')
            elif script_id == b'lookoutscript':
                assert b'"flora_treestump_unique"->additem "ring_keley" 1' in text
                assert b'fargoth->removeitem "ring_keley" 1' in text and b'ms_fargothring' in text
                fourth_refs.add('keley_lookout')
            elif script_id == b'daedramephala':
                assert b'player->additem "ring_khajiit_unique" 1' in text
                assert b'journal "da_mephala" 60' in text
                fourth_refs.add('khajiit_reward')
            elif script_id == b'azuraend':
                assert b'"ring of azura"->enable' in text and b'journal c3_destroydagoth 50' in text
                fourth_refs.add('azura_end')
        elif row.kind in (b'NPC_',b'CONT'):
            holder = fields['NAME'].rstrip(b'\0').lower()
            for holder_id,item_id,label in (
                    (b'chargen barrel fatigue',b'ring_keley','keley_barrel'),
                    (b'irer nervion',b'expensive_ring_01_hrdt','nervion_holder'),
                    (b'marara',b'ring_marara_unique','marara_holder'),
                    (b'faldan',b'witch charm','witch_holder')):
                if holder == holder_id:
                    assert any(t == 'NPCO' and v[4:].rstrip(b'\0').lower() == item_id
                               and struct.unpack_from('<i',v)[0] == 1 for t,v in row.fields)
                    fourth_refs.add(label)
        elif row.kind == b'CELL' and any(t == 'NAME' and v.rstrip(b'\0').lower() == b'ring of azura'
                                        for t,v in row.fields):
            fourth_refs.add('azura_placement')
        elif row.kind == b'LEVI' and row.rid == 'l_m_rings':
            assert all(any(t == 'INAM' and v.rstrip(b'\0').lower() == item
                           for t,v in row.fields) for item in (b"mother's ring",b'witch charm'))
            fourth_refs.add('ordinary_levelled_rings')
        if row.kind == b'ENCH' and row.rid in SOURCE_PAYLOADS:
            endt, effects = SOURCE_PAYLOADS[row.rid]
            assert struct.unpack('<4i', fields['ENDT']) == endt
            assert [struct.unpack('<Hbb5i',v) for t,v in row.fields if t == 'ENAM'] == effects
            payloads.add(row.rid)
        if row.kind == b'CLOT' and row.rid == "akatosh's ring":
            assert fields['ENAM'].rstrip(b'\0').decode().lower() == "akatosh's blessing_en"
            assert struct.unpack_from('<i',fields['CTDT'])[0] == 8
            unused_akatosh = True
        if row.kind == b'NPC_' and fields.get('NAME',b'').rstrip(b'\0').lower() == b'vindamea drethan':
            assert any(t == 'NPCO' and v[4:].rstrip(b'\0').lower() == b'ring_warlock_unique'
                       and struct.unpack_from('<i',v)[0] == 1 for t,v in row.fields)
            warlock_holder = True
        if row.kind != b'INFO':
            continue
        text = fields.get('BNAM',b'').lower()
        info_id = fields.get('INAM',b'').rstrip(b'\0')
        if info_id == b'20056111982881732606':
            assert b'journal tg_sadrithmoradefenses 100' in text
            assert b'player->additem "dire shardbolt ring" 1' in text
            assert b'modpcfacrep 5 "thieves guild"' in text and b'moddisposition 10' in text
            ninth_refs.add('dire_shardbolt_thieves_reward')
        if info_id == b'719746601474914742':
            assert b'journal hh_ebonydelivery 110' in text
            assert b'player->additem "dire shardbolt ring" 1' in text and b'player->additem "eye-maze ring" 1' in text
            assert b'modpcfacrep 10 "hlaalu"' in text and b'moddisposition 20' in text
            ninth_refs.add('dire_shardbolt_hlaalu_reward')
            ninth_results['hlaalu'] = text
        if info_id == b'422318866170179670':
            assert fields['ONAM'].rstrip(b'\0').lower() == b'kaye'
            assert b'journal ic17_witch 50' in text and b'player->additem firestone 1' in text
            assert b'modpcfacrep, 5, "imperial cult"' in text and text.endswith(b'goodbye')
            eighth_refs.add('firestone_reward')
        if info_id in (b'12221252512500912603',b'26566277503165711265'):
            assert fields['ONAM'].rstrip(b'\0').lower() == b'felisa ulessen'
            assert b'journal ht_slaverebellion 100' in text and b'player->additem "ring of fire storm" 1' in text
            assert b'modpcfacrep 5 "telvanni"' in text and b'player->modreputation 1' in text
            if info_id == b'12221252512500912603':
                assert b'player->additem "ring of toxic cloud" 1' in text
                eighth_refs.add('fire_storm_two_rewards')
                eleventh_refs.add('toxic_cloud_fire_storm_reward')
            else:
                assert b'ring of toxic cloud' not in text
                eighth_refs.add('fire_storm_one_reward')
        if info_id in (b'2478714652731015772',b'19901258042385310256'):
            assert fields['ONAM'].rstrip(b'\0').lower() == b'baladas demnevanni'
            assert b'journal ht_dahrkmezalf 100' in text and b'player->additem "ring of lightning storm" 1' in text
            assert b'player->removeitem ring_dahrkmezalf_uniq 1' in text and b'additem ring_dahrkmezalf_uniq 1' in text
            assert b'modpcfacrep 10 "telvanni"' in text and b'player->modreputation 1' in text
            if info_id == b'19901258042385310256':
                assert b'"centurion_shock_baladas"->aifollow player 0 0 0 0 0' in text
                eighth_refs.add('lightning_storm_centurion_reward')
            else:
                assert b'centurion_shock_baladas' not in text
                eighth_refs.add('lightning_storm_ring_reward')
        if info_id == b'1041131151451529935':
            assert fields['ONAM'].rstrip(b'\0').lower() == b'berwen'
            assert b'journal "mv_outcastashlanders" 110' in text
            assert b'player->additem "ring of hornhand" 1' in text
            assert b'removeitem "ring of hornhand" 1' in text
            assert b'moddisposition 10' in text and b'player->additem "p_fortify_health_s" 3' in text
            seventh_refs.add('hornhand_reward')
        if info_id == b'204882359639141175':
            assert fields['ONAM'].rstrip(b'\0').lower() == b'hassour zainsubani'
            assert b'journal ms_hannat 70' in text and b'player->additem "ring of knuckle luck" 1' in text
            assert b'player->additem "imperial netch blade" 1' in text and b'player->additem ingred_raw_ebony_01 5' in text
            seventh_refs.add('knuckle_reward')
        if b'journal ht_blackjinx 50' in text:
            assert b'player->additem ring_blackjinx_uniq 1' in text;sixth_refs.add('black_reward')
        if b'journal ht_blackjinx 100' in text:
            assert b'player->removeitem ring_blackjinx_uniq 1' in text
            assert b'choice ' in text and b' 3 ' in text and text.endswith(b' 4');sixth_refs.add('black_handin')
        if fields.get('INAM',b'').rstrip(b'\0')==b'13763159281593021698':
            assert text==b'player->addspell "demoralize creature"\r\nplayer->addspell "demoralize humanoid"'
            sixth_refs.add('black_teaching')
        if b'journal ht_dahrkmezalf 100' in text:
            assert b'player->removeitem ring_dahrkmezalf_uniq 1' in text
            assert b'player->additem "ring of lightning storm" 1' in text;sixth_refs.add('dahrk_handin')
        if b'player->additem "warden\'s ring" 1' in text:
            assert b'journal tt_galomdeus ' in text;sixth_refs.add('warden_reward')
        if b'player->additem "ring of medusa\'s gaze" 1' in text:
            assert b'journal "mv_slavemule" 108' in text;sixth_refs.add('medusa_reward')
        for rid,label in ((b'foe-grinder','grinder'),(b'foe-quern','quern')):
            if b'player->additem '+rid+b' 1' in text:
                assert b'journal ic29_crusher 50' in text and fields['ONAM'].rstrip(b'\0').lower()==b'lalatia varian'
                fifth_refs.add(label)
        if b'player->additem "murdrum ring" 1' in text:
            assert b'journal hh_replacedocs 55' in text
            fifth_refs.add('murdrum_reward')
        if b'player->additem nuccius_ring 1' in text:
            assert b'journal ms_nuccius 100' in text and b'player->removeitem gold_001 100' in text
            fifth_refs.add('nuccius_purchase')
        if b'player->additem ring_equity_uniq 1' in text:
            assert b'journal ht_eddiering 100' in text
            fifth_refs.add('equity_reward')
        if b'player->additem "hortatorring" 1' in text:
            assert b'journal "b5_redoranhort" 70' in text and b'journal "b8_meetvivec" 1' in text
            fourth_refs.add('hortator_reward')
        if b'player->removeitem expensive_ring_01_hrdt 1' in text:
            assert b'player->additem "ancestor\'s ring" 1' in text and b'journal hr_dagothtanis 100' in text
            assert any(t == 'SCVR' and b'expensive_ring_01_hrdt' in v.lower() for t,v in row.fields)
            fourth_refs.add('nervion_exchange')
        if b'player->additem "ring_fathasa_unique" 1' in text:
            assert b'journal "va_vamprich" 80' in text
            fourth_refs.add('fathasa_reward')
        if b'player->removeitem "ring_keley" 1' in text:
            assert b'additem "ring_keley" 1' in text and b'journal ms_fargothring 100' in text
            assert any(t == 'SCVR' and b'ring_keley' in v.lower() for t,v in row.fields)
            fourth_refs.add('keley_return')
        if b'journal mg_warlocksring 100' in text:
            assert any(t == 'SCVR' and b'ring_warlock_unique' in v.lower() for t,v in row.fields)
            warlock_quest = True
        if b'additem "ancestor\'s ring" 1' in text:
            assert b'journal mg_wisewoman 110' in text or b'journal hr_dagothtanis 100' in text
            quests['ancestor'] += 1
        if b'additem "first barrier ring" 1' in text:
            assert b'journal "mv_fakeslave" 100' in text
            quests['barrier'] += 1
        if any(b'additem "' + rid + b'" 1' in text for rid in (b'fighter_ring',b'mage_ring',b'thief_ring')):
            assert b'journal "town_sadrith"' in text
            quests['sadrith'] += 1
        if b'additem "ring of shadow form" 1' in text:
            assert b'journal tg_killienith 100' in text
            quests['shadow_form'] += 1
        if b'additem "chameleon ring" 1' in text:
            assert b'journal tg_badgandosa 100' in text and b'removeitem bk_boethiahpillowbook 1' in text
            quests['chameleon'] += 1
        if b'additem "eye-maze ring" 1' in text:
            assert b'journal hh_ebonydelivery 110' in text
            quests['eye_maze'] += 1
        if b'"juicedaw ring" 1' in text:
            assert b'journal fg_debtorc 100' in text or b'journal fg_debtorc 50' in text
            assert b'removeitem "juicedaw ring" 1' in text and b'additem "juicedaw ring" 1' in text
            quests['juicedaw'] += 1
        if b'additem caius_ring 1' in text:
            assert b'journal a2_4_milocaiusgone  5' in text
            quests['caius'] += 1
        if b'additem "light ring" 1' in text:
            assert b'journal "eb_unrequited" 95' in text and b'startscript eraldilscript' in text
            quests['light'] += 1
        for rid in ('akatosh','septim'):
            if b'additem "'+rid.encode()+b' ring" 1' in text:
                assert b'journal ic0_'+rid.encode()+b'_token 5' in text
                quests[rid] += 1
    assert payloads == set(SOURCE_PAYLOADS)
    assert quests == {'ancestor':2, 'barrier':1, 'sadrith':12,
                      'shadow_form':2, 'chameleon':1, 'eye_maze':1, 'juicedaw':2,
                      'caius':1, 'light':1, 'akatosh':4, 'septim':4}
    assert unused_akatosh and warlock_holder and warlock_quest and vampiric_holder
    assert seventh_lists == seventh_ids
    assert eighth_lists == eighth_ids
    assert ninth_lists == ninth_ids
    assert tenth_lists == tenth_ids
    assert eleventh_lists == eleventh_ids
    assert tenth_shared == {'the_chiding_cuirass','daunting mace','weeping robe'}
    assert tenth_refs == {'blind_holder','caliginy_holder','crying_holder','wild_sty_holder',
                         'sphere_holder','wizards_fire_holder'}
    assert ninth_refs == {'dire_shardbolt_thieves_reward','dire_shardbolt_hlaalu_reward'}
    assert eighth_refs == {'fireball_holder','fireballs_holder','firestone_reward',
        'fire_storm_two_rewards','fire_storm_one_reward','lightning_storm_centurion_reward',
        'lightning_storm_ring_reward'}
    assert seventh_refs == {'knuckle_holder','hornhand_exhaustion_chest','ironhand_world',
                            'exhaustion_world','hornhand_reward','knuckle_reward'}
    assert sixth_refs=={'black_holder','dahrk_holder','shashev_holder','warden_holder','medusa_holder',
        'warden_list','medusa_list','aversion_list','heartbite_list','sacrifice_list','felm_list',
        'aversion_world','black_reward','black_handin','black_teaching','dahrk_handin','warden_reward','medusa_reward'}
    assert fifth_refs == {'blood','soul','signet','heart_world','surrounding_chest',
                          'signet_quest','grinder','quern','murdrum_reward','nuccius_purchase','equity_reward'}
    assert fourth_refs == {'keley_tutorial','azura_source_script','keley_door','keley_lookout',
        'khajiit_reward','azura_end','keley_barrel','nervion_holder','marara_holder','witch_holder',
        'azura_placement','ordinary_levelled_rings','hortator_reward','nervion_exchange',
        'fathasa_reward','keley_return'}
    museum_scripts = set()
    museum_enchants = {'phynaster':b"phynaster's barrier", 'warlock':b"warlock's sphere",
                       'vampiric':b"vampire's touch"}
    museum_handins = {key:0 for key in museum_enchants}
    exhibit_keys = {'ring_'+key+'_unique_x':key for key in museum_enchants}
    museum_exhibits = set()
    for row in records(SOURCE.with_name('Tribunal.esm')):
        fields = dict(row.fields)
        if row.kind == b'NPC_' and fields['NAME'].rstrip(b'\0').lower() == b'high_pockets':
            assert any(t == 'NPCO' and v[4:].rstrip(b'\0').lower() == b'ring of icegrip' for t,v in row.fields)
            eleventh_refs.add('icegrip_holder')
        if row.kind == b'SCPT':
            script_id = fields.get('SCHD',b'').split(b'\0')[0].lower()
            text = fields.get('SCTX',b'').lower()
            if script_id == b'highpocketsscript':
                assert b'removeitem "ring of icegrip" 1' in text and b'set change to 2' in text
                assert b'removeitem common_pants_06 1' in text and b'removeitem common_shoes_06 1' in text
                assert b'removeitem common_shirt_06 1' in text and b'set holmar.elfdeath to 1' in text
                eleventh_refs.add('icegrip_removal_script')
            for key in museum_handins:
                if script_id == b'museumring'+key.encode():
                    assert b'player->removeitem "ring_'+key.encode()+b'_unique_x" 1' in text
                    assert b'player->additem "ring_'+key.encode()+b'_unique" 1' in text
                    museum_scripts.add(script_id)
            if script_id == b'museumscript':
                for key in museum_handins:
                    assert b'getitemcount "ring_'+key.encode()+b'_unique"' in text
                museum_scripts.add(script_id)
        elif row.kind == b'CLOT' and row.rid in exhibit_keys:
            key = exhibit_keys[row.rid]
            assert row.flags == 0x400 and fields['SCRI'].rstrip(b'\0').lower() == b'museumring'+key.encode()
            assert fields['ENAM'].rstrip(b'\0').lower() == museum_enchants[key]
            museum_exhibits.add(key)
        elif row.kind == b'INFO':
            text = fields.get('BNAM',b'').lower()
            info_id = fields['INAM'].rstrip(b'\0')
            if info_id in {b'26991167372129416788',b'22544289573164627407',b'11892250202658622037',
                           b'25745193483239113969',b'3272221042790229140'}:
                assert fields['ONAM'].rstrip(b'\0').lower() == b'high_pockets'
                assert b'player->additem "ring of icegrip" 1' in text and b'moddisposition 40' in text
                if info_id == b'25745193483239113969':
                    assert b'journal "ms_holyelf" 100' in text and b'stopscript highpocketscellcheck' in text
                    assert b'player->additem "bk_saryonissermons" 1' in text
                    for clothing_id in (b'common_pants_06',b'common_shoes_06',b'common_shirt_06'):
                        assert b'player->additem '+clothing_id+b' 1' in text
                    assert b'player->additem "gold_001" 250' in text and text.endswith(b'goodbye')
                else:
                    assert b'journal ms_holyelf 200' in text and b'player->additem gold_001 250' in text
                    assert b'high_pockets->aiwander' in text
                eleventh_refs.add('icegrip_reward_'+info_id.decode('ascii'))
            for key in museum_handins:
                if b'removeitem "ring_'+key.encode()+b'_unique" 1' in text:
                    assert b'set ring'+key.encode()+b' to 2' in text and b'"ring_'+key.encode()+b'_unique_x"->enable' in text
                    museum_handins[key] += 1
    assert museum_scripts == {b'museumringphynaster',b'museumringwarlock',b'museumringvampiric',b'museumscript'}
    assert museum_handins == {'phynaster':2,'warlock':2,'vampiric':2} and museum_exhibits == set(museum_handins)
    assert eleventh_refs == {'shared_poisonbloom_weapon','viperbolt_holder','cruel_viperbolt_holder',
        'poisonblooms_holder','toxic_cloud_holder','firefist_holder','stormhand_holder',
        'toxic_cloud_fire_storm_reward','icegrip_holder','icegrip_removal_script',
        'icegrip_reward_26991167372129416788','icegrip_reward_22544289573164627407',
        'icegrip_reward_11892250202658622037','icegrip_reward_25745193483239113969',
        'icegrip_reward_3272221042790229140'}
    with tempfile.TemporaryDirectory(prefix='requiem-rings-installed-') as directory:
        for name in ADDONS:
            path = ROOT / name
            rows = list(records(path))
            if name == 'Requiem_RU.omwaddon':
                persuasion_ids = {b'rq9103841po',b'rq9103841bo',b'rq9103841io'}
                copies = [r for r in rows if r.kind == b'INFO'
                          and dict(r.fields)['INAM'].rstrip(b'\0') in persuasion_ids]
                assert len(copies) == 3
                for row in copies:
                    result = dict(row.fields)['BNAM'].rstrip(b'\0').lower()
                    assert result.endswith(ninth_results['hlaalu'])
                    assert result.startswith(b'set req_soc_persuade to 0\r\nset req_soc_bribe to 0\r\n')
            assert struct.unpack_from('<I',dict(rows[0].fields)['HEDR'],296)[0] == len(rows)-1
            rings = [r for r in rows if r.kind == b'CLOT' and r.rid in RINGS]
            assert len(rings) == len(RINGS) and {r.rid for r in rings} == set(RINGS)
            for row in rings:
                assert_only_link(source[row.rid],row,assignments[row.rid],
                                 english_copy=name == 'Requiem_EN.omwaddon',
                                 expected_value=prices[row.rid],
                                 expected_name=approved_name(names, row.rid, name == 'Requiem_EN.omwaddon'))
            assert not any(r.kind in (b'ENCH',b'MGEF') and r.rid in assignments.values() for r in rows)
            copy = Path(directory)/name
            copy.write_bytes(path.read_bytes())
            assert build(copy,{}, {},name == 'Requiem_EN.omwaddon',apparel=source,
                         apparel_assignments=assignments) == path.read_bytes()
    assert {p:hashlib.sha256(p.read_bytes()).digest() for p in masters} == before
    return True


def main():
    profiles = read_apparel_config()
    assert len(profiles) == 283 and sum('replacement' in p for p in profiles.values()) == 272
    # Ring8 also contains seven explicitly selected CastOnUse utility sources;
    # their active-source authenticity is checked by the selected-item suite.
    assert {rid for rid,p in profiles.items() if p['type'] == 8} == set(RINGS) | {
        'hawkshaw ring',"ondusi's key","adusamsi's_ring",'detect_enchantment_ring',
        'mark_ring','recall_ring','ring of telekinesis_unique','mazed_band_end'}
    assert len({target for _,target in RINGS.values()}) == 113
    assert all(rid not in profiles for rid in ("akatosh's ring",'ring_phynaster_unique_x',
                                             'ring_warlock_unique_x','ring_vampiric_unique_x'))
    selected = {rid:profiles[rid] for rid in RINGS}
    assignments = {rid:target for rid,(_,target) in RINGS.items()}
    source = {rid:clothing(rid,8,original,localized=True) for rid,(original,_) in RINGS.items()}
    for rid,(original,target) in RINGS.items():
        assert selected[rid] == {'type':8,'enchantment':original,'replacement':target,
                                 **({'sourceFile':DLC_FILES[rid]} if rid in DLC_FILES else {})}
        assert EN_NAMES[rid] == NAMES[rid] and len(target.encode('ascii')) < 32
    foreign = []
    for i,original in enumerate(SOURCE_PAYLOADS):
        foreign.extend([
            Record(b'ENCH',sub('NAME',original.encode()+b'\0')+sub('ENDT',struct.pack('<4i',2,17,85,0))),
            clothing('foreign-ring-'+str(i),8,original,localized=True),
            clothing('foreign-amulet-'+str(i),9,original,localized=True),
        ])
    foreign.extend([
        clothing('sanguineringtransfiguringwisdom',8,'foreign_sanguine_en',localized=True),
        Record(b'WEAP',sub('NAME',b'life ring\0')+sub('ENAM',b"veloth's benison_en\0")),
        clothing("akatosh's ring",8,"akatosh's blessing_en",localized=True),
        clothing('ring_phynaster_unique_x',8,"phynaster's barrier",localized=True),
        clothing('ring_warlock_unique_x',8,"warlock's sphere",localized=True),
        clothing('ring_vampiric_unique_x',8,"vampire's touch",localized=True),
    ])
    foreign_bytes = [r.raw for r in foreign]
    source_bytes = {rid:r.raw for rid,r in source.items()}
    for mode in ('missing','native','cleared','private'):
        current = []
        for rid,row in source.items():
            if mode == 'native':current.append(row)
            elif mode == 'cleared':current.append(with_fields(row,[(t,v) for t,v in row.fields if t != 'ENAM']))
            elif mode == 'private':current.append(with_fields(row,[(t,assignments[rid].encode()+b'\0' if t == 'ENAM' else v) for t,v in row.fields]))
        original = foreign[:2]+current+foreign[2:]
        for english in (False,True):
            result = build_apparel_overrides(original,source,english,assignments)
            assert len(result) == len(original)+(len(RINGS) if mode == 'missing' else 0)
            assert [r.raw for r in result if not (r.kind == b'CLOT' and r.rid in RINGS)] == foreign_bytes
            for row in result:
                if row.kind == b'CLOT' and row.rid in RINGS:
                    prior = source[row.rid] if mode == 'missing' else next(r for r in current if r.rid == row.rid)
                    assert_only_link(prior,row,assignments[row.rid],english_copy=english and mode == 'missing')
            assert [r.raw for r in build_apparel_overrides(result,source,english,assignments)] == [r.raw for r in result]
    assert {rid:r.raw for rid,r in source.items()} == source_bytes
    rid = 'life ring'
    one_source,one_assignment = {rid:source[rid]},{rid:assignments[rid]}
    # Declared Ring8 removal is supported; other source classes stay guarded.
    assert all(t != 'ENAM' for t,_ in build_apparel_overrides([],one_source)[0].fields)
    denied(lambda:build_apparel_overrides([],{},assignments=one_assignment))
    denied(lambda:build_apparel_overrides([source[rid],source[rid]],one_source,assignments=one_assignment))
    for kind in (0,2,7):
        denied(lambda:build_apparel_overrides([],{rid:clothing(rid,kind,"veloth's benison_en")},assignments=one_assignment))
    for kind in (0,1,2,3,4,5,6,7,9):
        denied(lambda:build_apparel_overrides([clothing(rid,kind,"veloth's benison_en")],one_source,assignments=one_assignment))
    duplicate = with_fields(source[rid],source[rid].fields+[('ENAM',b'wrong\0')])
    denied(lambda:build_apparel_overrides([duplicate],one_source,assignments=one_assignment))
    for deleted in (with_fields(source[rid],source[rid].fields,flags=0x20),with_fields(source[rid],source[rid].fields+[('DELE',bytes(4))])):
        denied(lambda:build_apparel_overrides([],{rid:deleted},assignments=one_assignment))
    with tempfile.TemporaryDirectory(prefix='requiem-rings-source-') as directory:
        path = Path(directory)/'Morrowind.esm'
        header = Record(b'TES3',sub('HEDR',bytes(300)))
        def write(rows):
            path.write_bytes(header_count(header,len(rows)).raw+b''.join(r.raw for r in rows))
        write(list(source.values()))
        synthetic_selected = {rid:{k:v for k,v in p.items() if k != 'sourceFile'}
                              for rid,p in selected.items()}
        assert {k:r.raw for k,r in read_apparel_source(path,synthetic_selected).items()} == source_bytes
        for rows in ([],[duplicate],[source[rid],source[rid]],[clothing(rid,8,'wrong_en')],
                     [clothing(rid,9,"veloth's benison_en")]):
            write(rows)
            denied(lambda:read_apparel_source(path,{rid:selected[rid]}))
        for english in (False,True):
            write(foreign)
            data = build(path,{}, {},english,apparel=source,apparel_assignments=assignments)
            path.write_bytes(data)
            rows = list(records(path))
            assert len(rows) == 1+len(foreign)+len(RINGS)
            assert [r.raw for r in rows[1:1+len(foreign)]] == foreign_bytes
            assert struct.unpack_from('<I',dict(rows[0].fields)['HEDR'],296)[0] == len(rows)-1
            assert build(path,{}, {},english,apparel=source,apparel_assignments=assignments) == data
    installed = actual_addons(selected,assignments)
    print('PASS: 113 exact worn Ring8 private links, authentic on-use/CE sources/flags/scripts/quest reward-transfer and distinct Fireball/Crying/Tears records, Dire Shardbolt rewards/RU persuasion copies, five Icegrip rewards/removal script and shared Poisonblooms/Toxic Cloud source logic, original centurion/museum logic, Vampiric/Warlock holders, original Phynaster/Warlock/Vampiric museum scripts/exhibits/two hand-ins each and unused Akatosh duplicate, immutable shared ENCH/foreign users, locale/type/source guards, headers and idempotence'
          + ('; all3 own addons/master hashes verified' if installed else '; installed source unavailable'))


if __name__ == '__main__':
    main()
