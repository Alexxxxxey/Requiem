#!/usr/bin/env python3
"""Native preservation, localization and exact source-copy checks (no game)."""
import hashlib
from pathlib import Path
import tempfile

from build_daedra_equipment import ROOT, build, clone_record, patch, read_definitions, read_sources
from build_ingredient_harvest_patch import ADDONS, Record, header_count, one, records, sub
from build_property_catalog import config_files


def digest(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def unchanged_header(before, after, expected_count):
    left, right = before.fields, after.fields
    assert [tag for tag, _ in left] == [tag for tag, _ in right]
    for (tag, old), (_, new) in zip(left, right):
        assert (old[:296] == new[:296] and int.from_bytes(new[296:300], 'little') == expected_count
                if tag == 'HEDR' else old == new), 'unrelated TES3 header change'


def main():
    definitions = read_definitions()
    own = {row['cursedId'] for row in definitions}
    assert len(own) == 10 and sum(row['kind'] == 'weapon' for row in definitions) == 8
    paths = config_files(Path.home() / 'Library/Preferences/openmw/openmw.cfg')[0]
    masters = [path for path in paths if Path(path).name.lower() not in {n.lower() for n in ADDONS}]
    source_hashes = {path: digest(path) for path in masters}
    sources = read_sources(paths, definitions)
    output = build(ROOT, paths)
    for name in ADDONS:
        path = ROOT / name
        before = list(records(path))
        english = name == 'Requiem_EN.omwaddon'
        with tempfile.TemporaryDirectory(prefix='requiem-daedra-native-test-') as directory:
            fixture = Path(directory) / name
            # Exercise actual insertion into an existing unrelated addon stream,
            # not just byte equality against already-generated current records.
            retained = [r for r in before[1:] if not (r.kind in (b'WEAP', b'ARMO') and r.rid in own)]
            fixture.write_bytes(header_count(before[0], len(retained)).raw + b''.join(r.raw for r in retained))
            baseline = list(records(fixture))
            result = patch(fixture, sources, definitions, english)
            fixture.write_bytes(result)
            after = list(records(fixture))
            observed = [r for r in after[1:] if r.kind in (b'WEAP', b'ARMO') and r.rid in own]
            assert len(observed) == 10 and {r.rid for r in observed} == own
            kept = [r.raw for r in after[1:] if not (r.kind in (b'WEAP', b'ARMO') and r.rid in own)]
            assert kept == [r.raw for r in retained], 'unrelated record bytes/order changed'
            unchanged_header(baseline[0], after[0], len(after) - 1)
            local_sources = dict(sources)
            for r in retained:
                if r.kind in (b'WEAP', b'ARMO') and r.rid in sources:
                    local_sources[r.rid] = r
            index = {r.rid: r for r in observed}
            for row in definitions:
                source = local_sources[row['sourceId']]
                actual = index[row['cursedId']]
                assert actual.raw == clone_record(source, row, english).raw
                assert not any(tag in ('ENAM', 'SCRI') for tag, _ in actual.fields)
                for tag in ('MODL', 'ITEX', 'WPDT' if actual.kind == b'WEAP' else 'AODT'):
                    assert one(source.fields, tag) == one(actual.fields, tag), 'raw model/stats/value drift'
                expected_name = row['englishName'].encode('ascii') + b'\0' if english else one(source.fields, 'FNAM')
                assert one(actual.fields, 'FNAM') == expected_name, 'ordinary localized name changed'
            assert patch(fixture, sources, definitions, english) == result, 'builder not idempotent'
            # The installed addon must contain precisely the same ten copies.
            current = {r.rid: r.raw for r in before[1:] if r.kind in (b'WEAP', b'ARMO') and r.rid in own}
            assert current == {r.rid: r.raw for r in observed}, 'current owned records are stale'
            assert output[path] == path.read_bytes(), '--check parity lost'

    # An upstream enchant/script must not become a second curse/payload route;
    # preserve every other field, raw numeric data, and native record flags.
    row = definitions[0]
    source = sources[row['sourceId']]
    scripted = Record(source.kind, source.payload + sub('ENAM', b'foreign_enchant\0')
                      + sub('SCRI', b'foreign_script\0') + sub('XTRA', b'opaque-data'),
                      source.unknown, source.flags)
    cloned = clone_record(scripted, row)
    assert dict(cloned.fields)['XTRA'] == b'opaque-data'
    assert not any(tag in ('ENAM', 'SCRI') for tag, _ in cloned.fields)
    assert one(cloned.fields, 'WPDT') == one(source.fields, 'WPDT')
    assert (cloned.flags, cloned.unknown) == (source.flags, source.unknown)
    try:
        read_sources([], definitions)
    except ValueError:
        pass
    else:
        raise AssertionError('missing sources accepted')
    assert source_hashes == {path: digest(path) for path in masters}, 'external content was modified'
    print('PASS: ten exact ordinary WEAP/ARMO copies, RU/EN names, raw stats/value/model, no ENAM/SCRI, insertion/idempotence, unrelated byte/order/header and external-source preservation')


if __name__ == '__main__':
    main()
