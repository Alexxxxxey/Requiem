#!/usr/bin/env python3
"""Clone the ten approved ordinary Daedric items into Requiem-owned identities.

Only owned WEAP/ARMO copies and TES3's record count change. Source plugins are
read-only. Player curse damage belongs to the Lua equipment policy, not ENCH.
"""
import argparse
import json
from pathlib import Path
import struct
import tempfile

from build_ingredient_harvest_patch import ADDONS, Record, header_count, one, records, sub
from build_property_catalog import config_files
from check_project import library_runner

ROOT = Path(__file__).resolve().parents[1]


def read_definitions(root=ROOT):
    with tempfile.TemporaryDirectory(prefix='requiem-daedra-identities-') as directory:
        output = Path(directory) / 'identities.tsv'
        script = Path(directory) / 'export.lua'
        script.write_text("""local rules=dofile(%s)
local out=assert(io.open(%s,'wb'))
for _,row in ipairs(rules.definitions()) do
    out:write(row.sourceId,'\\t',row.cursedId,'\\t',row.kind,'\\t',row.englishName,'\\n')
end
out:close()
""" % (json.dumps(str(Path(root) / 'scripts/Requiem/daedra_equipment_rules.lua')),
       json.dumps(str(output))))
        library_runner()(script, True)
        definitions = [dict(zip(('sourceId', 'cursedId', 'kind', 'englishName'), line.split('\t')))
                       for line in output.read_text().splitlines()]
    if len(definitions) != 10 or len({row['sourceId'] for row in definitions}) != 10:
        raise ValueError('Expected the ten distinct audited Daedric sources')
    if len({row['cursedId'] for row in definitions}) != 10:
        raise ValueError('Duplicate owned Daedra identity')
    for row in definitions:
        rid = row['cursedId']
        if row['kind'] not in ('weapon', 'armor') or not rid.startswith('rq_cursed_daedric_'):
            raise ValueError('Invalid owned Daedra definition')
        if len(rid.encode('ascii')) > 31 or any(c not in 'abcdefghijklmnopqrstuvwxyz_' for c in rid):
            raise ValueError(f'Invalid native owned ID: {rid}')
    return definitions


def read_sources(paths, definitions):
    expected = {row['sourceId']: b'WEAP' if row['kind'] == 'weapon' else b'ARMO'
                for row in definitions}
    sources = {}
    for path in paths:
        if Path(path).name.lower() in {name.lower() for name in ADDONS}:
            continue
        for record in records(path):
            if record.kind not in (b'WEAP', b'ARMO') or record.rid not in expected:
                continue
            if record.kind != expected[record.rid]:
                raise ValueError(f'Unexpected source type: {record.rid}')
            if record.flags & 0x20 or any(tag == 'DELE' for tag, _ in record.fields):
                sources.pop(record.rid, None)
            else:
                sources[record.rid] = record
    if set(sources) != set(expected):
        raise ValueError('Missing Daedric sources: ' + ', '.join(sorted(set(expected) - set(sources))))
    for record in sources.values():
        one(record.fields, 'FNAM')
        one(record.fields, 'MODL')
        one(record.fields, 'WPDT' if record.kind == b'WEAP' else 'AODT',
            32 if record.kind == b'WEAP' else 24)
    return sources


def clone_record(source, definition, english=False):
    fields = []
    for tag, value in source.fields:
        if tag in ('ENAM', 'SCRI'):
            continue
        if tag == 'NAME':
            value = definition['cursedId'].encode('ascii') + b'\0'
        elif tag == 'FNAM' and english:
            value = definition['englishName'].encode('ascii') + b'\0'
        fields.append(sub(tag, value))
    return Record(source.kind, b''.join(fields), source.unknown, source.flags)


def patch(path, sources, definitions, english=False):
    original = list(records(path))
    if not original or original[0].kind != b'TES3':
        raise ValueError('Missing TES3 header')
    declared = struct.unpack_from('<I', one(original[0].fields, 'HEDR', 300), 296)[0]
    if declared != len(original) - 1:
        raise ValueError('Invalid addon record count')
    # Honor an existing Requiem ordinary override as well as the external
    # load-order winner, without changing any ordinary record itself.
    local_sources = dict(sources)
    for record in original[1:]:
        if record.kind in (b'WEAP', b'ARMO') and record.rid in sources:
            local_sources[record.rid] = record
    replacements = {row['cursedId']: clone_record(local_sources[row['sourceId']], row, english)
                    for row in definitions}
    output, seen = [], set()
    for record in original[1:]:
        rid = record.rid if record.kind in (b'WEAP', b'ARMO') else None
        if rid in replacements:
            if rid in seen:
                raise ValueError(f'Duplicate owned record: {rid}')
            seen.add(rid)
            output.append(replacements[rid])
        else:
            output.append(record)
    output.extend(record for rid, record in replacements.items() if rid not in seen)
    return header_count(original[0], len(output)).raw + b''.join(record.raw for record in output)


def build(root, paths):
    definitions = read_definitions(root)
    sources = read_sources(paths, definitions)
    return {Path(root) / name: patch(Path(root) / name, sources, definitions,
                                    name == 'Requiem_EN.omwaddon') for name in ADDONS}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, default=ROOT)
    parser.add_argument('--config', type=Path, default=Path.home() / 'Library/Preferences/openmw/openmw.cfg')
    parser.add_argument('--source', type=Path, action='append')
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    before = {args.root / name: (args.root / name).read_bytes() for name in ADDONS}
    paths = args.source if args.source else config_files(args.config)[0]
    output = build(args.root, paths)
    for path, data in output.items():
        if path.read_bytes() != before[path]:
            raise ValueError(f'Addon changed during generation: {path}')
        if args.check and data != before[path]:
            raise ValueError(f'Stale owned Daedra equipment: {path}')
    if not args.check:
        for path, data in output.items():
            path.write_bytes(data)
    print('PASS: ten owned Daedra equipment copies ' + ('verified' if args.check else 'built') + ' in all three addons')


if __name__ == '__main__':
    main()
