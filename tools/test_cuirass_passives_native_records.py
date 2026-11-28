#!/usr/bin/env python3
"""Validate the first ten cuirass links through temporary native builds only."""
import hashlib
import json
from pathlib import Path
import struct
import tempfile

from build_ingredient_harvest_patch import Record, header_count, one, records, sub
from build_staff_records import (ADDONS, EN_NAMES, ROOT, SOURCE, build,
                                build_cuirass_overrides, read_cuirass_config,
                                read_cuirass_source, read_helmet_config, read_helmet_source,
                                read_boot_config, read_boot_source,
                                read_gauntlet_config, read_gauntlet_source,
                                read_greaves_config, read_greaves_source,
                                read_shield_config, read_shield_source,
                                read_unenchanted_armor_config, read_unenchanted_armor_source)
from test_boot_passives_native_records import changed_field, denied, edited


SPECS = {
    'merisan_cuirass': ('rest of st. merris_en', 'requiem_cuirass_merisan_en', 'Merisan Cuirass'),
    'the_chiding_cuirass': ('weariness_en', 'requiem_cuirass_chiding_en', 'The Chiding Cuirass'),
    'heart wall': ('great resist magicka_en', 'requiem_cuirass_heartwall_en', 'Heart Wall'),
    'chest of fire': ('fire shield_en', 'requiem_cuirass_fire_en', 'Chest of Fire'),
    'daedric_cuirass_htab': ('theranafeather_en_uniq', 'requiem_cuirass_therana_en', 'Daedric Cuirass'),
    'dreugh_cuirass_ttrm': ('daedric endurance_en', 'requiem_cuirass_dreugh_en', 'Dreugh Cuirass'),
    'erur_dan_cuirass_unique': ('renewal_en', 'requiem_cuirass_erur_dan_en', "Erur-Dan's Cuirass"),
    'mountain spirit': ('protector_en', 'requiem_cuirass_mountain_en', 'Mountain Spirit'),
    'ebony_cuirass_soscean': ('cuirass_soscean_en', 'requiem_cuirass_soscean_en', "Soscean's Cuirass"),
    'indoril_almalexia_cuirass': ('her curiass_en', 'requiem_cuirass_hand_en', "Her Hand's Cuirass"),
}
TRIBUNAL = {'ebony_cuirass_soscean', 'indoril_almalexia_cuirass'}
EXPECTED = {rid: {'type': 1, 'enchantment': original, 'replacement': replacement,
                  'sourceFile': 'Tribunal.esm' if rid in TRIBUNAL else 'Morrowind.esm'}
            for rid, (original, replacement, _) in SPECS.items()}
SOURCE_ENDT = {
    'rest of st. merris_en': (2, 6, 30, 1), 'weariness_en': (2, 1, 5, 1),
    'great resist magicka_en': (2, 30, 150, 1), 'fire shield_en': (2, 2, 10, 1),
    'theranafeather_en_uniq': (3, 0, 0, 65534), 'daedric endurance_en': (2, 30, 150, 1),
    'renewal_en': (2, 4, 20, 65535), 'protector_en': (3, 0, 0, 65534),
    'cuirass_soscean_en': (3, 0, 0, 0), 'her curiass_en': (3, 0, 0, 0),
}
SOURCE_EFFECTS = {
    'rest of st. merris_en': [(77, -1, -1, 0, 0, 20, 1, 10)],
    'weariness_en': [(20, -1, -1, 2, 0, 1, 1, 10)],
    'great resist magicka_en': [(93, -1, -1, 0, 0, 10, 30, 30)],
    'fire shield_en': [(4, -1, -1, 0, 0, 5, 3, 3)],
    'theranafeather_en_uniq': [(8, -1, -1, 0, 0, 0, 50, 50)],
    'daedric endurance_en': [(79, -1, 5, 0, 0, 60, 10, 10)],
    'renewal_en': [(75, -1, -1, 0, 0, 1, 11, 11), (77, -1, -1, 0, 0, 1, 20, 20)],
    'protector_en': [(3, -1, -1, 0, 0, 1, 10, 10)],
    'cuirass_soscean_en': [(80, -1, -1, 0, 0, 1, 50, 50)],
    'her curiass_en': [(83, 3, -1, 0, 0, 1, 10, 10)],
}


def assert_only_link(before, after, english_new=False):
    assert after.kind == before.kind == b'ARMO' and after.rid == before.rid
    assert (after.flags, after.unknown) == (before.flags, before.unknown)
    replacement = EXPECTED[before.rid]['replacement'].encode('ascii') + b'\0'
    expected = [(tag, replacement if tag == 'ENAM' else
                 SPECS[before.rid][2].encode('ascii') + b'\0' if tag == 'FNAM' and english_new else value)
                for tag, value in before.fields]
    if not any(tag == 'ENAM' for tag, _ in before.fields):
        expected.append(('ENAM', replacement))
    assert after.fields == expected, before.rid
    assert one(after.fields, 'AODT', 24) == one(before.fields, 'AODT', 24)


def main():
    masters = [SOURCE.with_name(name) for name in ('Morrowind.esm', 'Tribunal.esm', 'Bloodmoon.esm')]
    protected = masters + [ROOT / name for name in ADDONS]
    hashes = {path: hashlib.sha256(path.read_bytes()).digest() for path in protected}
    all_profiles = read_cuirass_config()
    assert set(EXPECTED).issubset(all_profiles), 'First ten reviewed cuirasses remain enrolled'
    profiles = {rid: all_profiles[rid] for rid in EXPECTED}
    assert {rid: {**p, 'enchantment': p['enchantment'].lower()} for rid, p in profiles.items()} == EXPECTED
    assert {rid: EN_NAMES[rid] for rid in profiles} == {rid: row[2] for rid, row in SPECS.items()}
    assignments = {rid: p['replacement'] for rid, p in profiles.items()}
    assert len(profiles) == len(set(assignments.values())) == 10
    source = read_cuirass_source(SOURCE, profiles)
    source_bytes = {rid: row.raw for rid, row in source.items()}
    winning, shared, other_cuirasses, scripts = {}, {}, {}, []
    for path in masters:
        for row in records(path):
            if row.kind == b'ARMO' and row.rid in profiles:
                winning[row.rid] = row
            elif row.kind == b'ARMO' and struct.unpack_from('<i', one(row.fields, 'AODT', 24))[0] == 1:
                other_cuirasses[row.rid] = row
            elif row.kind == b'ENCH' and row.rid in SOURCE_ENDT:
                shared[row.rid] = row
            elif row.kind == b'SCPT' and one(row.fields, 'SCHD', 52)[:32].split(b'\0', 1)[0].lower() == b'ordinatoruniform':
                scripts.append(row)
    assert set(shared) == set(SOURCE_ENDT) and len(scripts) == 1 and other_cuirasses
    for rid, row in source.items():
        assert row.raw == winning[rid].raw and row.flags == 0
        assert [value for tag, value in row.fields if tag == 'SCRI'] == (
            [b'OrdinatorUniform\0'] if rid == 'indoril_almalexia_cuirass' else [])
    for rid, row in shared.items():
        assert struct.unpack('<4i', one(row.fields, 'ENDT', 16)) == SOURCE_ENDT[rid]
        assert [struct.unpack('<HbbIIIII', value) for tag, value in row.fields if tag == 'ENAM'] == SOURCE_EFFECTS[rid]
    previous = {}
    for read_config, read_source in ((read_helmet_config, read_helmet_source), (read_boot_config, read_boot_source),
                                     (read_gauntlet_config, read_gauntlet_source), (read_greaves_config, read_greaves_source),
                                     (read_shield_config, read_shield_source),
                                     (read_unenchanted_armor_config, read_unenchanted_armor_source)):
        previous.update(read_source(SOURCE, read_config()))
    assert 'daedric_greaves_htab' in previous and not set(previous).intersection(source)
    specimen_id = 'indoril_almalexia_cuirass'
    specimen = source[specimen_id]
    foreign = list(shared.values()) + scripts + list(other_cuirasses.values()) + list(previous.values()) + [
        changed_field(specimen, 'NAME', b'foreign_cuirass_same_enchantment\0'),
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
                    fields += [('SCRI', b'requiem_test_script\0')]
                current.append(edited(modified, fields, flags=0x400))
        old = {row.rid: row for row in current}
        initial = foreign[:1] + current + foreign[1:]
        for english in (False, True):
            result = build_cuirass_overrides(initial, source, english, assignments)
            assert len(result) == len(initial) + (10 if mode == 'missing' else 0)
            assert [r.raw for r in result if not (r.kind == b'ARMO' and r.rid in source)] == foreign_bytes
            for row in result:
                if row.kind == b'ARMO' and row.rid in source:
                    assert_only_link(old.get(row.rid, source[row.rid]), row, english and mode == 'missing')
            assert [r.raw for r in build_cuirass_overrides(result, source, english, assignments)] == [r.raw for r in result]
    assert {rid: row.raw for rid, row in source.items()} == source_bytes
    single, single_assignment = {specimen_id: specimen}, {specimen_id: assignments[specimen_id]}
    denied(lambda: build_cuirass_overrides([], single))
    denied(lambda: build_cuirass_overrides([], {}, assignments=single_assignment))
    for value in ('', b'not-a-string', 'bad\0id', '非ASCII', 'native_ench'):
        denied(lambda: build_cuirass_overrides([], single, assignments={specimen_id: value}))
    denied(lambda: build_cuirass_overrides([], source, assignments={rid: assignments[specimen_id] for rid in source}))
    denied(lambda: build_cuirass_overrides([specimen, specimen], single, assignments=single_assignment))
    denied(lambda: build_cuirass_overrides([], {specimen_id: edited(specimen, kind=b'CLOT')}, assignments=single_assignment))
    duplicate = edited(specimen, specimen.fields + [('ENAM', b'wrong_en\0')])
    for bad in (duplicate, edited(specimen, flags=0x20), edited(specimen, specimen.fields + [('DELE', bytes(4))])):
        denied(lambda: build_cuirass_overrides([bad], single, assignments=single_assignment))
        denied(lambda: build_cuirass_overrides([], {specimen_id: bad}, assignments=single_assignment))
    for armor_type in (0, 2, 3, 4, 5, 6, 7, 8, 9, 10):
        wrong = changed_field(specimen, 'AODT', struct.pack('<i', armor_type) + one(specimen.fields, 'AODT', 24)[4:])
        denied(lambda: build_cuirass_overrides([wrong], single, assignments=single_assignment))
        denied(lambda: build_cuirass_overrides([], {specimen_id: wrong}, assignments=single_assignment))
    for rid in profiles:
        denied(lambda: read_cuirass_source(SOURCE, {rid: {**profiles[rid], 'enchantment': 'wrong_en'}}))
        denied(lambda: read_cuirass_source(SOURCE, {rid: {**profiles[rid], 'type': 0}}))
        denied(lambda: read_cuirass_source(SOURCE, {rid: {**profiles[rid], 'sourceFile': 'Foreign.esm'}}))
        denied(lambda: read_cuirass_source(SOURCE, {rid: {**profiles[rid], 'sourceFile':
               'Morrowind.esm' if rid in TRIBUNAL else 'Tribunal.esm'}}))
    with tempfile.TemporaryDirectory(prefix='requiem-cuirasses-native-') as directory:
        temp = Path(directory)
        header = Record(b'TES3', sub('HEDR', bytes(300)))
        synthetic = temp / 'Tribunal.esm'
        for bad_rows in ([], [duplicate], [specimen, specimen], [changed_field(specimen, 'ENAM', b'wrong_en\0')],
                         [edited(specimen, kind=b'CLOT')], [edited(specimen, flags=0x20)]):
            synthetic.write_bytes(header_count(header, len(bad_rows)).raw + b''.join(r.raw for r in bad_rows))
            denied(lambda: read_cuirass_source(synthetic.with_name('Morrowind.esm'), {specimen_id: profiles[specimen_id]}))
        config_path = temp / 'scripts' / 'Requiem' / 'balance_config.lua'
        config_path.parent.mkdir(parents=True)
        for mutation in ('p[2].enchantmentId=p[1].enchantmentId', 'p[1].enchantmentId=p[1].sourceEnchantmentId',
                         'p[1].enchantmentId="requiem_helm_wrong_en"', 'p[1].sourceArmorType=0',
                         'p[1].sourceFile="Foreign.esm"', 'p[1].sourceFile=nil'):
            config_path.write_text('local c=dofile(%s)\nlocal p=c.enchantingMvp.cuirassPassives.profiles\n%s\nreturn c\n'
                                   % (json.dumps(str(ROOT / 'scripts/Requiem/balance_config.lua')), mutation))
            denied(lambda: read_cuirass_config(temp))
        for name in ADDONS:
            path = ROOT / name
            initial = list(records(path))
            old = {r.rid: r for r in initial if r.kind == b'ARMO' and r.rid in source}
            english = name == 'Requiem_EN.omwaddon'
            data = build(path, {}, {}, english, cuirasses=source, cuirass_assignments=assignments)
            copy = temp / name
            copy.write_bytes(data)
            result = list(records(copy))
            assert one(result[0].fields, 'HEDR', 300)[:296] == one(initial[0].fields, 'HEDR', 300)[:296]
            assert struct.unpack_from('<I', one(result[0].fields, 'HEDR', 300), 296)[0] == len(result) - 1
            unaffected = lambda rows: [r.raw for r in rows[1:] if not (r.kind == b'ARMO' and r.rid in source)]
            assert unaffected(result) == unaffected(initial)
            targets = [r for r in result if r.kind == b'ARMO' and r.rid in source]
            assert len(targets) == 10
            for row in targets:
                assert_only_link(old.get(row.rid, source[row.rid]), row, english and row.rid not in old)
            assert build(copy, {}, {}, english, cuirasses=source, cuirass_assignments=assignments) == data
            for family in ('unenchanted_armor', 'boots', 'greaves', 'gauntlets', 'helmets', 'shields'):
                denied(lambda: build(path, {}, {}, cuirasses=source, cuirass_assignments=assignments, **{family: source}))
    assert {path: hashlib.sha256(path.read_bytes()).digest() for path in protected} == hashes
    print('PASS: ten Armor1/private ENCH links, exact official source/type/ENAM, shared source payloads and '
          'OrdinatorUniform preserved, prior armor/Therana greaves and unrelated records untouched, '
          'temporary three-addon builds/header/order/idempotence; no installed writes')


if __name__ == '__main__':
    main()
