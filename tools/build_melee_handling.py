#!/usr/bin/env python3
"""Apply approved melee handling to exact native WEAP identities.

Sources and external dependencies are read-only. Existing addon records retain
every byte except WPDT Speed/Reach; missing overrides copy the native load-order
winner. New English overrides require an explicit English name or an already
ASCII source name. This tool does not infer enrollment, subtype or translation.
"""
import argparse
import json
import math
from pathlib import Path
import struct
import tempfile

from build_ingredient_harvest_patch import ADDONS, Record, header_count, one, records, sub
from build_property_catalog import config_files
from check_project import library_runner

ROOT = Path(__file__).resolve().parents[1]
NAMES_FILE = 'tools/melee_handling_english_names.json'


def positive_float(value, label):
    value = float(value)
    if not math.isfinite(value) or value <= 0:
        raise ValueError(f'{label}: expected finite positive value')
    try:
        encoded = struct.pack('<f', value)
    except (OverflowError, struct.error) as error:
        raise ValueError(f'{label}: not representable as native float') from error
    if not math.isfinite(struct.unpack('<f', encoded)[0]):
        raise ValueError(f'{label}: not representable as native float')
    return value


def read_targets(root=ROOT):
    """Use the same Lua interpretation as runtime; no duplicate speed formula."""
    root = Path(root).resolve()
    with tempfile.TemporaryDirectory(prefix='requiem-melee-handling-') as directory:
        output = Path(directory) / 'handling.tsv'
        script = Path(directory) / 'export.lua'
        script.write_text("""package.path=%s..'/?.lua;'..package.path
local rules=require('scripts.Requiem.melee_handling_rules')
local metadata=dofile(%s)
local out=assert(io.open(%s,'wb'))
local ids={};for id in pairs(assert(metadata.items)) do ids[#ids+1]=id end;table.sort(ids)
for _,id in ipairs(ids) do
    local entry=metadata.items[id]
    local profile=assert(rules.get(assert(entry.handlingProfile,id)),id)
    out:write(id,'\\t',profile.profileId,'\\t',string.format('%%.17g',profile.nativeSpeed),
        '\\t',string.format('%%.17g',profile.reach),'\\t',profile.tempoProfile,'\\t',
        string.format('%%.17g',profile.speedRating),'\\n')
end
out:close()
""" % (json.dumps(str(root)),
       json.dumps(str(root / 'scripts/Requiem/equipment_weapon_handling.lua')),
       json.dumps(str(output))))
        library_runner()(script, True)
        targets = {}
        for line in output.read_text().splitlines():
            rid, profile, speed, reach, tempo, rating = line.split('\t')
            if not rid or rid != rid.lower() or any(c in rid for c in '\x00\r\n\t'):
                raise ValueError(f'Invalid exact weapon identity: {rid!r}')
            rid.encode('ascii')
            if rid in targets:
                raise ValueError(f'Duplicate handling identity: {rid}')
            targets[rid] = {'handlingProfile': profile, 'tempoProfile': tempo,
                            'nativeSpeed': positive_float(speed, rid + '.nativeSpeed'),
                            'reach': positive_float(reach, rid + '.reach'),
                            'speedRating': positive_float(rating, rid + '.speedRating')}
    if not targets:
        raise ValueError('No explicitly approved melee handling identities')
    return targets


def read_english_names(path):
    path = Path(path)
    if not path.exists():
        return {}
    names = json.loads(path.read_text())
    if not isinstance(names, dict):
        raise ValueError('English weapon names must be an explicit ID-to-name dictionary')
    for rid, name in names.items():
        if not isinstance(rid, str) or rid != rid.lower() or not isinstance(name, str) or not name.strip():
            raise ValueError(f'Invalid English weapon name entry: {rid!r}')
        if any(c in name for c in '\x00\r\n'):
            raise ValueError(f'Invalid English weapon name: {rid}')
        name.encode('ascii')
    return names


def validate_weapon(record):
    if record.kind != b'WEAP' or record.flags & 0x20 or any(tag == 'DELE' for tag, _ in record.fields):
        raise ValueError(f'Deleted/non-weapon handling source: {record.rid}')
    data = one(record.fields, 'WPDT', 32)
    native_type = struct.unpack_from('<H', data, 8)[0]
    if not 0 <= native_type <= 8:
        raise ValueError(f'Handling scope contains a ranged/ammo weapon: {record.rid}')
    one(record.fields, 'FNAM')
    return data


def read_sources(paths, targets):
    """Resolve exact IDs in supplied native content order, including owned copies."""
    sources = {}
    for path in paths:
        seen = set()
        for record in records(path):
            if record.kind != b'WEAP' or record.rid not in targets:
                continue
            if record.rid in seen:
                raise ValueError(f'Duplicate handling source in {Path(path).name}: {record.rid}')
            seen.add(record.rid)
            if record.flags & 0x20 or any(tag == 'DELE' for tag, _ in record.fields):
                sources.pop(record.rid, None)
            else:
                validate_weapon(record)
                sources[record.rid] = record
    return sources


def english_name(record, names):
    original = one(record.fields, 'FNAM')
    try:
        original.decode('ascii')
    except UnicodeDecodeError:
        explicit = names.get(record.rid)
        if explicit is None:
            raise ValueError(f'Missing explicit English weapon name: {record.rid}')
        return explicit.encode('ascii') + b'\0'
    else:
        return original


def handled_record(record, target, new_english_name=None):
    original = validate_weapon(record)
    data = bytearray(original)
    struct.pack_into('<ff', data, 12,
                     positive_float(target['nativeSpeed'], record.rid + '.nativeSpeed'),
                     positive_float(target['reach'], record.rid + '.reach'))
    fields = []
    for tag, value in record.fields:
        if tag == 'WPDT':
            value = bytes(data)
        elif tag == 'FNAM' and new_english_name is not None:
            value = new_english_name
        fields.append(sub(tag, value))
    return Record(record.kind, b''.join(fields), record.unknown, record.flags)


def patch(path, sources, targets, english=False, english_names=None):
    original = list(records(path))
    if not original or original[0].kind != b'TES3' or any(row.kind == b'TES3' for row in original[1:]):
        raise ValueError('Invalid addon TES3 header sequence')
    declared = struct.unpack_from('<I', one(original[0].fields, 'HEDR', 300), 296)[0]
    if declared != len(original) - 1:
        raise ValueError('Invalid addon record count')
    old = {}
    for record in original[1:]:
        if record.kind == b'WEAP' and record.rid in targets:
            if record.rid in old:
                raise ValueError(f'Duplicate approved handling override: {record.rid}')
            old[record.rid] = record
    missing = set(targets) - set(old) - set(sources)
    if missing:
        raise ValueError('Missing exact melee handling sources: ' + ', '.join(sorted(missing)))
    names = english_names or {}
    if english:
        unavailable = []
        for rid in targets:
            if rid not in old:
                try:
                    english_name(sources[rid], names)
                except ValueError:
                    unavailable.append(rid)
        if unavailable:
            raise ValueError('Missing explicit English weapon names: ' + ', '.join(sorted(unavailable)))
    replacements = {}
    for rid, target in targets.items():
        before = old.get(rid, sources.get(rid))
        translated = english_name(before, names) if english and rid not in old else None
        replacements[rid] = handled_record(before, target, translated)
    output = [replacements.get(row.rid, row) if row.kind == b'WEAP' else row for row in original[1:]]
    output.extend(replacements[rid] for rid in sorted(targets) if rid not in old)
    # Keep master names/order/sizes and every other header field unchanged.
    return header_count(original[0], len(output)).raw + b''.join(row.raw for row in output)


def build(root, paths, english_names=None, targets=None):
    root = Path(root)
    targets = read_targets(root) if targets is None else targets
    sources = read_sources(paths, targets)
    names_path = Path(english_names) if english_names is not None else Path(NAMES_FILE)
    if not names_path.is_absolute():
        names_path = root / names_path
    names = read_english_names(names_path)
    return {root / name: patch(root / name, sources, targets,
                              name == 'Requiem_EN.omwaddon', names) for name in ADDONS}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, default=ROOT)
    parser.add_argument('--config', type=Path, default=Path.home() / 'Library/Preferences/openmw/openmw.cfg')
    parser.add_argument('--source', type=Path, action='append')
    parser.add_argument('--english-names', type=Path)
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    before = {args.root / name: (args.root / name).read_bytes() for name in ADDONS}
    paths = args.source if args.source else config_files(args.config)[0]
    targets = read_targets(args.root)
    output = build(args.root, paths, args.english_names, targets)
    for path, data in output.items():
        if path.read_bytes() != before[path]:
            raise ValueError(f'Addon changed during generation: {path}')
        if args.check and data != before[path]:
            raise ValueError(f'Stale melee handling records: {path}')
    if not args.check:
        for path, data in output.items():
            path.write_bytes(data)
    print(f"PASS: {len(targets)} exact melee handling records " +
          ('verified' if args.check else 'built') + ' in all three addons')


if __name__ == '__main__':
    main()
