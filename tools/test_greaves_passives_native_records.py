#!/usr/bin/env python3
"""Two exact Greaves4 links preserve native armor, shared enchantments and quests."""
import hashlib
from pathlib import Path
import struct
import tempfile

from build_ingredient_harvest_patch import Record, header_count, one, records, sub
from build_staff_records import (ADDONS, EN_NAMES, ROOT, SOURCE, build,
                                build_greaves_overrides, read_greaves_config, read_greaves_source,
                                read_boot_config, read_boot_source, read_shield_config, read_shield_source,
                                read_unenchanted_armor_config, read_unenchanted_armor_source)
from test_boot_passives_native_records import changed_field, denied, edited


THERANA = 'daedric_greaves_htab'
HAND = 'indoril_almalexia_greaves'
EXPECTED = {
    THERANA: {'type': 4, 'enchantment': 'theranafeather_en_uniq',
              'replacement': 'requiem_greaves_therana_en', 'sourceFile': 'Morrowind.esm'},
    HAND: {'type': 4, 'enchantment': 'her greaves_en',
           'replacement': 'requiem_greaves_hand_en', 'sourceFile': 'Tribunal.esm'},
}
ENGLISH = {THERANA: 'Daedric Greaves', HAND: "Her Hand's Greaves"}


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
            value = ENGLISH[before.rid].encode('ascii') + b'\0'
        expected.append((tag, value))
    if not found:
        expected.append(('ENAM', replacement))
    assert after.fields == expected, before.rid
    assert one(after.fields, 'AODT', 24) == one(before.fields, 'AODT', 24)


def main():
    masters = [SOURCE.with_name(name) for name in ('Morrowind.esm', 'Tribunal.esm', 'Bloodmoon.esm')]
    before_masters = {p: hashlib.sha256(p.read_bytes()).digest() for p in masters}
    before_addons = {ROOT / name: hashlib.sha256((ROOT / name).read_bytes()).digest() for name in ADDONS}
    profiles = read_greaves_config()
    assert profiles == EXPECTED
    assert {rid: EN_NAMES[rid] for rid in profiles} == ENGLISH
    assignments = {rid: profile['replacement'] for rid, profile in profiles.items()}
    source = read_greaves_source(SOURCE, profiles)
    source_bytes = {rid: row.raw for rid, row in source.items()}
    winning = {}
    shared = []
    cuirass = None
    reward = None
    for path in masters:
        for row in records(path):
            if row.kind == b'ARMO' and row.rid in profiles:
                winning[row.rid] = (path.name, row)
            elif row.kind == b'ARMO' and row.rid == 'daedric_cuirass_htab':
                cuirass = row
            elif row.kind == b'ENCH' and row.rid in {p['enchantment'] for p in profiles.values()}:
                shared.append(row)
            elif row.kind == b'INFO' and one(row.fields, 'INAM').rstrip(b'\0') == b'20678115821225727170':
                reward = row
    assert cuirass is not None and reward is not None and len(shared) == 2
    assert one(cuirass.fields, 'ENAM').rstrip(b'\0').lower() == b'theranafeather_en_uniq'
    reward_script = one(reward.fields, 'BNAM').decode('cp1251')
    assert 'Journal HT_AurielBow 100' in reward_script
    assert 'AddItem Daedric_Cuirass_HTAB 1' in reward_script
    assert 'AddItem Daedric_Greaves_HTAB 1' in reward_script
    for rid, row in source.items():
        assert (profiles[rid]['sourceFile'], row.raw) == (winning[rid][0], winning[rid][1].raw)
        assert row.flags == 0 and not any(tag == 'SCRI' for tag, _ in row.fields)
    for row in shared:
        assert struct.unpack('<4i', one(row.fields, 'ENDT', 16)) == (
            (3, 0, 0, 65534) if row.rid == 'theranafeather_en_uniq' else (3, 0, 0, 0))
        effects = [struct.unpack('<HbbIIIII', value) for tag, value in row.fields if tag == 'ENAM']
        assert effects == ([(8, -1, -1, 0, 0, 0, 50, 50)] if row.rid == 'theranafeather_en_uniq'
                           else [(83, 2, -1, 0, 0, 1, 5, 5)])
    boots = read_boot_source(SOURCE, read_boot_config())
    shields = read_shield_source(SOURCE, read_shield_config())
    cleared = read_unenchanted_armor_source(SOURCE, read_unenchanted_armor_config())
    assert (len(boots), len(shields), len(cleared)) == (8, 23, 18)
    assert not set(source).intersection(set(boots) | set(shields) | set(cleared))
    foreign = shared + [cuirass, reward] + list(boots.values()) + list(shields.values()) + list(cleared.values()) + [
        changed_field(source[THERANA], 'NAME', b'foreign_greaves_same_therana_ench\0'),
        Record(b'CLOT', sub('NAME', THERANA.encode() + b'\0') + sub('CTDT', bytes(12))),
        Record(b'WEAP', sub('NAME', THERANA.encode() + b'\0') + sub('WPDT', bytes(32))),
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
                current.append(edited(modified, modified.fields + [('SCRI', b'requiem_test_script\0')], flags=0x400))
        old = {row.rid: row for row in current}
        initial = foreign[:1] + current + foreign[1:]
        for english in (False, True):
            result = build_greaves_overrides(initial, source, english, assignments)
            assert len(result) == len(initial) + (2 if mode == 'missing' else 0)
            assert [r.raw for r in result if not (r.kind == b'ARMO' and r.rid in source)] == foreign_bytes
            for row in result:
                if row.kind == b'ARMO' and row.rid in source:
                    assert_only_link(old.get(row.rid, source[row.rid]), row,
                                     english_new=english and mode == 'missing')
            assert [r.raw for r in build_greaves_overrides(result, source, english, assignments)] == [r.raw for r in result]
    assert {rid: row.raw for rid, row in source.items()} == source_bytes
    specimen = source[THERANA]
    single = {THERANA: specimen}
    single_assignment = {THERANA: assignments[THERANA]}
    denied(lambda: build_greaves_overrides([], single))
    denied(lambda: build_greaves_overrides([], {}, assignments=single_assignment))
    denied(lambda: build_greaves_overrides([], source, assignments={rid: assignments[THERANA] for rid in source}))
    for value in ('', b'not-a-string', 'bad\0id', '非ASCII'):
        denied(lambda: build_greaves_overrides([], single, assignments={THERANA: value}))
    denied(lambda: build_greaves_overrides([specimen, specimen], single, assignments=single_assignment))
    denied(lambda: build_greaves_overrides([], {THERANA: edited(specimen, kind=b'CLOT')}, assignments=single_assignment))
    duplicate = edited(specimen, specimen.fields + [('ENAM', b'wrong_en\0')])
    denied(lambda: build_greaves_overrides([duplicate], single, assignments=single_assignment))
    denied(lambda: build_greaves_overrides([], {THERANA: duplicate}, assignments=single_assignment))
    for deleted in (edited(specimen, flags=0x20), edited(specimen, specimen.fields + [('DELE', bytes(4))])):
        denied(lambda: build_greaves_overrides([deleted], single, assignments=single_assignment))
        denied(lambda: build_greaves_overrides([], {THERANA: deleted}, assignments=single_assignment))
    for armor_type in (0, 1, 2, 3, 5, 6, 7, 8, 9, 10):
        wrong = changed_field(specimen, 'AODT', struct.pack('<i', armor_type) + one(specimen.fields, 'AODT', 24)[4:])
        denied(lambda: build_greaves_overrides([wrong], single, assignments=single_assignment))
        denied(lambda: build_greaves_overrides([], {THERANA: wrong}, assignments=single_assignment))
    for rid in profiles:
        denied(lambda: read_greaves_source(SOURCE, {rid: {**profiles[rid], 'enchantment': 'wrong_en'}}))
        denied(lambda: read_greaves_source(SOURCE, {rid: {**profiles[rid], 'type': 5}}))
        denied(lambda: read_greaves_source(SOURCE, {rid: {**profiles[rid], 'sourceFile': 'Foreign.esm'}}))
        denied(lambda: read_greaves_source(SOURCE, {rid: {**profiles[rid], 'sourceFile':
               'Tribunal.esm' if rid == THERANA else 'Morrowind.esm'}}))
    with tempfile.TemporaryDirectory(prefix='requiem-greaves-native-') as directory:
        temp = Path(directory)
        header = Record(b'TES3', sub('HEDR', bytes(300)))
        synthetic = temp / 'Morrowind.esm'
        for bad_rows in ([], [duplicate], [specimen, specimen],
                         [changed_field(specimen, 'ENAM', b'wrong_en\0')], [edited(specimen, kind=b'CLOT')]):
            synthetic.write_bytes(header_count(header, len(bad_rows)).raw + b''.join(r.raw for r in bad_rows))
            denied(lambda: read_greaves_source(synthetic, {THERANA: profiles[THERANA]}))
        for name in ADDONS:
            path = ROOT / name
            initial = list(records(path))
            old = {r.rid: r for r in initial if r.kind == b'ARMO' and r.rid in source}
            english = name == 'Requiem_EN.omwaddon'
            data = build(path, {}, {}, english, greaves=source, greaves_assignments=assignments)
            copy = temp / name
            copy.write_bytes(data)
            result = list(records(copy))
            assert one(result[0].fields, 'HEDR', 300)[:296] == one(initial[0].fields, 'HEDR', 300)[:296]
            assert struct.unpack_from('<I', one(result[0].fields, 'HEDR', 300), 296)[0] == len(result) - 1
            unaffected = lambda rows: [r.raw for r in rows[1:] if not (r.kind == b'ARMO' and r.rid in source)]
            assert unaffected(result) == unaffected(initial)
            targets = [r for r in result if r.kind == b'ARMO' and r.rid in source]
            assert len(targets) == 2
            for row in targets:
                assert_only_link(old.get(row.rid, source[row.rid]), row,
                                 english_new=english and row.rid not in old)
            assert build(copy, {}, {}, english, greaves=source, greaves_assignments=assignments) == data
            denied(lambda: build(path, {}, {}, greaves=source, greaves_assignments=assignments,
                                  unenchanted_armor=source))
    assert {p: hashlib.sha256(p.read_bytes()).digest() for p in masters} == before_masters
    assert {p: hashlib.sha256(p.read_bytes()).digest() for p in before_addons} == before_addons
    print('PASS: two exact Greaves4 private links and official source/type/master/ENAM checks, '
          'Therana cuirass/shared Feather50/reward and Hand MediumArmor5 source preserved, '
          'all3 addon generations/idempotence, physical fields/flags/scripts/names/IDs/order unchanged, '
          'prior8boots/23shields/18snow removals/other records untouched; no master/addon writes')


if __name__ == '__main__':
    main()
