#!/usr/bin/env python3
"""Patch approved equipment ENAM and exact bow visual fields; masters stay read-only.

The installed OpenMW LOAD API has no weapons/clothing collections. Preserve
Requiem overrides (or original master fields), assign isolated weapon ENCH IDs,
and remove or isolate ENAM only for explicitly reviewed apparel records. Exact
approved apparel prices and bilingual display names share this CLOT writer;
they change only CTDT.value and FNAM, respectively. Reviewed armor passives
and removed armor enchantments share an ARMO adapter, including the reviewed
helmet/cuirass links and one explicit bilingual helmet rename. All original shared
ENCH records stay intact.
"""
import argparse
import json
from pathlib import Path
import shutil
import struct
import subprocess
import tempfile
from build_ingredient_harvest_patch import Record, records, sub, header_count, library_runner, one

ROOT = Path(__file__).resolve().parents[1]
ADDONS = ('Requiem.omwaddon', 'Requiem_RU.omwaddon', 'Requiem_EN.omwaddon')
SOURCE = Path('/Users/aleksey/Games/The Elder Scrolls III Morrowind GOTY/Data Files/Morrowind.esm')
EN_NAMES = {
    'lords_cuirass_unique': "Lord's Mail",
    'lords_cuirass_unique_x': "Lord's Mail",
    'ebon_plate_cuirass_unique': 'Ebony Mail',
    'ebon_plate_cuirass_unique_x': 'Ebony Mail',
    'cuirass_savior_unique': "Savior's Hide",
    'cuirass_savior_unique_x': "Savior's Hide",
    'dragonbone_cuirass_unique': 'Dragonbone Cuirass',
    'dragonbone_cuirass_unique_x': 'Dragonbone Cuirass',
    'merisan_cuirass': 'Merisan Cuirass',
    'the_chiding_cuirass': 'The Chiding Cuirass',
    'heart wall': 'Heart Wall',
    'chest of fire': 'Chest of Fire',
    'daedric_cuirass_htab': 'Daedric Cuirass',
    'dreugh_cuirass_ttrm': 'Dreugh Cuirass',
    'erur_dan_cuirass_unique': "Erur-Dan's Cuirass",
    'mountain spirit': 'Mountain Spirit',
    'ebony_cuirass_soscean': "Soscean's Cuirass",
    'indoril_almalexia_cuirass': "Her Hand's Cuirass",
    'helm_bearclaw_unique': 'Helm of Oreyn Bearclaw',
    'helm_bearclaw_unique_x': 'Helm of Oreyn Bearclaw',
    'silver_helm_uvenim': 'Imperial Silver Helm',
    'indoril_almalexia_helmet': "Her Hand's Helm",
    'bm bear helmet eddard': 'Helm of Bear Scent',
    'bm bear helmet_ber': 'Helm of Bearkind',
    'bm wolf helmet_heartfang': 'Helm of the Wolf Heart',
    'demon helm': 'Demon Helm',
    'devil helm': 'Devil Helm',
    'fiend helm': 'Fiend Helm',
    'demon cephalopod': 'Demon Cephalopod Helm',
    'devil cephalopod helm': 'Devil Cephalopod Helm',
    'demon mole crab': 'Demon Mole Crab Helm',
    'devil mole crab helm': 'Devil Mole Crab Helm',
    'helm of holy fire': 'Helm of Holy Fire',
    'helm of wounding': "Marksman's Helm",
    'storm helm': 'Storm Helm',
    'merisan helm': 'Merisan Helm',
    'velothian_helm': 'Velothian Helm',
    'icecap_unique': 'Icecap',
    'imperial_helm_frald_uniq': 'Helm of Graff the White',
    'cephalopod_helm_htnk': "Gothren's Cephalopod Helm",
    'daedric_helm_clavicusvile': 'Masque of Clavicus Vile',
    'bloodworm_helm_unique': 'Bloodworm Helm',
    'bloodworm_helm_unique_x': 'Bloodworm Helm',
    'boots of blinding speed[unique]': 'Boots of Blinding Speed',
    'boots of blinding speed_x': 'Boots of Blinding Speed',
    'conoon_chodala_boots_unique': "Conoon Chodala's Boots",
    'indoril_almalexia_boots': "Her Hand's Boots",
    'wolfwalkers': 'Wolfwalkers',
    'boots_apostle_unique': 'Boots of the Apostle',
    'boots_apostle_unique_x': 'Boots of the Apostle',
    'dwemer_boots of flying': 'Dwemer Boots of Flying',
    'daedric_greaves_htab': 'Daedric Greaves',
    'indoril_almalexia_greaves': "Her Hand's Greaves",
    'left cloth horny fist bracer': 'Left Cloth Bracer of the Horny Fist',
    'right cloth horny fist bracer': 'Right Cloth Bracer of the Horny Fist',
    'left_horny_fist_gauntlet': 'Left Gauntlet of the Horny Fist',
    'right horny fist gauntlet': 'Right Gauntlet of the Horny Fist',
    'lbonemold brace of horny fist': 'Bonemold Bracer of the Horny Fist',
    'rbonemold bracer of horny fist': 'Bonemold Bracer of the Horny Fist',
    'gauntlet _horny_fist_l': 'Left Gauntlet of the Horny Fist',
    'gauntlet_horny_fist_r': 'Right Gauntlet of the Horny Fist',
    'left gauntlet of the horny fist': 'Left Gauntlet of the Horny Fist',
    'right gauntlet of horny fist': 'Right Gauntlet of the Horny Fist',
    'boneweave gauntlet': 'Boneweave Gauntlet',
    'bonedancer gauntlet': 'Bonedancer Gauntlet',
    'gauntlet_of_glory_left': 'Left Gauntlet of Glory',
    'gauntlet_of_glory_right': 'Right Gauntlet of Glory',
    'indoril_almalexia_gauntlet_l': "Her Hand's Left Gauntlet",
    'indoril_almalexia_gauntlet_r': "Her Hand's Right Gauntlet",
    'gauntlet_fists_l_unique': 'Left Fist of Randagulf',
    'gauntlet_fists_r_unique': 'Right Fist of Randagulf',
    'wraithguard': 'Wraithguard',
    'wraithguard_jury_rig': 'Wraithguard',
    'slave_bracer_left': 'Left Slave Bracer',
    'slave_bracer_right': 'Right Slave Bracer',
    'blessed_shield': 'Blessed Shield',
    'blessed_tower_shield': 'Blessed Tower Shield',
    'feather_shield': 'Feather Shield',
    'holy_shield': 'Holy Shield',
    'holy_tower_shield': 'Holy Tower Shield',
    'velothis_shield': "Velothi's Shield",
    'veloths_tower_shield': "Veloth's Tower Shield",
    'velothian shield': 'Velothian Shield',
    'veloths_shield': "Veloth's Shield",
    'succour of indoril': 'Succour of Indoril',
    'shield_of_light': 'Shield of Light',
    'shield of wounds': 'Shield of Wounds',
    'spirit of indoril': 'Spirit of Indoril',
    "saint's shield": "Saint's Shield",
    "azura's servant": "Azura's Servant",
    'shadow_shield': 'Shadow Shield',
    'shield of the undaunted': 'Shield of the Undaunted',
    'blood_feast_shield': 'Blood Feast Shield',
    'spell_breaker_unique': 'Spell Breaker',
    'spell_breaker_unique_x': 'Spell Breaker',
    'towershield_eleidon_unique_x': "Eleidon's Ward",
    'towershield_eleidon_unique': "Eleidon's Ward",
    'darksun_shield_unique': 'Darksun Shield',
    'indoril_almalexia_shield': "Her Hand's Shield",
    'goblin_shield_durgok_uni': 'Goblin Shield',
    'indoril_almalexia_pauldron_l': "Her Hand's Left Pauldron",
    'indoril_almalexia_pauldron_r': "Her Hand's Right Pauldron",
    'bm_wolf_boots_snow': 'Snow Wolf Boots',
    'bm_wolf_cuirass_snow': 'Snow Wolf Cuirass',
    'bm_wolf_greaves_snow': 'Snow Wolf Greaves',
    'bm_wolf_helmet_snow': 'Snow Wolf Helmet',
    'bm_wolf_left_gauntlet_snow': 'Snow Wolf Left Gauntlet',
    'bm_wolf_right_gauntlet_snow': 'Snow Wolf Right Gauntlet',
    'bm_wolf_left_pauldron_snow': 'Snow Wolf Left Pauldron',
    'bm_wolf_right_pauldron_snow': 'Snow Wolf Right Pauldron',
    'bm_bear_boots_snow': 'Snow Bear Boots',
    'bm_bear_cuirass_snow': 'Snow Bear Cuirass',
    'bm_bear_greaves_snow': 'Snow Bear Greaves',
    'bm_bear_helmet_snow': 'Snow Bear Helmet',
    'bm_bear_left_gauntlet_snow': 'Snow Bear Left Gauntlet',
    'bm_bear_right_gauntlet_snow': 'Snow Bear Right Gauntlet',
    'bm_bear_left_pauldron_snow': 'Snow Bear Left Pauldron',
    'bm_bear_right_pauldron_snow': 'Snow Bear Right Pauldron',
    'moon_and_star': 'Moon-and-Star',
    'aryongloveleft': "Aryon's Dominator",
    'aryongloveright': "Aryon's Helper",
    'bitter_hand': 'Bitter Hand',
    'black_blindfold_glove': "Elvul's Black Blindfold",
    'bm_black_glove_l_s': 'Deceit',
    'bm_black_glove_r_s': 'Treachery',
    'ember hand': 'Ember Hand',
    'ember_hand': 'Ember Hand',
    'extravagant_rt_art_wild': 'Gambolpuddy',
    'left_hand_of_zenithar': 'Left Hand of Zenithar',
    'left_hand_of_zenithar_en': 'Left Hand of Zenithar',
    'right_hand_of_zenithar': 'Right Hand of Zenithar',
    "zenithar's_warning": "Zenithar's Warning",
    'sanguineamuletenterprise': 'Sanguine Amulet of Enterprise',
    'sanguineamuletglibspeech': 'Sanguine Amulet of Glib Speech',
    'sanguineamuletnimblearmor': 'Sanguine Amulet of Nimble Armor',
    'sanguinebeltbalancedarmor': 'Sanguine Belt of Balanced Armor',
    'sanguinebeltdeepbiting': 'Sanguine Belt of Deep Biting',
    'sanguinebeltdenial': 'Sanguine Belt of Denial',
    'sanguinebeltfleetness': 'Sanguine Belt of Fleetness',
    'sanguinebelthewing': 'Sanguine Belt of Hewing',
    'sanguinebeltimpaling': 'Sanguine Belt of Impaling',
    'sanguinebeltmartialcraft': 'Sanguine Belt of Martial Craft',
    'sanguinebeltsmiting': 'Sanguine Belt of Smiting',
    'sanguinebeltstolidarmor': 'Sanguine Belt of Stolid Armor',
    'sanguinebeltsureflight': 'Sanguine Belt of Sureflight',
    'sanguinelglovesafekeeping': 'Sanguine Glove of Safekeeping',
    'sanguinerglovehornyfist': 'Sanguine Glove of Horny Fist',
    'sanguinergloveswiftblade': 'Sanguine Glove of Swiftblade',
    'sanguineshoesleaping': 'Sanguine Shoes of Leaping',
    'sanguineshoesstalking': 'Sanguine Shoes of Stalking',
    'sanguineringfluidevasion': 'Sanguine Ring of Fluid Evasion',
    'sanguineringgoldenw': 'Sanguine Ring of Golden Wisdom',
    'sanguineringgreenw': 'Sanguine Ring of Green Wisdom',
    'sanguineringredw': 'Sanguine Ring of Red Wisdom',
    'sanguineringsilverw': 'Sanguine Ring of Silver Wisdom',
    'sanguineringsublimew': 'Sanguine Ring of Sublime Wisdom',
    'sanguineringtranscendw': 'Sanguine Ring of Transcendent Wisdom',
    'sanguineringtransfigurw': 'Sanguine Ring of Transfiguring Wisdom',
    'sanguineringunseenw': 'Sanguine Ring of Unseen Wisdom',
    'common_shoes_02_surefeet': 'Surefeet',
    "helseth's ring": 'Royal Signet Ring',
    "variner's ring": "Variner's Ring",
    'mazed_band_end': "Barilzar's Mazed Band",
    'bm_ring_aesliip': "Aesliip's Ring",
    'bm_ring_marksman': 'Ring of the Raven Eye',
    "adusamsi's_ring": "Adusamsi's Ring",
    'detect_enchantment_ring': 'Ring of Detect Enchantment',
    "fenrick's doorjam ring": "Fenrick's Doorjam Ring",
    'mark_ring': 'Ring of Mark',
    'recall_ring': 'Ring of Recall',
    'ring of telekinesis_unique': 'Ring of Far-Reaching',
    'viperbolt ring': 'Viperbolt Ring',
    'dire viperbolt ring': 'Dire Viperbolt Ring',
    'cruel viperbolt ring': 'Cruel Viperbolt Ring',
    'ring of poisonblooms': 'Ring of Poisonblooms',
    'ring of toxic cloud': 'Ring of Toxic Cloud',
    'ring of firefist': 'Ring of Firefist',
    'ring of icegrip': 'Ring of Icegrip',
    'ring of stormhand': 'Ring of Stormhand',
    'hawkshaw ring': 'Hawkshaw Ring',
    "ondusi's key": "Ondusi's Key",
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
    'ring_blackjinx_uniq': 'Black Jinx',
    'ring_dahrkmezalf_uniq': 'Ring of Dahrk Mezalf',
    'ring_shashev_unique': "Shashev's Ring",
    "warden's ring": "Warden's Ring",
    "ring of medusa's gaze": "Ring of Medusa's Gaze",
    'ring of aversion': 'Ring of Aversion',
    'heartbite ring': 'Heartbite Ring',
    'sacrifice ring': 'Sacrifice Ring',
    "st. felm's fire": "St. Felm's Fire",

    'ring_vampiric_unique': 'Vampiric Ring',
    'blood ring': 'Blood Ring', 'heart ring': 'Heart Ring', 'soul ring': 'Soul Ring',
    "sheogorath's signet ring": "Sheogorath's Signet Ring",
    'nuccius_ring': "Nuccius's Cursed Ring", 'murdrum ring': 'Murdrum Ring',
    'foe-grinder': 'Foe-Grinder', 'foe-quern': 'Foe-Quern',
    'ring_surrounding_unique': 'Ring of Surroundings', 'ring_equity_uniq': 'Ring of Equity',
    'ring_keley': 'Engraved Ring of Healing',
    "mother's ring": "Mother's Ring",
    'hortatorring': 'Ring of the Hortator',
    'expensive_ring_01_hrdt': "Nervion's Ancestor Ring",
    'witch charm': 'Witch Charm',
    'ring of azura': 'Ring of Azura',
    'ring_khajiit_unique': 'Ring of Khajiit',
    'ring_marara_unique': "Marara's Ring",
    'ring_fathasa_unique': "Fathasa's Ring",
    'ring_warlock_unique': "Warlock's Ring",
    'ring of night-eye': 'Ring of Night-Eye',
    'light ring': 'Light Ring',
    'hoptoad ring': 'Hoptoad Ring',
    'caius_ring': "Caius' Ring",
    'akatosh ring': "Akatosh's Ring",
    'septim ring': 'Septim Ring',
    'ring_denstagmer_unique': "Denstagmer's Ring",
    'ring_phynaster_unique': 'Ring of Phynaster',
    'ring_mentor_unique': "Mentor's Ring",
    'ring_wind_unique': 'Ring of the Wind',
    'ring of shadow form': 'Ring of Shadow Form',
    'chameleon ring': 'Chameleon Ring',
    'eye-maze ring': 'Eye-Maze Ring',
    'shadowweave ring': 'Shadowweave Ring',
    'shadowmask ring': 'Shadowmask Ring',
    'ring of transcendent wisdom': 'Ring of Transcendent Wisdom',
    'ring of transfiguring wisdom': 'Ring of Transfiguring Wisdom',
    'juicedaw ring': 'Juicedaw Ring',
    'lifestone': 'Lifestone',
    'heartstone': 'Heartstone',
    'life ring': 'Life Ring',
    'cl_ringofregeneration': 'Ring of Regeneration',
    'feather ring': 'Feather Ring',
    'first barrier ring': 'First Barrier Ring',
    'second barrier ring': 'Second Barrier Ring',
    'third barrier ring': 'Third Barrier Ring',
    'mage_ring': "Mage's Ring",
    'fighter_ring': "Fighter's Ring",
    'thief_ring': "Thief's Ring",
    "ancestor's ring": "Ancestor's Ring",
    'amulet of almsivi intervention': 'Amulet of Almsivi Intervention',
    'amulet of divine intervention': 'Amulet of Divine Intervention',
    'amulet of mark': 'Amulet of Mark',
    'amulet of recall': 'Amulet of Recall',
    'amulet of ashamanu (unique)': 'Amulet of Ashamanu',
    'amulet of shadows': 'Amulet of Shadows',
    'amuletfleshmadewhole_uniq': 'Amulet of Flesh Made Whole',
    'madstone': 'Ahemmusa Madstone',
    'amulet of 6th house': '6th House Amulet',
    'amulet of domination': 'Amulet of Domination',
    'amulet of light': 'Amulet of Light',
    'light amulet': 'Light Amulet',
    'amulet_agustas_unique': "Augustus' Amulet",
    'amulet_gem_feeding': 'Amulet of Gem Feeding',
    'hlervu_locket_unique': 'Hlervu Locket',
    'thong': 'Thong of Zainab',
    'amulet of levitating': 'Amulet of Levitating',
    'amulet of water walking': 'Amulet of Water Walking',
    'amulet of igniis': 'Amulet of Igniis',
    'bone charm': 'Bone Charm',
    'graveward amulet': 'Graveward Amulet',
    'ghost charm': 'Ghost Charm',
    'summon ancestor amulet': "Ancestor's Amulet",
    'amulet of shades': 'Amulet of Shades',
    'blood despair amulet': 'Blood Despair Amulet',
    'crimson despair amulet': 'Crimson Despair Amulet',
    'amulet of locking': 'Amulet of Locking',
    'amulet of opening': 'Amulet of Opening',
    'bonebiter charm': 'Bonebiter Charm',
    'clench charm': 'Clench Charm',
    'evil eye charm': 'Evil Eye Charm',
    'fuddle charm': 'Fuddle Charm',
    'gripes charm': 'Gripes Charm',
    'hex charm': 'Hex Charm',
    'spirit charm': 'Spirit Charm',
    'stumble charm': 'Stumble Charm',
    'woe charm': 'Woe Charm',
    'red despair amulet': 'Red Despair Amulet',
    'amulet of admonition': 'Amulet of Admonition',
    'amulet of far silence': 'Amulet of Far Silence',
    'amulet of silence': 'Amulet of Silence',
    'silence charm': 'Silence Charm',
    "st. sotha's judgement": "St. Sotha's Judgement",
    'thunderfall': 'Thunderfall',
    'amulet of infectious charm': 'Amulet of Infectious Charm',
    'doze charm': 'Doze Charm',
    'sleep amulet': 'Sleep Amulet',
    'soulpinch charm': 'Soulpinch Charm',
    'artifact_amulet of heartfire': 'Amulet of Heartfire',
    'artifact_amulet of heartheal': 'Amulet of Heartheal',
    'artifact_amulet of heartrime': 'Amulet of Heartrime',
    'artifact_amulet of heartthrum': 'Amulet of Heartthrum',
    'amulet_gaenor': "Gaenor's Amulet",
    'amulet_salandas': "Suldreni's Amulet",
    'exquisite_amulet_arobar1': "Arobar's Amulet",
    'amulet of frost': 'Amulet of Frost',
    'amulet_usheeja': "Usheeja's Amulet",
    'necromancers_amulet_uniq': "Necromancer's Amulet",
    'zenithar_whispers': "Zenithar's Whispers",
    'amulet of verbosity': 'Amulet of Verbosity',
    'maran amulet': 'Maran Amulet',
    'linus_iulus_maran amulet': 'Linus Iulus Maran Amulet',
    'amulet_unity_uniq': 'Amulet of Unity',
    'heart_of_fire': "Sanit-Kil's Heart of Fire",
    'teeth': "Urshilaku's Teeth",
    'bm_amulspd1': "Hunter's Amulet of Speed",
    'bm_amulstr1': "Hunter's Amulet of Strength",
    "helseth's collar": "Helseth's Collar",
    'amulet of health': 'Amulet of Health',
    'amulet of stamina': 'Amulet of Stamina',
    'amulet of rest': 'Amulet of Rest',
    'amulet of shield': 'Amulet of Shield',
    'amulet of spell absorption': 'Amulet of Spell Absorption',
    'amulet of mighty blows': 'Amulet of Mighty Blows',
    "amulet of balyna's antidote": "Amulet of Balyna's Antidote",
    "amulet of balyna's soothing bal": "Amulet of Balyna's Soothing Balm",
    'balm amulet': 'Balm Amulet',
    'amulet of slowfalling': 'Amulet of Slowfalling',
    'flameguard robe': 'Flameguard Robe',
    'frostguard robe': 'Frostguard Robe',
    'shockguard robe': 'Shockguard Robe',
    'poisonguard robe': 'Poisonguard Robe',
    'magickguard robe': 'Magickguard Robe',
    'flameeater robe': 'Flameeater Robe',
    'frosteater robe': 'Frosteater Robe',
    'shockeater robe': 'Shockeater Robe',
    'poisoneater robe': 'Poisoneater Robe',
    'hortatorrobe': 'Robe of the Hortator',
    "veloth's robe": "Veloth's Robe",
    'robe of st roris': 'Robe of St. Roris',
    'extravagant_robe_01_red': 'Redas Robe of Deeds',
    'robe of burdens': 'Robe of Burdens',
    'robe of trials': 'Robe of Trials',
    'weeping robe': 'Weeping Robe',
    "adusamsi's_robe": "Adusamsi's Robe",
    'robe_of_erur_dan': 'Robe of Erur-Dan the Wise',
    'extravagant_robe_02_elanande': "Elanande's Robe",
    'hort_ledd_robe_unique': 'Robe of Hort-Ledd',
    'flamemirror robe': 'Flamemirror Robe',
    'frostmirror robe': 'Frostmirror Robe',
    'shockmirror robe': 'Shockmirror Robe',
    'poisonmirror robe': 'Poisonmirror Robe',
    "exquisite_robe_drake's pride": "Robe of the Drake's Pride",
    'mantle of woe': 'Mantle of Woe',
    'bm_nordic01_robe_whitewalk': 'Whitewalker',
    'robe_lich_unique': 'Robe of the Lich',
    'robe_lich_unique_x': 'Robe of the Lich',
    'belt of free action': 'Belt of Free Action',
    'belt of jack of trades': 'Belt of Jack of Trades',
    'belt of northern knuck knuck': 'Belt of Northern Knuck Knuck',
    'bone guard belt': 'Bone Guard Belt',
    "founder's belt": "Founder's Belt",
    'linus_iulus_stendarran_belt': 'Linus Iulus Stendarran Belt',
    'scamp slinker belt': 'Scamp Slinker Belt',
    'seizing': 'Seizing of the Erabenimsun',
    'stendarran belt': 'Stendarran Belt',
    'artifact_belt_of_heartfire': 'Belt of Heartfire',
    'belt of heartfire': 'Belt of Heartfire',
    'extravagant_belt_hf': 'Belt of Heartfire',
    "belt of balyna's soothing balm": "Belt of Balyna's Soothing Balm",
    'life belt': 'Life Belt',
    'hearth belt': 'Hearth Belt',
    'belt_goval': 'Ralen Family Belt',
    'peakstar_belt_unique': 'Embroidered Belt',
    "watcher's belt": "Watcher's Belt",
    "father's belt": "Father's Belt",
    'belt of the armor of god': 'Belt of the Armor of God',
    "malipu_ataman's_belt": "Malipu-Ataman's Belt",
    'belt of charisma': 'Belt of Charisma',
    'belt of feet of notorgo': 'Belt of the Feet of Notorgo',
    'belt of fortitude': 'Belt of Fortitude',
    'belt of iron will': 'Belt of Iron Will',
    'belt of nimbleness': 'Belt of Nimbleness',
    'belt of wisdom': 'Belt of Wisdom',
    "bugharz's belt": "Bugharz's Belt",
    "herder's belt": "Herder's Belt",
    'khan belt': 'Khan Belt',
    'hortatorbelt': 'Belt of the Hortator',
    'first barrier belt': 'First Barrier Belt',
    'second barrier belt': 'Second Barrier Belt',
    'third barrier belt': 'Third Barrier Belt',
    'brawlers_belt': "Brawler's Belt",
    "hunter's belt": "Hunter's Belt",
    'champion belt': 'Champion Belt',
    'feather belt': 'Feather Belt',
    'blood belt': 'Blood Belt',
    'belt of vigor': 'Belt of Vigor',
    "belt of orc's strength": "Belt of Orc's Strength",
    'caius_shirt': "Caius' Black Shirt",
    'expensive_shirt_hair': 'Hair Shirt of Saint Aralor',
    'maras_blouse': "Mara's Blouse",
    'restoration_shirt': 'Shirt of Restoration',
    'zenithar_frock': "Zenithar's Frock",
    'caius_pants': "Caius' Black Pants",
    'peakstar_pants_unique': 'Travel-Stained Pants',
    'tailored_trousers': 'Tailored Trousers',
    'maras_skirt': "Mara's Skirt",
    'sarandas_shoes_2': 'Extravagant Shoes',
    'shoes of st. rilms': 'Shoes of St. Rilms',
    'shoes_of_conviction': 'Shoes of Conviction',
    "zenithar's_wiles": "Zenithar's Wiles",
    'katana_goldbrand_unique': 'Goldbrand',
    'katana_bluebrand_unique': 'Eltonbrand',
    "mehrunes'_razor_unique": "Mehrunes' Razor",
    'mace of molag bal_unique': 'Mace of Molag Bal',
    'daedric_scourge_unique': 'Scourge',
    'claymore_chrysamere_unique': 'Chrysamere',
    'banhammer_unique': 'Banhammer',
    'claymore_iceblade_unique': 'Ice Blade of the Monarch',
    'cloudcleaver_unique': 'Cloudcleaver',
    'dagger_fang_unique': 'Fang of Haynekhtnamet',
    'dwarven war axe_redas': "Redas' Axe",
    'stormkiss': 'Stormkiss',
    'daunting mace': 'Daunting Mace',
    'spirit-eater': 'Spirit-Eater',
    "mephala's teacher": "Mephala's Teacher",
    'battle axe of wounds': 'Battle Axe of Wounds',
    'gavel of the ordinator': 'Gavel of the Ordinator',
    'sword of white woe': 'Sword of White Woe',
    'warhammer of wounds': 'Warhammer of Wounds',
    'spear_of_light': 'Spear of Light',
    'steel blade of heaven': 'Steel Blade of Heaven',
    "saint's black sword": "Saint's Black Sword",
    'water spear': 'Water Spear',
    'iron viperaxe': 'Iron Viperaxe',
    'iron viperblade': 'Iron Viperblade',
    'iron vipercleaver': 'Iron Vipercleaver',
    'iron vipermauler': 'Iron Vipermauler',
    'steel poisonsword': 'Steel Poisonsword',
    'war axe of wounds': 'War Axe of Wounds',
    'glass netch dagger': 'Glass Netch Dagger',
    'imperial netch blade': 'Imperial Netch Blade',
    'iron spider dagger': 'Iron Spider Dagger',
    'steel spider blade': 'Steel Spider Blade',
    'steel jinkblade of the aegis': 'Steel Jinkblade of the Aegis',
    'merisan club': 'Merisan Club',
    'steel broadsword of hewing': 'Steel Broadsword of Hewing',
    'steel claymore of hewing': 'Steel Claymore of Hewing',
    'steel dagger of swiftblade': 'Steel Dagger of Swiftblade',
    'steel spear of impaling thrust': 'Steel Spear of Impaling Thrust',
    'steel war axe of deep biting': 'Steel War Axe of Deep Biting',
    'steel warhammer of smiting': 'Steel Warhammer of Smiting',
    'demon tanto': 'Demon Tanto',
    'devil tanto': 'Devil Tanto',
    'devil_tanto_tgamg': "Anarenen's Devil Tanto",
    'fiend tanto': 'Fiend Tanto',
    'demon katana': 'Demon Katana',
    'devil katana': 'Devil Katana',
    'fiend katana': 'Fiend Katana',
    'demon mace': 'Demon Mace',
    'devil spear': 'Devil Spear',
    'fiend spear': 'Fiend Spear',
    'fiend spear_dae_cursed': 'Fiend Spear',
    'fiend battle axe': 'Fiend Battle Axe',
    'bonebiter_bow_unique': "Bonebiter Bow of Sul-Senipul",
    'ebony_bow_auriel': "Auriel's Bow",
    'shortbow of sanguine sureflight': 'Shortbow of Sanguine Sureflight',
    'bipolar blade': 'Bipolar Blade', 'bipolar blade_x': 'Bipolar Blade',
    'bm frostgore': 'Frostgore', 'daedric_crescent_unique': 'Daedric Crescent',
    'nerevarblade_01_flame': 'Trueflame',
    'sword of almalexia': 'Hopesfire',
    'bm_mace_aevar_uni': 'Mace of Aevar Stone-Singer',
    'daedric warhammer_ttgd': "Veloth's Judgement", 'cleaverstfelms': 'Cleaver of St. Felms',
    'glass claymore_magebane': 'Magebane', 'warhammer_crusher_unique': 'Skull Crusher',
    'longsword_umbra_unique': 'Umbra', 'stendar_hammer_unique': "Stendarr's Hammer",
    'spear_mercy_unique': 'Spear of Bitter Mercy', 'we_shimsil': 'Shimsil',
    'we_illkurok': 'Illkurok', 'we_stormforge': 'Stormforge',
    'conoon_chodala_axe_unique': "Conoon Chodala's Axe",
    "airan_ahhe's_spirit_spear_uniq": "Airan-Ahhe's Spirit Spear",
    'widowmaker_unique': 'Widowmaker', 'we_temreki': 'Temreki, Shackler of Souls',
    'daedric dagger_mtas': 'Black Hands Dagger', 'ane_teria_mace_unique': "Ane Teria's Mace",
    'lightofday_unique': 'Light of Day', 'bm_nordic_silver_lgswd_bloodska': 'Bloodskal',
    'bm_saber_seasplitter': 'Seasplitter', "king's_oath": "King's Oath",
    "king's_oath_pc": "King's Oath", 'glass dagger_symmachus_unique': 'Dagger of Symmachus',
    'ebony spear_blessed_unique': 'Blessed Spear', 'fury': 'Fury', 'greed': 'Greed',
    'war_axe_airan_ammu': 'War Axe of Airan Ammu', 'bm_hunter_battleaxe_unique': 'Nordic Silver Battleaxe',
    'sunder': 'Sunder', 'keening': 'Keening', 'fork_horripilation_unique': 'Fork of Horripilation',
    'solvistapp': 'Solvistapp', 'claymore_agustas': 'Sword of Agustas',
    'wind of ahaz': 'Wind of Ahaz', 'clutterbane': 'Clutterbane', 'racerbeak': 'Racerbeak',
    "karpal's friend": "Karpal's Friend", 'dagoth dagger': 'Dagoth Dagger',
    'adamantium_shortsword_db': 'Adamantium Jinkblade of Wounds', 'bm_ebonylongsword_s': 'Shadowsting',
    'bm ice longsword_fg_unique': 'Stalhrim Longsword of Flame', 'ebony scimitar_her': 'Her Ebony Scimitar',
    'ebony shortsword_soscean': "Soscean's Shortsword", 'ebony war axe_elanande': "Elanande's War Axe",
    'dwarven mace_salandas': "Suldreni's Mace", 'imperial shortsword severio': "Severia's Imperial Shortsword",
    'bm nordic silver longsword_cft': 'Clanbringer', 'silver spear_uvenim': 'Silver Spear',
    'bm reaver battle axe': 'Blood Axe', 'bm winterwound dagger': 'Winterwound Dagger',
    'dagger of judgement': 'Dagger of Judgement', 'dwe_jinksword_curse_unique': 'Flawed Dwemer Jinksword',
    'ebony spear_hrce_unique': 'Ebony Spear', 'erur_dan_spear_unique': "Erud-Dan's Spear",
    'silver dagger_hanin cursed': 'Ancient Silver Dagger', 'daedric dagger_bar': 'Daedric Dagger',
    'bm nordic_longsword_tracker': 'Nordic Silver Longsword', 'bm nordic silver axe_spurius': 'Nordic Axe of Paralysis',
    'bm nordic silver axe_ber': 'Berserker Silver Axe',
    'bm nordic silver battleaxe_ber': 'Berserker Silver Battleaxe',
    'bm nordic silver claymore_ber': 'Berserker Silver Claymore',
    'bm nordic silver longsword_ber': 'Berserker Silver Longsword',
    'daedric dagger_soultrap': 'Soul Drinker', 'dwarven axe_soultrap': 'Dwemer Pneuma-Trap',
    'dwarven halberd_soultrap': "Bthuangth's Harvester", 'silver axe of paralysis': 'Silver Axe of Paralysis',
    'silver staff of paralysis': 'Silver Staff of Paralysis', 'silver sword of paralysis': 'Silver Sword of Paralysis',
    'bm_ebony_staff_necro': 'Staff of Carnal Channeling', 'lucky_break': "Haakon's Lucky Break",
    "boethiah's walking stick": "Boethiah's Walking Stick", 'crosierstllothis': 'Crosier of St. Llothis',
    'divine judgement silver staff': 'Silver Staff of Divine Judgement',
    'ebony staff caper': "Felen's Ebony Staff", "ebony wizard's staff": "Wizard's Staff",
    'ebony_staff_tges': "Marion's Staff", 'ebony_staff_trebonius': "Trebonius' Staff",
    'herder_crook': "Herder's Crook", 'light staff': 'Light Staff', 'peacemaker': 'Peacemaker',
    'silver staff of hunger': 'Silver Staff of Hunger', 'silver staff of reckoning': 'Silver Staff of Reckoning',
    'silver_staff_dawn_uniq': 'Silver Staff', 'staff of the forefathers': 'Staff of the Forefathers',
    'staff_of_llevule': "Llevule's Staff", 'steel staff of the ancestors': 'Steel Staff of the Ancestors',
    'steelstaffancestors_ttsa': 'Staff of Ancestral Wisdom', 'we_hellfirestaff': 'Hellfire Staff',
    'wooden staff of divine': 'Wooden Staff of Divine Judgement',
}
for material in ('wooden', 'steel', 'silver'):
    for family in ('war', 'peace', 'shaming', 'chastening', 'divine judgement'):
        EN_NAMES.setdefault(f'{material} staff of {family}', f'{material.title()} Staff of {family.title()}')
for rid in (
    'cruel viperblade', 'cruel vipersword', 'dire viperblade', 'dire vipersword',
    'dwemer jinksword', 'glass jinkblade', 'glass poisonsword',
    'iron viperskewer', 'iron viperslayer', 'iron vipersword', 'last wish',
    'silver viperaxe', 'silver viperblade', 'silver viperskewer', 'silver viperslayer', 'silver vipersword',
    'spiderbite', 'steel jinkblade', 'steel jinksword', 'steel viperaxe', 'steel viperblade',
    'steel vipercleaver', 'steel vipermace', 'steel vipermauler', 'steel viperscythe',
    'steel viperskewer', 'steel viperslayer', 'steel vipersword', 'wild viperblade', 'wild vipersword',
):
    EN_NAMES.setdefault(rid, rid.title())


ELEMENTAL_EFFECT_IDS = {'firedamage': 14, 'shockdamage': 15, 'frostdamage': 16}
NATIVE_ENCHANTMENT_TYPES = {'on_strike': 1, 'on_use': 2}
# Immutable source facts for the separately owned held-channel weapon. These
# authenticate the original master record, not gameplay/channel balance.
WATER_SPEAR_SOURCE = {'sourceEnchantmentId': "vivec's kiss_en", 'sourceEffectIds': [0],
                      'sourceEffectRanges': [0], 'sourceCastType': 'on_strike', 'sourceWeaponType': 6}


def read_config(root=ROOT):
    with tempfile.TemporaryDirectory(prefix='requiem-staff-records-') as temp:
        output = Path(temp) / 'staffs.tsv'
        elemental_output = Path(temp) / 'elemental.tsv'
        standard_output = Path(temp) / 'standard.tsv'
        original_output = Path(temp) / 'original.tsv'
        reviewed_output = Path(temp) / 'reviewed.tsv'
        staff_output = Path(temp) / 'staff-sources.tsv'
        projectile_output = Path(temp) / 'projectiles.tsv'
        script = Path(temp) / 'staffs.lua'
        script.write_text('local c=dofile(%s)\nlocal f=assert(io.open(%s,"w"))\n'
                          'local a=assert(io.open(%s,"w"))\n'
                          'local staffs={};for _,s in ipairs(c.staffTest.roster)do staffs[#staffs+1]=s end\n'
                          'for _,key in ipairs({"fleshChannel","luckyBreak"})do local s=c.staffTest[key];if s then staffs[#staffs+1]=s end end\n'
                          'for _,s in ipairs(staffs) do\n'
                          ' f:write(s.recordId,"\\t",s.enchantmentId,"\\t\\n")\n'
                          ' if s.sourceENDTHex then a:write(s.recordId,"\\t",s.enchantmentId,"\\t",s.sourceEnchantmentId,"\\t",s.sourceENDTHex,"\\t",table.concat(s.sourceEffectBytesHex,","),"\\t",s.sourceWeaponType,"\\t",s.sourceFile,"\\t",s.sourceEnchantmentFile,"\\n")end\n'
                          'end\na:close()\n'
                          'local ch=c.staffTest.chrysamere;if ch then f:write(ch.recordId,"\\t",ch.enchantmentId,"\\t\\n") end\n'
                          'local water=c.staffTest.waterSpear;if water then f:write(water.recordId,"\\t",water.enchantmentId,"\\t\\n") end\n'
                          'for _,key in ipairs({"auriel","bonebiter"}) do local a=c.enchantingMvp.bowOnStrike[key];f:write(a.recordId,"\\t",a.enchantmentId,"\\t\\n") end\n'
                          'local weapons=assert(c.enchantingMvp.weaponOnStrike)\n'
                          'local keys={};for key in pairs(weapons) do keys[#keys+1]=key end;table.sort(keys)\n'
                          'for _,key in ipairs(keys) do local w=weapons[key];f:write(w.recordId,"\\t",w.enchantmentId,"\\t\\n") end\n'
                          'local s=assert(c.combat.rangedHandling.sanguineBow)\n'
                          'f:write(s.recordId,"\\t",s.enchantmentId,"\\t",s.templateId,"\\n")\n'
                          'for _,b in ipairs(c.staffTest.boundWeaponItems or {}) do f:write(b.recordId,"\\t",b.enchantmentId,"\\t\\n") end\n'
                          'local e=assert(io.open(%s,"w"))\n'
                          'for _,p in ipairs((c.enchantingMvp.elementalMelee or {}).profiles or {}) do\n'
                          ' f:write(p.recordId,"\\t",p.enchantmentId,"\\t\\n")\n'
                          ' e:write(p.recordId,"\\t",p.sourceEnchantmentId,"\\t",p.element,"\\n")\n'
                          'end\n'
                          'local n=assert(io.open(%s,"w"))\n'
                          'for _,family in ipairs({"standardMelee","constantMelee"}) do\n'
                          'for _,p in ipairs((c.enchantingMvp[family] or {}).profiles or {}) do\n'
                          ' f:write(p.recordId,"\\t",p.enchantmentId,"\\t\\n")\n'
                          ' n:write(p.recordId,"\\t",p.sourceEnchantmentId,"\\t",table.concat(p.sourceEffectIds,","),"\\t",p.sourceCastType or "","\\t",table.concat(p.sourceEffectRanges or {},","),"\\t",table.concat(p.sourceSkillIds or {},","),"\\n")\n'
                          'end\nend\n'
                          'local o=assert(io.open(%s,"w"))\n'
                          'for _,p in ipairs((c.enchantingMvp.remainingMeleeOnStrike or {}).profiles or {}) do\n'
                          ' f:write(p.recordId,"\\t",p.enchantmentId,"\\t\\n")\n'
                          ' o:write(p.recordId,"\\t",p.sourceEnchantmentId,"\\t",p.sourceENDTHex,"\\t",table.concat(p.sourceEffectBytesHex,","),"\\t",p.sourceWeaponType,"\\t",p.sourceFile,"\\t",p.sourceEnchantmentFile,"\\n")\n'
                          'end\n'
                          'local u=assert(io.open(%s,"w"))\n'
                          'for _,p in ipairs((c.enchantingMvp.reviewedUniqueMelee or {}).profiles or {}) do\n'
                          ' u:write(p.recordId,"\\t",p.enchantmentId,"\\t",p.sourceEnchantmentId,"\\t",p.sourceENDTHex,"\\t",table.concat(p.sourceEffectBytesHex,","),"\\t",p.sourceWeaponType,"\\t",p.sourceFile,"\\t",p.sourceEnchantmentFile,"\\t",p.weight or "","\\n")\n'
                          'end\n'
                          'local pfile=assert(io.open(%s,"w"))\n'
                          'for _,p in ipairs((c.enchantingMvp.projectileEnchantments or {}).profiles or {})do\n'
                          ' f:write(p.recordId,"\\t",p.enchantmentId,"\\t\\n")\n'
                          ' pfile:write(p.recordId,"\\t",p.enchantmentId,"\\t",p.sourceEnchantmentId,"\\t",p.sourceENDTHex,"\\t",table.concat(p.sourceEffectBytesHex,","),"\\t",p.sourceWeaponType,"\\t",p.sourceFile,"\\t",p.sourceEnchantmentFile,"\\t",p.element,"\\t",p.englishName,"\\n")\n'
                          'end\npfile:close();f:close();e:close();n:close();o:close();u:close()\n'
                          % (json.dumps(str(root / 'scripts/Requiem/balance_config.lua')), json.dumps(str(output)),
                             json.dumps(str(staff_output)),
                             json.dumps(str(elemental_output)), json.dumps(str(standard_output)),
                             json.dumps(str(original_output)), json.dumps(str(reviewed_output)),
                             json.dumps(str(projectile_output))))
        exe = shutil.which('luajit')
        if exe:
            subprocess.run([exe, str(script)], check=True)
        else:
            library_runner()(script, True)
        rows = [line.split('\t') for line in output.read_text().splitlines()]
        elemental_rows = [line.split('\t') for line in elemental_output.read_text().splitlines()]
        standard_rows = [line.split('\t') for line in standard_output.read_text().splitlines()]
        original_rows = [line.split('\t') for line in original_output.read_text().splitlines()]
        reviewed_rows = [line.split('\t') for line in reviewed_output.read_text().splitlines()]
        staff_rows = [line.split('\t') for line in staff_output.read_text().splitlines()]
        projectile_rows = [line.split('\t') for line in projectile_output.read_text().splitlines()]
    result = {rid: enchant for rid, enchant, _ in rows}
    visuals = {rid: template for rid, _, template in rows if template}
    if len(result) != len(rows) or len(set(result.values())) != len(result):
        raise ValueError('Duplicate staff or ENCH assignment')
    if set(visuals) != {'shortbow of sanguine sureflight'}:
        raise ValueError('Unexpected bow visual override')
    elemental_profiles = {rid: {'sourceEnchantmentId': enchant, 'element': element}
                          for rid, enchant, element in elemental_rows}
    for rid, profile in elemental_profiles.items():
        if profile['element'] not in ELEMENTAL_EFFECT_IDS:
            raise ValueError(f'Unknown native elemental effect: {rid}')
        if not result[rid].startswith('requiem_elem_') or result[rid] == profile['sourceEnchantmentId']:
            raise ValueError(f'Expected private elemental ENCH: {rid}')
        EN_NAMES.setdefault(rid, rid.title())
    standard_profiles = {rid: {'sourceEnchantmentId': enchant,
                              'sourceEffectIds': [int(value) for value in effects.split(',') if value],
                              **({'sourceCastType': cast_type} if cast_type else {}),
                              **({'sourceEffectRanges': [int(value) for value in ranges.split(',')]}
                                 if ranges else {}),
                              **({'sourceSkillIds': [int(value) for value in skills.split(',')]}
                                 if skills else {})}
                         for rid, enchant, effects, cast_type, ranges, skills in standard_rows}
    for rid, profile in standard_profiles.items():
        if not profile['sourceEffectIds']:
            raise ValueError(f'Missing standard melee source effects: {rid}')
        if profile.get('sourceCastType') is not None and profile['sourceCastType'] not in NATIVE_ENCHANTMENT_TYPES:
            raise ValueError(f'Unknown original standard melee cast type: {rid}')
        if 'sourceEffectRanges' in profile and (
                len(profile['sourceEffectRanges']) != len(profile['sourceEffectIds']) or
                any(value not in (0, 1, 2) for value in profile['sourceEffectRanges'])):
            raise ValueError(f'Invalid original standard melee effect ranges: {rid}')
        if 'sourceSkillIds' in profile and (
                len(profile['sourceSkillIds']) != len(profile['sourceEffectIds']) or
                any(not -1 <= value <= 26 for value in profile['sourceSkillIds'])):
            raise ValueError(f'Invalid original standard melee skill IDs: {rid}')
        if not result[rid].startswith('requiem_std_') or result[rid] == profile['sourceEnchantmentId']:
            raise ValueError(f'Expected private standard melee ENCH: {rid}')
        if rid not in EN_NAMES:
            raise ValueError(f'Missing English standard melee name: {rid}')
    names_path = root / 'tools/melee_handling_english_names.json'
    original_names = json.loads(names_path.read_text()) if original_rows and names_path.exists() else {}
    for rid, enchant, endt, effects, weapon_type, source_file, enchant_file in original_rows:
        if rid in standard_profiles:
            raise ValueError(f'Duplicate original contact source: {rid}')
        if not result[rid].startswith('requiem_contact_') or result[rid] == enchant:
            raise ValueError(f'Expected private original melee ENCH: {rid}')
        endt_bytes = bytes.fromhex(endt)
        effect_bytes = [bytes.fromhex(value) for value in effects.split(',')]
        if len(endt_bytes) != 16 or struct.unpack_from('<i', endt_bytes)[0] != 1 or not effect_bytes or any(
                len(value) != 24 for value in effect_bytes):
            raise ValueError(f'Invalid original contact payload facts: {rid}')
        if not 0 <= int(weapon_type) <= 8 or source_file not in ('Morrowind.esm', 'Tribunal.esm', 'Bloodmoon.esm') or enchant_file not in ('Morrowind.esm', 'Tribunal.esm', 'Bloodmoon.esm'):
            raise ValueError(f'Invalid original contact source file/type: {rid}')
        standard_profiles[rid] = {'family': 'original', 'sourceEnchantmentId': enchant,
                                 'sourceENDTHex': endt, 'sourceEffectBytesHex': effects.split(','),
                                 'sourceWeaponType': int(weapon_type), 'sourceFile': source_file,
                                 'sourceEnchantmentFile': enchant_file}
        if rid in original_names:
            EN_NAMES.setdefault(rid, original_names[rid])
        if rid not in EN_NAMES:
            raise ValueError(f'Missing English original contact name: {rid}')
    reviewed_ids = set()
    for rid, private, enchant, endt, effects, weapon_type, source_file, enchant_file, weight in reviewed_rows:
        if rid in reviewed_ids or private in result.values() or not private.startswith('requiem_unique_'):
            raise ValueError(f'Duplicate/invalid reviewed unique assignment: {rid}')
        reviewed_ids.add(rid)
        endt_bytes = bytes.fromhex(endt)
        effect_bytes = [bytes.fromhex(value) for value in effects.split(',')]
        if len(endt_bytes) != 16 or not effect_bytes or any(len(value) != 24 for value in effect_bytes):
            raise ValueError(f'Invalid reviewed unique source facts: {rid}')
        profile = {'family': 'reviewed', 'sourceEnchantmentId': enchant,
                   'sourceENDTHex': endt, 'sourceEffectBytesHex': effects.split(','),
                   'sourceWeaponType': int(weapon_type), 'sourceFile': source_file,
                   'sourceEnchantmentFile': enchant_file}
        previous = standard_profiles.get(rid)
        if previous and {key: value for key, value in previous.items() if key != 'family'} != {
                key: value for key, value in profile.items() if key != 'family'}:
            raise ValueError(f'Reviewed unique source disagrees with original manifest: {rid}')
        if not 0 <= profile['sourceWeaponType'] <= 8 or source_file not in (
                'Morrowind.esm', 'Tribunal.esm', 'Bloodmoon.esm') or enchant_file not in (
                'Morrowind.esm', 'Tribunal.esm', 'Bloodmoon.esm'):
            raise ValueError(f'Invalid reviewed unique source type/file: {rid}')
        if weight:
            profile['nativeWeight'] = float(weight)
            if not profile['nativeWeight'] > 0:
                raise ValueError(f'Invalid reviewed unique weight: {rid}')
        if rid not in EN_NAMES:
            raise ValueError(f'Missing English reviewed unique name: {rid}')
        result[rid] = private
        standard_profiles[rid] = profile
    for rid, private, enchant, endt, effects, weapon_type, source_file, enchant_file in staff_rows:
        if rid in standard_profiles or rid in elemental_profiles or result.get(rid) != private or private == enchant:
            raise ValueError(f'Duplicate/invalid authenticated staff assignment: {rid}')
        endt_bytes = bytes.fromhex(endt)
        effect_bytes = [bytes.fromhex(value) for value in effects.split(',')]
        if (len(endt_bytes) != 16 or struct.unpack_from('<i', endt_bytes)[0] != 2
                or not effect_bytes or any(len(value) != 24 for value in effect_bytes)):
            raise ValueError(f'Invalid authenticated staff source facts: {rid}')
        if int(weapon_type) != 5 or source_file not in (
                'Morrowind.esm', 'Tribunal.esm', 'Bloodmoon.esm') or enchant_file not in (
                'Morrowind.esm', 'Tribunal.esm', 'Bloodmoon.esm'):
            raise ValueError(f'Invalid authenticated staff source type/file: {rid}')
        if rid not in EN_NAMES:
            raise ValueError(f'Missing English authenticated staff name: {rid}')
        standard_profiles[rid] = {'family': 'staff', 'sourceEnchantmentId': enchant,
                                 'sourceENDTHex': endt, 'sourceEffectBytesHex': effects.split(','),
                                 'sourceWeaponType': int(weapon_type), 'sourceFile': source_file,
                                 'sourceEnchantmentFile': enchant_file}
    for rid, private, enchant, endt, effects, weapon_type, source_file, enchant_file, element, english in projectile_rows:
        if (rid in standard_profiles or rid in elemental_profiles or result.get(rid) != private
                or not private.startswith('requiem_proj_') or private == enchant):
            raise ValueError(f'Duplicate/invalid projectile assignment: {rid}')
        endt_bytes = bytes.fromhex(endt)
        effect_bytes = [bytes.fromhex(value) for value in effects.split(',')]
        if (len(endt_bytes) != 16 or struct.unpack_from('<i', endt_bytes)[0] != 1
                or not effect_bytes or any(len(value) != 24 for value in effect_bytes)):
            raise ValueError(f'Invalid projectile source facts: {rid}')
        if int(weapon_type) not in (11, 12, 13) or source_file not in (
                'Morrowind.esm', 'Tribunal.esm', 'Bloodmoon.esm') or enchant_file not in (
                'Morrowind.esm', 'Tribunal.esm', 'Bloodmoon.esm'):
            raise ValueError(f'Invalid projectile source type/file: {rid}')
        if element not in ELEMENTAL_EFFECT_IDS or not english or not english.isascii() or '\0' in english:
            raise ValueError(f'Invalid projectile effect/name: {rid}')
        EN_NAMES[rid] = english
        standard_profiles[rid] = {'family': 'projectile', 'sourceEnchantmentId': enchant,
                                 'sourceENDTHex': endt, 'sourceEffectBytesHex': effects.split(','),
                                 'sourceWeaponType': int(weapon_type), 'sourceFile': source_file,
                                 'sourceEnchantmentFile': enchant_file, 'element': element}
    return result, visuals, elemental_profiles, standard_profiles


def build_config(root=ROOT):
    # Preserve the existing assignment/visual API used by earlier builders/tests.
    return read_config(root)[:2]


def validate_elemental_sources(source, enchantments, profiles):
    """Authenticate explicit profiles against immutable original source records."""
    for rid, profile in profiles.items():
        record = source.get(rid)
        if record is None or record.kind != b'WEAP':
            raise ValueError(f'Missing elemental source weapon: {rid}')
        if record.flags & 0x20 or any(tag == 'DELE' for tag, _ in record.fields):
            raise ValueError(f'Deleted elemental source weapon: {rid}')
        weapon_type = struct.unpack_from('<H', one(record.fields, 'WPDT', 32), 8)[0]
        if not 0 <= weapon_type <= 8 or weapon_type == 5:
            raise ValueError(f'Not an approved elemental melee type: {rid}')
        source_enchant = one(record.fields, 'ENAM').rstrip(b'\0').decode('ascii').lower()
        if source_enchant != profile['sourceEnchantmentId'].lower():
            raise ValueError(f'Elemental source ENCH mismatch: {rid}')
        enchant = enchantments.get(source_enchant)
        if enchant is None or enchant.flags & 0x20 or any(tag == 'DELE' for tag, _ in enchant.fields):
            raise ValueError(f'Missing/deleted original elemental ENCH: {rid}')
        native_type = struct.unpack('<4i', one(enchant.fields, 'ENDT', 16))[0]
        effects = [value for tag, value in enchant.fields if tag == 'ENAM']
        if native_type not in (1, 2) or len(effects) != 1 or len(effects[0]) != 24:
            raise ValueError(f'Not a single native elemental weapon payload: {rid}')
        effect = struct.unpack('<Hbb5i', effects[0])
        if effect[0] != ELEMENTAL_EFFECT_IDS[profile['element']] or effect[3] not in (1, 2):
            raise ValueError(f'Elemental source effect/range mismatch: {rid}')


def validate_standard_sources(source, enchantments, profiles):
    """Authenticate the explicitly reviewed non-elemental contact sources."""
    for rid, profile in profiles.items():
        record = source.get(rid)
        if record is None or record.kind != b'WEAP':
            raise ValueError(f'Missing standard melee source weapon: {rid}')
        if record.flags & 0x20 or any(tag == 'DELE' for tag, _ in record.fields):
            raise ValueError(f'Deleted standard melee source weapon: {rid}')
        weapon_type = struct.unpack_from('<H', one(record.fields, 'WPDT', 32), 8)[0]
        if not 0 <= weapon_type <= 8 or weapon_type == 5:
            raise ValueError(f'Not an approved standard melee type: {rid}')
        if profile.get('sourceWeaponType') is not None and weapon_type != profile['sourceWeaponType']:
            raise ValueError(f'Standard melee source weapon type mismatch: {rid}')
        source_enchant = one(record.fields, 'ENAM').rstrip(b'\0').decode('ascii').lower()
        if source_enchant != profile['sourceEnchantmentId'].lower():
            raise ValueError(f'Standard melee source ENCH mismatch: {rid}')
        enchant = enchantments.get(source_enchant)
        if enchant is None or enchant.flags & 0x20 or any(tag == 'DELE' for tag, _ in enchant.fields):
            raise ValueError(f'Missing/deleted original standard melee ENCH: {rid}')
        native_type = struct.unpack('<4i', one(enchant.fields, 'ENDT', 16))[0]
        expected_type = profile.get('sourceCastType')
        if expected_type is not None and native_type != NATIVE_ENCHANTMENT_TYPES.get(expected_type):
            raise ValueError(f'Standard melee source cast type mismatch: {rid}')
        effects = [value for tag, value in enchant.fields if tag == 'ENAM']
        if native_type not in (1, 2) or len(effects) != len(profile['sourceEffectIds']) or any(
                len(value) != 24 for value in effects):
            raise ValueError(f'Unexpected native standard melee payload: {rid}')
        effects = [struct.unpack('<Hbb5i', value) for value in effects]
        expected_ranges = profile.get('sourceEffectRanges')
        if expected_ranges is not None and [effect[3] for effect in effects] != expected_ranges:
            raise ValueError(f'Standard melee source effect ranges mismatch: {rid}')
        expected_skills = profile.get('sourceSkillIds', [-1] * len(effects))
        if [effect[0] for effect in effects] != profile['sourceEffectIds'] or [
                effect[1] for effect in effects] != expected_skills or any(
                effect[2] != -1 or effect[3] not in ((0, 1, 2) if expected_ranges is not None else (1, 2))
                for effect in effects):
            raise ValueError(f'Standard melee source effect/range mismatch: {rid}')


def validate_original_sources(source, enchantments, profiles, weapon_files, enchant_files):
    """Retain every original payload byte; enrollment alone changes transport."""
    for rid, profile in profiles.items():
        record = source.get(rid)
        if record is None or record.kind != b'WEAP' or record.flags & 0x20 or any(
                tag == 'DELE' for tag, _ in record.fields):
            raise ValueError(f'Missing/deleted original contact weapon: {rid}')
        if struct.unpack_from('<H', one(record.fields, 'WPDT', 32), 8)[0] != profile['sourceWeaponType']:
            raise ValueError(f'Original contact weapon type mismatch: {rid}')
        enchant_id = one(record.fields, 'ENAM').rstrip(b'\0').decode('ascii').lower()
        if enchant_id != profile['sourceEnchantmentId'].lower():
            raise ValueError(f'Original contact ENCH link mismatch: {rid}')
        enchant = enchantments.get(enchant_id)
        if enchant is None or enchant.flags & 0x20 or any(tag == 'DELE' for tag, _ in enchant.fields):
            raise ValueError(f'Missing/deleted original contact ENCH: {rid}')
        if one(enchant.fields, 'ENDT', 16) != bytes.fromhex(profile['sourceENDTHex']) or [
                value for tag, value in enchant.fields if tag == 'ENAM'] != [
                bytes.fromhex(value) for value in profile['sourceEffectBytesHex']]:
            raise ValueError(f'Original contact payload mismatch: {rid}')
        if weapon_files.get(rid) != profile['sourceFile'] or enchant_files.get(enchant_id) != profile['sourceEnchantmentFile']:
            raise ValueError(f'Original contact source winner mismatch: {rid}')


def read_source(path, assignments, visuals, elemental_profiles, standard_profiles=None):
    source, enchantments = {}, {}
    standard_profiles = standard_profiles or {}
    originals = {rid: profile for rid, profile in standard_profiles.items()
                 if profile.get('family') in ('original', 'reviewed', 'staff', 'projectile')}
    paths = [Path(path)]
    if originals:
        paths.extend(Path(path).with_name(name) for name in ('Tribunal.esm', 'Bloodmoon.esm'))
        if Path(path).name != 'Morrowind.esm' or any(not item.exists() for item in paths):
            raise ValueError('Original melee contact sources require all three official masters')
    weapon_files, enchant_files = {}, {}
    base_source, base_enchantments = {}, {}
    expected = set(assignments) | set(visuals.values())
    for path_index, source_path in enumerate(paths):
        seen = set()
        for index, record in enumerate(records(source_path)):
            if index == 0:
                if record.kind != b'TES3' or (path_index == 0 and any(tag == 'MAST' for tag, _ in record.fields)):
                    raise ValueError('Weapon builder source must start with the base Morrowind master')
                continue
            target = source if record.kind == b'WEAP' and record.rid in expected else (
                enchantments if record.kind == b'ENCH' else None)
            if target is not None:
                token = (record.kind, record.rid)
                if token in seen:
                    raise ValueError(f'Duplicate original source record: {record.rid}')
                seen.add(token)
                # Earlier reviewed profiles authenticate the exact base-game
                # source approved in their audit. Expansion overrides can
                # reuse shared ENCH IDs with different cast types. Only the
                # newly authenticated original/reviewed/staff/projectile families resolve
                # expansion winners with their exact source facts.
                if record.kind != b'WEAP' or path_index == 0 or record.rid in originals:
                    target[record.rid] = record
                (weapon_files if record.kind == b'WEAP' else enchant_files)[record.rid] = source_path.name
        if path_index == 0:
            base_source, base_enchantments = dict(source), dict(enchantments)
    missing = expected - set(source)
    if missing:
        raise ValueError('Missing source weapons: ' + ', '.join(sorted(missing)))
    validate_elemental_sources(base_source, base_enchantments, elemental_profiles)
    validate_standard_sources(base_source, base_enchantments, {rid: profile for rid, profile in standard_profiles.items() if rid not in originals})
    validate_original_sources(source, enchantments, originals, weapon_files, enchant_files)
    if 'water spear' in assignments:
        validate_standard_sources(base_source, base_enchantments, {'water spear': WATER_SPEAR_SOURCE})
    return source


def roster(root=ROOT):
    return build_config(root)[0]


def read_apparel_config(root=ROOT):
    with tempfile.TemporaryDirectory(prefix='requiem-apparel-records-') as temp:
        output = Path(temp) / 'apparel.tsv'
        script = Path(temp) / 'apparel.lua'
        script.write_text('local c=dofile(%s)\nlocal f=assert(io.open(%s,"w"))\n'
                          'for _,p in ipairs(c.enchantingMvp.unenchantedApparel.profiles) do\n'
                          ' f:write(p.recordId,"\\t",p.sourceClothingType,"\\t",p.sourceEnchantmentId,"\\t\\t",p.sourceFile or "","\\n")\n'
                          'end\n'
                          'for _,family in ipairs({"glovePassives","shoePassives","beltPassives","robePassives","amuletPassives","ringPassives"}) do\n'
                          ' for _,p in ipairs(c.enchantingMvp[family].profiles) do\n'
                          ' if p.sourceEnchantmentId~=p.enchantmentId then\n'
                          '  f:write(p.recordId,"\\t",p.sourceClothingType,"\\t",p.sourceEnchantmentId,"\\t",p.enchantmentId,"\\t",p.sourceFile or "","\\n")\n'
                          ' end\n end\nend\n'
                          'for _,p in ipairs(c.channelItems.profiles) do\n'
                          ' if p.sourceKind ~= "armor" then\n'
                          '  f:write(p.recordId,"\\t",p.sourceClothingType,"\\t",p.sourceEnchantmentId,"\\t",p.enchantmentId,"\\t",p.sourceFile or "","\\n")\n'
                          ' end\n'
                          'end\nf:close()\n'
                          % (json.dumps(str(root / 'scripts/Requiem/balance_config.lua')),
                             json.dumps(str(output))))
        exe = shutil.which('luajit')
        if exe:
            subprocess.run([exe, str(script)], check=True)
        else:
            library_runner()(script, True)
        rows = [line.split('\t') for line in output.read_text().splitlines()]
    result = {}
    for rid, clothing_type, enchantment, replacement, source_file in rows:
        allowed_types = (1, 3, 4, 5, 6, 8, 9) if replacement else (0, 1, 2, 7, 8)
        if rid in result or int(clothing_type) not in allowed_types or not enchantment:
            raise ValueError('Invalid reviewed apparel source: ' + rid)
        result[rid] = {'type': int(clothing_type), 'enchantment': enchantment}
        if replacement:
            result[rid]['replacement'] = replacement
        if source_file:
            if source_file not in ('Morrowind.esm', 'Tribunal.esm', 'Bloodmoon.esm'):
                raise ValueError('Unexpected reviewed apparel source file: ' + rid)
            result[rid]['sourceFile'] = source_file
    return result


def read_apparel_source(path, profiles):
    # Read only the exact reviewed official master for each item. In particular,
    # a DLC source must never silently fall back to a same-ID base-game record.
    sources = {}
    for rid, profile in profiles.items():
        source_file = profile.get('sourceFile')
        if source_file is not None and source_file not in ('Morrowind.esm', 'Tribunal.esm', 'Bloodmoon.esm'):
            raise ValueError('Unexpected reviewed apparel source file: ' + rid)
        source_path = path.with_name(source_file) if source_file else path
        sources.setdefault(source_path, {})[rid] = profile
    source = {}
    for source_path, expected in sources.items():
        for record in records(source_path):
            if record.kind != b'CLOT' or record.rid not in expected:
                continue
            rid = record.rid
            if rid in source:
                raise ValueError('Duplicate apparel source: ' + rid)
            profile = expected[rid]
            if record.flags & 0x20 or any(tag == 'DELE' for tag, _ in record.fields):
                raise ValueError('Deleted apparel source: ' + rid)
            clothing_type = struct.unpack('<i', one(record.fields, 'CTDT', 12)[:4])[0]
            enchantment = one(record.fields, 'ENAM').rstrip(b'\0').decode('ascii').lower()
            if clothing_type != profile['type'] or enchantment != profile['enchantment']:
                raise ValueError('Apparel source differs from reviewed evidence: ' + rid)
            source[rid] = record
    if set(source) != set(profiles):
        raise ValueError('Missing apparel sources: ' + ', '.join(sorted(set(profiles) - set(source))))
    return source


def read_shield_config(root=ROOT):
    """Read only the central reviewed ARMO family, never clothing enrollment."""
    profiles = read_passive_armor_config(root, 'shieldPassives', 8, 'shield')
    for rid, profile in profiles.items():
        if (not profile['replacement'].startswith('requiem_shield_')
                or profile['replacement'].lower() == profile['enchantment'].lower()):
            raise ValueError('Expected private reviewed shield ENCH: ' + rid)
    validate_shield_aliases({rid: profile['replacement'] for rid, profile in profiles.items()})
    return profiles


def read_boot_config(root=ROOT):
    """Read worn and declared Armor channel boots through the same native writer."""
    return read_passive_armor_config(root, 'bootPassives', 5, 'boot', require_source=True,
                                     include_armor_channels=True)


def read_greaves_config(root=ROOT):
    return read_passive_armor_config(root, 'greavesPassives', 4, 'greaves',
                                     distinct_links=True, require_source=True)


def read_gauntlet_config(root=ROOT):
    profiles = read_passive_armor_config(root, 'gauntletPassives', (6, 7, 9, 10), 'gauntlet',
                                         require_source=True)
    validate_gauntlet_aliases({rid: profile['replacement'] for rid, profile in profiles.items()})
    return profiles


def read_helmet_config(root=ROOT):
    profiles = read_passive_armor_config(root, 'helmetPassives', 0, 'helmet', require_source=True,
                                         include_armor_channels=True)
    for rid, profile in profiles.items():
        if (not profile['replacement'].startswith('requiem_helm_')
                or profile['replacement'].lower() == profile['enchantment'].lower()):
            raise ValueError('Expected private reviewed helmet ENCH: ' + rid)
    validate_helmet_aliases({rid: profile['replacement'] for rid, profile in profiles.items()})
    return profiles


def read_cuirass_config(root=ROOT):
    profiles = read_passive_armor_config(root, 'cuirassPassives', 1, 'cuirass',
                                         require_source=True)
    for rid, profile in profiles.items():
        if (not profile['replacement'].startswith('requiem_cuirass_')
                or profile['replacement'].lower() == profile['enchantment'].lower()):
            raise ValueError('Expected private reviewed cuirass ENCH: ' + rid)
    validate_cuirass_aliases({rid: profile['replacement'] for rid, profile in profiles.items()})
    return profiles


def read_helmet_names(root=ROOT):
    """Read only explicit bilingual FNAM changes on the reviewed helmet family."""
    with tempfile.TemporaryDirectory(prefix='requiem-helmet-names-') as temp:
        output = Path(temp) / 'names.tsv'
        script = Path(temp) / 'names.lua'
        script.write_text('local c=dofile(%s)\nlocal f=assert(io.open(%s,"w"))\n'
                          'for _,p in ipairs(assert(c.enchantingMvp.helmetPassives).profiles) do\n'
                          ' local names=p.nativeDisplayNames\n'
                          ' if names then\n'
                          '  assert(type(names)=="table" and type(names.ru)=="string" and type(names.en)=="string")\n'
                          '  for _,v in pairs(names)do assert(type(v)=="string" and not v:find("[\\t\\r\\n]"))end\n'
                          '  for k in pairs(names)do assert(k=="ru" or k=="en")end\n'
                          '  f:write(p.recordId,"\\t",names.ru,"\\t",names.en,"\\n")\n'
                          ' end\n'
                          'end\nf:close()\n'
                          % (json.dumps(str(root / 'scripts/Requiem/balance_config.lua')),
                             json.dumps(str(output))))
        exe = shutil.which('luajit')
        if exe:
            subprocess.run([exe, str(script)], check=True)
        else:
            library_runner()(script, True)
        names = {}
        for line in output.read_text().splitlines():
            rid, ru, en = line.split('\t')
            if rid in names:
                raise ValueError('Duplicate reviewed helmet rename: ' + rid)
            names[rid] = {'ru': ru, 'en': en}
    if set(names) - {'helm of wounding'}:
        raise ValueError('Unexpected reviewed helmet rename')
    return validate_apparel_names(names, read_helmet_config(root))


def validate_helmet_aliases(assignments):
    """Only the two reviewed original/museum artifact pairs share powers."""
    by_enchantment = {}
    for rid, enchantment in assignments.items():
        by_enchantment.setdefault(enchantment, set()).add(rid)
    for identities in by_enchantment.values():
        if len(identities) > 1 and identities not in (
                {'bloodworm_helm_unique', 'bloodworm_helm_unique_x'},
                {'helm_bearclaw_unique', 'helm_bearclaw_unique_x'}):
            raise ValueError('Unexpected shared helmet ENCH alias')


def validate_shield_aliases(assignments):
    """Two reviewed original/museum pairs share powers; all other shields differ."""
    approved = {
        'requiem_shield_eleidon_en': {'towershield_eleidon_unique', 'towershield_eleidon_unique_x'},
        'requiem_shield_spellbreaker_en': {'spell_breaker_unique', 'spell_breaker_unique_x'},
    }
    by_enchantment = {}
    for rid, enchantment in assignments.items():
        by_enchantment.setdefault(enchantment, set()).add(rid)
        if enchantment in approved and rid not in approved[enchantment]:
            raise ValueError('Borrowed artifact shield ENCH alias')
    for enchantment, identities in by_enchantment.items():
        if len(identities) > 1 and approved.get(enchantment) != identities:
            raise ValueError('Unexpected shared shield ENCH alias')


def validate_cuirass_aliases(assignments):
    """Only four exact original/museum artifact pairs may share their powers."""
    approved = {
        'requiem_cuirass_lords_en': {'lords_cuirass_unique', 'lords_cuirass_unique_x'},
        'requiem_cuirass_ebony_en': {'ebon_plate_cuirass_unique', 'ebon_plate_cuirass_unique_x'},
        'requiem_cuirass_savior_en': {'cuirass_savior_unique', 'cuirass_savior_unique_x'},
        'requiem_cuirass_dragon_en': {'dragonbone_cuirass_unique', 'dragonbone_cuirass_unique_x'},
    }
    by_enchantment = {}
    for rid, enchantment in assignments.items():
        by_enchantment.setdefault(enchantment, set()).add(rid)
        if enchantment in approved and rid not in approved[enchantment]:
            raise ValueError('Borrowed artifact cuirass ENCH alias')
    for enchantment, identities in by_enchantment.items():
        if len(identities) > 1 and approved.get(enchantment) != identities:
            raise ValueError('Unexpected shared cuirass ENCH alias')


def validate_gauntlet_aliases(assignments):
    """The two scripted Wraithguard forms are one explicitly reviewed power."""
    by_enchantment = {}
    for rid, enchantment in assignments.items():
        by_enchantment.setdefault(enchantment, set()).add(rid)
    for identities in by_enchantment.values():
        if len(identities) > 1 and identities != {'wraithguard', 'wraithguard_jury_rig'}:
            raise ValueError('Unexpected shared gauntlet ENCH alias')


def read_passive_armor_config(root, config_key, expected_type, family,
                              distinct_links=False, require_source=False,
                              include_armor_channels=False):
    allowed_types = (expected_type,) if isinstance(expected_type, int) else tuple(expected_type)
    with tempfile.TemporaryDirectory(prefix='requiem-' + family + '-records-') as temp:
        output = Path(temp) / 'armor.tsv'
        script = Path(temp) / 'armor.lua'
        script.write_text('local c=dofile(%s)\nlocal f=assert(io.open(%s,"w"))\n'
                          'for _,p in ipairs(assert(c.enchantingMvp.%s).profiles) do\n'
                          ' f:write(p.recordId,"\\t",p.sourceArmorType,"\\t",p.sourceEnchantmentId,"\\t",p.enchantmentId,"\\t",p.sourceFile or "","\\n")\n'
                          'end\n%s\nf:close()\n'
                          % (json.dumps(str(root / 'scripts/Requiem/balance_config.lua')),
                             json.dumps(str(output)), config_key,
                             ('for _,p in ipairs(c.channelItems.profiles) do\n'
                              ' if p.sourceKind == "armor" then\n'
                              '  assert(p.sourceType == p.sourceArmorType,"Armor channel type metadata mismatch")\n'
                              '  if %s then\n'
                              '  f:write(p.recordId,"\\t",p.sourceArmorType,"\\t",p.sourceEnchantmentId,"\\t",p.enchantmentId,"\\t",p.sourceFile or "","\\n")\n'
                              '  end\n'
                              ' end\nend' % ' or '.join('p.sourceArmorType == %d' % kind for kind in allowed_types)
                              if include_armor_channels else '')))
        exe = shutil.which('luajit')
        if exe:
            subprocess.run([exe, str(script)], check=True)
        else:
            library_runner()(script, True)
        rows = [line.split('\t') for line in output.read_text().splitlines()]
    result = {}
    for rid, armor_type, enchantment, replacement, source_file in rows:
        if (rid in result or int(armor_type) not in allowed_types or not enchantment or not replacement
                or rid != rid.strip().lower() or not rid
                or any(not value.isascii() or '\0' in value for value in (rid, enchantment, replacement))):
            raise ValueError('Invalid reviewed ' + family + ' source: ' + rid)
        if ((require_source or source_file)
                and source_file not in ('Morrowind.esm', 'Tribunal.esm', 'Bloodmoon.esm')):
            raise ValueError('Unexpected reviewed ' + family + ' source file: ' + rid)
        result[rid] = {'type': int(armor_type), 'enchantment': enchantment, 'replacement': replacement}
        if source_file:
            result[rid]['sourceFile'] = source_file
    if distinct_links and len({profile['replacement'] for profile in result.values()}) != len(result):
        raise ValueError('Reviewed ' + family + 's must use separate private ENCH links')
    return result


def read_shield_source(path, profiles):
    """Authenticate exact official ARMO identity/type/ENAM before enrollment."""
    return read_armor_source(path, profiles, (8,), 'shield')


def read_boot_source(path, profiles):
    return read_armor_source(path, profiles, (5,), 'boot')


def read_greaves_source(path, profiles):
    return read_armor_source(path, profiles, (4,), 'greaves')


def read_gauntlet_source(path, profiles):
    return read_armor_source(path, profiles, (6, 7, 9, 10), 'gauntlet')


def read_helmet_source(path, profiles):
    return read_armor_source(path, profiles, (0,), 'helmet')


def read_cuirass_source(path, profiles):
    return read_armor_source(path, profiles, (1,), 'cuirass')


def read_unenchanted_armor_config(root=ROOT):
    """Read approved armor ENAM removals from the existing central config."""
    with tempfile.TemporaryDirectory(prefix='requiem-unenchanted-armor-') as temp:
        output = Path(temp) / 'armor.tsv'
        script = Path(temp) / 'armor.lua'
        script.write_text('local c=dofile(%s)\nlocal f=assert(io.open(%s,"w"))\n'
                          'for _,p in ipairs(assert(c.enchantingMvp.unenchantedArmor).profiles) do\n'
                          ' f:write(p.recordId,"\\t",p.sourceArmorType,"\\t",p.sourceEnchantmentId,"\\t",p.sourceFile or "","\\n")\n'
                          'end\nf:close()\n'
                          % (json.dumps(str(root / 'scripts/Requiem/balance_config.lua')),
                             json.dumps(str(output))))
        exe = shutil.which('luajit')
        if exe:
            subprocess.run([exe, str(script)], check=True)
        else:
            library_runner()(script, True)
        rows = [line.split('\t') for line in output.read_text().splitlines()]
    result = {}
    for rid, armor_type, enchantment, source_file in rows:
        if (rid in result or int(armor_type) not in range(8) or not enchantment
                or rid != rid.strip().lower() or not rid
                or any(not value.isascii() or '\0' in value for value in (rid, enchantment))):
            raise ValueError('Invalid reviewed unenchanted armor source: ' + rid)
        if source_file not in ('Morrowind.esm', 'Tribunal.esm', 'Bloodmoon.esm'):
            raise ValueError('Unexpected reviewed unenchanted armor source file: ' + rid)
        result[rid] = {'type': int(armor_type), 'enchantment': enchantment.lower(),
                       'sourceFile': source_file}
    return result


def read_unenchanted_armor_source(path, profiles):
    return read_armor_source(path, profiles, range(8), 'unenchanted armor')


def read_armor_source(path, profiles, allowed_types, family):
    """Authenticate official armor for the same narrow ENAM-only writer."""
    sources = {}
    for rid, profile in profiles.items():
        if profile.get('type') not in allowed_types or not profile.get('enchantment'):
            raise ValueError('Invalid reviewed ' + family + ' source: ' + rid)
        source_file = profile.get('sourceFile')
        if source_file is not None and source_file not in ('Morrowind.esm', 'Tribunal.esm', 'Bloodmoon.esm'):
            raise ValueError('Unexpected reviewed ' + family + ' source file: ' + rid)
        source_path = path.with_name(source_file) if source_file else path
        sources.setdefault(source_path, {})[rid] = profile
    source = {}
    for source_path, expected in sources.items():
        for record in records(source_path):
            if record.kind != b'ARMO' or record.rid not in expected:
                continue
            rid = record.rid
            if rid in source:
                raise ValueError('Duplicate ' + family + ' source: ' + rid)
            if record.flags & 0x20 or any(tag == 'DELE' for tag, _ in record.fields):
                raise ValueError('Deleted ' + family + ' source: ' + rid)
            armor_type = struct.unpack_from('<i', one(record.fields, 'AODT', 24))[0]
            enchantment = one(record.fields, 'ENAM').rstrip(b'\0').decode('ascii').lower()
            if armor_type != expected[rid]['type'] or enchantment != expected[rid]['enchantment'].lower():
                raise ValueError(f'{family.title()} source differs from reviewed evidence: ' + rid)
            source[rid] = record
    if set(source) != set(profiles):
        raise ValueError('Missing ' + family + ' sources: ' + ', '.join(sorted(set(profiles) - set(source))))
    return source


def build_shield_overrides(original_records, shield_source, english=False, assignments=None):
    """Change only private shield ENAM; preserve existing Requiem armor fields."""
    assignments = assignments or {}
    if (set(assignments) != set(shield_source)
            or any(not isinstance(value, str) or not value.startswith('requiem_shield_')
                   or not value.isascii() or '\0' in value for value in assignments.values())):
        raise ValueError('Invalid shield assignment scope/value')
    validate_shield_aliases(assignments)
    return build_armor_overrides(original_records, shield_source, english, assignments, (8,), 'shield')


def build_unenchanted_armor_overrides(original_records, armor_source, english=False):
    return build_armor_overrides(original_records, armor_source, english,
                                 {rid: None for rid in armor_source}, range(8), 'unenchanted armor')


def build_boot_overrides(original_records, boot_source, english=False, assignments=None):
    assignments = assignments or {}
    if (set(assignments) != set(boot_source)
            or any(not isinstance(value, str) or not value or not value.isascii() or '\0' in value
                   for value in assignments.values())):
        raise ValueError('Invalid boot assignment scope/value')
    return build_armor_overrides(original_records, boot_source, english, assignments, (5,), 'boot')


def build_greaves_overrides(original_records, greaves_source, english=False, assignments=None):
    assignments = assignments or {}
    if (set(assignments) != set(greaves_source)
            or any(not isinstance(value, str) or not value or not value.isascii() or '\0' in value
                   for value in assignments.values())
            or len(set(assignments.values())) != len(assignments)):
        raise ValueError('Invalid greaves assignment scope/value')
    return build_armor_overrides(original_records, greaves_source, english, assignments, (4,), 'greaves')


def build_gauntlet_overrides(original_records, gauntlet_source, english=False, assignments=None):
    assignments = assignments or {}
    if (set(assignments) != set(gauntlet_source)
            or any(not isinstance(value, str) or not value or not value.isascii() or '\0' in value
                   for value in assignments.values())):
        raise ValueError('Invalid gauntlet assignment scope/value')
    validate_gauntlet_aliases(assignments)
    return build_armor_overrides(original_records, gauntlet_source, english, assignments, (6, 7, 9, 10), 'gauntlet')


def build_helmet_overrides(original_records, helmet_source, english=False, assignments=None, names=None):
    assignments = assignments or {}
    if (set(assignments) != set(helmet_source)
            or any(not isinstance(value, str) or not value.startswith('requiem_helm_')
                   or not value.isascii() or '\0' in value
                   for value in assignments.values())):
        raise ValueError('Invalid helmet assignment scope/value')
    validate_helmet_aliases(assignments)
    names = {} if names is None else names
    if set(names) - {'helm of wounding'}:
        raise ValueError('Unexpected reviewed helmet rename')
    return build_armor_overrides(original_records, helmet_source, english, assignments, (0,), 'helmet', names)


def build_cuirass_overrides(original_records, cuirass_source, english=False, assignments=None):
    assignments = assignments or {}
    if (set(assignments) != set(cuirass_source)
            or any(not isinstance(value, str) or not value.startswith('requiem_cuirass_')
                   or not value.isascii() or '\0' in value
                   for value in assignments.values())):
        raise ValueError('Invalid cuirass assignment scope/value')
    validate_cuirass_aliases(assignments)
    return build_armor_overrides(original_records, cuirass_source, english, assignments, (1,), 'cuirass')


def build_armor_overrides(original_records, armor_source, english, assignments, allowed_types, family,
                          names=None):
    """Set/remove ENAM and explicit reviewed FNAM; retain all other armor fields."""
    if set(assignments) != set(armor_source):
        raise ValueError('Invalid ' + family + ' assignment scope')
    names = validate_apparel_names({} if names is None else names, armor_source)
    for rid, source in armor_source.items():
        if source.kind != b'ARMO' or source.rid != rid:
            raise ValueError('Invalid ' + family + ' source: ' + rid)
        if source.flags & 0x20 or any(tag == 'DELE' for tag, _ in source.fields):
            raise ValueError('Deleted ' + family + ' source: ' + rid)
        if struct.unpack_from('<i', one(source.fields, 'AODT', 24))[0] not in allowed_types:
            raise ValueError('Unexpected ' + family + ' source type: ' + rid)
        one(source.fields, 'ENAM')
    old = {}
    for record in original_records:
        if record.kind == b'ARMO' and record.rid in armor_source:
            if record.rid in old:
                raise ValueError('Duplicate approved ' + family + ': ' + record.rid)
            old[record.rid] = record
    replacements = {}
    for rid, source in armor_source.items():
        record = old.get(rid, source)
        if record.flags & 0x20 or any(tag == 'DELE' for tag, _ in record.fields):
            raise ValueError('Deleted approved ' + family + ': ' + rid)
        if one(record.fields, 'AODT', 24)[:4] != one(source.fields, 'AODT', 24)[:4]:
            raise ValueError('Unexpected approved ' + family + ' type: ' + rid)
        links = sum(tag == 'ENAM' for tag, _ in record.fields)
        if links > 1:
            raise ValueError('Duplicate ' + family + ' ENCH link: ' + rid)
        edited = []
        for tag, value in record.fields:
            if tag == 'ENAM':
                if assignments[rid] is None:
                    continue
                value = assignments[rid].encode('ascii') + b'\0'
            elif tag == 'FNAM' and rid in names:
                locale, encoding = ('en', 'ascii') if english else ('ru', 'cp1251')
                value = names[rid][locale].encode(encoding) + b'\0'
            elif tag == 'FNAM' and english and rid not in old:
                if rid not in EN_NAMES:
                    raise ValueError('Missing explicit English ' + family + ' name: ' + rid)
                value = EN_NAMES[rid].encode('ascii') + b'\0'
            edited.append(sub(tag, value))
        if not links and assignments[rid] is not None:
            edited.append(sub('ENAM', assignments[rid].encode('ascii') + b'\0'))
        replacements[rid] = Record(b'ARMO', b''.join(edited), record.unknown, record.flags)
    ordered = [replacements.get(record.rid, record) if record.kind == b'ARMO' else record
               for record in original_records]
    ordered.extend(replacements[rid] for rid in armor_source if rid not in old)
    return ordered


def validate_apparel_values(values):
    if not isinstance(values, dict):
        raise ValueError('Expected exact apparel value map')
    for rid, value in values.items():
        if not isinstance(rid, str) or not rid or rid != rid.strip().lower() or any(c in rid for c in '\t\r\n'):
            raise ValueError('Invalid apparel price record ID: ' + repr(rid))
        if isinstance(value, bool) or not isinstance(value, int) or not 0 <= value <= 65535:
            raise ValueError('Apparel value must be an integer in 0..65535: ' + rid)
    return values


def read_apparel_values(root=ROOT):
    """Read only the approved central values; no dated audit is a build input."""
    with tempfile.TemporaryDirectory(prefix='requiem-apparel-values-') as temp:
        output = Path(temp) / 'values.tsv'
        script = Path(temp) / 'values.lua'
        script.write_text('local c=dofile(%s)\nlocal f=assert(io.open(%s,"w"))\n'
                          'local values=assert(c.economy.apparelValues,"Missing apparelValues")\n'
                          'assert(type(values)=="table","Invalid apparelValues map")\n'
                          'for id,value in pairs(values)do\n'
                          ' assert(type(id)=="string" and id~="" and not id:find("[\\t\\r\\n]"),"Invalid apparel price ID")\n'
                          ' assert(type(value)=="number" and value==value and value>=0 and value<=65535 and value==math.floor(value),"Invalid apparel value: "..id)\n'
                          ' f:write(id,"\\t",string.format("%%.0f",value),"\\n")\n'
                          'end\nf:close()\n'
                          % (json.dumps(str(root / 'scripts/Requiem/balance_config.lua')),
                             json.dumps(str(output))))
        exe = shutil.which('luajit')
        if exe:
            subprocess.run([exe, str(script)], check=True)
        else:
            library_runner()(script, True)
        values = {}
        for line in output.read_text().splitlines():
            rid, value = line.split('\t')
            if rid in values:
                raise ValueError('Duplicate apparel price ID: ' + rid)
            values[rid] = int(value)
    return validate_apparel_values(dict(sorted(values.items())))


def read_apparel_price_sources(path, values):
    """Authenticate each price ID against its winning official CLOT record."""
    validate_apparel_values(values)
    if not values:
        return {}
    source = {}
    for source_path in (path, path.with_name('Tribunal.esm'), path.with_name('Bloodmoon.esm')):
        if not source_path.is_file():
            raise ValueError('Missing official apparel price master: ' + str(source_path))
        seen = set()
        for record in records(source_path):
            if record.kind != b'CLOT' or record.rid not in values:
                continue
            rid = record.rid
            if rid in seen:
                raise ValueError('Duplicate apparel price source: ' + rid)
            seen.add(rid)
            source[rid] = record
    missing = set(values) - set(source)
    if missing:
        raise ValueError('Missing official apparel price sources: ' + ', '.join(sorted(missing)))
    for rid, record in source.items():
        if record.flags & 0x20 or any(tag == 'DELE' for tag, _ in record.fields):
            raise ValueError('Deleted apparel price source: ' + rid)
        one(record.fields, 'NAME')
        clothing_type = struct.unpack('<i', one(record.fields, 'CTDT', 12)[:4])[0]
        if clothing_type not in range(10):
            raise ValueError('Unexpected apparel price type: ' + rid)
    return source


def validate_apparel_names(names, source_ids=None):
    """Validate explicit reviewed display metadata, without enrolling other IDs."""
    if not isinstance(names, dict):
        raise ValueError('Expected exact apparel display-name map')
    for rid, localized in names.items():
        if not isinstance(rid, str) or not rid or rid != rid.strip().lower() or any(
                ord(c) < 32 for c in rid):
            raise ValueError('Invalid apparel name record ID: ' + repr(rid))
        if not isinstance(localized, dict) or set(localized) != {'ru', 'en'}:
            raise ValueError('Expected explicit RU/EN apparel display names: ' + rid)
        for locale, encoding in (('ru', 'cp1251'), ('en', 'ascii')):
            name = localized[locale]
            if not isinstance(name, str) or not name or name != name.strip() or any(
                    ord(c) < 32 for c in name):
                raise ValueError('Invalid apparel display name: ' + rid + '/' + locale)
            try:
                name.encode(encoding)
            except UnicodeEncodeError as error:
                raise ValueError('Unencodable apparel display name: ' + rid + '/' + locale) from error
    if source_ids is not None and set(names) - set(source_ids):
        raise ValueError('Apparel display-name source scope differs from approved records')
    return names


def read_apparel_names(root=ROOT):
    """The reviewed bilingual names are authored data, not a dated audit input."""
    def unique_object(pairs):
        result = {}
        for key, value in pairs:
            if key in result:
                raise ValueError('Duplicate apparel display-name key: ' + key)
            result[key] = value
        return result

    data = json.loads((root / 'tools/apparel_names.json').read_text(encoding='utf-8'),
                      object_pairs_hook=unique_object)
    if (not isinstance(data, dict) or set(data) != {'schemaVersion', 'names'}
            or type(data['schemaVersion']) is not int or data['schemaVersion'] != 1):
        raise ValueError('Unexpected apparel display-name metadata schema')
    return validate_apparel_names(data['names'])


def build_apparel_overrides(original_records, apparel_source, english=False, assignments=None,
                            values=None, value_sources=None, names=None, name_sources=None):
    assignments = assignments or {}
    if set(assignments) - set(apparel_source) or any(not value for value in assignments.values()):
        raise ValueError('Invalid apparel assignment scope/value')
    values = validate_apparel_values({} if values is None else values)
    if value_sources is None:
        value_sources = {rid: apparel_source[rid] for rid in values if rid in apparel_source}
    if set(value_sources) != set(values):
        raise ValueError('Apparel price source scope differs from exact values')
    # Existing ENAM enrollment remains separate from price-only enrollment.
    # In particular Sanguine/Moon-and-Star keep their current native ENAM.
    sources = dict(apparel_source)
    sources.update(value_sources)
    names = validate_apparel_names({} if names is None else names)
    if name_sources is not None:
        if set(name_sources) != set(names):
            raise ValueError('Apparel display-name source scope differs from exact names')
        for rid, source in name_sources.items():
            if rid in sources and sources[rid].raw != source.raw:
                raise ValueError('Apparel display-name source differs from enrolled source: ' + rid)
        sources.update(name_sources)
    validate_apparel_names(names, sources)
    for rid, source in apparel_source.items():
        if source.kind != b'CLOT' or source.rid != rid:
            raise ValueError('Invalid apparel source: ' + rid)
        if source.flags & 0x20 or any(tag == 'DELE' for tag, _ in source.fields):
            raise ValueError('Deleted apparel source: ' + rid)
        if rid in value_sources and one(source.fields, 'CTDT', 12)[:4] != one(value_sources[rid].fields, 'CTDT', 12)[:4]:
            raise ValueError('Apparel source and winning price source types differ: ' + rid)
    old = {}
    for record in original_records:
        if record.kind == b'CLOT' and record.rid in sources:
            if record.rid in old:
                raise ValueError('Duplicate approved apparel: ' + record.rid)
            old[record.rid] = record
    replacements = {}
    for rid, source in sources.items():
        if source.kind != b'CLOT' or source.rid != rid:
            raise ValueError('Invalid apparel source: ' + rid)
        if source.flags & 0x20 or any(tag == 'DELE' for tag, _ in source.fields):
            raise ValueError('Deleted apparel source: ' + rid)
        source_type = struct.unpack('<i', one(source.fields, 'CTDT', 12)[:4])[0]
        record = old.get(rid, source)
        clothing_type = struct.unpack('<i', one(record.fields, 'CTDT', 12)[:4])[0]
        managed_enchantment = rid in apparel_source
        allowed_types = (range(10) if not managed_enchantment else
                         (1, 3, 4, 5, 6, 8, 9) if rid in assignments else (0, 1, 2, 7, 8))
        if source_type not in allowed_types or clothing_type != source_type:
            raise ValueError('Unexpected apparel type: ' + rid)
        if record.flags & 0x20 or any(tag == 'DELE' for tag, _ in record.fields):
            raise ValueError('Deleted approved apparel: ' + rid)
        if sum(tag == 'ENAM' for tag, _ in record.fields) > 1:
            raise ValueError('Duplicate apparel ENCH link: ' + rid)
        if rid in names:
            one(record.fields, 'FNAM')
        edited = []
        for tag, value in record.fields:
            if tag == 'ENAM' and managed_enchantment:
                if rid in assignments:
                    edited.append(sub(tag, assignments[rid].encode('ascii') + b'\0'))
                continue
            if tag == 'CTDT' and rid in values:
                value = value[:8] + struct.pack('<H', values[rid]) + value[10:]
            if tag == 'FNAM':
                if rid in names:
                    locale, encoding = ('en', 'ascii') if english else ('ru', 'cp1251')
                    value = names[rid][locale].encode(encoding) + b'\0'
                elif english and rid not in old:
                    if rid not in EN_NAMES:
                        raise ValueError('Missing explicit English apparel name: ' + rid)
                    value = EN_NAMES[rid].encode('ascii') + b'\0'
            edited.append(sub(tag, value))
        if rid in assignments and not any(tag == 'ENAM' for tag, _ in record.fields):
            edited.append(sub('ENAM', assignments[rid].encode('ascii') + b'\0'))
        replacements[rid] = Record(b'CLOT', b''.join(edited), record.unknown, record.flags)
    ordered = [replacements.get(record.rid, record) if record.kind == b'CLOT' else record
               for record in original_records]
    ordered.extend(replacements[rid] for rid in sources if rid not in old)
    return ordered


def build_script_overrides(original_records, overrides):
    """Apply reviewed native startup tutorials, keyed by SCHD, not NAME."""
    if set(overrides) - {'chargen_ring_keley', 'chargenstuffroom', 'chargendagger', 'chargenstatssheet'}:
        raise ValueError('Unexpected reviewed startup script override')

    def script_id(record):
        if record.kind != b'SCPT':
            return None
        header = one(record.fields, 'SCHD', 52)
        return header[:32].split(b'\0', 1)[0].lower()

    for rid, record in overrides.items():
        if script_id(record) != rid.encode('ascii') or record.flags & 0x20 or any(t == 'DELE' for t, _ in record.fields):
            raise ValueError('Invalid reviewed ring script: ' + rid)
        one(record.fields, 'SCTX')
    found = set()
    expected_ids = {rid.encode('ascii'): rid for rid in overrides}
    ordered = []
    for record in original_records:
        rid = expected_ids.get(script_id(record))
        if rid in overrides:
            if rid in found:
                raise ValueError('Duplicate reviewed ring script: ' + rid)
            found.add(rid)
            record = overrides[rid]
        ordered.append(record)
    ordered.extend(record for rid, record in overrides.items() if rid not in found)
    return ordered


def build_tutorials(path, source, english=False):
    """Update only the startup SCPT records in an existing owned addon."""
    from native_ring_scripts import read_startup_script_overrides
    original = list(records(path))
    if not original or original[0].kind != b'TES3':
        raise ValueError('Expected an existing Requiem addon header')
    ordered = build_script_overrides(original[1:], read_startup_script_overrides(source, english))
    return header_count(original[0], len(ordered)).raw + b''.join(record.raw for record in ordered)


def build(path, source, assignments, english=False, visuals=None, weights=None, apparel=None,
          apparel_assignments=None, script_overrides=None, dialogue_overrides=None,
          apparel_values=None, apparel_value_sources=None, apparel_names=None,
          apparel_name_sources=None, shields=None, shield_assignments=None,
          unenchanted_armor=None, boots=None, boot_assignments=None,
          greaves=None, greaves_assignments=None, gauntlets=None, gauntlet_assignments=None,
          helmets=None, helmet_assignments=None, helmet_names=None,
          cuirasses=None, cuirass_assignments=None, armor_values=None,
          armor_value_sources=None, armor_value_names=None):
    original = list(records(path))
    if original[0].kind != b'TES3':
        raise ValueError('Missing TES3 header')
    old = {}
    for record in original[1:]:
        if record.kind == b'WEAP' and record.rid in assignments:
            if record.rid in old:
                raise ValueError(f'Duplicate approved weapon: {record.rid}')
            old[record.rid] = record
    additions = []
    visuals = visuals or {}
    weights = weights or {}
    if set(weights) - set(assignments) or any(not value > 0 for value in weights.values()):
        raise ValueError('Invalid reviewed unique weight scope/value')
    if set(visuals) - {'shortbow of sanguine sureflight'} or set(visuals) - set(assignments):
        raise ValueError('Unexpected bow visual override')
    for rid, enchant in assignments.items():
        record = old.get(rid, source.get(rid))
        if record is None:
            raise ValueError(f'Missing source weapon: {rid}')
        fields = record.fields
        links = sum(tag == 'ENAM' for tag, _ in fields)
        if links > 1:
            raise ValueError(f'Duplicate ENCH link: {rid}')
        visual_fields = {}
        if rid in visuals:
            template = source.get(visuals[rid])
            if template is None:
                raise ValueError(f'Missing bow visual template: {visuals[rid]}')
            for tag in ('MODL', 'ITEX'):
                values = [value for key, value in template.fields if key == tag]
                if len(values) != 1:
                    raise ValueError(f'Expected one {tag} in bow visual template: {visuals[rid]}')
                if sum(key == tag for key, _ in fields) > 1:
                    raise ValueError(f'Duplicate {tag}: {rid}')
                visual_fields[tag] = values[0]
        edited = []
        seen_visuals = set()
        for tag, value in fields:
            if tag == 'ENAM':
                value = enchant.encode('ascii') + b'\0'
            elif tag == 'WPDT' and rid in weights:
                if len(value) != 32:
                    raise ValueError(f'Invalid weapon data for reviewed weight: {rid}')
                value = struct.pack('<f', weights[rid]) + value[4:]
            elif tag in visual_fields:
                value = visual_fields[tag]
                seen_visuals.add(tag)
            elif tag == 'FNAM' and english and rid not in old:
                value = EN_NAMES[rid].encode('ascii') + b'\0'
            edited.append(sub(tag, value))
        if links == 0:
            edited.append(sub('ENAM', enchant.encode('ascii') + b'\0'))
        for tag, value in visual_fields.items():
            if tag not in seen_visuals:
                edited.append(sub(tag, value))
        additions.append(Record(b'WEAP', b''.join(edited), record.unknown, record.flags))
    replacements = {record.rid: record for record in additions}
    # Keep existing records at their exact stream positions. Only absent targets
    # are appended; moving managed records would reorder unrelated record pairs.
    ordered = [replacements.get(record.rid, record)
               if record.kind == b'WEAP' else record for record in original[1:]]
    ordered.extend(replacements[rid] for rid in assignments if rid not in old)
    if apparel is not None or apparel_values is not None or apparel_names is not None:
        ordered = build_apparel_overrides(ordered, apparel or {}, english, apparel_assignments,
                                          apparel_values, apparel_value_sources,
                                          apparel_names, apparel_name_sources)
    if shields is not None:
        ordered = build_shield_overrides(ordered, shields, english, shield_assignments)
    if unenchanted_armor is not None:
        if set(unenchanted_armor).intersection(shields or {}):
            raise ValueError('Overlapping shield and unenchanted armor enrollment')
        ordered = build_unenchanted_armor_overrides(ordered, unenchanted_armor, english)
    if boots is not None:
        if set(boots).intersection(set(shields or {}) | set(unenchanted_armor or {})):
            raise ValueError('Overlapping boot and other armor enrollment')
        ordered = build_boot_overrides(ordered, boots, english, boot_assignments)
    if greaves is not None:
        if set(greaves).intersection(set(shields or {}) | set(unenchanted_armor or {}) | set(boots or {})):
            raise ValueError('Overlapping greaves and other armor enrollment')
        ordered = build_greaves_overrides(ordered, greaves, english, greaves_assignments)
    if gauntlets is not None:
        if set(gauntlets).intersection(set(shields or {}) | set(unenchanted_armor or {}) |
                                       set(boots or {}) | set(greaves or {})):
            raise ValueError('Overlapping gauntlet and other armor enrollment')
        ordered = build_gauntlet_overrides(ordered, gauntlets, english, gauntlet_assignments)
    if helmets is not None:
        if set(helmets).intersection(set(shields or {}) | set(unenchanted_armor or {}) |
                                     set(boots or {}) | set(greaves or {}) | set(gauntlets or {})):
            raise ValueError('Overlapping helmet and other armor enrollment')
        ordered = build_helmet_overrides(ordered, helmets, english, helmet_assignments, helmet_names)
    elif helmet_names:
        raise ValueError('Helmet display names require reviewed helmet enrollment')
    if cuirasses is not None:
        if set(cuirasses).intersection(set(shields or {}) | set(unenchanted_armor or {}) |
                                       set(boots or {}) | set(greaves or {}) |
                                       set(gauntlets or {}) | set(helmets or {})):
            raise ValueError('Overlapping cuirass and other armor enrollment')
        ordered = build_cuirass_overrides(ordered, cuirasses, english, cuirass_assignments)
    if script_overrides is not None:
        ordered = build_script_overrides(ordered, script_overrides)
    if dialogue_overrides is not None:
        from native_ring_dialogue import build_dialogue_overrides
        ordered = build_dialogue_overrides(ordered, dialogue_overrides)
    header = original[0]
    if armor_values is not None:
        from armor_economy_values import extend_price_masters, patch_values
        ordered = patch_values(ordered, armor_values, armor_value_sources or {},
                               english=english, names=armor_value_names)
        if armor_values:
            header = extend_price_masters(header)
    elif armor_value_sources is not None or armor_value_names is not None:
        raise ValueError('Armor price sources/names require an explicit value map')
    return header_count(header, len(ordered)).raw + b''.join(record.raw for record in ordered)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, default=ROOT)
    parser.add_argument('--source', type=Path, default=SOURCE)
    parser.add_argument('--config', type=Path,
                        default=Path.home() / 'Library/Preferences/openmw/openmw.cfg',
                        help='Locate only the approved Tamriel/OAAB armor gap-filler masters')
    parser.add_argument('--armor-source', type=Path, action='append',
                        help='Explicit independent armor masters instead of --config discovery')
    parser.add_argument('--check', action='store_true')
    parser.add_argument('--tutorials-only', action='store_true',
                        help='Update only reviewed native startup tutorial text in owned addons')
    args = parser.parse_args()
    if args.tutorials_only:
        before = {args.root / name: (args.root / name).read_bytes() for name in ADDONS}
        pending = [(path, build_tutorials(path, args.source, path.name == 'Requiem_EN.omwaddon'))
                   for path in before]
        for path, data in pending:
            if path.read_bytes() != before[path]:
                raise ValueError('Addon changed during tutorial generation: ' + path.name)
            if args.check and data != before[path]:
                raise ValueError('Stale startup tutorials: ' + path.name)
        if not args.check:
            for path, data in pending:
                path.write_bytes(data)
        print('PASS: native RU/EN startup tutorial text ' + ('verified' if args.check else 'built'))
        return
    assignments, visuals, elemental_profiles, standard_profiles = read_config(args.root)
    weights = {rid: profile['nativeWeight'] for rid, profile in standard_profiles.items()
               if 'nativeWeight' in profile}
    before = {args.root / name: (args.root / name).read_bytes() for name in ADDONS}
    source = read_source(args.source, assignments, visuals, elemental_profiles, standard_profiles)
    apparel_profiles = read_apparel_config(args.root)
    apparel = read_apparel_source(args.source, apparel_profiles)
    apparel_assignments = {rid: p['replacement'] for rid, p in apparel_profiles.items() if 'replacement' in p}
    apparel_values = read_apparel_values(args.root)
    apparel_value_sources = read_apparel_price_sources(args.source, apparel_values)
    apparel_names = read_apparel_names(args.root)
    validate_apparel_names(apparel_names, apparel_value_sources)
    shield_profiles = read_shield_config(args.root)
    shields = read_shield_source(args.source, shield_profiles)
    shield_assignments = {rid: p['replacement'] for rid, p in shield_profiles.items()}
    unenchanted_armor_profiles = read_unenchanted_armor_config(args.root)
    unenchanted_armor = read_unenchanted_armor_source(args.source, unenchanted_armor_profiles)
    boot_profiles = read_boot_config(args.root)
    boots = read_boot_source(args.source, boot_profiles)
    boot_assignments = {rid: p['replacement'] for rid, p in boot_profiles.items()}
    greaves_profiles = read_greaves_config(args.root)
    greaves = read_greaves_source(args.source, greaves_profiles)
    greaves_assignments = {rid: p['replacement'] for rid, p in greaves_profiles.items()}
    gauntlet_profiles = read_gauntlet_config(args.root)
    gauntlets = read_gauntlet_source(args.source, gauntlet_profiles)
    gauntlet_assignments = {rid: p['replacement'] for rid, p in gauntlet_profiles.items()}
    helmet_profiles = read_helmet_config(args.root)
    helmets = read_helmet_source(args.source, helmet_profiles)
    helmet_assignments = {rid: p['replacement'] for rid, p in helmet_profiles.items()}
    helmet_names = read_helmet_names(args.root)
    cuirass_profiles = read_cuirass_config(args.root)
    cuirasses = read_cuirass_source(args.source, cuirass_profiles)
    cuirass_assignments = {rid: p['replacement'] for rid, p in cuirass_profiles.items()}
    from armor_economy_values import OFFICIAL, read_armor_prices, read_english_names
    from build_property_catalog import config_files
    armor_paths = args.armor_source if args.armor_source else (
        [args.source.with_name(name) for name in OFFICIAL]
        + [p for p in config_files(args.config)[0]
           if p.name in ('Tamriel_Data.esm', 'OAAB_Data.esm')])
    armor_prices = read_armor_prices(args.root, armor_paths)
    armor_value_names = read_english_names(args.root)
    from native_ring_scripts import read_startup_script_overrides
    from native_ring_dialogue import read_ring_dialogue_overrides
    pending = [(args.root / name, build(args.root / name, source, assignments,
                                      name == 'Requiem_EN.omwaddon', visuals, weights, apparel,
                                      apparel_assignments,
                                      read_startup_script_overrides(args.source, name == 'Requiem_EN.omwaddon'),
                                      read_ring_dialogue_overrides(args.source, name == 'Requiem_EN.omwaddon',
                                                                 include_apparel=True, include_slave_bracers=True),
                                      apparel_values, apparel_value_sources, apparel_names,
                                      shields=shields, shield_assignments=shield_assignments,
                                      unenchanted_armor=unenchanted_armor,
                                      boots=boots, boot_assignments=boot_assignments,
                                      greaves=greaves, greaves_assignments=greaves_assignments,
                                      gauntlets=gauntlets, gauntlet_assignments=gauntlet_assignments,
                                      helmets=helmets, helmet_assignments=helmet_assignments,
                                      helmet_names=helmet_names,
                                      cuirasses=cuirasses, cuirass_assignments=cuirass_assignments,
                                      armor_values=armor_prices.values,
                                      armor_value_sources=armor_prices.sources,
                                      armor_value_names=armor_value_names))
               for name in ADDONS]
    armor_prices.verify_sources_unchanged()
    for path, data in pending:
        if path.read_bytes() != before[path]:
            raise ValueError(f'Addon changed during generation: {path.name}')
        if args.check and path.read_bytes() != data:
            raise ValueError(f'Stale equipment links: {path.name}')
    if not args.check:
        for path, data in pending:
            path.write_bytes(data)
    print(f'{len(assignments)} isolated weapon ENCH links, '
          f'{len(apparel) - len(apparel_assignments)} unenchanted apparel and '
          f'{len(apparel_assignments)} isolated worn-item links: '
          + ('verified' if args.check else 'built')
          + f'; {len(apparel_values)} exact apparel values, '
          + f'{len(apparel_names)} reviewed bilingual display names, '
          + f'{len(shields)} isolated shield ENCH links, '
          + f'{len(unenchanted_armor)} unenchanted armor records, '
          + f'{len(boots)} isolated boot ENCH links, '
          + f'{len(greaves)} isolated greaves ENCH links, '
          + f'{len(gauntlets)} isolated gauntlet/bracer ENCH links, '
          + f'{len(helmets)} isolated helmet ENCH links/{len(helmet_names)} bilingual helmet names, '
          + f'{len(cuirasses)} isolated cuirass ENCH links, '
          + f'{len(armor_prices.values)} exact native/logical armor prices')


if __name__ == '__main__':
    main()
