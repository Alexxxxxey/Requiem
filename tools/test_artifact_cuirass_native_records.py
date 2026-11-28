#!/usr/bin/env python3
"""Read-only native contract for four artifact cuirasses and four museum aliases."""
import hashlib
import json
from pathlib import Path
import struct
import tempfile

from build_ingredient_harvest_patch import one, records
from build_staff_records import (ADDONS, EN_NAMES, ROOT, SOURCE, build,
                                build_cuirass_overrides, read_cuirass_config,
                                read_cuirass_source, validate_cuirass_aliases)
from test_boot_passives_native_records import changed_field, denied, edited
from test_cuirass_passives_native_records import EXPECTED as FIRST_TEN


ARTIFACTS = {
    'lords_cuirass_unique': ("lord's praise", 'requiem_cuirass_lords_en', "Lord's Mail", 'MuseumLordsMail'),
    'ebon_plate_cuirass_unique': ('watchful spirit', 'requiem_cuirass_ebony_en', 'Ebony Mail', 'MuseumEbonyMail'),
    'cuirass_savior_unique': ("hircine's blessing", 'requiem_cuirass_savior_en', "Savior's Hide", 'MuseumSaviorsHide'),
    'dragonbone_cuirass_unique': ('dragon aura', 'requiem_cuirass_dragon_en', 'Dragonbone Cuirass', 'MuseumDragonBone'),
}
SPECS = {rid + suffix: {'type': 1, 'sourceFile': 'Tribunal.esm' if suffix else 'Morrowind.esm',
                      'enchantment': original, 'replacement': replacement}
         for rid, (original, replacement, _, _) in ARTIFACTS.items() for suffix in ('', '_x')}
SOURCE_ENDT = {
    "lord's praise": (2, 80, 400, 1), 'watchful spirit': (3, 0, 0, 0),
    "hircine's blessing": (3, 0, 0, 0), 'dragon aura': (3, 0, 0, 0),
}
SOURCE_EFFECTS = {
    "lord's praise": [(72, -1, -1, 0, 0, 1, 1, 1), (93, -1, -1, 0, 0, 30, 20, 30)],
    'watchful spirit': [(90, -1, -1, 0, 0, 1, 75, 75), (3, -1, -1, 0, 0, 1, 50, 50),
                       (93, -1, -1, 0, 0, 1, 20, 20)],
    "hircine's blessing": [(93, -1, -1, 0, 0, 1, 60, 60)],
    'dragon aura': [(90, -1, -1, 0, 0, 1, 100, 100)],
}


def assert_only_link(before, after, english_new=False):
    assert after.kind == before.kind == b'ARMO' and after.rid == before.rid
    assert (after.unknown, after.flags) == (before.unknown, before.flags)
    replacement = SPECS[before.rid]['replacement'].encode() + b'\0'
    expected = [(tag, replacement if tag == 'ENAM' else
                 EN_NAMES[before.rid].encode() + b'\0' if tag == 'FNAM' and english_new else value)
                for tag, value in before.fields]
    if not any(tag == 'ENAM' for tag, _ in before.fields):
        expected.append(('ENAM', replacement))
    assert after.fields == expected, before.rid


def main():
    masters = [SOURCE.with_name(name) for name in ('Morrowind.esm', 'Tribunal.esm', 'Bloodmoon.esm')]
    protected = masters + [ROOT / name for name in ADDONS]
    hashes = {path: hashlib.sha256(path.read_bytes()).digest() for path in protected}
    all_profiles = read_cuirass_config()
    assert len(all_profiles) == 18 and set(all_profiles) == set(FIRST_TEN) | set(SPECS)
    normalize = lambda profiles: {rid: {**p, 'enchantment': p['enchantment'].lower()}
                                  for rid, p in profiles.items()}
    assert normalize({rid: all_profiles[rid] for rid in FIRST_TEN}) == FIRST_TEN
    profiles = {rid: all_profiles[rid] for rid in SPECS}
    assert normalize(profiles) == SPECS
    assert len({p['replacement'] for p in all_profiles.values()}) == 14
    assignments = {rid: p['replacement'] for rid, p in profiles.items()}
    assert len(set(assignments.values())) == 4
    assert {rid: EN_NAMES[rid] for rid in profiles} == {
        rid + suffix: name for rid, (_, _, name, _) in ARTIFACTS.items() for suffix in ('', '_x')}
    source = read_cuirass_source(SOURCE, profiles)
    all_sources = read_cuirass_source(SOURCE, all_profiles)
    assert set(source) == set(SPECS) and len(all_sources) == 18
    shared, scripts, foreign = {}, {}, []
    expected_scripts = {'legionuniform'} | {row[3].lower() for row in ARTIFACTS.values()}
    for path in masters:
        for row in records(path):
            if row.kind == b'ENCH' and row.rid in SOURCE_ENDT:
                shared[row.rid] = row
            if row.kind == b'SCPT':
                script_id = one(row.fields, 'SCHD', 52)[:32].split(b'\0', 1)[0].decode('ascii').lower()
                if script_id in expected_scripts:
                    scripts[script_id] = row
            if ((row.kind == b'ARMO' and row.rid not in SPECS)
                    or row.kind in (b'BOOK', b'NPC_', b'CELL', b'INFO')):
                foreign.append(row)
    assert set(shared) == set(SOURCE_ENDT) and set(scripts) == expected_scripts
    for rid, row in shared.items():
        assert struct.unpack('<4i', one(row.fields, 'ENDT', 16)) == SOURCE_ENDT[rid]
        assert [struct.unpack('<HbbIIIII', value) for tag, value in row.fields if tag == 'ENAM'] == SOURCE_EFFECTS[rid]
    for rid, row in source.items():
        original = rid[:-2] if rid.endswith('_x') else rid
        expected_script = (ARTIFACTS[original][3] if rid.endswith('_x') else
                           'LegionUniform' if rid == 'lords_cuirass_unique' else None)
        assert [value for tag, value in row.fields if tag == 'SCRI'] == (
            [expected_script.encode() + b'\0'] if expected_script else [])
        assert row.flags == (1024 if rid.endswith('_x') else 0)
        assert len(one(row.fields, 'AODT', 24)) == 24
    for rid, (_, _, _, museum_script) in ARTIFACTS.items():
        text = one(scripts[museum_script.lower()].fields, 'SCTX').decode('cp1251').lower()
        assert rid in text and rid + '_x' in text and 'onactivate' in text
        assert assignments[rid] == assignments[rid + '_x']
    # Shared source powers, their users, museum/Legion scripts and lore stay byte-for-byte.
    foreign = list(shared.values()) + list(scripts.values()) + foreign
    foreign_bytes = [row.raw for row in foreign]
    for mode in ('missing', 'native', 'private', 'cleared', 'requiem-fields'):
        current = []
        for row in source.values():
            if mode == 'native':
                current.append(row)
            elif mode == 'private':
                current.append(changed_field(row, 'ENAM', assignments[row.rid].encode() + b'\0'))
            elif mode == 'cleared':
                current.append(edited(row, [(tag, value) for tag, value in row.fields if tag != 'ENAM']))
            elif mode == 'requiem-fields':
                aodt = one(row.fields, 'AODT', 24)
                current.append(edited(changed_field(row, 'AODT', aodt[:4] + struct.pack('<fiiii', 17.5, 9876, 543, 210, 123)), flags=0x400))
        previous = {row.rid: row for row in current}
        for english in (False, True):
            initial = foreign[:1] + current + foreign[1:]
            result = build_cuirass_overrides(initial, source, english, assignments)
            assert [row.raw for row in result if not (row.kind == b'ARMO' and row.rid in source)] == foreign_bytes
            assert len(result) == len(initial) + (8 if mode == 'missing' else 0)
            for row in result:
                if row.kind == b'ARMO' and row.rid in source:
                    assert_only_link(previous.get(row.rid, source[row.rid]), row, english and mode == 'missing')
            assert [r.raw for r in build_cuirass_overrides(result, source, english, assignments)] == [r.raw for r in result]
    validate_cuirass_aliases(assignments)
    validate_cuirass_aliases({rid: p['replacement'] for rid, p in all_profiles.items()})
    for rid in profiles:
        denied(lambda: read_cuirass_source(SOURCE, {rid: {**profiles[rid], 'enchantment': 'wrong_en'}}))
        denied(lambda: read_cuirass_source(SOURCE, {rid: {**profiles[rid], 'sourceFile': 'Foreign.esm'}}))
        denied(lambda: read_cuirass_source(SOURCE, {rid: {**profiles[rid], 'sourceFile':
               'Morrowind.esm' if rid.endswith('_x') else 'Tribunal.esm'}}))
    for original, (_, private, _, _) in ARTIFACTS.items():
        denied(lambda: validate_cuirass_aliases({**assignments, 'merisan_cuirass': private}))
        denied(lambda: validate_cuirass_aliases({'merisan_cuirass': private}))
        denied(lambda: validate_cuirass_aliases({original: 'requiem_cuirass_wrong_en', original + '_x': 'requiem_cuirass_wrong_en'}))
    denied(lambda: validate_cuirass_aliases({'merisan_cuirass': 'requiem_cuirass_shared_en',
                                          'heart wall': 'requiem_cuirass_shared_en'}))
    with tempfile.TemporaryDirectory(prefix='requiem-artifact-cuirasses-') as directory:
        temp = Path(directory)
        config_path = temp / 'scripts/Requiem/balance_config.lua'
        config_path.parent.mkdir(parents=True)
        for mutation in (
                'p[1].enchantmentId="requiem_cuirass_lords_en"',
                'p[#p].enchantmentId=p[1].enchantmentId',
                'p[#p].enchantmentId=p[#p].sourceEnchantmentId',
                'p[#p].sourceArmorType=0', 'p[#p].sourceFile="Foreign.esm"'):
            config_path.write_text('local c=dofile(%s)\nlocal p=c.enchantingMvp.cuirassPassives.profiles\n%s\nreturn c\n'
                                   % (json.dumps(str(ROOT / 'scripts/Requiem/balance_config.lua')), mutation))
            denied(lambda: read_cuirass_config(temp))
        for name in ADDONS:
            path = ROOT / name
            initial = list(records(path))
            english = name == 'Requiem_EN.omwaddon'
            old = {row.rid: row for row in initial[1:] if row.kind == b'ARMO' and row.rid in source}
            assert not any(row.kind == b'ENCH' and row.rid in assignments.values() for row in initial), 'Private payloads belong to LOAD, not native ENCH'
            data = build(path, {}, {}, english, cuirasses=source, cuirass_assignments=assignments)
            output = temp / name
            output.write_bytes(data)
            result = list(records(output))
            assert one(result[0].fields, 'HEDR', 300)[:296] == one(initial[0].fields, 'HEDR', 300)[:296]
            assert struct.unpack_from('<I', one(result[0].fields, 'HEDR', 300), 296)[0] == len(result) - 1
            managed = lambda row: row.kind == b'ARMO' and row.rid in source
            assert [row.raw for row in result[1:] if not managed(row)] == [row.raw for row in initial[1:] if not managed(row)]
            assert len([row for row in result[1:] if managed(row)]) == 8
            for row in result[1:]:
                if managed(row):
                    assert_only_link(old.get(row.rid, source[row.rid]), row, english and row.rid not in old)
            assert build(output, {}, {}, english, cuirasses=source, cuirass_assignments=assignments) == data
            for family in ('unenchanted_armor', 'boots', 'greaves', 'gauntlets', 'helmets', 'shields'):
                denied(lambda: build(path, {}, {}, cuirasses=source, cuirass_assignments=assignments, **{family: source}))
    assert {path: hashlib.sha256(path.read_bytes()).digest() for path in protected} == hashes
    print('PASS:18 exact cuirass identities/14 private ENCHs;4artifact/museum alias pairs and8 native links; '
          'source powers, Legion/museum scripts, all other armor/world/lore records and physical/economic fields preserved; '
          'alias poisoning denied, LOAD payloads isolated, temporary3-addon build/header/idempotence; no installed writes')


if __name__ == '__main__':
    main()
