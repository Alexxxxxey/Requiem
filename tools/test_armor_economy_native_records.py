#!/usr/bin/env python3
"""Armor price model: source authentication, real formula, byte preservation.

Temporary addon builds only by default; --check-installed also compares the
three own addons. This verifies native records, not gameplay/merchant UI.
"""
import argparse
import hashlib
import json
from pathlib import Path
import struct
import tempfile

from armor_economy_values import (BOUND_IDS, CRAFT_IMPORTS, MASTERS, ROOT, armor_type,
                                  deleted, extend_price_masters, patch_values,
                                  read_armor_prices, read_english_names,
                                  read_sources, validate_values)
from build_ingredient_harvest_patch import Record, header_count, one, records, sub
from build_property_catalog import config_files
from build_staff_records import ADDONS, build


def denied(fn):
    try:
        fn()
    except (ValueError, RuntimeError):
        return
    raise AssertionError('invalid armor price/source accepted')


def armo(rid='iron_cuirass', kind=1, value=987, *, flags=0):
    return Record(b'ARMO', sub('NAME', rid.encode() + b'\0')
                  + sub('FNAM', b'Localized source\0')
                  + sub('AODT', struct.pack('<ifiiii', kind, 12.5, value, 345, 67, 89))
                  + sub('SCRI', b'quest_script\0') + sub('ENAM', b'source_enchantment\0'), 123, flags)


def write(path, rows):
    header = Record(b'TES3', sub('HEDR', bytes(300)))
    path.write_bytes(header_count(header, len(rows)).raw + b''.join(r.raw for r in rows))


def value(record):
    return struct.unpack_from('<i', one(record.fields, 'AODT', 24), 8)[0]


def assert_only_price(before, after, expected, *, english_name=None):
    assert (after.kind, after.rid, after.unknown, after.flags) == (before.kind, before.rid, before.unknown, before.flags)
    assert value(after) == expected
    want = []
    for tag, payload in before.fields:
        if tag == 'AODT':
            payload = payload[:8] + struct.pack('<i', expected) + payload[12:]
        elif tag == 'FNAM' and english_name is not None:
            payload = english_name.encode('ascii') + b'\0'
        want.append((tag, payload))
    assert after.fields == want, before.rid


def synthetic():
    for invalid in [-1, 2147483648, True, False, 3.5, 3.0, '5', None, float('inf'), float('nan')]:
        denied(lambda v=invalid: validate_values({'iron_cuirass': v}))
    for rid in ['', 'Iron_cuirass', ' iron_cuirass', 'iron_cuirass ', 'a\tb', 'a\0b', 7]:
        denied(lambda r=rid: validate_values({r: 10}))
    for rid in BOUND_IDS:
        denied(lambda r=rid: validate_values({r: 10}))
    denied(lambda: validate_values([]))
    source = armo()
    for price in [0, 2147483647]:
        edited = patch_values([source], {'iron_cuirass': price}, {'iron_cuirass': source})[0]
        assert_only_price(source, edited, price)
    added = patch_values([], {'iron_cuirass': 1234}, {'iron_cuirass': source},
                         english=True, names={'iron_cuirass': 'Iron Cuirass'})[0]
    assert_only_price(source, added, 1234, english_name='Iron Cuirass')
    # Existing localized names and all source links survive price-only enrollment.
    edited = patch_values([source], {'iron_cuirass': 1}, {'iron_cuirass': source}, english=True)[0]
    assert_only_price(source, edited, 1)
    denied(lambda: patch_values([], {'iron_cuirass': 1}, {'iron_cuirass': source}, english=True))
    denied(lambda: patch_values([], {'iron_cuirass': 1}, {}))
    denied(lambda: patch_values([source, source], {'iron_cuirass': 1}, {'iron_cuirass': source}))
    for bad in [armo(flags=0x20), armo(kind=11), Record(source.kind, source.payload + sub('DELE', bytes(4))),
                Record(source.kind, source.payload + sub('AODT', bytes(24))),
                Record(source.kind, source.payload + sub('ENAM', b'duplicate\0')),
                Record(b'CLOT', source.payload)]:
        denied(lambda b=bad: patch_values([], {'iron_cuirass': 1}, {'iron_cuirass': b}))
    denied(lambda: patch_values([armo(kind=0)], {'iron_cuirass': 1}, {'iron_cuirass': source}))
    header = Record(b'TES3', sub('HEDR', bytes(300)))
    extended = extend_price_masters(header)
    assert [v.rstrip(b'\0').decode('ascii') for t, v in extended.fields if t == 'MAST'] == list(MASTERS)
    assert extend_price_masters(extended).raw == extended.raw
    for bad in [Record(b'TES3', header.payload + sub('MAST', b'Morrowind.esm\0')),
                Record(b'TES3', header.payload + sub('MAST', b'Morrowind.esm\0') + sub('DATA', b'bad')),
                Record(b'TES3', extended.payload + sub('MAST', b'Morrowind.esm\0') + sub('DATA', bytes(8))),
                Record(b'TES3', header.payload + sub('GMDT', b'trailing')
                       + sub('MAST', b'Morrowind.esm\0') + sub('DATA', bytes(8)))]:
        denied(lambda h=bad: extend_price_masters(h))
    with tempfile.TemporaryDirectory(prefix='requiem-armor-source-') as raw:
        directory = Path(raw)
        paths = [directory / name for name in MASTERS]
        source_rows = {'Morrowind.esm': [source] + [armo(rid) for rid in BOUND_IDS]}
        for rid, (master, kind) in CRAFT_IMPORTS.items():
            source_rows.setdefault(master, []).append(armo(rid, kind))
        for p in paths:
            write(p, source_rows.get(p.name, []))
        winners, origin, _ = read_sources(paths)
        assert set(winners) == {'iron_cuirass'} | set(CRAFT_IMPORTS)
        assert not (set(winners) & BOUND_IDS)
        # Official DLC winners replace earlier versions without importing unrelated mods.
        restored = armo(value=12)
        write(paths[1], [restored])
        assert read_sources(paths)[0]['iron_cuirass'].raw == restored.raw
        for bad_rows in [[restored, restored], [armo(flags=0x20)], [armo(kind=11)]]:
            write(paths[1], bad_rows)
            denied(lambda: read_sources(paths))
        write(paths[1], [])
        foreign = directory / 'OtherMod.esm'
        write(foreign, [armo('foreign_armor')])
        assert 'foreign_armor' not in read_sources(paths + [foreign])[0]
        denied(lambda: read_sources(paths + [paths[0]]))
        denied(lambda: read_sources(paths[:-1]))
        bad_id = next(rid for rid, (master, _) in CRAFT_IMPORTS.items() if master == 'OAAB_Data.esm')
        bad_imports = [armo(rid, kind + 1 if rid == bad_id else kind)
                       for rid, (master, kind) in CRAFT_IMPORTS.items() if master == 'OAAB_Data.esm']
        write(paths[-1], bad_imports)
        denied(lambda: read_sources(paths))
        write(paths[-1], source_rows['OAAB_Data.esm'] + [armo('foreign_crafted_armor')])
        assert 'foreign_crafted_armor' not in read_sources(paths)[0]
        # Exercise actual Lua authoring/policy guards against the authenticated
        # minimal source fixture, without modifying the real project config.
        root = directory / 'project'
        config = root / 'scripts/Requiem/balance_config.lua'
        config.parent.mkdir(parents=True)
        config.write_text("local c=dofile(%s);c.economy.armorValues={};return c\n"
                          % json.dumps(str(ROOT / 'scripts/Requiem/balance_config.lua')))
        export = read_armor_prices(root, paths)
        assert set(export.values) == set(winners)
        export.verify_sources_unchanged()
        write(paths[1], [armo(value=444)])
        denied(export.verify_sources_unchanged)
        write(paths[1], [])
        config.write_text("local c=dofile(%s);c.economy.armorValues={foreign_armor=123};return c\n"
                          % json.dumps(str(ROOT / 'scripts/Requiem/balance_config.lua')))
        denied(lambda: read_armor_prices(root, paths))
        config.write_text("local c=dofile(%s);c.economy.armorValues={};return c\n"
                          % json.dumps(str(ROOT / 'scripts/Requiem/balance_config.lua')))
        manifest = root / 'scripts/Requiem/equipment_set_manifest.lua'
        manifest.write_text("local c=dofile(%s);c.items[%s].craftable=false;return c\n"
                            % (json.dumps(str(ROOT / 'scripts/Requiem/equipment_set_manifest.lua')),
                               json.dumps(next(iter(CRAFT_IMPORTS)))))
        denied(lambda: read_armor_prices(root, paths))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check-installed', action='store_true')
    args = parser.parse_args()
    synthetic()
    prices = read_armor_prices(ROOT, config_files(Path.home() / 'Library/Preferences/openmw/openmw.cfg')[0])
    assert len(prices.values) == 410 and len(prices.sources) == 410
    assert len([rid for rid in prices.values if rid in CRAFT_IMPORTS]) == 8
    assert not (set(prices.values) & BOUND_IDS)
    names = read_english_names()
    assert len(names) == 290 and set(names) <= set(prices.values)
    protected = [ROOT / name for name in ADDONS] + list(prices.paths.values())
    hashes = {p: hashlib.sha256(p.read_bytes()).hexdigest() for p in protected}
    observed, additions = 0, {}
    with tempfile.TemporaryDirectory(prefix='requiem-armor-prices-') as raw:
        directory = Path(raw)
        for name in ADDONS:
            path = ROOT / name
            previous = list(records(path))
            # Default callers retain the old builder contract exactly.
            assert build(path, {}, {}) == path.read_bytes()
            output = build(path, {}, {}, english=name == 'Requiem_EN.omwaddon',
                           armor_values=prices.values, armor_value_sources=prices.sources,
                           armor_value_names=names)
            target = directory / name
            target.write_bytes(output)
            updated = list(records(target));old_ids = {r.rid for r in previous if r.kind == b'ARMO'}
            new_ids = {r.rid for r in updated if r.kind == b'ARMO'}
            additions[name] = len(new_ids - old_ids)
            expected_header = header_count(extend_price_masters(previous[0]), len(updated) - 1)
            assert updated[0].raw == expected_header.raw
            assert struct.unpack_from('<I', one(updated[0].fields, 'HEDR'), 296)[0] == len(updated) - 1
            old_unpriced = [r.raw for r in previous[1:] if r.kind != b'ARMO' or r.rid not in prices.values]
            new_unpriced = [r.raw for r in updated[1:] if r.kind != b'ARMO' or r.rid not in prices.values]
            assert old_unpriced == new_unpriced, 'unpriced records/order changed'
            def position_key(record):
                return (record.kind, record.rid) if record.kind == b'ARMO' else record.raw
            assert [position_key(r) for r in updated[1:len(previous)]] == [position_key(r) for r in previous[1:]]
            before = {r.rid: r for r in previous if r.kind == b'ARMO'}
            after = {r.rid: r for r in updated if r.kind == b'ARMO'}
            for rid, expected in prices.values.items():
                was = before.get(rid, prices.sources[rid])
                translated = names[rid] if name == 'Requiem_EN.omwaddon' and rid not in before else None
                assert_only_price(was, after[rid], expected, english_name=translated)
                observed += 1
            assert build(target, {}, {}, english=name == 'Requiem_EN.omwaddon',
                         armor_values=prices.values, armor_value_sources=prices.sources,
                         armor_value_names=names) == output, 'armor price generation not idempotent'
            if args.check_installed:
                assert output == path.read_bytes(), 'installed armor prices stale: ' + name
    prices.verify_sources_unchanged()
    assert all(hashlib.sha256(p.read_bytes()).hexdigest() == h for p, h in hashes.items())
    print('PASS: %d native armor price observations; %s additions; unchanged physical/ENAM/script/flag/other records, headers/order/English names/idempotence/source guards' % (observed, json.dumps(additions)))


if __name__ == '__main__':
    main()
