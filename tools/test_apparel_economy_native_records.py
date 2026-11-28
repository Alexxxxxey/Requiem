#!/usr/bin/env python3
"""Exact approved apparel prices through the existing native CLOT writer.

The dated audit supplies only the reviewed ID set/source provenance. Expected
prices always come from balance.economy.apparelValues. By default the three
real addons are transformed in temporary files; --check-installed also checks
that their installed prices already match the current config.
"""
import argparse
import csv
import hashlib
from pathlib import Path
import struct
import tempfile

from build_ingredient_harvest_patch import Record, header_count, one, records, sub
from build_staff_records import (ADDONS, EN_NAMES, ROOT, SOURCE, build,
                                build_apparel_overrides, read_apparel_config,
                                read_apparel_price_sources, read_apparel_source,
                                read_apparel_values, validate_apparel_values, read_apparel_names)
from test_apparel_enchantment_removal import clothing, with_fields
from test_shoe_speech_native_records import approved_name


def denied(fn):
    try:
        fn()
    except ValueError:
        return
    raise AssertionError('invalid apparel price/source accepted')


def native_value(record):
    return struct.unpack_from('<H', one(record.fields, 'CTDT', 12), 8)[0]


def write_records(path, rows):
    header = Record(b'TES3', sub('HEDR', bytes(300)))
    path.write_bytes(header_count(header, len(rows)).raw + b''.join(r.raw for r in rows))


def only_allowed_changes(before, after, value, *, enchantment=None, change_enchantment=False,
                         english_copy=False, expected_name=None):
    assert (after.kind, after.rid, after.unknown, after.flags) == (
        before.kind, before.rid, before.unknown, before.flags)
    assert native_value(after) == value, before.rid
    ignored = ({'ENAM'} if change_enchantment else set()) | ({'FNAM'} if english_copy or expected_name is not None else set())
    expected = []
    for tag, payload in before.fields:
        if tag in ignored:
            continue
        if tag == 'CTDT':
            payload = payload[:8] + struct.pack('<H', value) + payload[10:]
        expected.append((tag, payload))
    assert [(t, v) for t, v in after.fields if t not in ignored] == expected, before.rid
    if change_enchantment:
        links = [v for t, v in after.fields if t == 'ENAM']
        assert links == ([enchantment.encode('ascii') + b'\0'] if enchantment else []), before.rid
    if expected_name is not None:
        assert isinstance(expected_name, bytes)
        assert one(after.fields, 'FNAM') == expected_name, before.rid
    elif english_copy:
        assert one(after.fields, 'FNAM') == EN_NAMES[before.rid].encode('ascii') + b'\0'


def synthetic_guards():
    for value in (-1, 65536, True, False, 1.5, 1.0, '100', None, float('nan'), float('inf')):
        denied(lambda v=value: validate_apparel_values({'moon_and_star': v}))
    for rid in ('', 'Moon_and_star', ' moon_and_star', 'moon_and_star ', 'a\tb', 'a\nb', 12):
        denied(lambda r=rid: validate_apparel_values({r: 50}))
    denied(lambda: validate_apparel_values([]))
    rid = 'moon_and_star'
    source = clothing(rid, 8, 'native_moon_en', localized=True)
    own = clothing(rid, 8, 'existing_own_en', localized=True, flags=0x2000, unknown=91)
    for value in (0, 65535):
        result = build_apparel_overrides([own], {}, values={rid: value}, value_sources={rid: source})
        only_allowed_changes(own, result[0], value)
    # Price-only eligibility never implies removing/replacing the enchantment.
    for english in (False, True):
        added = build_apparel_overrides([], {}, english, values={rid: 2100}, value_sources={rid: source})
        only_allowed_changes(source, added[0], 2100, english_copy=english)
    denied(lambda: build_apparel_overrides([], {}, values={rid: 10}))
    denied(lambda: build_apparel_overrides([], {}, values={}, value_sources={rid: source}))
    denied(lambda: build_apparel_overrides([own, own], {}, values={rid: 10}, value_sources={rid: source}))
    for bad in (with_fields(source, source.fields, kind=b'WEAP'),
                with_fields(source, source.fields, flags=0x20),
                with_fields(source, source.fields + [('DELE', bytes(4))]),
                clothing(rid, 10, 'native_moon_en')):
        denied(lambda b=bad: build_apparel_overrides([], {}, values={rid: 10}, value_sources={rid: b}))
    duplicate = with_fields(own, own.fields + [('ENAM', b'other_en\0')])
    denied(lambda: build_apparel_overrides([duplicate], {}, values={rid: 10}, value_sources={rid: source}))
    # The unpriced/default contract still removes only an explicitly supplied
    # old-style enrollment; a price-only source is not silently enrolled there.
    plain = build_apparel_overrides([own], {rid: source})[0]
    only_allowed_changes(own, plain, native_value(own), change_enchantment=True)
    with tempfile.TemporaryDirectory(prefix='requiem-price-source-') as directory:
        directory = Path(directory)
        base = directory / 'Morrowind.esm'
        tribunal = directory / 'Tribunal.esm'
        bloodmoon = directory / 'Bloodmoon.esm'
        winning = clothing(rid, 8, 'dlc_winning_en', localized=True, flags=0x400)
        write_records(base, [source])
        write_records(tribunal, [winning])
        write_records(bloodmoon, [])
        assert read_apparel_price_sources(base, {rid: 200})[rid].raw == winning.raw
        denied(lambda: read_apparel_price_sources(base, {'missing_clothing': 200}))
        write_records(bloodmoon, [with_fields(winning, winning.fields, flags=0x20)])
        denied(lambda: read_apparel_price_sources(base, {rid: 200}))
        # A later valid winning record can restore an earlier deleted one.
        write_records(tribunal, [with_fields(winning, winning.fields, flags=0x20)])
        write_records(bloodmoon, [winning])
        assert read_apparel_price_sources(base, {rid: 200})[rid].raw == winning.raw
        write_records(bloodmoon, [winning, winning])
        denied(lambda: read_apparel_price_sources(base, {rid: 200}))
        bloodmoon.unlink()
        denied(lambda: read_apparel_price_sources(base, {rid: 200}))
        # The config reader has no dated census dependency: future exact maps
        # remain possible, while the real-config census is asserted below.
        config = directory / 'scripts/Requiem/balance_config.lua'
        config.parent.mkdir(parents=True)
        config.write_text("return {economy={apparelValues={moon_and_star=1234}}}\n")
        assert read_apparel_values(directory) == {rid: 1234}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check-installed', action='store_true')
    args = parser.parse_args()
    synthetic_guards()
    audit = ROOT / 'docs/data/morrowind_enchanted_items/apparel_economy_audit_20261025.csv'
    with audit.open(encoding='utf-8-sig', newline='') as stream:
        evidence = list(csv.DictReader(stream))
    expected_ids = {r['record_id'] for r in evidence}
    assert len(evidence) == len(expected_ids) == 324
    prices = read_apparel_values()
    names = read_apparel_names()
    assert set(prices) == expected_ids, 'missing/extra canonical reviewed apparel price keys'
    assert set(names) <= expected_ids, 'approved rename outside exact apparel price scope'
    assert expected_ids <= set(EN_NAMES), 'new English CLOT must have explicit display names'
    profiles = read_apparel_config()
    source = read_apparel_source(SOURCE, profiles)
    price_source = read_apparel_price_sources(SOURCE, prices)
    assignments = {rid: p['replacement'] for rid, p in profiles.items() if 'replacement' in p}
    assert set(source) <= expected_ids
    price_only = expected_ids - set(source)
    assert 'moon_and_star' in price_only
    assert sum(rid.startswith('sanguine') for rid in price_only) == 27
    masters = [SOURCE, SOURCE.with_name('Tribunal.esm'), SOURCE.with_name('Bloodmoon.esm')]
    protected = masters + [ROOT / name for name in ADDONS]
    hashes = {p: hashlib.sha256(p.read_bytes()).digest() for p in protected}
    winning = {}
    for master in masters:
        for row in records(master):
            if row.kind == b'CLOT' and row.rid in expected_ids:
                winning[row.rid] = (master.name, row)
    assert {rid: master for rid, (master, _) in winning.items()} == {
        row['record_id']: row['official_source'] for row in evidence}
    assert {rid: row.raw for rid, (_, row) in winning.items()} == {
        rid: row.raw for rid, row in price_source.items()}
    with tempfile.TemporaryDirectory(prefix='requiem-apparel-economy-') as directory:
        for name in ADDONS:
            path = ROOT / name
            original = list(records(path))
            old = {r.rid: r for r in original if r.kind == b'CLOT' and r.rid in prices}
            if args.check_installed:
                assert set(old) == expected_ids, name + ': missing priced CLOT override'
                assert {rid: native_value(row) for rid, row in old.items()} == prices, name + ': stale prices'
                for rid in names:
                    assert one(old[rid].fields, 'FNAM') == approved_name(
                        names, rid, name == 'Requiem_EN.omwaddon'), name + ': stale approved name: ' + rid
            options = dict(english=name == 'Requiem_EN.omwaddon', apparel=source,
                           apparel_assignments=assignments, apparel_values=prices,
                           apparel_value_sources=price_source, apparel_names=names,
                           apparel_name_sources={rid: price_source[rid] for rid in names})
            result = build(path, {}, {}, **options)
            temporary = Path(directory) / name
            temporary.write_bytes(result)
            parsed = list(records(temporary))
            assert struct.unpack_from('<I', one(parsed[0].fields, 'HEDR'), 296)[0] == len(parsed) - 1
            current = {r.rid: r for r in parsed if r.kind == b'CLOT' and r.rid in prices}
            assert set(current) == expected_ids
            assert {rid: native_value(row) for rid, row in current.items()} == prices
            for rid, row in current.items():
                before = old.get(rid, price_source[rid])
                only_allowed_changes(before, row, prices[rid], enchantment=assignments.get(rid),
                                     change_enchantment=rid in source,
                                     english_copy=options['english'] and rid not in old,
                                     expected_name=approved_name(names, rid, options['english']))
            # No existing record moves and every non-enrolled record, including
            # native ENCH/SCPT/INFO, keeps its original bytes and flags.
            for before, after in zip(original[1:], parsed[1:]):
                assert before.kind == after.kind
                if before.kind != b'CLOT' or before.rid not in prices:
                    assert before.raw == after.raw
                else:
                    assert before.rid == after.rid
            additions = parsed[len(original):]
            assert {r.rid for r in additions} == expected_ids - set(old)
            assert all(r.kind == b'CLOT' for r in additions)
            assert build(temporary, {}, {}, **options) == result
    assert {p: hashlib.sha256(p.read_bytes()).digest() for p in protected} == hashes
    print('PASS: canonical324 exact apparel values in all3 native variants; price-only '
          'Sanguine/MoonStar/current overrides, winning official source identity, '
          'approved localized names and other non-value bytes/scripts/ENAM/order/flags, boundaries/invalid/missing '
          'sources, header/idempotence and untouched masters/addons'
          + ('; installed prices verified' if args.check_installed else '; temporary outputs only'))


if __name__ == '__main__':
    main()
