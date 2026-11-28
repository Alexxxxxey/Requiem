#!/usr/bin/env python3
"""Read-only native regression for the six remaining helmet designs and museum alias."""
import hashlib
from pathlib import Path
import struct
import tempfile

from build_ingredient_harvest_patch import Record, one, records, sub
from build_staff_records import (ADDONS, ROOT, SOURCE, EN_NAMES,
                                build, build_helmet_overrides,
                                read_helmet_config, read_helmet_source,
                                validate_helmet_aliases)
from test_boot_passives_native_records import denied


SPECS = {
    'helm_bearclaw_unique': ('Morrowind.esm', "oreyn's courage", 'requiem_helm_bearclaw_en'),
    'helm_bearclaw_unique_x': ('Tribunal.esm', "oreyn's courage", 'requiem_helm_bearclaw_en'),
    'silver_helm_uvenim': ('Tribunal.esm', 'helm_uvenim_en', 'requiem_helm_uvenim_en'),
    'indoril_almalexia_helmet': ('Tribunal.esm', 'her helm_en', 'requiem_helm_hand_en'),
    'bm bear helmet eddard': ('Bloodmoon.esm', 'detect animal eddard', 'requiem_helm_eddard_en'),
    'bm bear helmet_ber': ('Bloodmoon.esm', 'bearkind', 'requiem_helm_bearkind_en'),
    'bm wolf helmet_heartfang': ('Bloodmoon.esm', 'bm_wolfspirit', 'requiem_helm_heartfang_en'),
}
EXPECTED = {rid: {'type': 0, 'sourceFile': master, 'enchantment': original, 'replacement': replacement}
            for rid, (master, original, replacement) in SPECS.items()}
ORIGINAL, MUSEUM = 'helm_bearclaw_unique', 'helm_bearclaw_unique_x'
SOURCE_ENDT = {
    "oreyn's courage": (3, 0, 0, 65534), 'helm_uvenim_en': (2, 30, 150, 1),
    'her helm_en': (3, 0, 0, 0), 'detect animal eddard': (3, 0, 0, 0),
    'bearkind': (2, 30, 150, 1), 'bm_wolfspirit': (3, 0, 0, 0),
}
SOURCE_EFFECTS = {
    "oreyn's courage": [(79, -1, 3, 0, 0, 1, 40, 40), (79, -1, 5, 0, 0, 1, 40, 40)],
    'helm_uvenim_en': [(65, -1, -1, 0, 0, 30, 10, 30)],
    'her helm_en': [(68, -1, -1, 0, 0, 1, 5, 5)],
    'detect animal eddard': [(64, -1, -1, 0, 0, 1, 150, 150)],
    'bearkind': [(83, 26, -1, 0, 0, 10, 10, 30), (79, -1, 3, 0, 0, 10, 10, 30),
                 (117, -1, -1, 0, 0, 10, 10, 30)],
    'bm_wolfspirit': [(79, -1, 3, 0, 0, 1, 5, 5), (83, 19, -1, 0, 0, 1, 5, 5)],
}


def assert_helmet(before, after, english=False, missing=False):
    assert after.kind == before.kind == b'ARMO' and after.rid == before.rid
    assert (after.unknown, after.flags) == (before.unknown, before.flags)
    expected = [(tag, (EXPECTED[before.rid]['replacement'].encode() + b'\0') if tag == 'ENAM'
                 else (EN_NAMES[before.rid].encode() + b'\0') if tag == 'FNAM' and english and missing
                 else value) for tag, value in before.fields]
    assert after.fields == expected, before.rid


def main():
    masters = [SOURCE.with_name(name) for name in ('Morrowind.esm', 'Tribunal.esm', 'Bloodmoon.esm')]
    hashes = {path: hashlib.sha256(path.read_bytes()).digest() for path in masters + [ROOT / name for name in ADDONS]}
    all_profiles = read_helmet_config()
    assert len(all_profiles) == 25, '18 previous helmet identities plus7 approved remaining sources'
    profiles = {rid: all_profiles[rid] for rid in SPECS}
    assert {rid: {**p, 'enchantment': p['enchantment'].lower()} for rid, p in profiles.items()} == EXPECTED
    assignments = {rid: p['replacement'] for rid, p in profiles.items()}
    assert len(set(assignments.values())) == 6 and assignments[ORIGINAL] == assignments[MUSEUM]
    sources = read_helmet_source(SOURCE, profiles)
    shared, scripts, other_armor = [], [], []
    for path in masters:
        for row in records(path):
            if row.kind == b'ENCH' and row.rid in SOURCE_ENDT:
                shared.append(row)
                assert struct.unpack('<4i', one(row.fields, 'ENDT', 16)) == SOURCE_ENDT[row.rid]
                assert [struct.unpack('<HbbIIIII', value) for tag, value in row.fields if tag == 'ENAM'] == SOURCE_EFFECTS[row.rid]
            elif row.kind == b'SCPT' and one(row.fields, 'SCHD', 52)[:32].split(b'\0', 1)[0].lower() in (
                    b'museumhelmbearclaw', b'ordinatoruniform'):
                scripts.append(row)
            elif row.kind == b'ARMO' and row.rid not in SPECS:
                other_armor.append(row)
    assert len(shared) == 6 and len(scripts) == 2 and other_armor
    for rid, row in sources.items():
        script = [value for tag, value in row.fields if tag == 'SCRI']
        expected = ([b'MuseumHelmBearclaw\0'] if rid == MUSEUM else
                    [b'OrdinatorUniform\0'] if rid == 'indoril_almalexia_helmet' else [])
        assert script == expected
        assert row.flags == (1024 if rid in (MUSEUM, 'bm wolf helmet_heartfang') else 0)
    museum_script = next(row for row in scripts if one(row.fields, 'SCHD', 52).lower().startswith(b'museumhelmbearclaw'))
    museum_text = one(museum_script.fields, 'SCTX').decode('cp1251').lower()
    assert ORIGINAL in museum_text and MUSEUM in museum_text and 'onactivate' in museum_text
    foreign = shared + scripts + other_armor + [
        Record(b'CLOT', sub('NAME', ORIGINAL.encode() + b'\0') + sub('CTDT', bytes(12))),
        Record(b'BOOK', sub('NAME', b'unrelated_lore\0') + sub('TEXT', b'foreign text\0')),
    ]
    for existing in (False, True):
        for english in (False, True):
            initial = foreign[:1] + (list(sources.values()) if existing else []) + foreign[1:]
            result = build_helmet_overrides(initial, sources, english, assignments)
            assert [row.raw for row in result if not (row.kind == b'ARMO' and row.rid in sources)] == [row.raw for row in foreign]
            for row in result:
                if row.kind == b'ARMO' and row.rid in sources:
                    assert_helmet(sources[row.rid], row, english, not existing)
            assert [r.raw for r in build_helmet_overrides(result, sources, english, assignments)] == [r.raw for r in result]
    validate_helmet_aliases(assignments)
    denied(lambda: validate_helmet_aliases({**assignments, 'silver_helm_uvenim': assignments[ORIGINAL]}))
    denied(lambda: validate_helmet_aliases({**assignments, 'bm bear helmet_ber': assignments['bm bear helmet eddard']}))
    for rid in sources:
        denied(lambda: read_helmet_source(SOURCE, {rid: {**profiles[rid], 'sourceFile': 'Foreign.esm'}}))
        denied(lambda: read_helmet_source(SOURCE, {rid: {**profiles[rid], 'enchantment': 'wrong_en'}}))
    with tempfile.TemporaryDirectory(prefix='requiem-remaining-helmets-') as directory:
        for name in ADDONS:
            path = ROOT / name
            initial = list(records(path))
            english = name == 'Requiem_EN.omwaddon'
            old = {(row.kind, row.rid): row for row in initial[1:]
                   if row.kind == b'ARMO' and row.rid in sources}
            data = build(path, {}, {}, english, helmets=sources, helmet_assignments=assignments)
            output = Path(directory) / name
            output.write_bytes(data)
            result = list(records(output))
            assert one(result[0].fields, 'HEDR', 300)[:296] == one(initial[0].fields, 'HEDR', 300)[:296]
            assert struct.unpack_from('<I', one(result[0].fields, 'HEDR', 300), 296)[0] == len(result) - 1
            managed = lambda row: (row.kind == b'ARMO' and row.rid in sources)
            assert [row.raw for row in result[1:] if not managed(row)] == [row.raw for row in initial[1:] if not managed(row)]
            assert len([row for row in result[1:] if managed(row)]) == 7
            for row in result[1:]:
                if row.kind == b'ARMO' and row.rid in sources:
                    before = old.get((row.kind, row.rid), sources[row.rid])
                    assert_helmet(before, row, english, (row.kind, row.rid) not in old)
            assert len(data) >= 1
    for path, digest in hashes.items():
        assert hashlib.sha256(path.read_bytes()).digest() == digest, 'Read-only test changed ' + str(path)
    print('PASS:7 remaining helmet identities/6 isolated ENCH links; museum/Ordinator scripts, source payloads and unrelated armor intact; native temporary3-addon generation/idempotence; installed addons and masters unchanged')


if __name__ == '__main__':
    main()
