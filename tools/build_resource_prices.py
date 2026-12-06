#!/usr/bin/env python3
"""Apply central crafting resource values to a narrow main-addon native patch.

Winning source masters are read-only. Existing targets retain every byte except
their native value; newly overridden ores copy the winning independent record.
Localizations inherit the main prices and must not collide with these targets.
"""
import argparse
from collections import Counter
import hashlib
import json
from pathlib import Path
import shutil
import struct
import subprocess
import tempfile

from build_ingredient_harvest_patch import Record, header_count, integer, one, records, sub
from build_property_catalog import config_files
from check_project import library_runner

ROOT = Path(__file__).resolve().parents[1]
ADDON = 'Requiem.omwaddon'
LOCALIZATIONS = ('Requiem_RU.omwaddon', 'Requiem_EN.omwaddon')
OWN_ADDONS = {name.lower() for name in (ADDON, *LOCALIZATIONS)}
# Identity/type metadata only; every numeric value comes from balance_config.
ORE_KEYS = ('copperOre', 'ironOre', 'coal', 'silverOre', 'goldOre', 'orichalcumOre',
            'adamantiumOre', 'rawEbony', 'rawGlass', 'rawStalhrim')
INGOT_KEYS = ('copperIngot', 'ironIngot', 'steelIngot', 'silverIngot', 'goldIngot',
              'orichalcumIngot', 'adamantiumIngot', 'ebonyIngot', 'dwarvenIngot')
VARIANTS = {'silverIngot': 'silverIngots', 'goldIngot': 'goldIngots'}
SOURCE_MASTERS = {'morrowind.esm', 'tribunal.esm', 'bloodmoon.esm', 'tamriel_data.esm'}
VALUE_FIELDS = {b'INGR': ('IRDT', 56), b'MISC': ('MCDT', 12)}


def read_balance(root):
    """Resolve the trusted Lua config and record registry through LuaJIT."""
    root = Path(root).resolve()
    with tempfile.TemporaryDirectory(prefix='requiem-resource-values-') as directory:
        directory = Path(directory)
        output = directory / 'values.tsv'
        script = directory / 'export.lua'
        keys = '{' + ','.join(json.dumps(key) for key in ORE_KEYS + INGOT_KEYS) + '}'
        script.write_text("""package.path=%s..'/?.lua;'..package.path
local cfg=assert(dofile(%s).crafting.resourceValues, 'missing crafting.resourceValues')
local registry=dofile(%s)
local keys=%s
local allowed={}
local out=assert(io.open(%s, 'wb'))
local function emit(key, id, value, kind)
    assert(type(id)=='string' and id:match('^[%%w_]+$'), 'invalid resource ID: '..key)
    assert(type(value)=='number', 'resource price must be numeric: '..key)
    out:write(key, '\\t', id:lower(), '\\t', string.format('%%.17g',value), '\\t', kind, '\\n')
end
for _,key in ipairs(keys) do
    allowed[key]=true
    emit(key, assert(registry.materials[key], 'missing material: '..key), cfg[key],
        key:match('Ingot$') and 'MISC' or 'INGR')
end
for key in pairs(cfg) do assert(allowed[key], 'unapproved resource value key: '..tostring(key)) end
for _,pair in ipairs({{'silverIngot','silverIngots'},{'goldIngot','goldIngots'}}) do
    local variants=assert(registry.variants[pair[2]], 'missing resource variants: '..pair[2])
    assert(type(variants)=='table' and #variants>0, 'invalid resource variant list')
    for _,id in ipairs(variants) do emit(pair[1], id, cfg[pair[1]], 'MISC') end
end
out:close()
""" % (json.dumps(str(root)), json.dumps(str(root / 'scripts/Requiem/balance_config.lua')),
       json.dumps(str(root / 'scripts/Requiem/crafting_records.lua')), keys, json.dumps(str(output))))
        executable = shutil.which('luajit')
        if executable:
            subprocess.run([executable, str(script)], check=True)
        else:
            library_runner()(script, True)
        values = {}
        logical = {}
        for line in output.read_text().splitlines():
            key, rid, value, kind = line.split('\t')
            value = integer(float(value), key, 0, 2147483647)
            row = {'key': key, 'value': value, 'kind': kind.encode('ascii')}
            if rid in values and values[rid] != row:
                raise ValueError(f'Conflicting resource identity: {rid}')
            values[rid] = row
            logical[key] = value
        if set(logical) != set(ORE_KEYS + INGOT_KEYS):
            raise ValueError('Resource logical keys differ from the approved catalog')
    return values


def target_id(record, targets):
    if record.kind not in VALUE_FIELDS:
        return None
    ids = [value for tag, value in record.fields if tag == 'NAME']
    if len(ids) != 1:
        return None
    try:
        rid = ids[0].rstrip(b'\0').decode('ascii').lower()
    except UnicodeDecodeError:
        return None
    return rid if rid in targets else None


def deleted(record):
    return bool(record.flags & 0x20) or any(tag == 'DELE' for tag, _ in record.fields)


def record_value(record):
    tag, size = VALUE_FIELDS[record.kind]
    return struct.unpack_from('<i', one(record.fields, tag, size), 4)[0]


def patch_value(record, value):
    tag, size = VALUE_FIELDS[record.kind]
    one(record.fields, tag, size)
    fields = [(key, payload[:4] + struct.pack('<i', value) + payload[8:]
               if key == tag else payload) for key, payload in record.fields]
    result = Record(record.kind, b''.join(sub(key, payload) for key, payload in fields),
                    record.unknown, record.flags)
    # The only permitted record-byte difference is the four-byte native value.
    if patch_value_unchecked(result, record_value(record)).raw != record.raw:
        raise ValueError(f'Non-value record bytes changed for {record.rid}')
    return result


def patch_value_unchecked(record, value):
    tag, _ = VALUE_FIELDS[record.kind]
    return Record(record.kind, b''.join(sub(key, payload[:4] + struct.pack('<i', value) + payload[8:]
                                           if key == tag else payload)
                                      for key, payload in record.fields), record.unknown, record.flags)


def source_records(paths, targets):
    independent = [Path(path) for path in paths if Path(path).name.lower() not in OWN_ADDONS]
    if len({path.name.lower() for path in independent}) != len(independent):
        raise ValueError('Duplicate independent source filename')
    winners, hashes = {}, {}
    for path in independent:
        hashes[path] = hashlib.sha256(path.read_bytes()).hexdigest()
        for record in records(path):
            rid = target_id(record, targets)
            if rid is None:
                continue
            if deleted(record):
                winners.pop(rid, None)
            else:
                winners[rid] = (record, path)
    return winners, hashes


def validate_localizations(root, paths, targets):
    candidates = {Path(path) for path in paths if Path(path).name.lower() in
                  {name.lower() for name in LOCALIZATIONS}}
    candidates.update(path for name in LOCALIZATIONS if (path := Path(root) / name).is_file())
    for path in sorted(candidates):
        for record in records(path):
            rid = target_id(record, targets)
            if rid:
                raise ValueError(f'{path.name} has a resource override requiring review: {rid}')


def extend_masters(header, required):
    fields = header.fields
    current = [value.rstrip(b'\0').decode('ascii').lower() for tag, value in fields if tag == 'MAST']
    if len(current) != len(set(current)):
        raise ValueError('Duplicate existing main-addon master')
    one(fields, 'HEDR', 300)
    insertion = next(index for index, (tag, _) in enumerate(fields) if tag == 'HEDR') + 1
    block_count = 0
    while insertion < len(fields) and fields[insertion][0] == 'MAST':
        if insertion + 1 >= len(fields) or fields[insertion + 1][0] != 'DATA' or len(fields[insertion + 1][1]) != 8:
            raise ValueError('Malformed existing native master/data block')
        insertion += 2
        block_count += 1
    if block_count != len(current):
        raise ValueError('Native masters must form a contiguous block after HEDR')
    additions = []
    for path in required:
        if path.name.lower() not in current:
            # Append to the master block: existing native CELL indices stay
            # stable, while trailing header fields retain their exact bytes.
            additions.extend([('MAST', path.name.encode('ascii') + b'\0'),
                              ('DATA', struct.pack('<Q', path.stat().st_size))])
            current.append(path.name.lower())
    fields[insertion:insertion] = additions
    return Record(header.kind, b''.join(sub(tag, value) for tag, value in fields),
                  header.unknown, header.flags)


def build(root, paths):
    root = Path(root)
    paths = [Path(path) for path in paths]
    targets = read_balance(root)
    validate_localizations(root, paths, targets)
    winners, hashes = source_records(paths, targets)
    path = root / ADDON
    original = list(records(path))
    if not original or original[0].kind != b'TES3' or any(record.kind == b'TES3' for record in original[1:]):
        raise ValueError('Main addon must contain exactly one initial TES3 header')
    if struct.unpack_from('<I', one(original[0].fields, 'HEDR', 300), 296)[0] != len(original) - 1:
        raise ValueError('Main addon HEDR count differs from the actual record count')
    occurrences = Counter(target_id(record, targets) for record in original[1:])
    if any(count != 1 for rid, count in occurrences.items() if rid):
        raise ValueError('Duplicate main-addon resource target')
    existing = {rid: record for record in original[1:] if (rid := target_id(record, targets))}
    required, replacement, report_rows = {}, {}, []
    for rid, data in sorted(targets.items()):
        source = existing.get(rid)
        added = source is None
        origin = path
        if source is not None and source.kind != data['kind']:
            raise ValueError(f'Unexpected existing resource record type: {rid}')
        if data['kind'] == b'MISC':
            if source is None:
                raise ValueError(f'Requiem ingot missing from main addon: {rid}')
        else:
            if rid not in winners:
                raise ValueError(f'Missing independent winning ore record: {rid}')
            native, origin = winners[rid]
            if native.kind != data['kind']:
                raise ValueError(f'Unexpected winning resource record type: {rid}')
            if origin.name.lower() not in SOURCE_MASTERS:
                raise ValueError(f'Unapproved winning resource source: {rid}: {origin.name}')
            required[origin.name.lower()] = origin
            if added:
                source = native
            else:
                # A previous price-only override is valid only while source
                # identity, assets, effects and other metadata still match.
                if patch_value_unchecked(source, record_value(native)).raw != native.raw:
                    raise ValueError(f'Existing ore override differs from independent source: {rid}')
        if source.kind != data['kind'] or deleted(source) or source.rid != rid:
            raise ValueError(f'Unexpected resource record type/deletion/ID: {rid}')
        replacement[rid] = patch_value(source, data['value'])
        report_rows.append({'recordId': rid, 'key': data['key'], 'type': data['kind'].decode('ascii'),
                            'before': record_value(source), 'value': data['value'],
                            'source': origin.name, 'addedOverride': added,
                            'nonValueBytesPreserved': True})
    body = [replacement.get(target_id(record, targets), record) for record in original[1:]]
    body.extend(replacement[rid] for rid in sorted(replacement) if rid not in existing)
    ordered = [source for source in paths if source.name.lower() in required]
    header = header_count(extend_masters(original[0], ordered), len(body))
    output = header.raw + b''.join(record.raw for record in body)
    for source, expected in hashes.items():
        if hashlib.sha256(source.read_bytes()).hexdigest() != expected:
            raise ValueError(f'Independent source changed during generation: {source}')
    old_masters = [value for tag, value in original[0].fields if tag == 'MAST']
    masters = [value for tag, value in header.fields if tag == 'MAST']
    if masters[:len(old_masters)] != old_masters:
        raise ValueError('Existing native master indices changed')
    report = {'targets': report_rows, 'targetCount': len(targets),
              'existingTargets': len(existing), 'newOverrides': len(targets) - len(existing),
              'allOtherBodyRecordsPreserved': True, 'sourceHashesPreserved': True,
              'existingMasterIndicesPreserved': True,
              'masters': [value.rstrip(b'\0').decode('ascii') for value in masters]}
    return {path: output}, report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, default=ROOT)
    parser.add_argument('--config', type=Path, default=Path.home() / 'Library/Preferences/openmw/openmw.cfg')
    parser.add_argument('--source', type=Path, action='append', help='Explicit native sources in winning order')
    parser.add_argument('--check', action='store_true', help='Check byte-identical generated output without writing')
    parser.add_argument('--native-tool', type=Path, help='Optional OpenMW esmtool loader validation')
    parser.add_argument('--report', type=Path, help='Write a machine-readable preservation/value report')
    args = parser.parse_args()
    paths = args.source if args.source else config_files(args.config)[0]
    outputs, report = build(args.root, paths)
    changed = [path for path, data in outputs.items() if path.read_bytes() != data]
    if args.check and changed:
        parser.error('Resource price output is stale: ' + ', '.join(path.name for path in changed))
    if args.native_tool:
        with tempfile.TemporaryDirectory(prefix='requiem-resource-native-') as directory:
            for path, data in outputs.items():
                candidate = Path(directory) / path.name
                candidate.write_bytes(data)
                result = subprocess.run([str(args.native_tool), '--encoding', 'win1251', '--loadcells',
                                         '--quiet', 'dump', str(candidate)], capture_output=True, text=True)
                if result.returncode or 'error' in result.stderr.lower():
                    raise ValueError('Native resource loader failed: ' + result.stderr + result.stdout)
        report['nativeLoader'] = 'PASS'
    if not args.check:
        for path in changed:
            path.write_bytes(outputs[path])
    if args.report:
        args.report.write_text(json.dumps(report, indent=2, ensure_ascii=False) + '\n')
    print(f"PASS: {report['targetCount']} resource prices; {len(changed)} main-addon files "
          + ('stale' if args.check else 'updated') + '; all non-value record bytes preserved')


if __name__ == '__main__':
    main()
