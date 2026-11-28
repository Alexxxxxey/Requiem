#!/usr/bin/env python3
"""Ensure Lua-only capacity adds no native records; verify precise unbake guards.

This does not establish universal replacer compatibility: older Requiem native
overrides for other mechanics still exist and retain their own compatibility.
"""
import hashlib
import inspect
import json
from pathlib import Path
import struct
import tempfile

from build_ingredient_harvest_patch import Record, header_count, records, sub
from build_staff_records import ADDONS, build
from enchantment_capacity_values import DATA, ROOT, capacity
from remove_baked_enchantment_capacities import (historical_new_record,
                                                restore_records, set_capacity)


def item(kind, rid, subtype=None, model=b'original\\mesh.nif\0'):
    subtype = (0 if kind != b'CLOT' else 8) if subtype is None else subtype
    tag, length, offset, fmt = DATA[kind]
    payload = bytearray((n * 7 + 3) % 256 for n in range(length))
    struct.pack_into('<H' if kind == b'WEAP' else '<i', payload,
                     8 if kind == b'WEAP' else 0, subtype)
    struct.pack_into(fmt, payload, offset, 123)
    return Record(kind, sub('NAME', rid.encode() + b'\0')
                  + sub('FNAM', b'Original localized name\0')
                  + sub('MODL', model) + sub(tag, bytes(payload))
                  + sub('SCRI', b'original_script\0')
                  + sub('ENAM', b'original_enchantment\0'), 987, 1024)


def replace_field(record, tag, payload):
    return Record(record.kind, b''.join(sub(t, payload if t == tag else p)
                                       for t, p in record.fields), record.unknown, record.flags)


def header(rows):
    return header_count(Record(b'TES3', sub('HEDR', bytes(300))), len(rows))


def unpack(data, path):
    path.write_bytes(data)
    return list(records(path))


def synthetic():
    cases = 0
    with tempfile.TemporaryDirectory(prefix='requiem-capacity-unbake-tests-') as raw:
        target = Path(raw) / 'fixture.omwaddon'
        for kind in DATA:
            existing = item(kind, 'existing')
            new = item(kind, 'new')
            unaffected = item(kind, 'unrelated', model=b'replacer\\untouched.nif\0')
            values, sources = {'existing': 120, 'new': 340}, {'existing': existing, 'new': new}
            baseline = [header([existing]), existing]
            for english in (False, True):
                names = {'new': 'Authored Historical Name'}
                baked_existing = set_capacity(existing, 120)
                baked_new = historical_new_record(new, 340, english=english, names=names)
                current = [header([baked_existing, baked_new]), baked_existing, baked_new]
                output, detail = restore_records(current, baseline, values, sources,
                                                 english=english, names=names)
                restored = unpack(output, target)
                assert restored[1].raw == existing.raw
                assert detail['removedCapacityOnlyNew'] == ['new']
                assert not detail['retainedConcurrentNew']
                assert len(restored) == 2
                # A concurrent replacer or feature changes fields on both
                # existing and formerly capacity-only native records. Retain
                # every such edit; remove only the capacity delta.
                edited_existing = replace_field(baked_existing, 'MODL', b'replacer\\existing.nif\0')
                edited_new = replace_field(baked_new, 'MODL', b'replacer\\new.nif\0')
                edited_new = replace_field(edited_new, 'SCRI', b'new_feature_script\0')
                current = [header([edited_existing, unaffected, edited_new]),
                           edited_existing, unaffected, edited_new]
                output, detail = restore_records(current, baseline, values, sources,
                                                 english=english, names=names)
                restored = unpack(output, target)
                assert [r.rid for r in restored[1:]] == ['existing', 'unrelated', 'new']
                assert restored[1].raw == set_capacity(edited_existing, capacity(existing)).raw
                assert restored[2].raw == unaffected.raw
                assert restored[3].raw == set_capacity(edited_new, capacity(new)).raw
                assert detail['retainedConcurrentNew'] == ['new']
                assert not detail['removedCapacityOnlyNew']
                # The production builder's optional/default route does not
                # write capacity or erase a winning replacer's current fields.
                assert build(target, {}, {}) == output
                assert dict(restored[1].fields)['MODL'] == b'replacer\\existing.nif\0'
                assert dict(restored[3].fields)['MODL'] == b'replacer\\new.nif\0'
                cases += 1
    return cases


def installed():
    historical = json.loads((ROOT / 'docs/data/enchanting_capacity/material_capacities_20261026.json').read_text())
    rollback = json.loads((ROOT / 'docs/data/enchanting_capacity/native_capacity_removed_20261026.json').read_text())
    no_native = {r['recordId'] for r in historical['rows'] if not r['wasOwnOverride']}
    prior = {r['recordId']: r['beforeCapacity'] for r in historical['rows'] if r['wasOwnOverride']}
    assert len(no_native) == 202 and len(prior) == 1242
    # Neither the default builder nor its public production API can receive a
    # capacity map after the Lua-only correction.
    assert not any('capacity' in name or 'capacities' in name
                   for name in inspect.signature(build).parameters)
    checks = 0
    for addon in ADDONS:
        path = ROOT / addon
        before = path.read_bytes()
        actual = {r.rid: r for r in records(path) if r.kind in DATA}
        retained = set(rollback['addons'][addon]['retainedConcurrentNew'])
        assert set(actual) & no_native == retained, 'capacity-only native override returned: ' + addon
        for rid, expected in prior.items():
            assert capacity(actual[rid]) == expected, 'baked native capacity returned: ' + addon + '/' + rid
            checks += 1
        assert build(path, {}, {}) == before
        assert hashlib.sha256(path.read_bytes()).digest() == hashlib.sha256(before).digest()
    for text, expected in rollback['sourceHashesBeforeAndAfter'].items():
        assert hashlib.sha256(Path(text).read_bytes()).hexdigest() == expected
    return checks


def main():
    cases = synthetic()
    checks = installed()
    print('PASS: %d three-kind concurrent/replacer rollback cases; %d installed original-capacity observations; 202 capacity-only overrides absent per addon; normal builder has no capacity API or native capacity writes; five source masters unchanged'
          % (cases, checks))


if __name__ == '__main__':
    main()
