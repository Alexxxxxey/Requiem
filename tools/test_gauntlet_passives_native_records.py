#!/usr/bin/env python3
"""Twenty-two exact armored hand links preserve aliases, scripts and native data."""
import hashlib
import json
from pathlib import Path
import struct
import tempfile

from build_ingredient_harvest_patch import Record, header_count, one, records, sub
from build_staff_records import (ADDONS, EN_NAMES, ROOT, SOURCE, build,
                                build_gauntlet_overrides, read_gauntlet_config, read_gauntlet_source,
                                read_boot_config, read_boot_source, read_shield_config, read_shield_source,
                                read_greaves_config, read_greaves_source,
                                read_unenchanted_armor_config, read_unenchanted_armor_source)
from test_boot_passives_native_records import changed_field, denied, edited


SPECS = {
    'left cloth horny fist bracer': (9, 'dynamic horny fist_en', 'requiem_horn_cloth_l_en',
                                    'Left Cloth Bracer of the Horny Fist'),
    'right cloth horny fist bracer': (10, 'dynamic horny fist_en', 'requiem_horn_cloth_r_en',
                                     'Right Cloth Bracer of the Horny Fist'),
    'left_horny_fist_gauntlet': (6, 'dynamic horny fist_en', 'requiem_horn_netch_l_en',
                               'Left Gauntlet of the Horny Fist'),
    'right horny fist gauntlet': (7, 'dynamic horny fist_enu', 'requiem_horn_netch_r_en',
                                'Right Gauntlet of the Horny Fist'),
    'lbonemold brace of horny fist': (9, 'dynamic horny fist_en', 'requiem_horn_bone_l_en',
                                    'Bonemold Bracer of the Horny Fist'),
    'rbonemold bracer of horny fist': (10, 'dynamic horny fist_en', 'requiem_horn_bone_r_en',
                                     'Bonemold Bracer of the Horny Fist'),
    'gauntlet _horny_fist_l': (6, 'masterful horny fist_en', 'requiem_horn_netch_hi_l_en',
                             'Left Gauntlet of the Horny Fist'),
    'gauntlet_horny_fist_r': (7, 'masterful horny fist_en', 'requiem_horn_netch_hi_r_en',
                            'Right Gauntlet of the Horny Fist'),
    'left gauntlet of the horny fist': (6, 'masterful horny fist_en', 'requiem_horn_chitin_l_en',
                                      'Left Gauntlet of the Horny Fist'),
    'right gauntlet of horny fist': (7, 'masterful horny fist_en', 'requiem_horn_chitin_r_en',
                                    'Right Gauntlet of the Horny Fist'),
}
HORNY_IDS = set(SPECS)
SPECS.update({
    'boneweave gauntlet': (6, 'boneweave_en', 'requiem_gauntlet_boneweave_en', 'Boneweave Gauntlet'),
    'bonedancer gauntlet': (7, 'bonedancer_en', 'requiem_gauntlet_bonedancer_en', 'Bonedancer Gauntlet'),
    'gauntlet_of_glory_left': (6, 'glory_left_en', 'requiem_gauntlet_glory_l_en', 'Left Gauntlet of Glory'),
    'gauntlet_of_glory_right': (7, 'glory_right_en', 'requiem_gauntlet_glory_r_en', 'Right Gauntlet of Glory'),
    'indoril_almalexia_gauntlet_l': (6, 'her left gauntlet_en', 'requiem_gauntlet_hand_l_en',
                                   "Her Hand's Left Gauntlet"),
    'indoril_almalexia_gauntlet_r': (7, 'her right gauntlet_en', 'requiem_gauntlet_hand_r_en',
                                   "Her Hand's Right Gauntlet"),
    'gauntlet_fists_l_unique': (6, "randagulf's agility", 'requiem_gauntlet_randagulf_l_en',
                              'Left Fist of Randagulf'),
    'gauntlet_fists_r_unique': (7, "randagulf's strength", 'requiem_gauntlet_randagulf_r_en',
                              'Right Fist of Randagulf'),
    'wraithguard': (7, 'wraithguard_en', 'requiem_gauntlet_wraithguard_en', 'Wraithguard'),
    'wraithguard_jury_rig': (6, 'wraithguard_en', 'requiem_gauntlet_wraithguard_en', 'Wraithguard'),
})
PREVIOUS_HAND_IDS = set(SPECS)
SPECS.update({
    'slave_bracer_left': (9, 'slave_bracer_en', 'requiem_gauntlet_slave_l_en', 'Left Slave Bracer'),
    'slave_bracer_right': (10, 'slave_bracer_en', 'requiem_gauntlet_slave_r_en', 'Right Slave Bracer'),
})
EXPECTED = {rid: {'type': kind, 'enchantment': original, 'replacement': replacement,
                  'sourceFile': 'Tribunal.esm' if rid.startswith('indoril_almalexia_') else 'Morrowind.esm'}
            for rid, (kind, original, replacement, _) in SPECS.items()}
REMAINING = set()
SOURCE_ENCHANTMENTS = {spec[1] for spec in SPECS.values()}
OTHER_SOURCE_EFFECTS = {
    'slave_bracer_en': [(19, -1, -1, 0, 0, 1, 3, 3)],
    'boneweave_en': [(3, -1, -1, 0, 0, 1, 10, 10)],
    'bonedancer_en': [(79, -1, 3, 0, 0, 1, 5, 5)],
    'glory_left_en': [(83, 17, -1, 0, 0, 120, 10, 10)],
    'glory_right_en': [(83, 26, -1, 0, 0, 120, 10, 10)],
    'her left gauntlet_en': [(79, -1, 0, 0, 0, 1, 5, 5)],
    'her right gauntlet_en': [(117, -1, -1, 0, 0, 1, 5, 5)],
    "randagulf's agility": [(79, -1, 3, 0, 0, 1, 20, 20)],
    "randagulf's strength": [(79, -1, 0, 0, 0, 1, 20, 20)],
    'wraithguard_en': [(3, -1, -1, 0, 0, 0, 10, 10), (68, -1, -1, 0, 0, 0, 20, 20),
                      (95, -1, -1, 0, 0, 0, 50, 50), (92, -1, -1, 0, 0, 0, 10, 10),
                      (90, -1, -1, 0, 0, 0, 10, 10), (91, -1, -1, 0, 0, 0, 10, 10),
                      (93, -1, -1, 0, 0, 0, 10, 10), (97, -1, -1, 0, 0, 0, 10, 10)],
}
WRAITH_SCRIPTS = {'wraithguard': b'wraithguardScript\0', 'wraithguard_jury_rig': b'ouch_wraithguard\0'}


def assert_only_link(before, after, english_new=False):
    assert after.kind == before.kind == b'ARMO' and after.rid == before.rid
    assert (after.flags, after.unknown) == (before.flags, before.unknown)
    replacement = EXPECTED[before.rid]['replacement'].encode('ascii') + b'\0'
    expected = []
    found = False
    for tag, value in before.fields:
        if tag == 'ENAM':
            value = replacement
            found = True
        elif tag == 'FNAM' and english_new:
            value = SPECS[before.rid][3].encode('ascii') + b'\0'
        expected.append((tag, value))
    if not found:
        expected.append(('ENAM', replacement))
    assert after.fields == expected, before.rid
    assert one(after.fields, 'AODT', 24) == one(before.fields, 'AODT', 24)


def main():
    masters = [SOURCE.with_name(name) for name in ('Morrowind.esm', 'Tribunal.esm', 'Bloodmoon.esm')]
    before_masters = {p: hashlib.sha256(p.read_bytes()).digest() for p in masters}
    before_addons = {ROOT / name: hashlib.sha256((ROOT / name).read_bytes()).digest() for name in ADDONS}
    profiles = read_gauntlet_config()
    assert profiles == EXPECTED and len(profiles) == 22
    assert {profile['type'] for profile in profiles.values()} == {6, 7, 9, 10}
    assert {rid: EN_NAMES[rid] for rid in profiles} == {rid: spec[3] for rid, spec in SPECS.items()}
    assignments = {rid: profile['replacement'] for rid, profile in profiles.items()}
    source = read_gauntlet_source(SOURCE, profiles)
    source_bytes = {rid: row.raw for rid, row in source.items()}
    winning = {}
    shared = []
    remaining = {}
    scripts = []
    for path in masters:
        for row in records(path):
            if row.kind == b'ARMO' and row.rid in profiles:
                winning[row.rid] = (path.name, row)
            elif row.kind == b'ARMO' and row.rid in REMAINING:
                remaining[row.rid] = row
            elif row.kind == b'ENCH' and row.rid in SOURCE_ENCHANTMENTS:
                shared.append(row)
            elif row.kind == b'SCPT':
                script_id = one(row.fields, 'SCHD', 52)[:32].split(b'\0', 1)[0].lower()
                if script_id in (b'wraithguardscript', b'ouch_wraithguard', b'ouch_keening', b'ouch_sunder',
                                 b'slavescript', b'eleedalscript', b'abebaalslaves'):
                    scripts.append(row)
    assert set(remaining) == REMAINING and len(scripts) == 7 and len(shared) == 13
    for rid, row in source.items():
        assert (profiles[rid]['sourceFile'], row.raw) == (winning[rid][0], winning[rid][1].raw)
        assert row.flags == 0
        if rid in WRAITH_SCRIPTS:
            assert one(row.fields, 'SCRI') == WRAITH_SCRIPTS[rid]
        else:
            assert not any(tag == 'SCRI' for tag, _ in row.fields)
    for row in shared:
        if row.rid in OTHER_SOURCE_EFFECTS:
            endt = ((2, 60, 300, 1) if row.rid in ('glory_left_en', 'glory_right_en') else
                    (3, 0, 0, 0) if row.rid.startswith('her ') else (3, 0, 0, 65534))
            assert struct.unpack('<4i', one(row.fields, 'ENDT', 16)) == endt
            assert [struct.unpack('<HbbIIIII', value) for tag, value in row.fields if tag == 'ENAM'] == OTHER_SOURCE_EFFECTS[row.rid]
            continue
        magnitude = 9 if row.rid == 'masterful horny fist_en' else 7
        cost, charge = (14, 70) if magnitude == 9 else (11, 55)
        assert struct.unpack('<4i', one(row.fields, 'ENDT', 16)) == (2, cost, charge, 1)
        # Independent native source contract: Fortify HandToHand skill26,
        # Self, fixed7/9 for30s. Do not confuse H2H with Acrobatics/Athletics.
        assert [struct.unpack('<HbbIIIII', value) for tag, value in row.fields if tag == 'ENAM'] == [
            (83, 26, -1, 0, 0, 30, magnitude, magnitude)]
    for row in scripts:
        script_id = one(row.fields, 'SCHD', 52)[:32].split(b'\0', 1)[0].lower()
        script_source = one(row.fields, 'SCTX').decode('cp1251')
        if script_id in (b'slavescript', b'eleedalscript', b'abebaalslaves'):
            assert 'drop slave_bracer_left 1' in script_source.lower()
            assert 'drop slave_bracer_right 1' in script_source.lower()
            if script_id == b'abebaalslaves':
                assert 'HT_SlaveRebellion >= 50' in script_source
            else:
                assert 'slaveStatus == 3' in script_source
            continue
        assert 'wraithguardEquipped' in script_source
        if script_id == b'ouch_wraithguard':
            assert 'Random 25' in script_source and '-200 - extraDamage' in script_source
            assert 'player->ModHealth extraDamage' in script_source and 'doOnce' in script_source
        elif script_id in (b'ouch_keening', b'ouch_sunder'):
            assert 'wraithguardEquipped == 0' in script_source and 'ModCurrentHealth' in script_source
    assert assignments['wraithguard'] == assignments['wraithguard_jury_rig']
    boots = read_boot_source(SOURCE, read_boot_config())
    shields = read_shield_source(SOURCE, read_shield_config())
    greaves = read_greaves_source(SOURCE, read_greaves_config())
    cleared = read_unenchanted_armor_source(SOURCE, read_unenchanted_armor_config())
    assert (len(boots), len(shields), len(greaves), len(cleared)) == (8, 23, 2, 18)
    assert not set(source).intersection(set(boots) | set(shields) | set(greaves) | set(cleared))
    specimen_id = 'left cloth horny fist bracer'
    specimen = source[specimen_id]
    foreign = shared + scripts + list(remaining.values()) + list(boots.values()) + list(shields.values()) + [
        *greaves.values(), *cleared.values(),
        changed_field(specimen, 'NAME', b'foreign_hand_same_horny_fist_ench\0'),
        Record(b'CLOT', sub('NAME', specimen_id.encode() + b'\0') + sub('CTDT', bytes(12))),
        Record(b'WEAP', sub('NAME', specimen_id.encode() + b'\0') + sub('WPDT', bytes(32))),
    ]
    foreign_bytes = [row.raw for row in foreign]
    for mode in ('missing', 'native', 'cleared', 'private', 'requiem-fields'):
        current = []
        for row in source.values():
            if mode == 'native':
                current.append(row)
            elif mode == 'cleared':
                current.append(edited(row, [(tag, value) for tag, value in row.fields if tag != 'ENAM']))
            elif mode == 'private':
                current.append(changed_field(row, 'ENAM', assignments[row.rid].encode() + b'\0'))
            elif mode == 'requiem-fields':
                data = one(row.fields, 'AODT', 24)
                modified = changed_field(row, 'AODT', data[:4] + struct.pack('<fiiii', 17.5, 9876, 543, 210, 123))
                fields = modified.fields
                if not any(tag == 'SCRI' for tag, _ in fields):
                    fields = fields + [('SCRI', b'requiem_test_script\0')]
                current.append(edited(modified, fields, flags=0x400))
        old = {row.rid: row for row in current}
        initial = foreign[:1] + current + foreign[1:]
        for english in (False, True):
            result = build_gauntlet_overrides(initial, source, english, assignments)
            assert len(result) == len(initial) + (22 if mode == 'missing' else 0)
            assert [r.raw for r in result if not (r.kind == b'ARMO' and r.rid in source)] == foreign_bytes
            for row in result:
                if row.kind == b'ARMO' and row.rid in source:
                    assert_only_link(old.get(row.rid, source[row.rid]), row,
                                     english_new=english and mode == 'missing')
            assert [r.raw for r in build_gauntlet_overrides(result, source, english, assignments)] == [r.raw for r in result]
    assert {rid: row.raw for rid, row in source.items()} == source_bytes
    single = {specimen_id: specimen}
    single_assignment = {specimen_id: assignments[specimen_id]}
    denied(lambda: build_gauntlet_overrides([], single))
    denied(lambda: build_gauntlet_overrides([], {}, assignments=single_assignment))
    denied(lambda: build_gauntlet_overrides([], source, assignments={rid: assignments[specimen_id] for rid in source}))
    # Only the two reviewed Wraithguard forms may share a private link. A third
    # item borrowing it or an accidental merge of old Horny Fist sources fails.
    denied(lambda: build_gauntlet_overrides([], source,
           assignments={**assignments, specimen_id: assignments['wraithguard']}))
    second = 'right cloth horny fist bracer'
    denied(lambda: build_gauntlet_overrides([], source,
           assignments={**assignments, second: assignments[specimen_id]}))
    for value in ('', b'not-a-string', 'bad\0id', '非ASCII'):
        denied(lambda: build_gauntlet_overrides([], single, assignments={specimen_id: value}))
    denied(lambda: build_gauntlet_overrides([specimen, specimen], single, assignments=single_assignment))
    denied(lambda: build_gauntlet_overrides([], {specimen_id: edited(specimen, kind=b'CLOT')}, assignments=single_assignment))
    duplicate = edited(specimen, specimen.fields + [('ENAM', b'wrong_en\0')])
    denied(lambda: build_gauntlet_overrides([duplicate], single, assignments=single_assignment))
    denied(lambda: build_gauntlet_overrides([], {specimen_id: duplicate}, assignments=single_assignment))
    for deleted in (edited(specimen, flags=0x20), edited(specimen, specimen.fields + [('DELE', bytes(4))])):
        denied(lambda: build_gauntlet_overrides([deleted], single, assignments=single_assignment))
        denied(lambda: build_gauntlet_overrides([], {specimen_id: deleted}, assignments=single_assignment))
    for armor_type in (0, 1, 2, 3, 4, 5, 6, 7, 8, 10):
        wrong = changed_field(specimen, 'AODT', struct.pack('<i', armor_type) + one(specimen.fields, 'AODT', 24)[4:])
        denied(lambda: build_gauntlet_overrides([wrong], single, assignments=single_assignment))
        if armor_type not in (6, 7, 9, 10):
            denied(lambda: build_gauntlet_overrides([], {specimen_id: wrong}, assignments=single_assignment))
    for rid in profiles:
        denied(lambda: read_gauntlet_source(SOURCE, {rid: {**profiles[rid], 'enchantment': 'wrong_en'}}))
        denied(lambda: read_gauntlet_source(SOURCE, {rid: {**profiles[rid], 'type': 8}}))
        changed_allowed_type = 7 if profiles[rid]['type'] != 7 else 6
        denied(lambda: read_gauntlet_source(SOURCE, {rid: {**profiles[rid], 'type': changed_allowed_type}}))
        denied(lambda: read_gauntlet_source(SOURCE, {rid: {**profiles[rid], 'sourceFile': 'Foreign.esm'}}))
        denied(lambda: read_gauntlet_source(SOURCE, {rid: {**profiles[rid], 'sourceFile':
               'Morrowind.esm' if profiles[rid]['sourceFile'] == 'Tribunal.esm' else 'Tribunal.esm'}}))
    with tempfile.TemporaryDirectory(prefix='requiem-gauntlets-native-') as directory:
        temp = Path(directory)
        header = Record(b'TES3', sub('HEDR', bytes(300)))
        synthetic = temp / 'Morrowind.esm'
        for bad_rows in ([], [duplicate], [specimen, specimen],
                         [changed_field(specimen, 'ENAM', b'wrong_en\0')], [edited(specimen, kind=b'CLOT')]):
            synthetic.write_bytes(header_count(header, len(bad_rows)).raw + b''.join(r.raw for r in bad_rows))
            denied(lambda: read_gauntlet_source(synthetic, {specimen_id: profiles[specimen_id]}))
        # Exercise shared-link rejection in the actual config reader, without
        # mutating the root config. Existing scalar-family guards stay separate.
        config_path = temp / 'scripts' / 'Requiem' / 'balance_config.lua'
        config_path.parent.mkdir(parents=True)
        config_path.write_text('local c=dofile(%s)\n'
                               'local p=c.enchantingMvp.gauntletPassives.profiles\n'
                               'p[2].enchantmentId=p[1].enchantmentId\nreturn c\n'
                               % json.dumps(str(ROOT / 'scripts/Requiem/balance_config.lua')))
        denied(lambda: read_gauntlet_config(temp))
        for name in ADDONS:
            path = ROOT / name
            initial = list(records(path))
            old = {r.rid: r for r in initial if r.kind == b'ARMO' and r.rid in source}
            english = name == 'Requiem_EN.omwaddon'
            data = build(path, {}, {}, english, gauntlets=source, gauntlet_assignments=assignments)
            copy = temp / name
            copy.write_bytes(data)
            result = list(records(copy))
            assert one(result[0].fields, 'HEDR', 300)[:296] == one(initial[0].fields, 'HEDR', 300)[:296]
            assert struct.unpack_from('<I', one(result[0].fields, 'HEDR', 300), 296)[0] == len(result) - 1
            unaffected = lambda rows: [r.raw for r in rows[1:] if not (r.kind == b'ARMO' and r.rid in source)]
            assert unaffected(result) == unaffected(initial)
            targets = [r for r in result if r.kind == b'ARMO' and r.rid in source]
            assert len(targets) == 22
            for row in targets:
                assert_only_link(old.get(row.rid, source[row.rid]), row,
                                 english_new=english and row.rid not in old)
                if row.rid in PREVIOUS_HAND_IDS and row.rid in old:
                    assert row.raw == old[row.rid].raw
            assert build(copy, {}, {}, english, gauntlets=source, gauntlet_assignments=assignments) == data
            denied(lambda: build(path, {}, {}, gauntlets=source, gauntlet_assignments=assignments,
                                  unenchanted_armor=source))
    assert {p: hashlib.sha256(p.read_bytes()).digest() for p in masters} == before_masters
    assert {p: hashlib.sha256(p.read_bytes()).digest() for p in before_addons} == before_addons
    print('PASS: twenty-two exact Armor6/7/9/10 private links; original H2H26/native DrainMagicka3/payload evidence, '
          'source/master/ENAM checks, reviewed Wraithguard alias/quest and Slave freeing scripts preserved, '
          'all3 addon generations/idempotence, physical fields/flags/scripts/names/IDs/order and same-name CLOT/WEAP preserved; '
          'no master/addon writes')


if __name__ == '__main__':
    main()
