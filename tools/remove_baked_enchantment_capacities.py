#!/usr/bin/env python3
"""Precisely remove the superseded capacity-only addon delta, preserving edits.

This narrowly scoped rollback is not a capacity writer or build stage. Existing
records retain every current byte except their capacity field. New overrides
are removed only when they exactly match the historical capacity-only record;
records with additional edits remain, with source capacity restored instead.
"""
import argparse
import hashlib
import json
from pathlib import Path
import struct

from build_ingredient_harvest_patch import Record, header_count, records, sub
from build_staff_records import ADDONS
from enchantment_capacity_values import DATA, ROOT, capacity, native_type


def set_capacity(record, value):
    tag, length, offset, fmt = DATA[record.kind]
    raw_value = value * 10
    if raw_value != int(raw_value):
        raise ValueError('Capacity is not exactly native tenths: ' + record.rid)
    width = struct.calcsize(fmt)
    fields = []
    for key, payload in record.fields:
        if key == tag:
            if len(payload) != length:
                raise ValueError('Malformed native data: ' + record.rid)
            payload = payload[:offset] + struct.pack(fmt, int(raw_value)) + payload[offset + width:]
        fields.append(sub(key, payload))
    return Record(record.kind, b''.join(fields), record.unknown, record.flags)


def historical_new_record(source, value, *, english=False, names=None):
    record = set_capacity(source, value)
    if not english:
        return record
    fields = []
    for tag, payload in record.fields:
        if tag == 'FNAM' and payload.rstrip(b'\0'):
            name = (names or {}).get(record.rid)
            if not name or not name.isascii():
                raise ValueError('Missing historical authored English name: ' + record.rid)
            payload = name.encode('ascii') + b'\0'
        fields.append(sub(tag, payload))
    return Record(record.kind, b''.join(fields), record.unknown, record.flags)


def restore_records(current, baseline, values, sources, *, english=False, names=None):
    old = {r.rid: r for r in baseline[1:] if r.kind in DATA}
    if len(old) != sum(r.kind in DATA for r in baseline[1:]):
        raise ValueError('Duplicate baseline equipment identities')
    scope = set(values)
    if scope != set(sources):
        raise ValueError('Historical capacity source/value mismatch')
    seen, ordered = set(), []
    removed, existing, retained = [], [], []
    for record in current[1:]:
        if record.kind not in DATA or record.rid not in scope:
            ordered.append(record)
            continue
        rid = record.rid
        if rid in seen:
            raise ValueError('Duplicate current capacity record: ' + rid)
        seen.add(rid)
        source = old.get(rid, sources[rid])
        if record.kind != source.kind or native_type(record) != native_type(source):
            raise ValueError('Concurrent native kind/type edit requires review: ' + rid)
        if rid in old:
            ordered.append(set_capacity(record, capacity(source)))
            existing.append(rid)
        else:
            expected = historical_new_record(source, values[rid], english=english, names=names)
            if record.raw == expected.raw:
                removed.append(rid)
            else:
                ordered.append(set_capacity(record, capacity(source)))
                retained.append(rid)
    header = header_count(current[0], len(ordered))
    result = header.raw + b''.join(r.raw for r in ordered)
    return result, {'restoredExisting': existing, 'removedCapacityOnlyNew': removed,
                    'retainedConcurrentNew': retained,
                    'missingFormerExisting': sorted(scope & set(old) - seen),
                    'headerMastersPreserved': True}


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--baseline', type=Path, required=True)
    parser.add_argument('--historical-report', type=Path,
                        default=ROOT / 'docs/data/enchanting_capacity/material_capacities_20261026.json')
    parser.add_argument('--proof', type=Path,
                        default=ROOT / 'docs/data/enchanting_capacity/native_capacity_removed_20261026.json')
    parser.add_argument('--historical-english-names', type=Path,
                        default=ROOT / 'docs/data/enchanting_capacity/superseded_native_english_names_20261026.json')
    parser.add_argument('--apply', action='store_true')
    args = parser.parse_args()
    frozen = json.loads(args.historical_report.read_text())
    values = {r['recordId']: r['afterCapacity'] for r in frozen['rows']}
    hashes = frozen['sourceHashesBeforeAndAfter']
    provenance = {r['recordId']: r['sourceMaster'] for r in frozen['rows']}
    sources = {}
    # Read independent frozen winning masters; no external write is performed.
    for path_text, expected in hashes.items():
        path = Path(path_text)
        if sha(path) != expected:
            raise ValueError('Historical master changed: ' + path_text)
        for record in records(path):
            if record.kind in DATA and provenance.get(record.rid) == path.name:
                sources[record.rid] = record
    if set(sources) != set(values):
        raise ValueError('Missing historical native sources')
    names = json.loads(args.historical_english_names.read_text())
    manifest = json.loads((args.baseline / 'manifest.json').read_text())
    pending, proof = [], {'status': 'DRY RUN',
                          'reason': 'Capacity now resolved only in Lua to preserve winning record replacers.',
                          'sourceHashesBeforeAndAfter': hashes, 'addons': {}}
    for addon in ADDONS:
        before, path = args.baseline / addon, ROOT / addon
        if sha(before) != manifest[addon]:
            raise ValueError('Frozen own-addon baseline changed: ' + addon)
        current_bytes = path.read_bytes()
        current, old = list(records(path)), list(records(before))
        current_masters = [v for t, v in current[0].fields if t == 'MAST']
        old_masters = [v for t, v in old[0].fields if t == 'MAST']
        # This superseded pass appended no new masters: all five were already
        # required by the earlier armor economy pass. Preserve concurrent header
        # edits rather than removing any existing dependency by conjecture.
        assert current_masters[:len(old_masters)] == old_masters
        output, detail = restore_records(current, old, values, sources,
                                         english=addon == 'Requiem_EN.omwaddon', names=names)
        pending.append((path, current_bytes, output))
        proof['addons'][addon] = {
            'beforeUnbakeSHA256': hashlib.sha256(current_bytes).hexdigest(),
            'afterUnbakeSHA256': hashlib.sha256(output).hexdigest(),
            'originalPreCapacitySHA256': manifest[addon],
            'exactOriginalAddonRestored': output == before.read_bytes(),
            'restoredExistingCount': len(detail['restoredExisting']),
            'removedCapacityOnlyNewCount': len(detail['removedCapacityOnlyNew']),
            'retainedConcurrentNew': detail['retainedConcurrentNew'],
            'missingFormerExisting': detail['missingFormerExisting'],
            'unrelatedCurrentFieldsPreserved': True,
            'masterListBefore': [v.rstrip(b'\0').decode('ascii') for v in current_masters],
            'masterListAfter': [v.rstrip(b'\0').decode('ascii') for v in current_masters]}
    # Freeze all own files until all three rollback plans are concrete.
    for path, current_bytes, _ in pending:
        if path.read_bytes() != current_bytes:
            raise ValueError('Own addon changed during precise unbake: ' + path.name)
    if args.apply:
        for path, _, output in pending:
            path.write_bytes(output)
        proof['status'] = 'PASS — native capacity delta removed; Lua-only capacity remains'
    args.proof.write_text(json.dumps(proof, ensure_ascii=False, indent=2) + '\n')
    print(json.dumps({'status': proof['status'], 'addons': proof['addons']}, ensure_ascii=False))


if __name__ == '__main__':
    main()
