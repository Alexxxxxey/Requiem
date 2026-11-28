#!/usr/bin/env python3
"""Authenticate eighteen ENAM removals and preserve every other native field."""
import hashlib
from pathlib import Path
import struct
import tempfile

from build_ingredient_harvest_patch import Record, header_count, one, records, sub
from build_staff_records import (ADDONS, EN_NAMES, ROOT, SOURCE, build,
                                build_unenchanted_armor_overrides,
                                read_shield_config, read_shield_source,
                                read_unenchanted_armor_config,
                                read_unenchanted_armor_source)


# Independent reviewed source evidence, not a mirror of the central profiles.
PIECES = {'boots': (5, 'Boots'), 'cuirass': (1, 'Cuirass'),
          'greaves': (4, 'Greaves'), 'helmet': (0, 'Helmet'),
          'left_gauntlet': (6, 'Left Gauntlet'), 'right_gauntlet': (7, 'Right Gauntlet'),
          'left_pauldron': (2, 'Left Pauldron'), 'right_pauldron': (3, 'Right Pauldron')}
EXPECTED = {f'bm_{animal}_{piece}_snow':
            {'type': kind, 'enchantment': 'snow shield', 'sourceFile': 'Bloodmoon.esm'}
            for animal in ('wolf', 'bear') for piece, (kind, _) in PIECES.items()}
EXPECTED.update({f'indoril_almalexia_pauldron_{side}':
                 {'type': kind, 'enchantment': f'her {name} pauldron_en', 'sourceFile': 'Tribunal.esm'}
                 for side, kind, name in (('l', 2, 'left'), ('r', 3, 'right'))})
ENGLISH = {f'bm_{animal}_{piece}_snow': f'Snow {animal.title()} {name}'
           for animal in ('wolf', 'bear') for piece, (_, name) in PIECES.items()}
ENGLISH.update({'indoril_almalexia_pauldron_l': "Her Hand's Left Pauldron",
                'indoril_almalexia_pauldron_r': "Her Hand's Right Pauldron"})


def edited(record, fields=None, flags=None, kind=None):
    return Record(kind or record.kind,
                  b''.join(sub(tag, value) for tag, value in (record.fields if fields is None else fields)),
                  record.unknown, record.flags if flags is None else flags)


def changed_field(record, tag, value):
    return edited(record, [(key, value if key == tag else old) for key, old in record.fields])


def denied(callback):
    try:
        callback()
    except (ValueError, struct.error):
        return
    raise AssertionError('Expected unenchanted armor source/type/deletion rejection')


def assert_only_removed(before, after, english_new=False):
    assert after.kind == before.kind == b'ARMO'
    assert after.rid == before.rid
    assert (after.flags, after.unknown) == (before.flags, before.unknown)
    expected = [(tag, ENGLISH[before.rid].encode('ascii') + b'\0'
                 if tag == 'FNAM' and english_new else value)
                for tag, value in before.fields if tag != 'ENAM']
    assert after.fields == expected, before.rid
    # One immutable blob proves native capacity, price, weight, durability and
    # armor rating are preserved even when a current own override differs.
    assert one(after.fields, 'AODT', 24) == one(before.fields, 'AODT', 24)


def main():
    masters = [SOURCE.with_name(name) for name in ('Morrowind.esm', 'Tribunal.esm', 'Bloodmoon.esm')]
    if not all(path.exists() for path in masters):
        raise SystemExit('Official read-only masters required for armor source authentication')
    before_masters = {p: hashlib.sha256(p.read_bytes()).digest() for p in masters}
    before_addons = {ROOT / name: hashlib.sha256((ROOT / name).read_bytes()).digest() for name in ADDONS}
    profiles = read_unenchanted_armor_config()
    assert profiles == EXPECTED and len(profiles) == 18
    assert {rid: EN_NAMES[rid] for rid in profiles} == ENGLISH
    assert not set(profiles).intersection(read_shield_config())
    source = read_unenchanted_armor_source(SOURCE, profiles)
    winning = {}
    shared = []
    for path in masters:
        for row in records(path):
            if row.kind == b'ARMO' and row.rid in EXPECTED:
                winning[row.rid] = (path.name, row)
            if row.kind == b'ENCH' and row.rid in {p['enchantment'] for p in profiles.values()}:
                shared.append(row)
    assert {row.rid for row in shared} == {'snow shield', 'her left pauldron_en', 'her right pauldron_en'}
    for rid, row in source.items():
        assert (profiles[rid]['sourceFile'], row.raw) == (winning[rid][0], winning[rid][1].raw)
        assert struct.unpack_from('<i', one(row.fields, 'AODT', 24), 16)[0] > 0
    assert one(source['indoril_almalexia_pauldron_l'].fields, 'ENAM') == b'her left pauldron_EN\0'
    assert one(source['indoril_almalexia_pauldron_r'].fields, 'ENAM') == b'her right pauldron_EN\0'
    assert len([rid for rid in source if rid.startswith('bm_')]) == 16
    assert not any(rid.endswith('shield_snow') for rid in source)
    source_bytes = {rid: row.raw for rid, row in source.items()}
    specimen = source['bm_wolf_cuirass_snow']
    shields = read_shield_source(SOURCE, read_shield_config())
    foreign = shared + list(shields.values()) + [
        changed_field(specimen, 'NAME', b'foreign_same_snow_shield_enchantment\0'),
        Record(b'CLOT', sub('NAME', b'bm_wolf_cuirass_snow\0') + sub('CTDT', bytes(12)) + sub('ENAM', b'snow shield\0')),
        Record(b'WEAP', sub('NAME', b'bm_wolf_cuirass_snow\0') + sub('WPDT', bytes(32)) + sub('ENAM', b'snow shield\0')),
    ]
    foreign_bytes = [row.raw for row in foreign]
    for mode in ('missing', 'native', 'cleared', 'requiem-fields'):
        current = []
        for row in source.values():
            if mode == 'native':
                current.append(row)
            elif mode == 'cleared':
                current.append(edited(row, [(tag, value) for tag, value in row.fields if tag != 'ENAM']))
            elif mode == 'requiem-fields':
                data = one(row.fields, 'AODT', 24)
                modified = changed_field(row, 'AODT', data[:4] + struct.pack('<fiiii', 17.5, 9876, 543, 210, 123))
                current.append(edited(modified, modified.fields + [('SCRI', b'requiem_test_script\0')], flags=0x400))
        initial = foreign[:1] + current + foreign[1:]
        old = {row.rid: row for row in current}
        for english in (False, True):
            result = build_unenchanted_armor_overrides(initial, source, english)
            assert len(result) == len(initial) + (18 if mode == 'missing' else 0)
            assert [r.raw for r in result if not (r.kind == b'ARMO' and r.rid in source)] == foreign_bytes
            for row in result:
                if row.kind == b'ARMO' and row.rid in source:
                    assert_only_removed(old.get(row.rid, source[row.rid]), row,
                                        english_new=english and mode == 'missing')
            assert [row.raw for row in build_unenchanted_armor_overrides(result, source, english)] == [row.raw for row in result]
    assert {rid: row.raw for rid, row in source.items()} == source_bytes

    rid = 'bm_wolf_cuirass_snow'
    single = {rid: source[rid]}
    denied(lambda: build_unenchanted_armor_overrides([source[rid], source[rid]], single))
    denied(lambda: build_unenchanted_armor_overrides([], {rid: edited(source[rid], kind=b'CLOT')}))
    duplicate = edited(source[rid], source[rid].fields + [('ENAM', b'wrong_en\0')])
    denied(lambda: build_unenchanted_armor_overrides([duplicate], single))
    denied(lambda: build_unenchanted_armor_overrides([], {rid: duplicate}))
    for deleted in (edited(source[rid], flags=0x20), edited(source[rid], source[rid].fields + [('DELE', bytes(4))])):
        denied(lambda: build_unenchanted_armor_overrides([deleted], single))
        denied(lambda: build_unenchanted_armor_overrides([], {rid: deleted}))
    for armor_type in (0, 2, 3, 4, 5, 6, 7, 8, 9, 10):
        wrong = changed_field(source[rid], 'AODT', struct.pack('<i', armor_type) + one(source[rid].fields, 'AODT', 24)[4:])
        denied(lambda: build_unenchanted_armor_overrides([wrong], single))
        if armor_type >= 8:
            denied(lambda: build_unenchanted_armor_overrides([], {rid: wrong}))
    denied(lambda: read_unenchanted_armor_source(SOURCE, {rid: {**profiles[rid], 'enchantment': 'wrong_en'}}))
    denied(lambda: read_unenchanted_armor_source(SOURCE, {rid: {**profiles[rid], 'type': 8}}))
    denied(lambda: read_unenchanted_armor_source(SOURCE, {rid: {**profiles[rid], 'sourceFile': 'Foreign.esm'}}))
    denied(lambda: read_unenchanted_armor_source(SOURCE, {rid: {**profiles[rid], 'sourceFile': 'Morrowind.esm'}}))

    with tempfile.TemporaryDirectory(prefix='requiem-snow-armor-native-') as directory:
        temp = Path(directory)
        header = Record(b'TES3', sub('HEDR', bytes(300)))
        synthetic = temp / 'Morrowind.esm'
        for bad_rows in ([], [duplicate], [source[rid], source[rid]],
                         [changed_field(source[rid], 'ENAM', b'wrong_en\0')],
                         [edited(source[rid], kind=b'CLOT')]):
            synthetic.write_bytes(header_count(header, len(bad_rows)).raw + b''.join(r.raw for r in bad_rows))
            denied(lambda: read_unenchanted_armor_source(synthetic, {rid: {k: v for k, v in profiles[rid].items() if k != 'sourceFile'}}))
        for name in ADDONS:
            path = ROOT / name
            initial = list(records(path))
            old = {r.rid: r for r in initial if r.kind == b'ARMO' and r.rid in source}
            english = name == 'Requiem_EN.omwaddon'
            data = build(path, {}, {}, english, unenchanted_armor=source)
            copy = temp / name
            copy.write_bytes(data)
            result = list(records(copy))
            assert one(result[0].fields, 'HEDR', 300)[:296] == one(initial[0].fields, 'HEDR', 300)[:296]
            assert struct.unpack_from('<I', one(result[0].fields, 'HEDR', 300), 296)[0] == len(result) - 1
            unaffected = lambda rows: [r.raw for r in rows[1:] if not (r.kind == b'ARMO' and r.rid in source)]
            assert unaffected(result) == unaffected(initial)
            targets = [r for r in result if r.kind == b'ARMO' and r.rid in source]
            assert len(targets) == 18
            for row in targets:
                assert_only_removed(old.get(row.rid, source[row.rid]), row,
                                    english_new=english and row.rid not in old)
            assert build(copy, {}, {}, english, unenchanted_armor=source) == data
    assert {p: hashlib.sha256(p.read_bytes()).digest() for p in masters} == before_masters
    assert {p: hashlib.sha256(p.read_bytes()).digest() for p in before_addons} == before_addons
    print('PASS: eighteen exact official armor ENAM removals (snowwolf8/snowbear8/Hand2), '
          'source mixed-case authentication, preserved native capacity/price/weight/AR/flags/models/scripts, '
          'all3 own addon generations/idempotence, explicit EN/preserved RU names, '
          'unchanged23 shields/shared ENCH/foreign users and read-only masters/addons')


if __name__ == '__main__':
    main()
