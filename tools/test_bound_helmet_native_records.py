#!/usr/bin/env python3
"""Seven selected Bound Armor helmets share the existing native ARMO adapter."""
import hashlib
from pathlib import Path
import struct
import tempfile

from build_ingredient_harvest_patch import Record, header_count, one, records, sub
from build_staff_records import (ADDONS, EN_NAMES, ROOT, SOURCE, build,
                                build_helmet_overrides, read_helmet_config, read_helmet_source,
                                read_boot_config, read_apparel_config)
from test_boot_passives_native_records import changed_field, denied, edited


SPECS = {
    'demon helm': ('bound gauntlets_en', 'requiem_helm_demon_en', 'Demon Helm'),
    'devil helm': ('devil helm_en', 'requiem_helm_devil_en', 'Devil Helm'),
    'fiend helm': ('fiend_helm_en', 'requiem_helm_fiend_en', 'Fiend Helm'),
    'demon cephalopod': ('bound cuirass_en', 'requiem_helm_demon_ceph_en', 'Demon Cephalopod Helm'),
    'devil cephalopod helm': ('devil cephalopod', 'requiem_helm_devil_ceph_en', 'Devil Cephalopod Helm'),
    'demon mole crab': ('bound boots_en', 'requiem_helm_demon_crab_en', 'Demon Mole Crab Helm'),
    'devil mole crab helm': ('devil mole crab', 'requiem_helm_devil_crab_en', 'Devil Mole Crab Helm'),
}
EXPECTED = {rid: {'type': 0, 'enchantment': original, 'replacement': replacement,
                  'sourceFile': 'Morrowind.esm'}
            for rid, (original, replacement, _) in SPECS.items()}
SOURCE_ENDT = {
    'bound gauntlets_en': (2, 6, 30, 1), 'bound cuirass_en': (2, 6, 30, 1),
    'bound boots_en': (2, 6, 30, 1), 'devil helm_en': (2, 131, 655, 1),
    'fiend_helm_en': (2, 11, 55, 1), 'devil cephalopod': (2, 131, 655, 1),
    'devil mole crab': (2, 131, 655, 1),
}
SOURCE_EFFECTS = {
    'bound gauntlets_en': [(131, -1, -1, 0, 0, 60, 1, 1)],
    'bound cuirass_en': [(127, -1, -1, 0, 0, 60, 1, 1)],
    'bound boots_en': [(129, -1, -1, 0, 0, 60, 1, 1)],
    'devil helm_en': [(68, -1, -1, 0, 0, 10, 20, 30), (131, -1, -1, 0, 0, 60, 1, 1)],
    'fiend_helm_en': [(131, -1, -1, 0, 0, 60, 1, 1), (5, -1, -1, 0, 0, 10, 3, 3)],
    'devil cephalopod': [(67, -1, -1, 0, 0, 10, 20, 30), (127, -1, -1, 0, 0, 60, 1, 1)],
    'devil mole crab': [(67, -1, -1, 0, 0, 10, 20, 30), (129, -1, -1, 0, 0, 60, 1, 1)],
}


def only_link(before, after, english_new=False):
    assert after.kind == before.kind == b'ARMO' and after.rid == before.rid
    assert (after.flags, after.unknown) == (before.flags, before.unknown)
    expected = []
    for tag, value in before.fields:
        if tag == 'ENAM':
            value = EXPECTED[before.rid]['replacement'].encode('ascii') + b'\0'
        elif tag == 'FNAM' and english_new:
            value = SPECS[before.rid][2].encode('ascii') + b'\0'
        expected.append((tag, value))
    if not any(tag == 'ENAM' for tag, _ in expected):
        expected.append(('ENAM', EXPECTED[before.rid]['replacement'].encode('ascii') + b'\0'))
    assert after.fields == expected, before.rid
    # Includes weight, price, health, enchant capacity and armor rating.
    assert one(after.fields, 'AODT', 24) == one(before.fields, 'AODT', 24)


def main():
    masters = [SOURCE.with_name(n) for n in ('Morrowind.esm', 'Tribunal.esm', 'Bloodmoon.esm')]
    paths = masters + [ROOT / n for n in ADDONS]
    before_hashes = {p: hashlib.sha256(p.read_bytes()).digest() for p in paths}
    all_profiles = read_helmet_config()
    profiles = {rid: all_profiles[rid] for rid in SPECS}
    # First11 passive sources, this7-item selector cohort and the final7
    # passive identities share one native writer; keep this cohort exact.
    assert profiles == EXPECTED and len(all_profiles) == 25
    assert len(read_boot_config()) == 8
    assert not set(SPECS).intersection(read_boot_config())
    assert not set(SPECS).intersection(read_apparel_config())
    assert {rid: EN_NAMES[rid] for rid in SPECS} == {rid: row[2] for rid, row in SPECS.items()}
    assignments = {rid: row['replacement'] for rid, row in profiles.items()}
    assert len(set(assignments.values())) == 7
    assert all(len(value) <= 31 for value in assignments.values())
    source = read_helmet_source(SOURCE, profiles)
    master_source, shared, unrelated = {}, {}, []
    for path in masters:
        for row in records(path):
            if row.kind == b'ARMO' and row.rid in SPECS:
                master_source[row.rid] = row
                assert path == SOURCE
            elif row.kind == b'ENCH' and row.rid in SOURCE_ENDT:
                shared[row.rid] = row
            elif row.kind == b'ARMO' and row.rid in ('daedric_helm', 'steel_helm', 'bound_helm'):
                unrelated.append(row)
    assert len(master_source) == len(shared) == 7 and unrelated
    for rid, row in source.items():
        assert row.raw == master_source[rid].raw
        assert row.flags == 0 and not any(tag in ('SCRI', 'DELE') for tag, _ in row.fields)
    for rid, row in shared.items():
        assert struct.unpack('<4i', one(row.fields, 'ENDT', 16)) == SOURCE_ENDT[rid]
        assert [struct.unpack('<Hbb5i', v) for t, v in row.fields if t == 'ENAM'] == SOURCE_EFFECTS[rid]
    specimen = source['devil helm']
    foreign = list(shared.values()) + unrelated + [
        changed_field(specimen, 'NAME', b'foreign_helmet_same_devil_ench\0'),
        Record(b'CLOT', sub('NAME', b'devil helm\0') + sub('CTDT', bytes(12))),
    ]
    foreign_bytes = [row.raw for row in foreign]
    for mode in ('missing', 'native', 'cleared', 'private', 'requiem-fields'):
        current = []
        for rid, row in source.items():
            if mode == 'native':
                current.append(row)
            elif mode == 'cleared':
                current.append(edited(row, [(t, v) for t, v in row.fields if t != 'ENAM']))
            elif mode == 'private':
                current.append(changed_field(row, 'ENAM', assignments[rid].encode() + b'\0'))
            elif mode == 'requiem-fields':
                aodt = one(row.fields, 'AODT', 24)
                changed = changed_field(row, 'AODT', aodt[:4] + struct.pack('<fiiii', 17.5, 9876, 543, 210, 123))
                current.append(edited(changed, changed.fields + [('SCRI', b'requiem_test_script\0')], flags=0x400))
        old = {row.rid: row for row in current}
        initial = foreign[:1] + current + foreign[1:]
        for english in (False, True):
            result = build_helmet_overrides(initial, source, english, assignments)
            assert len(result) == len(initial) + (7 if mode == 'missing' else 0)
            assert [r.raw for r in result if not (r.kind == b'ARMO' and r.rid in SPECS)] == foreign_bytes
            for row in result:
                if row.kind == b'ARMO' and row.rid in SPECS:
                    only_link(old.get(row.rid, source[row.rid]), row, english and mode == 'missing')
            assert [r.raw for r in build_helmet_overrides(result, source, english, assignments)] == [r.raw for r in result]
    single = {'devil helm': specimen}
    single_assignment = {'devil helm': assignments['devil helm']}
    denied(lambda: build_helmet_overrides([], single))
    denied(lambda: build_helmet_overrides([], {}, assignments=single_assignment))
    denied(lambda: build_helmet_overrides([specimen, specimen], single, assignments=single_assignment))
    denied(lambda: build_helmet_overrides([], source, assignments={rid: assignments['devil helm'] for rid in SPECS}))
    denied(lambda: build_helmet_overrides([], single, assignments=single_assignment,
                                        names={'devil helm': {'ru': 'Шлем', 'en': 'Helm'}}))
    for value in ('', 'devil helm_en', 'bad\0id', '非ASCII'):
        denied(lambda: build_helmet_overrides([], single, assignments={'devil helm': value}))
    duplicate = edited(specimen, specimen.fields + [('ENAM', b'wrong_en\0')])
    for row in (edited(specimen, kind=b'CLOT'), edited(specimen, flags=0x20), duplicate,
                edited(specimen, specimen.fields + [('DELE', bytes(4))])):
        denied(lambda: build_helmet_overrides([], {'devil helm': row}, assignments=single_assignment))
    for kind in range(1, 11):
        wrong = changed_field(specimen, 'AODT', struct.pack('<i', kind) + one(specimen.fields, 'AODT', 24)[4:])
        denied(lambda: build_helmet_overrides([wrong], single, assignments=single_assignment))
        denied(lambda: build_helmet_overrides([], {'devil helm': wrong}, assignments=single_assignment))
    for rid, row in profiles.items():
        for key, value in (('type', 5), ('enchantment', 'wrong_en'), ('sourceFile', 'Tribunal.esm'),
                           ('sourceFile', 'Foreign.esm')):
            denied(lambda: read_helmet_source(SOURCE, {rid: {**row, key: value}}))
    with tempfile.TemporaryDirectory(prefix='requiem-bound-helmets-native-') as directory:
        temp = Path(directory)
        header = Record(b'TES3', sub('HEDR', bytes(300)))
        synthetic = temp / 'Morrowind.esm'
        for rows in ([], [duplicate], [specimen, specimen], [changed_field(specimen, 'ENAM', b'wrong_en\0')]):
            synthetic.write_bytes(header_count(header, len(rows)).raw + b''.join(r.raw for r in rows))
            denied(lambda: read_helmet_source(synthetic, {'devil helm': profiles['devil helm']}))
        for name in ADDONS:
            path = ROOT / name
            initial = list(records(path))
            old = {r.rid: r for r in initial if r.kind == b'ARMO' and r.rid in SPECS}
            english = name == 'Requiem_EN.omwaddon'
            data = build(path, {}, {}, english, helmets=source, helmet_assignments=assignments)
            copy = temp / name
            copy.write_bytes(data)
            result = list(records(copy))
            assert one(result[0].fields, 'HEDR', 300)[:296] == one(initial[0].fields, 'HEDR', 300)[:296]
            assert struct.unpack_from('<I', one(result[0].fields, 'HEDR', 300), 296)[0] == len(result) - 1
            unaffected = lambda rows: [r.raw for r in rows[1:] if not (r.kind == b'ARMO' and r.rid in SPECS)]
            assert unaffected(result) == unaffected(initial)
            targets = [r for r in result if r.kind == b'ARMO' and r.rid in SPECS]
            assert len(targets) == 7
            for row in targets:
                only_link(old.get(row.rid, source[row.rid]), row, english and row.rid not in old)
            assert build(copy, {}, {}, english, helmets=source, helmet_assignments=assignments) == data
    assert {p: hashlib.sha256(p.read_bytes()).digest() for p in paths} == before_hashes
    print('PASS: seven exact Armor0 Bound Armor selectors, separate private ENCH links, '
          'Boots5/CLOT separation, original native payloads/Reflect/physicals/styles untouched, '
          'source/type/link/scope/deletion denials; temporary3-addon headers/order/idempotence, '
          'all masters and installed addons unchanged')


if __name__ == '__main__':
    main()
