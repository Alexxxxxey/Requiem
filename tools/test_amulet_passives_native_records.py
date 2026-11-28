#!/usr/bin/env python3
"""Seventy-one approved passive amulet CLOT links; exact source evidence and isolated native edits."""
import hashlib
from pathlib import Path
import struct
import tempfile

from build_ingredient_harvest_patch import Record, header_count, records, sub
from build_staff_records import (ADDONS, EN_NAMES, ROOT, SOURCE, build,
                                build_apparel_overrides, read_apparel_config,
                                read_apparel_source, read_apparel_values, read_apparel_names)
from test_apparel_enchantment_removal import APPAREL, clothing, with_fields
from test_shoe_speech_native_records import approved_name, assert_only_link


# Independent reviewed identities. Two balm items deliberately keep separate
# private links even though they originally share one native ENCH.
AMULETS = {
    'amulet of shadows': ('am_amuletofshadows_en', 'requiem_amulet_shadows_en'),
    'amuletfleshmadewhole_uniq': ('fleshmadewhole_uniq', 'requiem_amulet_flesh_en'),
    'madstone': ('madstone_en', 'requiem_amulet_madstone_en'),
    'amulet of 6th house': ('corprus_amulet', 'requiem_amulet_sixth_house_en'),
    'amulet of domination': ('greaterdomination_en', 'requiem_amulet_domination_en'),
    'amulet of light': ('light_en', 'requiem_amulet_light_en'),
    'light amulet': ('light_en', 'requiem_amulet_light_plain_en'),
    'amulet_agustas_unique': ('augustusamulet_en_unique', 'requiem_amulet_agustus_en'),
    'amulet_gem_feeding': ('gem_feeding_en', 'requiem_amulet_gem_feeding_en'),
    'hlervu_locket_unique': ('lock_en', 'requiem_amulet_hlervu_en'),
    'thong': ('thong_en', 'requiem_amulet_thong_en'),
    'amulet of igniis': ('am_amuletofigniis_en', 'requiem_amulet_igniis_en'),
    'bone charm': ('summon skeletal minion_en', 'requiem_amulet_bone_en'),
    'graveward amulet': ('summon skeletal minion_en', 'requiem_amulet_graveward_en'),
    'ghost charm': ('summon ancestral ghost_en', 'requiem_amulet_ghost_en'),
    'summon ancestor amulet': ('summon ancestral ghost_en', 'requiem_amulet_ancestor_en'),
    'amulet of shades': ('summon least bonewalker_en', 'requiem_amulet_shades_en'),
    'blood despair amulet': ('crimson despair_en', 'requiem_amulet_blood_despair_en'),
    'crimson despair amulet': ('crimson despair_en', 'requiem_amulet_crimson_en'),
    'amulet of locking': ('lock_en', 'requiem_amulet_locking_en'),
    'amulet of opening': ('open_en', 'requiem_amulet_opening_en'),
    'bonebiter charm': ('bonebiter_en', 'requiem_amulet_bonebiter_en'),
    'clench charm': ('clench_en', 'requiem_amulet_clench_en'),
    'evil eye charm': ('evil eye_en', 'requiem_amulet_evil_eye_en'),
    'fuddle charm': ('fuddle_en', 'requiem_amulet_fuddle_en'),
    'gripes charm': ('gripes_en', 'requiem_amulet_gripes_en'),
    'hex charm': ('hex_en', 'requiem_amulet_hex_en'),
    'spirit charm': ('spirit knife_en', 'requiem_amulet_spirit_en'),
    'stumble charm': ('stumble_en', 'requiem_amulet_stumble_en'),
    'woe charm': ('woe_en', 'requiem_amulet_woe_en'),
    'red despair amulet': ('red despair_enu', 'requiem_amulet_red_despair_en'),
    'amulet of admonition': ('admonition_en', 'requiem_amulet_admonition_en'),
    'amulet of far silence': ('far silence_en', 'requiem_amulet_far_silence_en'),
    'amulet of silence': ('silence_enu', 'requiem_amulet_silence_en'),
    'silence charm': ('silence_enu', 'requiem_amulet_silence_charm_en'),
    "st. sotha's judgement": ('lightning bolt_en', 'requiem_amulet_sotha_en'),
    'thunderfall': ('shocking touch_enu', 'requiem_amulet_thunderfall_en'),
    'amulet of infectious charm': ('infectious charm_en', 'requiem_amulet_infectious_en'),
    'doze charm': ('doze_en', 'requiem_amulet_doze_en'),
    'sleep amulet': ('sleep_en', 'requiem_amulet_sleep_en'),
    'soulpinch charm': ('soulpinch_en', 'requiem_amulet_soulpinch_en'),
    'artifact_amulet of heartfire': ('ward of odros', 'requiem_amulet_heartfire_en'),
    'artifact_amulet of heartheal': ('ward of vemyn', 'requiem_amulet_heartheal_en'),
    'artifact_amulet of heartrime': ('ward of endus', 'requiem_amulet_heartrime_en'),
    'artifact_amulet of heartthrum': ('ward of tureynul', 'requiem_amulet_heartthrum_en'),
    'amulet_gaenor': ('amulet_gaenor_en', 'requiem_amulet_gaenor_en'),
    'amulet_salandas': ('amulet_salandas_en', 'requiem_amulet_salandas_en'),
    'exquisite_amulet_arobar1': ('arobar_amulet_en_uniq', 'requiem_amulet_arobar_en'),
    'amulet of frost': ('freezing touch_enu', 'requiem_amulet_frost_en'),
    'amulet_usheeja': ('freezing touch_enu', 'requiem_amulet_usheeja_en'),
    'necromancers_amulet_uniq': ('necromancers_amulet_en', 'requiem_amulet_necromancer_en'),
    'amulet of health': ("veloth's benison_en", 'requiem_amulet_health_en'),
    'amulet of stamina': ('stamina_en', 'requiem_amulet_stamina_en'),
    'amulet of rest': ('rest of st. merris_en', 'requiem_amulet_rest_en'),
    'amulet of shield': ('shield_en', 'requiem_amulet_shield_en'),
    'amulet of spell absorption': ('spell absorption_en', 'requiem_amulet_absorption_en'),
    'amulet of mighty blows': ("orc's strength_en", 'requiem_amulet_mighty_en'),
    "amulet of balyna's antidote": ("balyna's antidote_en", 'requiem_amulet_antidote_en'),
    "amulet of balyna's soothing bal": ("balyna's soothing balm_en", 'requiem_amulet_balyna_en'),
    'balm amulet': ("balyna's soothing balm_en", 'requiem_amulet_balm_en'),
    'amulet of slowfalling': ('slowfall_en', 'requiem_amulet_slowfall_en'),
    'zenithar_whispers': ('zenithar_whispers_en', 'requiem_amulet_zenithar_en'),
    'amulet of verbosity': ('am_verbosity_en', 'requiem_amulet_verbosity_en'),
    'maran amulet': ('maran blessing_en', 'requiem_amulet_maran_en'),
    'linus_iulus_maran amulet': ('maran blessing_en', 'requiem_amulet_linus_maran_en'),
    'amulet_unity_uniq': ('unity_amulet_en_unique', 'requiem_amulet_unity_en'),
    'heart_of_fire': ('fireheart_en', 'requiem_amulet_fireheart_en'),
    'teeth': ('teeth_en', 'requiem_amulet_teeth_en'),
    'bm_amulspd1': ('bm_amulspd', 'requiem_amulet_hunter_spd_en'),
    'bm_amulstr1': ('bm_amulstr', 'requiem_amulet_hunter_str_en'),
    "helseth's collar": ("helseth's collar_en", 'requiem_amulet_helseth_en'),
}
DLC_AMULETS = {
    'amulet of infectious charm': 'Bloodmoon.esm',
    'amulet_gaenor': 'Tribunal.esm',
    'amulet_salandas': 'Tribunal.esm',
    'amulet of verbosity': 'Tribunal.esm',
    "helseth's collar": 'Tribunal.esm',
    'bm_amulspd1': 'Bloodmoon.esm',
    'bm_amulstr1': 'Bloodmoon.esm',
}
NAMES = {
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
}


def denied(fn):
    try:
        fn()
    except ValueError:
        return
    raise AssertionError('invalid amulet assignment/source accepted')


def actual_addons(profiles, assignments):
    if not SOURCE.is_file():
        return False
    master_paths = [SOURCE.with_name(name) for name in ('Morrowind.esm', 'Tribunal.esm', 'Bloodmoon.esm')]
    before = {path: hashlib.sha256(path.read_bytes()).digest() for path in master_paths}
    official = {}
    infectious_handins = 0
    agustus_script = False
    agustus_handins = hlervu_handins = 0
    plain_hlervu = sixth_source = False
    final_payloads = {
        'am_amuletofshadows_en': ((2,240,1200,65535), [(40,-1,-1,0,0,60,80,80)]),
        'fleshmadewhole_uniq': ((2,282,285,0), [
            (75,-1,-1,0,0,1,1,150), (72,-1,-1,0,0,1,1,1),
            (69,-1,-1,0,0,1,1,1), (70,-1,-1,0,0,1,1,1),
            *[(74,-1,attribute,0,0,1,5,15) for attribute in (3,5,0,6)]]),
        'madstone_en': ((2,150,750,1), [(48,-1,-1,1,0,20,50,50)]),
    }
    final_enchants = set()
    final_quest_ids = set()
    quest_evidence = {
        '145351405091549046': (b'journal "ms_whiteguar" 80', b'player->removeitem "amulet of ashamanu (unique)" 1'),
        '2126929372337219181': (b'journal ht_fleshamulet 100', b'player->removeitem amuletfleshmadewhole_uniq 1'),
        '309292023561911878': (b'journal ht_fleshamulet 100', b'player->removeitem amuletfleshmadewhole_uniq 1'),
        '212441521742418353': (b'journal "b2_ahemmusasafe" 50', b'player->additem "madstone" 1'),
    }
    for path in master_paths:
        for row in records(path):
            if row.kind == b'INFO' and path.name == 'Bloodmoon.esm':
                result = dict(row.fields).get('BNAM', b'').lower()
                if (b'journal "bm_airship"' in result
                        and b'player->removeitem "amulet of infectious charm" 1' in result):
                    infectious_handins += 1
            fields = dict(row.fields)
            if path.name == 'Morrowind.esm':
                if row.kind == b'SCPT':
                    text = fields.get('SCTX', b'').lower()
                    if b'begin satyanascript' in text and b'getitemcount "amulet_agustas_unique"' in text:
                        agustus_script = True
                elif row.kind == b'INFO':
                    result = fields.get('BNAM', b'').lower()
                    info_id = fields.get('INAM', b'').rstrip(b'\0').decode('ascii')
                    if info_id in quest_evidence:
                        assert all(fragment in result for fragment in quest_evidence[info_id])
                        final_quest_ids.add(info_id)
                    if b'journal ms_arenimtomb' in result and b'removeitem "amulet_agustas_unique"' in result:
                        agustus_handins += 1
                    if b'journal tg_ss_generosity1' in result and b'removeitem exquisite_amulet_hlervu1' in result:
                        hlervu_handins += 1
                elif row.kind == b'ENCH' and row.rid == 'corprus_amulet':
                    effects = [value for tag, value in row.fields if tag == 'ENAM']
                    assert len(effects) == 1 and struct.unpack('<Hbb5i', effects[0]) == (17,-1,6,0,0,5,20,20)
                    sixth_source = True
                elif row.kind == b'ENCH' and row.rid in final_payloads:
                    endt, effects = final_payloads[row.rid]
                    assert struct.unpack('<4i', fields['ENDT']) == endt
                    assert [struct.unpack('<Hbb5i', value) for tag, value in row.fields if tag == 'ENAM'] == effects
                    final_enchants.add(row.rid)
                elif row.kind == b'CLOT' and row.rid == 'exquisite_amulet_hlervu1':
                    assert 'ENAM' not in fields and struct.unpack_from('<i', fields['CTDT'])[0] == 9
                    plain_hlervu = True
            if row.kind != b'CLOT':
                continue
            fields = dict(row.fields)
            if struct.unpack_from('<i', fields['CTDT'])[0] == 9 and fields.get('ENAM'):
                official[row.rid] = (path.name, fields['ENAM'].rstrip(b'\0').decode('ascii').lower())
            else:
                official.pop(row.rid, None)
    assert infectious_handins == 3, 'authentic Airship hand-ins retain the original item identity'
    assert agustus_script and agustus_handins == 1 and hlervu_handins == 3 and plain_hlervu and sixth_source
    assert final_enchants == set(final_payloads) and final_quest_ids == set(quest_evidence)
    assert official['amulet of shadows'] == ('Morrowind.esm', 'am_amuletofshadows_en')
    assert len(official) == 81
    assert {name: sum(origin == name for origin, _ in official.values()) for name in
            ('Morrowind.esm', 'Tribunal.esm', 'Bloodmoon.esm')} == {
                'Morrowind.esm': 74, 'Tribunal.esm': 4, 'Bloodmoon.esm': 3}
    assert {rid for rid in official if rid.startswith('sanguineamulet')} == {
        'sanguineamuletglibspeech', 'sanguineamuletenterprise', 'sanguineamuletnimblearmor'}
    for rid, (enchant, _) in AMULETS.items():
        assert official[rid] == (DLC_AMULETS.get(rid, 'Morrowind.esm'), enchant)
    source = read_apparel_source(SOURCE, profiles)
    assert source['amulet of 6th house'].flags == 0x2000
    assert all(source[rid].flags == 0 and 'SCRI' not in dict(source[rid].fields) for rid in (
        'amulet of shadows', 'amuletfleshmadewhole_uniq', 'madstone'))
    assert all(not dict(source[rid].fields).get('SCRI') for rid in (
        'amulet of 6th house','amulet of domination','amulet of light','light amulet',
        'amulet_agustas_unique','amulet_gem_feeding','hlervu_locket_unique','thong'))
    with tempfile.TemporaryDirectory(prefix='requiem-amulets-installed-') as directory:
        prices = read_apparel_values()
        names = read_apparel_names()
        for name in ADDONS:
            path = ROOT / name
            parsed = list(records(path))
            assert parsed[0].kind == b'TES3'
            assert struct.unpack_from('<I', dict(parsed[0].fields)['HEDR'], 296)[0] == len(parsed) - 1
            selected = [row for row in parsed if row.kind == b'CLOT' and row.rid in AMULETS]
            assert len(selected) == len(AMULETS) and {row.rid for row in selected} == set(AMULETS)
            for row in selected:
                assert_only_link(source[row.rid], row, assignments[row.rid],
                                 english_copy=name == 'Requiem_EN.omwaddon',
                                 expected_value=prices[row.rid],
                                 expected_name=approved_name(names, row.rid, name == 'Requiem_EN.omwaddon'))
            copy = Path(directory) / name
            data = path.read_bytes()
            copy.write_bytes(data)
            assert build(copy, {}, {}, name == 'Requiem_EN.omwaddon', apparel=source,
                         apparel_assignments=assignments) == data
    assert {path: hashlib.sha256(path.read_bytes()).digest() for path in master_paths} == before
    return True


def main():
    profiles = read_apparel_config()
    assert len(AMULETS) == len({target for _, target in AMULETS.values()}) == 71
    assert len(profiles) == 283 and sum('replacement' in p for p in profiles.values()) == 272
    assert {rid for rid, p in profiles.items() if 'replacement' not in p} == set(APPAREL)
    assert {rid for rid, p in profiles.items() if p['type'] == 9} == set(AMULETS) | {
        'amulet of levitating', 'amulet of water walking',
        'amulet of almsivi intervention', 'amulet of divine intervention',
        'amulet of mark', 'amulet of recall', 'amulet of ashamanu (unique)'}
    assignments = {rid: target for rid, (_, target) in AMULETS.items()}
    source = {rid: clothing(rid, 9, enchant, localized=True)
              for rid, (enchant, _) in AMULETS.items()}
    for rid, (enchant, target) in AMULETS.items():
        expected = {'type': 9, 'enchantment': enchant, 'replacement': target}
        if rid in DLC_AMULETS:
            expected['sourceFile'] = DLC_AMULETS[rid]
        assert profiles[rid] == expected
        assert EN_NAMES[rid] == NAMES[rid]
        assert len(target.encode('ascii')) < 32
    # Native shared ENCHs, foreign amulet/ring users and same-ID other record
    # types are immutable. Exact CLOT.ENAM is the whole native edit scope.
    foreign = []
    for index, enchant in enumerate(dict.fromkeys(enchant for enchant, _ in AMULETS.values())):
        foreign.extend([
            Record(b'ENCH', sub('NAME', enchant.encode() + b'\0')
                   + sub('ENDT', struct.pack('<4i', 2, 17, 85, 0))
                   + sub('ENAM', struct.pack('<Hbb5i', 75, -1, -1, 0, 0, 10, 20, 40)), 37, 0x400),
            clothing('foreign-amulet-' + str(index), 9, enchant, localized=True),
            clothing('foreign-ring-' + str(index), 8, enchant, localized=True),
        ])
    foreign.extend([
        clothing('sanguineamuletenterprise', 9, 'sanguine enterprise_en', localized=True),
        clothing('unreviewed-balyna-amulet', 9, "balyna's soothing balm_en", localized=True),
        Record(b'WEAP', sub('NAME', b'amulet of health\0') + sub('ENAM', b"veloth's benison_en\0")),
    ])
    # The Russian Shades/Shadows display names are identical in the installed
    # source; authoring keys must remain exact record IDs rather than names.
    shadows = clothing('foreign-same-name-shadows', 9, 'am_amuletofshadows_en', localized=True)
    shades_name = dict(source['amulet of shades'].fields)['FNAM']
    source['amulet of shadows'] = with_fields(source['amulet of shadows'], [
        (tag, shades_name if tag == 'FNAM' else value)
        for tag, value in source['amulet of shadows'].fields])
    foreign.append(with_fields(shadows, [(tag, shades_name if tag == 'FNAM' else value)
                                         for tag, value in shadows.fields]))
    # This separate unenchanted Redoran/Thieves Guild quest object must never
    # be confused with the reviewed enchanted Hlervu locket.
    foreign.append(clothing('exquisite_amulet_hlervu1',9,None,localized=True))
    foreign_bytes = [row.raw for row in foreign]
    source_bytes = {rid: row.raw for rid, row in source.items()}
    for mode in ('missing', 'native', 'cleared', 'private'):
        current = []
        for rid, row in source.items():
            if mode == 'native':
                current.append(row)
            elif mode == 'cleared':
                current.append(with_fields(row, [(t, v) for t, v in row.fields if t != 'ENAM']))
            elif mode == 'private':
                current.append(with_fields(row, [(t, assignments[rid].encode() + b'\0' if t == 'ENAM' else v)
                                                  for t, v in row.fields]))
        original = foreign[:2] + current + foreign[2:]
        for english in (False, True):
            result = build_apparel_overrides(original, source, english, assignments)
            assert len(result) == len(original) + (len(AMULETS) if mode == 'missing' else 0)
            assert [row.raw for row in result if not (row.kind == b'CLOT' and row.rid in AMULETS)] == foreign_bytes
            for row in result:
                if row.kind == b'CLOT' and row.rid in AMULETS:
                    prior = source[row.rid] if mode == 'missing' else next(r for r in current if r.rid == row.rid)
                    assert_only_link(prior, row, assignments[row.rid], english_copy=english and mode == 'missing')
            assert [row.raw for row in build_apparel_overrides(result, source, english, assignments)] == [
                row.raw for row in result]
    assert {rid: row.raw for rid, row in source.items()} == source_bytes
    rid = 'amulet of health'
    one_source, one_assignment = {rid: source[rid]}, {rid: assignments[rid]}
    denied(lambda: build_apparel_overrides([], one_source))  # No implicit amulet removal.
    denied(lambda: build_apparel_overrides([], {}, assignments=one_assignment))
    denied(lambda: build_apparel_overrides([], one_source, assignments={rid: ''}))
    denied(lambda: build_apparel_overrides([source[rid], source[rid]], one_source, assignments=one_assignment))
    denied(lambda: build_apparel_overrides([], {rid: with_fields(source[rid], source[rid].fields, kind=b'ARMO')},
                                          assignments=one_assignment))
    # Only reviewed worn apparel classes may receive private links.
    for kind in (0, 2, 7):
        denied(lambda: build_apparel_overrides([], {rid: clothing(rid, kind, "veloth's benison_en")},
                                              assignments=one_assignment))
    for kind in range(9):
        denied(lambda: build_apparel_overrides([clothing(rid, kind, "veloth's benison_en")], one_source,
                                              assignments=one_assignment))
    duplicate = with_fields(source[rid], source[rid].fields + [('ENAM', b'wrong\0')])
    denied(lambda: build_apparel_overrides([duplicate], one_source, assignments=one_assignment))
    for deleted in (with_fields(source[rid], source[rid].fields, flags=0x20),
                    with_fields(source[rid], source[rid].fields + [('DELE', bytes(4))])):
        denied(lambda: build_apparel_overrides([], {rid: deleted}, assignments=one_assignment))
        denied(lambda: build_apparel_overrides([deleted], one_source, assignments=one_assignment))
    header = Record(b'TES3', sub('HEDR', bytes(300)))
    selected = {key: profiles[key] for key in AMULETS}
    with tempfile.TemporaryDirectory(prefix='requiem-amulet-native-') as directory:
        path = Path(directory) / 'Morrowind.esm'
        def write(rows, target=path):
            target.write_bytes(header_count(header, len(rows)).raw + b''.join(row.raw for row in rows))
        write([row for key, row in source.items() if key not in DLC_AMULETS])
        for name in ('Tribunal.esm', 'Bloodmoon.esm'):
            write([source[key] for key, master in DLC_AMULETS.items() if master == name], path.with_name(name))
        assert {key: row.raw for key, row in read_apparel_source(path, selected).items()} == source_bytes
        # Authenticate all seven expansion records against their own master, even
        # when the same ID has a base-game decoy. Missing/wrong DLC never falls back.
        for dlc_rid, master in DLC_AMULETS.items():
            dlc_profile = {dlc_rid: profiles[dlc_rid]}
            dlc_path = path.with_name(master)
            write([source[dlc_rid]])
            write([], dlc_path)
            denied(lambda: read_apparel_source(path, dlc_profile))
            write([clothing(dlc_rid, 9, 'wrong_en')], dlc_path)
            denied(lambda: read_apparel_source(path, dlc_profile))
            write([source[dlc_rid]], dlc_path)
            assert read_apparel_source(path, dlc_profile)[dlc_rid].raw == source[dlc_rid].raw
            denied(lambda: read_apparel_source(path, {dlc_rid: {
                **profiles[dlc_rid], 'sourceFile': 'external.esm'}}))
        for rows in ([source[rid], source[rid]], [], [clothing(rid, 9, 'wrong_en')], [duplicate],
                     [with_fields(source[rid], source[rid].fields, flags=0x20)],
                     [with_fields(source[rid], source[rid].fields + [('DELE', bytes(4))])]):
            write(rows)
            denied(lambda: read_apparel_source(path, {rid: profiles[rid]}))
        for kind in range(9):
            write([clothing(rid, kind, "veloth's benison_en")])
            denied(lambda: read_apparel_source(path, {rid: profiles[rid]}))
        write(foreign)
        assert build(path, {}, {}) == path.read_bytes()
        for english in (False, True):
            write(foreign)
            data = build(path, {}, {}, english, apparel=source, apparel_assignments=assignments)
            path.write_bytes(data)
            parsed = list(records(path))
            assert len(parsed) == 1 + len(foreign) + len(AMULETS)
            assert struct.unpack_from('<I', dict(parsed[0].fields)['HEDR'], 296)[0] == len(parsed) - 1
            assert [row.raw for row in parsed[1:1 + len(foreign)]] == foreign_bytes
            for row in parsed[-len(AMULETS):]:
                assert_only_link(source[row.rid], row, assignments[row.rid], english_copy=english)
            assert build(path, {}, {}, english, apparel=source, apparel_assignments=assignments) == data
    installed = actual_addons(selected, assignments)
    print('PASS: seventy-one exact passive amulet links; seven DLC sources authenticated without fallback; private/shared native ENCH and foreign users, all source fields/quest scripts/body groups, '
          'locales/type/deletion/duplicate guards, headers and idempotence'
          + ('; official81-amulet census and all3 own addons verified' if installed else '; installed source unavailable'))


if __name__ == '__main__':
    main()
