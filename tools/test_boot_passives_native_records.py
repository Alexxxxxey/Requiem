#!/usr/bin/env python3
"""Authenticate eight worn/channel boot links; preserve all other native fields."""
import hashlib
from pathlib import Path
import struct
import tempfile

from build_ingredient_harvest_patch import Record, header_count, one, records, sub
from build_staff_records import (ADDONS, EN_NAMES, ROOT, SOURCE, build,
                                build_boot_overrides, read_boot_config, read_boot_source,
                                read_apparel_config,
                                read_shield_config, read_shield_source,
                                read_unenchanted_armor_config, read_unenchanted_armor_source)


ORIGINAL = 'boots of blinding speed[unique]'
MUSEUM = 'boots of blinding speed_x'
PRIVATE = 'requiem_boots_blinding_en'
EXPECTED = {rid: {'type': 5, 'enchantment': 'blinding speed', 'replacement': PRIVATE,
                  'sourceFile': master}
            for rid, master in ((ORIGINAL, 'Morrowind.esm'), (MUSEUM, 'Tribunal.esm'))}
EXPECTED.update({rid: {'type': 5, 'enchantment': enchantment, 'replacement': replacement,
                       'sourceFile': master}
                 for rid, enchantment, replacement, master in (
                     ('conoon_chodala_boots_unique', 'wideranging_en', 'requiem_boots_conoon_en', 'Morrowind.esm'),
                     ('indoril_almalexia_boots', 'her boot_en', 'requiem_boots_hand_en', 'Tribunal.esm'),
                     ('wolfwalkers', 'wolfwalking_en', 'requiem_boots_wolfwalkers_en', 'Bloodmoon.esm'),
                     ('boots_apostle_unique', 'weight of the apostle', 'requiem_boots_apostle_en', 'Morrowind.esm'),
                     ('boots_apostle_unique_x', 'weight of the apostle', 'requiem_boots_apostle_en', 'Tribunal.esm'),
                     ('dwemer_boots of flying', 'wild levitate_en', 'requiem_boots_dwemer_en', 'Morrowind.esm'),
                 )})
ENGLISH = {ORIGINAL: 'Boots of Blinding Speed', MUSEUM: 'Boots of Blinding Speed',
           'conoon_chodala_boots_unique': "Conoon Chodala's Boots",
           'indoril_almalexia_boots': "Her Hand's Boots", 'wolfwalkers': 'Wolfwalkers',
           'boots_apostle_unique': 'Boots of the Apostle',
           'boots_apostle_unique_x': 'Boots of the Apostle',
           'dwemer_boots of flying': 'Dwemer Boots of Flying'}
SOURCE_ENDT = {'blinding speed': (3, 0, 0, 65534), 'her boot_en': (3, 0, 0, 0),
               'wolfwalking_en': (3, 0, 0, 0), 'wideranging_en': (2, 30, 150, 1),
               'weight of the apostle': (2, 158, 790, 1), 'wild levitate_en': (2, 76, 380, 1)}
SOURCE_EFFECTS = {
    'blinding speed': [(47, -1, -1, 0, 0, 0, 100, 100), (79, -1, 4, 0, 0, 0, 200, 200)],
    'her boot_en': [(79, -1, 3, 0, 0, 1, 5, 5)],
    'wolfwalking_en': [(83, 8, -1, 0, 0, 1, 10, 10), (79, -1, 4, 0, 0, 1, 10, 10)],
    'wideranging_en': [(79, -1, 5, 0, 0, 30, 10, 10), (79, -1, 4, 0, 0, 30, 10, 10)],
    'weight of the apostle': [(10, -1, -1, 0, 0, 30, 30, 40)],
    'wild levitate_en': [(10, -1, -1, 0, 0, 10, 1, 100)],
}


def edited(record, fields=None, flags=None, kind=None):
    return Record(record.kind if kind is None else kind,
                  b''.join(sub(tag, value) for tag, value in (record.fields if fields is None else fields)),
                  record.unknown, record.flags if flags is None else flags)


def changed_field(record, tag, value):
    return edited(record, [(key, value if key == tag else old) for key, old in record.fields])


def denied(callback):
    try:
        callback()
    except (ValueError, struct.error):
        return
    raise AssertionError('Expected exact boot source/type/deletion/scope rejection')


def assert_only_link(before, after, english_new=False):
    assert after.kind == before.kind == b'ARMO' and after.rid == before.rid
    assert (after.flags, after.unknown) == (before.flags, before.unknown)
    expected = []
    found = False
    replacement = EXPECTED[before.rid]['replacement'].encode('ascii') + b'\0'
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
    if not all(path.exists() for path in masters):
        raise SystemExit('Official read-only masters required for boot source authentication')
    before_masters = {p: hashlib.sha256(p.read_bytes()).digest() for p in masters}
    before_addons = {ROOT / name: hashlib.sha256((ROOT / name).read_bytes()).digest() for name in ADDONS}
    profiles = read_boot_config()
    assert profiles == EXPECTED and len(profiles) == 8
    assert {rid: EN_NAMES[rid] for rid in profiles} == ENGLISH
    assignments = {rid: profile['replacement'] for rid, profile in profiles.items()}
    clothing_profiles = read_apparel_config()
    assert not set(profiles).intersection(clothing_profiles)
    assert len(clothing_profiles) == 283 and sum('replacement' in p for p in clothing_profiles.values()) == 272
    source = read_boot_source(SOURCE, profiles)
    independent = {}
    shared = []
    museum_scripts = []
    for path in masters:
        for row in records(path):
            if row.kind == b'ARMO' and row.rid in profiles:
                independent[row.rid] = (path.name, row)
            elif row.kind == b'ENCH' and row.rid in SOURCE_ENDT:
                shared.append(row)
            elif row.kind == b'SCPT':
                script_id = one(row.fields, 'SCHD', 52)[:32].split(b'\0', 1)[0].lower()
                if script_id in (b'museumbootsblinding', b'museumbootsapostle'):
                    museum_scripts.append(row)
    for rid, row in source.items():
        assert (profiles[rid]['sourceFile'], row.raw) == (independent[rid][0], independent[rid][1].raw)
    assert source[ORIGINAL].flags == 0 and source[MUSEUM].flags == 1024
    assert not any(tag == 'SCRI' for tag, _ in source[ORIGINAL].fields)
    assert one(source[MUSEUM].fields, 'SCRI') == b'MuseumBootsBlinding\0'
    assert source['boots_apostle_unique_x'].flags == 1024
    assert one(source['boots_apostle_unique_x'].fields, 'SCRI') == b'MuseumBootsApostle\0'
    assert len(museum_scripts) == 2 and len(shared) == len(SOURCE_ENDT)
    for row in museum_scripts:
        script_source = one(row.fields, 'SCTX').decode('cp1251')
        museum, original = ((MUSEUM, ORIGINAL) if 'MuseumBootsBlinding' in script_source else
                            ('boots_apostle_unique_x', 'boots_apostle_unique'))
        assert museum in script_source and original in script_source and 'OnActivate' in script_source
    # Every shared source ENCH stays byte-identical; LOAD owns the isolated
    # replacement payloads instead of editing native effects for foreign users.
    for row in shared:
        assert struct.unpack('<4i', one(row.fields, 'ENDT', 16)) == SOURCE_ENDT[row.rid]
        effects = [struct.unpack('<HbbIIIII', value) for tag, value in row.fields if tag == 'ENAM']
        assert effects == SOURCE_EFFECTS[row.rid]
    shields = read_shield_source(SOURCE, read_shield_config())
    cleared = read_unenchanted_armor_source(SOURCE, read_unenchanted_armor_config())
    assert len(shields) == 25 and len(cleared) == 18
    assert not set(source).intersection(set(shields) | set(cleared))
    source_bytes = {rid: row.raw for rid, row in source.items()}
    foreign = shared + museum_scripts + list(shields.values()) + list(cleared.values()) + [
        changed_field(source[ORIGINAL], 'NAME', b'foreign_boots_same_blinding_speed_ench\0'),
        Record(b'CLOT', sub('NAME', ORIGINAL.encode() + b'\0') + sub('CTDT', bytes(12))),
        Record(b'WEAP', sub('NAME', ORIGINAL.encode() + b'\0') + sub('WPDT', bytes(32))),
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
                current.append(changed_field(row, 'AODT', data[:4] + struct.pack('<fiiii', 17.5, 9876, 543, 210, 123)))
        old = {row.rid: row for row in current}
        initial = foreign[:1] + current + foreign[1:]
        for english in (False, True):
            result = build_boot_overrides(initial, source, english, assignments)
            assert len(result) == len(initial) + (len(source) if mode == 'missing' else 0)
            assert [r.raw for r in result if not (r.kind == b'ARMO' and r.rid in source)] == foreign_bytes
            for row in result:
                if row.kind == b'ARMO' and row.rid in source:
                    assert_only_link(old.get(row.rid, source[row.rid]), row,
                                     english_new=english and mode == 'missing')
            assert [r.raw for r in build_boot_overrides(result, source, english, assignments)] == [r.raw for r in result]
    assert {rid: row.raw for rid, row in source.items()} == source_bytes

    specimen = source[ORIGINAL]
    single = {ORIGINAL: specimen}
    single_assignment = {ORIGINAL: PRIVATE}
    denied(lambda: build_boot_overrides([], single))
    denied(lambda: build_boot_overrides([], {}, assignments=single_assignment))
    for value in ('', b'not-a-string', 'bad\0id', '非ASCII'):
        denied(lambda: build_boot_overrides([], single, assignments={ORIGINAL: value}))
    denied(lambda: build_boot_overrides([specimen, specimen], single, assignments=single_assignment))
    denied(lambda: build_boot_overrides([], {ORIGINAL: edited(specimen, kind=b'CLOT')}, assignments=single_assignment))
    duplicate = edited(specimen, specimen.fields + [('ENAM', b'wrong_en\0')])
    denied(lambda: build_boot_overrides([duplicate], single, assignments=single_assignment))
    denied(lambda: build_boot_overrides([], {ORIGINAL: duplicate}, assignments=single_assignment))
    for deleted in (edited(specimen, flags=0x20), edited(specimen, specimen.fields + [('DELE', bytes(4))])):
        denied(lambda: build_boot_overrides([deleted], single, assignments=single_assignment))
        denied(lambda: build_boot_overrides([], {ORIGINAL: deleted}, assignments=single_assignment))
    for armor_type in (0, 1, 2, 3, 4, 6, 7, 8, 9, 10):
        wrong = changed_field(specimen, 'AODT', struct.pack('<i', armor_type) + one(specimen.fields, 'AODT', 24)[4:])
        denied(lambda: build_boot_overrides([wrong], single, assignments=single_assignment))
        denied(lambda: build_boot_overrides([], {ORIGINAL: wrong}, assignments=single_assignment))
    for rid in profiles:
        denied(lambda: read_boot_source(SOURCE, {rid: {**profiles[rid], 'enchantment': 'wrong_en'}}))
        denied(lambda: read_boot_source(SOURCE, {rid: {**profiles[rid], 'type': 8}}))
        denied(lambda: read_boot_source(SOURCE, {rid: {**profiles[rid], 'sourceFile': 'Foreign.esm'}}))
        denied(lambda: read_boot_source(SOURCE, {rid: {**profiles[rid], 'sourceFile':
               'Tribunal.esm' if profiles[rid]['sourceFile'] == 'Morrowind.esm' else 'Morrowind.esm'}}))

    with tempfile.TemporaryDirectory(prefix='requiem-boots-native-') as directory:
        temp = Path(directory)
        header = Record(b'TES3', sub('HEDR', bytes(300)))
        synthetic = temp / 'Morrowind.esm'
        for bad_rows in ([], [duplicate], [specimen, specimen],
                         [changed_field(specimen, 'ENAM', b'wrong_en\0')],
                         [edited(specimen, kind=b'CLOT')]):
            synthetic.write_bytes(header_count(header, len(bad_rows)).raw + b''.join(r.raw for r in bad_rows))
            denied(lambda: read_boot_source(synthetic, {ORIGINAL: profiles[ORIGINAL]}))
        for name in ADDONS:
            path = ROOT / name
            initial = list(records(path))
            old = {r.rid: r for r in initial if r.kind == b'ARMO' and r.rid in source}
            english = name == 'Requiem_EN.omwaddon'
            data = build(path, {}, {}, english, boots=source, boot_assignments=assignments)
            copy = temp / name
            copy.write_bytes(data)
            result = list(records(copy))
            assert one(result[0].fields, 'HEDR', 300)[:296] == one(initial[0].fields, 'HEDR', 300)[:296]
            assert struct.unpack_from('<I', one(result[0].fields, 'HEDR', 300), 296)[0] == len(result) - 1
            unaffected = lambda rows: [r.raw for r in rows[1:] if not (r.kind == b'ARMO' and r.rid in source)]
            assert unaffected(result) == unaffected(initial)
            targets = [r for r in result if r.kind == b'ARMO' and r.rid in source]
            assert len(targets) == 8
            for row in targets:
                assert_only_link(old.get(row.rid, source[row.rid]), row,
                                 english_new=english and row.rid not in old)
            assert build(copy, {}, {}, english, boots=source, boot_assignments=assignments) == data
            denied(lambda: build(path, {}, {}, boots=source, boot_assignments=assignments,
                                  unenchanted_armor=source))
    assert {p: hashlib.sha256(p.read_bytes()).digest() for p in masters} == before_masters
    assert {p: hashlib.sha256(p.read_bytes()).digest() for p in before_addons} == before_addons
    print('PASS: eight exact Boots5 worn/channel original/museum private links, official source authentication, '
          'native physical fields/scripts/flags/capacity and six shared ENCHs preserved, Armor channels excluded from CLOT, '
          'all3 own addon generations/idempotence, all25 shields/18 cleared armors/other records unchanged, '
          'no source master/addon writes')


if __name__ == '__main__':
    main()
